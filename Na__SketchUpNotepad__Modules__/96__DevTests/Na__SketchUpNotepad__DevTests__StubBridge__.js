// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - STUB BRIDGE
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__StubBridge__.js
// NAMESPACE  : window.sketchup (stand-in), window.Na__NotepadStub
// AUTHOR     : Noble Architecture
// PURPOSE    : Stands in for SketchUp so the notepad page runs in headless
//              Edge or the browser pane, with no SketchUp at all
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - LOADED ONLY WITH ?devtest=1 (Na__Notepad.Boot reads the manifest's
//   DevTestScripts first). Never loaded inside SketchUp.
// - window.sketchup is a PLAIN OBJECT holding CORE's callbacks. Each system
//   adds its own in its own file, 96__DevTests\...Stubs__<System>__.js,
//   loaded straight after this one (the manifest lists the five names), the
//   way SHARE's stub does: `if (typeof window.sketchup.X !== 'function')`.
// - Every call is logged in Na__NotepadStub.calls ({ name, payload, at }), so a
//   headless check can read what the page sent to "Ruby".
// - Na__NotepadStub.callJs('Na__Notepad.Editor.receiveNotes', payload) answers
//   as Ruby's DialogManager does (one turn of the event loop later).
// - The sample note is Adam's own from 10-Dec-2026, with a caps line, a
//   Markdown block and an image token, so every system has something to draw.
//
// =============================================================================

(function () {
    'use strict';

// -----------------------------------------------------------------------------
// REGION | Constants and State
// -----------------------------------------------------------------------------

    const Na__Stub__SAMPLE_NOTE = [
        'PERFORMANCE REPORT  =  9/10',
        '',
        'VALE ORANGERY 9/10',
        '',
        'Vale Orangery Issues',
        '- Gable Panel was set too far forward so the returned wing moved with it',
        '- Colour of the cill and the colour of the lead are both right',
        '',
        '![Front gable](nbimg:IMG_8b2d4e10)',
        '',
        '```json',
        '{ "Camera": "Front", "EyeMm": [1200, -5400, 1650] }',
        '```'
    ].join('\n');

    const Na__Stub__State = {
        Calls      : [],
        ModelToken : 'M1',
        Saved      : Na__Stub__SAMPLE_NOTE
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Helpers for Every System's Stub File
// -----------------------------------------------------------------------------

    // FUNCTION | Call a Page Function as Ruby Would, a Turn Later
    // ------------------------------------------------------------
    // @param {string} target   Such as 'Na__Notepad.Editor.receiveNotes'
    // @param {Object} payload
    // ------------------------------------------------------------
    function Na__Stub__CallJs(target, payload) {
        setTimeout(function () {
            const parts  = String(target).split('.');
            const method = parts.pop();
            let owner    = window;
            parts.forEach(function (part) { owner = owner ? owner[part] : undefined; });
            if (owner && typeof owner[method] === 'function') owner[method](JSON.parse(JSON.stringify(payload)));
            else console.warn('[Na Notepad Stub] Nothing at ' + target);
        }, 0);
    }
    // ------------------------------------------------------------


    // FUNCTION | Add a Stub Callback Unless One Is There
    // ------------------------------------------------------------
    // @param {string} name  The Ruby callback name
    // @param {function(Object)} fn  Receives the parsed payload
    // ------------------------------------------------------------
    function Na__Stub__On(name, fn) {
        if (typeof window.sketchup[name] === 'function') return;
        window.sketchup[name] = function (json) {
            let payload = {};
            try { payload = JSON.parse(json); } catch (error) { payload = { raw : json }; }
            Na__Stub__State.Calls.push({ name : name, payload : payload, at : Date.now() });
            return fn(payload);
        };
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | CORE's Callbacks
// -----------------------------------------------------------------------------

    window.sketchup = (typeof window.sketchup === 'object' && window.sketchup) ? window.sketchup : {};

    Na__Stub__On('Na__Notepad__Core__Ready', function () {
        Na__Stub__CallJs('Na__Notepad.Editor.receiveNotes', {
            text       : Na__Stub__State.Saved,
            modelToken : Na__Stub__State.ModelToken,
            modelTitle : 'Stub Model'
        });
    });

    Na__Stub__On('Na__Notepad__Core__SaveNotes', function (payload) {
        const ok = payload.modelToken === Na__Stub__State.ModelToken;
        if (ok) Na__Stub__State.Saved = String(payload.text || '');
        Na__Stub__CallJs('Na__Notepad.Editor.markSaved', { modelToken : payload.modelToken, ok : ok, message : ok ? '' : '[stub] Unknown model token' });
    });

    Na__Stub__On('Na__Notepad__Core__OpenUrl', function () { /* the stub opens nothing */ });

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    window.Na__NotepadStub = {
        SAMPLE_NOTE : Na__Stub__SAMPLE_NOTE,
        on          : Na__Stub__On,
        callJs      : Na__Stub__CallJs,
        get calls() { return Na__Stub__State.Calls.slice(); },
        get saved() { return Na__Stub__State.Saved; },
        switchModel : function (token, text) {                                     // <-- Simulates Adam bringing another model's tab to the front
            Na__Stub__State.ModelToken = String(token);
            Na__Stub__State.Saved      = String(text == null ? '' : text);
            Na__Stub__CallJs('Na__Notepad.Editor.receiveNotes', { text : Na__Stub__State.Saved, modelToken : Na__Stub__State.ModelToken, modelTitle : 'Stub Model ' + token });
        }
    };

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
