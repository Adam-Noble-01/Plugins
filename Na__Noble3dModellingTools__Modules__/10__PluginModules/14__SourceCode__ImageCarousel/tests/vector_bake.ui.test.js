/* Vector tool, M3: in the Markup pill and baked by the real buttons, in headless Chromium.
 *
 * node tests/vector_bake.ui.test.js <playwright> <chrome.exe>
 *  - the pill: Markup opens it, the polygon button chooses the tool, G chooses
 *    it from the pen, a second press opens its options in the pill's flyout,
 *    a swatch there sets the colour, Esc abandons a polygon in hand first
 *  - Snapshot to Notepad (the real button): the picture is marked, named
 *    __MarkedUp__, and the polygon is in it where it is on screen
 *  - Save Image (the real button): the full-size picture has the polygon at
 *    its image pixels; a polygon still being drawn is in neither
 *  - a viewport capture (Captures gallery): drawn on, saved under the capture's
 *    path, baked into its snapshot, forgotten when the capture is deleted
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
function near(a, b, tol) { return Math.abs(a - b) <= tol; }
function nearRgb(a, b, tol) { return near(a[0], b[0], tol) && near(a[1], b[1], tol) && near(a[2], b[2], tol); }

var SKY = [150, 190, 230];
var RED = [225, 92, 62], BLUE = [47, 111, 208], GREEN = [47, 158, 68];
function blend(c, a) { return [0, 1, 2].map(function(i) { return Math.round(SKY[i] * (1 - a) + c[i] * a); }); }

(async function main() {
    var t = await harness.open(playwright, CHROME, 'vecbake');
    var page = t.page, h = t.h;
    var P1 = slash(path.join(t.out, 'vecbake_house.png'));

    // Ruby's read_image_data answers with the picture's bytes, as the dialog's Ruby does.
    await page.evaluate(function() {
        var old = window.sketchup;
        window.__bytes = {};
        window.sketchup = new Proxy({}, {
            get: function(_t, fn) {
                if (fn === 'read_image_data') return function(arg) {
                    window.__calls.push([fn, arg]);
                    setTimeout(function() { window.Na__ImageViewer__OnImageData({ path: arg, data: window.__bytes[arg] }); }, 10);
                };
                return old[fn];
            }
        });
    });
    async function giveBytes(p) {
        await page.evaluate(function(a) { window.__bytes[a.p] = a.d; }, { p: p, d: 'data:image/png;base64,' + fs.readFileSync(p).toString('base64') });
    }
    await giveBytes(P1);

    function vx() { return page.evaluate(function() { return window.Na__ImageViewer__Vector.inspect(); }); }
    function pill() { return page.evaluate(function() { return window.Na__ImageViewer__Markup.inspect(); }); }
    function calls(n) { return page.evaluate(function(x) { return window.__calls.filter(function(c) { return c[0] === x; }).map(function(c) { return c[1]; }); }, n); }
    async function clearCalls() { await page.evaluate(function() { window.__calls.length = 0; }); }
    async function settle() { await page.evaluate(function() { return new Promise(function(r) { requestAnimationFrame(function() { requestAnimationFrame(r); }); }); }); }
    async function drawTriangle(a, b, c) { await h.clickImg(a); await h.clickImg(b); await h.clickImg(c); await h.clickImg(a, 4, 3); await settle(); }
    function photoBox() {
        return page.evaluate(function() {
            var c = window.Na__ImageViewer__Core, s = c.getImageSize();
            var a = c.imgToScreen({ x: -s.w / 2, y: -s.h / 2 }), b = c.imgToScreen({ x: s.w / 2, y: s.h / 2 });
            return { x0: Math.min(a.x, b.x), y0: Math.min(a.y, b.y) };
        });
    }
    function canvasPx(pt) { return page.evaluate(function(p) { return window.Na__ImageViewer__Core.imgToScreen(p); }, pt); }
    async function snapshot() {
        await clearCalls();
        await page.click('#naImageViewer_btnSnapshotNotepad');
        await page.waitForFunction(function() { return window.__calls.some(function(c) { return c[0] === 'notepad_snapshot_part'; }); }, null, { timeout: 8000 }).catch(function() {});
        await page.waitForTimeout(60);
        var parts = (await calls('notepad_snapshot_part')).map(function(j) { return JSON.parse(j); }).sort(function(a, b) { return a.index - b.index; });
        if (!parts.length) return null;
        return { name: parts[0].name, marked: parts[0].marked, caption: parts[0].caption,
                 png: harness.decodePng(Buffer.from(parts.map(function(p) { return p.data; }).join(''), 'base64')) };
    }
    async function saveImage() {
        await clearCalls();
        await page.click('#naImageViewer_btnSaveImage');
        await page.waitForFunction(function() { return window.__calls.some(function(c) { return c[0] === 'save_dimensioned_image'; }); }, null, { timeout: 8000 }).catch(function() {});
        var sent = (await calls('save_dimensioned_image')).map(function(j) { return JSON.parse(j); });
        if (!sent.length) return null;
        var d = sent[0].data;
        return { ext: sent[0].ext, png: /^data:image\/png/.test(d) ? harness.decodePng(Buffer.from(d.slice(d.indexOf(',') + 1), 'base64')) : null };
    }

    var A = { x: -1900, y: -1400 }, B = { x: -1300, y: -1400 }, C = { x: -1600, y: -1000 }, IN = { x: -1600, y: -1270 };
    var A2 = { x: 1200, y: -1400 }, B2 = { x: 1800, y: -1400 }, C2 = { x: 1500, y: -1000 }, IN2 = { x: 1500, y: -1270 };

    // ------------------------------------------------------------------ 1. the pill
    await page.click('#naImageViewer_btnMarkup');
    await settle();
    var btn = await page.$('#naImageViewer_markupPill #naImageViewer_markupPolygon');
    check('pill: the polygon button is in the pill', !!btn);
    var label = await page.$eval('#naImageViewer_markupPolygon', function(b) { return { title: b.title, label: b.getAttribute('aria-label'), cls: b.className }; });
    check('pill: named, with a tooltip, the pill\'s class', label.label === 'Polygon' && /G\)/.test(label.title) && /naImageViewer__MarkupTool/.test(label.cls), label);
    await page.click('#naImageViewer_markupPolygon');
    await settle();
    var v = await vx(), p = await pill();
    check('pill: the button chooses the polygon tool', v.active && p.registeredTool === 'polygon', { v: v.active, pill: p.registeredTool });
    check('pill: the button shows it is chosen', (await page.$eval('#naImageViewer_markupPolygon', function(b) { return b.getAttribute('aria-pressed'); })) === 'true');
    await page.keyboard.press('p'); await settle();
    check('pill: P goes back to the pen and lets go of polygons', !(await vx()).active && (await pill()).registeredTool !== 'polygon');
    await page.keyboard.press('g'); await settle();
    check('pill: G chooses polygons', (await vx()).active && (await pill()).registeredTool === 'polygon');

    // its options in the pill's flyout
    await page.click('#naImageViewer_markupPolygon');
    await settle();
    var fly = await page.evaluate(function() {
        var el = document.getElementById('naImageViewer_markupFlyout');
        return { open: el.classList.contains('naImageViewer__MarkupFlyout--open'), names: Array.prototype.map.call(el.querySelectorAll('[data-vec-act="colour"]'), function(b) { return b.title + ' ' + b.getAttribute('data-value'); }),
                 opacities: Array.prototype.map.call(el.querySelectorAll('[data-vec-act="opacity"]'), function(b) { return b.textContent; }), act: el.querySelectorAll('[data-act]').length };
    });
    check('flyout: opens on a second press', fly.open, fly);
    check('flyout: the four presets, IdeaSpace names', fly.names.join('|') === 'Red-orange #e15c3e|Yellow #ffee00|Blue #2f6fd0|Green #2f9e44', fly.names);
    check('flyout: opacity 10, 25, 50, 75', fly.opacities.join() === '10%,25%,50%,75%', fly.opacities);
    check('flyout: none of the pill\'s own data-act', fly.act === 0, fly.act);
    await page.click('#naImageViewer_markupFlyout [data-vec-act="colour"][data-value="#2f9e44"]');
    await settle();
    check('flyout: a swatch sets the colour', (await vx()).colour === '#2f9e44');
    check('flyout: the button shows the colour', (await page.$eval('#naImageViewer_markupPolygon', function(b) { return b.style.getPropertyValue('--naVector-colour'); })) === '#2f9e44');
    await page.click('#naImageViewer_markupFlyout [data-vec-act="colour"][data-value="#e15c3e"]');
    await page.click('#naImageViewer_markupPolygon');                        // close the flyout
    await settle();

    // Esc: the polygon in hand first, the pill stays
    await h.clickImg(A); await h.clickImg(B);
    await page.keyboard.press('Escape'); await settle();
    v = await vx(); p = await pill();
    check('esc: abandons the polygon in hand, the pill stays', !v.draft && v.active && p.active !== false, { draft: v.draft, active: v.active });

    // ------------------------------------------------------------------ 2. one red polygon, one in hand (never baked)
    await drawTriangle(A, B, C);
    check('drawn through the pill', (await vx()).polygons.length === 1);
    await h.clickImg(A2); await h.clickImg(B2); await h.clickImg(C2);       // three corners in hand, not closed
    check('a polygon in hand', (await vx()).draft && (await vx()).draft.n === 3);

    // ------------------------------------------------------------------ 3. Snapshot to Notepad, the real button
    var box = await photoBox(), at = await canvasPx(IN), at2 = await canvasPx(IN2);
    var snap = await snapshot();
    check('snapshot: sent', !!snap);
    if (snap) {
        check('snapshot: marked, named __MarkedUp__', snap.marked === true && /__MarkedUp__\.png$/.test(snap.name), { marked: snap.marked, name: snap.name });
        var s = snap.png.px(at.x - box.x0, at.y - box.y0);
        check('snapshot: the polygon is in it, at 25%', nearRgb(s, blend(RED, 0.25), 5), s);
        var s2 = snap.png.px(at2.x - box.x0, at2.y - box.y0);
        check('snapshot: the polygon in hand is not', nearRgb(s2, SKY, 4), s2);
    }

    // ------------------------------------------------------------------ 4. Save Image, the real button
    var saved = await saveImage();
    check('save image: sent', !!(saved && saved.png), saved && saved.ext);
    if (saved && saved.png) {
        check('save image: full size', saved.png.w === 4032 && saved.png.h === 3024, [saved.png.w, saved.png.h]);
        var f = saved.png.px(IN.x + 2016, IN.y + 1512);
        check('save image: the polygon at its image pixels, at 25%', nearRgb(f, blend(RED, 0.25), 5), f);
        var f2 = saved.png.px(IN2.x + 2016, IN2.y + 1512);
        check('save image: the polygon in hand is not', nearRgb(f2, SKY, 4), f2);
    }
    await page.keyboard.press('Escape'); await settle();

    // ------------------------------------------------------------------ 5. a viewport capture
    var capDir = path.join(t.out, '01__AppCache__ViewportCaptures');
    if (!fs.existsSync(capDir)) fs.mkdirSync(capDir);
    var CAP = slash(path.join(capDir, 'CAP_3fa9c1d2__ViewportCapture__.png'));
    fs.copyFileSync(path.join(t.out, 'vecbake_house.png'), CAP);
    await giveBytes(CAP);
    await page.evaluate(function(c) {
        window.Na__ImageViewer__Core.setGalleryImages('captures', [c]);
        window.Na__ImageViewer__Core.setGallery('captures', { select: c });
    }, CAP);
    await page.waitForFunction(function(c) { return window.Na__ImageViewer__Core.getImageKey() === c && window.Na__ImageViewer__Core.getImageSize().w === 4032; }, CAP);
    await settle();
    check('capture: the model was asked for its polygons', (await calls('vector_load')).some(function(j) { return JSON.parse(j).indexOf(CAP) >= 0; }));
    v = await vx();
    check('capture: starts with none of the photo\'s polygons', v.polygons.length === 0, v.polygons.length);
    if (!v.active) { await page.keyboard.press('g'); await settle(); }
    check('capture: the polygon tool is still chosen', (await vx()).active && (await pill()).registeredTool === 'polygon');
    var flyOpen = function() { return page.$eval('#naImageViewer_markupFlyout', function(el) { return el.classList.contains('naImageViewer__MarkupFlyout--open'); }); };
    if (!(await flyOpen())) await page.click('#naImageViewer_markupPolygon');
    await page.click('#naImageViewer_markupFlyout [data-vec-act="colour"][data-value="#2f6fd0"]');
    if (await flyOpen()) await page.click('#naImageViewer_markupPolygon');
    await settle();
    await drawTriangle(A, B, C);
    v = await vx();
    check('capture: drawn on', v.polygons.length === 1 && v.polygons[0].c === '#2f6fd0', v.polygons.map(function(g) { return g.c; }));
    var capSaves = (await calls('vector_save')).map(function(j) { return JSON.parse(j); }).filter(function(x) { return x.path === CAP; });
    check('capture: saved under the capture\'s path (Ruby makes the capture key)', capSaves.length >= 1 && capSaves[capSaves.length - 1].polygons.length === 1);
    box = await photoBox(); at = await canvasPx(IN);
    snap = await snapshot();
    check('capture: snapshot sent', !!snap);
    if (snap) {
        var cs = snap.png.px(at.x - box.x0, at.y - box.y0);
        check('capture: the polygon is baked into its snapshot', nearRgb(cs, blend(BLUE, 0.25), 5), cs);
        check('capture: marked', snap.marked === true);
    }
    var before = (await calls('vector_save')).length;
    await page.evaluate(function(c) { window.Na__ImageViewer__Core.forgetImage(c); }, CAP);
    await settle();
    var held = await page.evaluate(function(c) { return window.Na__ImageViewer__Vector.held(c); }, CAP);
    check('capture: deleted, its polygons go', held.polygons === 0 && !held.size, held);
    check('capture: nothing sent for it after', (await calls('vector_save')).filter(function(j) { return JSON.parse(j).path === CAP; }).length === 0 || (await calls('vector_save')).length === before);

    // an undone delete (board post 10): A lists the capture again, the model is asked again and its polygons come back
    var asksBefore = (await calls('vector_load')).filter(function(j) { return JSON.parse(j).indexOf(CAP) >= 0; }).length;
    await page.evaluate(function(c) {
        window.Na__ImageViewer__Core.setGalleryImages('captures', [c]);
        window.Na__ImageViewer__Core.setGallery('captures', { select: c });
    }, CAP);
    await page.waitForFunction(function(c) { return window.Na__ImageViewer__Core.getImageKey() === c; }, CAP);
    await settle();
    var asksAfter = (await calls('vector_load')).filter(function(j) { return JSON.parse(j).indexOf(CAP) >= 0; }).length;
    check('undone delete: the model is asked again for the capture', asksAfter > asksBefore, [asksBefore, asksAfter]);
    await page.evaluate(function(c) {
        var size = window.Na__ImageViewer__Core.getImageSize(), m = {};
        m[c] = { w: size.w, h: size.h, polygons: [{ k: 'pg', c: '#2f6fd0', a: 0.25, w: 1, p: [100, 100, 900, 100, 500, 700] }] };
        window.Na__ImageViewer__OnVectorLoaded(m);
    }, CAP);
    await settle();
    v = await vx();
    check('undone delete: its polygons load again', v.polygons.length === 1 && v.polygons[0].c === '#2f6fd0', v.polygons.length);
    check('undone delete: and count as marks again', await page.evaluate(function(c) { return window.Na__ImageViewer__Vector.hasMarks(c); }, CAP) === true);
    await page.evaluate(function(c) { window.Na__ImageViewer__Core.forgetImage(c); }, CAP);
    await settle();

    // ------------------------------------------------------------------ 6. back to the photos: the photo's polygon is still there
    await page.evaluate(function() { window.Na__ImageViewer__Core.setGallery('photos'); });
    await page.waitForFunction(function(p) { return window.Na__ImageViewer__Core.getImageKey() === p; }, P1);
    await settle();
    v = await vx();
    check('photos: the photo keeps its polygon', v.polygons.length === 1 && v.polygons[0].c === '#e15c3e', v.polygons.map(function(g) { return g.c; }));

    // ------------------------------------------------------------------ 7. polygons count as marks (board post 8)
    var P2 = slash(path.join(t.out, 'vecbake_house_small.png'));
    var realSync = await page.evaluate(function() {
        var m = window.Na__ImageViewer__Markup, had = typeof m.syncMarkers === 'function', orig = m.syncMarkers;
        window.__syncs = 0;
        m.syncMarkers = function() { window.__syncs++; if (had) return orig.apply(m, arguments); };
        return had;
    });
    async function syncs() { return page.evaluate(function() { var n = window.__syncs; window.__syncs = 0; return n; }); }
    function hasMarks(k) { return page.evaluate(function(x) { return window.Na__ImageViewer__Vector.hasMarks(x); }, k); }
    function dot(k) { return page.evaluate(function(x) { var c = document.querySelector('.naImageViewer__Thumb[data-path="' + x + '"]'); return c ? c.classList.contains('naImageViewer__Thumb--marked') : null; }, k); }
    await syncs();
    check('marks: the photo with a polygon has marks', await hasMarks(P1) === true);
    check('marks: the other photo has none', await hasMarks(P2) === false);
    if (!(await vx()).active) { await page.keyboard.press('g'); await settle(); }
    await drawTriangle({ x: -1900, y: -500 }, { x: -1300, y: -500 }, { x: -1600, y: -200 });
    check('marks: a new polygon asks for the dots to be redrawn', (await syncs()) >= 1);
    await h.clickImg({ x: -1600, y: -400 });
    await page.keyboard.press('Delete'); await settle();
    check('marks: a delete asks too', (await syncs()) >= 1);
    await page.keyboard.press('Control+z'); await settle();
    check('marks: an undo asks too', (await syncs()) >= 1);
    await page.evaluate(function(p) {
        var m = {}; m[p] = { w: 1008, h: 756, polygons: [{ k: 'pg', c: '#2f9e44', a: 0.25, w: 1, p: [10, 10, 100, 10, 50, 80] }] };
        window.Na__ImageViewer__OnVectorLoaded(m);
    }, P2);
    check('marks: polygons read from the model count before the photo is opened', await hasMarks(P2) === true);
    check('marks: a load asks too', (await syncs()) >= 1);
    if (realSync) {
        check('marks: the photo with only polygons shows the dot', await dot(P2) === true, await dot(P2));
        check('marks: the Markup button shows has-marks', await page.$eval('#naImageViewer_btnMarkup', function(b) { return b.classList.contains('naImageViewer__Btn--hasMarkup'); }));
    } else {
        console.log('note: the pill has no syncMarkers yet (B, board post 8); the dot itself is checked once it lands');
    }
    await page.evaluate(function(p) { window.Na__ImageViewer__Core.forgetImage(p); }, P2);
    await settle();
    check('marks: forgotten, no marks', await hasMarks(P2) === false);
    check('marks: a forget asks too', (await syncs()) >= 1);
    var registered = await page.evaluate(function() { return window.Na__ImageViewer__Markup.inspect().registered; });
    check('marks: registered with the pill', registered.indexOf('polygon') >= 0, registered);

    check('no page errors', t.errors.length === 0, t.errors);
    await t.browser.close();
    console.log('vector_bake.ui: ' + passes + ' passed, ' + fails + ' failed');
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.log('ERROR ' + (e && e.stack || e)); process.exit(2); });
