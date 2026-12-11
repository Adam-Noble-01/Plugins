# =============================================================================
# NA SKETCHUP NOTEPAD - DEV TESTS - IMAGE LINK PAGE TESTS (HEADLESS EDGE)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__DevTests__ImageLink__Page__.py
# AUTHOR     : Noble Architecture
# PURPOSE    : Proves the 1.0.5 Image Viewer link on the real page in headless
#              Microsoft Edge, with every real system file and the stubs
#              (?devtest=1): pictures sent in pieces go through the paste route
# CREATED    : 11-Dec-2026
#
# DESCRIPTION:
# - Adam, 11-Dec-2026: "treat it the same way as a pasted image so cache it etc
#   so it integrates into the same pipeline".
# - The pieces arrive as Ruby sends them (Na__Notepad.ImageLink.receivePart);
#   the stub bridge stores the picture as ImageStore would.
# - Never touches SketchUp or the clipboard: Windows' clipboard counter is read
#   (a number only) before and after, and must not move.
#
# RUN:  python Na__SketchUpNotepad__DevTests__ImageLink__Page__.py [screenshot folder] [page url]
#       Exit code 1 on any failure.
#
# =============================================================================

import base64
import ctypes
import json
import re
import struct
import sys
import tempfile
import zlib
from pathlib import Path

from playwright.sync_api import sync_playwright

MODULES = Path(__file__).resolve().parents[1]
SHOTS   = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(tempfile.gettempdir()) / "Na__SketchUpNotepad__ImageLinkShots"
PAGE    = sys.argv[2] if len(sys.argv) > 2 else (MODULES / "Na__SketchUpNotepad__UiLayout__.html").as_uri() + "?devtest=1"
RESULTS = []
TOKEN   = r"!\[\]\(nbimg:IMG_[0-9a-f]{8}\)"


def check(label, ok, extra=None):
    RESULTS.append((label, bool(ok), extra))
    print(("PASS " if ok else "FAIL ") + label + ("" if ok or extra is None else "  -> " + str(extra)[:300]))


def ev(page, script):
    return page.evaluate(script)


def png_bytes(width=64, height=48):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    rows = b"".join(b"\x00" + b"".join(bytes(((x * 4) % 256, (y * 5) % 256, 120)) for x in range(width)) for y in range(height))
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")


def pieces(data, size):
    b64 = base64.b64encode(data).decode("ascii")
    return [b64[i:i + size] for i in range(0, len(b64), size)] or [""]


def send(page, parts, name, place, request, order=None, caption=None):
    order = order if order is not None else list(range(len(parts)))
    for i in order:
        part = {"requestId": request, "index": i, "count": len(parts), "data": parts[i], "name": name, "place": place, "source": "Image Viewer"}
        if caption is not None:
            part["caption"] = caption
        ev(page, "Na__Notepad.ImageLink.receivePart(%s)" % json.dumps(part))
    page.wait_for_timeout(150)
    page.wait_for_function("!document.documentElement.hasAttribute('data-na-images-busy')", timeout=10000)
    page.wait_for_timeout(150)


def load(page, text_js, token):
    ev(page, "(async () => { const t = " + text_js + "; Na__NotepadStub.switchModel('" + token + "', t); "
             "Na__Notepad.Editor.receiveNotes({ text : t, modelToken : '" + token + "', modelTitle : 'Link', force : true }); "
             "await new Promise(r => setTimeout(r, 250)); })()")


def stores(page):
    return ev(page, "Na__NotepadStub.calls.filter(c => c.name === 'Na__Notepad__Images__Store').length")


def clipboard_counter():
    try:
        return ctypes.windll.user32.GetClipboardSequenceNumber()
    except Exception:
        return None


def run(page):
    page.add_init_script("window.__naErrors = []; window.addEventListener('error', e => window.__naErrors.push(String(e.message))); window.addEventListener('unhandledrejection', e => window.__naErrors.push(String(e.reason)));")
    page.goto(PAGE)
    page.wait_for_function("document.documentElement.getAttribute('data-na-boot') === 'ready'", timeout=20000)
    page.wait_for_timeout(400)
    SHOTS.mkdir(parents=True, exist_ok=True)
    png = png_bytes()

    # 1. Loaded ---------------------------------------------------------------
    r = ev(page, """(() => { const b = document.getElementById('Na__Notepad__ImageLink__FetchButton');
        const g = document.getElementById('Na__Notepad__Capture__Buttons');
        return { api : !!(Na__Notepad.ImageLink && Na__Notepad.ImageLink.receivePart && Na__Notepad.ImageLink.fetch),
                 label : b ? b.textContent : '', inGroup : !!(b && g && b.parentNode === g), last : !!(g && g.lastElementChild === b),
                 cls : b ? b.className : '', failed : Na__Notepad.Boot.failed || [] }; })()""")
    check('1.1 the Image Link script is loaded', r['api'] and not r['failed'], r)
    check('1.2 Fetch Image sits after Copy Object for Agents, in the same group and style', r['label'] == 'Fetch' and r['inGroup'] and r['last'] and 'na-notepad__button' in r['cls'], r)

    # 1b. The toolbar's icons and short labels (1.0.6), tiles since 1.0.8 ---------------------------
    tb = ev(page, """(() => { const bs = Array.from(document.querySelectorAll('#Na__Notepad__Toolbar__Notes button'))
            .sort((a, b) => a.getBoundingClientRect().left - b.getBoundingClientRect().left);
        return bs.map(b => { const i = b.querySelector('img.na-notepad__button-icon');
            return { word : (b.querySelector('.na-notepad__button-label') || {}).textContent, name : b.getAttribute('aria-label'),
                     tip : b.title, loaded : !!(i && i.complete && i.naturalWidth > 0), src : i ? i.getAttribute('src') : '',
                     filter : i ? getComputedStyle(i).filter : '', w : i ? i.getBoundingClientRect().width : 0 }; }); })()""")
    check('1.4 the buttons read Camera, Objects, Fetch, Save', [b['word'] for b in tb] == ['Camera', 'Objects', 'Fetch', 'Save'], tb)
    check('1.5 the screen reader and tooltip keep the full names', [b['name'] for b in tb] == ['Capture Camera', 'Copy Object for Agents', 'Fetch Image', 'Save Notes']
          and all(b['tip'].startswith(b['name'] + '. ') or b['name'] == 'Save Notes' for b in tb), tb)
    check('1.6 every icon file loaded, at 24 px (1.0.8 tiles)', all(b['loaded'] and b['w'] == 24 for b in tb), tb)
    hs = ev(page, "Array.from(document.querySelectorAll('#Na__Notepad__Toolbar__Notes button')).map(b => Math.round(b.getBoundingClientRect().height))")
    check('1.6b the tiles are the Image Viewer\'s height (46 px)', hs == [46, 46, 46, 46], hs)
    check('1.7 Camera and Objects wear their cards\' drawings, at the tiles\' weight', tb[0]['src'].endswith('Icon__ButtonCamera__.svg') and tb[1]['src'].endswith('Icon__ButtonObjects__.svg'), tb)
    check('1.8 the icons stay navy on the plain tile (no filter)', all(b['filter'] == 'none' for b in tb), tb)
    page.set_viewport_size({"width": 500, "height": 900})
    page.wait_for_timeout(100)
    row = ev(page, "Array.from(document.querySelectorAll('#Na__Notepad__Toolbar__Notes button')).map(b => Math.round(b.getBoundingClientRect().top))")
    check('1.9 at 500 px wide all four sit on one row', len(set(row)) == 1 and len(row) == 4, row)
    tbar = ev(page, "(() => { const r = document.getElementById('Na__Notepad__Toolbar__Notes').getBoundingClientRect(); return { x : r.left - 8, y : r.top - 8, width : r.width + 16, height : r.height + 16 }; })()")
    page.screenshot(path=str(SHOTS / "imagelink_toolbar_icons.png"), clip=tbar)
    page.set_viewport_size({"width": 625, "height": 900})
    page.wait_for_timeout(100)
    check('1.3 the MIME types the page gives files', ev(page, "['a.png','b.JPG','c.jpeg','d.webp','e.gif','f.bmp','g.tif'].map(Na__Notepad.ImageLink.mimeOf)") ==
          ['image/png', 'image/jpeg', 'image/jpeg', 'image/webp', 'image/gif', 'image/bmp', ''])

    # 2. At the caret, through the paste route, pieces out of order -------------------------
    load(page, "'PERFORMANCE REPORT\\nFirst line\\nLast line'", 'L1')
    ev(page, "(() => { const full = Na__Notepad.Editor.getText(); const at = full.indexOf('First line') + 'First line'.length; Na__Notepad.Editor.setSelection(at, at); Na__Notepad.Editor.element.blur(); })()")
    before = stores(page)
    send(page, pieces(png, 300), 'Property image 1 - Rightmove.png', 'caret', 'LNK_t_1')
    full = ev(page, "Na__Notepad.Editor.getText()")
    check('2.1 the token goes in on its own line after the caret line', re.match(r"^PERFORMANCE REPORT\nFirst line\n" + TOKEN + r"\nLast line$", full) is not None, full)
    check('2.2 the stub ImageStore kept it once (the paste route)', stores(page) == before + 1, stores(page))
    name = ev(page, "Na__NotepadStub.calls.filter(c => c.name === 'Na__Notepad__Images__Store').slice(-1)[0].payload.name")
    check('2.3 the stored picture keeps its file name', name == 'Property image 1 - Rightmove.png', name)
    cards = ev(page, "Na__Notepad.Cards.list().map(c => c.kind)")
    check('2.4 it shows as one image card', cards == ['image'], cards)
    new_id = re.search(r"nbimg:(IMG_[0-9a-f]{8})", full).group(1) if re.search(r"nbimg:(IMG_[0-9a-f]{8})", full) else ''
    check('2.5 the Images tab lists it', ev(page, "Na__Notepad.Images.has('" + new_id + "')") is True, new_id)
    page.screenshot(path=str(SHOTS / "imagelink_caret.png"))

    many = pieces(png, 97)
    send(page, many, 'Shuffled.png', 'caret', 'LNK_t_2', order=list(reversed(range(len(many)))))
    check('2.6 pieces that arrive in any order still make the picture', stores(page) == before + 2 and len(re.findall(TOKEN, ev(page, "Na__Notepad.Editor.getText()"))) == 2)
    ev(page, "Na__Notepad.ImageLink.receivePart({ requestId : 'LNK_dup', index : 0, count : 2, data : 'AAAA', name : 'x.png', place : 'caret' })")
    ev(page, "Na__Notepad.ImageLink.receivePart({ requestId : 'LNK_dup', index : 0, count : 2, data : 'AAAA', name : 'x.png', place : 'caret' })")
    page.wait_for_timeout(200)
    check('2.7 a repeated piece does not complete a picture', stores(page) == before + 2)

    # 3. At the end, from the Images tab ---------------------------------------------------------
    ev(page, "Na__Notepad.Tabs.show('images')")
    send(page, [base64.b64encode(png).decode()], 'Opened.png', 'end', 'LNK_t_3')
    r = ev(page, "({ tab : Na__Notepad.Tabs.current(), text : Na__Notepad.Editor.getText() })")
    check('3.1 the Notes tab comes to the front', r['tab'] == 'notes', r['tab'])
    check('3.2 place end: the token is the note\'s last line', re.search(r"Last line\n" + TOKEN + r"\n?$", r['text']) is not None, r['text'][-80:])

    # 4. A WebP is readied to PNG or JPEG, as a paste ------------------------------------------
    webp = ev(page, "(() => { const c = document.createElement('canvas'); c.width = 40; c.height = 30; const x = c.getContext('2d'); x.fillStyle = '#c33'; x.fillRect(0, 0, 40, 30); return c.toDataURL('image/webp').split(',')[1]; })()")
    send(page, [webp], 'Photo.webp', 'caret', 'LNK_t_4')
    fmt = ev(page, "Na__Notepad.Images.list().slice(-1)[0].format")
    check('4.1 a WebP picture is kept as PNG or JPEG', stores(page) == before + 4 and fmt in ('png', 'jpg'), fmt)

    # 5. Not a picture: said, nothing changes ----------------------------------------------------
    text_before = ev(page, "Na__Notepad.Editor.getText()")
    send(page, [base64.b64encode(b"this is not a picture at all").decode()], 'Broken.png', 'caret', 'LNK_t_5')
    r = ev(page, "({ text : Na__Notepad.Editor.getText(), status : document.getElementById('Na__Notepad__Status__Message').textContent })")
    check('5.1 a broken file: the note is unchanged and the status line says why', r['text'] == text_before and 'not added' in r['status'], r['status'])

    # 6. Fetch Image: the button and the right-click item ask Ruby --------------------------------
    n0 = ev(page, "Na__NotepadStub.calls.filter(c => c.name === 'Na__Notepad__ImageLink__Fetch').length")
    page.click('#Na__Notepad__ImageLink__FetchButton')
    page.wait_for_timeout(150)
    n1 = ev(page, "Na__NotepadStub.calls.filter(c => c.name === 'Na__Notepad__ImageLink__Fetch').length")
    check('6.1 the Fetch Image button asks Ruby', n1 == n0 + 1, (n0, n1))
    el = ev(page, "(() => { const r = Na__Notepad.Editor.element.getBoundingClientRect(); return { x : r.left + 40, y : r.bottom - 40 }; })()")
    page.mouse.click(el['x'], el['y'], button='right')
    page.wait_for_timeout(200)
    item = page.get_by_text('Fetch Image (from the Image Viewer)')
    check('6.2 the right-click menu offers Fetch Image', item.count() == 1)
    if item.count():
        item.first.click()
        page.wait_for_timeout(150)
    n2 = ev(page, "Na__NotepadStub.calls.filter(c => c.name === 'Na__Notepad__ImageLink__Fetch').length")
    check('6.3 the menu item asks Ruby too', n2 == n1 + 1, (n1, n2))
    page.keyboard.press('Escape')
    page.screenshot(path=str(SHOTS / "imagelink_toolbar.png"))

    # 8. Snapshots: a marked-up one is a Marked Up Image card, a plain one an Image card -----------
    load(page, "'SNAPSHOTS\\nEnd'", 'L8')
    ev(page, "(() => { const full = Na__Notepad.Editor.getText(); const at = full.indexOf('SNAPSHOTS') + 'SNAPSHOTS'.length; Na__Notepad.Editor.setSelection(at, at); Na__Notepad.Editor.element.blur(); })()")
    send(page, pieces(png, 300), 'Front__MarkedUp__.png', 'caret', 'LNK_t_8', caption='Marked Up: Front at 150%')
    full = ev(page, "Na__Notepad.Editor.getText()")
    check('8.1 the caption goes in the token', re.match(r"^SNAPSHOTS\n!\[Marked Up: Front at 150%\]\(nbimg:IMG_[0-9a-f]{8}\)\nEnd$", full) is not None, full)
    cap = ev(page, "Na__NotepadStub.calls.filter(c => c.name === 'Na__Notepad__Images__Store').slice(-1)[0].payload.caption")
    check('8.2 and is kept with the picture in the store', cap == 'Marked Up: Front at 150%', cap)
    card = ev(page, "(() => { const c = Na__Notepad.Cards.list()[0]; const el = document.querySelector('.na-notepad__card'); return { label : c.label, detail : c.detail, marked : c.marked, cls : el ? el.className : '', kind : el ? el.querySelector('.na-notepad__card-kind').textContent : '' }; })()")
    check('8.3 its card reads Marked Up Image 01', card['label'] == 'Marked Up Image 01' and card['kind'] == 'Marked Up Image 01' and card['marked'] is True, card)
    check('8.4 the card is marked in its look, and the words are not said twice', 'na-notepad__card--markedup' in card['cls'] and card['detail'] == 'Front at 150%', card)
    page.screenshot(path=str(SHOTS / "imagelink_markedup.png"))
    send(page, pieces(png, 300), 'Front__Snapshot__.png', 'caret', 'LNK_t_9', caption='')
    labels = ev(page, "Na__Notepad.Cards.list().map(c => c.label)")
    check('8.5 a snapshot with no marks is a plain Image card', labels == ['Marked Up Image 01', 'Image 02'], labels)
    send(page, pieces(png, 300), 'Odd.png', 'caret', 'LNK_t_10', caption='Marked Up: a [bad]\nname')
    full = ev(page, "Na__Notepad.Editor.getText()")
    check('8.6 brackets and line breaks in a caption cannot break the token (the Block Viewer\'s rule)', '![Marked Up: a (bad) name](nbimg:' in full, full)
    n0 = ev(page, "Na__NotepadStub.calls.filter(c => c.name === 'Na__Notepad__ImageLink__FetchSnapshot').length")
    el = ev(page, "(() => { const r = Na__Notepad.Editor.element.getBoundingClientRect(); return { x : r.left + 40, y : r.bottom - 40 }; })()")
    page.mouse.click(el['x'], el['y'], button='right')
    page.wait_for_timeout(200)
    item = page.get_by_text("Fetch Snapshot (the Image Viewer's view, with its marks)")
    check('8.7 the right-click menu offers Fetch Snapshot', item.count() == 1)
    if item.count():
        item.first.click()
        page.wait_for_timeout(150)
    n1 = ev(page, "Na__NotepadStub.calls.filter(c => c.name === 'Na__Notepad__ImageLink__FetchSnapshot').length")
    check('8.8 Fetch Snapshot asks Ruby', n1 == n0 + 1, (n0, n1))
    page.keyboard.press('Escape')
    ev(page, "Na__Notepad.Images.addFiles([], null)")
    plain = ev(page, "(async () => { const f = new File([Uint8Array.from(atob('" + base64.b64encode(png).decode() + "'), c => c.charCodeAt(0))], 'Pasted.png', { type : 'image/png' }); const r = await Na__Notepad.Images.addFiles([f], null); return Na__Notepad.Editor.getText(); })()")
    check('8.9 a paste with no options still writes a plain token', re.search(r"!\[\]\(nbimg:IMG_[0-9a-f]{8}\)", plain) is not None, plain[-80:])

    # 7. Nothing broke ---------------------------------------------------------------------------
    r = ev(page, "({ errors : window.__naErrors, failed : Na__Notepad.Boot.failed || [] })")
    check('7.1 no page errors and nothing failed to load', not r['errors'] and not r['failed'], r)


def main():
    counter = clipboard_counter()
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)
        page = browser.new_page(viewport={"width": 625, "height": 900})
        try:
            run(page)
        finally:
            browser.close()
    after = clipboard_counter()
    check('7.2 the Windows clipboard counter did not move', counter == after, (counter, after))
    failed = [label for label, ok, _ in RESULTS if not ok]
    print("%d passed, %d failed" % (len(RESULTS) - len(failed), len(failed)))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
