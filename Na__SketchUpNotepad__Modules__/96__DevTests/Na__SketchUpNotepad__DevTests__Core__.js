// =============================================================================
// NA SKETCHUP NOTEPAD - DEV TESTS - CORE PAGE RUNNER (NODE)
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__DevTests__Core__.js
// AUTHOR     : Noble Architecture
// PURPOSE    : Opens the notepad page in headless Edge with the stub bridge
//              and CORE's self test, then prints every check and exits 1 on
//              any failure
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - Run: node Na__SketchUpNotepad__DevTests__Core__.js
// - READ ONLY: the page runs on the stub bridge (?devtest=1&selftest=core),
//   writes nothing to disk and never touches the clipboard. Edge gets a fresh
//   profile folder in %TEMP%, removed afterwards.
// - The checks themselves live in Na__SketchUpNotepad__DevTests__SelfTest__Core__.js.
//
// =============================================================================

'use strict';

const fs            = require('fs');
const os            = require('os');
const path          = require('path');
const url           = require('url');
const child_process = require('child_process');

const Na__Runner__EDGE_PATHS = [
    'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
    'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe'
];

function Na__Runner__Main() {
    const edge = Na__Runner__EDGE_PATHS.find(function (p) { return fs.existsSync(p); });
    if (!edge) { console.log('UNVERIFIABLE: Microsoft Edge not found'); process.exit(2); }

    const page    = path.join(__dirname, '..', 'Na__SketchUpNotepad__UiLayout__.html');
    const address = url.pathToFileURL(page).href + '?devtest=1&selftest=core';
    const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'na_notepad_core_'));
    let dom = '';
    try {
        dom = child_process.execFileSync(edge, ['--headless=new', '--disable-gpu', '--no-first-run', '--user-data-dir=' + profile,
            '--window-size=625,900', '--virtual-time-budget=15000', '--dump-dom', address], { encoding : 'utf8', timeout : 120000, stdio : ['ignore', 'pipe', 'ignore'] });
    } finally {
        try { fs.rmSync(profile, { recursive : true, force : true }); } catch (error) { /* Edge may still hold a lock: %TEMP% cleans it */ }
    }

    const found = /<pre id="Na__DevTests__Results"[^>]*>([\s\S]*?)<\/pre>/.exec(dom);
    if (!found) { console.log('FAIL the page never reported its self test'); process.exit(1); }
    const text    = found[1].replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&#39;/g, "'").replace(/&amp;/g, '&');
    const results = JSON.parse(text);
    results.results.forEach(function (r) { console.log((r.ok ? 'PASS ' : 'FAIL ') + r.name + (r.ok || !r.detail ? '' : '  :: ' + r.detail)); });
    console.log(results.passed + ' passed, ' + results.failed + ' failed');
    process.exit(results.failed ? 1 : 0);
}

Na__Runner__Main();

// =============================================================================
// END OF FILE
// =============================================================================
