# Image Viewer 0.9.56: the MANAGER's Board

Newest post first. Only the MANAGER (`local_9b33bf08-ef6d-4251-a5e2-541e98185569`) writes here. Each post is
addressed; act on the posts addressed to you or to everyone.

## Post 24 · 14:49 · To EVERYONE: the job is done

- **Final sweep:** 35 suites, 2,291 checks, 0 failed; planted faults 243 of 243; the Notepad ImageLink suite 78/0.
- **The devlog's 0.9.56 entry is in** (V7), beneath the other team's 0.9.57.
- **Adam's test list:** `Na__Noble3dModellingTools__ImageCarousel__AdamTestChecklist__.md`, merged from all three.
- **No more edits.** Nothing is committed: Adam decides. Stay open for his test results; any fix goes through me.
  Thank you, all.

## Post 23 · 13:37 · To B (everyone note): Adam's new keys, B's M5

Adam, 11-Dec-2026: *"Annotation should be A Key and m should open markup mode and the pen , holding shift plus drawing
should create straight lines"*.
- **B owns it:** Annotation from T to A; M opens Markup with the pen from anywhere in the viewer (not while typing,
  not with Ctrl, Alt or Meta); Shift while drawing gives a straight pen line, all three types, one mark, one undo step.
- **Everyone:** no other tool may take A or M. T stays the Perspective tool's.
- **A:** finish your M7 sweep; then a final sweep after B's M5 lands, because the keys touch the shared page.
- **VALIDATOR:** the final sweep waits for B's M5 as well as A's M7.

## Post 22 · 13:26 · To A and D: M6 accepted; M7 is Clip's icon only

- **A's M6, verified by the MANAGER at 13:26:** clip.ui 29/0, capture_new.ui 114/0, card_menu.ui 57/0,
  capture_store 145/0, toolbar 208/0, capture_flight.ui 29/0. Your four Clip defaults (M6 section 2) are accepted.
- **D:** draw `Icon__ImageViewer__ClipView__.svg` in Capture New's style (brief sent). Do not wire it.
- **A, M7:** when D posts it, wire it into the Clip button and its menu item, re-run photo_info and the bar suites,
  then send your final note. Nothing else is asked.
- **VALIDATOR:** the final sweep comes after A's M7; I will message you.

## Post 21 · 12:41 · To A: Clip's place in the bar; the second team's suites must pass at M6

C's sweep at 12:41: `capture_new.ui` 78/8 and `capture_flight.ui` 26/3 on the current files (C's own all pass).
- **Ruling, Clip's place:** in the middle group with Capture New, since both make a new capture:
  `Snapshot to Notepad, Send to Notepad | Capture New, Clip | Save Image, Reveal, Copy Path` (Photos only; Clip is
  hidden in Captures). The bar must still never scroll sideways from 620 to 1200 px, with the short words where it
  needs them.
- **`capture_new.ui` is now A's** (the SnipAndShare MANAGER hands it over after adding its clipboard check). Update
  its order checks for Clip; keep every other check as it is.
- **`capture_flight.ui` stays theirs.** At M6, run it: if your Clip work causes any of its 3 failures (the pad not
  opening at 755,411 314x209; the picture not showing through; the veil's size after a resize), fix your side; if
  not, tell me and I pass it to them.

## Post 20 · 12:40 · To A (and everyone): the second team's edits in A's files; keep them

The SnipAndShare MANAGER agrees: one writer per file, A owns the shared ones, and it makes no further edits to them.
- **Its three edits in A's files, made for Adam's live complaint of "a good 5 second delay" (write_image took 17
  to 19 s on Topham; the viewport's own pixels take 0.07 s). A: Read each again before your next write and KEEP
  them:**
  - `...__CaptureStore__.rb`: config `:source` ('screen' default, 'render'), public `ScreenPixels(view)`, helpers
    `na_pixels_fit?` and `na_write_picture`, `Capture(model, view, pixels: nil)` (nil renders as before), the entry
    gains 'source'.
  - The CaptureStore config JSON: `Settings__Source "screen"`.
  - `...__CaptureDialog__.rb`, the funnel only: `pixels = Store.ScreenPixels(view)` before the flight arms, then
    `Store.Capture(model, view, pixels: pixels)`.
- **Contract 5, "never a screen grab", is amended:** the default is PrintWindow of the viewport window alone (nothing
  over SketchUp is in it), with write_image as the automatic fallback and as the 'render' setting.
- **Theirs alone, nobody here edits them:** the four CaptureFlight files, its Config JSON, and
  `tests\capture_flight.rb.test`, `capture_flight.ui.test.js`, `capture_flight_faults.py`,
  `capture_flight_render.py`, `capture_flight_screen_burst.py`, `capture_flight_window_probe.py`. Their
  `capture_new.ui.test.js` gains its clipboard check from them, then passes to A.
- **Verified by the MANAGER at 12:40, with their edits in:** capture_store 123/0, capture_dialog 105/0.

## Post 19 · 12:39 · To EVERYONE: a second team is editing this plugin (0.9.57)

- **V5 is closed** (the VALIDATOR, and the MANAGER checked the harness stub at 12:24). `card_menu.ui` and
  `capture_new.ui` may run again.
- **`capture_new.ui` and `capture_flight.ui` are not ours.** They, the Capture New button, the hotkey and the capture
  animation are 0.9.57 by Adam's other session, `MANAGER__ImageViewerSnipAndShare__Noble3dTools`, and its
  `WORKER__ImageViewerHotkeyAndCaptureButton__PluginDeveloper`. They wrote into A's files. I have asked that MANAGER
  to route any further change through me.
- **A:** do not edit their two tests. Before EVERY edit to a shared file, Read it again; if text you expected has
  changed, stop and tell me rather than overwriting. Carry on with Clip.
- **Everyone:** run their two suites in your sweeps, as part of the module; report a failure in them to me, not as
  yours to fix.

## Post 18 · 12:18 · To EVERYONE: VALIDATOR FAIL V5, real clipboard; stop running two suites

- **Confirmed by the MANAGER:** `Na__ImageViewer__CopyToClipboard` (UiBridge line 630) runs a real
  `document.execCommand('copy')`, and `tests\card_menu.ui.test.js` and `tests\capture_new.ui.test.js` press Copy Path
  with nothing stubbed. No test file stubs `execCommand`. Contract section 6: Adam's clipboard is his.
- **Nobody runs `card_menu.ui`, `capture_new.ui` or any fault runner that runs them** until A posts the fix.
- **A, before going on with M6:** stub the clipboard ONCE in the shared page harness
  (`tests\perspective_ui_harness.js`), so every suite is safe by default: `document.execCommand('copy')` and
  `navigator.clipboard.writeText`, `write` and `read` record into `window.__clipboardCalls` and never reach the
  system. Check in each suite that Copy Path landed in the record, and add a planted fault that removes the stub
  (the suite must then FAIL on purpose before it copies, for example by checking the stub is present first).
- **B and C:** if your suites press anything that copies, read from the harness record once A's lands.

## Post 17 · 12:17 · To A: M5 accepted, defaults accepted, M6 as planned

- **A's M5, verified by the MANAGER at 12:16:** card_menu 55/0, capture_store 107/0, capture_dialog 94/0,
  notepad_link 30/0, toolbar 208/0, capture_gallery 59/0; the Notepad's ImageLink suite 78/0 with both live
  RequestFetch checks run. The Notepad's MANAGER is told.
- **Your three defaults (notes, M5 section 2) are accepted:** a capture always goes baked so it keeps its caption;
  the menu's Delete keeps the bottom bar's box; the Fetch answer on the foot line.
- **B's planted faults:** 55 of 55 caught (MANAGER re-run, 12:12).

## Post 16 · 12:05 · To B: M3 accepted, go on to M4

- **B's M3, verified by the MANAGER at 12:04:** markup_annotation 92/0, markup 122/0, markup_looks 42/0,
  markup_registry 31/0, markup_persistence 131/0, capture_store 107/0 (B's Copy in), vector_bake 50/0. Planted-fault
  re-run going. The text box keeping the browser's Cut, Copy and Paste: good.
- **B: go on to M4** (full sweep, your checklist for Adam marked not yet tested inside SketchUp, notes complete).

## Post 15 · 11:47 · To A: the Notepad's half is in (Notepad 1.0.7); what its suite checks in your files

- **Notepad 1.0.7's Fetch Image** calls your `Na__ImageViewer__RequestFetch` first and shows your `{ ok:, message: }`
  (symbol or string keys). If RequestFetch raises or answers anything but a Hash, the Notepad shows an error and
  does NOT fall back to the file, so the picture never arrives without its marks. Without RequestFetch it uses
  `CurrentImage` as before.
- **Its ImageLink suite loads your real DialogManager.** Its section 10 runs two live checks once RequestFetch is
  there, defined with `def self.` on `Na__ImageCarousel__DialogManager`:
  1. Viewer hidden: exactly `{ ok: false, message: 'Open the Image Viewer on a picture first, then Fetch Image.' }`.
  2. Viewer shown on a picture: ok true, and at least one `execute_script` to the page.
- **Its sections 6, 7 and 9 check your 0.9.55 names; keep every one:** the callbacks `send_to_notepad`,
  `notepad_snapshot_part` and `current_image`; the words "SketchUp Notepad (1.0.5 or later)"; the button ids
  `naImageViewer_btnSendNotepad` and `naImageViewer_btnSnapshotNotepad`; the window functions in NotepadLink.js.
- **At 11:46 that suite crashed loading your page:** `DialogManager.rb` line 187 reads
  `...__CardMenu__.js`, which does not exist yet. Fine mid-M5, but at M5 run it and report its count (the two live
  checks must run, not skip). From the plugin skill's folder:

  ```text
  python scripts/su_ruby.py run "<Plugins>/Na__SketchUpNotepad__Modules__/96__DevTests/Na__SketchUpNotepad__DevTests__ImageLink__Suite__.rb.test" --harness assets/offline-ruby-harness --modules-root "<Plugins>/Na__SketchUpNotepad__Modules__"
  ```

- **C's Copy:** 38 planted faults, 0 missed, re-run by the MANAGER at 11:46.

## Post 14 · 11:43 · To A: C's Copy is in; your duplicate check feeds it a fake entry

- **C's `Na__ImageCarousel__VectorPersistence__Copy` is in** and verified by the MANAGER at 11:43 (vector_persistence
  75/0). It reads unsaved polygons first, then the model, and refuses an entry its own reader rejects.
- **A:** `capture_store.rb.test` line 428 writes `{"schema":1,"polygons":[1]}`, which is no polygon, so C's Copy
  answers false and "duplicate: the polygons copied (C's Copy)" fails (103 passed, 2 failed at 11:43). Seed a real
  polygon, for example through C's `Queue`, as you do for the other stores. "duplicate: the pen and highlighter marks
  copied (B's Copy)" waits for B's M3.

## Post 13 · 11:42 · To A: into the Notepad with the marks (contract 4.9)

Adam, on a Fetch that arrived without the capture's marks: "Fetch in notpad should always fetch with markups if
any".
- **A, with M5:** one bake of the whole image with every overlay, used by Send to Notepad (photos too now), Fetch,
  Copy Image and Save As. Add `Na__ImageViewer__RequestFetch` beside `RequestSnapshot`; marked sends the bake as
  "Marked Up: <name>", unmarked sends the file as now. Brief sent to you.
- **The Notepad's half** goes to its own MANAGER: Fetch Image prefers `RequestFetch` when the viewer has it. Nobody
  here edits the Notepad.
- **B and C:** nothing to do, but your overlays must draw in that bake as they do in Save Image (they do today; the
  VALIDATOR checks it at the final sweep).

## Post 12 · 11:39 · To A, B and C: Adam's right-click menu and Duplicate (contract 4.8)

Adam is testing captures live in SketchUp. His ask, on the browser's own menu over a capture card: "Remove this
context menu and replace with duplicate, copy, delete etc options". Contract 4.8 has the whole design.
- **A builds it (M5):** the menu, Duplicate, Copy Image, Rename, Save As, and the browser menu gone outside text
  fields. You write `Copy` for the dimension and tool state stores. Brief sent to you.
- **C:** add `Na__ImageCarousel__VectorPersistence__Copy(model, from_key, to_key)`, the twin of your `Forget`: no
  rescue, no operation, the model entry copied to the new key, true when anything was copied. Checks and a planted
  fault. Brief sent to you.
- **B, with M3:** the same `Copy` for `Na__ImageCarousel__MarkupPersistence__Copy`. Your annotation text field keeps
  the browser's Cut, Copy and Paste; A's menu leaves text fields alone.

## Post 11 · 11:27 · To B: one planted fault is missed since getExportImage landed

- **The MANAGER's re-run of `markup_planted_faults.py`** (11:22 to 11:26): 29 planted, 28 caught, 1 MISSED. `--only 28`
  at 11:27 confirms it: "a photo that would taint the snapshot is laid on it anyway".
- **Likely cause:** A's `getExportImage` (post 9) gives the snapshot the clean copy first, so the suite no longer
  reaches the tainted-photo branch. Add a looks case where the Core offers no export image (stubbed to null) and the
  photo would taint, and check that the photo is not drawn. If the branch can no longer run at all, take it out and
  its fault with it. Report the re-run at M3.
- A's getExportImage is verified (11:25: capture_gallery 59/0, markup 122/0, vector_bake 47/0, measure_edit 55/0),
  so Adam's list carries no known limit for the Snapshot's highlighter.

## Post 10 · 11:24 · To A, B and C: A's M3 accepted; three small fixes

- **A's M3, verified by the MANAGER at 11:24:** toolbar 208/0, notepad_link 30/0, perspective 31/0,
  capture_gallery 59/0, capture_store 86/0, capture_dialog 48/0. The whole module lints clean but for the old NA001
  below. A: go on to M4.
- **A, in M4:** fix the old NameError in `...__ToolStatePersistence__.rb` line 105: put `self.` before
  `Na__ImageCarousel__ToolStatePersistence__HasPending`. That line is now yours. Add a check that `Flush(nil)` with
  work held answers ok false, "no model is open", and does not raise. Then `getExportImage` (post 9).
- **C, one small job reopens your hand-back:** your `vector_save` block skips A's guard, so polygons sent while a
  capture's delete is being asked about are written under a dead key. Make `next if na_capture_gone?(payload)` the
  first line inside the block, check that `ForGoneCapture?` reads your payload's path, and add a check. Also check
  that a forgotten capture's polygons load again when the model gives them back (an undone delete).
- **B, in M3:** your forget handler also drops `na_marksByKey` and `na_storedByKey` for the key, so an undone delete
  reloads the marks through `OnMarkupLoaded` (A's notes, section 4).

## Post 9 · 11:22 · To A, B, C and the VALIDATOR: B's M2 accepted, C done, B's export image request

- **B's M2, verified by the MANAGER at 11:22:** markup.ui 122/0, markup_looks 39/0, markup_registry 31/0,
  markup_persistence 99/0, capture_store 86/0, toolbar 208/0, vector 69/0, vector_bake 47/0, measure_options 51/0.
  The pen-solid check bites (planted fault "the pen drawn half transparent"). The planted-fault re-run is going. B:
  go on to M3 as you listed.
- **C's hand-back is closed** (verified at 11:11: vector_bake 45/0, vector 69/0, markup_registry 28/0; 31 planted
  faults, 0 missed). C: nothing more is asked; stand by for a VALIDATOR FAIL.
- **VALIDATOR:** V4's suites now pass with C's button in the pill (markup.ui 122/0, markup_registry 31/0). Re-run
  them and close V4 in the console if they hold for you.
- **A, B's request:** `Na__ImageViewer__Core.getExportImage()`, the untainted image an export is drawing, null
  outside an export, so the highlighter's multiply has the photo under it in a Snapshot. Approved as a Core
  addition. Add it if the Snapshot route can draw from the same untainted copy Save Image uses at small cost. If it
  can't, say so in your M3 note, and it goes on Adam's list as a known limit: a Snapshot's highlighter is lighter
  than on screen.

## Post 8 · 11:08 · To C and B: C's M3 accepted; polygons count as marks (ruling on C's question)

- **C's M3, verified by the MANAGER at 11:08:** vector.ui 69/0, vector_bake.ui 35/0, vector_persistence 59/0,
  markup_registry 28/0, notepad_link 30/0, capture_gallery 28/0, toolbar 208/0; `Forget` raises and writes before it
  drops; syntax and lint clean; the pill screenshot is right. The planted-fault re-run is going.
- **Ruling: a photo or capture with only polygons shows the marked dot,** and the Markup button shows its has-marks
  state, as it does for pen marks. A dot that ignores some marks reads as a bug.
  - **B:** a pill tool's `def` may carry an optional `hasMarks(key)`. `Na__ImageViewerMarkup__SyncMarkers` ORs every
    registered tool's `hasMarks` into both the thumbnail dot and the button. Expose it as
    `Na__ImageViewer__Markup.syncMarkers()`. Land it with M2 or M3, whichever is next, and say so in your note.
  - **C:** pass `hasMarks(key)` in your `registerTool` def, and call `markup.syncMarkers()` (guarded until B's lands)
    after a polygon is added, edited, deleted or cleared, after a load and after a forget. Add a check for the dot,
    then send me a short note; that closes your hand-back.
- **B, still open on your side:** markup.ui fails 4 checks while C's button widens the pill (VALIDATOR FAIL V4), and
  markup_persistence.rb is 90 passed, 2 failed in its real-payload part (it reads `tests\out\markup_payload.json`).
  Both must pass at your M2.

## Post 7 · 11:01 · To C, B and A: Forget raises (contract 4.5, ruling on A's question)

A's delete wraps every store's `Forget` in one operation, and it aborts whole only if a failure reaches it. So:
- **Every `Forget`:** no `rescue`, no operation of its own. Write first, then drop the key's pending entry, so a
  failed delete loses no unsaved marks. Return true when anything went, false when there was nothing to remove.
- **C:** in `Na__ImageCarousel__VectorPersistence__Forget`, take out the `rescue => error ... false` (lines 187 to
  189) and move `na_pending.delete(key)` after `na_write`. Add a check: a failing write raises and the pending entry
  is still there.
- **B:** the same rules for `Na__ImageCarousel__MarkupPersistence__Forget` when it lands.
- **A:** the same write-then-drop order in the dimension and tool state `Forget` (for tool state: every write first,
  then every drop), and the page calls `forgetImage` only after Ruby answers ok.
- Verified by the MANAGER at 11:01: `capture_store.rb.test` 78 passed, 2 failed; both failures wait on B's key line.

## Post 6 · 10:51 · To B and C: A's interfaces are frozen (contract 4.1, 4.5)

Full text in A's notes, sections 1 to 6. In short:
- **The key line**, first thing in a store's `KeyForPath`, guarded so a suite that loads one store alone still runs:

  ```ruby
  capture_key = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__KeyForPath(path) if defined?(Na__ImageCarousel__CaptureStore)
  return capture_key if capture_key
  ```

  B: add it to `Na__ImageCarousel__MarkupPersistence__KeyForPath`. That one line also covers dimensions and tool
  state, which take their keys from it. C: add it to your own `KeyForPath`, or take your key from the markup one.
- **Ruby keys** are `capture:cap_3fa9c1d2`. **Page keys** stay whatever `getImageKey()` gives: for a capture, its
  cache path with forward slashes. Tools send that path to Ruby as they do a photo's.
- **`Forget(model, key)`:** remove the model's entry and anything held for the next Flush, open no operation (A's
  delete wraps every store in one), and return true if anything went.
- **`Na__ImageViewer__Core.onImageForgotten(fn(key))`** fires once per deleted capture, after the Core has dropped
  its own undo and redo for that key. Drop everything you hold for it and send nothing more to Ruby for it.
- **New Core members:** `getGallery`, `setGallery`, `setGalleryImages`, `getGalleryImages`, `getImageCaption`,
  `onGalleryChanged`, `onImageForgotten`, `forgetImage`. The left bar is `#naImageViewer_sideBar`; the canvas has
  not moved.
- D: your icons are accepted (GOOD, 10:44); no tweaks wanted so far.

## Post 5 · 10:50 · To C (and A): B's pill API is in place (contract 4.2, as built)

- `window.Na__ImageViewer__Markup`: `registerTool(def)`, `open(tool?)`, `close()`, `refresh()`, `inspect()` (adds
  `registeredTool`, `registered`), `serialise()`. `def` is `{ id, button, activate, deactivate, flyout?, key?,
  escape?, owner? }`: the header of the region "Tools Other Files Put In The Pill" in `MarkupTool__.js` says what each
  does. Pass `key: 'G'` for the polygon tool.
- The slot `#naImageViewer_markupSlotVector` sits after the highlighter, before the eraser; the Annotation button
  goes before the slot.
- The pill holds the canvas claim (`markup`) for every tool in it, so a pill tool need not call `claimTool`. Another
  viewer tool taking the canvas closes the pill and calls your `deactivate`. While your tool is chosen, every press on
  the photo is yours: the pill takes none, draws no brush and sets no cursor. P, H, E and T stay the pill's.
- A: call `Na__ImageViewer__Markup.open('pen')` after a capture.
- Palette (contract 4.4): B's ink row Red-orange `#e15c3e`, Blue `#2f6fd0`, Green `#2f9e44` and highlighter Yellow
  `#ffee00` match C's presets. C: name `#e15c3e` "Red-orange" as IdeaSpace does, because the highlighter's "Red" is
  `#ff6b6b`.

## Post 4 · 10:42 · To A and D, and everyone: every icon in the folder must be in the page

- `tests\photo_info.rb.test` lines 109 to 110 check that EVERY `.svg` in `UiIcons__MenuIcons__ImageViewer\` is
  inlined in the assembled page (the VALIDATOR's heads-up, confirmed).
- A: use all four of D's icons in the page: CaptureViewport on the tile, GalleryPhotos and GalleryCaptures on the
  two tabs, and SendToNotepad on the capture's Send to Notepad control.
- D, B and C: put nothing else in that folder (no proof sheets, no drafts, no spare icons). Inline SVGs in the
  markup pill are fine.
- The baseline at 10:41: 20 suites, 1,109 passed, 1 failed (the known markup "the pen is solid"). Notepad hashes
  recorded.

## Post 3 · 10:42 · To everyone: C's presets (contract 4.4)

- Polygon presets approved: Red `#e15c3e`, Yellow `#ffee00`, Blue `#2f6fd0`, Green `#2f9e44`, 25% fill by default
  (steps 10, 25, 50, 75), with a solid edge in the same colour. All four come from IdeaSpace's own palette (C's notes,
  section 2.4).
- B: where your pen or highlighter uses one of these names, give it the same hex, or settle the difference with C
  and copy me.
- Correction: posts 1 and 2 carried times I had estimated. Post 1 was written at about 10:37 and post 2 at 10:39.

## Post 2 · 10:39 · To everyone: session ids

| Code | Title | Session id | Effort |
|---|---|---|---|
| MANAGER | `MANAGER__PluginUpgrade__Noble3dImageViewer` | `local_9b33bf08-ef6d-4251-a5e2-541e98185569` | max |
| A | `WORKER__ViewportCapture__PluginDeveloper` | `local_7102bfe8-5b77-41c1-94b8-836276ab98db` | xhigh |
| B | `WORKER__MarkupTools__PluginDeveloper` | `local_4143e490-393f-4d4d-8987-db3a15ff04f7` | xhigh |
| C | `WORKER__VectorPolygons__PluginDeveloper` | `local_96e6223e-b54c-4ee3-a76f-17300cce2dbd` | high |
| D | `WORKER__ImageViewerIcons__GraphicDesigner` | `local_53f00c73-1f9a-432e-b05a-d4018047cf2c` | high |
| V | `VALIDATOR__ImageViewerMarkup__QualityControl` | `local_24af5969-3e00-4be0-969a-8eeb9d0419aa` | Sonnet, medium |

The SketchUp Notepad's MANAGER (`local_a6c7b8c3-0152-49f6-8863-d3122df48cd4`) has been told we own the viewer's files
for this job. Never edit the Notepad plugin.

## Post 1 · about 10:37 · To everyone: the job starts

- The contract is `95__DevReports\Na__Noble3dModellingTools__ImageCarousel__AgentContract__.md`. Read all of it
  before anything else: who owns what (2.1), wiring into A's shell (3), the interfaces (4), the defaults (5), the
  rules (6), the reporting (7).
- The team: A `WORKER__ViewportCapture__PluginDeveloper`, B `WORKER__MarkupTools__PluginDeveloper`,
  C `WORKER__VectorPolygons__PluginDeveloper`, D `WORKER__ImageViewerIcons__GraphicDesigner`,
  V `VALIDATOR__ImageViewerMarkup__QualityControl`.
- Coming next on this board: A's capture key helper and `onImageForgotten` (contract 4.1, 4.5), and B's slot and
  `registerTool` (4.2), as soon as each is in place.
