/* The Captures gallery and the Capture tile, in headless Chromium.
 *
 * node tests/capture_gallery.ui.test.js <playwright> <chrome.exe> [folder for screenshots]
 *  - the Capture tile sits on the home row straight after Markup
 *  - the left bar has two tabs, Photos and Captures, each with its count
 *  - an empty Captures gallery shows nothing and says what fills it
 *  - a capture is an image to every tool: its key is its cache path, its
 *    caption "Viewport Capture NN"; Photos comes back on the photo it was on
 *  - forgetting a capture tells every listener once and moves to its neighbour
 *  - the last tab used is remembered
 */
'use strict';
var path = require('path');
var fs = require('fs');
var harness = require('./perspective_ui_harness.js');
var playwright = require(process.argv[2] || 'playwright');
var CHROME = process.argv[3];
var SHOTS = process.argv[4];

var passes = 0, fails = 0;
function check(name, cond, detail) {
    if (cond) passes++;
    else { fails++; console.log('FAIL  ' + name + (detail !== undefined ? '  ' + JSON.stringify(detail) : '')); }
}
function slash(p) { return p.split(path.sep).join('/'); }

(async function main() {
    var t = await harness.open(playwright, CHROME, 'capture_gallery');
    var page = t.page;

    // Two capture files where the store keeps them (a temp copy of the test photos).
    var capDir = path.join(t.out, 'capture_gallery_cache', '01__AppCache__ViewportCaptures');
    fs.mkdirSync(capDir, { recursive: true });
    var CAP1 = slash(path.join(capDir, 'CAP_3fa9c1d2__ViewportCapture__.png'));
    var CAP2 = slash(path.join(capDir, 'CAP_0b1c2d3e__ViewportCapture__.png'));
    var CAP3 = slash(path.join(capDir, 'CAP_aa00bb11__ViewportCapture__.png'));
    fs.copyFileSync(path.join(t.out, 'capture_gallery_house_small.png'), CAP1);
    fs.copyFileSync(path.join(t.out, 'capture_gallery_house.png'), CAP2);
    fs.copyFileSync(path.join(t.out, 'capture_gallery_house_small.png'), CAP3);
    var CAPTIONS = {};
    CAPTIONS[CAP1] = 'Viewport Capture 01';
    CAPTIONS[CAP2] = 'Viewport Capture 02';
    CAPTIONS[CAP3] = 'Viewport Capture 03';

    function state() {
        return page.evaluate(function() {
            var c = window.Na__ImageViewer__Core, el = function(id) { return document.getElementById(id); };
            var thumbs = Array.prototype.map.call(document.querySelectorAll('#naImageViewer_thumbs .naImageViewer__ThumbCaption'), function(e) { return e.textContent; });
            return {
                gallery: c.getGallery(), key: c.getImageKey(), index: c.getIndex(), size: c.getImageSize(),
                photos: el('naImageViewer_countPhotos').textContent, captures: el('naImageViewer_countCaptures').textContent,
                photosOn: el('naImageViewer_tabPhotos').getAttribute('aria-selected'), capturesOn: el('naImageViewer_tabCaptures').getAttribute('aria-selected'),
                empty: el('naImageViewer_galleryEmpty').hidden ? '' : el('naImageViewer_galleryEmpty').textContent,
                meta: el('naImageViewer_meta').textContent, thumbs: thumbs, caption: c.getImageCaption()
            };
        });
    }
    function waitLoaded(w) { return page.waitForFunction(function(width) { return window.Na__ImageViewer__Core.getImageSize().w === width; }, w); }

    // 1. The Capture tile
    var tiles = await page.evaluate(function() {
        return Array.prototype.map.call(document.querySelectorAll('#naImageViewer_toolHome > button'), function(b) { return b.id || b.getAttribute('data-toolset-open'); });
    });
    check('the Capture tile follows Markup on the home row', tiles.indexOf('naImageViewer_btnCapture') === tiles.indexOf('naImageViewer_btnMarkup') + 1, tiles);
    var tile = await page.evaluate(function() {
        var b = document.getElementById('naImageViewer_btnCapture');
        return { label: b.querySelector('.naImageViewer__TileLabel').textContent, svg: !!b.querySelector('.naImageViewer__TileIcon svg'), shown: b.offsetParent !== null };
    });
    check('it reads Capture with its icon', tile.label === 'Capture' && tile.svg && tile.shown, tile);

    // 2. The tabs, Photos open
    var s = await state();
    check('Photos is open with its count', s.gallery === 'photos' && s.photosOn === 'true' && s.capturesOn === 'false' && s.photos === '2', s);
    check('Captures starts empty', s.captures === '0' && s.empty === '', s);
    var photoKey = s.key;

    // 3. An empty Captures gallery
    var heard = [];
    await page.evaluate(function() {
        window.__galleries = [];
        window.__forgotten = [];
        window.Na__ImageViewer__Core.onGalleryChanged(function(name) { window.__galleries.push(name); });
        window.Na__ImageViewer__Core.onImageForgotten(function(key) { window.__forgotten.push(key); });
    });
    await page.click('#naImageViewer_tabCaptures');
    s = await state();
    check('the Captures tab opens it', s.gallery === 'captures' && s.capturesOn === 'true' && s.photosOn === 'false', s);
    check('empty: no picture, no key', s.key === '' && s.index === -1 && s.size.w === 0 && s.thumbs.length === 0, s);
    check('empty: it says what fills it', /Capture takes one/.test(s.empty) && /No viewport captures/.test(s.meta), s);
    // The canvas read back would be tainted by the photo drawn earlier: look at it instead.
    await page.evaluate(function() { window.Na__ImageViewer__Core.requestDraw(); window.Na__ImageViewer__Core.resize(); });
    var box = await page.evaluate(function() { var r = window.Na__ImageViewer__Core.getCanvas().getBoundingClientRect(); return { x: r.left, y: r.top, w: r.width, h: r.height }; });
    var shot = harness.decodePng(await page.screenshot({ clip: { x: box.x, y: box.y, width: box.w, height: box.h } }));
    var first = shot.px(5, 5).join(','), same = true;
    for (var gx = 1; gx < 10; gx++) for (var gy = 1; gy < 10; gy++) if (shot.px(shot.w * gx / 10, shot.h * gy / 10).join(',') !== first) same = false;
    check('empty: the canvas is clear, even after a redraw', same, first);
    if (SHOTS) await page.screenshot({ path: path.join(SHOTS, 'captures_empty.png'), clip: { x: 0, y: 0, width: 700, height: 360 } });

    // 4. Photos comes back on the photo it was on
    await page.click('#naImageViewer_tabPhotos');
    await waitLoaded(4032);
    s = await state();
    check('Photos comes back on its photo', s.gallery === 'photos' && s.key === photoKey, s);

    // 5. The captures arrive (CaptureGallery.js gives them); one is selected, which opens Captures
    await page.evaluate(function(a) { window.Na__ImageViewer__Core.setGalleryImages('captures', a.list, { captions: a.captions }); }, { list: [CAP1, CAP2, CAP3], captions: CAPTIONS });
    s = await state();
    check('the count updates behind its tab', s.gallery === 'photos' && s.captures === '3' && s.key === photoKey, s);
    await page.evaluate(function(a) { window.Na__ImageViewer__Core.setGalleryImages('captures', a.list, { captions: a.captions, select: a.select }); }, { list: [CAP1, CAP2, CAP3], captions: CAPTIONS, select: CAP2 });
    await waitLoaded(4032);
    s = await state();
    check('selecting a capture opens Captures on it', s.gallery === 'captures' && s.key === CAP2 && s.index === 1, s);
    check('captions, not file names', s.thumbs.join('|') === 'Viewport Capture 01|Viewport Capture 02|Viewport Capture 03' && s.caption === 'Viewport Capture 02' && s.meta.indexOf('Viewport Capture 02') >= 0, s);
    var listed = await page.evaluate(function() { return window.Na__ImageViewer__Core.getImages(); });
    check('the tools see the captures as the images', listed.join('|') === [CAP1, CAP2, CAP3].join('|'), listed);
    check('the photos are kept behind their tab', (await page.evaluate(function() { return window.Na__ImageViewer__Core.getGalleryImages('photos').length; })) === 2);
    if (SHOTS) await page.screenshot({ path: path.join(SHOTS, 'captures_three.png'), clip: { x: 0, y: 0, width: 700, height: 560 } });

    // 6. A new list keeps the capture on show
    await page.evaluate(function(a) { window.Na__ImageViewer__Core.setGalleryImages('captures', a.list, { captions: a.captions }); }, { list: [CAP3, CAP2, CAP1], captions: CAPTIONS });
    s = await state();
    check('a new list keeps the picture on show', s.key === CAP2 && s.index === 1, s);

    // 7. Forgetting the capture on show: listeners hear it once, the next one shows
    await page.evaluate(function(a) { window.Na__ImageViewer__Core.setGalleryImages('captures', a.list, { captions: a.captions }); }, { list: [CAP1, CAP2, CAP3], captions: CAPTIONS });
    await page.evaluate(function() { window.Na__ImageViewer__Core.pushHistory(); });
    check('the capture on show has a history', await page.evaluate(function() { return !document.getElementById('naImageViewer_btnUndo').disabled; }));
    var forgot = await page.evaluate(function(k) { return window.Na__ImageViewer__Core.forgetImage(k); }, CAP2);
    await waitLoaded(1008);
    s = await state();
    var heardKeys = await page.evaluate(function() { return window.__forgotten.slice(); });
    check('forgetting tells each listener once, with the key', forgot === true && heardKeys.length === 1 && heardKeys[0] === CAP2, heardKeys);
    check('the next capture shows', s.key === CAP3 && s.captures === '2' && s.thumbs.join('|') === 'Viewport Capture 01|Viewport Capture 03', s);
    var redo = await page.evaluate(function(k) { return document.getElementById('naImageViewer_btnUndo').disabled; });
    check('the history of the next capture is its own', redo === true);
    check('an unknown key is refused quietly', (await page.evaluate(function(k) { return window.Na__ImageViewer__Core.forgetImage(k); }, CAP2)) === false);

    // The forgotten picture's history went with it: brought back under the same path, it starts clean
    await page.evaluate(function(a) { window.Na__ImageViewer__Core.setGalleryImages('captures', a.list, { captions: a.captions, select: a.select }); }, { list: [CAP1, CAP2, CAP3], captions: CAPTIONS, select: CAP2 });
    await waitLoaded(4032);
    check('a forgotten picture\'s history went with it', await page.evaluate(function() { return document.getElementById('naImageViewer_btnUndo').disabled; }));
    await page.evaluate(function(k) { window.Na__ImageViewer__Core.forgetImage(k); }, CAP2);
    await waitLoaded(1008);

    // 8. Forget the last one shown: the one before; then none: empty
    await page.evaluate(function(k) { window.Na__ImageViewer__Core.forgetImage(k); }, CAP3);
    await waitLoaded(1008);
    s = await state();
    check('the last capture gone: the one before shows', s.key === CAP1 && s.captures === '1', s);
    await page.evaluate(function(k) { window.Na__ImageViewer__Core.forgetImage(k); }, CAP1);
    s = await state();
    check('the last of all gone: empty again', s.key === '' && s.captures === '0' && /Capture takes one/.test(s.empty), s);

    // 9. The Folder button's list opens Photos
    await page.evaluate(function() { document.getElementById('naImageViewer_btnChoose').onclick = null; });
    await page.click('#naImageViewer_btnChoose');
    var list = await page.evaluate(function() { return window.Na__ImageViewer__Core.getGalleryImages('photos'); });
    await page.evaluate(function(l) { window.SKP_onFolderChosen(l); }, list);
    await waitLoaded(4032);
    s = await state();
    check('a chosen folder opens Photos', s.gallery === 'photos' && s.key === list[0], s);

    // 10. Without the Folder button (the model's folder as the dialog opens), Captures stays open
    await page.click('#naImageViewer_tabCaptures');
    await page.evaluate(function(l) { window.SKP_onFolderChosen(l); }, list);
    s = await state();
    check('the model\'s folder waits behind Photos', s.gallery === 'captures' && s.photos === '2', s);
    var galleries = await page.evaluate(function() { return window.__galleries.slice(); });
    check('every gallery change is heard', galleries.join(',') === 'captures,photos,captures,photos,captures', galleries);

    // 11. Remembered next time
    await page.reload();
    await page.waitForFunction(function() { return !!window.Na__ImageViewer__Core; });
    s = await state();
    check('the last tab is remembered', s.gallery === 'captures' && s.capturesOn === 'true', s);

    // ---- M3: CaptureGallery.js, with window.sketchup the harness's recorder ----
    function rubyList(caps, extra) {
        return page.evaluate(function(a) {
            var data = { captures: a.caps.map(function(p) { return { path: p, caption: a.captions[p], key: 'capture:x', number: 1, width: 1, height: 1 }; }) };
            Object.keys(a.extra || {}).forEach(function(k) { data[k] = a.extra[k]; });
            window.Na__ImageViewer__OnCapturesListed(data);
        }, { caps: caps, captions: CAPTIONS, extra: extra || null });
    }
    function calls(fn) { return page.evaluate(function(f) { return window.__calls.filter(function(c) { return c[0] === f; }).map(function(c) { return c[1]; }); }, fn); }
    function waitImage(p) {
        return page.waitForFunction(function(q) {
            var c = window.Na__ImageViewer__Core, img = c.getImage();
            return c.getImageKey() === q && img && img.complete && img.naturalWidth > 0 && c.getImageSize().w === img.naturalWidth;
        }, p);
    }
    function buttons() {
        return page.evaluate(function() {
            var b = function(id) { var e = document.getElementById(id); return { hidden: e.hidden, disabled: e.disabled, text: e.textContent.trim(), title: e.title }; };
            return { send: b('naImageViewer_btnSendCapture'), del: b('naImageViewer_btnDeleteCapture'), photoSend: b('naImageViewer_btnSendNotepad'),
                     save: b('naImageViewer_btnSaveImage'), snap: b('naImageViewer_btnSnapshotNotepad') };
        });
    }
    // Ruby's read_image_data, answered from the file (a canvas the file taints is baked again from its bytes)
    async function answerImageData() {
        var asked = await calls('read_image_data');
        var p = asked[asked.length - 1];
        var data = 'data:image/png;base64,' + fs.readFileSync(p).toString('base64');
        await page.evaluate(function(a) { window.Na__ImageViewer__OnImageData({ path: a.p, data: a.data }); }, { p: p, data: data });
        return p;
    }
    async function sentPicture(id) {
        await page.waitForFunction(function(n) { return window.__calls.filter(function(c) { return c[0] === 'notepad_snapshot_part'; }).length > n; }, id);
        var parts = (await calls('notepad_snapshot_part')).slice(id).map(function(j) { return JSON.parse(j); });
        var first = parts[0];
        var mine = parts.filter(function(x) { return x.id === first.id; }).sort(function(a, b) { return a.index - b.index; });
        return { meta: first, count: mine.length, png: harness.decodePng(Buffer.from(mine.map(function(x) { return x.data; }).join(''), 'base64')) };
    }

    // 12. Ruby's list; the Folder button does not light for an empty Captures gallery while there are photos
    await page.evaluate(function(l) { window.SKP_onFolderChosen(l); }, list);
    await rubyList([]);
    await page.evaluate(function() { window.Na__ImageViewer__Core.setGallery('captures'); });   // <-- On its own feet: a fault above leaves no other tab
    var glow = await page.evaluate(function() { return document.getElementById('naImageViewer_btnChoose').classList.contains('naImageViewer__Btn--primary'); });
    check('an empty Captures gallery does not light the Folder button', glow === false);
    var bt = await buttons();
    check('Captures with nothing in it: its buttons show but wait', !bt.send.hidden && bt.send.disabled && !bt.del.hidden && bt.del.disabled, bt);
    await page.evaluate(function() { window.__forgotten = []; window.Na__ImageViewer__Core.onImageForgotten(function(k) { window.__forgotten.push(k); }); });
    await rubyList([CAP1, CAP2]);
    await waitImage(CAP1);
    s = await state();
    check('Ruby\'s list fills Captures, the first shown', s.captures === '2' && s.key === CAP1 && s.thumbs.join('|') === 'Viewport Capture 01|Viewport Capture 02', s);
    bt = await buttons();
    check('in Captures: the capture\'s Send and Delete', !bt.send.hidden && !bt.send.disabled && !bt.del.hidden && !bt.del.disabled, bt);
    check('in Captures: no photo Send, no Save Image; Snapshot stays', bt.photoSend.hidden && bt.save.hidden && !bt.snap.hidden, bt);

    // 13. The Capture tile
    await page.click('#naImageViewer_btnCapture');
    await page.click('#naImageViewer_btnCapture');
    var tileState = await page.evaluate(function() {
        var b = document.getElementById('naImageViewer_btnCapture');
        return { label: b.querySelector('.naImageViewer__TileLabel').textContent, busy: b.classList.contains('naImageViewer__Tile--busy') };
    });
    check('the tile asks Ruby once, however often it is pressed', (await calls('capture_viewport')).length === 1);
    check('the tile shows it is capturing', tileState.label === 'Capturing' && tileState.busy, tileState);
    await rubyList([CAP1, CAP2, CAP3], { select: CAP3, open: true, taken: { ok: true, path: CAP3 } });
    await waitImage(CAP3);
    s = await state();
    var mk = await page.evaluate(function() { return window.Na__ImageViewer__Markup.inspect(); });
    check('the new capture opens in Captures', s.gallery === 'captures' && s.key === CAP3 && s.captures === '3', s);
    check('with Markup on and the pen chosen', mk.active === true && mk.tool === 'pen', { active: mk.active, tool: mk.tool });
    tileState = await page.evaluate(function() { var b = document.getElementById('naImageViewer_btnCapture'); return { label: b.querySelector('.naImageViewer__TileLabel').textContent, busy: b.classList.contains('naImageViewer__Tile--busy') }; });
    check('the tile is ready again', tileState.label === 'Capture' && !tileState.busy, tileState);
    await page.click('#naImageViewer_btnCapture');
    await rubyList([CAP1, CAP2, CAP3], { taken: { ok: false, message: 'Capture failed: SketchUp could not write the viewport image.' } });
    tileState = await page.evaluate(function() { var l = document.querySelector('#naImageViewer_btnCapture .naImageViewer__TileLabel'); return { label: l.textContent, title: l.title, busy: document.getElementById('naImageViewer_btnCapture').classList.contains('naImageViewer__Tile--busy') }; });
    s = await state();
    check('a failed capture is said on the tile, the capture on show stays', tileState.label === 'Failed' && /could not write/.test(tileState.title) && !tileState.busy && s.key === CAP3, [tileState, s.key]);

    // 14. Send to Notepad, marked: the whole capture at its own size, every mark baked in
    await page.click('#naImageViewer_btnFit');
    var a1 = await t.h.screenOf({ x: -200, y: -100 }), a2 = await t.h.screenOf({ x: 200, y: 100 });
    await page.mouse.move(a1.x, a1.y);
    await page.mouse.down();
    await page.mouse.move((a1.x + a2.x) / 2, (a1.y + a2.y) / 2, { steps: 8 });
    await page.mouse.move(a2.x, a2.y, { steps: 8 });
    await page.mouse.up();
    var parts0 = (await calls('notepad_snapshot_part')).length;
    var asked0 = (await calls('read_image_data')).length;
    await page.click('#naImageViewer_btnSendCapture');
    if ((await calls('read_image_data')).length > asked0) check('a tainted capture is read from its bytes', (await answerImageData()) === CAP3);
    var sent = await sentPicture(parts0);
    check('Send: named and captioned as a Marked Up capture', sent.meta.name === 'CAP_aa00bb11__MarkedUp__.png' && sent.meta.caption === 'Marked Up: Viewport Capture 03' &&
          sent.meta.which === 'capture' && sent.meta.marked === true, sent.meta.name + ' / ' + sent.meta.caption);
    check('Send: the capture at its own size', sent.png.w === 1008 && sent.png.h === 756, [sent.png.w, sent.png.h]);
    var orig = harness.decodePng(fs.readFileSync(CAP3));
    var mid = sent.png.px(504, 378), was = orig.px(504, 378);
    check('Send: the mark is baked in', Math.abs(mid[0] - was[0]) + Math.abs(mid[1] - was[1]) + Math.abs(mid[2] - was[2]) > 60, [mid, was]);
    check('Send: elsewhere the capture is untouched', orig.px(50, 50).join(',') === sent.png.px(50, 50).join(','), [orig.px(50, 50), sent.png.px(50, 50)]);
    await page.evaluate(function() { window.Na__ImageViewer__OnSentToNotepad({ ok: true, which: 'capture', message: 'CAP_aa00bb11__MarkedUp__.png: sent to the Notepad.' }); });
    bt = await buttons();
    check('Ruby\'s answer lands on the capture\'s Send', bt.send.text === 'Sent' && bt.snap.text !== 'Sent', [bt.send.text, bt.snap.text]);
    await page.evaluate(function() { window.Na__ImageViewer__OnSentToNotepad({ ok: true, which: 'snapshot', message: 'x: sent' }); });
    bt = await buttons();
    check('the Snapshot\'s answer still lands on the Snapshot', bt.snap.text === 'Sent', bt.snap.text);
    s = await state();
    check('the capture stays in the gallery after a Send', s.captures === '3' && s.key === CAP3, s);

    // 15. Send to Notepad, not marked
    await page.evaluate(function(p) { window.Na__ImageViewer__Core.setGallery('captures', { select: p }); }, CAP1);
    await waitImage(CAP1);
    parts0 = (await calls('notepad_snapshot_part')).length;
    asked0 = (await calls('read_image_data')).length;
    await page.click('#naImageViewer_btnSendCapture');
    if ((await calls('read_image_data')).length > asked0) await answerImageData();
    sent = await sentPicture(parts0);
    check('Send, nothing drawn: a plain capture, its caption its name', sent.meta.name === 'CAP_3fa9c1d2__ViewportCapture__.png' && sent.meta.caption === 'Viewport Capture 01' && sent.meta.marked === false, sent.meta.name + ' / ' + sent.meta.caption);

    // 15b. Only a polygon on it (board post 8: polygons count as marks): still a Marked Up capture
    if (await page.evaluate(function() { return typeof window.Na__ImageViewer__OnVectorLoaded === 'function'; })) {
        await page.evaluate(function(p) {
            var m = {}; m[p] = { w: 1008, h: 756, polygons: [{ k: 'pg', c: '#2f9e44', a: 0.25, w: 1, p: [300, 250, 700, 250, 500, 500] }] };
            window.Na__ImageViewer__OnVectorLoaded(m);
            window.Na__ImageViewer__Core.setGallery('captures', { select: p });
        }, CAP2);
        await waitImage(CAP2);
        parts0 = (await calls('notepad_snapshot_part')).length;
        asked0 = (await calls('read_image_data')).length;
        await page.click('#naImageViewer_btnSendCapture');
        if ((await calls('read_image_data')).length > asked0) await answerImageData();
        sent = await sentPicture(parts0);
        check('Send, only a polygon on it: still Marked Up', sent.meta.name === 'CAP_0b1c2d3e__MarkedUp__.png' && sent.meta.caption === 'Marked Up: Viewport Capture 02' && sent.meta.marked === true, sent.meta.name + ' / ' + sent.meta.caption);
        await page.evaluate(function(p) { window.Na__ImageViewer__Core.setGallery('captures', { select: p }); }, CAP1);
        await waitImage(CAP1);
    } else {
        check('the polygon tool is in the page', false);
    }

    // 16. Delete: Ruby asks; the page forgets only on ok (board post 7)
    await page.click('#naImageViewer_btnDeleteCapture');
    var del = await calls('capture_delete');
    s = await state();
    check('Delete asks Ruby with the capture\'s path, and forgets nothing yet', del.length === 1 && del[0] === CAP1 && s.captures === '3' && (await page.evaluate(function() { return window.__forgotten.length; })) === 0, [del, s.captures]);
    await page.evaluate(function(p) { window.Na__ImageViewer__OnCaptureDeleted({ ok: false, cancelled: true, path: p, message: 'Not deleted.' }); }, CAP1);
    bt = await buttons(); s = await state();
    check('a No keeps it quietly', s.captures === '3' && s.key === CAP1 && bt.del.text === 'Delete', [s.captures, bt.del.text]);
    await page.evaluate(function(p) { window.Na__ImageViewer__OnCaptureDeleted({ ok: false, path: p, message: 'Not deleted: the model is read only.' }); }, CAP1);
    bt = await buttons(); s = await state();
    check('a failed delete is said, the capture kept', s.captures === '3' && bt.del.text === 'Not deleted' && /read only/.test(bt.del.title), [s.captures, bt.del]);
    await page.evaluate(function(p) { window.Na__ImageViewer__OnCaptureDeleted({ ok: true, path: p, key: 'capture:cap_3fa9c1d2', message: 'Viewport Capture 01 deleted.' }); }, CAP1);
    await waitImage(CAP2);
    s = await state();
    var forgotten = await page.evaluate(function() { return window.__forgotten.slice(); });
    check('on ok the capture is forgotten and the next shows', forgotten.join('|') === CAP1 && s.captures === '2' && s.key === CAP2, [forgotten, s.captures, s.key]);
    await rubyList([CAP2, CAP3]);
    forgotten = await page.evaluate(function() { return window.__forgotten.slice(); });
    check('Ruby\'s list after it changes nothing more', forgotten.length === 1 && (await state()).key === CAP2);

    // 17. An undo in SketchUp: the capture comes back; an undone capture goes
    await rubyList([CAP1, CAP2, CAP3]);
    s = await state();
    check('an undone delete: the capture is back, the one on show stays', s.captures === '3' && s.key === CAP2 && s.thumbs[0] === 'Viewport Capture 01', s);
    await rubyList([CAP1, CAP2]);
    s = await state();
    forgotten = await page.evaluate(function() { return window.__forgotten.slice(); });
    check('an undone capture is forgotten', s.captures === '2' && forgotten.indexOf(CAP3) >= 0, [s.captures, forgotten]);

    // 18. Back to Photos: the photo's buttons
    await page.click('#naImageViewer_tabPhotos');
    bt = await buttons();
    check('in Photos: no capture buttons; the photo\'s Send and Save Image', bt.send.hidden && bt.del.hidden && !bt.photoSend.hidden && !bt.save.hidden, bt);

    // 19. getExportImage (for B's highlighter): the picture the export draws, only while it draws
    await page.evaluate(function(p) { window.Na__ImageViewer__Core.setGallery('captures', { select: p }); }, CAP2);
    await waitImage(CAP2);
    var ex = await page.evaluate(function() {
        var core = window.Na__ImageViewer__Core, seen = [];
        core.registerOverlay(function() { if (core.isExporting()) seen.push(core.getExportImage()); });
        var clean = new Image(); clean.width = 1; clean.height = 1;
        var outside = core.getExportImage();
        core.renderExport();
        core.renderExport(clean);
        core.renderView(clean);
        return { outside: outside, n: seen.length, own: seen[0] === core.getImage(), cleanExport: seen[1] === clean, cleanView: seen[2] === clean, after: core.getExportImage() };
    });
    check('getExportImage: nothing outside an export', ex.outside === null && ex.after === null, ex);
    check('getExportImage: the photo itself, or the clean copy an export was given', ex.n === 3 && ex.own && ex.cleanExport && ex.cleanView, ex);

    check('no page errors', t.errors.length === 0, t.errors);
    await t.browser.close();
    console.log(passes + ' passed, ' + fails + ' failed');
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.error(e); process.exit(2); });
