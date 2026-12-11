// =============================================================================
// NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - VIEWPORT CAPTURE GALLERY
//
// FILE       : Na__Noble3dModellingTools__ImageCarousel__CaptureGallery__.js
// PURPOSE    : The page's side of viewport captures: the Capture tile, the
//              Captures gallery's list, Send to Notepad and Delete
// CREATED    : 11-Dec-2026
//
// DESCRIPTION:
// - Adam, 11-Dec-2026: "a quick way to capture a image from the sketchup
//   viewport, it appears in the new canvas and allows for marking up, then
//   when ready that image can be baked and passed to the notepad whilst still
//   remaining editable in the image viewer unless delete."
// - A capture is an image like any other (contract 4.1): in Captures mode the
//   Core's list IS the captures, and every tool keys a capture's work by its
//   cache path. Nothing here draws or marks.
// - CAPTURE: the tile calls Ruby's capture_viewport. Ruby answers with the
//   list (Na__ImageViewer__OnCapturesListed, 'taken' and 'open' set); the new
//   capture opens in Captures with Markup on and the pen chosen.
// - THE LIST comes from Ruby when the dialog is ready, after a capture, after a
//   delete, and after an undo or redo in SketchUp that changed the captures. A
//   capture the model no longer holds (an undone capture) is forgotten.
// - SEND TO NOTEPAD: the whole capture at its own size with every overlay
//   (core.renderExport, the Save Image route), in pieces through
//   notepad_snapshot_part with which 'capture'. Marked: name
//   CAP_<8 hex>__MarkedUp__.png, caption "Marked Up: Viewport Capture NN"
//   (contract 4.6). Not marked: CAP_<8 hex>__ViewportCapture__.png, caption
//   "Viewport Capture NN". A canvas the file tainted is baked again from the
//   capture's bytes (read_image_data). The capture stays here, still editable.
// - DELETE: Ruby asks, deletes in one undo step and answers
//   Na__ImageViewer__OnCaptureDeleted; the page forgets the capture only on
//   ok (board post 7).
// - In Captures mode the capture's Send and Delete show, the photo's Send
//   and Save Image hide (a capture's home is the model, not a folder).
// - CAPTURE NEW (0.9.57, Adam 11-Dec-2026): the bottom bar's Capture New
//   button, between its own two dividers in both galleries, does exactly what
//   the tile does (capture_viewport). A divider whose group has nothing
//   showing is hidden, so none doubles up or dangles.
// - BAKE (0.9.56, contract 4.8): the card menu's Copy Image and Save As bake
//   the picture on show (a capture or a photo) the same way, and send it in
//   pieces through image_baked_part with its action ('clipboard' | 'saveas').
//   Every answer, the page's own included, reaches
//   window.Na__ImageViewer__OnImageBaked.
// - INTO THE NOTEPAD WITH THE MARKS (contract 4.9, Adam: "Fetch in notpad
//   should always fetch with markups if any"): the same bake serves a photo's
//   Send (which 'send') and the Notepad's Fetch (which 'fetch',
//   window.Na__ImageViewer__FetchToNotepad, asked by Ruby's RequestFetch). A
//   photo with marks goes baked, "Marked Up: <name>", <stem>__MarkedUp__.png;
//   a photo without marks goes as the file itself (send_to_notepad), as before.
//   A capture always goes baked, so it keeps its "Viewport Capture NN" caption.
// =============================================================================

(function() {
    'use strict';

    // -------------------------------------------------------------------------
    // REGION | Module State
    // -------------------------------------------------------------------------

    var NA_PART_CHARS   = 1000000;                 // <-- As the Snapshot's pieces
    var NA_BUSY_MS      = 180000;                  // <-- A first antialiased capture can take over 100 s
    var NA_HEX          = /CAP_([0-9a-f]{8})__ViewportCapture__/i;
    var na_busy         = false;
    var na_busyTimer    = null;
    var na_from         = 'tile';                  // <-- 'tile' or 'bar': the control a capture was asked from, for its failure note
    var na_waiting      = null;                    // <-- { path, action }: the picture whose bytes Ruby is reading for a bake
    var na_sources      = {};                      // <-- path -> an Image of its bytes (never taints)
    var na_serial       = 0;
    var na_lastListed   = null;                    // <-- For the tests: what Ruby sent last
    var NA_LABEL        = { notepad: 'Send to Notepad', clipboard: 'Copy Image', saveas: 'Save As', clip: 'Clip' };
    var NA_CLIP_BUSY_MS = 60000;                   // <-- Clip: the button reads Clipping until Ruby's list answers
    var NA_CLIP_LIMITS  = { max_bytes: 12000000, max_edge: 4096 };   // <-- Until Ruby's list says (the store's config)
    var NA_JPEG_STEPS   = [0.92, 0.85, 0.75];      // <-- A clip too big as PNG goes as JPEG, finest first
    var na_clipBusy     = false;
    var na_clipTimer    = null;
    var na_lastClip     = null;                    // <-- For the tests: the last clip's geometry and format

    function Na__CaptureGallery__Core() { return window.Na__ImageViewer__Core || null; }
    function Na__CaptureGallery__El(id) { return document.getElementById(id); }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Buttons: Show, Hide, Flash an Answer
    // -------------------------------------------------------------------------

    // FUNCTION | Show the Buttons That Fit the Open Gallery
    function Na__CaptureGallery__Sync() {
        var core   = Na__CaptureGallery__Core();
        var inCaps = !!core && core.getGallery() === 'captures';
        var has    = inCaps && !!core.getImageKey();
        var send   = Na__CaptureGallery__El('naImageViewer_btnSendCapture');
        var del    = Na__CaptureGallery__El('naImageViewer_btnDeleteCapture');
        if (send) { send.hidden = !inCaps; send.disabled = !has; }
        if (del)  { del.hidden  = !inCaps; del.disabled  = !has; }
        ['naImageViewer_btnSendNotepad', 'naImageViewer_btnSaveImage'].forEach(function(id) {
            var btn = Na__CaptureGallery__El(id);
            if (btn) btn.hidden = inCaps;
        });
        var clip = Na__CaptureGallery__El('naImageViewer_btnClip');      // <-- Clip: Photos only (contract 4.10)
        if (clip) { clip.hidden = inCaps; clip.disabled = inCaps || !(core && core.getImageKey()); }
        var bar = document.querySelector('.naImageViewer__StatusBar');   // <-- With Clip showing the bar needs more room: its own short words and spacing (Styles.css)
        if (bar) bar.classList.toggle('naImageViewer__StatusBar--clip', !!clip && !clip.hidden);
        Na__CaptureGallery__SyncDividers();
    }

    // HELPER FUNCTION | A Bar Divider Shows Only With Something Showing on Both Sides
    // A side runs to the next divider (or the bar's end, or the status text).
    function Na__CaptureGallery__SyncDividers() {
        var dividers = document.querySelectorAll('[data-na-status-divider]');
        Array.prototype.forEach.call(dividers, function(div) {
            div.hidden = !(Na__CaptureGallery__SideShows(div, 'previousElementSibling') && Na__CaptureGallery__SideShows(div, 'nextElementSibling'));
        });
    }

    function Na__CaptureGallery__SideShows(from, step) {
        for (var el = from[step]; el; el = el[step]) {
            if (el.hasAttribute('data-na-status-divider')) return false;
            if (el.tagName === 'BUTTON') { if (!el.hidden) return true; continue; }
            return false;                                                  // <-- The status text: the end of the buttons
        }
        return false;
    }

    // FUNCTION | A Short Answer on a Button, Then Its Own Words Back
    function Na__CaptureGallery__Flash(btn, text, ok, message) {
        if (!btn) return;
        if (btn.na_labelHtml === undefined) { btn.na_labelHtml = btn.innerHTML; btn.na_tip = btn.title; }
        btn.textContent = text;
        btn.title       = message || '';
        clearTimeout(btn.na_resetTimer);
        btn.na_resetTimer = setTimeout(function() {
            btn.innerHTML = btn.na_labelHtml;
            btn.title     = btn.na_tip;
        }, ok ? 1500 : 4000);
    }

    // FUNCTION | The Capture Tile Busy (or Not)
    function Na__CaptureGallery__SetBusy(busy) {
        na_busy = !!busy;
        clearTimeout(na_busyTimer);
        var tile  = Na__CaptureGallery__El('naImageViewer_btnCapture');
        var label = tile ? tile.querySelector('.naImageViewer__TileLabel') : null;
        if (tile) {
            tile.classList.toggle('naImageViewer__Tile--busy', na_busy);
            tile.setAttribute('aria-busy', na_busy ? 'true' : 'false');
        }
        if (label) label.textContent = na_busy ? 'Capturing' : 'Capture';
        var bar = Na__CaptureGallery__El('naImageViewer_btnCaptureNew');
        if (bar) {
            bar.classList.toggle('naImageViewer__Btn--busy', na_busy);
            bar.setAttribute('aria-busy', na_busy ? 'true' : 'false');
        }
        if (na_busy) na_busyTimer = setTimeout(function() { Na__CaptureGallery__SetBusy(false); }, NA_BUSY_MS);
    }

    // FUNCTION | The Clip Button Busy (or Not): Clipping Until Ruby Answers
    function Na__CaptureGallery__SetClipBusy(busy) {
        na_clipBusy = !!busy;
        clearTimeout(na_clipTimer);
        var btn = Na__CaptureGallery__El('naImageViewer_btnClip');
        if (btn) {
            if (btn.na_labelHtml === undefined) { btn.na_labelHtml = btn.innerHTML; btn.na_tip = btn.title; }
            clearTimeout(btn.na_resetTimer);
            btn.classList.toggle('naImageViewer__Btn--busy', na_clipBusy);
            btn.setAttribute('aria-busy', na_clipBusy ? 'true' : 'false');
            if (na_clipBusy) btn.textContent = 'Clipping';
            else { btn.innerHTML = btn.na_labelHtml; btn.title = btn.na_tip; }
        }
        if (na_clipBusy) na_clipTimer = setTimeout(function() { Na__CaptureGallery__SetClipBusy(false); }, NA_CLIP_BUSY_MS);
    }

    // FUNCTION | A Clip's Answer: on the Clip Button, and the Foot Line When It Failed
    function Na__CaptureGallery__ClipAnswer(result) {
        Na__CaptureGallery__SetClipBusy(false);
        if (result && result.ok) return;                                   // <-- Success shows itself: the clip opens with the pen
        var message = (result && result.message) || 'Not clipped.';
        Na__CaptureGallery__Flash(Na__CaptureGallery__El('naImageViewer_btnClip'), 'Failed', false, message);
        var menu = window.Na__ImageViewer__CardMenu;
        if (menu && typeof menu.toast === 'function') menu.toast(message, true);
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Capture and the List
    // -------------------------------------------------------------------------

    // FUNCTION | The Capture Tile and Capture New: Ask Ruby for the SketchUp View
    // @param from 'bar' (Capture New) or anything else (the tile): which control hears a failure
    function Na__CaptureGallery__Capture(from) {
        if (na_busy) return false;
        na_from = from === 'bar' ? 'bar' : 'tile';
        if (!window.sketchup || typeof window.sketchup.capture_viewport !== 'function') {
            Na__CaptureGallery__Flash(Na__CaptureGallery__Answerer(), 'Not here', false, 'Capture needs the SketchUp dialog.');
            return false;
        }
        Na__CaptureGallery__SetBusy(true);
        window.sketchup.capture_viewport();
        return true;
    }

    // HELPER FUNCTION | Where a Capture's Failure Shows: Capture New, or the Tile's Label
    function Na__CaptureGallery__Answerer() {
        if (na_from === 'bar') return Na__CaptureGallery__El('naImageViewer_btnCaptureNew');
        var tile = Na__CaptureGallery__El('naImageViewer_btnCapture');
        return tile ? tile.querySelector('.naImageViewer__TileLabel') : null;
    }

    // FUNCTION | Ruby's List of the Model's Captures
    // { captures: [{ path, key, caption, number, width, height }], select, open, taken }
    function Na__CaptureGallery__OnListed(data) {
        var core = Na__CaptureGallery__Core();
        if (!core || !data) return;
        na_lastListed = data;
        var list = [], captions = {};
        (Array.isArray(data.captures) ? data.captures : []).forEach(function(c) {
            if (!c || !c.path) return;
            list.push(String(c.path));
            captions[c.path] = String(c.caption || '');
        });

        // A capture the model no longer holds (an undone capture, another model): forgotten
        core.getGalleryImages('captures').forEach(function(p) {
            if (list.indexOf(p) < 0) { delete na_sources[p]; core.forgetImage(p); }
        });

        var select = typeof data.select === 'string' && list.indexOf(data.select) >= 0 ? data.select : undefined;
        core.setGalleryImages('captures', list, { captions: captions, select: select });

        if (data.limits && data.limits.max_bytes > 0 && data.limits.max_edge > 0) {
            NA_CLIP_LIMITS = { max_bytes: Number(data.limits.max_bytes), max_edge: Number(data.limits.max_edge) };
        }
        if (data.taken && data.taken.kind === 'clip') {                    // <-- A clip's answer: the Clip button, never the Capture tile
            Na__CaptureGallery__ClipAnswer(data.taken);
        } else if (data.taken) {
            Na__CaptureGallery__SetBusy(false);
            if (!data.taken.ok) Na__CaptureGallery__Flash(Na__CaptureGallery__Answerer(), 'Failed', false, data.taken.message);
            na_from = 'tile';                                              // <-- A capture from SketchUp's command speaks on the tile
        }
        if (data.open && select) {
            var markup = window.Na__ImageViewer__Markup;
            if (markup && typeof markup.open === 'function') {
                try { markup.open('pen'); } catch (_e) { /* the capture still shows */ }
            }
        }
        Na__CaptureGallery__Sync();
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Send to Notepad (the Whole Capture, Every Mark Baked In)
    // -------------------------------------------------------------------------

    function Na__CaptureGallery__ShowSent(result) {
        Na__CaptureGallery__Flash(Na__CaptureGallery__El('naImageViewer_btnSendCapture'), result && result.ok ? 'Sent' : 'Not sent',
            !!(result && result.ok), (result && result.message) || '');
    }

    // FUNCTION | Whether Anything Is Drawn on the Capture (Any Overlay Pixel)
    function Na__CaptureGallery__Marked(core, source) {
        try {
            var view = core.renderView(source || null);
            return view ? !!view.marked : false;
        } catch (_e) { return false; }
    }

    // FUNCTION | A Bake's Answer: the Capture's Send Button, the Photo's, the Fetch's, or the Card Menu's
    function Na__CaptureGallery__Report(action, result, which) {
        var answer = {}, k;
        for (k in result) if (Object.prototype.hasOwnProperty.call(result, k)) answer[k] = result[k];
        if (action === 'notepad') {
            if (!which || which === 'capture') { Na__CaptureGallery__ShowSent(result); return; }
            answer.which = which;                                         // <-- The photo's button, or the Fetch's line
            if (typeof window.Na__ImageViewer__OnSentToNotepad === 'function') window.Na__ImageViewer__OnSentToNotepad(answer);
            return;
        }
        if (action === 'clip') { Na__CaptureGallery__ClipAnswer(answer); return; }
        answer.action = action;
        if (typeof window.Na__ImageViewer__OnImageBaked === 'function') window.Na__ImageViewer__OnImageBaked(answer);
    }

    // FUNCTION | Bake the Picture on Show With Every Mark, and Send It in Pieces
    // @param action 'notepad' (into the Notepad), 'clipboard' (Copy Image) or
    //               'saveas' (Save As)
    // @param opts   { which }: for 'notepad', 'capture' (the capture's Send,
    //               the default), 'send' (a photo's Send) or 'fetch' (the
    //               Notepad's Fetch); 'send' and 'fetch' take a photo too
    // @return {object|null} what was sent ({ name, caption, marked, pieces, action, which }), for the tests
    function Na__CaptureGallery__Bake(action, source, opts) {
        action = action === 'clipboard' || action === 'saveas' || action === 'clip' ? action : 'notepad';
        var which  = action === 'notepad' ? ((opts && opts.which) || 'capture') : null;
        var core   = Na__CaptureGallery__Core();
        var inCaps = !!core && core.getGallery() === 'captures';
        if (action === 'clip') return Na__CaptureGallery__ClipBake(core, inCaps, source);
        var path   = core && (inCaps || which !== 'capture') ? core.getImageKey() : '';
        var noun   = inCaps ? 'capture' : 'picture';
        if (!path) {
            Na__CaptureGallery__Report(action, { ok: false, message: which === 'capture' ? 'Open a capture first.' : 'Open a picture first.' }, which);
            return null;
        }
        var fn = action === 'notepad' ? 'notepad_snapshot_part' : 'image_baked_part';
        if (!window.sketchup || typeof window.sketchup[fn] !== 'function') {
            Na__CaptureGallery__Report(action, { ok: false, message: NA_LABEL[action] + ' needs the SketchUp dialog.' }, which);
            return null;
        }
        var src    = source || na_sources[path] || null;
        var marked = Na__CaptureGallery__Marked(core, src);
        if (action === 'notepad' && !inCaps && !marked) {                 // <-- A photo with no marks: the file itself, as before
            if (typeof window.sketchup.send_to_notepad === 'function') window.sketchup.send_to_notepad(path);
            return { file: path, marked: false, action: action, which: which };
        }
        var canvas = core.renderExport(src);
        if (!canvas) { Na__CaptureGallery__Report(action, { ok: false, message: 'The ' + noun + ' has not loaded yet.' }, which); return null; }

        var dataUrl = null;
        try {
            dataUrl = canvas.toDataURL('image/png');
        } catch (_e) {
            if (src || typeof window.sketchup.read_image_data !== 'function') {
                Na__CaptureGallery__Report(action, { ok: false, message: 'Could not draw this ' + noun + ' to ' + (action === 'notepad' ? 'send' : 'bake') + ' it.' }, which);
                return null;
            }
            na_waiting = { path: path, action: action, capture: inCaps, which: which };   // <-- Ruby answers through Na__ImageViewer__OnImageData
            window.sketchup.read_image_data(path);
            return null;
        }

        var hex     = inCaps ? (NA_HEX.exec(path) || [])[1] : null;
        var caption = core.getImageCaption(path);
        var stem    = hex ? 'CAP_' + hex.toLowerCase() : String(path).split('/').pop().replace(/\.[^.]+$/, '');
        var name    = stem + (marked ? '__MarkedUp__' : (hex ? '__ViewportCapture__' : '')) + '.png';
        var text    = marked ? 'Marked Up: ' + caption : caption;
        var base64  = dataUrl.slice(dataUrl.indexOf(',') + 1);
        var count   = Math.max(1, Math.ceil(base64.length / NA_PART_CHARS));
        var id      = (action === 'notepad' ? 'CAPSEND_' : 'BAKE_') + Date.now().toString(36) + '_' + (++na_serial);
        for (var i = 0; i < count; i++) {
            var piece = { id: id, index: i, count: count, data: base64.slice(i * NA_PART_CHARS, (i + 1) * NA_PART_CHARS), name: name, caption: text, marked: marked };
            if (action === 'notepad') piece.which = which;
            else piece.action = action;
            window.sketchup[fn](JSON.stringify(piece));
        }
        return { name: name, caption: text, marked: marked, pieces: count, action: action, which: which };
    }

    // FUNCTION | Clip: the Part of the Photo on Screen, Sent as the Next Capture
    // Contract 4.10 (Adam, 11-Dec-2026): "whatever your zoomed in on here is
    // cropped and passed as a image to the new markup tab, then navigate the
    // menu to it". Photos only. The photo's own pixels, turned as on screen,
    // with its marks (Core.renderClip); PNG, or JPEG when PNG is past the
    // store's limit. Ruby keeps it and answers with the list: Captures, the
    // clip selected, Markup open with the pen.
    function Na__CaptureGallery__ClipBake(core, inCaps, source) {
        var path = core && !inCaps ? core.getImageKey() : '';
        if (!path) {
            Na__CaptureGallery__ClipAnswer({ ok: false, message: inCaps ? 'Clip takes a photo: open one in Photos.' : 'Open a photo first.' });
            return null;
        }
        if (!window.sketchup || typeof window.sketchup.capture_clip_part !== 'function') {
            Na__CaptureGallery__ClipAnswer({ ok: false, message: 'Clip needs the SketchUp dialog.' });
            return null;
        }
        var limits = NA_CLIP_LIMITS;
        var view   = typeof core.renderClip === 'function' ? core.renderClip(source || null, limits.max_edge) : null;
        if (!view) {
            Na__CaptureGallery__ClipAnswer({ ok: false, message: core.getImageSize().w ? 'None of the photo is on screen to clip.' : 'The photo has not loaded yet.' });
            return null;
        }

        var dataUrl = null, format = 'png';
        try {
            dataUrl = view.canvas.toDataURL('image/png');
        } catch (_e) {
            if (source || typeof window.sketchup.read_image_data !== 'function') {
                Na__CaptureGallery__ClipAnswer({ ok: false, message: 'Could not draw this photo to clip it.' });
                return null;
            }
            na_waiting = { path: path, action: 'clip', capture: false, which: null };   // <-- Ruby answers through Na__ImageViewer__OnImageData
            window.sketchup.read_image_data(path);
            return null;
        }
        for (var q = 0; Na__CaptureGallery__Bytes(dataUrl) > limits.max_bytes && q < NA_JPEG_STEPS.length; q++) {
            dataUrl = view.canvas.toDataURL('image/jpeg', NA_JPEG_STEPS[q]);
            format  = 'jpg';
        }
        na_lastClip = { path: path, w: view.canvas.width, h: view.canvas.height, scale: view.scale, from: view.from, format: format, bytes: Na__CaptureGallery__Bytes(dataUrl) };
        if (na_lastClip.bytes > limits.max_bytes) {
            Na__CaptureGallery__ClipAnswer({ ok: false, message: 'The clip is too big to keep (' + (na_lastClip.bytes / 1e6).toFixed(1) + ' MB): zoom in a little and Clip again.' });
            return null;
        }

        var base64 = dataUrl.slice(dataUrl.indexOf(',') + 1);
        var count  = Math.max(1, Math.ceil(base64.length / NA_PART_CHARS));
        var id     = 'CLIP_' + Date.now().toString(36) + '_' + (++na_serial);
        for (var i = 0; i < count; i++) {
            window.sketchup.capture_clip_part(JSON.stringify({ id: id, index: i, count: count, data: base64.slice(i * NA_PART_CHARS, (i + 1) * NA_PART_CHARS), source: path, format: format }));
        }
        return { action: 'clip', path: path, pieces: count, format: format, width: na_lastClip.w, height: na_lastClip.h };
    }

    // HELPER FUNCTION | The Bytes a Data URL Holds
    function Na__CaptureGallery__Bytes(dataUrl) {
        var b64 = String(dataUrl).slice(String(dataUrl).indexOf(',') + 1);
        var pad = b64.slice(-2) === '==' ? 2 : (b64.slice(-1) === '=' ? 1 : 0);
        return Math.floor(b64.length * 3 / 4) - pad;
    }

    // FUNCTION | The Clip Button and the Card Menu's Clip View to Captures
    function Na__CaptureGallery__Clip() {
        if (na_clipBusy) return null;
        Na__CaptureGallery__SetClipBusy(true);                             // <-- Busy from the press: every way out either waits on Ruby (still busy) or answers (ClipAnswer frees it)
        return Na__CaptureGallery__Bake('clip', null);
    }

    // FUNCTION | The Picture's Bytes Came Back: Bake Again From Them
    var na_prevOnImageData = window.Na__ImageViewer__OnImageData;
    window.Na__ImageViewer__OnImageData = function(info) {
        if (info && na_waiting && info.path === na_waiting.path) {
            var job = na_waiting;
            na_waiting = null;
            var noun = job.capture ? 'capture' : 'picture';
            if (info.error || !info.data) {
                Na__CaptureGallery__Report(job.action, { ok: false, message: 'Could not read this ' + noun + ': ' + (info.error || 'no data') }, job.which);
                return;
            }
            var img = new Image();
            img.onload  = function() {
                if (job.capture) na_sources[job.path] = img;              // <-- A capture's untainted copy is kept; a photo's is not
                var core = Na__CaptureGallery__Core();
                if (core && core.getImageKey() === job.path) Na__CaptureGallery__Bake(job.action, img, { which: job.which });
                else Na__CaptureGallery__Report(job.action, { ok: false, message: (job.action === 'notepad' ? 'Send' : NA_LABEL[job.action]) + ' stopped: another picture is showing.' }, job.which);
            };
            img.onerror = function() { Na__CaptureGallery__Report(job.action, { ok: false, message: 'Could not read this ' + noun + '.' }, job.which); };
            img.src = info.data;
            return;
        }
        if (typeof na_prevOnImageData === 'function') na_prevOnImageData(info);   // <-- The Snapshot's and Save Image's own answers
    };

    // FUNCTION | Ruby's Answer to a Send: the Capture's Button Hears 'capture'
    var na_prevOnSent = window.Na__ImageViewer__OnSentToNotepad;
    window.Na__ImageViewer__OnSentToNotepad = function(result) {
        if (result && result.which === 'capture') { Na__CaptureGallery__ShowSent(result); return; }
        if (result && result.which === 'fetch') {                         // <-- The Notepad's Fetch: a line at the foot, no button
            var menu = window.Na__ImageViewer__CardMenu;
            if (menu && typeof menu.toast === 'function') menu.toast(result.message || (result.ok ? 'Sent to the Notepad.' : 'Not sent.'), !result.ok);
            return;
        }
        if (typeof na_prevOnSent === 'function') na_prevOnSent(result);
    };

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Delete (Ruby Asks; the Page Forgets Only on Ok)
    // -------------------------------------------------------------------------

    function Na__CaptureGallery__Delete() {
        var core = Na__CaptureGallery__Core();
        var path = core && core.getGallery() === 'captures' ? core.getImageKey() : '';
        if (!path) return false;
        if (!window.sketchup || typeof window.sketchup.capture_delete !== 'function') {
            Na__CaptureGallery__Flash(Na__CaptureGallery__El('naImageViewer_btnDeleteCapture'), 'Not here', false, 'Delete needs the SketchUp dialog.');
            return false;
        }
        try { core.persistNow(); } catch (_e) { /* the delete goes ahead */ }   // <-- What is held reaches Ruby first, so an undo brings it back
        window.sketchup.capture_delete(path);
        return true;
    }

    // Ruby's answer: { ok, path, key, caption, message, cancelled }
    function Na__CaptureGallery__OnDeleted(result) {
        var core = Na__CaptureGallery__Core();
        if (!core || !result) return;
        if (result.ok) {
            delete na_sources[result.path];
            core.forgetImage(String(result.path || ''));
        } else if (!result.cancelled) {
            Na__CaptureGallery__Flash(Na__CaptureGallery__El('naImageViewer_btnDeleteCapture'), 'Not deleted', false, result.message);
        }
        Na__CaptureGallery__Sync();
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Wiring
    // -------------------------------------------------------------------------

    window.Na__ImageViewer__OnCapturesListed = Na__CaptureGallery__OnListed;
    window.Na__ImageViewer__OnCaptureDeleted = Na__CaptureGallery__OnDeleted;
    window.Na__ImageViewer__FetchToNotepad   = function() { return Na__CaptureGallery__Bake('notepad', null, { which: 'fetch' }); };   // <-- Ruby's RequestFetch (contract 4.9)
    window.Na__ImageViewer__CaptureGallery   = {
        capture : Na__CaptureGallery__Capture,
        send    : function(source) { return Na__CaptureGallery__Bake('notepad', source); },
        clip    : Na__CaptureGallery__Clip,
        bake    : Na__CaptureGallery__Bake,
        remove  : Na__CaptureGallery__Delete,
        sync    : Na__CaptureGallery__Sync,
        syncDividers : Na__CaptureGallery__SyncDividers,
        inspect : function() { return { busy: na_busy, waiting: na_waiting ? na_waiting.path : null, waitingAction: na_waiting ? na_waiting.action : null, lastListed: na_lastListed,
                                        clipBusy: na_clipBusy, lastClip: na_lastClip, clipLimits: NA_CLIP_LIMITS }; }
    };

    function Na__CaptureGallery__Wire() {
        var core = Na__CaptureGallery__Core();
        var tile = Na__CaptureGallery__El('naImageViewer_btnCapture');
        var send = Na__CaptureGallery__El('naImageViewer_btnSendCapture');
        var del  = Na__CaptureGallery__El('naImageViewer_btnDeleteCapture');
        var fresh = Na__CaptureGallery__El('naImageViewer_btnCaptureNew');
        if (tile) tile.addEventListener('click', function() { Na__CaptureGallery__Capture('tile'); });
        if (fresh) fresh.addEventListener('click', function() { Na__CaptureGallery__Capture('bar'); });
        if (send) send.addEventListener('click', function() { Na__CaptureGallery__Bake('notepad', null); });
        if (del)  del.addEventListener('click',  function() { Na__CaptureGallery__Delete(); });
        var clip = Na__CaptureGallery__El('naImageViewer_btnClip');
        if (clip) clip.addEventListener('click', function() { Na__CaptureGallery__Clip(); });
        if (core) {
            core.onGalleryChanged(Na__CaptureGallery__Sync);
            core.onImageChanged(Na__CaptureGallery__Sync);
            core.onImageForgotten(function(key) { delete na_sources[key]; if (na_waiting && na_waiting.path === key) na_waiting = null; });
        }
        Na__CaptureGallery__Sync();
    }

    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', Na__CaptureGallery__Wire);
    else Na__CaptureGallery__Wire();

    // endregion ---------------------------------------------------------------
})();
