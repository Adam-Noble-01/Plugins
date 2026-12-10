# =============================================================================
# NA SKETCHUP NOTEPAD - DEV TESTS - LIBRARY ASSET PAGE TESTS (HEADLESS EDGE)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__DevTests__LibraryAsset__Page__.py
# AUTHOR     : Noble Architecture
# PURPOSE    : Proves the 1.0.3 asset card on CORE's real page in headless
#              Microsoft Edge, with every real system file (the real Block
#              Viewer included) and the stubs (?devtest=1)
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - Adam, 10-Dec-2026: "style the chip in the same way as the other and if its
#   clicked it opens the asset browser to that item".
# - The block arrives as Ruby sends it (Stubs__LibraryAsset__'s
#   Na__DevTests__SendAsset); a real mouse click on the card's body asks for
#   the reveal (recorded in window.Na__DevTests__AssetCalls); the card's Open
#   button opens the real Block Viewer, whose "Show in component library"
#   button asks too.
# - Never touches SketchUp or the clipboard. Needs Python Playwright and Edge.
#
# RUN:  python Na__SketchUpNotepad__DevTests__LibraryAsset__Page__.py [screenshot folder] [page url]
#       Exit code 1 on any failure.
#
# =============================================================================

import sys
import tempfile
from pathlib import Path

from playwright.sync_api import sync_playwright

MODULES = Path(__file__).resolve().parents[1]
SHOTS   = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(tempfile.gettempdir()) / "Na__SketchUpNotepad__LibraryAssetShots"
PAGE    = sys.argv[2] if len(sys.argv) > 2 else (MODULES / "Na__SketchUpNotepad__UiLayout__.html").as_uri() + "?devtest=1"
RESULTS = []

DOT       = "\u00b7"
NAME      = "CutStone Column TuscanOrder Rounded Type-01"
CAMERA_JS = "'#### Camera Capture: PM02__FrontRightWide__ (10-Dec-2026 12:15)\\n\\n```json\\n{\\n    \"Camera__Eye\" : [1, 2, 3]\\n}\\n```'"


def check(label, ok, extra=None):
    RESULTS.append((label, bool(ok), extra))
    print(("PASS " if ok else "FAIL ") + label + ("" if ok or extra is None else "  -> " + str(extra)[:300]))


def ev(page, script):
    return page.evaluate(script)


CARDS = """(() => Na__Notepad.Cards.list().map(c => ({ kind : c.kind, label : c.label, ref : c.ref, detail : c.detail, id : c.id })))()"""


def card_el(page, kind, n=0):
    return page.locator(".na-notepad__card--" + kind).nth(n)


def load(page, text_js, token):
    # The stub learns the token first, so the page's autosaves are accepted and
    # never put "[stub] Unknown model token" on the status line mid-check.
    ev(page, "(async () => { const t = " + text_js + "; Na__NotepadStub.switchModel('" + token + "', t); "
             "Na__Notepad.Editor.receiveNotes({ text : t, modelToken : '" + token + "', modelTitle : 'Asset', force : true }); "
             "await new Promise(r => setTimeout(r, 250)); })()")


def run(page):
    page.add_init_script("window.__naErrors = []; window.addEventListener('error', e => window.__naErrors.push(String(e.message))); window.addEventListener('unhandledrejection', e => window.__naErrors.push(String(e.reason)));")
    page.goto(PAGE)
    page.wait_for_function("document.documentElement.getAttribute('data-na-boot') === 'ready'", timeout=20000)
    SHOTS.mkdir(parents=True, exist_ok=True)

    # -------------------------------------------------------------------------
    # 1. Loaded
    # -------------------------------------------------------------------------
    r = ev(page, "({ api : !!(Na__Notepad.LibraryAsset && Na__Notepad.LibraryAsset.receive && Na__Notepad.LibraryAsset.reveal), stub : typeof window.Na__DevTests__SendAsset === 'function', hook : typeof Na__Notepad.Cards.setClickAction === 'function', failed : Na__Notepad.Boot.failed || [] })")
    check('1.1 the Library Asset script, its stub and the cards hook are loaded', r['api'] and r['stub'] and r['hook'] and not r['failed'], r)

    # -------------------------------------------------------------------------
    # 2. Sent while the Notepad is open: at the caret, as a card like the others
    # -------------------------------------------------------------------------
    load(page, "'PERFORMANCE REPORT\\nFirst line\\n' + " + CAMERA_JS + " + '\\nLast line'", 'A1')
    ev(page, "(() => { const full = Na__Notepad.Editor.getText(); const at = full.indexOf('First line') + 'First line'.length; Na__Notepad.Editor.setSelection(at, at); })()")
    ev(page, "(async () => { window.Na__DevTests__SendAsset('caret'); await new Promise(r => setTimeout(r, 400)); })()")
    full = ev(page, "Na__Notepad.Editor.getText()")
    heading = "#### Library Asset: 11_2401 " + DOT + " " + NAME
    check('2.1 the block goes in after the caret line, on its own lines', full.startswith("PERFORMANCE REPORT\nFirst line\n" + heading + "\n\n```json\n") and "```\n#### Camera Capture" in full, full[:200])
    cards = ev(page, CARDS)
    asset = [c for c in cards if c['kind'] == 'asset']
    check('2.2 it folds into one asset card: Asset 01, the code, the name', len(asset) == 1 and asset[0]['label'] == 'Asset 01' and asset[0]['ref'] == '11_2401' and asset[0]['detail'] == NAME, cards)
    check('2.3 the camera card is still there', [c['kind'] for c in cards] == ['asset', 'camera'], cards)
    status = ev(page, "document.getElementById('Na__Notepad__Status__Message').textContent")
    check('2.4 the status line says it was added', 'added to the note' in status, status)

    look = ev(page, """(() => {
      const a = document.querySelector('.na-notepad__card--asset'), c = document.querySelector('.na-notepad__card--camera');
      const keys = ['height', 'borderTopWidth', 'borderTopColor', 'borderRadius', 'backgroundColor', 'fontFamily', 'fontSize', 'paddingLeft'];
      const sa = getComputedStyle(a), sc = getComputedStyle(c);
      const icon = a.querySelector('img');
      return { same : keys.filter(k => sa[k] !== sc[k]), icon : icon ? icon.getAttribute('src') : '', iconOk : !!(icon && icon.complete && icon.naturalWidth > 0),
               title : a.title, text : a.textContent, open : !!a.querySelector('.na-notepad__card-open') };
    })()""")
    check('2.5 the asset card looks like the camera card (size, border, colour, type)', look['same'] == [], look)
    check('2.6 its icon is the asset tiles, and it loads', look['icon'].endswith('Na__SketchUpNotepad__Icon__CardAsset__.svg') and look['iconOk'], look)
    check('2.7 its tooltip says a click shows it in the component library', look['title'] == 'Show 11_2401 in the component library (Open shows the block)', look['title'])
    check('2.8 it has the same Open button', look['open'], look)
    page.screenshot(path=str(SHOTS / "asset_card_with_camera.png"))

    # -------------------------------------------------------------------------
    # 3. A click on the card's body asks for the reveal; nothing else opens
    # -------------------------------------------------------------------------
    box = card_el(page, 'asset').bounding_box()
    page.mouse.click(box['x'] + 60, box['y'] + box['height'] / 2)
    page.wait_for_timeout(250)
    r = ev(page, "({ calls : window.Na__DevTests__AssetCalls.slice(), viewer : Na__Notepad.BlockViewer.isOpen(), status : document.getElementById('Na__Notepad__Status__Message').textContent })")
    want = {'path': 'D:/Stub/Library/Na__CoreLib__3dAssets/11__Building__Masonry/11_2000__CutStone/11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__.skp',
            'relative_path': 'Na__CoreLib__3dAssets/11__Building__Masonry/11_2000__CutStone/11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__.skp',
            'code': '11_2401', 'file_name': '11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__.skp',
            'definition': '11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__'}
    check('3.1 a click on the body asks Ruby to show the asset, with what the JSON names', r['calls'] == [want], r['calls'])
    check('3.2 the Block Viewer stays shut', not r['viewer'], r)
    check('3.3 the status line carries the answer', 'shown in the Component Editor Gallery' in r['status'], r['status'])
    r = ev(page, "({ focus : document.activeElement === Na__Notepad.Editor.element, text : Na__Notepad.Editor.getText() })")
    check('3.4 the note is unchanged by the click', r['text'] == full, r['text'][:120])

    # -------------------------------------------------------------------------
    # 4. Open opens the real viewer; its Show in component library asks too
    # -------------------------------------------------------------------------
    card_el(page, 'asset').locator('.na-notepad__card-open').click()
    page.wait_for_selector("#Na__Notepad__BlockViewer .na-notepad__viewer-code", timeout=5000)
    r = ev(page, "(() => { const v = document.getElementById('Na__Notepad__BlockViewer'); const b = v.querySelector('[data-na-action=\"show-library\"]'); return { head : v.textContent.slice(0, 120), button : b ? b.textContent.trim() : '', code : v.querySelector('.na-notepad__viewer-code').value.slice(0, 60), img : (v.querySelector('img') || {}).src || '' }; })()")
    check('4.1 Open shows the block in the real viewer, headed Asset 01', 'Asset 01' in r['head'] and r['code'].startswith('#### Library Asset: 11_2401'), r)
    check('4.2 the viewer offers Show in component library', r['button'] == 'Show in component library', r)
    check('4.3 the viewer shows the asset icon', r['img'].endswith('Na__SketchUpNotepad__Icon__CardAsset__.svg'), r['img'])
    page.screenshot(path=str(SHOTS / "asset_viewer.png"))
    page.locator('#Na__Notepad__BlockViewer [data-na-action="show-library"]').click()
    page.wait_for_timeout(200)
    calls = ev(page, "window.Na__DevTests__AssetCalls.slice()")
    check('4.4 the viewer button asks for the same asset', len(calls) == 2 and calls[1] == want, calls)
    ev(page, "Na__Notepad.BlockViewer.close()")
    page.wait_for_timeout(150)

    # -------------------------------------------------------------------------
    # 5. Other cards keep their click
    # -------------------------------------------------------------------------
    box = card_el(page, 'camera').bounding_box()
    page.mouse.click(box['x'] + 60, box['y'] + box['height'] / 2)
    page.wait_for_selector("#Na__Notepad__BlockViewer .na-notepad__viewer-code", timeout=5000)
    r = ev(page, "({ open : Na__Notepad.BlockViewer.isOpen(), head : document.getElementById('Na__Notepad__BlockViewer').textContent.slice(0, 80), calls : window.Na__DevTests__AssetCalls.length, button : !!document.querySelector('#Na__Notepad__BlockViewer [data-na-action=\"show-library\"]'), title : document.querySelector('.na-notepad__card--camera').title })")
    check('5.1 a camera card still opens the viewer, with no library button', r['open'] and 'Camera 01' in r['head'] and r['calls'] == 2 and not r['button'], r)
    check('5.2 the camera card still says Open', r['title'] == 'Open Camera 01', r['title'])
    ev(page, "Na__Notepad.BlockViewer.close()")
    page.wait_for_timeout(150)

    # -------------------------------------------------------------------------
    # 6. Sent as the window opens: at the end, after a blank line, on Notes
    # -------------------------------------------------------------------------
    before = ev(page, "Na__Notepad.Editor.getText()")
    ev(page, "(() => { Na__Notepad.Tabs.show('images'); Na__Notepad.Editor.setSelection(0, 0); })()")
    ev(page, "(async () => { window.Na__DevTests__SendAsset('end'); await new Promise(r => setTimeout(r, 400)); })()")
    r = ev(page, "({ tab : Na__Notepad.Tabs.current(), text : Na__Notepad.Editor.getText() })")
    check('6.1 the Notes tab comes to the front', r['tab'] == 'notes', r['tab'])
    check('6.2 the block goes at the end, after one blank line', r['text'].startswith(before) and r['text'][len(before):].startswith("\n\n" + heading) and r['text'].rstrip('\n').endswith("```"), repr(r['text'][len(before) - 20:len(before) + 60]))
    cards = ev(page, CARDS)
    check('6.3 a second asset card, numbered 02', [c['label'] for c in cards if c['kind'] == 'asset'] == ['Asset 01', 'Asset 02'], cards)

    # -------------------------------------------------------------------------
    # 7. A card whose JSON was spoilt by hand still finds its asset by its code
    # -------------------------------------------------------------------------
    load(page, "'Top\\n#### Library Asset: 19_1001 " + DOT + " Bath\\n\\n```json\\n{ spoilt\\n```\\nEnd'", 'A2')
    box = card_el(page, 'asset').bounding_box()
    page.mouse.click(box['x'] + 60, box['y'] + box['height'] / 2)
    page.wait_for_timeout(200)
    calls = ev(page, "window.Na__DevTests__AssetCalls.slice()")
    check('7.1 a spoilt card asks by the code it shows', calls[-1] == {'code': '19_1001'}, calls[-1])

    # -------------------------------------------------------------------------
    # 8. A failure from Ruby is said, not swallowed
    # -------------------------------------------------------------------------
    ev(page, "(async () => { Na__Notepad.LibraryAsset.receive({ ok : false, message : 'No model is open, so the asset has no note to go in.' }); await new Promise(r => setTimeout(r, 100)); })()")
    r = ev(page, "({ status : document.getElementById('Na__Notepad__Status__Message').textContent, text : Na__Notepad.Editor.getText() })")
    check('8.1 a refusal shows its reason and changes nothing', 'No model is open' in r['status'] and r['text'].startswith('Top\n#### Library Asset: 19_1001'), r)

    # -------------------------------------------------------------------------
    # 9. Nothing broke
    # -------------------------------------------------------------------------
    r = ev(page, "({ errors : window.__naErrors, failed : Na__Notepad.Boot.failed || [] })")
    check('9.1 no page errors and nothing failed to load', not r['errors'] and not r['failed'], r)
    page.wait_for_timeout(2500)
    r = ev(page, "({ saved : Na__NotepadStub.saved, text : Na__Notepad.Editor.getText(), status : document.getElementById('Na__Notepad__Status__Message').textContent })")
    check('9.2 the note with its asset card saves like any typing (the stub holds it)', r['saved'] == r['text'] and 'Unknown model token' not in r['status'], r)


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)
        page = browser.new_page(viewport={"width": 625, "height": 900})
        try:
            run(page)
        finally:
            browser.close()
    failed = [label for label, ok, _ in RESULTS if not ok]
    print("%d passed, %d failed" % (len(RESULTS) - len(failed), len(failed)))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
