# =============================================================================
# NA SKETCHUP MCP - PYTHON SERVER - CAD RED-OVER-BLUE A/B PNG OVERLAY
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Server__CadOverlay__.py
# PURPOSE    : Pure Python stdlib PNG rasteriser for cad_fidelity_audit:
#              draws projected blue CAD segments underneath red live-model
#              segments (overlay or stacked A/B panels) with zero SketchUp
#              viewport/tag mutation and zero external library dependencies.
# CREATED    : 01-Dec-2026 (1.0.49)
#
# =============================================================================

import os
import struct
import tempfile
import zlib


NA_BG_RGB    = (255, 255, 255)
NA_CAD_RGB   = (32, 102, 212)   # crisp architectural CAD blue underneath
NA_MODEL_RGB = (220, 38, 38)    # live model red on top
NA_GRID_RGB  = (232, 236, 240)
NA_AXIS_RGB  = (170, 178, 188)


# -----------------------------------------------------------------------------
# REGION | Public Overlay Renderer
# -----------------------------------------------------------------------------

def Na__CadOverlay__Render(ab_data, output_path=None, mode='overlay', width_px=1600):
    """Render Red-over-Blue CAD A/B PNG from projected 2D segments.

    ab_data: {'plane': 'y', 'title': '...', 'cad': [[u0,v0,u1,v1], ...], 'model': [...]}
    mode: 'overlay' (red model on top of blue CAD) or 'stacked' (model top, CAD bottom).
    Returns {'image_file': path, 'mime_type': 'image/png', 'keep_file': bool, 'width': w, 'height': h}.
    """
    cad_segs = ab_data.get('cad') or []
    mod_segs = ab_data.get('model') or []
    all_segs = cad_segs + mod_segs
    if not all_segs:
        return None

    us = [c for s in all_segs for c in (s[0], s[2])]
    vs = [c for s in all_segs for c in (s[1], s[3])]
    u_min, u_max = min(us), max(us)
    v_min, v_max = min(vs), max(vs)
    span_u = max(u_max - u_min, 10.0)
    span_v = max(v_max - v_min, 10.0)

    pad = 40
    bar_h = 24
    w = max(320, min(int(width_px), 4000))
    usable_w = max(w - 2 * pad, 100)
    scale = usable_w / span_u
    panel_h = max(160, min(int(round(span_v * scale)) + 2 * pad, 2400))
    # Re-fit scale if height was capped
    scale = min(usable_w / span_u, max(panel_h - 2 * pad, 80) / span_v)

    stacked = (str(mode).lower() == 'stacked')
    gap = 16 if stacked else 0
    total_h = bar_h + panel_h * (2 if stacked else 1) + gap

    buf = bytearray(NA_BG_RGB) * (w * total_h)

    # Top colour key bar: left red swatch (Model), right blue swatch (CAD)
    na_fill_rect(buf, w, total_h, 0, 0, w, bar_h, (245, 247, 250))
    na_fill_rect(buf, w, total_h, 0, bar_h - 1, w, 1, NA_AXIS_RGB)
    na_fill_rect(buf, w, total_h, 16, 6, 36, 12, NA_MODEL_RGB)
    na_fill_rect(buf, w, total_h, 68, 6, 36, 12, NA_CAD_RGB)

    def draw_panel(segs_list, y_offset, colour, thickness):
        ox = pad + int(round((usable_w - span_u * scale) * 0.5))
        oy = y_offset + panel_h - pad
        # Panel border
        na_draw_rect_outline(buf, w, total_h, pad // 2, y_offset + pad // 2, w - pad, panel_h - pad, NA_GRID_RGB)
        for seg in segs_list:
            x0 = ox + int(round((seg[0] - u_min) * scale))
            y0 = oy - int(round((seg[1] - v_min) * scale))
            x1 = ox + int(round((seg[2] - u_min) * scale))
            y1 = oy - int(round((seg[3] - v_min) * scale))
            na_draw_line(buf, w, total_h, x0, y0, x1, y1, colour, thickness)

    if stacked:
        # Panel A (top): Model (red); Panel B (bottom): CAD (blue)
        draw_panel(mod_segs, bar_h, NA_MODEL_RGB, 2)
        na_fill_rect(buf, w, total_h, 0, bar_h + panel_h + gap // 2, w, 2, NA_AXIS_RGB)
        draw_panel(cad_segs, bar_h + panel_h + gap, NA_CAD_RGB, 2)
    else:
        # Overlay: CAD blue drawn first underneath, Model red drawn on top
        draw_panel(cad_segs, bar_h, NA_CAD_RGB, 2)
        draw_panel(mod_segs, bar_h, NA_MODEL_RGB, 1)

    keep_file = bool(output_path)
    if output_path:
        dest = os.path.abspath(output_path)
        parent = os.path.dirname(dest)
        if parent and not os.path.isdir(parent):
            os.makedirs(parent, exist_ok=True)
    else:
        fd, dest = tempfile.mkstemp(prefix='na_cad_ab_', suffix='.png')
        os.close(fd)

    na_write_png(dest, w, total_h, buf)
    return {
        'image_file': dest,
        'mime_type': 'image/png',
        'keep_file': keep_file,
        'width': w,
        'height': total_h,
        'mode': 'stacked' if stacked else 'overlay',
        'cad_segments': len(cad_segs),
        'model_segments': len(mod_segs)
    }

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Pure Stdlib Raster & PNG Primitives
# -----------------------------------------------------------------------------

def na_set_px(buf, w, h, x, y, rgb):
    if 0 <= x < w and 0 <= y < h:
        idx = (y * w + x) * 3
        buf[idx] = rgb[0]
        buf[idx + 1] = rgb[1]
        buf[idx + 2] = rgb[2]


def na_fill_rect(buf, w, h, x0, y0, rw, rh, rgb):
    r, g, b = rgb
    x_start = max(0, x0)
    x_end = min(w, x0 + rw)
    if x_start >= x_end:
        return
    row_bytes = bytes((r, g, b)) * (x_end - x_start)
    for y in range(max(0, y0), min(h, y0 + rh)):
        start = (y * w + x_start) * 3
        buf[start:start + len(row_bytes)] = row_bytes


def na_draw_rect_outline(buf, w, h, x0, y0, rw, rh, rgb):
    na_fill_rect(buf, w, h, x0, y0, rw, 1, rgb)
    na_fill_rect(buf, w, h, x0, y0 + rh - 1, rw, 1, rgb)
    na_fill_rect(buf, w, h, x0, y0, 1, rh, rgb)
    na_fill_rect(buf, w, h, x0 + rw - 1, y0, 1, rh, rgb)


def na_draw_line(buf, w, h, x0, y0, x1, y1, rgb, thickness=1):
    dx = abs(x1 - x0)
    dy = -abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx + dy
    while True:
        na_set_px(buf, w, h, x0, y0, rgb)
        if thickness >= 2:
            na_set_px(buf, w, h, x0 + 1, y0, rgb)
            na_set_px(buf, w, h, x0, y0 + 1, rgb)
        if x0 == x1 and y0 == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def na_png_chunk(tag, data):
    return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag + data) & 0xFFFFFFFF)


def na_write_png(path, w, h, rgb_buf):
    stride = w * 3
    raw = bytearray((stride + 1) * h)
    mv = memoryview(rgb_buf)
    for y in range(h):
        dst = y * (stride + 1)
        raw[dst] = 0  # filter type 0 (None)
        raw[dst + 1:dst + 1 + stride] = mv[y * stride:(y + 1) * stride]
    ihdr = struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)
    png = b'\x89PNG\r\n\x1a\n' + na_png_chunk(b'IHDR', ihdr) + na_png_chunk(b'IDAT', zlib.compress(bytes(raw), 6)) + na_png_chunk(b'IEND', b'')
    with open(path, 'wb') as handle:
        handle.write(png)

# endregion -------------------------------------------------------------------

# =============================================================================
# END OF FILE
# =============================================================================
