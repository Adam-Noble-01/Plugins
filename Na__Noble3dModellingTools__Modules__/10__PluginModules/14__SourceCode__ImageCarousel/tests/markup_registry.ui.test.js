// =============================================================================
// NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - MARKUP PILL REGISTRY TESTS
//
// FILE       : tests/markup_registry.ui.test.js
// PURPOSE    : A tool from another feature file in the markup pill (contract
//              4.2): registerTool, the slot, choosing it by button and key,
//              the canvas claim, Esc, open() and close().
// RUN        : node tests/markup_registry.ui.test.js <playwright> <chrome.exe>
// =============================================================================

var path = require('path');
var harness = require('./perspective_ui_harness.js');
var playwright = require(process.argv[2] || 'playwright');
var CHROME = process.argv[3];

var passes = 0, fails = 0;
function check(name, cond, detail) {
    if (cond) passes++;
    else { fails++; console.log('FAIL  ' + name + (detail !== undefined ? '  ' + JSON.stringify(detail) : '')); }
}

(async function main() {
    var t = await harness.open(playwright, CHROME, 'markup_registry');
    var page = t.page;
    function mk() { return page.evaluate(function() { return window.Na__ImageViewer__Markup.inspect(); }); }
    function log() { return page.evaluate(function() { return window.__regLog.filter(function(x) { return x !== 'fly'; }); }); }
    function owner() { return page.evaluate(function() { return window.Na__ImageViewer__Core.getToolOwner(); }); }

    // ---------------------------------------------------------------- registering
    var refused = await page.evaluate(function() {
        var api = window.Na__ImageViewer__Markup, f = function() {};
        return [
            api.registerTool(null),
            api.registerTool({ id: 'pen', activate: f, deactivate: f }),
            api.registerTool({ id: 'annotation', activate: f, deactivate: f }),
            api.registerTool({ id: 'vector', activate: f }),
            api.registerTool({ id: 'bad id', activate: f, deactivate: f })
        ];
    });
    check('a tool without an id, with a pill name, without deactivate or with a bad id is refused', refused.join() === 'false,false,false,false,false', refused);

    var ok = await page.evaluate(function() {
        window.__regLog = [];
        var btn = document.createElement('button');
        btn.id = 'testVectorBtn';
        btn.textContent = 'K';
        window.__regEscape = false;
        return window.Na__ImageViewer__Markup.registerTool({
            id: 'vector', button: btn, key: 'k',
            activate: function() { window.__regLog.push('on'); },
            deactivate: function() { window.__regLog.push('off'); },
            flyout: function(el) { el.innerHTML = '<div id="testVectorFly">Polygon options</div>'; window.__regLog.push('fly'); },
            escape: function() { window.__regLog.push('esc'); return window.__regEscape; }
        });
    });
    check('a good tool is taken', ok === true);
    var again = await page.evaluate(function() { var f = function() {}; return window.Na__ImageViewer__Markup.registerTool({ id: 'vector', activate: f, deactivate: f }); });
    check('the same id twice is refused', again === false);
    // Other pill tools (the Polygon tool) may share the slot: look for this one only
    var order = await page.evaluate(function() {
        var pill = document.getElementById('naImageViewer_markupPill');
        var kids = Array.prototype.map.call(pill.children, function(e) { return e.id; });
        return { kids: kids, an: kids.indexOf('naImageViewer_markupAnnotation'), slot: kids.indexOf('naImageViewer_markupSlotVector'), eraser: kids.indexOf('naImageViewer_markupEraser') };
    });
    check('the slot sits after the annotation and before the eraser', order.an >= 0 && order.slot === order.an + 1 && order.eraser > order.slot, order);
    var inSlot = await page.$eval('#testVectorBtn', function(b) { return b.parentElement.id + '|' + b.classList.contains('naImageViewer__MarkupTool'); });
    check('in the slot, styled as a pill tool', inSlot === 'naImageViewer_markupSlotVector|true', inSlot);
    check('nothing is activated while the pill is shut', (await log()).length === 0, await log());

    // ---------------------------------------------------------------- choosing it
    await page.click('#naImageViewer_btnMarkup');
    await page.click('#testVectorBtn');
    var info = await mk();
    check('its button chooses it', info.tool === 'vector' && info.registeredTool === 'vector' && info.active, info);
    check('activate is called once', (await log()).join() === 'on', await log());
    check('the pill keeps the canvas claim', (await owner()) === 'markup', await owner());
    var pressed = await page.$eval('#testVectorBtn', function(b) { return b.classList.contains('naImageViewer__MarkupTool--active') && b.getAttribute('aria-pressed') === 'true'; });
    check('its button shows it is chosen', pressed);
    check('the registry lists it', info.registered.indexOf('vector') >= 0, info.registered);

    await page.click('#testVectorBtn');
    info = await mk();
    check('a second press opens its options', info.flyout && (await page.$('#testVectorFly')) !== null);
    await page.click('#testVectorBtn');
    check('a third press shuts them', !(await mk()).flyout);

    // A left press on the photo is the pill tool's: the markup tool does not stop it
    var reached = await page.evaluate(function() {
        var canvas = window.Na__ImageViewer__Core.getCanvas(), got = false;
        var spy = function() { got = true; };
        canvas.parentElement.addEventListener('mousedown', spy);
        var r = canvas.getBoundingClientRect();
        canvas.dispatchEvent(new MouseEvent('mousedown', { bubbles: true, cancelable: true, button: 0, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 }));
        window.dispatchEvent(new MouseEvent('mouseup', { bubbles: true, button: 0, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 }));
        canvas.parentElement.removeEventListener('mousedown', spy);
        return got;
    });
    check('a press on the photo reaches the pill tool', reached === true);
    check('the pen draws nothing while it is chosen', (await mk()).strokes.length === 0);

    // ---------------------------------------------------------------- keys and Esc
    await page.keyboard.press('p');
    info = await mk();
    check('P goes back to the pen and lets the tool go', info.tool === 'pen' && info.registeredTool === null && (await log()).join() === 'on,off', [info.tool, await log()]);
    await page.keyboard.press('k');
    check('its key (K) chooses it again', (await mk()).registeredTool === 'vector' && (await log()).join() === 'on,off,on', await log());

    await page.evaluate(function() { window.__regEscape = true; });
    await page.keyboard.press('Escape');
    info = await mk();
    check('Esc goes to the tool first, and a used Esc keeps the pill open', info.active && (await log()).join() === 'on,off,on,esc', await log());
    await page.evaluate(function() { window.__regEscape = false; });
    await page.keyboard.press('Escape');
    info = await mk();
    check('an unused Esc closes the pill and lets the tool go', !info.active && (await log()).join() === 'on,off,on,esc,esc,off', await log());
    check('the claim is let go', (await owner()) === null, await owner());

    // ---------------------------------------------------------------- open, close, takeovers
    var opened = await page.evaluate(function() { window.__regLog = []; return window.Na__ImageViewer__Markup.open('vector'); });
    info = await mk();
    check('open(tool) opens the pill on that tool', opened === true && info.active && info.registeredTool === 'vector' && (await log()).join() === 'on', [info.tool, await log()]);

    await page.evaluate(function() { window.Na__ImageViewer__Core.claimTool('vector', function() {}); });
    info = await mk();
    check('the pill tool claiming by its own name keeps the pill open on it', info.active && info.registeredTool === 'vector' && (await log()).join() === 'on', [info, await log()]);
    await page.keyboard.press('h');
    info = await mk();
    check('the highlighter takes the claim back and lets the tool go', info.tool === 'hl' && (await owner()) === 'markup' && (await log()).join() === 'on,off', [await owner(), await log()]);

    await page.keyboard.press('k');
    await page.evaluate(function() { window.Na__ImageViewer__Core.claimTool('measure', function() {}); });
    info = await mk();
    check('another viewer tool closes the pill and lets the pill tool go', !info.active && (await log()).join() === 'on,off,on,off', [info.active, await log()]);
    await page.evaluate(function() { window.Na__ImageViewer__Core.releaseTool('measure'); });

    var closed = await page.evaluate(function() { window.__regLog = []; window.Na__ImageViewer__Markup.open(); return window.Na__ImageViewer__Markup.close(); });
    check('open() reopens on the tool last chosen, close() closes', closed === true && !(await mk()).active && (await log()).join() === 'on,off', await log());
    var plain = await page.evaluate(function() { window.__regLog = []; window.Na__ImageViewer__Markup.open('pen'); return window.Na__ImageViewer__Markup.inspect(); });
    check('open(pen) opens on the pen, the pill tool untouched', plain.active && plain.tool === 'pen' && (await log()).length === 0, [plain.tool, await log()]);
    var faulty = await page.evaluate(function() {
        var api = window.Na__ImageViewer__Markup;
        try {
            api.registerTool({ id: 'broken', activate: function() { throw new Error('boom'); }, deactivate: function() { throw new Error('boom'); } });
            api.open('broken');
            api.open('pen');
            var i = api.inspect();
            api.close();
            return i.active && i.tool === 'pen';
        } catch (e) {
            try { api.close(); } catch (e2) { /* the pill is already broken: the check below says so */ }
            return 'threw: ' + e.message;                               // <-- A failed check, not a stopped suite
        }
    });
    check('a pill tool that throws never breaks the pill', faulty === true, faulty);

    // A pill tool's own marks light the photo's dot and the Markup button
    // (board Post 8): hasMarks(key), and syncMarkers() when they change.
    var dots = await page.evaluate(function() {
        var api = window.Na__ImageViewer__Markup, core = window.Na__ImageViewer__Core;
        var marked = {};
        var f = function() {};
        api.registerTool({ id: 'shapes', activate: f, deactivate: f, hasMarks: function(key) { return !!marked[key]; } });
        function read() {
            var thumbs = Array.prototype.map.call(document.querySelectorAll('.naImageViewer__Thumb'), function(el) { return el.classList.contains('naImageViewer__Thumb--marked'); });
            return { thumbs: thumbs, button: document.getElementById('naImageViewer_btnMarkup').classList.contains('naImageViewer__Btn--hasMarkup') };
        }
        api.syncMarkers();
        var before = read();
        marked[core.getImages()[0]] = true;
        api.syncMarkers();
        var after = read();
        marked = {};
        api.syncMarkers();
        return { before: before, after: after, cleared: read(), exposed: typeof api.syncMarkers === 'function' };
    });
    check('syncMarkers() is offered', dots.exposed);
    check('a photo with only a pill tool\'s marks shows the dot and the button', !dots.before.thumbs[0] && !dots.before.button && dots.after.thumbs[0] && !dots.after.thumbs[1] && dots.after.button, dots);
    check('and loses them when those marks go', !dots.cleared.thumbs[0] && !dots.cleared.button, dots.cleared);

    // A, M, P, H, E are the pill's own and T is the Perspective tool's: a pill
    // tool asking for one is taken without it (Adam, 11-Dec-2026: A and M).
    var probes = await page.evaluate(function() {
        var api = window.Na__ImageViewer__Markup, f = function() {};
        return ['a', 'm', 't'].map(function(k) { return api.registerTool({ id: 'probe' + k, key: k, activate: f, deactivate: f }); });
    });
    var keys = (await mk()).keys || {};
    check('a pill tool asking for A, M or T is taken without the key', probes.join() === 'true,true,true' && keys.probea === '' && keys.probem === '' && keys.probet === '' && keys.vector === 'k', [probes, keys]);
    await page.evaluate(function() { window.Na__ImageViewer__Markup.open('pen'); });
    await page.keyboard.press('a');
    check('so A still chooses the Annotation', (await mk()).tool === 'annotation' && (await mk()).registeredTool === null, (await mk()).tool);
    await page.keyboard.press('m');
    check('and M the pen', (await mk()).tool === 'pen' && (await mk()).active, (await mk()).tool);
    await page.evaluate(function() { window.Na__ImageViewer__Markup.close(); });

    check('no page errors', t.errors.length === 0, t.errors);
    await t.browser.close();
    console.log('\n' + passes + ' passed, ' + fails + ' failed');
    process.exit(fails ? 1 : 0);
})().catch(function(e) { console.error(e); process.exit(1); });
