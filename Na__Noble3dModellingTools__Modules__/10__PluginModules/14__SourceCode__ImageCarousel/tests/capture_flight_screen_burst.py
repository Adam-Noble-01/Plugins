"""Grab a burst of frames of a screen rectangle (layered windows and GL included) and lay the
frames that changed on one contact sheet, so an agent can look at an animation.

Usage:
    python capture_flight_screen_burst.py --rect L,T,R,B --seconds 4 --fps 25 --out sheet.png [--tile 480] [--max 24]

The rectangle is in physical screen pixels of the virtual desktop (negative on a left monitor).
"""
import argparse
import ctypes
import time
from ctypes import wintypes

from PIL import Image, ImageChops, ImageDraw, ImageStat

user32 = ctypes.windll.user32
gdi32 = ctypes.windll.gdi32
ctypes.windll.shcore.SetProcessDpiAwareness(2)

SRCCOPY = 0x00CC0020
CAPTUREBLT = 0x40000000

for f, res, args in (
    (user32.GetDC, wintypes.HDC, [wintypes.HWND]),
    (user32.ReleaseDC, ctypes.c_int, [wintypes.HWND, wintypes.HDC]),
    (gdi32.CreateCompatibleDC, wintypes.HDC, [wintypes.HDC]),
    (gdi32.CreateCompatibleBitmap, wintypes.HBITMAP, [wintypes.HDC, ctypes.c_int, ctypes.c_int]),
    (gdi32.SelectObject, wintypes.HGDIOBJ, [wintypes.HDC, wintypes.HGDIOBJ]),
    (gdi32.DeleteObject, wintypes.BOOL, [wintypes.HGDIOBJ]),
    (gdi32.DeleteDC, wintypes.BOOL, [wintypes.HDC]),
    (gdi32.BitBlt, wintypes.BOOL, [wintypes.HDC] + [ctypes.c_int] * 4 + [wintypes.HDC, ctypes.c_int, ctypes.c_int, wintypes.DWORD]),
    (user32.PrintWindow, wintypes.BOOL, [wintypes.HWND, wintypes.HDC, wintypes.UINT]),
    (user32.GetWindowRect, wintypes.BOOL, [wintypes.HWND, ctypes.c_void_p]),
    (gdi32.GetDIBits, ctypes.c_int, [wintypes.HDC, wintypes.HBITMAP, wintypes.UINT, wintypes.UINT, ctypes.c_void_p, ctypes.c_void_p, wintypes.UINT]),
):
    f.restype = res
    f.argtypes = args


class BITMAPINFOHEADER(ctypes.Structure):
    _fields_ = [("biSize", wintypes.DWORD), ("biWidth", wintypes.LONG), ("biHeight", wintypes.LONG),
                ("biPlanes", wintypes.WORD), ("biBitCount", wintypes.WORD), ("biCompression", wintypes.DWORD),
                ("biSizeImage", wintypes.DWORD), ("biXPelsPerMeter", wintypes.LONG), ("biYPelsPerMeter", wintypes.LONG),
                ("biClrUsed", wintypes.DWORD), ("biClrImportant", wintypes.DWORD)]


class Grabber:
    def __init__(self, left, top, right, bottom, hwnd=None):
        self.hwnd = hwnd
        self.l, self.t, self.w, self.h = left, top, right - left, bottom - top
        self.screen = user32.GetDC(None)
        self.mem = gdi32.CreateCompatibleDC(self.screen)
        self.bmp = gdi32.CreateCompatibleBitmap(self.screen, self.w, self.h)
        self.old = gdi32.SelectObject(self.mem, self.bmp)
        self.bmi = BITMAPINFOHEADER(ctypes.sizeof(BITMAPINFOHEADER), self.w, -self.h, 1, 32, 0, 0, 0, 0, 0, 0)
        self.buf = ctypes.create_string_buffer(self.w * self.h * 4)

    def grab(self):
        if self.hwnd:
            user32.PrintWindow(self.hwnd, self.mem, 2)       # PW_RENDERFULLCONTENT: the window itself, even behind others
        else:
            gdi32.BitBlt(self.mem, 0, 0, self.w, self.h, self.screen, self.l, self.t, SRCCOPY | CAPTUREBLT)
        gdi32.SelectObject(self.mem, self.old)
        gdi32.GetDIBits(self.mem, self.bmp, 0, self.h, self.buf, ctypes.byref(self.bmi), 0)
        gdi32.SelectObject(self.mem, self.bmp)
        return Image.frombuffer("RGB", (self.w, self.h), self.buf, "raw", "BGRX", 0, 1).copy()

    def close(self):
        gdi32.SelectObject(self.mem, self.old)
        gdi32.DeleteObject(self.bmp)
        gdi32.DeleteDC(self.mem)
        user32.ReleaseDC(None, self.screen)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--rect", default=None)
    ap.add_argument("--hwnd", type=int, default=None, help="grab this window with PrintWindow instead of the screen (works behind other windows)")
    ap.add_argument("--seconds", type=float, default=4.0)
    ap.add_argument("--fps", type=float, default=25.0)
    ap.add_argument("--out", required=True)
    ap.add_argument("--tile", type=int, default=480, help="tile width on the sheet, px")
    ap.add_argument("--max", type=int, default=24, help="most tiles on the sheet")
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--threshold", type=float, default=0.15, help="mean difference (0-255) that counts as a change")
    ap.add_argument("--frames-dir", default=None, help="also save each kept frame here at full size")
    args = ap.parse_args()

    if args.hwnd:
        rc = wintypes.RECT()
        user32.GetWindowRect(args.hwnd, ctypes.byref(rc))
        l, t, r, b = 0, 0, rc.right - rc.left, rc.bottom - rc.top
    else:
        l, t, r, b = [int(v) for v in args.rect.split(",")]
    g = Grabber(l, t, r, b, args.hwnd)
    th = max(1, round(args.tile * (b - t) / (r - l)))
    frames = []
    start = time.perf_counter()
    nxt = start
    while True:
        now = time.perf_counter()
        if now - start > args.seconds:
            break
        if now < nxt:
            time.sleep(min(0.002, nxt - now))
            continue
        nxt += 1.0 / args.fps
        img = g.grab()
        frames.append((now - start, img.resize((args.tile, th), Image.BILINEAR), img if args.frames_dir else None))
    g.close()

    kept = []
    last = None
    for ts, small, full in frames:
        if last is None:
            kept.append((ts, small, full))
            last = small
            continue
        diff = ImageStat.Stat(ImageChops.difference(small, last)).mean
        if sum(diff) / 3 > args.threshold:
            kept.append((ts, small, full))
            last = small
    changed = len(kept)
    if len(kept) > args.max:                                  # Thin evenly, keep the first and last
        step = (len(kept) - 1) / (args.max - 1)
        kept = [kept[round(i * step)] for i in range(args.max)]

    cols = args.cols
    rows = (len(kept) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * args.tile + (cols + 1) * 6, rows * (th + 22) + 6), (40, 40, 40))
    d = ImageDraw.Draw(sheet)
    for i, (ts, small, full) in enumerate(kept):
        x = 6 + (i % cols) * (args.tile + 6)
        y = 6 + (i // cols) * (th + 22)
        sheet.paste(small, (x, y + 16))
        d.text((x + 2, y + 2), f"{ts * 1000:.0f} ms", fill=(255, 255, 255))
        if args.frames_dir and full is not None:
            import os
            os.makedirs(args.frames_dir, exist_ok=True)
            full.save(os.path.join(args.frames_dir, f"f{i:02d}_{ts * 1000:.0f}ms.png"))
    sheet.save(args.out)
    span = frames[-1][0] - frames[0][0] if len(frames) > 1 else 0
    print(f"grabbed {len(frames)} frames in {span:.2f} s ({len(frames) / span if span else 0:.1f} fps), "
          f"{changed} changed, {len(kept)} on the sheet: {args.out}")


if __name__ == "__main__":
    main()
