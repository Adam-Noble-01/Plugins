// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - EDITOR CARDS (NODE)
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__EditorCards__.js
// PURPOSE    : The fold engine on its own: what folds, the round trip (the
//              view expands to exactly the note it came from), the offset
//              maps, character reuse, folding a piece in place, card words
// RUN        : node 96__DevTests\Na__SketchUpNotepad__DevTests__EditorCards__.js
//              Exit code 1 on any failure. Optional argument: another copy of
//              the Cards file (for the deliberate-fault proof).
// CREATED    : 10-Dec-2026
//
// =============================================================================

'use strict';

const path = require('path');
const file = process.argv[2] || path.join(__dirname, '..', '02__Src__AppModules', '10__Core__Editor', 'Na__SketchUpNotepad__Editor__Cards__.js');
global.window = undefined;
const Fold = require(path.resolve(file));

let passed = 0;
let failed = 0;
function check(name, ok, detail) {
    if (ok) { passed += 1; console.log('PASS ' + name); }
    else { failed += 1; console.log('FAIL ' + name + (detail ? '  -> ' + detail : '')); }
}
function cardsIn(map, view) { return Fold.index(map, view).cards; }

// -----------------------------------------------------------------------------
// REGION | Samples
// -----------------------------------------------------------------------------

const CAMERA = '#### Camera Capture: PM02__FrontRightWide__ (10-Dec-2026 12:15)\n\n```json\n{\n    "Camera__Eye" : [1, 2, 3]\n}\n```';
const CAMERA_NO_SCENE = '#### Camera Capture: no scene (10-Dec-2026 12:16)\n\n```json\n{ "a": 1 }\n```';
const OBJECTS = '#### Objects for Agents: 3 objects (10-Dec-2026 12:20)\n\n````text\nGroup "Wall" with ``` inside\n```\nstill inside\n````';
const ADAM_CASE = '#### Camera Capture: PM03__Rear__ (10-Dec-2026 12:30)\n\n```json\n{ "x": 1 }\n![](nbimg:IMG_ced6a80d)\n```';
const IMAGE = '![Front gable](nbimg:IMG_8b2d4e10)';
const DOT = String.fromCharCode(0xB7);
const ASSET = '#### Library Asset: 11_2401 ' + DOT + ' CutStone Column (Type-01)\n\n```json\n{\n    "SketchUp__LibraryAsset__Record" : { "Asset__Code" : "11_2401" }\n}\n```';   // <-- 1.0.3
const ASSET_NO_CODE = '#### Library Asset: Loose Thing\n\n```json\n{}\n```';

const SAMPLES = [
    { name : 'empty note', text : '', cards : 0 },
    { name : 'plain text only', text : 'PERFORMANCE REPORT\nJust words.\n', cards : 0 },
    { name : 'one picture line', text : 'Before\n' + IMAGE + '\nAfter', cards : 1 },
    { name : 'picture line with spaces round it', text : '  ' + IMAGE + '  \n', cards : 1 },
    { name : 'picture inside a sentence stays text', text : 'See ' + IMAGE + ' here', cards : 0 },
    { name : 'a camera capture', text : 'Top\n' + CAMERA + '\nBottom', cards : 1 },
    { name : 'a camera with no scene', text : CAMERA_NO_SCENE, cards : 1 },
    { name : 'objects with a four-backtick fence holding three', text : OBJECTS + '\n', cards : 1 },
    { name : "Adam's case: a picture token inside the camera's fence", text : ADAM_CASE + '\nnext', cards : 1 },
    { name : 'unclosed fence after a heading does not fold', text : '#### Camera Capture: X (1)\n\n```json\n{ open', cards : 0 },
    { name : 'heading not followed by a fence does not fold', text : '#### Camera Capture: X (1)\nwords\n```json\n{}\n```', cards : 0 },
    { name : 'picture line inside a plain code block is code', text : '```\n' + IMAGE + '\n```\n' + IMAGE, cards : 1 },
    { name : 'blocks back to back', text : CAMERA + '\n' + IMAGE + '\n' + OBJECTS + '\n' + IMAGE, cards : 4 },
    { name : 'a closing fence longer than its opening closes it (Markdown)', text : '#### Camera Capture: X (1)\n\n```json\n{}\n````\nafter\n' + IMAGE, cards : 2 },
    { name : 'heading in the middle of a line does not fold', text : 'x #### Camera Capture: X\n```\n{}\n```', cards : 0 },
    { name : 'a note holding a private-use character of its own', text : 'icon \uE000 here\n' + IMAGE, cards : 1, reserve : true },
    { name : 'a library asset (1.0.3)', text : 'Top\n' + ASSET + '\nBottom', cards : 1, kinds : ['asset'] },
    { name : 'every kind back to back (1.0.3)', text : CAMERA + '\n' + ASSET + '\n' + IMAGE + '\n' + OBJECTS + '\n' + ASSET_NO_CODE, cards : 5, kinds : ['camera', 'asset', 'image', 'objects', 'asset'] },
    { name : 'an asset heading in lower case is text', text : '#### Library asset: X\n\n```json\n{}\n```', cards : 0 }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 1. Round Trip, Counts and Offsets on Every Sample
// -----------------------------------------------------------------------------

SAMPLES.forEach(function (sample) {
    const map = Fold.createMap();
    if (sample.reserve) Fold.reserve(map, sample.text);
    const view = Fold.foldText(map, sample.text);
    const back = Fold.expand(map, view);
    check('round trip: ' + sample.name, back === sample.text, JSON.stringify(back).slice(0, 120));
    const cards = cardsIn(map, view);
    check('cards: ' + sample.name, cards.length === sample.cards, 'got ' + cards.length);
    if (sample.kinds) check('kinds: ' + sample.name, cards.map(function (c) { return c.kind; }).join() === sample.kinds.join(), cards.map(function (c) { return c.kind; }).join());
    cards.forEach(function (card) {
        const line = view.split('\n').find(function (l) { return l.indexOf(card.character) !== -1; });
        if (line !== card.character) check('card alone on its line: ' + sample.name, false, JSON.stringify(line));
    });
    let offsetsOk = true;
    let where = '';
    for (let v = 0; v <= view.length; v++) {
        const f = Fold.toFull(map, view, v);
        if (Fold.toView(map, view, f, 'start') !== v) { offsetsOk = false; where = 'view ' + v; break; }
        if (back.slice(0, f) !== Fold.expand(map, view.slice(0, v))) { offsetsOk = false; where = 'prefix at view ' + v; break; }
    }
    for (let f = 0; f <= back.length && offsetsOk; f++) {
        const inside = Fold.cardInside(map, view, f);
        const vs = Fold.toView(map, view, f, 'start');
        const ve = Fold.toView(map, view, f, 'end');
        if (!inside && (vs !== ve || Fold.toFull(map, view, vs) !== f)) { offsetsOk = false; where = 'full ' + f; }
        if (inside && (Fold.toFull(map, view, vs) !== inside.full || Fold.toFull(map, view, ve) !== inside.full + inside.length)) { offsetsOk = false; where = 'inside at full ' + f; }
    }
    check('offset maps agree both ways: ' + sample.name, offsetsOk, where);
});

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 2. The Map: Reuse, Uniqueness, Reserve, Exhaustion
// -----------------------------------------------------------------------------

(function () {
    const map   = Fold.createMap();
    const text  = CAMERA + '\n' + IMAGE + '\n';
    const view1 = Fold.foldText(map, text);
    const size1 = map.ByChar.size;
    const view2 = Fold.foldText(map, text);
    check('folding the same note again reuses its characters (model switch back)', view1 === view2 && map.ByChar.size === size1, map.ByChar.size + ' vs ' + size1);

    const twice = IMAGE + '\n' + IMAGE;
    const viewT = Fold.foldText(map, twice);
    const cards = cardsIn(map, viewT);
    check('two identical blocks in one note get two different characters', cards.length === 2 && cards[0].character !== cards[1].character);
    check('...and both expand to the same text', Fold.expand(map, viewT) === twice);

    const own = Fold.createMap();
    const clashes = Fold.reserve(own, 'a \uE000 b');
    const viewR = Fold.foldText(own, 'a \uE000 b\n' + IMAGE);
    const card  = cardsIn(own, viewR)[0];
    check("Adam's own private-use character is never handed out as a card", clashes.length === 0 && card && card.character !== '\uE000');
    check('...and it stays in the note as itself', Fold.expand(own, viewR) === 'a \uE000 b\n' + IMAGE);

    const full = Fold.createMap();
    full.Next = 0xF8FF;
    const viewF = Fold.foldText(full, IMAGE + '\n' + CAMERA);
    check('when the characters run out the block stays text: nothing is lost', Fold.expand(full, viewF) === IMAGE + '\n' + CAMERA && cardsIn(full, viewF).length === 1);

    const dropped = view1.replace(cardsIn(map, view1)[0].character, '');
    const undone  = view1;
    check('a deleted card comes back whole when its character comes back (Ctrl+Z)', Fold.expand(map, dropped) !== text && Fold.expand(map, undone) === text);
})();

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 3. Folding a Piece in Place (Inserts, Paste, Viewer Saves)
// -----------------------------------------------------------------------------

(function () {
    const map  = Fold.createMap();
    const view = Fold.foldText(map, 'Line one\n' + IMAGE + '\nLine three');
    const card = cardsIn(map, view)[0];

    const afterCard = Fold.foldPiece(map, view, card.view + 1, card.view + 1, 'typed');
    check('text put straight after a card goes on a new line', afterCard === '\ntyped', JSON.stringify(afterCard));

    const beforeCard = Fold.foldPiece(map, view, card.view, card.view, 'typed');
    check('text put straight before a card goes on its own line above', beforeCard === 'typed\n', JSON.stringify(beforeCard));

    const endView = 'Line one';
    const block   = Fold.foldPiece(map, endView, endView.length, endView.length, '\n' + CAMERA);
    const bc      = cardsIn(map, endView + block);
    check('a pasted capture block folds at once', bc.length === 1 && bc[0].kind === 'camera', JSON.stringify(block));
    check('a card put at the very end gets a line below it (caret rule)', block.charAt(block.length - 1) === '\n');

    const mid = Fold.foldPiece(map, 'abcdef', 3, 3, IMAGE);
    check('a token put in the middle of a line stays text', mid === IMAGE);

    const ownLine = Fold.foldPiece(map, 'abc\ndef', 4, 4, IMAGE + '\n');
    check('a token put on a line of its own folds', cardsIn(map, ownLine).length === 1 && ownLine.length === 2, JSON.stringify(ownLine));

    const same = Fold.foldPiece(map, view, card.view, card.view + 1, map.ByChar.get(card.character).source);
    check('saving a card unchanged gives back the same character', same === card.character);

    const plain = Fold.foldPiece(map, view, card.view, card.view + 1, '#### Camera Capture: X (1)\nno fence now');
    check('a viewer save that no longer folds shows as text', plain.indexOf('no fence now') !== -1 && cardsIn(map, view.slice(0, card.view) + plain + view.slice(card.view + 1)).length === 0);

    const pasted = Fold.sanitise(map, 'x ' + card.character + ' y\r\nz');
    check('a card character coming in from outside expands to its block (and CRLF becomes LF)', pasted === 'x ' + IMAGE + ' y\nz', JSON.stringify(pasted));
})();

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 4. Card Words (Contract 2.4)
// -----------------------------------------------------------------------------

(function () {
    const cam = Fold.describe(CAMERA, 'camera');
    check('camera card: the scene and the time', cam.ref === 'PM02__FrontRightWide__' && cam.detail === '10-Dec-2026 12:15', JSON.stringify(cam));
    const live = Fold.describe(CAMERA_NO_SCENE, 'camera');
    check('camera with no scene reads Live view', live.ref === 'Live view' && live.detail === '10-Dec-2026 12:16', JSON.stringify(live));
    const obj = Fold.describe(OBJECTS, 'objects');
    check('objects card: the count and the time', obj.ref === '3 objects' && obj.detail === '10-Dec-2026 12:20', JSON.stringify(obj));
    const asset = Fold.describe(ASSET, 'asset');
    check('asset card: the code, then the name with its brackets kept', asset.ref === '11_2401' && asset.detail === 'CutStone Column (Type-01)', JSON.stringify(asset));
    const loose = Fold.describe(ASSET_NO_CODE, 'asset');
    check('asset card with no code: the name alone', loose.ref === 'Loose Thing' && loose.detail === '', JSON.stringify(loose));
    const img = Fold.describe('  ' + IMAGE, 'image');
    check('image card: the id and the caption', img.ref === 'IMG_8b2d4e10' && img.imageId === 'IMG_8b2d4e10' && img.caption === 'Front gable', JSON.stringify(img));
})();

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | 5. A 200-Card Note Stays Quick
// -----------------------------------------------------------------------------

(function () {
    const parts = [];
    for (let i = 0; i < 100; i++) {
        parts.push('Note ' + i + ' about the gable.');
        parts.push(CAMERA.replace('PM02', 'PM' + i));
        parts.push('![Shot ' + i + '](nbimg:IMG_' + (0x10000000 + i).toString(16) + ')');
    }
    const text  = parts.join('\n');
    const map   = Fold.createMap();
    let t0      = Date.now();
    const view  = Fold.foldText(map, text);
    const foldMs = Date.now() - t0;
    check('200 blocks fold into 200 cards', cardsIn(map, view).length === 200);
    check('200-card round trip', Fold.expand(map, view) === text);
    t0 = Date.now();
    for (let i = 0; i < 200; i++) {
        const v = view + 'x'.repeat(i % 3);                                          // <-- A new view each time: no memo help, as when typing
        Fold.expand(map, v);
        Fold.index(map, v);
        Fold.toFull(map, v, v.length);
        Fold.scan(v, function (c) { return map.ByChar.has(c); });
    }
    const perKeyMs = (Date.now() - t0) / 200;
    check('fold of a 200-card note under 150 ms (' + foldMs + ' ms)', foldMs < 150);
    check('work per keystroke under 8 ms (' + perKeyMs.toFixed(2) + ' ms)', perKeyMs < 8);
})();

// endregion -------------------------------------------------------------------

console.log(passed + ' passed, ' + failed + ' failed');
process.exit(failed ? 1 : 0);
