// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TEST STUBS - AGENT CAPTURE
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__Stubs__AgentCapture__.js
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : Fakes CAPTURE's two Ruby callbacks so the page runs in a plain
//              browser (headless Edge, the browser pane) without SketchUp.
//
// DESCRIPTION:
// - Adds Na__Notepad__Capture__Camera and Na__Notepad__Capture__Object to
//   window.sketchup only when they are missing (never in SketchUp itself).
// - Uses CORE's Na__NotepadStub.on / callJs when loaded (?devtest=1), else
//   plain functions; records every call in window.Na__DevTests__CaptureCalls
//   and answers through Na__Notepad.Capture.onResult with the shape Ruby sends.
// - window.Na__DevTests__CaptureNoSelection = true makes Copy Object answer
//   as Ruby does with nothing selected.
//
// =============================================================================

(function () {
    'use strict';

    window.sketchup                 = window.sketchup || {};
    window.Na__DevTests__CaptureCalls = window.Na__DevTests__CaptureCalls || [];

    const Na__CAMERA_TEXT = [
        '#### Camera Capture: Scene 03 - Garden View (10-Dec-2026 09:12)',
        '',
        '```json',
        '{',
        '    "SketchUp__CameraCapture__ViewSet"   : {',
        '        "eye"         : [-5000.0, -8000.0, 1700.0],',
        '        "target"      : [1200.0, 300.0, 900.0],',
        '        "up"          : [0.0, 0.0, 1.0],',
        '        "perspective" : true,',
        '        "fov"         : 35.0',
        '    }',
        '}',
        '```'
    ].join('\n');

    const Na__OBJECT_TEXT = [
        '#### Objects for Agents: 1 object (10-Dec-2026 09:12)',
        '',
        '```text',
        'Model: Abbasi 64589   D:\\Jobs\\Abbasi.skp',
        '',
        '1. Wall - Front   [Group, id 4211]',
        '   Tag: 02__Walls   Size: 4200 x 290 x 2400 mm   Origin: 0, 0, 0 mm',
        '```'
    ].join('\n');

    // FUNCTION | Answer as Ruby Would (CORE's stub road when loaded)
    // ------------------------------------------------------------
    function Na__Answer(result) {
        const stub = window.Na__NotepadStub;
        if (stub && typeof stub.callJs === 'function') { stub.callJs('Na__Notepad.Capture.onResult', result); return; }
        setTimeout(function () {
            const capture = window.Na__Notepad && window.Na__Notepad.Capture;
            if (capture && typeof capture.onResult === 'function') capture.onResult(result);
        }, 120);
    }
    // ---------------------------------------------------------------

    // FUNCTION | Add a Fake Callback Only When SketchUp Has None
    // ------------------------------------------------------------
    function Na__On(name, fn) {
        const stub = window.Na__NotepadStub;
        if (stub && typeof stub.on === 'function') { stub.on(name, fn); return; }      // <-- CORE's: logs the call, adds only if missing
        if (typeof window.sketchup[name] === 'function') return;
        window.sketchup[name] = function (json) { fn(JSON.parse(json || '{}')); };
    }
    // ---------------------------------------------------------------

    Na__On('Na__Notepad__Capture__Camera', function (payload) {
        window.Na__DevTests__CaptureCalls.push({ callback: 'Camera', payload: payload });
        Na__Answer({ ok: true, kind: 'camera', text: Na__CAMERA_TEXT, message: '[stub] Camera Capture: Scene 03 - Garden View: inserted in the note.' });
    });

    Na__On('Na__Notepad__Capture__Object', function (payload) {
        window.Na__DevTests__CaptureCalls.push({ callback: 'Object', payload: payload });
        if (window.Na__DevTests__CaptureNoSelection) {
            Na__Answer({ ok: false, kind: 'object', text: null, message: '[stub] Copy Object for Agents: select a group, component, image or section plane first.' });
            return;
        }
        Na__Answer({ ok: true, kind: 'object', text: Na__OBJECT_TEXT, message: '[stub] 1 object for agents: inserted in the note.' });
    });

})();
