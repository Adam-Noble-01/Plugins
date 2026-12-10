// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TEST STUBS - VIEW AND SHARE
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__Stubs__ViewAndShare__.js
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : Fakes SHARE's two Ruby callbacks so the page runs in a plain
//              browser (headless Edge, the browser pane) without SketchUp.
//
// DESCRIPTION:
// - Adds Na__Notepad__Share__CopyAll and Na__Notepad__Share__BakePdf to
//   window.sketchup only when they are missing (never in SketchUp itself).
// - Records every payload in window.Na__DevTests__ShareCalls for checks, and
//   answers through Na__Notepad.Share.onStatus as Ruby would.
//
// =============================================================================

(function () {
    'use strict';

    window.sketchup             = window.sketchup || {};
    window.Na__DevTests__ShareCalls = window.Na__DevTests__ShareCalls || [];

    // FUNCTION | Answer as Ruby Would
    // ------------------------------------------------------------
    function Na__Answer(status) {
        setTimeout(function () {
            const share = window.Na__Notepad && window.Na__Notepad.Share;
            if (share && typeof share.onStatus === 'function') share.onStatus(status);
        }, 150);
    }
    // ---------------------------------------------------------------

    if (typeof window.sketchup.Na__Notepad__Share__CopyAll !== 'function') {
        window.sketchup.Na__Notepad__Share__CopyAll = function (json) {
            const payload = JSON.parse(json);
            window.Na__DevTests__ShareCalls.push({ callback: 'CopyAll', payload: payload });
            Na__Answer({ action: 'copyAll', busy: false, kind: 'info',
                         message: '[stub] Copied ' + payload.images.length + ' image(s) then the text: press Win+V to paste them in order.' });
        };
    }

    if (typeof window.sketchup.Na__Notepad__Share__BakePdf !== 'function') {
        window.sketchup.Na__Notepad__Share__BakePdf = function (json) {
            const payload = JSON.parse(json);
            window.Na__DevTests__ShareCalls.push({ callback: 'BakePdf', payload: payload });
            Na__Answer({ action: 'pdf', busy: false, kind: 'info',
                         path: 'C:\\Stub\\20261210-091522__StubModel__NotepadBake__.pdf',
                         message: '[stub] PDF baked; path copied: C:\\Stub\\20261210-091522__StubModel__NotepadBake__.pdf' });
        };
    }

})();
