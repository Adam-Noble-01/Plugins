# =============================================================================
# NA SKETCHUP MCP - PYTHON SERVER - PURE-STDLIB PNG CONTACT SHEET STITCHER
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Server__ContactSheet__.py
# PURPOSE    : Pure Python stdlib PNG decoder and multi-angle contact-sheet
#              composer for view_capture_turnaround: decodes SketchUp panel
#              PNGs (RGB/RGBA/Grayscale/Palette, PNG filters 0..4), draws clean
#              5x7 bitmap labels onto each cell, stitches a grid PNG, and
#              removes temporary panel files with zero external dependencies.
# CREATED    : 02-Dec-2026 (1.0.52)
#
# =============================================================================

import os
import struct
import tempfile
import zlib


NA_BG_RGB      = (242, 245, 248)
NA_HDR_RGB     = (28, 46, 62)
NA_HDR_TXT_RGB = (245, 247, 250)
NA_BORDER_RGB  = (186, 194, 204)
NA_PAD_PX      = 8
NA_LABEL_H     = 24

# Minimal 5x7 uppercase + digit + punctuation bitmap glyphs (each row = 5 bits MSB left).
NA_FONT_5X7 = {
    ' ': (0, 0, 0, 0, 0, 0, 0),
    'A': (14, 17, 17, 31, 17, 17, 17),
    'B': (30, 17, 17, 30, 17, 17, 30),
    'C': (14, 17, 16, 16, 16, 17, 14),
    'D': (30, 17, 17, 17, 17, 17, 30),
    'E': (31, 16, 16, 30, 16, 16, 31),
    'F': (31, 16, 16, 30, 16, 16, 16),
    'G': (14, 17, 16, 23, 17, 17, 14),
    'H': (17, 17, 17, 31, 17, 17, 17),
    'I': (14, 4, 4, 4, 4, 4, 14),
    'J': (7, 2, 2, 2, 18, 18, 12),
    'K': (17, 18, 20, 24, 20, 18, 17),
    'L': (16, 16, 16, 16, 16, 16, 31),
    'M': (17, 27, 21, 21, 17, 17, 17),
    'N': (17, 25, 21, 19, 17, 17, 17),
    'O': (14, 17, 17, 17, 17, 17, 14),
    'P': (30, 17, 17, 30, 16, 16, 16),
    'Q': (14, 17, 17, 17, 21, 18, 13),
    'R': (30, 17, 17, 30, 20, 18, 17),
    'S': (15, 16, 16, 14, 1, 1, 30),
    'T': (31, 4, 4, 4, 4, 4, 4),
    'U': (17, 17, 17, 17, 17, 17, 14),
    'V': (17, 17, 17, 17, 17, 10, 4),
    'W': (17, 17, 17, 21, 21, 27, 17),
    'X': (17, 17, 10, 4, 10, 17, 17),
    'Y': (17, 17, 10, 4, 4, 4, 4),
    'Z': (31, 1, 2, 4, 8, 16, 31),
    '0': (14, 17, 19, 21, 25, 17, 14),
    '1': (4, 12, 4, 4, 4, 4, 14),
    '2': (14, 17, 1, 6, 8, 16, 31),
    '3': (30, 1, 1, 14, 1, 1, 30),
    '4': (2, 6, 10, 18, 31, 2, 2),
    '5': (31, 16, 30, 1, 1, 17, 14),
    '6': (14, 16, 30, 17, 17, 17, 14),
    '7': (31, 1, 2, 4, 8, 8, 8),
    '8': (14, 17, 17, 14, 17, 17, 14),
    '9': (14, 17, 17, 15, 1, 1, 14),
    '(': (2, 4, 8, 8, 8, 4, 2),
    ')': (8, 4, 2, 2, 2, 4, 8),
    '-': (0, 0, 0, 31, 0, 0, 0),
    '_': (0, 0, 0, 0, 0, 0, 31),
    ':': (0, 4, 4, 0, 4, 4, 0),
    '/': (1, 2, 2, 4, 8, 8, 16),
    '.': (0, 0, 0, 0, 0, 0, 4),
}


# -----------------------------------------------------------------------------
# REGION | Public Contact Sheet Stitcher
# -----------------------------------------------------------------------------

def Na__ContactSheet__Stitch(panels, columns=3, output_path=None, cell_size=None):
    """Stitch panel PNG files into one labelled grid PNG and clean up temp panels.

    panels: list of {'label': str, 'path': str, 'width': int, 'height': int, 'keep_source': bool (optional)}
    cell_size: optional (target_w, target_h) to aspect-fit panels of differing sizes (e.g. site photos).
    Returns {'image_file': str, 'mime_type': 'image/png', 'keep_file': bool, 'width': int, 'height': int, 'panels': int}.
    """
    if not panels:
        return None

    decoded = []
    try:
        for panel in panels:
            w, h, rgb = Na__ContactSheet__ReadPngRgb(panel['path'])
            decoded.append((panel.get('label', ''), w, h, rgb))
    finally:
        for panel in panels:
            p = panel.get('path')
            if p and not panel.get('keep_source') and os.path.isfile(p):
                try:
                    os.remove(p)
                except OSError:
                    pass

    cols = max(1, min(int(columns or 3), len(decoded)))
    rows = (len(decoded) + cols - 1) // cols
    if cell_size and len(cell_size) == 2 and cell_size[0] > 0 and cell_size[1] > 0:
        cell_w, cell_h = int(cell_size[0]), int(cell_size[1])
    else:
        cell_w = max(item[1] for item in decoded)
        cell_h = max(item[2] for item in decoded)
    slot_w = cell_w + 2
    slot_h = cell_h + NA_LABEL_H + 2

    total_w = NA_PAD_PX + cols * (slot_w + NA_PAD_PX)
    total_h = NA_PAD_PX + rows * (slot_h + NA_PAD_PX)
    canvas = bytearray(NA_BG_RGB) * (total_w * total_h)

    for idx, (label, pw, ph, rgb) in enumerate(decoded):
        if pw != cell_w or ph != cell_h:
            if pw > cell_w or ph > cell_h or (cell_size is not None):
                pw, ph, rgb = Na__ContactSheet__FitRgb(pw, ph, rgb, cell_w, cell_h)
        r = idx // cols
        c = idx % cols
        sx = NA_PAD_PX + c * (slot_w + NA_PAD_PX)
        sy = NA_PAD_PX + r * (slot_h + NA_PAD_PX)

        # Panel border and header strip
        na_fill_rect(canvas, total_w, total_h, sx, sy, slot_w, slot_h, NA_BORDER_RGB)
        na_fill_rect(canvas, total_w, total_h, sx + 1, sy + 1, cell_w, NA_LABEL_H, NA_HDR_RGB)
        max_chars = max(4, (cell_w - 16) // 12)
        na_draw_text(canvas, total_w, total_h, sx + 8, sy + 6, str(label).upper()[:max_chars], NA_HDR_TXT_RGB, scale=2)

        # Fill cell background and blit RGB panel pixels centered
        na_fill_rect(canvas, total_w, total_h, sx + 1, sy + 1 + NA_LABEL_H, cell_w, cell_h, NA_BG_RGB)
        ox = sx + 1 + (cell_w - pw) // 2
        oy = sy + 1 + NA_LABEL_H + (cell_h - ph) // 2
        row_bytes = pw * 3
        for y in range(ph):
            dst_off = ((oy + y) * total_w + ox) * 3
            src_off = y * row_bytes
            canvas[dst_off:dst_off + row_bytes] = rgb[src_off:src_off + row_bytes]

    keep_file = bool(output_path)
    if output_path:
        dest = os.path.abspath(output_path)
        parent = os.path.dirname(dest)
        if parent and not os.path.isdir(parent):
            os.makedirs(parent, exist_ok=True)
    else:
        fd, dest = tempfile.mkstemp(prefix='na_turnaround_', suffix='.png')
        os.close(fd)

    Na__ContactSheet__WritePngRgb(dest, total_w, total_h, canvas)
    return {
        'image_file': dest,
        'mime_type': 'image/png',
        'keep_file': keep_file,
        'width': total_w,
        'height': total_h,
        'panels': len(decoded),
        'columns': cols,
        'rows': rows
    }


def Na__ContactSheet__FitRgb(sw, sh, rgb, max_w, max_h):
    """Aspect-preserving pure-Python resize into <= (max_w, max_h) using 2x2 supersampled box taps."""
    if sw <= 0 or sh <= 0 or (sw == max_w and sh == max_h):
        return sw, sh, rgb
    scale = min(float(max_w) / float(sw), float(max_h) / float(sh))
    dw = max(1, min(max_w, int(round(sw * scale))))
    dh = max(1, min(max_h, int(round(sh * scale))))
    out = bytearray(dw * dh * 3)
    src_stride = sw * 3
    use_box = (sw >= dw * 2) or (sh >= dh * 2)

    if use_box:
        x0_map = [min(sw - 1, int((x + 0.25) * sw / dw)) * 3 for x in range(dw)]
        x1_map = [min(sw - 1, int((x + 0.75) * sw / dw)) * 3 for x in range(dw)]
        for y in range(dh):
            r0 = min(sh - 1, int((y + 0.25) * sh / dh)) * src_stride
            r1 = min(sh - 1, int((y + 0.75) * sh / dh)) * src_stride
            dst = y * dw * 3
            for x in range(dw):
                a0 = r0 + x0_map[x]; a1 = r0 + x1_map[x]
                b0 = r1 + x0_map[x]; b1 = r1 + x1_map[x]
                out[dst]     = (rgb[a0]     + rgb[a1]     + rgb[b0]     + rgb[b1]) >> 2
                out[dst + 1] = (rgb[a0 + 1] + rgb[a1 + 1] + rgb[b0 + 1] + rgb[b1 + 1]) >> 2
                out[dst + 2] = (rgb[a0 + 2] + rgb[a1 + 2] + rgb[b0 + 2] + rgb[b1 + 2]) >> 2
                dst += 3
    else:
        x_map = [min(sw - 1, int((x + 0.5) * sw / dw)) * 3 for x in range(dw)]
        for y in range(dh):
            row_off = min(sh - 1, int((y + 0.5) * sh / dh)) * src_stride
            dst = y * dw * 3
            for x in range(dw):
                src = row_off + x_map[x]
                out[dst] = rgb[src]; out[dst + 1] = rgb[src + 1]; out[dst + 2] = rgb[src + 2]
                dst += 3
    return dw, dh, out

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Pure Stdlib PNG Decoder & Encoder (8-bit RGB/RGBA/Gray/Palette)
# -----------------------------------------------------------------------------

def Na__ContactSheet__ReadPngRgb(path):
    """Decode an 8-bit non-interlaced PNG into (width, height, rgb_bytearray)."""
    with open(path, 'rb') as fh:
        data = fh.read()
    if len(data) < 33 or data[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError('Not a valid PNG file: %s' % path)

    pos = 8
    width = height = bit_depth = color_type = interlace = 0
    palette = None
    idat_parts = []
    while pos + 8 <= len(data):
        length, ctype = struct.unpack('>I4s', data[pos:pos + 8])
        chunk = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if ctype == b'IHDR':
            width, height, bit_depth, color_type, _comp, _filt, interlace = struct.unpack('>IIBBBBB', chunk)
        elif ctype == b'PLTE':
            palette = chunk
        elif ctype == b'IDAT':
            idat_parts.append(chunk)
        elif ctype == b'IEND':
            break

    if bit_depth != 8 or interlace != 0:
        raise ValueError('Unsupported PNG format (bit_depth=%d, interlace=%d)' % (bit_depth, interlace))

    channels_by_type = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}
    if color_type not in channels_by_type:
        raise ValueError('Unsupported PNG color_type=%d' % color_type)
    bpp = channels_by_type[color_type]
    stride = width * bpp

    raw = zlib.decompress(b''.join(idat_parts))
    prev = bytearray(stride)
    rgb = bytearray(width * height * 3)
    in_pos = 0

    for y in range(height):
        ftype = raw[in_pos]
        in_pos += 1
        row = bytearray(raw[in_pos:in_pos + stride])
        in_pos += stride
        if ftype == 1:  # Sub
            for i in range(bpp, stride):
                row[i] = (row[i] + row[i - bpp]) & 0xFF
        elif ftype == 2:  # Up
            for i in range(stride):
                row[i] = (row[i] + prev[i]) & 0xFF
        elif ftype == 3:  # Average
            for i in range(stride):
                left = row[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:  # Paeth
            for i in range(stride):
                a = row[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                p = a + b - c
                pa = abs(p - a)
                pb = abs(p - b)
                pc = abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                row[i] = (row[i] + pr) & 0xFF
        elif ftype != 0:
            raise ValueError('Unsupported PNG filter=%d' % ftype)
        prev = row

        out_base = y * width * 3
        if color_type == 2:  # RGB
            rgb[out_base:out_base + width * 3] = row
        elif color_type == 6:  # RGBA -> composite over white
            for x in range(width):
                s = x * 4
                d = out_base + x * 3
                a = row[s + 3]
                if a == 255:
                    rgb[d] = row[s]
                    rgb[d + 1] = row[s + 1]
                    rgb[d + 2] = row[s + 2]
                else:
                    inv = 255 - a
                    rgb[d] = (row[s] * a + 255 * inv) // 255
                    rgb[d + 1] = (row[s + 1] * a + 255 * inv) // 255
                    rgb[d + 2] = (row[s + 2] * a + 255 * inv) // 255
        elif color_type == 0:  # Grayscale
            for x in range(width):
                v = row[x]
                d = out_base + x * 3
                rgb[d] = v; rgb[d + 1] = v; rgb[d + 2] = v
        elif color_type == 4:  # Grayscale + Alpha
            for x in range(width):
                v = row[x * 2]
                a = row[x * 2 + 1]
                g = (v * a + 255 * (255 - a)) // 255
                d = out_base + x * 3
                rgb[d] = g; rgb[d + 1] = g; rgb[d + 2] = g
        elif color_type == 3 and palette:  # Indexed palette
            for x in range(width):
                pidx = row[x] * 3
                d = out_base + x * 3
                rgb[d:d + 3] = palette[pidx:pidx + 3]

    return width, height, rgb


def Na__ContactSheet__WritePngRgb(path, width, height, rgb):
    raw_rows = bytearray()
    stride = width * 3
    for y in range(height):
        raw_rows.append(0)
        start = y * stride
        raw_rows.extend(rgb[start:start + stride])
    compressed = zlib.compress(bytes(raw_rows), 6)

    def chunk(ctype, payload):
        crc = zlib.crc32(ctype + payload) & 0xFFFFFFFF
        return struct.pack('>I', len(payload)) + ctype + payload + struct.pack('>I', crc)

    ihdr = struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)
    png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', ihdr) + chunk(b'IDAT', compressed) + chunk(b'IEND', b'')
    with open(path, 'wb') as fh:
        fh.write(png)


def na_fill_rect(buf, w, h, rx, ry, rw, rh, rgb):
    x0 = max(0, rx); y0 = max(0, ry)
    x1 = min(w, rx + rw); y1 = min(h, ry + rh)
    if x0 >= x1 or y0 >= y1:
        return
    row_bytes = bytes(rgb) * (x1 - x0)
    for y in range(y0, y1):
        off = (y * w + x0) * 3
        buf[off:off + len(row_bytes)] = row_bytes


def na_draw_text(buf, w, h, x, y, text, rgb, scale=1):
    cx = x
    for ch in text:
        glyph = NA_FONT_5X7.get(ch, NA_FONT_5X7[' '])
        for row_i, bits in enumerate(glyph):
            for col_i in range(5):
                if bits & (1 << (4 - col_i)):
                    na_fill_rect(buf, w, h, cx + col_i * scale, y + row_i * scale, scale, scale, rgb)
        cx += 6 * scale

# endregion -------------------------------------------------------------------

# =============================================================================
# END OF FILE
# =============================================================================
