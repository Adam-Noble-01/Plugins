"""Planted faults for the Markup tool: proves each suite check catches the fault it is there for.

python tests/markup_planted_faults.py [--only N] [--from N]

Each fault is one or more small edits to a COPY of the module in a temp folder
(the live files are never touched). The suite that owns the behaviour must then
FAIL; a fault that still passes is reported as MISSED, and one that stops the suite
without a failed check as CRASHED (a crash proves nothing), and the script exits 1.
Suites: tests/markup.ui.test.js ('markup'), tests/markup_looks.ui.test.js
('looks', the pen and highlighter looks ported from IdeaSpace on 11-Dec-2026),
tests/markup_registry.ui.test.js ('registry', the pill's slot for other
tools) and tests/markup_annotation.ui.test.js ('annotation', IdeaSpace's
leader and eraser), in headless Chrome through Python's Playwright driver; and
tests/markup_persistence.rb.test ('persistence', the model's side, schema 2
and Forget) on SketchUp's own Ruby. A fault edits the markup script unless it
names another file.
"""
import argparse
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

MODULE = Path(__file__).resolve().parent.parent
JS = 'Na__Noble3dModellingTools__ImageCarousel__MarkupTool__.js'
CHROME = r'C:\Program Files\Google\Chrome\Application\chrome.exe'
SUITES = {
    'markup'   : 'markup.ui.test.js',
    'looks'    : 'markup_looks.ui.test.js',
    'registry' : 'markup_registry.ui.test.js',
    'annotation' : 'markup_annotation.ui.test.js',
    'persistence': 'markup_persistence.rb.test',
}
RB = 'Na__Noble3dModellingTools__ImageCarousel__MarkupPersistence__.rb'

# (suite, what it breaks, [(old text, new text), ...][, file]) in the markup script, or the file named
FAULTS = [
    ('markup', 'the highlighter laid on, not multiplied over the photo',
     [("var NA_HL_BLEND     = 'multiply';", "var NA_HL_BLEND     = 'source-over';")]),
    ('looks', 'the highlighter at the old 0.42, not IdeaSpace\'s 0.55',
     [("var NA_HL_ALPHA     = 0.55;", "var NA_HL_ALPHA     = 0.42;")]),
    ('looks', 'the highlighter drawn over the ink',
     [("            Na__ImageViewerMarkup__DrawHighlights(ctx, highlights, m);\n            if (pens.length || notes.length) {",
       "            if (pens.length || notes.length) {"),
      ("                notes.forEach(function(item) { ctx.globalAlpha = item.fade; Na__ImageViewerMarkup__DrawNote(ctx, item.s); });\n                ctx.restore();\n            }",
       "                notes.forEach(function(item) { ctx.globalAlpha = item.fade; Na__ImageViewerMarkup__DrawNote(ctx, item.s); });\n                ctx.restore();\n            }\n            Na__ImageViewerMarkup__DrawHighlights(ctx, highlights, m);")]),
    ('markup', 'the band with round ends, not a chisel',
     [("parts.push({ path: path, stroke: colour, width: width, cap: 'butt', join: 'miter', miter: recipe.MiterLimit });",
       "parts.push({ path: path, stroke: colour, width: width, cap: 'round', join: 'round' });")]),
    ('markup', 'no frayed ends',
     [("[true, false].forEach(function(atStart) {\n            parts.push({ path: Na__ImageViewerMarkup__Fray(",
       "[].forEach(function(atStart) {\n            parts.push({ path: Na__ImageViewerMarkup__Fray(")]),
    ('looks', 'the live highlighter not drawn',
     [("if (na_live) (na_live.k === 'hl' ? highlights : pens).push({ s: na_live, live: true, fade: 1 });",
       "if (na_live && na_live.k !== 'hl') pens.push({ s: na_live, live: true, fade: 1 });")]),
    ('looks', 'the live stroke\'s box kept from its first point (draws only its start)',
     [("if (s.bb && s !== na_live) return s.bb;", "if (s.bb) return s.bb;"),
      ("if (s !== na_live) s.bb = bb;", "s.bb = bb;")]),
    ('looks', 'Technical drawn as Digital',
     [("            else if (s.t === 'technical')     parts = Na__ImageViewerMarkup__LookTechnical(points, m, s.c, NA_RECIPES.Technical);\n", "")]),
    ('looks', 'the Sketchy wobble not seeded by the points (a reload redraws it differently)',
     [("var seed = s.seed || Na__ImageViewerMarkup__LookSeed(s.p);", "var seed = s.seed || ((Math.random() * 4294967295) >>> 0) || 1;")]),
    ('looks', 'no smoothing',
     [("            s.p = Na__ImageViewerMarkup__Average(s.p, NA_SMOOTH_PASSES);\n", "")]),
    ('looks', 'the points not rounded to 0.01 px at finish',
     [("        s.p = s.p.map(Na__ImageViewerMarkup__Round);\n", "")]),
    ('looks', 'Shift ignored by the pen and the highlighter',
     [("if (NA_STRAIGHT_KINDS[na_live.k] && straight) {", "if (false) {"),
      ("if (NA_STRAIGHT_KINDS[s.k] && straight && img) {", "if (false) {")]),
    ('markup', 'the weight (mm) not kept on a stroke',
     [("m: ink.mm, p: [img.x, img.y] };", "p: [img.x, img.y] };")]),
    ('looks', 'the pen type not kept on a stroke',
     [("        if (na_tool === 'pen' && ink.type !== 'digital') na_live.t = ink.type;\n", "")]),
    ('looks', 'the type not sent to the model',
     [("                if (s.t === 'technical' || s.t === 'sketchy') out.t = s.t;\n", "")]),
    ('looks', 'the weight not read back from the model',
     [("            if (mm > 0 && isFinite(mm)) stroke.m = mm;\n", "")]),
    ('looks', 'the Part eraser\'s pieces lose the type and weight',
     [("        if (s.m > 0) q.m = s.m;\n        if (s.t) q.t = s.t;\n", "")]),
    ('looks', 'an old stroke with no weight drawn at 1 mm, not the default',
     [("var m = s.m > 0 ? s.m : (NA_DEFAULT_MM[s.k] || 0.7);", "var m = s.m > 0 ? s.m : 1;")]),
    ('markup', 'the pen drawn half transparent',
     [("                ctx.strokeStyle = part.stroke;\n", "                ctx.strokeStyle = part.stroke;\n                ctx.globalAlpha = 0.5;\n")]),
    ('markup', 'the pen not IdeaSpace\'s Navy by default',
     [("var na_pen         = { colour: '#172b3a'", "var na_pen         = { colour: '#1b1f24'")]),
    ('markup', 'the options\' sample not drawn',
     [("        Na__ImageViewerMarkup__DrawSample(Na__ImageViewerMarkup__El('naImageViewer_markupSample'));\n", "")]),
    ('looks', 'the pen\'s weights not offered',
     [("html += Na__ImageViewerMarkup__WeightRow(pen ? NA_PEN_WEIGHTS : NA_HL_SIZES, ink.mm, !pen, pen ? 'Weight' : 'Size');", "html += Na__ImageViewerMarkup__WeightRow(pen ? NA_PEN_WEIGHTS.slice(0, 3) : NA_HL_SIZES, ink.mm, !pen, pen ? 'Weight' : 'Size');")]),
    ('registry', 'a pill tool\'s key not routed',
     [("        if      (pillTool)  Na__ImageViewerMarkup__SetTool(pillTool);\n        else if (k === 'p')", "        if (k === 'p')")]),
    ('registry', 'Esc not offered to the pill tool first',
     [("if (na_registered[na_tool] && !na_flyoutOpen && Na__ImageViewerMarkup__CallRegistered(na_tool, 'escape') === true) return;", "")]),
    ('registry', 'a throwing pill tool breaks the pill',
     [("        try { return def[what](arg); }\n        catch (e) { return undefined; }", "        return def[what](arg);")]),
    ('registry', 'a pill tool\'s marks do not light the dot (hasMarks ignored)',
     [("            if (Na__ImageViewerMarkup__CallRegistered(ids[i], 'hasMarks', key) === true) return true;\n", "")]),
    ('looks', 'a snapshot\'s highlighter laid on plainly (no blend with the photo)',
     [("            if (photo && Na__ImageViewerMarkup__DrawHighlightsBlended(ctx, strokes, full, photo)) return;\n", "")]),
    ('looks', 'a photo that would taint the snapshot is laid on it anyway',
     [("            bctx.getImageData(0, 0, 1, 1);\n", "")]),
    ('registry', 'a claim by the pill tool\'s own name closes the pill',
     [("        if (id && na_active) {", "        if (false) {")]),
    # ------------------------------------------------------------ M3: annotations, the eraser's fade, forgetting
    ('annotation', 'A does not choose the Annotation',
     [("        else if (k === 'a') Na__ImageViewerMarkup__SetTool('annotation');\n", "")]),
    ('annotation', 'letters typed in a note are taken as shortcuts',
     [("        var tag = e.target && e.target.tagName;\n        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;\n        if (e.ctrlKey || e.metaKey || e.altKey) return;\n        var k = e.key ? e.key.toLowerCase() : '';\n        var handled = true;\n        var pillTool",
       "        var tag = e.target && e.target.tagName;\n        if (tag === 'INPUT' || tag === 'SELECT') return;\n        if (e.ctrlKey || e.metaKey || e.altKey) return;\n        var k = e.key ? e.key.toLowerCase() : '';\n        var handled = true;\n        var pillTool")]),
    ('annotation', 'the words always to the right of the point (no handing)',
     [("var side = (at.x - tip.x) < -1e-6 ? -1 : 1;", "var side = 1;")]),
    ('annotation', 'a Technical note drawn curved',
     [("        if (a.t === 'technical') {\n            add(p0.x, p0.y);", "        if (false) {\n            add(p0.x, p0.y);")]),
    ('annotation', 'the words not drawn',
     [("            L.lines.forEach(function(line) { if (line.text) ctx.fillText(line.text, line.x, line.y); });\n", "")]),
    ('annotation', 'the box\'s opacity ignored',
     [("            ctx.globalAlpha = base * (a.bo > 0 ? a.bo : 1);", "            ctx.globalAlpha = base;")]),
    ('annotation', 'Esc while typing keeps the note',
     [("                e.preventDefault();\n                Na__ImageViewerMarkup__AbandonEdit();", "                e.preventDefault();\n                Na__ImageViewerMarkup__CommitEdit();")]),
    ('annotation', 'a note with no words is made',
     [("            if (empty) { na_core.requestDraw(); return; }\n", "")]),
    ('annotation', 'an option chosen while typing not given to the note',
     [("            na_edit.rec = Na__ImageViewerMarkup__Restyled(na_edit.rec);\n", "")]),
    ('annotation', 'a move with no undo step of its own',
     [("        list[mv.index] = mv.orig;\n        na_core.pushHistory();\n        list[mv.index] = moved;", "        list[mv.index] = moved;")]),
    ('annotation', 'moving the words drags the point too',
     [("            p = [o[0], o[1], at.x, at.y];", "            p = [o[0] + dx, o[1] + dy, at.x, at.y];")]),
    ('annotation', 'the eraser takes a mark at once, with no fade',
     [("            } else if (doomed && doomed.indexOf(s) < 0) {\n                doomed.push(s);\n                faded = true;\n            }",
       "            } else {\n                Na__ImageViewerMarkup__BeginErase();\n                list.splice(i, 1);\n                changed = true;\n            }")]),
    ('annotation', 'a mark the eraser touched drawn at full strength',
     [("var item = { s: s, fade: doomed && doomed.indexOf(s) >= 0 ? NA_FADE : 1 };", "var item = { s: s, fade: 1 };")]),
    ('annotation', 'Esc while erasing takes the faded marks',
     [("        if (na_erase) na_erase.doomed = [];\n", "")]),
    ('annotation', 'the eraser passes over notes',
     [("var hit = note ? !!Na__ImageViewerMarkup__NoteHit(s, img, r) :", "var hit = note ? false :")]),
    ('annotation', 'notes not read back from the model',
     [("            if (raw && raw.k === 'an') {", "            if (raw && raw.k === 'an' && false) {")]),
    ('annotation', 'a forgotten picture not listened for',
     [("        if (typeof na_core.onImageForgotten === 'function') na_core.onImageForgotten(Na__ImageViewerMarkup__OnForgotten);\n", "")]),
    ('annotation', 'a forgotten picture keeps its marks here (the model\'s come back hidden)',
     [("        delete na_marksByKey[key];\n        delete na_storedByKey[key];\n        delete na_sizeByKey[key];", "        delete na_storedByKey[key];\n        delete na_sizeByKey[key];")]),
    ('persistence', 'the model still written at schema 1',
     [("        NA_STATE_SCHEMA    = 2 ", "        NA_STATE_SCHEMA    = 1 ")], RB),
    ('persistence', 'the model drops annotations',
     [("        NA_STROKE_KINDS    = %w[pen hl an].freeze", "        NA_STROKE_KINDS    = %w[pen hl].freeze")], RB),
    ('persistence', 'the box\'s size not kept',
     [("                note['be'] = stretch if stretch && stretch != 0\n", "")], RB),
    ('persistence', 'Forget leaves the held marks',
     [("            held = !na_pending.delete(key).nil?", "            held = !na_pending[key].nil?")], RB),
    ('persistence', 'Forget drops the held marks before the write (lost when it fails)',
     [("            na_write(model, key, nil) if written\n            held = !na_pending.delete(key).nil?",
       "            held = !na_pending.delete(key).nil?\n            na_write(model, key, nil) if written")], RB),
    ('persistence', 'Copy takes the model\'s older entry over marks still held',
     [("            held = na_pending[from_key]\n            text = if held", "            held = nil\n            text = if held")], RB),
    ('persistence', 'Copy swallows a failing write',
     [("            na_write(model, to_key, text)\n            true", "            begin\n              na_write(model, to_key, text)\n            rescue StandardError\n              return false\n            end\n            true")], RB),
    ('persistence', 'Forget swallows a failing write',
     [("            na_write(model, key, nil) if written\n", "            begin\n              na_write(model, key, nil) if written\n            rescue StandardError\n              nil\n            end\n")], RB),
    # M5 (11-Dec-2026, Adam's live ask): A for the Annotation, M for the markup, Shift for a straight pen.
    ('annotation', 'T still chooses the Annotation, not A',
     [("        else if (k === 'a') Na__ImageViewerMarkup__SetTool('annotation');", "        else if (k === 't') Na__ImageViewerMarkup__SetTool('annotation');")]),
    ('markup', 'M not listened for',
     [("        window.addEventListener('keydown', Na__ImageViewerMarkup__OnKeyM);\n", "")]),
    ('markup', 'M opens the markup on the tool it last had, not the pen',
     [("        Na__ImageViewerMarkup__Open('pen');\n    }", "        Na__ImageViewerMarkup__Open();\n    }")]),
    ('markup', 'M taken from a text field',
     [("        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || (t && t.isContentEditable)) return;", "        if (tag === 'TEXTAREA') return;")]),
    ('markup', 'M taken from editable text',
     [("        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || (t && t.isContentEditable)) return;", "        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;")]),
    ('markup', 'M with Ctrl, Alt or Meta opens the markup',
     [("        if (e.defaultPrevented || e.ctrlKey || e.metaKey || e.altKey) return;", "        if (e.defaultPrevented) return;")]),
    ('markup', 'M heard ahead of the Measure tool, so a typed 1.2m opens the markup',
     [("        window.addEventListener('keydown', Na__ImageViewerMarkup__OnKeyM);", "        window.addEventListener('keydown', Na__ImageViewerMarkup__OnKeyM, true);")]),
    ('looks', 'Shift draws only the highlighter straight, not the pen',
     [("    var NA_STRAIGHT_KINDS = { pen: 1, hl: 1 };", "    var NA_STRAIGHT_KINDS = { hl: 1 };")]),
    ('registry', 'a pill tool may take A or M',
     [("!/^[aehmpt]$/i.test(def.key)", "!/^[ehpt]$/i.test(def.key)")]),
]


def playwright_driver():
    import playwright  # noqa: PLC0415  (only needed here)
    package = Path(playwright.__file__).parent / 'driver' / 'package'
    return package, package.parent / 'node.exe'


def copy_module(dest):
    def skip(_folder, names):
        return [n for n in names if n in ('out', '95__DevReports', '.git')]
    shutil.copytree(MODULE, dest, ignore=skip)


def run_js(root, suite):
    if SUITES[suite].endswith('.rb.test'):
        res = subprocess.run([sys.executable, str(root / 'tests' / 'run_ruby_checks.py'), str(root / 'tests' / SUITES[suite])],
                             capture_output=True, text=True, timeout=600)
        return res.returncode, (res.stdout + res.stderr).strip().splitlines()
    package, node = playwright_driver()
    res = subprocess.run([str(node), str(root / 'tests' / SUITES[suite]), str(package), CHROME],
                         capture_output=True, text=True, timeout=600)
    return res.returncode, (res.stdout + res.stderr).strip().splitlines()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--only', type=int, default=0, help='run fault N only (1-based)')
    parser.add_argument('--from', dest='start', type=int, default=0, help='run faults N onwards')
    args = parser.parse_args()

    missed = 0
    base = Path(tempfile.mkdtemp(prefix='na_markup_faults_'))
    try:
        run = 0
        for number, fault in enumerate(FAULTS, start=1):
            suite, what, edits = fault[0], fault[1], fault[2]
            if (args.only and number != args.only) or number < args.start:
                continue
            run += 1
            root = base / f'f{number:02d}'
            copy_module(root)
            target = root / (fault[3] if len(fault) > 3 else JS)
            text = target.read_text(encoding='utf-8').replace('\r\n', '\n')
            broken = [old for old, _new in edits if text.count(old) != 1]
            if broken:
                print(f'{number:2d}. BROKEN FAULT  {what}: the text to change is found {text.count(broken[0])} times')
                missed += 1
                continue
            for old, new in edits:
                text = text.replace(old, new)
            target.write_text(text, encoding='utf-8', newline='\n')
            code, lines = run_js(root, suite)
            fails = [ln for ln in lines if ln.startswith('FAIL')]   # <-- A check that failed: a suite that crashes proves nothing
            if code != 0 and fails:
                print(f'{number:2d}. caught  {what}: {fails[0][:110]}')
            elif code != 0:
                crash = next((ln for ln in lines if 'Error' in ln and 'save markup to model failed' not in ln), lines[-1] if lines else '')
                print(f'{number:2d}. CRASHED {what}: no check failed, the suite stopped: {crash[:110]}')
                missed += 1
            else:
                print(f'{number:2d}. MISSED  {what}')
                missed += 1
            shutil.rmtree(root, ignore_errors=True)
    finally:
        shutil.rmtree(base, ignore_errors=True)
    print(f'planted faults: {run} planted, {missed} missed')
    return 1 if missed else 0


if __name__ == '__main__':
    sys.exit(main())
