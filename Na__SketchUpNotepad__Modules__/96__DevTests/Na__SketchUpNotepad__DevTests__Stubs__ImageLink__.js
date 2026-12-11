// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - STUBS - IMAGE LINK
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__Stubs__ImageLink__.js
// PURPOSE    : Stands in for Ruby's side of IMAGE LINK (1.0.5) in a browser
// CREATED    : 11-Dec-2026
//
// DESCRIPTION:
// - Loaded only with ?devtest=1 (Boot's DevTestScripts), never in SketchUp.
// - Na__Notepad__ImageLink__Fetch: with window.Na__DevTests__ViewerPicture set
//   ({ name, base64 }), sends it back in two pieces as Ruby does for the Image
//   Viewer's picture; with nothing set, answers on the status line as Ruby
//   does when the viewer shows nothing.
// - Na__Notepad__ImageLink__FetchSnapshot: the same, with the picture's
//   caption ({ caption }: "Marked Up: ..." for a view with marks).
//
// =============================================================================

(function () {
    'use strict';

    window.sketchup = window.sketchup || {};

    function Na__Stub__Fetch(snapshot) {
        const picture = window.Na__DevTests__ViewerPicture;
        const NS      = window.Na__Notepad || {};
        if (!picture || !picture.base64) {
            if (NS.Status && typeof NS.Status.show === 'function') NS.Status.show('Open the Image Viewer on a picture first, then Fetch Image.', { kind : 'error' });
            return;
        }
        const data = String(picture.base64);
        const half = Math.ceil(data.length / 2);
        const id   = 'LNK_stub_' + Date.now();
        [data.slice(0, half), data.slice(half)].forEach(function (piece, index) {
            NS.ImageLink.receivePart({ requestId : id, index : index, count : 2, data : piece, name : picture.name || 'Viewer.png', caption : snapshot === true ? String(picture.caption || '') : '', place : 'caret', source : 'Image Viewer' });
        });
    }

    const stub = window.Na__NotepadStub;
    const fetchFile = function () { Na__Stub__Fetch(false); };
    const fetchSnap = function () { Na__Stub__Fetch(true); };
    if (stub && typeof stub.on === 'function') {                                    // <-- CORE's: logs the call
        stub.on('Na__Notepad__ImageLink__Fetch', fetchFile);
        stub.on('Na__Notepad__ImageLink__FetchSnapshot', fetchSnap);
    } else {
        if (typeof window.sketchup.Na__Notepad__ImageLink__Fetch !== 'function') window.sketchup.Na__Notepad__ImageLink__Fetch = fetchFile;
        if (typeof window.sketchup.Na__Notepad__ImageLink__FetchSnapshot !== 'function') window.sketchup.Na__Notepad__ImageLink__FetchSnapshot = fetchSnap;
    }
})();
