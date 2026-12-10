// -----------------------------------------------------------------------------
// NA SKETCHUP NOTEPAD | VERSION LOCK | BUILD THE CLASSIC-SCRIPT BUNDLES
// -----------------------------------------------------------------------------
//
// FILE       : Na__VersionLock__BuildIife__.js
// AUTHOR     : Adam Noble / Noble Architecture (written by the SPELL WORKER, 10-Dec-2026)
// PURPOSE    : Turns the vendored, unmodified upstream files into the two files the
//              Notepad's page loads with a plain <script src> from file://, where
//              ES modules, require(), fetch() of local files and Web Workers do not work:
//                1. nspell-2.1.5.iife.js   nspell 2.1.5 + is-buffer 2.0.5, CommonJS wrapped
//                   in one IIFE, every module's source byte for byte as published.
//                2. ..\02__Vendor__EnGbPinto__v2026.09.01\en_GB.wrapped.js
//                   en_GB.aff and en_GB.dic as two JSON string literals.
// RUN        : node Na__VersionLock__BuildIife__.js        (from any folder; paths follow this file)
//              node Na__VersionLock__BuildIife__.js <dictionary folder>   (wraps that folder's en_GB.aff and
//              en_GB.dic into its own en_GB.wrapped.js: how a spelling variant is swapped in)
// CHECK      : the SHA-256 of both outputs is printed; it must match the README's table.
//
// No bundler is downloaded or run: the wrapper below is the whole build, so nothing
// but Node itself executes. Re-running it on the same inputs gives the same bytes.
// -----------------------------------------------------------------------------

'use strict';

const fs     = require('fs');
const path   = require('path');
const crypto = require('crypto');

// -----------------------------------------------------------------------------
// REGION | Paths
// -----------------------------------------------------------------------------

const HERE        = __dirname;                                                       // <-- 01__Vendor__Nspell__v2.1.5
const NSPELL_ROOT = path.join(HERE, '01__Upstream__SourceAsFetched', 'nspell');
const ISBUF_ROOT  = path.join(HERE, '01__Upstream__SourceAsFetched', 'is-buffer');
const OUT_ENGINE  = path.join(HERE, 'nspell-2.1.5.iife.js');
const DICT_DIR    = process.argv[2]                                                   // <-- Another dictionary folder (a spelling variant); default: the -ise one
                  ? path.resolve(process.argv[2])
                  : path.join(HERE, '..', '02__Vendor__EnGbPinto__v2026.09.01');
const OUT_DICT    = path.join(DICT_DIR, 'en_GB.wrapped.js');

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | Helpers
// -----------------------------------------------------------------------------

function sha256(text) {
    return crypto.createHash('sha256').update(text, 'utf8').digest('hex');
}

function listJs(dir, base) {                                                         // <-- Every .js under dir, sorted, as posix paths from base
    const out = [];
    for (const name of fs.readdirSync(dir).sort()) {
        const full = path.join(dir, name);
        if (fs.statSync(full).isDirectory()) out.push(...listJs(full, base));
        else if (name.endsWith('.js')) out.push(path.relative(base, full).split(path.sep).join('/'));
    }
    return out;
}

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | 1. The Engine Bundle
// -----------------------------------------------------------------------------

function buildEngine() {
    const modules = [];
    for (const rel of listJs(path.join(NSPELL_ROOT, 'lib'), NSPELL_ROOT)) {
        modules.push({ id: 'nspell/' + rel, source: fs.readFileSync(path.join(NSPELL_ROOT, rel), 'utf8') });
    }
    modules.push({ id: 'is-buffer/index.js', source: fs.readFileSync(path.join(ISBUF_ROOT, 'index.js'), 'utf8') });

    const table = modules.map(m =>
        `    ${JSON.stringify(m.id)}: function (module, exports, require) {\n${m.source}\n    }`).join(',\n');

    const text =
`/* nspell 2.1.5 (MIT, (c) 2016 Titus Wormer) with is-buffer 2.0.5 (MIT, (c) Feross Aboukhadijeh).
 * Every module below is the published source, unmodified, wrapped by Na__VersionLock__BuildIife__.js
 * so it runs as a classic script. Licences: 01__Upstream__SourceAsFetched/nspell/license, 01__Upstream__SourceAsFetched/is-buffer/LICENSE.
 * Exposes window.Na__Notepad.Vendor.NSpell (the nspell constructor). */
(function (root) {
    'use strict';
    var MODULES = {
${table}
    };
    var CACHE = {};
    function dirOf(id) { return id.slice(0, id.lastIndexOf('/') + 1); }
    function resolve(fromId, request) {
        if (request === 'is-buffer') return 'is-buffer/index.js';
        var parts = (dirOf(fromId) + request).split('/'), out = [];
        for (var i = 0; i < parts.length; i++) {
            if (parts[i] === '.' || parts[i] === '') continue;
            if (parts[i] === '..') out.pop(); else out.push(parts[i]);
        }
        var id = out.join('/');
        if (!MODULES[id] && MODULES[id + '.js']) id = id + '.js';
        if (!MODULES[id]) throw new Error('nspell bundle: no module ' + request + ' from ' + fromId);
        return id;
    }
    function load(id) {
        if (CACHE[id]) return CACHE[id].exports;
        var module = { exports: {} };
        CACHE[id] = module;
        MODULES[id].call(module.exports, module, module.exports, function (request) { return load(resolve(id, request)); });
        return module.exports;
    }
    root.Na__Notepad        = root.Na__Notepad || {};
    root.Na__Notepad.Vendor = root.Na__Notepad.Vendor || {};
    root.Na__Notepad.Vendor.NSpell = load('nspell/lib/index.js');
})(typeof window !== 'undefined' ? window : globalThis);
`;
    fs.writeFileSync(OUT_ENGINE, text, 'utf8');
    return { file: OUT_ENGINE, modules: modules.length, bytes: Buffer.byteLength(text), sha256: sha256(text) };
}

// endregion -------------------------------------------------------------------

// -----------------------------------------------------------------------------
// REGION | 2. The Dictionary Wrapper
// -----------------------------------------------------------------------------

function buildDictionary() {
    const aff  = fs.readFileSync(path.join(DICT_DIR, 'en_GB.aff'), 'utf8');               // <-- Read as published, byte order mark included
    const dic  = fs.readFileSync(path.join(DICT_DIR, 'en_GB.dic'), 'utf8');
    const text =
`/* Marco A. G. Pinto's British English (-ise) Hunspell dictionary, release 2026.09.01 (v4.0.9),
 * LGPL-3.0 (LICENSE and README_en_GB_ZA_US_CA_AU.txt in this folder). en_GB.aff and en_GB.dic,
 * unmodified, as two JSON string literals, written by ../01__Vendor__Nspell__v2.1.5/Na__VersionLock__BuildIife__.js
 * so a file:// page can load them with <script src>. Exposes window.Na__Notepad.Vendor.EnGb = { aff, dic }. */
(function (root) {
    root.Na__Notepad        = root.Na__Notepad || {};
    root.Na__Notepad.Vendor = root.Na__Notepad.Vendor || {};
    root.Na__Notepad.Vendor.EnGb = {
        source : 'marcoagpinto/aoo-mozilla-en-dict 2026.09.01 en_GB (-ise)',
        aff    : ${JSON.stringify(aff)},
        dic    : ${JSON.stringify(dic)}
    };
})(typeof window !== 'undefined' ? window : globalThis);
`;
    fs.writeFileSync(OUT_DICT, text, 'utf8');
    return { file: OUT_DICT, bytes: Buffer.byteLength(text), sha256: sha256(text),
             affSha256: sha256(aff), dicSha256: sha256(dic) };
}

// endregion -------------------------------------------------------------------

const engine = buildEngine();
const dict   = buildDictionary();
console.log(`engine     ${path.basename(engine.file)}  ${engine.modules} modules  ${engine.bytes} bytes  sha256 ${engine.sha256}`);
console.log(`dictionary ${path.basename(dict.file)}  ${dict.bytes} bytes  sha256 ${dict.sha256}`);
console.log(`  from en_GB.aff sha256 ${dict.affSha256}`);
console.log(`  from en_GB.dic sha256 ${dict.dicSha256}`);
