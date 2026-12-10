"""VALIDATOR gates for the Component Editor Tools gallery upgrade (contract section 6). Standard library only.

    python <this file>                 V1 to V4
    python <this file> v1 [--final]    one gate (v1 v2 v3 v4); --final makes a missing id a FAIL
    python <this file> v5              page boot in headless Edge
    python <this file> v6              the module's own test suites

Read only towards everything it checks. Scratch and logs go to %TEMP%\\na_cegate\\.
Exit code 1 when any line is FAIL (UNVERIFIABLE counts as FAIL).
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

sys.dont_write_bytecode = True

MOD = Path(__file__).resolve().parent.parent
PLUGINS = MOD.parents[2]
REPORTS = MOD / '95__DevReports'
UI = MOD / '05__UserInterface'
ICONS = MOD / 'UiIcons__DialogIcons'
CARDS = MOD / 'UiIcons__GalleryCards'
CONTRACT = REPORTS / 'Na__ComponentEditorTools__AgentContract__.md'
BOARD = REPORTS / 'Na__ComponentEditorTools__ManagerBoard__.md'
SKILLS = Path(r'D:\08__Cloud__Repo__AgentSkills__Private')
SU_SKILL = SKILLS / '15-sketchup-ruby-plugin-development-expert' / 'sketchup-ruby-plugin-development-expert' / 'scripts'
SERIES20 = SKILLS / '09-vector-graphic-artist' / '10__SvgFiles__Converted' / '20__Outputs__New__OutputsAfter__20-Series'
MCP_RUNNER = PLUGINS / 'Na__SketchUpMcp__Modules__' / '40__Tests__Validation' / 'Na__SketchUpMcp__Tests__RunRubyChecks__.py'
BASE_COMMIT = '63b03a3c'          # the Plugins repo HEAD before the job
SCRATCH = Path(tempfile.gettempdir()) / 'na_cegate'
INK = '#172b3a'
SVG_NS = '{http://www.w3.org/2000/svg}'

FAILS = []


def line(gate, status, item, why=''):
    print('%-3s %-4s %s%s' % (gate, status, item, (' : ' + why) if why else ''))
    if status == 'FAIL':
        FAILS.append((gate, item, why))


def run(cmd, cwd=None, env=None, timeout=300):
    try:
        p = subprocess.run([str(c) for c in cmd], cwd=cwd, env=env, timeout=timeout,
                           capture_output=True, text=True, encoding='utf-8', errors='replace')
        return p.returncode, (p.stdout or '') + (p.stderr or '')
    except subprocess.TimeoutExpired:
        return 124, 'timed out after %ss' % timeout


# ---------------------------------------------------------------- id lists (read from the contract)

def contract_ids():
    text = CONTRACT.read_text(encoding='utf-8')
    s3 = text[text.index('## 3. Button Icons'):text.index('## 4. Landing Card')]
    s4 = text[text.index('## 4. Landing Card'):text.index('## 5. How the Page')]
    icons = re.findall(r'^\|\s*\d+\s*\|\s*`(\w+)`', s3, re.M)
    cards = []
    for row in re.findall(r'^\|\s*\d\. [^|]*\|(.*)\|\s*$', s4, re.M):
        cards += re.findall(r'`(\w+)`', row)
    # additions ruled on the board: a line such as "NEW ICON ID: `Name`" is picked up by hand
    return icons, cards


# ---------------------------------------------------------------- V1 icons

ICON_ROOT = {'width': '1024', 'height': '1024', 'viewBox': '0 0 1024 1024', 'fill': 'none', 'stroke': INK,
             'stroke-width': '80', 'stroke-linecap': 'round', 'stroke-linejoin': 'round'}
ICON_ELEMENTS = {'path', 'line', 'polyline', 'circle', 'rect', 'ellipse'}


def check_icon(path, ids):
    problems = []
    m = re.fullmatch(r'Icon__ComponentEditor__(\w+?)__\.svg', path.name)
    if not m:
        return ['file name is not Icon__ComponentEditor__<Id>__.svg']
    if m.group(1) not in ids:
        problems.append('Id %s is not in contract section 3' % m.group(1))
    raw = path.read_bytes().decode('utf-8-sig', errors='replace')
    if '<?xml' in raw:
        problems.append('has an XML prolog')
    if '<!--' in raw:
        problems.append('has a comment')
    if '<!DOCTYPE' in raw:
        problems.append('has a DOCTYPE')
    try:
        root = ET.fromstring(path.read_bytes())
    except ET.ParseError as e:
        return problems + ['does not parse as XML: %s' % e]
    if root.tag != SVG_NS + 'svg':
        problems.append('root is not <svg> in the SVG namespace')
    for k, v in ICON_ROOT.items():
        if root.attrib.get(k) != v:
            problems.append('root %s is %r, should be %r' % (k, root.attrib.get(k), v))
    extra = sorted(set(root.attrib) - set(ICON_ROOT))
    if extra:
        problems.append('extra root attributes %s' % extra)
    children = list(root.iter())[1:]
    if not children:
        problems.append('draws nothing')
    for el in children:
        tag = el.tag.replace(SVG_NS, '')
        if tag not in ICON_ELEMENTS:
            problems.append('element <%s> is not allowed' % tag)
        for k, v in el.attrib.items():
            name = k.split('}')[-1]
            if name in ('id', 'class', 'style', 'href', 'mask', 'clip-path', 'filter'):
                problems.append('attribute %s on <%s>' % (name, tag))
            if name in ('fill', 'stroke') and v not in ('none', INK):
                problems.append('%s="%s" on <%s> (ink must be %s)' % (name, v, tag, INK))
            if name in ('color', 'stop-color', 'opacity', 'fill-opacity', 'stroke-opacity') and name in ('color', 'stop-color'):
                problems.append('attribute %s on <%s>' % (name, tag))
        if (el.text or '').strip():
            problems.append('text inside <%s>' % tag)
    return sorted(set(problems))


def gate_v1(final=False):
    ids, _ = contract_ids()
    if len(ids) != 48:
        line('V1', 'FAIL', 'contract', 'read %d icon ids, expected 48 (gate cannot be trusted)' % len(ids))
    if not ICONS.is_dir():
        line('V1', 'FAIL' if final else 'WAIT', 'folder %s not there yet' % ICONS.name)
    files = sorted(ICONS.glob('*')) if ICONS.is_dir() else []
    have = set()
    for f in files:
        if f.is_dir():
            continue
        if f.suffix.lower() != '.svg':
            line('V1', 'WARN', f.name, 'not an SVG in the icon folder')
            continue
        p = check_icon(f, ids)
        m = re.fullmatch(r'Icon__ComponentEditor__(\w+?)__\.svg', f.name)
        if m:
            have.add(m.group(1))
        line('V1', 'FAIL' if p else 'PASS', f.name, '; '.join(p))
    missing = [i for i in ids if i not in have]
    if missing:
        line('V1', 'FAIL' if final else 'WAIT', '%d of %d icons not yet delivered' % (len(missing), len(ids)),
             ', '.join(missing))


# ---------------------------------------------------------------- V2 cards

def check_card(path, ids):
    problems, warns = [], []
    m = re.fullmatch(r'Card__(?!ComponentEditor__)(\w+?)__\.svg', path.name)
    if not m:
        return ['file name is not Card__<Id>__.svg'], warns
    if m.group(1) not in ids:
        problems.append('Id %s is not in contract section 4' % m.group(1))
    data = path.read_bytes()
    if len(data) > 16 * 1024:
        problems.append('%d bytes, over 16 KB' % len(data))
    elif len(data) > 8 * 1024:
        warns.append('%d bytes, over 8 KB' % len(data))
    try:
        root = ET.fromstring(data)
    except ET.ParseError as e:
        return problems + ['does not parse as XML: %s' % e], warns
    if root.tag != SVG_NS + 'svg':
        problems.append('root is not <svg> in the SVG namespace')
    for k in ('viewBox', 'width', 'height'):
        want = '0 0 1024 1024' if k == 'viewBox' else '1024'
        if root.attrib.get(k) != want:
            problems.append('%s is %r, should be %r' % (k, root.attrib.get(k), want))
    for el in root.iter():
        tag = el.tag.split('}')[-1]
        if tag in ('text', 'image', 'script', 'foreignObject'):
            problems.append('element <%s>' % tag)
        for k, v in el.attrib.items():
            if k.split('}')[-1] == 'href' and not v.startswith('#'):
                problems.append('external href %s' % v[:60])
    raw = data.decode('utf-8', errors='replace')
    if re.search(r'url\(\s*["\']?(?!#)', raw) or '@import' in raw:
        problems.append('external url() or @import')
    colours = sorted(set(c.lower() for c in re.findall(r'#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3}\b(?![0-9a-zA-Z_-])', raw)))
    other = [c for c in colours if c not in (INK, '#ffffff', '#fff')]
    if other:
        warns.append('colours besides ink and white: %s' % ', '.join(other))
    if INK not in colours:
        problems.append('the house ink %s is not used' % INK)
    return sorted(set(problems)), warns


def gate_v2(final=False):
    _, ids = contract_ids()
    if len(ids) != 53:
        line('V2', 'FAIL', 'contract', 'read %d card ids, expected 53 (gate cannot be trusted)' % len(ids))
    if not CARDS.is_dir():
        line('V2', 'FAIL' if final else 'WAIT', 'folder %s not there yet' % CARDS.name)
    files = sorted(CARDS.glob('*')) if CARDS.is_dir() else []
    have = set()
    for f in files:
        if f.is_dir():
            continue
        if f.suffix.lower() != '.svg':
            line('V2', 'WARN', f.name, 'not an SVG in the card folder')
            continue
        p, w = check_card(f, ids)
        m = re.fullmatch(r'Card__(?!ComponentEditor__)(\w+?)__\.svg', f.name)
        if m:
            have.add(m.group(1))
        line('V2', 'FAIL' if p else 'PASS', f.name, '; '.join(p + (['warn: ' + x for x in w])))
    missing = [i for i in ids if i not in have]
    if missing:
        line('V2', 'FAIL' if final else 'WAIT', '%d of %d cards not yet delivered' % (len(missing), len(ids)),
             ', '.join(missing))


# ---------------------------------------------------------------- path length (Windows: 259 characters)

def gate_paths():
    files = [f for f in UI.rglob('*') if f.suffix.lower() in ('.html', '.js', '.css')]
    files += list(CARDS.glob('*.svg')) + list(ICONS.glob('*.svg'))
    html = (UI / 'Na__ComponentEditorTools__UiLayout__.html').read_text(encoding='utf-8')
    for ref in re.findall(r'(?:src|href)="([^"#:]+\.\w+)"', html):
        files.append(Path(os.path.normpath(UI / ref)))
    long = sorted({str(f) for f in files if len(str(f)) > 259}, key=len)
    for f in long:
        line('V2', 'FAIL', 'path of %d characters' % len(f), Path(f).name)
    longest = max(files, key=lambda f: len(str(f)))
    line('V2', 'INFO' if long else 'PASS', 'path length: %d files checked, longest %d (%s)' %
         (len(set(files)), len(str(longest)), longest.name))


# ---------------------------------------------------------------- V3 20-Series copies

def gate_v3():
    copies = {}
    if SERIES20.is_dir():
        for f in (x for d in SERIES20.glob('*ComponentEditorTools*') for x in d.rglob('*.svg')):
            copies.setdefault(f.name, []).append(f)
    else:
        line('V3', 'FAIL', str(SERIES20), 'UNVERIFIABLE: 20-Series folder not found')
        return
    total = ok = 0
    for folder in (ICONS, CARDS):
        for f in sorted(folder.glob('*.svg')) if folder.is_dir() else []:
            total += 1
            found = copies.get(f.name, [])
            if not found:
                line('V3', 'FAIL', f.name, 'no 20-Series copy')
            elif not any(c.read_bytes() == f.read_bytes() for c in found):
                line('V3', 'FAIL', f.name, '20-Series copy differs: %s' % found[0].parent.name)
            else:
                ok += 1
                stale = [c.parent.name for c in found if c.read_bytes() != f.read_bytes()]
                if stale:
                    line('V3', 'WARN', f.name, 'also an older differing copy in %s' % ', '.join(stale))
    line('V3', 'PASS' if ok == total else 'INFO', '%d of %d SVGs byte-identical to a 20-Series copy' % (ok, total))


# ---------------------------------------------------------------- V4 code

def changed_rb():
    code, out = run(['git', '-C', PLUGINS, 'diff', '--name-only', BASE_COMMIT, '--', MOD.relative_to(PLUGINS).as_posix()])
    code2, new = run(['git', '-C', PLUGINS, 'ls-files', '--others', '--exclude-standard', '--', MOD.relative_to(PLUGINS).as_posix()])
    if code or code2:
        return None
    names = [n for n in (out + new).splitlines() if n.endswith('.rb')]
    return sorted(set(PLUGINS / n for n in names if (PLUGINS / n).exists()))


def lint(target):
    code, out = run([sys.executable, SU_SKILL / 'su_lint.py', target, '--no-info'])
    return code, out.strip()


def gate_v4():
    SCRATCH.mkdir(exist_ok=True)
    node = shutil.which('node')
    js = sorted(UI.rglob('*.js'))
    if not node:
        line('V4', 'FAIL', 'node', 'UNVERIFIABLE: node not found')
    for f in js if node else []:
        code, out = run([node, '--check', f])
        line('V4', 'FAIL' if code else 'PASS', 'node --check ' + f.name, ' '.join(out.split())[:300] if code else '')

    changed = changed_rb()
    if changed is None:
        line('V4', 'FAIL', 'git diff', 'UNVERIFIABLE: cannot list changed .rb files')
        changed = []
    log = SCRATCH / ('syntax_%d.log' % os.getpid())
    code, out = run([sys.executable, SU_SKILL / 'su_ruby.py', 'syntax', MOD, '--log', log])
    line('V4', 'FAIL' if code else 'PASS', 'su_ruby.py syntax (whole module)', ' '.join(out.split())[-300:])
    if not changed:
        line('V4', 'INFO', 'no .rb file changed since %s' % BASE_COMMIT)
        code, out = lint(MOD)
        print(out)
        line('V4', 'INFO', 'su_lint.py whole module, exit %d (output above)' % code)
    for f in changed:
        code, out = lint(f)
        rel = f.relative_to(PLUGINS).as_posix()
        c, old = run(['git', '-C', PLUGINS, 'show', '%s:%s' % (BASE_COMMIT, rel)])
        was = 'new file'
        if c == 0:
            tmp = SCRATCH / 'base' / f.name
            tmp.parent.mkdir(exist_ok=True)
            tmp.write_text(old, encoding='utf-8', newline='')
            was = 'same file before the job: lint exit %d' % lint(tmp)[0]
        line('V4', 'FAIL' if code else 'PASS', 'su_lint.py ' + f.name,
             (' '.join(out.split())[:400] + ' [' + was + ']') if code else '')

    # data-na-icon ids used by the page
    ids, _ = contract_ids()
    used = {}
    for f in list(UI.rglob('*.html')) + js + sorted(MOD.rglob('*.rb')):
        text = f.read_text(encoding='utf-8', errors='replace')
        for pattern in (r'data-na-icon\s*=\s*\\?["\']([A-Za-z0-9_]+)\\?["\']',
                        r'setAttribute\(\s*["\']data-na-icon["\']\s*,\s*["\']([A-Za-z0-9_]+)["\']',
                        r'dataset\.naIcon\s*=\s*["\']([A-Za-z0-9_]+)["\']'):
            for i in re.findall(pattern, text):
                used.setdefault(i, f.name)
    if not used:
        line('V4', 'INFO', 'no literal data-na-icon id in the page yet')
        return
    board = BOARD.read_text(encoding='utf-8') if BOARD.exists() else ''
    pending = set()
    for row in board.splitlines():
        if 'pending' in row.lower():
            pending.update(re.findall(r'\w+', row))
    bad = 0
    for i, where in sorted(used.items()):
        if (ICONS / ('Icon__ComponentEditor__%s__.svg' % i)).exists():
            continue
        if i in pending:
            line('V4', 'WAIT', 'data-na-icon %s' % i, 'listed as pending on the board')
        else:
            bad += 1
            line('V4', 'FAIL', 'data-na-icon %s (%s)' % (i, where),
                 'no icon file and not listed as pending on the board' + ('' if i in ids else '; not a contract id'))
    line('V4', 'INFO', '%d literal data-na-icon ids used, %d unaccounted for' % (len(used), bad))


# ---------------------------------------------------------------- headless Edge

EDGE = Path(r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe')


def edge(url, extra, timeout=120):
    profile = SCRATCH / ('edge_%d' % os.getpid())
    return run([EDGE, '--headless=new', '--disable-gpu', '--no-first-run', '--allow-file-access-from-files',
                '--user-data-dir=%s' % profile] + extra + [url], timeout=timeout)


def ui_suite_in_edge(test_path):
    """jsdom is not installed, so run the suite's own source in a real browser DOM with a small require() shim."""
    layout = (UI / 'Na__ComponentEditorTools__UiLayout__.html').read_text(encoding='utf-8')
    layout = re.sub(r'<script\b.*?</script>', '', layout, flags=re.S | re.I)
    files = {f.name: f.read_text(encoding='utf-8') for f in UI.glob('*') if f.suffix in ('.js', '.html')}
    source = test_path.read_text(encoding='utf-8')
    shim = """
    var NA_FILES = %s;
    var NA_OUT = [];
    function na_say(t) { var p = document.getElementById('na-gate-result');
        if (!p) { p = document.createElement('pre'); p.id = 'na-gate-result'; document.documentElement.appendChild(p); }
        p.textContent += t + '\\n'; }
    window.onerror = function (m) { na_say('NA-ERROR ' + m); };
    function na_same(a, b) { return JSON.stringify(a) === JSON.stringify(b); }
    var na_assert = {
        equal: function (a, b, m) { if (a !== b) throw new Error('equal ' + a + ' != ' + b + ' ' + (m || '') + ' ' + new Error().stack); },
        deepEqual: function (a, b, m) { var s = function (o) { return o && typeof o === 'object' && !Array.isArray(o) ?
            Object.keys(o).sort().reduce(function (r, k) { r[k] = s(o[k]); return r; }, {}) : o; };
            if (!na_same(s(a), s(b))) throw new Error('deepEqual ' + JSON.stringify(a) + ' != ' + JSON.stringify(b)); },
        match: function (a, r) { if (!r.test(a)) throw new Error('match ' + a + ' ' + r); },
        ok: function (a, m) { if (!a) throw new Error('ok ' + (m || '')); }
    };
    na_assert.strictEqual = na_assert.equal;
    var process = { env: {}, exitCode: 0 };
    var __dirname = '.';
    window.close = function () {};
    function require(name) {
        if (name === 'node:fs' || name === 'fs') return { readFileSync: function (p) { return NA_FILES[String(p).split('/').pop()]; } };
        if (name === 'node:path' || name === 'path') { var j = function () { return Array.prototype.join.call(arguments, '/'); };
            return { resolve: j, join: j }; }
        if (name.indexOf('assert') >= 0) return na_assert;
        return { JSDOM: function () { this.window = window; } };
    }
    var na_console = { log: function (t) { na_say('NA-LOG ' + t); }, error: function (e) { na_say('NA-ERROR ' + (e && e.stack || e)); } };
    """ % json.dumps(files).replace('</', '<\\/')
    body = '(function (console) {\n%s\n})(na_console);' % source.replace('</', '<\\/')
    page = SCRATCH / 'ui_suite.html'
    page.write_text(layout.replace('</body>', '<script>%s</script><script>%s</script></body>' % (shim, body)),
                    encoding='utf-8')
    code, out = edge(page.as_uri(), ['--virtual-time-budget=5000', '--dump-dom'])
    m = re.search(r'<pre id="na-gate-result">(.*?)</pre>', out, re.S)
    if not m:
        return False, 'UNVERIFIABLE: no result from headless Edge (exit %d)' % code
    result = ' '.join(m.group(1).split())[:400]
    return ('NA-ERROR' not in result and 'passed' in result), result


# ---------------------------------------------------------------- V5 page boot

SHOTS = Path(r'C:\t\cegate')
LIB_CACHE = Path(tempfile.gettempdir()) / 'Na__ComponentEditorTools__LibraryCache' / 'Na__ComponentEditorTools__LibraryCache__.json'

# Loaded before the page's own scripts: records every error and stands in for Ruby. It only ANSWERS what the page
# asks for, so a callback the page forgets to call shows up as missing data.
V5_STUB = r"""
window.__err = []; window.__res = []; window.__calls = [];
window.addEventListener('error', function (e) {
    var t = e.target;
    if (t && t !== window && (t.src || t.href)) { window.__res.push(String(t.src || t.href).split('/').pop()); }
    else { window.__err.push(String(e.message) + ' @' + String(e.filename).split('/').pop() + ':' + e.lineno); }
}, true);
window.addEventListener('unhandledrejection', function (e) { window.__err.push('rejection ' + e.reason); });
(function () { var real = console.error; console.error = function () {
    window.__err.push('console.error ' + Array.prototype.join.call(arguments, ' ')); real.apply(console, arguments); }; })();
window.confirm = function () { return true; };
// headless virtual time barely serves animation frames, so run them from a timer
window.requestAnimationFrame = function (f) { return setTimeout(function () { f(performance.now()); }, 16); };
(function () {
    var D = __DATA__;
    function send(name, payload) {
        setTimeout(function () {
            if (typeof window[name] !== 'function') { window.__err.push('page has no receiver ' + name); return; }
            window[name](JSON.parse(JSON.stringify(payload)));
        }, 20);
    }
    function library() { send('Na__ComponentEditorTools__ReceiveGallery', D.gallery);
                         send('Na__ComponentEditorTools__ReceiveIndex', D.index); }
    var answers = {
        na_componenteditortools_get_icons: function () { send('Na__ComponentEditorTools__ReceiveIcons', D.icons); },
        na_componenteditortools_get_taxonomy: function () { send('Na__ComponentEditorTools__ReceiveTaxonomy', D.taxonomy); },
        na_componenteditortools_get_user_config: function () { send('Na__ComponentEditorTools__ReceiveUserConfig', D.config); },
        na_componenteditortools_get_gallery: library,
        na_componenteditortools_get_index: library
    };
    window.sketchup = new Proxy({}, { get: function (t, name) {
        return function (arg) { window.__calls.push([String(name), arg === undefined ? '' : String(arg)]);
            if (answers[name]) answers[name](arg); };
    } });
})();
"""

V5_DRIVER = r"""
(async function () {
    var X = __EXPECT__, SHOT = __SHOT__, out = [];
    function check(name, ok, detail) { out.push({ name: name, ok: !!ok, detail: String(detail === undefined ? '' : detail).slice(0, 600) }); }
    function sleep(ms) { return new Promise(function (r) { setTimeout(r, ms); }); }
    async function until(fn, ms) { for (var i = 0; i < (ms || 8000) / 50; i++) { if (fn()) return true; await sleep(50); } return false; }
    function $(s, r) { return (r || document).querySelector(s); }
    function $$(s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); }
    function click(el) { el.dispatchEvent(new MouseEvent('mousedown', { bubbles: true })); el.click(); }
    function count() { return $('#na-gallery-browse-count').textContent; }
    function n() { var m = /^(\d+)/.exec(count()); return m ? +m[1] : -1; }
    function cards() { return $$('#na-gallery-grid .naComponentEditor__GalleryCard'); }
    function visible(el) { return !!el && el.getClientRects().length > 0; }
    async function home() { click($('#na-gallery-btn-home')); await sleep(120); }
    function sw() { return $('#na-gallery-btn-2d'); }
    function open() { return $('#na-gallery-filter-panel').classList.contains('naCET__Filters--open'); }
    function node(col, label) { return $$('.naCET__FilterNode', $$('.naCET__FilterCol')[col]).filter(function (x) {
        var nm = $(':scope > .naCET__FilterRow .naCET__FilterName', x); return nm && nm.textContent === label; })[0]; }
    function option(nd) { return $(':scope > .naCET__FilterRow .naCET__FilterOption', nd); }
    function expand(nd) { var e = $(':scope > .naCET__FilterRow .naCET__FilterExpand', nd); if (e.getAttribute('aria-expanded') !== 'true') click(e); }
    try {
        await sleep(200);
        click($('.naComponentEditor__TabButton[data-tab-id="gallery"]'));
        var landed = await until(function () { return $$('.naCET__LandCard').length > 0; });
        await sleep(1500);
        if (SHOT) {
            if (SHOT === 'grid') { click($('.naCET__LandHero')); }
            if (SHOT === 'filters') { click($('#na-gallery-btn-filters')); await sleep(600);
                var f = node(0, 'Fixtures by Room'); if (f) { expand(f); await sleep(400); click(option(node(0, 'Bathroom Fixtures'))); } }
            if (SHOT === 'settings' || SHOT === 'index') { click($('.naComponentEditor__TabButton[data-tab-id="' + SHOT + '"]')); }
            await sleep(1500);
            return;
        }
        check('landing renders cards', landed, $$('.naCET__LandCard').length + ' cards');
        var asked = window.__calls.map(function (c) { return c[0]; });
        ['get_icons', 'get_gallery', 'get_taxonomy'].forEach(function (a) {
            check('page asks Ruby for ' + a, asked.indexOf('na_componenteditortools_' + a) >= 0); });
        var landing = $('#na-gallery-landing');
        check('All Components is first', landing.firstElementChild && landing.firstElementChild.classList.contains('naCET__LandHero'));
        check('hero count is ' + X.shown + ' (2D hidden)', $('.naCET__LandHeroCount').textContent === X.shown + ' components', $('.naCET__LandHeroCount').textContent);
        var titles = $$('.naCET__LandSectionTitle').map(function (t) { return t.textContent; });
        check('sections in order Building Parts, Fixtures, Furniture, Vale', titles.slice(0, 4).join('|') ===
            'Building Parts|Fixtures by Room|Furniture by Room|Vale Garden Houses', titles.join(' | '));
        check('2D switch is off on opening', sw().getAttribute('aria-checked') === 'false');
        await until(function () { return $$('.naCET__LandArtImg').every(function (i) { return i.complete; }); });
        var imgs = $$('.naCET__LandArtImg');
        var broken = imgs.filter(function (i) { return !i.naturalWidth; }).map(function (i) { return i.src.split('/').pop(); });
        var fell = imgs.filter(function (i) { return i.getAttribute('data-na-fallback'); }).length;
        check('every landing picture loads', !broken.length, imgs.length + ' pictures; broken: ' + broken.join(', '));
        check('no card falls back to Generic for a missing file', !fell, fell + ' fell back');
        check('gallery toolbar has no dropdowns', !$$('.naComponentEditor__GalleryFilters select').filter(visible).length);

        // every landing card opens a grid with the count it promises
        var total = $$('.naCET__LandCard').length, wrong = [];
        for (var i = 0; i < total; i++) {
            var c = $$('.naCET__LandCard')[i];
            var label = $('.naCET__LandName', c).textContent, said = $('.naCET__LandCount', c).textContent;
            click(c); await sleep(60);
            var want = / in 2D/.test(said) ? 0 : parseInt(said, 10);
            if (n() !== want) wrong.push(label + ' says ' + said + ', grid ' + count());
            await home();
        }
        check('every landing card opens its own count (' + total + ' cards)', !wrong.length, wrong.join('; '));
        var sum = $$('.naCET__LandCard').reduce(function (a, c) { var t = $('.naCET__LandCount', c).textContent; return a + (/2D/.test(t) ? 0 : +t); }, 0);
        check('card counts add up to ' + X.shown, sum === X.shown, sum);

        click($('.naCET__LandHero'));
        await until(function () { return cards().length >= X.shown; }, 15000);
        check('All opens the grid with ' + X.shown, n() === X.shown && cards().length === X.shown, count() + '; ' + cards().length + ' drawn');
        var leaked = cards().map(function (c) { return (c.title || '').replace('Click to place: ', ''); })
            .filter(function (t) { return X.names2d.indexOf(t) >= 0; });
        check('no 2D asset in the default grid', !leaked.length && !$$('#na-gallery-grid .naCET__Card2dBadge').length, leaked.slice(0, 5).join(', '));
        click(sw()); await until(function () { return cards().length >= X.all; }, 20000);
        check('2D on shows all ' + X.all, n() === X.all && cards().length === X.all, count() + '; ' + cards().length + ' drawn');
        click(sw()); await sleep(300);
        check('2D off again shows ' + X.shown, n() === X.shown, count());

        // filters panel
        var panel = $('#na-gallery-filter-card');
        var closedH = panel.getBoundingClientRect().height;
        click($('#na-gallery-btn-filters')); await sleep(700);
        var openH = panel.getBoundingClientRect().height;
        check('filters panel opens', open() && openH > 100, 'height ' + closedH + ' closed, ' + openH + ' open');
        var fx = node(0, 'Fixtures by Room'); expand(fx); await sleep(400);
        click(option(node(0, 'Bathroom Fixtures'))); await sleep(300);
        check('Bathroom Fixtures filter gives ' + X.bath, n() === X.bath, count());
        var beside = $('.naCET__FilterCount', option(node(0, 'Bathroom Fixtures'))).textContent;
        check('count beside the option matches', +beside === X.bath, beside);
        check('active filter chips shown', $$('.naCET__Chip').length >= 1, $$('.naCET__ChipText').map(function (x) { return x.textContent; }).join(', '));
        click(sw()); await sleep(300);
        check('Bathroom Fixtures with 2D on gives ' + X.bath2d, n() === X.bath2d, count());
        click(sw()); await sleep(200);
        click($('.naCET__Chip')); await sleep(200);
        check('removing the category chip clears it', n() === X.shown && !$$('.naCET__Chip').length, count());
        if (!open()) { click($('#na-gallery-btn-filters')); await sleep(500); }
        var badFolders = [], tried = 0;
        $$(':scope .naCET__FilterList > .naCET__FilterNode', $$('.naCET__FilterCol')[1]).forEach(function () {});
        var tops = $$(':scope > .naCET__FilterList > .naCET__FilterNode', $$('.naCET__FilterCol')[1]);
        for (var k = 0; k < tops.length; k++) {
            var o = option(tops[k]); click(o); await sleep(60);
            var shownN = n(), besideN = +$('.naCET__FilterCount', o).textContent; tried++;
            if (shownN !== besideN) badFolders.push(o.title + ' beside ' + besideN + ' grid ' + shownN);
            click(o); await sleep(60);
        }
        var topSum = tops.reduce(function (a, t) { return a + +$('.naCET__FilterCount', option(t)).textContent; }, 0);
        check('top folder filters give their stated counts (' + tried + ')', tried > 0 && !badFolders.length, badFolders.join('; '));
        check('top folder counts add up to ' + X.shown, topSum === X.shown, topSum);
        click(option(tops[0])); await sleep(100);
        var clear = $('.naCET__ChipClear'); if (clear) click(clear); await sleep(200);
        check('Clear all returns to ' + X.shown, clear && n() === X.shown, count());
        if (!open()) { click($('#na-gallery-btn-filters')); await sleep(500); }
        document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); await sleep(500);
        check('Escape closes the filters', !open());
        click($('#na-gallery-btn-filters')); await sleep(500);
        click($('#na-gallery-grid')); await sleep(500);
        check('a click outside closes the filters', !open());

        // search, home, People
        await home();
        check('Home shows the landing page', visible($('#na-gallery-landing')) && !visible($('#na-gallery-browse')));
        var box = $('#na-gallery-search'); box.value = 'sofa'; box.dispatchEvent(new Event('input', { bubbles: true })); await sleep(500);
        check('typing in search opens the grid', visible($('#na-gallery-browse')) && n() > 0 && n() < X.shown, count());
        await home();
        check('Home clears the search', box.value === '' && visible($('#na-gallery-landing')));
        var people = $$('.naCET__LandCard').filter(function (c) { return $('.naCET__LandName', c).textContent === 'People'; })[0];
        if (people) { click(people); await sleep(300); }
        var empty = ($('.naCET__GalleryEmpty') || {}).textContent || '';
        check('People (all 2D) offers to show them', /Show 20 2D assets/.test(empty), empty);

        // placing and the context menu
        await home(); click($('.naCET__LandHero')); await sleep(300);
        window.__calls.length = 0;
        click(cards()[0]); await sleep(300);
        var placed = window.__calls.filter(function (c) { return c[0] === 'na_componenteditortools_insert_library_component'; });
        check('clicking a card asks Ruby to place it', placed.length === 1 && /\.skp/.test(placed[0][1]), JSON.stringify(window.__calls).slice(0, 200));
        cards()[0].dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true, clientX: 100, clientY: 200 })); await sleep(200);
        var items = $$('#na-gallery-context-menu .naComponentEditor__ContextMenuItem');
        check('context menu has 5 items, each with an icon', items.length === 5 && items.every(function (m) { return $('svg', m); }), items.length + ' items');
        document.body.click();

        // every tab
        var tabs = $$('.naComponentEditor__TabButton[data-tab-id]');
        for (var t = 0; t < tabs.length; t++) { click(tabs[t]); await sleep(500); }
        click($('.naComponentEditor__TabButton[data-tab-id="index"]')); await sleep(1500);
        check('Index tab fills', $$('tr').length > 20, $$('tr').length + ' rows');
        var nameless = tabs.filter(function (b) { return !(b.textContent.trim() || b.getAttribute('aria-label') || b.title); }).length;
        check('every tab keeps a name', !nameless, tabs.length + ' tabs');

        // icons
        var holders = $$('[data-na-icon]');
        var unpainted = holders.filter(function (h) { return !$('svg', h); }).map(function (h) { return h.getAttribute('data-na-icon'); });
        check('every icon holder has its SVG inline', holders.length > 20 && !unpainted.length,
              holders.length + ' holders; empty: ' + unpainted.filter(function (v, i, a) { return a.indexOf(v) === i; }).join(', '));
        click($('.naComponentEditor__TabButton[data-tab-id="gallery"]')); await sleep(600);
        var act = $('.naComponentEditor__TabButton[data-tab-id="gallery"] svg');
        var ink = act ? getComputedStyle(act).stroke : 'no svg';
        check('active tab icon is recoloured, not navy', act && ink !== 'rgb(23, 43, 58)', ink);
        var tabIcons = tabs.filter(function (b) { var s = $('svg', b); return s && visible(s) && s.getBoundingClientRect().width >= 12; }).length;
        check('every tab shows a visible icon', tabIcons === tabs.length, tabIcons + ' of ' + tabs.length);
        check('no sideways scroll', document.documentElement.scrollWidth <= window.innerWidth + 1,
              document.documentElement.scrollWidth + ' wide in ' + window.innerWidth);
    } catch (e) {
        check('driver ran to the end', false, e.stack || e);
    } finally {
        if (!SHOT) {
            check('no JavaScript errors', !window.__err.length, window.__err.slice(0, 6).join(' || '));
                var gone = window.__res.filter(function (v, i, a) { return a.indexOf(v) === i; });
            check('no failed file loads', !gone.length, gone.length + ' different files: ' + gone.join(', '));
            var pre = document.createElement('pre'); pre.id = 'na-v5'; pre.textContent = btoa(unescape(encodeURIComponent(JSON.stringify(out))));
            document.documentElement.appendChild(pre);
        }
    }
})();
"""


def v5_data():
    cache = json.loads(LIB_CACHE.read_text(encoding='utf-8-sig'))
    entries = list(cache.values())
    icons = {}
    for svg in sorted(ICONS.glob('Icon__ComponentEditor__*.svg')):          # mirrors Ruby's IconSet
        name = re.sub(r'_+$', '', svg.stem.replace('Icon__ComponentEditor__', '', 1))
        text = svg.read_text(encoding='utf-8')
        if name and '<svg' in text:
            icons[name] = text
    data_dir = MOD / '07__UserData'
    load = lambda n: json.loads((data_dir / n).read_text(encoding='utf-8-sig'))
    folders = sorted({e.get('relative_dir') or '' for e in entries})

    # the validator's own reading of "2D": the 2D library set, a __2D folder, or a 2D name segment
    def flat(e):
        dirs = (e.get('relative_dir') or '').split('/')
        stem = re.sub(r'\.skp$', '', e.get('file_name') or '', flags=re.I)
        return (any(d.endswith('2dAssets') or d.endswith('__2D') for d in dirs)
                or any(re.fullmatch(r'(Plan|Elevation|Section)?2D', p, re.I) for p in stem.split('__'))
                or bool(re.search(r'\b2D\b', e.get('type') or '', re.I)))
    two_d = [e for e in entries if flat(e)]
    bath = [e for e in entries if e.get('category') == 'Fixtures' and e.get('type') == 'Bathroom Fixtures']
    expect = {'all': len(entries), 'shown': len(entries) - len(two_d), 'bath': sum(not flat(e) for e in bath),
              'bath2d': len(bath), 'names2d': [e.get('def_name') or e.get('file_name') for e in two_d]}
    data = {'icons': icons, 'taxonomy': load('Na__ComponentEditorTools__CategoryTaxonomy__.json'),
            'config': load('Na__ComponentEditorTools__UserConfig__.json'),
            'gallery': {'ok': True, 'library_path': 'D:/library', 'entries': entries, 'folders': folders, 'message': ''},
            'index': {'ok': True, 'library_path': 'D:/library', 'entries': entries, 'message': ''}}
    return data, expect


def v5_page(data, expect, shot):
    html = (UI / 'Na__ComponentEditorTools__UiLayout__.html').read_text(encoding='utf-8')
    safe = lambda o: json.dumps(o).replace('</', '<\\/')
    html = html.replace('<head>', '<head>\n<base href="%s/">\n<script>%s</script>' %
                        (UI.as_uri(), V5_STUB.replace('__DATA__', safe(data))), 1)
    driver = V5_DRIVER.replace('__EXPECT__', safe(expect)).replace('__SHOT__', safe(shot))
    head, _, tail = html.rpartition('</body>')
    page = SHOTS / ('page_%s.html' % (shot or 'check'))
    page.write_text(head + '<script>' + driver + '</script></body>' + tail, encoding='utf-8')
    return page


def gate_v5():
    import base64
    SCRATCH.mkdir(exist_ok=True)
    SHOTS.mkdir(parents=True, exist_ok=True)
    if not LIB_CACHE.exists() or not EDGE.exists():
        line('V5', 'FAIL', 'page boot', 'UNVERIFIABLE: library cache or Edge not found')
        return
    data, expect = v5_data()
    line('V5', 'INFO', 'library cache: %d entries, %d 2D, %d shown by default' %
         (expect['all'], expect['all'] - expect['shown'], expect['shown']))
    code, out = edge(v5_page(data, expect, '').as_uri(),
                     ['--window-size=980,760', '--virtual-time-budget=600000', '--dump-dom'], timeout=420)
    m = re.search(r'<pre id="na-v5">(.*?)</pre>', out, re.S)
    if not m:
        line('V5', 'FAIL', 'page boot', 'UNVERIFIABLE: the driver returned nothing (edge exit %d)' % code)
    else:
        for r in json.loads(base64.b64decode(m.group(1)).decode('utf-8')):
            line('V5', 'PASS' if r['ok'] else 'FAIL', r['name'], r['detail'])
    for shot, size in (('landing', '980,760'), ('grid', '980,760'), ('filters', '980,760'),
                       ('settings', '980,760'), ('index', '980,760'), ('landing', '760,640')):
        png = SHOTS / ('%s_%s.png' % (shot, size.split(',')[0]))
        edge(v5_page(data, expect, shot).as_uri(),
             ['--window-size=' + size, '--virtual-time-budget=20000', '--screenshot=%s' % png])
        line('V5', 'INFO' if png.exists() else 'WARN', 'screenshot %s' % png)


# ---------------------------------------------------------------- V6 suites

def gate_v6():
    SCRATCH.mkdir(exist_ok=True)
    tests = MOD / 'tests'
    direct = ['syntax.rb.test', 'advanced_unit.rb.test', 'standards_unit.rb.test']
    runner = ['placement_unit.rb.test', 'mcp_operations_unit.rb.test', 'detail_library_unit.rb.test']
    node = shutil.which('node')
    results = []
    for name in direct:
        log = SCRATCH / ('%s_%d.log' % (name, os.getpid()))
        results.append((name, run([sys.executable, SU_SKILL / 'su_ruby.py', 'run', tests / name,
                                   '--modules-root', MOD, '--log', log])))
    for name in runner:
        results.append((name, run([sys.executable, MCP_RUNNER, tests / name])))
    results.append(('placement_bridge.test.js', run([node, tests / 'placement_bridge.test.js'], cwd=MOD)))
    results.append(('standards_ui.test.js', run([node, tests / 'standards_ui.test.js'], cwd=MOD)))
    for name, (code, out) in results:
        (SCRATCH / (name + '.out.txt')).write_text(out, encoding='utf-8')
        keep = [x.strip() for x in out.splitlines() if x.strip() and 'loaded.' not in x and 'TMP_RUBY_PREFIX' not in x]
        tail = ' | '.join(keep[-3:])[:400]
        bad = code != 0 or re.search(r'^\s*(FAIL\b|not ok\b)|\b[1-9]\d* fail', out, re.M | re.I)
        if name == 'standards_ui.test.js' and "Cannot find module 'jsdom'" in out:
            ok, why = ui_suite_in_edge(tests / name)
            line('V6', 'PASS' if ok else 'FAIL', name + ' (in headless Edge, no jsdom on this PC)', why)
            continue
        line('V6', 'FAIL' if bad else 'PASS', name, tail)
    known = set(direct + runner + ['placement_bridge.test.js', 'standards_ui.test.js', 'advanced_integration.rb.test'])
    for f in sorted(tests.glob('*.test*')):
        if f.name not in known:
            line('V6', 'FAIL', f.name, 'UNVERIFIABLE: a new suite this gate does not run yet')
    line('V6', 'INFO', 'advanced_integration.rb.test not run: it needs a live SketchUp process, which this job forbids')


# ----------------------------------------------------------------

def main(argv):
    final = '--final' in argv
    which = [a.lower() for a in argv if not a.startswith('--')] or ['v1', 'v2', 'v3', 'v4']
    for g in which:
        if g == 'v1':
            gate_v1(final)
        elif g == 'v2':
            gate_v2(final)
            gate_paths()
        elif g == 'paths':
            gate_paths()
        elif g == 'v3':
            gate_v3()
        elif g == 'v4':
            gate_v4()
        elif g == 'v5':
            gate_v5()
        elif g == 'v6':
            gate_v6()
    print('--- %d FAIL' % len(FAILS))
    return 1 if FAILS else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
