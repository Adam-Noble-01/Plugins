// =============================================================================
// NA SKETCHUP NOTEPAD - LIBRARY ASSET - MAIN
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__LibraryAsset__Main__.js
// NAMESPACE  : window.Na__Notepad.LibraryAsset
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : Component library assets in the note: puts the block the
//              Component Editor sends into the editor, and makes a click on an
//              asset card open the Component Editor's Gallery on that asset
// CREATED    : 10-Dec-2026 (Notepad 1.0.3)
//
// DESCRIPTION:
// - Adam, 10-Dec-2026: "style the chip in the same way as the other and if its
//   clicked it opens the asset browser to that item so there is two way
//   interactivability".
// - RECEIVE: Ruby calls Na__Notepad.LibraryAsset.receive({ ok, kind, text,
//   place, message }). place 'caret' (the Notepad was open): at the last
//   caret, as Capture does. place 'end' (the window has just opened): at the
//   end of the note, after a blank line. Always on the Notes tab, so Adam
//   sees the card arrive.
// - REVEAL: a click on an asset card's body (CORE's hook,
//   Cards.setClickAction) reads what the card's JSON names and calls Ruby
//   (Na__Notepad__Asset__Reveal). The card's Open button still opens the
//   Block Viewer, as on every other card, and the viewer adds a "Show in
//   component library" button for assets.
// - A card whose JSON no longer reads (edited by hand) still reveals by the
//   code the card shows: the Gallery then searches for it.
// - Every collaborator (Editor, Bridge, Status, Tabs, Cards) is looked up when
//   it is used, except the one hook below, so the script order matters only
//   for Cards, which CORE loads before any system.
//
// WINDOW GLOBALS : Na__Notepad.LibraryAsset { receive, reveal, refOf, jsonOf }
//
// =============================================================================

(function () {
    'use strict';

    const NS = window.Na__Notepad = window.Na__Notepad || {};

// -----------------------------------------------------------------------------
// REGION | Constants
// -----------------------------------------------------------------------------

    const Na__LibraryAsset__CONFIG = Object.freeze({
        Kind           : 'asset',                                                  // <-- Cards.js folds "#### Library Asset:" into this kind
        RevealCallback : 'Na__Notepad__Asset__Reveal',
        RecordKey      : 'SketchUp__LibraryAsset__Record',
        NotesTab       : 'notes',
        RefKeys        : Object.freeze({                                           // <-- What Ruby's reveal takes, and where the record keeps it
            path          : 'File__Path',
            relative_path : 'File__RelativePath',
            code          : 'Asset__Code',
            file_name     : 'File__Name',
            definition    : 'Asset__Definition'
        }),
        FenceOpen      : /^ {0,3}(`{3,}|~{3,})(.*)$/,
        FenceClose     : /^ {0,3}(`{3,}|~{3,})[ \t]*$/
    });

    const Na__LibraryAsset__WORDS = Object.freeze({
        CardTitle  : 'Show {ref} in the component library (Open shows the block)',
        Showing    : 'Opening the component library on {ref}...',
        NoRef      : 'This card names no asset, so there is nothing to show.',
        NoBridge   : 'The component library cannot be reached from this page.',
        NotAdded   : 'The asset could not be added to the note.',
        NoEditor   : 'The note is not ready, so the asset could not be added.'
    });

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Helpers
// -----------------------------------------------------------------------------

    function Na__LibraryAsset__Words(key, values) {
        let text = Na__LibraryAsset__WORDS[key] || '';
        Object.keys(values || {}).forEach(function (name) { text = text.split('{' + name + '}').join(String(values[name])); });
        return text;
    }

    function Na__LibraryAsset__Say(text, kind) {
        const status = NS.Status;
        if (status && typeof status.show === 'function') status.show(String(text || ''), { kind : kind === 'error' ? 'error' : 'info' });
    }

    // FUNCTION | The Text Inside a Block's First Fence (Markdown's Rules), or ''
    // ------------------------------------------------------------
    function Na__LibraryAsset__JsonOf(source) {
        const lines = String(source == null ? '' : source).replace(/\r\n?/g, '\n').split('\n');
        for (let i = 0; i < lines.length; i++) {
            const open = Na__LibraryAsset__CONFIG.FenceOpen.exec(lines[i]);
            if (!open) continue;
            const mark   = open[1].charAt(0);
            const length = open[1].length;
            const body   = [];
            for (let j = i + 1; j < lines.length; j++) {
                const close = Na__LibraryAsset__CONFIG.FenceClose.exec(lines[j]);
                if (close && close[1].charAt(0) === mark && close[1].length >= length) return body.join('\n');
                body.push(lines[j]);
            }
            return body.join('\n');                                                 // <-- Never closed: what is there
        }
        return '';
    }
    // ------------------------------------------------------------


    // FUNCTION | What a Card Names: { path, relative_path, code, file_name, definition }
    // ------------------------------------------------------------
    // From the card's JSON; when that no longer reads, the code the card shows.
    // ------------------------------------------------------------
    function Na__LibraryAsset__RefOf(card) {
        const ref  = {};
        const json = Na__LibraryAsset__JsonOf(card && card.source);
        if (json) {
            try {
                const data   = JSON.parse(json);
                const record = (data && typeof data === 'object') ? data[Na__LibraryAsset__CONFIG.RecordKey] : null;
                if (record && typeof record === 'object') {
                    Object.keys(Na__LibraryAsset__CONFIG.RefKeys).forEach(function (key) {
                        const value = record[Na__LibraryAsset__CONFIG.RefKeys[key]];
                        const text  = value == null ? '' : String(value).trim();
                        if (text) ref[key] = text;
                    });
                }
            } catch (error) { /* Edited by hand: the card's own code, below */ }
        }
        if (!Object.keys(ref).length && card && card.ref) ref.code = String(card.ref).trim();
        return ref;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Public API
// -----------------------------------------------------------------------------

    // FUNCTION | Show the Asset a Card Names in the Component Editor's Gallery
    // ------------------------------------------------------------
    // @param  {object} card  as Cards.list() gives it
    // @return {boolean} true when the ask went to Ruby
    // ------------------------------------------------------------
    function Na__LibraryAsset__Reveal(card) {
        const ref = Na__LibraryAsset__RefOf(card);
        if (!Object.keys(ref).length) { Na__LibraryAsset__Say(Na__LibraryAsset__Words('NoRef'), 'error'); return false; }
        const bridge = NS.Bridge;
        if (!bridge || typeof bridge.call !== 'function') { Na__LibraryAsset__Say(Na__LibraryAsset__Words('NoBridge'), 'error'); return false; }
        Na__LibraryAsset__Say(Na__LibraryAsset__Words('Showing', { ref : (card && card.ref) || ref.code || ref.file_name || 'the asset' }), 'info');
        bridge.call(Na__LibraryAsset__CONFIG.RevealCallback, ref);
        return true;
    }
    // ------------------------------------------------------------


    // FUNCTION | Ruby Sends a Block: Put It in the Note
    // ------------------------------------------------------------
    // @param {{ok, kind, text, place, message}} result  place 'caret' or 'end'
    // @return {boolean} true when it went in
    // ------------------------------------------------------------
    function Na__LibraryAsset__Receive(result) {
        const bridge = NS.Bridge;
        const r      = (bridge && typeof bridge.parse === 'function') ? bridge.parse(result) : (result || {});
        if (!r || !r.ok || !r.text) {
            Na__LibraryAsset__Say((r && r.message) || Na__LibraryAsset__Words('NotAdded'), 'error');
            return false;
        }
        const editor = NS.Editor;
        if (!editor || typeof editor.insertAtCaret !== 'function') {
            Na__LibraryAsset__Say(Na__LibraryAsset__Words('NoEditor'), 'error');
            return false;
        }
        const tabs = NS.Tabs;
        if (tabs && typeof tabs.current === 'function' && typeof tabs.show === 'function' &&
            tabs.current() !== Na__LibraryAsset__CONFIG.NotesTab) {
            tabs.show(Na__LibraryAsset__CONFIG.NotesTab);
        }

        let text = String(r.text);
        if (r.place === 'end' && typeof editor.getText === 'function' && typeof editor.setSelection === 'function') {
            const full = editor.getText();
            editor.setSelection(full.length, full.length);
            if (full.length && !/\n[ \t]*\n$/.test(full)) text = '\n' + text;      // <-- A blank line between the note and the new block
        }
        const done = editor.insertAtCaret(text, { block : true }) !== false;
        Na__LibraryAsset__Say(done ? (r.message || '') : Na__LibraryAsset__Words('NotAdded'), done ? 'info' : 'error');
        return done;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Wiring: Claim the Click on Asset Cards
// -----------------------------------------------------------------------------

    function Na__LibraryAsset__Hook() {
        const cards = NS.Cards;
        if (!cards || typeof cards.setClickAction !== 'function') {
            console.error('[Na Notepad] Library Asset: Cards.setClickAction is missing, so a click on an asset card opens the block instead.');
            return false;
        }
        cards.setClickAction(Na__LibraryAsset__CONFIG.Kind, {
            run   : Na__LibraryAsset__Reveal,
            title : function (card) { return Na__LibraryAsset__Words('CardTitle', { ref : (card && card.ref) || 'this asset' }); }
        });
        return true;
    }

    NS.LibraryAsset = {
        receive : Na__LibraryAsset__Receive,
        reveal  : Na__LibraryAsset__Reveal,
        refOf   : Na__LibraryAsset__RefOf,
        jsonOf  : Na__LibraryAsset__JsonOf
    };

    Na__LibraryAsset__Hook();

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
