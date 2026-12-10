"""
=============================================================================
NA SKETCHUP NOTEPAD - DEV REPORTS - VALIDATOR GATE
=============================================================================

FILE       : Na__SketchUpNotepad__DevReports__ValidatorGate__.py
AUTHOR     : VALIDATOR__NotepadUpgrade__QualityControl
PURPOSE    : Checks the whole Na__SketchUpNotepad__* tree against the team
             contract and records the result in the one error console.
CREATED    : 10-Dec-2026

USE:
    python <this file> --release "CORE milestone 1" --released CORE
    --released   owners who have handed back (comma list). Their missing files
                 For 1.0.2 the 1.0.1 owners MARKDOWN,SHARE,SPELL,CAPTURE,IMAGES
                 stay released; add CORE, VIEWER and DESIGN as each hands back.
                 become FAIL; anyone else's are UNVERIFIABLE (not released yet).
    --no-record  print only; do not write the error console or the screenshot.

READ-ONLY towards the plugin: writes only the error console and the screenshot
in 95__DevReports, plus throw-away files in a temporary folder.
Standard library, plus Playwright for the byte-identity check.
=============================================================================
"""

import argparse
import datetime
import hashlib
import html
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from html.parser import HTMLParser
from pathlib import Path

sys.dont_write_bytecode = True

# -----------------------------------------------------------------------------
# REGION | Paths
# -----------------------------------------------------------------------------

REPORTS = Path(__file__).resolve().parent
PLUGINS = Path(os.environ.get('NA_GATE_PLUGINS') or
               Path(os.environ['APPDATA']) / 'SketchUp' / 'SketchUp 2027' / 'SketchUp' / 'Plugins')
PREFIX = 'Na__SketchUpNotepad__'
MODNAME = PREFIX + 'Modules__'
MOD = PLUGINS / MODNAME
LOADER = PREFIX + 'Loader__.rb'
OLD_ROOT = PREFIX + 'ModelPersistent__Main__.rb'
UI_HTML = PREFIX + 'UiLayout__.html'
CONSOLE = REPORTS / (PREFIX + 'ErrorConsole__.md')
SHOT = REPORTS / (PREFIX + 'DevReports__ValidatorScreenshot__.png')

NA_SKILL_REL = Path('15-sketchup-ruby-plugin-development-expert') / 'sketchup-ruby-plugin-development-expert' / 'scripts'

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Contract Section 3 (files and owners)
# -----------------------------------------------------------------------------

SRC = '02__Src__AppModules/'
CSS = '03__Style__AppStylesheets/'
LIB = '04__Lib__ThirdParty__VersionLocked/'
USER = '90__UserData__UserFiles/'


def _n(folder, stem):
    return folder + PREFIX + stem


CONTRACT_FILES = {                                            # path under the modules root -> owner
    PREFIX + 'DEVLOG__.md': 'CORE',
    UI_HTML: 'CORE',
    _n(SRC + '01__AppCore/', 'AppCore__Main__.rb'): 'CORE',
    _n(SRC + '01__AppCore/', 'AppCore__DialogManager__.rb'): 'CORE',
    _n(SRC + '01__AppCore/', 'AppCore__ModelNotes__.rb'): 'CORE',
    _n(SRC + '02__AppData/', 'AppData__Constants__.rb'): 'CORE',
    _n(SRC + '03__AppUtils/', 'AppUtils__Clipboard__.rb'): 'IMAGES',
    _n(SRC + '10__Core__Editor/', 'Editor__Main__.js'): 'CORE',
    _n(SRC + '10__Core__Editor/', 'Editor__TextRules__.js'): 'CORE',
    _n(SRC + '10__Core__Editor/', 'Editor__Tabs__.js'): 'CORE',
    _n(SRC + '10__Core__Editor/', 'Editor__Bridge__.js'): 'CORE',
    _n(SRC + '20__System__SpellCheck/', 'SpellCheck__Main__.rb'): 'SPELL',
    _n(SRC + '20__System__SpellCheck/', 'SpellCheck__Engine__.js'): 'SPELL',
    _n(SRC + '20__System__SpellCheck/', 'SpellCheck__ContextMenu__.js'): 'SPELL',
    _n(SRC + '30__System__ImageStore/', 'ImageStore__Main__.rb'): 'IMAGES',
    _n(SRC + '30__System__ImageStore/', 'ImageStore__Encoder__.rb'): 'IMAGES',
    _n(SRC + '30__System__ImageStore/', 'ImageStore__Paste__.js'): 'IMAGES',
    _n(SRC + '30__System__ImageStore/', 'ImageStore__ImagesTab__.js'): 'IMAGES',
    _n(SRC + '40__System__MarkdownRender/', 'MarkdownRender__Main__.js'): 'MARKDOWN',
    _n(SRC + '50__System__ViewAndShare/', 'ViewAndShare__Main__.rb'): 'SHARE',
    _n(SRC + '50__System__ViewAndShare/', 'ViewAndShare__ShareTab__.js'): 'SHARE',
    _n(SRC + '60__System__AgentCapture/', 'AgentCapture__Main__.rb'): 'CAPTURE',
    _n(SRC + '60__System__AgentCapture/', 'AgentCapture__Buttons__.js'): 'CAPTURE',
    _n(CSS, 'Style__Main__.css'): 'CORE',
    _n(CSS, 'Style__SpellCheck__.css'): 'SPELL',
    _n(CSS, 'Style__ImagesTab__.css'): 'IMAGES',
    _n(CSS, 'Style__RenderedDocument__.css'): 'MARKDOWN',
    _n(CSS, 'Style__ShareTab__.css'): 'SHARE',
    # Added by the MANAGER, 10-Dec-2026
    _n(SRC + '03__AppUtils/', 'AppUtils__JsonHouseStyle__.rb'): 'CAPTURE',
    _n(CSS, 'Style__AgentCapture__.css'): 'CAPTURE',
    _n(SRC + '03__AppUtils/', 'AppUtils__ClipboardRunner__.ps1'): 'IMAGES',
    _n(USER + '03__UserData__CustomDictionary/', 'UserData__CustomDictionary__.json'): 'SPELL',
    # 1.0.2 Editor Cards, contract section 3
    _n(SRC + '10__Core__Editor/', 'Editor__Cards__.js'): 'CORE',
    _n(CSS, 'Style__EditorCards__.css'): 'CORE',
    _n(SRC + '70__System__BlockViewer/', 'BlockViewer__Main__.js'): 'VIEWER',
    _n(CSS, 'Style__BlockViewer__.css'): 'VIEWER',
    _n('01__AppAssets__SketchUpNotepad/', 'Icon__CardImage__.svg'): 'DESIGN',
    _n('01__AppAssets__SketchUpNotepad/', 'Icon__CardCamera__.svg'): 'DESIGN',
    _n('01__AppAssets__SketchUpNotepad/', 'Icon__CardObjects__.svg'): 'DESIGN',
}

FOLDER_OWNERS = [                                             # longest prefix wins
    (SRC + '01__AppCore/', 'CORE'),
    (SRC + '02__AppData/', 'CORE'),
    (SRC + '03__AppUtils/', 'IMAGES'),
    (SRC + '10__Core__Editor/', 'CORE'),
    (SRC + '20__System__SpellCheck/', 'SPELL'),
    (SRC + '30__System__ImageStore/', 'IMAGES'),
    (SRC + '40__System__MarkdownRender/', 'MARKDOWN'),
    (SRC + '50__System__ViewAndShare/', 'SHARE'),
    (SRC + '60__System__AgentCapture/', 'CAPTURE'),
    (SRC + '70__System__BlockViewer/', 'VIEWER'),
    ('01__AppAssets__SketchUpNotepad/', 'DESIGN'),
    (CSS, 'CORE'),
    (LIB + '01__Vendor__', 'SPELL'),
    (LIB + '02__Vendor__', 'SPELL'),
    (LIB + '03__Vendor__', 'MARKDOWN'),
    ('05__Data__Dictionaries/', 'SPELL'),
    (USER + '01__AppCache__NotepadImages/', 'IMAGES'),
    (USER + '02__AppCache__BakedPdfs/', 'SHARE'),
    (USER + '03__UserData__CustomDictionary/', 'SPELL'),
    ('00__Archive/', 'CORE'),
    ('95__DevReports/', 'MANAGER'),
    ('96__DevTests/', 'ANY'),
]

AREA_FOLDERS = {                                              # <Area> in a source file name -> its one source folder
    'AppCore': '01__AppCore', 'AppData': '02__AppData', 'AppUtils': '03__AppUtils', 'Editor': '10__Core__Editor',
    'SpellCheck': '20__System__SpellCheck', 'ImageStore': '30__System__ImageStore',
    'MarkdownRender': '40__System__MarkdownRender', 'ViewAndShare': '50__System__ViewAndShare',
    'AgentCapture': '60__System__AgentCapture', 'BlockViewer': '70__System__BlockViewer',
}

RUNTIME_DIRS = (USER + '01__AppCache__NotepadImages/', USER + '02__AppCache__BakedPdfs/')

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Git Baseline (taken 10-Dec-2026, before any WORKER file landed)
# -----------------------------------------------------------------------------

BASELINE_HEAD = '4090db5a'
_PPT = 'Na__ProfileTools__ProfilePathTracer__Modules__/'
_LIBDIR = _PPT + '04__Data__ProfileLibrary/'
_CET = 'Na__Noble3dModellingTools__Modules__/10__PluginModules/21__SourceCode__ComponentEditorTools/'
_CET_LOG = 'Na__Noble3dModellingTools__Modules__/Na__Noble3dModellingTools__DEVLOG__.md'   # its 0.9.53 entry
OTHER_SESSIONS = (_PPT, _CET, _CET_LOG)                                 # other teams' folders: noted, never counted
BASELINE_DIRTY = {
    _PPT + '02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__ContextMenuHandlers__.rb',
    _PPT + '02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__DialogManager__.rb',
    _PPT + '02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__SwapController__.js',
    _PPT + '02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ProfileSwapEngine__Main__.rb',
    _LIBDIR + 'PRF94405__Vale__RoofVent__KerbHeadDeckPlywood12mm.json',
    _LIBDIR + 'PRF94409__Vale__RoofVent__FlashingHeadApronCode4Lead.json',
    _LIBDIR + 'PRF94413__Vale__RoofVent__CentralMullionCap26x35Ali.json',
    _PPT + 'Na__ProfileTools__ProfilePathTracer__DEVLOG__.md',
    _LIBDIR + 'PRF90503__Vale__Orangery__PedimentGableMoulding__h200_x_d250mm.json',
    _LIBDIR + 'PRF94405__Vale__RoofVent__KerbHeadDeckPlywood12mm.json.bak',
    _LIBDIR + 'PRF94409__Vale__RoofVent__FlashingHeadApronCode4Lead.json.bak',
    _LIBDIR + 'PRF94413__Vale__RoofVent__CentralMullionCap26x35Ali.json.bak',
    _LIBDIR + 'PRF94416__Vale__RoofVent__KerbCableChannelBead24x7.json',
    _LIBDIR + 'PRF94417__Vale__RoofVent__DguSecondaryEdgeSeal28p4.json',
    _LIBDIR + 'PRF94418__Vale__RoofVent__DguSecondaryEdgeSeal20p4.json',
    _LIBDIR + 'PRF94419__Vale__RoofVent__UpperFoamTapeStrip10x3.json',
    _LIBDIR + 'PRF94420__Vale__RoofVent__LowerRibbedGlazingFoamStrip9x2.json',
    _LIBDIR + 'PRF94421__Vale__RoofVent__RidgeContinuousBackAndUpperLead.json',
    _LIBDIR + 'PRF94422__Vale__RoofVent__RidgeFrontApronLeadFlashing.json',
    _LIBDIR + 'PRF94423__Vale__RoofVent__RidgeFrontHingeBayLeadFlashing.json',
    _LIBDIR + 'PRF94424__Vale__RoofVent__GlazeBarRidgeTenonCore.json',
}

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Helpers
# -----------------------------------------------------------------------------

RESULTS = []
RELEASED = set()
LATER = set()                                                 # file names a released owner still owes
RUNNING = ['not recorded']                                    # our sessions busy during the run (--running)


def counter_moved(what, attempt, before, after):
    """One row per clipboard counter move. The gate cannot tell who moved it, so it never guesses."""
    add('clipboard_counter', 'PASS' if attempt == 1 else 'FAIL', 'ALL',
        'counter moved, source not known, owners asked: %s run %d, %d -> %d; sessions running: %s'
        % (what, attempt, before, after, RUNNING[0]))


def add(check, status, owner, summary, evidence='', pending=False):
    RESULTS.append({'check': check, 'status': status, 'owner': owner, 'summary': summary,
                    'evidence': evidence.strip(), 'pending': pending})


def missing(check, owner, summary, evidence=''):
    """Something not there yet: UNVERIFIABLE until its owner releases, FAIL afterwards."""
    if owner in RELEASED:
        add(check, 'FAIL', owner, summary, evidence)
    else:
        add(check, 'UNVERIFIABLE', owner, summary + ' (not released yet)', evidence, pending=True)


def rel(path):
    return Path(path).relative_to(MOD).as_posix()


def owner_of(path):
    path = Path(path)
    if path.name == LOADER or path.name == OLD_ROOT and path.parent == PLUGINS:
        return 'CORE'
    try:
        key = rel(path)
    except ValueError:
        return 'UNKNOWN'
    if key in CONTRACT_FILES:
        return CONTRACT_FILES[key]
    hits = [(len(prefix), owner) for prefix, owner in FOLDER_OWNERS if key.startswith(prefix)]
    return max(hits)[1] if hits else 'UNKNOWN'


def tree_files():
    files = []
    if MOD.is_dir():
        for folder, dirs, names in os.walk(MOD):
            dirs[:] = [d for d in dirs if d != '__pycache__']
            files += [Path(folder) / n for n in names]
    return sorted(files)


def is_vendor(path):
    try:
        return rel(path).startswith(LIB)
    except ValueError:
        return False


def read_text(path):
    return Path(path).read_bytes().decode('utf-8', errors='replace')


def run(command, timeout=120, **kwargs):
    return subprocess.run(command, capture_output=True, text=True, encoding='utf-8', errors='replace',
                          timeout=timeout, **kwargs)


def skill_scripts():
    roots = [Path.home() / '.claude' / 'skills' / 'sketchup-ruby-plugin-development-expert' / 'scripts']
    roots += [Path(d + ':/') / repo / NA_SKILL_REL for d in 'DC'
              for repo in ('08__Cloud__Repo__AgentSkills__Private', '01_Code/08__Cloud__Repo__AgentSkills__Private')]
    for root in roots:
        if (root / 'su_ruby.py').is_file():
            return root
    return None


def report_by_owner(check, bad, total, what):
    """bad = [(owner, line)]. One FAIL per owner, or one PASS."""
    if not bad:
        add(check, 'PASS', 'ALL', '%d %s' % (total, what))
        return
    for owner in sorted({o for o, _ in bad}):
        lines = [line for o, line in bad if o == owner]
        add(check, 'FAIL', owner, '%d problem(s)' % len(lines), '\n'.join(lines[:40]))

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Checks
# -----------------------------------------------------------------------------


def ruby_files():
    files = [p for p in tree_files() if p.suffix == '.rb']
    if (PLUGINS / LOADER).is_file():
        files.append(PLUGINS / LOADER)
    return files


def check_ruby(work):
    files = ruby_files()
    scripts = skill_scripts()
    if not files:
        add('ruby_syntax', 'UNVERIFIABLE', 'ALL', 'no .rb files yet (not released yet)', pending=True)
        add('ruby_lint', 'UNVERIFIABLE', 'ALL', 'no .rb files yet (not released yet)', pending=True)
        return
    if not scripts:
        add('ruby_syntax', 'UNVERIFIABLE', 'VALIDATOR', 'skill scripts not found on this PC')
        add('ruby_lint', 'UNVERIFIABLE', 'VALIDATOR', 'skill scripts not found on this PC')
        return

    out = run([sys.executable, str(scripts / 'su_ruby.py'), 'syntax', '--log', str(work / 'ruby.log')]
              + [str(f) for f in files])
    text = out.stdout + out.stderr
    broken = re.findall(r'^SYNTAX ERROR (.+)$', text, re.M)
    if out.returncode == 0 and 'Syntax: %d/%d' % (len(files), len(files)) in text:
        add('ruby_syntax', 'PASS', 'ALL', '%d .rb files compile' % len(files))
    elif broken:
        report_by_owner('ruby_syntax',
                        [(owner_of(Path(b.strip())), text[text.find(b):][:600]) for b in broken], len(files), '')
    else:
        add('ruby_syntax', 'UNVERIFIABLE', 'VALIDATOR', 'su_ruby.py did not report a result', text[-1500:])

    out = run([sys.executable, str(scripts / 'su_lint.py'), '--json'] + [str(f) for f in files])
    try:
        hits = json.loads(out.stdout)
    except ValueError:
        add('ruby_lint', 'UNVERIFIABLE', 'VALIDATOR', 'su_lint.py gave no JSON', (out.stdout + out.stderr)[-1500:])
        return
    ruby_hits = [h for h in hits if h['file'].endswith('.rb') and h['level'] in ('error', 'warning')]
    errors = [h for h in ruby_hits if h['level'] == 'error']
    warnings = [h for h in ruby_hits if h['level'] == 'warning']
    fmt = lambda h: '%s %s %s:%d %s' % (h['check'], h['level'], Path(h['file']).name, h['line'], h['message'])
    if errors:
        report_by_owner('ruby_lint', [(owner_of(Path(h['file'])), fmt(h)) for h in errors], len(files), '')
    else:
        add('ruby_lint', 'PASS', 'ALL', '%d .rb files, 0 errors, %d warnings' % (len(files), len(warnings)),
            '\n'.join(fmt(h) for h in warnings))


def check_js():
    files = [p for p in tree_files() if p.suffix == '.js']
    node = shutil.which('node')
    if not files:
        add('js_syntax', 'UNVERIFIABLE', 'ALL', 'no .js files yet (not released yet)', pending=True)
        return
    if not node:
        add('js_syntax', 'UNVERIFIABLE', 'VALIDATOR', 'node not found')
        return
    bad = []
    for path in files:
        out = run([node, '--check', str(path)])
        if out.returncode != 0:
            bad.append((owner_of(path), '%s\n%s' % (rel(path), out.stderr[:600])))
    report_by_owner('js_syntax', bad, len(files), '.js files pass node --check')


def check_powershell():
    """Parses every .ps1 with PowerShell's own parser. The script is never run."""
    files = [p for p in tree_files() if p.suffix.lower() == '.ps1']
    if not files:
        return
    bad = []
    for path in files:
        command = ('$t=$null;$e=$null;[void][System.Management.Automation.Language.Parser]::ParseFile('
                   "'%s',[ref]$t,[ref]$e);$e|ForEach-Object{'line '+$_.Extent.StartLineNumber+': '+$_.Message};"
                   'exit $e.Count') % str(path).replace("'", "''")
        out = run(['powershell', '-NoProfile', '-NonInteractive', '-Command', command])
        if out.returncode != 0:
            bad.append((owner_of(path), '%s\n%s' % (rel(path), (out.stdout + out.stderr)[:600])))
    report_by_owner('ps1_syntax', bad, len(files), '.ps1 files parse (not run)')


def check_test_files(work):
    """Compiles every test file without running it, including the ones only Adam may run."""
    tests = MOD / '96__DevTests'
    ruby = sorted(tests.rglob('*.rb.test'))
    python = sorted(tests.rglob('*.py'))
    bad = []
    scripts = skill_scripts()
    if ruby and scripts:
        out = run([sys.executable, str(scripts / 'su_ruby.py'), 'syntax', '--log', str(work / 'tests.log')]
                  + [str(f) for f in ruby])
        if out.returncode != 0:
            bad.append(('ANY', (out.stdout + out.stderr)[-1200:]))
    for path in python:
        try:
            compile(read_text(path), str(path), 'exec')
        except SyntaxError as error:
            bad.append(('ANY', '%s: %s' % (rel(path), error)))
    # Reload Plugin Data loads every Ruby file under the modules folder, so tests must not end .rb
    loadable = [('ANY', rel(p)) for p in sorted(tests.rglob('*')) if p.suffix.lower() in ('.rb', '.rbe', '.rbs')]
    report_by_owner('no_rb_in_tests', loadable, len(list(tests.rglob('*'))), 'entries in 96__DevTests, none loadable Ruby')
    report_by_owner('test_syntax', bad, len(ruby) + len(python), '.rb.test and .py test files compile')
    # Never run by the VALIDATOR
    if (tests / (PREFIX + 'DevTests__Clipboard__Suite__.rb.test')).is_file():
        add('adam_to_run', 'PASS', 'IMAGES', "Clipboard suite: compiles; running it is Adam's (it writes the real "
            'clipboard)')


def check_json():
    files = [p for p in tree_files() if p.suffix.lower() == '.json']
    if not files:
        add('json_parse', 'UNVERIFIABLE', 'ALL', 'no .json files yet (not released yet)', pending=True)
        return
    bad = []
    for path in files:
        try:
            json.loads(path.read_bytes().decode('utf-8'))
        except ValueError as error:
            bad.append((owner_of(path), '%s: %s' % (rel(path), error)))
    report_by_owner('json_parse', bad, len(files), '.json files parse')


FOLDER_PATTERN = re.compile(r'^\d{2}__[A-Za-z0-9]+(__[A-Za-z0-9][A-Za-z0-9.\-]*)*$')
FILE_PATTERN = re.compile(r'^Na__SketchUpNotepad__[A-Za-z0-9]+(__[A-Za-z0-9]+)+__(\.[A-Za-z0-9]+)+$')
FIXED_NAMES = {'Na__VersionLock__README__.md', PREFIX + 'ErrorConsole__.md', PREFIX + 'AgentContract__.md',
               '.gitkeep', '.gitignore'}


def check_names():
    bad = []
    files = tree_files()
    for path in files:
        key = rel(path)
        parts = key.split('/')
        vendor = is_vendor(path)
        if key.startswith(RUNTIME_DIRS):
            continue
        # Folders (inside a vendored library the upstream layout is kept)
        folders = parts[:-1][:2] if vendor else parts[:-1]
        for i, name in enumerate(folders):
            if not FOLDER_PATTERN.match(name):
                bad.append((owner_of(path), 'folder name: %s' % '/'.join(parts[:i + 1])))
        if vendor:
            if len(parts) > 2 and not re.match(r'^0\d__Vendor__[A-Za-z0-9\-]+__v\d+\.\d+\.\d+[A-Za-z0-9.\-]*$', parts[1]):
                bad.append((owner_of(path), 'vendor folder name (0N__Vendor__<Lib>__v<x.y.z>): %s' % parts[1]))
            continue
        if key in CONTRACT_FILES or path.name in FIXED_NAMES:
            continue
        if not FILE_PATTERN.match(path.name):
            bad.append((owner_of(path), 'file name: %s' % key))
    for entry in PLUGINS.glob('Na__SketchUpNotepad*'):
        if entry.name not in (LOADER, MODNAME, OLD_ROOT):
            bad.append(('CORE', 'unexpected entry at the Plugins root: %s' % entry.name))
    report_by_owner('names', sorted(set(bad)), len(files), 'files follow the naming contract')


def check_placement():
    bad = []
    files = tree_files()
    by_name = {key.split('/')[-1]: key for key in CONTRACT_FILES}
    for path in files:
        key = rel(path)
        if key in CONTRACT_FILES:
            continue
        if path.name in by_name:
            bad.append((CONTRACT_FILES[by_name[path.name]],
                        '%s should be at %s' % (key, by_name[path.name])))
            continue
        if owner_of(path) == 'UNKNOWN':
            bad.append(('UNKNOWN', 'not inside any folder the contract gives an owner: %s' % key))
            continue
        match = re.match(r'^Na__SketchUpNotepad__([A-Za-z0-9]+)__', path.name)
        if key.startswith(SRC) and match and match.group(1) in AREA_FOLDERS:
            if key.split('/')[1] != AREA_FOLDERS[match.group(1)]:
                bad.append((owner_of(path), '%s: area %s belongs in %s' % (key, match.group(1),
                                                                           AREA_FOLDERS[match.group(1)])))
    report_by_owner('placement', bad, len(files), 'files sit in an owned folder')

    absent = {}
    for key, owner in CONTRACT_FILES.items():
        if not (MOD / key).is_file():
            absent.setdefault(owner, []).append(key)
    if not (PLUGINS / LOADER).is_file():
        absent.setdefault('CORE', []).insert(0, '(Plugins root) ' + LOADER)
    for owner, keys in sorted(absent.items()):
        later = [k for k in keys if k.split('/')[-1] in LATER]
        keys = [k for k in keys if k not in later]
        if later:
            add('contract_files', 'UNVERIFIABLE', owner, '%d file(s) still to come (not released yet)' % len(later),
                '\n'.join(later), pending=True)
        if not keys:
            continue
        missing('contract_files', owner, '%d listed file(s) missing' % len(keys), '\n'.join(keys))
    if not absent:
        add('contract_files', 'PASS', 'ALL', 'every file in contract section 3 exists')


def git(*args):
    return run(['git', '--no-optional-locks', '-c', 'core.quotepath=false', '-C', str(PLUGINS)] + list(args))


def check_git():
    status = git('status', '--porcelain=v1', '-uall', '-z')
    if status.returncode != 0:
        add('git_scope', 'UNVERIFIABLE', 'VALIDATOR', 'git status failed', status.stderr)
        return
    dirty, entries, i = {}, status.stdout.split('\0'), 0
    while i < len(entries):
        entry = entries[i]
        if entry:
            code, path = entry[:2], entry[3:]
            dirty[path] = code
            if code[0] in 'RC':
                i += 1
                dirty[entries[i]] = code
        i += 1

    foreign, others = [], []
    for path, code in sorted(dirty.items()):
        if path.startswith('Na__SketchUpNotepad__') or path == '.gitignore' or path in BASELINE_DIRTY:
            continue
        if path.startswith(OTHER_SESSIONS):
            others.append('%s %s' % (code, path))
        else:
            foreign.append('%s %s' % (code, path))
    gone = sorted(p for p in BASELINE_DIRTY if p not in dirty)
    note = ''
    if others:
        note += '%d change(s) in other sessions\' folders (Profile Path Tracer, Component Editor Tools), not counted\n' % len(others)
    if gone:
        note += '%d baseline path(s) are no longer dirty (their own session may have committed or reverted):\n%s' % (
            len(gone), '\n'.join(gone[:20]))
    if foreign:
        add('git_scope', 'FAIL', 'UNKNOWN', '%d change(s) outside Na__SketchUpNotepad__* since the baseline'
            % len(foreign), '\n'.join(foreign[:40]))
    else:
        add('git_scope', 'PASS', 'ALL', 'nothing outside our paths changed since the baseline', note)

    branch = git('rev-parse', '--abbrev-ref', 'HEAD').stdout.strip()
    ours = git('log', '--oneline', BASELINE_HEAD + '..HEAD', '--', 'Na__SketchUpNotepad__*').stdout.strip()
    if branch != 'main' or ours:
        add('git_no_commit', 'FAIL', 'UNKNOWN', 'branch %s; commits touching the notepad since baseline' % branch, ours)
    else:
        add('git_no_commit', 'PASS', 'ALL', 'on main, no notepad commits since %s' % BASELINE_HEAD)

    diff = git('diff', '--unified=0', '--', '.gitignore').stdout.splitlines()
    body = [l for l in diff if not l.startswith(('+++', '---', '@@', 'diff ', 'index '))]
    removed = [l for l in body if l.startswith('-') and l[1:].strip()]
    added = [l[1:].strip() for l in body if l.startswith('+') and l[1:].strip()]
    # A re-added identical line (end-of-file newline change) is not a removal
    removed = [l for l in removed if l[1:].strip() not in added]
    added = [l for l in added if '-' + l not in body]
    rules = [l for l in added if not l.startswith('#')]
    extra = [l for l in rules if 'AppCache' not in l]
    if removed or extra or len(rules) > 2:
        add('gitignore_edit', 'FAIL', 'CORE', 'root .gitignore changed beyond the two AppCache lines',
            '\n'.join(removed + ['+' + l for l in rules]))
    elif len(rules) < 2:
        missing('gitignore_edit', 'CORE', 'the two AppCache lines are not both in the root .gitignore')
    else:
        add('gitignore_edit', 'PASS', 'CORE', 'only the AppCache lines added')
        leaks = []
        for folder in RUNTIME_DIRS:
            if git('check-ignore', '-q', '--', MODNAME + '/' + folder + 'probe.png').returncode != 0:
                leaks.append('not ignored: ' + folder)
        words = MODNAME + '/' + _n(USER + '03__UserData__CustomDictionary/', 'UserData__CustomDictionary__.json')
        if git('check-ignore', '-q', '--', words).returncode == 0:
            leaks.append('the custom dictionary is ignored but must be tracked: ' + words)
        report_by_owner('gitignore_effect', [('CORE', l) for l in leaks], 3, 'ignore rules behave as the contract says')


def check_loader():
    found = sorted(p.name for p in PLUGINS.iterdir()
                   if p.is_file() and 'notepad' in p.name.lower() and p.suffix.lower() in ('.rb', '.rbe', '.rbs'))
    archived = [p.name for p in (MOD / '00__Archive').glob('*ModelPersistent*.RedundantScript')]
    evidence = 'Notepad scripts at the Plugins root: %s\nArchived: %s' % (found, archived or 'none')
    if found == [LOADER] and archived:
        add('one_loader', 'PASS', 'CORE', 'only the new loader loads; 1.0.0 archived', evidence)
    elif LOADER not in found:
        missing('one_loader', 'CORE', 'new loader not in place', evidence)
    else:
        missing('one_loader', 'CORE', '1.0.0 not retired: two loaders or no .RedundantScript archive', evidence)


def check_vendor():
    lib = MOD / LIB
    folders = sorted(p for p in lib.glob('*') if p.is_dir()) if lib.is_dir() else []
    for number, owner in (('01', 'SPELL'), ('02', 'SPELL'), ('03', 'MARKDOWN')):
        if not any(f.name.startswith(number + '__Vendor__') for f in folders):
            missing('vendor_lock', owner, 'vendor folder %s__Vendor__* missing' % number)
    for folder in folders:
        owner = owner_of(folder / 'x')
        readme = folder / 'Na__VersionLock__README__.md'
        if not readme.is_file():
            missing('vendor_lock', owner, '%s has no Na__VersionLock__README__.md' % folder.name)
            continue
        text = read_text(readme)
        lower = text.lower()
        problems, count = [], 0
        for path in sorted(p for p in folder.rglob('*') if p.is_file() and p != readme):
            count += 1
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            if path.name not in text:
                problems.append('%s is not named in the README (actual SHA-256 %s)' % (path.name, digest))
            elif digest not in lower:
                problems.append('%s: actual SHA-256 %s is not in the README' % (path.name, digest))
        if not count:
            missing('vendor_lock', owner, '%s holds no vendored files' % folder.name)
        elif problems:
            add('vendor_lock', 'FAIL', owner, '%s: %d hash problem(s)' % (folder.name, len(problems)),
                '\n'.join(problems[:30]))
        else:
            add('vendor_lock', 'PASS', owner, '%s: %d file hash(es) match' % (folder.name, count))


def comment_spans(text, kind):
    """Character ranges that are comments, so a URL in a comment is not read as a run-time URL."""
    if kind == '.html':
        return [m.span() for m in re.finditer(r'<!--.*?-->|/\*.*?\*/', text, re.S)]
    spans, i, n, last = [], 0, len(text), ''
    while i < n:
        c = text[i]
        pair = text[i:i + 2]
        if pair == '/*':
            end = text.find('*/', i + 2)
            end = n if end < 0 else end + 2
            spans.append((i, end))
            i = end
        elif pair == '//' and kind == '.js':
            end = text.find('\n', i)
            end = n if end < 0 else end
            spans.append((i, end))
            i = end
        elif c in '"\'`':
            i += 1
            while i < n and text[i] != c and not (c != '`' and text[i] == '\n'):
                i += 2 if text[i] == '\\' else 1
            i += 1
            last = c
        elif c == '/' and kind == '.js' and (last == '' or last in '(,=:[!&|?{};+-*%<>~^'
                                             or re.search(r'\b(return|typeof|case)\s*$', text[max(0, i - 12):i])):
            i += 1
            inside = False
            while i < n and text[i] != '\n' and (inside or text[i] != '/'):
                if text[i] == '\\':
                    i += 1
                elif text[i] == '[':
                    inside = True
                elif text[i] == ']':
                    inside = False
                i += 1
            i += 1
            last = '/'
        else:
            if not c.isspace():
                last = c
            i += 1
    return spans


URL_PATTERN = re.compile(r'(?:https?|wss?)://[^\s"\'`)<>\\]+', re.I)
LOAD_PATTERN = re.compile(
    r'(?:\bsrc\s*=\s*["\']?|<link\b[^>]*\bhref\s*=\s*["\']?|@import\s+(?:url\()?\s*["\']?|url\(\s*["\']?|'
    r'\bfetch\(\s*["\'`]|\bimport(?:Scripts)?\(\s*["\'`]|\.open\(\s*["\'][A-Z]+["\']\s*,\s*["\'`])'
    r'(?:(?:https?|wss?):)?//[A-Za-z0-9]', re.I)


def check_urls():
    files = [p for p in tree_files() if p.suffix.lower() in ('.html', '.js', '.css')
             and not rel(p).startswith(('96__DevTests/', '00__Archive/', '95__DevReports/'))]
    if not files:
        add('no_remote_urls', 'UNVERIFIABLE', 'ALL', 'no .html, .js or .css yet (not released yet)', pending=True)
        return
    bad, notes = [], []
    for path in files:
        text = read_text(path)
        spans = comment_spans(text, path.suffix.lower())
        in_comment = lambda pos: any(a <= pos < b for a, b in spans)
        line_of = lambda pos: text.count('\n', 0, pos) + 1
        for m in LOAD_PATTERN.finditer(text):
            if not in_comment(m.start()):
                bad.append((owner_of(path), '%s:%d loads a remote resource: %s' % (
                    rel(path), line_of(m.start()), text[m.start():m.start() + 100].split('\n')[0])))
        for m in URL_PATTERN.finditer(text):
            if in_comment(m.start()) or re.match(r'https?://www\.w3\.org/', m.group()):
                continue                                      # comments never run; XML namespaces are never fetched
            line = '%s:%d %s' % (rel(path), line_of(m.start()), m.group()[:100])
            if is_vendor(path):
                notes.append(line)                            # a string inside a locked library, not a load
            else:
                bad.append((owner_of(path), line))
    if bad:
        report_by_owner('no_remote_urls', sorted(set(bad)), len(files), '')
    else:
        add('no_remote_urls', 'PASS', 'ALL', '%d page files, no run-time remote URL' % len(files),
            ('URL strings inside vendored code (not loads):\n' + '\n'.join(notes[:10])) if notes else '')


class LinkReader(HTMLParser):
    def __init__(self):
        super().__init__()
        self.links, self.modules = [], []

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == 'script' and attrs.get('src'):
            self.links.append(attrs['src'])
        if tag == 'script' and (attrs.get('type') or '').lower() == 'module':
            self.modules.append(attrs.get('src') or '(inline)')
        if tag == 'link' and attrs.get('href') and 'stylesheet' in (attrs.get('rel') or '').lower():
            self.links.append(attrs['href'])


def check_html_links():
    page = MOD / UI_HTML
    if not page.is_file():
        missing('html_links', 'CORE', UI_HTML + ' missing')
        return
    reader = LinkReader()
    reader.feed(read_text(page))
    linked = {}
    for link in reader.links + manifest_links(read_text(page)):
        if re.match(r'^(https?:)?//|^data:', link):
            continue                                          # remote links are caught by no_remote_urls
        clean = link.split('?')[0].split('#')[0]
        linked[os.path.normcase(os.path.normpath(MOD / clean))] = clean
    wanted = {k: o for k, o in CONTRACT_FILES.items() if k.endswith(('.js', '.css'))}
    for path in tree_files():
        key = rel(path)
        if key.startswith((SRC, CSS)) and path.suffix in ('.js', '.css'):
            wanted.setdefault(key, owner_of(path))
    unlinked = [k for k in wanted if os.path.normcase(os.path.normpath(MOD / k)) not in linked]
    if unlinked:
        add('html_links', 'FAIL' if 'CORE' in RELEASED else 'UNVERIFIABLE', 'CORE',
            '%d file(s) not linked by the HTML' % len(unlinked), '\n'.join(unlinked), pending='CORE' not in RELEASED)
    if reader.modules:
        add('html_links', 'FAIL', 'CORE', 'ES module script (does not load from file://)', '\n'.join(reader.modules))
    absent = {}
    for full, link in linked.items():
        if not os.path.isfile(full):
            absent.setdefault(owner_of(Path(os.path.normpath(MOD / link))), []).append(link)
    for owner, links in sorted(absent.items()):
        missing('html_links', owner, '%d linked file(s) do not exist' % len(links), '\n'.join(links))
    if not (unlinked or reader.modules or absent):
        add('html_links', 'PASS', 'ALL', 'all %d contract files linked; all %d links resolve' % (len(wanted), len(linked)))


def manifest_links(source):
    """The SystemStyles and SystemScripts lists of window.Na__Notepad__Manifest."""
    links = []
    for block in re.findall(r'\bSystem(?:Styles|Scripts)\s*:\s*\[(.*?)\]', source, re.S):
        links += re.findall(r'["\']([^"\']+)["\']', block)
    return links


COLLECTOR = r"""<script>
(function () {
  var errors = [];
  function show(v) { try { return v && v.stack ? v.stack : (typeof v === 'object' ? JSON.stringify(v) : String(v)); } catch (e) { return String(v); } }
  window.addEventListener('error', function (e) {
    var t = e.target;
    if (t && t !== window && (t.src || t.href)) { errors.push('failed to load: ' + (t.src || t.href)); return; }
    errors.push((e.message || 'error') + ' @ ' + (e.filename || '?') + ':' + (e.lineno || '?'));
  }, true);
  window.addEventListener('unhandledrejection', function (e) { errors.push('unhandled rejection: ' + show(e.reason)); });
  var original = console.error;
  console.error = function () { errors.push('console.error: ' + Array.prototype.map.call(arguments, show).join(' ')); original.apply(console, arguments); };
  function dump() {
    var el = document.getElementById('__na_gate__') || document.createElement('template');
    el.id = '__na_gate__';
    el.setAttribute('data-errors', encodeURIComponent(JSON.stringify(errors)));
    document.documentElement.appendChild(el);
  }
  window.addEventListener('load', function () { setTimeout(dump, 2500); });
})();
</script>
"""


def check_page(work, record):
    page = MOD / UI_HTML
    if not page.is_file():
        missing('headless_page', 'CORE', UI_HTML + ' missing')
        return
    if not (MOD / '96__DevTests' / (PREFIX + 'DevTests__StubBridge__.js')).is_file():
        missing('headless_page', 'CORE', 'no stub bridge in 96__DevTests')
        return
    edge = next((p for p in (r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
                             r'C:\Program Files\Microsoft\Edge\Application\msedge.exe') if os.path.isfile(p)), None)
    if not edge:
        add('headless_page', 'UNVERIFIABLE', 'VALIDATOR', 'Microsoft Edge not found')
        return

    # A throw-away copy of the whole tree (the page builds file paths from its own address), with the
    # error collector first. ?devtest=1 makes the page load CORE's stub bridge itself.
    site = work / 'site' / MODNAME
    shutil.copytree(MOD, site, ignore=shutil.ignore_patterns('95__DevReports', '90__UserData__UserFiles'))
    common = PLUGINS / 'Na__Common__PluginDependencies'
    if common.is_dir():
        for logo in common.glob('*NaCompanyLogo*'):
            (work / 'site' / common.name).mkdir(parents=True, exist_ok=True)
            shutil.copy2(logo, work / 'site' / common.name / logo.name)
    source = read_text(page)
    match = re.search(r'^\s*<head\b[^>]*>', source, re.I | re.M)
    copy = site / UI_HTML
    copy.write_text(source[:match.end()] + '\n' + COLLECTOR + source[match.end():] if match
                    else COLLECTOR + source, encoding='utf-8')
    address = copy.as_uri() + '?devtest=1'

    base = [edge, '--headless', '--disable-gpu', '--no-first-run', '--allow-file-access-from-files',
            '--window-size=560,1000', '--virtual-time-budget=8000', '--user-data-dir=' + str(work / 'edge')]
    try:
        dom = run(base + ['--dump-dom', address], timeout=90).stdout
        shot = SHOT if record else work / 'shot.png'
        before = shot.stat().st_mtime if shot.exists() else 0
        run(base + ['--screenshot=' + str(shot), address], timeout=90)
    except subprocess.TimeoutExpired:
        add('headless_page', 'UNVERIFIABLE', 'VALIDATOR', 'headless Edge timed out')
        return
    found = re.search(r'id="__na_gate__"[^>]*data-errors="([^"]*)"', dom)
    if not found:
        add('headless_page', 'UNVERIFIABLE', 'VALIDATOR', 'the page never reported back from headless Edge', dom[:600])
        return
    from urllib.parse import unquote
    errors = json.loads(unquote(found.group(1)))
    shot_ok = shot.exists() and shot.stat().st_mtime > before
    booted = 'data-na-boot="ready"' in dom
    real, waiting = [], []
    for error in errors:
        if error.startswith('failed to load:') and MODNAME + '/' in error:
            key = unquote(error.split(MODNAME + '/', 1)[1]).split('?')[0]
            if not (MOD / key).is_file():
                if key.startswith('96__DevTests/'):
                    continue                                  # a system's stub is optional
                if owner_of(MOD / key) not in RELEASED:
                    waiting.append(error)
                    continue
        real.append(error.replace(site.as_uri() + '/', ''))
    if real:
        add('headless_page', 'FAIL', 'CORE', '%d console error(s)' % len(real), '\n'.join(real[:30]))
    elif not booted:
        add('headless_page', 'UNVERIFIABLE', 'CORE', 'the page never reached data-na-boot="ready"')
    elif not shot_ok:
        add('headless_page', 'UNVERIFIABLE', 'VALIDATOR', 'no console errors, but no screenshot was written')
    elif waiting:
        add('headless_page', 'UNVERIFIABLE', 'CORE', 'page boots with no errors; %d file(s) not built yet '
            '(not released yet)' % len(waiting), '\n'.join(w.split(MODNAME + '/')[1] for w in waiting), pending=True)
    else:
        add('headless_page', 'PASS', 'CORE', 'page boots with no console errors; screenshot saved')


def reader_links(source):
    reader = LinkReader()
    reader.feed(source)
    return reader.links


# Suites that exercise clipboard code: owner, the line that keeps them off the real one, what was reviewed
CLIPBOARD_GUARDS = {
    PREFIX + 'DevTests__Clipboard__Offline__.rb.test': ('IMAGES', 'CB.define_singleton_method(:na_launch)',
        'Offline suite replaces na_launch (the only way to the runner) before any call; PowerShell only parses'),
    PREFIX + 'DevTests__SpellCheck__Page__.py': ('SPELL', 'add_init_script(CLIPBOARD_STAND_IN)',
        'page test replaces execCommand copy/cut/paste and navigator.clipboard before the page loads'),
    PREFIX + 'DevTests__BlockViewer__Page__.py': ('VIEWER', 'add_init_script(CLIPBOARD_STAND_IN)',
        'BlockViewer page test stands in for execCommand copy/cut/paste and navigator.clipboard on both pages'),
}


def check_clipboard_reach():
    for name, (owner, guard, note) in CLIPBOARD_GUARDS.items():
        path = MOD / '96__DevTests' / name
        if not path.is_file():
            missing('clipboard_reach', owner, name + ' missing')
        elif guard not in read_text(path):
            add('clipboard_reach', 'FAIL', owner, name + ' no longer holds its stand-in: ' + guard)
        else:
            add('clipboard_reach', 'PASS', owner, note)
    reach = re.compile(r'(Control|Meta)\+(Shift\+)?[CXVcxv]\b|execCommand\(\s*[\\\'"]+(copy|cut|paste)|navigator\.clipboard|'
                       r'clipboard-(read|write)|Set-Clipboard|SetClipboardData|pyperclip|win32clipboard')
    for path in sorted((MOD / '96__DevTests').glob('*.py')):
        if path.name in CLIPBOARD_GUARDS:
            continue
        source = read_text(path)
        owner = suite_owner(path.name)
        hits = sorted({m.group() for m in reach.finditer(source)})
        stand_in = re.search(r'add_init_script\(\s*\w*CLIPBOARD\w*', source)
        if hits and not stand_in:
            add('clipboard_reach', 'FAIL', owner, '%s can reach the real clipboard with no stand-in' % path.name,
                '\n'.join(hits))
        else:
            add('clipboard_reach', 'PASS', owner, '%s: %s' % (path.name, 'stand-in loaded before the page' if stand_in
                                                              else 'no route to the clipboard found'))


def check_team_tests(work):
    """Runs the owners' own offline suites: node for DevTests__<System>__.js, su_ruby for *.rb.test."""
    tests = MOD / '96__DevTests'
    if not tests.is_dir():
        return
    scripts = skill_scripts()
    # Only suites the VALIDATOR has read and found harmless run. Anything else could touch the live
    # clipboard, which is Adam's, so a new suite is left alone until it has been read and listed here.
    safe = {PREFIX + 'DevTests__MarkdownRender__.js', PREFIX + 'DevTests__AgentCapture__Suite__.rb.test',
            PREFIX + 'DevTests__SpellCheck__.js', PREFIX + 'DevTests__Core__.js',
            PREFIX + 'DevTests__Core__Suite__.rb.test', PREFIX + 'DevTests__ViewAndShare__Suite__.rb.test',
            PREFIX + 'DevTests__SpellCheck__Suite__.rb.test', PREFIX + 'DevTests__SpellCheck__Benchmark__.js',
            PREFIX + 'DevTests__ImageStore__Suite__.rb.test', PREFIX + 'DevTests__ImageStore__Page__.py',
            PREFIX + 'DevTests__SpellCheck__Page__.py',
            PREFIX + 'DevTests__Clipboard__Offline__.rb.test',
            # 1.0.2: read 10-Dec-2026
            PREFIX + 'DevTests__BlockViewer__.js', PREFIX + 'DevTests__BlockViewer__Page__.py',
            PREFIX + 'DevTests__EditorCards__.js', PREFIX + 'DevTests__EditorCards__Page__.py'}
    for path in sorted(tests.rglob('*')):
        is_suite = (path.name.endswith('.rb.test') or path.suffix == '.py' or
                    (path.suffix == '.js' and not re.search(r'Stubs?_|StubBridge|SelfTest', path.name)))
        if is_suite and path.name not in safe and path.name != PREFIX + 'DevTests__Clipboard__Suite__.rb.test':
            owner = suite_owner(path.name)
            add('team_tests', 'UNVERIFIABLE', owner, '%s not yet read by the VALIDATOR: not run%s' % (
                path.name, '' if owner in RELEASED else ' (not released yet)'), pending=owner not in RELEASED)
    suites = [p for p in sorted(tests.rglob('*')) if p.name in safe]
    started, moved = clipboard_counter(), []
    for suite in suites:
        if suite.name in CLIPBOARD_GUARDS and CLIPBOARD_GUARDS[suite.name][1] not in read_text(suite):
            add('team_tests', 'UNVERIFIABLE', 'ANY', '%s lost its clipboard stand-in: not run' % suite.name)
            continue
        owner = suite_owner(suite.name)
        if suite.name == PREFIX + 'DevTests__SpellCheck__Page__.py':
            # Reviewed again on 10-Dec-2026: a stand-in replaces every clipboard route before the page loads
            if 'add_init_script(CLIPBOARD_STAND_IN)' not in read_text(suite):
                add('team_tests', 'UNVERIFIABLE', owner, '%s lost its clipboard stand-in: not run' % suite.name)
                continue
            command = [sys.executable, '-B', str(suite), '--shot', str(work / 'spell.png')]
        elif suite.suffix == '.py':
            command = [sys.executable, '-B', str(suite), str(work / 'shots')]
        elif suite.suffix == '.js':
            command = [shutil.which('node') or 'node', str(suite)]
        else:
            command = [sys.executable, str(scripts / 'su_ruby.py'), 'run', str(suite), '--harness',
                       str(scripts.parent / 'assets' / 'offline-ruby-harness'), '--modules-root', str(MOD),
                       '--log', str(work / (suite.stem + '.log'))]
        # Anything on this PC can move the counter. A suite that sees it move runs once more; every move
        # is recorded, and a second one is a FAIL.
        try:
            for attempt in (1, 2):
                before = clipboard_counter()
                out = run(command, timeout=180)
                after = clipboard_counter()
                if after == before:
                    break
                counter_moved(suite.name, attempt, before, after)
                if attempt == 2:
                    moved.append(suite.name)
        except subprocess.TimeoutExpired:
            add('team_tests', 'UNVERIFIABLE', owner, '%s timed out' % suite.name)
            continue
        text = (out.stdout + out.stderr).strip()
        tail = text.splitlines()[-1] if text else '(no output)'
        # Some suites exit 0 with failures, so the printed lines are read too
        failed = out.returncode != 0 or re.search(r'^\s*(FAIL\b|not ok\b)|\b[1-9]\d* fail', text, re.M | re.I)
        add('team_tests', 'FAIL' if failed else 'PASS', owner, '%s: %s' % (suite.name, tail[:120]),
            text[-1500:] if failed else '')
    if not moved:
        add('clipboard_counter', 'PASS', 'ALL', 'no suite moved the Windows clipboard counter on both runs (%d suites, %s -> %s)'
            % (len(suites), started, clipboard_counter()))


def suite_owner(name):
    return next((o for key, o in (('MarkdownRender', 'MARKDOWN'), ('AgentCapture', 'CAPTURE'),
                                  ('SpellCheck', 'SPELL'), ('ImageStore', 'IMAGES'), ('Clipboard', 'IMAGES'),
                                  ('ViewAndShare', 'SHARE'), ('BlockViewer', 'VIEWER')) if key in name), 'CORE')


def clipboard_counter():
    """Windows' own change counter. The clipboard's contents are never read."""
    import ctypes
    return ctypes.windll.user32.GetClipboardSequenceNumber()

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | 1.0.2 Editor Cards Checks
# -----------------------------------------------------------------------------

# Lines read and found not to read the note's content: (file name, text the line holds)
TEXTAREA_ALLOWED = [
    ('SpellCheck__Engine__.js', 'field.selectionStart !== field.selectionEnd'),          # typing grace, contract 4.1
    ('SpellCheck__Engine__.js', 'field.selectionEnd !== Na__SpellCheck__State.LastEditCaret'),
    ('SpellCheck__Engine__.js', 'return field.selectionEnd;'),
    ('SpellCheck__Engine__.js', 's.LastEditCaret = (NS.Editor && NS.Editor.element)'),
    ('SpellCheck__ContextMenu__.js', 'box.setRangeText(text, box.selectionStart'),       # other text boxes only
    ('SpellCheck__ContextMenu__.js', 'isEditor ? ctx.selection.start : box.selectionStart'),
    ('SpellCheck__ContextMenu__.js', 'isEditor ? ctx.selection.end   : box.selectionEnd'),
    # Read 10-Dec-2026 after CORE's hand-back:
    ('SpellCheck__ContextMenu__.js', 'isEditor ? NS.Editor.getText().slice(start, end) : box.value.slice'),  # box.value: other boxes only
    ('SpellCheck__ContextMenu__.js', 'enabled : box.value.length > 0'),                  # empty or not, never the content
    ('SpellCheck__ContextMenu__.js', "typeof NS.Editor.getSelection === 'function' ? NS.Editor.getSelection() :"),  # fallback; the editor exports getSelection
]


def check_textarea_reads():
    """Nobody outside 10__Core__Editor reads the note field's value or selection (contract 4.1)."""
    member = r'\.(value|selectionStart|selectionEnd)\b'
    direct = re.compile(r'\b\w*[Ee]ditor\.element\s*' + member)
    alias = re.compile(r'\b(?:const|let|var)\s+(\w+)\s*=[^;\n]*(?:\b\w*[Ee]ditor\.element\b|__Field\(\))')
    function = re.compile(r'^\s{0,4}(async\s+)?function\b')
    hits = []
    for path in tree_files():
        key = rel(path)
        if not key.startswith(SRC) or key.startswith(SRC + '10__Core__Editor/') or path.suffix != '.js':
            continue
        names = {}
        for number, line in enumerate(read_text(path).splitlines(), 1):
            if function.match(line):
                names = {}
            code = line.split('// <--')[0]
            if code.lstrip().startswith(('//', '*')):
                continue
            found = alias.search(code)
            if found:
                names[found.group(1)] = True
            if direct.search(code) or any(re.search(r'(?<![\w.])%s%s' % (re.escape(n), member), code) for n in names):
                if not any(path.name.endswith(f) and t in line for f, t in TEXTAREA_ALLOWED):
                    hits.append('%s:%d %s' % (key, number, line.strip()[:150]))
    if not hits:
        add('textarea_reads', 'PASS', 'CORE', 'no note-field value or selection read outside the editor core')
    else:
        released = 'CORE' in RELEASED
        add('textarea_reads', 'FAIL' if released else 'UNVERIFIABLE', 'CORE',
            '%d direct read(s) of the note field outside 10__Core__Editor%s' % (
                len(hits), '' if released else ' (not released yet)'), '\n'.join(hits), pending=not released)


def check_icons():
    folder = MOD / '01__AppAssets__SketchUpNotepad'
    wanted = [MOD / k for k, o in CONTRACT_FILES.items() if o == 'DESIGN']
    present = [p for p in wanted if p.is_file()]
    if len(present) < len(wanted):
        missing('card_icons', 'DESIGN', '%d of 3 card icons present' % len(present))
    if not present:
        return
    linter = next((p for p in (
        Path.home() / '.claude' / 'skills' / 'vector-graphic-artist' / 'scripts' / 'lint_svg.py',
        Path('D:/08__Cloud__Repo__AgentSkills__Private/09-vector-graphic-artist/vector-graphic-artist/scripts/lint_svg.py'))
        if p.is_file()), None)
    problems, warnings = [], []
    for path in sorted(set(present + list(folder.glob('*.svg')))):
        source = read_text(path)
        box = re.search(r'<svg\b[^>]*\bviewBox\s*=\s*"([^"]*)"', source)
        if not box or box.group(1).split() != ['0', '0', '1024', '1024']:
            problems.append('%s: viewBox is %s, not 0 0 1024 1024' % (path.name, box.group(1) if box else 'missing'))
        if '#172b3a' not in source.lower():
            problems.append('%s: the literal #172b3a is not in the file' % path.name)
        if linter:
            out = run([sys.executable, '-B', str(linter), str(path), '--profile', 'app-icon'])
            if out.returncode == 1:
                warnings.append((out.stdout + out.stderr)[-600:])
            elif out.returncode != 0:
                problems.append('%s: lint_svg app-icon exit %d\n%s' % (path.name, out.returncode,
                                                                       (out.stdout + out.stderr)[-600:]))
    if not linter:
        add('card_icons', 'UNVERIFIABLE', 'VALIDATOR', 'lint_svg.py not found')
    if problems:
        add('card_icons', 'FAIL', 'DESIGN', '%d icon problem(s)' % len(problems), '\n'.join(problems))
    elif linter:
        add('card_icons', 'PASS', 'DESIGN', '%d icon(s): app-icon lint, #172b3a, 1024 viewBox; %d with warnings'
            % (len(present), len(warnings)), '\n'.join(warnings))


def check_version():
    constants = MOD / _n(SRC + '02__AppData/', 'AppData__Constants__.rb')
    found = re.search(r"\bNA_VERSION\s*=\s*'([^']+)'", read_text(constants))
    version = found.group(1) if found else 'none'
    log = read_text(MOD / (PREFIX + 'DEVLOG__.md'))
    entries = len(re.findall(r'^## Version 1\.0\.2\b', log, re.M))
    manifest = re.search(r"\bVersion\s*:\s*['\"]([^'\"]+)['\"]", read_text(MOD / UI_HTML))
    bad = []
    if version != '1.0.2':
        bad.append('NA_VERSION is %s' % version)
    if entries != 1:
        bad.append('DEVLOG has %d "## Version 1.0.2" entries (one wanted)' % entries)
    if manifest and manifest.group(1) != '1.0.2':
        bad.append('the HTML manifest Version is %s' % manifest.group(1))
    if bad:
        missing('version_102', 'CORE', '; '.join(bad))
    else:
        add('version_102', 'PASS', 'CORE', 'VERSION 1.0.2 and one DEVLOG 1.0.2 entry')


SAMPLE_NOTE = '\n'.join([
    'GATE SAMPLE NOTE  =  BYTE FOR BYTE',
    '',
    '- a list line with trailing spaces   ',
    '\tA tabbed line, a pound sign \u00a3, a degree 90\u00b0 and an emoji \U0001F642',
    '![Front gable](nbimg:IMG_8b2d4e10)',
    '![](nbimg:IMG_00000001)',
    '![Two on](nbimg:IMG_00000002) one line ![x](nbimg:IMG_00000003)',
    '',
    '#### Camera Capture: Front, 10-Dec-2026 09:00',
    '```json',
    '{',
    '    "Camera__EyeMm"    : [ 1200, -5400, 1650 ]',
    '}',
    '```',
    '#### Objects for Agents: 1 object',
    '```json',
    '[ { "Object__Name" : "Wall - Front" } ]',
    '```',
    '#### Camera Capture: heading with no fence',
    'plain text under it',
    '',
    '#### Objects for Agents: never closed',
    '```json',
    '{ "open" : true',
    '',
    '',
    'LAST LINE'])


def check_byte_identity(work, attempt=1):
    """A sample note loaded, saved, typed in and saved again must reach Ruby byte for byte."""
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        add('byte_identity', 'UNVERIFIABLE', 'VALIDATOR', 'Playwright not installed')
        return
    site = work / 'bytes' / MODNAME
    shutil.copytree(MOD, site, ignore=shutil.ignore_patterns('95__DevReports', '90__UserData__UserFiles'))
    stand_in = ('Object.defineProperty(Navigator.prototype, "clipboard", { get : () => ({ readText : () => '
                'Promise.resolve(""), writeText : () => Promise.resolve() }), configurable : true });')
    seen, errors = {}, []
    before = clipboard_counter()
    with sync_playwright() as p:
        browser = p.chromium.launch(channel='msedge', headless=True)
        page = browser.new_page(viewport={'width': 560, 'height': 1000})
        page.add_init_script(stand_in)
        page.on('pageerror', lambda e: errors.append(str(e)))
        page.goto((site / UI_HTML).as_uri() + '?devtest=1')
        page.wait_for_selector('html[data-na-boot="ready"]', state='attached', timeout=20000)
        page.wait_for_timeout(400)
        page.evaluate('note => window.Na__NotepadStub.switchModel("GATE", note)', SAMPLE_NOTE)
        page.wait_for_timeout(600)
        save = '() => { window.Na__Notepad.Editor.saveNow(); }'
        for step in ('loaded then saved', 'typed, deleted, then saved'):
            if step.startswith('typed'):
                page.evaluate('() => window.Na__Notepad.Editor.element.focus()')
                page.keyboard.press('Control+End')
                page.keyboard.type('x')
                page.wait_for_timeout(200)
                page.keyboard.press('Backspace')
                page.wait_for_timeout(300)
            page.evaluate(save)
            page.wait_for_timeout(400)
            seen[step] = page.evaluate('() => ({ saved : window.Na__NotepadStub.saved, '
                                       'text : window.Na__Notepad.Editor.getText(), '
                                       'cards : window.Na__Notepad.Cards ? window.Na__Notepad.Cards.list().length : null })')
        browser.close()
    bad = []
    for step, got in seen.items():
        for what in ('saved', 'text'):
            if got[what] != SAMPLE_NOTE:
                a, b = SAMPLE_NOTE, got[what] or ''
                at = next((i for i, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
                bad.append('%s: %s differs at offset %d (%d chars in, %d out): wanted %r got %r' % (
                    step, 'what Ruby received' if what == 'saved' else 'getText()', at, len(a), len(b),
                    a[at:at + 40], b[at:at + 40]))
    cards = seen['loaded then saved']['cards']
    note = 'no cards module yet' if cards is None else '%d card(s) folded' % cards
    after = clipboard_counter()
    if after != before:
        counter_moved('byte-identity check', attempt, before, after)
        if attempt == 1:
            shutil.rmtree(site, ignore_errors=True)
            return check_byte_identity(work, 2)
    if bad or errors:
        add('byte_identity', 'FAIL' if 'CORE' in RELEASED else 'UNVERIFIABLE', 'CORE',
            'the stored note is not byte-identical, or the page threw%s' % ('' if 'CORE' in RELEASED else ' (not released yet)'),
            '\n'.join(bad + errors), pending='CORE' not in RELEASED)
    else:
        add('byte_identity', 'PASS', 'CORE', 'sample note byte-identical after load/save and after typing; %s' % note)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Error Console
# -----------------------------------------------------------------------------

MARKER = '<!-- RUNS: newest first -->'
HEADER = ('# Na SketchUp Notepad: Validator Error Console\n\n'
          'Kept by `VALIDATOR__NotepadUpgrade__QualityControl`. A FAIL stands until its owner fixes it or Adam\n'
          'waives it in his own words. UNVERIFIABLE counts as FAIL at the finish; "not released yet" is only waiting.\n\n'
          + MARKER + '\n')


def write_console(label):
    now = datetime.datetime.now()
    stamp = now.strftime('%d-%b-%Y %H:%M')
    count = {s: sum(1 for r in RESULTS if r['status'] == s) for s in ('PASS', 'FAIL', 'UNVERIFIABLE')}
    block = ['', '## %s | %s' % (stamp, label), '',
             'Released: %s. %d PASS, %d FAIL, %d UNVERIFIABLE.' % (
                 ', '.join(sorted(RELEASED)) or 'nobody', count['PASS'], count['FAIL'], count['UNVERIFIABLE']), '',
             '| Time | Release | Check | Result | Owner | Summary |', '|---|---|---|---|---|---|']
    for r in sorted(RESULTS, key=lambda r: {'FAIL': 0, 'UNVERIFIABLE': 1, 'PASS': 2}[r['status']]):
        block.append('| %s | %s | %s | %s | %s | %s |' % (
            now.strftime('%H:%M'), label, r['check'], r['status'], r['owner'], r['summary'].replace('|', '/')))
    for r in RESULTS:
        if r['evidence'] and (r['status'] == 'FAIL' or (r['status'] == 'UNVERIFIABLE' and not r['pending'])):
            block += ['', '**%s %s (%s)**' % (r['status'], r['check'], r['owner']), '', '```text', r['evidence'], '```']
    old = CONSOLE.read_text(encoding='utf-8') if CONSOLE.exists() else HEADER
    head, _, tail = old.partition(MARKER)
    CONSOLE.write_text(head + MARKER + '\n' + '\n'.join(block) + '\n' + tail, encoding='utf-8', newline='\n')

# endregion -------------------------------------------------------------------


def main():
    parser = argparse.ArgumentParser(description='Validator gate for the SketchUp Notepad upgrade.')
    parser.add_argument('--release', default='unlabelled run')
    parser.add_argument('--released', default='', help='CORE,SPELL,IMAGES,SHARE,MARKDOWN,CAPTURE,VIEWER,DESIGN')
    parser.add_argument('--no-record', action='store_true')
    parser.add_argument('--later', default='', help='File names a released owner has not delivered yet (comma list).')
    parser.add_argument('--running', default='', help='Our sessions busy during this run, for clipboard counter rows.')
    args = parser.parse_args()
    RUNNING[0] = args.running or RUNNING[0]
    RELEASED.update(x.strip().upper() for x in args.released.split(',') if x.strip())

    LATER.update(x.strip() for x in args.later.split(',') if x.strip())

    work = Path(tempfile.mkdtemp(prefix='na_notepad_gate_'))
    try:
        checks = [lambda: check_ruby(work), check_js, check_json, check_names, check_placement, check_git,
                  check_loader, check_vendor, check_urls, check_html_links,
                  lambda: check_page(work, not args.no_record), lambda: check_team_tests(work), check_powershell,
                  lambda: check_test_files(work), check_clipboard_reach, check_textarea_reads, check_icons,
                  check_version, lambda: check_byte_identity(work)]
        names = ['ruby', 'js_syntax', 'json_parse', 'names', 'placement', 'git', 'one_loader', 'vendor_lock',
                 'no_remote_urls', 'html_links', 'headless_page', 'team_tests', 'ps1_syntax', 'test_syntax', 'clipboard_reach',
                 'textarea_reads', 'card_icons', 'version_102', 'byte_identity']
        for name, check in zip(names, checks):
            try:
                check()
            except Exception as error:                        # one broken check must not hide the others
                add(name, 'UNVERIFIABLE', 'VALIDATOR', 'the check itself crashed: %r' % error)
    finally:
        shutil.rmtree(work, ignore_errors=True)

    for r in RESULTS:
        print('%-12s %-17s %-9s %s' % (r['status'], r['check'], r['owner'], r['summary']))
        if r['evidence'] and r['status'] != 'PASS':
            print('    ' + r['evidence'].replace('\n', '\n    ')[:1500])
    fails = sum(1 for r in RESULTS if r['status'] == 'FAIL')
    speak = sum(1 for r in RESULTS if r['status'] != 'PASS' and not r['pending'])
    print('== %d FAIL; %d result(s) to speak about.' % (fails, speak))
    if not args.no_record:
        write_console(args.release)
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main())
