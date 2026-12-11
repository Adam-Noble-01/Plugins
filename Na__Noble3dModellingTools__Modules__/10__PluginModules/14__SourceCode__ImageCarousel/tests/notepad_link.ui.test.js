/* Send to Notepad and Snapshot to Notepad in the real Image Viewer dialog, in headless Chromium.
 *
 * node tests/notepad_link.ui.test.js <playwright> <chrome.exe>
 * On the synthetic house photo (4032 x 3024, flat sky above the house):
 *  - both buttons in the status bar, named, short words in a narrow window
 *  - Send to Notepad asks Ruby with the photo's path
 *  - Snapshot with no marks: one PNG of the photo as it is on screen, cropped
 *    to the photo, no caption, named __Snapshot__
 *  - zoomed in: the PNG is the view, the zoom gone into it
 *  - a pen stroke: marked, caption "Marked Up: <photo> at <zoom>%", named
 *    __MarkedUp__, the stroke's colour in the PNG where it is on screen
 *  - a picture too big for one piece goes in several, in order
 *  - a canvas the photo taints: the photo's bytes are read (read_image_data)
 *    and the snapshot still goes; Save Image still gets its own answer
 *  - Ruby's answer flashes the button and its words come back; Ruby's
 *    request (the Notepad's Fetch Snapshot) bakes the same way
 *  - no page errors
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
function near(a, b, tol) { return Math.abs(a - b) <= tol; }

(async function main() {
    var t = await harness.open(playwright, CHROME, 'notepad');
    var page = t.page, h = t.h;
    var photo = await page.evaluate(function() { return window.Na__ImageViewer__Core.getImageKey(); });
    var photoData = 'data:image/png;base64,' + fs.readFileSync(photo).toString('base64');

    // Ruby's read_image_data answers with the photo's bytes, as the dialog's Ruby does.
    await page.evaluate(function(data) {
        window.__photo1 = data;
        var old = window.sketchup;
        window.sketchup = new Proxy({}, {
            get: function(_t, fn) {
                if (fn === 'read_image_data') return function(arg) {
                    window.__calls.push([fn, arg]);
                    setTimeout(function() { window.Na__ImageViewer__OnImageData({ path: arg, data: data }); }, 10);
                };
                return old[fn];
            }
        });
    }, photoData);

    async function settle() {
        await page.evaluate(function() { return new Promise(function(r) { requestAnimationFrame(function() { requestAnimationFrame(r); }); }); });
    }
    function calls(name) {
        return page.evaluate(function(n) { return window.__calls.filter(function(c) { return c[0] === n; }).map(function(c) { return c[1]; }); }, name);
    }
    async function clearCalls() { await page.evaluate(function() { window.__calls.length = 0; }); }
    // Every piece sent since the calls were cleared, put back together per picture.
    async function snapshots() {
        var parts = (await calls('notepad_snapshot_part')).map(function(j) { return JSON.parse(j); });
        var byId = {};
        parts.forEach(function(p) { (byId[p.id] = byId[p.id] || []).push(p); });
        return Object.keys(byId).map(function(id) {
            var list = byId[id];
            var ordered = list.slice().sort(function(a, b) { return a.index - b.index; });
            var data = ordered.map(function(p) { return p.data; }).join('');
            var png = harness.decodePng(Buffer.from(data, 'base64'));
            return { id: id, parts: list, count: list[0].count, inOrder: list.every(function(p, i) { return p.index === i; }),
                     name: list[0].name, caption: list[0].caption, marked: list[0].marked, png: png };
        });
    }
    async function snapOnce() {
        await clearCalls();
        await page.click('#naImageViewer_btnSnapshotNotepad');
        await page.waitForFunction(function() { return window.__calls.some(function(c) { return c[0] === 'notepad_snapshot_part'; }); }, null, { timeout: 5000 }).catch(function() {});
        await page.waitForTimeout(50);
        var all = await snapshots();
        return all[0] || null;
    }
    // Where the photo is on screen, in canvas pixels.
    function photoBox() {
        return page.evaluate(function() {
            var c = window.Na__ImageViewer__Core, s = c.getImageSize();
            var a = c.imgToScreen({ x: -s.w / 2, y: -s.h / 2 }), b = c.imgToScreen({ x: s.w / 2, y: s.h / 2 });
            var cv = c.getCanvas();
            return { x0: Math.min(a.x, b.x), y0: Math.min(a.y, b.y), x1: Math.max(a.x, b.x), y1: Math.max(a.y, b.y), w: cv.width, h: cv.height, zoom: c.getZoom() };
        });
    }

    // ---------------------------------------------------------------- the buttons
    var bar = await page.$$eval('.naImageViewer__StatusBar button', function(els) { return els.map(function(e) { return e.id; }); });
    check('Snapshot and Send come first in the status bar', bar.slice(0, 2).join() === 'naImageViewer_btnSnapshotNotepad,naImageViewer_btnSendNotepad', bar);
    var words = await page.$eval('#naImageViewer_btnSnapshotNotepad', function(b) { return { text: b.innerText.trim(), title: b.title }; });
    check('Snapshot to Notepad is named, with a tooltip', words.text === 'Snapshot to Notepad' && /zoom, dimensions, marks/.test(words.title), words);
    await page.setViewportSize({ width: 640, height: 700 });
    await settle();
    var narrow = await page.evaluate(function() {
        return { snap: document.getElementById('naImageViewer_btnSnapshotNotepad').innerText.trim(),
                 send: document.getElementById('naImageViewer_btnSendNotepad').innerText.trim(),
                 scrolls: document.documentElement.scrollWidth > document.documentElement.clientWidth };
    });
    check('a narrow window: short words, no sideways scroll', narrow.snap === 'Snapshot' && narrow.send === 'Send Photo' && !narrow.scrolls, narrow);
    await page.setViewportSize(harness.VIEWPORT);
    await settle();

    // ---------------------------------------------------------------- Send to Notepad
    await clearCalls();
    await page.click('#naImageViewer_btnSendNotepad');
    var sent = await calls('send_to_notepad');
    check('Send to Notepad asks Ruby with the photo path', sent.length === 1 && sent[0] === photo, sent);

    // ---------------------------------------------------------------- a snapshot with no marks
    var box = await photoBox();
    var s1 = await snapOnce();
    check('Snapshot sends a picture', !!s1, s1 && s1.name);
    if (s1) {
        check('no marks: not marked, no caption', s1.marked === false && s1.caption === '', { marked: s1.marked, caption: s1.caption });
        check('no marks: named <photo>__Snapshot__.png', s1.name === 'notepad_house__Snapshot__.png', s1.name);
        check('no marks: cropped to the photo on screen', near(s1.png.w, box.x1 - box.x0, 2) && near(s1.png.h, box.y1 - box.y0, 2), { png: [s1.png.w, s1.png.h], box: box });
        var sky = s1.png.px(Math.round(s1.png.w / 2), 3);
        check('no marks: the photo itself (sky at the top)', near(sky[0], 150, 4) && near(sky[1], 190, 4) && near(sky[2], 230, 4), sky);
        check('a small picture goes in one piece', s1.count === 1 && s1.inOrder, s1.count);
    }

    // ---------------------------------------------------------------- zoomed in
    var canvas = await page.$eval('#naImageViewer_canvas', function(el) { var r = el.getBoundingClientRect(); return { x: r.left + r.width / 2, y: r.top + r.height / 2 }; });
    await page.mouse.move(canvas.x, canvas.y);
    for (var i = 0; i < 6; i++) { await page.mouse.wheel(0, -120); await page.waitForTimeout(30); }
    await settle();
    var zbox = await photoBox();
    check('the view is zoomed in past the canvas', zbox.zoom > box.zoom * 1.5 && zbox.x0 < 0 && zbox.y0 < 0, zbox);
    var s2 = await snapOnce();
    if (s2) {
        check('zoomed: the picture is the view (the canvas size)', s2.png.w === zbox.w && s2.png.h === zbox.h, { png: [s2.png.w, s2.png.h], canvas: [zbox.w, zbox.h] });
        check('zoomed, no marks: still no caption', s2.caption === '' && s2.marked === false, s2.caption);
    }

    // ---------------------------------------------------------------- a pen stroke
    await page.keyboard.press('0');                                     // fit
    await settle();
    box = await photoBox();
    await page.click('#naImageViewer_btnMarkup');
    await page.click('#naImageViewer_markupPen').catch(function() {});
    var ptsImg = [{ x: -1200, y: -1300 }, { x: 1200, y: -1300 }];       // across the sky
    var a = await h.screenOf(ptsImg[0]), b = await h.screenOf(ptsImg[1]);
    await page.mouse.move(a.x, a.y);
    await page.mouse.down();
    await page.mouse.move(b.x, b.y, { steps: 10 });
    await page.mouse.up();
    await page.keyboard.press('Escape');
    await settle();
    var marked = await page.evaluate(function() { return window.Na__ImageViewer__Markup.inspect().strokes.length; });
    check('the pen drew one stroke', marked === 1, marked);
    var s3 = await snapOnce();
    if (s3) {
        var pct = Math.round(box.zoom * 100);
        check('marked: marked is true', s3.marked === true, s3.marked);
        check('marked: caption "Marked Up: <photo> at <zoom>%"', s3.caption === 'Marked Up: notepad_house at ' + pct + '%', s3.caption);
        check('marked: named <photo>__MarkedUp__.png', s3.name === 'notepad_house__MarkedUp__.png', s3.name);
        var mid = await page.evaluate(function(p) { var c = window.Na__ImageViewer__Core; return c.imgToScreen(p); }, { x: 0, y: -1300 });
        var px = s3.png.px(Math.round(mid.x - Math.max(0, Math.floor(box.x0))), Math.round(mid.y - Math.max(0, Math.floor(box.y0))));
        var notSky = !(near(px[0], 150, 6) && near(px[1], 190, 6) && near(px[2], 230, 6));
        check('marked: the stroke is in the picture where it is on screen', notSky, px);
    }

    // ---------------------------------------------------------------- a big picture goes in pieces
    await page.setViewportSize({ width: 1920, height: 1080 });
    await settle();
    for (i = 0; i < 8; i++) { await page.mouse.move(900, 500); await page.mouse.wheel(0, -120); await page.waitForTimeout(20); }
    await settle();
    await page.evaluate(function() {                                     // noise defeats PNG's compression
        window.__noise = function(ctx) {
            var c = ctx.canvas, img = ctx.getImageData(0, 0, c.width, c.height), d = img.data;
            for (var i = 0; i < d.length; i += 4) { d[i] = (d[i] + (Math.random() * 60 | 0)) & 255; d[i + 1] = (d[i + 1] + (Math.random() * 60 | 0)) & 255; }
            ctx.putImageData(img, 0, 0);
        };
        var proto = HTMLCanvasElement.prototype, orig = proto.toDataURL;
        proto.toDataURL = function() { if (this.width > 1000) window.__noise(this.getContext('2d')); proto.toDataURL = orig; return orig.apply(this, arguments); };
    });
    var s4 = await snapOnce();
    check('a picture over 1,000,000 characters goes in several pieces, in order', !!s4 && s4.count > 1 && s4.parts.length === s4.count && s4.inOrder, s4 && s4.count);
    check('and they make one whole PNG', !!s4 && s4.png.w > 1000, s4 && [s4.png.w, s4.png.h]);
    await page.setViewportSize(harness.VIEWPORT);
    await page.keyboard.press('0');
    await settle();

    // ---------------------------------------------------------------- a tainted canvas
    // A photo read from a file can taint the canvas (it does on a file:// page):
    // the snapshot then reads the photo's bytes once and bakes from them. The
    // second photo has not been snapshot yet; a forced taint makes sure.
    async function taintOnce() {
        await page.evaluate(function() {
            var proto = HTMLCanvasElement.prototype, orig = proto.toDataURL;
            proto.toDataURL = function() { proto.toDataURL = orig; throw new DOMException('Tainted canvases may not be exported.', 'SecurityError'); };
        });
    }
    await page.keyboard.press('ArrowRight');
    await page.waitForFunction(function() { return window.Na__ImageViewer__Core.getImageSize().w === 1008; });
    await settle();
    var photo2 = await page.evaluate(function() { return window.Na__ImageViewer__Core.getImageKey(); });
    await page.evaluate(function(data) { window.__photo2 = data; }, 'data:image/png;base64,' + fs.readFileSync(photo2).toString('base64'));
    await page.evaluate(function(p2) {                                   // read_image_data answers with the photo it was asked for
        var old = window.sketchup;
        window.sketchup = new Proxy({}, { get: function(_t, fn) {
            if (fn === 'read_image_data') return function(arg) {
                window.__calls.push([fn, arg]);
                setTimeout(function() { window.Na__ImageViewer__OnImageData({ path: arg, data: arg === p2 ? window.__photo2 : window.__photo1 }); }, 10);
            };
            return old[fn];
        } });
    }, photo2);
    await taintOnce();
    var s5 = await snapOnce();
    var reads = await calls('read_image_data');
    check('a tainted canvas: the photo bytes are read', reads.length === 1 && reads[0] === photo2, reads);
    check('and the snapshot still goes, of that photo', !!s5 && s5.name === 'notepad_house_small__Snapshot__.png' && s5.png.w > 100, s5 && s5.name);
    var s6 = await snapOnce();
    var reads2 = await calls('read_image_data');
    check('the next snapshot of that photo reuses its bytes: no second read', !!s6 && reads2.length === 0, reads2);
    await page.keyboard.press('ArrowLeft');
    await page.waitForFunction(function() { return window.Na__ImageViewer__Core.getImageSize().w === 4032; });
    await settle();
    await taintOnce();
    await clearCalls();
    await page.click('#naImageViewer_btnSaveImage');
    await page.waitForFunction(function() { return window.__calls.some(function(c) { return c[0] === 'save_dimensioned_image'; }); }, null, { timeout: 5000 }).catch(function() {});
    var saves = await calls('save_dimensioned_image');
    check('Save Image still gets its own bytes answer', saves.length === 1, saves.length);
    check('and Save Image sent no snapshot', (await calls('notepad_snapshot_part')).length === 0);

    // ---------------------------------------------------------------- Ruby's answer, Ruby's request
    await page.evaluate(function() { window.Na__ImageViewer__OnSentToNotepad({ ok: true, which: 'snapshot', message: 'notepad_house__MarkedUp__.png: sent to the Notepad.' }); });
    var flash = await page.$eval('#naImageViewer_btnSnapshotNotepad', function(b) { return { text: b.innerText.trim(), title: b.title }; });
    check('the answer shows on the Snapshot button', flash.text === 'Sent' && /sent to the Notepad/.test(flash.title), flash);
    await page.waitForTimeout(1700);
    var back = await page.$eval('#naImageViewer_btnSnapshotNotepad', function(b) { return { text: b.innerText.trim(), spans: b.querySelectorAll('span').length }; });
    check('then its words come back, long and short', back.text === 'Snapshot to Notepad' && back.spans === 2, back);
    await page.evaluate(function() { window.Na__ImageViewer__OnSentToNotepad({ ok: false, which: 'send', message: 'Send to Notepad needs the SketchUp Notepad.' }); });
    var fail = await page.$eval('#naImageViewer_btnSendNotepad', function(b) { return b.innerText.trim(); });
    check('a refusal shows Not sent on the Send button', fail === 'Not sent', fail);

    await clearCalls();
    await page.evaluate(function() { window.Na__ImageViewer__SnapshotToNotepad(null); });
    await page.waitForTimeout(100);
    var asked = await snapshots();
    check("Ruby's request (the Notepad's Fetch Snapshot) bakes and sends", asked.length === 1 && asked[0].marked === true, asked.length);

    check('no page errors', t.errors.length === 0, t.errors);
    await t.browser.close();
    console.log(passes + ' passed, ' + fails + ' failed');
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.log('ERROR', e); process.exit(2); });
