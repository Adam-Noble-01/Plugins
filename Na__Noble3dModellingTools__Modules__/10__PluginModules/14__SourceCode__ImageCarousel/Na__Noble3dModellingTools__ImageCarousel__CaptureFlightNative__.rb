# =============================================================================
# NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - CAPTURE FLIGHT: THE NATIVE CARD
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__ImageCarousel__CaptureFlightNative__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__ImageCarousel__CaptureFlightNative
# MODULE     : Na__ImageCarousel__CaptureFlightNative
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : The card once it leaves the viewport: a small picture window
#              that flies over the desktop to the Image Viewer, on any screen
# CREATED    : 11-Dec-2026
#
# DESCRIPTION:
# - WHY: an overlay can only paint inside the SketchUp viewport. The Image
#   Viewer is usually on another screen, so the card has to cross the trays,
#   the gap between the windows and the other monitor. A layered window can.
# - WHAT IT IS: one Windows "Static" popup, layered (UpdateLayeredWindow, so
#   SketchUp never paints it and no window procedure of ours exists),
#   click-through, never activated, kept above other windows, off the taskbar.
#   The card picture is made once (the capture scaled down by GDI, a white
#   band, a navy line); each frame only moves it and sets its strength.
# - FIDDLE ONLY, NO CALLBACKS: every call is a plain user32 or gdi32 function.
#   Windows are found by walking FindWindowExW and GetWindow, never
#   EnumWindows, so no Ruby closure is ever called from native code (plugin
#   skill note 20).
# - PROVEN in a scratch SketchUp 2027 (27.0.267), 11-Dec-2026: the card crossed
#   over another application's window, the foreground window kept the focus,
#   76 frames in 1.2 s. The viewport is the window titled 'SketchUpView'
#   (SketchUp 2027 is a Qt application); its rectangle is in device pixels.
# - Sketchup::ImageRep#data on Windows: rows top-down, bytes blue, green, red
#   (alpha), no row padding (measured on a four-colour test picture). A 24-bit
#   DIB pads each row to four bytes, so rows are copied one at a time when the
#   widths differ.
# - WINDOWS ONLY. Anything missing or failing answers nil or false and the
#   overlay flies the card to the viewport's edge instead. Nothing here raises
#   into a capture.
#
# =============================================================================

begin
    require 'fiddle'
rescue LoadError
    nil                                                                      # <-- No Fiddle here: na_api answers nil and the overlay flies the card alone
end

module Na__Noble3dModellingTools
    module Na__ImageCarousel__CaptureFlightNative

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_LOG_PREFIX     = '[Na__ImageCarousel] Capture flight (native):'.freeze unless const_defined?(:NA_LOG_PREFIX)
        NA_VIEW_TITLE     = 'SketchUpView'.freeze                             unless const_defined?(:NA_VIEW_TITLE)     # <-- SketchUp 2027's viewport window
        NA_WS_POPUP       = (0x80000000 - 0x100000000)                        unless const_defined?(:NA_WS_POPUP)       # <-- As a signed 32-bit int
        NA_EX_STYLE       = (0x00080000 | 0x00000020 | 0x00000008 | 0x00000080 | 0x08000000) unless const_defined?(:NA_EX_STYLE)   # <-- LAYERED, TRANSPARENT, TOPMOST, TOOLWINDOW, NOACTIVATE
        NA_SW_SHOWNA      = 4                                                 unless const_defined?(:NA_SW_SHOWNA)      # <-- SW_SHOWNOACTIVATE
        NA_GW_CHILD       = 5                                                 unless const_defined?(:NA_GW_CHILD)
        NA_SETTLE_SECONDS = 0.04                                              unless const_defined?(:NA_SETTLE_SECONDS)          # <-- Two screen frames, only after clearing a flight
        NA_PW_RENDERFULLCONTENT = 2                                           unless const_defined?(:NA_PW_RENDERFULLCONTENT)   # <-- PrintWindow: the composed picture, GL included
        NA_DWMWA_CLOAKED  = 14                                                unless const_defined?(:NA_DWMWA_CLOAKED)   # <-- Non-zero: hidden by the shell (another virtual desktop)
        NA_GW_NEXT        = 2                                                 unless const_defined?(:NA_GW_NEXT)
        NA_SRCCOPY        = 0x00CC0020                                        unless const_defined?(:NA_SRCCOPY)
        NA_HALFTONE       = 4                                                 unless const_defined?(:NA_HALFTONE)
        NA_ULW_ALPHA      = 2                                                 unless const_defined?(:NA_ULW_ALPHA)
        NA_MAX_TOP_WINDOWS = 800                                              unless const_defined?(:NA_MAX_TOP_WINDOWS) # <-- Walks are bounded: never a loop without an end
        NA_MAX_CHILDREN    = 4000                                             unless const_defined?(:NA_MAX_CHILDREN)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module State (Survives Reload Plugin Data)
# -----------------------------------------------------------------------------

        @na_api    = nil   unless defined?(@na_api)                          # <-- The bound functions, made once
        @na_failed = false unless defined?(@na_failed)                       # <-- Binding failed: not tried again this session
        @na_api    = nil   if @na_api && !@na_api.key?(:PrintWindow)         # <-- Bound by an older copy of this file (Reload Plugin Data): bind again, with the newer functions
        @na_card   = nil   unless defined?(@na_card)                         # <-- The one card alive at a time

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Windows Functions
# -----------------------------------------------------------------------------

        # FUNCTION | Can the Native Card Fly Here?
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureFlightNative__Available?
            !na_api.nil?
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Bind user32 and gdi32 Once
        # ------------------------------------------------------------
        def self.na_api
            return @na_api if @na_api
            return nil if @na_failed
            unless defined?(::Fiddle) && defined?(::Sketchup) && ::Sketchup.respond_to?(:platform) && ::Sketchup.platform == :platform_win
                @na_failed = true
                return nil
            end
            p = Fiddle::TYPE_VOIDP
            h = Fiddle::TYPE_UINTPTR_T
            i = Fiddle::TYPE_INT
            user32 = Fiddle.dlopen('user32')
            gdi32  = Fiddle.dlopen('gdi32')
            bind   = ->(lib, name, args, ret) { Fiddle::Function.new(lib[name], args, ret) }
            cloaked = begin
                bind.call(Fiddle.dlopen('dwmapi'), 'DwmGetWindowAttribute', [h, i, p, i], i)
            rescue StandardError, LoadError
                nil                                                          # <-- No DWM here: no window counts as cloaked
            end
            @na_api = {
                DwmGetWindowAttribute:    cloaked,
                FindWindowExW:            bind.call(user32, 'FindWindowExW', [h, h, p, p], h),
                GetWindowThreadProcessId: bind.call(user32, 'GetWindowThreadProcessId', [h, p], i),
                GetWindow:                bind.call(user32, 'GetWindow', [h, i], h),
                GetWindowTextW:           bind.call(user32, 'GetWindowTextW', [h, p, i], i),
                IsWindowVisible:          bind.call(user32, 'IsWindowVisible', [h], i),
                IsIconic:                 bind.call(user32, 'IsIconic', [h], i),
                PrintWindow:              bind.call(user32, 'PrintWindow', [h, h, i], i),
                GetWindowRect:            bind.call(user32, 'GetWindowRect', [h, p], i),
                GetClientRect:            bind.call(user32, 'GetClientRect', [h, p], i),
                ClientToScreen:           bind.call(user32, 'ClientToScreen', [h, p], i),
                CreateWindowExW:          bind.call(user32, 'CreateWindowExW', [i, p, p, i, i, i, i, i, h, h, h, p], h),
                ShowWindow:               bind.call(user32, 'ShowWindow', [h, i], i),
                DestroyWindow:            bind.call(user32, 'DestroyWindow', [h], i),
                UpdateLayeredWindow:      bind.call(user32, 'UpdateLayeredWindow', [h, h, p, p, h, p, i, p, i], i),
                FillRect:                 bind.call(user32, 'FillRect', [h, p, h], i),
                CreateCompatibleDC:       bind.call(gdi32, 'CreateCompatibleDC', [h], h),
                CreateDIBSection:         bind.call(gdi32, 'CreateDIBSection', [h, p, i, p, h, i], h),
                SelectObject:             bind.call(gdi32, 'SelectObject', [h, h], h),
                DeleteObject:             bind.call(gdi32, 'DeleteObject', [h], i),
                DeleteDC:                 bind.call(gdi32, 'DeleteDC', [h], i),
                CreateSolidBrush:         bind.call(gdi32, 'CreateSolidBrush', [i], h),
                SetStretchBltMode:        bind.call(gdi32, 'SetStretchBltMode', [h, i], i),
                StretchBlt:               bind.call(gdi32, 'StretchBlt', [h, i, i, i, i, h, i, i, i, i, i], i)
            }.freeze
        rescue StandardError, LoadError => e
            puts "#{NA_LOG_PREFIX} not available here (#{e.class}: #{e.message}); the overlay flies the card alone"
            @na_failed = true
            @na_api    = nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Finding Windows (This Process Only)
# -----------------------------------------------------------------------------

        # FUNCTION | The Viewport's Rectangle on the Screen, Device Pixels
        # ------------------------------------------------------------
        # Several models can be open, each with its own view window: the one
        # whose size is the view's device size wins (within 2 px), else none.
        # @return [Array, nil] [left, top, right, bottom]
        def self.Na__ImageCarousel__CaptureFlightNative__ViewRect(device_w, device_h)
            found = na_view_window(device_w, device_h)
            found && found[1]
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} viewport not found: #{e.class}: #{e.message}"
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Viewport's Window and Its Rectangle
        # ------------------------------------------------------------
        # @return [Array, nil] [hwnd, [left, top, right, bottom]]
        def self.na_view_window(device_w, device_h)
            return nil unless na_api
            best = nil
            na_each_window(children: true) do |hwnd, title|
                next unless title == NA_VIEW_TITLE
                r = na_window_rect(hwnd)
                next unless r
                off = ((r[2] - r[0]) - device_w.to_i).abs + ((r[3] - r[1]) - device_h.to_i).abs
                best = [off, hwnd, r] if off <= 4 && (best.nil? || off < best[0])
            end
            best && [best[1], best[2]]
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Viewport's Own Pixels, As They Are on Screen
        # ------------------------------------------------------------
        # Windows hands over the picture the viewport last showed (PrintWindow
        # with PW_RENDERFULLCONTENT): about 0.07 s whatever the model, where
        # View#write_image renders the model again off screen (5 to 19 s on a
        # whitecard with shadows; measured on Topham, 11-Dec-2026). It is the
        # viewport window alone: a window lying over SketchUp is not in it.
        # - The viewport only gives its pixels to a 32-BIT bitmap (a 24-bit one
        #   comes back blank; measured), so it is taken at 32 and copied to 24:
        #   its alpha bytes mean nothing and a saved picture must be opaque.
        # - A picture that is one flat colour counts as not taken (nil): a
        #   window that is not being composed answers "done" with nothing.
        # @return [Hash, nil] { width:, height:, bits_per_pixel: 24,
        #   row_padding:, data: String } rows top-down, B G R, as
        #   Sketchup::ImageRep#set_data takes them on Windows
        def self.Na__ImageCarousel__CaptureFlightNative__GrabView(device_w, device_h)
            api   = na_api
            found = api && na_view_window(device_w, device_h)
            return nil unless found
            sleep(NA_SETTLE_SECONDS) if na_clear_flight                      # <-- A flight was on the viewport: let Windows show the clean frame first
            hwnd, r = found
            w = r[2] - r[0]
            h = r[3] - r[1]
            return nil if w < 16 || h < 16
            deep = { w: w, h: h }
            flat = { w: w, h: h }
            begin
                deep[:bitmap], _bits = na_dib(api, w, h, 32, top_down: true)
                deep[:dc]  = api[:CreateCompatibleDC].call(0)
                deep[:old] = api[:SelectObject].call(deep[:dc], deep[:bitmap])
                return nil if api[:PrintWindow].call(hwnd, deep[:dc], NA_PW_RENDERFULLCONTENT).zero?
                flat[:bitmap], bits = na_dib(api, w, h, 24, top_down: true)
                flat[:dc]  = api[:CreateCompatibleDC].call(0)
                flat[:old] = api[:SelectObject].call(flat[:dc], flat[:bitmap])
                return nil if api[:StretchBlt].call(flat[:dc], 0, 0, w, h, deep[:dc], 0, 0, w, h, NA_SRCCOPY).zero?
                stride = (w * 3 + 3) & ~3
                data   = Fiddle::Pointer.new(bits)[0, stride * h]
            ensure
                na_free_bitmap(api, deep)
                na_free_bitmap(api, flat)
            end
            return nil if na_flat_colour?(data, w, h, stride)
            row = w * 3
            if stride != row                                                 # <-- ImageRep#set_data skews a picture given padded rows, whatever row_padding says (measured, 11-Dec-2026): hand it bare rows
                bare = String.new(capacity: row * h, encoding: Encoding::BINARY)
                h.times { |y| bare << data.byteslice(y * stride, row) }
                data = bare
            end
            { width: w, height: h, bits_per_pixel: 24, row_padding: 0, data: data }
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} viewport pixels not taken: #{e.class}: #{e.message}"
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Take a Flight Still on the Viewport Out of the Picture
        # ------------------------------------------------------------
        def self.na_clear_flight
            return false unless Na__Noble3dModellingTools.const_defined?(:Na__ImageCarousel__CaptureFlight)
            flight = Na__Noble3dModellingTools.const_get(:Na__ImageCarousel__CaptureFlight)
            return false unless flight.respond_to?(:Na__ImageCarousel__CaptureFlight__ClearViewport)
            flight.Na__ImageCarousel__CaptureFlight__ClearViewport ? true : false
        rescue StandardError
            false
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Is a Picture One Flat Colour? (About 4,000 Samples)
        # ------------------------------------------------------------
        def self.na_flat_colour?(data, w, h, stride)
            first = data.byteslice(0, 3)
            step_y = [h / 64, 1].max
            step_x = [w / 64, 1].max
            (0...h).step(step_y) do |y|
                (0...w).step(step_x) do |x|
                    return false unless data.byteslice(y * stride + x * 3, 3) == first
                end
            end
            true
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Dialog's Page Area on the Screen, by Its Title, Device Pixels
        # ------------------------------------------------------------
        # @return [Array, nil] [left, top, right, bottom] of the client area;
        #                      nil when it is not open, hidden or minimised
        def self.Na__ImageCarousel__CaptureFlightNative__DialogRect(title)
            api = na_api
            return nil unless api && !title.to_s.empty?
            found = nil
            na_each_window(children: false) do |hwnd, text|
                next unless text == title.to_s
                next unless api[:IsIconic].call(hwnd).zero?
                size = Fiddle::Pointer.malloc(16, Fiddle::RUBY_FREE)
                next if api[:GetClientRect].call(hwnd, size).zero?
                _l, _t, w, h = size[0, 16].unpack('l4')
                next if w < 40 || h < 40
                origin = Fiddle::Pointer.malloc(8, Fiddle::RUBY_FREE)
                origin[0, 8] = [0, 0].pack('l2')
                next if api[:ClientToScreen].call(hwnd, origin).zero?
                x, y  = origin[0, 8].unpack('l2')
                found = [x, y, x + w, y + h]
            end
            found
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} dialog not found: #{e.class}: #{e.message}"
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Each Visible Window of This Process (and Its Children)
        # ------------------------------------------------------------
        # FindWindowExW walks the top level; GetWindow walks down. No callbacks.
        def self.na_each_window(children:)
            api  = na_api
            pid  = Fiddle::Pointer.malloc(4, Fiddle::RUBY_FREE)
            text = Fiddle::Pointer.malloc(520, Fiddle::RUBY_FREE)
            top  = 0
            NA_MAX_TOP_WINDOWS.times do
                top = api[:FindWindowExW].call(0, top, nil, nil)
                break if top.zero?
                api[:GetWindowThreadProcessId].call(top, pid)
                next unless pid[0, 4].unpack1('L') == Process.pid
                next if api[:IsWindowVisible].call(top).zero?
                next if na_out_of_sight?(api, top)
                stack = [top]
                seen  = 0
                until stack.empty? || seen >= NA_MAX_CHILDREN
                    hwnd  = stack.pop
                    seen += 1
                    n     = api[:GetWindowTextW].call(hwnd, text, 256)
                    title = n > 0 ? text[0, n * 2].force_encoding('UTF-16LE').encode('UTF-8', invalid: :replace, undef: :replace) : ''
                    yield hwnd, title
                    next unless children
                    kid = api[:GetWindow].call(hwnd, NA_GW_CHILD)
                    while kid != 0 && stack.length < NA_MAX_CHILDREN
                        stack << kid if api[:IsWindowVisible].call(kid) != 0
                        kid = api[:GetWindow].call(kid, NA_GW_NEXT)
                    end
                end
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Is a Top-Level Window Minimised, or on Another Virtual Desktop?
        # ------------------------------------------------------------
        # A window on another Windows virtual desktop still says it is visible
        # and keeps its rectangle, but the shell has "cloaked" it. A card made
        # then would fly across the desktop the user IS on, from nothing to
        # nothing (found live, 11-Dec-2026): such a window counts as not there.
        def self.na_out_of_sight?(api, hwnd)
            return true unless api[:IsIconic].call(hwnd).zero?
            return false unless api[:DwmGetWindowAttribute]
            flag = Fiddle::Pointer.malloc(4, Fiddle::RUBY_FREE)
            flag[0, 4] = [0].pack('l')
            return false unless api[:DwmGetWindowAttribute].call(hwnd, NA_DWMWA_CLOAKED, flag, 4).zero?
            flag[0, 4].unpack1('l') != 0
        rescue StandardError
            false
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Window's Rectangle on the Screen
        # ------------------------------------------------------------
        def self.na_window_rect(hwnd)
            r = Fiddle::Pointer.malloc(16, Fiddle::RUBY_FREE)
            return nil if na_api[:GetWindowRect].call(hwnd, r).zero?
            r[0, 16].unpack('l4')
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Card
# -----------------------------------------------------------------------------

        # FUNCTION | Make the Card and Its Window (Hidden Until First Placed)
        # ------------------------------------------------------------
        # @param image_rep [Sketchup::ImageRep] the capture
        # @param card_w    [Integer] the picture's width on the card, device pixels
        # @param card_h    [Integer] its height
        # @param band      [Integer] the white band, device pixels
        # @param line      [Integer] the navy line outside the band
        # @param ink       [Array]   the line's [r, g, b]
        # @return [Boolean] true when a card is ready to place
        def self.Na__ImageCarousel__CaptureFlightNative__Make(image_rep, card_w, card_h, band: 6, line: 2, ink: [23, 43, 58])
            api = na_api
            return false unless api
            Na__ImageCarousel__CaptureFlightNative__Destroy()
            edge  = band.to_i + line.to_i
            w     = card_w.to_i + 2 * edge
            h     = card_h.to_i + 2 * edge
            card  = { w: w, h: h, edge: edge }
            @na_card = card                                                  # <-- Held from the first handle on, so Destroy frees a half-made card

            source = na_source_bitmap(api, image_rep)
            begin
                card[:bitmap], bits = na_dib(api, w, h, 32, top_down: true)
                card[:dc]  = api[:CreateCompatibleDC].call(0)
                card[:old] = api[:SelectObject].call(card[:dc], card[:bitmap])
                na_fill(api, card[:dc], [0, 0, w, h], ink)
                na_fill(api, card[:dc], [line.to_i, line.to_i, w - line.to_i, h - line.to_i], [255, 255, 255])
                api[:SetStretchBltMode].call(card[:dc], NA_HALFTONE)
                api[:StretchBlt].call(card[:dc], edge, edge, card_w.to_i, card_h.to_i, source[:dc], 0, 0, source[:w], source[:h], NA_SRCCOPY)
            ensure
                na_free_bitmap(api, source)
            end
            count = w * h * 4                                                # <-- GDI leaves alpha 0: a layered window needs 255
            ptr   = Fiddle::Pointer.new(bits)
            ptr[0, count] = ptr[0, count].unpack('L<*').map! { |v| v | 0xFF000000 }.pack('L<*')

            card[:hwnd] = api[:CreateWindowExW].call(NA_EX_STYLE, na_wide('Static'), nil, NA_WS_POPUP, 0, 0, w, h, 0, 0, 0, nil)
            raise 'Windows did not make the card window.' if card[:hwnd].zero?
            card[:shown] = false
            true
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} card not made: #{e.class}: #{e.message}"
            Na__ImageCarousel__CaptureFlightNative__Destroy()
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | Put the Card's Centre at a Screen Point, at a Strength
        # ------------------------------------------------------------
        # @param x, y  [Numeric] the card's centre, device pixels on the desktop
        # @param alpha [Float]   0.0 to 1.0
        # @return [Boolean]
        def self.Na__ImageCarousel__CaptureFlightNative__Place(x, y, alpha)
            api  = na_api
            card = @na_card
            return false unless api && card && card[:hwnd] && card[:hwnd] != 0
            left  = (x - card[:w] / 2.0).round
            top   = (y - card[:h] / 2.0).round
            level = (alpha.to_f * 255).round.clamp(0, 255)
            ok = api[:UpdateLayeredWindow].call(card[:hwnd], 0, [left, top].pack('l2'), [card[:w], card[:h]].pack('l2'),
                                                card[:dc], [0, 0].pack('l2'), 0, [0, 0, level, 1].pack('C4'), NA_ULW_ALPHA)
            unless card[:shown]
                api[:ShowWindow].call(card[:hwnd], NA_SW_SHOWNA)             # <-- Shown without taking the focus
                card[:shown] = true
            end
            ok != 0
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} card not placed: #{e.class}: #{e.message}"
            Na__ImageCarousel__CaptureFlightNative__Destroy()
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | Take the Card Away and Free Everything It Held
        # ------------------------------------------------------------
        # Safe to call at any time, any number of times.
        def self.Na__ImageCarousel__CaptureFlightNative__Destroy
            card     = @na_card
            @na_card = nil
            api      = @na_api
            return false unless card && api
            api[:DestroyWindow].call(card[:hwnd]) if card[:hwnd] && card[:hwnd] != 0
            if card[:dc] && card[:dc] != 0
                api[:SelectObject].call(card[:dc], card[:old]) if card[:old] && card[:old] != 0
                api[:DeleteDC].call(card[:dc])
            end
            api[:DeleteObject].call(card[:bitmap]) if card[:bitmap] && card[:bitmap] != 0
            true
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} card not freed cleanly: #{e.class}: #{e.message}"
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | Is a Card Alive? (for the Tests and the Checklist)
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureFlightNative__Alive?
            !@na_card.nil?
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Bitmaps
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | The Capture as a GDI Bitmap in a Memory DC
        # ------------------------------------------------------------
        # ImageRep rows are top-down, B G R (A), unpadded; a DIB row is padded
        # to four bytes, so a 24-bit picture of an awkward width goes row by row.
        def self.na_source_bitmap(api, image_rep)
            w     = image_rep.width
            h     = image_rep.height
            depth = image_rep.bits_per_pixel
            raise "A #{depth}-bit picture cannot be shown on the card." unless [24, 32].include?(depth)
            data   = image_rep.data
            row    = w * depth / 8
            from   = row + image_rep.row_padding.to_i
            stride = (row + 3) & ~3
            raise 'The picture data is shorter than its size says.' if data.bytesize < from * h
            source = { w: w, h: h }
            source[:bitmap], bits = na_dib(api, w, h, depth, top_down: true)
            ptr = Fiddle::Pointer.new(bits)
            if from == stride
                ptr[0, stride * h] = data.byteslice(0, stride * h)
            else
                h.times { |y| ptr[y * stride, row] = data.byteslice(y * from, row) }
            end
            source[:dc]  = api[:CreateCompatibleDC].call(0)
            source[:old] = api[:SelectObject].call(source[:dc], source[:bitmap])
            source
        rescue StandardError
            na_free_bitmap(api, source) if source
            raise
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A DIB Section and the Address of Its Bits
        # ------------------------------------------------------------
        def self.na_dib(api, w, h, depth, top_down:)
            header  = [40, w, top_down ? -h : h, 1, depth, 0, 0, 0, 0, 0, 0].pack('LllSSLLllLL')
            address = Fiddle::Pointer.malloc(8, Fiddle::RUBY_FREE)
            address[0, 8] = [0].pack('Q')
            bitmap  = api[:CreateDIBSection].call(0, header, 0, address, 0, 0)
            bits    = address[0, 8].unpack1('Q')
            raise 'Windows did not make the bitmap.' if bitmap.zero? || bits.zero?
            [bitmap, bits]
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Fill a Rectangle With a Colour
        # ------------------------------------------------------------
        def self.na_fill(api, dc, rect, rgb)
            brush = api[:CreateSolidBrush].call(rgb[0].to_i | (rgb[1].to_i << 8) | (rgb[2].to_i << 16))   # <-- COLORREF is 0x00BBGGRR
            api[:FillRect].call(dc, rect.pack('l4'), brush)
            api[:DeleteObject].call(brush)
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Free a Bitmap and Its Memory DC
        # ------------------------------------------------------------
        def self.na_free_bitmap(api, held)
            return unless held
            if held[:dc] && held[:dc] != 0
                api[:SelectObject].call(held[:dc], held[:old]) if held[:old] && held[:old] != 0
                api[:DeleteDC].call(held[:dc])
            end
            api[:DeleteObject].call(held[:bitmap]) if held[:bitmap] && held[:bitmap] != 0
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Windows Wide String
        # ------------------------------------------------------------
        def self.na_wide(text)
            "#{text}\0".encode('UTF-16LE')
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
