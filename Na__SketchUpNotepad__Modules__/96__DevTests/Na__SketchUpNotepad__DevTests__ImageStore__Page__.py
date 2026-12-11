# =============================================================================
# NA SKETCHUP NOTEPAD - DEV TESTS - IMAGE STORE PAGE TESTS (HEADLESS EDGE)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__DevTests__ImageStore__Page__.py
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : Proves the image store's page side on CORE's real page in
#              headless Microsoft Edge, with CORE's stub bridge and the
#              ImageStore stub standing in for Ruby (?devtest=1)
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - Part 1, paste and drop (41 checks): the manifest and resolveUrl, a
#   picture-only paste, a big PNG saved as JPEG in pieces, see-through kept
#   as PNG, the 4096 px limit, EXIF turned upright, WebP to PNG, text plus a
#   picture pasting the text, drop where dropped, a non-picture refused, the
#   token's place when Adam typed meanwhile, a model switch mid-paste, adopt
#   asked once, copy and remove payloads.
# - Part 2, the Images tab (32 checks): order, Image-NN numbers, flags,
#   thumbnails, click, Ctrl, Shift, Ctrl+A, Esc, Copy, Ctrl+C, double-click,
#   Insert in Note, Remove Unused behind its confirm, the empty model.
# - Part 3, the right-click menu (11 checks, real right clicks): the Images
#   section at order 40, a right-click picks the card under it, Copy and
#   Remove Unused from the menu, a missing card, nothing in the note.
# - Never touches the clipboard or SketchUp. Needs Python Playwright and Edge.
#
# RUN:  python Na__SketchUpNotepad__DevTests__ImageStore__Page__.py [screenshot folder]
#       10-Dec-2026: 41 + 32 passed, 0 failed.
#
# =============================================================================

import json
import sys
import tempfile
from pathlib import Path

from playwright.sync_api import sync_playwright

MODULES = Path(__file__).resolve().parents[1]
PAGE    = (MODULES / "Na__SketchUpNotepad__UiLayout__.html").as_uri() + "?devtest=1"
SHOTS   = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(tempfile.gettempdir()) / "Na__SketchUpNotepad__ImageStoreShots"


PASTE_CHECKS_JS = r"""
async () => {
  const out = [];
  const check = (label, cond, extra) => out.push({ label, ok: !!cond, extra: extra === undefined ? null : extra });
  const sleep = (ms) => new Promise(r => setTimeout(r, ms));
  const NS = window.Na__Notepad, I = NS.Images, E = NS.Editor, stub = window.Na__ImageStoreStub;
  const waitFor = async (fn, ms) => { const t0 = Date.now(); while (Date.now() - t0 < (ms || 15000)) { if (fn()) return true; await sleep(50); } return false; };

  // 1. Boot and manifest
  check('1.1 manifest received after Core__Ready', await waitFor(() => I.received));
  check('1.2 resolveUrl is synchronous, data: in the stub', String(I.resolveUrl('IMG_8b2d4e10') || '').startsWith('data:image/png'));
  check('1.3 unknown id resolves to null', I.resolveUrl('IMG_00000000') === null);
  check('1.4 list() has the two stub pictures', I.list().map(e => e.id).join() === 'IMG_8b2d4e10,IMG_1f00a7c3');
  let manifestCalls = 0; I.onManifest(() => { manifestCalls += 1; });
  check('1.5 onManifest calls at once when one has arrived', manifestCalls === 1);
  check('1.6 idsInText follows the token rule', JSON.stringify(I.idsInText('a ![x](nbimg:IMG_8b2d4e10) ![](nbimg:IMG_8b2d4e10) ![](nbimg:IMG_1f00a7c3) ![](nbimg:IMG_XYZ)')) === '["IMG_8b2d4e10","IMG_1f00a7c3"]');

  // helpers to make pictures
  const canvasBlob = (w, h, type, draw, q) => new Promise(res => {
    const c = document.createElement('canvas'); c.width = w; c.height = h; const x = c.getContext('2d'); draw(x, w, h); c.toBlob(res, type, q);
  });
  const lines = (x, w, h) => { x.fillStyle = '#fff'; x.fillRect(0, 0, w, h); x.strokeStyle = '#172b3a'; x.lineWidth = 4; x.strokeRect(10, 10, w - 20, h - 20); };
  const noise = (x, w, h) => { const d = x.createImageData(w, h); let s = 7; for (let i = 0; i < d.data.length; i += 4) { s = (s * 1103515245 + 12345) & 0x7fffffff; d.data[i] = s & 255; d.data[i + 1] = (s >> 8) & 255; d.data[i + 2] = (s >> 16) & 255; d.data[i + 3] = 255; } x.putImageData(d, 0, 0); };
  const noiseAlpha = (x, w, h) => { noise(x, w, h); x.clearRect(0, 0, 40, 40); };
  const paste = (files, text) => {
    const dt = new DataTransfer();
    files.forEach(f => dt.items.add(f));
    if (text) dt.setData('text/plain', text);
    const ev = new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true });
    E.element.dispatchEvent(ev);
    return ev;
  };
  const storeCalls = () => stub.calls.filter(c => c.name === 'Store');
  const added = (n) => waitFor(() => stub.images.length >= n && !document.documentElement.hasAttribute('data-na-images-busy'), 30000);

  // 2. Paste a small PNG screenshot: kept as pasted, token on its own line at the caret
  E.setText('Line one\nLine two');
  E.element.focus(); E.element.setSelectionRange(8, 8);
  document.dispatchEvent(new Event('selectionchange'));
  const small = new File([await canvasBlob(300, 200, 'image/png', lines)], 'Screenshot.png', { type: 'image/png' });
  const ev2 = paste([small]);
  check('2.1 a picture-only paste is taken over', ev2.defaultPrevented);
  check('2.2 stored', await added(3));
  const id2 = stub.images[2].id;
  check('2.3 token on its own line where the caret was', E.getText() === 'Line one\n![](nbimg:' + id2 + ')\nLine two', E.getText());
  const s2 = storeCalls().slice(-1)[0].payload;
  check('2.4 one piece, name and model token sent', s2.parts === 1 && s2.part === 0 && s2.name === 'Screenshot.png' && s2.modelToken === 'M1', s2);
  check('2.5 kept as pasted: same byte count', stub.images[2].bytes === small.size, [stub.images[2].bytes, small.size]);
  check('2.6 the new picture resolves at once', String(I.resolveUrl(id2) || '').startsWith('data:image/png'));
  check('2.7 status says added', /Picture added: IMG_/.test(document.getElementById('Na__Notepad__Status__Message').textContent), document.getElementById('Na__Notepad__Status__Message').textContent);

  // 3. A big opaque PNG (noise) becomes JPEG and goes in several pieces
  const bigNoise = new File([await canvasBlob(1600, 1600, 'image/png', noise)], 'Big.png', { type: 'image/png' });
  E.element.setSelectionRange(E.getText().length, E.getText().length); document.dispatchEvent(new Event('selectionchange'));
  paste([bigNoise]);
  check('3.1 stored', await added(4));
  const s3 = storeCalls().filter(c => c.payload.name === 'Big.png');
  check('3.2 more than one piece', s3.length > 1 && s3.every(c => c.payload.parts === s3.length), { pieces: s3.length, png: bigNoise.size });
  check('3.3 saved as JPEG (smaller than the PNG)', stub.images[3].format === 'jpg' && stub.images[3].bytes < bigNoise.size, [stub.images[3].format, stub.images[3].bytes, bigNoise.size]);
  check('3.4 token appended on a new line at the end', E.getText().endsWith('\n![](nbimg:' + stub.images[3].id + ')\n'));

  // 4. A big PNG with see-through pixels stays PNG
  const bigAlpha = new File([await canvasBlob(1600, 1600, 'image/png', noiseAlpha)], 'Alpha.png', { type: 'image/png' });
  const p4 = await I._prepare(bigAlpha, I.config());
  check('4.1 see-through stays PNG even when large', p4.format === 'png' && !p4.kept, [p4.format, p4.blob.size]);

  // 5. Longer than 4096 px: scaled down
  const wide = new File([await canvasBlob(5000, 1000, 'image/png', lines)], 'Wide.png', { type: 'image/png' });
  const p5 = await I._prepare(wide, I.config());
  check('5.1 scaled to 4096 on the long side', p5.width === 4096 && p5.height === 819, [p5.width, p5.height]);

  // 6. EXIF orientation 6 (turned): redrawn upright, width and height swap
  const jpg = new Uint8Array(await (await canvasBlob(320, 200, 'image/jpeg', lines, 0.9)).arrayBuffer());
  const exif = new Uint8Array([0xFF,0xE1,0x00,0x22, 0x45,0x78,0x69,0x66,0x00,0x00, 0x4D,0x4D,0x00,0x2A,0x00,0x00,0x00,0x08, 0x00,0x01, 0x01,0x12,0x00,0x03,0x00,0x00,0x00,0x01,0x00,0x06,0x00,0x00, 0x00,0x00,0x00,0x00]);
  const turned = new Uint8Array(jpg.length + exif.length); turned.set(jpg.slice(0, 2), 0); turned.set(exif, 2); turned.set(jpg.slice(2), 2 + exif.length);
  const hdr = I._readHeader(turned);
  check('6.1 header reads orientation 6 and 320x200', hdr && hdr.orientation === 6 && hdr.width === 320 && hdr.height === 200, hdr);
  const p6 = await I._prepare(new File([turned], 'Phone.jpg', { type: 'image/jpeg' }), I.config());
  check('6.2 redrawn upright: 200 x 320, still JPEG', p6.width === 200 && p6.height === 320 && p6.format === 'jpg' && !p6.kept, [p6.width, p6.height, p6.format]);
  const plain = await I._prepare(new File([jpg], 'Plain.jpg', { type: 'image/jpeg' }), I.config());
  check('6.3 an upright small JPEG is kept as pasted', plain.kept && plain.format === 'jpg' && plain.blob.size === jpg.length);

  // 7. WebP becomes PNG; text with a picture pastes the text
  const webp = new File([await canvasBlob(200, 100, 'image/webp', lines, 0.9)], 'Web.webp', { type: 'image/webp' });
  const p7 = await I._prepare(webp, I.config());
  check('7.1 WebP redrawn as PNG', p7.format === 'png' && !p7.kept && p7.width === 200);
  const before7 = storeCalls().length;
  const ev7 = paste([small], 'A1\tB1\nA2\tB2');
  await sleep(300);
  check('7.2 text and a picture: the text box keeps its own paste', !ev7.defaultPrevented && storeCalls().length === before7);
  check('7.3 ...and the footer says why', /text was pasted/.test(document.getElementById('Na__Notepad__Status__Message').textContent));
  const ev7b = paste([], 'plain text');
  check('7.4 plain text paste untouched', !ev7b.defaultPrevented);

  // 8. Drop: a picture where it is dropped; a non-picture refused; the page never replaced
  E.setText('Alpha Beta Gamma');
  const rect = E.element.getBoundingClientRect();
  const dt8 = new DataTransfer(); dt8.items.add(small);
  const over = new DragEvent('dragover', { dataTransfer: dt8, bubbles: true, cancelable: true, clientX: rect.left + 30, clientY: rect.top + 20 });
  E.element.dispatchEvent(over);
  check('8.1 dragover with files allowed (copy)', over.defaultPrevented);
  const offset = E.offsetFromPoint(rect.left + 60, rect.top + 20);
  const drop = new DragEvent('drop', { dataTransfer: dt8, bubbles: true, cancelable: true, clientX: rect.left + 60, clientY: rect.top + 20 });
  E.element.dispatchEvent(drop);
  check('8.2 drop taken over', drop.defaultPrevented);
  check('8.3 stored', await added(5));
  const id8 = stub.images[4].id;
  check('8.4 token where it was dropped', Number.isFinite(offset) && E.getText().indexOf('![](nbimg:' + id8 + ')') > 0 && E.getText().replace('\n![](nbimg:' + id8 + ')\n', '') === 'Alpha Beta Gamma', { offset, text: E.getText() });
  const dt8b = new DataTransfer(); dt8b.items.add(new File(['hello'], 'Notes.txt', { type: 'text/plain' }));
  const drop2 = new DragEvent('drop', { dataTransfer: dt8b, bubbles: true, cancelable: true });
  document.body.dispatchEvent(drop2);
  check('8.5 a non-picture file: refused, page not replaced', drop2.defaultPrevented && /Only pictures/.test(document.getElementById('Na__Notepad__Status__Message').textContent) && location.href.includes('UiLayout'));

  // 9. Where the token goes when Adam typed meanwhile
  const at = { start: 5, end: 5, text: 'Hello world', token: 'M1' };
  E.setText('Hello world, more typed after');
  I._insertTokens(['IMG_aaaaaaaa'], at);
  check('9.1 typed after the paste point: still where pasted', E.getText() === 'Hello\n![](nbimg:IMG_aaaaaaaa)\n world, more typed after', E.getText());
  E.setText('Changed before. Hello world');
  E.element.focus(); E.element.setSelectionRange(3, 3); document.dispatchEvent(new Event('selectionchange'));
  I._insertTokens(['IMG_bbbbbbbb'], at);
  check('9.2 text before it changed: at the caret instead', E.getText().startsWith('Cha\n![](nbimg:IMG_bbbbbbbb)\n'), E.getText());
  E.setText('X');
  I._insertTokens(['IMG_cccccccc', 'IMG_dddddddd'], { start: 1, end: 1, text: 'X', token: 'M1' });
  check('9.3 several tokens: one line each, one edit', E.getText() === 'X\n![](nbimg:IMG_cccccccc)\n![](nbimg:IMG_dddddddd)\n', E.getText());

  // 10. Model switched while a picture was being kept: no token in the other note
  E.setText('Model one note'); E.element.focus(); E.element.setSelectionRange(5, 5); document.dispatchEvent(new Event('selectionchange'));
  const pending = I.addFiles([bigNoise]);
  window.Na__NotepadStub.switchModel('M2', 'Model two note');
  const r10 = await pending;
  await sleep(100);
  check('10.1 no token added to the other model\'s note', E.getText() === 'Model two note' && r10.ok === false && /model changed/i.test(r10.message), [E.getText(), r10.message]);

  // 11. Adopt: a note naming a picture this model lacks asks once
  E.setText('From another model ![](nbimg:IMG_0ddba11a)');
  await waitFor(() => stub.calls.some(c => c.name === 'Adopt'), 5000);
  const adopts = stub.calls.filter(c => c.name === 'Adopt');
  check('11.1 asked to adopt the missing id', adopts.length === 1 && adopts[0].payload.ids.join() === 'IMG_0ddba11a', adopts.map(a => a.payload));
  E.setText('From another model ![](nbimg:IMG_0ddba11a) again');
  await sleep(2000);
  check('11.2 asked only once', stub.calls.filter(c => c.name === 'Adopt').length === 1);
  check('11.3 the footer names the missing picture', /does not hold/.test(document.getElementById('Na__Notepad__Status__Message').textContent));

  // 12. Copy and remove reach Ruby with the token
  const c12 = await I.copy(['IMG_8b2d4e10', 'IMG_1f00a7c3']);
  const cc = stub.calls.filter(c => c.name === 'Copy').slice(-1)[0].payload;
  check('12.1 copy answered, ids and token sent', c12.ok && c12.count === 2 && cc.ids.length === 2 && cc.modelToken === 'M2', cc);
  E.setText('keeps ![](nbimg:IMG_8b2d4e10)');
  const r12 = await I.removeUnused(['IMG_8b2d4e10', 'IMG_1f00a7c3']);
  const rc = stub.calls.filter(c => c.name === 'RemoveUnused').slice(-1)[0].payload;
  check('12.2 remove never sends a picture the note names', rc.ids.join() === 'IMG_1f00a7c3' && r12.removed.join() === 'IMG_1f00a7c3', rc);

  const errors = (window.__naErrors || []);
  check('13.1 no page errors', errors.length === 0, errors);
  return out;
}
"""

TAB_SETUP_JS = r"""
async () => {
  const sleep = (ms) => new Promise(r => setTimeout(r, ms));
  const NS = window.Na__Notepad, I = NS.Images, E = NS.Editor;
  const t0 = Date.now(); while (!I.received && Date.now() - t0 < 10000) await sleep(50);
  // a third picture, pasted, so the grid has two in the note and two not
  const c = document.createElement('canvas'); c.width = 500; c.height = 280; const x = c.getContext('2d');
  x.fillStyle = '#fff'; x.fillRect(0, 0, 500, 280); x.strokeStyle = '#172b3a'; x.lineWidth = 3;
  x.strokeRect(40, 40, 420, 200); x.beginPath(); x.moveTo(40, 40); x.lineTo(250, 10); x.lineTo(460, 40); x.stroke();
  const blob = await new Promise(r => c.toBlob(r, 'image/png'));
  E.element.focus(); E.element.setSelectionRange(E.getText().length, E.getText().length); document.dispatchEvent(new Event('selectionchange'));
  const r1 = await I.addFiles([new File([blob], 'Rear.png', { type: 'image/png' })]);
  E.setText(E.getText() + '\n![Side](nbimg:IMG_0ddba11a)\n');   // named, but not in this model
  return r1;
}
"""

TAB_CHECKS_JS = r"""
async () => {
  const out = [];
  const check = (label, cond, extra) => out.push({ label, ok: !!cond, extra: extra === undefined ? null : extra });
  const sleep = (ms) => new Promise(r => setTimeout(r, ms));
  const NS = window.Na__Notepad, I = NS.Images, E = NS.Editor, stub = window.Na__ImageStoreStub;
  const panel = document.getElementById('Na__Notepad__Panel__Images');
  const cards = () => Array.from(panel.querySelectorAll('.Na__Notepad__Images__Card'));
  const ids = () => cards().map(c => c.getAttribute('data-na-image-id'));
  const sel = () => cards().filter(c => c.classList.contains('Na__Notepad__Images__Card--selected')).map(c => c.getAttribute('data-na-image-id'));
  const btn = (a) => panel.querySelector('[data-na-images-action="' + a + '"]');
  const card = (id) => panel.querySelector('[data-na-image-id="' + id + '"]');
  const click = (el, mods) => el.dispatchEvent(new MouseEvent('click', Object.assign({ bubbles: true, cancelable: true }, mods || {})));
  const status = () => document.getElementById('Na__Notepad__Status__Message').textContent;
  const newId = stub.images[2].id;

  // 1. The tab draws on show
  document.querySelector('[data-na-tab="images"]').click();
  await sleep(100);
  panel.querySelector('.Na__Notepad__Images__Grid').dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true }));
  check('1.1 panel shows and is built', !panel.hidden && panel.querySelector('.Na__Notepad__Images__Grid'));
  check('1.2 order: in note (note order), not in note, missing', ids().join() === ['IMG_8b2d4e10', newId, 'IMG_1f00a7c3', 'IMG_0ddba11a'].join(), ids());
  check('1.3 numbers match the shared view', card('IMG_8b2d4e10').querySelector('.Na__Notepad__Images__Number').textContent === 'Image-01' && card(newId).querySelector('.Na__Notepad__Images__Number').textContent === 'Image-02' && card('IMG_0ddba11a').querySelector('.Na__Notepad__Images__Number').textContent === 'Image-03',
        [card('IMG_8b2d4e10').querySelector('.Na__Notepad__Images__Number').textContent, card(newId).querySelector('.Na__Notepad__Images__Number').textContent]);
  check('1.4 flags: in note / not in note / missing', card('IMG_8b2d4e10').textContent.includes('In note') && card('IMG_1f00a7c3').textContent.includes('Not in note') && card('IMG_0ddba11a').textContent.includes('Missing'));
  check('1.5 facts: size and format', card('IMG_8b2d4e10').querySelector('.Na__Notepad__Images__Facts').textContent.startsWith('640 x 400') && /PNG/.test(card('IMG_8b2d4e10').textContent));
  const thumbs = Array.from(panel.querySelectorAll('img.Na__Notepad__Images__Thumb'));
  await sleep(300);
  check('1.6 three thumbnails drawn from resolveUrl', thumbs.length === 3 && thumbs.every(t => t.complete && t.naturalWidth > 0), thumbs.map(t => [t.complete, t.naturalWidth]));
  check('1.7 summary: 3 pictures, 1 missing', /^3 pictures, .* · 1 missing$/.test(panel.querySelector('.Na__Notepad__Images__Summary').textContent), panel.querySelector('.Na__Notepad__Images__Summary').textContent);
  check('1.8 nothing selected: Copy and Insert off; Remove Unused (1) on', btn('copy').disabled && btn('insert').disabled && !btn('remove').disabled && btn('remove').getAttribute('aria-label') === 'Remove Unused (1)');

  // 2. Selecting
  click(card('IMG_8b2d4e10'));
  check('2.1 click picks one', sel().join() === 'IMG_8b2d4e10' && !btn('copy').disabled && btn('copy').getAttribute('aria-label') === 'Copy');
  click(card('IMG_1f00a7c3'), { ctrlKey: true });
  check('2.2 Ctrl+click adds', sel().join() === 'IMG_8b2d4e10,IMG_1f00a7c3' && btn('copy').getAttribute('aria-label') === 'Copy 2' && btn('copy').querySelector('.na-notepad__button-count').textContent === '2');
  click(card('IMG_1f00a7c3'), { ctrlKey: true });
  check('2.3 Ctrl+click again drops', sel().join() === 'IMG_8b2d4e10');
  click(card('IMG_8b2d4e10'));
  click(card('IMG_1f00a7c3'), { shiftKey: true });
  check('2.4 Shift+click picks the run from the anchor', sel().join() === ['IMG_8b2d4e10', newId, 'IMG_1f00a7c3'].join(), sel());
  click(card(newId));
  check('2.5 plain click again picks just that one', sel().join() === newId);
  click(card('IMG_0ddba11a'));
  check('2.6 a missing picture cannot be picked', sel().join() === newId && /do not have it/.test(status()));
  const grid = panel.querySelector('.Na__Notepad__Images__Grid');
  grid.focus();
  grid.dispatchEvent(new KeyboardEvent('keydown', { key: 'a', ctrlKey: true, bubbles: true, cancelable: true }));
  check('2.7 Ctrl+A picks every picture it can copy', sel().length === 3 && btn('select-all').getAttribute('aria-label') === 'Select None' && btn('select-all').querySelector('.na-notepad__button-label').textContent === 'Select None');
  grid.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true }));
  check('2.8 Esc picks none', sel().length === 0);
  btn('select-all').click();
  check('2.9 Select All button', sel().length === 3);
  btn('select-all').click();
  check('2.10 Select None button', sel().length === 0);

  // 3. Copy
  click(card('IMG_8b2d4e10'));
  btn('copy').click();
  check('3.1 the bar locks while Ruby copies', btn('copy').disabled && btn('select-all').disabled);
  await sleep(500);
  const c1 = stub.calls.filter(c => c.name === 'Copy').slice(-1)[0].payload;
  check('3.2 one picture copied, then the bar frees', c1.ids.join() === 'IMG_8b2d4e10' && !btn('copy').disabled && /Picture copied/.test(status()), [c1, status()]);
  btn('select-all').click();
  btn('copy').click();
  await sleep(900);
  const c2 = stub.calls.filter(c => c.name === 'Copy').slice(-1)[0].payload;
  check('3.3 several copied in display order', c2.ids.join() === ['IMG_8b2d4e10', newId, 'IMG_1f00a7c3'].join() && /Win\+V lists each/.test(status()), [c2.ids, status()]);
  grid.focus();
  btn('select-all').click(); btn('select-all').click();   // none, then all
  grid.dispatchEvent(new KeyboardEvent('keydown', { key: 'c', ctrlKey: true, bubbles: true, cancelable: true }));
  await sleep(900);
  check('3.4 Ctrl+C copies the selection', stub.calls.filter(c => c.name === 'Copy').length === 3);
  card('IMG_1f00a7c3').dispatchEvent(new MouseEvent('dblclick', { bubbles: true }));
  await sleep(500);
  check('3.5 double-click copies that one picture', stub.calls.filter(c => c.name === 'Copy').slice(-1)[0].payload.ids.join() === 'IMG_1f00a7c3');

  // 4. Insert in Note
  E.setText('Start');
  btn('select-all').click(); btn('select-all').click(); click(card('IMG_1f00a7c3'));
  btn('insert').click();
  await sleep(100);
  check('4.1 inserted at the last caret, Notes tab shown', E.getText() === 'Start\n![](nbimg:IMG_1f00a7c3)\n' && !document.getElementById('Na__Notepad__Panel__Notes').hidden, E.getText());

  // 5. Remove Unused, behind the confirm
  E.setText('Only ![](nbimg:IMG_8b2d4e10) now');
  document.querySelector('[data-na-tab="images"]').click();
  await sleep(450);
  check('5.1 two unused now', btn('remove').getAttribute('aria-label') === 'Remove Unused (2)' && btn('remove').querySelector('.na-notepad__button-count').textContent === '2', btn('remove').getAttribute('aria-label'));
  btn('remove').click();
  const confirm = panel.querySelector('.Na__Notepad__Images__Confirm');
  check('5.2 confirm strip, nothing sent yet', !confirm.hidden && /Remove the 2 pictures/.test(confirm.textContent) && !stub.calls.some(c => c.name === 'RemoveUnused'), confirm.textContent);
  check('5.3 the two are marked', panel.querySelectorAll('.Na__Notepad__Images__Card--doomed').length === 2);
  btn('remove-no').click();
  check('5.4 Cancel: strip gone, nothing sent', confirm.hidden && !stub.calls.some(c => c.name === 'RemoveUnused') && panel.querySelectorAll('.Na__Notepad__Images__Card--doomed').length === 0);
  btn('remove').click();
  btn('remove-yes').click();
  await sleep(700);
  const rm = stub.calls.filter(c => c.name === 'RemoveUnused').slice(-1)[0];
  check('5.5 Remove sends only unused ids', rm && rm.payload.ids.slice().sort().join() === [newId, 'IMG_1f00a7c3'].sort().join(), rm && rm.payload);
  check('5.6 grid redrawn: one picture left', ids().join() === 'IMG_8b2d4e10' && btn('remove').disabled && /Removed 2/.test(status()), [ids(), status()]);

  // 6. Live: typing a token into the note redraws the tab when shown
  check('6.1 nothing visual errored', (window.__naErrors || []).length === 0, window.__naErrors);
  return out;
}
"""

TAB_EMPTY_JS = r"""
async () => {
  const sleep = (ms) => new Promise(r => setTimeout(r, ms));
  window.Na__Notepad.Images.receiveManifest({ schema: 1, modelTitle: 'Empty', config: {}, images: [] });
  window.Na__Notepad.Editor.setText('A note with no pictures');
  window.Na__Notepad.ImagesTab.render();
  await sleep(100);
  const empty = document.querySelector('.Na__Notepad__Images__Empty');
  return !empty.hidden && /No pictures in this model yet/.test(empty.textContent) && document.querySelector('.Na__Notepad__Images__Grid').hidden;
}
"""


# FUNCTION | Open CORE's Page With the Stubs and Wait for Boot
# ------------------------------------------------------------
def open_page(browser, errors):
    page = browser.new_page(viewport={"width": 760, "height": 640})
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.add_init_script("window.__naErrors = []; window.addEventListener('error', e => window.__naErrors.push(String(e.message)));")
    page.goto(PAGE)
    page.wait_for_function("document.documentElement.getAttribute('data-na-boot') === 'ready'", timeout=20000)
    return page


# FUNCTION | Part 3: The Images Tab's Right-Click Items in SPELL's Menu (Real Right Clicks)
# ------------------------------------------------------------
def menu_checks(page):
    out = []
    def check(label, ok, extra=None):
        out.append({"label": "M" + label, "ok": bool(ok), "extra": None if ok else extra})
    menu_items = "() => Na__Notepad.ContextMenu._test.items()"
    selected   = "() => Na__Notepad.ImagesTab.selected()"
    copies     = "() => Na__ImageStoreStub.calls.filter(c => /Copy$/.test(c.name)).map(c => c.payload)"
    removes    = "() => Na__ImageStoreStub.calls.filter(c => /RemoveUnused$/.test(c.name)).length"
    card       = lambda i: '[data-na-image-id="%s"]' % i

    def click_item(label):                                           # <-- A greyed or absent item is a FAIL, never a hang
        try:
            page.click('.Na__Notepad__ContextMenu__Item:has-text("%s")' % label, timeout=3000)
            return True
        except Exception:
            page.keyboard.press("Escape")
            return False

    page.evaluate(TAB_SETUP_JS)
    page.click('[data-na-tab="images"]')
    page.wait_for_timeout(600)
    page.evaluate("() => Na__Notepad.ImagesTab.select([])")
    sections = page.evaluate("() => Na__Notepad.ContextMenu.sections")
    check("1.1 the Images section is registered at order 40", {"name": "Images", "order": 40} in sections, sections)

    page.click(card("IMG_1f00a7c3"), button="right")
    page.wait_for_timeout(150)
    items = page.evaluate(menu_items)
    check("1.2 right-click on an unpicked card picks it alone", page.evaluate(selected) == ["IMG_1f00a7c3"], page.evaluate(selected))
    check("1.3 the menu shows Copy Picture, Insert, Select All, Remove Unused (1)",
          page.evaluate("() => Na__Notepad.ContextMenu.isOpen") and all(x in items for x in ["Copy Picture", "Insert in Note", "Select All", "Remove Unused (1)"]), items)
    n_copies = len(page.evaluate(copies))
    clicked = click_item("Copy Picture")
    page.wait_for_timeout(300)
    got = page.evaluate(copies)
    check("1.4 Copy Picture copies that picture", clicked and len(got) == n_copies + 1 and got[-1].get("ids") == ["IMG_1f00a7c3"], got[-1:] if got else got)
    check("1.5 the menu closes after an item", not page.evaluate("() => Na__Notepad.ContextMenu.isOpen"))

    page.click(card("IMG_8b2d4e10"), modifiers=["Control"])
    page.click(card("IMG_8b2d4e10"), button="right")
    page.wait_for_timeout(150)
    items = page.evaluate(menu_items)
    check("2.1 right-click inside a selection keeps it", sorted(page.evaluate(selected)) == ["IMG_1f00a7c3", "IMG_8b2d4e10"], page.evaluate(selected))
    check("2.2 the label counts them: Copy 2 Pictures", "Copy 2 Pictures" in items, items)
    page.screenshot(path=str(SHOTS / "Na__ImagesTab__Menu.png"))
    page.keyboard.press("Escape")

    page.click(card("IMG_0ddba11a"), button="right")
    page.wait_for_timeout(150)
    items = page.evaluate(menu_items)
    check("3.1 a missing card: nothing picked, Copy greyed", page.evaluate(selected) == [] and not any(x.startswith("Copy") for x in items) and "Select All" in items, items)
    hint = page.evaluate("() => { const b = Array.from(document.querySelectorAll('.Na__Notepad__ContextMenu__Item')).find(b => b.textContent.startsWith('Copy')); return b ? b.title : null; }")
    check("3.2 the greyed Copy says why", hint is not None and "not on this PC" in hint, hint)
    page.keyboard.press("Escape")

    page.click('[data-na-tab="notes"]')
    page.click("#Na__Notepad__Editor", button="right")
    page.wait_for_timeout(150)
    items = page.evaluate("() => Array.from(document.querySelectorAll('.Na__Notepad__ContextMenu__Item')).map(b => b.textContent)")
    check("4.1 no Images items in the note", not any(("Picture" in x or "Remove Unused" in x) for x in items), items)
    page.keyboard.press("Escape")

    page.click('[data-na-tab="images"]')
    page.wait_for_timeout(300)
    page.click(card("IMG_1f00a7c3"), button="right")
    page.wait_for_timeout(150)
    n_removes = page.evaluate(removes)
    clicked = click_item("Remove Unused (1)")
    page.wait_for_timeout(200)
    strip = page.evaluate("() => !document.querySelector('[data-na-images-action=\"remove-yes\"]').closest('[hidden]')")
    check("5.1 Remove Unused opens the confirm strip and removes nothing yet", clicked and strip and page.evaluate(removes) == n_removes, {"strip": strip})
    if strip: page.click('[data-na-images-action="remove-no"]')
    return out


# FUNCTION | Run the Three Parts, Print Each Check
# ------------------------------------------------------------
def main():
    SHOTS.mkdir(parents=True, exist_ok=True)
    errors = []
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge", headless=True)
        page = open_page(browser, errors)
        results = [dict(r, label="P" + r["label"]) for r in page.evaluate(PASTE_CHECKS_JS)]
        page.close()
        page = open_page(browser, errors)
        page.evaluate(TAB_SETUP_JS)
        page.click('[data-na-tab="images"]')
        page.wait_for_timeout(600)
        page.click('[data-na-image-id="IMG_8b2d4e10"]')
        page.click('[data-na-image-id="IMG_1f00a7c3"]', modifiers=["Control"])
        page.wait_for_timeout(300)
        page.screenshot(path=str(SHOTS / "Na__ImagesTab__Selected.png"))
        page.click('[data-na-images-action="remove"]')
        page.wait_for_timeout(200)
        page.screenshot(path=str(SHOTS / "Na__ImagesTab__Confirm.png"))
        page.click('[data-na-images-action="remove-no"]')
        page.click('[data-na-tab="notes"]')
        results += [dict(r, label="T" + r["label"]) for r in page.evaluate(TAB_CHECKS_JS)]
        results.append({"label": "T7.1 empty model: the empty message shows", "ok": bool(page.evaluate(TAB_EMPTY_JS)), "extra": None})
        page.close()
        page = open_page(browser, errors)
        results += menu_checks(page)
        browser.close()
    passed = 0
    for r in results:
        passed += r["ok"]
        line = ("PASS " if r["ok"] else "FAIL ") + r["label"]
        if not r["ok"] and r["extra"] is not None:
            line += "  -> " + json.dumps(r["extra"])[:400]
        print(line)
    if errors:
        print("PAGE ERRORS:", errors)
    print(f"Screenshots: {SHOTS}")
    print(f"{passed} passed, {len(results) - passed} failed")
    sys.exit(0 if passed == len(results) and not errors else 1)


if __name__ == "__main__":
    main()

# =============================================================================
# END OF FILE
# =============================================================================
