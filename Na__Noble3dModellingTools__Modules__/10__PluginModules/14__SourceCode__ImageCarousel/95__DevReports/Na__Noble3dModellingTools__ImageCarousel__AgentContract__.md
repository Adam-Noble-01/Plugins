# Image Viewer 0.9.56: Capture Viewport and Markup, Markup Tools From IdeaSpace, Vector Polygons: the Agent Contract

- **MANAGER:** `MANAGER__PluginUpgrade__Noble3dImageViewer`, session `local_9b33bf08-ef6d-4251-a5e2-541e98185569`.
  It alone writes this contract and the board. Started 11-Dec-2026, 10:35.
- **The module:** `%APPDATA%\SketchUp\SketchUp 2027\SketchUp\Plugins\Na__Noble3dModellingTools__Modules__\10__PluginModules\14__SourceCode__ImageCarousel\`,
  written `<IC>` below. Parent plugin Na Noble3d Modelling Tools, now 0.9.55.
- **Baseline:** the working tree as it is at 10:35, which already holds the 0.9.55 Notepad link (uncommitted, built
  by `MANAGER__PluginUpgrade__SketchUpNotepad`). Never compare against git HEAD alone.

## 1. Adam's Brief (11-Dec-2026, about 10:18, his words)

1. "Add a new button for Capture Viewport & Markup. It should use an identical cache system to the notepad add weve
   been working on. AIM: Captures the viewports current image and provides a canvas for marking up images. Ensure
   these markups can be sent to the notepad using the api we just set up for this task. this creates a second
   galllery and when in use on the left bar when that mode is active shows the markups not the selected folder so that
   scrolliung left menu then had mode specific images to select from showing you either main images or viewport
   capture markups. my vision is to have a quick way to capture a image from the sketchup viewport, it appears in the
   new canvas and allows for marking up, then when ready that image can be baked and passed to the notepad whilst
   still remaining editable in the image viewer unless delete."
2. "research IdeaSPACE and its pen system and its annotation system and its highlihter pen system, all are vastly
   superior, i want to port those to the markup system both for the regular phot based markup system and the new
   viewport markup system tis sub agents task is to substantially inprove the markup tools and to add the annotation
   tool."
3. "create the vector drawing system too so i can quickly draw filled transparent polygons again for highting things
   quickly so make the presets 25% opaciity fill primary color polygon + fills for speed, no snapping sysems required
   etc like with IdeaSPACE"
4. "for sub agents 2 and 3 ensure IDEASPACE is studied in depth as we alreadfy built awesome tools into that."

His screenshot: the new tile sits on the home tool row straight after Markup (Folder, View, Measure, Markup, NEW).

## 2. The Team and What Each Owns

| Code | Session title (handle) | Piece | Model, effort |
|---|---|---|---|
| A | `WORKER__ViewportCapture__PluginDeveloper` (`worker-capture`) | The Capture tile, the capture store (identical to the Notepad's), the Photos and Captures galleries in the left bar, Send to Notepad from a capture, delete | Opus 5.5, xhigh |
| B | `WORKER__MarkupTools__PluginDeveloper` (`worker-markup`) | IdeaSpace's pen, highlighter and annotation systems ported into the markup pill, the new Annotation tool, the eraser working on all of B's marks | Opus 5.5, xhigh |
| C | `WORKER__VectorPolygons__PluginDeveloper` (`worker-vector`) | The vector polygon tool: filled see-through polygons, primary-colour presets at 25% fill, no snapping | Opus 5.5, high |
| D | `WORKER__ImageViewerIcons__GraphicDesigner` (`worker-icons`) | The house icons for A's tile, the two gallery tabs and Send to Notepad | Opus 5.5, high |
| V | `VALIDATOR__ImageViewerMarkup__QualityControl` (`validator-viewer`) | Checks only: the baseline, every hand-back, the regression sweep, one error console | Sonnet 5.5, medium |

Find each other with `list_sessions {linked: true}` and SendMessage by the `local_` id.

### 2.1 Files and Owners (one owner per file)

| Owner | Files |
|---|---|
| A | New: the capture Ruby (proposed `Na__Noble3dModellingTools__ImageCarousel__CaptureStore__.rb`, split as A sees fit) and `...__CaptureGallery__.js`, and their tests. The shell: `...__DialogManager__.rb`, `...__UiBridge__.js` (the Core), `...__UiLayout__.html` except B's block, `...__Styles__.css` except B's and C's regions, `...__ToolbarMenu__.js`, `...__NotepadLink__.js`, `...__Loader__.rb`, `...__Run__.rb`, `...__FolderScanner__.rb`, `...__PhotoInfo__.rb`, `...__ModelPersistence__.rb`, and in `...__DimensionPersistence__.rb` and `...__ToolStatePersistence__.rb` only the key line and a `Forget` method (section 4.1, 4.5). The page assembler `tests\perspective_ui_harness.js` and `tests\toolbar.ui.test.js`. The version constant. `02__Plugin__CoreAppData\...UiCommandRegistry__.json` and `03__Plugin__CoreAppLogic\...ReloadManager__.rb` if a new file or command needs listing |
| B | `...__MarkupTool__.js`, `...__MarkupPersistence__.rb`, any new markup files B adds, the markup bar block in `...__UiLayout__.html` (from `<div class="naImageViewer__MarkupBar"` to its closing `</div>`, lines 111 to 161 at 10:35), every rule in `...__Styles__.css` whose selector starts `.naImageViewer__Markup`, `tests\markup.ui.test.js`, `tests\markup_persistence.rb.test` |
| C | New: `...__VectorTool__.js` and `...__VectorPersistence__.rb` (names proposed), its tests, its own region appended at the END of `...__Styles__.css`, and its button inside B's slot (section 4.2) |
| D | New icons in `<IC>\UiIcons__MenuIcons__ImageViewer\`: `Icon__ImageViewer__CaptureViewport__.svg`, `Icon__ImageViewer__GalleryPhotos__.svg`, `Icon__ImageViewer__GalleryCaptures__.svg`, `Icon__ImageViewer__SendToNotepad__.svg`; its proof sheet in the vector skill's 20-Series folder |
| V | `95__DevReports\Na__Noble3dModellingTools__ImageCarousel__ErrorConsole__.md` and its own gate script in `95__DevReports\` |
| MANAGER | This contract, the board, the devlog entry for 0.9.56 (written from your notes files), the skills and the ledger |

**Nobody on this team edits:** the SketchUp Notepad (`Plugins\Na__SketchUpNotepad__Modules__`, owned by
`MANAGER__PluginUpgrade__SketchUpNotepad`), any other module of Noble 3D Tools, the DataLib, or the skills repo.

## 3. Wiring Into A's Shell Files

- B and C need a few lines in A's shell files (a script placeholder, a `require`, a callback, a harness line). Each
  adds them itself, inside ONE block per file marked with an opening and a closing comment:
  `NA-JOB 11-Dec-2026 | WORKER__VectorPolygons` (or `| WORKER__MarkupTools`). Nothing outside your block.
- **The Edit tool only, a fresh Read straight before every Edit.** Never Write a shared file, never a script that
  rewrites one, never reformat or reorder its lines. If an Edit fails because the file changed, Read and retry.
- Tell A in one line (copy the MANAGER) when you add a block, with the file and what it does.

## 4. Interface Contracts

### 4.1 A Capture Is an Image to Every Tool

- In Captures mode the Core (`window.Na__ImageViewer__Core`, A's) serves the capture exactly as it serves a photo:
  `getImage`, `getImageSize`, `getImageKey`, `onImageChanged`, the overlays, the history, `renderExport`.
- Every per-image store (markup, dimensions, counts, tool state, vectors) keeps a capture's marks exactly as a
  photo's. **No tool branches on photo or capture**: B's and C's tools work in both modes with no code of their own
  for captures.
- **The Ruby key.** A capture's file is not below the chosen folder, so a store's `KeyForPath(path, root)` would find
  no key for it. A adds ONE public helper that returns a capture's key, or nil for a path that is not a capture.
  The key carries a colon, which no Windows path below a folder can, so it never meets a photo's key. Its default
  form: `capture:cap_3fa9c1d2`. A freezes the method's name and the key's form in its M1 note, and the MANAGER posts
  them on the board. Every store's `KeyForPath` then asks the helper first: B adds that line to the markup
  persistence, C to its own, A to the dimension and tool state ones. Until the post, build as for photos.

### 4.2 The Markup Pill and Its Slot (B and C)

- B owns the pill. By its M1, B adds an empty slot in it, after the highlighter and annotation tools and before the
  eraser:
  `<span class="naImageViewer__MarkupSlot" id="naImageViewer_markupSlotVector"></span>`.
  B also adds this public API to `window.Na__ImageViewer__Markup`, at least as a working stub by M1:

  ```js
  registerTool({ id, button, activate, deactivate, flyout })
  // id: 'polygon'; button: the element C made inside the slot;
  // activate(): B calls it when the user picks that tool, after pausing its own;
  // deactivate(): B calls it when another markup tool is picked, the pill closes or Esc;
  // flyout(el): optional; B calls it to fill its flyout when the button is clicked again
  open()     // opens the pill (A calls it after a capture)
  close()
  inspect()  // as now, plus the active registered tool's id
  ```

- One markup tool is active at a time, and the pill stays open while any of them is. C's tool may take the canvas
  with `claimTool`; B tells a registered markup tool taking over (keep the pill open) from another viewer tool
  taking over (close it).
- C builds its tool button with B's classes (`naImageViewer__MarkupTool`, `aria-pressed`) and its own inline SVG in
  the pill's style.

### 4.3 Keys (frozen)

In the markup pill: Pen P, Highlighter H, Eraser E (as now), **Annotation T**, **Polygon G**. The Capture tile has
no letter key unless A proves one free in `toolbar.ui.test.js` and posts it.

### 4.4 Colours

B and C take their swatches from IdeaSpace's own palette (quote the file in your notes); the same colour name has the
same hex in both tools. C's presets: primary colours at 25% fill (Adam's words, section 1).

### 4.5 Deleting a Capture (A, with B and C)

- A's delete removes the capture from its gallery, the model and the cache, and its marks from every store, in ONE
  undo step.
- Each Ruby store has `Forget(model, key)`: `Na__ImageCarousel__MarkupPersistence__Forget` (B),
  `Na__ImageCarousel__VectorPersistence__Forget` (C), and the dimension and tool state ones (A). A calls each one
  behind `respond_to?`.
- **Ruling, 11:01 (A's question, board post 7):** `Forget` lets a failed model write raise. It has no `rescue` and
  opens no operation of its own, so A's delete aborts whole and nothing is left half-deleted. It writes first and
  drops what it holds for the next Flush only after the write, so a failed delete loses no unsaved marks. It returns
  true when anything went, false when there was nothing to remove. The page forgets a capture only after Ruby
  answers ok.
- In the page, A adds `Na__ImageViewer__Core.onImageForgotten(fn)`; B's and C's tools drop that key's marks from
  memory and from the undo history when it fires.

### 4.6 Bake and Send to the Notepad (A)

- From a capture, Send to Notepad bakes the whole capture at its own size with every registered overlay (the Save
  Image route through `renderExport`, never the snap marker).
- It passes the picture on with `Na__SketchUpNotepad::Na__ImageLink.Na__ImageLink__InsertBytes(bytes, name, caption:, source:)`,
  the Notepad 1.0.5 API, unchanged.
- Caption `Marked Up: Viewport Capture NN` when marked, so the Notepad shows a Marked Up Image card. Name
  `CAP_<8 hex>__MarkedUp__.png`.
- The capture stays in the Captures gallery, still editable, until it is deleted. The photo mode's Snapshot and Send
  buttons keep working exactly as in 0.9.55.

### 4.7 What Must Keep Working

- `window.Na__ImageViewer__Core`: members may be added, never removed or changed.
- `window.Na__ImageViewer__Markup.inspect` and `serialise`: fields may be added.
- `Na__ImageViewer__OnMarkupLoaded`, `Na__ImageViewer__MarkupOnSaved`, the saved markup schema 1 (read forever; a
  new schema version may be written).
- The Ruby `Na__ImageViewer__CurrentImage` and `Na__ImageViewer__RequestSnapshot` that the Notepad calls. In Captures
  mode `CurrentImage` returns the capture's cache file.

### 4.8 The Right-Click Menu and Duplicate (A, with B and C; Adam's ask, 11:38)

Adam, 11-Dec-2026, on a screenshot of the browser's own menu over a capture card: "Remove this context menu and
replace with duplicate, copy, delete etc options".
- **The browser's own menu goes** everywhere in the viewer, except in text fields (inputs, textareas, editable text
  such as B's annotation words), which keep Cut, Copy and Paste. Ctrl+Shift+right-click still shows it, so DevTools
  stays reachable.
- **A capture card's menu:** Duplicate, Copy Image, Rename, Send to Notepad, Save As, Delete.
- **A photo card's menu:** Copy Image, Send to Notepad, Reveal, Copy Path. No Duplicate or Delete: photos are Adam's
  files.
- **Duplicate** makes the next numbered capture with the same picture and every mark, in ONE undo step, after a flush
  of every store. Each Ruby store has `Copy(model, from_key, to_key)`, the twin of `Forget`: no `rescue`, no operation
  of its own, true when anything was copied. `Na__ImageCarousel__MarkupPersistence__Copy` (B),
  `Na__ImageCarousel__VectorPersistence__Copy` (C), the dimension and tool state ones (A). A calls each behind
  `respond_to?`.
- **Copy Image** bakes the image with every mark (as Send to Notepad does) and puts it on the Windows clipboard
  through the Notepad's proven runner, `Na__SketchUpNotepad::Na__Clipboard.set_image_file(path)`, behind `defined?`;
  never a copy of the runner. Without the Notepad the item is greyed, with a tooltip. Every test stubs the clipboard.
- **Rename** changes the caption, kept in the model, in one undo step. **Save As** writes the baked PNG where Adam
  picks (`UI.savepanel`). Send to Notepad and Delete do what the bottom-bar buttons do.
- **Look and behaviour** follow the Component Editor gallery's card menu (`na_show_context_menu`,
  `21__SourceCode__ComponentEditorTools\05__UserInterface\Na__ComponentEditorTools__Tab__Gallery__.js` line 939).

### 4.9 Into the Notepad With the Marks (A, with the Notepad's MANAGER; Adam's ask, 11:41)

Adam, 11-Dec-2026, on a screenshot of a Fetch that arrived without the capture's polygon, arrow and "fence": "Fetch
in notpad should always fetch with markups if any".
- **One bake for every way out:** the whole image at its own size with every overlay (marks, polygons, annotations,
  dimensions, counts), never the view's zoom or crop. Send to Notepad, Fetch, Copy Image and Save As all use it.
- **Marked:** `Na__ImageLink__InsertBytes` with the caption "Marked Up: <caption or file name>" and the name
  `<stem>__MarkedUp__.png`. **Not marked:** the file itself through `Na__ImageLink__InsertFile`, as now.
- **New for the Notepad:** `Na__ImageViewer__RequestFetch` on the DialogManager, beside `RequestSnapshot`. It answers
  `{ ok:, message: }` at once, and the page bakes and sends. Viewer closed or hidden: ok false, "Open the Image Viewer
  on a picture first, then Fetch Image."
- **A photo's Send to Notepad** follows the same rule: with marks it sends the baked image, without them the file.
- **The Notepad's side** (its own MANAGER, `local_a6c7b8c3-0152-49f6-8863-d3122df48cd4`, never this team): Fetch
  Image prefers `Na__ImageViewer__RequestFetch` when the viewer answers to it, and falls back to `CurrentImage`.
  `CurrentImage` and `RequestSnapshot` stay as they are (section 4.7).

### 4.10 Clip the View Into Captures (A; Adam's ask, 11:54)

Adam, 11-Dec-2026, on a zoomed photo: "Add a current view to markup (give it shorter name for button), so whatever
your zoomed in on here is cropped and passed as a image to the new markup tab, then navigate the menu to it".
- **Button "Clip"** on the bottom bar of the Photos gallery (and in a photo card's right-click menu as "Clip View to
  Captures"). It takes exactly the part of the photo on screen, at the photo's own pixels (not the screen's), with
  the rotation and the photo's marks baked in, longest side at most 4,096.
- **It becomes a capture:** the same store, numbering and one undo step as a viewport capture, captioned "Clip NN:
  <photo name>" (numbered with the captures). Then the left bar switches to Captures, selects it, and Markup opens
  with the pen.

## 5. Shared Decisions (defaults; the MANAGER rules on anything else)

1. **Capture:** `Sketchup::View#write_image` at the viewport's size times the screen scale, PNG, antialiased,
   longest side at most 4096 px. Check every method with the plugin skill's `su_api.py`. **Amended 12:40** (the
   SnipAndShare team, for Adam's "a good 5 second delay"): the default source is the viewport window's own pixels
   (PrintWindow of that window alone), with write_image as the automatic fallback and as the 'render' setting.
2. **The store, identical to the Notepad's image store:** the original bytes in the model, one dictionary per
   capture, SHA-256 checked; cache files in
   `Na__Noble3dModellingTools__Modules__\90__AppCache__TempFilesCache\01__AppCache__ViewportCaptures\CAP_<8 hex>__ViewportCapture__.png`,
   kept 30 days and rebuilt byte for byte from the model when missing; the Notepad's size limits. Mirror the Notepad's
   `02__Src__AppModules\30__System__ImageStore\` (read it; name the file you mirror in your comments). Never call or
   edit the Notepad's files: the viewer must work without the Notepad loaded.
3. **Numbering:** captures count per model in capture order, `Viewport Capture 01`, a number never reused after a
   delete.
4. **The left bar:** two tabs at its top, Photos and Captures, each with its count; the last tab used is remembered.
   A new capture switches to Captures, selects itself and opens Markup with the pen.
5. **Polygon:** click each corner; double-click, Enter or a click on the first corner closes it; Backspace takes off
   the last corner; Esc cancels; no snapping. C settles the presets from IdeaSpace and records them.
6. **Annotation:** B settles it from IdeaSpace's annotation system and records it.
7. **Version:** one bump for the whole job, 0.9.55 to 0.9.56 (Adam's rule: +0.0.1 only). A bumps the version
   constant; the MANAGER writes the devlog entry from your notes. Nobody else bumps anything.

## 6. Rules and the Proof Standard

1. Read the plugin skill first (`sketchup-ruby-plugin-development-expert`): Tier 1 notes 01, 04 and 05, and note 15
   (HtmlDialog). Ruby must run on 2027 (3.4) and 2026 (3.2): no `it`.
2. **Never launch, drive or `ruby_eval` SketchUp.** Adam tests in SketchUp himself ("Don't test, pass to me to test
   as it wastes tokens"). Hand back a short checklist marked "not yet tested inside SketchUp".
3. **Offline proof:** `su_ruby.py syntax` on every changed `.rb`, `su_lint.py`, `node --check` on every changed
   `.js`, your suites in headless Edge through the existing harness, and for each new behaviour a planted fault that a
   test catches (then put right).
4. **Adam's clipboard is his:** every test stubs it and proves the stub was called. No test writes his real Notepad
   cache, his models or the plugin's user files: temp folders only.
5. Every path the dialog loads under 260 characters (plugin skill L187).
6. No commits, no pushes, no branches, no worktrees.
7. House style: `Na__Domain__Name` naming, file headers and regions, comments that say why, British English, no em
   dashes, numbered lists from 1.
8. Read `date` for every time you write; never estimate one.

## 7. Reporting

1. **Notes file:** `95__DevReports\<your title>__Notes__.md`, your own. Every milestone, decision, lesson and file
   you changed goes in it; the MANAGER writes the devlog and the skills from it.
2. **At each milestone:** SendMessage the MANAGER a 3-line status (done / checked / next) and copy it into your notes
   file. A, B and C then END the turn, so the MANAGER's reply lands. D and V carry on unless they need something.
3. **The board:** `95__DevReports\Na__Noble3dModellingTools__ImageCarousel__ManagerBoard__.md`, written only by the
   MANAGER, newest post first. Before ending a turn, arm this watch in the background (run_in_background), so a
   board post wakes you:
   `f="<board path>"; t=$(stat -c %Y "$f"); until [ "$(stat -c %Y "$f")" != "$t" ]; do sleep 5; done; echo BOARD CHANGED`
4. **Questions:** never to Adam. To the MANAGER, each with your default; carry on with the default where you can.
5. **A stop from the MANAGER is never a hold.** "This stop was mine (the MANAGER), not Adam's": read the note it
   brings and carry on at once.
6. **Lessons and Adam's decisions** go in your notes; only the MANAGER writes the skills.
