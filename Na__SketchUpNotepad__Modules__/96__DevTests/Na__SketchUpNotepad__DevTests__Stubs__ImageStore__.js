// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TEST STUBS - IMAGE STORE
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__Stubs__ImageStore__.js
// NAMESPACE  : window.sketchup (stand-in callbacks), window.Na__ImageStoreStub
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : Fakes the image store's Ruby callbacks so the page runs in a
//              plain browser (headless Edge, the browser pane) without SketchUp
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - LOADED ONLY WITH ?devtest=1, straight after CORE's stub bridge.
// - Holds pictures in memory as data: URLs (a real file:/// cache needs Ruby).
//   Two drawn pictures to start: IMG_8b2d4e10, which CORE's sample note names,
//   and IMG_1f00a7c3, which it does not (so "not in note" and Remove Unused
//   have something to show).
// - Answers as Ruby does, a turn later: receiveManifest after the page says it
//   is ready, onStored once every piece of a picture has arrived, onCopied,
//   onRemoved, onAdopted. Every call is in Na__ImageStoreStub.calls.
//
// =============================================================================

(function () {
    'use strict';

    const stub = window.Na__NotepadStub;
    if (!stub) { console.warn('[Na Notepad Stub] ImageStore stub needs the stub bridge first.'); return; }

// -----------------------------------------------------------------------------
// REGION | State and Sample Pictures
// -----------------------------------------------------------------------------

    const Na__ImgStub__State = {
        Images  : [],
        Uploads : new Map(),
        Calls   : [],
        Seq     : 0
    };

    // HELPER FUNCTION | Draw a Sample Picture (Noble Navy Linework on White)
    // ------------------------------------------------------------
    function Na__ImgStub__Draw(width, height, label, gable) {
        const canvas = document.createElement('canvas');
        canvas.width  = width;
        canvas.height = height;
        const ctx = canvas.getContext('2d');
        ctx.fillStyle = '#ffffff';
        ctx.fillRect(0, 0, width, height);
        ctx.strokeStyle = '#172b3a';
        ctx.lineWidth   = 3;
        ctx.strokeRect(1.5, 1.5, width - 3, height - 3);
        ctx.beginPath();
        if (gable) {
            ctx.moveTo(width * 0.2, height * 0.85); ctx.lineTo(width * 0.2, height * 0.45);
            ctx.lineTo(width * 0.5, height * 0.18); ctx.lineTo(width * 0.8, height * 0.45);
            ctx.lineTo(width * 0.8, height * 0.85); ctx.closePath();
        } else {
            ctx.arc(width / 2, height / 2, Math.min(width, height) * 0.3, 0, Math.PI * 2);
        }
        ctx.stroke();
        ctx.fillStyle = '#787369';
        ctx.font      = '600 ' + Math.round(height / 12) + 'px "Open Sans", "Segoe UI", sans-serif';
        ctx.fillText(label, 12, height - 14);
        return canvas.toDataURL('image/png');
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Manifest Entry for a data: URL
    // ------------------------------------------------------------
    function Na__ImgStub__Entry(id, url, width, height, format, created) {
        const base64 = url.slice(url.indexOf(',') + 1);
        return {
            id      : id,
            url     : url,
            path    : 'C:/Stub/90__UserData__UserFiles/01__AppCache__NotepadImages/' + id + '__NotepadImage__.' + format,
            format  : format,
            width   : width,
            height  : height,
            bytes   : Math.floor(base64.length * 3 / 4) - (base64.endsWith('==') ? 2 : (base64.endsWith('=') ? 1 : 0)),
            created : created,
            caption : '',
            cached  : true
        };
    }
    // ------------------------------------------------------------

    Na__ImgStub__State.Images.push(Na__ImgStub__Entry('IMG_8b2d4e10', Na__ImgStub__Draw(640, 400, 'Front gable (stub)', true),  640, 400, 'png', '2026-12-10T09:00:00Z'));
    Na__ImgStub__State.Images.push(Na__ImgStub__Entry('IMG_1f00a7c3', Na__ImgStub__Draw(400, 400, 'Unused (stub)', false), 400, 400, 'png', '2026-12-10T09:05:00Z'));

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Answers
// -----------------------------------------------------------------------------

    // FUNCTION | Send the Manifest as Ruby Would
    // ------------------------------------------------------------
    function Na__ImgStub__PushManifest() {
        stub.callJs('Na__Notepad.Images.receiveManifest', {
            schema     : 1,
            modelTitle : 'Stub Model',
            config     : { pngKeepMaxBytes : 1500000, jpegKeepMaxBytes : 3000000, jpegQuality : 0.9, maxEdgePx : 4096, maxImageBytes : 12000000, purgeAfterDays : 30 },
            images     : Na__ImgStub__State.Images.slice()
        });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Record a Call
    // ------------------------------------------------------------
    function Na__ImgStub__Log(name, payload) {
        const copy = Object.assign({}, payload);
        if (typeof copy.base64 === 'string') copy.base64 = '[' + copy.base64.length + ' chars]';   // <-- Keep the log small
        Na__ImgStub__State.Calls.push({ name : name, payload : copy, at : Date.now() });
    }
    // ------------------------------------------------------------

    const coreReady = window.sketchup.Na__Notepad__Core__Ready;                // <-- Ruby's on_dialog_ready runs after Core__Ready: so does this manifest
    window.sketchup.Na__Notepad__Core__Ready = function (json) {
        const result = typeof coreReady === 'function' ? coreReady(json) : undefined;
        Na__ImgStub__PushManifest();
        return result;
    };

    stub.on('Na__Notepad__Images__Store', function (payload) {
        Na__ImgStub__Log('Store', payload);
        const req   = String(payload.requestId || '');
        const parts = Math.max(1, Number(payload.parts) || 1);
        const up    = Na__ImgStub__State.Uploads.get(req) || { parts : new Array(parts).fill(null) };
        up.parts[Number(payload.part) || 0] = String(payload.base64 || '');
        Na__ImgStub__State.Uploads.set(req, up);
        if (up.parts.some(function (p) { return p === null; })) return;
        Na__ImgStub__State.Uploads.delete(req);
        const base64 = up.parts.join('');
        const png    = base64.startsWith('iVBORw0KGgo');
        const jpg    = base64.startsWith('/9j/');
        if (!png && !jpg) {
            stub.callJs('Na__Notepad.Images.onStored', { requestId : req, ok : false, id : null, image : null, message : '[stub] Only PNG and JPEG pictures can be stored.' });
            return;
        }
        const url = 'data:image/' + (png ? 'png' : 'jpeg') + ';base64,' + base64;
        const img = new Image();
        img.onload = function () {
            Na__ImgStub__State.Seq += 1;
            const id    = 'IMG_' + ('00000000' + (0x5ab00000 + Na__ImgStub__State.Seq).toString(16)).slice(-8);
            const entry = Na__ImgStub__Entry(id, url, img.naturalWidth, img.naturalHeight, png ? 'png' : 'jpg', new Date().toISOString().replace(/\.\d+Z$/, 'Z'));
            Na__ImgStub__State.Images.push(entry);
            stub.callJs('Na__Notepad.Images.onStored', { requestId : req, ok : true, id : id, image : entry, message : '' });
            Na__ImgStub__PushManifest();
        };
        img.onerror = function () {
            stub.callJs('Na__Notepad.Images.onStored', { requestId : req, ok : false, id : null, image : null, message : '[stub] The picture could not be read.' });
        };
        img.src = url;
    });

    stub.on('Na__Notepad__Images__Copy', function (payload) {
        Na__ImgStub__Log('Copy', payload);
        const known = (payload.ids || []).filter(function (id) { return Na__ImgStub__State.Images.some(function (e) { return e.id === id; }); });
        setTimeout(function () {
            stub.callJs('Na__Notepad.Images.onCopied', {
                requestId      : payload.requestId,
                ok             : known.length > 0,
                count          : known.length,
                rebuilt        : 0,
                historyEnabled : true,
                message        : known.length ? '' : '[stub] Nothing selected to copy.'
            });
        }, known.length > 1 ? 400 : 100);
    });

    stub.on('Na__Notepad__Images__RemoveUnused', function (payload) {
        Na__ImgStub__Log('RemoveUnused', payload);
        const named   = (window.Na__Notepad.Images ? window.Na__Notepad.Images.idsInText(payload.text) : []);
        const removed = (payload.ids || []).filter(function (id) { return named.indexOf(id) === -1; });
        Na__ImgStub__State.Images = Na__ImgStub__State.Images.filter(function (e) { return removed.indexOf(e.id) === -1; });
        stub.callJs('Na__Notepad.Images.onRemoved', { ok : true, removed : removed, message : removed.length ? '[stub] Removed ' + removed.length + ' unused picture(s).' : 'Nothing was removed.' });
        Na__ImgStub__PushManifest();
    });

    stub.on('Na__Notepad__Images__Adopt', function (payload) {
        Na__ImgStub__Log('Adopt', payload);
        stub.callJs('Na__Notepad.Images.onAdopted', { adopted : [], missing : payload.ids || [] });
    });

    stub.on('Na__Notepad__Images__RequestManifest', function (payload) {
        Na__ImgStub__Log('RequestManifest', payload);
        Na__ImgStub__PushManifest();
    });

    stub.on('Na__Notepad__Images__OpenCacheFolder', function (payload) {
        Na__ImgStub__Log('OpenCacheFolder', payload);
    });

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    window.Na__ImageStoreStub = {
        get calls()  { return Na__ImgStub__State.Calls.slice(); },
        get images() { return Na__ImgStub__State.Images.slice(); },
        pushManifest : Na__ImgStub__PushManifest
    };

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
