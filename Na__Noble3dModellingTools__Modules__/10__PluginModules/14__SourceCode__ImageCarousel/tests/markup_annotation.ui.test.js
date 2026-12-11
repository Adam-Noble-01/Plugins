/* The Annotation tool and the eraser's fade, ported from IdeaSpace's Leader
 * and eraser (11-Dec-2026), in the real Image Viewer dialog, in headless
 * Chromium.
 *
 * node tests/markup_annotation.ui.test.js <playwright> <chrome.exe>
 * On the synthetic house photo (flat sky top left, so a note's colour can be
 * read back from a screenshot):
 *  - T chooses the Annotation; its options are IdeaSpace's leader panel, with
 *    Red-orange, Thin, dashed, a Circle at M and Body text chosen
 *  - a note made by one drag and by two clicks; its words typed at once
 *    (Enter a new line, Ctrl+Enter or a click away to finish, Esc leaves no
 *    trace, nothing typed makes no note); letters typed are never shortcuts
 *  - IdeaSpace's layout: the words read away from the point, the line lands
 *    level with the first line, Technical runs straight; the ends, the line
 *    styles and the box
 *  - double-click a note to change its words (emptied, it goes); drag a note
 *    or its point to move it; each one undo step; Esc puts a move back
 *  - the eraser: what it touches fades and goes when let go, in one undo
 *    step; Esc keeps it; it takes notes whole, in Part mode too
 *  - notes are sent to the model, read back the same and drawn the same
 *  - a forgotten picture (a capture deleted) loses everything held for it
 * Writes tests/out/markup_note_payload.json for markup_persistence.rb.test.
 */
'use strict';
var fs = require('fs');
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
    var t = await harness.open(playwright, CHROME, 'markup_annotation');
    var page = t.page, h = t.h;
    var P1 = slash(path.join(t.out, 'markup_annotation_house.png')), P2 = slash(path.join(t.out, 'markup_annotation_house_small.png'));
    var W1 = 4032, H1 = 3024;
    var SKY = [150, 190, 230];
    var ORANGE = [225, 92, 62];
    function isSky(px) { return near(px[0], SKY[0], 3) && near(px[1], SKY[1], 3) && near(px[2], SKY[2], 3); }
    function reddish(px) { return px[0] > px[2] + 60 && px[0] > px[1] + 40; }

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
            w: png.w, h: png.h, png: png
        };
    }
    // Pixels in a window round a point of the photo that are not sky.
    async function inkNear(sh, pt, r, test) {
        var c = await h.screenOf(pt), n = 0;
        for (var dy = -r; dy <= r; dy++) for (var dx = -r; dx <= r; dx++) {
            var px = sh.atScreen(c.x + dx, c.y + dy);
            if (test ? test(px) : !isSky(px)) n++;
        }
        return n;
    }
    async function inkInBox(sh, b, test) {
        var a = await h.screenOf({ x: b.x, y: b.y }), z = await h.screenOf({ x: b.x + b.w, y: b.y + b.h }), n = 0;
        for (var y = Math.ceil(a.y); y <= Math.floor(z.y); y++) for (var x = Math.ceil(a.x); x <= Math.floor(z.x); x++) {
            if (test(sh.atScreen(x, y))) n++;
        }
        return n;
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
    async function openFlyout() {
        if (!(await mk()).flyout) await page.click('#naImageViewer_markupAnnotation');
    }
    async function closeFlyout() {
        if ((await mk()).flyout) await page.click('#naImageViewer_markupAnnotation');
    }
    function pressed(sel) {
        return page.$$eval(sel, function(els) { return els.map(function(e) { return e.getAttribute('data-value') + (e.getAttribute('aria-pressed') === 'true' ? '*' : ''); }).join(); });
    }
    async function sampleData() {
        return page.$eval('#naImageViewer_markupSample', function(c) { return Array.prototype.slice.call(c.getContext('2d').getImageData(0, 0, c.width, c.height).data); });
    }
    function inkedCount(data) { var n = 0; for (var i = 0; i < data.length; i += 4) if (data[i + 3] === 255 && data[i] + data[i + 1] + data[i + 2] < 600) n++; return n; }
    function differ(a, b) { var n = 0; for (var i = 0; i < a.length; i += 4) if (Math.abs(a[i] - b[i]) + Math.abs(a[i + 1] - b[i + 1]) + Math.abs(a[i + 2] - b[i + 2]) > 30) n++; return n; }
    function toPhoto(x, y) { return [x + W1 / 2, y + H1 / 2]; }
    function savedNotes(save) { return save ? save.strokes.filter(function(q) { return q.k === 'an'; }) : []; }

    // ---------------------------------------------------------------- the tool and its options
    await page.click('#naImageViewer_btnMarkup');
    var toolBefore = (await mk()).tool;
    await page.keyboard.press('t');
    var afterT = (await mk()).tool;
    check('T no longer chooses the Annotation: T is the Perspective tool\'s (Adam, 11-Dec-2026)', toolBefore !== 'annotation' && afterT === toolBefore, [toolBefore, afterT]);
    await page.keyboard.press('a');
    var info = await mk();
    check('A chooses the Annotation', info.active && info.tool === 'annotation', info.tool);
    var anPressed = await page.$eval('#naImageViewer_markupAnnotation', function(e) { return e.getAttribute('aria-pressed') + '|' + e.className; });
    check('and its button shows it chosen', /^true\|.*MarkupTool--active/.test(anPressed), anPressed);
    check('Red-orange, Thin, dashed, a Circle at M, Body text, Digital, no box', info.annotation.colour === '#e15c3e' && info.annotation.mm === 0.5 && info.annotation.line === 'dashed'
        && info.annotation.end === 'circle' && info.annotation.endMm === 2.5 && info.annotation.fs === 4 && info.annotation.type === 'digital' && info.annotation.box === false, info.annotation);
    await openFlyout();
    check('its options: Digital or Technical', (await pressed('[data-act="antype"]')) === 'digital*,technical');
    check('the pen\'s two palette rows, Red-orange chosen', (await page.$$('.naImageViewer__MarkupSwatch')).length === 17
        && (await page.$eval('.naImageViewer__MarkupSwatch[data-value="#e15c3e"]', function(e) { return e.getAttribute('aria-pressed'); })) === 'true');
    check('four text sizes, Body chosen', (await pressed('[data-act="fs"]')) === '3,4*,6,8', await pressed('[data-act="fs"]'));
    check('the pen\'s five line weights, Thin chosen', (await pressed('.naImageViewer__MarkupSize[data-act="size"]')) === '0.35,0.5*,0.7,1,2', await pressed('.naImageViewer__MarkupSize[data-act="size"]'));
    check('solid, dashed or dotted, dashed chosen', (await pressed('[data-act="line"]')) === 'solid,dashed*,dotted');
    check('five ends, Circle chosen', (await pressed('[data-act="end"]')) === 'circle*,dot,open-arrow,closed-arrow,none');
    check('four end sizes, M chosen', (await pressed('[data-act="endsize"]')) === '2,2.5*,4,6');
    check('the box off, its opacity and size hidden', (await pressed('[data-act="box"]')) === 'off*,on' && (await page.$$('[data-act="boxop"]')).length === 0);
    var plainSample = await sampleData();
    check('the sample shows a note', inkedCount(plainSample) > 120, inkedCount(plainSample));
    await page.click('[data-act="box"][data-value="on"]');
    check('a box shows four opacities and five sizes, 100% and Fit chosen', (await pressed('[data-act="boxop"]')) === '0.25,0.5,0.75,1*' && (await pressed('[data-act="boxext"]')) === '-0.5,0*,1,2,4');
    check('and the sample shows it', differ(plainSample, await sampleData()) > 50);
    await page.click('[data-act="box"][data-value="off"]');
    await page.click('[data-act="end"][data-value="closed-arrow"]');
    check('choosing an end redraws the sample', differ(plainSample, await sampleData()) > 5 && (await mk()).annotation.end === 'closed-arrow');
    await page.click('[data-act="end"][data-value="circle"]');
    var hint = await page.$eval('.naImageViewer__MarkupFlyTitle', function(e) { return e.getAttribute('title') || ''; });
    check('the title\'s hint says how to place, change and move a note', /click the point/i.test(hint) && /double-click/i.test(hint) && /drag/i.test(hint), hint);
    await page.keyboard.press('Escape');
    check('Esc closes the options and keeps the tool', !(await mk()).flyout && (await mk()).tool === 'annotation' && (await mk()).active);

    // ---------------------------------------------------------------- a note by one drag
    var Z = await zoom();
    var T1 = { x: -1750, y: -1000 }, A1 = { x: -1350, y: -1260 };
    var savesBefore = (await saves()).length;
    await drag([T1, A1]);
    info = await mk();
    check('a drag places a note and its words open at once', info.editing && info.editing.index === -1 && info.editing.focused && info.notes.length === 0, info.editing);
    check('nothing is sent before there are words', (await saves()).length === savesBefore);
    await page.keyboard.type('Ridge tile');
    await page.keyboard.press('Enter');
    await page.keyboard.type('to match');
    info = await mk();
    check('Enter is a new line, and the letters are not shortcuts (the M and A of "match" too)', info.editing && info.editing.text === 'Ridge tile\nto match' && info.tool === 'annotation', info.editing);
    var menu = await page.$eval('#naImageViewer_markupNoteText', function(el) {
        var ev = new MouseEvent('contextmenu', { bubbles: true, cancelable: true, clientX: 10, clientY: 10 });
        el.dispatchEvent(ev);
        return !ev.defaultPrevented;
    });
    check('the words keep the browser\'s Cut, Copy and Paste menu (board Post 12)', menu === true && (await mk()).editing !== null);
    var during = await shot();
    await page.keyboard.press('Control+Enter');
    info = await mk();
    var n1 = info.notes[0];
    check('Ctrl+Enter makes the note', info.notes.length === 1 && !info.editing && n1.tx === 'Ridge tile\nto match', info.notes);
    check('at the point and where it was let go', n1 && near(n1.p[0], T1.x, 5 / Z) && near(n1.p[1], T1.y, 5 / Z) && near(n1.p[2], A1.x, 5 / Z) && near(n1.p[3], A1.y, 5 / Z), n1 && n1.p);
    check('in the chosen settings, Thin = 2 px on screen', n1 && n1.c === '#e15c3e' && n1.m === 0.5 && near(n1.w * Z, 2, 0.05) && n1.fs === 4 && n1.e === 'circle' && n1.es === 2.5 && n1.ls === 'dashed' && n1.t === null && n1.bx === null, n1);
    var save = await lastSave(P1);
    var sn = savedNotes(save)[0];
    check('the note is sent to the model in photo px', sn && sn.tx === 'Ridge tile\nto match' && near(sn.p[0], toPhoto(T1.x, T1.y)[0], 5 / Z) && near(sn.p[3], toPhoto(A1.x, A1.y)[1], 5 / Z)
        && sn.fs === 4 && sn.e === 'circle' && sn.es === 2.5 && sn.ls === 'dashed' && sn.m === 0.5 && !('t' in sn) && !('bx' in sn), sn);

    // IdeaSpace's layout: the words to the right of a note right of its point,
    // a gap of 1.6 mm, the line landing level with the first line's capitals.
    var zmm = n1.w / n1.m;
    check('the words read away from the point: to its right, left-justified', n1.side === 1 && near(n1.box.x, n1.p[2] + 1.6 * zmm, 0.5), [n1.side, n1.box.x, n1.p[2] + 1.6 * zmm]);
    check('the first line\'s capitals centred on where the line lands', near(n1.box.y, n1.p[3] - 0.36 * n1.font, 0.5), [n1.box.y, n1.p[3] - 0.36 * n1.font]);
    check('two lines tall', near(n1.box.h, n1.font * (0.72 + 1.3 + 0.25), 0.5), [n1.box.h, n1.font]);
    check('a Digital line is IdeaSpace\'s curve', n1.path >= 14, n1.path);
    await offCanvas();
    var s = await shot();
    check('the words are drawn in the note\'s colour', (await inkInBox(s, n1.box, reddish)) > 60, await inkInBox(s, n1.box, reddish));
    check('as they were while typed', (await inkInBox(during, n1.box, reddish)) > 60);
    check('a ring at the point, open in the middle', (await inkNear(s, T1, 7, reddish)) > 10 && isSky(await s.at(T1)), [await inkNear(s, T1, 7, reddish), await s.at(T1)]);

    // ---------------------------------------------------------------- undo and redo
    await page.keyboard.press('Control+z');
    check('one undo takes the new note', (await mk()).notes.length === 0);
    await page.keyboard.press('Control+y');
    check('redo brings it back', (await mk()).notes.length === 1);

    // ---------------------------------------------------------------- a note by two clicks
    var T2 = { x: -900, y: -1000 }, A2 = { x: -600, y: -1300 };
    await h.clickImg(T2);
    info = await mk();
    check('a click starts a note and waits for where it goes', info.placing === 'aim' && !info.editing, info.placing);
    await h.moveImg(A2);
    await page.mouse.move((await h.screenOf(A2)).x + 1, (await h.screenOf(A2)).y, { steps: 2 });
    s = await shot();
    check('the line follows the pointer', (await inkNear(s, { x: (T2.x + A2.x) / 2, y: (T2.y + A2.y) / 2 }, 30, reddish)) > 0);
    await h.clickImg(A2);
    info = await mk();
    check('the second click opens the words', info.editing && info.editing.index === -1 && info.placing === null, info.editing);
    await page.keyboard.type('Gutter');
    await h.clickImg({ x: -1800, y: -1450 });
    info = await mk();
    check('a click away finishes the words and does nothing more', info.notes.length === 2 && info.notes[1].tx === 'Gutter' && !info.editing && info.placing === null, [info.notes.length, info.placing]);
    await page.keyboard.press('Control+z');
    check('one undo step for it', (await mk()).notes.length === 1);
    await page.keyboard.press('Control+y');

    // ---------------------------------------------------------------- Esc and nothing typed
    var count = (await saves()).length;
    await drag([{ x: -1700, y: -500 }, { x: -1400, y: -700 }]);
    await page.keyboard.type('temp');
    await page.keyboard.press('Escape');
    info = await mk();
    check('Esc while typing leaves no trace and keeps the toolbar', info.notes.length === 2 && !info.editing && info.active && (await saves()).length === count, [info.notes.length, info.editing]);
    check('and hides the words\' box', (await page.$eval('#naImageViewer_markupNoteText', function(e) { return getComputedStyle(e).display; })) === 'none');
    await h.clickImg({ x: -1700, y: -500 });
    await page.keyboard.press('Escape');
    check('Esc while placing lets the note go', (await mk()).placing === null && (await mk()).active);
    await drag([{ x: -1700, y: -500 }, { x: -1400, y: -700 }]);
    await page.keyboard.press('Control+Enter');
    info = await mk();
    check('a note with no words is not made', info.notes.length === 2 && !info.editing && (await saves()).length === count);
    await drag([{ x: -1700, y: -500 }, { x: -1400, y: -700 }]);
    await page.keyboard.type('   ');
    await page.keyboard.press('Control+Enter');
    check('nor one of only spaces', (await mk()).notes.length === 2);

    // ---------------------------------------------------------------- double-click to change the words
    info = await mk();
    var head = await h.screenOf(info.notes[0].head);
    await page.mouse.dblclick(head.x, head.y);
    info = await mk();
    check('a double-click on a note opens its words', info.editing && info.editing.index === 0 && info.editing.text === 'Ridge tile\nto match' && info.notes.length === 2, info.editing);
    check('a press on a note without a drag moves nothing', near(info.notes[0].p[2], n1.p[2], 1e-6) && near(info.notes[0].p[3], n1.p[3], 1e-6));
    await page.keyboard.press('Control+a');
    await page.keyboard.type('Ridge');
    await page.keyboard.press('Control+Enter');
    info = await mk();
    check('the note takes its new words', info.notes.length === 2 && info.notes[0].tx === 'Ridge' && near(info.notes[0].p[0], n1.p[0], 1e-6), info.notes[0]);
    check('and they are sent', savedNotes(await lastSave(P1))[0].tx === 'Ridge');
    await page.keyboard.press('Control+z');
    check('one undo puts the old words back', (await mk()).notes[0].tx === 'Ridge tile\nto match');
    await page.keyboard.press('Control+y');
    // Options changed while typing change the note
    info = await mk();
    head = await h.screenOf(info.notes[0].head);
    await page.mouse.dblclick(head.x, head.y);
    await openFlyout();
    check('the options show the note\'s own', (await pressed('[data-act="line"]')) === 'solid,dashed*,dotted');
    await page.click('[data-act="line"][data-value="solid"]');
    check('the words keep the caret while an option is chosen', (await mk()).editing && (await mk()).editing.focused);
    await page.keyboard.press('Control+Enter');
    info = await mk();
    check('an option chosen while typing changes that note', info.notes[0].ls === 'solid' && info.notes[0].tx === 'Ridge' && info.notes[0].c === '#e15c3e', info.notes[0]);
    await page.keyboard.press('Control+z');
    check('in one undo step', (await mk()).notes[0].ls === 'dashed');
    await closeFlyout();
    await openFlyout();
    await page.click('[data-act="line"][data-value="dashed"]');
    await closeFlyout();
    // Emptied, it goes
    info = await mk();
    head = await h.screenOf(info.notes[1].head);
    await page.mouse.dblclick(head.x, head.y);
    await page.keyboard.press('Control+a');
    await page.keyboard.press('Delete');
    await page.keyboard.press('Control+Enter');
    info = await mk();
    check('a note emptied of words goes', info.notes.length === 1 && info.notes[0].tx === 'Ridge', info.notes.map(function(q) { return q.tx; }));
    await page.keyboard.press('Control+z');
    check('and one undo brings it back', (await mk()).notes.length === 2 && (await mk()).notes[1].tx === 'Gutter');

    // ---------------------------------------------------------------- moving a note and its point
    info = await mk();
    var before = info.notes[0];
    await drag([before.head, { x: before.head.x + 200, y: before.head.y + 100 }]);
    info = await mk();
    var moved = info.notes[0];
    check('dragging the words moves the note', near(moved.p[2], before.p[2] + 200, 6 / Z) && near(moved.p[3], before.p[3] + 100, 6 / Z), [moved.p, before.p]);
    check('its point stays', near(moved.p[0], before.p[0], 1e-6) && near(moved.p[1], before.p[1], 1e-6));
    check('and the move is sent', near(savedNotes(await lastSave(P1))[0].p[2], toPhoto(moved.p[2], 0)[0], 0.02));
    await page.keyboard.press('Control+z');
    info = await mk();
    check('one undo puts it back', near(info.notes[0].p[2], before.p[2], 1e-6) && near(info.notes[0].p[3], before.p[3], 1e-6), info.notes[0].p);
    check('and only the move: the step before it stays done (its words kept)', info.notes[0].tx === before.tx && info.notes.length === 2, [info.notes[0].tx, before.tx]);
    await drag([{ x: before.p[0], y: before.p[1] }, { x: before.p[0] - 100, y: before.p[1] + 60 }]);
    info = await mk();
    check('dragging the point moves only the point', near(info.notes[0].p[0], before.p[0] - 100, 6 / Z) && near(info.notes[0].p[1], before.p[1] + 60, 6 / Z) && near(info.notes[0].p[2], before.p[2], 1e-6), info.notes[0].p);
    await page.keyboard.press('Control+z');
    check('one undo for that too', near((await mk()).notes[0].p[0], before.p[0], 1e-6));
    await drag([before.head, { x: before.head.x + 300, y: before.head.y }], { hold: true });
    check('while moving, the note follows', (await mk()).moving === 'head' && !near((await mk()).notes[0].p[2], before.p[2], 10));
    await page.keyboard.press('Escape');
    await page.mouse.up();
    info = await mk();
    check('Esc during a move puts it back, with nothing to undo', near(info.notes[0].p[2], before.p[2], 1e-6) && info.moving === null, info.notes[0].p);
    // Handing: past the point, the words read the other way
    await drag([before.head, { x: before.head.x - 800, y: before.head.y }]);
    info = await mk();
    var lefty = info.notes[0];
    check('moved left of its point, the words read leftwards, right-justified', lefty.side === -1 && near(lefty.box.x + lefty.box.w, lefty.p[2] - 1.6 * zmm, 0.5), [lefty.side, lefty.box.x + lefty.box.w, lefty.p[2] - 1.6 * zmm]);
    await page.keyboard.press('Control+z');

    // ---------------------------------------------------------------- Technical, the ends, the box
    await openFlyout();
    await page.click('[data-act="antype"][data-value="technical"]');
    await page.click('[data-act="end"][data-value="dot"]');
    await closeFlyout();
    var T3 = { x: -1800, y: -1420 }, A3 = { x: -1500, y: -1350 };
    await drag([T3, A3]);
    await page.keyboard.type('Lead');
    await page.keyboard.press('Control+Enter');
    info = await mk();
    var n3 = info.notes[2];
    check('a Technical note runs straight: stubs and one run', n3 && n3.t === 'technical' && n3.path <= 4, n3 && n3.path);
    check('and the model keeps its type', savedNotes(await lastSave(P1))[2].t === 'technical');
    await offCanvas();
    s = await shot();
    check('a Dot end is filled', reddish(await s.at(T3)), await s.at(T3));
    await openFlyout();
    await page.click('[data-act="antype"][data-value="digital"]');
    await page.click('[data-act="end"][data-value="circle"]');
    await page.click('[data-act="box"][data-value="on"]');
    await page.click('[data-act="boxop"][data-value="0.5"]');
    await page.click('[data-act="boxext"][data-value="2"]');
    await closeFlyout();
    var T4 = { x: -1100, y: -650 }, A4 = { x: -700, y: -800 };
    await drag([T4, A4]);
    await page.keyboard.type('Box');
    await page.keyboard.press('Control+Enter');
    info = await mk();
    var n4 = info.notes[3];
    check('a boxed note keeps IdeaSpace\'s pale box, its opacity and its size', n4 && n4.bx === '#f2f4f5' && n4.bo === 0.5 && near(n4.be, 3.2, 1e-9), n4);
    var sv4 = savedNotes(await lastSave(P1))[3];
    check('and so does the model', sv4 && sv4.bx === '#f2f4f5' && sv4.bo === 0.5 && sv4.be === 3.2, sv4);
    check('the box reaches 3.2 mm round the words', near(n4.box.x, n4.p[2] + 1.6 * zmm - 3.2 * zmm, 0.5), [n4.box.x, n4.p[2]]);
    await offCanvas();
    s = await shot();
    var corner = await h.screenOf({ x: n4.box.x + 1.2 * zmm, y: n4.box.y + 1.2 * zmm });
    var boxPx = s.atScreen(corner.x, corner.y);
    var want = [0, 1, 2].map(function(i) { return Math.round(SKY[i] * 0.5 + [242, 244, 245][i] * 0.5); });
    check('the box is drawn half see-through over the photo', near(boxPx[0], want[0], 6) && near(boxPx[1], want[1], 6) && near(boxPx[2], want[2], 6), [boxPx, want]);
    await openFlyout();
    await page.click('[data-act="box"][data-value="off"]');
    await closeFlyout();

    // ---------------------------------------------------------------- the export carries the notes
    var clean = 'data:image/png;base64,' + fs.readFileSync(P1.split('/').join(path.sep)).toString('base64');
    var exported = await page.evaluate(async function(args) {
        var core = window.Na__ImageViewer__Core;
        var img = new Image();
        await new Promise(function(r) { img.onload = r; img.src = args.clean; });
        var full = core.renderExport(img), size = core.getImageSize();
        var read = function(x, y) { return Array.prototype.slice.call(full.getContext('2d').getImageData(Math.round(x + size.w / 2), Math.round(y + size.h / 2), 1, 1).data, 0, 3); };
        return { dot: read(args.dot.x, args.dot.y), sky: read(args.dot.x, args.dot.y + 170) };
    }, { clean: clean, dot: T3 });
    check('the full-size export draws the notes', reddish(exported.dot) && isSky(exported.sky), exported);

    // ---------------------------------------------------------------- saved and read back
    save = await lastSave(P1);
    fs.writeFileSync(path.join(t.out, 'markup_note_payload.json'), JSON.stringify(save));
    await page.click('#naImageViewer_markupDone');                     // <-- The toolbar floats over the photo: compare without it
    await offCanvas();
    var beforeShot = await shot();
    var served = {};
    served[P1] = { w: save.w, h: save.h, strokes: save.strokes };
    async function reopen(map) {
        await page.reload();
        await page.waitForFunction(function() { return !!window.Na__ImageViewer__Markup; });
        await page.evaluate(function(m) { window.Na__ImageViewer__OnMarkupLoaded(m); }, map);
        await page.evaluate(function(list) { window.SKP_onFolderChosen(list); }, [P1, P2]);
        await page.waitForFunction(function() { return window.Na__ImageViewer__Core.getImageSize().w === 4032; });
        await settle();
        await offCanvas();
    }
    var held = (await mk()).notes;
    await reopen(served);
    info = await mk();
    check('the model\'s notes are read back', info.notes.length === 4, info.notes.length);
    check('with every setting', JSON.stringify(info.notes.map(function(q) { return [q.tx, q.c, q.m, q.fs, q.e, q.es, q.ls, q.t, q.bx, q.bo, q.be]; }))
        === JSON.stringify(held.map(function(q) { return [q.tx, q.c, q.m, q.fs, q.e, q.es, q.ls, q.t, q.bx, q.bo, q.be]; })));
    check('and in the same places', info.notes.every(function(q, i) { return q.p.every(function(v, j) { return near(v, held[i].p[j], 0.02); }); }));
    var afterShot = await shot();
    var diff = 0, total = 0;
    for (var y = 0; y < afterShot.h; y += 2) for (var x = 0; x < afterShot.w; x += 2) {
        total++;
        var a = beforeShot.png.px(x, y), b = afterShot.png.px(x, y);
        if (Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]) + Math.abs(a[2] - b[2]) > 40) diff++;
    }
    check('and drawn the same', diff < total * 0.001, [diff, total]);
    var bad = {};
    bad[P1] = { w: W1, h: H1, strokes: [
        { k: 'an', c: '#e15c3e', w: 6, m: 0.5, p: [10, 10, 200, 100], tx: '', fs: 4, e: 'circle', es: 2.5, ls: 'dashed' },
        { k: 'an', c: '#e15c3e', w: 6, m: 0.5, p: [10, 10, 200], tx: 'Three', fs: 4 },
        { k: 'an', c: '#e15c3e', w: 6, m: 0.5, p: [10, 10, 200, 100], tx: 'No size' },
        { k: 'an', c: 'red', w: 6, m: 0.5, p: [300, 300, 600, 200], tx: 'Kept', fs: 4, e: 'star', es: -1, ls: 'wavy' }
    ] };
    await reopen(bad);
    info = await mk();
    check('a note with no words, not two points or no size is not drawn; a bad end, line or colour takes the default', info.notes.length === 1 && info.notes[0].tx === 'Kept'
        && info.notes[0].e === 'circle' && info.notes[0].es === 2.5 && info.notes[0].ls === 'dashed' && info.notes[0].c === '#e15c3e', info.notes);
    await reopen(served);

    // ---------------------------------------------------------------- the eraser fades, then takes
    if (!(await mk()).active) await page.click('#naImageViewer_btnMarkup');
    await page.keyboard.press('p');
    await drag([{ x: -1900, y: -1150 }, { x: -1500, y: -1150 }]);
    await page.keyboard.press('e');
    info = await mk();
    check('E chooses the eraser, Stroke mode', info.tool === 'eraser' && info.eraser.mode === 'stroke');
    var marks = info.strokes.length, notes = info.notes.length;
    count = (await saves()).length;
    var ring = info.notes[0];
    var rpx = (await shot());
    var ringBefore = await inkNear(rpx, { x: ring.p[0], y: ring.p[1] }, 7, reddish);
    await drag([{ x: -1700, y: -1250 }, { x: -1700, y: -1150 }, { x: ring.p[0], y: ring.p[1] }], { hold: true });
    info = await mk();
    check('what the eraser touches fades: nothing goes yet', info.fading === 2 && info.strokes.length === marks && (await saves()).length === count, [info.fading, info.strokes.length]);
    s = await shot();
    check('it is drawn faded', (await inkNear(s, { x: ring.p[0], y: ring.p[1] }, 7, reddish)) < ringBefore / 2, [await inkNear(s, { x: ring.p[0], y: ring.p[1] }, 7, reddish), ringBefore]);
    await page.mouse.up();
    info = await mk();
    check('let go, the faded marks go: the pen stroke and the note', info.strokes.length === marks - 2 && info.notes.length === notes - 1 && info.fading === 0, [info.strokes.length, info.notes.length]);
    check('and the model is sent the rest', savedNotes(await lastSave(P1)).length === notes - 1);
    await page.keyboard.press('Control+z');
    info = await mk();
    check('one undo brings both back', info.strokes.length === marks && info.notes.length === notes, [info.strokes.length, info.notes.length]);
    await drag([{ x: ring.p[0], y: ring.p[1] }, { x: ring.p[0] + 5, y: ring.p[1] }], { hold: true });
    check('pressed on a note\'s point, it fades', (await mk()).fading === 1);
    await page.keyboard.press('Escape');
    await page.mouse.up();
    info = await mk();
    check('Esc keeps what faded', info.notes.length === notes && info.fading === 0, [info.notes.length, info.fading]);
    await page.click('#naImageViewer_markupEraser');
    await page.click('[data-act="mode"][data-value="part"]');
    await page.keyboard.press('Escape');
    info = await mk();
    var words = info.notes[1];
    await drag([words.head, { x: words.head.x + 3, y: words.head.y }]);
    info = await mk();
    check('Part mode takes a note whole, from its words', info.notes.length === notes - 1 && info.notes.every(function(q) { return q.tx !== words.tx; }), info.notes.map(function(q) { return q.tx; }));
    await page.keyboard.press('Control+z');
    check('one undo for it', (await mk()).notes.length === notes);
    await page.click('#naImageViewer_markupEraser');
    await page.click('[data-act="mode"][data-value="stroke"]');
    await page.keyboard.press('Escape');

    // ---------------------------------------------------------------- a forgotten picture
    await page.keyboard.press('a');
    var key1 = await page.evaluate(function() { return window.Na__ImageViewer__Core.getImageKey(); });
    await drag([{ x: -1600, y: -700 }, { x: -1300, y: -900 }]);
    await page.keyboard.type('Half typed');
    count = (await saves()).length;
    var forgot = await page.evaluate(function(k) { return window.Na__ImageViewer__Core.forgetImage(k); }, key1);
    info = await mk();
    check('forgotten while its words are typed: they go, and nothing is sent', forgot !== false && !info.editing && (await saves()).length === count
        && (await page.$eval('#naImageViewer_markupNoteText', function(e) { return getComputedStyle(e).display; })) === 'none', [forgot, info.editing]);
    check('its marks and the model\'s entry are dropped', info.stored.indexOf(key1) < 0, info.stored);
    var other = {};
    other[P1] = { w: W1, h: H1, strokes: [{ k: 'an', c: '#172b3a', w: 6, m: 0.5, p: toPhoto(-1000, -1000).concat(toPhoto(-700, -1200)), tx: 'From the model', fs: 4, e: 'dot', es: 2.5, ls: 'solid' }] };
    await page.evaluate(function(list) { window.SKP_onFolderChosen(list); }, [P1, P2]);
    await page.waitForFunction(function() { return window.Na__ImageViewer__Core.getImageSize().w === 4032; });
    await page.evaluate(function(m) { window.Na__ImageViewer__OnMarkupLoaded(m); }, other);
    await settle();
    info = await mk();
    check('brought back, the picture shows the model\'s marks, not the forgotten ones', info.notes.length === 1 && info.notes[0].tx === 'From the model' && info.strokes.length === 1, info.notes.map(function(q) { return q.tx; }));
    check('and sends nothing for it', (await saves()).length === count);

    check('no page errors', t.errors.length === 0, t.errors);
    await t.browser.close();
    console.log('\n' + passes + ' passed, ' + fails + ' failed');
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.error(e); process.exit(2); });
