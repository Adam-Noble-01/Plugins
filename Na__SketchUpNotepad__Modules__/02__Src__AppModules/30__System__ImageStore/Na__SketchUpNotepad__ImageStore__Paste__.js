// =============================================================================
// NA SKETCHUP NOTEPAD - IMAGE STORE - PASTE, DROP AND THE IMAGES API
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__ImageStore__Paste__.js
// NAMESPACE  : window.Na__Notepad.Images
// MODULE     : Images (paste, drop, manifest, the page's picture API)
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : Take a picture pasted or dropped into the note, ready it, send
//              it to Ruby to keep in the model, and put its token at the caret
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - Adam, 10-Dec-2026: "a robust way for me to copy and paste images into the
//   notebook".
// - PASTE (Ctrl+V in the note): a clipboard holding only a picture (a
//   screenshot, "Copy image" in a browser, a picture file copied in Explorer)
//   becomes a picture. A clipboard holding text AND a picture (Word, Excel)
//   pastes the text, as a text box always has, and says so in the footer.
// - DROP: picture files dropped on the note go in where they are dropped;
//   dropped anywhere else on the page they go in at the last caret. A file
//   dropped on the page never replaces the page (the browser's own habit).
// - READYING (the config's numbers, sent by Ruby in the manifest): a PNG or
//   JPEG small enough is kept exactly as pasted. Anything else is redrawn on
//   a canvas, upright (EXIF) and no longer than Encoding__MaxEdgePx: PNG when
//   it has see-through pixels or stays small, else the smaller of PNG and
//   JPEG. A photo stays JPEG. WebP, GIF and BMP become PNG or JPEG.
// - SENDING: the bytes go to Ruby as base64 in pieces of 1,000,000 characters
//   (Na__Notepad__Images__Store), Ruby keeps them (cache file plus model) and
//   answers onStored with the new id; then ![](nbimg:IMG_xxxxxxxx) goes in on
//   its own line where the caret was, in one native edit (Ctrl+Z removes it).
//   If Adam typed meanwhile, the token still goes where he pasted when the
//   text before that point is unchanged; otherwise at his caret.
// - THE MANIFEST (Ruby: receiveManifest) lists every picture of the model
//   with its cache file URL, so resolveUrl(id) answers at once, with no call.
// - ADOPT: a note naming a picture this model does not hold (text pasted
//   from another model's note) asks Ruby once to keep it from this PC's cache.
//
// WINDOW GLOBALS : Na__Notepad.Images
//   resolveUrl(id) -> 'file:///...' or null     (contract 4.1, synchronous)
//   list()         -> [{ id, width, height, bytes, created, format, caption, url, cached }]
//   get(id), has(id), config(), idsInText(text), missingIds(text)
//   onManifest(fn) -> unsubscribe   fn(list) each time a manifest arrives
//   on(event, fn)  -> unsubscribe   'stored' | 'copied' | 'removed' | 'adopted' | 'error'
//   addFiles(files, range) -> Promise<{ ok, ids, message }>
//   copy(ids) -> Promise<onCopied payload>, removeUnused(ids) -> Promise<onRemoved payload>
//   requestManifest(), openCacheFolder()
// RUBY CALLS : receiveManifest, onStored, onCopied, onRemoved, onAdopted, onError
//
// =============================================================================

(function () {
    'use strict';

    const Na__NS = window.Na__Notepad = window.Na__Notepad || {};

// -----------------------------------------------------------------------------
// REGION | Constants and State
// -----------------------------------------------------------------------------

    const Na__Images__PIECE_CHARS       = 1000000;                             // <-- One bridge call carries at most this much base64
    const Na__Images__STORE_TIMEOUT_MS  = 90000;                               // <-- A 12 MB picture needs a few seconds; past this, say so
    const Na__Images__REPLY_TIMEOUT_MS  = 60000;
    const Na__Images__MANIFEST_WAIT_MS  = 2500;                                // <-- No manifest by then: ask Ruby for one
    const Na__Images__ADOPT_DELAY_MS    = 1500;
    const Na__Images__TOKEN             = /!\[[^\]\n]*\]\(nbimg:(IMG_[0-9a-f]{8})\)/g;   // <-- Contract section 2, as TextRules.IMAGE_TOKEN
    const Na__Images__RASTER_TYPES      = /^image\/(png|jpeg|jpg|pjpeg|gif|webp|bmp|x-ms-bmp|avif|x-icon|vnd\.microsoft\.icon)$/i;
    const Na__Images__RASTER_EXTENSIONS = /\.(png|jpe?g|jfif|gif|webp|bmp|avif|ico)$/i;
    const Na__Images__DEFAULT_CONFIG    = {
        pngKeepMaxBytes  : 1500000,
        jpegKeepMaxBytes : 3000000,
        jpegQuality      : 0.9,
        maxEdgePx        : 4096,
        maxImageBytes    : 12000000,
        purgeAfterDays   : 30
    };

    const Na__Images__State = {
        Received   : false,
        ModelTitle : '',
        Config     : Object.assign({}, Na__Images__DEFAULT_CONFIG),
        Images     : [],
        ById       : new Map(),
        Listeners  : { manifest : [], stored : [], copied : [], removed : [], adopted : [], error : [] },
        Pending    : new Map(),                                                // <-- requestId => { resolve, timer, kind }
        AdoptAsked : new Set(),                                                // <-- modelToken + id: asked once per model
        AdoptTimer : null,
        Busy       : 0,
        Seq        : 0
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Small Helpers
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | The Footer Status Line
    // ------------------------------------------------------------
    function Na__Images__Say(message, kind, sticky) {
        if (Na__NS.Status && typeof Na__NS.Status.show === 'function') Na__NS.Status.show(message, { kind : kind || 'info', sticky : !!sticky });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Sizes a Person Reads: 12 KB, 1.4 MB
    // ------------------------------------------------------------
    function Na__Images__Size(bytes) {
        const n = Number(bytes) || 0;
        if (n < 1000000) return Math.max(1, Math.round(n / 1000)) + ' KB';
        return (Math.round(n / 100000) / 10) + ' MB';
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The Model the Page Is Showing (CORE's Token)
    // ------------------------------------------------------------
    function Na__Images__ModelToken() {
        const editor = Na__NS.Editor;
        return editor && typeof editor.getModelToken === 'function' ? editor.getModelToken() : '';
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A New Request Id
    // ------------------------------------------------------------
    function Na__Images__NewRequestId(prefix) {
        Na__Images__State.Seq += 1;
        return prefix + Date.now().toString(36) + '_' + Na__Images__State.Seq;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Tell Every Listener of an Event
    // ------------------------------------------------------------
    function Na__Images__Emit(event, payload) {
        (Na__Images__State.Listeners[event] || []).slice().forEach(function (fn) {
            try { fn(payload); }
            catch (error) { console.error('[Na Notepad] An Images listener (' + event + ') failed:', error); }
        });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Wait for Ruby's Answer to a Request
    // ------------------------------------------------------------
    function Na__Images__Await(requestId, timeoutMs, timeoutAnswer) {
        return new Promise(function (resolve) {
            const timer = setTimeout(function () {
                Na__Images__State.Pending.delete(requestId);
                resolve(timeoutAnswer);
            }, timeoutMs);
            Na__Images__State.Pending.set(requestId, { resolve : resolve, timer : timer });
        });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Settle a Waiting Request
    // ------------------------------------------------------------
    function Na__Images__Settle(requestId, payload) {
        const pending = Na__Images__State.Pending.get(String(requestId || ''));
        if (!pending) return false;
        clearTimeout(pending.timer);
        Na__Images__State.Pending.delete(String(requestId));
        pending.resolve(payload);
        return true;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | The Manifest and the Synchronous API
// -----------------------------------------------------------------------------

    // FUNCTION | Ruby Sends Every Picture of the Model
    // ------------------------------------------------------------
    // @param {{schema, modelTitle, config, images: Array}} payload
    // ------------------------------------------------------------
    function Na__Images__ReceiveManifest(payload) {
        const data = Na__NS.Bridge ? Na__NS.Bridge.parse(payload) : (payload || {});
        const s    = Na__Images__State;
        s.Received   = true;
        s.ModelTitle = String(data.modelTitle || '');
        s.Config     = Object.assign({}, Na__Images__DEFAULT_CONFIG, data.config || {});
        s.Images     = (Array.isArray(data.images) ? data.images : []).filter(function (e) { return e && /^IMG_[0-9a-f]{8}$/.test(String(e.id)); }).map(function (e) {
            return {
                id      : String(e.id),
                url     : e.url ? String(e.url) : null,
                path    : e.path ? String(e.path) : null,
                format  : String(e.format || ''),
                width   : Number(e.width) || 0,
                height  : Number(e.height) || 0,
                bytes   : Number(e.bytes) || 0,
                created : String(e.created || ''),
                caption : String(e.caption || ''),
                cached  : e.cached !== false && !!e.url
            };
        });
        s.ById = new Map(s.Images.map(function (e) { return [e.id, e]; }));
        Na__Images__Emit('manifest', Na__Images__List());
        Na__Images__ScheduleAdopt();
    }
    // ------------------------------------------------------------


    // FUNCTION | The Cache File URL of a Picture, or null (Contract 4.1)
    // ------------------------------------------------------------
    function Na__Images__ResolveUrl(id) {
        const entry = Na__Images__State.ById.get(String(id));
        return entry && entry.cached && entry.url ? entry.url : null;
    }
    // ------------------------------------------------------------


    // FUNCTION | Every Picture of the Model (Copies)
    // ------------------------------------------------------------
    function Na__Images__List() {
        return Na__Images__State.Images.map(function (e) { return Object.assign({}, e); });
    }
    // ------------------------------------------------------------


    // FUNCTION | One Picture (a Copy), or null
    // ------------------------------------------------------------
    function Na__Images__Get(id) {
        const entry = Na__Images__State.ById.get(String(id));
        return entry ? Object.assign({}, entry) : null;
    }
    // ------------------------------------------------------------


    // FUNCTION | Picture Ids a Text Names, in Order, Once Each
    // ------------------------------------------------------------
    function Na__Images__IdsInText(text) {
        const seen = [];
        const re   = new RegExp(Na__Images__TOKEN.source, 'g');
        let match;
        while ((match = re.exec(String(text || ''))) !== null) {
            if (seen.indexOf(match[1]) === -1) seen.push(match[1]);
        }
        return seen;
    }
    // ------------------------------------------------------------


    // FUNCTION | Ids the Note Names That the Model Does Not Hold
    // ------------------------------------------------------------
    function Na__Images__MissingIds(text) {
        return Na__Images__IdsInText(text).filter(function (id) { return !Na__Images__State.ById.has(id); });
    }
    // ------------------------------------------------------------


    // FUNCTION | Subscribe to Manifests (Called at Once if One Has Arrived)
    // ------------------------------------------------------------
    function Na__Images__OnManifest(fn) {
        if (typeof fn !== 'function') return function () {};
        const off = Na__Images__On('manifest', fn);
        if (Na__Images__State.Received) {
            try { fn(Na__Images__List()); }
            catch (error) { console.error('[Na Notepad] An Images manifest listener failed:', error); }
        }
        return off;
    }
    // ------------------------------------------------------------


    // FUNCTION | Subscribe to an Event
    // ------------------------------------------------------------
    function Na__Images__On(event, fn) {
        const list = Na__Images__State.Listeners[event];
        if (!list || typeof fn !== 'function') return function () {};
        list.push(fn);
        return function () { const i = list.indexOf(fn); if (i !== -1) list.splice(i, 1); };
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Ruby's Answers
// -----------------------------------------------------------------------------

    function Na__Images__OnStored(payload) {
        const data = Na__NS.Bridge ? Na__NS.Bridge.parse(payload) : payload;
        Na__Images__Settle(data.requestId, data);
        Na__Images__Emit('stored', data);
    }

    function Na__Images__OnCopied(payload) {
        const data = Na__NS.Bridge ? Na__NS.Bridge.parse(payload) : payload;
        Na__Images__Settle(data.requestId, data);
        Na__Images__Emit('copied', data);
    }

    function Na__Images__OnRemoved(payload) {
        const data = Na__NS.Bridge ? Na__NS.Bridge.parse(payload) : payload;
        Na__Images__Settle('remove', data);
        Na__Images__Emit('removed', data);
    }

    function Na__Images__OnAdopted(payload) {
        const data    = Na__NS.Bridge ? Na__NS.Bridge.parse(payload) : payload;
        const missing = Array.isArray(data.missing) ? data.missing : [];
        if (missing.length) {
            Na__Images__Say(missing.length === 1
                ? 'The note names a picture this model does not hold and this PC does not have: ' + missing[0] + '.'
                : 'The note names ' + missing.length + ' pictures this model does not hold and this PC does not have.', 'error');
        }
        Na__Images__Emit('adopted', data);
    }

    function Na__Images__OnError(payload) {
        const data = Na__NS.Bridge ? Na__NS.Bridge.parse(payload) : payload;
        Na__Images__Say('Pictures: ' + (data.action || 'a step') + ' failed: ' + (data.message || 'unknown error') + '.', 'error');
        Na__Images__State.Pending.forEach(function (pending, requestId) {      // <-- Ruby raised: nothing waiting will be answered
            Na__Images__Settle(requestId, { ok : false, message : data.message || 'SketchUp reported an error.' });
        });
        Na__Images__Emit('error', data);
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Reading Picture Headers (No Decoding)
// -----------------------------------------------------------------------------

    // FUNCTION | 'png', 'jpg' or null From the First Bytes
    // ------------------------------------------------------------
    function Na__Images__Sniff(bytes) {
        if (bytes.length >= 8 && bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4E && bytes[3] === 0x47 &&
            bytes[4] === 0x0D && bytes[5] === 0x0A && bytes[6] === 0x1A && bytes[7] === 0x0A) return 'png';
        if (bytes.length >= 3 && bytes[0] === 0xFF && bytes[1] === 0xD8 && bytes[2] === 0xFF) return 'jpg';
        return null;
    }
    // ------------------------------------------------------------


    // FUNCTION | Width, Height and EXIF Orientation From the Header
    // ------------------------------------------------------------
    // @param {Uint8Array} bytes  The start of the file (256 KB is plenty)
    // @return {{format, width, height, orientation}|null}
    // ------------------------------------------------------------
    function Na__Images__ReadHeader(bytes) {
        const format = Na__Images__Sniff(bytes);
        if (format === 'png') {
            if (bytes.length < 24 || String.fromCharCode(bytes[12], bytes[13], bytes[14], bytes[15]) !== 'IHDR') return null;
            const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
            return { format : 'png', width : view.getUint32(16), height : view.getUint32(20), orientation : 1 };
        }
        if (format !== 'jpg') return null;
        const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
        let pos = 2;
        let orientation = 1;
        while (pos + 4 <= bytes.length) {
            while (pos < bytes.length && bytes[pos] !== 0xFF) pos += 1;
            while (pos < bytes.length && bytes[pos] === 0xFF) pos += 1;
            if (pos >= bytes.length) return null;
            const marker = bytes[pos];
            pos += 1;
            if (marker === 0x01 || (marker >= 0xD0 && marker <= 0xD7)) continue;
            if (marker === 0xD9 || marker === 0xDA || pos + 2 > bytes.length) return null;
            const length = view.getUint16(pos);
            if (marker === 0xE1 && orientation === 1) orientation = Na__Images__ExifOrientation(view, pos + 2, length - 2);
            if (marker >= 0xC0 && marker <= 0xCF && marker !== 0xC4 && marker !== 0xC8 && marker !== 0xCC) {
                if (pos + 7 > bytes.length) return null;
                return { format : 'jpg', width : view.getUint16(pos + 5), height : view.getUint16(pos + 3), orientation : orientation };
            }
            pos += length;
        }
        return null;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | The EXIF Orientation Tag (0x0112) of an APP1 Segment
    // ------------------------------------------------------------
    function Na__Images__ExifOrientation(view, start, length) {
        try {
            if (start + 14 > view.byteLength) return 1;
            if (view.getUint32(start) !== 0x45786966 || view.getUint16(start + 4) !== 0) return 1;   // <-- "Exif\0\0"
            const tiff   = start + 6;
            const little = view.getUint16(tiff) === 0x4949;
            const ifd    = tiff + view.getUint32(tiff + 4, little);
            const count  = view.getUint16(ifd, little);
            for (let i = 0; i < count; i += 1) {
                const entry = ifd + 2 + i * 12;
                if (entry + 12 > Math.min(view.byteLength, start + length)) break;
                if (view.getUint16(entry, little) === 0x0112) {
                    const value = view.getUint16(entry + 8, little);
                    return value >= 1 && value <= 8 ? value : 1;
                }
            }
        } catch (error) { /* a broken EXIF block: treat as upright */ }
        return 1;
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Readying a Picture (Keep, or Redraw)
// -----------------------------------------------------------------------------

    // FUNCTION | Is This File a Raster Picture the Notepad Can Take?
    // ------------------------------------------------------------
    function Na__Images__IsPicture(file) {
        if (!file) return false;
        const type = String(file.type || '');
        if (type) return Na__Images__RASTER_TYPES.test(type);
        return Na__Images__RASTER_EXTENSIONS.test(String(file.name || ''));
    }
    // ------------------------------------------------------------


    // FUNCTION | Ready One Picture for Storing
    // ------------------------------------------------------------
    // @param {Blob} file
    // @param {Object} config  the manifest's config
    // @return {Promise<{blob, format, width, height, kept, note}>}
    // @throws {Error} a reason a person can read
    // ------------------------------------------------------------
    async function Na__Images__Prepare(file, config) {
        const cfg    = Object.assign({}, Na__Images__DEFAULT_CONFIG, config || {});
        const head   = new Uint8Array(await file.slice(0, 262144).arrayBuffer());
        const header = Na__Images__ReadHeader(head);
        const fits   = header && header.width > 0 && header.height > 0 && Math.max(header.width, header.height) <= cfg.maxEdgePx;
        if (header && fits && header.format === 'png' && file.size <= cfg.pngKeepMaxBytes) {
            return { blob : file, format : 'png', width : header.width, height : header.height, kept : true, note : 'kept as pasted' };
        }
        if (header && fits && header.format === 'jpg' && header.orientation === 1 && file.size <= cfg.jpegKeepMaxBytes) {
            return { blob : file, format : 'jpg', width : header.width, height : header.height, kept : true, note : 'kept as pasted' };
        }

        const source = await Na__Images__Decode(file);
        const longest = Math.max(source.width, source.height);
        if (!longest) throw new Error('The picture has no size.');
        const scale  = Math.min(1, cfg.maxEdgePx / longest);
        const width  = Math.max(1, Math.round(source.width * scale));
        const height = Math.max(1, Math.round(source.height * scale));
        const canvas = document.createElement('canvas');
        canvas.width  = width;
        canvas.height = height;
        const ctx = canvas.getContext('2d');
        ctx.imageSmoothingEnabled = true;
        ctx.imageSmoothingQuality = 'high';
        ctx.drawImage(source.image, 0, 0, width, height);
        if (source.close) source.close();

        const photo = header && header.format === 'jpg';
        let chosen;
        if (photo) {
            chosen = { blob : await Na__Images__CanvasBlob(canvas, 'image/jpeg', cfg.jpegQuality), format : 'jpg' };
        } else {
            const png = { blob : await Na__Images__CanvasBlob(canvas, 'image/png'), format : 'png' };
            if (png.blob.size <= cfg.pngKeepMaxBytes || Na__Images__HasSeeThrough(ctx, width, height)) {
                chosen = png;
            } else {
                const jpg = { blob : await Na__Images__CanvasBlob(canvas, 'image/jpeg', cfg.jpegQuality), format : 'jpg' };
                chosen = jpg.blob.size < png.blob.size ? jpg : png;
            }
        }
        if (chosen.blob.size > cfg.maxImageBytes) {
            throw new Error('The picture is ' + Na__Images__Size(chosen.blob.size) + ' even when redrawn; the notepad keeps pictures up to ' + Na__Images__Size(cfg.maxImageBytes) + '.');
        }
        const notes = [];
        if (scale < 1) notes.push('scaled to ' + width + ' x ' + height);
        if (header && header.orientation !== 1) notes.push('turned upright');
        notes.push('saved as ' + chosen.format.toUpperCase());
        return { blob : chosen.blob, format : chosen.format, width : width, height : height, kept : false, note : notes.join(', ') };
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Decode a Picture, Upright (EXIF Applied)
    // ------------------------------------------------------------
    async function Na__Images__Decode(file) {
        if (typeof window.createImageBitmap === 'function') {
            try {
                const bitmap = await window.createImageBitmap(file, { imageOrientation : 'from-image' });
                return { image : bitmap, width : bitmap.width, height : bitmap.height, close : function () { bitmap.close(); } };
            } catch (error) { /* fall through to an <img>, which also applies EXIF */ }
        }
        const url = URL.createObjectURL(file);
        try {
            const img = await new Promise(function (resolve, reject) {
                const el = new Image();
                el.onload  = function () { resolve(el); };
                el.onerror = function () { reject(new Error('The picture could not be read.')); };
                el.src = url;
            });
            return { image : img, width : img.naturalWidth, height : img.naturalHeight, close : null };
        } finally {
            setTimeout(function () { URL.revokeObjectURL(url); }, 0);
        }
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Canvas as a Blob
    // ------------------------------------------------------------
    function Na__Images__CanvasBlob(canvas, type, quality) {
        return new Promise(function (resolve, reject) {
            canvas.toBlob(function (blob) {
                if (blob) resolve(blob); else reject(new Error('The picture could not be redrawn.'));
            }, type, quality);
        });
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Any See-Through Pixel? (JPEG Would Lose It)
    // ------------------------------------------------------------
    function Na__Images__HasSeeThrough(ctx, width, height) {
        const rows = Math.max(1, Math.floor(4000000 / Math.max(1, width)));     // <-- In bands, so a 4096 x 4096 picture never needs one 64 MB array
        for (let y = 0; y < height; y += rows) {
            const band = ctx.getImageData(0, y, width, Math.min(rows, height - y)).data;
            for (let i = 3; i < band.length; i += 4) if (band[i] < 255) return true;
        }
        return false;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Blob as base64 (No data: Prefix)
    // ------------------------------------------------------------
    function Na__Images__Base64(blob) {
        return new Promise(function (resolve, reject) {
            const reader = new FileReader();
            reader.onload  = function () { const s = String(reader.result || ''); resolve(s.slice(s.indexOf(',') + 1)); };
            reader.onerror = function () { reject(new Error('The picture could not be read.')); };
            reader.readAsDataURL(blob);
        });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Storing and Placing Tokens
// -----------------------------------------------------------------------------

    // FUNCTION | Send One Readied Picture to Ruby, in Pieces
    // ------------------------------------------------------------
    // @return {Promise<{ok, id, image, message}>}
    // ------------------------------------------------------------
    async function Na__Images__Send(prepared, name, modelToken, caption) {
        const base64    = await Na__Images__Base64(prepared.blob);
        const requestId = Na__Images__NewRequestId('P');
        const parts     = Math.max(1, Math.ceil(base64.length / Na__Images__PIECE_CHARS));
        const answer    = Na__Images__Await(requestId, Na__Images__STORE_TIMEOUT_MS,
                                            { ok : false, message : 'SketchUp did not answer in time; the picture may not have been kept.' });
        for (let part = 0; part < parts; part += 1) {
            const reached = await Na__NS.Bridge.call('Na__Notepad__Images__Store', {
                requestId  : requestId,
                part       : part,
                parts      : parts,
                base64     : base64.slice(part * Na__Images__PIECE_CHARS, (part + 1) * Na__Images__PIECE_CHARS),
                name       : String(name || ''),
                caption    : String(caption || ''),
                modelToken : modelToken
            });
            if (!reached) {
                Na__Images__Settle(requestId, { ok : false, message : 'SketchUp could not be reached.' });
                break;
            }
        }
        return answer;
    }
    // ------------------------------------------------------------


    // FUNCTION | Remember Where a Picture Is Going (Range, Text and Model)
    // ------------------------------------------------------------
    function Na__Images__Snapshot(range) {
        const editor = Na__NS.Editor;
        const r = range || editor.getLastCaret();
        return { start : r.start, end : r.end, text : editor.getText(), token : editor.getModelToken ? editor.getModelToken() : '' };
    }
    // ------------------------------------------------------------


    // FUNCTION | Put the Tokens In, Each on a Line of Its Own, as One Edit
    // ------------------------------------------------------------
    // Where the paste was, when the text before that point is unchanged;
    // otherwise at Adam's caret now.
    // @return {boolean}
    // ------------------------------------------------------------
    function Na__Images__InsertTokens(ids, at, caption) {
        const editor = Na__NS.Editor;
        if (!ids.length) return false;
        const now = editor.getText();
        let start;
        let end;
        if (now === at.text) {
            start = at.start;
            end   = at.end;
        } else if (at.start <= now.length && now.slice(0, at.start) === at.text.slice(0, at.start)) {
            start = at.start;
            end   = at.start;
        } else {
            const caret = editor.getLastCaret();
            start = caret.start;
            end   = caret.end;
        }
        const before = now.slice(0, start);
        const after  = now.slice(end);
        const words  = Na__Images__TokenCaption(caption);
        let insert   = ids.map(function (id) { return '![' + words + '](nbimg:' + id + ')'; }).join('\n');
        if (before.length && !before.endsWith('\n')) insert = '\n' + insert;
        if (!after.startsWith('\n')) insert += '\n';
        return editor.replaceRange(start, end, insert);
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | A Caption Safe Inside the Token's Square Brackets
    // ------------------------------------------------------------
    // The Block Viewer's rule (Na__BlockViewer__SafeCaption, 1.0.2): line
    // breaks and tabs become a space, [ ] become ( ), a backslash becomes /,
    // spaces close up, at most 200 characters. Keep the two the same.
    // ------------------------------------------------------------
    function Na__Images__TokenCaption(caption) {
        return String(caption == null ? '' : caption)
            .replace(/[\r\n\t]+/g, ' ')
            .replace(/\[/g, '(')
            .replace(/\]/g, ')')
            .replace(/\\/g, '/')
            .replace(/ {2,}/g, ' ')
            .trim()
            .slice(0, 200)
            .trim();
    }
    // ------------------------------------------------------------


    // FUNCTION | Ready, Store and Place Pictures (Paste, Drop, Other Systems)
    // ------------------------------------------------------------
    // @param {Array<File|Blob>} files
    // @param {{start, end}} range  where the tokens go (the last caret when omitted)
    // @param {{caption}} options  1.0.5: a caption for each token and stored
    //                             picture (IMAGE LINK's Snapshot: "Marked Up: ...")
    // @return {Promise<{ok, ids, message}>}
    // ------------------------------------------------------------
    async function Na__Images__AddFiles(files, range, options) {
        const caption = Na__Images__TokenCaption(options && options.caption);
        const editor = Na__NS.Editor;
        const list   = Array.from(files || []).filter(Na__Images__IsPicture);
        if (!editor || !list.length) return { ok : false, ids : [], message : 'No picture to add.' };
        const at     = Na__Images__Snapshot(range);
        const ids    = [];
        const fails  = [];
        const notes  = [];
        Na__Images__State.Busy += 1;
        document.documentElement.setAttribute('data-na-images-busy', 'true');
        try {
            for (let i = 0; i < list.length; i += 1) {
                const file  = list[i];
                const label = list.length > 1 ? ' ' + (i + 1) + ' of ' + list.length : '';
                Na__Images__Say('Keeping the picture' + label + ' in the model...', 'info', true);
                try {
                    const prepared = await Na__Images__Prepare(file, Na__Images__State.Config);
                    const result   = await Na__Images__Send(prepared, file.name || ('Pasted.' + prepared.format), at.token, caption);
                    if (result && result.ok && result.id) {
                        ids.push(result.id);
                        notes.push(result.id + ' (' + prepared.width + ' x ' + prepared.height + ', ' + Na__Images__Size(prepared.blob.size) + ', ' + prepared.note + ')');
                    } else {
                        fails.push((result && result.message) || 'SketchUp did not keep it.');
                    }
                } catch (error) {
                    fails.push(error && error.message ? error.message : String(error));
                }
            }
        } finally {
            Na__Images__State.Busy -= 1;
            if (Na__Images__State.Busy <= 0) document.documentElement.removeAttribute('data-na-images-busy');
        }
        const sameModel = !at.token || !editor.getModelToken || editor.getModelToken() === at.token;
        if (ids.length && sameModel) Na__Images__InsertTokens(ids, at, caption);
        let message;
        if (ids.length && !sameModel) {
            message = 'The model changed while the picture was being kept: it is in the first model, but no token was added here.';
            Na__Images__Say(message, 'error');
        } else if (fails.length) {
            message = (ids.length ? 'Added ' + ids.length + '; ' : '') + 'not added: ' + fails[0];
            Na__Images__Say(message, 'error');
        } else {
            message = ids.length === 1 ? 'Picture added: ' + notes[0] + '.' : ids.length + ' pictures added.';
            Na__Images__Say(message, 'info');
        }
        return { ok : ids.length > 0 && !fails.length && sameModel, ids : ids, message : message };
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Paste and Drop
// -----------------------------------------------------------------------------

    // FUNCTION | Picture Files on a Clipboard or in a Drop
    // ------------------------------------------------------------
    function Na__Images__FilesFrom(data) {
        if (!data) return [];
        const out = [];
        Array.from(data.items || []).forEach(function (item) {
            if (item.kind !== 'file') return;
            const file = item.getAsFile();
            if (file && Na__Images__IsPicture(file)) out.push(file);
        });
        if (!out.length) Array.from(data.files || []).forEach(function (file) { if (Na__Images__IsPicture(file)) out.push(file); });
        return out;
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Is Something Dragging Files?
    // ------------------------------------------------------------
    function Na__Images__DraggingFiles(event) {
        const types = event.dataTransfer ? Array.from(event.dataTransfer.types || []) : [];
        return types.indexOf('Files') !== -1;
    }
    // ------------------------------------------------------------


    // FUNCTION | Ctrl+V in the Note
    // ------------------------------------------------------------
    function Na__Images__OnPaste(event) {
        const data  = event.clipboardData;
        const files = Na__Images__FilesFrom(data);
        if (!files.length) return;                                             // <-- Text only: the text box's own paste
        const text = data.getData('text/plain') || '';
        if (text.trim().length) {                                              // <-- Word and Excel put a picture of the text there too
            Na__Images__Say('The clipboard held text and a picture: the text was pasted. Copy the picture on its own to paste it.', 'info');
            return;
        }
        event.preventDefault();
        Na__Images__AddFiles(files, Na__NS.Editor.getLastCaret());
    }
    // ------------------------------------------------------------


    // FUNCTION | Allow a File Drop Anywhere (Never Let the Page Be Replaced)
    // ------------------------------------------------------------
    function Na__Images__OnDragOver(event) {
        if (!Na__Images__DraggingFiles(event)) return;
        event.preventDefault();
        event.dataTransfer.dropEffect = 'copy';
    }
    // ------------------------------------------------------------


    // FUNCTION | Files Dropped: on the Note Where Dropped, Elsewhere at the Caret
    // ------------------------------------------------------------
    function Na__Images__OnDrop(event) {
        if (!Na__Images__DraggingFiles(event)) return;                         // <-- Text dragged inside the note: the text box's own drop
        event.preventDefault();
        const files = Na__Images__FilesFrom(event.dataTransfer);
        if (!files.length) {
            Na__Images__Say('Only pictures can be dropped into the note (PNG, JPEG, GIF, WebP or BMP).', 'error');
            return;
        }
        const editor = Na__NS.Editor;
        let range = editor.getLastCaret();
        if (event.target === editor.element && typeof editor.offsetFromPoint === 'function') {
            const offset = editor.offsetFromPoint(event.clientX, event.clientY);
            if (Number.isFinite(offset)) range = { start : offset, end : offset };
        }
        Na__Images__AddFiles(files, range);
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Copy, Remove, Adopt, Manifest Requests
// -----------------------------------------------------------------------------

    // FUNCTION | Copy Pictures to the Clipboard (Ruby Does the Copying)
    // ------------------------------------------------------------
    // @return {Promise<{ok, count, rebuilt, historyEnabled, message}>}
    // ------------------------------------------------------------
    async function Na__Images__Copy(ids) {
        const list = Array.from(ids || []).map(String).filter(function (id) { return /^IMG_[0-9a-f]{8}$/.test(id); });
        if (!list.length) return { ok : false, count : 0, message : 'Nothing selected to copy.' };
        const requestId = Na__Images__NewRequestId('C');
        const answer    = Na__Images__Await(requestId, Na__Images__REPLY_TIMEOUT_MS, { ok : false, count : 0, message : 'SketchUp did not answer in time.' });
        const reached   = await Na__NS.Bridge.call('Na__Notepad__Images__Copy', { requestId : requestId, ids : list, modelToken : Na__Images__ModelToken() });
        if (!reached) Na__Images__Settle(requestId, { ok : false, count : 0, message : 'SketchUp could not be reached.' });
        return answer;
    }
    // ------------------------------------------------------------


    // FUNCTION | Remove Pictures the Note No Longer Names (After the Tab's Confirm)
    // ------------------------------------------------------------
    async function Na__Images__RemoveUnused(ids) {
        const text   = Na__NS.Editor ? Na__NS.Editor.getText() : '';
        const named  = Na__Images__IdsInText(text);
        const list   = Array.from(ids || []).map(String).filter(function (id) { return named.indexOf(id) === -1; });
        if (!list.length) return { ok : true, removed : [], message : 'Nothing was removed.' };
        if (Na__NS.Editor && typeof Na__NS.Editor.saveNow === 'function') Na__NS.Editor.saveNow();    // <-- Ruby checks the note it holds too
        const answer  = Na__Images__Await('remove', Na__Images__REPLY_TIMEOUT_MS, { ok : false, removed : [], message : 'SketchUp did not answer in time.' });
        const reached = await Na__NS.Bridge.call('Na__Notepad__Images__RemoveUnused', { ids : list, text : text, modelToken : Na__Images__ModelToken() });
        if (!reached) Na__Images__Settle('remove', { ok : false, removed : [], message : 'SketchUp could not be reached.' });
        return answer;
    }
    // ------------------------------------------------------------


    // FUNCTION | Ask Ruby to Keep Pictures the Note Names but the Model Lacks
    // ------------------------------------------------------------
    function Na__Images__ScheduleAdopt() {
        const s = Na__Images__State;
        if (s.AdoptTimer) clearTimeout(s.AdoptTimer);
        s.AdoptTimer = setTimeout(function () {
            s.AdoptTimer = null;
            const editor = Na__NS.Editor;
            if (!s.Received || !editor) return;
            const token = editor.getModelToken ? editor.getModelToken() : '';
            const ask   = Na__Images__MissingIds(editor.getText()).filter(function (id) { return !s.AdoptAsked.has(token + '|' + id); });
            if (!ask.length) return;
            ask.forEach(function (id) { s.AdoptAsked.add(token + '|' + id); });
            Na__NS.Bridge.call('Na__Notepad__Images__Adopt', { ids : ask, modelToken : token });
        }, Na__Images__ADOPT_DELAY_MS);
    }
    // ------------------------------------------------------------


    function Na__Images__RequestManifest() {
        return Na__NS.Bridge.call('Na__Notepad__Images__RequestManifest', {});
    }

    function Na__Images__OpenCacheFolder() {
        return Na__NS.Bridge.call('Na__Notepad__Images__OpenCacheFolder', {});
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Start
// -----------------------------------------------------------------------------

    // FUNCTION | Wire Paste and Drop Once the Editor Is Built
    // ------------------------------------------------------------
    function Na__Images__Start() {
        const editor = Na__NS.Editor;
        const field  = editor && editor.element;
        if (!field) throw new Error('the note editor is missing');
        field.addEventListener('paste', Na__Images__OnPaste);
        document.addEventListener('dragover', Na__Images__OnDragOver);
        document.addEventListener('drop', Na__Images__OnDrop);
        if (typeof editor.onChange === 'function') editor.onChange(Na__Images__ScheduleAdopt);
        setTimeout(function () {                                               // <-- Ruby sends the manifest after the page says it is ready; if it never came, ask
            if (!Na__Images__State.Received) Na__Images__RequestManifest();
        }, Na__Images__MANIFEST_WAIT_MS);
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    Na__NS.Images = {
        resolveUrl      : Na__Images__ResolveUrl,
        list            : Na__Images__List,
        get             : Na__Images__Get,
        has             : function (id) { return Na__Images__State.ById.has(String(id)); },
        config          : function () { return Object.assign({}, Na__Images__State.Config); },
        get received()  { return Na__Images__State.Received; },
        get modelTitle(){ return Na__Images__State.ModelTitle; },
        idsInText       : Na__Images__IdsInText,
        missingIds      : Na__Images__MissingIds,
        onManifest      : Na__Images__OnManifest,
        on              : Na__Images__On,
        addFiles        : Na__Images__AddFiles,
        copy            : Na__Images__Copy,
        removeUnused    : Na__Images__RemoveUnused,
        requestManifest : Na__Images__RequestManifest,
        openCacheFolder : Na__Images__OpenCacheFolder,
        formatSize      : Na__Images__Size,
        receiveManifest : Na__Images__ReceiveManifest,                         // <-- Ruby calls these six
        onStored        : Na__Images__OnStored,
        onCopied        : Na__Images__OnCopied,
        onRemoved       : Na__Images__OnRemoved,
        onAdopted       : Na__Images__OnAdopted,
        onError         : Na__Images__OnError,
        _prepare        : Na__Images__Prepare,                                 // <-- For tests only
        _readHeader     : Na__Images__ReadHeader,
        _insertTokens   : Na__Images__InsertTokens
    };

    if (Na__NS.Boot && typeof Na__NS.Boot.onReady === 'function') Na__NS.Boot.onReady(Na__Images__Start);

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
