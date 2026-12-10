// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - SPELL CHECK (NODE)
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__SpellCheck__.js
// AUTHOR     : Noble Architecture
// PURPOSE    : Proves the British English spellcheck offline, with the real
//              vendored engine and dictionary and CORE's real TextRules
// RUN        : node Na__SketchUpNotepad__DevTests__SpellCheck__.js
//              node Na__SketchUpNotepad__DevTests__SpellCheck__.js --fault
//              (--fault breaks the ranking on purpose: the suite must FAIL)
// CREATED    : 10-Dec-2026
//
// =============================================================================

'use strict';

const fs   = require('fs');
const path = require('path');
const vm   = require('vm');

// -----------------------------------------------------------------------------
// REGION | Load the Page's Files Into One Window-Like Sandbox
// -----------------------------------------------------------------------------

const MODULES = path.resolve(__dirname, '..');
const FILES = [
    '02__Src__AppModules/10__Core__Editor/Na__SketchUpNotepad__Editor__TextRules__.js',
    '04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/nspell-2.1.5.iife.js',
    '04__Lib__ThirdParty__VersionLocked/02__Vendor__EnGbPinto__v2026.09.01/en_GB.wrapped.js',
    '02__Src__AppModules/20__System__SpellCheck/Na__SketchUpNotepad__SpellCheck__Engine__.js'
];
const sandbox = { console, setTimeout, clearTimeout, performance };
sandbox.window = sandbox;
sandbox.globalThis = sandbox;
vm.createContext(sandbox);
for (const rel of FILES) vm.runInContext(fs.readFileSync(path.join(MODULES, rel), 'utf8'), sandbox, { filename: rel });
const NS    = sandbox.Na__Notepad;
const Spell = NS.Spell;

if (process.argv.includes('--fault')) {                                               // <-- A deliberate fault: every candidate costs the same
    Spell._test.config.MaxSuggestions = 6;
    const original = Spell.suggest;
    Spell.suggest = function (word) { return original(word).slice().reverse(); };
}

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | Tiny Test Runner
// -----------------------------------------------------------------------------

let passed = 0, failed = 0;
function check(name, ok, detail) {
    if (ok) { passed += 1; }
    else    { failed += 1; console.log(`FAIL  ${name}${detail ? '  ' + detail : ''}`); }
}

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | 1. Build
// -----------------------------------------------------------------------------

const t0 = Date.now();
Spell._test.buildEngine();
const buildMs = Date.now() - t0;
check('engine builds', Spell.ready === true);
check('build under 2 s', buildMs < 2000, `${buildMs} ms`);
check('the vendored text is released after the build', NS.Vendor.EnGb.dic === null);

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | 2. British Words Pass, Misspellings Fail
// -----------------------------------------------------------------------------

const british = ['orangery', 'orangeries', 'colour', 'colours', 'realise', 'realised', 'organisation', 'centre', 'metre',
    'grey', 'aluminium', 'programme', 'travelled', 'catalogue', 'defence', 'licence', 'storey', 'kerb', 'mould',
    'jewellery', 'manoeuvre', 'behaviour', 'neighbour', 'judgement', 'whilst', 'amongst', 'fulfil', 'glazing', 'mullion',
    'transom', 'fascia', 'soffit', 'plinth', 'architrave', 'pediment', 'parapet', 'louvre', 'therefore', 'returned',
    'Gable', 'Panel', 'Issues', 'Orangery', "isn't", "model's", 'forward'];
british.forEach(w => check(`accepts ${w}`, Spell.check(w)));

const wrong = ['therefor', 'teh', 'recieve', 'seperate', 'accomodation', 'definately', 'occured', 'orangary', 'colur',
    'untill', 'goverment', 'existance', 'foward', 'pannel', 'glazeing', 'archtrave', 'realize', 'color', 'organization', 'aluminum'];
wrong.forEach(w => check(`flags ${w}`, !Spell.check(w)));

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | 3. Suggestions: the Right One First, and Fast
// -----------------------------------------------------------------------------

const firstChoice = {
    therefor : 'therefore', teh : 'the', recieve : 'receive', seperate : 'separate', accomodation : 'accommodation',
    definately : 'definitely', occured : 'occurred', orangary : 'orangery', colur : 'colour', untill : 'until',
    goverment : 'government', existance : 'existence', foward : 'forward', pannel : 'panel', glazeing : 'glazing',
    archtrave : 'architrave', realize : 'realise', color : 'colour', organization : 'organisation', aluminum : 'aluminium',
    wich : 'which', center : 'centre', retruned : 'returned', Teh : 'The', Recieve : 'Receive'
};
let worstMs = 0;
for (const [typed, expected] of Object.entries(firstChoice)) {
    const t = Date.now();
    const list = Spell.suggest(typed);
    worstMs = Math.max(worstMs, Date.now() - t);
    check(`suggests ${expected} first for ${typed}`, list[0] === expected, `got [${list.join(', ')}]`);
    check(`at most 6 suggestions for ${typed}`, list.length <= 6);
}
check('worst suggestion under 150 ms', worstMs < 150, `${worstMs} ms`);
check('realese offers release or realise', Spell.suggest('realese').some(w => w === 'release' || w === 'realise'));

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | 4. What Is Left Alone
// -----------------------------------------------------------------------------

const note = [
    'PERFORMANCE REPORT  =  9/10',
    'VALE ORANGERY 9/10',
    'Vale Orangery Issues',
    '- Gable Panel was set too far forward so the so therefor these returned wing',
    'See `Na__Notepad__Editr` and https://app.valegardenhouses.com/valevison/ and C:\\Users\\adamw\\Fiel.rb',
    '![a pictre](nbimg:IMG_0a1b2c3d) and [lnik](https://exmple.com) and adam@nobel-architecture.co.uk',
    'AWN101 Na__SketchUpNotepad SketchUp getText iPad MCP e.g. Kingspam',
    '```json',
    '{ "Camra" : "eyee" }',
    '```',
    'An unclosed fence below must still mask to the end',
    '~~~',
    'misspeled insde an unclosed fence'
].join('\n');
const errors = Spell.findErrors(note).map(e => e.word);
check('flags therefor in Adam\'s note', errors.includes('therefor'), errors.join(','));
check('flags Kingspam (not in any list yet)', errors.includes('Kingspam'), errors.join(','));
check('flags a link\'s own text (lnik)', errors.includes('lnik'), errors.join(','));
['PERFORMANCE', 'REPORT', 'VALE', 'ORANGERY', 'Editr', 'valevison', 'Fiel', 'pictre', 'exmple', 'nobel',
 'AWN101', 'Na__SketchUpNotepad', 'SketchUp', 'getText', 'iPad', 'MCP', 'Camra', 'eyee', 'misspeled', 'insde', 'e', 'g']
    .forEach(w => check(`leaves ${w} alone`, !errors.includes(w), errors.join(',')));
check('only therefor, lnik and Kingspam are flagged', errors.length === 3, errors.join(','));

const offsets = Spell.findErrors(note);
const t = offsets.find(e => e.word === 'therefor');
check('error offsets slice back to the word', t && note.slice(t.start, t.end) === 'therefor');
check('the word at the typing caret is skipped', !Spell.findErrors(note, { skipOffset: t.end }).some(e => e.word === 'therefor'));
check('a right click finds the same word', NS.TextRules.wordAt(note, t.start + 2).word === 'therefor');

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | 5. The User's Words (as Ruby Sends Them)
// -----------------------------------------------------------------------------

Spell.onUserDictionary({
    ok : true, file : 'x.json', appGroupKey : 'AddedInTheApp',
    groups : [ { key : 'AddedInTheApp', title : 'Added in the Notepad', words : [ 'Kingspan' ] } ],
    starter : { ok : true, groups : [ { key : 'ConstructionTerms', title : 'Construction Terms', words : [ 'cill', 'rooflight', 'Farrow & Ball', 'Jeld-Wen' ] } ] }
});
check('a starter word is accepted', Spell.check('cill') && Spell.check('Cill') && Spell.check('CILL'.toLowerCase()));
check('a plural of a user word is accepted', Spell.check('rooflights') && Spell.check('cills'));
check('a possessive of a user word is accepted', Spell.check("Kingspan's") && Spell.check('Kingspan’s'));
check('each word of a multi-word entry is accepted', Spell.check('Farrow') && Spell.check('Jeld') && Spell.check('Wen'));
check('Kingspan in any case', Spell.check('kingspan') && Spell.check('Kingspan'));
check('Kingspam suggests Kingspan first', Spell.suggest('Kingspam')[0] === 'Kingspan', Spell.suggest('Kingspam').join(','));
check('an app-added word can be removed', Spell.isAppAdded('kingspan') && !Spell.isAppAdded('cill'));
check('a word is cleaned like ValeVision', Spell.cleanWord(" isn't ") === "isn't" && Spell.cleanWord('two words') === null
    && Spell.cleanWord('Na__X') === null && Spell.cleanWord('123') === null);
const before = Spell.check('Brumwell');
Spell.ignore('Brumwell');
check('Ignore accepts a word for the session', !before && Spell.check('Brumwell'));

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | 6. The Shipped Starter List (05__Data__Dictionaries), as Ruby Sends It
// -----------------------------------------------------------------------------

const starterFile = path.join(MODULES, '05__Data__Dictionaries', 'Na__SketchUpNotepad__Dictionary__ArchitecturalTerms__.json');
const starterData = JSON.parse(fs.readFileSync(starterFile, 'utf8').replace(/^﻿/, ''));
Spell.onUserDictionary({
    ok : true, file : 'x.json', appGroupKey : 'AddedInTheApp', groups : [],
    starter : { ok : true, groups : starterData.Na__SketchUpNotepad__ArchitecturalTerms__Groups.map(g => ({ key : g.Group__Key, title : g.Group__Title, words : g.Group__Words })) }
});
const brandNote = 'Kingspan boards, a Velux rooflight, Schüco doors, a Vent-Axia fan and Farrow & Ball paint over the cill.';
check('the shipped list covers trade words and brand names', Spell.findErrors(brandNote).length === 0,
    Spell.findErrors(brandNote).map(e => e.word).join(', '));
check('a misspelt brand is still underlined, with the brand offered first', !Spell.check('Kingspam') && Spell.suggest('Kingspam')[0] === 'Kingspan',
    Spell.suggest('Kingspam').join(','));
check('the brand names let no common misspelling through', ['therefor', 'teh', 'recieve', 'seperate', 'foward', 'wich', 'pannel'].every(w => !Spell.check(w)));

// endregion -------------------------------------------------------------------

console.log(`\nSpell check suite: ${passed} passed, ${failed} failed.  build ${buildMs} ms, worst suggestion ${worstMs} ms, `
          + `${Spell.stats.words} stems.`);
process.exit(failed ? 1 : 0);
