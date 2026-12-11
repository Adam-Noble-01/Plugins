# Na SketchUp Notepad - Development Log
# =============================================================================

# =============================================================================

## Version 1.0.8 - 11-Dec-2026 - The Toast, and a Modern Look

### Asked For
1. Adam, with a screenshot of the share bar's line "PDF baked, path copied: C:\Users\adamw\AppData..." ringed:
   *"The confirmation sucks, chave the graphic designer create a animated svg and create a new toast that pops up
   reporing the success or failure in the middle of the notepad and the element should animate in and out
   attractrively and feel modern."*
2. Then, "STYLE UPGRADES", with three screenshots beside the Image Viewer: the share bar *"to the bottom so its like a
   footer"*; *"much more modern feeling buttons with SVGs and a breif text like my other tool here"*; *"remove
   "Notepad" title and just call the tab notepad"*; *"remove the brwn colour scehem frome the buttons use it only for
   active tab"*; *"add graphics to tabs too"*. Aim: *"Make it feel less wordy based UI and be more modern and
   visual"*.

### What It Does Now
- **The toast.** Copy All and Bake to PDF answer with a frosted card in the middle of the Notepad: an animated icon,
  a short title, one line of detail and the file name as a pill. It rises in with a little overshoot and leaves
  upwards as it fades. The working card turns into its result in place (a bump on success, a shake on failure).
  Success stays 2.8 s, failure 7 s, with a thin timer line; the pointer on the card holds it, a click sends a result
  away. The full words still go to the footer.
- **Three animated icons** by the vector-graphic-artist skill: Working (a spinning arc), Success (a ring that draws,
  a tick, a ripple) and Failure (the ring in the Notepad's red, a cross drawn stroke by stroke). Each show asks for
  its icon with a fresh `?play=` number, so the drawing starts again every time.
- **Ruby sends the toast's words** (`title:`, `detail:` on `na_send_status`), and a clipboard held by another app is
  said plainly: "Another app was holding the clipboard. Try again in a moment." (`na_clipboard_reason`), the cause
  of the Topham bake's "path NOT copied" this morning.
- **No title; the first tab is Notepad.** Every tab wears an icon (Notepad, Images, View & Share), and the taupe now
  marks only the open tab, its icon white.
- **Tiles like the Image Viewer's.** Every toolbar button is a 24 px navy picture over one or two words, with no fill
  until the pointer is on it (a cool grey). The icons are drawn at the Image Viewer's weight (stroke 60 at 24 px).
  Plain buttons (the remove confirm, the block viewer) are white with navy words; the block viewer's Save is navy.
- **Every bar at the foot.** View & Share's bar sits under the view, like a footer; the Images bar moved down too,
  with its remove confirm just over it, so all three tabs match. Numbers ride on the tiles as badges (Copy 2, Remove
  Unused 1). Under 470 px the logo steps aside so the tabs keep one row; at 380 px, the minimum, every bar keeps one
  row.
- The share bar's long status line is gone.

### Files
- New: `95__System__Toast/Na__SketchUpNotepad__Toast__Main__.js`, `Na__SketchUpNotepad__Style__Toast__.css`.
- New icons in `01__AppAssets__SketchUpNotepad/`: ToastWorking, ToastSuccess, ToastFailure; ButtonCamera,
  ButtonObjects, ButtonSelectAll, ButtonCopy, ButtonInsert, ButtonRemoveUnused, ButtonCopyAll, ButtonBakePdf;
  TabNotepad, TabImages, TabShare. ButtonFetchImage and ButtonSave redrawn at stroke 60. Generators in the skills
  repo, `09-vector-graphic-artist\10__SvgFiles__Converted\01__ProductionFiles\`: `Icon__NotepadToast__.generator`
  and `Icon__NotepadToolbar__.generator`; skill copies and proof sheets in the 20-Series folders
  `2026-12-11__SketchUpNotepad__ToastIcons` and `2026-12-11__SketchUpNotepad__ToolbarIcons`.
- Changed: the page (no title, tab icons, the toast in the manifest), `Style__Main__.css` (tabs, the `--na-tool-*`
  colours, `.na-notepad__toolbar`, `.na-notepad__button--tile`, the count badge), the ShareTab, ImagesTab, Agent
  Capture and Image Link scripts and their stylesheets, the block viewer's button colours, and
  `50__System__ViewAndShare/Na__SketchUpNotepad__ViewAndShare__Main__.rb`.
- Version 1.0.8: the constants, the page config, the Core suite's check.
- Tests: new `Na__SketchUpNotepad__DevTests__Toast__Page__.py` (30) and `Na__SketchUpNotepad__DevTests__Layout__Page__.py`
  (26); the View and Share suite gained 6 checks of the toast's words; the share stub sends them; the Image Link,
  Image Store and Agent Capture tests read the tiles.

### Checks
- Page tests in headless Edge: Toast 30, Layout 26, Image Link 35, Editor Cards 63, Image Store 84, Block Viewer 80,
  Library Asset 26, Spellcheck 53; Agent Capture harness and real-page harness 0 failed; the share harness shows the
  toast. Ruby: Core 65, Image Link 78, Agent Capture 62, Image Store 101, Library Asset 34, Spellcheck 46.
- View and Share Ruby suite: from a copy of the modules on drive D, 41 of 42 (the toast's words for a bake included);
  the one failure is the bake's Edge profile folder not being deleted, which 1.0.7's code shows there too. Run from the
  Plugins folder in an agent's session, Edge exits without writing the PDF for 1.0.7's code and 1.0.8's alike (8
  bake checks), so that is the session's sandbox, not the change.
- Planted faults, caught then restored byte for byte: no `?play=` number (Toast 2.5, 6.1); the taupe back on plain
  buttons (Layout 3.4b); the share bar back over the view (Layout 4.2).
- Clipboard: Windows' counter did not move in any page run. The real clipboard suite was not run.
- **Not yet tested inside SketchUp.**

# =============================================================================

## Version 1.0.7 - 11-Dec-2026 - Fetch Image Brings the Marks

### Asked For
Adam, testing Noble 3D Tools 0.9.56's viewport captures, after Fetch brought "Viewport Capture 01" into the note
without its polygon, arrow and handwritten "fence": *"Fetch in notpad should always fetch with markups if any"*.
Relayed by `MANAGER__PluginUpgrade__Noble3dImageViewer`, whose team builds the viewer's half (its contract, section
4.9: `Na__Noble3dModellingTools__Modules__\10__PluginModules\14__SourceCode__ImageCarousel\95__DevReports\Na__Noble3dModellingTools__ImageCarousel__AgentContract__.md`).

### What It Does Now
- **Fetch asks the viewer for the marked picture first.** When the viewer answers to `Na__ImageViewer__RequestFetch`
  (0.9.56 on), Fetch calls it. The viewer bakes the whole picture at its own size with every mark and sends it back
  through `Na__ImageLink__InsertBytes` ("Marked Up: <name>", so the card reads Marked Up Image), or sends the file
  itself through `Na__ImageLink__InsertFile` when nothing is drawn on it. The status line shows the viewer's answer.
- **An older viewer** (0.9.55, no RequestFetch): the file from `CurrentImage`, as in 1.0.5.
- **A viewer that has RequestFetch but fails** says so on the status line and nothing is sent: never the picture
  without its marks in its place.
- The viewer's answer is read with symbol or string keys; no answer, or a no with no words, is said plainly. Fetch
  Snapshot reads its answer the same way.
- The Fetch button's tooltip now says "with its marks if it has any".
- From the viewer's side (its MANAGER, 12:17): a photo with marks arrives baked as "Marked Up: <name>", a photo
  with none as its file; a viewport capture always arrives baked, keeping its "Viewport Capture NN" caption.

### Files
- `90__System__ImageLink/Na__SketchUpNotepad__ImageLink__Main__.rb`: `Na__ImageLink__FetchFromViewer`, new
  `na_viewer_answer`.
- `90__System__ImageLink/Na__SketchUpNotepad__ImageLink__Main__.js`: the tooltip and header.
- Version 1.0.7: the constants, the page config, the Core suite's check.
- Tests: the Image Link Ruby suite's section 10 (a stand-in RequestFetch: asked, no file of its own, its answer as the
  status, a no, string keys, no answer, a failure, the marked bake arriving at the caret with its caption, and the
  older viewer's route). A real RequestFetch is set aside for sections 5 to 9 and put back for two live checks in 10,
  which wait for the viewer's 0.9.56.

### Checks
- Ruby suites ImageLink 76, Core 65, AgentCapture 62; Image Link page 35. The real clipboard suite was not run.
- Once the viewer's RequestFetch landed (Noble 3D Tools 0.9.56, 12:17): ImageLink 78, both live checks running
  against the real DialogManager (run by its MANAGER, then rerun here).
- Planted fault, caught then restored: Fetch not asking RequestFetch failed 9 checks in section 10.
- **Not yet tested inside SketchUp.**

# =============================================================================

## Version 1.0.6 - 11-Dec-2026 - Toolbar Buttons: House Icons and One Word Each

### Asked For
Adam, with a screenshot of the Notes toolbar (Capture Camera, Copy Object for Agents, Fetch Image, then Save Notes
wrapped onto a second row): *"These are super awkward, get the graphic designer to make some graphics and shorten the
text on the buttons"*.

### What It Does Now
- **Camera, Objects, Fetch, Save.** Each toolbar button is an 18 px house icon and one word, so all four sit on one row
  (checked at 500 px wide; the dialog's minimum is 380).
- **The icons:** Camera and Objects wear the icons of the cards they put in the note (CardCamera, CardObjects). Two
  are new, drawn by the vector-graphic-artist skill in the same family (1024 artboard, stroke 80, #172b3a):
  - `Na__SketchUpNotepad__Icon__ButtonFetchImage__.svg`: the card's picture frame, open at its top right, with an
    arrow coming in (the mirror of the house Export Image icon);
  - `Na__SketchUpNotepad__Icon__ButtonSave__.svg`: the house floppy disk (the Component Editor's SaveFile).
- **White on the taupe** by a CSS filter (`brightness(0) invert(1)`), so each file stays in the house navy and one
  file serves the cards and the buttons.
- **Nothing lost:** the tooltip starts with the full name ("Capture Camera. Put the camera..."), the screen reader
  hears it (aria-label), and the right-click menu keeps the full names.
- The buttons keep their 32 px height (7 + 18 + 7). Only buttons with `na-notepad__button--icon` change: the Images
  and View & Share tabs' buttons are as they were.

### Files
- `01__AppAssets__SketchUpNotepad/`: the two new icons. Generator:
  `09-vector-graphic-artist\10__SvgFiles__Converted\01__ProductionFiles\Icon__NotepadToolbar__.generator\gen.py` in
  the skills repo, which also writes the skill's copy (`20-Series\2026-12-11__SketchUpNotepad__ToolbarIcons`) and a
  proof sheet at 16, 20, 48 and 128 px.
- `Na__SketchUpNotepad__UiLayout__.html`: the Save button; version 1.0.6.
- `Na__SketchUpNotepad__Style__Main__.css`: `.na-notepad__button--icon`, `-icon` and `-label`.
- `Na__SketchUpNotepad__AgentCapture__Buttons__.js`, `Na__SketchUpNotepad__ImageLink__Main__.js`: `Short` and `Icon`
  beside each `Label`.
- Tests: the Image Link page test's section 1b (1.4 to 1.9: the words, the full names, every icon loaded at 18 px,
  the 32 px height, the cards' icons, white, one row at 500 px); both Agent Capture harnesses; the Core suite's
  version.

### Checks
- Image Link page 35, Agent Capture harness 23, Agent Capture real page 17; EditorCards 63, ImageStore 84,
  BlockViewer 80, LibraryAsset 26, SpellCheck 53; Ruby suites ImageLink 66, AgentCapture 62, Core 65. The real
  clipboard suite was not run.
- Planted faults, both caught then restored: a broken Save icon path (page 1.6, real page "every toolbar icon
  loaded") and the white filter removed (page 1.8).
- 16 px against 18 px, side by side on the real page: 16 looked lighter than the bold label, so 18.
- **Not yet tested inside SketchUp.**

# =============================================================================

## Version 1.0.5 - 11-Dec-2026 - Image Viewer Link: Send, Fetch and Marked-Up Snapshots Into the Note

### Asked For
Adam, with a screenshot of the Notepad beside Noble 3D Tools' Image Viewer: *"Add a API so my image viewer plugin can
pass and embed and image ... create two way fetching. image viewer -> notebook. notebook <- Fetches from current image
visible ... treat it the same way as a pasted image so cache it etc so it integrates into the same pipeline etc, they
will just be another image input source basically"*.

Then: *"Add a pass snapshot to note book feature to takes the current zoom level and any markup elements / dims / anyt
otherlays from the image viewer, bakes a image and passes that to the notebook ... If markup elements are applied label
the image chip as a Marked Up image to differentiate them from the typical images, but if no overlay elements are on
the image then just treat as a trpical image chip in the notepad."*

### What It Does Now
- **One more picture source, the paste pipeline.** Pictures from another plugin arrive in pieces, become a File, and
  go to `Na__Notepad.Images.addFiles`, the paste and drop route: readied, kept in the model and the cache, and placed
  on their own line as one undoable edit, exactly as a paste.
- **The API (`Na__SketchUpNotepad::Na__ImageLink`):**
  - `Na__ImageLink__InsertFile(path, source:, caption:)`: a PNG, JPEG, WebP, GIF or BMP file, up to 40 MB.
  - `Na__ImageLink__InsertBytes(bytes, name, caption:, source:)`: a picture made in memory (the viewer's snapshot).
  - The Notepad opens if it is shut. Open and ready: the picture goes at the cursor. Shut or loading: at the end of
    the note once the notes are there; anything that waited over a minute is dropped.
- **Fetch Image** (a button after Copy Object for Agents, and the right-click menu) brings in the photo the Image
  Viewer shows. **Fetch Snapshot** (right-click) asks the viewer to bake what it shows, with its marks.
- **Captions.** `addFiles(files, range, { caption })` keeps a caption with the picture and in its token,
  `![Marked Up: Front at 150%](nbimg:IMG_...)`, cleaned by the Block Viewer's rule (brackets to round ones).
- **Marked Up Image cards.** A picture whose caption starts "Marked Up" shows as "Marked Up Image 03", with a slim
  amber edge; its detail drops the repeated words ("Front at 150%"). Any other picture stays an "Image" card.
- The viewer's half (Send to Notepad, Snapshot to Notepad) is Noble 3D Tools 0.9.55.

### Files
- New `90__System__ImageLink\`: `...ImageLink__Main__.rb` (API, callbacks `Na__Notepad__ImageLink__Fetch` and
  `__FetchSnapshot`, the waiting queue) and `...ImageLink__Main__.js` (`receivePart`, the button, the two menu items).
- `30__System__ImageStore\...Paste__.js`: `addFiles` takes `{ caption }`; `Na__Images__TokenCaption`.
- `10__Core__Editor\...Editor__Cards__.js` and `03__Style__...EditorCards__.css`: the Marked Up label and look.
- Wiring: `NA_LOAD_MANIFEST`, `NA_SYSTEM_MODULES`, the HTML's SystemScripts and DevTestScripts, version 1.0.5 in
  Constants, the HTML and the core suite.
- Tests: `96__DevTests\...ImageLink__Suite__.rb.test`, `...ImageLink__Page__.py` and `...Stubs__ImageLink__.js`.

### Validation
- ImageLink suite 66 of 66 (SketchUp 2026's Ruby, with the viewer's real Ruby loaded beside it): files and bytes,
  pieces, captions, the waiting queue, Fetch and Fetch Snapshot with and without the viewer, the viewer's snapshot
  pieces in any order, stale and too-big pieces, and the viewer's page assembled with no placeholder left.
- ImageLink page 28 of 28 in headless Edge on the real page: caret and end, pieces in any order, a repeated piece,
  WebP readied, a broken file, the Notes tab, the button and both menu items, the caption in the token and the store,
  the Marked Up card and its look, a plain snapshot card, a bracket in a caption, no page errors, and the Windows
  clipboard counter unchanged.
- Faults planted and caught: place 'end' sent as 'caret' (4 failed), no `File.file?` check (5), the Marked Up label
  never matched (3), the viewer dropping the caption (1).
- Every other Notepad suite still passes: Core 65, Agent Capture 62, Image Store 101, Library Asset 34, Spell Check 46,
  View and Share 36; pages Block Viewer 80, Editor Cards 63, Image Store 84, Library Asset 26, Spell Check 53.
- The real-clipboard suite now needs `NA_REAL_CLIPBOARD=1`: the regression sweep ran it without Adam's word
  (11-Dec-2026), overwriting his clipboard and adding to his Win+V history. It prints SKIPPED without the setting.

### Not Yet Tested Inside SketchUp
All of it: restart SketchUp (new Ruby files in both plugins), then checklist section 6.

## Version 1.0.4 - 11-Dec-2026 - Copy Object for Agents: Plain SketchUp Data, No Agent Outliner Messaging

### Asked For
Adam, on an object block that carried the Agent Outliner's reply footer: *"Remove aany mention of the main agent
outliner and any communication , we removed the agent reporting in there becuase it wastes time and tool calls with
the agent ... jusst stick to reporting sketchup data efficiently"*.

### What It Does Now
- **Copy Object for Agents writes its own text** from the SketchUp API, no longer the Agent Outliner's Copy for Agent
  text. The block has a model line, the open context when one is open, then two lines per object:
  ```text
  1. REF__DrawingPlane__FrontElevation__Existing   [Group, id 28871841]
     Tag: 06__Drawings   Size: 20350.3 x 0 x 12893 mm   Origin: 0, 0, 0 mm
  ```
- **Gone:** the "SketchUp Agent Outliner" header, the standard-name meanings, flags, threads, the last-change line and
  the footer about the inbox and replies.
- **Kept:** the name (the instance's, else its definition's), the type, the persistent id, the definition name and
  copies for a component, the tag, the size, the origin (not for a section plane), and hidden or locked. Lengths are
  world mm to 0.1, read in the open context.
- **No dependency:** Noble 3D Tools no longer has to be loaded; the "Agent Outliner is not loaded" message is gone.
  The button's tooltip names the data instead.

### Files
- `60__System__AgentCapture\...AgentCapture__Main__.rb`: `na_object_targets`, `na_object_text`,
  `na_object_lines`, `na_shown_name`, `na_mm_text`; `NA_MAX_OBJECTS` 200 and `NA_OBJECT_KINDS`.
- `...AgentCapture__Buttons__.js`: the tooltip. `96__DevTests\...Stubs__AgentCapture__.js`: the stub block.
- `...AgentCapture__Suite__.rb.test`: section 7 rewritten (62 checks), including a check that no outliner or
  messaging word appears; a deliberate fault (locked never written) was caught. Version 1.0.4 in Constants, the HTML
  and the core suite (65 checks).

### Not Yet Tested Inside SketchUp
The real selection, persistent ids and bounds inside an open group.

## Version 1.0.3 - 10-Dec-2026 - Library Asset Cards: Component Library Parts in the Note, and Back to the Gallery

### Asked For
Adam, after the Component Editor's gallery upgrade ("Good work"): *"create an api and right click handling to pass a
component from my component library to the notebook ... style the chip in the same way as the other and if its
clicked it opens the asset browser to that item so there is two way interactivability, on the agent side make it easy
for agents to locate the asset being referenced so create a helpful json block etc like the camera tool but to
optimise for rapid asset id and retrieval"*. Built in one session, without WORKERs, to the cards contract, section 4.5.

### What It Does Now
- **A fourth card kind, Asset.** The Component Editor's Send to Notepad (Gallery and Index right-click menus, its
  0.6.13) puts a `#### Library Asset: 11_2401 · CutStone Column ...` heading and a json block in the note, shown as
  one card exactly like the others: `Asset 01 · 11_2401 · CutStone Column TuscanOrder Rounded Type-01 ... [Open]`,
  with the Gallery's tile icon (one tile picked). Numbers count per kind, as for the rest.
- **Where it goes.** Notepad open and ready: at the last caret, as Capture does. Closed or still loading: the window
  opens and the block goes at the end of the note, after one blank line, once the page has the model's notes. The
  Notes tab comes to the front either way, and the status line says it was added.
- **Two ways.** A click on the card's body opens the Component Editor's Gallery on that part, ringed (its tooltip
  says so). The Open button still opens the Block Viewer, which adds "Show in component library". A card whose JSON
  was spoilt by hand still asks by the code it shows, and the Gallery searches for it.
- **For agents.** The json block is the Component Editor's record: who the part is (code, name, definition,
  category, type, 2D, paths, set), the SketchUp MCP `asset_library` arguments that read it in one call (get, or
  browse by code), the `component_place` arguments and a one-line note. The keys are in the 3D modelling skill's
  asset library note, section 6b.

### How It Was Done
- `80__System__LibraryAsset\Na__SketchUpNotepad__LibraryAsset__Main__.rb` (new, `Na__LibraryAsset`):
  `Na__LibraryAsset__Insert(record)` (the API the Component Editor calls; queues while the page loads and
  `on_dialog_ready` puts the queue in at the end, dropping anything older than a minute), `..BlockText` (heading, blank
  line, house JSON in a fence longer than any backticks inside), `..Title` (one line, card characters stripped, 140 at
  most) and `..Reveal`, the `Na__Notepad__Asset__Reveal` callback, which asks
  `Na__ComponentEditorTools::Na__AssetLink.Na__AssetLink__Reveal` behind `defined?` and puts its answer on the status line.
- `...LibraryAsset__Main__.js` (new, `Na__Notepad.LibraryAsset`): `receive`, `reveal`, `refOf` (reads the card's own
  json fence by Markdown's rules) and `jsonOf`; claims the click on asset cards through CORE's new hook.
- `Editor__Cards__.js`: folds `#### Library Asset:`, describes an asset card (the code as its ref, the name as its
  detail, brackets in a name kept), and **`Cards.setClickAction(kind, { run, title })`**, so a system can claim the
  click on one kind's card body while Open always opens the viewer.
- `BlockViewer__Main__.js`: the Asset label and icon, and the "Show in component library" button for asset cards.
- `01__AppAssets__SketchUpNotepad\Na__SketchUpNotepad__Icon__CardAsset__.svg` (new): 1024 viewBox, #172b3a, stroke 80,
  round caps, checked at 16 px in a card row beside the three others; copy in the vector skill's 20-Series folder.
- `AppCore__Main__.rb` and `AppCore__DialogManager__.rb`: the new file in the load manifest and the new system in
  `NA_SYSTEM_MODULES`. `AppData__Constants__.rb` and the page manifest: version 1.0.3. A dev stub,
  `96__DevTests\...Stubs__LibraryAsset__.js`, stands in for Ruby with `?devtest=1`.

### Defaults Chosen (Adam's Call to Change)
1. A part sent while the Notepad is closed or loading goes at the END of the note, after a blank line, because the
   page has no caret yet. A block that waited over a minute for the page is dropped.
2. A click on an asset card's body shows the part in the Gallery; Open shows the block.
3. The Notes tab comes to the front when a part arrives.

### Checked
- **Ruby** (`96__DevTests\...LibraryAsset__Suite__.rb.test`, new): 34 of 34, the block text, longer fences, titles,
  insert ready and loading, the queue, the stale drop, the reveal with and without the Component Editor, and the JS
  fold reading the same heading words. The Component Editor's `tests\asset_link_unit.rb.test` runs the whole round
  trip through this module: 67 of 67.
- **Node** (`...EditorCards__.js`): 85 of 85, 13 new: an asset sample, every kind back to back, a lower-case heading
  left as text, the asset card's ref and detail.
- **The page in headless Edge** (`...LibraryAsset__Page__.py`, new): 26 of 26, three runs. The card matches the
  camera card's computed size, border, colour and type; its icon loads; a real click on its body asks for the reveal
  with what the JSON names and opens nothing; Open opens the real viewer with its new button; a camera card still opens
  the viewer; the end-of-note insert on the Notes tab; a spoilt card asks by its code; a refusal is shown; the note
  saves like any typing. Four planted faults in a scratch copy (no click hook, no blank line, Open and body swapped,
  the viewer button on the wrong kind) fail 4, 1, 3 and 1 checks.
- **Nothing else moved:** Ruby suites Core 65 (its version, system list and load manifest now 1.0.3's), Capture 55,
  Clipboard 22 and 31, Images 101, Spellcheck 46, View & Share 36; node Block Viewer 42, self-test 37, Markdown 16,
  Spellcheck 162; pages Editor Cards 63, Block Viewer 80, Images 84, Spellcheck 53.
- `node --check` on every changed script; `su_ruby.py syntax` and `su_lint.py` clean.
- **Not yet tested inside SketchUp** (Adam's final test, after a SketchUp restart: the Notepad has no reload of its
  own): Send to Notepad from the Gallery and the Index with the Notepad open, closed and loading, and the card's click with the Component Editor open and closed, on 2027.

## Version 1.0.2 - 10-Dec-2026 - Editor Cards: Captures and Pictures Fold to One Line, With a Block Viewer

### Asked For
Adam, on 1.0.1 ("Great work!"): the camera JSON and the picture tokens swamp the editor, *"10% my text 90% json"*. Each
picture line, camera capture and object capture is to show in the editor as ONE slim card; a click opens a viewer to
view, edit and save it. The Images tab, View & Share, the saved note and the PDF stay exactly as they were. Built by
three WORKER sessions under `MANAGER__PluginUpgrade__SketchUpNotepad`: CORE (the editor), VIEWER (the Block Viewer)
and DESIGN (the card icons), to the contract `95__DevReports\Na__SketchUpNotepad__AgentContract__EditorCards__.md`.

### What It Does Now
- **Cards in the Notes tab.** A picture line (`![caption](nbimg:IMG_xxxxxxxx)` alone on its line), a
  `#### Camera Capture:` heading with its fenced block, and a `#### Objects for Agents:` heading with its fenced block
  each show as one card, one line tall and the width of the text:
  - `Image 01 · IMG_8b2d4e10 · Front gable`, numbered as the Images tab and View & Share number them; `missing` when
    the picture is not in the store;
  - `Camera 01 · PM02__FrontRightWide__ · 10-Dec-2026 12:15`, or `Live view` when the capture had no scene;
  - `Objects 01 · 3 objects · 12:45`. Numbers count per kind.
- **The note itself never changes.** What is saved, shared, baked to PDF and read by every other system is the full
  text, byte for byte what 1.0.1 would save. A heading whose fence never closes, or with no fence after it, stays as
  text. A picture line inside an ordinary code block stays code.
- **The keyboard.** A card is one character to the caret: the arrows step over it in one press. Backspace after a
  card, or Delete before it, removes the whole block, and Ctrl+Z brings it back whole. Backspace or Delete that would
  join text to a card selects the card, or steps past it, instead. Typing beside a card goes onto its own line, so a
  card always stands alone on its line. A selection over a card shows the card selected; the caret beside a card
  shows as a bar on its edge.
- **The clipboard.** Copy and Cut give the full text, never a card character. Pasting a capture block or a picture
  line folds it at once, and one Ctrl+Z takes the whole paste away. A plain text paste is the browser's own, untouched.
- **Inserts.** After Capture Camera, Copy Object for Agents or a picture paste, the caret waits at the start of the
  line below the new card, so the next picture lands on its own line and never inside a capture.
- **Block Viewer (new, `70__System__BlockViewer`).** Clicking a card opens a slim panel over the Notes area; the tab
  bar stays visible.
  - **Camera and object captures** show their full source exactly as stored, in a monospace editor. Tab and
    Shift+Tab move four spaces, and Ctrl+Z in the field undoes them. A check line under a json block reads "JSON
    reads correctly" or "JSON error at line n"; it warns but never blocks Save.
  - **A picture** shows large, with its number, id, size in pixels and file size, and a caption field. Copy picture
    uses the Images tab's own clipboard route, and Show in Images tab selects it there.
  - **Buttons:** Save, also on Ctrl+Enter; Cancel, also on Esc, asking in the panel first if anything changed; Copy;
    Remove from note, asking first. For a picture it removes only the token, and the picture stays in the Images tab.
  - A save replaces the block in the note as one undoable step; if the new source no longer folds, it shows as text.
  - **Ctrl+S** is deliberately left alone, because inside SketchUp it saves the model. A model switch closes the
    viewer, and unsaved edits are dropped with a status line.
- **Card icons (`WORKER__NotepadCardIcons__GraphicDesigner`).** Three line icons for the editor's slim cards: Image (a
  frame with mountains and a sun), Camera (a camera body with a lens) and Objects (an isometric cube). In
  `01__AppAssets__SketchUpNotepad`, 1024 viewBox, literal #172b3a, round caps and joins, stroke 80, chosen in a
  real-size mock-up of the card row at 16 px, where 60 looked faint beside the bold label. Shown at 16 px in a card
  and 20 px in the viewer header, loaded with img tags.

### How It Was Done
- `10__Core__Editor\Na__SketchUpNotepad__Editor__Cards__.js` (new):
  - **`Na__Notepad.Fold`**, pure and tested in node: the text box holds the view text, where each foldable block is
    ONE private-use character (U+E000 to U+F8FF). A map kept for the whole session ties each character to its
    source, never reused for different text, so Ctrl+Z can bring a deleted card back. The scan follows Markdown's
    fences (``` or ~~~, a closing fence at least as long as its opening). Offsets map both ways by binary search.
  - **`Na__Notepad.Cards`**: the card layer above the text box (pointer events on the cards only), each card placed
    on its character's line in the backdrop, scrolled with the field, kept in the note's order. `list`, `open`,
    `updateSource`, `remove`, `iconSrc`, `onChange`. Picture numbers come from `Markdown.collectImages`, not a copy.
- `Editor__Main__.js`: `getText()` expands the view text to the full note, and every offset in the public API is a
  full-text offset (`getLastCaret`, `replaceRange`, `insertAtCaret`, `offsetFromPoint`, `wordAt`); new
  `getSelection()`, `setSelection()` and `pointFromOffset()`. Folding happens inside the same `execCommand` as the
  edit, so native undo holds: a paste or insert is one step. A block finished by typing folds as a second step, so
  Ctrl+Z first shows its text. Undo and redo never fold. `beforeinput` keeps cards alone on their lines; copy and
  cut write the expanded selection into the event's own clipboard data. Decorators still get the view text, with
  card characters left out of every range.
- `Style__EditorCards__.css` (new): the card row matches DESIGN's mock-up, a pale warm tint, the kind in bold navy
  like the icons, a muted ref and detail, and a slim outlined Open button. `Style__BlockViewer__.css` and
  `BlockViewer__Main__.js` (VIEWER) added to the page's load manifest.
- **SPELL's right-click menu** moved to the editor API (`getText`, `getSelection`, `setSelection`,
  `pointFromOffset`), so a right click below a card names the right word. IMAGES, the Images tab, View & Share and
  CAPTURE already used only the API and needed no change; Remove Unused counts a picture folded in a card as in use.
- `AppData__Constants__.rb`: version 1.0.2.

### Defaults Chosen (Adam's Call to Change)
1. A picture line inside an ordinary code block stays code, never a card.
2. Backspace at the start of the line below a card, or Delete at the end of the line above it, selects the card;
   a second press removes it.
3. Typing straight beside a card starts a new line rather than being refused.
4. A capture finished by typing folds as a second undo step.

### Checked
- **Node** (`96__DevTests\Na__SketchUpNotepad__DevTests__EditorCards__.js`): 72 of 72. Round trips over 16 note
  samples, Adam's case of a token inside a capture's fence among them, every offset both ways, the map's reuse and
  limits, 200 cards. Three faulted copies (closing fence, offset bias, reuse) each fail.
- **The page in headless Edge** (`..EditorCards__Page__.py`): 63 of 63, real key presses for typing, the arrows,
  Backspace, Delete and Ctrl+Z, a real click on a card, the real Block Viewer saving with Ctrl+Enter, SPELL's real
  menu below two cards. Paste, copy and cut by synthetic clipboard events only: the real clipboard is never touched.
  200 cards load in under 3 ms, about 0.4 ms a key. Faulted copies (SPELL's 1.0.1 menu, no paste handler, no
  typing guard, no caret rule, every paste taken over) fail 1, 3, 16, 2 and 5 checks.
- **Nothing else moved:** the 1.0.1 self-test 37 of 37 (its picture check now expects a card), the whole-page probe
  20 of 20 on each tab, the Images page 84 of 84, the Block Viewer page 80 of 80 and node 42 of 42, Markdown 16 of
  16, Spellcheck 162 of 162; Ruby suites Core 65, Images 101, Capture 55, View & Share 36, Spellcheck 46, all passed.
- `node --check` on every changed file; `su_ruby.py syntax` and `su_lint.py` clean on the constants.
- **Not yet tested inside SketchUp** (Adam's final test): the cards in the dialog on 2027 and 2026, a real Capture
  Camera and Copy Object for Agents, the viewer, and a model switch with the viewer open.

## Version 1.0.1 - 10-Dec-2026 - The Notepad Rebuilt: Bold Capitals, Spellcheck, Images, View & Share, Markdown, Agent Capture

### Asked For
Adam, 10-Dec-2026: *"AIM: Massively upgrade the notepad adding robust image support, the aim is to help me document
and save images to the note pad and share with agents upgrading my current humble plaintext pad to support markdown/
syntax and rendering, and quick copying and pasting into the notepad of camera coordfinates and or object ids etc for
agents to rapidly gain world context"*. Six pieces, each built by its own WORKER session under
`MANAGER__PluginUpgrade__SketchUpNotepad`, plus the UI tweaks:
1. *"bold ALL CAPS text like we did in the codeblocks in IdeasSpace"*.
2. A proper British English spellcheck with the app's own right-click menu and a user dictionary in JSON.
3. Image paste, a 30-day image cache, an encoder that keeps the images in the model, and an Images tab.
4. A View & Share tab with Copy All and Bake to PDF.
5. Markdown, rendered on View & Share.
6. Capture Camera and Copy Object for Agents.
- *"Remove this pointless banner showing notes are automaically saved"*, *"also remove text "Autosave enabled (every 5
  minutes)""*, *"remove clear notes button"*, *"Make the text box always as big as poss the resize thing is annoying"*.
- *"Ensure all files are named in my style"*, *"Ensure all folders serup are in my style"*.

### What Was Wrong in 1.0.0
- **One 463-line file at the Plugins root**, the page built as a Ruby string, so nothing could grow.
- **Every pause in typing put a named "Save Notebook Notes" step on the undo stack.** Ctrl+Z in the model undid
  Adam's notes before his modelling, and a long note made dozens of steps.
- **The note never followed the model.** On SketchUp 2027's tabs, a note typed while another model was in front
  could save into the wrong model.
- The banner, the autosave line and Clear Notes took space; the text box had a fixed minimum and a resize grip;
  the browser's own spellcheck flagged British words.

### What It Does Now
- **Adam's house layout.** A thin root loader, `Na__SketchUpNotepad__Loader__.rb`, and everything else in
  `Na__SketchUpNotepad__Modules__` in numbered folders (AppCore, AppData, AppUtils, one folder per system, styles,
  version-locked vendor libraries, dictionaries, user files, dev reports, dev tests). The 1.0.0 file is kept in
  `00__Archive` as `.RedundantScript`, so SketchUp never loads it and never two loaders register the menu. The
  Plugins `.gitignore` already ignores every `00__Archive/`, so git shows the old root file as deleted: its
  history keeps it, and the archived copy stays on disk.
- **Nothing Adam relies on moved:** Plugins > `Na__SketchUpNotepad` (his shortcut binds to it), the dialog title
  and its remembered size, and the model data (`na_notebook_dictionary` / `notes`), so every 1.0.0 model opens
  with its note. `NotepadPlugin.Na__SketchUpNotepad__Run` still opens the notepad.
- **Bold capitals, IdeaSpace's rule.** A line whose letters are all capitals, at least two of them, is drawn bold
  in the heading colour (#172b3a), exactly as IdeaSpace's code field draws it. The rule lives once, in
  `Editor__TextRules__.js` (`isCapsLine`); MARKDOWN and SPELL use it from there.
- **The editor** is a transparent text box over a painted copy of the note, IdeaSpace's technique, so typing,
  the caret, selection, paste, IME and native Ctrl+Z all stay the browser's own. The bold is a stroke on the
  painted copy, not a heavier font, because Open Sans is proportional and a heavier font would move the caret off
  the text. Other systems draw on the same copy (spelling underlines, image tokens) through `registerDecorator`.
- **The text box fills the window** and scrolls itself; no grip, no banner, no autosave line, no Clear Notes.
  Save Notes and "Last saved" stay. Tabs: Notes, Images, View & Share; the notepad always opens on Notes.
- **Saving.** A pause of one second saves, as 1.0.0 did; so do Save Notes, leaving the text box and closing the
  window. The 5-minute autosave is gone: the one-second save covers it.
- **Saving never adds an undo step.** A save writes only when the text changed, inside a TRANSPARENT operation
  that joins Adam's last modelling step. It is never empty (an empty transparent operation can damage the undo
  stack) and never aborted (aborting a transparent operation would also abort the step it joined): if the write
  fails, the operation still commits and the footer shows the error.
- **After Ctrl+Z in the model.** If Adam undoes the modelling step a note save joined, the model's copy of the
  note goes back to its earlier text while the notepad still shows the newest. The notepad is the truth: the next
  pause in typing, Save Notes, closing the notepad or saving the model writes it back (a pre-save observer and
  the window's close re-assert the text Ruby last received). Nothing is written at the moment of the undo
  itself, because a new operation there would clear Adam's Redo.
- **The note follows the model.** Each model the notepad shows gets a token; a save carries the token it was loaded
  with, so a late save after a tab switch lands in the right model. When another model comes to the front (or
  opens, or the front one closes) the notepad saves the old note to the old model, then shows the new model's note.

<!-- SYSTEM PARAGRAPHS: each written by its own WORKER, forwarded by the MANAGER -->
- **British spellcheck and the notepad's own right-click menu (SPELL).**
  - The browser's checker is replaced by nspell 2.1.5 running Marco A. G. Pinto's British English dictionary (2026.09.01,
    `-ise`, the one LibreOffice ships). Both are vendored and version locked in `04__Lib__ThirdParty__VersionLocked`,
    with hashes checked against two sources, and loaded after the note is on screen.
  - Suggestions are re-ranked by a typing-error model, because nspell alone put "ten" before "the".
  - Misspelt words get a wavy underline. Left alone: capitals, code, links, paths, picture captions, identifiers with
    digits or underscores, CamelCase, and the word still being typed.
  - Right-click gives the notepad's own menu instead of the webpage's:
    - suggestions, Add to My Dictionary, and Ignore;
    - Cut, Copy, Paste and Select All;
    - then each system's own section through `Na__Notepad.ContextMenu.register`.
  - The menu works from the keyboard and stays on screen. Shift + right click still opens the browser's menu for Inspect.
  - Adam's words live in
    `90__UserData__UserFiles\03__UserData__CustomDictionary\Na__SketchUpNotepad__UserData__CustomDictionary__.json`, in
    ValeVision's user-spellings layout:
    - written by Ruby, atomically, through the house JSON writer;
    - tracked by git, so the words follow him to every PC;
    - never overwritten when the file will not read.
  - A starter list of 346 words: trade words, abbreviations, practice names and ValeVision's 240 manufacturer and brand names ships in `05__Data__Dictionaries`.
- **Pictures in the note.** Paste a screenshot or picture into the note with Ctrl+V, or drop picture files on it,
  and it is kept twice: a quick copy in `90__UserData__UserFiles\01__AppCache__NotepadImages` (cache files unused
  for 30 days are deleted) and the picture itself inside the model, one attribute dictionary per picture
  (`IMG_8b2d4e10__Na__SketchUpNotepad__ImageData`) holding the Notebook Image Encoder's JSON record and the original
  file's base64 in 16,000-character chunks, so pictures travel with the .skp and a missing cache file is rebuilt
  from the model, byte for byte (SHA-256 checked). The note holds the token `![](nbimg:IMG_8b2d4e10)`. A small PNG
  or upright JPEG is kept exactly as pasted; anything else is redrawn upright, no longer than 4096 px. The new
  **Images** tab shows every picture of the model with its Image-NN number and whether the note still uses it; pick
  one, a set (Ctrl, Shift) or all, and Copy puts the pictures themselves on the clipboard, one at a time for Win+V
  and then all as files, using the cache or rebuilding from the model. Remove Unused takes pictures the note no
  longer names out of the model, behind a confirm, in one undoable step. A new clipboard utility (`Na__Clipboard`)
  does all copying for the notepad through a hidden PowerShell runner started with no console window.
- **View & Share tab.** A third tab shows the note rendered read-only, with images embedded and formatting applied,
  refreshed as the note changes. Copy All puts each image on the clipboard one by one, in order, then the text with
  `{{Image-01}}`, `{{Image-02}}` placeholders, so an agent pasting from Win+V can match images to the text; 500 ms
  per item, measured against Windows clipboard history (300 ms is the floor for a full-HD image), and the status
  says when clipboard history is off. Bake to PDF prints the rendered note, images embedded, to one A4 PDF through
  Microsoft Edge headless, without blocking SketchUp, into `90__UserData__UserFiles\02__AppCache__BakedPdfs\` (named
  `<date-time>__<Model>__NotepadBake__.pdf`, purged after 30 days), and copies its full path to the clipboard. If
  Edge fails, its own error is shown.
- **Markdown rendering (View & Share and the PDF).** The note is rendered as GitHub-flavoured Markdown by a
  vendored, version-locked marked 18.3.0 (`04__Lib__ThirdParty__VersionLocked\03__Vendor__Marked__v18.3.0`,
  hash-checked against npm, jsDelivr and unpkg). `Na__Notepad.Markdown.render` returns safe HTML: raw HTML in a note
  is shown as text, links are http, https or mailto only and open in the system browser through the bridge, and
  `nbimg:` images are captioned Image-01, Image-02 ... by order of first appearance, the same image keeping its
  number. Lines written all in capitals are bolded by CORE's `TextRules.isCapsLine` in weight 650, in paragraphs,
  list items, table cells and code blocks alike, as IdeaSpace draws them. `extractImages` gives Copy All the text
  with `{{Image-NN}}` placeholders and the ordered image list, from the same token walk as the render, so an image
  token written inside code is never counted. The rendered-document stylesheet uses the Notepad palette, IdeaSpace's
  Dark code block theme and print rules that keep figures, code, tables and quotes whole on a page.
- **Agent Capture (new).** Two buttons on the Notes toolbar, and the same two actions in the right-click menu, put
  world context for agents at the last cursor position. Capture Camera writes a heading with the scene and the time,
  then a JSON block in the house style: the model's name and path, the selected scene and whether the live view
  still matches it (eye and target within 1 mm, up, fov or parallel height), eye, target and up in world mm,
  direction, distance, fov (and whether it is vertical), the vertical fov, focal length, parallel height, aspect and
  view size, plus a `SketchUp__CameraCapture__ViewSet` object shaped exactly like the SketchUp MCP's `view_set`
  camera, with a one-line note telling an agent to pass it back. Copy Object for Agents inserts the Agent Outliner's
  own Copy for Agent text in a fenced block, built by its public `Na__CopyForAgent__Targets` and
  `Na__CopyForAgent__Text` (one home: nothing copied); with nothing selected, or the Outliner not loaded, the status
  line says so. Nothing here changes the model.

### How It Was Done
- `Na__SketchUpNotepad__AppCore__Main__.rb`: ONE load manifest (`NA_LOAD_MANIFEST`) of every Ruby file in order; a
  file not built is skipped, a file that fails is logged and skipped (`rescue ScriptError, StandardError`). Keeps
  the `NotepadPlugin` shim.
- `..AppCore__DialogManager__.rb`: builds the window from `Na__SketchUpNotepad__UiLayout__.html` with `set_file`
  (a new window per open, only once the old one is closed); the page calls `Na__Notepad__Core__Ready` when every
  file has loaded, and Ruby answers with the note, then calls each system's `on_dialog_ready(dialog)`. Systems
  register through `register_callbacks(dialog)`, each in its own rescue. `Na__Dialog__CallJs` is the one road from
  Ruby to the page (`JSON.generate`, the target cleaned to identifier characters); `Na__Dialog__AddCallback` parses
  the payload and holds the one broad rescue at the callback boundary.
- `..AppCore__ModelNotes__.rb`: reads and writes the note (UTF-8, scrubbed; a save needs a text String, so a
  broken payload can never empty a note), the model tokens (identity or guid),
  an AppObserver (new, open, activate and, on 2027, close; work is scheduled, never done inside the notice) and a
  ModelObserver per model whose `onPreSaveModel` re-asserts the held text.
- `..AppData__Constants__.rb`: the version, names, model keys and every folder path, resolved from the file itself
  (no user names or drive letters), each guarded so Reload Plugin Data prints no warning.
- The page: `Editor__Bridge__.js` (calls to Ruby with retries, the footer status, and Boot, which loads every
  system's CSS and JS from the manifest in the HTML, in order, skipping missing files quietly), `Editor__Tabs__.js`,
  `Editor__Main__.js` (the editor API) and `Style__Main__.css`. A repaint waits for the next frame, or 120 ms at
  most, because frames stop while the window is covered. Inserts (a pasted picture, a camera capture) go to the
  live caret while the note has focus, and to the last caret once a button has taken focus.
- `Plugins\.gitignore`: the image cache and the baked PDFs are never committed.

### Checked
- **Offline, the whole page** with every system's real files and stubs, in headless Edge with an error collector
  loaded first: 20 of 20 on each tab. Nothing failed to load, no console errors; capitals bold with spelling
  underlines on the same page; Capture Camera and Copy Object for Agents beside Save Notes; a real PNG paste became
  a token at the caret, shown in View & Share as Image-02 after the sample's Image-01, and listed in the Images tab.
- **Offline, the page** in headless Edge on the stub bridge (`node 96__DevTests\Na__SketchUpNotepad__DevTests__Core__.js`):
  37 of 37, five runs in a row. A copy with the caps rule at one letter and the text box's padding changed fails
  exactly those checks.
- **Offline, the Ruby** on the skill's SketchUp doubles (`96__DevTests\Na__SketchUpNotepad__DevTests__Core__Suite__.rb.test`):
  65 of 65. A copy with 1.0.0's named, always-on save, no close re-assert and no payload guard fails 8.
- Every script Ruby sends to the page runs: a hostile note (line separators, a closing script tag, quotes,
  backticks) arrives intact, and nothing injected runs.
- `su_ruby.py syntax` (Ruby 3.2.2) and `su_lint.py` clean; `node --check` on every file.
- **Not yet tested inside SketchUp** (Adam's final test): the dialog itself, Plugins > `Na__SketchUpNotepad`, the
  shortcut, the undo stack after typing and after Ctrl+Z, a 2027 tab switch with unsaved text, and the 2026 build.
