# =============================================================================
# NA SKETCHUP NOTEPAD - DEV TESTS - BLOCK VIEWER PAGE TESTS (HEADLESS EDGE)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__DevTests__BlockViewer__Page__.py
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : Proves the Block Viewer in headless Microsoft Edge with real
#              keys and clicks: part 1 in its harness (camera, objects and
#              picture cards, every button and key), part 2 on CORE's real
#              page with the stub bridge (?devtest=1)
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - Part 1, the harness: open over the Notes panel with the tab bar in view,
#   the words and icon, the source exactly as stored, the JSON check line,
#   Save with a JSON error, Save with nothing changed, Esc and Cancel asking
#   first, Ctrl+Enter, Tab and Shift+Tab, Ctrl+S left alone, Copy, Remove
#   behind its question, a refused save, a second card while edited, the
#   model-switch close, a tab switch keeping edits, the objects card, the
#   picture card (caption, Copy picture, Show in Images tab, Remove, a
#   missing picture).
# - Part 2, the real page: the viewer's files are added to CORE's page when
#   its manifest does not list them yet; a camera card and the stub's own
#   picture open over the real editor and its cards.
# - NEVER THE REAL CLIPBOARD: execCommand copy, cut and paste and
#   navigator.clipboard are replaced before any page script runs, and
#   Windows' clipboard sequence number must be the same at the end.
# - --fault NAME runs part 1 against a changed copy of the viewer, to prove
#   the tests bite: it must FAIL.
#
# RUN:  python Na__SketchUpNotepad__DevTests__BlockViewer__Page__.py [--fault NAME] [screenshot folder]
#       10-Dec-2026: 80 passed, 0 failed. Each of the four --fault runs FAILS (2 to 4
#       checks, or part 1 stopping early), as it must. The clipboard counter can
#       also move if Adam copies something while it runs: run it again then.
#
# =============================================================================

import ctypes
import shutil
import sys
import tempfile
from pathlib import Path

from playwright.sync_api import sync_playwright

MODULES = Path(__file__).resolve().parents[1]
HARNESS = MODULES / "96__DevTests" / "Na__SketchUpNotepad__DevTests__BlockViewer__Harness__.html"
PAGE    = (MODULES / "Na__SketchUpNotepad__UiLayout__.html").as_uri() + "?devtest=1"
VIEWER  = "02__Src__AppModules/70__System__BlockViewer/Na__SketchUpNotepad__BlockViewer__Main__.js"
STYLE   = "03__Style__AppStylesheets/Na__SketchUpNotepad__Style__BlockViewer__.css"

FAULTS = {                                                               # name -> (find, replace) in the viewer's source
    "save-blocked-by-json" : ("if (!Na__BlockViewer__IsDirty()) { Na__BlockViewer__Close(); return true; }\n        const text",
                              "if (!Na__BlockViewer__IsDirty()) { Na__BlockViewer__Close(); return true; }\n        if (s.Check && s.Check.getAttribute('data-na-kind') === 'error') return false;\n        const text"),
    "caption-unsafe"       : (".replace(/\\]/g, ')')", ""),
    "cancel-never-asks"    : ("if (!Na__BlockViewer__IsDirty()) { Na__BlockViewer__Close(); return true; }\n        Na__BlockViewer__Ask(", "{ Na__BlockViewer__Close(); return true; }\n        Na__BlockViewer__Ask("),
    "ctrl-s-saves"         : ("Na__BlockViewer__Say(Na__BlockViewer__Words('NoCtrlS'), 'info');", "Na__BlockViewer__Save();"),
}

CLIPBOARD_STAND_IN = r"""
(() => {
  window.Na__ClipboardStandIn = { calls: [] };
  const real = document.execCommand.bind(document);
  document.execCommand = function (command, ui, value) {
    const name = String(command).toLowerCase();
    if (name === 'copy' || name === 'cut' || name === 'paste') {
      const el = document.activeElement;
      const text = (el && typeof el.selectionStart === 'number') ? el.value.slice(el.selectionStart, el.selectionEnd) : String(window.getSelection());
      window.Na__ClipboardStandIn.calls.push({ command: name, text: text });
      if (window.Na__Harness) window.Na__Harness.copies.push({ command: name, text: text });
      return true;
    }
    return real(command, ui, value);
  };
  const fake = { writeText: async (t) => { window.Na__ClipboardStandIn.calls.push({ command: 'writeText', text: t }); },
                 readText: async () => '', write: async () => {}, read: async () => [] };
  try { Object.defineProperty(navigator, 'clipboard', { configurable: true, get: () => fake }); } catch (e) {}
})();
"""

def main():
    args   = sys.argv[1:]
    fault  = None
    if "--fault" in args:
        i = args.index("--fault")
        fault = args[i + 1]
        del args[i:i + 2]
    shots = Path(args[0]) if args else Path(tempfile.gettempdir()) / "Na__SketchUpNotepad__BlockViewerShots"
    shots.mkdir(parents=True, exist_ok=True)

    harness = HARNESS
    temp    = None
    if fault:
        find, replace = FAULTS[fault]
        source = (MODULES / VIEWER).read_text(encoding="utf-8")
        if find not in source:
            print("FAULT NOT APPLIED: " + fault)
            return 2
        temp = Path(tempfile.mkdtemp(prefix="Na__BlockViewerFault__"))
        for rel in [VIEWER, STYLE, "03__Style__AppStylesheets/Na__SketchUpNotepad__Style__Main__.css",
                    "96__DevTests/Na__SketchUpNotepad__DevTests__BlockViewer__Harness__.html"]:
            (temp / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(MODULES / rel, temp / rel)
        (temp / VIEWER).write_text(source.replace(find, replace, 1), encoding="utf-8")
        harness = temp / "96__DevTests" / "Na__SketchUpNotepad__DevTests__BlockViewer__Harness__.html"

    seq_before = ctypes.windll.user32.GetClipboardSequenceNumber()
    results    = []
    errors     = []
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)

        # ---------------------------------------------------------------- Part 1
        page = browser.new_page(viewport={"width": 660, "height": 720})
        page.add_init_script(CLIPBOARD_STAND_IN)
        page.on("pageerror", lambda e: errors.append("harness: " + str(e)))
        page.goto(harness.as_uri())
        results += guarded(part1, page, shots)
        page.close()

        # ---------------------------------------------------------------- Part 2
        if not fault:
            page = browser.new_page(viewport={"width": 660, "height": 900})
            page.add_init_script(CLIPBOARD_STAND_IN)
            page.on("pageerror", lambda e: errors.append("page: " + str(e)))
            page.goto(PAGE)
            results += guarded(part2, page, shots)
            page.close()
        browser.close()

    seq_after = ctypes.windll.user32.GetClipboardSequenceNumber()
    results.append({"label": "30.1 Windows' clipboard untouched (sequence number the same)", "ok": seq_before == seq_after, "extra": f"{seq_before} -> {seq_after}"})
    results.append({"label": "30.2 no page script errors", "ok": not errors, "extra": "; ".join(errors)})
    if temp:
        shutil.rmtree(temp, ignore_errors=True)

    failed = [r for r in results if not r["ok"]]
    for r in results:
        print(("PASS " if r["ok"] else "FAIL ") + r["label"] + ("" if r["ok"] or not r.get("extra") else "  [" + str(r["extra"]) + "]"))
    print(f"\n{len(results) - len(failed)} passed, {len(failed)} failed" + (f"  (fault: {fault})" if fault else ""))
    print("Screenshots: " + str(shots))
    return 1 if failed else 0


def txt(page, selector):
    """The text of an element, or '' when it is not there (a fault closed the panel)."""
    return page.evaluate("(s) => { const e = document.querySelector(s); return e ? e.innerText : ''; }", selector)


def guarded(part, page, shots):
    """Run a part; an exception (a missing button after a fault) is one FAIL, not a crash."""
    page.set_default_timeout(3000)
    try:
        return part(page, shots)
    except Exception as error:                                           # noqa: BLE001 - any stop is a failure to report
        return [{"label": part.__name__ + " stopped early", "ok": False, "extra": str(error).splitlines()[0]}]


def part1(page, shots):
    """The harness: every button and key, three kinds of card."""
    out = []

    def check(label, cond, extra=None):
        out.append({"label": label, "ok": bool(cond), "extra": extra})

    js = lambda expr: page.evaluate(expr)
    reset = """() => { const V = Na__Notepad.BlockViewer, H = Na__Harness; if (V.isOpen()) V.close({ discard: true });
                       H.saves.length = 0; H.removes.length = 0; H.status.length = 0; H.copies.length = 0; H.answer = true;
                       H.imageCopies.length = 0; H.selected.length = 0; H.tabs.length = 0; H.bridge.length = 0; H.bridgeOn = false;
                       Na__Notepad.Tabs.show('notes'); }"""
    root = "#Na__Notepad__BlockViewer"
    btn  = lambda name: f"{root} [data-na-action='{name}']"
    code = f"{root} .na-notepad__viewer-code"

    # 1. Opening a camera card
    page.evaluate(reset)
    check("1.1 open() answers true and isOpen()", js("Na__Harness.openCamera()") and js("Na__Notepad.BlockViewer.isOpen()"))
    geo = js("""() => { const v = document.getElementById('Na__Notepad__BlockViewer').getBoundingClientRect();
                        const p = document.getElementById('Na__Notepad__Panel__Notes').getBoundingClientRect();
                        const t = document.querySelector('.na-notepad__tabs').getBoundingClientRect();
                        return { inside: !!document.querySelector('#Na__Notepad__Panel__Notes > #Na__Notepad__BlockViewer'),
                                 cover: Math.abs(v.top - p.top) < 1 && Math.abs(v.bottom - p.bottom) < 1 && Math.abs(v.left - p.left) < 1 && Math.abs(v.right - p.right) < 1,
                                 tabsClear: t.bottom <= v.top,
                                 onTop: document.elementFromPoint(p.left + p.width / 2, p.top + p.height / 2).closest('#Na__Notepad__BlockViewer') !== null }; }""")
    check("1.2 the panel sits in the Notes panel and covers it exactly", geo["inside"] and geo["cover"], geo)
    check("1.3 the tab bar stays in view above it", geo["tabsClear"], geo)
    check("1.4 the panel is on top of the editor", geo["onTop"], geo)
    check("1.5 header words", txt(page, f"{root} .na-notepad__viewer-title") == "Camera 01 · PM02__FrontRightWide__ · 10-Dec-2026 12:15")
    check("1.6 header icon from Cards.iconSrc", page.get_attribute(f"{root} .na-notepad__viewer-icon", "src").endswith("01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardCamera__.svg"))
    check("1.7 the source is exactly as stored", js(f"document.querySelector(\"{code}\").value === Na__Harness.cameraSource"))
    check("1.8 the focus is in the source, at the top", js(f"() => {{ const c = document.querySelector(\"{code}\"); return document.activeElement === c && c.selectionStart === 0; }}"))
    check("1.9 the check line reads correctly", txt(page, f"{root} .na-notepad__viewer-check") == "JSON reads correctly")
    check("1.10 no Edited mark yet", js(f"document.querySelector('{root} .na-notepad__viewer-dirty').hidden"))
    page.screenshot(path=str(shots / "01__Camera__Open.png"))

    # 2. Breaking the JSON warns, Save still saves
    page.click(code)
    page.keyboard.press("Control+End")
    page.keyboard.press("ArrowUp")
    page.keyboard.press("End")
    page.keyboard.type(",")                                                  # a comma after the closing inner brace: line 11 of 12
    check("2.1 the check line names the broken line", txt(page, f"{root} .na-notepad__viewer-check") == "JSON error at line 11",
          txt(page, f"{root} .na-notepad__viewer-check"))
    check("2.2 the error line is in the error colour", js(f"getComputedStyle(document.querySelector('{root} .na-notepad__viewer-check')).color") == "rgb(163, 59, 43)")
    check("2.3 the Edited mark shows", not js(f"document.querySelector('{root} .na-notepad__viewer-dirty').hidden"))
    page.screenshot(path=str(shots / "02__Camera__JsonError.png"))
    page.click(btn("save"))
    saved = js("Na__Harness.saves")
    check("2.4 Save with a JSON error still saves (warns, never blocks)", len(saved) == 1 and saved[0].endswith("}\n},\n```") , saved[-1][-20:] if saved else None)
    check("2.5 the panel closes after Save", not js("Na__Notepad.BlockViewer.isOpen()") and js("!document.getElementById('Na__Notepad__BlockViewer')"))
    check("2.6 the note has the focus back", js("document.activeElement === document.getElementById('Na__Notepad__Editor__Field')"))
    check("2.7 the Notes panel loses its frame class on close", not js("document.getElementById('Na__Notepad__Panel__Notes').classList.contains('na-notepad__panel--has-viewer')"))
    check("2.8 no 'dropped' line after a save", not any("dropped" in s["message"] for s in js("Na__Harness.status")))

    # 3. Save with nothing changed makes no edit
    page.evaluate(reset)
    js("Na__Harness.openCamera()")
    page.click(btn("save"))
    check("3.1 Save with nothing changed closes and calls no onSave", not js("Na__Notepad.BlockViewer.isOpen()") and js("Na__Harness.saves.length") == 0)

    # 4. Esc and Cancel ask first when edited
    page.evaluate(reset)
    js("Na__Harness.openCamera()")
    page.keyboard.press("Escape")
    check("4.1 Esc with nothing changed closes at once", not js("Na__Notepad.BlockViewer.isOpen()"))
    js("Na__Harness.openCamera()")
    page.keyboard.type("x")
    page.keyboard.press("Escape")
    check("4.2 Esc when edited asks first; the panel stays", js("Na__Notepad.BlockViewer.isOpen()") and page.is_visible(f"{root} .na-notepad__viewer-confirm"))
    check("4.3 the question names the block", "Discard your changes to Camera 01?" in txt(page, f"{root} .na-notepad__viewer-confirm"))
    check("4.4 the safe answer has the focus", js("document.activeElement && document.activeElement.getAttribute('data-na-action') === 'confirm-no'"))
    page.screenshot(path=str(shots / "03__Camera__AskDiscard.png"))
    page.keyboard.press("Escape")
    check("4.5 a second Esc answers No: the question goes, the edit stays", js("Na__Notepad.BlockViewer.isOpen()") and not page.is_visible(f"{root} .na-notepad__viewer-confirm")
          and js(f"document.querySelector(\"{code}\").value.startsWith('x####')"))
    page.click(btn("cancel"))
    page.click(btn("confirm-yes"))
    check("4.6 Cancel, then Discard, closes without saving", not js("Na__Notepad.BlockViewer.isOpen()") and js("Na__Harness.saves.length") == 0)
    check("4.7 discarding on purpose says nothing about dropped work", not any("dropped" in s["message"] for s in js("Na__Harness.status")))

    # 5. Ctrl+Enter saves; Ctrl+S never does
    page.evaluate(reset)
    js("Na__Harness.openCamera()")
    page.keyboard.type("y")
    prevented = js("""() => { const ev = new KeyboardEvent('keydown', { key: 's', ctrlKey: true, bubbles: true, cancelable: true });
                              document.querySelector("#Na__Notepad__BlockViewer .na-notepad__viewer-code").dispatchEvent(ev); return ev.defaultPrevented; }""")
    check("5.1 Ctrl+S is swallowed in the panel", prevented)
    check("5.2 Ctrl+S saves nothing and leaves the panel open", js("Na__Harness.saves.length") == 0 and js("Na__Notepad.BlockViewer.isOpen()"))
    check("5.3 Ctrl+S explains itself in the status line", "Ctrl+Enter saves" in js("Na__Harness.status.map(s => s.message).join('|')"))
    page.keyboard.press("Control+Enter")
    check("5.4 Ctrl+Enter saves the edited source", js("Na__Harness.saves.length") == 1 and js("Na__Harness.saves[0].startsWith('y####')"))

    # 6. Tab and Shift+Tab
    page.evaluate(reset)
    js("Na__Harness.openCamera()")
    page.keyboard.press("Tab")
    check("6.1 Tab puts four spaces at the caret, focus stays", js(f"document.querySelector(\"{code}\").value.startsWith('    ####')") and js(f"document.activeElement === document.querySelector(\"{code}\")"))
    page.keyboard.press("Shift+Tab")
    check("6.2 Shift+Tab takes them back", js(f"document.querySelector(\"{code}\").value === Na__Harness.cameraSource"))
    page.keyboard.press("Control+z")
    check("6.3 Ctrl+Z in the source undoes the outdent", js(f"document.querySelector(\"{code}\").value.startsWith('    ####')"))

    # 7. Copy goes through the copy route with the whole source
    page.evaluate(reset)
    js("Na__Harness.openCamera()")
    js(f"(() => {{ const c = document.querySelector(\"{code}\"); c.setSelectionRange(5, 9); }})()")
    page.click(btn("copy"))
    copies = js("Na__Harness.copies")
    check("7.1 Copy copies the whole source shown", len(copies) == 1 and copies[0]["command"] == "copy" and copies[0]["text"] == js("Na__Harness.cameraSource"))
    check("7.2 the selection comes back after Copy", js(f"(() => {{ const c = document.querySelector(\"{code}\"); return c.selectionStart === 5 && c.selectionEnd === 9; }})()"))
    check("7.3 the status line says Camera 01 copied", js("Na__Harness.status.some(s => s.message === 'Camera 01 copied.')"))
    js("""(() => { const real = document.execCommand; document.execCommand = function (c) { return String(c).toLowerCase() === 'copy' ? false : real.apply(document, arguments); };
                   window.__restoreExec = () => { document.execCommand = real; }; })()""")
    js("Na__Harness.bridgeOn = true")
    page.click(btn("copy"))
    check("7.4 a refused copy falls back to SPELL's Ruby callback", js("Na__Harness.bridge.length") == 1 and js("Na__Harness.bridge[0].name") == "Na__Notepad__Spell__ClipboardSetText"
          and js("Na__Harness.bridge[0].payload.text === Na__Harness.cameraSource"))
    js("Na__Harness.bridgeOn = false")
    page.click(btn("copy"))
    check("7.5 no browser copy and no SketchUp: an error line", js("Na__Harness.status[Na__Harness.status.length - 1].kind") == "error")
    js("window.__restoreExec()")

    # 8. Remove asks first
    page.evaluate(reset)
    js("Na__Harness.openCamera()")
    page.click(btn("remove"))
    check("8.1 Remove asks first, with Ctrl+Z's promise", "Ctrl+Z in the note brings it back" in txt(page, f"{root} .na-notepad__viewer-confirm") and js("Na__Harness.removes.length") == 0)
    page.click(btn("confirm-no"))
    check("8.2 Keep it leaves the panel open", js("Na__Notepad.BlockViewer.isOpen()") and js("Na__Harness.removes.length") == 0)
    page.click(btn("remove"))
    page.click(btn("confirm-yes"))
    check("8.3 Remove, Remove calls onRemove once and closes", js("Na__Harness.removes.length") == 1 and not js("Na__Notepad.BlockViewer.isOpen()"))

    # 9. Refusals from CORE keep the work
    page.evaluate(reset)
    js("Na__Harness.openCamera()")
    page.keyboard.type("z")
    js("Na__Harness.answer = false")
    page.click(btn("save"))
    check("9.1 a refused save keeps the panel and the edit", js("Na__Notepad.BlockViewer.isOpen()") and js(f"document.querySelector(\"{code}\").value.startsWith('z')"))
    check("9.2 and says so as an error", js("Na__Harness.status[Na__Harness.status.length - 1].kind") == "error")
    page.click(btn("remove"))
    page.click(btn("confirm-yes"))
    check("9.3 a refused remove keeps the panel", js("Na__Notepad.BlockViewer.isOpen()"))

    # 10. A second card, a model switch, a tab switch
    page.evaluate(reset)
    js("Na__Harness.openCamera()")
    page.keyboard.type("q")
    check("10.1 another card will not open over an edited block", js("Na__Harness.openObjects()") is False and js("Na__Notepad.BlockViewer.card().kind") == "camera")
    check("10.2 and says why", js("Na__Harness.status.some(s => s.message === 'Save or cancel the open block first.')"))
    js("Na__Notepad.Tabs.show('images')")
    js("Na__Notepad.Tabs.show('notes')")
    check("10.3 a tab switch keeps the panel and its edit", js("Na__Notepad.BlockViewer.isOpen()") and js(f"document.querySelector(\"{code}\").value.startsWith('q')"))
    check("10.4 close({ discard: true }) on a model switch closes", js("Na__Notepad.BlockViewer.close({ discard: true })") and not js("Na__Notepad.BlockViewer.isOpen()"))
    check("10.5 and says the edit was dropped", js("Na__Harness.status.some(s => s.message === 'Your unsaved changes to Camera 01 were dropped.')"))
    check("10.6 a clean panel gives way to another card", js("Na__Harness.openCamera()") and js("Na__Harness.openObjects()") and js("Na__Notepad.BlockViewer.card().kind") == "objects")
    check("10.7 close() when shut answers false", js("Na__Notepad.BlockViewer.close() && !Na__Notepad.BlockViewer.close()"))

    # 11. The objects card
    page.evaluate(reset)
    js("Na__Harness.openObjects()")
    check("11.1 objects words", txt(page, f"{root} .na-notepad__viewer-title") == "Objects 01 · 3 objects · 12:20")
    check("11.2 a text fence shows no check line", js(f"document.querySelector('{root} .na-notepad__viewer-check').hidden"))
    check("11.3 the long fence source is kept whole", js(f"document.querySelector(\"{code}\").value === Na__Harness.objectsSource"))
    page.screenshot(path=str(shots / "04__Objects__Open.png"))

    # 12. The picture card
    page.evaluate(reset)
    js("Na__Harness.openImage()")
    check("12.1 the picture is shown from resolveUrl", js(f"document.querySelector('{root} .na-notepad__viewer-image').src === Na__Harness.pictureUrl"))
    check("12.2 facts: number, id, size in pixels and bytes", txt(page, f"{root} .na-notepad__viewer-facts") == "Image 01 · IMG_ced6a80d · 320 × 200 px · 12 KB")
    check("12.3 the caption field holds the caption, with the focus", js(f"document.querySelector('{root} .na-notepad__viewer-caption').value") == "Front gable"
          and js(f"document.activeElement === document.querySelector('{root} .na-notepad__viewer-caption')"))
    check("12.4 picture buttons: Show in Images tab, Copy picture", txt(page, btn("show-images")) == "Show in Images tab" and txt(page, btn("copy")) == "Copy picture")
    page.screenshot(path=str(shots / "05__Image__Open.png"))
    page.fill(f"{root} .na-notepad__viewer-caption", "Gable ] [Front] \\ end")
    page.keyboard.press("Control+Enter")
    saves = js("Na__Harness.saves")
    check("12.5 Save hands back the token rebuilt and made safe", saves == ["  ![Gable ) (Front) / end](nbimg:IMG_ced6a80d)"], saves)
    check("12.6 the rebuilt token passes CORE's token rule", js("new RegExp('^\\\\s*' + Na__Notepad.TextRules.IMAGE_TOKEN.source + '\\\\s*$').test(Na__Harness.saves[0])")
          if js("!!(window.Na__Notepad.TextRules)") else js(r"/^\s*!\[[^\]\n]*\]\(nbimg:(IMG_[0-9a-f]{8})\)\s*$/.test(Na__Harness.saves[0])"))
    page.evaluate(reset)
    js("Na__Harness.openImage()")
    page.fill(f"{root} .na-notepad__viewer-caption", "Front gable  ")
    page.click(btn("save"))
    check("12.7 trailing spaces alone are no change: no save", js("Na__Harness.saves.length") == 0 and not js("Na__Notepad.BlockViewer.isOpen()"))
    page.evaluate(reset)
    js("Na__Harness.openImage()")
    page.click(btn("copy"))
    page.wait_for_timeout(50)
    check("12.8 Copy picture goes through Images.copy with the id", js("JSON.stringify(Na__Harness.imageCopies)") == '[["IMG_ced6a80d"]]')
    check("12.9 and the status line carries its answer", js("Na__Harness.status.some(s => s.message === '1 picture copied.')"))
    check("12.10 no text copy for a picture", js("Na__Harness.copies.length") == 0)
    page.click(btn("show-images"))
    check("12.11 Show in Images tab selects it and shows the tab", js("JSON.stringify(Na__Harness.selected)") == '[["IMG_ced6a80d"]]' and js("Na__Harness.tabs[Na__Harness.tabs.length - 1]") == "images")
    check("12.12 the panel stays open behind the Images tab", js("Na__Notepad.BlockViewer.isOpen()"))
    js("Na__Notepad.Tabs.show('notes')")
    page.click(btn("remove"))
    check("12.13 removing a picture promises the picture stays", "The picture itself stays in the Images tab" in txt(page, f"{root} .na-notepad__viewer-confirm"))
    page.click(btn("confirm-yes"))
    check("12.14 Remove calls onRemove only (the store is not asked)", js("Na__Harness.removes.length") == 1 and js("Na__Harness.imageCopies.length") == 1 and not js("Na__Notepad.BlockViewer.isOpen()"))
    page.evaluate(reset)
    js("Na__Harness.open('missing')")
    check("12.15 a missing picture says so, with no broken image", "not in the store" in txt(page, f"{root} .na-notepad__viewer-picture") and js(f"!document.querySelector('{root} .na-notepad__viewer-image')"))
    check("12.16 its facts still name it", txt(page, f"{root} .na-notepad__viewer-facts") == "Image 02 · IMG_04e54084")
    page.screenshot(path=str(shots / "06__Image__Missing.png"))
    page.evaluate(reset)

    # 13. Labels
    labels = js("Object.values(Na__Notepad.BlockViewer._test.words).join('\\n')")
    check("13.1 no em or en dash in any label", chr(0x2013) not in labels and chr(0x2014) not in labels)
    return out


def part2(page, shots):
    """CORE's real page with the stub bridge: the viewer over the real editor."""
    out = []

    def check(label, cond, extra=None):
        out.append({"label": label, "ok": bool(cond), "extra": extra})

    js = lambda expr: page.evaluate(expr)
    page.wait_for_function("() => window.Na__Notepad && window.Na__Notepad.Editor && window.Na__Notepad.Editor.element && window.Na__Notepad.Images", timeout=20000)
    page.wait_for_timeout(500)
    listed = js("JSON.stringify(window.Na__Notepad__Manifest || {})")
    added  = False
    if "BlockViewer" not in listed or not js("!!window.Na__Notepad.BlockViewer"):
        page.add_style_tag(path=str(MODULES / STYLE))
        page.add_script_tag(path=str(MODULES / VIEWER))
        added = True
    check("20.1 the viewer is on CORE's page" + (" (added by the test: CORE's manifest does not list it yet)" if added else " (from CORE's manifest)"), js("!!window.Na__Notepad.BlockViewer"))
    page.wait_for_function("() => window.Na__Notepad.Images.received || (window.Na__Notepad.Images.list && window.Na__Notepad.Images.list().length > 0)", timeout=20000)

    fence = "```"
    card  = {"id": "P1", "kind": "camera", "number": 1, "ref": "PM02__FrontRightWide__", "detail": "10-Dec-2026 12:15",
             "source": "#### Camera Capture: PM02__FrontRightWide__ (10-Dec-2026 12:15)\n\n" + fence + "json\n{ \"A\": 1 }\n" + fence}
    page.evaluate("(card) => { window.__saves = []; return Na__Notepad.BlockViewer.open(card, { onSave: (t) => { window.__saves.push(t); return true; }, onRemove: () => true }); }", card)
    geo = js("""() => { const v = document.getElementById('Na__Notepad__BlockViewer').getBoundingClientRect();
                        const p = document.getElementById('Na__Notepad__Panel__Notes').getBoundingClientRect();
                        const f = document.getElementById('Na__Notepad__Editor__Field').getBoundingClientRect();
                        return { cover: Math.abs(v.top - p.top) < 1 && Math.abs(v.bottom - p.bottom) < 1,
                                 onTop: document.elementFromPoint(f.left + f.width / 2, f.top + f.height / 2).closest('#Na__Notepad__BlockViewer') !== null,
                                 iconOk: document.querySelector('#Na__Notepad__BlockViewer .na-notepad__viewer-icon').getAttribute('src') }; }""")
    check("20.2 over the real Notes panel, on top of the editor and its cards", geo["cover"] and geo["onTop"], geo)
    check("20.3 the icon path is CORE's", geo["iconOk"].endswith("Na__SketchUpNotepad__Icon__CardCamera__.svg"), geo["iconOk"])
    page.screenshot(path=str(shots / "20__RealPage__Camera.png"))
    page.keyboard.type("!")
    page.keyboard.press("Control+Enter")
    check("20.4 Ctrl+Enter saves on the real page", js("window.__saves.length") == 1 and js("window.__saves[0].startsWith('!####')"))
    ids = js("Na__Notepad.Images.list().map(e => e.id)")
    pic = ids[0] if ids else "IMG_8b2d4e10"
    page.evaluate("(id) => Na__Notepad.BlockViewer.open({ id: 'P2', kind: 'image', number: 1, ref: id, detail: '', source: '![](nbimg:' + id + ')', imageId: id, caption: '' }, { onSave: () => true, onRemove: () => true })", pic)
    check("20.6 the stub's own picture shows through the real Images.resolveUrl", js("(() => { const i = document.querySelector('#Na__Notepad__BlockViewer .na-notepad__viewer-image'); return !!i && i.src === Na__Notepad.Images.resolveUrl(" + repr(pic) + "); })()"))
    page.wait_for_timeout(200)
    page.screenshot(path=str(shots / "21__RealPage__Image.png"))
    js("Na__Notepad.BlockViewer.close({ discard: true })")
    check("20.8 closed again, the editor is back on top", js("(() => { const f = document.getElementById('Na__Notepad__Editor__Field').getBoundingClientRect(); return !document.elementFromPoint(f.left + f.width / 2, f.top + f.height / 2).closest('#Na__Notepad__BlockViewer'); })()"))
    calls = js("window.Na__ClipboardStandIn.calls.length")
    check("20.9 nothing reached the clipboard stand-in on the real page", calls == 0, calls)
    return out


if __name__ == "__main__":
    sys.exit(main())
