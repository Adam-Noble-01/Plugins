"""
NA IMAGE VIEWER - VALIDATOR GATE (0.9.56)
AUTHOR  : VALIDATOR__ImageViewerMarkup__QualityControl
CREATED : 11-Dec-2026

Static and page checks V1, V2, V3 and V6 against a baseline snapshot.
READ-ONLY towards the plugin: it copies the module to a temporary folder and
prints. The suites (V4) are run separately, after reading them (V5).

USE: python <this file> --base <folder holding IC/ and notepad.sha256 and
     modules_other.sha256> [--only V1,V2,V3,V6]
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.dont_write_bytecode = True

IC = Path(__file__).resolve().parent.parent
MODULES = IC.parent.parent
PLUGINS = MODULES.parent
NOTEPAD = PLUGINS / 'Na__SketchUpNotepad__Modules__'
SKILL = Path(r'D:\08__Cloud__Repo__AgentSkills__Private\15-sketchup-ruby-plugin-development-expert'
             r'\sketchup-ruby-plugin-development-expert\scripts')
PLAYWRIGHT = Path(sys.executable).parent / 'Lib' / 'site-packages' / 'playwright' / 'driver' / 'package'
EDGE = r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
SKIP = ('tests/out/', '95__DevReports/')


def out(check, ok, text):
    print(f"{'PASS' if ok else 'FAIL'}  {check}  {text}")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def files(root):
    for p in sorted(root.rglob('*')):
        rel = p.relative_to(root).as_posix()
        if p.is_file() and not rel.startswith(SKIP):
            yield rel, p


def changes(base):
    old = {rel: sha(p) for rel, p in files(base / 'IC')}
    new = {rel: sha(p) for rel, p in files(IC)}
    added = sorted(set(new) - set(old))
    removed = sorted(set(old) - set(new))
    changed = sorted(r for r in set(new) & set(old) if new[r] != old[r])
    return added, changed, removed


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', errors='replace', **kw)


def v1(base):
    added, changed, removed = changes(base)
    print('ADDED  :', added)
    print('CHANGED:', changed)
    print('REMOVED:', removed)
    out('V1 removed', not removed, f'{len(removed)} baseline files removed')
    bad = []
    for rel in added:
        name = rel.split('/')[-1]
        if rel.startswith('tests/'):
            continue
        if rel.startswith('UiIcons__'):
            if not re.fullmatch(r'Icon__ImageViewer__\w+__\.svg', name):
                bad.append(rel)
        elif not re.fullmatch(r'Na__Noble3dModellingTools__ImageCarousel__\w+__\.(rb|js|css|html|json)', name):
            bad.append(rel)
    out('V1 names', not bad, f'{len(added)} new files, badly named: {bad}')
    longest = max((str(p) for _, p in files(IC)), key=len)
    out('V1 path length', len(longest) < 260, f'longest module path {len(longest)} chars')


def v2(base):
    added, changed, _ = changes(base)
    touched = added + changed
    rbs = [str(IC / r) for r in touched if r.endswith('.rb')]
    outside = [str(p) for p in (MODULES / '03__Plugin__CoreAppLogic').rglob('*ReloadManager__.rb')]
    for year in ('2027', '2026'):
        if not rbs:
            break
        r = run([sys.executable, str(SKILL / 'su_ruby.py'), 'syntax', '--sketchup', year,
                 '--log', os.path.join(tempfile.gettempdir(), f'na_ivgate_{os.getpid()}.log'), *rbs, *outside])
        tail = (r.stdout + r.stderr).strip().splitlines()[-4:]
        out(f'V2 ruby syntax {year}', r.returncode == 0, f'{len(rbs)} files exit {r.returncode} {tail}')

    def lint(root):
        r = run([sys.executable, str(SKILL / 'su_lint.py'), str(root), '--no-info', '--json'])
        return r.stdout
    new_lint, old_lint = lint(IC), lint(base / 'IC')
    try:
        def key(h):
            return (Path(str(h.get('file') or h.get('path'))).name, h.get('check') or h.get('id'), h.get('message') or h.get('text'))
        a = json.loads(new_lint)
        b = json.loads(old_lint)
        a = a if isinstance(a, list) else a.get('hits', a.get('findings', []))
        b = b if isinstance(b, list) else b.get('hits', b.get('findings', []))
        before = {key(h) for h in b}
        fresh = [h for h in a if key(h) not in before]
        out('V2 lint', not fresh, f'{len(a)} hits now, {len(b)} at baseline, new: {fresh}')
    except Exception as e:  # noqa: BLE001
        print('INFO  V2 lint raw (', e, ')', new_lint[:3000])
    for r_ in touched:
        if r_.endswith('.js'):
            r = run(['node', '--check', str(IC / r_)])
            out('V2 node --check', r.returncode == 0, f'{r_} {r.stderr.strip()[:300]}')
        if r_.endswith('.json'):
            try:
                json.loads((IC / r_).read_text(encoding='utf-8'))
                out('V2 json', True, r_)
            except Exception as e:  # noqa: BLE001
                out('V2 json', False, f'{r_} {e}')


PAGE_JS = r"""
const harness = require(process.argv[2]); const pw = require(process.argv[3]); const fs = require('fs'); const path = require('path');
(async () => {
  const t = await harness.open(pw, process.argv[4], 'gate');
  await t.page.waitForTimeout(800);
  const html = fs.readFileSync(path.join(harness.OUT, 'gate_dialog.html'), 'utf8');
  const left = html.match(/\{\{[A-Z_]+(:\w+)?\}\}/g) || [];
  console.log(JSON.stringify({ left, errors: t.errors || null }));
  process.exit(0);
})().catch(e => { console.log(JSON.stringify({ boot: String(e) })); process.exit(1); });
"""


def v3(base):
    with tempfile.TemporaryDirectory(prefix='na_ivgate_') as d:
        copy = Path(d) / 'IC'
        shutil.copytree(IC, copy, ignore=shutil.ignore_patterns('out', '95__DevReports'))
        js = Path(d) / 'boot.js'
        js.write_text(PAGE_JS.replace('errors: t.errors || null', 'errors: t.errors'), encoding='utf-8')
        # the harness returns its error list as t.errors
        r = run(['node', str(js), str(copy / 'tests' / 'perspective_ui_harness.js'), str(PLAYWRIGHT), EDGE], timeout=180)
        line = (r.stdout.strip().splitlines() or ['{}'])[-1]
        res = json.loads(line)
        out('V3 placeholders', res.get('left') == [], f"left: {res.get('left')}")
        out('V3 boot (Edge)', 'boot' not in res and res.get('errors') == [], f"{res} {r.stderr[:400]}")
    ruby_src = next(IC.glob('*DialogManager__.rb')).read_text(encoding='utf-8')
    layout = next(IC.glob('*UiLayout__.html')).read_text(encoding='utf-8')
    harness = (IC / 'tests' / 'perspective_ui_harness.js').read_text(encoding='utf-8')
    for ph in sorted(set(re.findall(r'\{\{[A-Z_]+\}\}', layout))):
        out('V3 placeholder wired', ph in ruby_src and ph in harness,
            f'{ph} DialogManager={ph in ruby_src} harness={ph in harness}')


def v6(base):
    for label, listing, root, skip in (
            ('V6 Notepad', base / 'notepad.sha256', NOTEPAD, '90__UserData__UserFiles'),
            ('INFO other modules', base / 'modules_other.sha256', MODULES, '90__')):
        old = {}
        for line in listing.read_text(encoding='utf-8').splitlines():
            h, name = line.split(' ', 1)
            old[name.lstrip(' *')[2:]] = h
        diff = [n for n, h in old.items() if not (root / n).is_file() or sha(root / n) != h]
        new = []
        if root == NOTEPAD:
            new = [p.relative_to(root).as_posix() for p in root.rglob('*')
                   if p.is_file() and not p.relative_to(root).as_posix().startswith(skip)
                   and p.relative_to(root).as_posix() not in old]
        if root == MODULES:
            diff = [n for n in diff if '91__UserConfig__LocalOnly' not in n]   # Adam's live SketchUp writes these
            print(f'INFO  other modules: {len(diff)} changed {diff}')
            continue
        out(label, not diff and not new, f'{len(old)} files; changed {diff}; new {new}')
    for rel, p in files(IC):
        if p.suffix in ('.rb', '.js', '.html', '.css'):
            text = p.read_text(encoding='utf-8', errors='replace')
            marks = [(i + 1, l.strip()[:120]) for i, l in enumerate(text.splitlines()) if 'NA-JOB 11-Dec-2026' in l]
            if marks:
                print(f'INFO  V6 NA-JOB {rel}: {marks}')


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--base', required=True)
    ap.add_argument('--only', default='V1,V2,V3,V6')
    args = ap.parse_args()
    base = Path(args.base)
    for name in args.only.split(','):
        {'V1': v1, 'V2': v2, 'V3': v3, 'V6': v6}[name.strip()](base)
