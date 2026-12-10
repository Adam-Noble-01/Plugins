// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - BLOCK VIEWER (NODE)
// =============================================================================
//
// FILE    : Na__SketchUpNotepad__DevTests__BlockViewer__.js
// RUN     : node Na__SketchUpNotepad__DevTests__BlockViewer__.js
// PURPOSE : Offline tests of the Block Viewer's pure rules: the JSON check
//           line, the caption made safe for the token rule, the token rebuilt
//           around it, the card's words, Tab and Shift+Tab, the icon paths.
//           The token test uses CORE's real TextRules.IMAGE_TOKEN, never a
//           copy. No SketchUp, no browser, no clipboard. Exit code 0 only
//           when every test passes.
// RESULT  : 10-Dec-2026: 42 passed, 0 failed; with the caption rule broken, 2 FAIL.
// FAULTS  : NA_BLOCKVIEWER_FILE=<a changed copy> runs the same tests against
//           that copy, to prove the tests bite.
//
// =============================================================================

'use strict';

const path = require('path');

const Na__Tests__Modules = path.resolve(__dirname, '..');
const Na__Tests__Files   = {
    textRules : path.join(Na__Tests__Modules, '02__Src__AppModules', '10__Core__Editor', 'Na__SketchUpNotepad__Editor__TextRules__.js'),
    viewer    : process.env.NA_BLOCKVIEWER_FILE || path.join(Na__Tests__Modules, '02__Src__AppModules', '70__System__BlockViewer', 'Na__SketchUpNotepad__BlockViewer__Main__.js')
};

globalThis.window = { Na__Notepad: {} };                                       // <-- The viewer touches no DOM until open()
const TextRules   = require(Na__Tests__Files.textRules);
require(Na__Tests__Files.viewer);
const V           = globalThis.window.Na__Notepad.BlockViewer;

const FENCE   = '\x60\x60\x60';
const results = [];
function check(label, condition, extra) {
    results.push({ label: label, ok: !!condition, extra: extra });
}
function tokenRule() { return new RegExp(TextRules.IMAGE_TOKEN.source); }


// -----------------------------------------------------------------------------
// REGION | 1. The JSON Check Line
// -----------------------------------------------------------------------------

const camera = '#### Camera Capture: PM02__FrontRightWide__ (10-Dec-2026 12:15)\n\n' + FENCE + 'json\n{\n    "A" : 1,\n    "B" : [1, 2]\n}\n' + FENCE;
let r = V.checkJson(camera);
check('1.1 a good camera block reads correctly', r.kind === 'ok' && r.message === 'JSON reads correctly', r);

const broken = camera.replace('"A" : 1,', '"A" : 1');                          // <-- Missing comma on line 5: the parser meets it at the next value, line 6
r = V.checkJson(broken);
check('1.2 a missing comma is an error', r.kind === 'error', r);
check('1.3 the error names the line in the whole block (6)', r.line === 6 && r.message === 'JSON error at line 6', r);

r = V.checkJson(camera.replace('"B" : [1, 2]', '"B" : [1, 2],'));             // <-- A trailing comma before the closing brace (line 7)
check('1.4 a trailing comma names the brace line (7)', r.kind === 'error' && r.line === 7, r);

r = V.checkJson('#### Objects for Agents: 3 (12:20)\n\n' + FENCE + 'text\nnot json at all {\n' + FENCE);
check('1.5 a text fence is not checked', r.kind === 'none' && r.message === '', r);

r = V.checkJson('just some words');
check('1.6 no fence at all: no check line', r.kind === 'none', r);

r = V.checkJson('#### Camera Capture: x\n\n' + FENCE + 'json\n{ "A": 1 }\n');
check('1.7 an unclosed json fence is an error at its opening line (3)', r.kind === 'error' && r.line === 3 && /never closed/.test(r.message), r);

r = V.checkJson('h\n\n' + FENCE + FENCE + 'json\n{ "A": "' + FENCE + '" }\n' + FENCE + ' not a close\n' + FENCE + FENCE);
check('1.8 a longer fence closes only on as many backticks', r.kind === 'error' && r.line > 0, r);   // <-- The inner ``` line is inside the body, so the JSON is broken

r = V.checkJson('h\n\n' + FENCE + FENCE + 'json\n{ "A": 1 }\n' + FENCE + FENCE);
check('1.9 a four-backtick json fence reads correctly', r.kind === 'ok', r);

r = V.checkJson(camera.replace(/\n/g, '\r\n'));
check('1.10 Windows line ends read the same', r.kind === 'ok', r);

r = V.checkJson(camera + '\n\n' + FENCE + 'json\n{ "C": }\n' + FENCE);
check('1.11 a second json fence is checked too', r.kind === 'error' && r.line === 11, r);

r = V.checkJson('h\n\n' + FENCE + 'JSON\n{}\n' + FENCE);
check('1.12 the language word is matched without case', r.kind === 'ok', r);

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 2. Captions and Tokens
// -----------------------------------------------------------------------------

check('2.1 a plain caption is kept', V.safeCaption('Front gable') === 'Front gable');
check('2.2 square brackets become round ones', V.safeCaption('Gable [Front] detail') === 'Gable (Front) detail');
check('2.3 newlines and tabs become one space', V.safeCaption('one\ntwo\r\nthree\tfour') === 'one two three four');
check('2.4 a backslash becomes a slash', V.safeCaption('ends with\\') === 'ends with/');
check('2.5 spaces close up and trim', V.safeCaption('  a   b  ') === 'a b');
check('2.6 at most 200 characters', V.safeCaption('x'.repeat(300)).length === 200);
check('2.7 null and undefined give an empty caption', V.safeCaption(null) === '' && V.safeCaption(undefined) === '');

const nasty = 'Gable ] [x] \\ \n second line';
const token = V.buildToken(nasty, 'IMG_ced6a80d');
const match = tokenRule().exec(token);
check('2.8 a rebuilt token matches CORE\'s own token rule, whole', !!match && match[0] === token && match[1] === 'IMG_ced6a80d' && V.parseToken(token).caption === 'Gable ) (x) / second line', token);
check('2.9 an empty caption gives ![](nbimg:id)', V.buildToken('', 'IMG_04e54084') === '![](nbimg:IMG_04e54084)');

const parsed = V.parseToken('  ![Front gable](nbimg:IMG_ced6a80d)  ');
check('2.10 parseToken reads caption and id', parsed && parsed.caption === 'Front gable' && parsed.imageId === 'IMG_ced6a80d', parsed);
check('2.11 parseToken refuses a broken token', V.parseToken('![x](nbimg:IMG_XYZ)') === null);

check('2.12 imageSource keeps the spaces around the token', V.imageSource('  ![old](nbimg:IMG_ced6a80d) ', 'new', 'IMG_ced6a80d') === '  ![new](nbimg:IMG_ced6a80d) ');
check('2.13 imageSource keeps the id in the source', V.imageSource('![old](nbimg:IMG_ced6a80d)', 'new', 'IMG_00000000') === '![new](nbimg:IMG_ced6a80d)');
check('2.14 imageSource with no token gives the token alone', V.imageSource('', 'cap', 'IMG_ced6a80d') === '![cap](nbimg:IMG_ced6a80d)');
check('2.15 a caption with $& is not read as a pattern', V.imageSource('![a](nbimg:IMG_ced6a80d)', 'cost $& more', 'IMG_ced6a80d') === '![cost $& more](nbimg:IMG_ced6a80d)');

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 3. The Card's Words and Icons
// -----------------------------------------------------------------------------

let w = V.cardWords({ kind: 'camera', number: 1, ref: 'PM02__FrontRightWide__', detail: '10-Dec-2026 12:15' });
check('3.1 camera words', w.title === 'Camera 01' && w.line === 'Camera 01 · PM02__FrontRightWide__ · 10-Dec-2026 12:15', w);
w = V.cardWords({ kind: 'objects', number: 12, ref: '3 objects', detail: '12:20' });
check('3.2 objects words, two figures', w.line === 'Objects 12 · 3 objects · 12:20', w);
w = V.cardWords({ kind: 'image', number: 3, imageId: 'IMG_ced6a80d', caption: 'Front gable' });
check('3.3 image words fall back to id and caption', w.line === 'Image 03 · IMG_ced6a80d · Front gable', w);
w = V.cardWords({ kind: 'image', number: 2, ref: 'IMG_04e54084', detail: '' });
check('3.4 an empty detail leaves no stray dot', w.line === 'Image 02 · IMG_04e54084', w);
w = V.cardWords({ kind: 'camera' });
check('3.5 no number: the kind alone', w.title === 'Camera' && w.line === 'Camera', w);

check('3.6 icon path falls back to CORE\'s folder', V._test.iconSrc({ kind: 'camera' }) === '01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardCamera__.svg');
check('3.7 all three icon names match the contract', ['image', 'camera', 'objects'].map(function (k) { return V._test.iconSrc({ kind: k }); }).join('|') ===
    '01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardImage__.svg|01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardCamera__.svg|01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardObjects__.svg');
globalThis.window.Na__Notepad.Cards = { iconSrc: function (kind) { return 'from-core/' + kind + '.svg'; } };
check('3.8 Cards.iconSrc wins when CORE has it', V._test.iconSrc({ kind: 'image' }) === 'from-core/image.svg');
delete globalThis.window.Na__Notepad.Cards;

const labels = Object.keys(V._test.words).map(function (k) { return V._test.words[k]; }).join('\n');
check('3.9 no em or en dash in any label', !new RegExp('[' + String.fromCharCode(0x2013, 0x2014) + ']').test(labels));

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 4. Tab and Shift+Tab
// -----------------------------------------------------------------------------

let t = V._test.indent('abc', 1, 1, false);
check('4.1 Tab at a caret puts four spaces there', t.text === 'a    bc' && t.start === 5 && t.end === 5, t);
t = V._test.indent('one\ntwo\nthree', 0, 7, false);
check('4.2 Tab over two lines indents both', t.text === '    one\n    two\nthree' && t.start === 4 && t.end === 15, t);
t = V._test.indent('    one\n    two\nthree', 4, 15, true);
check('4.3 Shift+Tab takes the four spaces back', t.text === 'one\ntwo\nthree' && t.start === 0 && t.end === 7, t);
t = V._test.indent('  one', 3, 3, true);
check('4.4 Shift+Tab takes fewer when there are fewer', t.text === 'one' && t.start === 1, t);
t = V._test.indent('one\ntwo', 0, 4, false);
check('4.5 a selection ending at a line start leaves that line', t.text === '    one\ntwo', t);
t = V._test.indent('none', 2, 2, true);
check('4.6 Shift+Tab with nothing to take changes nothing', t.text === 'none', t);

// endregion -------------------------------------------------------------------


const failed = results.filter(function (x) { return !x.ok; });
results.forEach(function (x) { console.log((x.ok ? 'PASS ' : 'FAIL ') + x.label + (x.ok ? '' : '  ' + JSON.stringify(x.extra))); });
console.log('\n' + (results.length - failed.length) + ' passed, ' + failed.length + ' failed');
process.exit(failed.length ? 1 : 0);
