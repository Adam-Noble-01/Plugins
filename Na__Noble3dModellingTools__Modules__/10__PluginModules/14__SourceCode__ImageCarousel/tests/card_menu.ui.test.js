/* The card menu (contract 4.8), in headless Chromium.
 *
 * node tests/card_menu.ui.test.js <playwright> <chrome.exe> [folder for screenshots]
 *  - the browser's own menu is gone, except in text fields and with Ctrl+Shift
 *  - a photo card: Copy Image, Send to Notepad, Clip View to Captures, Reveal, Copy Path
 *  - a capture card: Duplicate, Copy Image, Rename, Send to Notepad, Save As, Delete
 *  - each item reaches the right sketchup callback, on the card's own picture
 *  - what this SketchUp cannot do is greyed, with the reason as its tooltip
 *  - Ruby's answers show as a short line; Esc and a click elsewhere close it
 *  - into the Notepad with the marks (contract 4.9): a photo's Send and the
 *    Notepad's Fetch send a marked picture baked, an unmarked photo as its file
 * window.sketchup is the harness's recorder: nothing reaches SketchUp, the
 * clipboard or the Notepad.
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
    var t = await harness.open(playwright, CHROME, 'card_menu');
    var page = t.page;
    var PHOTOS = await page.evaluate(function() { return window.Na__ImageViewer__Core.getGalleryImages('photos'); });

    var capDir = path.join(t.out, 'card_menu_cache', '01__AppCache__ViewportCaptures');
    fs.mkdirSync(capDir, { recursive: true });
    var CAP1 = slash(path.join(capDir, 'CAP_3fa9c1d2__ViewportCapture__.png'));
    var CAP2 = slash(path.join(capDir, 'CAP_0b1c2d3e__ViewportCapture__.png'));
    fs.copyFileSync(path.join(t.out, 'card_menu_house_small.png'), CAP1);
    fs.copyFileSync(path.join(t.out, 'card_menu_house_small.png'), CAP2);
    var CAPTIONS = {};
    CAPTIONS[CAP1] = 'Viewport Capture 01';
    CAPTIONS[CAP2] = 'Viewport Capture 02';

    function calls(fn) { return page.evaluate(function(f) { return window.__calls.filter(function(c) { return c[0] === f; }).map(function(c) { return c[1]; }); }, fn); }
    function menu() { return page.evaluate(function() { return window.Na__ImageViewer__CardMenu.inspect(); }); }
    function card(p) { return '.naImageViewer__Thumb[data-path="' + p + '"]'; }
    function rubyList(caps, abilities) {
        return page.evaluate(function(a) {
            window.Na__ImageViewer__OnCapturesListed({
                captures: a.caps.map(function(p) { return { path: p, caption: a.captions[p], key: 'capture:x', number: 1, width: 1008, height: 756 }; }),
                abilities: a.abilities
            });
        }, { caps: caps, captions: CAPTIONS, abilities: abilities || { clipboard: true, notepad: true } });
    }
    async function waitFor(fn, arg) {
        try { await page.waitForFunction(fn, arg, { timeout: 6000 }); return true; } catch (_e) { return false; }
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
    // A right-click the way the browser sends one; true when the browser's own menu would show
    function browserMenuShows(selector, opts) {
        return page.evaluate(function(a) {
            var el = document.querySelector(a.sel);
            var r = el.getBoundingClientRect();
            var ev = new MouseEvent('contextmenu', { bubbles: true, cancelable: true, clientX: r.left + 4, clientY: r.top + 4, ctrlKey: !!a.ctrl, shiftKey: !!a.shift });
            return el.dispatchEvent(ev);
        }, { sel: selector, ctrl: opts && opts.ctrl, shift: opts && opts.shift });
    }
    async function rightClick(p) {
        await page.click(card(p), { button: 'right' });
        return menu();
    }
    async function choose(action) {
        try { await page.click('#naImageViewer_cardMenu [data-action="' + action + '"]', { timeout: 3000 }); return true; } catch (_e) { return false; }
    }
    // Ruby's read_image_data, answered from the file (a canvas the file taints is baked again from its bytes)
    async function answerImageData(n) {
        if (!(await waitCall('read_image_data', n))) return null;
        var asked = await calls('read_image_data');
        var p = asked[asked.length - 1];
        var data = 'data:image/png;base64,' + fs.readFileSync(p).toString('base64');
        await page.evaluate(function(a) { window.Na__ImageViewer__OnImageData({ path: a.p, data: a.data }); }, { p: p, data: data });
        return p;
    }
    async function baked(n) {
        var whole = await waitFor(function(k) {
            var parts = window.__calls.filter(function(c) { return c[0] === 'image_baked_part'; }).slice(k).map(function(c) { return JSON.parse(c[1]); });
            return parts.length > 0 && parts.filter(function(x) { return x.id === parts[0].id; }).length === parts[0].count;
        }, n);
        if (!whole) return { meta: {}, png: { w: 0, h: 0, px: function() { return [0, 0, 0]; } } };
        var parts = (await calls('image_baked_part')).slice(n).map(function(j) { return JSON.parse(j); });
        var mine = parts.filter(function(x) { return x.id === parts[0].id; }).sort(function(a, b) { return a.index - b.index; });
        return { meta: parts[0], png: harness.decodePng(Buffer.from(mine.map(function(x) { return x.data; }).join(''), 'base64')) };
    }

    // The clipboard is Adam's (contract 6.4): the harness's stub is in before anything is pressed
    check('the clipboard is stubbed before anything is pressed', await page.evaluate(function() {
        return window.__clipboardStubbed === true && Array.isArray(window.__clipboardCalls) && window.__clipboardCalls.length === 0;
    }));

    // 1. The browser's own menu is gone, except in text fields and with Ctrl+Shift
    check('the canvas: no browser menu', (await browserMenuShows('#naImageViewer_canvas')) === false);
    check('the toolbar: no browser menu', (await browserMenuShows('#naImageViewer_btnFit')) === false);
    check('the page itself: no browser menu', (await browserMenuShows('body')) === false);
    check('nor a menu of ours away from a card', (await menu()).open === false);
    check('a text field keeps the browser\'s menu (Cut, Copy, Paste)', (await browserMenuShows('#naImageViewer_perspGuideAngle')) === true);
    await page.evaluate(function() {
        var d = document.createElement('div'); d.id = 'naTest_editable'; d.contentEditable = 'true'; d.textContent = 'words'; document.body.appendChild(d);
        var a = document.createElement('textarea'); a.id = 'naTest_area'; document.body.appendChild(a);
    });
    check('so do editable words (the annotation\'s) and a text area', (await browserMenuShows('#naTest_editable')) === true && (await browserMenuShows('#naTest_area')) === true);
    check('Ctrl+Shift+right-click still shows the browser\'s, for DevTools', (await browserMenuShows(card(PHOTOS[0]), { ctrl: true, shift: true })) === true && (await menu()).open === false);

    // 2. A photo card
    var m = await rightClick(PHOTOS[1]);
    check('a photo card: Copy Image, Send to Notepad, Clip View to Captures, Reveal, Copy Path', m.open && m.items.map(function(i) { return i.label; }).join('|') === 'Copy Image|Send to Notepad|Clip View to Captures|Reveal|Copy Path', m.items);
    check('a photo card: no Duplicate or Delete (photos are Adam\'s files)', m.items.every(function(i) { return i.id !== 'duplicate' && i.id !== 'delete'; }));
    check('it is for that photo', !!m.target && m.target.path === PHOTOS[1] && m.target.kind === 'photo', m.target);
    var look = await page.evaluate(function(p) {
        var el = document.getElementById('naImageViewer_cardMenu'), r = el.getBoundingClientRect(), cs = getComputedStyle(el);
        var c = document.querySelector('.naImageViewer__Thumb[data-path="' + p + '"]');
        return { pos: cs.position, z: cs.zIndex, inside: r.left >= 0 && r.top >= 0 && r.right <= innerWidth && r.bottom <= innerHeight, marked: c.classList.contains('naImageViewer__Thumb--menu') };
    }, PHOTOS[1]);
    check('a fixed panel above everything, inside the window, its card marked', look.pos === 'fixed' && look.z === '9999' && look.inside && look.marked, look);
    if (SHOTS) await page.screenshot({ path: path.join(SHOTS, 'card_menu_photo.png'), clip: { x: 0, y: 0, width: 560, height: 520 } });
    var keys = await page.evaluate(function() { window.__esc = 0; window.addEventListener('keydown', function(e) { if (e.key === 'Escape') window.__esc++; }); return true; });
    await page.keyboard.press('Escape');
    m = await menu();
    check('Esc closes it, and goes no further (the tool under it keeps its state)', keys && m.open === false && (await page.evaluate(function() { return window.__esc; })) === 0);
    check('the card is no longer marked', await page.evaluate(function() { return document.querySelectorAll('.naImageViewer__Thumb--menu').length === 0; }));
    await rightClick(PHOTOS[1]);
    await page.mouse.click(700, 300);
    check('a click elsewhere closes it', (await menu()).open === false);

    // 3. Photo items: each on the card's own photo
    var key0 = await page.evaluate(function() { return window.Na__ImageViewer__Core.getImageKey(); });
    check('the first photo is on show', key0 === PHOTOS[0], key0);
    await rightClick(PHOTOS[1]);
    await choose('copypath');
    await waitCall('copy_path');
    check('Copy Path: the photo opens, its path copied', (await calls('copy_path')).pop() === PHOTOS[1] &&
          (await page.evaluate(function() { return window.Na__ImageViewer__Core.getImageKey(); })) === PHOTOS[1]);
    var clip = await page.evaluate(function() { return window.__clipboardCalls.slice(); });
    check('Copy Path landed in the stub\'s record, never the real clipboard', clip.length === 1 && clip[0].kind === 'execCommand' && clip[0].command === 'copy' &&
          clip[0].text.split(String.fromCharCode(92)).join('/') === PHOTOS[1], clip);
    check('the menu closed on choosing', (await menu()).open === false);
    await rightClick(PHOTOS[0]);
    await choose('reveal');
    await waitCall('open_in_os');
    check('Reveal: that photo in File Explorer', (await calls('open_in_os')).pop() === PHOTOS[0]);
    await rightClick(PHOTOS[1]);
    await choose('send');
    await waitCall('send_to_notepad');
    check('Send to Notepad: the photo through the Notepad\'s own route', (await calls('send_to_notepad')).pop() === PHOTOS[1]);
    await waitImage(PHOTOS[1]);
    var n = (await calls('image_baked_part')).length, r0 = (await calls('read_image_data')).length;
    await rightClick(PHOTOS[1]);
    await choose('copy');
    var p = await answerImageData(r0);
    var got = await baked(n);
    check('Copy Image (photo): baked from its bytes, sent for the clipboard', p === PHOTOS[1] && got.meta.action === 'clipboard' && got.meta.name === 'card_menu_house_small.png' && got.meta.which === undefined, got.meta.name);
    check('Copy Image (photo): the photo at its own size', got.png.w === 1008 && got.png.h === 756, [got.png.w, got.png.h]);

    // 4. A capture card
    await rubyList([CAP1, CAP2]);
    await page.evaluate(function() { window.Na__ImageViewer__Core.setGallery('captures'); });
    await waitImage(CAP1);
    m = await rightClick(CAP2);
    check('a capture card: Duplicate, Copy Image, Rename, Send to Notepad, Save As, Delete', m.open &&
          m.items.map(function(i) { return i.label; }).join('|') === 'Duplicate|Copy Image|Rename|Send to Notepad|Save As|Delete', m.items);
    check('all offered here, each with its tooltip', m.items.every(function(i) { return !i.off && i.tip.length > 10; }), m.items);
    check('Delete stands apart, after a line', await page.evaluate(function() {
        var del = document.querySelector('#naImageViewer_cardMenu [data-action="delete"]');
        return !!del.previousElementSibling && del.previousElementSibling.classList.contains('naImageViewer__CardMenuSep') && del.classList.contains('naImageViewer__CardMenuItem--danger');
    }));
    if (SHOTS) await page.screenshot({ path: path.join(SHOTS, 'card_menu_capture.png'), clip: { x: 0, y: 0, width: 560, height: 520 } });
    await page.evaluate(function() {
        var core = window.Na__ImageViewer__Core, real = core.persistNow;
        core.persistNow = function() { window.__calls.push(['(persistNow)', '']); return real.apply(core, arguments); };
    });
    await choose('duplicate');
    var all = await page.evaluate(function() { return window.__calls.map(function(c) { return c[0]; }); });
    check('Duplicate: what is held written first, then Ruby asked for the copy', all.lastIndexOf('(persistNow)') >= 0 && all.lastIndexOf('(persistNow)') < all.lastIndexOf('capture_duplicate') &&
          (await calls('capture_duplicate')).pop() === CAP2, all.slice(-4));
    check('Duplicate: the picture on show is left alone', (await page.evaluate(function() { return window.Na__ImageViewer__Core.getImageKey(); })) === CAP1);
    await rightClick(CAP1);
    await choose('rename');
    check('Rename: Ruby asks for the name (SketchUp\'s own box)', (await calls('capture_rename')).pop() === CAP1);

    n = (await calls('image_baked_part')).length; r0 = (await calls('read_image_data')).length;
    await rightClick(CAP2);
    await choose('saveas');
    p = await answerImageData(r0);
    got = await baked(n);
    check('Save As: the capture opens and is baked from its bytes', p === CAP2 && (await page.evaluate(function() { return window.Na__ImageViewer__Core.getImageKey(); })) === CAP2);
    check('Save As: an unmarked capture\'s name and caption', got.meta.action === 'saveas' && got.meta.name === 'CAP_0b1c2d3e__ViewportCapture__.png' && got.meta.caption === 'Viewport Capture 02', got.meta);

    // A marked capture: drawn with the pen, then Copy Image from its card
    await page.evaluate(function(cap) { window.Na__ImageViewer__Core.setGallery('captures', { select: cap }); }, CAP1);
    await waitImage(CAP1);
    await page.evaluate(function() { var mk = window.Na__ImageViewer__Markup; if (mk && mk.open) mk.open('pen'); });
    await page.click('#naImageViewer_btnFit');
    var a1 = await t.h.screenOf({ x: -200, y: -100 }), a2 = await t.h.screenOf({ x: 200, y: 100 });
    await page.mouse.move(a1.x, a1.y);
    await page.mouse.down();
    await page.mouse.move((a1.x + a2.x) / 2, (a1.y + a2.y) / 2, { steps: 8 });
    await page.mouse.move(a2.x, a2.y, { steps: 8 });
    await page.mouse.up();
    await page.keyboard.press('Escape');
    n = (await calls('image_baked_part')).length; r0 = (await calls('read_image_data')).length;
    await rightClick(CAP1);
    await choose('copy');
    var asked = await page.evaluate(function(k) { return new Promise(function(res) { setTimeout(function() { res(window.__calls.filter(function(c) { return c[0] === 'read_image_data'; }).length > k); }, 300); }); }, r0);
    if (asked) await answerImageData(r0);                                   // <-- The file taints the canvas: Ruby gives its bytes
    got = await baked(n);
    check('Copy Image (capture): named and captioned as Marked Up', got.meta.action === 'clipboard' && got.meta.name === 'CAP_3fa9c1d2__MarkedUp__.png' && got.meta.caption === 'Marked Up: Viewport Capture 01' && got.meta.marked === true, got.meta);
    var orig = harness.decodePng(fs.readFileSync(CAP1));
    var mid = got.png.px(504, 378), was = orig.px(504, 378);
    check('Copy Image (capture): the mark is baked in, at the capture\'s size', got.png.w === 1008 && Math.abs(mid[0] - was[0]) + Math.abs(mid[1] - was[1]) + Math.abs(mid[2] - was[2]) > 60, [mid, was]);

    var s0 = (await calls('notepad_snapshot_part')).length;
    await rightClick(CAP2);
    await choose('send');
    var piece = (await waitCall('notepad_snapshot_part', s0)) ? JSON.parse((await calls('notepad_snapshot_part'))[s0]) : {};
    check('Send to Notepad (capture): the capture\'s own Send, on that capture', piece.which === 'capture' && piece.name === 'CAP_0b1c2d3e__ViewportCapture__.png', piece.name);
    await rightClick(CAP1);
    await choose('delete');
    await waitCall('capture_delete');
    check('Delete: the bottom bar\'s Delete, on that capture (Ruby asks)', (await calls('capture_delete')).pop() === CAP1);

    // 5. What this SketchUp cannot do is greyed, with the reason
    await rubyList([CAP1, CAP2], { clipboard: false, notepad: false });
    m = await rightClick(CAP2);
    var off = {};
    m.items.forEach(function(i) { off[i.id] = i; });
    check('no Notepad: Copy Image and Send greyed, saying why', off.copy.off && /Notepad/.test(off.copy.tip) && off.send.off && /Notepad/.test(off.send.tip) && !off.duplicate.off && !off.saveas.off, m.items);
    var before = (await calls('image_baked_part')).length;
    await page.click('#naImageViewer_cardMenu [data-action="copy"]', { force: true });   // <-- Pressed anyway (Playwright waits on aria-disabled)
    check('a greyed item does nothing, and the menu stays', (await menu()).open === true && (await calls('image_baked_part')).length === before);
    await page.keyboard.press('Escape');
    await page.evaluate(function() { window.__sk = window.sketchup; window.sketchup = undefined; });
    m = await rightClick(CAP2);
    check('outside SketchUp: every item greyed', m.items.every(function(i) { return i.off && /SketchUp dialog/.test(i.tip); }), m.items);
    await page.keyboard.press('Escape');
    await page.evaluate(function() { window.sketchup = window.__sk; });
    await rubyList([CAP1, CAP2]);

    // 6. Ruby's answers show as a short line
    await page.evaluate(function() { window.Na__ImageViewer__OnImageBaked({ ok: true, action: 'clipboard', message: 'Copied: paste it anywhere with Ctrl+V.' }); });
    check('an answer shows', (await menu()).toast === 'Copied: paste it anywhere with Ctrl+V.');
    await page.evaluate(function() { window.Na__ImageViewer__OnCaptureRenamed({ ok: false, message: 'A capture needs a name.' }); });
    var toast = await page.evaluate(function() { var e = document.getElementById('naImageViewer_cardMenuToast'); return { text: e.textContent, err: e.classList.contains('naImageViewer__CardMenuToast--error') }; });
    check('a failure shows in red', toast.text === 'A capture needs a name.' && toast.err, toast);
    await page.evaluate(function() { window.Na__ImageViewer__OnCaptureDuplicated({ ok: true, message: 'Viewport Capture 03 made, with every mark. Edit > Undo takes it away.' }); });
    check('Duplicate\'s answer shows', /Viewport Capture 03 made/.test((await menu()).toast));
    await page.evaluate(function() { window.Na__ImageViewer__OnImageBaked({ ok: false, cancelled: true, action: 'saveas', message: 'Not saved.' }); });
    check('a cancelled Save As says nothing new', /Viewport Capture 03 made/.test((await menu()).toast));

    // 7. Kept inside the window, wherever the pointer is
    await page.evaluate(function(cap) { window.Na__ImageViewer__CardMenu.show(cap, 100000, 100000); }, CAP2);
    var edge = await page.evaluate(function() { var r = document.getElementById('naImageViewer_cardMenu').getBoundingClientRect(); return { r: r.right, b: r.bottom, w: innerWidth, h: innerHeight }; });
    check('a menu opened at the window\'s corner stays inside it', edge.r <= edge.w && edge.b <= edge.h, edge);
    await page.keyboard.press('Escape');

    // 8. Into the Notepad with the marks (contract 4.9)
    check('the page has the hook Ruby\'s RequestFetch calls', await page.evaluate(function() { return typeof window.Na__ImageViewer__FetchToNotepad === 'function'; }));
    var f0 = (await calls('send_to_notepad')).length;
    await page.evaluate(function(ph) { window.Na__ImageViewer__Core.setGallery('photos', { select: ph }); }, PHOTOS[0]);
    await waitImage(PHOTOS[0]);
    await page.evaluate(function() { return window.Na__ImageViewer__FetchToNotepad && window.Na__ImageViewer__FetchToNotepad(null); });   // <-- As Ruby's RequestFetch calls it
    check('Fetch, a photo with no marks: the file itself, as before', (await waitCall('send_to_notepad', f0)) && (await calls('send_to_notepad')).pop() === PHOTOS[0]);
    await page.evaluate(function(ph) { window.Na__ImageViewer__Core.setGallery('photos', { select: ph }); }, PHOTOS[1]);
    await waitImage(PHOTOS[1]);
    await page.evaluate(function() { var mk = window.Na__ImageViewer__Markup; if (mk && mk.open) mk.open('pen'); });
    await page.click('#naImageViewer_btnFit');
    var b1 = await t.h.screenOf({ x: -200, y: -100 }), b2 = await t.h.screenOf({ x: 200, y: 100 });
    await page.mouse.move(b1.x, b1.y);
    await page.mouse.down();
    await page.mouse.move((b1.x + b2.x) / 2, (b1.y + b2.y) / 2, { steps: 8 });
    await page.mouse.move(b2.x, b2.y, { steps: 8 });
    await page.mouse.up();
    await page.keyboard.press('Escape');
    async function notepadPicture(k, r) {                                   // <-- k, r: the counts taken before the step
        var go = await page.evaluate(function(n) { return new Promise(function(res) { setTimeout(function() { res(window.__calls.filter(function(c) { return c[0] === 'read_image_data'; }).length > n); }, 300); }); }, r);
        if (go) await answerImageData(r);
        if (!(await waitCall('notepad_snapshot_part', k))) return { meta: {}, png: { w: 0, h: 0 } };
        await page.waitForTimeout(100);
        var parts = (await calls('notepad_snapshot_part')).slice(k).map(function(j) { return JSON.parse(j); });
        var mine = parts.filter(function(x) { return x.id === parts[0].id; }).sort(function(a, b) { return a.index - b.index; });
        return { meta: parts[0], png: harness.decodePng(Buffer.from(mine.map(function(x) { return x.data; }).join(''), 'base64')) };
    }
    var k0 = (await calls('notepad_snapshot_part')).length, f1 = (await calls('send_to_notepad')).length, q0 = (await calls('read_image_data')).length;
    await rightClick(PHOTOS[1]);
    await choose('send');
    var np = await notepadPicture(k0, q0);
    check('a photo with marks, Send from its card: baked, "Marked Up"', np.meta.which === 'send' && np.meta.name === 'card_menu_house_small__MarkedUp__.png' &&
          np.meta.caption === 'Marked Up: card_menu_house_small.png' && np.meta.marked === true, np.meta.name + ' / ' + np.meta.caption);
    check('and the whole photo at its own size, not the file', np.png.w === 1008 && np.png.h === 756 && (await calls('send_to_notepad')).length === f1, [np.png.w, np.png.h]);
    await page.evaluate(function() { window.Na__ImageViewer__OnSentToNotepad({ ok: true, which: 'send', message: 'x: sent to the Notepad.' }); });
    check('its answer still lands on the photo\'s Send', (await page.evaluate(function() { return document.getElementById('naImageViewer_btnSendNotepad').textContent; })) === 'Sent');
    k0 = (await calls('notepad_snapshot_part')).length; q0 = (await calls('read_image_data')).length;
    await page.evaluate(function() { return window.Na__ImageViewer__FetchToNotepad && window.Na__ImageViewer__FetchToNotepad(null); });   // <-- As Ruby's RequestFetch calls it
    np = await notepadPicture(k0, q0);
    check('Fetch, the same photo: baked with its marks', np.meta.which === 'fetch' && np.meta.name === 'card_menu_house_small__MarkedUp__.png' && np.meta.marked === true, np.meta.name);
    await page.evaluate(function(cap) { window.Na__ImageViewer__Core.setGallery('captures', { select: cap }); }, CAP1);
    await waitImage(CAP1);
    k0 = (await calls('notepad_snapshot_part')).length; q0 = (await calls('read_image_data')).length;
    await page.evaluate(function() { return window.Na__ImageViewer__FetchToNotepad && window.Na__ImageViewer__FetchToNotepad(null); });   // <-- As Ruby's RequestFetch calls it
    np = await notepadPicture(k0, q0);
    check('Fetch, a marked capture: baked, its capture name and caption', np.meta.which === 'fetch' && np.meta.name === 'CAP_3fa9c1d2__MarkedUp__.png' && np.meta.caption === 'Marked Up: Viewport Capture 01', np.meta.name);
    await page.evaluate(function() { window.Na__ImageViewer__OnSentToNotepad({ ok: false, which: 'fetch', message: 'Fetch: the picture is too big.' }); });
    toast = await page.evaluate(function() { var e = document.getElementById('naImageViewer_cardMenuToast'); return { text: e.textContent, err: e.classList.contains('naImageViewer__CardMenuToast--error') }; });
    check('the Fetch\'s answer shows as a line, not on a button', toast.text === 'Fetch: the picture is too big.' && toast.err, toast);

    // 9. The one bake carries a polygon and an annotation, the whole capture at its size; a rename reaches Send
    var CAP2_RENAMED = {};
    CAP2_RENAMED[CAP1] = CAPTIONS[CAP1];
    CAP2_RENAMED[CAP2] = 'Front view';
    await page.evaluate(function(a) {
        window.Na__ImageViewer__OnCapturesListed({
            captures: [a.c1, a.c2].map(function(p) { return { path: p, caption: a.captions[p], key: 'capture:x', number: 1, width: 1008, height: 756 }; }),
            abilities: { clipboard: true, notepad: true }
        });
        var v = {}; v[a.c2] = { w: 1008, h: 756, polygons: [{ k: 'pg', c: '#2f9e44', a: 0.25, w: 1, p: [300, 150, 700, 150, 500, 400] }] };
        if (typeof window.Na__ImageViewer__OnVectorLoaded === 'function') window.Na__ImageViewer__OnVectorLoaded(v);
        var m = {}; m[a.c2] = { schema: 1, name: 'CAP_0b1c2d3e__ViewportCapture__.png', w: 1008, h: 756,
                                strokes: [{ k: 'an', c: '#e15c3e', w: 8, m: 0.5, p: [100, 620, 420, 700], tx: 'fence', fs: 4, e: 'circle', es: 2.5, ls: 'solid' }] };
        if (typeof window.Na__ImageViewer__OnMarkupLoaded === 'function') window.Na__ImageViewer__OnMarkupLoaded(m);
        window.Na__ImageViewer__Core.setGallery('captures', { select: a.c2 });
    }, { c1: CAP1, c2: CAP2, captions: CAP2_RENAMED });
    await waitImage(CAP2);
    n = (await calls('image_baked_part')).length; r0 = (await calls('read_image_data')).length;
    await rightClick(CAP2);
    await choose('saveas');
    asked = await page.evaluate(function(k) { return new Promise(function(res) { setTimeout(function() { res(window.__calls.filter(function(c) { return c[0] === 'read_image_data'; }).length > k); }, 300); }); }, r0);
    if (asked) await answerImageData(r0);
    got = await baked(n);
    var plain = harness.decodePng(fs.readFileSync(CAP2));
    function moved(png, x0, y0, x1, y1) {                                   // <-- The most any pixel in the box changed
        var most = 0;
        for (var x = x0; x <= x1; x += 2) for (var y = y0; y <= y1; y += 2) {
            var a = png.px(x, y), b = plain.px(x, y);
            most = Math.max(most, Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]) + Math.abs(a[2] - b[2]));
        }
        return most;
    }
    check('the bake: the whole capture at its own size, renamed', got.png.w === 1008 && got.png.h === 756 && got.meta.caption === 'Marked Up: Front view' &&
          got.meta.name === 'CAP_0b1c2d3e__MarkedUp__.png', [got.png.w, got.png.h, got.meta.caption]);
    check('the bake: the polygon\'s fill is in it', got.png.w ? moved(got.png, 480, 220, 520, 260) > 20 : false, got.png.w ? moved(got.png, 480, 220, 520, 260) : 0);
    check('the bake: the annotation is in it', got.png.w ? moved(got.png, 240, 640, 280, 680) > 60 : false, got.png.w ? moved(got.png, 240, 640, 280, 680) : 0);
    check('the bake: away from the marks the capture is untouched', got.png.w ? moved(got.png, 900, 40, 940, 80) === 0 : false);
    k0 = (await calls('notepad_snapshot_part')).length; q0 = (await calls('read_image_data')).length;
    await rightClick(CAP2);
    await choose('send');
    np = await notepadPicture(k0, q0);
    check('Send to Notepad after a rename uses the new name', np.meta.caption === 'Marked Up: Front view' && np.meta.which === 'capture', np.meta.caption);

    check('no page errors', t.errors.length === 0, t.errors);
    await t.browser.close();
    console.log(passes + ' passed, ' + fails + ' failed');
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.error(e); process.exit(2); });
