// =============================================================================
// NA SKETCHUP NOTEPAD - SPELL CHECK - CONTEXT MENU
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__SpellCheck__ContextMenu__.js
// NAMESPACE  : window.Na__Notepad.ContextMenu
// MODULE     : SpellCheck
// AUTHOR     : Noble Architecture
// PURPOSE    : The notepad's own right-click menu, in place of the webpage's
//              (Back, Reload, Inspect), across the whole window
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - SECTIONS, in order, with a line between them:
//     10 Spelling  suggestions for the word under the pointer (best first),
//                  then Add to My Dictionary and Ignore (or Remove from My
//                  Dictionary on a word added from here)
//     20 Edit      Cut, Copy, Paste, Select All
//     30+          every other system's own, through
//                  Na__Notepad.ContextMenu.register(sectionName, order, fn(ctx))
//                  (CAPTURE 30, IMAGES 40)
// - ctx = { where, target, offset, word, wordStart, wordEnd, selection, event }
//   where is 'editor', 'images', 'share' or 'other'. An item is
//   { label, action, enabled, hint, shortcut }; hint shows as its tooltip.
// - The editor keeps the focus and its selection while the menu is open; the
//   keyboard drives the menu (Up, Down, Home, End, Enter, Escape). The menu
//   opens at the caret for the Menu key or Shift+F10, and stays on screen at
//   the window's edges.
// - THE CLIPBOARD in SketchUp's browser: Copy and Cut use execCommand('copy')
//   (it works there, skill note 15) and fall back to Ruby. Paste tries the
//   browser, then asks Ruby to read the clipboard (Na__Clipboard.get_text,
//   IMAGES' module); with neither, the status line says to use Ctrl+V.
// - Shift + right click still opens the browser's own menu (Inspect), kept
//   as a debugging aid (decided 10-Dec-2026; Adam may overrule).
//
// RUBY CALLBACKS : Na__Notepad__Spell__ClipboardSetText ({ text }),
//                  Na__Notepad__Spell__ClipboardGetText ({})
// RUBY CALLS IN  : Na__Notepad.ContextMenu.onClipboardText({ ok, text, message })
// WINDOW GLOBALS : Na__Notepad.ContextMenu
//
// =============================================================================

(function () {
    'use strict';

    window.Na__Notepad = window.Na__Notepad || {};
    const NS = window.Na__Notepad;

// -----------------------------------------------------------------------------
// REGION | Configuration
// -----------------------------------------------------------------------------

    const Na__Menu__CONFIG = {
        EdgeGapPx      : 6,
        SpellingOrder  : 10,
        EditOrder      : 20,
        Areas : [                                                                     // <-- First match wins
            { Where : 'editor', Selector : '#Na__Notepad__Editor' },
            { Where : 'images', Selector : '#Na__Notepad__Panel__Images' },
            { Where : 'share',  Selector : '#Na__Notepad__Panel__Share' }
        ],
        Callbacks : {
            SetText : 'Na__Notepad__Spell__ClipboardSetText',
            GetText : 'Na__Notepad__Spell__ClipboardGetText'
        },
        Labels : {
            NoSuggestions : 'No suggestions',
            AddWord       : 'Add “{word}” to My Dictionary',
            RemoveWord    : 'Remove “{word}” from My Dictionary',
            IgnoreWord    : 'Ignore “{word}”',
            Cut           : 'Cut',
            Copy          : 'Copy',
            Paste         : 'Paste',
            SelectAll     : 'Select All',
            AddHint       : 'Saved in My Dictionary, so it is never marked again, on any PC',
            IgnoreHint    : 'Not marked again until the notepad closes',
            RemoveHint    : 'You added this word from the notepad; take it out again',
            SpellLoading  : 'The British English dictionary is still loading',
            PasteBlocked  : 'This window cannot read the clipboard from a menu: paste with Ctrl+V.',
            CopyFailed    : 'Could not copy: {reason}'
        }
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | State
// -----------------------------------------------------------------------------

    const Na__Menu__State = {
        Sections      : [],                                                          // <-- { name, order, fn }
        Element       : null,
        Items         : [],                                                          // <-- { button, item } for each enabled item, in order
        Active        : -1,
        Open          : false,
        PendingPaste  : null,                                                        // <-- { start, end, text } while Ruby reads the clipboard
        Installed     : false
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Small Helpers
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Fill {tokens} in a Label
    // ------------------------------------------------------------
    function Na__Menu__Label(key, values) {
        return String(Na__Menu__CONFIG.Labels[key] || key).replace(/\{(\w+)\}/g, function (all, name) {
            return values && values[name] != null ? String(values[name]) : all;
        });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Tell Adam Something on the Status Line
    // ------------------------------------------------------------
    function Na__Menu__Say(message, kind) {
        if (NS.Status && typeof NS.Status.show === 'function') NS.Status.show(message, { kind : kind || 'info' });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Editor's Text Field, or Null
    // ------------------------------------------------------------
    function Na__Menu__Field() {
        return (NS.Editor && NS.Editor.element) || null;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Is an Element a Text Box Someone Can Type In?
    // ------------------------------------------------------------
    function Na__Menu__IsTextBox(element) {
        if (!element || element.disabled) return false;
        if (element.tagName === 'TEXTAREA') return !element.readOnly;
        if (element.tagName === 'INPUT') return !element.readOnly && /^(text|search|url|email|tel|number|password)$/i.test(element.type || 'text');
        return !!element.isContentEditable;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Which Part of the Window an Element Is In
    // ------------------------------------------------------------
    function Na__Menu__WhereOf(target) {
        const element = target && target.nodeType === 1 ? target : (target && target.parentElement);
        if (!element || typeof element.closest !== 'function') return 'other';
        for (const area of Na__Menu__CONFIG.Areas) {
            if (element.closest(area.Selector)) return area.Where;
        }
        return 'other';
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Registering Sections
// -----------------------------------------------------------------------------

    // FUNCTION | Add a Section of Items to the Menu
    // ------------------------------------------------------------
    // @param  {string}   sectionName  Unique; registering it again replaces it (Reload safe)
    // @param  {number}   order        Lower comes first (Spelling 10, Edit 20, CAPTURE 30, IMAGES 40)
    // @param  {function} fn           fn(ctx) -> [{ label, action, enabled, hint, shortcut }]
    // @return {function} Call it to take the section out again
    // ------------------------------------------------------------
    function Na__Menu__Register(sectionName, order, fn) {
        const name = String(sectionName || '');
        if (!name || typeof fn !== 'function') return function () {};
        const sections = Na__Menu__State.Sections;
        const existing = sections.findIndex(function (section) { return section.name === name; });
        if (existing >= 0) sections.splice(existing, 1);
        sections.push({ name : name, order : Number.isFinite(Number(order)) ? Number(order) : 100, fn : fn });
        sections.sort(function (a, b) { return a.order - b.order; });
        return function () {
            const index = sections.findIndex(function (section) { return section.name === name && section.fn === fn; });
            if (index >= 0) sections.splice(index, 1);
        };
    }
    // ------------------------------------------------------------


    // FUNCTION | Every Section's Items for a Right Click, Empty Ones Left Out
    // ------------------------------------------------------------
    // @return {Array<{name, items}>}
    // ------------------------------------------------------------
    function Na__Menu__Collect(ctx) {
        const out = [];
        Na__Menu__State.Sections.forEach(function (section) {
            let items = [];
            try { items = section.fn(ctx) || []; }
            catch (error) { console.error('[Na Notepad] Menu section "' + section.name + '" failed:', error); items = []; }
            items = (Array.isArray(items) ? items : []).filter(function (item) { return item && (item.label || item.separator); });
            if (items.some(function (item) { return item.label; })) out.push({ name : section.name, items : items });
        });
        return out;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | The Clipboard
// -----------------------------------------------------------------------------

    // FUNCTION | Copy Text, by the Browser or Else by Ruby
    // ------------------------------------------------------------
    // @param  {HTMLElement} box   The text box whose selection holds the text (or null)
    // @param  {string}      text  The text itself, for Ruby
    // @return {boolean} true when it was copied or handed to Ruby
    // ------------------------------------------------------------
    function Na__Menu__CopyText(box, text) {
        if (!text) return false;
        let copied = false;
        try {
            if (box) box.focus({ preventScroll : true });
            copied = document.execCommand('copy');
        } catch (error) {
            copied = false;
        }
        if (copied) return true;
        if (NS.Bridge && NS.Bridge.has && NS.Bridge.has(Na__Menu__CONFIG.Callbacks.SetText)) {
            NS.Bridge.call(Na__Menu__CONFIG.Callbacks.SetText, { text : text });
            return true;
        }
        Na__Menu__Say(Na__Menu__Label('CopyFailed', { reason : 'the browser refused and SketchUp is not connected' }), 'error');
        return false;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Put Text Into the Editor Over a Range (Native Undo Kept)
    // ------------------------------------------------------------
    function Na__Menu__InsertIntoEditor(start, end, text) {
        if (NS.Editor && typeof NS.Editor.replaceRange === 'function') NS.Editor.replaceRange(start, end, text);
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Put Text Into Another Text Box Over Its Selection
    // ------------------------------------------------------------
    function Na__Menu__InsertIntoBox(box, text) {
        box.focus({ preventScroll : true });
        if (!document.execCommand('insertText', false, text) && typeof box.setRangeText === 'function') {
            box.setRangeText(text, box.selectionStart, box.selectionEnd, 'end');
            box.dispatchEvent(new Event('input', { bubbles : true }));
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Paste Into a Text Box: the Browser, Then Ruby, Then Ctrl+V
    // ------------------------------------------------------------
    async function Na__Menu__Paste(box, isEditor, selection) {
        try {
            box.focus({ preventScroll : true });
            if (document.execCommand('paste')) return;                                // <-- Fires the paste event, so pictures paste too
        } catch (error) { /* refused: try the next way */ }

        if (navigator.clipboard && typeof navigator.clipboard.readText === 'function') {
            try {
                const text = await navigator.clipboard.readText();
                if (isEditor) Na__Menu__InsertIntoEditor(selection.start, selection.end, text);
                else Na__Menu__InsertIntoBox(box, text);
                return;
            } catch (error) { /* refused: try Ruby */ }
        }

        if (isEditor && NS.Bridge && NS.Bridge.has && NS.Bridge.has(Na__Menu__CONFIG.Callbacks.GetText)) {
            Na__Menu__State.PendingPaste = { start : selection.start, end : selection.end, text : NS.Editor.getText() };
            NS.Bridge.call(Na__Menu__CONFIG.Callbacks.GetText, {});
            return;
        }
        Na__Menu__Say(Na__Menu__Label('PasteBlocked'));
    }
    // ------------------------------------------------------------


    // FUNCTION | Ruby Answers a Clipboard Read
    // ------------------------------------------------------------
    // @param {Object|string} payload  { ok, text, message }
    // ------------------------------------------------------------
    function Na__Menu__OnClipboardText(payload) {
        const data    = (NS.Bridge && NS.Bridge.parse) ? NS.Bridge.parse(payload) : (payload || {});
        const pending = Na__Menu__State.PendingPaste;
        Na__Menu__State.PendingPaste = null;
        if (!pending) return;
        if (!data.ok) { Na__Menu__Say(data.message || Na__Menu__Label('PasteBlocked'), 'error'); return; }
        const text = String(data.text == null ? '' : data.text);
        if (!text) return;
        if (NS.Editor.getText() === pending.text) { Na__Menu__InsertIntoEditor(pending.start, pending.end, text); return; }
        const caret = NS.Editor.getLastCaret();                                     // <-- The note changed while Ruby read: paste at the caret now
        Na__Menu__InsertIntoEditor(caret.start, caret.end, text);
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | The Two Built-In Sections: Spelling and Edit
// -----------------------------------------------------------------------------

    // FUNCTION | Spelling: Suggestions, Add, Ignore, Remove
    // ------------------------------------------------------------
    function Na__Menu__SpellingItems(ctx) {
        const spell = NS.Spell;
        if (ctx.where !== 'editor' || !spell || ctx.offset == null) return [];
        if (!spell.ready) return [];
        const text  = NS.Editor.getText();
        const error = spell.findErrors(text).find(function (item) { return ctx.offset >= item.start && ctx.offset <= item.end; });
        if (!error) {
            const word = ctx.word;
            if (word && spell.isAppAdded && spell.isAppAdded(word)) {
                return [{ label : Na__Menu__Label('RemoveWord', { word : word }), hint : Na__Menu__Label('RemoveHint'), action : function () { spell.removeFromUserDictionary(word); } }];
            }
            return [];
        }
        const word = error.word;
        const items = spell.suggest(word).map(function (suggestion) {
            return {
                label   : suggestion,
                strong  : true,
                action  : function () {
                    const now = NS.Editor.getText();
                    if (now.slice(error.start, error.end) !== word) return;                  // <-- The note changed under the menu: do nothing
                    Na__Menu__InsertIntoEditor(error.start, error.end, suggestion);
                }
            };
        });
        if (!items.length) items.push({ label : Na__Menu__Label('NoSuggestions'), enabled : false });
        const canAdd = !!spell.cleanWord(word);
        items.push({ separator : true });
        items.push({ label : Na__Menu__Label('AddWord', { word : word }), hint : Na__Menu__Label('AddHint'), enabled : canAdd, action : function () { spell.addToUserDictionary(word); } });
        items.push({ label : Na__Menu__Label('IgnoreWord', { word : word }), hint : Na__Menu__Label('IgnoreHint'), action : function () { spell.ignore(word); } });
        return items;
    }
    // ------------------------------------------------------------


    // FUNCTION | Edit: Cut, Copy, Paste, Select All
    // ------------------------------------------------------------
    function Na__Menu__EditItems(ctx) {
        const isEditor = ctx.where === 'editor';
        const box      = isEditor ? Na__Menu__Field() : (Na__Menu__IsTextBox(ctx.target) ? ctx.target : null);
        if (box && box.tagName !== 'TEXTAREA' && box.tagName !== 'INPUT') return [];        // <-- contenteditable: left to its owner
        if (!box) {
            const picked = String(window.getSelection ? window.getSelection() : '');
            if (!picked) return [];
            return [{ label : Na__Menu__Label('Copy'), shortcut : 'Ctrl+C', action : function () { Na__Menu__CopyText(null, picked); } }];
        }
        const start  = isEditor ? ctx.selection.start : box.selectionStart;
        const end    = isEditor ? ctx.selection.end   : box.selectionEnd;
        const picked = isEditor ? NS.Editor.getText().slice(start, end) : box.value.slice(start, end);    // <-- CORE 1.0.2: the note's offsets are full-text offsets; its box holds cards
        const has    = end > start;
        const keep   = function () {
            if (isEditor && typeof NS.Editor.setSelection === 'function') { NS.Editor.setSelection(start, end); return; }   // <-- CORE 1.0.2: mapped to the box by the editor
            box.focus({ preventScroll : true });
            box.setSelectionRange(start, end);
        };
        return [
            { label : Na__Menu__Label('Cut'), shortcut : 'Ctrl+X', enabled : has, action : function () {
                keep();
                if (!Na__Menu__CopyText(box, picked)) return;
                if (isEditor) Na__Menu__InsertIntoEditor(start, end, '');
                else { box.setSelectionRange(start, end); document.execCommand('delete', false); }
            } },
            { label : Na__Menu__Label('Copy'), shortcut : 'Ctrl+C', enabled : has, action : function () { keep(); Na__Menu__CopyText(box, picked); } },
            { label : Na__Menu__Label('Paste'), shortcut : 'Ctrl+V', action : function () { keep(); Na__Menu__Paste(box, isEditor, { start : start, end : end }); } },
            { label : Na__Menu__Label('SelectAll'), shortcut : 'Ctrl+A', enabled : box.value.length > 0, action : function () { box.focus({ preventScroll : true }); box.select(); } }
        ];
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Drawing, Placing and Closing the Menu
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | The Menu Element (Built Once)
    // ------------------------------------------------------------
    function Na__Menu__Element() {
        if (Na__Menu__State.Element && document.body.contains(Na__Menu__State.Element)) return Na__Menu__State.Element;
        const menu = document.createElement('div');
        menu.className = 'Na__Notepad__ContextMenu';
        menu.setAttribute('role', 'menu');
        menu.hidden = true;
        menu.addEventListener('mousedown', function (event) { event.preventDefault(); });   // <-- The editor keeps its focus and selection
        menu.addEventListener('contextmenu', function (event) { event.preventDefault(); event.stopPropagation(); });
        document.body.appendChild(menu);
        Na__Menu__State.Element = menu;
        return menu;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | One Item's Button
    // ------------------------------------------------------------
    function Na__Menu__Button(item) {
        const button = document.createElement('button');
        button.type = 'button';
        button.className = 'Na__Notepad__ContextMenu__Item' + (item.strong ? ' Na__Notepad__ContextMenu__Item--Suggestion' : '');
        button.setAttribute('role', 'menuitem');
        button.tabIndex = -1;
        const label = document.createElement('span');
        label.className = 'Na__Notepad__ContextMenu__Label';
        label.textContent = String(item.label);
        button.appendChild(label);
        if (item.shortcut) {
            const keys = document.createElement('span');
            keys.className = 'Na__Notepad__ContextMenu__Shortcut';
            keys.textContent = String(item.shortcut);
            button.appendChild(keys);
        }
        if (item.hint) button.title = String(item.hint);
        if (item.enabled === false) { button.disabled = true; button.setAttribute('aria-disabled', 'true'); }
        return button;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Line Between Sections
    // ------------------------------------------------------------
    function Na__Menu__Separator() {
        const line = document.createElement('div');
        line.className = 'Na__Notepad__ContextMenu__Separator';
        line.setAttribute('role', 'separator');
        return line;
    }
    // ------------------------------------------------------------


    // FUNCTION | Show the Menu at a Point, Kept Inside the Window
    // ------------------------------------------------------------
    // @param  {number} x, y      Client coordinates of the right click
    // @param  {Array}  sections  From Na__Menu__Collect
    // @return {boolean} false when there was nothing to show
    // ------------------------------------------------------------
    function Na__Menu__Show(x, y, sections) {
        Na__Menu__Close();
        if (!sections.length) return false;
        const menu  = Na__Menu__Element();
        const state = Na__Menu__State;
        menu.textContent = '';
        state.Items = [];
        sections.forEach(function (section, index) {
            if (index > 0) menu.appendChild(Na__Menu__Separator());
            section.items.forEach(function (item) {
                if (item.separator) { menu.appendChild(Na__Menu__Separator()); return; }
                const button = Na__Menu__Button(item);
                menu.appendChild(button);
                if (item.enabled === false || typeof item.action !== 'function') return;
                const entry = { button : button, item : item };
                state.Items.push(entry);
                button.addEventListener('click', function () { Na__Menu__Run(entry); });
                button.addEventListener('mousemove', function () { Na__Menu__Highlight(state.Items.indexOf(entry)); });
            });
        });

        menu.style.left = '0px';
        menu.style.top  = '0px';
        menu.style.maxHeight = (window.innerHeight - 2 * Na__Menu__CONFIG.EdgeGapPx) + 'px';
        menu.hidden = false;
        const gap  = Na__Menu__CONFIG.EdgeGapPx;
        const rect = menu.getBoundingClientRect();
        let left = x, top = y;
        if (left + rect.width  > window.innerWidth  - gap) left = Math.max(gap, x - rect.width);   // <-- Open to the left at the right edge
        if (top  + rect.height > window.innerHeight - gap) top  = Math.max(gap, y - rect.height);  // <-- Open upwards at the bottom edge
        left = Math.max(gap, Math.min(left, window.innerWidth  - rect.width  - gap));
        top  = Math.max(gap, Math.min(top,  window.innerHeight - rect.height - gap));
        menu.style.left = Math.round(left) + 'px';
        menu.style.top  = Math.round(top)  + 'px';
        state.Open   = true;
        state.Active = -1;
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Close the Menu
    // ------------------------------------------------------------
    function Na__Menu__Close() {
        const state = Na__Menu__State;
        if (state.Element) { state.Element.hidden = true; state.Element.textContent = ''; }
        state.Items  = [];
        state.Active = -1;
        state.Open   = false;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Highlight One Item (Mouse or Keyboard)
    // ------------------------------------------------------------
    function Na__Menu__Highlight(index) {
        const state = Na__Menu__State;
        state.Items.forEach(function (entry, i) { entry.button.classList.toggle('Na__Notepad__ContextMenu__Item--Active', i === index); });
        state.Active = index;
        if (index >= 0 && state.Items[index]) state.Items[index].button.scrollIntoView({ block : 'nearest' });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Close, Then Run an Item's Action
    // ------------------------------------------------------------
    function Na__Menu__Run(entry) {
        Na__Menu__Close();
        try { entry.item.action(); }
        catch (error) {
            console.error('[Na Notepad] Menu item "' + entry.item.label + '" failed:', error);
            Na__Menu__Say('“' + entry.item.label + '” failed: ' + error.message, 'error');
        }
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Opening: Right Click, Menu Key, Shift+F10
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Where the Caret Is on Screen (for the Menu Key)
    // ------------------------------------------------------------
    // Walks the editor's mirror (the backdrop holds the same text) to the
    // caret's character and measures it.
    // ------------------------------------------------------------
    function Na__Menu__CaretPoint(offset) {
        if (NS.Editor && typeof NS.Editor.pointFromOffset === 'function') {          // <-- CORE 1.0.2: the backdrop paints the view text, so CORE maps the offset
            const point = NS.Editor.pointFromOffset(offset);
            if (point) return point;
        }
        const backdrop = document.getElementById('Na__Notepad__Editor__Backdrop');
        const field    = Na__Menu__Field();
        if (!backdrop || !field) return null;
        const walker = document.createTreeWalker(backdrop, NodeFilter.SHOW_TEXT);
        let left = offset, node;
        while ((node = walker.nextNode())) {
            if (left <= node.length) {
                const range = document.createRange();
                range.setStart(node, left);
                range.setEnd(node, left);
                const rect = range.getClientRects()[0] || range.getBoundingClientRect();
                if (rect && (rect.width || rect.height || rect.left || rect.top)) return { x : rect.left, y : rect.bottom };
                break;
            }
            left -= node.length;
        }
        const box = field.getBoundingClientRect();
        return { x : box.left + 16, y : box.top + 16 };
    }
    // ------------------------------------------------------------


    // FUNCTION | Build ctx for a Right Click (or the Menu Key) and Open
    // ------------------------------------------------------------
    // @param {Event}   event
    // @param {boolean} fromKeyboard  Menu key or Shift+F10: open at the caret
    // ------------------------------------------------------------
    function Na__Menu__OpenFor(event, fromKeyboard) {
        const target = event.target;
        const where  = Na__Menu__WhereOf(target);
        const ctx = { where : where, target : target, offset : null, word : null, wordStart : null, wordEnd : null, selection : { start : 0, end : 0 }, event : event };
        let x = event.clientX, y = event.clientY;

        if (where === 'editor' && NS.Editor) {
            const field = Na__Menu__Field();
            const sel   = typeof NS.Editor.getSelection === 'function' ? NS.Editor.getSelection() : { start : field.selectionStart, end : field.selectionEnd };   // <-- CORE 1.0.2: full-text offsets, like offsetFromPoint's
            let offset  = fromKeyboard ? sel.end : NS.Editor.offsetFromPoint(event.clientX, event.clientY);
            if (offset == null) offset = sel.end;
            const inside = sel.end > sel.start && offset >= sel.start && offset <= sel.end;
            if (!inside && !fromKeyboard) {                                            // <-- A right click outside the selection moves the caret there
                if (typeof NS.Editor.setSelection === 'function') NS.Editor.setSelection(offset, offset);   // <-- CORE 1.0.2
                else { field.focus({ preventScroll : true }); field.setSelectionRange(offset, offset); }
                sel.start = sel.end = offset;
            }
            ctx.offset    = offset;
            ctx.selection = sel;
            const found   = NS.Editor.wordAt(offset);
            if (found) { ctx.word = found.word; ctx.wordStart = found.start; ctx.wordEnd = found.end; }
            if (fromKeyboard) { const point = Na__Menu__CaretPoint(offset); if (point) { x = point.x; y = point.y; } }
        } else if (fromKeyboard) {
            const rect = (target && target.getBoundingClientRect) ? target.getBoundingClientRect() : { left : 20, top : 20 };
            x = rect.left + 12; y = rect.top + 12;
        }
        return Na__Menu__Show(x, y, Na__Menu__Collect(ctx));
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Window's Right Click
    // ------------------------------------------------------------
    function Na__Menu__OnContextMenu(event) {
        if (event.shiftKey) { Na__Menu__Close(); return; }                            // <-- Shift + right click: the browser's own menu (Inspect)
        event.preventDefault();
        const fromKeyboard = event.button !== 2 && event.clientX === 0 && event.clientY === 0;
        Na__Menu__OpenFor(event, fromKeyboard || Na__Menu__State.KeyboardOpen === true);
        Na__Menu__State.KeyboardOpen = false;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Keys: Drive the Open Menu, or Open It
    // ------------------------------------------------------------
    function Na__Menu__OnKeyDown(event) {
        const state = Na__Menu__State;
        if (!state.Open) {
            if (event.key === 'ContextMenu' || (event.key === 'F10' && event.shiftKey)) state.KeyboardOpen = true;   // <-- The contextmenu event follows
            return;
        }
        if (/^(Shift|Control|Alt|Meta|AltGraph|CapsLock)$/.test(event.key)) return;    // <-- A modifier on its own changes nothing
        const count = state.Items.length;
        const step  = function (delta) {
            if (!count) return;
            let next = state.Active;
            next = next < 0 ? (delta > 0 ? 0 : count - 1) : (next + delta + count) % count;
            Na__Menu__Highlight(next);
        };
        let handled = true;
        switch (event.key) {
            case 'ArrowDown' : step(1);  break;
            case 'ArrowUp'   : step(-1); break;
            case 'Home'      : if (count) Na__Menu__Highlight(0); break;
            case 'End'       : if (count) Na__Menu__Highlight(count - 1); break;
            case 'Enter'     :
            case ' '         : if (state.Active >= 0) Na__Menu__Run(state.Items[state.Active]); else Na__Menu__Close(); break;
            case 'Escape'    : Na__Menu__Close(); break;
            case 'Tab'       : Na__Menu__Close(); break;
            default          : handled = false; Na__Menu__Close();                    // <-- Any other key closes it and does its usual job
        }
        if (handled) { event.preventDefault(); event.stopPropagation(); }
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Press Outside the Menu Closes It
    // ------------------------------------------------------------
    function Na__Menu__OnPointerDown(event) {
        if (!Na__Menu__State.Open) return;
        if (Na__Menu__State.Element && Na__Menu__State.Element.contains(event.target)) return;
        Na__Menu__Close();
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Scrolling Anything but the Menu Closes It
    // ------------------------------------------------------------
    function Na__Menu__OnScroll(event) {
        if (!Na__Menu__State.Open) return;
        if (Na__Menu__State.Element && Na__Menu__State.Element.contains(event.target)) return;
        Na__Menu__Close();
    }
    // ------------------------------------------------------------


    // FUNCTION | Listen Across the Whole Window (Once)
    // ------------------------------------------------------------
    function Na__Menu__Install() {
        if (Na__Menu__State.Installed || typeof document === 'undefined') return;
        Na__Menu__State.Installed = true;
        document.addEventListener('contextmenu', Na__Menu__OnContextMenu, true);
        document.addEventListener('keydown',     Na__Menu__OnKeyDown,     true);        // <-- Capture: the editor never sees keys meant for the menu
        document.addEventListener('mousedown',   Na__Menu__OnPointerDown, true);
        document.addEventListener('scroll',      Na__Menu__OnScroll,      true);
        window.addEventListener('resize', Na__Menu__Close);
        window.addEventListener('blur',   Na__Menu__Close);
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports and Start
// -----------------------------------------------------------------------------

    NS.ContextMenu = {
        register        : Na__Menu__Register,
        close           : Na__Menu__Close,
        onClipboardText : Na__Menu__OnClipboardText,
        get isOpen()    { return Na__Menu__State.Open; },
        get sections()  { return Na__Menu__State.Sections.map(function (section) { return { name : section.name, order : section.order }; }); },
        _test : {                                                                       // <-- For the dev tests only
            openAt  : function (x, y, ctx) { return Na__Menu__Show(x, y, Na__Menu__Collect(ctx)); },
            collect : Na__Menu__Collect,
            whereOf : Na__Menu__WhereOf,
            items   : function () { return Na__Menu__State.Items.map(function (entry) { return entry.item.label; }); },
            element : function () { return Na__Menu__State.Element; }
        }
    };

    Na__Menu__Register('Spelling', Na__Menu__CONFIG.SpellingOrder, Na__Menu__SpellingItems);
    Na__Menu__Register('Edit',     Na__Menu__CONFIG.EditOrder,     Na__Menu__EditItems);
    Na__Menu__Install();                                                                // <-- At load: the webpage's menu never shows, even before Boot is ready
    if (NS.Tabs && typeof NS.Tabs.onShow === 'function') {
        ['notes', 'images', 'share'].forEach(function (name) { NS.Tabs.onShow(name, Na__Menu__Close); });
    }

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
