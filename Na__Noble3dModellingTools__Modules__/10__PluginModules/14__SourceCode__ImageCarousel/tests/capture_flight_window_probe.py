"""List a process's windows (top-level and children) with class, title and screen rect, as JSON.

Usage: python capture_flight_window_probe.py --pid 1234 [--children]
"""
import argparse
import ctypes
import json
from ctypes import wintypes

user32 = ctypes.windll.user32
ctypes.windll.shcore.SetProcessDpiAwareness(2)          # Per-monitor: rects in physical pixels

EnumProc = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)


def info(hwnd):
    cls = ctypes.create_unicode_buffer(256)
    user32.GetClassNameW(hwnd, cls, 256)
    title = ctypes.create_unicode_buffer(256)
    user32.GetWindowTextW(hwnd, title, 256)
    rect = wintypes.RECT()
    user32.GetWindowRect(hwnd, ctypes.byref(rect))
    crect = wintypes.RECT()
    user32.GetClientRect(hwnd, ctypes.byref(crect))
    return {
        "hwnd": hwnd,
        "class": cls.value,
        "title": title.value,
        "rect": [rect.left, rect.top, rect.right, rect.bottom],
        "size": [rect.right - rect.left, rect.bottom - rect.top],
        "client": [crect.right, crect.bottom],
        "visible": bool(user32.IsWindowVisible(hwnd)),
        "dpi": user32.GetDpiForWindow(hwnd),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pid", type=int, required=True)
    ap.add_argument("--children", action="store_true")
    ap.add_argument("--min", type=int, default=0, help="skip windows smaller than this in either direction")
    args = ap.parse_args()

    tops = []

    def on_top(hwnd, _):
        pid = wintypes.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
        if pid.value == args.pid and user32.IsWindowVisible(hwnd):
            tops.append(hwnd)
        return True

    user32.EnumWindows(EnumProc(on_top), 0)
    out = []
    for top in tops:
        item = info(top)
        if args.children:
            kids = []

            def on_kid(hwnd, _):
                k = info(hwnd)
                if k["visible"] and min(k["size"]) >= args.min:
                    k["parent"] = user32.GetParent(hwnd)
                    kids.append(k)
                return True

            user32.EnumChildWindows(top, EnumProc(on_kid), 0)
            item["children"] = kids
        out.append(item)
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main()
