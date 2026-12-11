/* The pen and highlighter looks ported from IdeaSpace (11-Dec-2026), in the
 * real Image Viewer dialog, in headless Chromium.
 *
 * node tests/markup_looks.ui.test.js <playwright> <chrome.exe>
 * On the synthetic house photo (flat sky above and beside the house, so a
 * mark's colour can be read back from a screenshot):
 *  - the pen's options: three types, five weights, two palette rows, a sample
 *    drawn with the chosen look
 *  - a Sketchy stroke keeps its type and weight, in the model too
 *  - IdeaSpace's smoothing eases a sharp corner
 *  - the highlighter: drawn while it is drawn, under the ink, multiplied over
 *    the photo once even where it crosses itself, straight with Shift
 *  - strokes read from the model: Technical draws a wobbly run dead straight
 *    where Digital follows it, an old stroke with no weight still draws, a
 *    Sketchy stroke draws the same after every reload, and the Part eraser's
 *    pieces keep the type and weight
 */
'use strict';
var path = require('path');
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

var decodePng = harness.decodePng;

(async function main() {
    var t = await harness.open(playwright, CHROME, 'markup_looks');
    var page = t.page, h = t.h;
    var P1 = slash(path.join(t.out, 'markup_looks_house.png')), P2 = slash(path.join(t.out, 'markup_looks_house_small.png'));
    var W1 = 4032, H1 = 3024;
    var SKY = [150, 190, 230];
    function isSky(px) { return near(px[0], SKY[0], 3) && near(px[1], SKY[1], 3) && near(px[2], SKY[2], 3); }

    function mk() { return page.evaluate(function() { return window.Na__ImageViewer__Markup.inspect(); }); }
    function zoom() { return page.evaluate(function() { return window.Na__ImageViewer__Core.getZoom(); }); }
    function saves() { return page.evaluate(function() { return window.__calls.filter(function(c) { return c[0] === 'markup_save'; }).map(function(c) { return JSON.parse(c[1]); }); }); }
    async function lastSave(photo) {
        var all = (await saves()).filter(function(s) { return s.path === photo; });
        return all[all.length - 1] || null;
    }
    async function settle() {
        await page.evaluate(function() { return new Promise(function(r) { requestAnimationFrame(function() { requestAnimationFrame(r); }); }); });
    }
    async function offCanvas() { await page.mouse.move(5, 5); await settle(); }
    async function shot() {
        var box = await page.$eval('#naImageViewer_canvas', function(el) { var r = el.getBoundingClientRect(); return { x: r.left, y: r.top, width: r.width, height: r.height }; });
        var png = decodePng(await page.screenshot({ clip: box }));
        return {
            at: async function(pt) { var s = await h.screenOf(pt); return png.px(Math.round(s.x - box.x), Math.round(s.y - box.y)); },
            atScreen: function(x, y) { return png.px(Math.round(x - box.x), Math.round(y - box.y)); },
            rel: function(x, y) { return png.px(x, y); },
            w: png.w, h: png.h
        };
    }
    async function darkest(sh, pt, r) {
        var c = await h.screenOf(pt), best = null;
        for (var dy = -r; dy <= r; dy++) for (var dx = -r; dx <= r; dx++) {
            var px = sh.atScreen(c.x + dx, c.y + dy);
            if (!best || px[0] + px[1] + px[2] < best[0] + best[1] + best[2]) best = px;
        }
        return best;
    }
    async function drag(pts, opt) {
        opt = opt || {};
        var s0 = await h.screenOf(pts[0]);
        await page.mouse.move(s0.x, s0.y);
        await page.mouse.down();
        for (var i = 1; i < pts.length; i++) {
            var s = await h.screenOf(pts[i]);
            await page.mouse.move(s.x, s.y, { steps: opt.steps || 8 });
        }
        if (!opt.hold) await page.mouse.up();
    }
    async function openFlyout(toolButton) {
        if (!(await mk()).flyout) await page.click(toolButton);
    }
    async function sampleData() {
        return page.$eval('#naImageViewer_markupSample', function(c) { return Array.prototype.slice.call(c.getContext('2d').getImageData(0, 0, c.width, c.height).data); });
    }
    function inkedCount(data) { var n = 0; for (var i = 0; i < data.length; i += 4) if (data[i + 3] === 255 && data[i] + data[i + 1] + data[i + 2] < 600) n++; return n; }   // <-- Drawn, and not the white ground
    function differ(a, b) { var n = 0; for (var i = 0; i < a.length; i += 4) if (Math.abs(a[i] - b[i]) + Math.abs(a[i + 1] - b[i + 1]) + Math.abs(a[i + 2] - b[i + 2]) > 30) n++; return n; }
    function toPhoto(x, y) { return [x + W1 / 2, y + H1 / 2]; }

    // ---------------------------------------------------------------- the pen's options
    await page.click('#naImageViewer_btnMarkup');
    await page.keyboard.press('p');
    await openFlyout('#naImageViewer_markupPen');
    var types = await page.$$eval('[data-act="type"]', function(els) { return els.map(function(e) { return e.getAttribute('data-value') + (e.getAttribute('aria-pressed') === 'true' ? '*' : ''); }); });
    check('the pen offers IdeaSpace\'s three types, Digital chosen', types.join() === 'digital*,technical,sketchy', types);
    var weights = await page.$$eval('.naImageViewer__MarkupSize', function(els) { return els.map(function(e) { return e.getAttribute('data-value') + (e.getAttribute('aria-pressed') === 'true' ? '*' : ''); }); });
    check('five weights, Fine to Heavy, Medium chosen', weights.join() === '0.35,0.5,0.7*,1,2', weights);
    var swatches = await page.$$eval('.naImageViewer__MarkupSwatch', function(els) { return els.map(function(e) { return [e.getAttribute('data-value'), e.getAttribute('title')]; }); });
    check('two palette rows: Ink, then Soft with White last', swatches.length === 17 && swatches[0][0] === '#172b3a' && swatches[1][0] === '#e15c3e' && swatches[1][1] === 'Red-orange' && swatches[16][0] === '#ffffff', swatches.map(function(q) { return q[0]; }));
    var navyOn = await page.$eval('.naImageViewer__MarkupSwatch[data-value="#172b3a"]', function(e) { return e.getAttribute('aria-pressed'); });
    check('Navy chosen, as in IdeaSpace', navyOn === 'true');
    var digitalSample = await sampleData();
    check('the sample shows the Digital pen', inkedCount(digitalSample) > 150, inkedCount(digitalSample));
    await page.click('[data-act="type"][data-value="technical"]');
    var technicalSample = await sampleData();
    check('choosing Technical redraws the sample its way', (await mk()).pen.type === 'technical' && differ(digitalSample, technicalSample) > 20, differ(digitalSample, technicalSample));
    await page.click('[data-act="type"][data-value="sketchy"]');
    var sketchySample = await sampleData();
    check('and Sketchy its way', (await mk()).pen.type === 'sketchy' && differ(digitalSample, sketchySample) > 20 && differ(technicalSample, sketchySample) > 20);
    await page.click('.naImageViewer__MarkupSize[data-value="2"]');
    var info = await mk();
    check('Heavy is 2 mm, 8 px on screen', info.pen.mm === 2 && info.pen.size === 8, info.pen);
    await page.keyboard.press('Escape');

    // ---------------------------------------------------------------- a Sketchy stroke
    var Z = await zoom();
    await drag([{ x: -1900, y: -1300 }, { x: -1500, y: -1250 }, { x: -1150, y: -1300 }]);
    info = await mk();
    var sk = info.strokes[0];
    check('a Sketchy stroke keeps its type and weight', info.strokes.length === 1 && sk.t === 'sketchy' && sk.m === 2 && near(sk.w * Z, 8, 0.3), sk && [sk.t, sk.m, sk.w * Z]);
    check('drawn as filled ribbons, the first pass solid', info.looks[0].parts.length >= 1 && info.looks[0].parts.every(function(p) { return /^fill:/.test(p); }) && info.looks[0].parts[0] === 'fill:1', info.looks[0].parts);
    var save = await lastSave(P1);
    check('and the model is sent its type and weight', save && save.strokes[0].t === 'sketchy' && save.strokes[0].m === 2, save && save.strokes[0]);
    await offCanvas();
    var s = await shot();
    check('it is drawn', !isSky(await darkest(s, { x: -1500, y: -1260 }, 6)));

    // Back to the Digital pen at Medium.
    await openFlyout('#naImageViewer_markupPen');
    await page.click('[data-act="type"][data-value="digital"]');
    await page.click('.naImageViewer__MarkupSize[data-value="0.7"]');
    await page.keyboard.press('Escape');

    // ---------------------------------------------------------------- smoothing eases a corner
    await drag([{ x: -700, y: -1450 }, { x: -400, y: -1050 }, { x: -100, y: -1450 }]);
    info = await mk();
    var vee = info.strokes[1], nd = Infinity;
    for (var q = 0; q < vee.p.length; q += 2) nd = Math.min(nd, Math.hypot(vee.p[q] - -400, vee.p[q + 1] - -1050));
    console.log('  the sharp corner is eased by ' + nd.toFixed(1) + ' photo px (' + (nd * Z).toFixed(1) + ' screen px)');
    check('IdeaSpace\'s smoothing eases a sharp corner', nd * Z > 3 && nd * Z < 30, nd * Z);
    check('and keeps few points', vee.n >= 3 && vee.n <= 30, vee.n);
    check('every point kept to 0.01 px', info.strokes.every(function(st) { return st.p.every(function(v) { return Math.abs(Math.round(v * 100) / 100 - v) < 1e-9; }); }));

    // ---------------------------------------------------------------- the highlighter under the ink
    await drag([{ x: -1900, y: -900 }, { x: -1250, y: -900 }]);                         // a pen line first
    await page.keyboard.press('h');
    info = await mk();
    check('the highlighter is yellow at M', info.hl.colour === '#ffee00' && info.hl.mm === 6);
    await drag([{ x: -1600, y: -1150 }, { x: -1600, y: -650 }], { hold: true });       // then a highlighter across it
    var live = await shot();
    var liveAt = await live.at({ x: -1600, y: -1000 });
    check('the highlighter shows while it is drawn', !isSky(liveAt) && liveAt[2] < SKY[2] - 60, liveAt);
    await page.mouse.up();
    await offCanvas();
    s = await shot();
    var cross = await darkest(s, { x: -1600, y: -900 }, 1);
    console.log('  where the highlighter crosses the pen: ' + JSON.stringify(cross));
    check('it sits under the ink: the pen keeps its own navy', cross[2] > 45 && cross[0] < 40, cross);
    var band = await s.at({ x: -1600, y: -750 });
    check('and tints the photo beside it', near(band[0], 150, 4) && near(band[1], 183, 4) && near(band[2], 104, 5), band);

    // ---------------------------------------------------------------- exports match the screen
    // The snapshot (renderView) lays the overlays on the photo afterwards; the
    // full-size export (renderExport) draws them on it. Both must show the band
    // multiplied, and neither may taint the picture. The clean copy is the
    // photo's own bytes, as Ruby sends them when the file would taint.
    var clean = 'data:image/png;base64,' + require('fs').readFileSync(P1.split('/').join(path.sep)).toString('base64');
    var exp = await page.evaluate(async function(args) {
        var core = window.Na__ImageViewer__Core, out = {};
        var img = new Image();
        await new Promise(function(r) { img.onload = r; img.src = args.clean; });
        function read(canvas, x, y) { return Array.prototype.slice.call(canvas.getContext('2d').getImageData(Math.round(x), Math.round(y), 1, 1).data, 0, 3); }
        function darkest(canvas, x, y) {
            var best = null;
            for (var dy = -2; dy <= 2; dy++) for (var dx = -2; dx <= 2; dx++) { var px = read(canvas, x + dx, y + dy); if (!best || px[0] + px[1] + px[2] < best[0] + best[1] + best[2]) best = px; }
            return best;
        }
        function viewAt(view, pt, dark) {
            var size = core.getImageSize(), xs = [], ys = [];
            [[-1, -1], [1, -1], [1, 1], [-1, 1]].forEach(function(q) { var s = core.imgToScreen({ x: q[0] * size.w / 2, y: q[1] * size.h / 2 }); xs.push(s.x); ys.push(s.y); });
            var bx = Math.max(0, Math.floor(Math.min.apply(null, xs))), by = Math.max(0, Math.floor(Math.min.apply(null, ys)));
            var s = core.imgToScreen(pt);
            return (dark ? darkest : read)(view.canvas, s.x - bx, s.y - by);
        }
        var plain = core.renderView(null);
        try { plain.canvas.toDataURL(); out.plainSaves = true; } catch (e) { out.plainSaves = false; }
        var view = core.renderView(img);
        try { view.canvas.toDataURL(); out.cleanSaves = true; } catch (e) { out.cleanSaves = false; }
        out.viewBand = viewAt(view, args.band);
        out.viewSky  = viewAt(view, args.sky);
        out.viewPen  = viewAt(view, args.pen, true);
        out.coreOffers = typeof core.getExportImage === 'function' && core.getExportImage() === null;   // <-- The Core's own (A, 0.9.56): nothing outside an export
        var own = core.getExportImage;
        core.getExportImage = function() { return img; };                 // <-- A stand-in, as a Core that hands the clean copy straight over
        var hooked = core.renderView(img);
        out.hookedBand = viewAt(hooked, args.band);
        try { hooked.canvas.toDataURL(); out.hookedSaves = true; } catch (e) { out.hookedSaves = false; }
        core.getExportImage = function() { return null; };               // <-- A Core with no clean copy: the markup falls back to the viewer's own photo, which taints (board Post 11)
        var bare = core.renderView(img);
        try { bare.canvas.toDataURL(); out.bareSaves = true; } catch (e) { out.bareSaves = false; }
        out.bareBand = out.bareSaves ? viewAt(bare, args.band) : null;    // <-- A tainted canvas cannot be read: the check fails, the suite goes on
        if (own) core.getExportImage = own;                               // <-- Put the Core's own back, never take it away
        else     delete core.getExportImage;
        out.restored = core.getExportImage === own;
        var full = core.renderExport(img), size = core.getImageSize();
        out.fullBand = read(full, args.band.x + size.w / 2, args.band.y + size.h / 2);
        try { full.toDataURL(); out.fullSaves = true; } catch (e) { out.fullSaves = false; }
        return out;
    }, { clean: clean, band: { x: -1600, y: -750 }, sky: { x: -1900, y: -1450 }, pen: { x: -1450, y: -900 } });
    console.log('  exports: ' + JSON.stringify(exp));
    function multiplied(px) { return near(px[0], 150, 6) && near(px[1], 183, 6) && near(px[2], 104, 8); }
    check('a snapshot from the clean copy saves: the markup never taints it', exp.cleanSaves && exp.hookedSaves, exp);
    check('the snapshot shows the band multiplied, as on screen', multiplied(exp.hookedBand), exp.hookedBand);
    check('with no clean copy offered, the viewer\'s own photo is not laid on: the snapshot still saves, the band plain', exp.bareSaves && !!exp.bareBand && !isSky(exp.bareBand), [exp.bareSaves, exp.bareBand]);
    check('the Core offers its clean copy only during an export, and keeps it after this test', exp.coreOffers && exp.restored, [exp.coreOffers, exp.restored]);
    check('through the Core\'s own, the snapshot shows the band multiplied too', multiplied(exp.viewBand), exp.viewBand);
    check('and the sky beside it untouched', isSky(exp.viewSky), exp.viewSky);
    check('and the pen over it', exp.viewPen[2] < 90, exp.viewPen);
    check('the full-size export shows the band multiplied too', multiplied(exp.fullBand) && exp.fullSaves, exp.fullBand);

    // ---------------------------------------------------------------- one pass, even where it crosses itself
    await drag([{ x: 1300, y: -900 }, { x: 1900, y: -900 }, { x: 1900, y: -500 }, { x: 1600, y: -500 }, { x: 1600, y: -1150 }]);
    await offCanvas();
    s = await shot();
    var once = await s.at({ x: 1450, y: -900 }), twice = await s.at({ x: 1600, y: -900 });
    console.log('  highlighter once: ' + JSON.stringify(once) + ', where it crosses itself: ' + JSON.stringify(twice));
    check('where it crosses itself it does not double up', near(once[2], twice[2], 5) && near(once[1], twice[1], 5), [once, twice]);

    // ---------------------------------------------------------------- Shift: straight
    await page.keyboard.down('Shift');
    await drag([{ x: 1300, y: -1450 }, { x: 1500, y: -1250 }, { x: 1700, y: -1450 }, { x: 1900, y: -1150 }]);
    await page.keyboard.up('Shift');
    info = await mk();
    var line = info.strokes[info.strokes.length - 1];
    check('with Shift held the highlighter draws straight from where it started', line.k === 'hl' && line.n === 2 && near(line.p[0], 1300, 6) && near(line.p[1], -1450, 6) && near(line.p[2], 1900, 6) && near(line.p[3], -1150, 6), line && line.p);
    await offCanvas();
    s = await shot();
    check('and nothing is drawn along the wiggle it skipped', isSky(await s.at({ x: 1700, y: -1450 })));

    // ---------------------------------------------------------------- Shift: the pen straight too
    // Adam, 11-Dec-2026: "holding shift plus drawing should create straight lines".
    await page.keyboard.press('p');
    var rows = [['digital', -1150], ['technical', -900], ['sketchy', -650]];   // <-- Below the floating toolbar
    var undoOk = null;
    await offCanvas();
    var plainShot = await shot(), plainMids = [], plainSkips = [];
    for (var pi = 0; pi < rows.length; pi++) {
        plainMids.push(await plainShot.at({ x: 600, y: rows[pi][1] }));
        plainSkips.push(await plainShot.at({ x: 450, y: rows[pi][1] + 180 }));
    }
    function same(a, b) { return near(a[0], b[0], 3) && near(a[1], b[1], 3) && near(a[2], b[2], 3); }
    function sum(px) { return px[0] + px[1] + px[2]; }
    for (var ri = 0; ri < rows.length; ri++) {
        await openFlyout('#naImageViewer_markupPen');
        await page.click('[data-act="type"][data-value="' + rows[ri][0] + '"]');
        await page.keyboard.press('Escape');
        var y0 = rows[ri][1];
        var count0 = (await mk()).strokes.length;
        await page.keyboard.down('Shift');
        await drag([{ x: 200, y: y0 }, { x: 450, y: y0 + 180 }, { x: 700, y: y0 + 150 }, { x: 1000, y: y0 }]);
        await page.keyboard.up('Shift');
        info = await mk();
        var pl = info.strokes[info.strokes.length - 1];
        check('with Shift held the ' + rows[ri][0] + ' pen draws straight from where it started: one mark, two points',
            info.strokes.length === count0 + 1 && pl.k === 'pen' && pl.n === 2 && near(pl.p[0], 200, 6) && near(pl.p[1], y0, 6) && near(pl.p[2], 1000, 6) && near(pl.p[3], y0, 6)
            && pl.t === (rows[ri][0] === 'digital' ? null : rows[ri][0]), pl);
        if (ri === 0) {
            await page.keyboard.press('Control+z');
            var nUndo = (await mk()).strokes.length;
            await page.keyboard.press('Control+y');
            undoOk = nUndo === count0 && (await mk()).strokes.length === count0 + 1;
        }
    }
    check('one Ctrl+Z takes the straight line, Ctrl+Y brings it back', undoOk);
    var svStraight = (await lastSave(P1)).strokes.slice(-3);
    check('each is saved as a two-point stroke with its type', svStraight.every(function(q) { return q.k === 'pen' && q.p.length === 4; })
        && svStraight.map(function(q) { return q.t || 'digital'; }).join() === 'digital,technical,sketchy', svStraight);
    await offCanvas();
    s = await shot();
    var mids = [], skips = [];
    for (ri = 0; ri < rows.length; ri++) {
        mids.push(await darkest(s, { x: 600, y: rows[ri][1] }, 3));
        skips.push(await s.at({ x: 450, y: rows[ri][1] + 180 }));
    }
    console.log('  straight pens on screen: ' + JSON.stringify(mids) + ' on ' + JSON.stringify(plainMids));
    function inked(px, under) { return sum(px) < 480 && sum(px) < sum(under) - 90; }
    check('each is drawn along its line', mids.every(function(px, i) { return inked(px, plainMids[i]); }), mids);
    check('and nothing along the wiggle it skipped', skips.every(function(px, i) { return same(px, plainSkips[i]); }), [skips, plainSkips]);
    var baked = await page.evaluate(async function(args) {
        var core = window.Na__ImageViewer__Core;
        var img = new Image();
        await new Promise(function(r) { img.onload = r; img.src = args.clean; });
        function read(canvas, x, y) { return Array.prototype.slice.call(canvas.getContext('2d').getImageData(Math.round(x), Math.round(y), 1, 1).data, 0, 3); }
        function darkest(canvas, x, y, r) {
            var best = null;
            for (var dy = -r; dy <= r; dy++) for (var dx = -r; dx <= r; dx++) { var px = read(canvas, x + dx, y + dy); if (!best || px[0] + px[1] + px[2] < best[0] + best[1] + best[2]) best = px; }
            return best;
        }
        var size = core.getImageSize();
        var full = core.renderExport(img);
        var view = core.renderView(img), xs = [], ys = [];
        [[-1, -1], [1, -1], [1, 1], [-1, 1]].forEach(function(q) { var p = core.imgToScreen({ x: q[0] * size.w / 2, y: q[1] * size.h / 2 }); xs.push(p.x); ys.push(p.y); });
        var bx = Math.max(0, Math.floor(Math.min.apply(null, xs))), by = Math.max(0, Math.floor(Math.min.apply(null, ys)));
        return {
            full: args.ys.map(function(y) { return darkest(full, 600 + size.w / 2, y + size.h / 2, 4); }),
            fullSkip: args.ys.map(function(y) { return read(full, 450 + size.w / 2, y + 180 + size.h / 2); }),
            photo: (function() {
                var c = document.createElement('canvas'); c.width = img.naturalWidth; c.height = img.naturalHeight;
                c.getContext('2d').drawImage(img, 0, 0);
                return args.ys.map(function(y) { return [read(c, 600 + size.w / 2, y + size.h / 2), read(c, 450 + size.w / 2, y + 180 + size.h / 2)]; });
            })(),
            view: args.ys.map(function(y) { var p = core.imgToScreen({ x: 600, y: y }); return darkest(view.canvas, p.x - bx, p.y - by, 3); })
        };
    }, { clean: clean, ys: rows.map(function(r) { return r[1]; }) });
    console.log('  straight pens baked: ' + JSON.stringify(baked));
    check('the full-size export draws each straight line, and nothing along the wiggle', baked.full.every(function(px, i) { return inked(px, baked.photo[i][0]); })
        && baked.fullSkip.every(function(px, i) { return same(px, baked.photo[i][1]); }), [baked.full, baked.fullSkip, baked.photo]);
    check('and so does the snapshot', baked.view.every(function(px, i) { return inked(px, baked.photo[i][0]); }), baked.view);

    // Shift pressed mid-stroke turns it straight; let go, it carries on free.
    var m0 = await h.screenOf({ x: 200, y: -470 });
    await page.mouse.move(m0.x, m0.y);
    await page.mouse.down();
    for (var pt of [{ x: 350, y: -400 }, { x: 500, y: -520 }]) { var q0 = await h.screenOf(pt); await page.mouse.move(q0.x, q0.y, { steps: 6 }); }
    await page.keyboard.down('Shift');
    var m1 = await h.screenOf({ x: 900, y: -470 });
    await page.mouse.move(m1.x, m1.y, { steps: 6 });
    await page.mouse.up();
    await page.keyboard.up('Shift');
    var pressed = (await mk()).strokes.slice(-1)[0];
    check('Shift pressed mid-stroke: straight from the start to the pointer', pressed.n === 2 && near(pressed.p[0], 200, 6) && near(pressed.p[1], -470, 6) && near(pressed.p[2], 900, 6) && near(pressed.p[3], -470, 6), pressed.p);
    await page.keyboard.down('Shift');
    var r0 = await h.screenOf({ x: 200, y: -300 });
    await page.mouse.move(r0.x, r0.y);
    await page.mouse.down();
    var r1 = await h.screenOf({ x: 450, y: -300 });
    await page.mouse.move(r1.x, r1.y, { steps: 6 });
    await page.keyboard.up('Shift');
    for (var pt2 of [{ x: 600, y: -150 }, { x: 800, y: -330 }, { x: 950, y: -150 }]) { var q1 = await h.screenOf(pt2); await page.mouse.move(q1.x, q1.y, { steps: 8 }); }
    await page.mouse.up();
    var freed = (await mk()).strokes.slice(-1)[0];
    var bends = 0;
    for (var bi = 0; bi < freed.p.length; bi += 2) if (freed.p[bi] > 550 && freed.p[bi + 1] > -250) bends++;
    check('Shift let go mid-stroke: it carries on free from the line\'s end', freed.n > 2 && near(freed.p[0], 200, 6) && near(freed.p[1], -300, 6) && bends > 0, freed.p);
    check('no page errors so far', t.errors.length === 0, t.errors);

    // ---------------------------------------------------------------- strokes read from the model
    // A wobbly run, as Technical and as Digital, and an old stroke with no weight.
    var wobble = [];
    for (var x = -1950, k = 0; x <= -1150; x += 40, k++) wobble.push(x, k % 2 ? 6 : -6);
    function run(y) { var out = []; for (var i = 0; i < wobble.length; i += 2) { var p = toPhoto(wobble[i], wobble[i + 1] + y); out.push(p[0], p[1]); } return out; }
    var penW = +(2.8 / Z).toFixed(2);
    var sketchy = { k: 'pen', c: '#172b3a', w: +(8 / Z).toFixed(2), m: 2, t: 'sketchy', p: [].concat(toPhoto(1250, -1300), toPhoto(1600, -1200), toPhoto(1950, -1300)) };
    var served = {};
    served[P1] = { w: W1, h: H1, strokes: [
        { k: 'pen', c: '#172b3a', w: penW, m: 0.7, t: 'technical', p: run(-1300) },
        { k: 'pen', c: '#172b3a', w: penW, m: 0.7, p: run(-1000) },
        { k: 'pen', c: '#1b1f24', w: +(4 / Z).toFixed(2), p: [].concat(toPhoto(-1900, -750), toPhoto(-1200, -750)) },
        { k: 'hl', c: '#ffe600', w: +(24 / Z).toFixed(2), p: [].concat(toPhoto(-600, -1300), toPhoto(200, -1300)) },
        sketchy
    ] };
    async function reopen(map) {
        await page.reload();
        await page.waitForFunction(function() { return !!window.Na__ImageViewer__Markup; });
        await page.evaluate(function(m) { window.Na__ImageViewer__OnMarkupLoaded(m); }, map);
        await page.evaluate(function(list) { window.SKP_onFolderChosen(list); }, [P1, P2]);
        await page.waitForFunction(function() { return window.Na__ImageViewer__Core.getImageSize().w === 4032; });
        await settle();
        await offCanvas();
    }
    await reopen(served);
    info = await mk();
    check('the model\'s five strokes are read', info.strokes.length === 5, info.strokes.length);
    check('with their types and weights', info.strokes[0].t === 'technical' && info.strokes[1].t === null && info.strokes[0].m === 0.7 && info.strokes[4].t === 'sketchy' && info.strokes[4].m === 2, info.strokes.map(function(q) { return [q.t, q.m]; }));
    check('a stroke saved before weights were kept draws at the default weight', info.strokes[2].m === null && near(info.looks[2].z, info.strokes[2].w / 0.7, 1e-6) && near(info.looks[3].z, info.strokes[3].w / 6, 1e-6), [info.looks[2].z, info.looks[3].z]);
    s = await shot();
    // Where the ink's middle is, column by column along each run.
    async function centres(y) {
        var out = [];
        for (var cx = -1850; cx <= -1250; cx += 20) {
            var c = await h.screenOf({ x: cx, y: y }), sum = 0, wsum = 0;
            for (var dy = -7; dy <= 7; dy++) {
                var px = s.atScreen(c.x, c.y + dy), dark = Math.max(0, (SKY[0] + SKY[1] + SKY[2]) - (px[0] + px[1] + px[2]));
                sum += dark * dy; wsum += dark;
            }
            if (wsum > 0) out.push(sum / wsum);
        }
        return out;
    }
    function spread(list) { var m = list.reduce(function(a, v) { return a + v; }, 0) / list.length; return Math.sqrt(list.reduce(function(a, v) { return a + (v - m) * (v - m); }, 0) / list.length); }
    var tech = await centres(-1300), digi = await centres(-1000);
    console.log('  a wobbly run: Technical strays ' + spread(tech).toFixed(2) + ' px, Digital ' + spread(digi).toFixed(2) + ' px');
    check('Technical draws a wobbly run dead straight', tech.length > 20 && spread(tech) < 0.35, spread(tech));
    check('where Digital follows the wobble', digi.length > 20 && spread(digi) > 0.7, spread(digi));
    check('the old stroke is drawn', !isSky(await darkest(s, { x: -1500, y: -750 }, 2)));

    // The same Sketchy stroke draws the same after a reload: its wobble comes from its points.
    var firstLook = [];
    for (var yy = -1340; yy <= -1160; yy += 4) for (var xx = 1150; xx <= 2000; xx += 6) firstLook.push(await s.at({ x: xx, y: yy }));
    var inkedSketchy = firstLook.filter(function(px) { return !isSky(px); }).length;
    await reopen(served);
    s = await shot();
    var changed = 0, i2 = 0;
    for (yy = -1340; yy <= -1160; yy += 4) for (xx = 1150; xx <= 2000; xx += 6) {
        var a = firstLook[i2++], b = await s.at({ x: xx, y: yy });
        if (Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]) + Math.abs(a[2] - b[2]) > 12) changed++;
    }
    check('a Sketchy stroke draws the same after a reload', inkedSketchy > 30 && changed === 0, [inkedSketchy, changed]);

    // The Part eraser's pieces keep the pen's type and weight.
    await page.click('#naImageViewer_btnMarkup');
    await page.keyboard.press('e');
    await openFlyout('#naImageViewer_markupEraser');
    await page.click('[data-act="mode"][data-value="part"]');
    await page.keyboard.press('Escape');
    await drag([{ x: 1600, y: -1450 }, { x: 1600, y: -1050 }]);
    info = await mk();
    var pieces = info.strokes.filter(function(q) { return q.t === 'sketchy'; });
    check('the Part eraser cuts the Sketchy stroke in two', pieces.length === 2, info.strokes.map(function(q) { return q.k + ':' + q.t; }));
    check('and both pieces keep its type and weight', pieces.every(function(q) { return q.m === 2 && near(q.w, sketchy.w, 0.01); }), pieces.map(function(q) { return [q.m, q.w]; }));
    save = await lastSave(P1);
    check('the model is sent the pieces with theirs', save && save.strokes.filter(function(q) { return q.t === 'sketchy' && q.m === 2; }).length === 2);

    check('no page errors', t.errors.length === 0, t.errors);
    await t.browser.close();
    console.log('\n' + passes + ' passed, ' + fails + ' failed');
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.error(e); process.exit(1); });
