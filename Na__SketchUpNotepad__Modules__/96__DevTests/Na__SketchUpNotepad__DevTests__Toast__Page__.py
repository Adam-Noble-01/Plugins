# =============================================================================
# NA SKETCHUP NOTEPAD - DEV TESTS - TOAST PAGE TESTS (HEADLESS EDGE)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__DevTests__Toast__Page__.py
# AUTHOR     : Noble Architecture
# PURPOSE    : Proves the 1.0.8 toast on the real page in headless Microsoft
#              Edge, with every real system file and the stubs (?devtest=1)
# CREATED    : 11-Dec-2026
#
# DESCRIPTION:
# - Adam, 11-Dec-2026: "create a new toast that pops up reporing the success or
#   failure in the middle of the notepad and the element should animate in and
#   out attractrively and feel modern".
# - Bake to PDF and Copy All through the stub bridge, then Ruby-shaped answers
#   straight into Na__Notepad.Share.onStatus: the card in the middle, working
#   then its result in the same card, the words, the stay, hover, click, the
#   in and out motion (also with reduced motion reported), and the icon
#   animation starting again on every show.
# - Never touches SketchUp or the clipboard: Windows' clipboard counter is read
#   (a number only) before and after, and must not move.
#
# RUN:  python Na__SketchUpNotepad__DevTests__Toast__Page__.py [screenshot folder] [page url]
#       Exit code 1 on any failure.
#
# =============================================================================

import ctypes
import io
import json
import sys
import tempfile
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

MODULES = Path(__file__).resolve().parents[1]
SHOTS   = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(tempfile.gettempdir()) / "Na__SketchUpNotepad__ToastShots"
PAGE    = sys.argv[2] if len(sys.argv) > 2 else (MODULES / "Na__SketchUpNotepad__UiLayout__.html").as_uri() + "?devtest=1"
RESULTS = []
NOTE    = "FIX AWKWARD ROOF JUNCTION\nAdd a tile at this junction in the same style.\n\nCHIMNEY BREAST NEEDS KINK\nSee the photo."


def check(label, ok, extra=None):
    RESULTS.append((label, bool(ok), extra))
    print(("PASS " if ok else "FAIL ") + label + ("" if ok or extra is None else "  -> " + str(extra)[:300]))


def ev(page, script, arg=None):
    return page.evaluate(script, arg) if arg is not None else page.evaluate(script)


def clipboard_counter():
    try:
        return ctypes.windll.user32.GetClipboardSequenceNumber()
    except Exception:
        return None


def status(page, info):
    ev(page, "(i) => Na__Notepad.Share.onStatus(i)", info)


def card(page):
    return ev(page, """(() => { const cs = document.querySelectorAll('.na-toast:not(.na-toast--leaving)');
        const c = cs[cs.length - 1]; if (!c) return null;
        const r = c.getBoundingClientRect(); const icons = c.querySelectorAll('.na-toast__icon:not(.na-toast__icon--out)');
        const icon = icons[icons.length - 1];
        return { count : cs.length, cls : c.className, key : c.getAttribute('data-key'), role : c.getAttribute('role'),
                 title : c.querySelector('.na-toast__title').textContent, detail : c.querySelector('.na-toast__detail').textContent,
                 file : c.querySelector('.na-toast__file').textContent, fileHidden : c.querySelector('.na-toast__file').hidden,
                 cx : r.left + r.width / 2, cy : r.top + r.height / 2, w : r.width, vw : innerWidth, vh : innerHeight,
                 icon : icon ? icon.getAttribute('src') : '', iconKind : icon ? icon.getAttribute('data-kind') : '',
                 iconLoaded : !!(icon && icon.complete && icon.naturalWidth > 0),
                 titleColour : getComputedStyle(c.querySelector('.na-toast__title')).color,
                 anims : c.getAnimations().map(a => a.animationName) }; })()""")


def ink(png_bytes):
    """Share of the icon's pixels that are ink (dark or red), so a part-drawn icon counts less than a finished one."""
    img = Image.open(io.BytesIO(png_bytes)).convert("RGB")
    px = list(img.getdata())
    return sum(1 for r, g, b in px if min(r, g, b) < 170) / float(len(px))


def gone(page, timeout):
    page.wait_for_function("document.querySelectorAll('.na-toast').length === 0", timeout=timeout)


def mark(where):
    print('      [clipboard counter %s: %s]' % (where, clipboard_counter()))


def run(page):
    page.add_init_script("window.__naErrors = []; window.addEventListener('error', e => window.__naErrors.push(String(e.message))); window.addEventListener('unhandledrejection', e => window.__naErrors.push(String(e.reason)));")
    page.goto(PAGE)
    page.wait_for_function("document.documentElement.getAttribute('data-na-boot') === 'ready'", timeout=20000)
    page.wait_for_timeout(300)
    SHOTS.mkdir(parents=True, exist_ok=True)
    ev(page, "(t) => { Na__NotepadStub.switchModel('TOAST', t); Na__Notepad.Editor.receiveNotes({ text : t, modelToken : 'TOAST', modelTitle : 'Toast', force : true }); }", NOTE)
    page.wait_for_timeout(250)
    ev(page, "Na__Notepad.Tabs.show('share')")
    page.wait_for_timeout(300)

    # 1. Loaded ---------------------------------------------------------------
    r = ev(page, """(() => ({ api : !!(Na__Notepad.Toast && Na__Notepad.Toast.show && Na__Notepad.Toast.hide && Na__Notepad.Toast.current),
        failed : Na__Notepad.Boot.failed || [], barStatus : !!document.getElementById('Na__Notepad__Share__Status'),
        loaded : (Na__Notepad.Boot.loaded || []).filter(f => /Toast/.test(f)) }))()""")
    check('1.1 the toast script and style are loaded, nothing failed', r['api'] and not r['failed'] and len(r['loaded']) == 2, r)
    check("1.2 the share bar's long status line is gone", not r['barStatus'], r)

    mark('after load')
    # 2. Bake to PDF: working, then the result, in the same card ---------------
    ev(page, "document.getElementById('Na__Notepad__Share__BakePdf').click()")
    page.wait_for_timeout(40)
    w = card(page)
    check('2.1 pressing Bake to PDF shows a working card at once', w and 'na-toast--working' in w['cls'] and w['title'] == 'Baking the PDF' and w['iconKind'] == 'working', w)
    check('2.2 the card is in the middle of the Notepad', w and abs(w['cx'] - w['vw'] / 2) <= 2 and abs(w['cy'] - w['vh'] / 2) <= 30, w)
    ev(page, "window.__naCard = document.querySelector('.na-toast')")
    page.wait_for_timeout(450)
    s = card(page)
    same = ev(page, "window.__naCard === document.querySelector('.na-toast:not(.na-toast--leaving)')")
    check("2.3 the stub's answer turns the same card into a success", s and same and 'na-toast--success' in s['cls'] and s['title'] == 'PDF baked' and s['detail'] == 'Its path is on the clipboard.', s)
    check('2.4 the file name, not the whole path', s and s['file'] == '20261210-091522__StubModel__NotepadBake__.pdf' and not s['fileHidden'], s)
    check('2.5 the success icon replaced the working one and loaded', s and s['iconKind'] == 'success' and 'ToastSuccess' in s['icon'] and '?play=' in s['icon'] and s['iconLoaded'], s)
    page.wait_for_timeout(350)
    check('2.6 the working icon has left the slot', ev(page, "document.querySelectorAll('.na-toast__icon').length") == 1)
    page.screenshot(path=str(SHOTS / "toast_success.png"))
    check('2.7 the footer still has the full words', '[stub] PDF baked' in ev(page, "document.getElementById('Na__Notepad__Status__Message').textContent"))

    mark('after 2')
    # 3. Ruby's words: a clipboard failure, and Copy All -------------------------
    status(page, {"action": "pdf", "busy": False, "kind": "error", "path": "C:\\Bakes\\20261211-120110__Topham__WhiteCardModel__0-4-0__NotepadBake__.pdf",
                  "title": "PDF baked, path not copied", "detail": "Another app was holding the clipboard. Try again in a moment.",
                  "message": "PDF baked, but the path was NOT copied (Requested Clipboard operation did not succeed.): C:\\Bakes\\x.pdf"})
    page.wait_for_timeout(120)
    f = card(page)
    check('3.1 a failure: red title, the reason in plain words, an alert', f and 'na-toast--failure' in f['cls'] and f['role'] == 'alert' and
          f['title'] == 'PDF baked, path not copied' and f['detail'].startswith('Another app was holding') and f['titleColour'] == 'rgb(163, 59, 43)', f)
    check('3.2 the card shakes', f and 'na-toast-shake' in f['anims'], f)
    page.wait_for_timeout(1300)
    page.screenshot(path=str(SHOTS / "toast_failure.png"))
    ev(page, "document.querySelector('.na-toast').click()")
    page.wait_for_timeout(80)
    check('3.3 a click sends a result away (it leaves with its out animation)', ev(page, "(() => { const c = document.querySelector('.na-toast'); return !!c && c.classList.contains('na-toast--leaving') && c.getAnimations().some(a => a.animationName === 'na-toast-out'); })()"))
    gone(page, 1500)
    check('3.4 and is removed', ev(page, "document.querySelectorAll('.na-toast').length") == 0)
    ev(page, "document.getElementById('Na__Notepad__Share__CopyAll').click()")
    page.wait_for_timeout(450)
    c = card(page)
    check('3.5 Copy All: its own card, ending in Copied', c and c['key'] == 'share-copyAll' and c['title'] == 'Copied' and 'Win+V' in c['detail'] and c['fileHidden'], c)
    ev(page, "Na__Notepad.Toast.hide()")
    gone(page, 1500)

    mark('after 3')
    # 4. How long a card stays, and the pointer holding it --------------------------
    status(page, {"action": "pdf", "busy": False, "kind": "info", "title": "PDF baked", "detail": "Its path is on the clipboard.", "message": "x"})
    page.wait_for_timeout(2300)
    check('4.1 a success is still there at 2.3 s', card(page) is not None)
    page.wait_for_timeout(1300)
    check('4.2 and gone by 3.6 s', ev(page, "document.querySelectorAll('.na-toast').length") == 0)
    status(page, {"action": "pdf", "busy": False, "kind": "error", "title": "Bake to PDF failed", "detail": "Edge exited.", "message": "x"})
    page.wait_for_timeout(4000)
    check('4.3 a failure is still there at 4 s', card(page) is not None)
    ev(page, "Na__Notepad.Toast.hide()")
    gone(page, 1500)
    status(page, {"action": "pdf", "busy": False, "kind": "info", "title": "PDF baked", "detail": "Held.", "message": "x"})
    page.wait_for_timeout(600)
    page.hover('.na-toast')
    page.wait_for_timeout(3500)
    check('4.4 the pointer on the card holds it past its 2.8 s', card(page) is not None)
    page.mouse.move(5, 5)
    gone(page, 3000)
    check('4.5 moving off lets it go', ev(page, "document.querySelectorAll('.na-toast').length") == 0)
    status(page, {"action": "pdf", "busy": True, "kind": "info", "title": "Baking the PDF", "message": "x"})
    page.wait_for_timeout(3500)
    w = card(page)
    check('4.6 a working card stays while the job runs, and a click leaves it', w is not None and (ev(page, "document.querySelector('.na-toast').click(), 1") and card(page) is not None), w)
    ev(page, "Na__Notepad.Toast.hide()")
    gone(page, 1500)

    mark('after 4')
    # 5. The motion: in, out, and with reduced motion reported ------------------------
    def in_samples():
        status(page, {"action": "pdf", "busy": False, "kind": "info", "title": "PDF baked", "detail": "Motion.", "message": "x"})
        return ev(page, """(() => { const c = document.querySelector('.na-toast:not(.na-toast--leaving)');
            const a = c.getAnimations().find(x => x.animationName === 'na-toast-in'); if (!a) return null;
            a.pause(); const out = { ms : a.effect.getTiming().duration };
            a.currentTime = 0;   const s0 = getComputedStyle(c); out.op0 = s0.opacity; out.tf0 = s0.transform;
            a.currentTime = 260; const s1 = getComputedStyle(c); out.op1 = s1.opacity; out.tf1 = s1.transform;
            a.currentTime = 519; const s2 = getComputedStyle(c); out.op2 = s2.opacity; out.tf2 = s2.transform;
            a.play(); return out; })()""")
    m = in_samples()
    check('5.1 it rises in: 0.52 s, from transparent, 22 px low and small, to in place', m and m['ms'] == 520 and float(m['op0']) < 0.05 and
          'matrix(0.88, 0, 0, 0.88, 0, 22)' == m['tf0'] and float(m['op2']) > 0.99, m)
    check('5.2 with an overshoot on the way (scale past 1 near the middle)', m and m['tf1'].startswith('matrix(') and float(m['tf1'][7:].split(',')[0]) > 1.0, m)
    page.screenshot(path=str(SHOTS / "toast_motion_end.png"))
    out = ev(page, """(() => { Na__Notepad.Toast.hide(); const c = document.querySelector('.na-toast--leaving');
        const a = c && c.getAnimations().find(x => x.animationName === 'na-toast-out'); if (!a) return null;
        a.pause(); a.currentTime = 299; const s = getComputedStyle(c); const r = { ms : a.effect.getTiming().duration, op : s.opacity, tf : s.transform }; a.play(); return r; })()""")
    check('5.3 it leaves upwards as it fades: 0.3 s', out and out['ms'] == 300 and float(out['op']) < 0.05 and ', -1' in out['tf'], out)
    gone(page, 1500)
    page.emulate_media(reduced_motion="reduce")
    m = in_samples()
    check("5.4 reduced motion reported (as on Adam's Windows): the same motion still plays", m and m['ms'] == 520 and float(m['op0']) < 0.05, m)
    page.emulate_media(reduced_motion="no-preference")
    ev(page, "Na__Notepad.Toast.hide()")
    gone(page, 1500)

    mark('after 5')
    # 6. The icon's animation starts again on every show ---------------------------------
    plays, early, late = [], [], []
    for _ in range(2):
        status(page, {"action": "pdf", "busy": False, "kind": "info", "title": "PDF baked", "detail": "Icon.", "message": "x"})
        page.wait_for_timeout(120)
        box = ev(page, "(() => { const i = document.querySelector('.na-toast:not(.na-toast--leaving) .na-toast__icon'); const r = i.getBoundingClientRect(); return { x : r.left, y : r.top, width : r.width, height : r.height, src : i.getAttribute('src') }; })()")
        clip = {k: box[k] for k in ('x', 'y', 'width', 'height')}
        early.append(ink(page.screenshot(clip=clip)))                              # <-- A fixed area at once: a locator screenshot waits for the card to settle
        plays.append(box['src'])
        page.wait_for_timeout(1500)
        late.append(ink(page.screenshot(clip=clip)))
        ev(page, "Na__Notepad.Toast.hide()")
        gone(page, 1500)
    check('6.1 every show asks for the icon afresh (a new ?play= number)', len(set(plays)) == 2 and all('?play=' in p for p in plays), plays)
    check('6.2 the first show draws itself (part drawn just after it appears)', early[0] < 0.75 * late[0], {'early': early, 'late': late})
    check('6.3 the second show draws itself again, not already finished', early[1] < 0.75 * late[1], {'early': early, 'late': late})

    mark('after 6')
    # 7. Only the share actions use it; nothing broke ------------------------------------
    ev(page, "Na__Notepad.Status.show('Saved.', { kind : 'info' })")
    page.wait_for_timeout(150)
    check("7.1 the footer's own messages make no toast", ev(page, "document.querySelectorAll('.na-toast').length") == 0)
    errors = ev(page, "window.__naErrors")
    check('7.2 no page errors', not errors, errors)


def main():
    counter = clipboard_counter()
    mark('start')
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)
        page = browser.new_page(viewport={"width": 625, "height": 900})
        try:
            run(page)
        finally:
            browser.close()
    after = clipboard_counter()
    check("8.1 Adam's clipboard untouched (Windows' counter did not move)", counter == after, {"before": counter, "after": after})
    failed = [r for r in RESULTS if not r[1]]
    print("%d passed, %d failed" % (len(RESULTS) - len(failed), len(failed)))
    print("screenshots: " + str(SHOTS))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
