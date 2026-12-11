"""Planted faults for the capture animation (0.9.57): each fault must make its suite fail.

python tests/capture_flight_faults.py [ruby|page|all] [<playwright> <chrome.exe>]

Copies this module folder to %TEMP%\\na_capture_flight_faults (never touches the
real files), plants ONE fault at a time with an exact text swap (the text must
be there once, or the fault itself is reported broken), runs the suite that
should catch it and restores the file. Prints CAUGHT or MISSED per fault; exits
1 if any is missed or broken. The unbroken copy runs first and must pass.
The same method as capture_faults.py, kept apart so each job owns its faults.
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODULE = HERE.parent
P = 'Na__Noble3dModellingTools__ImageCarousel__'

RUBY_FAULTS = [
    ('armed is not its own state', 'CaptureFlightTimeline__.rb', "if armed || t < plan[:t_lift]", "if t < plan[:t_lift]"),
    ('the overlay paints the card under the native card', 'CaptureFlightTimeline__.rb', "c, 1.0) unless plan[:native]", "c, 1.0)"),
    ('the viewport repaints for the whole native flight', 'CaptureFlightTimeline__.rb', "active = plan[:native] ? p < c[:trail_share].to_f : true", "active = true"),
    ('the card does not fade on arrival', 'CaptureFlightTimeline__.rb', "alpha = fade > 0 && p > 1.0 - fade ? (1.0 - p) / fade : 1.0", "alpha = 1.0"),
    ('the texture is never released', 'CaptureFlight__.rb', "view.release_texture(flight[:texture]) if flight[:texture] && view.respond_to?(:release_texture)", "nil"),
    ('the overlay is left switched on', 'CaptureFlight__.rb', "flight[:overlay].enabled = false if flight[:overlay] && (!flight[:overlay].respond_to?(:valid?) || flight[:overlay].valid?)", "nil"),
    ('a veiled page is left veiled when the flight is cut short', 'CaptureFlight__.rb', "if reason != :landed && flight[:phase] == :flying && !flight[:landed]", "if false"),
    ('a paint that raises is not caught', 'CaptureFlight__.rb', "        rescue StandardError => e\n            na_fault('draw', e)", "        rescue ScriptError => e\n            na_fault('draw', e)"),
    ('armed brackets never give up', 'CaptureFlight__.rb', "na_finish(:never_launched) if na_now - flight[:armed_at] > NA_ARMED_LIMIT", "nil"),
    ('faults never switch the animation off', 'CaptureFlight__.rb', "@na_faults += 1", "@na_faults += 0"),
    ('the card is aimed at the dialog\'s corner, not its canvas', 'CaptureFlight__.rb', "x = to[0] + (to[2] - to[0]) * (stage[0] + stage[2]) / 2.0", "x = to[0]"),
    ('a blank grab counts as a picture', 'CaptureFlightNative__.rb', "return false unless data.byteslice(y * stride + x * 3, 3) == first", "return false if data.nil?"),
    ('an older copy\'s bound functions are kept after a reload', 'CaptureFlightNative__.rb', "@na_api    = nil   if @na_api && !@na_api.key?(:PrintWindow)", "@na_api    = nil   if false"),
    ('a flight on the viewport is left in the next picture', 'CaptureFlight__.rb', "            na_finish(:superseded)\n            view.refresh if view && view.respond_to?(:refresh)", "            view.refresh if view && view.respond_to?(:refresh)"),
    ('the viewport is not repainted after a flight is cleared', 'CaptureFlight__.rb', "view.refresh if view && view.respond_to?(:refresh)", "nil"),
    ('the native card ignores the screen scale', 'CaptureFlight__.rb', "scale    = view.vpwidth.to_f > 0 ? device_w / view.vpwidth.to_f : 1.0", "scale    = 1.0"),
]

PAGE_FAULTS = [
    ('the veil does not hide the picture', 'CaptureFlightArrival__.js', "pad.style.background = colour;", "void 0;"),
    ('a veil never landed stays for ever', 'CaptureFlightArrival__.js', "naState.giveUp = window.setTimeout(function () { window.Na__ImageViewer__CaptureFlight__Land({ landingMs: 200 }); }, wait);", "void wait;"),
    ('the veil swallows clicks', 'CaptureFlightArrival__.js', "pointer-events:none;", ""),
    ('the stage is sent on every call', 'CaptureFlightArrival__.js', "if (stage === naState.lastStage) { return; }", ""),
    ('a second flight leaves the first veil', 'CaptureFlightArrival__.js', "        info = info || {};\n        naClear();\n        var wrap = naWrap();", "        info = info || {};\n        var wrap = naWrap();"),
    ('landing 0 still animates', 'CaptureFlightArrival__.js', "if (ms < 1) { naClear(); return true; }", "if (ms < 1) { ms = 400; }"),
    ('the pad does not open', 'CaptureFlightArrival__.js', "pad.style.background  = 'transparent';", "void 0;"),
    ('the card\'s size is not held inside the canvas', 'CaptureFlightArrival__.js', "Math.min(Number(info.cardW) || 300, rect.width * 0.8)", "(Number(info.cardW) || 300)"),
]


def run(cmd, cwd):
    done = subprocess.run(cmd, cwd=str(cwd), capture_output=True, text=True, encoding='utf-8', errors='replace')
    return done.returncode, (done.stdout + done.stderr)


def main():
    which = sys.argv[1] if len(sys.argv) > 1 else 'ruby'
    playwright, chrome = (sys.argv[2], sys.argv[3]) if len(sys.argv) > 3 else (None, None)
    if which in ('page', 'all') and not chrome:
        print('page faults need: <playwright driver package> <chrome.exe>')
        return 2
    work = Path(tempfile.gettempdir()) / 'na_capture_flight_faults'
    shutil.rmtree(work, ignore_errors=True)
    shutil.copytree(MODULE, work, ignore=shutil.ignore_patterns('out', '95__DevReports', '*.png', '*.jpg'))
    (work / 'tests' / 'out').mkdir(exist_ok=True)

    suites = []
    if which in ('ruby', 'all'):
        suites.append((RUBY_FAULTS, [sys.executable, 'tests/run_ruby_checks.py', 'tests/capture_flight.rb.test']))
    if which in ('page', 'all'):
        suites.append((PAGE_FAULTS, ['node', 'tests/capture_flight.ui.test.js', playwright, chrome]))

    bad = 0
    for faults, cmd in suites:
        code, out = run(cmd, work)
        if code != 0:
            print('BROKEN  the unbroken copy fails ' + cmd[-1 if cmd[0] != 'node' else 1])
            print(out[-1500:])
            return 1
        for name, file_name, old, new in faults:
            path = work / (P + file_name)
            text = path.read_text(encoding='utf-8')
            if text.count(old) != 1:
                print('BROKEN  ' + name + ' (its text is there ' + str(text.count(old)) + ' times)')
                bad += 1
                continue
            path.write_text(text.replace(old, new), encoding='utf-8', newline='\n')
            code, out = run(cmd, work)
            path.write_text(text, encoding='utf-8', newline='\n')
            fails = [line for line in out.splitlines() if line.startswith('FAIL')]
            if code != 0:
                print('CAUGHT  ' + name + '  (' + str(len(fails)) + ' checks)')
            else:
                print('MISSED  ' + name)
                bad += 1
    shutil.rmtree(work, ignore_errors=True)
    print('capture_flight_faults: ' + ('all caught' if bad == 0 else str(bad) + ' missed or broken'))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
