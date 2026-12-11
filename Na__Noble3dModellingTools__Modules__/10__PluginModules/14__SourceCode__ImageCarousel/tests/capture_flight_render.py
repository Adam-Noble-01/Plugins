"""Draw the capture animation's frames onto contact sheets, with no SketchUp.

python tests/capture_flight_render.py [folder for the sheets]

Reads tests/out/capture_flight_frames.json (written by capture_flight.rb.test:
the timeline's own primitives for an armed frame and 24 steps of each flight)
and paints every frame with Pillow the way the overlay paints it with draw2d:
'image' is the captured picture, 'quad' a filled rectangle, 'lines' pairs of
points. Where the native card flies, it is drawn at the timeline's own centre
and strength, so the whole relay is on the sheet. The blue outline is the
viewport; the dashed box is where the Image Viewer's canvas is.
One PNG per flight: capture_flight_sheet__<flight>.png. Needs Pillow.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
OUT = HERE / 'out'
SCALE = 0.25                                                                # Sheet pixels per viewport pixel
COLUMNS = 5


def picture(w, h):
    """A stand-in for the captured view: sky, ground and a house."""
    img = Image.new('RGBA', (max(int(w), 2), max(int(h), 2)), (150, 190, 230, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([0, h * 0.62, w, h], fill=(96, 140, 70, 255))
    d.polygon([(w * 0.38, h * 0.52), (w * 0.62, h * 0.56), (w * 0.62, h * 0.8), (w * 0.38, h * 0.76)], fill=(170, 84, 56, 255))
    d.polygon([(w * 0.38, h * 0.52), (w * 0.44, h * 0.34), (w * 0.66, h * 0.4), (w * 0.62, h * 0.56)], fill=(200, 100, 46, 255))
    return img


def paint(frame, box, viewport, stage):
    left, top, right, bottom = box
    size = (int((right - left) * SCALE), int((bottom - top) * SCALE))
    img = Image.new('RGBA', size, (232, 235, 238, 255))

    def at(p):
        return ((p[0] - left) * SCALE, (p[1] - top) * SCALE)

    vw, vh = viewport
    scene = picture(vw * SCALE, vh * SCALE)
    img.alpha_composite(scene, (int(at((0, 0))[0]), int(at((0, 0))[1])))
    base = ImageDraw.Draw(img)
    base.rectangle([at((0, 0)), at((vw, vh))], outline=(0, 90, 200, 255), width=1)
    if stage:
        x0, y0 = at((stage[0], stage[1]))
        x1, y1 = at((stage[2], stage[3]))
        for i in range(int(x0), int(x1), 8):
            base.line([(i, y0), (i + 4, y0)], fill=(90, 100, 110, 255))
            base.line([(i, y1), (i + 4, y1)], fill=(90, 100, 110, 255))
        for j in range(int(y0), int(y1), 8):
            base.line([(x0, j), (x0, j + 4)], fill=(90, 100, 110, 255))
            base.line([(x1, j), (x1, j + 4)], fill=(90, 100, 110, 255))

    if frame['gl_active']:                                                  # The overlay only paints inside the viewport
        layer = Image.new('RGBA', size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for prim in frame['prims']:
            pts = [at(p) for p in prim['pts']]
            if prim['kind'] == 'image':
                x0, y0 = pts[0]
                x1, y1 = pts[2]
                if x1 - x0 >= 2 and y1 - y0 >= 2:
                    layer.alpha_composite(picture(x1 - x0, y1 - y0), (max(int(x0), 0), max(int(y0), 0)))
            elif prim['kind'] == 'quad':
                d.polygon(pts, fill=tuple(int(v) for v in prim['rgba']))
            elif prim['kind'] == 'lines':
                for a, b in zip(pts[0::2], pts[1::2]):
                    d.line([a, b], fill=tuple(int(v) for v in prim['rgba']), width=max(1, round(prim.get('width', 1) * SCALE * 2)))
        clip = Image.new('L', size, 0)
        ImageDraw.Draw(clip).rectangle([at((0, 0)), at((vw, vh))], fill=255)
        img.paste(Image.alpha_composite(img, layer), (0, 0), clip)

    card = frame.get('card')
    if frame.get('native') and card and frame['phase'] == 'flight':         # The native card: over everything, anywhere on the desktop
        cw, ch = frame['card_size']
        edge = frame['band'] + frame['line']
        w, h = (cw + 2 * edge) * SCALE, (ch + 2 * edge) * SCALE
        tile = Image.new('RGBA', (max(int(w), 2), max(int(h), 2)), tuple(frame['ink']) + (255,))
        ImageDraw.Draw(tile).rectangle([1, 1, tile.width - 2, tile.height - 2], fill=(255, 255, 255, 255))
        tile.alpha_composite(picture(cw * SCALE, ch * SCALE), (int(edge * SCALE), int(edge * SCALE)))
        tile.putalpha(int(255 * max(0.0, min(1.0, card['alpha']))))
        cx, cy = at(card['centre'])
        img.alpha_composite(tile, (max(int(cx - tile.width / 2), 0), max(int(cy - tile.height / 2), 0)))

    label = 'armed' if frame['t'] is None else '%.2fs %s' % (frame['t'], frame['phase'])
    ImageDraw.Draw(img).text((4, 2), label + ('' if frame['gl_active'] else ' (viewport idle)'), fill=(20, 30, 40, 255))
    return img


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else OUT
    data = json.loads((OUT / 'capture_flight_frames.json').read_text(encoding='utf-8'))
    viewport = data['viewport']
    for name, frames in data['flights'].items():
        xs, ys = [0.0, viewport[0]], [0.0, viewport[1]]
        target = None
        for frame in frames:
            if frame.get('card'):
                target = frame['card']['centre']
                xs.append(target[0])
                ys.append(target[1])
        cw, ch = frames[0]['card_size']
        box = (min(xs) - cw, min(ys) - ch, max(xs) + cw, max(ys) + ch)
        stage = None
        if frames[0].get('native') and target:
            stage = (target[0] - 520, target[1] - 360, target[0] + 520, target[1] + 360)
            box = (min(box[0], stage[0] - 20), min(box[1], stage[1] - 20), max(box[2], stage[2] + 20), max(box[3], stage[3] + 20))
        tiles = [paint(frame, box, viewport, stage) for frame in frames]
        rows = (len(tiles) + COLUMNS - 1) // COLUMNS
        tw, th = tiles[0].size
        sheet = Image.new('RGB', (COLUMNS * (tw + 6) + 6, rows * (th + 6) + 6), (255, 255, 255))
        for i, tile in enumerate(tiles):
            sheet.paste(tile.convert('RGB'), (6 + (i % COLUMNS) * (tw + 6), 6 + (i // COLUMNS) * (th + 6)))
        path = out / ('capture_flight_sheet__' + name + '.png')
        sheet.save(path)
        print(path)


if __name__ == '__main__':
    main()
