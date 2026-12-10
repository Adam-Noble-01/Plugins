// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - CORE SELF TEST
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__SelfTest__Core__.js
// AUTHOR     : Noble Architecture
// PURPOSE    : Drives CORE's whole page API in a real browser with the stub
//              bridge and writes PASS or FAIL into the page, so headless Edge
//              can prove the editor without SketchUp
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - RUNS ONLY with ?devtest=1&selftest=core. Results land in
//   <pre id="Na__DevTests__Results"> and on <html data-na-selftest="pass|fail">.
// - Command (Git Bash; one line):
//   msedge --headless=new --disable-gpu --virtual-time-budget=15000 --dump-dom
//   "file:///<modules root>/Na__SketchUpNotepad__UiLayout__.html?devtest=1&selftest=core"
// - Checks: the caps line rule, the backdrop mirrors the field, decorations
//   stack, insertAtCaret and replaceRange keep native undo, wordAt,
//   offsetFromPoint, the save carries the model token, a model switch saves
//   the old model first, and the tabs.
//
// =============================================================================

(function () {
    'use strict';

    if (!/[?&]selftest=core\b/.test(String(window.location.search))) return;

    const Na__Test__Results = [];

    // HELPER FUNCTION | Record One Check
    // ------------------------------------------------------------
    function Na__Test__Check(name, ok, detail) {
        Na__Test__Results.push({ name : name, ok : !!ok, detail : detail === undefined ? '' : String(detail) });
    }
    // ------------------------------------------------------------

    // HELPER FUNCTION | Wait in Real or Virtual Time
    // ------------------------------------------------------------
    function Na__Test__Wait(ms) {
        return new Promise(function (resolve) { setTimeout(resolve, ms); });
    }
    // ------------------------------------------------------------

    // HELPER FUNCTION | Wait Until a Condition Holds (Paints Run on Animation Frames)
    // ------------------------------------------------------------
    // Headless virtual time runs timers ahead of frames, so a fixed wait is
    // flaky while another system does heavy work (SPELL builds its dictionary).
    // ------------------------------------------------------------
    async function Na__Test__WaitFor(condition, maxMs) {
        const until = Date.now() + (maxMs || 3000);
        while (!condition() && Date.now() < until) await Na__Test__Wait(25);
        return condition();
    }
    // ------------------------------------------------------------

    // HELPER FUNCTION | Write the Results Into the Page
    // ------------------------------------------------------------
    function Na__Test__Report(error) {
        if (error) Na__Test__Check('no exception', false, error.stack || error.message);
        const failed = Na__Test__Results.filter(function (r) { return !r.ok; });
        const pre    = document.createElement('pre');
        pre.id       = 'Na__DevTests__Results';
        pre.setAttribute('data-na-result', failed.length ? 'FAIL' : 'PASS');
        pre.textContent = JSON.stringify({ passed : Na__Test__Results.length - failed.length, failed : failed.length, results : Na__Test__Results }, null, 1);
        document.body.appendChild(pre);
        document.documentElement.setAttribute('data-na-selftest', failed.length ? 'fail' : 'pass');
    }
    // ------------------------------------------------------------

    // FUNCTION | The Self Test
    // ------------------------------------------------------------
    async function Na__Test__Run() {
        const N      = window.Na__Notepad;
        const rules  = N.TextRules;
        const editor = N.Editor;
        const field  = document.getElementById('Na__Notepad__Editor__Field');
        const back   = document.getElementById('Na__Notepad__Editor__Backdrop');

        // 1. The bold rule (IdeaSpace's, per line)
        Na__Test__Check('caps line: two capital words',           rules.isCapsLine('VALE ORANGERY 9/10'));
        Na__Test__Check('caps line: digits and symbols allowed',  rules.isCapsLine('PERFORMANCE REPORT  =  9/10'));
        Na__Test__Check('caps line: mixed case is not',           !rules.isCapsLine('Vale Orangery Issues'));
        Na__Test__Check('caps line: one letter is not',           !rules.isCapsLine('A'));
        Na__Test__Check('caps line: no letters is not',           !rules.isCapsLine('9/10 = 90%'));
        Na__Test__Check('caps word: VALE yes, Vale no, A no',     rules.isCapsWord('VALE') && !rules.isCapsWord('Vale') && !rules.isCapsWord('A'));
        Na__Test__Check('wordAt keeps an inner apostrophe',       (rules.wordAt("don't stop", 2) || {}).word === "don't");

        // 2. The note arrived through the stub bridge and is painted
        for (let i = 0; i < 40 && editor.getText() === ''; i += 1) await Na__Test__Wait(50);
        Na__Test__Check('notes arrived from Ruby (stub)',         editor.getText() === window.Na__NotepadStub.SAMPLE_NOTE);
        Na__Test__Check('model token M1',                         editor.getModelToken() === 'M1');
        await Na__Test__Wait(50);
        Na__Test__Check('backdrop text mirrors the field',        back.textContent === field.value + '\n', JSON.stringify(back.textContent.slice(0, 40)));
        const caps = Array.from(back.querySelectorAll('.na-notepad__caps-line')).map(function (s) { return s.textContent; });
        Na__Test__Check('exactly the two caps lines are bold',    caps.length === 2 && caps[0] === 'PERFORMANCE REPORT  =  9/10' && caps[1] === 'VALE ORANGERY 9/10', JSON.stringify(caps));
        Na__Test__Check('picture line shows as one card (1.0.2)', await Na__Test__WaitFor(function () { return document.querySelectorAll('.na-notepad__card').length === 1 && back.querySelectorAll('.na-notepad__card-anchor').length === 1; }));
        const fieldStyle = getComputedStyle(field);
        const backStyle  = getComputedStyle(back);
        const textWidth  = function (el, st) { return el.clientWidth - parseFloat(st.paddingLeft) - parseFloat(st.paddingRight); };
        Na__Test__Check('both layers wrap at one width',          textWidth(field, fieldStyle) === textWidth(back, backStyle) && field.clientWidth > 100, textWidth(field, fieldStyle) + ' / ' + textWidth(back, backStyle));
        const layoutProps = ['fontFamily', 'fontSize', 'fontWeight', 'fontStyle', 'lineHeight', 'letterSpacing', 'wordSpacing', 'tabSize', 'whiteSpace', 'overflowWrap', 'wordBreak',
                             'paddingTop', 'paddingRight', 'paddingBottom', 'paddingLeft', 'borderTopWidth', 'borderLeftWidth', 'boxSizing', 'textIndent', 'textTransform'];
        const layoutDiff  = layoutProps.filter(function (p) { return fieldStyle[p] !== backStyle[p]; });
        Na__Test__Check('both layers share every text-layout property', layoutDiff.length === 0, layoutDiff.map(function (p) { return p + ' ' + fieldStyle[p] + ' vs ' + backStyle[p]; }).join('; '));
        Na__Test__Check('faux bold, no weight change',            getComputedStyle(back.querySelector('.na-notepad__caps-line')).fontWeight === getComputedStyle(back).fontWeight);
        Na__Test__Check('no resize grip',                         getComputedStyle(field).resize === 'none');
        Na__Test__Check('native spellcheck off',                  field.getAttribute('spellcheck') === 'false');
        Na__Test__Check('1.0.0 banner, autosave note and Clear gone', !document.querySelector('.NA_Notepad_info') && !/Autosave enabled|Clear Notes|automatically saved/.test(document.body.textContent));

        // 3. Decorations stack (a decorator range inside a caps line)
        editor.registerDecorator('selftest', function (text) {
            const at = text.indexOf('ORANGERY');
            return at < 0 ? [] : [{ start : at, end : at + 8, className : 'na-selftest-mark' }];
        });
        await Na__Test__WaitFor(function () { return back.querySelectorAll('.na-selftest-mark').length > 0; });
        const marks     = Array.from(back.querySelectorAll('.na-selftest-mark'));                 // <-- Another system's range inside it splits the span: join the pieces
        const markText  = marks.map(function (m) { return m.textContent; }).join('');
        const markShape = marks.map(function (m) { return m.className + ' [' + m.textContent + ']'; }).join(' | ');
        Na__Test__Check('decorator painted',                      markText === 'ORANGERY', markShape || 'no span');
        Na__Test__Check('decorator and caps classes stack',       marks.length > 0 && marks.every(function (m) { return m.classList.contains('na-notepad__caps-line'); }), markShape);
        editor.registerDecorator('selftest', null);
        Na__Test__Check('decorator removed cleanly',              await Na__Test__WaitFor(function () { return back.querySelectorAll('.na-selftest-mark').length === 0; }));

        // 4. offsetFromPoint and wordAt (as a right click would use them)
        const cardEl    = document.querySelector('.na-notepad__card');
        const rect      = cardEl.getBoundingClientRect();
        const offset    = editor.offsetFromPoint(rect.left + 3, rect.top + rect.height / 2);
        const tokenAt   = editor.getText().indexOf('![Front gable]');
        const tokenEnd  = tokenAt + '![Front gable](nbimg:IMG_8b2d4e10)'.length;
        Na__Test__Check('offsetFromPoint over a card: an edge of its block', offset === tokenAt || offset === tokenEnd, offset + ' vs ' + tokenAt + '/' + tokenEnd);
        const panelAt   = field.value.indexOf('Panel') + 2;
        const word      = editor.wordAt(panelAt);
        Na__Test__Check('wordAt finds Panel',                     !!word && word.word === 'Panel' && word.start === panelAt - 2);

        // 5. replaceRange keeps native undo
        const before = field.value;
        const gable  = field.value.indexOf('Gable');
        editor.replaceRange(gable, gable + 5, 'GABLE');
        Na__Test__Check('replaceRange changed the text',          field.value.indexOf('GABLE Panel') > -1);
        document.execCommand('undo');
        Na__Test__Check('Ctrl+Z undoes replaceRange (native)',    field.value === before, field.value.indexOf('GABLE'));

        // 6. insertAtCaret at the LAST caret, as a block, after focus left
        const lineEnd = field.value.indexOf('Vale Orangery Issues') + 'Vale Orangery'.length;
        field.focus();
        field.setSelectionRange(lineEnd, lineEnd);
        document.dispatchEvent(new Event('selectionchange'));
        field.blur();
        Na__Test__Check('last caret kept after blur',             editor.getLastCaret().start === lineEnd);
        editor.insertAtCaret('```json\n{ "A": 1 }\n```', { block : true });
        Na__Test__Check('block lands on its own lines',           field.value.indexOf('Vale Orangery\n```json\n{ "A": 1 }\n```\n Issues') > -1, JSON.stringify(field.value.slice(lineEnd - 5, lineEnd + 30)));
        document.execCommand('undo');
        Na__Test__Check('Ctrl+Z undoes insertAtCaret (native)',   field.value === before);

        // 7. A pause saves to Ruby with the model token
        const callsBefore = window.Na__NotepadStub.calls.length;
        editor.setText(before + '\nSaved line');
        await Na__Test__Wait(1400);
        const saves = window.Na__NotepadStub.calls.slice(callsBefore).filter(function (c) { return c.name === 'Na__Notepad__Core__SaveNotes'; });
        Na__Test__Check('one save after the pause',               saves.length === 1, saves.length);
        Na__Test__Check('save carries the model token',           saves.length && saves[0].payload.modelToken === 'M1');
        Na__Test__Check('stub model holds the text',              window.Na__NotepadStub.saved.endsWith('Saved line'));
        await Na__Test__Wait(50);
        Na__Test__Check('Last saved time shown',                  /^Last saved: \d\d:\d\d:\d\d$/.test(document.getElementById('Na__Notepad__Status__Saved').textContent));

        // 8. A model switch with unsaved text saves the OLD model first
        editor.setText('typed in M1, not yet saved');
        const callsMid = window.Na__NotepadStub.calls.length;
        window.Na__NotepadStub.switchModel('M2', 'Second model note');
        await Na__Test__Wait(100);
        const switchSaves = window.Na__NotepadStub.calls.slice(callsMid).filter(function (c) { return c.name === 'Na__Notepad__Core__SaveNotes'; });
        Na__Test__Check('old model saved under its own token',    switchSaves.length >= 1 && switchSaves[0].payload.modelToken === 'M1' && switchSaves[0].payload.text === 'typed in M1, not yet saved');
        Na__Test__Check('new model note shown',                   editor.getText() === 'Second model note' && editor.getModelToken() === 'M2');

        // 9. Tabs
        let shown = '';
        N.Tabs.onShow('share', function (name) { shown = name; });
        N.Tabs.show('share');
        Na__Test__Check('share tab shown, notes hidden',          !document.getElementById('Na__Notepad__Panel__Share').hidden && document.getElementById('Na__Notepad__Panel__Notes').hidden && shown === 'share');
        N.Tabs.show('notes');
        Na__Test__Check('back on notes',                          !document.getElementById('Na__Notepad__Panel__Notes').hidden);

        // 10. Boot record
        Na__Test__Check('boot ready, failures are only missing files', N.Boot.isReady, 'failed: ' + JSON.stringify(N.Boot.failed));
    }
    // ------------------------------------------------------------

    window.Na__Notepad.Boot.onReady(function () {
        setTimeout(function () {
            Na__Test__Run().then(function () { Na__Test__Report(); }, Na__Test__Report);
        }, 0);
    });

})();

// =============================================================================
// END OF FILE
// =============================================================================
