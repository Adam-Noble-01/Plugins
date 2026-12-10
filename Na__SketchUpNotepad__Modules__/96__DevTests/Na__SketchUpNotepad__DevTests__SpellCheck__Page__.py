# =============================================================================
# NA SKETCHUP NOTEPAD - DEV TESTS - SPELL CHECK AND CONTEXT MENU IN THE PAGE
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__DevTests__SpellCheck__Page__.py
# AUTHOR     : Noble Architecture
# PURPOSE    : Drives the notepad's real page (UiLayout.html?devtest=1, CORE's
#              stub bridge and SPELL's stub) in headless Edge with real mouse
#              right clicks and real keys: the underlines, the menu, its
#              suggestions, My Dictionary, Ignore, the clipboard items, the
#              keyboard, the window edges and the webpage menu kept away
# CREATED    : 10-Dec-2026
#
# RUN        : python Na__SketchUpNotepad__DevTests__SpellCheck__Page__.py
#              [--modules <a copy of the modules folder>] [--shot <png>]
#              Needs Python Playwright and Microsoft Edge. Exit 1 on any FAIL.
#
# THE CLIPBOARD : never Adam's real one. CLIPBOARD_STAND_IN loads before the
#                 page: it replaces execCommand('copy' / 'cut' / 'paste') and
#                 navigator.clipboard with an in-page stand-in that logs every
#                 call, and flags any real (trusted) copy, cut or paste event.
#                 Ruby's clipboard is SPELL's stub. On Windows the clipboard's
#                 sequence number (a counter, never the contents) is read
#                 before and after the run: a change fails the run.
#                 (VALIDATOR's finding, 10-Dec-2026.)
#
# =============================================================================

import argparse
import pathlib
import sys

from playwright.sync_api import sync_playwright

HERE = pathlib.Path(__file__).resolve().parent

CLIPBOARD_STAND_IN = r"""
(() => {
    const realExec = Document.prototype.execCommand;
    const state = { text : 'pasted from the browser stand-in', copy : 'allow', readText : 'allow', log : [], native : [] };
    window.__clip = state;
    Document.prototype.execCommand = function (command, showUi, value) {
        const name = String(command).toLowerCase();
        if (name === 'copy' || name === 'cut') {
            state.log.push(name);
            if (state.copy !== 'allow') return false;
            const box = document.activeElement;
            const inBox = box && typeof box.selectionStart === 'number';
            const picked = inBox ? box.value.slice(box.selectionStart, box.selectionEnd) : String(window.getSelection());
            const data = new DataTransfer();
            const event = new ClipboardEvent(name, { clipboardData : data, bubbles : true, cancelable : true, composed : true });
            (box || document).dispatchEvent(event);
            state.text = event.defaultPrevented ? data.getData('text/plain') : picked;
            if (name === 'cut' && inBox && !event.defaultPrevented) realExec.call(this, 'delete', false);
            return true;
        }
        if (name === 'paste') { state.log.push('paste'); return false; }   // <-- What Chromium answers a web page
        return realExec.call(this, command, showUi, value);
    };
    const refused = () => Promise.reject(new DOMException('Read permission denied.', 'NotAllowedError'));
    const fake = {
        readText  : () => { state.log.push('readText');  return state.readText === 'allow' ? Promise.resolve(state.text) : refused(); },
        read      : () => { state.log.push('read');      return refused(); },
        writeText : (t) => { state.log.push('writeText'); state.text = String(t); return Promise.resolve(); },
        write     : () => { state.log.push('write');     return Promise.resolve(); }
    };
    Object.defineProperty(Navigator.prototype, 'clipboard', { get : () => fake, configurable : true });
    for (const kind of ['copy', 'cut', 'paste']) {
        window.addEventListener(kind, (e) => { if (e.isTrusted) state.native.push(kind); }, true);
    }
})();
"""


def clipboard_sequence():
    """Windows' clipboard change counter (never the contents); None off Windows."""
    if sys.platform != "win32":
        return None
    import ctypes
    return ctypes.windll.user32.GetClipboardSequenceNumber()

NOTE = "\n".join([
    "VALE ORANGERY ISSUES",
    "The gable panel was set too far forward, therefor the returned wing moved.",
    "We need to realize the colour of the cill and the Kingspam boards.",
    "`codeword missplet` and https://exmple.com/pth and Na__Notepad__Editr",
    "Last line with a teh mistake near the end.",
])

RESULTS = []


def check(name, ok, detail=""):
    RESULTS.append((name, bool(ok), str(detail)))


# Page helpers, run in the page -------------------------------------------------
JS_HELPERS = r"""
window.__na = {
    errors : () => Array.from(document.querySelectorAll('.Na__Notepad__Spell__Error')).map(s => s.textContent),
    span   : (word) => Array.from(document.querySelectorAll('.Na__Notepad__Spell__Error')).find(s => s.textContent === word) || null,
    point  : (offset) => {
        const back = document.getElementById('Na__Notepad__Editor__Backdrop');
        const walker = document.createTreeWalker(back, NodeFilter.SHOW_TEXT);
        let left = offset, node;
        while ((node = walker.nextNode())) {
            if (left < node.length) {
                const r = document.createRange(); r.setStart(node, left); r.setEnd(node, left + 1);
                const b = r.getBoundingClientRect(); return { x : b.left + b.width / 2, y : b.top + b.height / 2 };
            }
            left -= node.length;
        }
        return null;
    },
    wordPoint : (word) => { const t = Na__Notepad.Editor.getText(); const i = t.indexOf(word); return i < 0 ? null : __na.point(i + Math.floor(word.length / 2)); },
    menu   : () => { const m = document.querySelector('.Na__Notepad__ContextMenu'); if (!m || m.hidden) return null;
                     const r = m.getBoundingClientRect();
                     return { labels : Array.from(m.querySelectorAll('.Na__Notepad__ContextMenu__Item')).map(b => b.querySelector('.Na__Notepad__ContextMenu__Label').textContent + (b.disabled ? ' [off]' : '')),
                              rect : { left : r.left, top : r.top, right : r.right, bottom : r.bottom } }; }
};
window.__ctx = [];
window.addEventListener('contextmenu', e => window.__ctx.push({ prevented : e.defaultPrevented }), false);
"""


def run(modules, shot):
    page_url = (modules / "Na__SketchUpNotepad__UiLayout__.html").as_uri() + "?devtest=1"
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)
        page = browser.new_page(viewport={"width": 625, "height": 900})
        page.add_init_script(CLIPBOARD_STAND_IN)                                      # <-- Before any page script: the real clipboard is never reached
        console_errors = []
        page.on("console", lambda m: console_errors.append(m.text) if m.type == "error" else None)
        page.on("pageerror", lambda e: console_errors.append(str(e)))
        page.goto(page_url)
        page.wait_for_function("document.documentElement.getAttribute('data-na-boot') === 'ready'", timeout=20000)
        page.wait_for_function("window.Na__Notepad.Spell && window.Na__Notepad.Spell.ready", timeout=20000)
        page.evaluate(JS_HELPERS)
        stats = page.evaluate("Na__Notepad.Spell.stats")
        check("the dictionary loads in the page", stats.get("words", 0) > 400000, stats)
        check("it loads in under 3 s (engine + dictionary + build)", (stats["engineLoadMs"] + stats["dictionaryLoadMs"] + stats["buildMs"]) < 3000, stats)
        failed = page.evaluate("Na__Notepad.Boot.failed")
        check("every SPELL file loaded", not any("SpellCheck" in f for f in failed), failed)
        check("the browser's own checker is off", page.evaluate("Na__Notepad.Editor.element.getAttribute('spellcheck')") == "false")

        page.evaluate("t => { Na__Notepad.Editor.setText(t); Na__Notepad.Editor.refreshDecorations(); }", NOTE)
        page.wait_for_timeout(300)
        errs = page.evaluate("__na.errors()")
        check("exactly the misspelt words are underlined", sorted(errs) == sorted(["therefor", "realize", "Kingspam", "teh"]), errs)

        same = page.evaluate("""() => { const s = __na.span('therefor'); const a = s.getBoundingClientRect().width;
                                         s.classList.remove('Na__Notepad__Spell__Error'); const b = s.getBoundingClientRect().width;
                                         s.classList.add('Na__Notepad__Spell__Error'); return Math.abs(a - b); }""")
        check("the underline changes no glyph width", same < 0.01, same)
        style = page.evaluate("getComputedStyle(__na.span('therefor')).textDecorationStyle")
        check("the underline is wavy", style == "wavy", style)

        def right_click(pt, shift=False):
            if shift:
                page.keyboard.down("Shift")
            page.mouse.click(pt["x"], pt["y"], button="right")
            if shift:
                page.keyboard.up("Shift")
            page.wait_for_timeout(120)

        def click_item(label):
            page.locator(".Na__Notepad__ContextMenu__Item", has_text=label).first.click()
            page.wait_for_timeout(250)

        # 1. Suggestions, the sections, the webpage menu kept away -------------------
        right_click(page.evaluate("__na.wordPoint('therefor')"))
        menu = page.evaluate("__na.menu()")
        check("a right click opens the notepad's own menu", menu is not None)
        labels = menu["labels"] if menu else []
        check("the best suggestion is first: therefore", labels[:1] == ["therefore"], labels)
        check("at most six suggestions before Add", labels.index("Add “therefor” to My Dictionary") <= 6 if "Add “therefor” to My Dictionary" in labels else False, labels)
        for want in ["Ignore “therefor”", "Cut [off]", "Copy [off]", "Paste", "Select All"]:
            check(f"the menu has {want}", want in labels, labels)
        lines = page.evaluate("""() => Array.from(document.querySelector('.Na__Notepad__ContextMenu').children)
                                 .map(e => e.classList.contains('Na__Notepad__ContextMenu__Separator') ? '|' : 'i').join('')""")
        check("a line parts the suggestions from Add and Ignore, and each section", lines.startswith("i" * labels.index("Add “therefor” to My Dictionary") + "|ii|"), lines)
        if not any("AgentCapture" in f for f in failed):
            check("CAPTURE's items follow, through register()", "Capture Camera" in labels and "Copy Object for Agents" in labels, labels)
            check("Spelling, then Edit, then CAPTURE", labels.index("therefore") < labels.index("Cut [off]") < labels.index("Capture Camera"), labels)
        check("the webpage's own menu was stopped", page.evaluate("__ctx[__ctx.length - 1].prevented") is True)

        # 2. The keyboard: Down, Enter picks it, and Ctrl+Z undoes it ---------------
        page.keyboard.press("ArrowDown")
        active = page.evaluate("(document.querySelector('.Na__Notepad__ContextMenu__Item--Active') || {}).textContent")
        check("Down highlights the first suggestion", active == "therefore", active)
        page.keyboard.press("Enter")
        page.wait_for_timeout(300)
        text = page.evaluate("Na__Notepad.Editor.getText()")
        check("Enter puts the suggestion in the note", "forward, therefore the returned" in text and page.evaluate("__na.menu()") is None, text.splitlines()[1])
        check("and the underline goes", "therefor" not in page.evaluate("__na.errors()"))
        page.keyboard.press("Control+z")
        page.wait_for_timeout(300)
        check("Ctrl+Z undoes the correction (native undo kept)", "forward, therefor the returned" in page.evaluate("Na__Notepad.Editor.getText()"))

        # 3. My Dictionary: add, then remove ------------------------------------------
        right_click(page.evaluate("__na.wordPoint('Kingspam')"))
        click_item("Add “Kingspam” to My Dictionary")
        check("Add sends the word to Ruby (stub)", page.evaluate("Na__NotepadStub__SpellCheck.appWords") == ["Kingspam"])
        check("Kingspam is no longer underlined", "Kingspam" not in page.evaluate("__na.errors()"))
        status = page.evaluate("document.getElementById('Na__Notepad__Status__Message').textContent")
        check("the status line says it was added", "Added" in status, status)
        right_click(page.evaluate("__na.wordPoint('Kingspam')"))
        labels = (page.evaluate("__na.menu()") or {}).get("labels", [])
        check("an added word offers Remove from My Dictionary", "Remove “Kingspam” from My Dictionary" in labels, labels)
        click_item("Remove “Kingspam” from My Dictionary")
        check("Remove takes it out and the underline returns", page.evaluate("Na__NotepadStub__SpellCheck.appWords") == [] and "Kingspam" in page.evaluate("__na.errors()"))

        # 4. Americanism and Ignore ---------------------------------------------------
        right_click(page.evaluate("__na.wordPoint('realize')"))
        labels = (page.evaluate("__na.menu()") or {}).get("labels", [])
        check("realize offers the British realise first", labels[:1] == ["realise"], labels)
        click_item("Ignore “realize”")
        check("Ignore takes the underline away", "realize" not in page.evaluate("__na.errors()"))

        # 5. Escape, the screenshot, the window edges ---------------------------------
        right_click(page.evaluate("__na.wordPoint('teh')"))
        labels = (page.evaluate("__na.menu()") or {}).get("labels", [])
        check("teh offers the first", labels[:1] == ["the"], labels)
        if shot:
            page.screenshot(path=str(shot))
        page.keyboard.press("Escape")
        check("Escape closes the menu", page.evaluate("__na.menu()") is None)
        field = page.evaluate("(() => { const r = Na__Notepad.Editor.element.getBoundingClientRect(); return { right : r.right, bottom : r.bottom }; })()")
        right_click({"x": field["right"] - 4, "y": field["bottom"] - 4})
        menu = page.evaluate("__na.menu()")
        inside = menu and menu["rect"]["right"] <= 625 and menu["rect"]["bottom"] <= 900 and menu["rect"]["left"] >= 0 and menu["rect"]["top"] >= 0
        check("at the bottom right corner the menu stays on screen", inside, menu and menu["rect"])
        page.mouse.click(100, 40)
        check("a click elsewhere closes it", page.evaluate("__na.menu()") is None)

        # 6. The clipboard items ------------------------------------------------------
        def select(word):
            page.evaluate("w => { const f = Na__Notepad.Editor.element; const i = f.value.indexOf(w); f.focus(); f.setSelectionRange(i, i + w.length); }", word)

        select("panel")
        right_click(page.evaluate("__na.wordPoint('panel')"))
        sel = page.evaluate("(() => { const f = Na__Notepad.Editor.element; return f.value.slice(f.selectionStart, f.selectionEnd); })()")
        check("a right click inside a selection keeps it", sel == "panel", sel)
        check("the clipboard stand-in is in place", page.evaluate("typeof __clip === 'object' && navigator.clipboard.readText.toString().includes('state.log')"))
        clip = lambda: page.evaluate("({ text : __clip.text, log : __clip.log.slice(), native : __clip.native.slice(), "
                                     "ruby : Na__NotepadStub__SpellCheck.clipboard, calls : Na__NotepadStub__SpellCheck.calls })")
        click_item("Copy")
        c = clip()
        check("Copy copies the selection, through the stand-in", c["log"] == ["copy"] and c["text"] == "panel" and c["calls"]["SetText"] == 0, c)

        select("gable")
        right_click(page.evaluate("__na.wordPoint('gable')"))
        click_item("Cut")
        text = page.evaluate("Na__Notepad.Editor.getText()")
        c = clip()
        check("Cut copies, then takes the words out", "The  panel" in text and c["log"][-1:] == ["copy"] and c["text"] == "gable", [text.splitlines()[1], c])

        def paste_near_end():
            page.evaluate("() => { const f = Na__Notepad.Editor.element; f.focus(); f.setSelectionRange(f.value.length, f.value.length); }")
            before = page.evaluate("Na__Notepad.Editor.getText()")
            right_click(page.evaluate(f"__na.point({len(before) - 2})"))
            click_item("Paste")
            page.wait_for_timeout(400)
            return before, page.evaluate("Na__Notepad.Editor.getText()")

        def pasted(before, after, words):                                             # <-- In at the right-clicked caret, nothing else changed
            return words in after[-(len(words) + 6):] and after.replace(words, "", 1) == before

        page.evaluate("__clip.log.length = 0")
        before, text = paste_near_end()
        c = clip()
        check("Paste reads the browser's clipboard (the stand-in) when it may", pasted(before, text, "gable") and c["log"] == ["paste", "readText"] and c["calls"]["GetText"] == 0, [text[-30:], c])

        page.evaluate("() => { __clip.readText = 'refuse'; __clip.log.length = 0; }")
        before, text = paste_near_end()
        c = clip()
        check("when the browser refuses, Paste asks Ruby (the stub)", pasted(before, text, "pasted from the stub clipboard") and c["log"] == ["paste", "readText"] and c["calls"]["GetText"] == 1, [text[-40:], c])

        page.evaluate("() => { __clip.copy = 'refuse'; __clip.log.length = 0; }")
        select("panel")
        right_click(page.evaluate("__na.wordPoint('panel')"))
        click_item("Copy")
        page.wait_for_timeout(300)
        c = clip()
        check("when the browser refuses, Copy hands the text to Ruby (the stub)", c["log"] == ["copy"] and c["ruby"] == "panel" and c["calls"]["SetText"] == 1, c)
        page.evaluate("() => { __clip.copy = 'allow'; __clip.readText = 'allow'; }")
        check("no real copy, cut or paste happened", clip()["native"] == [], clip()["native"])

        right_click(page.evaluate("__na.wordPoint('colour')"))
        click_item("Select All")
        sel = page.evaluate("(() => { const f = Na__Notepad.Editor.element; return [f.selectionStart, f.selectionEnd, f.value.length]; })()")
        check("Select All selects the whole note", sel[0] == 0 and sel[1] == sel[2], sel)

        # 7. Shift + right click keeps the browser's menu (Inspect) ------------------
        page.mouse.click(100, 40)
        right_click(page.evaluate("__na.wordPoint('colour')"), shift=True)
        check("Shift + right click shows no notepad menu", page.evaluate("__na.menu()") is None)
        check("and leaves the browser's menu alone", page.evaluate("__ctx[__ctx.length - 1].prevented") is False)

        # 8. The Menu key opens it at the caret -------------------------------------
        page.evaluate("() => { const f = Na__Notepad.Editor.element; const i = f.value.indexOf('teh'); f.focus(); f.setSelectionRange(i + 1, i + 1); }")
        page.keyboard.press("Shift+F10")
        page.wait_for_timeout(150)
        menu = page.evaluate("__na.menu()")
        caret = page.evaluate("__na.wordPoint('teh')")
        near = menu and abs(menu["rect"]["left"] - caret["x"]) < 40 and abs(menu["rect"]["top"] - caret["y"]) < 40
        check("Shift+F10 opens it at the caret, with teh's suggestions", menu is not None and menu["labels"][:1] == ["the"] and near, menu)
        page.keyboard.press("Escape")

        # 9. Typing: the word being typed is left alone, then marked ------------------
        page.evaluate("() => { const f = Na__Notepad.Editor.element; f.focus(); f.setSelectionRange(f.value.length, f.value.length); }")
        page.keyboard.type(" We recieve")
        page.wait_for_timeout(250)
        check("a word still being typed is not underlined", "recieve" not in page.evaluate("__na.errors()"), page.evaluate("__na.errors()"))
        page.wait_for_timeout(1500)
        check("once typing stops it is", "recieve" in page.evaluate("__na.errors()"), page.evaluate("__na.errors()"))
        page.keyboard.type(" and")
        page.wait_for_timeout(250)
        check("moving on to the next word marks it at once", "recieve" in page.evaluate("__na.errors()"), page.evaluate("__na.errors()"))

        # 10. Other panels: no spelling there, the webpage menu still kept away -------
        page.evaluate("Na__Notepad.Tabs.show('share')")
        page.wait_for_timeout(200)
        before = page.evaluate("__ctx.length")
        right_click({"x": 300, "y": 400})
        labels = (page.evaluate("__na.menu()") or {}).get("labels", [])
        check("in View & Share there are no spelling or editor items", not any(l in labels for l in ["Cut", "Paste", "Select All"]), labels)
        check("and the webpage's menu is still stopped", page.evaluate("__ctx.length") > before and page.evaluate("__ctx[__ctx.length - 1].prevented") is True)

        check("no errors in the console", not [e for e in console_errors if "SpellCheck" in e or "Spell" in e or "ContextMenu" in e], console_errors)
        browser.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--modules", default=str(HERE.parent))
    parser.add_argument("--shot", default="")
    args = parser.parse_args()
    before = clipboard_sequence()
    run(pathlib.Path(args.modules).resolve(), pathlib.Path(args.shot) if args.shot else None)
    after = clipboard_sequence()
    if before is not None:
        check("Windows' clipboard was not changed during the run (its change counter; or you copied something meanwhile)",
              before == after, f"{before} -> {after}")
    failed = [r for r in RESULTS if not r[1]]
    for name, ok, detail in RESULTS:
        if not ok:
            print(f"FAIL  {name}  {detail[:300]}")
    print(f"Spell check page suite: {len(RESULTS) - len(failed)} passed, {len(failed)} failed.")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
