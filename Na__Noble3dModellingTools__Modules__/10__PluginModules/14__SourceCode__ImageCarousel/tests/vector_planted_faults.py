"""Planted faults for the Vector tool: proves each suite check catches the fault it is there for.

python tests/vector_planted_faults.py [--only N]

Each fault is one small edit to a COPY of the module in a temp folder (the live
files are never touched). The suite that owns the behaviour must then FAIL; a
fault that still passes is reported as MISSED and the script exits 1.
JS faults run tests/vector.ui.test.js (or, marked 'bake', tests/vector_bake.ui.test.js) in headless Edge (Python's Playwright
driver); Ruby faults run tests/vector_persistence.rb.test on SketchUp 2026's Ruby.
"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

MODULE = Path(__file__).resolve().parent.parent
JS = 'Na__Noble3dModellingTools__ImageCarousel__VectorTool__.js'
RB = 'Na__Noble3dModellingTools__ImageCarousel__VectorPersistence__.rb'
DM = 'Na__Noble3dModellingTools__ImageCarousel__DialogManager__.rb'
EDGE = r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'

# (file, what it breaks, old text, new text)
FAULTS = [
    (JS, 'close radius ignored (no close on the first corner)',
     "if (Na__ImageViewerVector__NearFirst(img)) { Na__ImageViewerVector__Finish(); return; }", ""),
    (JS, 'close tested at 30 px, not 10',
     "var NA_CLOSE_PX      = 10;", "var NA_CLOSE_PX      = 30;"),
    (JS, 'fill drawn solid, not at its opacity',
     "ctx.globalAlpha = g.a;", "ctx.globalAlpha = 1;"),
    (JS, 'no edge drawn',
     "ctx.strokeStyle = g.c;\n        ctx.stroke();", "ctx.strokeStyle = g.c;"),
    (JS, 'default fill 50%, not 25%',
     "var NA_DEFAULT_FILL = 0.25;", "var NA_DEFAULT_FILL = 0.5;"),
    (JS, 'Backspace does not take a corner off',
     "if (na_draft) { if (k === 'Backspace') Na__ImageViewerVector__UndoCorner(); return true; }", "if (na_draft) { return true; }"),
    (JS, 'Enter does not close',
     "if (!na_draft) return false;\n            Na__ImageViewerVector__Finish();", "if (!na_draft) return false;"),
    (JS, 'double-click corner kept twice',
     "if (Math.hypot(p[i] - out[n - 2], p[i + 1] - out[n - 1]) > r) out.push(p[i], p[i + 1]);", "out.push(p[i], p[i + 1]);"),
    (JS, 'Esc does not cancel the polygon in hand',
     "if (na_draft)         { Na__ImageViewerVector__Cancel(); return true; }", ""),
    (JS, 'a closed polygon is not one undo step',
     "na_core.pushHistory();\n        na_polysByKey[key] = list.concat(", "na_polysByKey[key] = list.concat("),
    (JS, 'delete does nothing',
     "na_polysByKey[key] = list.slice(0, na_selected).concat(list.slice(na_selected + 1));", ""),
    (JS, 'recolour ignored',
     "var c = colour || g.c, a = opacity || g.a;", "var c = g.c, a = opacity || g.a;"),
    (JS, 'saved from the centre, not the top-left',
     "p[i]     = Na__ImageViewerVector__Round(g.p[i] + halfW);", "p[i]     = Na__ImageViewerVector__Round(g.p[i]);"),
    (JS, 'read back not scaled to another size',
     "scale = size.w / sw;", "scale = 1;"),
    (JS, 'the polygon in hand is baked into Save Image',
     "if (!exporting) {\n            if (na_draft) {", "if (true) {\n            if (na_draft) {"),
    (JS, 'not drawn at all (no overlay)',
     "na_core.registerOverlay(Na__ImageViewerVector__Render);", ""),
    (JS, 'not forgotten with its image',
     "delete na_polysByKey[key];\n        delete na_sizeByKey[key];", "delete na_sizeByKey[key];"),
    (JS, 'the model is not asked for the folder',
     "window.sketchup.vector_load(JSON.stringify(fresh));", ""),
    (RB, 'Flush opens no operation',
     "model.start_operation(NA_OPERATION_NAME, true)\n                started = true", "started = false"),
    (RB, 'Forget opens its own operation',
     "na_write(model, key, nil) if written", "(model.start_operation('x', true); na_write(model, key, nil); model.commit_operation) if written"),
    (RB, 'Forget drops what is held before the write (a failed delete loses it)',
     "na_write(model, key, nil) if written\n            held = !na_pending.delete(key).nil?", "held = !na_pending.delete(key).nil?\n            na_write(model, key, nil) if written"),
    (RB, 'Forget leaves held polygons',
     "held = !na_pending.delete(key).nil?", "held = false"),
    (RB, 'colour not checked',
     "colour  = NA_DEFAULT_COLOUR unless colour.match?(NA_COLOUR_PATTERN)", ""),
    (RB, 'opacity not checked',
     "opacity = NA_DEFAULT_OPACITY if opacity.nil? || opacity < NA_MIN_OPACITY", ""),
    (RB, 'a two-corner polygon kept',
     "points.length >= NA_MIN_CORNERS * 2", "points.length >= 4"),
    (RB, 'an empty image keeps its key',
     "dict.delete_key(key)", "dict[key] = ''"),
    (RB, 'capture key not asked first',
     "return helper unless helper.nil?", ""),
    (RB, 'held polygons do not win over the model',
     "text  = held ? held['text'] : (dict.nil? ? nil : dict[key])", "text  = dict.nil? ? nil : dict[key]"),
    (JS, 'G not routed by the pill (no key in the definition)',
     "            key        : 'g',\n", "", 'bake'),
    (JS, 'presets missing from the pill\'s flyout',
     "            flyout     : Na__ImageViewerVector__BuildFlyout,\n", "", 'bake'),
    (DM, 'vector_save skips the dead-key guard (polygons written for a deleted capture)',
     "                next if na_capture_gone?(payload)                           # <-- A's dead-key guard: no polygons for a deleted capture\n", ""),
    (JS, 'a forgotten capture is never asked about again (an undone delete stays blank)',
     "        delete na_askedPaths[key];\n", "", 'bake'),
    (RB, 'Copy opens its own operation (a Duplicate is two undo steps)',
     "            na_write(model, to_key, text)\n            true\n", "            model.start_operation('x', true)\n            na_write(model, to_key, text)\n            model.commit_operation\n            true\n"),
    (RB, 'Copy rescues a failed write (the Duplicate commits half done)',
     "            na_write(model, to_key, text)\n            true\n", "            begin\n              na_write(model, to_key, text)\n            rescue StandardError\n              return false\n            end\n            true\n"),
    (RB, 'Copy ignores what is held (the copy misses unsaved polygons)',
     "            held = na_pending[from_key]\n", "            held = nil\n"),
    (JS, 'polygons still in the model do not count as marks',
     "return !!(stored && Array.isArray(stored.polygons) && stored.polygons.length);", "return false;", 'bake'),
    (JS, 'the dots are not redrawn after a change',
     "        if (key) Na__ImageViewerVector__Send(key);\n        Na__ImageViewerVector__SyncMarkers();\n", "        if (key) Na__ImageViewerVector__Send(key);\n", 'bake'),
    (JS, 'Esc in the pill does not abandon the polygon in hand',
     "            escape     : Na__ImageViewerVector__Escape,\n", "", 'bake'),
]


def playwright_driver():
    import playwright  # noqa: PLC0415  (only needed here)
    package = Path(playwright.__file__).parent / 'driver' / 'package'
    return package, package.parent / 'node.exe'


def copy_module(dest):
    def skip(_folder, names):
        return [n for n in names if n in ('out', '95__DevReports', '.git')]
    shutil.copytree(MODULE, dest, ignore=skip)


def run_js(root, suite='vector.ui.test.js'):
    package, node = playwright_driver()
    res = subprocess.run([str(node), str(root / 'tests' / suite), str(package), EDGE],
                         capture_output=True, text=True, timeout=600)
    return res.returncode, (res.stdout + res.stderr).strip().splitlines()


def run_rb(root):
    env = dict(os.environ, NA_VECTOR_RB=str(root / RB))
    res = subprocess.run([sys.executable, str(MODULE / 'tests' / 'run_ruby_checks.py'), str(root / 'tests' / 'vector_persistence.rb.test')],
                         capture_output=True, text=True, timeout=300, env=env)
    return res.returncode, (res.stdout + res.stderr).strip().splitlines()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--only', type=int, default=0, help='run fault N only (1-based)')
    args = parser.parse_args()

    missed = 0
    base = Path(tempfile.mkdtemp(prefix='na_vec_faults_'))
    try:
        for number, fault in enumerate(FAULTS, start=1):
            name, what, old, new = fault[:4]
            suite = 'vector_bake.ui.test.js' if len(fault) > 4 and fault[4] == 'bake' else 'vector.ui.test.js'
            if args.only and number != args.only:
                continue
            root = base / f'f{number:02d}'
            copy_module(root)
            target = root / name
            text = target.read_text(encoding='utf-8')
            if text.count(old) != 1:
                print(f'{number:2d}. BROKEN FAULT  {what}: the text to change is found {text.count(old)} times')
                missed += 1
                continue
            target.write_text(text.replace(old, new), encoding='utf-8', newline='\n')
            code, lines = run_js(root, suite) if name == JS else run_rb(root)
            fails = [ln for ln in lines if ln.startswith('FAIL') or ln.startswith('ERROR')]
            if code != 0 and fails:
                print(f'{number:2d}. caught  {what}: {fails[0][:110]}')
            else:
                print(f'{number:2d}. MISSED  {what}')
                missed += 1
            shutil.rmtree(root, ignore_errors=True)
    finally:
        shutil.rmtree(base, ignore_errors=True)
    print(f'planted faults: {len(FAULTS) if not args.only else 1} planted, {missed} missed')
    return 1 if missed else 0


if __name__ == '__main__':
    sys.exit(main())
