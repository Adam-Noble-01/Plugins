// =============================================================================
// NA SKETCHUP NOTEPAD - BLOCK VIEWER - MAIN
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__BlockViewer__Main__.js
// NAMESPACE  : window.Na__Notepad.BlockViewer
// MODULE     : BlockViewer
// AUTHOR     : Noble Architecture
// PURPOSE    : The panel a card in the Notes editor opens: view, edit and save
//              the block the card stands for (a camera or objects capture as
//              its full source, a picture with its caption), or remove it
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - Adam, 10-Dec-2026: "If the user clicks it it then opens up a codeblock
//   editor you can view / edit / save". Contract (EditorCards) 2.9, 2.10, 4.3.
// - A PANEL OVER THE NOTE AREA, inside #Na__Notepad__Panel__Notes, so the tab
//   bar stays visible and a tab switch keeps the panel and its edits as they
//   were. CORE owns the cards and the note: this file only hands back text
//   (onSave) or asks for the block to go (onRemove).
// - CAMERA AND OBJECTS: the block's FULL source exactly as stored (heading and
//   fence) in a monospace editor. A json fence gets a check line; it warns,
//   never blocks Save.
// - IMAGE: the picture, its number, id and size, and a caption. Save hands
//   back the token line rebuilt around the new caption. The caption is made
//   safe for the token rule every system shares (TextRules.IMAGE_TOKEN takes
//   no ] or newline inside the brackets): see Na__BlockViewer__SafeCaption.
// - NO CTRL+S ANYWHERE: inside SketchUp it saves Adam's model. Ctrl+Enter
//   saves the block; Ctrl+S is swallowed here with a hint.
// - COPY uses the right-click menu's own text route: the browser's copy of a
//   selection, else Ruby's Na__Notepad__Spell__ClipboardSetText. Tests stub it.
// - Pure helpers (the JSON check, the caption and token rules, the header
//   words) touch no DOM, so node tests load this file with a bare window.
//
// RUBY CALLBACKS : Na__Notepad__Spell__ClipboardSetText ({ text })  (fallback only, SPELL's)
// WINDOW GLOBALS : Na__Notepad.BlockViewer (contract 4.3)
//
// =============================================================================

(function () {
    'use strict';

    window.Na__Notepad = window.Na__Notepad || {};
    const NS = window.Na__Notepad;

// -----------------------------------------------------------------------------
// REGION | Constants and State
// -----------------------------------------------------------------------------

    const Na__BlockViewer__CONFIG = {
        PanelId        : 'Na__Notepad__Panel__Notes',
        RootId         : 'Na__Notepad__BlockViewer',
        PanelClass     : 'na-notepad__panel--has-viewer',
        CopyCallback   : 'Na__Notepad__Spell__ClipboardSetText',               // <-- SPELL's own fallback, the right-click menu's route
        TabText        : '    ',                                               // <-- Four spaces, as the note's own Tab
        CaptionMax     : 200,
        KindLabels     : { image : 'Image', camera : 'Camera', objects : 'Objects', asset : 'Asset' },
        IconFolder     : '01__AppAssets__SketchUpNotepad/',
        IconFiles      : {
            image   : 'Na__SketchUpNotepad__Icon__CardImage__.svg',
            camera  : 'Na__SketchUpNotepad__Icon__CardCamera__.svg',
            objects : 'Na__SketchUpNotepad__Icon__CardObjects__.svg',
            asset   : 'Na__SketchUpNotepad__Icon__CardAsset__.svg'                  // <-- 1.0.3, LIBRARY ASSET's cards
        },
        TokenRule      : /!\[([^\]\n]*)\]\(nbimg:(IMG_[0-9a-f]{8})\)/            // <-- Contract 1.0.1 section 2, the same as TextRules.IMAGE_TOKEN
    };

    const Na__BlockViewer__WORDS = {
        JsonOk         : 'JSON reads correctly',
        JsonError      : 'JSON error at line {line}',
        JsonUnclosed   : 'JSON error: the json fence on line {line} is never closed',
        Edited         : 'Edited',
        Save           : 'Save',
        Cancel         : 'Cancel',
        Copy           : 'Copy',
        CopyPicture    : 'Copy picture',
        ShowInImages   : 'Show in Images tab',
        ShowInLibrary  : 'Show in component library',
        Remove         : 'Remove from note',
        Caption        : 'Caption',
        CaptionHint    : 'A few words under the picture (optional)',
        Missing        : 'This picture is not in the store, so it cannot be shown.',
        AskDiscard     : 'Discard your changes to {title}?',
        Discard        : 'Discard',
        KeepEditing    : 'Keep editing',
        AskRemove      : 'Remove {title} from the note? Ctrl+Z in the note brings it back.',
        AskRemoveImage : 'Remove {title} from the note? The picture itself stays in the Images tab.',
        Keep           : 'Keep it',
        Copied         : '{title} copied.',
        CopyFailed     : 'Could not copy: the browser refused and SketchUp is not connected.',
        SaveFailed     : 'The note did not take the change, so nothing was saved.',
        RemoveFailed   : 'The block could not be removed from the note.',
        Dropped        : 'Your unsaved changes to {title} were dropped.',
        Busy           : 'Save or cancel the open block first.',
        NoCtrlS        : 'Ctrl+Enter saves the block. Ctrl+S is left alone, as it saves the SketchUp model.',
        Help           : 'Ctrl+Enter saves, Esc cancels'
    };

    const Na__BlockViewer__State = {
        Open       : false,
        Card       : null,
        Handlers   : null,
        Root       : null,
        Code       : null,                                                     // <-- The source editor (camera, objects)
        Caption    : null,                                                     // <-- The caption field (image)
        Check      : null,
        Dirty      : null,
        Confirm    : null,
        Original   : '',
        Title      : '',
        KeysWired  : false
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Pure Helpers (No DOM: Node Tests Load These)
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Fill {name} Slots in a Label
    // ------------------------------------------------------------
    function Na__BlockViewer__Words(key, slots) {
        return String(Na__BlockViewer__WORDS[key] || key).replace(/\{(\w+)\}/g, function (all, name) {
            return (slots && slots[name] !== undefined) ? String(slots[name]) : all;
        });
    }
    // ------------------------------------------------------------


    // FUNCTION | The Card's Words: "Camera 01" and "Camera 01 · ref · detail"
    // ------------------------------------------------------------
    // @param  {object} card  as Cards.list() gives it
    // @return {{title: string, line: string}}
    // ------------------------------------------------------------
    function Na__BlockViewer__CardWords(card) {
        const c      = card || {};
        const kind   = Na__BlockViewer__CONFIG.KindLabels[c.kind] || 'Block';
        const number = Number(c.number);
        const title  = (Number.isFinite(number) && number > 0) ? kind + ' ' + String(Math.floor(number)).padStart(2, '0') : kind;
        let ref      = c.ref;
        let detail   = c.detail;
        if (c.kind === 'image') {
            if (!ref)    ref    = c.imageId;
            if (!detail) detail = c.caption;
        }
        const parts = [title];
        [ref, detail].forEach(function (piece) {
            const text = String(piece == null ? '' : piece).trim();
            if (text) parts.push(text);
        });
        return { title : title, line : parts.join(' · ') };
    }
    // ------------------------------------------------------------


    // FUNCTION | Where the Card's Icon Lives (Cards.iconSrc First)
    // ------------------------------------------------------------
    function Na__BlockViewer__IconSrc(card) {
        const kind = card && card.kind;
        if (card && card.iconSrc) return String(card.iconSrc);
        if (NS.Cards && typeof NS.Cards.iconSrc === 'function') {
            try { const src = NS.Cards.iconSrc(kind); if (src) return String(src); }
            catch (error) { /* CORE's own fallback below */ }
        }
        const file = Na__BlockViewer__CONFIG.IconFiles[kind];
        return file ? Na__BlockViewer__CONFIG.IconFolder + file : '';
    }
    // ------------------------------------------------------------


    // FUNCTION | Check Every json Fence in a Block's Source
    // ------------------------------------------------------------
    // @param  {string} source  the block exactly as stored
    // @return {{kind: 'none'|'ok'|'error', line: number, message: string}}
    //         line counts from 1 in the source, as the editor shows it
    // Fences follow CommonMark: three or more backticks open, and the first
    // line of at least as many backticks closes. Only json fences are read.
    // ------------------------------------------------------------
    function Na__BlockViewer__CheckJson(source) {
        const lines  = String(source == null ? '' : source).split('\n');
        let found    = false;
        let index    = 0;
        while (index < lines.length) {
            const open = /^ {0,3}(`{3,})\s*([^`\s]*)[^`]*$/.exec(lines[index].replace(/\r$/, ''));
            if (!open) { index += 1; continue; }
            const fence  = open[1];
            const isJson = open[2].toLowerCase() === 'json';
            const start  = index;
            let close    = -1;
            for (let j = index + 1; j < lines.length; j += 1) {
                const shut = /^ {0,3}(`{3,})\s*$/.exec(lines[j].replace(/\r$/, ''));
                if (shut && shut[1].length >= fence.length) { close = j; break; }
            }
            if (isJson) {
                found = true;
                if (close < 0) return { kind : 'error', line : start + 1, message : Na__BlockViewer__Words('JsonUnclosed', { line : start + 1 }) };
                const body  = lines.slice(start + 1, close).join('\n');
                const fault = Na__BlockViewer__JsonFault(body);
                if (fault) {
                    const line = start + 1 + fault;
                    return { kind : 'error', line : line, message : Na__BlockViewer__Words('JsonError', { line : line }) };
                }
            }
            index = close < 0 ? lines.length : close + 1;
        }
        return found ? { kind : 'ok', line : 0, message : Na__BlockViewer__Words('JsonOk') } : { kind : 'none', line : 0, message : '' };
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Line (From 1, Inside the Body) Where JSON Breaks
    // ------------------------------------------------------------
    // @return {number} 0 when the body parses
    // V8 names a position ("at position 123") or a line ("line 4 column 2");
    // anything else points at the last line, where a missing brace is found.
    // ------------------------------------------------------------
    function Na__BlockViewer__JsonFault(body) {
        try { JSON.parse(body); return 0; }
        catch (error) {
            const message = String(error && error.message || '');
            const byLine  = /line (\d+) column \d+/i.exec(message);
            if (byLine) return Math.max(1, Number(byLine[1]));
            const byPos   = /position (\d+)/i.exec(message);
            if (byPos) return body.slice(0, Number(byPos[1])).split('\n').length;
            return Math.max(1, body.replace(/\s+$/, '').split('\n').length);
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Make a Caption Safe for the Shared Token Rule
    // ------------------------------------------------------------
    // The token rule ![caption](nbimg:IMG_xxxxxxxx) takes no ] and no newline
    // in the caption, and a trailing backslash would escape the closing
    // bracket for Markdown. So: newlines and tabs become one space, square
    // brackets become round ones, a backslash becomes a slash, runs of spaces
    // close up, and the caption stops at CaptionMax characters.
    // ------------------------------------------------------------
    function Na__BlockViewer__SafeCaption(caption) {
        return String(caption == null ? '' : caption)
            .replace(/[\r\n\t]+/g, ' ')
            .replace(/\[/g, '(')
            .replace(/\]/g, ')')
            .replace(/\\/g, '/')
            .replace(/ {2,}/g, ' ')
            .trim()
            .slice(0, Na__BlockViewer__CONFIG.CaptionMax)
            .trim();
    }
    // ------------------------------------------------------------


    // FUNCTION | The Token Line for a Picture and Caption
    // ------------------------------------------------------------
    function Na__BlockViewer__BuildToken(caption, imageId) {
        return '![' + Na__BlockViewer__SafeCaption(caption) + '](nbimg:' + String(imageId || '') + ')';
    }
    // ------------------------------------------------------------


    // FUNCTION | Read a Token Line: { caption, imageId } or null
    // ------------------------------------------------------------
    function Na__BlockViewer__ParseToken(source) {
        const match = Na__BlockViewer__CONFIG.TokenRule.exec(String(source == null ? '' : source));
        return match ? { caption : match[1], imageId : match[2] } : null;
    }
    // ------------------------------------------------------------


    // FUNCTION | A Picture Card's Source With a New Caption
    // ------------------------------------------------------------
    // Keeps any spaces CORE's fold took in around the token; only the token
    // itself is rebuilt. With no token in the source, the new token alone.
    // ------------------------------------------------------------
    function Na__BlockViewer__ImageSource(source, caption, imageId) {
        const text  = String(source == null ? '' : source);
        const found = Na__BlockViewer__ParseToken(text);
        const id    = (found && found.imageId) || imageId;
        const token = Na__BlockViewer__BuildToken(caption, id);
        return found ? text.replace(Na__BlockViewer__CONFIG.TokenRule, function () { return token; }) : token;
    }
    // ------------------------------------------------------------


    // FUNCTION | Indent or Outdent the Lines a Selection Touches
    // ------------------------------------------------------------
    // @return {{text, start, end}} the new text and selection
    // A collapsed caret with Tab simply takes four spaces.
    // ------------------------------------------------------------
    function Na__BlockViewer__Indent(text, start, end, outdent) {
        const tab = Na__BlockViewer__CONFIG.TabText;
        if (!outdent && start === end) {
            return { text : text.slice(0, start) + tab + text.slice(end), start : start + tab.length, end : start + tab.length };
        }
        const from  = text.lastIndexOf('\n', start - 1) + 1;
        let to      = end;
        if (end > start && text[end - 1] === '\n') to = end - 1;                 // <-- A selection ending at a line's start leaves that line alone
        const close = text.indexOf('\n', to);
        const stop  = close < 0 ? text.length : close;
        const lines = text.slice(from, stop).split('\n');
        let first   = 0;
        let total   = 0;
        const done  = lines.map(function (line, i) {
            if (!outdent) { if (i === 0) first = tab.length; total += tab.length; return tab + line; }
            const cut = /^ {1,4}|^\t/.exec(line);
            const n   = cut ? cut[0].length : 0;
            if (i === 0) first = -n;
            total -= n;
            return line.slice(n);
        }).join('\n');
        const next = text.slice(0, from) + done + text.slice(stop);
        return { text : next, start : Math.max(from, start + first), end : Math.max(from, end + total) };
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Building the Panel
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | One Element With a Class and Optional Text
    // ------------------------------------------------------------
    function Na__BlockViewer__El(tag, className, text) {
        const el = document.createElement(tag);
        if (className) el.className = className;
        if (text !== undefined) el.textContent = text;
        return el;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Panel Button
    // ------------------------------------------------------------
    function Na__BlockViewer__Button(label, look, action, name) {
        const button = Na__BlockViewer__El('button', 'na-notepad__button na-notepad__viewer-button' + (look ? ' na-notepad__viewer-button--' + look : ''), label);
        button.type = 'button';
        if (name) button.setAttribute('data-na-action', name);
        button.addEventListener('click', function (event) { event.preventDefault(); action(); });
        return button;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Header: Icon, Words and the Edited Mark
    // ------------------------------------------------------------
    function Na__BlockViewer__Header(card, words) {
        const header = Na__BlockViewer__El('div', 'na-notepad__viewer-header');
        const src    = Na__BlockViewer__IconSrc(card);
        if (src) {
            const icon = Na__BlockViewer__El('img', 'na-notepad__viewer-icon');
            icon.src = src;
            icon.alt = '';
            icon.addEventListener('error', function () { icon.style.visibility = 'hidden'; });   // <-- Before the icons land, a blank square, never a broken picture
            header.appendChild(icon);
        }
        header.appendChild(Na__BlockViewer__El('span', 'na-notepad__viewer-title', words.line));
        const dirty = Na__BlockViewer__El('span', 'na-notepad__viewer-dirty', Na__BlockViewer__Words('Edited'));
        dirty.hidden = true;
        header.appendChild(dirty);
        header.appendChild(Na__BlockViewer__El('span', 'na-notepad__viewer-help', Na__BlockViewer__Words('Help')));
        Na__BlockViewer__State.Dirty = dirty;
        return header;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Body for Camera and Objects: the Source Editor
    // ------------------------------------------------------------
    function Na__BlockViewer__CodeBody(card) {
        const body  = Na__BlockViewer__El('div', 'na-notepad__viewer-body na-notepad__viewer-body--code');
        const code  = Na__BlockViewer__El('textarea', 'na-notepad__viewer-code');
        code.value = String(card.source == null ? '' : card.source);
        code.setAttribute('spellcheck', 'false');
        code.setAttribute('autocomplete', 'off');
        code.setAttribute('wrap', 'off');
        code.setAttribute('aria-label', 'Block source');
        code.addEventListener('input', Na__BlockViewer__OnEdit);
        code.addEventListener('keydown', Na__BlockViewer__OnCodeKey);
        const check = Na__BlockViewer__El('div', 'na-notepad__viewer-check');
        check.setAttribute('aria-live', 'polite');
        body.appendChild(code);
        body.appendChild(check);
        Na__BlockViewer__State.Code  = code;
        Na__BlockViewer__State.Check = check;
        return body;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Body for a Picture: Picture, Facts and Caption
    // ------------------------------------------------------------
    function Na__BlockViewer__ImageBody(card, words) {
        const body    = Na__BlockViewer__El('div', 'na-notepad__viewer-body na-notepad__viewer-body--image');
        const frame   = Na__BlockViewer__El('div', 'na-notepad__viewer-picture');
        const id      = card.imageId || (Na__BlockViewer__ParseToken(card.source) || {}).imageId || '';
        let url       = null;
        try { url = (NS.Images && typeof NS.Images.resolveUrl === 'function') ? NS.Images.resolveUrl(id) : null; }
        catch (error) { url = null; }
        if (url) {
            const img = Na__BlockViewer__El('img', 'na-notepad__viewer-image');
            img.src = url;
            img.alt = words.title;
            frame.appendChild(img);
        } else {
            frame.appendChild(Na__BlockViewer__El('div', 'na-notepad__viewer-missing', Na__BlockViewer__Words('Missing')));
        }
        body.appendChild(frame);

        const facts = [words.title, id];
        let entry   = null;
        try { entry = (NS.Images && typeof NS.Images.get === 'function') ? NS.Images.get(id) : null; }
        catch (error) { entry = null; }
        if (entry && entry.width && entry.height) facts.push(entry.width + ' × ' + entry.height + ' px');
        if (entry && entry.bytes) facts.push((NS.Images && typeof NS.Images.formatSize === 'function') ? NS.Images.formatSize(entry.bytes) : Math.max(1, Math.round(entry.bytes / 1000)) + ' KB');
        body.appendChild(Na__BlockViewer__El('div', 'na-notepad__viewer-facts', facts.filter(Boolean).join(' · ')));

        const row   = Na__BlockViewer__El('label', 'na-notepad__viewer-caption-row');
        row.appendChild(Na__BlockViewer__El('span', 'na-notepad__viewer-caption-label', Na__BlockViewer__Words('Caption')));
        const input = Na__BlockViewer__El('input', 'na-notepad__viewer-caption');
        input.type        = 'text';
        input.value       = Na__BlockViewer__State.Original;
        input.placeholder = Na__BlockViewer__Words('CaptionHint');
        input.maxLength   = Na__BlockViewer__CONFIG.CaptionMax;
        input.setAttribute('spellcheck', 'false');
        input.addEventListener('input', Na__BlockViewer__OnEdit);
        row.appendChild(input);
        body.appendChild(row);
        Na__BlockViewer__State.Caption = input;
        return body;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Confirm Strip (Hidden Until a Question Is Asked)
    // ------------------------------------------------------------
    function Na__BlockViewer__ConfirmStrip() {
        const strip = Na__BlockViewer__El('div', 'na-notepad__viewer-confirm');
        strip.setAttribute('role', 'alertdialog');
        strip.hidden = true;
        Na__BlockViewer__State.Confirm = strip;
        return strip;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Button Row
    // ------------------------------------------------------------
    function Na__BlockViewer__Toolbar(card) {
        const bar = Na__BlockViewer__El('div', 'na-notepad__viewer-toolbar');
        bar.appendChild(Na__BlockViewer__Button(Na__BlockViewer__Words('Remove'), 'danger', Na__BlockViewer__AskRemove, 'remove'));
        const gap = Na__BlockViewer__El('span', 'na-notepad__viewer-spacer');
        bar.appendChild(gap);
        if (card.kind === 'image') {
            bar.appendChild(Na__BlockViewer__Button(Na__BlockViewer__Words('ShowInImages'), 'quiet', Na__BlockViewer__ShowInImages, 'show-images'));
            bar.appendChild(Na__BlockViewer__Button(Na__BlockViewer__Words('CopyPicture'), 'quiet', Na__BlockViewer__CopyPicture, 'copy'));
        } else {
            if (card.kind === 'asset' && NS.LibraryAsset && typeof NS.LibraryAsset.reveal === 'function') {   // <-- 1.0.3: the same as a click on the card
                bar.appendChild(Na__BlockViewer__Button(Na__BlockViewer__Words('ShowInLibrary'), 'quiet', function () {
                    NS.LibraryAsset.reveal(Na__BlockViewer__State.Card);
                }, 'show-library'));
            }
            bar.appendChild(Na__BlockViewer__Button(Na__BlockViewer__Words('Copy'), 'quiet', Na__BlockViewer__CopySource, 'copy'));
        }
        bar.appendChild(Na__BlockViewer__Button(Na__BlockViewer__Words('Cancel'), 'quiet', Na__BlockViewer__Cancel, 'cancel'));
        bar.appendChild(Na__BlockViewer__Button(Na__BlockViewer__Words('Save'), '', Na__BlockViewer__Save, 'save'));
        return bar;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Opening and Closing
// -----------------------------------------------------------------------------

    // FUNCTION | Open the Viewer on a Card
    // ------------------------------------------------------------
    // @param {object} card      as Cards.list() gives it
    // @param {{onSave: function(string): boolean, onRemove: function(): boolean}} handlers
    // @return {boolean} false when it could not open (no panel, or an edited
    //         block is already open: never dropped silently)
    // ------------------------------------------------------------
    function Na__BlockViewer__Open(card, handlers) {
        const s = Na__BlockViewer__State;
        if (!card || typeof card !== 'object') return false;
        if (s.Open) {
            if (Na__BlockViewer__IsDirty()) { Na__BlockViewer__Say(Na__BlockViewer__Words('Busy'), 'error'); Na__BlockViewer__Focus(); return false; }
            Na__BlockViewer__Teardown();
        }
        const panel = document.getElementById(Na__BlockViewer__CONFIG.PanelId);
        if (!panel) return false;
        Na__BlockViewer__WireKeys();

        const words  = Na__BlockViewer__CardWords(card);
        s.Card       = card;
        s.Handlers   = handlers || {};
        s.Title      = words.title;
        s.Code       = null;
        s.Caption    = null;
        if (card.kind === 'image') {
            const parsed = Na__BlockViewer__ParseToken(card.source);
            s.Original = String(card.caption != null ? card.caption : (parsed ? parsed.caption : ''));
        } else {
            s.Original = String(card.source == null ? '' : card.source);
        }

        const root = Na__BlockViewer__El('div', 'na-notepad__viewer');
        root.id = Na__BlockViewer__CONFIG.RootId;
        root.setAttribute('role', 'dialog');
        root.setAttribute('aria-label', words.line);
        root.setAttribute('data-na-kind', String(card.kind || ''));
        root.appendChild(Na__BlockViewer__Header(card, words));
        root.appendChild(card.kind === 'image' ? Na__BlockViewer__ImageBody(card, words) : Na__BlockViewer__CodeBody(card));
        root.appendChild(Na__BlockViewer__ConfirmStrip());
        root.appendChild(Na__BlockViewer__Toolbar(card));
        root.addEventListener('keydown', Na__BlockViewer__OnKey);

        panel.classList.add(Na__BlockViewer__CONFIG.PanelClass);
        panel.appendChild(root);
        s.Root = root;
        s.Open = true;
        Na__BlockViewer__Refresh();
        Na__BlockViewer__Focus();
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Close the Viewer
    // ------------------------------------------------------------
    // @param {{discard: boolean}} options  CORE passes discard on a model
    //        switch. Unsaved edits are dropped either way, and said so.
    // @return {boolean} true when it was open
    // ------------------------------------------------------------
    function Na__BlockViewer__Close(options) {
        const s = Na__BlockViewer__State;
        if (!s.Open) return false;
        if (Na__BlockViewer__IsDirty()) Na__BlockViewer__Say(Na__BlockViewer__Words('Dropped', { title : s.Title }), 'info');
        Na__BlockViewer__Teardown();
        if (!(options && options.discard)) Na__BlockViewer__ReturnFocus();
        return true;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Take the Panel Down and Forget the Card
    // ------------------------------------------------------------
    function Na__BlockViewer__Teardown() {
        const s     = Na__BlockViewer__State;
        const panel = document.getElementById(Na__BlockViewer__CONFIG.PanelId);
        if (s.Root && s.Root.parentNode) s.Root.parentNode.removeChild(s.Root);
        if (panel) panel.classList.remove(Na__BlockViewer__CONFIG.PanelClass);
        s.Open = false; s.Card = null; s.Handlers = null; s.Root = null;
        s.Code = null; s.Caption = null; s.Check = null; s.Dirty = null; s.Confirm = null;
        s.Original = ''; s.Title = '';
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Focus the Field Being Edited
    // ------------------------------------------------------------
    function Na__BlockViewer__Focus() {
        const s     = Na__BlockViewer__State;
        const field = s.Code || s.Caption;
        if (!field) return;
        try { field.focus({ preventScroll : true }); } catch (error) { /* hidden tab */ }
        if (s.Code && s.Code.selectionStart === s.Code.value.length && !s.Code.dataset.naPlaced) {
            s.Code.setSelectionRange(0, 0);                                      // <-- Open at the top of the block, where its heading is
            s.Code.scrollTop = 0;
            s.Code.dataset.naPlaced = '1';
        }
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Give the Note Its Focus Back
    // ------------------------------------------------------------
    function Na__BlockViewer__ReturnFocus() {
        const field = NS.Editor && NS.Editor.element;
        if (field && typeof field.focus === 'function') {
            try { field.focus({ preventScroll : true }); } catch (error) { /* hidden tab */ }
        }
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Editing, Saving, Removing
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | What the Fields Hold Now
    // ------------------------------------------------------------
    function Na__BlockViewer__Current() {
        const s = Na__BlockViewer__State;
        if (s.Code) return s.Code.value;
        if (s.Caption) return s.Caption.value;
        return s.Original;
    }
    // ------------------------------------------------------------


    // FUNCTION | Has Anything Changed Since Opening?
    // ------------------------------------------------------------
    function Na__BlockViewer__IsDirty() {
        const s = Na__BlockViewer__State;
        if (!s.Open) return false;
        if (s.Caption) return Na__BlockViewer__SafeCaption(s.Caption.value) !== Na__BlockViewer__SafeCaption(s.Original);
        return Na__BlockViewer__Current() !== s.Original;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | After Each Keystroke: the Edited Mark and the Check
    // ------------------------------------------------------------
    function Na__BlockViewer__OnEdit() {
        Na__BlockViewer__Refresh();
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Repaint the Edited Mark and the JSON Check
    // ------------------------------------------------------------
    function Na__BlockViewer__Refresh() {
        const s = Na__BlockViewer__State;
        if (!s.Open) return;
        if (s.Dirty) s.Dirty.hidden = !Na__BlockViewer__IsDirty();
        if (s.Check && s.Code) {
            const result = Na__BlockViewer__CheckJson(s.Code.value);
            s.Check.textContent = result.message;
            s.Check.setAttribute('data-na-kind', result.kind);
            s.Check.hidden = result.kind === 'none';
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Save: Hand the New Text to CORE, Then Close
    // ------------------------------------------------------------
    // Nothing changed: closes with no edit, so the note gains no empty undo step.
    // ------------------------------------------------------------
    function Na__BlockViewer__Save() {
        const s = Na__BlockViewer__State;
        if (!s.Open) return false;
        if (!Na__BlockViewer__IsDirty()) { Na__BlockViewer__Close(); return true; }
        const text = s.Caption ? Na__BlockViewer__ImageSource(s.Card.source, s.Caption.value, s.Card.imageId) : s.Code.value;
        let saved  = false;
        try { saved = (s.Handlers && typeof s.Handlers.onSave === 'function') ? s.Handlers.onSave(text) !== false : false; }
        catch (error) { console.error('[Na Notepad] Block Viewer save failed:', error); saved = false; }
        if (!saved) { Na__BlockViewer__Say(Na__BlockViewer__Words('SaveFailed'), 'error'); return false; }
        s.Original = s.Caption ? Na__BlockViewer__SafeCaption(s.Caption.value) : text;      // <-- So the close below drops nothing
        if (s.Caption) s.Caption.value = s.Original;
        Na__BlockViewer__Close();
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Cancel: Close, Asking First When Something Changed
    // ------------------------------------------------------------
    function Na__BlockViewer__Cancel() {
        const s = Na__BlockViewer__State;
        if (!s.Open) return false;
        if (!Na__BlockViewer__IsDirty()) { Na__BlockViewer__Close(); return true; }
        Na__BlockViewer__Ask(Na__BlockViewer__Words('AskDiscard', { title : s.Title }), Na__BlockViewer__Words('Discard'), Na__BlockViewer__Words('KeepEditing'), function () {
            s.Original = Na__BlockViewer__Current();                             // <-- Discarding was chosen: no "dropped" line after it
            if (s.Caption) s.Original = s.Caption.value;
            Na__BlockViewer__Close();
        });
        return false;
    }
    // ------------------------------------------------------------


    // FUNCTION | Remove From Note: Ask, Then Let CORE Take the Block Out
    // ------------------------------------------------------------
    function Na__BlockViewer__AskRemove() {
        const s   = Na__BlockViewer__State;
        if (!s.Open) return false;
        const key = (s.Card && s.Card.kind === 'image') ? 'AskRemoveImage' : 'AskRemove';
        Na__BlockViewer__Ask(Na__BlockViewer__Words(key, { title : s.Title }), Na__BlockViewer__Words('Remove'), Na__BlockViewer__Words('Keep'), function () {
            let removed = false;
            try { removed = (s.Handlers && typeof s.Handlers.onRemove === 'function') ? s.Handlers.onRemove() !== false : false; }
            catch (error) { console.error('[Na Notepad] Block Viewer remove failed:', error); removed = false; }
            if (!removed) { Na__BlockViewer__Say(Na__BlockViewer__Words('RemoveFailed'), 'error'); return; }
            s.Original = Na__BlockViewer__Current();
            if (s.Caption) s.Original = s.Caption.value;
            Na__BlockViewer__Close();
        });
        return true;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Ask a Question in the Panel's Strip
    // ------------------------------------------------------------
    function Na__BlockViewer__Ask(question, yesLabel, noLabel, onYes) {
        const strip = Na__BlockViewer__State.Confirm;
        if (!strip) return;
        strip.textContent = '';
        strip.appendChild(Na__BlockViewer__El('span', 'na-notepad__viewer-confirm-text', question));
        const no  = Na__BlockViewer__Button(noLabel,  'quiet', Na__BlockViewer__CloseAsk, 'confirm-no');
        const yes = Na__BlockViewer__Button(yesLabel, 'danger', function () { Na__BlockViewer__CloseAsk(); onYes(); }, 'confirm-yes');
        strip.appendChild(no);
        strip.appendChild(yes);
        strip.hidden = false;
        try { no.focus({ preventScroll : true }); } catch (error) { /* hidden tab */ }   // <-- The safe answer has the focus, so Enter keeps the work
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Put the Question Away
    // ------------------------------------------------------------
    function Na__BlockViewer__CloseAsk() {
        const strip = Na__BlockViewer__State.Confirm;
        if (!strip || strip.hidden) return false;
        strip.hidden = true;
        strip.textContent = '';
        Na__BlockViewer__Focus();
        return true;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Copy and the Images Tab
// -----------------------------------------------------------------------------

    // FUNCTION | Copy the Source Shown (the Right-Click Menu's Route)
    // ------------------------------------------------------------
    function Na__BlockViewer__CopySource() {
        const s    = Na__BlockViewer__State;
        const code = s.Code;
        if (!code || !code.value) return false;
        if (NS.ContextMenu && typeof NS.ContextMenu.copyText === 'function') {      // <-- If SPELL ever exports its route, use it as is
            const done = NS.ContextMenu.copyText(code, code.value) !== false;
            if (done) Na__BlockViewer__Say(Na__BlockViewer__Words('Copied', { title : s.Title }), 'info');
            return done;
        }
        const keep = { start : code.selectionStart, end : code.selectionEnd, top : code.scrollTop };
        let copied = false;
        try {
            code.focus({ preventScroll : true });
            code.setSelectionRange(0, code.value.length);
            copied = document.execCommand('copy');
        } catch (error) {
            copied = false;
        } finally {
            code.setSelectionRange(keep.start, keep.end);
            code.scrollTop = keep.top;
        }
        if (!copied && NS.Bridge && typeof NS.Bridge.has === 'function' && NS.Bridge.has(Na__BlockViewer__CONFIG.CopyCallback)) {
            NS.Bridge.call(Na__BlockViewer__CONFIG.CopyCallback, { text : code.value });
            copied = true;
        }
        Na__BlockViewer__Say(copied ? Na__BlockViewer__Words('Copied', { title : s.Title }) : Na__BlockViewer__Words('CopyFailed'), copied ? 'info' : 'error');
        return copied;
    }
    // ------------------------------------------------------------


    // FUNCTION | Copy the Picture (IMAGES' Own Clipboard Route)
    // ------------------------------------------------------------
    function Na__BlockViewer__CopyPicture() {
        const s  = Na__BlockViewer__State;
        const id = s.Card && (s.Card.imageId || (Na__BlockViewer__ParseToken(s.Card.source) || {}).imageId);
        if (!id || !NS.Images || typeof NS.Images.copy !== 'function') return false;
        const title = s.Title;
        Promise.resolve(NS.Images.copy([id])).then(function (answer) {
            const result = answer || {};
            Na__BlockViewer__Say(result.ok ? (result.message || Na__BlockViewer__Words('Copied', { title : title })) : (result.message || Na__BlockViewer__Words('CopyFailed')), result.ok ? 'info' : 'error');
        }).catch(function (error) {
            Na__BlockViewer__Say(String(error && error.message || Na__BlockViewer__Words('CopyFailed')), 'error');
        });
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Show the Picture in the Images Tab (the Panel Stays Open)
    // ------------------------------------------------------------
    function Na__BlockViewer__ShowInImages() {
        const s  = Na__BlockViewer__State;
        const id = s.Card && (s.Card.imageId || (Na__BlockViewer__ParseToken(s.Card.source) || {}).imageId);
        if (NS.ImagesTab && typeof NS.ImagesTab.select === 'function' && id) NS.ImagesTab.select([id]);
        if (NS.Tabs && typeof NS.Tabs.show === 'function') NS.Tabs.show('images');
        return true;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Line in the Footer Status
    // ------------------------------------------------------------
    function Na__BlockViewer__Say(message, kind) {
        if (NS.Status && typeof NS.Status.show === 'function') NS.Status.show(message, { kind : kind || 'info' });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Keys
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Keys Anywhere in the Panel
    // ------------------------------------------------------------
    function Na__BlockViewer__OnKey(event) {
        if (!Na__BlockViewer__State.Open) return;
        const ctrl = event.ctrlKey || event.metaKey;
        if (ctrl && (event.key === 's' || event.key === 'S')) {                  // <-- Never SketchUp's save; never ours either
            event.preventDefault();
            event.stopPropagation();
            Na__BlockViewer__Say(Na__BlockViewer__Words('NoCtrlS'), 'info');
            return;
        }
        if (ctrl && event.key === 'Enter') {
            event.preventDefault();
            event.stopPropagation();
            if (!Na__BlockViewer__CloseAsk()) Na__BlockViewer__Save();
            return;
        }
        if (event.key === 'Escape') {
            event.preventDefault();
            event.stopPropagation();
            if (!Na__BlockViewer__CloseAsk()) Na__BlockViewer__Cancel();         // <-- A first Esc answers an open question with No
        }
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Tab and Shift+Tab in the Source Editor
    // ------------------------------------------------------------
    function Na__BlockViewer__OnCodeKey(event) {
        if (event.key !== 'Tab' || event.ctrlKey || event.altKey || event.metaKey) return;
        event.preventDefault();
        const code   = event.currentTarget;
        const result = Na__BlockViewer__Indent(code.value, code.selectionStart, code.selectionEnd, event.shiftKey);
        if (result.text === code.value) return;
        const from   = Math.min(code.selectionStart, code.value.lastIndexOf('\n', code.selectionStart - 1) + 1);
        let a = 0;                                                               // <-- Replace only the changed stretch, so Ctrl+Z in the field undoes it
        while (a < from && code.value[a] === result.text[a]) a += 1;
        let b = 0;
        while (b < code.value.length - a && b < result.text.length - a && code.value[code.value.length - 1 - b] === result.text[result.text.length - 1 - b]) b += 1;
        let done = false;
        try {
            code.setSelectionRange(a, code.value.length - b);
            done = document.execCommand('insertText', false, result.text.slice(a, result.text.length - b));
        } catch (error) { done = false; }
        if (!done || code.value !== result.text) code.value = result.text;
        code.setSelectionRange(result.start, result.end);
        Na__BlockViewer__Refresh();
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Esc When the Focus Has Left the Panel (a Click Outside)
    // ------------------------------------------------------------
    function Na__BlockViewer__WireKeys() {
        if (Na__BlockViewer__State.KeysWired) return;
        Na__BlockViewer__State.KeysWired = true;
        document.addEventListener('keydown', function (event) {
            const s = Na__BlockViewer__State;
            if (!s.Open || !s.Root || s.Root.contains(event.target)) return;   // <-- Inside the panel its own listener answers
            const notes = document.getElementById(Na__BlockViewer__CONFIG.PanelId);
            if (!notes || notes.hidden) return;                                  // <-- Another tab is in front: its keys are its own
            if (event.target === document.body || event.target === document.documentElement || !event.target) Na__BlockViewer__OnKey(event);
        });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    NS.BlockViewer = {
        open        : Na__BlockViewer__Open,
        close       : Na__BlockViewer__Close,
        isOpen      : function () { return Na__BlockViewer__State.Open; },
        isDirty     : Na__BlockViewer__IsDirty,
        card        : function () { return Na__BlockViewer__State.Card; },
        checkJson   : Na__BlockViewer__CheckJson,
        safeCaption : Na__BlockViewer__SafeCaption,
        buildToken  : Na__BlockViewer__BuildToken,
        parseToken  : Na__BlockViewer__ParseToken,
        imageSource : Na__BlockViewer__ImageSource,
        cardWords   : Na__BlockViewer__CardWords,
        _test       : {                                                          // <-- For the dev tests only
            indent  : Na__BlockViewer__Indent,
            iconSrc : Na__BlockViewer__IconSrc,
            save    : Na__BlockViewer__Save,
            cancel  : Na__BlockViewer__Cancel,
            remove  : Na__BlockViewer__AskRemove,
            words   : Na__BlockViewer__WORDS
        }
    };

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
