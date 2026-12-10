"""Offline page check of the Component Editor's half of the Notepad asset link (0.6.13).

Builds a copy of the dialog page (as cet_gallery_smoke.py does) with a
window.sketchup stand-in that answers like Ruby, using the real library result
from this PC, then drives it in headless Edge:
  1. Send to Notepad on a gallery card's right-click menu, with its icon, sends
     { path, is_2d } to Ruby.
  2. RevealAsset (Ruby's push into an open window) leaves the landing page,
     shows the card, rings it, scrolls it into view and says so.
  3. A 2D asset turns 2D on; an asset not found searches by its code.
  4. The Index tab's menu sends too.
  5. A NEW window: the reveal Ruby keeps is asked for at load and applied once
     the library arrives, on the Gallery tab.
Writes screenshots and report.json to a folder in %TEMP% (or argv 1); argv 2
names another library result file. Exit 1 on any problem.

RUN:  python tests/asset_link_page_check.py [screenshot folder] [library result json]
Needs Python Playwright and Edge. Never touches SketchUp; the library result is
the one the Component Editor wrote last (Sketchup.temp_dir).
"""
import json
import os
import re
import sys
import tempfile
from pathlib import Path

from playwright.sync_api import sync_playwright

MOD = Path(__file__).resolve().parents[1]
UI = MOD / '05__UserInterface'
ICONS = MOD / 'UiIcons__DialogIcons'
LAST = Path(sys.argv[2]) if len(sys.argv) > 2 else Path(tempfile.gettempdir()) / 'Na__ComponentEditorTools__LibraryCache' / 'Na__ComponentEditorTools__LibraryLastResult__.json'
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(tempfile.gettempdir()) / 'Na__ComponentEditorTools__AssetLinkShots'
OUT.mkdir(parents=True, exist_ok=True)

STUB = r"""
window.__naCalls = [];
window.__naErrors = [];
window.addEventListener('error', function (e) { window.__naErrors.push(String(e.message) + ' @' + e.filename + ':' + e.lineno); });
(function () {
    var D = __DATA__;
    var PENDING = __PENDING__;
    function later(fn, ms) { setTimeout(fn, ms || 30); }
    function call(name, payload) {
        var f = window[name];
        if (typeof f === 'function') { f(JSON.parse(JSON.stringify(payload))); } else { window.__naCalls.push(['MISSING', name]); }
    }
    var answers = {
        na_componenteditortools_get_icons       : function () { later(function () { call('Na__ComponentEditorTools__ReceiveIcons', D.icons); }); },
        na_componenteditortools_get_taxonomy    : function () { later(function () { call('Na__ComponentEditorTools__ReceiveTaxonomy', D.taxonomy); }); },
        na_componenteditortools_get_gallery     : function () { later(function () { call('Na__ComponentEditorTools__ReceiveGallery', D.gallery); }, 200); },
        na_componenteditortools_get_user_config : function () { later(function () { call('Na__ComponentEditorTools__ReceiveUserConfig', D.config); }); },
        na_componenteditortools_get_index       : function () { later(function () { call('Na__ComponentEditorTools__ReceiveIndex', D.gallery); }); },
        na_componenteditortools_take_pending_reveal : function () {                 // <-- Ruby's DeliverPendingReveal: at once, before the library
            if (PENDING) call('Na__ComponentEditorTools__RevealAsset', PENDING);
        }
    };
    window.sketchup = new Proxy({}, { get: function (t, name) {
        return function (arg) {
            var parsed = arg;
            try { if (typeof arg === 'string') parsed = JSON.parse(arg); } catch (e) { parsed = arg; }
            window.__naCalls.push([String(name), parsed]);
            if (answers[name]) answers[name](parsed);
        };
    } });
    document.addEventListener('DOMContentLoaded', function () {
        later(function () {
            call('Na__ComponentEditorTools__ReceiveUserConfig', D.config);
            call('Na__ComponentEditorTools__ReceiveTaxonomy', D.taxonomy);
        });
        later(function () { call('Na__ComponentEditorTools__ReceiveGallery', D.gallery); }, 400);   // <-- The library arrives well after the page asked for the reveal
    });
})();
"""


def build_harness(name, entries, library_path, pending):
    folders = sorted({e.get('relative_dir') or '' for e in entries})
    icons = {}
    for svg in sorted(ICONS.glob('Icon__ComponentEditor__*.svg')):
        key = re.sub(r'_+$', '', svg.stem.replace('Icon__ComponentEditor__', ''))
        icons[key] = svg.read_text(encoding='utf-8')
    data = {
        'icons': icons,
        'taxonomy': json.loads((MOD / '07__UserData' / 'Na__ComponentEditorTools__CategoryTaxonomy__.json').read_text(encoding='utf-8')),
        'config': json.loads((MOD / '07__UserData' / 'Na__ComponentEditorTools__UserConfig__.json').read_text(encoding='utf-8')),
        'gallery': {'ok': True, 'library_path': library_path, 'entries': entries, 'folders': folders, 'message': ''},
    }
    html = (UI / 'Na__ComponentEditorTools__UiLayout__.html').read_text(encoding='utf-8')
    stub = STUB.replace('__DATA__', json.dumps(data).replace('</', '<\\/')).replace('__PENDING__', json.dumps(pending))
    html = html.replace('<head>', '<head>\n    <base href="' + UI.as_uri() + '/">', 1)
    marker = '<script src="Na__ComponentEditorTools__UiBridge__.js"></script>'
    assert marker in html, 'UiBridge script tag not found'
    html = html.replace(marker, '<script>' + stub + '</script>\n    ' + marker, 1)
    harness = OUT / (name + '.html')
    harness.write_text(html, encoding='utf-8')
    return harness


def ref_of(entry):
    code = re.sub(r'_+$', '', entry.get('code') or entry.get('code_stored') or entry.get('code_derived') or '')
    return {'path': (entry.get('path') or '').replace('\\', '/'), 'relative_path': entry.get('relative_path') or '',
            'code': code, 'file_name': entry.get('file_name') or '', 'definition': entry.get('def_name') or '', 'found': True}


REVEAL_STATE = """(path) => {
    const card = [...document.querySelectorAll('#na-gallery-grid .naComponentEditor__GalleryCard')].find(c => c.getAttribute('data-na-path') === path);
    let scroller = card ? card.parentElement : null;
    while (scroller && !(/(auto|scroll)/.test(getComputedStyle(scroller).overflowY) && scroller.scrollHeight > scroller.clientHeight)) scroller = scroller.parentElement;
    const r = card ? card.getBoundingClientRect() : null;
    const s = scroller ? scroller.getBoundingClientRect() : { top: 0, bottom: innerHeight };
    const active = document.querySelector('.naComponentEditor__TabButton--active, .naComponentEditor__TabButton[aria-selected=true]');
    return {
        card: !!card,
        ringed: !!(card && card.classList.contains('naCET__GalleryCard--revealed')),
        in_view: !!(r && r.top >= s.top - 1 && r.bottom <= s.bottom + 1),
        browse: !document.getElementById('na-gallery-browse').hidden && getComputedStyle(document.getElementById('na-gallery-browse')).display !== 'none',
        landing_hidden: document.getElementById('na-gallery-landing').hidden || getComputedStyle(document.getElementById('na-gallery-landing')).display === 'none',
        search: document.getElementById('na-gallery-search').value,
        two_d: document.getElementById('na-gallery-btn-2d').getAttribute('aria-checked'),
        status: (document.querySelector('#na-status-text, .naComponentEditor__StatusText, [data-na-status]') || {}).textContent || '',
        tab: active ? (active.getAttribute('data-tab-id') || active.textContent.trim()) : '',
        cards: document.querySelectorAll('#na-gallery-grid .naComponentEditor__GalleryCard').length
    };
}"""


def main():
    last = json.loads(LAST.read_text(encoding='utf-8'))
    entries = last['entries']
    library_path = last.get('library_path') or ''
    problems = []
    report = {'entries': len(entries)}

    def expect(label, ok, detail=None):
        report.setdefault('checks', []).append(('PASS ' if ok else 'FAIL ') + label + ('' if ok else ' :: ' + json.dumps(detail)[:300]))
        if not ok:
            problems.append(label)

    with sync_playwright() as p:
        browser = p.chromium.launch(channel='msedge', headless=True, args=['--allow-file-access-from-files'])

        # ---- A. An open window: the menus and Ruby's push --------------------------------
        page = browser.new_page(viewport={'width': 980, 'height': 760})
        errors = []
        page.on('console', lambda m: errors.append(m.text) if m.type == 'error' else None)
        page.on('pageerror', lambda e: errors.append('PAGEERROR ' + str(e)))
        page.goto(build_harness('open_window', entries, library_path, None).as_uri())
        page.wait_for_selector('.naCET__LandCard', timeout=20000)
        is2d = page.evaluate("(es) => es.map(e => window.Na__ComponentEditorTools__GalleryTab.Na__ComponentEditorTools__Is2d(e))", entries)
        three_d = [e for e, flag in zip(entries, is2d) if not flag]
        two_d = [e for e, flag in zip(entries, is2d) if flag]
        target = next((e for e in three_d if (e.get('code') or '').startswith('11_2401')), three_d[len(three_d) * 3 // 4])
        flat = two_d[len(two_d) // 2] if two_d else None
        report['target'] = target.get('file_name')
        report['target_2d'] = flat.get('file_name') if flat else None

        page.evaluate("(r) => window.Na__ComponentEditorTools__RevealAsset(r)", ref_of(target))
        page.wait_for_timeout(700)
        st = page.evaluate(REVEAL_STATE, ref_of(target)['path'])
        report['reveal_open_window'] = st
        page.screenshot(path=str(OUT / '01_revealed_open_window.png'))
        expect('A1 the landing page gives way to the grid', st['browse'] and st['landing_hidden'], st)
        expect('A2 the asset card is drawn', st['card'], st)
        expect('A3 the card is ringed', st['ringed'], st)
        expect('A4 the card is scrolled into view', st['in_view'], st)
        expect('A5 the status line says where it came from', 'shown from the Notepad' in st['status'], st)
        page.wait_for_timeout(2600)
        st2 = page.evaluate(REVEAL_STATE, ref_of(target)['path'])
        expect('A6 the ring fades after its three pulses', st2['card'] and not st2['ringed'], st2)

        # Right-click menu on that card: Send to Notepad, painted, sends { path, is_2d }
        card = page.locator('#na-gallery-grid .naComponentEditor__GalleryCard[data-na-path="%s"]' % ref_of(target)['path'])
        card.click(button='right')
        page.wait_for_timeout(250)
        menu = page.evaluate("""() => [...document.querySelectorAll('.naComponentEditor__ContextMenu .naComponentEditor__ContextMenuItem')]
            .filter(i => i.offsetParent !== null).map(i => ({ text: i.textContent.trim(), painted: !!i.querySelector('[data-na-icon-painted], svg') }))""")
        report['gallery_menu'] = menu
        page.screenshot(path=str(OUT / '02_gallery_menu.png'))
        send = [m for m in menu if m['text'] == 'Send to Notepad']
        expect('A7 the gallery menu offers Send to Notepad, third', len(send) == 1 and menu.index(send[0]) == 2, menu)
        expect('A8 its icon is painted', bool(send) and send[0]['painted'], menu)
        page.locator('.naComponentEditor__ContextMenu .naComponentEditor__ContextMenuItem', has_text='Send to Notepad').first.click()
        page.wait_for_timeout(200)
        calls = page.evaluate("window.__naCalls.filter(c => c[0] === 'na_componenteditortools_send_to_notepad')")
        expect('A9 it sends the path and is_2d false', calls and calls[-1][1] == {'path': target['path'], 'is_2d': False}, calls)

        # A 2D asset: the reveal turns 2D on
        if flat:
            page.evaluate("(r) => window.Na__ComponentEditorTools__RevealAsset(r)", ref_of(flat))
            page.wait_for_timeout(700)
            st3 = page.evaluate(REVEAL_STATE, ref_of(flat)['path'])
            report['reveal_2d'] = st3
            page.screenshot(path=str(OUT / '03_revealed_2d.png'))
            expect('A10 a 2D asset turns 2D on and is shown', st3['two_d'] == 'true' and st3['card'] and st3['ringed'], st3)
            page.locator('#na-gallery-grid .naComponentEditor__GalleryCard[data-na-path="%s"]' % ref_of(flat)['path']).click(button='right')
            page.wait_for_timeout(250)
            page.locator('.naComponentEditor__ContextMenu .naComponentEditor__ContextMenuItem', has_text='Send to Notepad').first.click()
            page.wait_for_timeout(200)
            calls = page.evaluate("window.__naCalls.filter(c => c[0] === 'na_componenteditortools_send_to_notepad')")
            expect('A11 a 2D card sends is_2d true', calls[-1][1] == {'path': flat['path'], 'is_2d': True}, calls[-1])

        # Not in the library: the Gallery searches by the code
        page.evaluate("() => window.Na__ComponentEditorTools__RevealAsset({ code: '77_7777', file_name: 'Gone__.skp', found: false })")
        page.wait_for_timeout(600)
        st4 = page.evaluate(REVEAL_STATE, '')
        report['reveal_missing'] = st4
        expect('A12 an asset not found: the search holds its code', st4['search'] == '77_7777' and st4['browse'], st4)

        # The Index tab's menu
        page.click('.naComponentEditor__TabButton[data-tab-id="index"]')
        page.wait_for_selector('.naComponentEditor__IndexRow', timeout=15000)
        opened = False
        for cell in page.locator('.naComponentEditor__IndexRow').first.locator('td').all():
            cell.click(button='right')
            page.wait_for_timeout(200)
            if page.locator('#na-index-context-menu .naComponentEditor__ContextMenuItem', has_text='Send to Notepad').count():
                opened = page.locator('#na-index-context-menu .naComponentEditor__ContextMenuItem', has_text='Send to Notepad').first.is_visible()
                if opened:
                    break
        page.screenshot(path=str(OUT / '04_index_menu.png'))
        expect('A13 the Index menu offers Send to Notepad', opened)
        if opened:
            page.locator('#na-index-context-menu .naComponentEditor__ContextMenuItem', has_text='Send to Notepad').first.click()
            page.wait_for_timeout(200)
            calls = page.evaluate("window.__naCalls.filter(c => c[0] === 'na_componenteditortools_send_to_notepad')")
            last_call = calls[-1][1] if calls else {}
            expect('A14 the Index sends a path and a true or false is_2d',
                   bool(last_call.get('path')) and isinstance(last_call.get('is_2d'), bool), last_call)
        report['errors_open_window'] = errors[:]
        expect('A15 no page errors', not errors and not page.evaluate('window.__naErrors'), errors)
        page.close()

        # ---- B. A new window: the reveal waits in Ruby and is asked for at load ----------
        page = browser.new_page(viewport={'width': 980, 'height': 760})
        errors = []
        page.on('console', lambda m: errors.append(m.text) if m.type == 'error' else None)
        page.on('pageerror', lambda e: errors.append('PAGEERROR ' + str(e)))
        page.goto(build_harness('new_window', entries, library_path, ref_of(target)).as_uri())
        page.wait_for_function("document.querySelectorAll('#na-gallery-grid .naComponentEditor__GalleryCard').length > 0", timeout=20000)
        page.wait_for_timeout(900)
        st5 = page.evaluate(REVEAL_STATE, ref_of(target)['path'])
        report['reveal_new_window'] = st5
        page.screenshot(path=str(OUT / '05_revealed_new_window.png'))
        asked = page.evaluate("window.__naCalls.filter(c => c[0] === 'na_componenteditortools_take_pending_reveal').length")
        expect('B1 the new page asks Ruby for a waiting reveal once', asked == 1, asked)
        expect('B2 it opens on the Gallery tab', st5['tab'] in ('gallery', 'Gallery') or 'Gallery' in st5['tab'], st5)
        expect('B3 the asset is shown, ringed, in view', st5['card'] and st5['ringed'] and st5['in_view'] and st5['browse'], st5)
        report['errors_new_window'] = errors[:]
        expect('B4 no page errors', not errors and not page.evaluate('window.__naErrors'), errors)
        browser.close()

    report['problems'] = problems
    (OUT / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    for line in report['checks']:
        print(line)
    print('ALL PASS' if not problems else 'PROBLEMS: %d' % len(problems))
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
