// =============================================================================
// NA SKETCHUP NOTEPAD - IMAGE STORE - THE IMAGES TAB
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__ImageStore__ImagesTab__.js
// NAMESPACE  : window.Na__Notepad.ImagesTab
// MODULE     : ImagesTab
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : Show every picture of the model, let Adam pick one, a set or
//              all, and copy the pictures themselves to the clipboard
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - Adam, 10-Dec-2026: "add a images tab shows all media and allows for
//   selecting indivual, sets of images, or select all and when copy is
//   pressed the actual images are copied to the clipboard, IF in cache use
//   those as its quick, IF NOT in cache, recostruct from data to jpg / png
//   and attach to clipboard."
// - Fills CORE's empty #Na__Notepad__Panel__Images: a bar (Select All, Copy,
//   Insert in Note, Remove Unused) and a grid of cards. Each card: the
//   picture, its Image-NN number as the shared view numbers it, its id, size
//   and format, and whether the note still uses it.
// - ORDER: pictures the note uses, in the note's order; then the ones it no
//   longer uses, oldest first; then any the note names that this model does
//   not hold (shown, never copyable).
// - SELECTING: click picks one; Ctrl+click adds or drops one; Shift+click
//   picks the run from the last click; Ctrl+A picks all, Esc none, Ctrl+C
//   copies; a double-click copies that picture on its own.
// - COPY: Ruby copies from the cache, rebuilding any missing file from the
//   model first. One picture goes on the clipboard as the picture. Several
//   go in turn, so Win+V lists each, and the clipboard ends on all of them
//   as files.
// - REMOVE UNUSED (provisional, behind a confirm in the tab): takes the
//   pictures the note no longer names out of the model in one step; SketchUp's
//   Edit > Undo brings them back.
// - RIGHT-CLICK (SPELL's menu, section "Images", order 40, only in this tab):
//   Copy, Insert in Note, Select All, Remove Unused. A right-click on a card
//   that is not selected selects it alone first, as Explorer does; on a
//   missing card it clears the selection, so Copy is greyed with the reason.
//
// WINDOW GLOBALS : Na__Notepad.ImagesTab.render(), .selected(), .select(ids),
//                  .menuItems(ctx)
//
// =============================================================================

(function () {
    'use strict';

    const Na__NS = window.Na__Notepad = window.Na__Notepad || {};

// -----------------------------------------------------------------------------
// REGION | Constants and State
// -----------------------------------------------------------------------------

    const Na__ImagesTab__PANEL_ID        = 'Na__Notepad__Panel__Images';
    const Na__ImagesTab__ICON_FOLDER     = '01__AppAssets__SketchUpNotepad/';      // <-- The bar's tile icons (1.0.8), from the page
    const Na__ImagesTab__RENDER_DELAY_MS = 300;
    const Na__ImagesTab__MENU_SECTION    = 'Images';
    const Na__ImagesTab__MENU_ORDER      = 40;                                 // <-- SPELL's order: Spelling 10, Edit 20, CAPTURE 30, IMAGES 40
    const Na__ImagesTab__HISTORY_LIMIT   = 25;                                 // <-- Windows clipboard history keeps 25 items (SHARE measured, 10-Dec-2026)

    const Na__ImagesTab__State = {
        Built      : false,
        Cards      : [],                                                       // <-- In display order: { id, entry, used, number, missing }
        Selected   : new Set(),
        Anchor     : null,
        Busy       : false,
        Confirming : false,
        Timer      : null,
        Els        : {}
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Building the Panel
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | One Bar Tile: Picture, Word, Count (1.0.8)
    // ------------------------------------------------------------
    function Na__ImagesTab__Tile(action, icon, label, tip) {
        return '<button type="button" class="na-notepad__button na-notepad__button--tile Na__Notepad__Images__Button" data-na-images-action="' + action + '"' +
                   ' title="' + tip + '" aria-label="' + label + '">' +
                   '<img class="na-notepad__button-icon" src="' + Na__ImagesTab__ICON_FOLDER + 'Na__SketchUpNotepad__Icon__' + icon + '__.svg" alt="">' +
                   '<span class="na-notepad__button-label">' + label + '</span>' +
                   '<span class="na-notepad__button-count" hidden></span>' +
               '</button>';
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Tile's Word, Count and Full Name
    // ------------------------------------------------------------
    function Na__ImagesTab__SetTile(button, label, count, name) {
        button.querySelector('.na-notepad__button-label').textContent = label;
        const badge = button.querySelector('.na-notepad__button-count');
        badge.textContent = count ? String(count) : '';
        badge.hidden      = !count;
        button.setAttribute('aria-label', name || label);                          // <-- The screen reader's full name, with the number
    }
    // ------------------------------------------------------------


    // FUNCTION | Build the Grid, Confirm Strip and Bar Once
    // ------------------------------------------------------------
    // 1.0.8: the bar is a strip of tiles at the foot of the tab, as on the Notepad
    // and View & Share tabs (Adam, 11-Dec-2026); the confirm strip sits just over it.
    function Na__ImagesTab__Build() {
        const panel = document.getElementById(Na__ImagesTab__PANEL_ID);
        if (!panel) return false;
        panel.classList.add('Na__Notepad__Images__Panel');
        panel.innerHTML =
            '<div class="Na__Notepad__Images__Grid" tabindex="0" role="listbox" aria-multiselectable="true" aria-label="Pictures in this model"></div>' +
            '<div class="Na__Notepad__Images__Empty" hidden>' +
                'No pictures in this model yet. Paste a screenshot into the note (Ctrl+V), or drop picture files on it.' +
            '</div>' +
            '<div class="Na__Notepad__Images__Foot">' +
                '<div class="Na__Notepad__Images__Confirm" hidden>' +
                    '<span class="Na__Notepad__Images__ConfirmText"></span>' +
                    '<button type="button" class="na-notepad__button Na__Notepad__Images__Button Na__Notepad__Images__Button--danger" data-na-images-action="remove-yes">Remove</button>' +
                    '<button type="button" class="na-notepad__button Na__Notepad__Images__Button" data-na-images-action="remove-no">Cancel</button>' +
                '</div>' +
                '<div class="Na__Notepad__Images__Bar na-notepad__toolbar">' +
                    Na__ImagesTab__Tile('select-all', 'ButtonSelectAll', 'Select All', 'Select every picture (Ctrl+A)') +
                    Na__ImagesTab__Tile('copy', 'ButtonCopy', 'Copy', 'Copy the selected pictures to the clipboard (Ctrl+C)') +
                    Na__ImagesTab__Tile('insert', 'ButtonInsert', 'Insert', 'Insert in Note: put the selected pictures in the note at the last caret') +
                    Na__ImagesTab__Tile('remove', 'ButtonRemoveUnused', 'Remove Unused', 'Take the pictures the note no longer uses out of this model') +
                    '<span class="Na__Notepad__Images__Summary" aria-live="polite"></span>' +
                '</div>' +
            '</div>';
        const s = Na__ImagesTab__State;
        s.Els = {
            Panel       : panel,
            Grid        : panel.querySelector('.Na__Notepad__Images__Grid'),
            Empty       : panel.querySelector('.Na__Notepad__Images__Empty'),
            Summary     : panel.querySelector('.Na__Notepad__Images__Summary'),
            Confirm     : panel.querySelector('.Na__Notepad__Images__Confirm'),
            ConfirmText : panel.querySelector('.Na__Notepad__Images__ConfirmText'),
            SelectAll   : panel.querySelector('[data-na-images-action="select-all"]'),
            Copy        : panel.querySelector('[data-na-images-action="copy"]'),
            Insert      : panel.querySelector('[data-na-images-action="insert"]'),
            Remove      : panel.querySelector('[data-na-images-action="remove"]')
        };
        panel.addEventListener('click', Na__ImagesTab__OnClick);
        panel.addEventListener('dblclick', Na__ImagesTab__OnDoubleClick);
        panel.addEventListener('keydown', Na__ImagesTab__OnKeyDown);
        s.Built = true;
        return true;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Escape Text for HTML
    // ------------------------------------------------------------
    function Na__ImagesTab__Escape(text) {
        return String(text == null ? '' : text).replace(/[&<>"']/g, function (c) {
            return { '&' : '&amp;', '<' : '&lt;', '>' : '&gt;', '"' : '&quot;', "'" : '&#39;' }[c];
        });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | The Cards
// -----------------------------------------------------------------------------

    // FUNCTION | The Cards in Display Order
    // ------------------------------------------------------------
    function Na__ImagesTab__Collect() {
        const images = Na__NS.Images;
        const text   = Na__NS.Editor ? Na__NS.Editor.getText() : '';
        const named  = images.idsInText(text);
        const numbers = {};
        const md     = Na__NS.Markdown;
        if (md && typeof md.collectImages === 'function') {
            try { (md.collectImages(text) || []).forEach(function (img) { numbers[img.id] = img.label || ('Image-' + String(img.n).padStart(2, '0')); }); }
            catch (error) { /* MARKDOWN not ready: no numbers */ }
        }
        const list  = images.list();
        const byId  = new Map(list.map(function (e) { return [e.id, e]; }));
        const cards = [];
        named.forEach(function (id) {
            const entry = byId.get(id);
            cards.push({ id : id, entry : entry || null, used : true, number : numbers[id] || '', missing : !entry });
        });
        list.filter(function (e) { return named.indexOf(e.id) === -1; })
            .sort(function (a, b) { return a.created < b.created ? -1 : (a.created > b.created ? 1 : (a.id < b.id ? -1 : 1)); })
            .forEach(function (e) { cards.push({ id : e.id, entry : e, used : false, number : '', missing : false }); });
        cards.sort(function (a, b) { return (a.missing ? 1 : 0) - (b.missing ? 1 : 0); });   // <-- Stable: missing ones last
        return cards;
    }
    // ------------------------------------------------------------


    // FUNCTION | One Card's HTML
    // ------------------------------------------------------------
    function Na__ImagesTab__CardHtml(card) {
        const e        = card.entry;
        const selected = Na__ImagesTab__State.Selected.has(card.id);
        const url      = e && Na__NS.Images.resolveUrl(card.id);
        const picture  = url
            ? '<img class="Na__Notepad__Images__Thumb" src="' + Na__ImagesTab__Escape(url) + '" alt="' + Na__ImagesTab__Escape(card.number || card.id) + '" loading="lazy" decoding="async" draggable="false">'
            : '<span class="Na__Notepad__Images__NoThumb">' + (card.missing ? 'Not in this model' : 'Not cached') + '</span>';
        const flag = card.missing
            ? '<span class="Na__Notepad__Images__Flag Na__Notepad__Images__Flag--missing">Missing</span>'
            : (card.used ? '<span class="Na__Notepad__Images__Flag Na__Notepad__Images__Flag--used">In note</span>'
                         : '<span class="Na__Notepad__Images__Flag Na__Notepad__Images__Flag--unused">Not in note</span>');
        const facts = e ? e.width + ' x ' + e.height + ' &middot; ' + Na__NS.Images.formatSize(e.bytes) + ' &middot; ' + Na__ImagesTab__Escape(String(e.format).toUpperCase()) : 'Not on this PC';
        const title = card.missing ? card.id + ': the note names this picture, but this model and this PC do not have it.'
                                   : card.id + (e && e.caption ? ' (' + e.caption + ')' : '') + '. Double-click to copy it.';
        return '<div class="Na__Notepad__Images__Card' + (selected ? ' Na__Notepad__Images__Card--selected' : '') + (card.missing ? ' Na__Notepad__Images__Card--missing' : '') + '"' +
                   ' role="option" aria-selected="' + (selected ? 'true' : 'false') + '" data-na-image-id="' + card.id + '" title="' + Na__ImagesTab__Escape(title) + '">' +
                   '<div class="Na__Notepad__Images__Frame">' + picture + '</div>' +
                   '<div class="Na__Notepad__Images__Caption">' +
                       '<span class="Na__Notepad__Images__Number">' + Na__ImagesTab__Escape(card.number || '') + '</span>' +
                       flag +
                   '</div>' +
                   '<div class="Na__Notepad__Images__Id">' + card.id + '</div>' +
                   '<div class="Na__Notepad__Images__Facts">' + facts + '</div>' +
               '</div>';
    }
    // ------------------------------------------------------------


    // FUNCTION | Draw the Tab (Only While It Shows)
    // ------------------------------------------------------------
    function Na__ImagesTab__Render() {
        const s = Na__ImagesTab__State;
        if (!s.Built && !Na__ImagesTab__Build()) return;
        if (s.Els.Panel.hidden) return;
        const scroll = s.Els.Panel.scrollTop;
        s.Cards = Na__ImagesTab__Collect();
        const ids = new Set(s.Cards.filter(function (c) { return !c.missing; }).map(function (c) { return c.id; }));
        Array.from(s.Selected).forEach(function (id) { if (!ids.has(id)) s.Selected.delete(id); });
        if (s.Anchor && !ids.has(s.Anchor)) s.Anchor = null;
        s.Els.Grid.innerHTML = s.Cards.map(Na__ImagesTab__CardHtml).join('');
        s.Els.Grid.querySelectorAll('img.Na__Notepad__Images__Thumb').forEach(function (img) {
            img.addEventListener('error', Na__ImagesTab__OnThumbError, { once : true });
        });
        s.Els.Empty.hidden = s.Cards.length > 0;
        s.Els.Grid.hidden  = s.Cards.length === 0;
        s.Els.Panel.scrollTop = scroll;
        Na__ImagesTab__Refresh();
    }
    // ------------------------------------------------------------


    // FUNCTION | Redraw Soon (Typing in the Note, a New Manifest)
    // ------------------------------------------------------------
    function Na__ImagesTab__RenderSoon() {
        const s = Na__ImagesTab__State;
        if (s.Timer) clearTimeout(s.Timer);
        s.Timer = setTimeout(function () { s.Timer = null; Na__ImagesTab__Render(); }, Na__ImagesTab__RENDER_DELAY_MS);
    }
    // ------------------------------------------------------------


    // FUNCTION | Update the Selection Marks, Buttons and Summary (No Redraw)
    // ------------------------------------------------------------
    function Na__ImagesTab__Refresh() {
        const s = Na__ImagesTab__State;
        if (!s.Built) return;
        s.Els.Grid.querySelectorAll('.Na__Notepad__Images__Card').forEach(function (el) {
            const on = s.Selected.has(el.getAttribute('data-na-image-id'));
            el.classList.toggle('Na__Notepad__Images__Card--selected', on);
            el.setAttribute('aria-selected', on ? 'true' : 'false');
        });
        const copyable = s.Cards.filter(function (c) { return !c.missing; });
        const unused   = copyable.filter(function (c) { return !c.used; });
        const count    = s.Selected.size;
        const allOn    = copyable.length > 0 && count === copyable.length;
        Na__ImagesTab__SetTile(s.Els.SelectAll, allOn ? 'Select None' : 'Select All', 0);
        s.Els.SelectAll.disabled    = s.Busy || copyable.length === 0;
        Na__ImagesTab__SetTile(s.Els.Copy, 'Copy', count > 1 ? count : 0, count > 1 ? 'Copy ' + count : 'Copy');
        s.Els.Copy.disabled         = s.Busy || count === 0;
        Na__ImagesTab__SetTile(s.Els.Insert, 'Insert', 0, 'Insert in Note');
        s.Els.Insert.disabled       = s.Busy || count === 0;
        Na__ImagesTab__SetTile(s.Els.Remove, 'Remove Unused', unused.length, unused.length ? 'Remove Unused (' + unused.length + ')' : 'Remove Unused');
        s.Els.Remove.disabled       = s.Busy || unused.length === 0;
        const bytes = copyable.reduce(function (sum, c) { return sum + (c.entry ? c.entry.bytes : 0); }, 0);
        const missing = s.Cards.length - copyable.length;
        let summary = copyable.length + (copyable.length === 1 ? ' picture' : ' pictures') + (copyable.length ? ', ' + Na__NS.Images.formatSize(bytes) : '');
        if (count) summary += ' · ' + count + ' selected';
        if (missing) summary += ' · ' + missing + ' missing';
        s.Els.Summary.textContent = summary;
        if (!unused.length && s.Confirming) Na__ImagesTab__CloseConfirm();
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Thumbnail Failed to Load: Its Cache File Went; Ask Again
    // ------------------------------------------------------------
    function Na__ImagesTab__OnThumbError(event) {
        const frame = event.target.parentNode;
        if (frame) frame.innerHTML = '<span class="Na__Notepad__Images__NoThumb">Rebuilding...</span>';
        if (!Na__ImagesTab__State.AskedAgain) {
            Na__ImagesTab__State.AskedAgain = true;                            // <-- Once per manifest: Ruby rebuilds missing cache files when it sends one
            Na__NS.Images.requestManifest();
        }
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Selecting
// -----------------------------------------------------------------------------

    // FUNCTION | Click a Card (Plain, Ctrl, Shift) or a Button
    // ------------------------------------------------------------
    function Na__ImagesTab__OnClick(event) {
        const button = event.target.closest('[data-na-images-action]');
        if (button) { Na__ImagesTab__Action(button.getAttribute('data-na-images-action')); return; }
        const s    = Na__ImagesTab__State;
        const card = event.target.closest('.Na__Notepad__Images__Card');
        if (!card) {
            if (event.target === s.Els.Grid && !event.ctrlKey && !event.shiftKey && !event.metaKey) { s.Selected.clear(); Na__ImagesTab__Refresh(); }
            return;
        }
        const id = card.getAttribute('data-na-image-id');
        if (card.classList.contains('Na__Notepad__Images__Card--missing')) {
            Na__ImagesTab__Say(id + ' is named in the note, but this model and this PC do not have it.', 'error');
            return;
        }
        const order = s.Cards.filter(function (c) { return !c.missing; }).map(function (c) { return c.id; });
        if (event.shiftKey && s.Anchor && order.indexOf(s.Anchor) !== -1) {
            const a = order.indexOf(s.Anchor);
            const b = order.indexOf(id);
            const run = order.slice(Math.min(a, b), Math.max(a, b) + 1);
            if (!(event.ctrlKey || event.metaKey)) s.Selected.clear();
            run.forEach(function (x) { s.Selected.add(x); });
        } else if (event.ctrlKey || event.metaKey) {
            if (s.Selected.has(id)) s.Selected.delete(id); else s.Selected.add(id);
            s.Anchor = id;
        } else {
            s.Selected.clear();
            s.Selected.add(id);
            s.Anchor = id;
        }
        s.Els.Grid.focus({ preventScroll : true });
        Na__ImagesTab__Refresh();
    }
    // ------------------------------------------------------------


    // FUNCTION | Double-Click a Card: Copy That Picture on Its Own
    // ------------------------------------------------------------
    function Na__ImagesTab__OnDoubleClick(event) {
        const card = event.target.closest('.Na__Notepad__Images__Card');
        if (!card || card.classList.contains('Na__Notepad__Images__Card--missing')) return;
        Na__ImagesTab__Copy([card.getAttribute('data-na-image-id')]);
    }
    // ------------------------------------------------------------


    // FUNCTION | Keys While the Tab Has Focus
    // ------------------------------------------------------------
    function Na__ImagesTab__OnKeyDown(event) {
        if (event.target.closest('button')) return;
        const key  = String(event.key || '').toLowerCase();
        const ctrl = event.ctrlKey || event.metaKey;
        if (ctrl && key === 'a') { event.preventDefault(); Na__ImagesTab__SelectAll(true); }
        else if (ctrl && key === 'c') { event.preventDefault(); Na__ImagesTab__Action('copy'); }
        else if (key === 'escape') {
            if (Na__ImagesTab__State.Confirming) Na__ImagesTab__CloseConfirm();
            else { Na__ImagesTab__State.Selected.clear(); Na__ImagesTab__Refresh(); }
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Select Every Picture (or None)
    // ------------------------------------------------------------
    function Na__ImagesTab__SelectAll(on) {
        const s = Na__ImagesTab__State;
        s.Selected.clear();
        if (on) s.Cards.forEach(function (c) { if (!c.missing) s.Selected.add(c.id); });
        s.Anchor = null;
        Na__ImagesTab__Refresh();
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Selected Ids in Display Order
    // ------------------------------------------------------------
    function Na__ImagesTab__SelectedIds() {
        const s = Na__ImagesTab__State;
        return s.Cards.filter(function (c) { return !c.missing && s.Selected.has(c.id); }).map(function (c) { return c.id; });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Actions
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | The Footer Status Line
    // ------------------------------------------------------------
    function Na__ImagesTab__Say(message, kind, sticky) {
        if (Na__NS.Status) Na__NS.Status.show(message, { kind : kind || 'info', sticky : !!sticky });
    }
    // ------------------------------------------------------------


    // FUNCTION | A Bar Button
    // ------------------------------------------------------------
    function Na__ImagesTab__Action(action) {
        const s = Na__ImagesTab__State;
        if (s.Busy && action !== 'remove-no') return;
        if (action === 'select-all') {
            const copyable = s.Cards.filter(function (c) { return !c.missing; }).length;
            Na__ImagesTab__SelectAll(!(copyable > 0 && s.Selected.size === copyable));
        } else if (action === 'copy') {
            Na__ImagesTab__Copy(Na__ImagesTab__SelectedIds());
        } else if (action === 'insert') {
            Na__ImagesTab__Insert(Na__ImagesTab__SelectedIds());
        } else if (action === 'remove') {
            Na__ImagesTab__OpenConfirm();
        } else if (action === 'remove-yes') {
            Na__ImagesTab__RemoveUnused();
        } else if (action === 'remove-no') {
            Na__ImagesTab__CloseConfirm();
        }
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Lock or Free the Bar While Ruby Works
    // ------------------------------------------------------------
    function Na__ImagesTab__SetBusy(on) {
        Na__ImagesTab__State.Busy = on;
        if (Na__ImagesTab__State.Built) Na__ImagesTab__State.Els.Panel.toggleAttribute('data-na-busy', on);
        Na__ImagesTab__Refresh();
    }
    // ------------------------------------------------------------


    // FUNCTION | Copy Pictures (Ruby Puts Them on the Clipboard)
    // ------------------------------------------------------------
    async function Na__ImagesTab__Copy(ids) {
        const s = Na__ImagesTab__State;
        if (!ids.length || s.Busy) return;
        const several = ids.length > 1;
        Na__ImagesTab__SetBusy(true);
        Na__ImagesTab__Say(several ? 'Copying ' + ids.length + ' pictures, one at a time...' : 'Copying the picture...', 'info', true);
        let r;
        try { r = await Na__NS.Images.copy(ids); }
        finally { Na__ImagesTab__SetBusy(false); }
        if (!r || !r.ok) {
            Na__ImagesTab__Say('The pictures were not copied: ' + ((r && r.message) || 'SketchUp did not answer.'), 'error');
            return;
        }
        const rebuilt = r.rebuilt ? ' (' + r.rebuilt + ' rebuilt from the model)' : '';
        if (!several) {
            Na__ImagesTab__Say('Picture copied' + rebuilt + ': paste it with Ctrl+V.', 'info');
        } else if (r.historyEnabled === false) {
            Na__ImagesTab__Say('Copied ' + r.count + ' pictures' + rebuilt + ', but clipboard history is off, so only the last copy is kept: all of them as files. Turn history on in Windows Settings, System, Clipboard, to paste each from Win+V.', 'error');
        } else if (r.count + 1 > Na__ImagesTab__HISTORY_LIMIT) {
            Na__ImagesTab__Say('Copied ' + r.count + ' pictures' + rebuilt + ', but clipboard history keeps only ' + Na__ImagesTab__HISTORY_LIMIT + ' items, so the first ones have dropped off Win+V. Ctrl+V pastes them all as files.', 'error');
        } else {
            Na__ImagesTab__Say('Copied ' + r.count + ' pictures' + rebuilt + ': Win+V lists each one; Ctrl+V pastes them all as files.' + (r.message ? ' ' + r.message : ''), 'info');
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Put the Selected Pictures in the Note at the Last Caret
    // ------------------------------------------------------------
    function Na__ImagesTab__Insert(ids) {
        const editor = Na__NS.Editor;
        if (!ids.length || !editor) return;
        const caret  = editor.getLastCaret();
        const text   = editor.getText();
        const before = text.slice(0, caret.start);
        const after  = text.slice(caret.end);
        let insert   = ids.map(function (id) { return '![](nbimg:' + id + ')'; }).join('\n');
        if (before.length && !before.endsWith('\n')) insert = '\n' + insert;
        if (!after.startsWith('\n')) insert += '\n';
        if (Na__NS.Tabs) Na__NS.Tabs.show('notes');
        editor.replaceRange(caret.start, caret.end, insert);
        Na__ImagesTab__Say(ids.length === 1 ? 'Put ' + ids[0] + ' in the note.' : 'Put ' + ids.length + ' pictures in the note.', 'info');
    }
    // ------------------------------------------------------------


    // FUNCTION | Ask Before Removing (In the Tab, Never a Browser Dialog)
    // ------------------------------------------------------------
    function Na__ImagesTab__OpenConfirm() {
        const s      = Na__ImagesTab__State;
        const unused = s.Cards.filter(function (c) { return !c.missing && !c.used; });
        if (!unused.length) return;
        s.Confirming = true;
        s.Els.ConfirmText.textContent = 'Remove ' + (unused.length === 1 ? 'the 1 picture' : 'the ' + unused.length + ' pictures') +
            ' the note no longer uses from this model? SketchUp\'s Edit > Undo brings ' + (unused.length === 1 ? 'it' : 'them') + ' back.';
        s.Els.Confirm.hidden = false;
        unused.forEach(function (c) {
            const el = s.Els.Grid.querySelector('[data-na-image-id="' + c.id + '"]');
            if (el) el.classList.add('Na__Notepad__Images__Card--doomed');
        });
        s.Els.Confirm.querySelector('[data-na-images-action="remove-no"]').focus();
    }
    // ------------------------------------------------------------


    // FUNCTION | Close the Confirm Strip
    // ------------------------------------------------------------
    function Na__ImagesTab__CloseConfirm() {
        const s = Na__ImagesTab__State;
        s.Confirming = false;
        if (!s.Built) return;
        s.Els.Confirm.hidden = true;
        s.Els.Grid.querySelectorAll('.Na__Notepad__Images__Card--doomed').forEach(function (el) { el.classList.remove('Na__Notepad__Images__Card--doomed'); });
    }
    // ------------------------------------------------------------


    // FUNCTION | Remove the Unused Pictures (Confirmed)
    // ------------------------------------------------------------
    async function Na__ImagesTab__RemoveUnused() {
        const s   = Na__ImagesTab__State;
        const ids = s.Cards.filter(function (c) { return !c.missing && !c.used; }).map(function (c) { return c.id; });
        Na__ImagesTab__CloseConfirm();
        if (!ids.length) return;
        Na__ImagesTab__SetBusy(true);
        let r;
        try { r = await Na__NS.Images.removeUnused(ids); }
        finally { Na__ImagesTab__SetBusy(false); }
        if (!r || r.ok === false) Na__ImagesTab__Say('Nothing was removed: ' + ((r && r.message) || 'SketchUp did not answer.'), 'error');
        else Na__ImagesTab__Say(r.message || 'Removed.', 'info');
        (r && r.removed || []).forEach(function (id) { s.Selected.delete(id); });
        Na__ImagesTab__Render();
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | The Right-Click Menu
// -----------------------------------------------------------------------------

    // FUNCTION | This Tab's Items for SPELL's Menu (Empty Elsewhere)
    // ------------------------------------------------------------
    // @param  {Object} ctx  { where, target, ... } from Na__Notepad.ContextMenu
    // @return {Array}  items { label, action, enabled, hint, shortcut } or { separator }
    // ------------------------------------------------------------
    function Na__ImagesTab__MenuItems(ctx) {
        const s = Na__ImagesTab__State;
        if (!ctx || ctx.where !== 'images' || !s.Built) return [];
        const card = ctx.target && ctx.target.closest ? ctx.target.closest('.Na__Notepad__Images__Card') : null;
        const id   = card ? card.getAttribute('data-na-image-id') : null;
        const hit  = id ? s.Cards.find(function (c) { return c.id === id; }) : null;
        if (hit && !hit.missing && !s.Selected.has(id)) {                       // <-- Explorer: a right-click on an unselected card picks it alone
            s.Selected.clear();
            s.Selected.add(id);
            s.Anchor = id;
            Na__ImagesTab__Refresh();
        } else if (hit && hit.missing && s.Selected.size) {                      // <-- A missing card: nothing to act on, so nothing stays picked
            s.Selected.clear();
            Na__ImagesTab__Refresh();
        }
        const ids      = Na__ImagesTab__SelectedIds();
        const copyable = s.Cards.filter(function (c) { return !c.missing; }).length;
        const unused   = s.Cards.filter(function (c) { return !c.missing && !c.used; }).length;
        const none     = hit && hit.missing ? 'This picture is not on this PC or in this model.' : 'Pick a picture first.';
        return [
            { label    : ids.length > 1 ? 'Copy ' + ids.length + ' Pictures' : 'Copy Picture',
              action   : function () { Na__ImagesTab__Copy(ids); },
              enabled  : ids.length > 0 && !s.Busy,
              shortcut : 'Ctrl+C',
              hint     : ids.length ? 'The pictures themselves, ready to paste anywhere' : none },
            { label    : 'Insert in Note',
              action   : function () { Na__ImagesTab__Insert(ids); },
              enabled  : ids.length > 0 && !s.Busy,
              hint     : ids.length ? 'Puts the picture tags at the note\'s caret' : none },
            { label    : 'Select All',
              action   : function () { Na__ImagesTab__SelectAll(true); },
              enabled  : copyable > 0,
              shortcut : 'Ctrl+A' },
            { separator : true },
            { label    : 'Remove Unused (' + unused + ')',
              action   : Na__ImagesTab__OpenConfirm,
              enabled  : unused > 0 && !s.Busy,
              hint     : unused ? 'Asks first; SketchUp\'s Edit > Undo brings them back' : 'The note uses every picture' }
        ];
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Start and Exports
// -----------------------------------------------------------------------------

    // FUNCTION | Wire the Tab Once Every System Has Loaded
    // ------------------------------------------------------------
    function Na__ImagesTab__Start() {
        if (!Na__NS.Images) throw new Error('the image store did not load');
        Na__ImagesTab__Build();
        if (Na__NS.Tabs && typeof Na__NS.Tabs.onShow === 'function') Na__NS.Tabs.onShow('images', Na__ImagesTab__Render);
        Na__NS.Images.onManifest(function () { Na__ImagesTab__State.AskedAgain = false; Na__ImagesTab__RenderSoon(); });
        if (Na__NS.Editor && typeof Na__NS.Editor.onChange === 'function') Na__NS.Editor.onChange(function () {
            const s = Na__ImagesTab__State;
            if (s.Built && !s.Els.Panel.hidden) Na__ImagesTab__RenderSoon();
        });
        if (Na__NS.ContextMenu && typeof Na__NS.ContextMenu.register === 'function') {
            Na__NS.ContextMenu.register(Na__ImagesTab__MENU_SECTION, Na__ImagesTab__MENU_ORDER, Na__ImagesTab__MenuItems);
        }
    }
    // ------------------------------------------------------------

    Na__NS.ImagesTab = {
        render   : Na__ImagesTab__Render,
        selected : Na__ImagesTab__SelectedIds,
        select   : function (ids) {
            Na__ImagesTab__State.Selected = new Set(Array.from(ids || []).map(String));
            Na__ImagesTab__Refresh();
        },
        menuItems : Na__ImagesTab__MenuItems
    };

    if (Na__NS.Boot && typeof Na__NS.Boot.onReady === 'function') Na__NS.Boot.onReady(Na__ImagesTab__Start);

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
