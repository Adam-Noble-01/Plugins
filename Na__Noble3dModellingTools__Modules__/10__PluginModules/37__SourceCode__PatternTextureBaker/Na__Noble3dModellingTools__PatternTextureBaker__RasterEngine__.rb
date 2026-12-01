# =============================================================================
# NA NOBLE3D MODELLING TOOLS - PATTERN TEXTURE BAKER - RASTER ENGINE
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__PatternTextureBaker__RasterEngine__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__PatternTextureBaker__RasterEngine
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Pure-Ruby anti-aliased 2D vector rasteriser and 24-bit RGB PNG
#              encoder for baking vector roof/wall patterns into crisp textures
#              with zero OS byte-order ambiguity and full offline testability.
# CREATED    : 01-Dec-2026
#
# DESIGN NOTES:
# - Allocates the framebuffer directly in PNG scanline layout (1 filter byte
#   0x00 + width * 3 RGB bytes per row) so Zlib::Deflate compresses the image
#   into an IDAT chunk without copying or repacking rows.
# - Uses major-axis strip traversal with exact sub-pixel capsule distance so
#   long diagonal hip/valley lines rasterise in O(length) time rather than
#   scanning empty bounding-box pixels.
# - Sorts segments light-to-dark (painter's algorithm) so dark offset-band
#   margins (MTE103 L40) render cleanly over lighter course lines (MTE107 L85).
#
# =============================================================================

require 'zlib'

module Na__Noble3dModellingTools
    module Na__PatternTextureBaker__RasterEngine

# -----------------------------------------------------------------------------
# REGION | Constants and SSOT Fallback Colours
# -----------------------------------------------------------------------------

        PNG_SIGNATURE = "\x89PNG\r\n\x1a\n".b.freeze

        # Fallback RGB table matching Na__DataLib__CoreIndex__EdgeMaterials__.json
        SSOT_MTE_RGB = {
            'MTE101__LineColour__AbsoluteBlack'       => [0,   0,   0],
            'MTE102__LineColour__SoftBlack__L20'      => [51,  51,  51],
            'MTE103__LineColour__DarkGrey__L40'       => [102, 102, 102],
            'MTE103__LineColour__MediumDarkGrey__L50' => [128, 128, 128],
            'MTE104__LineColour__MidGrey__L60'        => [153, 153, 153],
            'MTE105__LineColour__MediumLightGrey__L70'=> [179, 179, 179],
            'MTE106__LineColour__SoftGrey__L78'       => [199, 199, 199],
            'MTE107__LineColour__LightGrey__L85'      => [217, 217, 217],
            'MTE108__LineColour__VeryLightGrey__L92'  => [235, 235, 235],
            'MTE109__LineColour__White'               => [255, 255, 255]
        }.freeze

        DEFAULT_BACKGROUND_RGB     = [255, 255, 255].freeze
        DEFAULT_UNPAINTED_EDGE_RGB = [85,  85,  85].freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Colour Parsing and Contrast Helpers
# -----------------------------------------------------------------------------

        # FUNCTION | Parse '#RRGGBB' or [r, g, b] Into Clamped Integer RGB Triple
        # ------------------------------------------------------------
        def self.Na__RasterEngine__ParseRgb(value, fallback = DEFAULT_BACKGROUND_RGB)
            if value.is_a?(Array) && value.length >= 3
                return [
                    na_clamp_byte(value[0]),
                    na_clamp_byte(value[1]),
                    na_clamp_byte(value[2])
                ]
            end

            text = value.to_s.strip
            if text =~ /\A#?([0-9A-Fa-f]{6})\z/
                hex = Regexp.last_match(1)
                return [
                    hex[0, 2].to_i(16),
                    hex[2, 2].to_i(16),
                    hex[4, 2].to_i(16)
                ]
            elsif text =~ /\A#?([0-9A-Fa-f]{3})\z/
                hex = Regexp.last_match(1)
                return [
                    (hex[0] * 2).to_i(16),
                    (hex[1] * 2).to_i(16),
                    (hex[2] * 2).to_i(16)
                ]
            end

            fallback.dup
        end
        # ------------------------------------------------------------

        # FUNCTION | Resolve RGB for an Edge Material Name or Sketchup::Material
        # ------------------------------------------------------------
        def self.Na__RasterEngine__ResolveMaterialRgb(material_or_name, fallback = DEFAULT_UNPAINTED_EDGE_RGB)
            return fallback.dup if material_or_name.nil?

            if material_or_name.is_a?(String)
                name = material_or_name.strip
                return fallback.dup if name.empty? || name == 'Default'
                return SSOT_MTE_RGB[name].dup if SSOT_MTE_RGB.key?(name)
                if name =~ /__L(\d{1,3})\z/
                    lum = ((Regexp.last_match(1).to_i.clamp(0, 100) / 100.0) * 255.0).round
                    return [lum, lum, lum]
                end
                return Na__RasterEngine__ParseRgb(name, fallback)
            end

            if material_or_name.respond_to?(:name)
                mat_name = material_or_name.name.to_s
                return SSOT_MTE_RGB[mat_name].dup if SSOT_MTE_RGB.key?(mat_name)
            end

            if material_or_name.respond_to?(:color) && material_or_name.color
                col = material_or_name.color
                return [
                    na_clamp_byte(col.red),
                    na_clamp_byte(col.green),
                    na_clamp_byte(col.blue)
                ]
            end

            fallback.dup
        end
        # ------------------------------------------------------------

        # FUNCTION | Apply Contrast Multiplier Relative to Background RGB
        # ------------------------------------------------------------
        def self.Na__RasterEngine__ApplyContrast(rgb, background_rgb, contrast = 1.0)
            factor = contrast.to_f.clamp(0.1, 4.0)
            return rgb.dup if (factor - 1.0).abs < 1e-6

            [
                na_clamp_byte((background_rgb[0] - (background_rgb[0] - rgb[0]) * factor).round),
                na_clamp_byte((background_rgb[1] - (background_rgb[1] - rgb[1]) * factor).round),
                na_clamp_byte((background_rgb[2] - (background_rgb[2] - rgb[2]) * factor).round)
            ]
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Rasterisation and PNG Encoding
# -----------------------------------------------------------------------------

        # FUNCTION | Rasterise UV-Millimetre Segments to a Binary PNG String
        # ------------------------------------------------------------
        # segments: Array of Hashes or Arrays:
        #   { u0: Float, v0: Float, u1: Float, v1: Float, rgb: [r, g, b] }
        # bounds:
        #   { u0_mm:, u1_mm:, v0_mm:, v1_mm:, width_px:, height_px: }
        # options:
        #   { background_rgb: [255,255,255], line_width_px: 1.6, contrast: 1.2 }
        def self.Na__RasterEngine__RenderPngBytes(segments:, bounds:, options: {})
            width_px  = bounds.fetch(:width_px).to_i.clamp(4, 16_384)
            height_px = bounds.fetch(:height_px).to_i.clamp(4, 16_384)
            u0_mm     = bounds.fetch(:u0_mm).to_f
            u1_mm     = bounds.fetch(:u1_mm).to_f
            v0_mm     = bounds.fetch(:v0_mm).to_f
            v1_mm     = bounds.fetch(:v1_mm).to_f

            span_u = [u1_mm - u0_mm, 1e-6].max
            span_v = [v1_mm - v0_mm, 1e-6].max

            bg_rgb        = Na__RasterEngine__ParseRgb(options[:background_rgb] || DEFAULT_BACKGROUND_RGB)
            line_width_px = (options[:line_width_px] || 1.6).to_f.clamp(0.5, 16.0)
            contrast      = (options[:contrast] || 1.2).to_f.clamp(0.2, 4.0)

            scanline_buf = na_allocate_scanline_buffer(width_px, height_px, bg_rgb)
            stride       = 1 + (width_px * 3)

            # Sort light-to-dark so dark ridge/hip offset lines draw cleanly on top of lighter course lines
            ordered = na_prepare_segments(segments, bg_rgb, contrast)

            scale_x = (width_px - 1).to_f / span_u
            scale_y = (height_px - 1).to_f / span_v
            half_w  = line_width_px * 0.5

            ordered.each do |seg|
                x0 = (seg[:u0] - u0_mm) * scale_x
                y0 = (v1_mm - seg[:v0]) * scale_y
                x1 = (seg[:u1] - u0_mm) * scale_x
                y1 = (v1_mm - seg[:v1]) * scale_y

                na_draw_capsule_segment(
                    scanline_buf, stride, width_px, height_px,
                    x0, y0, x1, y1, half_w, seg[:rgb]
                )
            end

            Na__RasterEngine__EncodeRgbScanlinesToPng(scanline_buf, width_px, height_px)
        end
        # ------------------------------------------------------------

        # FUNCTION | Write Rasterised PNG Directly to Disk
        # ------------------------------------------------------------
        def self.Na__RasterEngine__WritePngFile(path:, segments:, bounds:, options: {})
            png_bytes = Na__RasterEngine__RenderPngBytes(segments: segments, bounds: bounds, options: options)
            File.binwrite(path, png_bytes)
            {
                path:       path,
                bytes:      png_bytes.bytesize,
                width_px:   bounds[:width_px].to_i,
                height_px:  bounds[:height_px].to_i
            }
        end
        # ------------------------------------------------------------

        # FUNCTION | Encode Pre-Filtered 24-Bit RGB Scanlines Into Valid PNG Bytes
        # ------------------------------------------------------------
        def self.Na__RasterEngine__EncodeRgbScanlinesToPng(scanline_buf, width_px, height_px)
            expected = height_px * (1 + width_px * 3)
            if scanline_buf.bytesize != expected
                raise ArgumentError, "Scanline buffer size mismatch (#{scanline_buf.bytesize} vs #{expected})"
            end

            # Colour type 2 = Truecolour RGB (8 bits per channel), compression 0, filter 0, interlace 0
            ihdr_data  = [width_px, height_px, 8, 2, 0, 0, 0].pack('NNCCCCC')
            compressed = Zlib::Deflate.deflate(scanline_buf, Zlib::BEST_SPEED)

            out = ''.b
            out << PNG_SIGNATURE
            out << na_png_chunk('IHDR', ihdr_data)
            out << na_png_chunk('IDAT', compressed)
            out << na_png_chunk('IEND', ''.b)
            out
        end
        # ------------------------------------------------------------

        # FUNCTION | Read One Pixel [r, g, b] From Scanline Buffer (For Offline Tests)
        # ------------------------------------------------------------
        def self.Na__RasterEngine__GetPixelFromScanlines(scanline_buf, width_px, px, py)
            stride = 1 + (width_px * 3)
            idx    = (py * stride) + 1 + (px * 3)
            [
                scanline_buf.getbyte(idx),
                scanline_buf.getbyte(idx + 1),
                scanline_buf.getbyte(idx + 2)
            ]
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private Raster Helpers
# -----------------------------------------------------------------------------

        def self.na_clamp_byte(val)
            iv = val.to_i
            return 0 if iv < 0
            return 255 if iv > 255

            iv
        end
        private_class_method :na_clamp_byte

        def self.na_png_chunk(chunk_type, data_bytes)
            type_b = chunk_type.b
            body   = type_b + data_bytes
            crc    = Zlib.crc32(body)
            [data_bytes.bytesize].pack('N') << body << [crc].pack('N')
        end
        private_class_method :na_png_chunk

        def self.na_allocate_scanline_buffer(width_px, height_px, bg_rgb)
            pixel_bytes = [bg_rgb[0], bg_rgb[1], bg_rgb[2]].pack('CCC')
            one_row     = ("\x00".b + (pixel_bytes * width_px)).b
            one_row * height_px
        end
        private_class_method :na_allocate_scanline_buffer

        def self.na_prepare_segments(segments, bg_rgb, contrast)
            color_cache = {}
            prepared = []

            segments.each do |seg|
                raw_rgb = seg[:rgb] || DEFAULT_UNPAINTED_EDGE_RGB
                key     = (raw_rgb[0] << 16) | (raw_rgb[1] << 8) | raw_rgb[2]
                adj_rgb = color_cache[key] ||= begin
                    col = Na__RasterEngine__ApplyContrast(raw_rgb, bg_rgb, contrast)
                    lum = (col[0] * 299) + (col[1] * 587) + (col[2] * 114)
                    [col[0], col[1], col[2], lum]
                end

                prepared << {
                    u0:  seg[:u0].to_f,
                    v0:  seg[:v0].to_f,
                    u1:  seg[:u1].to_f,
                    v1:  seg[:v1].to_f,
                    rgb: adj_rgb
                }
            end

            # Descending luminance = lightest lines first, darkest lines on top
            prepared.sort_by! { |item| -item[:rgb][3] }
            prepared
        end
        private_class_method :na_prepare_segments

        # Major-axis strip walker with exact perpendicular capsule anti-aliasing
        def self.na_draw_capsule_segment(buf, stride, width_px, height_px, x0, y0, x1, y1, half_w, rgb)
            dx     = x1 - x0
            dy     = y1 - y0
            len_sq = (dx * dx) + (dy * dy)
            rad    = half_w + 0.75
            cr     = rgb[0]
            cg     = rgb[1]
            cb     = rgb[2]

            if len_sq < 1e-8
                px_min = [(x0 - rad).floor, 0].max
                px_max = [(x0 + rad).ceil, width_px - 1].min
                py_min = [(y0 - rad).floor, 0].max
                py_max = [(y0 + rad).ceil, height_px - 1].min
                py = py_min
                while py <= py_max
                    row_base = (py * stride) + 1
                    px = px_min
                    while px <= px_max
                        dist = Math.hypot(px - x0, py - y0)
                        alpha = half_w + 0.5 - dist
                        if alpha > 0.0
                            na_blend_pixel(buf, row_base + (px * 3), cr, cg, cb, alpha >= 1.0 ? 1.0 : alpha)
                        end
                        px += 1
                    end
                    py += 1
                end
                return
            end

            len        = Math.sqrt(len_sq)
            inv_len_sq = 1.0 / len_sq

            if dx.abs >= dy.abs
                x_start = [([x0, x1].min - rad).floor, 0].max
                x_end   = [([x0, x1].max + rad).ceil, width_px - 1].min
                v_band  = (rad * (len / dx.abs)) + 1.0
                inv_dx  = 1.0 / dx

                px = x_start
                while px <= x_end
                    t_col = (px - x0) * inv_dx
                    t_col = 0.0 if t_col < 0.0
                    t_col = 1.0 if t_col > 1.0
                    yc    = y0 + (t_col * dy)

                    py_min = [(yc - v_band).floor, 0].max
                    py_max = [(yc + v_band).ceil, height_px - 1].min

                    py = py_min
                    while py <= py_max
                        t = (((px - x0) * dx) + ((py - y0) * dy)) * inv_len_sq
                        t = 0.0 if t < 0.0
                        t = 1.0 if t > 1.0
                        dist  = Math.hypot(px - (x0 + (t * dx)), py - (y0 + (t * dy)))
                        alpha = half_w + 0.5 - dist
                        if alpha > 0.0
                            idx = (py * stride) + 1 + (px * 3)
                            na_blend_pixel(buf, idx, cr, cg, cb, alpha >= 1.0 ? 1.0 : alpha)
                        end
                        py += 1
                    end
                    px += 1
                end
            else
                y_start = [([y0, y1].min - rad).floor, 0].max
                y_end   = [([y0, y1].max + rad).ceil, height_px - 1].min
                h_band  = (rad * (len / dy.abs)) + 1.0
                inv_dy  = 1.0 / dy

                py = y_start
                while py <= y_end
                    row_base = (py * stride) + 1
                    t_row    = (py - y0) * inv_dy
                    t_row    = 0.0 if t_row < 0.0
                    t_row    = 1.0 if t_row > 1.0
                    xc       = x0 + (t_row * dx)

                    px_min = [(xc - h_band).floor, 0].max
                    px_max = [(xc + h_band).ceil, width_px - 1].min

                    px = px_min
                    while px <= px_max
                        t = (((px - x0) * dx) + ((py - y0) * dy)) * inv_len_sq
                        t = 0.0 if t < 0.0
                        t = 1.0 if t > 1.0
                        dist  = Math.hypot(px - (x0 + (t * dx)), py - (y0 + (t * dy)))
                        alpha = half_w + 0.5 - dist
                        if alpha > 0.0
                            na_blend_pixel(buf, row_base + (px * 3), cr, cg, cb, alpha >= 1.0 ? 1.0 : alpha)
                        end
                        px += 1
                    end
                    py += 1
                end
            end
        end
        private_class_method :na_draw_capsule_segment

        def self.na_blend_pixel(buf, idx, cr, cg, cb, alpha)
            if alpha >= 0.999
                buf.setbyte(idx, cr)
                buf.setbyte(idx + 1, cg)
                buf.setbyte(idx + 2, cb)
            else
                inv = 1.0 - alpha
                or_b = buf.getbyte(idx)
                og_b = buf.getbyte(idx + 1)
                ob_b = buf.getbyte(idx + 2)
                buf.setbyte(idx,     ((or_b * inv) + (cr * alpha)).round)
                buf.setbyte(idx + 1, ((og_b * inv) + (cg * alpha)).round)
                buf.setbyte(idx + 2, ((ob_b * inv) + (cb * alpha)).round)
            end
        end
        private_class_method :na_blend_pixel

# endregion -------------------------------------------------------------------

    end # module Na__PatternTextureBaker__RasterEngine
end # module Na__Noble3dModellingTools

# =============================================================================
# END OF FILE
# =============================================================================
