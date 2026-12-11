"""Planted faults for the viewport capture work: each fault must make its suite fail.

python tests/capture_faults.py <plugin skill scripts folder> [store|dialog|ruby|page|menu|clip|all] [<playwright> <chrome.exe>]
  menu: the card menu's faults, against card_menu.ui.test.js (page and all run it too)

Copies this module folder to %TEMP%\\na_capture_faults (never touches the real
files), plants ONE fault at a time with an exact text swap (the text must be
there once, or the fault itself is reported broken), runs the suite that should
catch it, and restores the file. Prints CAUGHT or MISSED per fault; exits 1 if
any is missed or broken. The unbroken copy runs first and must pass.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODULE = HERE.parent
P = 'Na__Noble3dModellingTools__ImageCarousel__'

RUBY_FAULTS = [
    ('key: folder not checked', 'CaptureStore__.rb', "return nil unless parts[-2].casecmp?(NA_CACHE_FOLDER)", "nil"),
    ('number: counter not advanced', 'CaptureStore__.rb', "NA_OP_CAPTURE) do\n                    na_write_encoded(model, encoded)\n                    model.set_attribute(NA_INDEX_DICT, NA_NEXT_KEY, number + 1)\n                end", "NA_OP_CAPTURE) do\n                    na_write_encoded(model, encoded)\n                    model.set_attribute(NA_INDEX_DICT, NA_NEXT_KEY, number)\n                end"),
    ('number: counter ignored', 'CaptureStore__.rb', "[stored, highest + 1, 1].max", "[highest + 1, 1].max"),
    ('cache: size not compared', 'CaptureStore__.rb', "if File.file?(path) && File.size(path) == rec[:byte_count]", "if File.file?(path)"),
    ('cache: not touched on use', 'CaptureStore__.rb', "File.utime(now, now, path)", "now"),
    ('purge: age ignored', 'CaptureStore__.rb', "elsif NA_FILE_PATTERN.match?(base) && File.mtime(p) < cutoff", "elsif NA_FILE_PATTERN.match?(base)"),
    ('size: longest side not held', 'CaptureStore__.rb', "k = [1.0, max_edge.to_f / [w, h].max].min", "k = 1.0"),
    ('capture: not antialiased', 'CaptureStore__.rb', "antialias: cfg[:antialias] ? true : false", "antialias: false"),
    ('capture: orphan cache file on refusal', 'CaptureStore__.rb', "File.delete(final) if final && File.file?(final) rescue nil", "nil"),
    ('delete: outside an operation', 'CaptureStore__.rb', "na_in_operation(model, NA_OP_DELETE) do", "[1].each do"),
    ('delete: stores not asked', 'CaptureStore__.rb', "forgotten[mod_name] = store.public_send(meth, model, key) ? true : false", "forgotten[mod_name] = true"),
    ('delete: cache file kept', 'CaptureStore__.rb', "File.delete(path) if File.file?(path) rescue nil             # <-- After the commit", "nil             # <-- After the commit"),
    ('duplicate: outside an operation', 'CaptureStore__.rb', "na_in_operation(model, NA_OP_DUPLICATE) do", "[1].each do"),
    ('duplicate: counter not advanced', 'CaptureStore__.rb', "model.set_attribute(NA_INDEX_DICT, NA_NEXT_KEY, number + 1)\n                    NA_COPY_STORES", "model.set_attribute(NA_INDEX_DICT, NA_NEXT_KEY, number)\n                    NA_COPY_STORES"),
    ('duplicate: stores not asked', 'CaptureStore__.rb', "copied[mod_name] = store.public_send(meth, model, from_key, to_key) ? true : false", "copied[mod_name] = true"),
    ('duplicate: orphan cache file on refusal', 'CaptureStore__.rb', "? true : false\n                    end\n                end\n            rescue StandardError\n                File.delete(final) if File.file?(final) rescue nil           # <-- The model refused it", "? true : false\n                    end\n                end\n            rescue StandardError\n                nil           # <-- The model refused it"),
    ('rename: outside an operation', 'CaptureStore__.rb', "na_in_operation(model, NA_OP_RENAME) { model.set_attribute(name, NA_RECORD_KEY, JSON.generate(record)) }", "model.set_attribute(name, NA_RECORD_KEY, JSON.generate(record))"),
    ('rename: spaces not tidied', 'CaptureStore__.rb', r"na_utf8(caption).gsub(/[[:cntrl:]]/, ' ').gsub(/\s+/, ' ').strip", r"na_utf8(caption).gsub(/[[:cntrl:]]/, ' ').to_s"),
    ('rename: no length cap', 'CaptureStore__.rb', "if text.length > NA_CAPTION_MAX", "if false"),
    ('dimensions: Copy writes nothing', 'DimensionPersistence__.rb', "            na_write(model, to_key.to_s, text)\n            true", "            true"),
    ('tool state: Copy writes nothing', 'ToolStatePersistence__.rb', "na_write(model, info['dict'], to_key.to_s, text)", "nil"),
    ('encoder: SHA-256 not checked', 'CaptureEncoder__.rb', "if Digest::SHA256.hexdigest(bytes) != rec[:sha256]", "if false"),
    ('encoder: chunk count not checked', 'CaptureEncoder__.rb', "if list.length != rec[:chunk_count]", "if false"),
    ('dimensions: held entry survives Forget', 'DimensionPersistence__.rb', "held = !na_pending.delete(key).nil?", "held = false"),
    ('dimensions: held entry dropped before the write', 'DimensionPersistence__.rb',
     "            had = !model.nil? && na_differs?(model, key, nil)\n            na_write(model, key, nil) if had\n            held = !na_pending.delete(key).nil?",
     "            held = !na_pending.delete(key).nil?\n            had = !model.nil? && na_differs?(model, key, nil)\n            na_write(model, key, nil) if had"),
    ('tool state: model entries survive Forget', 'ToolStatePersistence__.rb', "next unless na_differs?(model, info['dict'], key, nil)", "next"),
    ('tool state: a failed write rescued', 'ToolStatePersistence__.rb', "na_write(model, info['dict'], key, nil)\n                    gone = true",
     "(na_write(model, info['dict'], key, nil) rescue nil)\n                    gone = true"),
    # Clip (contract 4.10)
    ('clip: counter not advanced', 'CaptureStore__.rb', "na_in_operation(model, NA_OP_CLIP) do\n                    na_write_encoded(model, encoded)\n                    model.set_attribute(NA_INDEX_DICT, NA_NEXT_KEY, number + 1)", "na_in_operation(model, NA_OP_CLIP) do\n                    na_write_encoded(model, encoded)"),
    ('clip: outside an operation', 'CaptureStore__.rb', "na_in_operation(model, NA_OP_CLIP) do", "1.times do"),
    ('clip: the longest side not checked', 'CaptureStore__.rb', "if longest > cfg[:max_edge_px]", "if false"),
    ('clip: an orphan cache file when the model refuses', 'CaptureStore__.rb', "File.delete(final) if File.file?(final) rescue nil           # <-- The model refused it: leave no orphan cache file\n                raise\n            end\n            rec = Na__ImageCarousel__CaptureStore__ReadRecord(model, id) || raise(ArgumentError, 'The clip", "nil\n                raise\n            end\n            rec = Na__ImageCarousel__CaptureStore__ReadRecord(model, id) || raise(ArgumentError, 'The clip"),
    ('clip caption: the extension kept', 'CaptureStore__.rb', ".sub(NA_CLIP_IMAGE_EXT, '')", ""),
    ('clip caption: not cut to fit', 'CaptureStore__.rb', "name = \"#{name[0, room - 3].rstrip}...\" if name.length > room", "nil"),
    # The viewport's own pixels (0.9.57; the MANAGER, 12:47)
    ('screen: a cache with no source renders', 'CaptureStore__.rb', "return nil if view.nil? || cfg[:source] == 'render'", "return nil unless view && cfg[:source] == 'screen'"),
    ('screen: the render setting ignored', 'CaptureStore__.rb', "return nil if view.nil? || cfg[:source] == 'render'", "return nil if view.nil?"),
    ('screen: saved pixels answered as a render', 'CaptureStore__.rb', "return 'screen' if File.file?(temp) && File.size(temp) > 0", "return 'render' if File.file?(temp) && File.size(temp) > 0"),
    ('screen: a refused ImageRep not rendered instead', 'CaptureStore__.rb', "                rescue StandardError => e\n                    puts \"#{NA_LOG_PREFIX} the viewport's pixels were not saved", "                rescue NoMethodError => e\n                    puts \"#{NA_LOG_PREFIX} the viewport's pixels were not saved"),
]

PAGE_FAULTS = [
    ('forget: listeners not told', 'UiBridge__.js', "try { na_forgottenCbs[i](key); }", "try { void 0; }"),
    ('forget: history kept', 'UiBridge__.js', "delete na_undoByKey[key];", "void 0;"),
    ('forget: neighbour not shown', 'UiBridge__.js', "if (showing && next) Na__ImageViewer__SetGallery(na_gallery, { select: next });", "if (false) void 0;"),
    ('gallery: not remembered', 'UiBridge__.js', "try { if (window.localStorage) window.localStorage.setItem(NA_STORE_GALLERY, na_gallery); }", "try { void 0; }"),
    ('gallery: folder always opens Photos', 'UiBridge__.js', "if (!asked) { Na__ImageViewer__SyncGalleryTabs(); return; }", "void 0;"),
    ('gallery: empty keeps the picture', 'UiBridge__.js', "        na_viewer.imgW = 0;\n        na_viewer.imgH = 0;\n        Na__ImageViewer__ReportCurrent();", "        Na__ImageViewer__ReportCurrent();"),
    ('gallery: file names, not captions', 'UiBridge__.js', "return text ? String(text) : String(p || '').split('/').pop();", "return String(p || '').split('/').pop();"),
    ('gallery: a new list jumps to the first', 'UiBridge__.js', "g.index    = showing ? g.images.indexOf(showing) : -1;", "g.index    = -1;"),
    ('gallery: counts not shown', 'UiBridge__.js', "if (count) count.textContent = String(na_galleries[name].images.length);", "void 0;"),
    ('page: Capture tile missing', 'UiLayout__.html', 'id="naImageViewer_btnCapture"', 'id="naImageViewer_btnCaptureX"'),
    ('tile: asks Ruby every press', 'CaptureGallery__.js', "if (na_busy) return false;", "void 0;"),
    ('tile: busy never cleared', 'CaptureGallery__.js', "Na__CaptureGallery__SetBusy(false);\n            if (!data.taken.ok)", "void 0;\n            if (!data.taken.ok)"),
    ('list: Markup not opened', 'CaptureGallery__.js', "if (data.open && select) {", "if (false) {"),
    ('list: an undone capture kept', 'CaptureGallery__.js', "if (list.indexOf(p) < 0) { delete na_sources[p]; core.forgetImage(p); }", "void 0;"),
    ('send: always Marked Up', 'CaptureGallery__.js', "var marked = Na__CaptureGallery__Marked(core, src);", "var marked = true;"),
    ('send: the view, not the whole capture', 'CaptureGallery__.js', "var canvas = core.renderExport(src);", "var canvas = (core.renderView(src) || {}).canvas;"),
    ('send: answer on the wrong button', 'CaptureGallery__.js', "if (result && result.which === 'capture') { Na__CaptureGallery__ShowSent(result); return; }", "void 0;"),
    ('delete: forgets before Ruby says ok', 'CaptureGallery__.js', "window.sketchup.capture_delete(path);\n        return true;", "window.sketchup.capture_delete(path);\n        core.forgetImage(path);\n        return true;"),
    ('delete: a No is flashed as a failure', 'CaptureGallery__.js', "} else if (!result.cancelled) {", "} else {"),
    ('buttons: photo Send shown in Captures', 'CaptureGallery__.js', "if (btn) btn.hidden = inCaps;", "void 0;"),
    ('core: getExportImage never set', 'UiBridge__.js', "            na_exportRatio = window.devicePixelRatio || 1;\n            na_exportImage = img;\n", "            na_exportRatio = window.devicePixelRatio || 1;\n\n"),
    ('toolbar: Folder glows for empty Captures', 'ToolbarMenu__.js', "var photos = core && typeof core.getGalleryImages === 'function' ? core.getGalleryImages('photos').length : thumbs.children.length;", "var photos = thumbs.children.length;"),
]

MENU_FAULTS = [
    ('menu: the browser\'s menu still shows', 'CardMenu__.js', "        e.preventDefault();\n        var card", "        var card"),
    ('menu: text fields lose Cut, Copy, Paste', 'CardMenu__.js', "if (Na__CardMenu__IsEditable(e.target)) { Na__CardMenu__Hide(); return; }", "void 0;"),
    ('menu: Ctrl+Shift blocked (no DevTools)', 'CardMenu__.js', "if (e.ctrlKey && e.shiftKey) { Na__CardMenu__Hide(); return; }", "void 0;"),
    ('menu: photos offered Duplicate and Delete', 'CardMenu__.js', "if (kind === 'capture') {", "if (true) {"),
    ('menu: Esc goes on to the tool', 'CardMenu__.js', "e.stopPropagation();                                                 // <-- Esc closes", "void 0;                                                 // <-- Esc closes"),
    ('menu: a click elsewhere leaves it open', 'CardMenu__.js', "if (Na__CardMenu__IsOpen() && !(na_menu && na_menu.contains(e.target))) Na__CardMenu__Hide();", "void 0;"),
    ('menu: greyed items still run', 'CardMenu__.js', "if (item.off) return;", "void 0;"),
    ('menu: abilities ignored', 'CardMenu__.js', "return { clipboard: a.clipboard !== false, notepad: a.notepad !== false };", "return { clipboard: true, notepad: true };"),
    ('menu: Duplicate without writing what is held', 'CardMenu__.js', "try { core.persistNow(); } catch (_e) { /* the copy goes ahead", "try { void 0; } catch (_e) { /* the copy goes ahead"),
    ('menu: the picture on show, not the card\'s', 'CardMenu__.js', "card.click();                                                    // <-- Opens it", "void 0;                                                    // <-- Opens it"),
    ('menu: bakes before the picture loads', 'CardMenu__.js', "if (!loaded || c.getImageSize().w > 0) { fn(); return; }", "{ fn(); return; }"),
    ('menu: off the window\'s edge', 'CardMenu__.js', "menu.style.left = Math.max(NA_MARGIN, Math.min(x, window.innerWidth  - w - NA_MARGIN)) + 'px';", "menu.style.left = x + 'px';"),
    ('menu: answers not shown', 'CardMenu__.js', "Na__CardMenu__Toast(result.message || (result.ok ? 'Done.' : 'That did not work.'), !result.ok);", "void 0;"),
    ('menu: a cancelled box shown as news', 'CardMenu__.js', "if (result.cancelled) return;", "void 0;"),
    ('bake: a photo refused', 'CaptureGallery__.js', "var path   = core && (inCaps || which !== 'capture') ? core.getImageKey() : '';", "var path   = core && inCaps ? core.getImageKey() : '';"),
    ('bake: a photo named like a capture', 'CaptureGallery__.js', "(marked ? '__MarkedUp__' : (hex ? '__ViewportCapture__' : ''))", "(marked ? '__MarkedUp__' : '__ViewportCapture__')"),
    ('bake: Save As sent as a copy', 'CaptureGallery__.js', "else piece.action = action;", "else piece.action = 'clipboard';"),
    ('page: the menu script not inlined', 'UiLayout__.html', "{{CARD_MENU_SCRIPT}}", ""),
    ('notepad: a marked photo sent as its file', 'CaptureGallery__.js', "if (action === 'notepad' && !inCaps && !marked) {", "if (action === 'notepad' && !inCaps) {"),
    ('notepad: an unmarked photo baked', 'CaptureGallery__.js', "if (action === 'notepad' && !inCaps && !marked) {", "if (false) {"),
    ('notepad: the Fetch\'s answer on a button', 'CaptureGallery__.js', "if (result && result.which === 'fetch') {", "if (false) {"),
    ('notepad: the photo\'s Send keeps the old file route', 'NotepadLink__.js', "if (gallery && typeof gallery.bake === 'function') { gallery.bake('notepad', null, { which: 'send' }); return; }", "void 0;"),
    ('notepad: the Fetch hook missing', 'CaptureGallery__.js', "window.Na__ImageViewer__FetchToNotepad   = function()", "window.Na__ImageViewer__FetchToNotepadX = function()"),
    # The clipboard is Adam's (VALIDATOR V5, board post 18): with the stub gone the harness stops before anything copies
    ('clipboard: the stub left out of the page', 'tests/perspective_ui_harness.js', "html = html.replace(/<head>/i, function(m) { return m + '\\n' + CLIPBOARD_STUB; });", "void 0;"),
    ('clipboard: a copy not recorded', 'tests/perspective_ui_harness.js', "calls.push({ kind: 'execCommand', command: c, text: selectedText() }); return true;", "return true;"),
]

# Clip (contract 4.10), against clip.ui.test.js
CLIP_FAULTS = [
    ('clip: the screen\'s pixels, not the photo\'s', 'UiBridge__.js', "var k    = 1 / na_viewer.zoom;", "var k    = 1;"),
    ('clip: not turned', 'UiBridge__.js', "            octx.rotate(na_viewer.rotation);", "            void 0;"),
    ('clip: no marks', 'UiBridge__.js', "            Na__ImageViewer__RunOverlayRenderers();\n        } finally {\n            na_canvas      = kept.canvas;\n            na_ctx         = kept.ctx;\n            na_snapMarker  = kept.marker;\n            na_viewer.zoom = kept.zoom;", "            void 0;\n        } finally {\n            na_canvas      = kept.canvas;\n            na_ctx         = kept.ctx;\n            na_snapMarker  = kept.marker;\n            na_viewer.zoom = kept.zoom;"),
    ('clip: the longest side not held', 'UiBridge__.js', "if (long > edge) k *= edge / long;", "void 0;"),
    ('clip: the view left changed', 'UiBridge__.js', "na_viewer.zoom = kept.zoom;\n            na_viewer.offX = kept.offX;", "void 0;\n            na_viewer.offX = kept.offX;"),
    ('clip: no JPEG when too big', 'CaptureGallery__.js', "for (var q = 0; Na__CaptureGallery__Bytes(dataUrl) > limits.max_bytes && q < NA_JPEG_STEPS.length; q++) {", "for (var q = 0; false; q++) {"),
    ('clip: allowed in Captures', 'CaptureGallery__.js', "var path = core && !inCaps ? core.getImageKey() : '';", "var path = core ? core.getImageKey() : '';"),
    ('clip: the answer goes to the Capture tile', 'CaptureGallery__.js', "if (data.taken && data.taken.kind === 'clip') {", "if (false) {"),
    ('clip: the button shown in Captures', 'CaptureGallery__.js', "if (clip) { clip.hidden = inCaps;", "if (clip) { clip.hidden = false;"),
    ('clip: never busy', 'CaptureGallery__.js', "        if (na_clipBusy) return null;\n        Na__CaptureGallery__SetClipBusy(true);", "        if (na_clipBusy) return null;"),
    ('clip: the tainted photo not read again', 'CaptureGallery__.js', "na_waiting = { path: path, action: 'clip', capture: false, which: null };", "na_waiting = null;"),
    ('clip: no room made for it on the bar', 'CaptureGallery__.js', "if (bar) bar.classList.toggle('naImageViewer__StatusBar--clip', !!clip && !clip.hidden);", "void 0;"),
    ('clip: the menu item without its icon', 'CardMenu__.js', "NA_NEED_SU, icon: 'naImageViewer_btnClip' }", "NA_NEED_SU }"),
    ('clip: the menu icon lost while the button is busy', 'CardMenu__.js', "if (!svg && src && src.na_labelHtml) {", "if (false) {"),
    ('clip: the menu words out of line', 'CardMenu__.js', "var iconed = items.some(function(i) { return !!i.icon; });", "var iconed = false;"),
    ('clip: the bar icons kept at the narrowest', 'Styles__.css', ".naImageViewer__StatusBar--clip .naImageViewer__BtnIcon { display : none; }", ".naImageViewer__StatusBar--clip .naImageViewer__BtnIcon { }"),
    ('clip: the long words back too soon', 'Styles__.css', "@media (max-width: 960px) {", "@media (max-width: 900px) {"),
    ('clip: the menu item missing', 'CardMenu__.js', "{ id: 'clip', label: 'Clip View to Captures'", "{ id: 'clipX', label: 'Clip View to Captures'"),
]

DIALOG_FAULTS = [
    ('attach: app observer added twice', 'CaptureDialog__.rb', "if !@na_app_attached && defined?(Na__ImageCarousel__CaptureAppObserver)", "if defined?(Na__ImageCarousel__CaptureAppObserver)"),
    ('notice: a refresh booked per notice', 'CaptureDialog__.rb', "            return if @na_timer\n", "\n"),
    ('list: sent again unchanged', 'CaptureDialog__.rb', "return nil if !force && signature == @na_signature && select.nil? && !open && taken.nil?", "nil"),
    ('list: marks not sent', 'CaptureDialog__.rb', "loaded = na_saved_work(model, paths)", "loaded = {}"),
    ('capture: Markup not asked for', 'CaptureDialog__.rb', "'open'     => open ? true : false,", "'open'     => false,"),
    ('model change not followed', 'CaptureDialog__.rb', "na_watch_model(::Sketchup.active_model)                  # <-- Follow", "nil                  # <-- Follow"),
    ('closing model kept', 'CaptureDialog__.rb', "na_release_model if na_same_model?(model, @na_model)", "nil"),
    ('detach: app observer left', 'CaptureDialog__.rb', "::Sketchup.remove_observer(@na_app_observer)", "nil"),
    ('delete: not asked', 'CaptureDialog__.rb', "asked = confirm ? confirm.call(caption) : na_ask(caption)", "asked = true"),
    ('delete: held marks not written first', 'CaptureDialog__.rb', "flush.call if flush\n                    result", "nil\n                    result"),
    ('gone: a deleted capture takes marks', 'CaptureDialog__.rb', "!Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__IdsInModel(model).include?(id)", "false"),
    ('DialogManager: Save Image writes a capture', 'DialogManager__.rb', "if defined?(Na__ImageCarousel__CaptureStore) && Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__KeyForPath(source)", "if false"),
    ('DialogManager: Send answers the Snapshot', 'DialogManager__.rb', "which = %w[capture send fetch].include?(part['which']) ? part['which'] : 'snapshot'", "which = 'snapshot'"),
    ('DialogManager: marks for a gone capture queued', 'DialogManager__.rb',
     "            return if na_capture_gone?(payload)\n            root   = na_markup_root(Sketchup.active_model)\n            result = Na__ImageCarousel__MarkupPersistence.",
     "            root   = na_markup_root(Sketchup.active_model)\n            result = Na__ImageCarousel__MarkupPersistence."),
    ('duplicate: held marks not written first', 'CaptureDialog__.rb', "flush.call if flush\n            entry", "nil\n            entry"),
    ('duplicate: the copy not selected', 'CaptureDialog__.rb', "Refresh(dialog, model, force: true, select: entry['path'])", "Refresh(dialog, model, force: true)"),
    ('rename: list not refreshed', 'CaptureDialog__.rb', "Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: true) if answer['changed']", "nil if answer['changed']"),
    ('list: a rename is no change', 'CaptureDialog__.rb', "[e['id'], e['number'], e['path'], e['caption']]", "[e['id'], e['number'], e['path']]"),
    ('abilities: not sent', 'CaptureDialog__.rb', "'abilities' => na_abilities", "'abilities' => nil"),
    ('copy image: temp file gone before the runner reads it', 'CaptureDialog__.rb', "File.binwrite(path, bytes)\n            clipboard", "File.binwrite(path, bytes)\n            File.delete(path)\n            clipboard"),
    ('copy image: temp file never deleted', 'CaptureDialog__.rb', "                File.delete(path) if File.file?(path) rescue nil\n                said", "                nil\n                said"),
    ('copy image: told before the runner reports', 'CaptureDialog__.rb', "unless answer['pending']", "if true"),
    ('save as: no .png added', 'CaptureDialog__.rb', "path += '.png' unless File.extname(path).casecmp('.png').zero?", "nil"),
    ('save as: folder not remembered', 'CaptureDialog__.rb', "::Sketchup.write_default(NA_DEFAULTS_SECTION, 'SaveAsDir', File.dirname(path))", "nil"),
    ('save as: the page\'s name trusted', 'CaptureDialog__.rb', "gsub(/[^A-Za-z0-9_.-]/, '_')", "itself"),
    ('defer: fires twice', 'CaptureDialog__.rb', "                next if fired\n", "\n"),
    ('defer: runs inside the callback', 'CaptureDialog__.rb', "            ::UI.start_timer(0, false) do\n                next if fired", "            [1].each do\n                next if fired"),
    ('DialogManager: Rename\'s box inside the callback', 'DialogManager__.rb', "Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Defer do\n                        Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Rename", "[1].each do\n                        Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Rename"),
    ('DialogManager: Save As\'s panel inside the callback', 'DialogManager__.rb', "Na__ImageCarousel__CaptureDialog__Baked(dialog, action, bytes, name) unless action == 'saveas'", "Na__ImageCarousel__CaptureDialog__Baked(dialog, action, bytes, name)"),
    ('DialogManager: mismatched pieces joined', 'DialogManager__.rb', "return { ok: false, message: \"#{label}: the pieces do not belong together.\" } if held[:pieces].length != count", "nil"),
    ('DialogManager: baked pieces not wired', 'DialogManager__.rb', "dialog.add_action_callback('image_baked_part')", "dialog.add_action_callback('image_baked_partX')"),
    ('fetch: ok with the viewer hidden', 'DialogManager__.rb', "return { ok: false, message: 'Open the Image Viewer on a picture first, then Fetch Image.' } unless self.Na__ImageViewer__CurrentImage", "nil unless self.Na__ImageViewer__CurrentImage"),
    ('fetch: the page never asked', 'DialogManager__.rb', "na_execute_safely(@na_dialog, 'Na__ImageViewer__FetchToNotepad', nil)", "nil"),
    ('DialogManager: detach does nothing', 'DialogManager__.rb', "            Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Detach\n", "            nil\n"),
    # Clip (contract 4.10)
    ('clip: not opened with the pen', 'CaptureDialog__.rb', "open: true, taken: taken)\n            taken\n        rescue StandardError => e\n            puts \"#{NA_LOG_PREFIX} clip failed", "open: false, taken: taken)\n            taken\n        rescue StandardError => e\n            puts \"#{NA_LOG_PREFIX} clip failed"),
    ('clip: answered as a capture (no kind)', 'CaptureDialog__.rb', "taken = { 'ok' => true, 'kind' => 'clip', 'path'", "taken = { 'ok' => true, 'path'"),
    ('clip: the limits not sent', 'CaptureDialog__.rb', "'limits'   => na_limits", "'limits'   => nil"),
    ('clip: flies like a capture', 'CaptureDialog__.rb', "entry = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__Clip(", "na_flight(:Arm, model)\n            entry = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__Clip("),
    ('clip: the pieces never joined', 'DialogManager__.rb', "joined = na_join_pieces(part, 'Clip')", "joined = part['data'].to_s"),
]


def target(root, name):
    """A module file by its suffix, or a test file by its path below the module ('tests/...')."""
    return root / name if name.startswith('tests/') else root / (P + name)


def plant(root, name, old, new):
    path = target(root, name)
    text = path.read_text(encoding='utf-8')
    if text.count(old) != 1:
        return None
    path.write_text(text.replace(old, new), encoding='utf-8', newline='')
    return text


def count(text):
    """(passed, failed) from a suite's output. A suite that stopped after a FAIL line still caught the fault;
    (0, -1) only when it stopped with no FAIL at all (a broken plant, or a fault that crashes the suite: look)."""
    m = re.search(r'(\d+) passed, (\d+) failed', text)     # <-- A failing suite raises: its count may follow on stderr
    if m:
        return (int(m.group(1)), int(m.group(2)))
    fails = len(re.findall(r'^FAIL ', text, re.M))
    return (0, fails) if fails else (0, -1)


def run_ruby(root, scripts, suite='capture_store.rb.test'):
    r = subprocess.run([sys.executable, str(Path(scripts) / 'su_ruby.py'), 'run', str(root / 'tests' / suite)],
                       capture_output=True, text=True, encoding='utf-8', errors='replace')
    return count(r.stdout + r.stderr)


def run_page(root, pw, chrome, suite='capture_gallery.ui.test.js'):
    r = subprocess.run(['node', str(root / 'tests' / suite), pw, chrome],
                       capture_output=True, text=True, encoding='utf-8', errors='replace')
    return count(r.stdout + r.stderr)


def main():
    scripts = sys.argv[1]
    which = sys.argv[2] if len(sys.argv) > 2 else 'all'
    pw = sys.argv[3] if len(sys.argv) > 3 else 'playwright'
    chrome = sys.argv[4] if len(sys.argv) > 4 else ''
    work = Path(tempfile.gettempdir()) / 'na_capture_faults' / MODULE.name
    if work.exists():
        shutil.rmtree(work)
    shutil.copytree(MODULE, work, ignore=shutil.ignore_patterns('out', '95__DevReports', '__pycache__'))
    # The capture store's real cache folder is outside the module: the suites point it at temp folders.
    sets = []
    if which in ('ruby', 'store', 'all'):
        sets.append(('store', RUBY_FAULTS, lambda: run_ruby(work, scripts)))
    if which in ('ruby', 'dialog', 'all'):
        sets.append(('dialog', DIALOG_FAULTS, lambda: run_ruby(work, scripts, 'capture_dialog.rb.test')))
    if which in ('page', 'all'):
        sets.append(('page', PAGE_FAULTS, lambda: run_page(work, pw, chrome)))
    if which in ('page', 'menu', 'all'):
        sets.append(('menu', MENU_FAULTS, lambda: run_page(work, pw, chrome, 'card_menu.ui.test.js')))
    if which in ('page', 'clip', 'all'):
        sets.append(('clip', CLIP_FAULTS, lambda: run_page(work, pw, chrome, 'clip.ui.test.js')))
    bad = 0
    for kind, faults, run in sets:
        base = run()
        expected_fails = base[1]
        print(f'{kind}: unbroken copy {base[0]} passed, {base[1]} failed')
        if base[1] < 0:
            print(f'{kind}: the suite did not run'); bad += 1; continue
        for label, name, old, new in faults:
            kept = plant(work, name, old, new)
            if kept is None:
                print(f'BROKEN  {label}: the text to swap is not there exactly once'); bad += 1; continue
            try:
                passed, failed = run()
            finally:
                target(work, name).write_text(kept, encoding='utf-8', newline='')
            caught = failed > expected_fails or failed < 0
            word = 'MISSED' if not caught else ('CRASHED' if failed < 0 else 'CAUGHT')   # <-- CRASHED: look at it, a broken file proves nothing
            print(f"{word}  {label}  ({passed} passed, {failed} failed)")
            if not caught:
                bad += 1
    shutil.rmtree(work.parent, ignore_errors=True)
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
