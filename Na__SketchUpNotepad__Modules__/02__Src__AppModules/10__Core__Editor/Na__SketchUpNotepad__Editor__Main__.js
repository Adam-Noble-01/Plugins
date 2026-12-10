// =============================================================================
// NA SKETCHUP NOTEPAD - CORE EDITOR - MAIN
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__Editor__Main__.js
// NAMESPACE  : window.Na__Notepad.Editor
// MODULE     : Editor
// AUTHOR     : Noble Architecture
// PURPOSE    : The note's editing surface: a native textarea that holds the
//              text, over a mirrored backdrop that paints the decorations
//              (all-capitals lines in bold, spelling, image tokens), with
//              picture lines and captures folded into cards (1.0.2), plus the
//              API every system uses to read, insert and decorate the note
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - WHY A TEXTAREA OVER A BACKDROP: IdeaSpace's own code field technique
//   (Ids__NoteText__Editor__.js 0.0.3; Adam: "There shouldnt be two states,
//   should be WYSIWYD"). The textarea stays the single source of the text, so
//   native undo, the caret, selection, IME and paste all keep working; its own
//   text is transparent and the backdrop underneath draws a copy with the
//   decorations, in the same font, padding, wrap and scroll.
// - DECORATIONS NEVER CHANGE A GLYPH'S WIDTH, or the caret would drift from the
//   painted text. Bold is faux bold (-webkit-text-stroke), spelling is an
//   underline, an image token is a tint. Real font-weight is forbidden here.
// - THE BOLD RULE is TextRules.isCapsLine, IdeaSpace's rule per LINE.
// - CARDS (1.0.2, Editor__Cards__.js): the textarea holds the VIEW text, in
//   which a folded block is one private-use character. getText() is ALWAYS the
//   full note, and EVERY offset in this API is a full-note offset, mapped to
//   the textarea here. Decorators still get the view text.
// - A CARD STAYS ALONE ON ITS LINE. Typing beside one goes onto a new line;
//   Backspace or Delete that would pull text onto a card's line steps to it
//   or selects it instead. Copy, Cut and drag give the full text.
// - FOLDING after an edit happens inside the same edit where it can (an
//   insert, a paste, a viewer save: one undo step). A block finished by
//   typing folds as a second step, so Ctrl+Z first shows its text again.
//   Undo and redo never fold, or Ctrl+Z could never get past a fold.
// - THE LAST CARET is tracked while the note has focus and kept when it does
//   not, so a toolbar button (Capture Camera) inserts where Adam last typed.
//   After an insert the caret waits at the start of the line below it.
// - EVERY EDIT FROM CODE goes through execCommand('insertText'), so Ctrl+Z in
//   the note undoes it like typing; setting the value is the fallback.
// - SAVING: a pause of one second sends the text to Ruby with the model token
//   it was loaded with, so a late save after a model switch still lands in
//   the right model (note 15, requests carry a context token).
//
// RUBY CALLBACKS : Na__Notepad__Core__SaveNotes ({ text, modelToken })
// RUBY CALLS     : Na__Notepad.Editor.receiveNotes({ text, modelToken, modelTitle })
//                  Na__Notepad.Editor.markSaved({ modelToken, ok, message })
// WINDOW GLOBALS : Na__Notepad.Editor (contract 4.1, EditorCards contract 4.1)
//
// =============================================================================

(function () {
    'use strict';

    window.Na__Notepad = window.Na__Notepad || {};
    const NS = window.Na__Notepad;

// -----------------------------------------------------------------------------
// REGION | Constants and State
// -----------------------------------------------------------------------------

    const Na__Editor__FIELD_ID        = 'Na__Notepad__Editor__Field';
    const Na__Editor__BACKDROP_ID     = 'Na__Notepad__Editor__Backdrop';
    const Na__Editor__CONTAINER_ID    = 'Na__Notepad__Editor';
    const Na__Editor__SAVED_ID        = 'Na__Notepad__Status__Saved';
    const Na__Editor__SAVE_CALLBACK   = 'Na__Notepad__Core__SaveNotes';
    const Na__Editor__SAVE_DELAY_MS   = 1000;                                       // <-- 1.0.0's pause before a save, kept
    const Na__Editor__TAB_TEXT        = '    ';                                     // <-- Tab indents by four spaces, as IdeaSpace's code field
    const Na__Editor__CLASS_CAPS      = 'na-notepad__caps-line';
    const Na__Editor__CLASS_IMAGE     = 'na-notepad__image-token';
    const Na__Editor__PAINT_LATEST_MS = 120;                                       // <-- A repaint waits for the next frame, never longer than this

    const Na__Editor__State = {
        Field        : null,
        Backdrop     : null,
        Container    : null,
        Decorators   : new Map(),                                                  // <-- name -> fn(text) -> ranges; insertion order is paint order
        Listeners    : [],
        LastCaret    : { start : 0, end : 0 },                                     // <-- VIEW offsets, as the textarea gives them
        ModelToken   : '',
        Unsaved      : false,
        SaveTimer    : null,
        PaintQueued  : false,
        FoldMap      : null,                                                       // <-- The session's fold map: never emptied (Ctrl+Z brings cards back)
        InEdit       : false,                                                      // <-- An edit from this file is running: its own input events only repaint
        Composing    : false,                                                      // <-- IME composition: nothing is folded until it ends
        PendingEdit  : null                                                        // <-- The selection just before a typed edit, for the fold after it
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | The View and the Full Note
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | The Fold Engine and the Session's Map
    // ------------------------------------------------------------
    function Na__Editor__Fold() {
        return NS.Fold;
    }

    function Na__Editor__Map() {
        const s = Na__Editor__State;
        if (!s.FoldMap && NS.Fold) s.FoldMap = NS.Fold.createMap();
        return s.FoldMap;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | What the Textarea Holds (Cards as One Character Each)
    // ------------------------------------------------------------
    function Na__Editor__View() {
        return Na__Editor__State.Field ? Na__Editor__State.Field.value : '';
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Is This Character a Card?
    // ------------------------------------------------------------
    function Na__Editor__IsCard(character) {
        const map = Na__Editor__Map();
        return !!map && NS.Fold.isCard(map, character);
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A View Offset as a Full-Note Offset, and Back
    // ------------------------------------------------------------
    function Na__Editor__ToFull(viewOffset) {
        const map = Na__Editor__Map();
        return map ? NS.Fold.toFull(map, Na__Editor__View(), viewOffset) : viewOffset;
    }

    function Na__Editor__ToView(fullOffset, bias) {
        const map = Na__Editor__Map();
        return map ? NS.Fold.toView(map, Na__Editor__View(), fullOffset, bias) : fullOffset;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Fold a Full Note Into a View
    // ------------------------------------------------------------
    function Na__Editor__FoldNote(full) {
        const map = Na__Editor__Map();
        if (!map) return full;
        const clashes = NS.Fold.reserve(map, full);
        if (clashes.length) console.warn('[Na Notepad] The note holds ' + clashes.length + ' character(s) already used for cards this session.');
        return NS.Fold.foldText(map, full);
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Painting the Backdrop
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Escape Text for innerHTML
    // ------------------------------------------------------------
    function Na__Editor__Escape(text) {
        return text.replace(/[&<>]/g, function (c) { return c === '&' ? '&amp;' : (c === '<' ? '&lt;' : '&gt;'); });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | CORE's Own Decorations: Caps Lines and Image Tokens
    // ------------------------------------------------------------
    function Na__Editor__CoreRanges(text) {
        const rules  = window.Na__Notepad.TextRules;
        const ranges = [];
        rules.lines(text).forEach(function (line) {
            if (line.caps && line.end > line.start) ranges.push({ start : line.start, end : line.end, className : Na__Editor__CLASS_CAPS });
        });
        const token = new RegExp(rules.IMAGE_TOKEN.source, 'g');
        let match;
        while ((match = token.exec(text)) !== null) {
            ranges.push({ start : match.index, end : match.index + match[0].length, className : Na__Editor__CLASS_IMAGE });
        }
        return ranges;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Every Decoration Range, CORE's First, Then Each Decorator's
    // ------------------------------------------------------------
    function Na__Editor__CollectRanges(text) {
        let ranges = Na__Editor__CoreRanges(text);
        Na__Editor__State.Decorators.forEach(function (fn, name) {
            let found;
            try { found = fn(text); }
            catch (error) { console.error('[Na Notepad] Decorator ' + name + ' failed:', error); return; }
            if (!Array.isArray(found)) return;
            found.forEach(function (range) {
                const start = Math.max(0, Math.floor(Number(range && range.start)));
                const end   = Math.min(text.length, Math.floor(Number(range && range.end)));
                const cls   = String((range && range.className) || '').replace(/[^A-Za-z0-9_\- ]/g, '').trim();
                if (Number.isFinite(start) && Number.isFinite(end) && end > start && cls) ranges.push({ start : start, end : end, className : cls });
            });
        });
        return ranges;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Keep Decorations Off the Cards, and Mark Each Card
    // ------------------------------------------------------------
    // A card's character is never decorated; it gets an anchor span instead,
    // which the card layer measures to place the card on its line.
    // ------------------------------------------------------------
    function Na__Editor__CutAroundCards(ranges, cards) {
        if (!cards.length) return ranges;
        const at  = cards.map(function (card) { return card.view; });
        const out = [];
        ranges.forEach(function (range) {
            let low = 0, high = at.length;
            while (low < high) { const middle = (low + high) >> 1; if (at[middle] < range.start) low = middle + 1; else high = middle; }
            let start = range.start;
            for (let i = low; i < at.length && at[i] < range.end; i++) {
                if (at[i] > start) out.push({ start : start, end : at[i], className : range.className });
                start = at[i] + 1;
            }
            if (range.end > start) out.push({ start : start, end : range.end, className : range.className });
        });
        cards.forEach(function (card) { out.push({ start : card.view, end : card.view + 1, className : NS.Fold.ANCHOR_CLASS }); });
        return out;
    }
    // ------------------------------------------------------------


    // FUNCTION | Build the Backdrop's HTML From the Text and Its Ranges
    // ------------------------------------------------------------
    // A sweep over the range edges: each stretch between two edges becomes one
    // span carrying every class that covers it, so overlapping decorations
    // (a misspelt word on a caps line) both show. Exported for node tests.
    // ------------------------------------------------------------
    function Na__Editor__BuildHtml(text, ranges) {
        const events = [];
        ranges.forEach(function (range) {
            events.push({ at : range.start, delta : 1,  cls : range.className });
            events.push({ at : range.end,   delta : -1, cls : range.className });
        });
        events.sort(function (a, b) { return a.at - b.at; });
        const active = new Map();
        let html   = '';
        let cursor = 0;
        let index  = 0;
        while (cursor < text.length || index < events.length) {
            const next = index < events.length ? Math.min(events[index].at, text.length) : text.length;
            if (next > cursor) {
                const piece   = Na__Editor__Escape(text.slice(cursor, next));
                const classes = Array.from(active.keys()).filter(function (cls) { return active.get(cls) > 0; });
                html  += classes.length ? '<span class="' + classes.join(' ') + '">' + piece + '</span>' : piece;
                cursor = next;
            }
            if (index >= events.length) break;
            while (index < events.length && Math.min(events[index].at, text.length) === cursor) {
                const event = events[index];
                active.set(event.cls, (active.get(event.cls) || 0) + event.delta);
                index += 1;
            }
        }
        return html + '\n';                                                          // <-- A textarea shows the empty line after a last newline; a div needs one more
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Keep the Backdrop and the Cards Scrolled With the Field
    // ------------------------------------------------------------
    function Na__Editor__SyncScroll() {
        const s = Na__Editor__State;
        if (!s.Field || !s.Backdrop) return;
        s.Backdrop.scrollTop  = s.Field.scrollTop;
        s.Backdrop.scrollLeft = s.Field.scrollLeft;
        if (NS.Cards) NS.Cards.syncScroll();
    }
    // ------------------------------------------------------------


    // FUNCTION | Repaint the Backdrop Now, Then Place the Cards
    // ------------------------------------------------------------
    function Na__Editor__Paint() {
        const s = Na__Editor__State;
        s.PaintQueued = false;
        if (!s.Field || !s.Backdrop) return;
        const text  = s.Field.value;
        const map   = Na__Editor__Map();
        const cards = map ? NS.Fold.index(map, text).cards : [];
        s.Backdrop.innerHTML = Na__Editor__BuildHtml(text, Na__Editor__CutAroundCards(Na__Editor__CollectRanges(text), cards));
        Na__Editor__SyncScroll();
        if (NS.Cards) {
            try { NS.Cards.layout(); }
            catch (error) { console.error('[Na Notepad] The cards could not be drawn:', error); }
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Repaint at the Next Frame (Many Edits, One Paint)
    // ------------------------------------------------------------
    // Frames stop while the window is covered or minimised, but SPELL's right
    // click and the Images tab read the backdrop, so a timer makes sure the
    // paint happens within PAINT_LATEST_MS even with no frame.
    // ------------------------------------------------------------
    function Na__Editor__RefreshDecorations() {
        const s = Na__Editor__State;
        if (s.PaintQueued) return;
        s.PaintQueued = true;
        window.requestAnimationFrame(Na__Editor__PaintIfQueued);
        setTimeout(Na__Editor__PaintIfQueued, Na__Editor__PAINT_LATEST_MS);
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Paint Once, Whichever of Frame or Timer Comes First
    // ------------------------------------------------------------
    function Na__Editor__PaintIfQueued() {
        if (Na__Editor__State.PaintQueued) Na__Editor__Paint();
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Caret, Selection and Words (Full-Note Offsets)
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Remember the Caret While the Note Has Focus
    // ------------------------------------------------------------
    function Na__Editor__TrackCaret() {
        const field = Na__Editor__State.Field;
        if (!field || document.activeElement !== field) return;
        Na__Editor__State.LastCaret = { start : field.selectionStart, end : field.selectionEnd };
        if (NS.Cards) NS.Cards.showSelection();
    }
    // ------------------------------------------------------------


    // FUNCTION | The Caret Where Adam Last Was (Full-Note Offsets)
    // ------------------------------------------------------------
    function Na__Editor__GetLastCaret() {
        Na__Editor__TrackCaret();                                                  // <-- While the note has focus the LIVE caret wins (a drag released outside the box fires nothing we watch)
        const length = Na__Editor__View().length;
        const caret  = Na__Editor__State.LastCaret;
        const start  = Math.max(0, Math.min(length, caret.start));
        const end    = Math.max(start, Math.min(length, caret.end));
        return { start : Na__Editor__ToFull(start), end : Na__Editor__ToFull(end) };
    }
    // ------------------------------------------------------------


    // FUNCTION | Select a Range of the Note (Full-Note Offsets)
    // ------------------------------------------------------------
    // An edge inside a card's block widens to take the whole card.
    // ------------------------------------------------------------
    function Na__Editor__SetSelection(start, end) {
        const field = Na__Editor__State.Field;
        if (!field) return false;
        const from = Math.max(0, Math.floor(Number(start) || 0));
        const to   = Math.max(from, Math.floor(Number(end == null ? start : end) || 0));
        const a    = Na__Editor__ToView(from, 'start');
        const b    = to === from ? a : Na__Editor__ToView(to, 'end');
        try { field.focus({ preventScroll : true }); } catch (error) { /* hidden tab */ }
        field.setSelectionRange(a, b);
        Na__Editor__State.LastCaret = { start : a, end : b };
        if (NS.Cards) NS.Cards.showSelection();
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | The Word Around an Offset
    // ------------------------------------------------------------
    function Na__Editor__WordAt(offset) {
        return window.Na__Notepad.TextRules.wordAt(Na__Editor__GetText(), offset);
    }
    // ------------------------------------------------------------


    // FUNCTION | The Text Offset Under a Screen Point (Right Click, Drop)
    // ------------------------------------------------------------
    // The field's own text is transparent, but the backdrop holds the same
    // characters in the same places. For one hit test the field and the cards
    // let the pointer through and the backdrop takes it; the view offset is
    // the length of the backdrop's text before the hit.
    // ------------------------------------------------------------
    function Na__Editor__OffsetFromPoint(clientX, clientY) {
        const s = Na__Editor__State;
        if (!s.Field || !s.Backdrop || typeof document.caretRangeFromPoint !== 'function') return null;
        const fieldEvents = s.Field.style.pointerEvents;
        const backEvents  = s.Backdrop.style.pointerEvents;
        let hit = null;
        const test = function () { return document.caretRangeFromPoint(clientX, clientY); };
        try {
            s.Field.style.pointerEvents    = 'none';
            s.Backdrop.style.pointerEvents = 'auto';
            Na__Editor__SyncScroll();
            hit = NS.Cards ? NS.Cards.withoutHits(test) : test();
        } finally {
            s.Field.style.pointerEvents    = fieldEvents;
            s.Backdrop.style.pointerEvents = backEvents;
        }
        if (!hit || !s.Backdrop.contains(hit.startContainer)) return null;
        const before = document.createRange();
        before.setStart(s.Backdrop, 0);
        before.setEnd(hit.startContainer, hit.startOffset);
        return Na__Editor__ToFull(Math.min(s.Field.value.length, before.toString().length));
    }
    // ------------------------------------------------------------


    // FUNCTION | The Screen Point of an Offset (Below the Caret There)
    // ------------------------------------------------------------
    // @return {{x, y}|null}  For a menu opened from the keyboard (SPELL)
    // ------------------------------------------------------------
    function Na__Editor__PointFromOffset(offset) {
        const s = Na__Editor__State;
        if (!s.Field || !s.Backdrop) return null;
        Na__Editor__SyncScroll();
        let left = Na__Editor__ToView(offset, 'start');
        const walker = document.createTreeWalker(s.Backdrop, NodeFilter.SHOW_TEXT);
        let node;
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
        return null;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Reading and Changing the Text
// -----------------------------------------------------------------------------

    // FUNCTION | The Whole Note (ALWAYS the Full Text, Exactly What Is Saved)
    // ------------------------------------------------------------
    function Na__Editor__GetText() {
        const view = Na__Editor__View();
        const map  = Na__Editor__Map();
        return map ? NS.Fold.expand(map, view) : view;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Tell Every onChange Listener
    // ------------------------------------------------------------
    function Na__Editor__Notify() {
        const text = Na__Editor__GetText();
        Na__Editor__State.Listeners.forEach(function (fn) {
            try { fn(text); }
            catch (error) { console.error('[Na Notepad] A change listener failed:', error); }
        });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | After Any Edit: Paint, Tell Listeners, Plan a Save
    // ------------------------------------------------------------
    function Na__Editor__AfterEdit() {
        Na__Editor__RefreshDecorations();
        Na__Editor__Notify();
        Na__Editor__ScheduleSave();
    }
    // ------------------------------------------------------------


    // FUNCTION | Replace the Whole Note From Code (Saved Like Typing)
    // ------------------------------------------------------------
    function Na__Editor__SetText(text) {
        const field = Na__Editor__State.Field;
        if (!field) return;
        field.value = Na__Editor__FoldNote(String(text == null ? '' : text));
        Na__Editor__State.LastCaret = { start : field.value.length, end : field.value.length };
        Na__Editor__AfterEdit();
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Replace a Range of the VIEW as One Undoable Edit
    // ------------------------------------------------------------
    // @param {number} from, to  View offsets
    // @param {string} text      View text (cards as their characters)
    // @param {number} caret     Where the caret waits after it (view)
    // ------------------------------------------------------------
    function Na__Editor__ApplyViewEdit(from, to, text, caret) {
        const s     = Na__Editor__State;
        const field = s.Field;
        if (!field) return false;
        const view   = field.value;
        const a      = Math.max(0, Math.min(view.length, Math.floor(Number(from) || 0)));
        const b      = Math.max(a, Math.min(view.length, Math.floor(Number(to) || 0)));
        const insert = String(text == null ? '' : text);
        const expect = view.slice(0, a) + insert + view.slice(b);
        if (expect !== view) {
            let done = false;
            s.InEdit = true;
            try {
                field.focus({ preventScroll : true });
                field.setSelectionRange(a, b);
                done = insert.length ? document.execCommand('insertText', false, insert)
                                     : (a === b || document.execCommand('delete', false));
            } catch (error) {
                done = false;
            } finally {
                s.InEdit = false;
            }
            if (!done || field.value !== expect) {                                  // <-- Hidden tab or a refusal: still make the edit, without undo
                field.value = expect;
                Na__Editor__AfterEdit();                                             // <-- execCommand's own input event did not run
            }
        }
        const at = Math.max(0, Math.min(expect.length, caret == null ? a + insert.length : Math.floor(caret)));
        try { field.setSelectionRange(at, at); } catch (error) { /* hidden tab */ }
        s.LastCaret = { start : at, end : at };
        if (NS.Cards) NS.Cards.showSelection();
        return true;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Replace a Range of the Full Note, Folding What It Brings
    // ------------------------------------------------------------
    // @param {{lineBelow: boolean}} options  lineBelow: the caret goes to the
    //        start of the line after the new text (a block insert)
    // ------------------------------------------------------------
    function Na__Editor__ReplaceFull(start, end, text, options) {
        const field = Na__Editor__State.Field;
        if (!field) return false;
        const map    = Na__Editor__Map();
        const view   = field.value;
        const full   = Na__Editor__GetText();
        const from   = Math.max(0, Math.min(full.length, Math.floor(Number(start) || 0)));
        const to     = Math.max(from, Math.min(full.length, Math.floor(Number(end) || 0)));
        const insert = map ? NS.Fold.sanitise(map, text) : String(text == null ? '' : text);
        if (!map) return Na__Editor__ApplyViewEdit(from, to, insert);
        let a = from;
        let b = to;
        const first = NS.Fold.cardInside(map, view, from);                            // <-- An edge inside a card: the whole card is opened, edited and folded again
        const last  = NS.Fold.cardInside(map, view, to);
        if (first) a = first.full;
        if (last)  b = last.full + last.length;
        const piece = full.slice(a, from) + insert + full.slice(to, b);
        const va    = NS.Fold.toView(map, view, a, 'start');
        const vb    = NS.Fold.toView(map, view, b, 'end');
        const out   = NS.Fold.foldPiece(map, view, va, vb, piece);
        const after = view.slice(0, va) + out + view.slice(vb);
        let caret   = va + out.length;
        const onCardLine = caret > 0 && NS.Fold.isCard(map, after.charAt(caret - 1));
        if (!out.endsWith('\n') && after.charAt(caret) === '\n' && (onCardLine || (options && options.lineBelow))) caret += 1;   // <-- Contract 2.8: the caret waits at the start of the line below
        return Na__Editor__ApplyViewEdit(va, vb, out, caret);
    }
    // ------------------------------------------------------------


    // FUNCTION | Replace a Range, Keeping Native Undo (Full-Note Offsets)
    // ------------------------------------------------------------
    // @param {number} start, end  Offsets in the full note
    // @param {string} text        The replacement ('' deletes)
    // @return {boolean} true when the note changed
    // ------------------------------------------------------------
    function Na__Editor__ReplaceRange(start, end, text) {
        return Na__Editor__ReplaceFull(start, end, text, null);
    }
    // ------------------------------------------------------------


    // FUNCTION | Insert Text at the Last Caret
    // ------------------------------------------------------------
    // @param {string} text
    // @param {{block: boolean}} options  block puts the text on lines of its own
    //        and leaves the caret at the start of the line below it
    // ------------------------------------------------------------
    function Na__Editor__InsertAtCaret(text, options) {
        if (!Na__Editor__State.Field) return false;
        const caret  = Na__Editor__GetLastCaret();
        const value  = Na__Editor__GetText();
        const block  = !!(options && options.block);
        let insert   = String(text == null ? '' : text);
        if (block) {
            const before = value.slice(0, caret.start);
            const after  = value.slice(caret.end);
            if (before.length && !before.endsWith('\n')) insert = '\n' + insert;
            if (!insert.endsWith('\n') && !after.startsWith('\n')) insert += '\n';    // <-- The caret then waits on a fresh line below the block
        }
        return Na__Editor__ReplaceFull(caret.start, caret.end, insert, { lineBelow : block });
    }
    // ------------------------------------------------------------


    // FUNCTION | Add or Replace a Named Decorator
    // ------------------------------------------------------------
    // @param {string} name
    // @param {function(string): Array<{start, end, className}>} fn
    // fn gets the text the backdrop shows (cards as one character each) and
    // returns ranges in that text. Each className is CSS on the backdrop: it
    // must not change glyph widths (no font-weight, padding, margin, border or
    // letter-spacing).
    // ------------------------------------------------------------
    function Na__Editor__RegisterDecorator(name, fn) {
        if (typeof fn !== 'function') Na__Editor__State.Decorators.delete(String(name));
        else Na__Editor__State.Decorators.set(String(name), fn);
        Na__Editor__RefreshDecorations();
    }
    // ------------------------------------------------------------


    // FUNCTION | Run a Function After Every Change to the Note
    // ------------------------------------------------------------
    // fn(text) gets the FULL note.
    // ------------------------------------------------------------
    function Na__Editor__OnChange(fn) {
        if (typeof fn === 'function') Na__Editor__State.Listeners.push(fn);
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Cards in the Field: Typing, Deleting, Paste, Copy, Drag
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Does the Line Starting at an Offset Hold Anything?
    // ------------------------------------------------------------
    function Na__Editor__LineHasText(view, at) {
        return at < view.length && view.charAt(at) !== '\n';
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Type Text at the Selection, Keeping Cards on Their Own Lines
    // ------------------------------------------------------------
    // @return {boolean} false when the text needed no help (the browser types it)
    // ------------------------------------------------------------
    function Na__Editor__TypeBesideCards(text, always) {
        const field = Na__Editor__State.Field;
        const view  = field.value;
        const start = field.selectionStart;
        const end   = field.selectionEnd;
        let insert  = text;
        let back    = 0;
        if (start > 0 && Na__Editor__IsCard(view.charAt(start - 1)) && insert.charAt(0) !== '\n') insert = '\n' + insert;
        if (end < view.length && Na__Editor__IsCard(view.charAt(end)) && insert.charAt(insert.length - 1) !== '\n') { insert += '\n'; back = 1; }
        if (insert === text && !always) return false;
        return Na__Editor__ApplyViewEdit(start, end, insert, start + insert.length - back);
    }
    // ------------------------------------------------------------


    // FUNCTION | Before the Browser Types or Deletes (Contract 2.6)
    // ------------------------------------------------------------
    function Na__Editor__OnBeforeInput(event) {
        const s = Na__Editor__State;
        if (s.InEdit || event.isComposing || s.Composing) return;
        const field = s.Field;
        const view  = field.value;
        const start = field.selectionStart;
        const end   = field.selectionEnd;
        const type  = event.inputType || '';
        s.PendingEdit = { start : start, end : end };
        if (type === 'insertText' || type === 'insertReplacementText') {
            const data = event.data != null ? event.data : (event.dataTransfer ? event.dataTransfer.getData('text/plain') : null);
            if (!data) return;
            const map  = Na__Editor__Map();
            const text = map ? NS.Fold.sanitise(map, data) : data;
            const near = (start > 0 && Na__Editor__IsCard(view.charAt(start - 1))) || (end < view.length && Na__Editor__IsCard(view.charAt(end)));
            if (!near && text === data) return;
            event.preventDefault();
            Na__Editor__TypeBesideCards(text, true);
            return;
        }
        if (start !== end) return;
        const c = start;
        if (type === 'deleteContentBackward') {
            if (c >= 2 && view.charAt(c - 1) === '\n' && Na__Editor__IsCard(view.charAt(c - 2)) && Na__Editor__LineHasText(view, c)) {
                event.preventDefault();                                              // <-- Text would join the card above: select the card first
                field.setSelectionRange(c - 2, c - 1);
                Na__Editor__TrackCaret();
                return;
            }
            if (Na__Editor__IsCard(view.charAt(c)) && c >= 2 && view.charAt(c - 1) === '\n' && view.charAt(c - 2) !== '\n') {
                event.preventDefault();                                              // <-- The card would join the line above: step to its end instead
                field.setSelectionRange(c - 1, c - 1);
                Na__Editor__TrackCaret();
            }
            return;
        }
        if (type === 'deleteContentForward') {
            if (c > 0 && Na__Editor__IsCard(view.charAt(c - 1)) && view.charAt(c) === '\n' && Na__Editor__LineHasText(view, c + 1)) {
                event.preventDefault();                                              // <-- The next line would join the card: step to it instead
                field.setSelectionRange(c + 1, c + 1);
                Na__Editor__TrackCaret();
                return;
            }
            if (view.charAt(c) === '\n' && Na__Editor__IsCard(view.charAt(c + 1)) && c > 0 && view.charAt(c - 1) !== '\n') {
                event.preventDefault();                                              // <-- The card below would join this line: select it first
                field.setSelectionRange(c + 1, c + 2);
                Na__Editor__TrackCaret();
            }
        }
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Put a Newline Each Side of Any Card Sharing a Line
    // ------------------------------------------------------------
    function Na__Editor__CardsOnOwnLines(view, caret) {
        const map = Na__Editor__Map();
        let out   = '';
        let last  = 0;
        let moved = caret;
        NS.Fold.index(map, view).cards.forEach(function (card) {
            const i = card.view;
            if (i > 0 && view.charAt(i - 1) !== '\n') { out += view.slice(last, i) + '\n'; last = i; if (i < caret) moved += 1; }
            if (i + 1 < view.length && view.charAt(i + 1) !== '\n') { out += view.slice(last, i + 1) + '\n'; last = i + 1; if (i + 1 <= caret) moved += 1; }
        });
        return { text : out + view.slice(last), caret : moved };
    }
    // ------------------------------------------------------------


    // FUNCTION | After the Browser Typed: Fold What the Edit Finished, Tidy Cards
    // ------------------------------------------------------------
    // Only blocks the edit touched fold, and never the one the caret is inside
    // (Adam editing a block's text after Ctrl+Z showed it). One extra undo step.
    // ------------------------------------------------------------
    function Na__Editor__TidyAfterTyping() {
        const s     = Na__Editor__State;
        const field = s.Field;
        const map   = Na__Editor__Map();
        if (!field || !map) return;
        const view    = field.value;
        const selFrom = field.selectionStart;
        const caret   = field.selectionEnd;
        const pending = s.PendingEdit || { start : selFrom, end : caret };
        s.PendingEdit = null;
        const low  = Math.min(pending.start, selFrom);
        const high = Math.max(caret, low);
        const isCard = function (character) { return NS.Fold.isCard(map, character); };
        const touched = NS.Fold.scan(view, isCard).filter(function (block) {
            return block.start <= high && block.end >= low && !(caret > block.start && caret < block.end);
        });
        let next      = view;
        let nextCaret = caret;
        if (touched.length) {
            const caretFull = NS.Fold.toFull(map, view, caret);
            next = NS.Fold.foldText(map, view, null, function (block) {
                return touched.some(function (t) { return t.start === block.start && t.end === block.end; });
            });
            nextCaret = NS.Fold.toView(map, next, caretFull, 'end');
        }
        const tidy = Na__Editor__CardsOnOwnLines(next, nextCaret);
        if (tidy.text === view) return;
        let p = 0;
        while (p < view.length && p < tidy.text.length && view.charAt(p) === tidy.text.charAt(p)) p += 1;
        let q = 0;
        while (q < view.length - p && q < tidy.text.length - p && view.charAt(view.length - 1 - q) === tidy.text.charAt(tidy.text.length - 1 - q)) q += 1;
        Na__Editor__ApplyViewEdit(p, view.length - q, tidy.text.slice(p, tidy.text.length - q), tidy.caret);
    }
    // ------------------------------------------------------------


    // FUNCTION | After Every Input
    // ------------------------------------------------------------
    function Na__Editor__OnInput(event) {
        const s = Na__Editor__State;
        if (!s.InEdit && !s.Composing && !(event && event.isComposing)) {
            const type = (event && event.inputType) || '';
            if (type.indexOf('history') !== 0) {                                     // <-- Undo and redo never fold: Ctrl+Z must get past a fold
                try { Na__Editor__TidyAfterTyping(); }
                catch (error) { console.error('[Na Notepad] Folding after typing failed:', error); }
            }
        }
        Na__Editor__TrackCaret();
        Na__Editor__AfterEdit();
    }
    // ------------------------------------------------------------


    // FUNCTION | Paste: Text Goes In as One Edit, Folded at Once (Contract 2.7)
    // ------------------------------------------------------------
    // Pictures with no text are IMAGES' own paste (its listener comes after).
    // ------------------------------------------------------------
    function Na__Editor__OnPaste(event) {
        if (event.defaultPrevented) return;
        const data = event.clipboardData;
        if (!data) return;
        const text = data.getData('text/plain');
        if (!text) return;
        const files = (data.files && data.files.length > 0) || Array.from(data.items || []).some(function (item) { return item.kind === 'file'; });
        if (files && !text.trim()) return;
        const field = Na__Editor__State.Field;
        if (!Na__Editor__PasteNeedsCards(field.value, field.selectionStart, field.selectionEnd, text)) return;   // <-- Plain text: the browser's own paste, untouched (IMAGES' text-wins rule relies on it)
        event.preventDefault();
        Na__Editor__ReplaceRange(Na__Editor__ToFull(field.selectionStart), Na__Editor__ToFull(field.selectionEnd), text);
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Does a Paste Need the Editor (a Block, a Card, a Card Beside It)?
    // ------------------------------------------------------------
    // @return {boolean} false when the browser's own paste gives the same note
    // ------------------------------------------------------------
    function Na__Editor__PasteNeedsCards(view, start, end, text) {
        const map = Na__Editor__Map();
        if (!map) return false;
        const isCard = function (character) { return NS.Fold.isCard(map, character); };
        if (NS.Fold.sanitise(map, text) !== text) return true;                       // <-- Windows line ends or card characters to expand
        if (start > 0 && isCard(view.charAt(start - 1))) return true;                 // <-- Beside a card: the newline rule
        if (end < view.length && isCard(view.charAt(end))) return true;
        if (Array.from(view.slice(start, end)).some(isCard)) return true;              // <-- Over a card: the block goes as one edit
        return NS.Fold.scan(text, isCard).length > 0;                                 // <-- A whole capture or picture line folds at once
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Selection as Full Text When It Holds a Card, Else Null
    // ------------------------------------------------------------
    function Na__Editor__SelectionWithCards() {
        const field = Na__Editor__State.Field;
        const map   = Na__Editor__Map();
        if (!field || !map || field.selectionStart === field.selectionEnd) return null;
        const picked = field.value.slice(field.selectionStart, field.selectionEnd);
        const cards  = (picked.match(/[\uE000-\uF8FF]/g) || []).some(function (c) { return NS.Fold.isCard(map, c); });
        if (!cards) return null;
        return picked.replace(/[\uE000-\uF8FF]/g, function (c) { const entry = map.ByChar.get(c); return entry ? entry.source : c; });
    }
    // ------------------------------------------------------------


    // FUNCTION | Copy and Cut Give the Full Text, Never a Card Character
    // ------------------------------------------------------------
    function Na__Editor__OnCopy(event) {
        const full = Na__Editor__SelectionWithCards();
        if (full == null || !event.clipboardData) return;
        event.preventDefault();
        event.clipboardData.setData('text/plain', full);
        if (event.type === 'cut') {
            const field = Na__Editor__State.Field;
            const from  = field.selectionStart;
            Na__Editor__ApplyViewEdit(from, field.selectionEnd, '', from);
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Dragging a Selection Carries the Full Text
    // ------------------------------------------------------------
    function Na__Editor__OnDragStart(event) {
        const full = Na__Editor__SelectionWithCards();
        if (full != null && event.dataTransfer) event.dataTransfer.setData('text/plain', full);
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Saving and Loading (Ruby)
// -----------------------------------------------------------------------------

    // FUNCTION | Plan a Save After a Pause
    // ------------------------------------------------------------
    function Na__Editor__ScheduleSave() {
        const s = Na__Editor__State;
        s.Unsaved = true;
        if (s.SaveTimer) clearTimeout(s.SaveTimer);
        s.SaveTimer = setTimeout(Na__Editor__SaveNow, Na__Editor__SAVE_DELAY_MS);
    }
    // ------------------------------------------------------------


    // FUNCTION | Save Now (Save Notes Button, Leaving, Model Switch)
    // ------------------------------------------------------------
    // @param {{immediate: boolean}} options  immediate skips the bridge's retry
    //        (used while the page unloads, when no timer would run)
    // ------------------------------------------------------------
    function Na__Editor__SaveNow(options) {
        const s = Na__Editor__State;
        if (s.SaveTimer) { clearTimeout(s.SaveTimer); s.SaveTimer = null; }
        const payload = { text : Na__Editor__GetText(), modelToken : s.ModelToken };
        s.Unsaved = false;
        if (options && options.immediate) return window.Na__Notepad.Bridge.callNow(Na__Editor__SAVE_CALLBACK, payload);
        window.Na__Notepad.Bridge.call(Na__Editor__SAVE_CALLBACK, payload).then(function (sent) {
            if (!sent) s.Unsaved = true;                                             // <-- Never reached Ruby: the next pause tries again
        });
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Ruby Sends the Model's Notes (Open, or a Model Switch)
    // ------------------------------------------------------------
    // @param {{text, modelToken, modelTitle}} payload
    // ------------------------------------------------------------
    function Na__Editor__ReceiveNotes(payload) {
        const s    = Na__Editor__State;
        const data = window.Na__Notepad.Bridge.parse(payload);
        if (s.ModelToken && s.ModelToken === data.modelToken && !data.force) return;  // <-- The same model again (a tab refocused): the text on screen stays, undo and caret too
        if (s.Unsaved && s.ModelToken) Na__Editor__SaveNow();                         // <-- The old model's last words go to the old model, by its token
        if (s.SaveTimer) { clearTimeout(s.SaveTimer); s.SaveTimer = null; }
        const viewer = NS.BlockViewer;
        if (viewer && typeof viewer.isOpen === 'function' && viewer.isOpen()) {      // <-- Contract 2.9.5: a model switch closes the viewer (it says if edits were dropped)
            try { viewer.close({ discard : true }); }
            catch (error) { console.error('[Na Notepad] The block viewer did not close:', error); }
        }
        s.ModelToken = String(data.modelToken || '');
        s.Unsaved    = false;
        if (s.Field) {
            s.Field.value      = Na__Editor__FoldNote(String(data.text == null ? '' : data.text));
            s.Field.scrollTop  = 0;
            s.LastCaret        = { start : 0, end : 0 };
        }
        document.title = 'Noble Architecture | Notepad';
        Na__Editor__RefreshDecorations();
        Na__Editor__Notify();
    }
    // ------------------------------------------------------------


    // FUNCTION | Ruby Confirms a Save
    // ------------------------------------------------------------
    // @param {{modelToken, ok, message}} payload
    // ------------------------------------------------------------
    function Na__Editor__MarkSaved(payload) {
        const data = window.Na__Notepad.Bridge.parse(payload);
        if (data.ok === false) {
            Na__Editor__State.Unsaved = true;
            window.Na__Notepad.Status.show(data.message || 'The note could not be saved to the model.', { kind : 'error' });
            return;
        }
        const saved = document.getElementById(Na__Editor__SAVED_ID);
        if (saved) saved.textContent = 'Last saved: ' + new Date().toLocaleTimeString('en-GB');
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Start-Up
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Keys the Note Handles Itself
    // ------------------------------------------------------------
    function Na__Editor__OnKeyDown(event) {
        if (event.key === 'Tab' && !event.shiftKey && !event.ctrlKey && !event.altKey && !event.metaKey) {
            event.preventDefault();                                                  // <-- Tab indents (Markdown lists) instead of leaving the note
            Na__Editor__TypeBesideCards(Na__Editor__TAB_TEXT, true);
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Build the Editor (Called by Boot Before Any System Loads)
    // ------------------------------------------------------------
    function Na__Editor__Init() {
        const s = Na__Editor__State;
        s.Field     = document.getElementById(Na__Editor__FIELD_ID);
        s.Backdrop  = document.getElementById(Na__Editor__BACKDROP_ID);
        s.Container = document.getElementById(Na__Editor__CONTAINER_ID) || (s.Field && s.Field.parentNode);
        if (!s.Field || !s.Backdrop) throw new Error('The notepad page is missing its editor.');
        Na__Editor__Map();
        if (NS.Cards) {
            NS.Cards.init({
                field       : s.Field,
                backdrop    : s.Backdrop,
                container   : s.Container,
                map         : s.FoldMap,
                view        : Na__Editor__View,
                fullText    : Na__Editor__GetText,
                replaceFull : Na__Editor__ReplaceRange,
                replaceView : Na__Editor__ApplyViewEdit
            });
        }
        s.Field.setAttribute('spellcheck', 'false');                                 // <-- SPELL owns spelling: the browser's own checker is the one Adam rejected
        s.Field.addEventListener('beforeinput', Na__Editor__OnBeforeInput);
        s.Field.addEventListener('input', Na__Editor__OnInput);
        s.Field.addEventListener('paste', Na__Editor__OnPaste);                      // <-- Before IMAGES' own: Boot builds the editor before any system loads
        s.Field.addEventListener('copy', Na__Editor__OnCopy);
        s.Field.addEventListener('cut', Na__Editor__OnCopy);
        s.Field.addEventListener('dragstart', Na__Editor__OnDragStart);
        s.Field.addEventListener('compositionstart', function () { s.Composing = true; });
        s.Field.addEventListener('compositionend', function () {
            s.Composing = false;
            try { Na__Editor__TidyAfterTyping(); } catch (error) { console.error('[Na Notepad] Folding after typing failed:', error); }
            Na__Editor__AfterEdit();
        });
        s.Field.addEventListener('scroll', Na__Editor__SyncScroll);
        s.Field.addEventListener('keydown', Na__Editor__OnKeyDown);
        ['keyup', 'mouseup', 'select', 'focus'].forEach(function (name) { s.Field.addEventListener(name, Na__Editor__TrackCaret); });
        document.addEventListener('selectionchange', Na__Editor__TrackCaret);
        s.Field.addEventListener('blur', function () {
            s.LastCaret = { start : s.Field.selectionStart, end : s.Field.selectionEnd };   // <-- A textarea keeps its selection when it loses focus: the last one, whatever set it
            if (NS.Cards) NS.Cards.showSelection();
            if (s.Unsaved) Na__Editor__SaveNow();
        });
        window.addEventListener('beforeunload', function () { if (s.Unsaved) Na__Editor__SaveNow({ immediate : true }); });
        if (typeof window.ResizeObserver === 'function') new window.ResizeObserver(Na__Editor__RefreshDecorations).observe(s.Field);   // <-- A new width rewraps the lines: the cards move
        const button = document.getElementById('Na__Notepad__Button__SaveNotes');
        if (button) button.addEventListener('click', function () { Na__Editor__SaveNow(); });
        Na__Editor__Paint();
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    window.Na__Notepad.Editor = {
        get element() { return Na__Editor__State.Field; },                          // <-- For focus and listeners only: its value is the VIEW text
        init               : Na__Editor__Init,
        getText            : Na__Editor__GetText,
        setText            : Na__Editor__SetText,
        insertAtCaret      : Na__Editor__InsertAtCaret,
        replaceRange       : Na__Editor__ReplaceRange,
        getLastCaret       : Na__Editor__GetLastCaret,
        getSelection       : Na__Editor__GetLastCaret,                               // <-- Live while the note has focus, else where Adam last was
        setSelection       : Na__Editor__SetSelection,
        wordAt             : Na__Editor__WordAt,
        offsetFromPoint    : Na__Editor__OffsetFromPoint,
        pointFromOffset    : Na__Editor__PointFromOffset,
        registerDecorator  : Na__Editor__RegisterDecorator,
        refreshDecorations : Na__Editor__RefreshDecorations,
        onChange           : Na__Editor__OnChange,
        saveNow            : Na__Editor__SaveNow,
        getModelToken      : function () { return Na__Editor__State.ModelToken; },
        receiveNotes       : Na__Editor__ReceiveNotes,
        markSaved          : Na__Editor__MarkSaved,
        buildHtml          : Na__Editor__BuildHtml                                   // <-- For tests only
    };

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
