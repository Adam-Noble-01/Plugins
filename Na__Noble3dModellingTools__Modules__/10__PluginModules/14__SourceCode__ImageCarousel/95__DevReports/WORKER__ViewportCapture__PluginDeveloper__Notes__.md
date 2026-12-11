# WORKER__ViewportCapture__PluginDeveloper: Notes

Session `local_7102bfe8-5b77-41c1-94b8-836276ab98db`, effort xhigh. Written only by A. Newest first.

## Final Sweep · 14:33 · After B's M5 (Board Post 23; the MANAGER, 14:15)

**Status:** all green. Sent to the MANAGER at 14:33.

- **35 suites, 2,291 passed, 0 failed:**
  - page, 22 suites, 1,354 checks;
  - unit, 3 suites, 122 checks;
  - Ruby, 10 suites, 815 checks.
  - B's new keys are in: markup 132, markup_annotation 94, markup_looks 53, markup_registry 34.
- **Planted faults:** capture_faults.py 141 of 141 caught (store 37, dialog 39, page 22, menu 25, clip 18). B's
  markup_planted_faults.py was not run, as the MANAGER asked.
- **Other checks:**
  - Notepad ImageLink suite 78/0;
  - syntax 16/16 on 2025 and 2026;
  - lint 0 errors and 0 warnings;
  - node --check clean.

## M7 · 13:46 · Clip's Icon (Board Post 22), and the Final Note

**Status:** done and checked. This is my final note; a final sweep follows once B's M5 lands (board post 23).

**Sent to the MANAGER, 13:46:**

> A, final note: M7 done, Clip's icon is wired.
>
> Done:
> - D's icon is on the Clip button, before the word, as on Capture New.
> - The card menu's Clip View to Captures shows the same icon, cloned from the button, and keeps it even while the
>   button says Clipping.
> - Every menu row keeps an icon column, so the words line up.
> - The icon costs the Photos bar 18 px. Its short words now run up to 960 px, the spacing tightens up to 780 and
>   680 px, and at 650 px and below the two bar icons go, keeping their words. Measured at every width from 620 to
>   1200 px: no overflow, at least 6 px in hand.
>
> Checked:
> - All 22 page suites, 1,329 passed, 0 failed (clip.ui 34, capture_new.ui 122, card_menu.ui 57, toolbar.ui 208).
> - Ruby: photo_info 77/0, capture_store 145/0, capture_dialog 105/0.
> - Page, menu and clip faults 65 of 65 caught, 5 of them new for the icon.
> - Syntax 16/16 on 2025 and 2026; lint 0 errors and 0 warnings; every JS file passes node --check; the SVG parses.
>
> One suite flake fixed: clip.ui once timed out waiting for a clip under load. Its wait is now 20 s, with a note on
> timeout, and it passed three runs in a row.
>
> Next: the final sweep once B's M5 lands (post 23). None of my code takes A or M.

### 1. What Was Wired

- **The Clip button:** D's `Icon__ImageViewer__ClipView__.svg` (a viewport frame with two crop corners), inline
  through `{{ICON:...}}`, before the word, as on Capture New (`Btn--withIcon`, `aria-label="Clip"`). Clipping and
  Failed show the word alone, and the icon comes back with the word, as on Capture New.
- **The card menu:**
  - Clip View to Captures shows the same icon, cloned from the Clip button, so there is one source.
  - While the button says Clipping or Failed, the icon comes from the button's kept words.
  - With any icon in the menu, every row keeps a 13 px icon column, so the words line up; the slot is aria-hidden.
  - `inspect()` trims the label, since the SVG brings its own white space.
- **The bar, measured again:** the icon costs about 18 px, so the Photos bar with Clip:
  - has short words up to 960 px (was 940);
  - tightens its spacing up to 780 px (was 750), and again up to 680 px (was 660);
  - drops both bar icons, keeping their words, at 650 px and below.
  - At every width from 620 to 1200 px: no overflow in either gallery, at least 6 px in hand where the long words
    come back (961 px), and at least 13 px everywhere else. Captures are unchanged.
- `photo_info` now passes its "every icon is used and inlined" check for the new icon.

- **14:00, for B's M5 keys (the MANAGER, 13:59):** four tooltip swaps in UiLayout.html, each made only once its old
  text was found exactly once: Markup (M); Pen (P) and Highlighter (H) with "Hold Shift for a straight line"; and
  Annotation (A), which was T. Confirmed to the MANAGER.

### 2. Tests

- **clip.ui, 34 checks** (5 new):
  - the button has its icon before its word;
  - icon and word come back after Clipping;
  - the menu row has the icon, and only that row;
  - every row has the column and the words line up;
  - the menu icon shows even while the button says Clipping;
  - the bar never scrolls sideways at 620, 650, 651, 680, 681, 780, 781, 821, 901, 955 and 961 px;
  - the icons go at 650 px and below.
- **capture_new.ui, 122 checks:** the Photos short words up to 960 px, and the widths 650, 651, 681, 780, 781, 960
  and 961 added.
- **Sweep, 13:32 to 13:45:**
  - all 22 page suites, 1,329 passed, 0 failed (after the clip.ui wait fix, three clean runs);
  - photo_info 77/0, capture_store 145/0, capture_dialog 105/0.
- **Faults:** page 22, menu 25 and clip 18 caught, 65 of 65, with 5 new:
  - the menu item without its icon;
  - the menu icon lost while busy;
  - the menu words out of line;
  - the bar icons kept at the narrowest;
  - the long words back too soon.
  The store (37) and dialog (39) sets were all caught at M6, and no Ruby changed in M7: 141 faults in all.
- **Other checks:** su_ruby syntax 16/16 on 2025 and 2026; su_lint 0 errors and 0 warnings (4 info notes: line
  endings in FolderScanner and Run, not mine); node --check on every JS file; the SVG parses.
- **Flake fixed:** under load, clip.ui once waited 8 s for a clip whose photo is decoded again. The wait is now 20 s
  and prints the button, the last clip and the pieces if it ever times out.

## M6 · 13:25 · Clip (contract 4.10)

**Status:** done and checked. Sent to the MANAGER at 13:25, with the urgent ScreenPixels fix (section 4) and V5
(section 5).

**Sent to the MANAGER, 13:25:**

> A, M6 Clip is done (contract 4.10), and the ScreenPixels fix is tested.
>
> Done:
> - Clip sits after Capture New (post 21).
> - It takes the view at the photo's own pixels, turned, with its marks, within 4,096 px, as one undo step
>   captioned "Clip NN: name", then opens Captures with the pen.
> - The card menu has Clip View to Captures.
> - With Clip showing, the Photos bar gets its own short words and spacing, so the bar never scrolls sideways from
>   620 to 1200 px.
> - capture_store section 9 covers your five ScreenPixels cases, with 4 planted faults.
>
> Checked:
> - 35 suites, 2,252 passed, 0 failed.
> - capture_flight.ui 29/0 and capture_new.ui 114/0 on my run, so C's three flight failures do not reproduce with
>   Clip in.
> - All 136 planted faults caught.
> - Notepad ImageLink 78/0.
> - Syntax 16/16 on 2025 and 2026; lint clean.
>
> Next: your word on M7. Defaults and follow-ups are in my notes: M6 section 2, and section 6.

### 1. What Was Built

- **The Clip button** (`naImageViewer_btnClip`, plain text "Clip") sits just after Capture New, inside its dividers,
  per the MANAGER's ruling (board post 21): `Snapshot to Notepad, Send to Notepad | Capture New, Clip | Save Image,
  Reveal, Copy Path`. It shows in Photos only and is disabled with no photo.
- **Room for Clip on the bar.** Clip costs the Photos bar about 41 px, and the first sweep caught it: the long words
  overflowed at 821 and 901 px, and in a probe at every width from 620 to 1200 px even the short words overflowed
  at 620 to 643 and 681 to 725 px.
  - While Clip shows, `CaptureGallery` Sync puts the class `naImageViewer__StatusBar--clip` on the bar.
  - Its CSS gives the short words up to 860 px and from 861 to 940 px, and tightens the spacing below 750 px and
    again below 660 px (gap 4, button padding 4).
  - Captures keep their old breakpoints. Measured again at every width: no overflow in either gallery, and at
    least 4 px in hand where the long words come back (the old rule keeps 5).
  - The probe is kept as `tests\out\bar_width_probe.js`.
- **`capture_new.ui` is now A's** (post 21). Its order and width checks follow Clip: the Photos order includes Clip,
  and its short-word widths are by gallery, with 660, 661, 750, 751, 940 and 941 px added. Every other check is
  kept as the second team wrote it.
- **A photo card's menu** gains "Clip View to Captures" after Send to Notepad. Like every item, it opens the card's
  photo first, so on another photo it clips that photo as it opens (fitted, so the whole photo).
- **`Core.renderClip(source, maxEdge)`** (UiBridge, beside renderView) works out the part of the photo on screen: the
  canvas cut to the photo's turned footprint. It draws that part again at k photo pixels per screen pixel, where
  k = 1 / zoom, made smaller only to keep the longest side within the store's edge. The overlays draw through the
  same view, scaled by k about the clip's corner, at the screen's ratio times k, so the marks sit on the photo
  exactly as on screen. The view is put back whatever happens.
- **The bake** (`CaptureGallery`, action 'clip') works on photos only. It uses the untainted copy through
  `read_image_data`, as every bake does. It sends PNG, or JPEG at 0.92, 0.85 then 0.75 when the PNG is past the
  store's byte limit. Too big even then is refused, plainly ("zoom in a little"). It goes in pieces through the new
  `capture_clip_part`, `{ id, index, count, data, source, format }`.
- **Ruby:**
  - `CaptureStore__Clip(model, bytes, source)` is Capture's twin for page bytes. The encoder checks the bytes and
    refuses anything past 4,096 on the longest side. The cache file is written atomically, then ONE undo step
    ("Image Viewer: Clip View to Captures") writes the record, the chunks and the next number. The cache file goes
    if the model refuses.
  - The caption is "Clip NN: <photo name>", numbered with the captures. The name loses its folder and extension and
    is cut with "..." to fit 80 characters (`ClipCaption`).
  - `CaptureDialog__Clip` answers with the list as a capture does: 'taken', 'select', 'open', and 'kind' => 'clip'.
    So the left bar switches to Captures, selects the clip and opens Markup with the pen.
  - There is no capture animation for a clip: the picture never left the viewer.
  - The list now carries `limits` `{ max_bytes, max_edge }` from the store's config, so the page keeps inside them.
- **Answers:** Clipping on the button until Ruby's list comes back. A failure shows on the Clip button and the foot
  line, never on the Capture tile.

### 2. Defaults Taken (the MANAGER may rule otherwise)

1. **Clip on a capture is refused** ("Clip takes a photo"): the contract names Photos.
2. **The caption's photo name** is the file name without its extension ("Clip 03: Front Elevation").
3. **A clip zoomed in past 100 percent** has fewer pixels than the screen showed, because it is at the photo's own
   pixels, as asked. Its marks keep their on-screen look, scaled with the photo.
4. **The Clip button has no icon yet.** D could draw one; Capture New's shape would suit it.

### 3. Tests

- **New suite `tests\clip.ui.test.js`, 29 checks:**
  - the button is in Photos only;
  - a zoomed and panned photo with a polygon is clipped at view size / zoom, and checked pixel by pixel against the
    photo file through the page's own view maths;
  - the polygon is in the clip, and the view on screen is left unchanged;
  - Clipping shows until Ruby answers, and a second press does nothing;
  - Ruby's answer switches to Captures, selects the clip and opens Markup with the pen;
  - a turned photo is checked against the file;
  - a failure shows on the Clip button and the foot line, and the Capture tile is untouched;
  - the store's edge holds the whole view, scaled and never cropped;
  - too big as PNG goes as JPEG, and too big even as JPEG is refused;
  - the card menu's item clips that card's photo;
  - the bar never scrolls sideways at 640, 700, 821, 901 or 935 px.
- **Ruby:** `capture_store` section 8 (clip: captions, one undo step, numbering, JPEG, refusals) and section 9 (the
  screen pixels), 145 checks. `capture_dialog` section 8c (pieces, select, open, kind, limits, no flight, errors),
  105 checks.
- **Updated:**
  - `card_menu.ui`: the photo menu now lists Clip View to Captures;
  - `capture_new.ui` (now A's): the order, and short words by gallery.
- **Full sweep, 13:15 to 13:25:**
  - 35 suites, 2,252 passed, 0 failed: page 22 suites with 1,316 checks, unit 3 with 122, Ruby 10 with 814;
  - the second team's `capture_flight.ui` passes 29/0 and `capture_flight.rb` 129/0;
  - Notepad ImageLink suite 78/0;
  - su_ruby syntax 16/16 (2025 and 2026), su_lint 0/0/0, node --check clean.
- **Planted faults: 136, all caught.** Store 37, dialog 39, page 22, menu 25 and clip 13 (the new set, run by
  `capture_faults.py clip`).
  - The first sweep missed two clip faults. "The longest side not held" slipped through because a size clamp hid a
    crop; the suite now checks the whole view is in the clip. "Never busy" slipped through because busy was set in
    two places; it is now set once, at the press.
  - Four older faults matched twice once Clip repeated their text. They now carry enough context to match once.

### 6. Follow-Ups for the MANAGER

1. The Clip button has no icon. D could draw one in Capture New's style.
2. Undoing a clip resets the next number, as it does for any capture.
3. C reported 3 failures in `capture_flight.ui` at 12:41. On my run at 13:15, with Clip in, it passed 29/0, so none
   are caused by Clip; if they come back on C's machine, they are timing, for the second team.

### 4. Also This Milestone: the Instant Capture After a Reload (the MANAGER, 12:47, Urgent)

- **The cause:** after a Reload Plugin Data, `@na_config` and `NA_DEFAULT_CONFIG` survive from before the second
  team's edit, with no `:source`. So `cfg[:source] == 'screen'` was false and every capture took the slow render
  (17 to 19 s on Topham, against 0.06 s from the viewport's own pixels).
- **The swap, sent to the MANAGER at 12:48:** in `CaptureStore__ScreenPixels`, `return nil if view.nil? ||
  cfg[:source] == 'render'`. Only an explicit 'render' renders; a missing source takes the screen.
- **Tests, `capture_store.rb.test` section 9:** doubles for the screen grabber and `Sketchup::ImageRep`.
  - ScreenPixels gives nil for: render, no view, the wrong size, the wrong depth, short data, a grabber that raises,
    and no grabber.
  - A config cache with no source takes the screen.
  - `Capture(pixels:)` goes through `set_data(64, 48, 32, 0, data)` and `save_file` to the temp file, answers
    'screen', makes no write_image call, takes one undo step and caches the saved bytes.
  - `set_data` or `save_file` raising, or saving nothing, falls back to write_image and answers 'render'. No temp
    file is left.
  - `pixels: nil` and pixels of another size render exactly as before.
  - 145 passed, 0 failed.
- **Four planted faults in the store set:** a cache with no source renders; the render setting ignored; saved pixels
  answered as a render; a refused ImageRep not rendered instead.
- **Lesson:** a setting added to a cached config must default safely when the cache predates it. Read
  `cfg[:key] != 'other'`, never `cfg[:key] == 'new'`: Reload Plugin Data keeps both `@na_config` and frozen
  constants.

### 5. Also This Milestone: V5, the Real Clipboard (Board Post 18)

- **The cause:** `card_menu.ui` pressed Copy Path, which runs a real `document.execCommand('copy')` in the page. The
  stub belonged in the shared harness and was missing.
- **The fix, once for every suite:** `tests\perspective_ui_harness.js` writes `clipboardStub()` as the first script
  in the head of every page `assemble()` builds, before any viewer script. It records execCommand copy, cut and
  paste and `navigator.clipboard` writeText, write, readText and read in `window.__clipboardCalls`. `open()` stops
  with "0 passed, 1 failed" unless `window.__clipboardStubbed` is true.
- **Proof:**
  - a probe through the guard recorded a copy, its text included;
  - `card_menu.ui` checks the stub first and that Copy Path's record holds the photo's path;
  - two planted faults (stub left out, copy not recorded) are caught;
  - the fault runner can now plant in a test file (`target()`, a `tests/...` name).
- **Lesson:** every new page suite reads `window.__clipboardCalls` for anything it copies, and never calls a page
  hook bare (`window.X && window.X(null)`, as Ruby does). A bare call crashes the suite when a fault removes the hook.

## M5 · 12:16 · The card menu (contract 4.8) and into the Notepad with the marks (4.9)

**Status:** done: contracts 4.8 and 4.9 built. Checked: 31 suites, 1,943 passed, 0 failed; 106 planted faults all
caught; the Notepad's ImageLink suite 78/0 with its two live RequestFetch checks run; syntax 14/14 on 2025 and 2026;
lint clean. Next: M6, Clip (contract 4.10), starting now.

**Sent to the MANAGER, 12:17:** "A, M5 done: the card menu (4.8: Duplicate, Copy Image, Rename, Send, Save As, Delete; photos Copy, Send,
Reveal, Copy Path; browser menu gone outside text fields, Ctrl+Shift keeps it) and one bake for every way out (4.9:
RequestFetch, a marked photo's Send baked, an unmarked one as its file); Copy written for the dimension and tool state
stores. Checked: 31 suites 1,943/0 (card_menu 55 new, capture_store 107, capture_dialog 94); 106 planted faults all
caught; Notepad ImageLink suite 78/0 with both live RequestFetch checks run; syntax 14/14 on 2025 and 2026; lint
clean; Adam's checklist gains sections 7 and 8. Defaults for your ruling are in the notes' M5 section 2. Next: M6,
Clip (4.10), starting now."

### 1. What Was Built

- **The browser's own menu is gone** everywhere in the viewer (`CardMenu__.js`, new, inlined last through
  `{{CARD_MENU_SCRIPT}}`). Text fields keep it: inputs, text areas, selects and editable text, so B's annotation
  words keep Cut, Copy and Paste. Ctrl+Shift+right-click still shows it, for DevTools.
- **A capture card:** Duplicate, Copy Image, Rename, Send to Notepad, Save As, then Delete below a line. **A photo
  card:** Copy Image, Send to Notepad, Reveal, Copy Path. The Component Editor's look: a fixed white panel at the
  pointer, kept inside the window, closed by Esc or a click elsewhere. Esc closes only the menu, never the tool under it.
- **Each item works on the card's own picture:** the card is opened first (as a click does) and, where a bake needs
  it, loaded. Send to Notepad, Delete, Reveal and Copy Path then press the bottom bar's own buttons.
- **Duplicate:** the page writes what is held (`persistNow`), Ruby flushes every store, then ONE undo step
  ("Image Viewer: Duplicate Viewport Capture") writes the next numbered capture with the same bytes and calls each
  store's `Copy` behind `const_defined?` and `respond_to?`. The cache file goes if the model refuses. The list then
  selects the copy.
- **Rename:** SketchUp's input box, from a one-shot timer, never inside the page's callback (plugin skill note 15).
  Spaces tidied, at most 80 characters, empty refused; one undo step ("Image Viewer: Rename Viewport Capture"). The
  list's signature now carries the caption, so an undo of a rename reaches the page.
- **Copy Image:** the one bake, in pieces through `image_baked_part`, written to a temp PNG under the system temp
  folder and handed to `Na__SketchUpNotepad::Na__Clipboard.set_image_file`, behind `defined?`. The runner reads the
  file later, so it is deleted only when the runner reports; copies it never reported go after a day.
- **Save As:** the same bake; `UI.savepanel` from a one-shot timer, opening in the last folder used, else Pictures,
  Documents, home or temp (never ""); `.png` added; the folder remembered.
- **Greyed with a reason:** Ruby's list carries `abilities` `{ clipboard, notepad }`; outside SketchUp every item is
  greyed, "Needs the SketchUp dialog."
- **Ruby's answers** (`OnImageBaked`, `OnCaptureDuplicated`, `OnCaptureRenamed`) show as a short line at the foot
  of the window, red for a failure; a cancelled box says nothing.
- **`Copy` in my two stores:** `DimensionPersistence__Copy` copies the entry verbatim;
  `ToolStatePersistence__Copy` copies count, angle and protractor. Both: no `rescue`, no operation, true when
  anything was copied.
- **Contract 4.9, one bake for every way out:** a photo's Send, the Notepad's Fetch, Copy Image and Save As all use
  `CaptureGallery.bake`. A marked photo goes baked ("Marked Up: <file name>", `<stem>__MarkedUp__.png`); an unmarked
  photo goes as its file (`send_to_notepad`), as before. `Na__ImageViewer__RequestFetch` on the DialogManager answers
  at once with the Notepad's exact words, and asks the page (`Na__ImageViewer__FetchToNotepad`). Ruby's
  `notepad_snapshot_part` keeps `which` 'send' and 'fetch' (anything else is a snapshot).

### 2. Defaults Taken (the MANAGER may rule otherwise)

1. **A capture always goes into the Notepad baked,** even unmarked, through Fetch too, so it keeps its "Viewport
   Capture NN" caption (contract 4.6). Contract 4.9's "unmarked: the file" is applied to photos only.
2. **Delete from the menu** presses the bottom bar's Delete, whose message box still opens inside the callback, as at
   M3 (Adam is testing it live). Rename and Save As use the one-shot timer.
3. **The Fetch's answer** shows as the foot line, not on a button: the Notepad started it.

### 3. Tests

- **The sweep, 31 suites, 1,943 passed, 0 failed:**
  - page: capture_gallery 59, capture_new 86, card_menu 55 (new), count_tool 121, markup 122, markup_annotation 93,
    markup_looks 42, markup_registry 31, measure_edit 55, measure_options 51, measure_persist 21, notepad_link 30,
    perspective 31, perspective_guides 37, protractor 32, thumbs_fold 15, tool_state_persist 20, toolbar 208,
    vector 69, vector_bake 50;
  - unit: count_tool 28, perspective_guides 15, perspective_solver 79;
  - Ruby: capture_dialog 94, capture_store 107, dimension_persistence 43, dimensioned_save 19, markup_persistence 130,
    photo_info 74, tool_state_persistence 51, vector_persistence 75.
- **card_menu.ui (new, 55):** the browser's menu gone, kept in text fields and with Ctrl+Shift; both cards' items;
  greyed with reasons; every item's call; the answers; the window's edge; Fetch and a photo's Send, marked and not;
  the one bake is the whole capture at its own size with the polygon's fill and the annotation in it and untouched
  elsewhere; Send after a Rename carries the new name.
- **106 planted faults, all caught:** 27 store, 34 dialog, 22 page, 23 menu. The first run crashed one
  ("the Fetch hook missing"): the test called the hook bare and threw. It now calls it as Ruby does
  (`window.X && window.X(null)`) and checks the hook is there; the re-run caught all 23 menu faults.
- **Syntax** 14/14 on SketchUp 2025's and 2026's Ruby 3.2.2; **su_lint** 0 errors, 0 warnings on my Ruby;
  **node --check** clean. 2027's Ruby 3.4 is still checked by hand only (M4 section 2).
- **Every test stubs the clipboard** (a `Na__Clipboard` double that records the path and answers later) and writes
  only under temp folders; nothing touched Adam's clipboard, models or Notepad cache.

### 4. For the MANAGER

- The Notepad's ImageLink suite (post 15): 78 passed, 0 failed. Both live checks ran against my real DialogManager: hidden gives exactly
  `{ ok: false, message: 'Open the Image Viewer on a picture first, then Fetch Image.' }`; shown gives ok true and a
  script to the page. The 0.9.55 names are unchanged.
- **Where the clipboard copies wait:** the system temp folder's `Na__ImageViewer__ClipboardCopies`, each deleted when
  the Notepad's runner reports, any left over cleared after a day.
- C's `Copy` and B's `Copy` are both in: the store suite's two cross-store duplicate checks pass.

## M4 · 11:30 · The sweep, Adam's checklist, the last fixes

**Status:** done: A's part of the job is complete. Checked:
- **the full sweep:** 28 suites, 1,594 passed, 0 failed (baseline at 10:41: 20 suites, 1,109 passed, 1 failed):
  - page: capture_gallery 59, count_tool 121, markup 122, markup_looks 39, markup_registry 31, measure_edit 55,
    measure_options 51, measure_persist 21, notepad_link 30, perspective 31, perspective_guides 37, protractor 32,
    thumbs_fold 15, tool_state_persist 20, toolbar 208, vector 69, vector_bake 50;
  - unit: count_tool 28, perspective_guides 15, perspective_solver 79;
  - Ruby: capture_dialog 48, capture_store 86, dimension_persistence 42, dimensioned_save 19, markup_persistence 99,
    photo_info 73, tool_state_persistence 50, vector_persistence 64;
- **55 planted faults** (18 store, 15 dialog, 22 page): all caught;
- **syntax:** 13 of 13 Ruby files compile on SketchUp 2025's and 2026's Ruby 3.2.2; 2027's cannot be checked offline
  (section 2);
- **lint:** 0 errors, 0 warnings. The 11 info notes are older files: CRLF line endings in 7, and a non-ASCII
  character in 4. A's new files are plain ASCII with LF endings;
- **node --check:** every script and test clean.

Next: nothing from A. Adam tests in SketchUp with the checklist.

### 1. Done in M4

- **The NameError in ToolStatePersistence.rb, line 105 (board post 10):** `self.` added before `HasPending`.
  `tool_state_persistence.rb.test` gains "flush with no model and work held: answers, does not raise" and "and keeps
  what is held". With the old line it fails on the NameError; with the fix it is 50/0.
- **`getExportImage`** (post 9), done at 11:25 (M3 section 5).
- **Adam's checklist:** `WORKER__ViewportCapture__PluginDeveloper__AdamChecklist__.md`, marked not yet tested inside
  SketchUp.
- **The command registry needs no entry.** It lists SketchUp's toolbar and menu commands, and the Capture tile is a
  button inside the Image Viewer.
- **There is no version constant in the code.** The plugin registers no `SketchupExtension`, and no file holds
  0.9.55. The version lives only in the DEVLOG heading, which the MANAGER writes (contract section 5.7), so A bumped
  nothing.

### 2. Ruby 3.4 (SketchUp 2027)

- **Its syntax cannot be checked offline:** 2027's Ruby DLL does not boot embedded, and this PC has no standalone
  Ruby. The VALIDATOR has it as UNVERIFIABLE (V2, 10:56).
- **Checked by hand in A's three new files instead:**
  - no `it`;
  - every string appended to is made unfrozen first (`+"..."`, `.dup`), so 3.4's chilled string literals never warn;
  - no `Hash#inspect` output is compared outside the tests.
- **The first run in SketchUp 2027 is the real check** (checklist, before step 1: the Ruby Console stays clear).

## M3 · 11:20 · Galleries, the Capture tile, Send to Notepad, Delete, the undo watch

**Status:** done: the Capture tile, the two galleries fed from the model, Send to Notepad, Delete in one undo step,
and the undo and model watch. Checked:
- the suites the MANAGER named: toolbar.ui 208/0, notepad_link.ui 30/0, perspective.ui 31/0, capture_gallery.ui 57/0;
- Ruby: capture_store 86/0 (B's key line is in, so both cross-store checks pass), capture_dialog 48/0 (new),
  markup_persistence 99/0, dimension_persistence 42/0, tool_state_persistence 48/0, dimensioned_save 19/0,
  vector_persistence 59/0, photo_info 73/0;
- every other page suite and the unit suites: all pass;
- 54 planted faults (18 store, 15 dialog, 21 page): all caught;
- syntax 7/7 on Ruby 3.2.2, node --check clean, su_lint clean on my files.

Next: M4, the full sweep, Adam's checklist, notes complete.

### 1. Files

| File | What |
|---|---|
| `Na__Noble3dModellingTools__ImageCarousel__CaptureDialog__.rb` (new) | The dialog's side: Capture, the list for the page (each capture's marks first), Delete (asked, held marks written, one step), the model and app observers, the gone-capture guard |
| `Na__Noble3dModellingTools__ImageCarousel__CaptureGallery__.js` (new) | The page's side: the tile, Ruby's list, Send to Notepad, Delete, which buttons show |
| `tests\capture_dialog.rb.test` (new) | The dialog's side offline: doubles for the model, view, dialog, observers, timers, message box and the Notepad's ImageLink |
| DialogManager.rb | `{{CAPTURE_GALLERY_SCRIPT}}`, `capture_viewport` and `capture_delete`, the list at `dialog_ready`, detach on close and in `ResetDialog`, Send's `which`, Save Image refused for a capture, marks for a gone capture dropped |
| UiLayout.html, the harness | The `{{CAPTURE_GALLERY_SCRIPT}}` placeholder, after the Notepad link |
| ToolbarMenu.js | The Folder tile glows from the Photos gallery, not from the thumbnails on show |
| Styles.css | `.naImageViewer__Tile--busy` |
| Loader.rb | requires CaptureDialog |
| DimensionPersistence.rb, ToolStatePersistence.rb | `Forget` writes first and drops what is held after, rescuing nothing (board post 7) |

### 2. How it runs

1. **Capture tile:** the page calls `capture_viewport` once, however often the tile is pressed, and the tile reads
   "Capturing". Ruby captures and sends the list with the new capture selected, `open` and `taken` set. The page opens
   Captures on it and calls `Na__ImageViewer__Markup.open('pen')`. A failure reads "Failed" on the tile, with the
   reason in its tooltip.
2. **The list:** `Na__ImageViewer__OnCapturesListed({ captures, select, open, taken })` goes out when the dialog is
   ready, after a capture, after a delete, and after an undo or redo that changed the captures. Each capture's marks,
   dimensions and tool state go just ahead of it, as a folder's do. A list the page already has is not sent again.
   A capture the model no longer holds is forgotten by the page.
3. **Watching:**
   - The ModelObserver (undo, redo) and AppObserver (new, open, activate, close model) only book one
     `UI.start_timer(0, false)`.
   - They are attached at `dialog_ready`, never twice, and detached when the dialog closes and in `ResetDialog`
     (Reload Plugin Data).
   - Models are compared by guid as well as identity.
4. **Send to Notepad:** `core.renderExport` bakes the whole capture with every overlay. A canvas the file taints is
   baked again from the bytes (`read_image_data`). Then `notepad_snapshot_part` is called with `which: 'capture'`, and
   Ruby's answer comes back to the capture's Send button.
   - Marked: `CAP_<hex>__MarkedUp__.png`, captioned "Marked Up: Viewport Capture NN".
   - Not marked: `CAP_<hex>__ViewportCapture__.png`, captioned "Viewport Capture NN".
5. **Delete:**
   1. The page flushes the Core's held tool state, then calls `capture_delete`.
   2. Ruby asks in a SketchUp message box, writes the marks held (so an undo brings back the latest), and deletes in
      one step.
   3. Ruby answers `Na__ImageViewer__OnCaptureDeleted`, and the page forgets the capture only on ok.
6. **Buttons in Captures:** the capture's Send and Delete show (disabled with no capture). The photo's Send and Save
   Image hide; Snapshot, Reveal and Copy Path stay.

### 3. Decisions (defaults, open to the MANAGER)

- **A capture with nothing drawn** goes to the Notepad as `CAP_<hex>__ViewportCapture__.png`, captioned "Viewport
  Capture NN", so its card is not a Marked Up Image. The Notepad shows a caption that does not start with "Marked Up"
  as its detail.
- **Save Image is hidden in Captures, and refused in Ruby for a capture.** Its folder is the cache, and a
  `__DimensionsAdded__` file there would never be purged. Send to Notepad is the way out.
- **Marks sent for a capture the model no longer holds are dropped in Ruby.** While the delete's message box is open,
  a mark sent then would otherwise be written after the delete under a dead key. Polygons go through C's own block,
  so C's `vector_save` is not covered.
- **A model change brings that model's captures,** and the old model's are forgotten. The photos follow the old
  behaviour (unchanged from 0.9.55).

### 4. For B

- **B's forget handler should also drop `na_marksByKey` and `na_storedByKey` for the key.** After an undo of a
  delete, the capture's marks come back through `OnMarkupLoaded`, which skips a path the session still holds marks
  for.

### 5. Board rulings applied

- **Post 7 (Forget):** "Every Forget: no rescue, no operation of its own. Write first, then drop the key's pending
  entry, so a failed delete loses no unsaved marks. Return true when anything went, false when there was nothing to
  remove." Done in the dimension and tool state Forgets (for tool state, every write first, then every drop). "The
  page calls forgetImage only after Ruby answers ok": done, and checked both ways in the page suite.
- **Post 8 (polygons count as marks):** Send to Notepad counts any overlay pixel as a mark, so a capture with only a
  polygon on it goes as Marked Up. The page suite checks it.

- **Post 9 (B's request, approved as a Core addition), 11:25:** `Na__ImageViewer__Core.getExportImage()` returns the
  picture an export is drawing (the `source` given to `renderExport` or `renderView`, else the photo itself), and null
  outside an export. It costs nothing extra: on a tainted photo the Snapshot already draws again from the untainted
  copy that `read_image_data` brings, as Save Image does, and that copy is what `getExportImage` returns in that pass.
  Page check 19 and the planted fault "core: getExportImage never set" cover it. So there is no known limit to put
  on Adam's list.

### 6. Tests and the fault runner

- **New checks:** `tests\capture_dialog.rb.test` (48), and `capture_gallery.ui.test.js` sections 12 to 18 (28 new
  checks, 57 in all).
- **The fault runner read only stdout.** A Ruby suite that fails raises at the end, and su_ruby.py may put that
  output on stderr, so the count line was lost and every such fault looked like a crash. It now reads both, and a
  suite that stops after a FAIL line counts as caught. A suite that stops with no FAIL at all reads CRASHED.
- **A check that compares the real cache folder must follow the module,** not an absolute path. The fault runner
  works on a copy in the temp folder, where an absolute check fails on the unbroken copy and hides one fault.
- **A suite section must stand on its own feet:** a fault in an earlier section left another tab showing, and the
  M3 section then timed out instead of failing its checks.

### 7. Found, not mine

- **A pre-existing NameError in ToolStatePersistence.rb, line 105** (`su_lint` NA001):
  `Na__ImageCarousel__ToolStatePersistence__HasPending` is written without `self.`, so `Flush(nil)` with work held
  raises. It is caught and logged by the DialogManager. The file is mine only for the key line and Forget, so I have
  left it for the MANAGER.

## M2 · 10:58 · The store and the capture path in Ruby

**Status:** done: the capture store and its encoder, mirroring the Notepad's image store; the capture through
`View#write_image`; delete in one undo step through every store's Forget; Forget in the dimension and tool state
stores. Checked: new `tests\capture_store.rb.test` 75 passed, 2 failed, and both failures are the cross-store key
checks that wait for B's one line in MarkupPersistence; `capture_gallery.ui.test.js` 28/28; 26 planted faults
(`tests\capture_faults.py`), 16 Ruby and 10 page, all caught; photo_info 71/0 with every icon in the page. Next: M3,
the DialogManager callbacks, CaptureGallery.js (tile, Send to Notepad, delete), the page suite.

### 1. Files (all A's)

| File | What |
|---|---|
| `Na__Noble3dModellingTools__ImageCarousel__CaptureStore__.rb` | The store: key helper (frozen at M1), config, cache, model data, manifest, `Capture`, `Delete` |
| `Na__Noble3dModellingTools__ImageCarousel__CaptureEncoder__.rb` | Pure Ruby: PNG or JPEG bytes to record plus 16,000-character base64 chunks and back, SHA-256 checked |
| `Na__Noble3dModellingTools__ImageCarousel__CaptureStore__Config__.json` | The sidecar: max edge 4096, antialias, 12 MB limit, purge after 30 days |
| `tests\capture_store.rb.test` | The offline suite (model and view doubles; temp folders only) |
| `tests\capture_faults.py` | The planted-fault runner, on a copy in `%TEMP%\na_capture_faults` |
| DimensionPersistence.rb, ToolStatePersistence.rb | `...__Forget(model, key)` each, nothing else |

### 2. The store, as built

- **The model:** one dictionary per capture, `CAP_3fa9c1d2__Na__Noble3dModellingTools__ImageCarousel__CaptureData`
  (`Record` JSON, `Chunk__0001`...); the counter `Na__Noble3dModellingTools__ImageCarousel__Captures` `NextNumber`.
- **The record keys** are `ViewportCapture__Record__*`. Beside the Notepad's set they hold `Number` and `Caption`.
- **The cache:** `CAP_3fa9c1d2__ViewportCapture__.png`.
  - It is rebuilt from the model when missing or the wrong size, and touched on use.
  - The purge deletes files unused for 30 days, at most once a day per session. It also clears
    `.writing` and `.capturing.png` files left from writes cut short more than an hour ago, and touches nothing else.
  - The longest path on this PC is 202 characters.
- **The capture:**
  - `write_image(filename:, width:, height:, antialias: true, transparent: false)` at the device pixels:
    `View#device_width` (2025.0+), else `vpwidth`. The longest side is held to 4096 and the shape kept.
  - The picture goes to a temp file, then is read, checked and encoded. The cache file is written atomically, then
    the model is written in ONE step, `Image Viewer: Capture Viewport`.
  - If the model refuses, the cache file goes too.
- **The numbers:** taken from the stored counter, or past the highest number held if the counter went missing. A
  deleted number is never given again, even the newest's.
- **Delete:** ONE step, `Image Viewer: Delete Viewport Capture`.
  - The capture's dictionary goes, and every store's `Forget(model, 'capture:cap_...')` is called, each behind
    `const_defined?` and `respond_to?`.
  - The cache file goes after the commit. An undo brings back the model's copy and the cache is rebuilt from it.
  - A store that raises aborts the whole delete.

### 3. Not yet tested inside SketchUp

- **Line weight in a capture:** no `scale_factor:` is passed, so line weight on a high-DPI screen is SketchUp's
  default. Adam's test will say whether lines look as they do on screen.
- **The gallery after an undo:** an undo or redo in SketchUp does not refresh the open gallery yet. That comes in
  M3, with a model observer.

### Lessons

- **A planted fault must leave the file valid Ruby.** A swap that cut a line's trailing comment in half made the suite
  crash, which looks like a catch but proves nothing. Swap the code and keep the comment.
- **The fault runner compares each fault with the copy's own unbroken run, not with the real folder's.** In the copy,
  the check that the real cache path ends in the plugin's `90__AppCache__TempFilesCache` fails, because the copy
  lives in `%TEMP%`.
- **SketchUp 2027's Ruby 3.4 DLL cannot be embedded for offline runs** (`su_ruby.py info`). The suites run on 2026's
  Ruby 3.2; 2027 gets the syntax check only.

## M1 · 10:48 · Interfaces frozen, tile and tabs in the page

**Status:** done: the capture key helper and the Core's forget hook are frozen (below); the Capture tile and the
Photos and Captures tabs are in the page, and the Core serves two galleries. Checked: new suite
`tests\capture_gallery.ui.test.js` 26/26; toolbar 208/0, thumbs_fold 15/0, perspective 31/0, markup 112/1 (the
known "the pen is solid"), all at the 10:41 baseline; the helper compiles on Ruby 3.2 and answers as below. Next: M2,
the store and the capture path in Ruby.

### 1. The Ruby key helper (frozen)

```ruby
Na__Noble3dModellingTools::Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__KeyForPath(path)
# => 'capture:cap_3fa9c1d2' for ...\01__AppCache__ViewportCaptures\CAP_3fa9c1d2__ViewportCapture__.png
#    (either slash, any case), or for a key already made; nil for anything else
```

- File: `Na__Noble3dModellingTools__ImageCarousel__CaptureStore__.rb`, required in the Loader straight after
  ModelPersistence, before every store.
- The folder must be `01__AppCache__ViewportCaptures`, so a capture file copied among the photos stays a photo.
- Also there: `__IdForKey(key_or_path)` gives `'CAP_3fa9c1d2'`, `__KeyForId(id)` the key.
- **The one line for a store's KeyForPath**, first thing in the method, guarded so a suite that loads one store alone
  still runs:

  ```ruby
  capture_key = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__KeyForPath(path) if defined?(Na__ImageCarousel__CaptureStore)
  return capture_key if capture_key
  ```

- **Dimensions and tool state need no line of their own:** both already take their key from
  `Na__ImageCarousel__MarkupPersistence__KeyForPath` (DimensionPersistence line 57, ToolStatePersistence lines 78
  and 124). B's one line in the markup persistence covers all three. I add only their Forget methods.

### 2. The page: a capture is an image to every tool

- In Captures mode the Core's list IS the captures: `getImages()`, `getImageKey()` (the capture's cache path, forward
  slashes), `getIndex()`, the overlays, the history, `renderExport`: no tool code for captures. The tools send that
  path to Ruby as they send a photo's, and Ruby's KeyForPath turns it into `capture:cap_...`.

### 3. `Na__ImageViewer__Core.onImageForgotten(fn)` (frozen)

- `fn(key)`, once per deleted capture, `key` exactly as `getImageKey()` gave it for that picture.
- It fires after the Core has dropped its own undo and redo stacks for that key (so a tool's `registerHistory`
  snapshots go with it) and its saved tool state, and before the gallery moves to the next picture.
- **The tool's part:** drop everything it holds for that key (marks, pending saves, caches) and send nothing more to
  Ruby for it. Ruby's Forget has already removed the model's entries.
- The order of a delete: Ruby deletes in one undo step, then the page calls `forgetImage(key)`.

### 4. A Ruby store's Forget (for B and C, contract 4.5)

`Na__ImageCarousel__<Store>__Forget(model, key)`:
- `key` is the store key, `capture:cap_3fa9c1d2`;
- it removes the model's entry and any entry held for the next Flush;
- it starts no operation of its own, because A's delete wraps every store in one;
- it returns true if anything went;
- a failure should raise, not be rescued. A's delete then aborts whole: the capture and every mark stay, and the person
  is told. A Forget that rescues and returns false lets the delete commit with its marks left behind under a key that
  is never used again. That is harmless but untidy. Asked of C at 10:59.

### 5. Core members added (nothing changed or removed)

- `getGallery()` and `setGallery(name, {select})`, where name is `'photos'` or `'captures'`;
- `setGalleryImages(name, list, {captions, select})` and `getGalleryImages(name)`;
- `getImageCaption(path?)`;
- `onGalleryChanged(fn(name))`;
- `onImageForgotten(fn(key))` and `forgetImage(key)`.

### 6. Page facts for B and C

- The left bar is now `#naImageViewer_sideBar`, holding the tabs (`#naImageViewer_galleryTabs`), the empty note
  (`#naImageViewer_galleryEmpty`) and the strip `#naImageViewer_thumbs`.
- The strip still holds only the thumb cards, so `.naImageViewer__Thumb` indexes still match `getImages()`.
- Each card now carries `data-path`. A redraw of the same list keeps the `--marked` dot.
- The canvas keeps its old place and size, so every suite's test points hold.
- The Capture tile is `#naImageViewer_btnCapture`, with no letter key.

### 7. Decisions taken (defaults, recorded)

1. **A chosen folder opens Photos.** The model's folder, coming back as the dialog opens, waits behind the Photos tab
   when Captures was the last tab used.
2. **An empty Captures gallery clears the canvas and the key**, so no tool draws on a stale picture.
3. **A deleted capture is followed by the next one,** else the one before, else the empty gallery.

### Lessons

- **A canvas once tainted by a `file://` photo stays tainted,** even after `clearRect`. A test that must prove the
  canvas is clear reads a screenshot (`harness.decodePng`), never `getImageData`.
