/* Vector tool (polygons) in the real Image Viewer dialog, in headless Chromium.
 *
 * node tests/vector.ui.test.js <playwright> <chrome.exe>
 * On the synthetic house photo (flat sky in the top-left, so a polygon's fill
 * can be read back from a screenshot):
 *  - drawing: a click per corner, closed by a click on the first corner, by
 *    Enter or by a double-click; Backspace and Ctrl+Z take the last corner off;
 *    Esc cancels; fewer than 3 corners is no polygon; no snapping
 *  - the close radius is 10 screen px, tested on the point being placed
 *  - drawn: a 25% fill and a solid edge in the same colour, panning and zooming
 *    with the photo; the rubber band and selection never baked
 *  - select by a click inside, Delete, recolour and re-opacity from the flyout,
 *    each one undo step; undo and redo
 *  - what is saved (image pixels, image size, 0.01 px), read back the same, a
 *    copy at another size scaled, another shape left alone
 *  - baked into renderExport (Save Image and Snapshot to Notepad draw it)
 *  - forgotten with its image (onImageForgotten); tool hand-off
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

var SKY = [150, 190, 230];                         // #96bee6, the harness's sky
var RED = [225, 92, 62], BLUE = [47, 111, 208];    // #e15c3e, #2f6fd0
function blend(c, a) { return [0, 1, 2].map(function(i) { return Math.round(SKY[i] * (1 - a) + c[i] * a); }); }

(async function main() {
    var t = await harness.open(playwright, CHROME, 'vector');
    var page = t.page, h = t.h;
    var P1 = slash(path.join(t.out, 'vector_house.png')), P2 = slash(path.join(t.out, 'vector_house_small.png'));

    function vx() { return page.evaluate(function() { return window.Na__ImageViewer__Vector.inspect(); }); }
    function saves() { return page.evaluate(function() { return window.__calls.filter(function(c) { return c[0] === 'vector_save'; }).map(function(c) { return JSON.parse(c[1]); }); }); }
    function loads() { return page.evaluate(function() { return window.__calls.filter(function(c) { return c[0] === 'vector_load'; }).map(function(c) { return JSON.parse(c[1]); }); }); }
    async function lastSave(photo) {
        var all = (await saves()).filter(function(s) { return s.path === photo; });
        return all[all.length - 1] || null;
    }
    async function settle() { await page.evaluate(function() { return new Promise(function(r) { requestAnimationFrame(function() { requestAnimationFrame(r); }); }); }); }
    async function setActive(on) { await page.evaluate(function(v) { window.Na__ImageViewer__Vector.setActive(v); }, on); await settle(); }
    async function canvasBox() {
        return page.$eval('#naImageViewer_canvas', function(el) { var r = el.getBoundingClientRect(); return { x: r.left, y: r.top, width: r.width, height: r.height }; });
    }
    // The colour shown at an image point, read from a screenshot of the canvas.
    async function colourAt(pt) {
        await page.mouse.move(3, 3);
        await settle();
        var box = await canvasBox(), s = await h.screenOf(pt);
        var png = harness.decodePng(await page.screenshot({ clip: box }));
        return png.px(s.x - box.x, s.y - box.y);
    }
    async function undo() { await page.keyboard.press('Control+z'); await settle(); }
    async function redo() { await page.keyboard.press('Control+y'); await settle(); }
    async function clear() {
        await page.evaluate(function() {
            var v = window.Na__ImageViewer__Vector, el = document.createElement('div');
            v.flyout(el);
            var b = el.querySelector('[data-vec-act="clear"]');
            if (b && !b.disabled) b.click();
        });
        await settle();
    }
    async function flyoutAct(act, value) {
        return page.evaluate(function(a) {
            var el = document.createElement('div');
            document.body.appendChild(el);
            window.Na__ImageViewer__Vector.flyout(el);
            var sel = '[data-vec-act="' + a.act + '"]' + (a.value ? '[data-value="' + a.value + '"]' : '');
            var b = el.querySelector(sel);
            if (b) b.click();
            var html = el.innerHTML;
            el.remove();
            return { found: !!b, html: html };
        }, { act: act, value: value });
    }

    // Corners in the sky, top-left of the photo (image space, origin at the centre).
    var A = { x: -1900, y: -1400 }, B = { x: -1300, y: -1400 }, C = { x: -1600, y: -1000 };
    var INSIDE = { x: -1600, y: -1270 }, OUTSIDE = { x: -1950, y: -1050 };

    // ------------------------------------------------------------------ 1. loads, asks the model, button
    var v = await vx();
    check('loads: the tool is there', v && v.active === false && v.colour === '#e15c3e' && near(v.opacity, 0.25, 1e-9), v);
    check('loads: asked the model for the folder\'s polygons', (await loads()).some(function(l) { return l.indexOf(P1) >= 0 && l.indexOf(P2) >= 0; }), await loads());
    var slot = await page.$('#naImageViewer_markupSlotVector');
    if (slot) check('button: in the Markup pill\'s slot', v.button && !!(await page.$('#naImageViewer_markupSlotVector #naImageViewer_markupPolygon')));
    else console.log('note: the Markup pill\'s slot is not there yet; the button is checked at M3');
    check('sky: the test spot is plain sky', nearRgb(await colourAt(INSIDE), SKY, 3), await colourAt(INSIDE));

    // ------------------------------------------------------------------ 2. draw and close on the first corner
    await setActive(true);
    check('active: on', (await vx()).active);
    var owner = await page.evaluate(function() { return window.Na__ImageViewer__Core.getToolOwner(); });
    if ((await vx()).registered) {
        var pill = await page.evaluate(function() { return window.Na__ImageViewer__Markup.inspect(); });
        check('active: the pill is open on the polygon tool and holds the canvas', pill.registeredTool === 'polygon' && owner === 'markup', { pill: pill.registeredTool, owner: owner });
    } else {
        check('active: owns the canvas', owner === 'vector', owner);
    }
    await h.clickImg(A); await h.clickImg(B); await h.clickImg(C);
    await h.moveImg({ x: -1500, y: -1100 });
    v = await vx();
    check('draw: three corners in hand', v.draft && v.draft.n === 3 && v.polygons.length === 0, v.draft);
    await h.clickImg(A, 6, 5);                                             // within 10 screen px of the first corner
    v = await vx();
    check('close: a click near the first corner closes', !v.draft && v.polygons.length === 1 && v.polygons[0].n === 3, v);
    check('close: corners where they were clicked', v.polygons[0] && near(v.polygons[0].p[0], A.x, 4) && near(v.polygons[0].p[3], B.y, 4) && near(v.polygons[0].p[4], C.x, 4), v.polygons[0] && v.polygons[0].p);
    check('close: red at 25%', v.polygons[0] && v.polygons[0].c === '#e15c3e' && v.polygons[0].a === 0.25);
    var zoom = await page.evaluate(function() { return window.Na__ImageViewer__Core.getZoom(); });
    check('close: edge is 2 screen px in image px', v.polygons[0] && near(v.polygons[0].w, 2 / zoom, 0.05), { w: v.polygons[0] && v.polygons[0].w, zoom: zoom });

    // ------------------------------------------------------------------ 3. drawn: 25% fill, solid edge, outside untouched
    var inC = await colourAt(INSIDE);
    check('render: the fill is the colour at 25%', nearRgb(inC, blend(RED, 0.25), 4), { got: inC, want: blend(RED, 0.25) });
    check('render: outside is untouched', nearRgb(await colourAt(OUTSIDE), SKY, 3));
    // the reddest pixel across the top edge, a few screen px either side of it
    var zoomNow = await page.evaluate(function() { return window.Na__ImageViewer__Core.getZoom(); }), edgeC = SKY, best = 1e9;
    for (var dy = -3; dy <= 3; dy++) {
        var c = await colourAt({ x: -1600, y: -1400 + dy / zoomNow });
        var d = Math.abs(c[0] - RED[0]) + Math.abs(c[1] - RED[1]) + Math.abs(c[2] - RED[2]);
        if (d < best) { best = d; edgeC = c; }
    }
    check('render: a solid edge in the same colour', nearRgb(edgeC, RED, 30), edgeC);

    // ------------------------------------------------------------------ 4. saved in image pixels
    var s = await lastSave(P1);
    check('save: sent once closed', s && s.polygons.length === 1, s);
    check('save: image size', s && s.w === 4032 && s.h === 3024);
    check('save: corners in image pixels from the top-left', s && near(s.polygons[0].p[0], A.x + 2016, 4) && near(s.polygons[0].p[1], A.y + 1512, 4), s && s.polygons[0].p);
    check('save: to 0.01 px', s && s.polygons[0].p.every(function(n) { return Math.abs(n * 100 - Math.round(n * 100)) < 1e-6; }));
    check('save: kind, colour, opacity', s && s.polygons[0].k === 'pg' && s.polygons[0].c === '#e15c3e' && s.polygons[0].a === 0.25);

    // ------------------------------------------------------------------ 5. undo and redo the whole polygon
    await undo();
    check('undo: the polygon goes in one step', (await vx()).polygons.length === 0);
    check('undo: the model is told', (await lastSave(P1)).polygons.length === 0);
    await redo();
    check('redo: it comes back', (await vx()).polygons.length === 1);

    // ------------------------------------------------------------------ 6. the close radius is 10 screen px, on the point placed
    await h.clickImg({ x: -1200, y: -1450 }); await h.clickImg({ x: -800, y: -1450 }); await h.clickImg({ x: -1000, y: -1150 });
    await h.clickImg({ x: -1200, y: -1450 }, 13, 0);                         // 13 px away: another corner
    v = await vx();
    check('radius: 13 px away adds a corner', v.draft && v.draft.n === 4, v.draft);
    await page.keyboard.press('Backspace'); await settle();
    check('backspace: takes the last corner off', (await vx()).draft.n === 3);
    await page.keyboard.press('Control+z'); await settle();
    v = await vx();
    check('ctrl+z while drawing: takes the last corner off', v.draft && v.draft.n === 2 && v.polygons.length === 1, v);
    await page.keyboard.press('Enter'); await settle();
    v = await vx();
    check('enter with two corners: no polygon', !v.draft && v.polygons.length === 1, v);

    // ------------------------------------------------------------------ 7. Enter and a double-click close
    await h.clickImg({ x: -1200, y: -1450 }); await h.clickImg({ x: -800, y: -1450 }); await h.clickImg({ x: -1000, y: -1150 });
    await page.keyboard.press('Enter'); await settle();
    v = await vx();
    check('enter: closes', !v.draft && v.polygons.length === 2 && v.polygons[1].n === 3, v);
    var p1 = await h.screenOf({ x: -1900, y: -900 }), p2 = await h.screenOf({ x: -1300, y: -900 }), p3 = await h.screenOf({ x: -1600, y: -700 });
    await page.mouse.click(p1.x, p1.y); await page.mouse.click(p2.x, p2.y);
    await page.mouse.dblclick(p3.x, p3.y); await settle();
    v = await vx();
    check('double-click: closes, its second click not a corner', !v.draft && v.polygons.length === 3 && v.polygons[2].n === 3, { draft: v.draft, n: v.polygons.length, last: v.polygons[v.polygons.length - 1] });

    // ------------------------------------------------------------------ 8. Esc cancels the polygon in hand, then lets go of the tool
    await h.clickImg({ x: -1900, y: -500 }); await h.clickImg({ x: -1500, y: -500 });
    await page.keyboard.press('Escape'); await settle();
    v = await vx();
    check('esc: cancels the polygon in hand', !v.draft && v.polygons.length === 3 && v.active, v);

    // ------------------------------------------------------------------ 9. select, recolour, opacity, delete
    await h.clickImg(INSIDE);
    v = await vx();
    check('select: a click inside selects it', v.selected === 0 && !v.draft, v);
    var r = await flyoutAct('colour', '#2f6fd0');
    v = await vx();
    check('recolour: the selected polygon turns blue', r.found && v.polygons[0].c === '#2f6fd0' && v.colour === '#2f6fd0', v.polygons[0]);
    check('recolour: the flyout says selected and offers delete', /selected/.test(r.html) && /data-vec-act="delete"/.test(r.html));
    check('recolour: drawn blue', nearRgb(await colourAt(INSIDE), blend(BLUE, 0.25), 4), await colourAt(INSIDE));
    check('recolour: saved', (await lastSave(P1)).polygons[0].c === '#2f6fd0');
    await flyoutAct('opacity', '0.5');
    v = await vx();
    check('opacity: 50%', v.polygons[0].a === 0.5 && v.opacity === 0.5);
    check('opacity: drawn at 50%', nearRgb(await colourAt(INSIDE), blend(BLUE, 0.5), 4), await colourAt(INSIDE));
    await undo();
    check('undo: opacity back', (await vx()).polygons[0].a === 0.25);
    await undo();
    check('undo: colour back', (await vx()).polygons[0].c === '#e15c3e');
    await h.clickImg(INSIDE);
    check('select again', (await vx()).selected === 0);
    await page.keyboard.press('Delete'); await settle();
    v = await vx();
    check('delete: removes the selected polygon', v.polygons.length === 2 && v.selected === -1, v);
    check('delete: fill gone', nearRgb(await colourAt(INSIDE), SKY, 3));
    await undo();
    check('undo: deleted polygon back', (await vx()).polygons.length === 3);
    await page.evaluate(function() { window.Na__ImageViewer__Vector.setActive(false); window.Na__ImageViewer__Vector.setActive(true); });
    await h.clickImg(INSIDE);
    await page.keyboard.press('Escape'); await settle();
    v = await vx();
    check('esc: lets go of the selection first', v.selected === -1 && v.active);

    // polygons on polygons: a click inside the selected one starts a new one there
    await h.clickImg(INSIDE);
    await h.clickImg(INSIDE);
    v = await vx();
    check('inside the selected one: a new polygon starts', v.draft && v.draft.n === 1, v);
    await page.keyboard.press('Escape'); await settle();

    // ------------------------------------------------------------------ 10. pan and zoom keep it on the photo
    var before = await h.screenOf(INSIDE);
    var box = await canvasBox();
    await page.mouse.move(box.x + 700, box.y + 700);
    await page.mouse.down({ button: 'right' }); await page.mouse.move(box.x + 760, box.y + 740, { steps: 4 }); await page.mouse.up({ button: 'right' });
    await settle();
    var after = await h.screenOf(INSIDE);
    check('pan: right-drag pans and keeps the tool', (await vx()).active && near(after.x - before.x, 60, 2) && near(after.y - before.y, 40, 2), { before: before, after: after });
    check('pan: drawn where the photo is', nearRgb(await colourAt(INSIDE), blend(RED, 0.25), 4));
    await page.mouse.move(box.x + 300, box.y + 300);
    await page.mouse.wheel(0, -300); await settle();
    check('zoom: drawn where the photo is', nearRgb(await colourAt(INSIDE), blend(RED, 0.25), 4));
    await page.click('#naImageViewer_btnFit').catch(function() {});
    await settle();

    // ------------------------------------------------------------------ 11. baked into Save Image / Snapshot (renderExport), no rubber band
    await h.clickImg({ x: 1200, y: -1450 }); await h.clickImg({ x: 1600, y: -1450 });   // a polygon in hand
    var baked = await page.evaluate(function() {
        // a same-origin stand-in for the photo (a file:// photo taints the canvas for reading)
        var size = window.Na__ImageViewer__Core.getImageSize(), src = document.createElement('canvas');
        src.width = size.w; src.height = size.h;
        var sg = src.getContext('2d'); sg.fillStyle = '#96bee6'; sg.fillRect(0, 0, size.w, size.h);
        var c = window.Na__ImageViewer__Core.renderExport(src);
        var g = c.getContext('2d');
        function px(x, y) { var d = g.getImageData(Math.round(x + c.width / 2), Math.round(y + c.height / 2), 1, 1).data; return [d[0], d[1], d[2]]; }
        return { w: c.width, inside: px(-1600, -1270), outside: px(-1950, -1050), draft: px(1400, -1450) };
    });
    check('bake: full size', baked.w === 4032);
    check('bake: the polygon is in the export', nearRgb(baked.inside, blend(RED, 0.25), 4), baked.inside);
    check('bake: outside untouched', nearRgb(baked.outside, SKY, 3), baked.outside);
    check('bake: the polygon in hand is not', nearRgb(baked.draft, SKY, 3), baked.draft);
    await page.keyboard.press('Escape'); await settle();

    // ------------------------------------------------------------------ 12. the real payload for the Ruby suite
    s = await lastSave(P1);
    fs.writeFileSync(path.join(t.out, 'vector_payload.json'), JSON.stringify(s));
    check('payload: written for vector_persistence.rb.test', s && s.polygons.length === 3);

    // ------------------------------------------------------------------ 13. read back: same pixels; another size scaled; another shape left alone
    var entry = JSON.parse(JSON.stringify(s));
    await page.evaluate(function(a) {
        var m = {};
        m[a.p2] = { w: a.e.w, h: a.e.h, polygons: a.e.polygons };                    // the small copy, same shape: scaled by 1/4
        m['C:/elsewhere/wide.png'] = { w: 4000, h: 1000, polygons: a.e.polygons };   // not in this folder: kept aside
        window.Na__ImageViewer__OnVectorLoaded(m);
    }, { p2: P2, e: entry });
    await page.evaluate(function() { window.Na__ImageViewer__Core.next ? window.Na__ImageViewer__Core.next() : null; });
    await page.keyboard.press('ArrowRight'); await settle();
    await page.waitForFunction(function() { return window.Na__ImageViewer__Core.getImageSize().w === 1008; });
    v = await vx();
    check('read back: the small copy takes them', v.polygons.length === 3, v.polygons.length);
    check('read back: scaled to the small copy', v.polygons[0] && near(v.polygons[0].p[0], (entry.polygons[0].p[0] / 4) - 504, 0.05), v.polygons[0] && v.polygons[0].p[0]);
    check('read back: colour and opacity kept', v.polygons[0] && v.polygons[0].c === entry.polygons[0].c && v.polygons[0].a === entry.polygons[0].a);
    check('read back: not sent back to the model unchanged', !(await saves()).some(function(x) { return x.path === P2; }));
    var smallIn = await colourAt({ x: -400, y: -317.5 });
    check('read back: drawn on the small copy', nearRgb(smallIn, blend(RED, 0.25), 4), smallIn);

    // another shape is left in the model
    await page.evaluate(function(p) {
        var m = {}; m[p] = { w: 4000, h: 1000, polygons: [{ k: 'pg', c: '#2f9e44', a: 0.25, w: 2, p: [0, 0, 10, 0, 10, 10] }] };
        window.Na__ImageViewer__Vector.setActive(false);
        window.Na__ImageViewer__OnVectorLoaded(m);
    }, P1);
    await page.keyboard.press('ArrowLeft'); await settle();
    await page.waitForFunction(function() { return window.Na__ImageViewer__Core.getImageSize().w === 4032; });
    v = await vx();
    check('read back: this session\'s polygons win over the model\'s', v.polygons.length === 3 && v.polygons[0].c === '#e15c3e', v.polygons.map(function(g) { return g.c; }));

    // ------------------------------------------------------------------ 14. forgotten with its image (contract 4.5)
    var canForget = await page.evaluate(function() { return typeof window.Na__ImageViewer__Core.forgetImage === 'function'; });
    if (canForget) {
        function held(k) { return page.evaluate(function(x) { return window.Na__ImageViewer__Vector.held(x); }, k); }
        var savesBefore = (await saves()).length;
        check('forget: the small copy holds polygons first', (await held(P2)).polygons === 3, await held(P2));
        await page.evaluate(function(p) { window.Na__ImageViewer__Core.forgetImage(p); }, P2);
        await settle();
        var hk = await held(P2);
        check('forget: its polygons go from memory', hk.polygons === 0 && !hk.stored && !hk.size, hk);
        check('forget: the other image keeps its own', (await held(P1)).polygons === 3);
        check('forget: nothing sent for it', (await saves()).length === savesBefore);
        await page.evaluate(function(p) { window.SKP_onFolderChosen([p.a, p.b]); }, { a: P1, b: P2 });   // the folder back, as it was
        await page.waitForFunction(function() { return window.Na__ImageViewer__Core.getImageSize().w === 4032; });
        await settle();
    } else {
        console.log('note: the Core has no forgetImage yet; forget is checked at M3');
    }

    // ------------------------------------------------------------------ 15. hand-off: another tool takes the canvas
    await setActive(true);
    await page.evaluate(function() { window.Na__ImageViewer__Core.claimTool('someone-else', function() {}); });
    await settle();
    v = await vx();
    check('hand-off: another tool lets the polygon tool go', !v.active && !v.draft, v);
    check('hand-off: polygons stay', v.polygons.length === 3);
    await page.evaluate(function() { window.Na__ImageViewer__Core.releaseTool('someone-else'); });
    await setActive(true);
    await h.clickImg(A); await h.clickImg(B);
    await page.evaluate(function() { window.Na__ImageViewer__Core.claimTool('someone-else', function() {}); });
    v = await vx();
    check('hand-off: the polygon in hand is dropped', !v.draft && v.polygons.length === 3);
    await page.evaluate(function() { window.Na__ImageViewer__Core.releaseTool('someone-else'); });

    // ------------------------------------------------------------------ 16. clear all, and the saved notice
    await setActive(true);
    await clear();
    check('clear: all polygons on this image go', (await vx()).polygons.length === 0);
    await undo();
    check('clear: one undo step', (await vx()).polygons.length === 3);
    await page.evaluate(function() { window.Na__ImageViewer__VectorOnSaved({ ok: false, path: 'x', error: 'disk full' }); });
    var toast = await page.$eval('#naImageViewer_markupToast', function(el) { return el.textContent; }).catch(function() { return ''; });
    check('notice: a failed save is shown', /disk full/.test(toast), toast);

    check('no page errors', t.errors.length === 0, t.errors);
    await t.browser.close();
    console.log('vector.ui: ' + passes + ' passed, ' + fails + ' failed');
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.log('ERROR ' + (e && e.stack || e)); process.exit(2); });
