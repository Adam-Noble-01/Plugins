/* Capture New: the bottom bar's button between its two dividers (0.9.57), in headless Chromium.
 *
 * node tests/capture_new.ui.test.js <playwright> <chrome.exe> [folder for screenshots]
 *  - Adam, 11-Dec-2026: "[Snapshot to Notepad] [Send to Notepad] | Capture New | [Delete] [Reveal] [Copy Path]"
 *  - the button sits between its two dividers in both galleries (Photos, Captures, an empty Captures)
 *  - it is icon-led, says "Capture New", and its tooltip names the command and the shortcut
 *  - a click asks Ruby's capture_viewport, once however often it is pressed while busy, and the
 *    answer opens the new capture in Captures with the pen ready (the tile's own route)
 *  - a failed capture asked from the bar says so on the bar's button
 *  - a divider never shows with nothing on one side, and two never touch
 *  - Copy Path copies into the harness's clipboard record, never Adam's clipboard (VALIDATOR V5, board post 18)
 *  - Clip (contract 4.10) sits after Capture New in Photos, as both make a new capture (MANAGER, board post 21)
 *  - the bar never scrolls sideways from 620 to 1200 px, in both galleries (short words up to 820 px and from 861 to 900 px;
 *    with Clip and its icon showing in Photos, up to 960 px; the bar's icons go up to 650 px)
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
// The short words: up to 820 px, and 861 to 900 px (where the thumbnails widen); with Clip showing (Photos), up to 960 px
function na_short(w, gallery) { return gallery === 'photos' ? w <= 960 : (w <= 820 || (w >= 861 && w <= 900)); }
function slash(p) { return p.split(path.sep).join('/'); }

var PHOTO_ORDER = 'SnapshotNotepad|SendNotepad|div|CaptureNew|Clip|div|SaveImage|Reveal|Copy';
var CAPS_ORDER  = 'SnapshotNotepad|SendCapture|div|CaptureNew|div|DeleteCapture|Reveal|Copy';

(async function main() {
    var t = await harness.open(playwright, CHROME, 'capture_new');
    var page = t.page;

    var capDir = path.join(t.out, 'capture_new_cache', '01__AppCache__ViewportCaptures');
    fs.mkdirSync(capDir, { recursive: true });
    var CAP1 = slash(path.join(capDir, 'CAP_1a2b3c4d__ViewportCapture__.png'));
    var CAP2 = slash(path.join(capDir, 'CAP_5e6f7a8b__ViewportCapture__.png'));
    fs.copyFileSync(path.join(t.out, 'capture_new_house_small.png'), CAP1);
    fs.copyFileSync(path.join(t.out, 'capture_new_house_small.png'), CAP2);
    var CAPTIONS = {};
    CAPTIONS[CAP1] = 'Viewport Capture 01';
    CAPTIONS[CAP2] = 'Viewport Capture 02';

    function settle() {
        return page.evaluate(function() { return new Promise(function(r) { requestAnimationFrame(function() { requestAnimationFrame(r); }); }); });
    }
    function calls(fn) { return page.evaluate(function(f) { return window.__calls.filter(function(c) { return c[0] === f; }).map(function(c) { return c[1]; }); }, fn); }
    function clearCalls() { return page.evaluate(function() { window.__calls.length = 0; }); }
    function rubyList(caps, extra) {
        return page.evaluate(function(a) {
            var data = { captures: a.caps.map(function(p) { return { path: p, caption: a.captions[p], key: 'capture:x', number: 1, width: 1, height: 1 }; }) };
            Object.keys(a.extra || {}).forEach(function(k) { data[k] = a.extra[k]; });
            window.Na__ImageViewer__OnCapturesListed(data);
        }, { caps: caps, captions: CAPTIONS, extra: extra || null });
    }
    function waitImage(p) {
        return page.waitForFunction(function(q) {
            var c = window.Na__ImageViewer__Core, img = c.getImage();
            return c.getImageKey() === q && img && img.complete && img.naturalWidth > 0 && c.getImageSize().w === img.naturalWidth;
        }, p);
    }
    // What shows in the bar, left to right: buttons by their short id, dividers as 'div'
    function barShows() {
        return page.evaluate(function() {
            var bar = document.querySelector('.naImageViewer__StatusBar');
            var seq = [];
            Array.prototype.forEach.call(bar.children, function(el) {
                if (el.offsetParent === null || el.getClientRects().length === 0) return;
                if (el.hasAttribute('data-na-status-divider')) seq.push('div');
                else if (el.tagName === 'BUTTON') seq.push(el.id.replace('naImageViewer_btn', ''));
            });
            return seq.join('|');
        });
    }
    function scrollState() {
        return page.evaluate(function() {
            var bar = document.querySelector('.naImageViewer__StatusBar');
            var btn = document.getElementById('naImageViewer_btnCaptureNew');
            var r = btn.getBoundingClientRect(), b = bar.getBoundingClientRect();
            return { page: document.documentElement.scrollWidth > document.documentElement.clientWidth,
                     bar: bar.scrollWidth > bar.clientWidth + 1, inside: r.left >= b.left && r.right <= b.right + 0.5,
                     text: btn.innerText.trim() };
        });
    }

    // 0. Adam's clipboard is his: the harness's stub is in before anything is pressed
    var stub = await page.evaluate(function() { return { on: window.__clipboardStubbed === true, list: Array.isArray(window.__clipboardCalls) }; });
    check('the clipboard is stubbed before anything is pressed', stub.on && stub.list, stub);
    if (!stub.on) { console.log(passes + ' passed, ' + fails + ' failed'); await t.browser.close(); process.exit(1); }

    // 1. Photos: the button between its dividers, in Adam's order
    await settle();
    check('Photos: Adam\'s order, Capture New between its two dividers', (await barShows()) === PHOTO_ORDER, await barShows());
    var looks = await page.evaluate(function() {
        var b = document.getElementById('naImageViewer_btnCaptureNew');
        var dv = document.querySelector('[data-na-status-divider]');
        var tb = document.querySelector('.naImageViewer__ToolRow .naImageViewer__ToolbarDivider:not([data-na-status-divider])');
        var cs = getComputedStyle(dv), ct = tb ? getComputedStyle(tb) : null;
        return { text: b.innerText.trim(), svg: !!b.querySelector('.naImageViewer__BtnIcon svg'), title: b.title, aria: b.getAttribute('aria-label'),
                 hidden: b.hidden, disabled: b.disabled,
                 sameLook: !!ct && cs.width === ct.width && cs.backgroundColor === ct.backgroundColor && dv.classList.contains('naImageViewer__ToolbarDivider') };
    });
    check('it says Capture New, with the capture icon', looks.text === 'Capture New' && looks.svg && looks.aria === 'Capture New', looks);
    check('its tooltip names the command and the shortcut', /Image Viewer: Capture New Markup/.test(looks.title) && /Shortcuts/.test(looks.title), looks.title);
    check('it is on and showing in Photos', !looks.hidden && !looks.disabled, looks);
    check('the dividers are the toolbar\'s own divider', looks.sameLook, looks);

    // 1b. Copy Path (right of the second divider): the copy lands in the record, the path in Ruby's copy_path
    var shownKey = await page.evaluate(function() { window.__clipboardCalls.length = 0; return window.Na__ImageViewer__Core.getImageKey(); });
    await clearCalls();
    await page.click('#naImageViewer_btnCopy');
    var copied = await page.evaluate(function() { return window.__clipboardCalls.slice(); });
    var leaf = String(shownKey).split('/').pop();
    check('Copy Path: one copy, into the harness record, with the photo\'s path', copied.length === 1 && copied[0].kind === 'execCommand' && copied[0].command === 'copy' &&
          copied[0].text.replace(/\\/g, '/').slice(-leaf.length) === leaf, copied);
    check('Copy Path: Ruby is asked with the same photo', (await calls('copy_path')).join() === shownKey, await calls('copy_path'));
    await page.evaluate(function() { window.__clipboardCalls.length = 0; });

    // 2. An empty Captures gallery: still there, still in order
    await page.click('#naImageViewer_tabCaptures');
    await settle();
    check('empty Captures: the same place, still pressable', (await barShows()) === CAPS_ORDER
        && !(await page.$eval('#naImageViewer_btnCaptureNew', function(b) { return b.disabled || b.hidden; })), await barShows());

    // 3. A click: Ruby's capture_viewport, once while busy, the bar shows it is busy
    await clearCalls();
    await page.click('#naImageViewer_btnCaptureNew');
    await page.click('#naImageViewer_btnCaptureNew');
    await page.click('#naImageViewer_btnCapture');
    var busy = await page.evaluate(function() {
        var b = document.getElementById('naImageViewer_btnCaptureNew');
        return { bar: b.classList.contains('naImageViewer__Btn--busy') && b.getAttribute('aria-busy') === 'true',
                 tile: document.getElementById('naImageViewer_btnCapture').classList.contains('naImageViewer__Tile--busy') };
    });
    check('Capture New asks Ruby once, however often it or the tile is pressed', (await calls('capture_viewport')).length === 1, await calls('capture_viewport'));
    check('the bar and the tile both show it is capturing', busy.bar && busy.tile, busy);

    // 4. Ruby's answer: the new capture opens in Captures with the pen ready
    await rubyList([CAP1, CAP2], { select: CAP2, open: true, taken: { ok: true, path: CAP2 } });
    await waitImage(CAP2);
    var after = await page.evaluate(function() {
        var c = window.Na__ImageViewer__Core, mk = window.Na__ImageViewer__Markup.inspect();
        var b = document.getElementById('naImageViewer_btnCaptureNew');
        return { gallery: c.getGallery(), key: c.getImageKey(), active: mk.active, tool: mk.tool, busy: b.classList.contains('naImageViewer__Btn--busy') };
    });
    check('the new capture opens in Captures with the pen ready', after.gallery === 'captures' && after.key === CAP2 && after.active === true && after.tool === 'pen', after);
    check('the bar is ready again', !after.busy, after);
    try { await page.evaluate(function() { window.Na__ImageViewer__Markup.close(); }); } catch (_e) { /* not every build offers close */ }
    await settle();
    check('Captures with a capture: Adam\'s order', (await barShows()) === CAPS_ORDER, await barShows());

    // 5. A failure asked from the bar shows on the bar
    await page.click('#naImageViewer_btnCaptureNew');
    await rubyList([CAP1, CAP2], { taken: { ok: false, message: 'Capture failed: SketchUp could not write the viewport image.' } });
    var failed = await page.$eval('#naImageViewer_btnCaptureNew', function(b) { return { text: b.textContent.trim(), title: b.title }; });
    check('a failed capture from the bar says so on the bar', failed.text === 'Failed' && /could not write/.test(failed.title), failed);
    await page.waitForFunction(function() { return document.getElementById('naImageViewer_btnCaptureNew').innerText.trim() === 'Capture New'; }, null, { timeout: 6000 }).catch(function() {});
    check('then its own words and icon come back', await page.$eval('#naImageViewer_btnCaptureNew', function(b) { return b.innerText.trim() === 'Capture New' && !!b.querySelector('svg'); }));

    // 6. A capture SketchUp's command took (no click here): the bar stays quiet and ready
    await rubyList([CAP1, CAP2], { select: CAP1, open: true, taken: { ok: true, path: CAP1 } });
    await waitImage(CAP1);
    check('a capture from the shortcut opens it, bar untouched', await page.evaluate(function() {
        var b = document.getElementById('naImageViewer_btnCaptureNew');
        return window.Na__ImageViewer__Core.getImageKey() !== '' && !b.classList.contains('naImageViewer__Btn--busy') && b.innerText.trim() === 'Capture New';
    }));

    // 7. Dividers never dangle and never double up
    var leftGroup = await page.evaluate(function() {
        var dv = document.querySelector('[data-na-status-divider]');
        return Array.prototype.filter.call(document.querySelectorAll('.naImageViewer__StatusBar button'), function(b) {
            return b.compareDocumentPosition(dv) & Node.DOCUMENT_POSITION_FOLLOWING;
        }).map(function(b) { return b.id; });
    });
    var sides = { leftGroup: leftGroup };
    check('the left group is the Notepad buttons', sides.leftGroup.join() === 'naImageViewer_btnSnapshotNotepad,naImageViewer_btnSendNotepad,naImageViewer_btnSendCapture', sides);
    var divs = await page.evaluate(function() {
        // Run the divider rule on a bar whose right group is all hidden, then the left
        var sync = window.Na__ImageViewer__CaptureGallery.syncDividers;
        var all = Array.prototype.slice.call(document.querySelectorAll('.naImageViewer__StatusBar button'));
        var before = all.map(function(b) { return b.hidden; });
        var dv = Array.prototype.slice.call(document.querySelectorAll('[data-na-status-divider]'));
        var out = {};
        all.forEach(function(b) { b.hidden = (b.compareDocumentPosition(dv[1]) & Node.DOCUMENT_POSITION_PRECEDING) ? true : b.hidden; });
        sync();
        out.rightGone = dv.map(function(d) { return d.hidden; });
        all.forEach(function(b, i) { b.hidden = before[i]; });
        all.forEach(function(b) { if (b.compareDocumentPosition(dv[0]) & Node.DOCUMENT_POSITION_FOLLOWING) b.hidden = true; });
        sync();
        out.leftGone = dv.map(function(d) { return d.hidden; });
        all.forEach(function(b, i) { b.hidden = before[i]; });
        document.getElementById('naImageViewer_btnCaptureNew').hidden = true;
        sync();
        out.middleGone = dv.map(function(d) { return d.hidden; });
        all.forEach(function(b, i) { b.hidden = before[i]; });
        sync();
        out.back = dv.map(function(d) { return d.hidden; });
        return out;
    });
    check('right group empty: its divider hides, the left one stays', divs.rightGone.join() === 'false,true', divs);
    check('left group empty: its divider hides, the right one stays', divs.leftGone.join() === 'true,false', divs);
    check('no Capture New: no two dividers touch', divs.middleGone.indexOf(false) < 0, divs);
    check('all back: both dividers show', divs.back.join() === 'false,false', divs);

    // 7b. A gallery change runs the divider rule (stale dividers are put right)
    await page.evaluate(function() { Array.prototype.forEach.call(document.querySelectorAll('[data-na-status-divider]'), function(d) { d.hidden = true; }); });
    await page.click('#naImageViewer_tabPhotos');
    await settle();
    check('a gallery change puts the dividers right', (await barShows()) === PHOTO_ORDER, await barShows());

    // 8. Narrow windows: no sideways scroll, in both galleries
    var WIDTHS = [620, 640, 650, 651, 680, 681, 720, 760, 780, 781, 800, 820, 821, 860, 861, 880, 900, 901, 940, 960, 961, 980, 981, 1200];
    for (var g = 0; g < 2; g++) {
        var gallery = g === 0 ? 'photos' : 'captures';
        await page.click(gallery === 'photos' ? '#naImageViewer_tabPhotos' : '#naImageViewer_tabCaptures');
        for (var w = 0; w < WIDTHS.length; w++) {
            await page.setViewportSize({ width: WIDTHS[w], height: 700 });
            await settle();
            var sc = await scrollState();
            check(gallery + ' at ' + WIDTHS[w] + ' px: no sideways scroll, Capture New inside the bar', !sc.page && !sc.bar && sc.inside, sc);
            check(gallery + ' at ' + WIDTHS[w] + ' px: ' + (na_short(WIDTHS[w], gallery) ? 'the short word' : 'the long words'), sc.text === (na_short(WIDTHS[w], gallery) ? 'Capture' : 'Capture New'), sc);
            if (SHOTS) await page.screenshot({ path: path.join(SHOTS, 'capture_new_' + gallery + '_' + WIDTHS[w] + '.png') });
        }
    }
    await page.setViewportSize(harness.VIEWPORT);
    await page.click('#naImageViewer_tabPhotos');
    await settle();
    check('Photos again: Adam\'s order', (await barShows()) === PHOTO_ORDER, await barShows());

    check('nothing else copied after Copy Path\'s own check', (await page.evaluate(function() { return window.__clipboardCalls.length; })) === 0,
          await page.evaluate(function() { return window.__clipboardCalls; }));
    check('no page errors', t.errors.length === 0, t.errors);
    console.log(passes + ' passed, ' + fails + ' failed');
    await t.browser.close();
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.error(e); process.exit(2); });
