/* Clip (contract 4.10), in headless Chromium.
 *
 * node tests/clip.ui.test.js <playwright> <chrome.exe>
 * Adam, 11-Dec-2026: "Add a current view to markup (give it shorter name for
 * button), so whatever your zoomed in on here is cropped and passed as a image
 * to the new markup tab, then navigate the menu to it".
 *  - the Clip button shows in Photos only
 *  - a clip is exactly the part of the photo on screen, at the photo's own
 *    pixels (checked against the photo file, pixel by pixel), turned as on
 *    screen, with its marks; the longest side kept within the store's limit
 *  - too big as PNG goes as JPEG; too big even then is refused, plainly
 *  - Ruby's answer: Captures, the clip selected, Markup open with the pen;
 *    a failure on the Clip button, never the Capture tile
 *  - a photo card's menu has Clip View to Captures
 * window.sketchup is the harness's recorder and the clipboard is the
 * harness's stub: nothing reaches SketchUp or Adam's clipboard.
 */
'use strict';
var path = require('path');
var fs = require('fs');
var harness = require('./perspective_ui_harness.js');
var playwright = require(process.argv[2] || 'playwright');
var CHROME = process.argv[3];

var passes = 0, fails = 0;
function check(name, cond, detail) {
    if (cond) passes++;
    else { fails++; console.log('FAIL  ' + name + (detail !== undefined ? '  ' + JSON.stringify(detail) : '')); }
}
function slash(p) { return p.split(path.sep).join('/'); }
function median(a) { var s = a.slice().sort(function(x, y) { return x - y; }); return s.length ? s[Math.floor(s.length / 2)] : 0; }

(async function main() {
    var t = await harness.open(playwright, CHROME, 'clip');
    var page = t.page;
    var PHOTOS = await page.evaluate(function() { return window.Na__ImageViewer__Core.getGalleryImages('photos'); });
    var PHOTO = harness.decodePng(fs.readFileSync(PHOTOS[0]));

    check('the clipboard is stubbed before anything is pressed', await page.evaluate(function() { return window.__clipboardStubbed === true; }));

    function calls(fn) { return page.evaluate(function(f) { return window.__calls.filter(function(c) { return c[0] === f; }).map(function(c) { return c[1]; }); }, fn); }
    function gallery() { return page.evaluate(function() { return window.Na__ImageViewer__CaptureGallery.inspect(); }); }
    async function waitFor(fn, arg, ms) {
        try { await page.waitForFunction(fn, arg, { timeout: ms || 6000 }); return true; } catch (_e) { return false; }
    }
    function waitImage(p) {
        return waitFor(function(q) {
            var c = window.Na__ImageViewer__Core, img = c.getImage();
            return c.getImageKey() === q && img && img.complete && img.naturalWidth > 0 && c.getImageSize().w === img.naturalWidth;
        }, p);
    }
    function waitCall(fn, n) {
        return waitFor(function(a) { return window.__calls.filter(function(c) { return c[0] === a.fn; }).length > a.n; }, { fn: fn, n: n || 0 });
    }
    // Ruby's read_image_data, answered from the file (the file taints the canvas, so the clip is drawn from its bytes)
    async function answerImageData(n) {
        if (!(await waitCall('read_image_data', n))) return null;
        var asked = await calls('read_image_data');
        var p = asked[asked.length - 1];
        var data = 'data:image/png;base64,' + fs.readFileSync(p).toString('base64');
        await page.evaluate(function(a) { window.Na__ImageViewer__OnImageData({ path: a.p, data: a.data }); }, { p: p, data: data });
        return p;
    }
    // Press Clip (or run `how`), answer the bytes if asked, and gather the clip's pieces
    async function clip(how) {
        var n = (await calls('capture_clip_part')).length, r0 = (await calls('read_image_data')).length;
        if (how) await how(); else await page.click('#naImageViewer_btnClip');
        var asked = await waitFor(function(a) {
            return window.__calls.filter(function(c) { return c[0] === 'read_image_data'; }).length > a.r || window.__calls.filter(function(c) { return c[0] === 'capture_clip_part'; }).length > a.n;
        }, { r: r0, n: n }, 10000);                                      // <-- The menu's route opens the photo first: a 4032 px decode can take seconds
        if (asked && (await calls('read_image_data')).length > r0) await answerImageData(r0);
        var whole = await waitFor(function(k) {
            var parts = window.__calls.filter(function(c) { return c[0] === 'capture_clip_part'; }).slice(k).map(function(c) { return JSON.parse(c[1]); });
            return parts.length > 0 && parts.filter(function(x) { return x.id === parts[0].id; }).length === parts[0].count;
        }, n, 20000);                                                    // <-- A clip decodes the 4032 px photo again: slow when other suites share the machine
        if (!whole) {
            console.log('NOTE  a clip never arrived whole: ' + JSON.stringify(await page.evaluate(function() {
                var b = document.getElementById('naImageViewer_btnClip');
                return { button: b && b.textContent.trim(), title: b && b.title, last: window.Na__ImageViewer__CaptureGallery.inspect().lastClip,
                         parts: window.__calls.filter(function(c) { return c[0] === 'capture_clip_part'; }).length };
            })));
            return null;
        }
        var parts = (await calls('capture_clip_part')).slice(n).map(function(j) { return JSON.parse(j); });
        var mine = parts.filter(function(x) { return x.id === parts[0].id; }).sort(function(a, b) { return a.index - b.index; });
        var bytes = Buffer.from(mine.map(function(x) { return x.data; }).join(''), 'base64');
        return { meta: parts[0], pieces: mine.length, bytes: bytes, png: parts[0].format === 'png' ? harness.decodePng(bytes) : null, info: (await gallery()).lastClip };
    }
    // Where each of a grid of clip pixels lies on the photo (the page's own view maths), and how far they differ from the file
    async function compare(c, skip) {
        var pts = await page.evaluate(function(a) {
            var core = window.Na__ImageViewer__Core, s = core.getImageSize(), out = [];
            for (var j = 0; j < 7; j++) for (var i = 0; i < 9; i++) {
                var cx = Math.floor((i + 0.5) * a.w / 9), cy = Math.floor((j + 0.5) * a.h / 7);
                var p = core.screenToImg(a.from.x0 + (cx + 0.5) / a.k, a.from.y0 + (cy + 0.5) / a.k);
                out.push({ cx: cx, cy: cy, ix: Math.floor(p.x + s.w / 2), iy: Math.floor(p.y + s.h / 2) });
            }
            return out;
        }, { w: c.png.w, h: c.png.h, from: c.info.from, k: c.info.scale });
        var diffs = [];
        pts.forEach(function(q) {
            if (q.ix < 2 || q.iy < 2 || q.ix >= PHOTO.w - 2 || q.iy >= PHOTO.h - 2) return;
            if (skip && skip(q)) return;
            var a = c.png.px(q.cx, q.cy), b = PHOTO.px(q.ix, q.iy);
            diffs.push(Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]) + Math.abs(a[2] - b[2]));
        });
        return { n: diffs.length, median: median(diffs), close: diffs.filter(function(d) { return d <= 40; }).length / Math.max(1, diffs.length) };
    }
    async function view() {
        return page.evaluate(function() {
            var c = window.Na__ImageViewer__Core, cv = c.getCanvas();
            return { zoom: c.getZoom(), rotation: c.getRotation(), w: cv.width, h: cv.height, key: c.getImageKey(), gallery: c.getGallery() };
        });
    }
    function clipBtn() {
        return page.evaluate(function() { var b = document.getElementById('naImageViewer_btnClip'); return b ? { hidden: b.hidden, disabled: b.disabled, text: b.textContent.trim(), title: b.title, icon: !!b.querySelector('.naImageViewer__BtnIcon svg') } : null; });
    }
    function listed(data) { return page.evaluate(function(d) { window.Na__ImageViewer__OnCapturesListed(d); }, data); }

    // 1. The button: Photos only
    var b = await clipBtn();
    check('Clip: on the bar in Photos, ready', b && !b.hidden && !b.disabled && b.text === 'Clip' && /own pixels/.test(b.title), b);
    check('Clip: its own icon (D\'s Icon__ImageViewer__ClipView__), before its word', b && b.icon && await page.evaluate(function() {
        var ic = document.querySelector('#naImageViewer_btnClip .naImageViewer__BtnIcon');
        return !!ic && ic.nextSibling && ic.nextSibling.nodeType === 3 && ic.getBoundingClientRect().width > 8;
    }), b);
    var room = [];
    for (var rw of [620, 650, 651, 680, 681, 780, 781, 821, 901, 955, 961]) {   // <-- Where the bar was full before Clip came, and each of Clip's own steps
        await page.setViewportSize({ width: rw, height: 700 });
        room.push(await page.evaluate(function(w) {
            var bar = document.querySelector('.naImageViewer__StatusBar');
            var ic = document.querySelector('#naImageViewer_btnClip .naImageViewer__BtnIcon');
            return { w: w, page: document.documentElement.scrollWidth > document.documentElement.clientWidth, bar: bar.scrollWidth > bar.clientWidth + 1,
                     icon: !!ic && getComputedStyle(ic).display !== 'none' };
        }, rw));
    }
    await page.setViewportSize(harness.VIEWPORT);
    check('Clip: the bar still never scrolls sideways', room.every(function(r) { return !r.page && !r.bar; }), room);
    check('Clip: the bar\'s icons go at 650 px and below, their words kept', room.every(function(r) { return r.icon === (r.w > 650); }), room);
    var capDir = path.join(t.out, 'clip_cache', '01__AppCache__ViewportCaptures');
    fs.mkdirSync(capDir, { recursive: true });
    var CAP1 = slash(path.join(capDir, 'CAP_5ee1c0de__ViewportCapture__.png'));
    fs.copyFileSync(PHOTOS[1], CAP1);
    await listed({ captures: [{ path: CAP1, caption: 'Viewport Capture 01', key: 'capture:cap_5ee1c0de', number: 1, width: 1008, height: 756 }], abilities: { clipboard: true, notepad: true } });
    await page.evaluate(function(p) { window.Na__ImageViewer__Core.setGallery('captures', { select: p }); }, CAP1);
    await waitImage(CAP1);
    b = await clipBtn();
    check('Clip: hidden in Captures', b.hidden === true, b);
    var refused = await page.evaluate(function() { return window.Na__ImageViewer__CaptureGallery.clip(); });
    check('Clip in Captures: nothing sent, said plainly', refused === null && (await calls('capture_clip_part')).length === 0 && /takes a photo/.test((await clipBtn()).title));
    await page.evaluate(function(p) { window.Na__ImageViewer__Core.setGallery('photos', { select: p }); }, PHOTOS[0]);
    await waitImage(PHOTOS[0]);
    b = await clipBtn();
    check('Clip: back in Photos, shown again', b && !b.hidden && !b.disabled, b);

    // 2. Zoomed in and panned, a polygon on the photo: exactly what is on screen, at the photo's own pixels
    await page.evaluate(function(p) {
        var m = {}; m[p] = { w: 4032, h: 3024, polygons: [{ k: 'pg', c: '#2f9e44', a: 0.25, w: 1, p: [1700, 1300, 2300, 1300, 2000, 1700] }] };
        if (typeof window.Na__ImageViewer__OnVectorLoaded === 'function') window.Na__ImageViewer__OnVectorLoaded(m);
    }, PHOTOS[0]);
    await page.click('#naImageViewer_btnFit');
    for (var z = 0; z < 4; z++) await page.click('#naImageViewer_btnZoomIn');
    await page.evaluate(function() { window.Na__ImageViewer__Core.panBy(120, -60); });
    var before = await view();
    var c1 = await clip();
    var after = await view();
    var again = await page.evaluate(function() { return window.Na__ImageViewer__CaptureGallery.clip(); });
    check('clip: a second press while it is clipping does nothing', again === null && (await calls('read_image_data')).length === 1 &&
          (await calls('capture_clip_part')).length === (c1 ? c1.pieces : 0), [again, (await calls('read_image_data')).length]);
    check('clip: sent whole, for this photo, as PNG', !!c1 && c1.meta.source === PHOTOS[0] && c1.meta.format === 'png' && c1.png && c1.png.w > 0, c1 && c1.meta && { source: c1.meta.source, format: c1.meta.format });
    if (c1 && c1.png) {
        var wantW = Math.round(before.w / before.zoom), wantH = Math.round(before.h / before.zoom);
        check('clip: the whole view, at the photo\'s own pixels (view size / zoom)', Math.abs(c1.png.w - wantW) <= 1 && Math.abs(c1.png.h - wantH) <= 1 &&
              Math.abs(c1.info.scale - 1 / before.zoom) < 1e-9, { got: [c1.png.w, c1.png.h], want: [wantW, wantH], zoom: before.zoom });
        check('clip: more pixels than the screen shows (zoomed out of native)', c1.png.w > before.w, [c1.png.w, before.w]);
        var inPoly = function(q) { return q.ix > 1650 && q.ix < 2350 && q.iy > 1250 && q.iy < 1750; };
        var cmp = await compare(c1, inPoly);
        check('clip: the photo\'s own pixels, where they are on screen', cmp.n >= 40 && cmp.median <= 15 && cmp.close >= 0.85, cmp);
        var poly = await page.evaluate(function(a) {
            var s = window.Na__ImageViewer__Core.imgToScreen({ x: 2000 - 2016, y: 1430 - 1512 });
            return { x: Math.round((s.x - a.from.x0) * a.k), y: Math.round((s.y - a.from.y0) * a.k) };
        }, { from: c1.info.from, k: c1.info.scale });
        var pa = c1.png.px(poly.x, poly.y), pb = PHOTO.px(2000, 1430);
        var tint = Math.abs(pa[0] - pb[0]) + Math.abs(pa[1] - pb[1]) + Math.abs(pa[2] - pb[2]);
        check('clip: the polygon is baked in, where it sits on the photo', tint > 20, { at: poly, clip: pa, photo: pb });
        check('clip: the view on screen is as it was', after.zoom === before.zoom && after.rotation === before.rotation && after.key === PHOTOS[0], [before, after]);
        check('clip: the Clip button reads Clipping until Ruby answers', (await clipBtn()).text === 'Clipping' && (await gallery()).clipBusy === true);
        await page.click('.naImageViewer__Thumb[data-path="' + PHOTOS[1] + '"]', { button: 'right' });
        var busyIcon = await page.evaluate(function() { return !!document.querySelector('#naImageViewer_cardMenu [data-action="clip"] .naImageViewer__CardMenuIcon svg'); });
        await page.keyboard.press('Escape');
        check('menu: the Clip icon even while the button says Clipping', busyIcon && (await clipBtn()).icon === false);
    }

    // 3. Ruby keeps it: Captures, the clip selected, Markup open with the pen
    var CLIP1 = slash(path.join(capDir, 'CAP_c11b0001__ViewportCapture__.png'));
    if (c1) fs.writeFileSync(CLIP1, c1.bytes);
    await listed({
        captures: [{ path: CAP1, caption: 'Viewport Capture 01', key: 'capture:cap_5ee1c0de', number: 1, width: 1008, height: 756 },
                   { path: CLIP1, caption: 'Clip 02: clip_house', key: 'capture:cap_c11b0001', number: 2, width: c1 ? c1.png.w : 10, height: c1 ? c1.png.h : 10 }],
        select: CLIP1, open: true, taken: { ok: true, kind: 'clip', path: CLIP1, caption: 'Clip 02: clip_house', message: 'Clip 02: clip_house made.' },
        abilities: { clipboard: true, notepad: true }, limits: { max_bytes: 12000000, max_edge: 4096 }
    });
    await waitImage(CLIP1);
    var v = await view();
    var mk = await page.evaluate(function() { return window.Na__ImageViewer__Markup.inspect(); });
    check('answer: the left bar on Captures, the clip selected', v.gallery === 'captures' && v.key === CLIP1, v);
    check('answer: Markup open with the pen', mk.active === true && mk.tool === 'pen', { active: mk.active, tool: mk.tool });
    check('answer: the Clip button itself again, icon and word', (await gallery()).clipBusy === false && (await clipBtn()).text === 'Clip' && (await clipBtn()).icon);
    var tile = await page.evaluate(function() { var l = document.querySelector('#naImageViewer_btnCapture .naImageViewer__TileLabel'); return l ? l.textContent : 'Capture'; });
    check('answer: the Capture tile untouched', tile === 'Capture', tile);
    await page.evaluate(function() { var mk = window.Na__ImageViewer__Markup; if (mk && mk.close) mk.close(); });

    // 4. Turned as on screen
    await page.evaluate(function(p) { window.Na__ImageViewer__Core.setGallery('photos', { select: p }); }, PHOTOS[0]);
    await waitImage(PHOTOS[0]);
    await page.click('#naImageViewer_btnFit');
    await page.click('#naImageViewer_btnRotateR');
    for (z = 0; z < 3; z++) await page.click('#naImageViewer_btnZoomIn');
    before = await view();
    var c2 = await clip();
    if (c2 && c2.png) {
        var cmp2 = await compare(c2, function(q) { return q.ix > 1650 && q.ix < 2350 && q.iy > 1250 && q.iy < 1750; });
        check('turned: the photo\'s own pixels, turned as on screen', Math.abs(before.rotation - Math.PI / 2) < 1e-9 && cmp2.n >= 40 && cmp2.median <= 15 && cmp2.close >= 0.85, cmp2);
        var flat = await page.evaluate(function(a) { var s = window.Na__ImageViewer__Core.imgToScreen({ x: -1800, y: -1300 }); return { x: (s.x - a.x0), y: (s.y - a.y0) }; }, c2.info.from);
        check('turned: the photo\'s top left lies at the clip\'s top right', flat.x > (c2.info.from.x1 - c2.info.from.x0) / 2 && flat.y < (c2.info.from.y1 - c2.info.from.y0) / 2, flat);
    } else check('turned: a clip was sent', false);
    await listed({ captures: [{ path: CAP1, caption: 'Viewport Capture 01', key: 'capture:cap_5ee1c0de', number: 1, width: 1008, height: 756 }], taken: { ok: false, kind: 'clip', message: 'Not clipped: the model said no.' } });

    // 5. A failure speaks on the Clip button and the foot line, never the Capture tile
    b = await clipBtn();
    var toast = await page.evaluate(function() { var el = document.getElementById('naImageViewer_cardMenuToast'); return el ? el.textContent : ''; });
    check('failure: the Clip button says so, with Ruby\'s words', b.text === 'Failed' && b.title === 'Not clipped: the model said no.' && toast === 'Not clipped: the model said no.', [b, toast]);
    check('failure: the Capture tile untouched', (await page.evaluate(function() { var l = document.querySelector('#naImageViewer_btnCapture .naImageViewer__TileLabel'); return l ? l.textContent : 'Capture'; })) === 'Capture');

    // 6. The store's limits: the longest side, then JPEG, then refused
    var DONE = { ok: true, kind: 'clip' };                               // <-- Ruby's answer, so the Clip button is free again
    await page.click('#naImageViewer_btnFit');
    await listed({ captures: [], limits: { max_bytes: 12000000, max_edge: 800 } });
    var c3 = await clip();
    check('limits: the longest side held to the store\'s edge', !!c3 && c3.png && Math.max(c3.png.w, c3.png.h) === 800, c3 && c3.png && [c3.png.w, c3.png.h]);
    check('limits: the whole view, scaled down to fit, never cropped', !!c3 && c3.png && c3.info.scale < 1 / (await view()).zoom &&
          Math.abs(c3.png.w - (c3.info.from.x1 - c3.info.from.x0) * c3.info.scale) <= 1 && Math.abs(c3.png.h - (c3.info.from.y1 - c3.info.from.y0) * c3.info.scale) <= 1,
          c3 && c3.info && { png: c3.png && [c3.png.w, c3.png.h], from: c3.info.from, scale: c3.info.scale });
    var pngBytes = c3 ? c3.bytes.length : 0;
    await listed({ captures: [], taken: DONE, limits: { max_bytes: pngBytes - 1, max_edge: 800 } });
    var c4 = await clip();
    check('limits: too big as PNG goes as JPEG, within the limit', !!c4 && c4.meta.format === 'jpg' && c4.bytes[0] === 0xFF && c4.bytes[1] === 0xD8 && c4.bytes.length < pngBytes,
          c4 && { format: c4.meta.format, bytes: c4.bytes.length, png: pngBytes });
    await listed({ captures: [], taken: DONE, limits: { max_bytes: 500, max_edge: 4096 } });
    var n5 = (await calls('capture_clip_part')).length, r5 = (await calls('read_image_data')).length;
    await page.click('#naImageViewer_btnClip');
    if (await waitCall('read_image_data', r5)) await answerImageData(r5);
    var said = await waitFor(function() { var e = document.getElementById('naImageViewer_btnClip'); return !!e && e.textContent.trim() === 'Failed'; });
    b = await clipBtn();
    check('limits: too big even as JPEG, refused plainly, nothing sent', said && (await calls('capture_clip_part')).length === n5 && /too big/.test(b.title), b);
    await listed({ captures: [], taken: DONE, limits: { max_bytes: 12000000, max_edge: 4096 } });

    // 7. A photo card's menu: Clip View to Captures, on that card's photo
    await page.click('.naImageViewer__Thumb[data-path="' + PHOTOS[1] + '"]', { button: 'right' });
    var items = await page.evaluate(function() { return Array.prototype.map.call(document.querySelectorAll('#naImageViewer_cardMenu .naImageViewer__CardMenuItem'), function(e) { return [e.getAttribute('data-action'), e.textContent.trim(), e.getAttribute('aria-disabled')]; }); });
    var item = items.filter(function(x) { return x[0] === 'clip'; })[0];
    check('menu: a photo card has Clip View to Captures, ready', !!item && item[1] === 'Clip View to Captures' && item[2] !== 'true', items);
    var cols = await page.evaluate(function() {
        return Array.prototype.map.call(document.querySelectorAll('#naImageViewer_cardMenu .naImageViewer__CardMenuItem'), function(e) {
            var slot = e.querySelector('.naImageViewer__CardMenuIcon');
            return { a: e.getAttribute('data-action'), slot: !!slot, svg: !!(slot && slot.querySelector('svg')), x: Math.round(e.lastChild.nodeType === 3 ? (function() { var r = document.createRange(); r.selectNodeContents(e.lastChild); return r.getBoundingClientRect().left; })() : 0) };
        });
    });
    check('menu: Clip View to Captures shows the Clip icon; only it', cols.filter(function(c) { return c.svg; }).map(function(c) { return c.a; }).join() === 'clip', cols);
    check('menu: every row keeps the icon column, so the words line up', cols.every(function(c) { return c.slot && c.x === cols[0].x; }), cols);
    var c6 = await clip(async function() { await page.click('#naImageViewer_cardMenu [data-action="clip"]', { timeout: 3000 }); });
    check('menu: it opens that photo and clips it', !!c6 && c6.meta.source === PHOTOS[1] && (await view()).key === PHOTOS[1], c6 && c6.meta.source);

    var errs = t.errors.filter(function(e) { return !/favicon/i.test(e); });
    check('no page errors', errs.length === 0, errs);
    await t.browser.close();
    console.log(passes + ' passed, ' + fails + ' failed');
    if (fails) process.exitCode = 1;
})().catch(function(e) { console.log('FAIL  the suite stopped: ' + (e && e.stack || e)); console.log(passes + ' passed, ' + (fails + 1) + ' failed'); process.exit(1); });
