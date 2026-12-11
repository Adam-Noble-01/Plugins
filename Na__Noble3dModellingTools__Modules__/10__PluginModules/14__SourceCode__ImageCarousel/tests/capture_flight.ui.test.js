/* Capture flight: the page's part of the capture animation (0.9.57), in headless Chromium.
 *
 * node tests/capture_flight.ui.test.js <playwright> <chrome.exe> [folder for screenshots]
 *  - the page tells Ruby where its canvas is (capture_flight_stage: shares of the page), once per layout
 *  - Incoming veils the canvas exactly, with a dashed landing pad the card's size in its middle
 *  - the veil hides the picture (pixels), lets clicks through, and Land opens it to the whole canvas
 *  - Land with landingMs 0 clears at once; a veil that is never landed clears itself
 *  - it plays with the system set to reduce motion (Adam's Windows has animation effects off)
 */
'use strict';
var path = require('path');
var harness = require('./perspective_ui_harness.js');
var playwright = require(process.argv[2] || 'playwright');
var CHROME = process.argv[3];
var SHOTS = process.argv[4];

var passes = 0, fails = 0;
function check(name, cond, detail) {
    if (cond) passes++;
    else { fails++; console.log('FAIL  ' + name + (detail !== undefined ? '  ' + JSON.stringify(detail) : '')); }
}
function near(a, b, tol) { return Math.abs(a - b) <= (tol === undefined ? 1.5 : tol); }

(async function main() {
    var t = await harness.open(playwright, CHROME, 'capture_flight');
    var page = t.page;
    await page.emulateMedia({ reducedMotion: 'reduce' });

    function calls(fn) { return page.evaluate(function(f) { return window.__calls.filter(function(c) { return c[0] === f; }).map(function(c) { return c[1]; }); }, fn); }
    function rects() {
        return page.evaluate(function() {
            function box(el) { if (!el) return null; var r = el.getBoundingClientRect(); return { left: r.left, top: r.top, width: r.width, height: r.height }; }
            var veil = document.querySelector('.naImageViewer__FlightVeil');
            var pad = document.querySelector('.naImageViewer__FlightPad');
            return { wrap: box(document.querySelector('.naImageViewer__CanvasWrap')), veil: box(veil), pad: box(pad),
                     veils: document.querySelectorAll('.naImageViewer__FlightVeil').length,
                     padBorder: pad ? window.getComputedStyle(pad).borderTopStyle : null,
                     pointer: veil ? window.getComputedStyle(veil).pointerEvents : null,
                     veiled: window.Na__ImageViewer__CaptureFlight__Veiled(), w: window.innerWidth, h: window.innerHeight };
        });
    }
    async function shot(name) { if (SHOTS) await page.screenshot({ path: path.join(SHOTS, name + '.png') }); }
    // How much of a strip across the canvas's middle shows the photo as it was before any veil (0 to 1)
    var reference = null;
    async function strip() {
        var r = (await rects()).wrap;
        var buf = await page.screenshot({ clip: { x: Math.round(r.left + r.width * 0.35), y: Math.round(r.top + r.height * 0.5) - 10, width: Math.round(r.width * 0.3), height: 20 } });
        var png = harness.decodePng(buf), out = [];
        for (var y = 0; y < png.h; y += 4) for (var x = 0; x < png.w; x += 5) out.push(png.px(x, y));
        return out;
    }
    async function photoShare() {
        var now = await strip(), same = 0;
        if (!reference) { reference = now; return 1; }
        for (var i = 0; i < now.length; i++) {
            var a = now[i], b = reference[i];
            if (b && Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]) + Math.abs(a[2] - b[2]) < 12) same++;
        }
        return same / now.length;
    }

    // ---------------------------------------------------------------- the stage report
    await page.waitForFunction(function() { return window.__calls.some(function(c) { return c[0] === 'capture_flight_stage'; }); }, null, { timeout: 4000 });
    var stages = await calls('capture_flight_stage');
    var first = await rects();
    var stage = JSON.parse(stages[stages.length - 1]);
    check('stage: the page reports its canvas to Ruby as a JSON string', typeof stages[0] === 'string' && ['left', 'top', 'right', 'bottom'].every(function(k) { return typeof stage[k] === 'number'; }), stages);
    check('stage: the shares are the canvas\'s place on the page', near(stage.left * first.w, first.wrap.left, 1) && near(stage.top * first.h, first.wrap.top, 1) &&
          near(stage.right * first.w, first.wrap.left + first.wrap.width, 1) && near(stage.bottom * first.h, first.wrap.top + first.wrap.height, 1), [stage, first.wrap]);
    var before = stages.length;
    await page.evaluate(function() { window.Na__ImageViewer__CaptureFlight__ReportStage(); });
    await page.waitForTimeout(350);
    check('stage: nothing is sent again while the layout stands', (await calls('capture_flight_stage')).length === before);
    await page.setViewportSize({ width: 1200, height: 800 });
    await page.waitForFunction(function(n) { return window.__calls.filter(function(c) { return c[0] === 'capture_flight_stage'; }).length > n; }, before, { timeout: 4000 });
    var resized = await rects();
    var stage2 = JSON.parse((await calls('capture_flight_stage')).pop());
    check('stage: a resized page reports its new canvas', near(stage2.right * resized.w, resized.wrap.left + resized.wrap.width, 1) && near(stage2.left * resized.w, resized.wrap.left, 1), [stage2, resized.wrap]);
    await page.setViewportSize(harness.VIEWPORT);
    await page.waitForTimeout(350);

    // ---------------------------------------------------------------- incoming: the veil and the pad
    await photoShare();                                                     // <-- The reference strip: the photo with no veil
    check('before: the photo shows on the canvas (the strip is not one flat colour)', reference.some(function(c) { return Math.abs(c[0] - reference[0][0]) + Math.abs(c[2] - reference[0][2]) > 20; }));
    check('before: no veil', (await rects()).veiled === false);
    var made = await page.evaluate(function() { return window.Na__ImageViewer__CaptureFlight__Incoming({ flightMs: 620, landingMs: 450, cardW: 314, cardH: 209, from: 'right' }); });
    var up = await rects();
    check('incoming: answers true and the veil is up', made === true && up.veiled === true && up.veils === 1);
    check('incoming: the veil covers the canvas exactly', near(up.veil.left, up.wrap.left) && near(up.veil.top, up.wrap.top) && near(up.veil.width, up.wrap.width) && near(up.veil.height, up.wrap.height), [up.veil, up.wrap]);
    check('incoming: the landing pad is about the card\'s size (it pulses a little)', up.pad.width > 314 * 0.9 && up.pad.width <= 315 && up.pad.height > 209 * 0.9 && up.pad.height <= 210, up.pad);
    check('incoming: the pad sits in the middle of the canvas', near(up.pad.left + up.pad.width / 2, up.wrap.left + up.wrap.width / 2, 2) && near(up.pad.top + up.pad.height / 2, up.wrap.top + up.wrap.height / 2, 2));
    check('incoming: the pad is dashed', up.padBorder === 'dashed');
    check('incoming: clicks pass through the veil', up.pointer === 'none');
    check('incoming: the picture is hidden while the card flies', (await photoShare()) < 0.02);
    await shot('capture_flight_1_veiled');
    var p1 = (await rects()).pad.width;
    await page.waitForTimeout(190);
    var p2 = (await rects()).pad.width;
    check('incoming: the pad pulses even with the system set to reduce motion', Math.abs(p1 - p2) > 0.5, [p1, p2]);

    // ---------------------------------------------------------------- landing
    var landed = await page.evaluate(function() { return window.Na__ImageViewer__CaptureFlight__Land({ landingMs: 450 }); });
    check('land: answers true', landed === true);
    await page.waitForTimeout(170);
    var mid = await rects();
    await shot('capture_flight_2_opening');
    check('land: the pad is opening (wider than the card, not yet the canvas)', mid.veiled && mid.pad.width > 330 && mid.pad.width <= mid.wrap.width + 12, mid.pad);
    check('land: the picture shows through the opening pad', (await photoShare()) > 0.9);
    check('land: the pad\'s edge is solid now', mid.padBorder === 'solid');
    await page.waitForFunction(function() { return !window.Na__ImageViewer__CaptureFlight__Veiled(); }, null, { timeout: 2000 });
    var gone = await rects();
    check('land: the veil is gone and nothing is left on the page', gone.veils === 0 && gone.veil === null);
    check('land: the whole picture shows again', (await photoShare()) > 0.98);
    check('land: with no veil, Land answers false', (await page.evaluate(function() { return window.Na__ImageViewer__CaptureFlight__Land({ landingMs: 450 }); })) === false);
    await shot('capture_flight_3_landed');

    // ---------------------------------------------------------------- cut short, twice, never stuck
    await page.evaluate(function() { window.Na__ImageViewer__CaptureFlight__Incoming({ flightMs: 620, landingMs: 450, cardW: 314, cardH: 209 }); });
    await page.evaluate(function() { window.Na__ImageViewer__CaptureFlight__Incoming({ flightMs: 620, landingMs: 450, cardW: 314, cardH: 209 }); });
    check('a second flight replaces the first veil (never two)', (await rects()).veils === 1);
    await page.evaluate(function() { window.Na__ImageViewer__CaptureFlight__Land({ landingMs: 0 }); });
    check('a flight cut short clears the veil at once', (await rects()).veils === 0);

    await page.evaluate(function() { window.Na__ImageViewer__CaptureFlight__Incoming({ flightMs: 100, landingMs: 100, cardW: 5000, cardH: 5000 }); });
    var huge = await rects();
    check('a card bigger than the canvas is held inside it', huge.pad.width <= huge.wrap.width * 0.8 + 1 && huge.pad.height <= huge.wrap.height * 0.8 + 1, huge.pad);
    await page.waitForTimeout(900);
    check('a veil that is never landed is still up just after the flight', (await rects()).veiled === true);
    await page.waitForFunction(function() { return !window.Na__ImageViewer__CaptureFlight__Veiled(); }, null, { timeout: 2500 });
    check('a veil that is never landed clears itself', (await rects()).veils === 0);

    await page.evaluate(function() { window.Na__ImageViewer__CaptureFlight__Incoming({}); });
    var bare = await rects();
    check('incoming with no numbers still veils, with a default pad', bare.veiled && bare.pad.width > 200 && bare.pad.height > 100, bare.pad);
    await page.setViewportSize({ width: 1100, height: 760 });
    await page.waitForTimeout(120);
    var moved = await rects();
    check('a resize while veiled keeps the veil on the canvas', near(moved.veil.left, moved.wrap.left) && near(moved.veil.width, moved.wrap.width) && near(moved.veil.height, moved.wrap.height), [moved.veil, moved.wrap]);
    await page.evaluate(function() { window.Na__ImageViewer__CaptureFlight__Land({ landingMs: 0 }); });
    await page.setViewportSize(harness.VIEWPORT);

    check('no page errors', t.errors.length === 0, t.errors);
    console.log(passes + ' passed, ' + fails + ' failed');
    await t.browser.close();
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.error(e); process.exit(2); });
