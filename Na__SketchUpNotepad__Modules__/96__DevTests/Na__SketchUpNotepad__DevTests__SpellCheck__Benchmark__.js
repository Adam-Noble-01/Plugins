// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - SPELL CHECK BENCHMARK (113 WORDS)
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__SpellCheck__Benchmark__.js
// AUTHOR     : Noble Architecture
// PURPOSE    : The benchmark that chose the notepad's spellcheck, rerunnable
//              against the VENDORED engine and dictionary: 87 British and trade
//              words that must pass, 26 misspellings and Americanisms that
//              must not (113 in all)
// RUN        : node Na__SketchUpNotepad__DevTests__SpellCheck__Benchmark__.js
//              Exit 1 when the notepad's spellcheck falls short of the baseline below.
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - TWO RUNS on the same lists:
//     A  nspell 2.1.5 + Pinto en_GB -ise 2026.09.01, the vendored files alone
//        (the engine's own suggestions, as published)
//     B  the notepad's own Na__Notepad.Spell: the same two files, plus the
//        shipped starter list (05__Data__Dictionaries) and the re-ranked suggestions
// - THE BASELINE (B must meet it, or the script exits 1):
//     no good word flagged; only "gray" accepted (a real word: the SI unit of
//     absorbed dose); the expected first suggestion for every other bad word;
//     the worst suggestion under 150 ms.
//
// RECORDED 10-Dec-2026 (Node 22.23.5, Vale PC; the selection, from the
// scratch benchmark with the downloads that were NOT vendored):
//
//   Engine + dictionary            Load     Heap     Suggest worst / total   Good flagged                              Bad accepted
//   nspell 2.1.5 + Pinto 2026.09.01 510 ms  +69 MB   11 ms / 85 ms           cill, rooflight, upstand, bargeboard       gray
//   nspell 2.1.5 + SCOWL 2026.02.25  62 ms  n/a      3 ms / 32 ms            soffit, purlin, downpipe, cill, rooflight,  therefor
//                                                                            upstand, bargeboard
//   Typo.js 2.0.0 + Pinto           similar          2.77 s for ONE word     (rejected on speed alone)
//
//   nspell's own first suggestions were poor: teh -> ten, foward -> coward,
//   therefor -> wherefor, wich -> rich, and realese never offered release.
//   Run B fixes every one of them (re-ranker), and the starter list covers
//   the four trade words Pinto lacks.
//
// =============================================================================

'use strict';

const fs   = require('fs');
const path = require('path');
const vm   = require('vm');

const MODULES = path.resolve(__dirname, '..');

// -----------------------------------------------------------------------------
// REGION | The 113 Words (Unchanged Since the Choice Was Made)
// -----------------------------------------------------------------------------

const GOOD = ['colour','realise','orangery','organisation','centre','metre','grey','aluminium','programme','travelled',
    'cheque','analyse','catalogue','defence','licence','practise','storey','kerb','tyre','plough','mould','cosy',
    'jewellery','manoeuvre','aeroplane','behaviour','favourite','neighbour','judgement','ageing','sceptical',
    'whilst','amongst','fulfil','enrol','glazing','mullion','transom','fascia','soffit','plinth','gable','lintel',
    'rafter','joist','purlin','flashing','coping','pediment','parapet','render','lantern','louvre','skirting',
    'architrave','therefore','returned','wing','orangeries','colours','realised','Vale','Noble','gutter','downpipe',
    'cill','rooflight','upstand','eaves','verge','bargeboard','balustrade','plasterboard','screed','doorstep',
    "model's","isn't","It's",'Panel','forward','Gable','Issues','PERFORMANCE','Orangery','glazed','apex','hipped'];

const BAD = ['therefor','teh','recieve','seperate','accomodation','definately','occured','orangary','colur',
    'realese','buisness','wich','untill','goverment','existance','foward','retruned','pannel','glazeing','archtrave',
    'realize','color','center','organization','aluminum','gray'];

const EXPECTED_FIRST = {
    therefor : ['therefore'], teh : ['the'], recieve : ['receive'], seperate : ['separate'], accomodation : ['accommodation'],
    definately : ['definitely'], occured : ['occurred'], orangary : ['orangery'], colur : ['colour'], realese : ['release', 'realise'],
    buisness : ['business'], wich : ['which'], untill : ['until'], goverment : ['government'], existance : ['existence'],
    foward : ['forward'], retruned : ['returned'], pannel : ['panel'], glazeing : ['glazing'], archtrave : ['architrave'],
    realize : ['realise'], color : ['colour'], center : ['centre'], organization : ['organisation'], aluminum : ['aluminium']
};
const ACCEPTED_BAD_ALLOWED = ['gray'];
const WORST_SUGGEST_MS     = 150;

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | Load the Vendored Files and the Notepad's Engine
// -----------------------------------------------------------------------------

const sandbox = { console, setTimeout, clearTimeout, performance };
sandbox.window = sandbox;
sandbox.globalThis = sandbox;
vm.createContext(sandbox);
const load = rel => vm.runInContext(fs.readFileSync(path.join(MODULES, rel), 'utf8'), sandbox, { filename : rel });

const heap0 = process.memoryUsage().heapUsed;
const t0 = Date.now();
load('04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/nspell-2.1.5.iife.js');
load('04__Lib__ThirdParty__VersionLocked/02__Vendor__EnGbPinto__v2026.09.01/en_GB.wrapped.js');
const V = sandbox.Na__Notepad.Vendor;
const raw = V.NSpell(V.EnGb.aff, V.EnGb.dic);                                       // <-- Run A's own checker (before the Engine releases the text)
const loadA = Date.now() - t0;
const heapA = Math.round((process.memoryUsage().heapUsed - heap0) / 1048576);

load('02__Src__AppModules/10__Core__Editor/Na__SketchUpNotepad__Editor__TextRules__.js');
load('02__Src__AppModules/20__System__SpellCheck/Na__SketchUpNotepad__SpellCheck__Engine__.js');
const Spell = sandbox.Na__Notepad.Spell;
const t1 = Date.now();
Spell._test.buildEngine();
const buildB = Date.now() - t1;

const starterFile = path.join(MODULES, '05__Data__Dictionaries', 'Na__SketchUpNotepad__Dictionary__ArchitecturalTerms__.json');
const starter = JSON.parse(fs.readFileSync(starterFile, 'utf8').replace(/^﻿/, ''));
Spell.onUserDictionary({
    ok : true, file : '', error : '', appGroupKey : 'AddedInTheApp', groups : [],
    starter : { ok : true, groups : starter.Na__SketchUpNotepad__ArchitecturalTerms__Groups.map(g => ({ key : g.Group__Key, title : g.Group__Title, words : g.Group__Words })) }
});

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | Measure
// -----------------------------------------------------------------------------

function measure(check, suggest) {
    const goodFlagged = GOOD.filter(w => !check(w));
    const badAccepted = BAD.filter(w => check(w));
    const firsts = {};
    let worst = 0, total = 0;
    for (const w of BAD) {
        const t = Date.now();
        const list = check(w) ? [] : suggest(w);
        const dt = Date.now() - t;
        worst = Math.max(worst, dt); total += dt;
        firsts[w] = list.slice(0, 3);
    }
    return { goodFlagged, badAccepted, firsts, worst, total };
}

const A = measure(w => raw.correct(w), w => raw.suggest(w));
const B = measure(w => Spell.check(w), w => Spell.suggest(w));

const pad = (s, n) => String(s).padEnd(n);
console.log(`113-word benchmark (${GOOD.length} good, ${BAD.length} bad), Node ${process.versions.node}\n`);
console.log(`A  nspell 2.1.5 + Pinto, vendored files alone: load ${loadA} ms, heap +${heapA} MB, suggest worst ${A.worst} ms / total ${A.total} ms`);
console.log(`   good flagged : ${A.goodFlagged.join(', ') || '(none)'}`);
console.log(`   bad accepted : ${A.badAccepted.join(', ') || '(none)'}`);
console.log(`B  the notepad's spellcheck (+ starter list, re-ranked): build ${buildB} ms, suggest worst ${B.worst} ms / total ${B.total} ms`);
console.log(`   good flagged : ${B.goodFlagged.join(', ') || '(none)'}`);
console.log(`   bad accepted : ${B.badAccepted.join(', ') || '(none)'}\n`);
console.log(`${pad('typed', 14)}${pad('A: nspell alone', 40)}B: the notepad`);
for (const w of BAD) console.log(`${pad(w, 14)}${pad(A.firsts[w].join(', ') || '(accepted)', 40)}${B.firsts[w].join(', ') || '(accepted)'}`);

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | The Baseline
// -----------------------------------------------------------------------------

const problems = [];
if (B.goodFlagged.length) problems.push(`good words flagged: ${B.goodFlagged.join(', ')}`);
const wrongAccepted = B.badAccepted.filter(w => !ACCEPTED_BAD_ALLOWED.includes(w));
if (wrongAccepted.length) problems.push(`bad words accepted: ${wrongAccepted.join(', ')}`);
for (const [w, allowed] of Object.entries(EXPECTED_FIRST)) {
    if (!allowed.includes(B.firsts[w][0])) problems.push(`${w}: first suggestion ${B.firsts[w][0] || '(none)'}, expected ${allowed.join(' or ')}`);
}
if (B.worst >= WORST_SUGGEST_MS) problems.push(`worst suggestion ${B.worst} ms (limit ${WORST_SUGGEST_MS} ms)`);

console.log(problems.length ? `\nBASELINE NOT MET:\n- ${problems.join('\n- ')}` : '\nBaseline met: no good word flagged, only "gray" accepted, every first suggestion right.');
process.exit(problems.length ? 1 : 0);

// =============================================================================
// END OF FILE
// =============================================================================
