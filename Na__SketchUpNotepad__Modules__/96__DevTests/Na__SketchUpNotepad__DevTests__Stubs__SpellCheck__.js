// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - STUBS - SPELL CHECK
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__Stubs__SpellCheck__.js
// NAMESPACE  : window.sketchup (stand-in callbacks), window.Na__NotepadStub__SpellCheck
// AUTHOR     : Noble Architecture
// PURPOSE    : Stands in for Na__SpellCheck's Ruby (both word lists and the
//              clipboard) so the spellcheck and the right-click menu run in
//              headless Edge or the browser pane, with no SketchUp
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - LOADED ONLY WITH ?devtest=1, straight after CORE's stub bridge.
// - My Dictionary lives in memory here, in the payload shape Ruby sends; the
//   starter list is a few words from the shipped file (a page on file://
//   cannot read the JSON itself).
// - The clipboard is a string here: Copy and Cut that reach "Ruby" land in it,
//   Paste through "Ruby" reads it.
//
// =============================================================================

(function () {
    'use strict';

    const Stub = window.Na__NotepadStub;
    if (!Stub) return;

// -----------------------------------------------------------------------------
// REGION | State
// -----------------------------------------------------------------------------

    const Na__SpellStub__State = {
        MyWords   : [],
        AppWords  : [],
        Clipboard : 'pasted from the stub clipboard',                              // <-- Ruby's clipboard: the page test never reaches the real one
        Calls     : { SetText : 0, GetText : 0 },
        Starter   : [
            { key : 'ConstructionTerms', title : 'Construction Terms', note : '', words : ['cill', 'rooflight', 'upstand', 'soakaway'] },
            { key : 'Abbreviations',     title : 'Abbreviations',      note : '', words : ['DPC', 'uPVC'] }
        ]
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Helpers
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Both Word Lists in Ruby's Payload Shape
    // ------------------------------------------------------------
    function Na__SpellStub__Payload() {
        const s = Na__SpellStub__State;
        return {
            ok          : true,
            file        : '90__UserData__UserFiles/03__UserData__CustomDictionary/Na__SketchUpNotepad__UserData__CustomDictionary__.json',
            error       : '',
            appGroupKey : 'AddedInTheApp',
            groups      : [
                { key : 'MyWords',       title : 'My Words',             note : '', words : s.MyWords.slice() },
                { key : 'AddedInTheApp', title : 'Added in the Notepad', note : '', words : s.AppWords.slice() }
            ],
            starter : { ok : true, file : '05__Data__Dictionaries/Na__SketchUpNotepad__Dictionary__ArchitecturalTerms__.json', error : '', groups : s.Starter }
        };
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Alphabetical, Ignoring Case (as Ruby Sorts)
    // ------------------------------------------------------------
    function Na__SpellStub__Sorted(words) {
        return Array.from(new Set(words)).sort(function (a, b) {
            const la = a.toLowerCase(), lb = b.toLowerCase();
            return la < lb ? -1 : la > lb ? 1 : (a < b ? -1 : a > b ? 1 : 0);
        });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | The Stand-In Callbacks
// -----------------------------------------------------------------------------

    Stub.on('Na__Notepad__Spell__GetDictionaries', function () {
        Stub.callJs('Na__Notepad.Spell.onUserDictionary', Na__SpellStub__Payload());
    });

    Stub.on('Na__Notepad__Spell__AddWord', function (payload) {
        const s    = Na__SpellStub__State;
        const word = String(payload.word || '');
        const have = s.MyWords.concat(s.AppWords).some(function (known) { return known.toLowerCase() === word.toLowerCase(); });
        if (!have) s.AppWords = Na__SpellStub__Sorted(s.AppWords.concat([word]));
        Stub.callJs('Na__Notepad.Spell.onUserDictionarySaved', {
            ok : true, action : 'add', word : word,
            message : have ? '“' + word + '” is already in My Dictionary.' : 'Added “' + word + '” to My Dictionary.',
            dictionary : Na__SpellStub__Payload()
        });
    });

    Stub.on('Na__Notepad__Spell__RemoveWord', function (payload) {
        const s    = Na__SpellStub__State;
        const word = String(payload.word || '');
        s.AppWords = s.AppWords.filter(function (known) { return known.toLowerCase() !== word.toLowerCase(); });
        Stub.callJs('Na__Notepad.Spell.onUserDictionarySaved', {
            ok : true, action : 'remove', word : word, message : 'Took “' + word + '” out of My Dictionary.', dictionary : Na__SpellStub__Payload()
        });
    });

    Stub.on('Na__Notepad__Spell__ClipboardSetText', function (payload) {
        Na__SpellStub__State.Calls.SetText += 1;
        Na__SpellStub__State.Clipboard = String(payload.text || '');
    });

    Stub.on('Na__Notepad__Spell__ClipboardGetText', function () {
        Na__SpellStub__State.Calls.GetText += 1;
        Stub.callJs('Na__Notepad.ContextMenu.onClipboardText', { ok : true, text : Na__SpellStub__State.Clipboard, message : '' });
    });

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    window.Na__NotepadStub__SpellCheck = {
        get appWords()  { return Na__SpellStub__State.AppWords.slice(); },
        get clipboard() { return Na__SpellStub__State.Clipboard; },
        get calls()     { return Object.assign({}, Na__SpellStub__State.Calls); },
        setClipboard    : function (text) { Na__SpellStub__State.Clipboard = String(text); }
    };

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
