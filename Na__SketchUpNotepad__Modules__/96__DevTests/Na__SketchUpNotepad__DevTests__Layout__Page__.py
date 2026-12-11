# =============================================================================
# NA SKETCHUP NOTEPAD - DEV TESTS - LAYOUT PAGE TESTS (HEADLESS EDGE)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__DevTests__Layout__Page__.py
# AUTHOR     : Noble Architecture
# PURPOSE    : Proves the 1.0.8 look on the real page in headless Microsoft
#              Edge, with every real system file and the stubs (?devtest=1)
# CREATED    : 11-Dec-2026
#
# DESCRIPTION:
# - Adam, 11-Dec-2026, "STYLE UPGRADES": the View & Share bar "to the bottom so
#   its like a footer"; "much more modern feeling buttons with SVGs and a breif
#   text like my other tool here" (the Image Viewer); "remove "Notepad" title and
#   just call the tab notepad"; "remove the brwn colour scehem frome the buttons
#   use it only for active tab"; "add graphics to tabs too".
# - Checks the header, the tabs, the taupe, the tiles and where every tab's bar
#   sits, at Adam's window size and at its narrowest.
# - Never touches SketchUp or the clipboard: Windows' clipboard counter is read
#   (a number only) before and after, and must not move.
#
# RUN:  python Na__SketchUpNotepad__DevTests__Layout__Page__.py [screenshot folder] [page url]
#       Exit code 1 on any failure.
#
# =============================================================================

import ctypes
import sys
import tempfile
from pathlib import Path

from playwright.sync_api import sync_playwright

MODULES = Path(__file__).resolve().parents[1]
SHOTS   = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(tempfile.gettempdir()) / "Na__SketchUpNotepad__LayoutShots"
PAGE    = sys.argv[2] if len(sys.argv) > 2 else (MODULES / "Na__SketchUpNotepad__UiLayout__.html").as_uri() + "?devtest=1"
RESULTS = []
TAUPE   = 'rgb(120, 115, 105)'


def check(label, ok, extra=None):
    RESULTS.append((label, bool(ok), extra))
    print(("PASS " if ok else "FAIL ") + label + ("" if ok or extra is None else "  -> " + str(extra)[:300]))


def ev(page, script):
    return page.evaluate(script)


def clipboard_counter():
    try:
        return ctypes.windll.user32.GetClipboardSequenceNumber()
    except Exception:
        return None


BOX = "(s) => { const e = document.querySelector(s); if (!e) return null; const r = e.getBoundingClientRect(); return { l : r.left, t : r.top, r : r.right, b : r.bottom, w : r.width, h : r.height }; }"

TILES = """(sel) => Array.from(document.querySelectorAll(sel)).filter(b => b.offsetParent).map(b => {
    const i = b.querySelector('img.na-notepad__button-icon'); const r = b.getBoundingClientRect(); const cs = getComputedStyle(b);
    return { id : b.id || b.getAttribute('data-na-images-action'), word : (b.querySelector('.na-notepad__button-label') || {}).textContent,
             name : b.getAttribute('aria-label'), tile : b.classList.contains('na-notepad__button--tile'), h : Math.round(r.height),
             bg : cs.backgroundColor, src : i ? i.getAttribute('src').split('/').pop() : '', loaded : !!(i && i.complete && i.naturalWidth > 0),
             iw : i ? i.getBoundingClientRect().width : 0, top : Math.round(r.top) }; })"""


def taupe_buttons(page):
    return ev(page, "Array.from(document.querySelectorAll('button')).filter(b => b.offsetParent && !b.classList.contains('na-notepad__tab--active') && "
                    "[getComputedStyle(b).backgroundColor, getComputedStyle(b).borderColor, getComputedStyle(b).color].includes('" + TAUPE + "')).map(b => b.id || b.className)")


def run(page):
    page.add_init_script("window.__naErrors = []; window.addEventListener('error', e => window.__naErrors.push(String(e.message)));")
    page.goto(PAGE)
    page.wait_for_function("document.documentElement.getAttribute('data-na-boot') === 'ready'", timeout=20000)
    page.wait_for_timeout(600)
    SHOTS.mkdir(parents=True, exist_ok=True)

    # 1. The header: no title, three tabs with icons, the taupe on the open one only -----------------------------
    h = ev(page, """(() => { const tabs = Array.from(document.querySelectorAll('.na-notepad__tab'));
        return { title : !!document.querySelector('.na-notepad__title'), heading : Array.from(document.querySelectorAll('header h1, header h2')).map(e => e.textContent),
                 words : tabs.map(t => t.querySelector('.na-notepad__tab-label').textContent),
                 icons : tabs.map(t => { const i = t.querySelector('img.na-notepad__tab-icon'); return i ? [i.getAttribute('src').split('/').pop(), i.complete && i.naturalWidth > 0, i.getBoundingClientRect().width] : null; }),
                 bgs : tabs.map(t => getComputedStyle(t).backgroundColor), activeIcon : getComputedStyle(document.querySelector('.na-notepad__tab--active .na-notepad__tab-icon')).filter,
                 firstLeft : tabs[0].getBoundingClientRect().left, logo : !!document.querySelector('.na-notepad__logo') }; })()""")
    check("1.1 no Notepad title in the header", not h['title'] and not h['heading'], h)
    check('1.2 the tabs read Notepad, Images, View & Share', h['words'] == ['Notepad', 'Images', 'View & Share'], h['words'])
    check('1.3 each tab wears its own icon, loaded, at 18 px', [i[0] for i in h['icons']] == ['Na__SketchUpNotepad__Icon__TabNotepad__.svg', 'Na__SketchUpNotepad__Icon__TabImages__.svg', 'Na__SketchUpNotepad__Icon__TabShare__.svg']
          and all(i[1] and i[2] == 18 for i in h['icons']), h['icons'])
    check('1.4 the open tab is taupe, the others clear', h['bgs'] == [TAUPE, 'rgba(0, 0, 0, 0)', 'rgba(0, 0, 0, 0)'], h['bgs'])
    check("1.5 the open tab's icon is white on the taupe", 'invert(1)' in h['activeIcon'], h['activeIcon'])
    check('1.6 the tabs start at the left edge, the logo stays', h['firstLeft'] < 20 and h['logo'], h)

    # 2. The Notepad tab: tiles at the foot ------------------------------------------------------------------------
    t = ev(page, "(" + TILES + ")('#Na__Notepad__Toolbar__Notes button')")
    check('2.1 the Notes bar is four tiles: Camera, Objects, Fetch, Save', [b['word'] for b in t] == ['Camera', 'Objects', 'Fetch', 'Save'] and all(b['tile'] for b in t), t)
    check('2.2 every tile 46 px high, its 24 px icon loaded, no fill', all(b['h'] == 46 and b['iw'] == 24 and b['loaded'] and b['bg'] == 'rgba(0, 0, 0, 0)' for b in t), t)
    check('2.3 the tile icons are the 1.0.8 set', [b['src'] for b in t] == ['Na__SketchUpNotepad__Icon__Button%s__.svg' % n for n in ('Camera', 'Objects', 'FetchImage', 'Save')], [b['src'] for b in t])
    bar, editor, foot = ev(page, "(" + BOX + ")('#Na__Notepad__Toolbar__Notes')"), ev(page, "(" + BOX + ")('#Na__Notepad__Editor')"), ev(page, "(" + BOX + ")('.na-notepad__footer')")
    check('2.4 the bar sits under the note, over the footer', bar['t'] >= editor['b'] and 0 <= foot['t'] - bar['b'] <= 12, {'bar': bar, 'editor': editor, 'foot': foot})
    check('2.5 no button but the open tab is taupe', not taupe_buttons(page), taupe_buttons(page))
    page.hover('#Na__Notepad__Capture__CameraButton')
    page.wait_for_timeout(250)
    hv = ev(page, "getComputedStyle(document.getElementById('Na__Notepad__Capture__CameraButton')).backgroundColor")
    check('2.6 the pointer on a tile gives it a cool grey, not taupe', hv == 'rgb(238, 242, 246)', hv)
    page.mouse.move(5, 5)
    page.screenshot(path=str(SHOTS / "layout_notepad.png"))

    # 3. Images: the bar at the foot, the confirm strip over it, numbers as badges ------------------------------------
    ev(page, "Na__Notepad.Tabs.show('images')")
    page.wait_for_timeout(500)
    t = ev(page, "(" + TILES + ")('.Na__Notepad__Images__Bar button')")
    check('3.1 the Images bar is four tiles: Select All, Copy, Insert, Remove Unused', [b['word'] for b in t] == ['Select All', 'Copy', 'Insert', 'Remove Unused']
          and all(b['tile'] and b['h'] == 46 and b['loaded'] for b in t), t)
    bar, grid, foot = ev(page, "(" + BOX + ")('.Na__Notepad__Images__Bar')"), ev(page, "(" + BOX + ")('.Na__Notepad__Images__Grid')"), ev(page, "(" + BOX + ")('.na-notepad__footer')")
    check('3.2 with two pictures the bar is pushed to the foot, under the grid', bar['t'] > grid['b'] and 0 <= foot['t'] - bar['b'] <= 12, {'bar': bar, 'grid': grid, 'foot': foot})
    badge = ev(page, "(() => { const c = document.querySelector('[data-na-images-action=\"remove\"] .na-notepad__button-count'); return [c.hidden, c.textContent]; })()")
    check('3.3 Remove Unused carries its number as a badge', badge == [False, '1'], badge)
    ev(page, "document.querySelector('[data-na-images-action=\"remove\"]').click()")
    page.wait_for_timeout(150)
    strip = ev(page, "(" + BOX + ")('.Na__Notepad__Images__Confirm')")
    bar = ev(page, "(" + BOX + ")('.Na__Notepad__Images__Bar')")
    check('3.4 the remove confirm opens just over the bar', strip and strip['h'] > 0 and 0 <= bar['t'] - strip['b'] <= 12, {'strip': strip, 'bar': bar})
    cb = ev(page, """(() => { const s = (a) => getComputedStyle(document.querySelector('[data-na-images-action="' + a + '"]'));
        return { cancel : [s('remove-no').backgroundColor, s('remove-no').color], remove : [s('remove-yes').backgroundColor, s('remove-yes').color] }; })()""")
    check("3.4b the confirm's plain buttons: Cancel white with navy words, Remove red words, no taupe", cb['cancel'] == ['rgb(255, 255, 255)', 'rgb(23, 43, 58)']
          and cb['remove'] == ['rgb(255, 255, 255)', 'rgb(163, 59, 43)'] and not taupe_buttons(page), {'colours': cb, 'taupe': taupe_buttons(page)})
    page.screenshot(path=str(SHOTS / "layout_images_confirm.png"))
    ev(page, "document.querySelector('[data-na-images-action=\"remove-no\"]').click()")
    ev(page, "(() => { const g = document.querySelector('.Na__Notepad__Images__Grid'); for (let i = 0; i < 14; i++) g.appendChild(g.firstElementChild.cloneNode(true)); })()")
    page.wait_for_timeout(150)
    tall = ev(page, """(() => { const p = document.getElementById('Na__Notepad__Panel__Images'); p.scrollTop = 0; const a = document.querySelector('.Na__Notepad__Images__Bar').getBoundingClientRect().bottom;
        p.scrollTop = p.scrollHeight; const b = document.querySelector('.Na__Notepad__Images__Bar').getBoundingClientRect().bottom;
        return { scrolls : p.scrollHeight > p.clientHeight + 50, panelBottom : p.getBoundingClientRect().bottom, top : a, end : b }; })()""")
    check('3.5 with many pictures the grid scrolls and the bar stays at the foot', tall['scrolls'] and abs(tall['top'] - tall['panelBottom']) <= 2 and abs(tall['end'] - tall['panelBottom']) <= 2, tall)
    check('3.6 no button but the open tab is taupe', not taupe_buttons(page), taupe_buttons(page))

    # 4. View & Share: the bar under the view, like a footer -----------------------------------------------------------
    ev(page, "Na__Notepad.Tabs.show('share')")
    page.wait_for_timeout(700)
    t = ev(page, "(" + TILES + ")('#Na__Notepad__Share__Bar button')")
    check('4.1 the share bar is two tiles: Copy All, Bake PDF', [b['word'] for b in t] == ['Copy All', 'Bake PDF'] and [b['name'] for b in t] == ['Copy All', 'Bake to PDF']
          and all(b['tile'] and b['h'] == 46 and b['loaded'] for b in t), t)
    bar, view, foot = ev(page, "(" + BOX + ")('#Na__Notepad__Share__Bar')"), ev(page, "(" + BOX + ")('#Na__Notepad__Share__View')"), ev(page, "(" + BOX + ")('.na-notepad__footer')")
    check('4.2 the bar is under the view and over the footer', bar['t'] >= view['b'] and 0 <= foot['t'] - bar['b'] <= 12, {'bar': bar, 'view': view, 'foot': foot})
    check('4.3 no button but the open tab is taupe', not taupe_buttons(page), taupe_buttons(page))
    page.screenshot(path=str(SHOTS / "layout_share.png"))

    # 5. Narrow: every bar on one row at 380 px, the dialog's minimum ----------------------------------------
    page.set_viewport_size({"width": 380, "height": 820})
    page.wait_for_timeout(200)
    rows = {}
    for tab, sel in (('notes', '#Na__Notepad__Toolbar__Notes button'), ('images', '.Na__Notepad__Images__Bar button'), ('share', '#Na__Notepad__Share__Bar button')):
        ev(page, "Na__Notepad.Tabs.show('%s')" % tab)
        page.wait_for_timeout(250)
        rows[tab] = sorted({b['top'] for b in ev(page, "(" + TILES + ")('" + sel + "')")})
    tabs_row = ev(page, "Array.from(new Set(Array.from(document.querySelectorAll('.na-notepad__tab')).map(t => Math.round(t.getBoundingClientRect().top))))")
    check('5.1 at 380 px, the dialog minimum, every bar keeps its tiles on one row', all(len(v) == 1 for v in rows.values()), rows)
    check('5.2 and the three tabs on one row', len(tabs_row) == 1, tabs_row)
    page.screenshot(path=str(SHOTS / "layout_narrow_share.png"))
    errors = ev(page, "window.__naErrors")
    check('6.1 no page errors', not errors, errors)


def main():
    counter = clipboard_counter()
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)
        page = browser.new_page(viewport={"width": 535, "height": 820})
        try:
            run(page)
        finally:
            browser.close()
    after = clipboard_counter()
    check("7.1 Adam's clipboard untouched (Windows' counter did not move)", counter == after, {"before": counter, "after": after})
    failed = [r for r in RESULTS if not r[1]]
    print("%d passed, %d failed" % (len(RESULTS) - len(failed), len(failed)))
    print("screenshots: " + str(SHOTS))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
