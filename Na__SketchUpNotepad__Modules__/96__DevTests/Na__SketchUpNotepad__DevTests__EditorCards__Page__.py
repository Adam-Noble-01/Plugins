# =============================================================================
# NA SKETCHUP NOTEPAD - DEV TESTS - EDITOR CARDS PAGE TESTS (HEADLESS EDGE)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__DevTests__EditorCards__Page__.py
# AUTHOR     : Noble Architecture
# PURPOSE    : Proves the 1.0.2 cards on CORE's real page in headless Microsoft
#              Edge, with every real system file and the stubs (?devtest=1)
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - Real key presses (Playwright's keyboard) for typing, the arrows,
#   Backspace, Delete and Ctrl+Z; a real mouse click on a card.
# - Paste, copy and cut are SYNTHETIC ClipboardEvents carrying their own
#   DataTransfer. Contract rule 5.4: the real clipboard is never touched, so
#   Ctrl+C, Ctrl+X and Ctrl+V are never pressed.
# - The Block Viewer is a recording stub here (CORE only calls its API).
# - Never touches SketchUp. Needs Python Playwright and Edge.
#
# RUN:  python Na__SketchUpNotepad__DevTests__EditorCards__Page__.py [screenshot folder] [page url]
#       Exit code 1 on any failure.
#
# =============================================================================

import sys
import tempfile
from pathlib import Path
from playwright.sync_api import sync_playwright

MODULES = Path(__file__).resolve().parents[1]
SHOTS   = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(tempfile.gettempdir()) / "Na__SketchUpNotepad__EditorCardsShots"
PAGE    = sys.argv[2] if len(sys.argv) > 2 else (MODULES / "Na__SketchUpNotepad__UiLayout__.html").as_uri() + "?devtest=1"

RESULTS = []


def check(label, ok, extra=None):
    RESULTS.append((label, bool(ok), extra))
    print(("PASS " if ok else "FAIL ") + label + ("" if ok or extra is None else "  -> " + str(extra)[:300]))


# -----------------------------------------------------------------------------
# REGION | The Helpers the Page Gets
# -----------------------------------------------------------------------------

HELPERS = r"""
(() => {
  const NS = window.Na__Notepad;
  const IMAGE = '![Front gable](nbimg:IMG_8b2d4e10)';
  const CAMERA = '#### Camera Capture: PM02__FrontRightWide__ (10-Dec-2026 12:15)\n\n```json\n{\n    "Camera__Eye" : [1, 2, 3]\n}\n```';
  const CAMERA2 = '#### Camera Capture: no scene (10-Dec-2026 12:40)\n\n```json\n{ "Camera__Eye" : [9, 9, 9] }\n```';
  const OBJECTS = '#### Objects for Agents: 2 objects (10-Dec-2026 12:45)\n\n````text\nGroup "Wall" with ``` inside\n````';
  const NOTE = 'PERFORMANCE REPORT\nLine one text\n' + IMAGE + '\nMiddle words\n' + CAMERA + '\nEnd line';
  const T = {
    IMAGE, CAMERA, CAMERA2, OBJECTS, NOTE,
    viewer : { opened : [], closed : [], open : false },
    field  : () => NS.Editor.element,
    view   : () => NS.Editor.element.value,
    full   : () => NS.Editor.getText(),
    cardAt : (n) => { const v = NS.Editor.element.value; let k = -1; for (let i = 0; i < v.length; i++) { if (/[\uE000-\uF8FF]/.test(v[i])) { k += 1; if (k === n) return i; } } return -1; },
    cards  : () => (NS.Editor.element.value.match(/[\uE000-\uF8FF]/g) || []).length,
    load   : (text, token) => NS.Editor.receiveNotes({ text, modelToken : token || ('T' + Math.random()), modelTitle : 'Test', force : true }),
    caret  : (v) => { const f = NS.Editor.element; f.focus(); f.setSelectionRange(v, v); },
    cardEl : (n) => { const v = NS.Editor.element.value; const i = T.cardAt(n); return document.querySelector('[data-card-id="card-' + v.charCodeAt(i).toString(16) + '"]'); },
    select : (a, b) => { const f = NS.Editor.element; f.focus(); f.setSelectionRange(a, b); },
    sel    : () => { const f = NS.Editor.element; return [f.selectionStart, f.selectionEnd]; },
    paint  : () => new Promise(r => setTimeout(r, 170)),
    clip   : (type, text) => {
      const dt = new DataTransfer();
      if (text != null) dt.setData('text/plain', text);
      const ev = new ClipboardEvent(type, { clipboardData : dt, bubbles : true, cancelable : true });
      NS.Editor.element.dispatchEvent(ev);
      return { prevented : ev.defaultPrevented, text : dt.getData('text/plain') };
    },
    lineOf : (v, i) => { const s = v.lastIndexOf('\n', i - 1) + 1; let e = v.indexOf('\n', i); if (e === -1) e = v.length; return v.slice(s, e); }
  };
  NS.BlockViewer = {
    open    : (card, handlers) => { T.viewer.opened.push({ card, handlers }); T.viewer.open = true; return true; },
    close   : (options) => { T.viewer.closed.push(options || {}); T.viewer.open = false; return true; },
    isOpen  : () => T.viewer.open
  };
  window.__T = T;
  return true;
})()
"""

# endregion -------------------------------------------------------------------


def ev(page, script):
    return page.evaluate(script)


def run(page):
    page.add_init_script("window.__naErrors = []; window.addEventListener('error', e => window.__naErrors.push(String(e.message))); window.addEventListener('unhandledrejection', e => window.__naErrors.push(String(e.reason)));")
    page.goto(PAGE)
    page.wait_for_function("document.documentElement.getAttribute('data-na-boot') === 'ready'", timeout=20000)
    # -------------------------------------------------------------------------
    # 0. The REAL Block Viewer, end to end, before the recording stub goes in
    # -------------------------------------------------------------------------
    real = ev(page, "!!(Na__Notepad.BlockViewer && Na__Notepad.BlockViewer.open)")
    check('0.1 the real Block Viewer is loaded by the manifest', real)
    CAMERA_JS = "'#### Camera Capture: PM02__FrontRightWide__ (10-Dec-2026 12:15)\\n\\n```json\\n{\\n    \"Camera__Eye\" : [1, 2, 3]\\n}\\n```'"
    ev(page, "(async () => { Na__Notepad.Editor.receiveNotes({ text : 'Top\\n' + " + CAMERA_JS + " + '\\nBottom', modelToken : 'M0', modelTitle : 'Zero', force : true }); await new Promise(r => setTimeout(r, 200)); })()")
    page.locator(".na-notepad__card").first.click()
    page.wait_for_selector("#Na__Notepad__BlockViewer .na-notepad__viewer-code", timeout=5000)
    r = ev(page, "(() => ({ value : document.querySelector('#Na__Notepad__BlockViewer .na-notepad__viewer-code').value, head : document.getElementById('Na__Notepad__BlockViewer').textContent.slice(0, 80) }))()")
    check('0.2 a real click opens the real viewer on the full source, headed Camera 01', r['value'] == ev(page, CAMERA_JS) and 'Camera 01' in r['head'], r)
    page.locator("#Na__Notepad__BlockViewer .na-notepad__viewer-code").fill(ev(page, CAMERA_JS).replace('[1, 2, 3]', '[7, 8, 9]'))
    page.keyboard.press("Control+Enter")
    r = ev(page, "(async () => { await new Promise(r => setTimeout(r, 200)); const f = Na__Notepad.Editor.getText(); return { saved : f.indexOf('[7, 8, 9]') !== -1 && f.startsWith('Top\\n#### Camera') && f.endsWith('```\\nBottom'), cards : (Na__Notepad.Editor.element.value.match(/[\\uE000-\\uF8FF]/g) || []).length, open : Na__Notepad.BlockViewer.isOpen() }; })()")
    check('0.3 Ctrl+Enter in the viewer saves the block into the note, folded again, and closes', r['saved'] and r['cards'] == 1 and not r['open'], r)
    r = ev(page, "(() => ({ caret : Na__Notepad.Editor.getSelection(), at : Na__Notepad.Editor.getText().indexOf('Bottom'), focus : document.activeElement === Na__Notepad.Editor.element }))()")
    check('0.3b ...and the caret waits at the start of the line below the card, in the note', r['caret'] == {'start': r['at'], 'end': r['at']} and r['focus'], r)
    ev(page, "Na__Notepad.Editor.element.focus()")
    page.keyboard.press("Control+z")
    r = ev(page, "Na__Notepad.Editor.getText().indexOf('[1, 2, 3]') !== -1")
    check('0.4 Ctrl+Z in the note takes the viewer\'s save back in one step', r)

    ev(page, HELPERS)
    ev(page, "(async () => { __T.load(__T.NOTE, 'M1'); await __T.paint(); })()")

    # -------------------------------------------------------------------------
    # 1. Loading and drawing
    # -------------------------------------------------------------------------
    r = ev(page, """(() => {
      const T = __T, NS = Na__Notepad, f = T.field();
      const list = NS.Cards.list();
      const els = [0, 1].map(n => T.cardEl(n));
      const anchors = Array.from(document.querySelectorAll('.na-notepad__card-anchor'));
      const lh = parseFloat(getComputedStyle(f).lineHeight);
      return {
        cards : T.cards(), full : T.full() === T.NOTE, pua : /[\\uE000-\\uF8FF]/.test(T.full()),
        kinds : list.map(c => c.kind).join(), labels : list.map(c => c.label).join(),
        refs : list.map(c => c.ref + '|' + c.detail).join(),
        imageExtras : list[0] && (list[0].imageId + '|' + list[0].caption),
        source : list[1] && list[1].source === T.CAMERA,
        els : els.length, anchors : anchors.length,
        tops : els.map((el, i) => Math.abs(parseFloat(el.style.top) - (anchors[i].offsetTop + 1))),
        heights : els.map(el => el.getBoundingClientRect().height), lh,
        widths : els.map(el => el.getBoundingClientRect().width / f.clientWidth),
        iconSrc : NS.Cards.iconSrc('camera'),
        iconsLoaded : els.map(el => el.querySelector('img').getAttribute('src')).join()
      };
    })()""")
    check('1.1 a picture line and a camera capture load as two cards', r['cards'] == 2, r)
    check('1.2 getText() is the full note, exactly as loaded, with no card characters', r['full'] and not r['pua'], r)
    check('1.3 Cards.list(): kinds and labels in order (Image 01, Camera 01)', r['kinds'] == 'image,camera' and r['labels'] == 'Image 01,Camera 01', r)
    check('1.4 card words: id and caption; scene and time', r['refs'] == 'IMG_8b2d4e10|Front gable,PM02__FrontRightWide__|10-Dec-2026 12:15', r['refs'])
    check('1.5 list() carries imageId, caption and the full source', r['imageExtras'] == 'IMG_8b2d4e10|Front gable' and r['source'], r)
    check('1.6 every card is drawn on the line of its character', r['els'] == 2 and r['anchors'] == 2 and max(r['tops']) < 0.5, r)
    check('1.7 every card is one line tall, the same height', len(set(round(h) for h in r['heights'])) == 1 and abs(r['heights'][0] - (r['lh'] - 2)) < 1, r)
    check('1.8 every card spans the text width', min(r['widths']) > 0.85, r['widths'])
    check('1.9 iconSrc names the designer\'s file', r['iconSrc'] == '01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardCamera__.svg', r['iconSrc'])
    SHOTS.mkdir(parents=True, exist_ok=True)
    page.screenshot(path=str(SHOTS / "cards_loaded.png"))

    # -------------------------------------------------------------------------
    # 2. The keyboard
    # -------------------------------------------------------------------------
    i0 = ev(page, "__T.cardAt(0)")
    ev(page, f"__T.caret({i0})")
    page.keyboard.press("ArrowRight")
    r = ev(page, f"""(() => ({{ sel : __T.sel(), caretFull : Na__Notepad.Editor.getSelection().start,
        blockEnd : __T.NOTE.indexOf(__T.IMAGE) + __T.IMAGE.length,
        after : __T.cardEl(0).classList.contains('na-notepad__card--caret-after') }}))()""")
    check('2.1 ArrowRight steps over a card in one press', r['sel'] == [i0 + 1, i0 + 1], r)
    check('2.2 getSelection() gives the full-text offset at the end of the block', r['caretFull'] == r['blockEnd'], r)
    check('2.3 the card shows the caret at its Right edge', r['after'], r)
    page.keyboard.press("ArrowLeft")
    check('2.4 ArrowLeft steps back over it', ev(page, "__T.sel()") == [i0, i0])

    ev(page, f"__T.caret({i0 + 1})")
    page.keyboard.type("x")
    r = ev(page, f"(() => ({{ line : __T.lineOf(__T.view(), {i0}), full : __T.full(), cards : __T.cards(), sel : __T.sel() }}))()")
    check('2.5 typing straight after a card goes onto a new line', r['line'] == ev(page, f"__T.view()[{i0}]") and (ev(page, "__T.IMAGE") + "\nx\nMiddle") in r['full'], r)
    check('2.6 ...the caret stays after the typed letter', r['sel'] == [i0 + 3, i0 + 3], r)
    page.keyboard.press("Control+z")
    ev(page, "__T.paint()")
    check('2.7 Ctrl+Z takes the typing back', ev(page, "__T.full() === __T.NOTE"), ev(page, "JSON.stringify(__T.full().slice(0, 120))"))

    ev(page, f"__T.caret({i0})")
    page.keyboard.type("y")
    r = ev(page, "__T.full()")
    check('2.8 typing straight before a card goes on its own line above it', ("Line one text\ny\n" + ev(page, "__T.IMAGE")) in r, r[:120])
    page.keyboard.press("Control+z")
    check('2.9 ...and Ctrl+Z takes it back', ev(page, "__T.full() === __T.NOTE"))

    ev(page, f"__T.caret({i0 + 1})")
    page.keyboard.press("Backspace")
    r = ev(page, "({ cards : __T.cards(), hasImage : __T.full().indexOf(__T.IMAGE) !== -1 })")
    check('2.10 Backspace straight after a card removes the whole block', r['cards'] == 1 and not r['hasImage'], r)
    page.keyboard.press("Control+z")
    ev(page, "__T.paint()")
    r = ev(page, "({ cards : __T.cards(), same : __T.full() === __T.NOTE, drawn : document.querySelectorAll('.na-notepad__card').length })")
    check('2.11 Ctrl+Z brings the card back whole, and it is drawn again', r['cards'] == 2 and r['same'] and r['drawn'] == 2, r)

    i1 = ev(page, "__T.cardAt(1)")
    ev(page, f"__T.caret({i1})")
    page.keyboard.press("Delete")
    r = ev(page, "({ cards : __T.cards(), hasCamera : __T.full().indexOf('Camera__Eye') !== -1 })")
    check('2.12 Delete straight before a card removes the whole block', r['cards'] == 1 and not r['hasCamera'], r)
    page.keyboard.press("Control+z")
    check('2.13 Ctrl+Z brings the camera back', ev(page, "__T.full() === __T.NOTE"))

    ev(page, f"__T.caret({i0 + 2})")
    page.keyboard.press("Backspace")
    r = ev(page, "(async () => { await __T.paint(); return { sel : __T.sel(), same : __T.full() === __T.NOTE, selected : __T.cardEl(0).classList.contains('na-notepad__card--selected') }; })()")
    check('2.14 Backspace at the start of the line below a card selects the card, joins nothing', r['sel'] == [i0, i0 + 1] and r['same'], r)
    check('2.15 a selection covering a card shows the card selected', r['selected'], r)
    ev(page, f"__T.caret({i0 - 1})")
    page.keyboard.press("Delete")
    r = ev(page, "({ sel : __T.sel(), same : __T.full() === __T.NOTE })")
    check('2.16 Delete at the end of the line above a card selects it, joins nothing', r['sel'] == [i0, i0 + 1] and r['same'], r)
    ev(page, f"__T.caret({i0 + 1})")
    page.keyboard.press("Delete")
    r = ev(page, "({ sel : __T.sel(), same : __T.full() === __T.NOTE })")
    check('2.17 Delete straight after a card steps to the next line, joins nothing', r['sel'] == [i0 + 2, i0 + 2] and r['same'], r)

    # -------------------------------------------------------------------------
    # 3. Paste, copy, cut (synthetic clipboard events only)
    # -------------------------------------------------------------------------
    r = ev(page, """(() => {
      const T = __T; const at = T.view().indexOf('Middle') + 3; T.caret(at);
      const plain = T.clip('paste', 'plain words');
      const crlf = T.clip('paste', 'two\\r\\nlines');
      const crlfIn = T.full().indexOf('Midtwo\\nlinesdle') !== -1;
      document.execCommand('undo');
      T.caret(T.cardAt(0) + 1);
      const beside = T.clip('paste', 'beside');
      const besideIn = T.full().indexOf(T.IMAGE + '\\nbeside\\nMiddle') !== -1;
      document.execCommand('undo');
      return { plain : plain.prevented, crlf : crlf.prevented && crlfIn, beside : beside.prevented && besideIn, same : T.full() === T.NOTE };
    })()""")
    check('3.0 a plain text paste is left to the browser; Windows line ends and a paste beside a card are not', not r['plain'] and r['crlf'] and r['beside'] and r['same'], r)
    r = ev(page, """(async () => {
      const T = __T; const end = T.view().indexOf('End line') + 'End line'.length;
      T.caret(end);
      const before = T.full();
      const out = T.clip('paste', '\\n' + T.OBJECTS + '\\n' + '![](nbimg:IMG_1f00a7c3)');
      await T.paint();
      const after = T.full(); const cards = T.cards();
      document.execCommand('undo');
      await T.paint();
      return { prevented : out.prevented, cards, full : after === before + '\\n' + T.OBJECTS + '\\n![](nbimg:IMG_1f00a7c3)\\n', undone : T.full() === before, list : Na__Notepad.Cards.list().map(c => c.label).join() };
    })()""")
    check('3.1 a pasted capture block and token line fold at once', r['prevented'] and r['cards'] == 4, r)
    check('3.2 ...the note holds exactly the pasted text (plus a line below the last card)', r['full'], r)
    check('3.3 ...and one Ctrl+Z takes the whole paste away', r['undone'], r)

    r = ev(page, """(() => {
      const T = __T; const a = T.view().indexOf('Line one'); const b = T.view().indexOf('Middle');
      T.select(a, b);
      const copy = T.clip('copy');
      return { prevented : copy.prevented, text : copy.text, want : 'Line one text\\n' + T.IMAGE + '\\n', same : T.full() === T.NOTE };
    })()""")
    check('3.4 Copy over a card gives the full text, never a card character', r['prevented'] and r['text'] == r['want'] and r['same'], r)
    r = ev(page, """(async () => {
      const T = __T; const a = T.view().indexOf('Line one'); const b = T.view().indexOf('Middle');
      T.select(a, b);
      const cut = T.clip('cut');
      const gone = T.full() === T.NOTE.replace('Line one text\\n' + T.IMAGE + '\\n', '');
      document.execCommand('undo'); await T.paint();
      return { text : cut.text, gone, back : T.full() === T.NOTE, cards : T.cards() };
    })()""")
    check('3.5 Cut over a card gives the full text and takes it out', r['text'].startswith('Line one text\n![Front gable]') and r['gone'], r)
    check('3.6 ...Ctrl+Z puts it back as a card', r['back'] and r['cards'] == 2, r)

    # -------------------------------------------------------------------------
    # 4. Capture Camera, then a picture paste: the caret rule (contract 2.8)
    # -------------------------------------------------------------------------
    r = ev(page, """(async () => {
      const T = __T, NS = Na__Notepad;
      const at = T.view().indexOf('Middle words') + 'Middle words'.length;
      T.caret(at); T.field().blur();
      NS.Capture.onResult({ ok : true, kind : 'camera', text : T.CAMERA2, message : 'ok' });
      await T.paint();
      const v = T.view(); const [s, e] = T.sel();
      const caretFull = NS.Editor.getSelection().start;
      const full = T.full();
      const lineBelow = v[s - 1] === '\\n' && /[\\uE000-\\uF8FF]/.test(v[s - 2]);
      const snap = { start : caretFull, end : caretFull, text : full, token : NS.Editor.getModelToken() };
      NS.Images._insertTokens(['IMG_1f00a7c3'], snap);
      await T.paint();
      const after = T.full();
      return { lineBelow, cards : T.cards(), cameraIntact : after.indexOf(T.CAMERA2 + '\\n') !== -1, tokenOwnLine : after.indexOf(T.CAMERA2 + '\\n![](nbimg:IMG_1f00a7c3)\\n') !== -1, labels : NS.Cards.list().map(c => c.label + ':' + c.ref).join() };
    })()""")
    check('4.1 after Capture Camera the caret waits at the start of the line below the new card', r['lineBelow'], r)
    check('4.2 a picture pasted next lands on its own line, never inside the capture', r['cameraIntact'] and r['tokenOwnLine'] and r['cards'] == 4, r)
    check('4.3 numbers count per kind in order; a capture with no scene reads Live view', r['labels'] == 'Image 01:IMG_8b2d4e10,Camera 01:Live view,Image 02:IMG_1f00a7c3,Camera 02:PM02__FrontRightWide__', r['labels'])

    # -------------------------------------------------------------------------
    # 5. The viewer's road in and out
    # -------------------------------------------------------------------------
    ev(page, "(async () => { __T.load(__T.NOTE, 'M1b'); await __T.paint(); })()")
    box = ev(page, "(() => { const r = __T.cardEl(1).getBoundingClientRect(); return { x : r.left + 60, y : r.top + r.height / 2 }; })()")
    page.mouse.click(box['x'], box['y'])
    r = ev(page, "({ n : __T.viewer.opened.length, card : __T.viewer.opened[0] && __T.viewer.opened[0].card, focus : document.activeElement === __T.field() })")
    check('5.1 a real click on a card opens the viewer on that card', r['n'] == 1 and r['card']['kind'] == 'camera' and r['card']['id'].startswith('card-'), r)
    r = ev(page, """(async () => {
      const T = __T; const h = T.viewer.opened[0].handlers;
      const edited = T.CAMERA.replace('[1, 2, 3]', '[4, 5, 6]');
      const ok = h.onSave(edited); await T.paint();
      const saved = T.full() === T.NOTE.replace(T.CAMERA, edited) && T.cards() === 2;
      document.execCommand('undo'); await T.paint();
      const undone = T.full() === T.NOTE;
      return { ok, saved, undone };
    })()""")
    check('5.2 onSave replaces the block and it folds again', r['ok'] and r['saved'], r)
    check('5.3 ...as one undoable edit', r['undone'], r)
    r = ev(page, """(async () => {
      const T = __T, NS = Na__Notepad; const id = NS.Cards.list()[1].id;
      const ok = NS.Cards.updateSource(id, '#### Camera Capture: broken\\nno fence any more'); await T.paint();
      const plain = T.cards() === 1 && T.full().indexOf('no fence any more') !== -1;
      document.execCommand('undo'); await T.paint();
      const img = NS.Cards.list()[0].id;
      const removed = NS.Cards.remove(img); await T.paint();
      const gone = T.full() === T.NOTE.replace(T.IMAGE + '\\n', '');
      document.execCommand('undo'); await T.paint();
      return { ok, plain, removed, gone, back : T.full() === T.NOTE };
    })()""")
    check('5.4 a save that no longer folds shows as plain text', r['ok'] and r['plain'], r)
    check('5.5 Remove from note takes the block and its line', r['removed'] and r['gone'], r)
    check('5.6 ...and Ctrl+Z brings it back', r['back'], r)

    # -------------------------------------------------------------------------
    # 6. A model switch, the saved text, Remove Unused
    # -------------------------------------------------------------------------
    r = ev(page, """(async () => {
      const T = __T, NS = Na__Notepad;
      T.viewer.open = true; T.viewer.closed = [];
      T.caret(T.view().length); document.execCommand('insertText', false, ' more');
      NS.Editor.receiveNotes({ text : 'Other model\\n' + T.IMAGE, modelToken : 'M2', modelTitle : 'Two' });
      await T.paint();
      const saved = window.Na__NotepadStub.calls.filter(c => c.name === 'Na__Notepad__Core__SaveNotes').pop();
      return { closed : T.viewer.closed.length === 1 && T.viewer.closed[0].discard === true,
               savedOld : saved && saved.payload.modelToken === 'M1b' && saved.payload.text === T.NOTE + ' more',
               cards : T.cards(), drawn : document.querySelectorAll('.na-notepad__card').length };
    })()""")
    check('6.1 a model switch closes the viewer with discard', r['closed'], r)
    check('6.2 the old model\'s last words are saved to it, in full', r['savedOld'], r)
    check('6.3 the new model\'s note shows its own card', r['cards'] == 1 and r['drawn'] == 1, r)
    r = ev(page, """(async () => {
      const T = __T, NS = Na__Notepad, stub = window.Na__ImageStoreStub;
      const before = stub.calls.length;
      NS.Images.removeUnused(['IMG_8b2d4e10', 'IMG_1f00a7c3']);
      await new Promise(r => setTimeout(r, 300));
      const call = stub.calls.slice(before).find(c => c.name === 'RemoveUnused');
      return { ids : call && call.payload && call.payload.ids, text : call && call.payload && call.payload.text === T.full() };
    })()""")
    check('6.4 Remove Unused counts a picture folded in a card as in use', r['ids'] == ['IMG_1f00a7c3'] and r['text'], r)

    # -------------------------------------------------------------------------
    # 7. Offsets for the other systems (SPELL's right click, drops)
    # -------------------------------------------------------------------------
    r = ev(page, """(async () => {
      const T = __T, NS = Na__Notepad;
      T.load(T.NOTE + '\\nThe leadwork was finsihed.', 'M3'); await T.paint();
      const full = T.full(); const at = full.indexOf('finsihed') + 3;
      const p = NS.Editor.pointFromOffset(at);
      const back = NS.Editor.offsetFromPoint(p.x + 1, p.y - 6);
      const word = NS.Editor.wordAt(back);
      const cardRect = T.cardEl(1).getBoundingClientRect();
      const under = NS.Editor.offsetFromPoint(cardRect.left + 200, cardRect.top + cardRect.height / 2);
      const camStart = full.indexOf('#### Camera'), camEnd = camStart + T.CAMERA.length;
      NS.Editor.setSelection(camStart + 10, camStart + 20);
      const widened = NS.Editor.getSelection();
      return { word : word && word.word, back, at, under, camStart, camEnd, widened };
    })()""")
    check('7.1 pointFromOffset and offsetFromPoint agree past two cards (SPELL right click)', r['word'] == 'finsihed', r)
    check('7.2 a point over a card reads the text under it: the card\'s edge, never inside it', r['under'] in (r['camStart'], r['camEnd']), r)
    check('7.3 setSelection inside a block widens to the whole card', r['widened'] == {'start': r['camStart'], 'end': r['camEnd']}, r)

    # -------------------------------------------------------------------------
    # 7b. SPELL's real right-click menu below two cards (no Copy, Cut or Paste)
    # -------------------------------------------------------------------------
    page.wait_for_function("Na__Notepad.Spell && Na__Notepad.Spell.ready === true", timeout=20000)
    ev(page, "(async () => { __T.load(__T.NOTE + '\\nThe leadwork was finsihed.', 'M3b'); await __T.paint(); await __T.paint(); })()")
    pt = ev(page, "(() => { const full = __T.full(); const p = Na__Notepad.Editor.pointFromOffset(full.indexOf('finsihed') + 3); return { x : p.x + 1, y : p.y - 6 }; })()")
    page.mouse.click(pt['x'], pt['y'], button="right")
    page.wait_for_selector(".Na__Notepad__ContextMenu__Item--Suggestion", timeout=5000)
    r = ev(page, "(() => ({ items : Array.from(document.querySelectorAll('.Na__Notepad__ContextMenu__Item--Suggestion')).map(b => b.textContent), caret : Na__Notepad.Editor.getSelection(), at : __T.full().indexOf('finsihed') }))()")
    check('7.4 a right click on a word below two cards names that word (suggestions shown)', 'finished' in ''.join(r['items']), r)
    check('7.5 ...and moves the caret to it in full-text offsets', r['at'] <= r['caret']['start'] <= r['at'] + 8, r)
    page.locator(".Na__Notepad__ContextMenu__Item--Suggestion", has_text="finished").first.click()
    r = ev(page, "(async () => { await __T.paint(); return { full : __T.full(), cards : __T.cards() }; })()")
    check('7.6 picking the suggestion fixes that word and nothing else', r['full'] == ev(page, "__T.NOTE") + "\nThe leadwork was finished." and r['cards'] == 2, r['full'][-60:])
    ev(page, "(() => { const f = __T.full(); Na__Notepad.Editor.setSelection(f.indexOf('Middle'), f.indexOf('Middle')); })()")
    page.keyboard.press("Shift+F10")
    page.wait_for_selector(".Na__Notepad__ContextMenu", timeout=5000)
    r = ev(page, "(() => { const m = document.querySelector('.Na__Notepad__ContextMenu').getBoundingClientRect(); const p = Na__Notepad.Editor.pointFromOffset(__T.full().indexOf('Middle')); return { mx : m.left, my : m.top, px : p.x, py : p.y }; })()")
    check('7.7 the menu opened from the keyboard sits at the caret below the cards', abs(r['mx'] - r['px']) < 30 and abs(r['my'] - r['py']) < 30, r)
    page.keyboard.press("Escape")

    # -------------------------------------------------------------------------
    # 8. 200 cards stay quick
    # -------------------------------------------------------------------------
    r = ev(page, """(async () => {
      const T = __T, NS = Na__Notepad; const parts = [];
      for (let i = 0; i < 100; i++) { parts.push('Note ' + i); parts.push(T.CAMERA.replace('PM02', 'PM' + i)); parts.push('![Shot ' + i + '](nbimg:IMG_' + (0x10000000 + i).toString(16) + ')'); }
      const text = parts.join('\\n');
      let t0 = performance.now();
      T.load(text, 'M200');
      const loadMs = performance.now() - t0;
      await T.paint();
      t0 = performance.now(); NS.Cards.layout(); const layoutMs = performance.now() - t0;
      T.caret(T.view().length);
      t0 = performance.now();
      for (let i = 0; i < 20; i++) document.execCommand('insertText', false, 'a');
      const keyMs = (performance.now() - t0) / 20;
      await T.paint();
      return { cards : T.cards(), drawn : document.querySelectorAll('.na-notepad__card').length, loadMs, layoutMs, keyMs, same : T.full() === text + '\\n' + 'a'.repeat(20) };
    })()""")
    check('8.1 a 200-card note loads as 200 drawn cards (typing after the last card starts a line)', r['cards'] == 200 and r['drawn'] == 200 and r['same'], r)
    check('8.2 loading it takes under 300 ms (%.1f ms)' % r['loadMs'], r['loadMs'] < 300, r)
    check('8.3 placing 200 cards takes under 60 ms (%.1f ms)' % r['layoutMs'], r['layoutMs'] < 60, r)
    check('8.4 each key takes under 25 ms (%.1f ms)' % r['keyMs'], r['keyMs'] < 25, r)

    # -------------------------------------------------------------------------
    # 9. Nothing broke
    # -------------------------------------------------------------------------
    ev(page, "(async () => { __T.load(__T.NOTE + '\\n' + __T.OBJECTS + '\\nThe leadwork was finsihed.', 'M4'); await __T.paint(); })()")
    page.screenshot(path=str(SHOTS / "cards_three_kinds.png"))
    r = ev(page, "({ errors : window.__naErrors, failed : Na__Notepad.Boot.failed || [] })")
    check('9.1 no page errors and nothing failed to load', not r['errors'] and not r['failed'], r)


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
