// =============================================================================
// NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - NOTEPAD LINK
//
// FILE       : Na__Noble3dModellingTools__ImageCarousel__NotepadLink__.js
// PURPOSE    : Send to Notepad (the photo file) and Snapshot to Notepad (the
//              view as it is, zoom and marks baked in) into the SketchUp Notepad
// CREATED    : 11-Dec-2026
//
// DESCRIPTION:
// - Adam, 11-Dec-2026: "image viewer -> notebook", then "a pass snapshot to
//   note book feature to takes the current zoom level and any markup elements
//   / dims / anyt otherlays from the image viewer, bakes a image and passes
//   that to the notebook ... If markup elements are applied label the image
//   chip as a Marked Up image".
// - SEND: Ruby reads the photo file and hands it to the Notepad's ImageLink.
//   With marks (0.9.56, contract 4.9) the photo goes baked instead, through
//   CaptureGallery's one bake: "Marked Up: <name>", <stem>__MarkedUp__.png.
// - SNAPSHOT: core.renderView() bakes what is on screen, cropped to the photo
//   and its marks. Marked (any overlay pixel): the caption is "Marked Up:
//   <photo> at <zoom>%", and the Notepad's card reads "Marked Up Image NN".
//   Not marked: no caption, a picture like any paste.
// - A photo read from disk can taint the canvas in SketchUp's dialog; the
//   view is then baked again from the photo's bytes (read_image_data), as
//   Save Image does. This file chains Na__ImageViewer__OnImageData so Save
//   Image's own handler still gets its answers.
// - The PNG goes to Ruby in pieces of 1,000,000 characters
//   (notepad_snapshot_part); Ruby's answer comes back to
//   Na__ImageViewer__OnSentToNotepad({ ok, message, which }).
// =============================================================================

(function() {
    'use strict';

    var NA_PART_CHARS   = 1000000;
    var NA_TIPS         = {
        send    : 'Send to Notepad: this photo into the SketchUp Notepad at its cursor; with marks, the marked-up picture',
        snapshot: 'Snapshot to Notepad: what you see now (zoom, dimensions, marks) baked into a picture in the SketchUp Notepad'
    };
    var na_waitingPath  = null;   // the photo whose bytes Ruby is reading for a Snapshot
    var na_sources      = {};     // path -> an Image of the photo's bytes (never taints)
    var na_serial       = 0;

    function Na__NotepadLink__Core() { return window.Na__ImageViewer__Core || null; }

    function Na__NotepadLink__Stem(path) {
        var name = String(path || '').split(/[\\\/]/).pop();
        return name.replace(/\.[^.]+$/, '');
    }

    // FUNCTION | The Answer, on the Button for a Moment
    function Na__NotepadLink__Show(result) {
        var which = (result && result.which) === 'snapshot' ? 'snapshot' : 'send';
        var btn = document.getElementById(which === 'snapshot' ? 'naImageViewer_btnSnapshotNotepad' : 'naImageViewer_btnSendNotepad');
        if (!btn) return;
        var ok = !!(result && result.ok);
        if (btn.na_labelHtml === undefined) btn.na_labelHtml = btn.innerHTML;      // <-- Its long and short words, put back after
        btn.textContent = ok ? 'Sent' : 'Not sent';
        btn.title       = (result && result.message) || '';
        clearTimeout(btn.na_resetTimer);
        btn.na_resetTimer = setTimeout(function() {
            btn.innerHTML = btn.na_labelHtml;
            btn.title     = NA_TIPS[which];
        }, ok ? 1500 : 4000);
    }

    // FUNCTION | Send to Notepad: Ruby Reads the File
    function Na__NotepadLink__Send() {
        var core = Na__NotepadLink__Core();
        var path = core ? core.getImageKey() : '';
        if (!path) { Na__NotepadLink__Show({ ok: false, which: 'send', message: 'Choose a folder and a photo first.' }); return; }
        var gallery = window.Na__ImageViewer__CaptureGallery;              // <-- Contract 4.9: with marks the baked picture, without them the file
        if (gallery && typeof gallery.bake === 'function') { gallery.bake('notepad', null, { which: 'send' }); return; }
        if (window.sketchup && window.sketchup.send_to_notepad) window.sketchup.send_to_notepad(path);
    }

    // FUNCTION | Snapshot to Notepad: Bake the View and Send It in Pieces
    function Na__NotepadLink__Snapshot(source) {
        var core = Na__NotepadLink__Core();
        var path = core ? core.getImageKey() : '';
        if (!path) { Na__NotepadLink__Show({ ok: false, which: 'snapshot', message: 'Choose a folder and a photo first.' }); return; }
        if (!window.sketchup || typeof window.sketchup.notepad_snapshot_part !== 'function') {
            Na__NotepadLink__Show({ ok: false, which: 'snapshot', message: 'Snapshot to Notepad needs the SketchUp dialog.' });
            return;
        }
        var view = core.renderView(source || na_sources[path] || null);
        if (!view) { Na__NotepadLink__Show({ ok: false, which: 'snapshot', message: 'The photo is not on screen: fit it first.' }); return; }

        var dataUrl = null;
        try {
            dataUrl = view.canvas.toDataURL('image/png');
        } catch (_e) {
            if (source || na_sources[path] || typeof window.sketchup.read_image_data !== 'function') {
                Na__NotepadLink__Show({ ok: false, which: 'snapshot', message: 'Could not draw this photo for a snapshot.' });
                return;
            }
            na_waitingPath = path;                                        // <-- Ruby answers through Na__ImageViewer__OnImageData
            window.sketchup.read_image_data(path);
            return;
        }

        var stem    = Na__NotepadLink__Stem(path);
        var percent = Math.round(view.zoom * 100);
        var caption = view.marked ? 'Marked Up: ' + stem + ' at ' + percent + '%' : '';
        var name    = stem + (view.marked ? '__MarkedUp__' : '__Snapshot__') + '.png';
        var base64  = dataUrl.slice(dataUrl.indexOf(',') + 1);
        var count   = Math.max(1, Math.ceil(base64.length / NA_PART_CHARS));
        var id      = 'SNP_' + Date.now().toString(36) + '_' + (++na_serial);
        for (var i = 0; i < count; i++) {
            window.sketchup.notepad_snapshot_part(JSON.stringify({
                id: id, index: i, count: count, data: base64.slice(i * NA_PART_CHARS, (i + 1) * NA_PART_CHARS),
                name: name, caption: caption, marked: view.marked
            }));
        }
    }

    // FUNCTION | The Photo's Bytes Came Back: Bake Again From Them
    var na_prevOnImageData = window.Na__ImageViewer__OnImageData;
    window.Na__ImageViewer__OnImageData = function(info) {
        if (info && na_waitingPath && info.path === na_waitingPath) {
            var path = na_waitingPath;
            na_waitingPath = null;
            if (info.error || !info.data) {
                Na__NotepadLink__Show({ ok: false, which: 'snapshot', message: 'Could not read this photo: ' + (info.error || 'no data') });
                return;
            }
            var img = new Image();
            img.onload  = function() { na_sources[path] = img; Na__NotepadLink__Snapshot(img); };
            img.onerror = function() { Na__NotepadLink__Show({ ok: false, which: 'snapshot', message: 'Could not read this photo.' }); };
            img.src = info.data;
            return;
        }
        if (typeof na_prevOnImageData === 'function') na_prevOnImageData(info);   // <-- Save Image's own answers
    };

    window.Na__ImageViewer__OnSentToNotepad   = Na__NotepadLink__Show;
    window.Na__ImageViewer__SnapshotToNotepad = function() { Na__NotepadLink__Snapshot(null); };   // <-- Ruby, for the Notepad's Fetch Snapshot
    window.Na__ImageViewer__NotepadLink     = { send: Na__NotepadLink__Send, snapshot: Na__NotepadLink__Snapshot, show: Na__NotepadLink__Show };

    function Na__NotepadLink__Wire() {
        var send = document.getElementById('naImageViewer_btnSendNotepad');
        var snap = document.getElementById('naImageViewer_btnSnapshotNotepad');
        if (send) send.addEventListener('click', function() { Na__NotepadLink__Send(); });
        if (snap) snap.addEventListener('click', function() { Na__NotepadLink__Snapshot(null); });
    }

    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', Na__NotepadLink__Wire);
    else Na__NotepadLink__Wire();
})();
