# Na Noble3d Modelling Tools - Development Log
# =============================================================================

## Version History

## Na Noble3d Modelling Tools | Version 0.9.57 - 11-Dec-2026 - Image Viewer: Snip and Share (Capture New Markup Shortcut, Capture New Button, Capture Animation)

- **What Adam asked for.** *"there is no clear 'Capture New Markup' button so add (with the new dividers) [Snapshot to Notepad] [Send to Notepad] | Capture New | [Delete] [Reveal] [Copy Path]"* and *"This hotkey handing will need to be added"* (11-Dec-2026). One key press in SketchUp takes a new capture to mark up.
- **Capture New** (bottom bar): between two dividers (the toolbar's own divider) in both galleries, icon-led, the same capture as the Capture tile. A divider hides when its side of the bar has nothing showing.
  - Photos: Snapshot to Notepad, Send to Notepad | Capture New | Save Image, Reveal, Copy Path.
  - Captures: Snapshot to Notepad, Send to Notepad (the capture's) | Capture New | Delete, Reveal, Copy Path.
  - **Narrow windows:** the bar's long words now need it about 661 px wide, so the short words (Snapshot, Send Photo, Capture) show up to 820 px wide and again from 861 to 900 px, where the thumbnail strip widens to 224 px (before: up to 680 px). Below 680 px the bar's spacing tightens. The bar never scrolls sideways from 620 to 1200 px.
- **The command Image Viewer: Capture New Markup** (Extensions > Na__Noble3dModellingTools; registry id `image_viewer_capture_new_markup`, router to `Na__ImageCarousel__CaptureNewMarkup`). Bind a key to it in Window > Preferences > Shortcuts. No key is set for it: Adam picks one.
  - Viewer open: captures at once and brings the viewer forward (`bring_to_front` also restores a minimised one).
  - Viewer hidden: shown again, then the same.
  - Viewer closed: opens it and holds ONE capture, taken when the page reports ready; another press while it opens adds none. Closing the viewer or Reload Plugin Data drops a held capture.
- **One funnel:** the tile, Capture New and the command all end in `Na__ImageCarousel__CaptureDialog__Capture`.
- **The capture animation's seams** (its files are the MANAGER's, below): the funnel arms it before the picture is written, launches it after the store answers and before the page shows the capture, and aborts it on a failure. Every call is guarded, so a capture never fails because of it. Its page script is inlined after the capture gallery's (`{{CAPTURE_FLIGHT_SCRIPT}}`), `capture_flight_stage` passes the page's report on, and closing the viewer and Reload Plugin Data reset it.
- **Files.** `CaptureDialog__.rb` (the funnel, `na_flight`), `DialogManager__.rb` (`Na__ImageCarousel__DialogManager__CaptureNewMarkup`, the held capture, `capture_flight_stage`, the script holder), `Run__.rb`, `Loader__.rb` (requires CaptureFlight), `UiLayout__.html`, `Styles__.css`, `CaptureGallery__.js`; `02__Plugin__CoreAppData/03__PublicAPI/...CommandRouter__.rb` and `...UiCommandRegistry__.json` (the command and its hotkey binding entry); tests: new `capture_new.ui.test.js` and `capture_new_markup.rb.test`, and `perspective_ui_harness.js` inlines the animation's script.
- **Validation.**
  - New `capture_new.ui.test.js` 86 of 86: the order between the dividers in Photos, an empty Captures and Captures; the click reaches `capture_viewport` once while busy; the new capture opens with the pen; a failure shows on the bar; dividers never dangle or touch; no sideways scroll at 16 widths from 620 to 1200 px in both galleries. Planted faults failed it: no click wiring 1, a broken divider rule 3, the divider sync not called 2, the old 680 px breakpoint 13.
  - New `capture_new_markup.rb.test` 35 of 35 (doubles): Arm, store, Launch before the list, Abort on a failure; a raising or missing animation never stops a capture; the command closed (one capture held, never two), open, minimised, hidden, after a close and after Reload Plugin Data; `capture_flight_stage`; the registry and router entries. Planted faults failed it: Launch after the list 1, the held capture never cleared 3, a narrow guard 3, a second press reopening 10.
  - Every suite in the module, with the animation's script inlined: toolbar 208 (it caught the overflow at 861 px first), capture_gallery 59, card_menu 55, notepad_link 30, thumbs_fold 15, markup 122, markup_annotation 93, markup_looks 42, markup_registry 31, count 121, measure edit 55, options 51, persist 21, perspective 31, guides 37, protractor 32, tool state 20, vector 69, vector bake 50, count unit 28, guides unit 15, solver 79; Ruby: capture_dialog 94, capture_flight 120, capture_store 107, dimension persistence 45, dimensioned save 19, markup persistence 132, photo info 76, tool state 53, vector persistence 75. All pass.
  - `su_ruby.py syntax` 5 of 5 (Ruby 3.2.2; 2027's Ruby does not boot embedded), `su_lint.py` 0 errors, 0 warnings; `node --check` clean; the registry JSON parses.
  - Not yet tested inside SketchUp: restart SketchUp (a new menu command appears only after a restart), then the checklist in the hand-back.
- **The capture animation (Capture Flight).** Adam: *"shows like a Snapshot to indicate 'Hey viewport image captured' and then fires it off to the window / screen etc that has the image viewer open"* (11-Dec-2026). Three painters, one clock, one path:
  - **In the viewport** (a `Sketchup::Overlay`, `draw2d`): blue corner brackets, a white flash, the captured picture shrinking to a card with a white band, a trail as it leaves.
  - **Across the desktop** (Windows): the same card as a small click-through, always-on-top window made with Fiddle, flown from the viewport to the middle of the viewer's canvas on any monitor, never taking the focus. Not Windows, or the viewer cannot be found: the overlay flies the card off to the Right alone.
  - **In the viewer** (the page): the canvas is veiled with a dashed landing pad the card's size, which opens into the new capture as the card arrives. A veil never landed clears itself.
  - A capture never waits on, or fails because of, the animation: every call is guarded and three faults switch it off for the session.
  - **Settings:** `CaptureFlight__Config__.json` (on or off, the native card, the page landing, each time in seconds, the card's width, the colours).
- **Instant capture.** Adam, testing on Topham: *"the animation looks fucking amazing, however there is a good 5 second delay from seeing the blue corner lines to the animation starting"* (11-Dec-2026). Measured on a copy of Topham: `View#write_image` renders the model again off screen, 17 to 19 s there (5 s even at quarter size), where the viewport repaints in 0.08 s.
  - The capture is now the viewport's own pixels as they are on screen (Windows' `PrintWindow` of the viewport window alone, so nothing lying over SketchUp is in it): 0.06 s to take, 0.21 s to save and keep. Taken BEFORE the brackets are drawn.
  - `CaptureStore__Config__.json`, `Settings__Source`: `screen` (the default) or `render` (the old antialiased `write_image`). `write_image` is still used when the pixels cannot be taken.
  - What is on screen is what is captured: a tool's drawing or another overlay in the viewport is in the picture, which `write_image` left out. A second capture pressed while the first is still flying clears the first from the viewport before its pixels are taken.
  - Learned: the viewport gives its pixels only to a 32-bit bitmap (24-bit comes back blank); `ImageRep#set_data` skews padded rows whatever `row_padding` says, so it is given bare rows; a window on another Windows virtual desktop still says it is visible (it is "cloaked"), so the card is not flown from or to one.
  - **Files (new):** `CaptureFlight__.rb`, `CaptureFlightTimeline__.rb`, `CaptureFlightNative__.rb`, `CaptureFlightArrival__.js`, `CaptureFlight__Config__.json`. Changed: `CaptureStore__.rb` (`ScreenPixels`, `Capture(pixels:)`, the source setting), the funnel in `CaptureDialog__.rb`.
  - **Validation.** `capture_flight.rb.test` 129 of 129 (doubles); `capture_flight.ui.test.js` 29 of 29 (headless Chrome, with the system set to reduce motion); `capture_flight_faults.py` 24 planted faults, all caught; `capture_flight_render.py` draws every frame to a contact sheet with no SketchUp. Live in scratch windows through the MCP: the overlay at 40 to 55 frames a second, the card crossing monitors, the full relay through the real viewer and the Capture New Markup command (landed, 0 faults), and the instant capture on a copy of Topham (right way up, right colours).
  - Last live run, a fresh scratch window in sight, through the Capture New Markup command with the real viewer: the whole press 0.41 s, source screen, landed, 0 faults. A second press while the first card was still flying gave a picture byte for byte the same as the clean one (no brackets, flash or card in it), right way up, right colours.
  - Not yet tested inside Adam's SketchUp: the instant capture with the hotkey on his own live model (the 0.06 s was measured on a copy of Topham in a background window); the landing in the viewer seen together with the card (each was seen on its own).

## Na Noble3d Modelling Tools | Version 0.9.56 - 11-Dec-2026 - Image Viewer: Viewport Capture and Markup, IdeaSpace Pens and Annotation, Polygons, Card Menu

- **What Adam asked for.** *"Add a new button for Capture Viewport & Markup ... It should use an identical cache system to the notepad ... this creates a second galllery ... then when ready that image can be baked and passed to the notepad whilst still remaining editable in the image viewer unless delete"*; *"research IdeaSPACE and its pen system and its annotation system and its highlihter pen system ... port those to the markup system ... and to add the annotation tool"*; *"the vector drawing system too so i can quickly draw filled transparent polygons ... 25% opaciity fill primary color polygon"* (11-Dec-2026). Then, testing live: *"Remove this context menu and replace with duplicate, copy, delete etc options"*, *"Fetch in notpad should always fetch with markups if any"* and *"Add a current view to markup ... cropped and passed as a image to the new markup tab"*. Built by a MANAGER, four WORKERs and a VALIDATOR; the team contract, board and every WORKER's notes and checklist are in `10__PluginModules/14__SourceCode__ImageCarousel/95__DevReports/`. The Capture New button, its hotkey, the capture animation and the instant capture from the viewport's own pixels are 0.9.57, above.
- **Viewport captures** (Capture tile): the SketchUp view becomes a picture in a second gallery, **Captures**, beside **Photos** on the left bar; a new capture opens in Markup with the pen. The store mirrors the Notepad's: the picture's bytes in the model (one dictionary per capture, SHA-256), a cache in `90__AppCache__TempFilesCache/01__AppCache__ViewportCaptures/CAP_<8 hex>__ViewportCapture__.png` rebuilt byte for byte from the model, files unused for 30 days cleared. Captures are numbered "Viewport Capture NN", never reused. Every tool treats a capture as an image: its marks are keyed `capture:cap_<8 hex>` in every store.
- **Delete** (bottom bar and card menu) is one undo step through every store's `Forget`, which lets a failed write raise so the delete aborts whole; Undo brings the capture and every mark back (a model observer only schedules the gallery's refresh). Marks sent for a capture being deleted are dropped (`na_capture_gone?`).
- **Into the Notepad with the marks:** one bake of the whole image at its own size with every overlay (marks, polygons, annotations, dimensions, counts) feeds Send to Notepad, the Notepad's Fetch (`Na__ImageViewer__RequestFetch`, called first by Notepad 1.0.7), Copy Image and Save As. Marked: "Marked Up: <name>", `<stem>__MarkedUp__.png`. A photo with no marks goes as its file; a capture always goes baked so it keeps its caption. `Na__ImageViewer__CurrentImage` and `RequestSnapshot` are unchanged. The Core's new `getExportImage()` gives the Snapshot an untainted copy, so the highlighter blends as on screen.
- **Card menu** (right-click): captures get Duplicate (the next number, the same picture and every mark, one undo step, through each store's `Copy`), Copy Image (through the Notepad's clipboard runner), Rename, Send to Notepad, Save As and Delete; photos get Copy Image, Send to Notepad, Reveal, Copy Path and Clip View to Captures. The browser's own menu is gone except in text fields; Ctrl+Shift+right-click still shows it for DevTools.
- **Clip** (Photos bottom bar, beside Capture New): the visible part of a zoomed photo, at the photo's own pixels, turned and with its marks baked, longest side at most 4096 px, becomes a new capture captioned "Clip NN: <photo name>" in one undo step; the viewer switches to Captures, selects it and opens Markup on the pen. Also "Clip View to Captures" in a photo card's menu. Photos only. Its icon (`Icon__ImageViewer__ClipView__.svg`, the capture viewfinder with a crop mark) sits on the button and the menu row; the Photos bar uses its short words up to 960 px and drops the bar icons at 650 px and below, never scrolling sideways from 620 to 1200 px.
- **Markup, ported from IdeaSpace:** the pen's Digital, Technical and Sketchy types with IdeaSpace's smoothing and five weights; the chisel highlighter (frayed ends, tints under the ink, Shift for a straight band); IdeaSpace's two colour rows and its sample tile; the **Annotation** tool on A (IdeaSpace's leader: words typed at once, double-click to edit, drag the words or the point, one undo step each; red-orange, thin dashed, circle end); the eraser fades a whole mark and takes it on let go (Esc keeps it). Marks save as schema 2; schema 1 still reads. Pen pressure is left out.
- **Keys** (Adam, 11-Dec-2026: *"Annotation should be A Key and m should open markup mode and the pen , holding shift plus drawing should create straight lines"*): P, H, A and E choose pen, highlighter, annotation and eraser; T stays the Perspective tool's. M opens Markup on the pen from anywhere in the viewer, closing another tool first, never while typing or with Ctrl, Alt or Meta. Shift draws the pen dead straight in all three types (one mark, one undo step, saved as two points). Pill tools may not take A, M or T.
- **Polygons** (G, in the markup pill, its own `VectorTool__.js` and `VectorPersistence__.rb`): click the corners, close on the first corner, Enter or a double-click; Red-orange, Yellow, Blue or Green at 10, 25 (default), 50 or 75% fill with a solid edge; select to recolour or delete; Backspace and Esc while drawing; undo and redo; baked into every export; a photo with only polygons shows the marked dot.
- **Pill API** (`Na__ImageViewer__Markup.registerTool`, `syncMarkers`, optional `hasMarks(key)`): any tool can sit in the markup pill and light the marked dot.
- **Icons:** Capture Viewport, Gallery Photos, Gallery Captures and Send to Notepad, 1024 house style.
- **Fixed on the way:** `ToolStatePersistence.rb` line 105 called `Na__ImageCarousel__ToolStatePersistence__HasPending` bare, a constant lookup, so `Flush(nil)` with work held raised NameError (there since before 0.9.55; found by a whole-module `su_lint`). "The pen is solid" check (failing since 0.9.55) now reads the line's straight run.
- **Validation.** Final sweep (A, 14:16 to 14:33; VALIDATOR, to 14:50): 35 suites, 2,291 checks, 0 failed (22 page, 3 unit, 10 Ruby); planted faults 243 of 243 caught (capture and menu 141, markup 64, polygons 38); the Notepad's ImageLink suite 78/0; 16 of 16 Ruby files compile on the Ruby of SketchUp 2025 and 2026 (3.2); `su_lint` 0 errors, 0 warnings; `node --check` clean. The page harness now stubs the clipboard for every suite: before 12:25 the card menu and capture suites pressed Copy Path for real and may have put a temp photo path on Adam's clipboard (VALIDATOR FAIL V5, closed). Ruby 3.4 (2027) syntax cannot be checked offline (VALIDATOR V2, for Adam).
  - Not yet tried in SketchUp beyond Adam's own live use during the build: the WORKERs' checklists (capture and card menu; markup and annotation; polygons) are merged in `95__DevReports/Na__Noble3dModellingTools__ImageCarousel__AdamTestChecklist__.md`.

## Na Noble3d Modelling Tools | Version 0.9.55 - 11-Dec-2026 - Image Viewer: Send to Notepad and Snapshot to Notepad; Agent Outliner 0.1.20

- **What Adam asked for.** *"image viewer -> notebook / notebook <- Fetches from current image visible ... treat it the same way as a pasted image"*, then *"a pass snapshot to note book feature to takes the current zoom level and any markup elements / dims / anyt otherlays from the image viewer, bakes a image and passes that to the notebook ... label the image chip as a Marked Up image"* (11-Dec-2026). The Notepad's half is SketchUp Notepad 1.0.5 (its own devlog).
- **Send to Notepad** (bottom bar): the photo file goes into the SketchUp Notepad at its cursor, through the Notepad's paste pipeline (`Na__ImageLink__InsertFile`).
- **Snapshot to Notepad** (bottom bar): the view as it is on screen (zoom, pan, rotation) with every overlay baked in (marks, dimensions, angles, counts, guides; never the snap marker), cropped to the photo and its marks, as a PNG.
  - **Marked or not:** the overlays draw alone onto a clear canvas first; any pixel drawn means marked. Marked: caption "Marked Up: <photo> at <zoom>%", name `<photo>__MarkedUp__.png`, and the Notepad's card reads "Marked Up Image NN". Not marked: no caption, `<photo>__Snapshot__.png`, a plain Image card.
  - **Tainted canvas:** a photo loaded by path cannot be exported from the canvas; the view is baked again from the photo's bytes (`read_image_data`, as Save Image), cached per photo. Save Image still gets its own answers (the handler is chained).
  - **Pieces:** the PNG goes to Ruby in 1,000,000-character pieces (`notepad_snapshot_part`), joined in any order, dropped after two minutes, refused over 60 MB, then `Na__ImageLink__InsertBytes`.
- **For the Notepad's Fetch buttons:** the page reports the photo it shows (`current_image`); `Na__ImageViewer__CurrentImage` returns it (nil when the viewer is closed or hidden, or the file has gone) and `Na__ImageViewer__RequestSnapshot` asks the page to bake and send.
- **Narrow windows:** below 680 px the two buttons read Snapshot and Send Photo, so the bar never scrolls sideways.
- **Files.** New `NotepadLink__.js` (`{{NOTEPAD_LINK_SCRIPT}}` in DialogManager and the test harness); `UiBridge__.js` (`renderView`, `Na__ImageViewer__ReportCurrent`); `DialogManager__.rb` (callbacks `current_image`, `send_to_notepad`, `notepad_snapshot_part`; `Na__ImageViewer__CurrentImage`, `Na__ImageViewer__RequestSnapshot`); `UiLayout__.html`; `Styles__.css`; new `tests/notepad_link.ui.test.js`.
- **Agent Outliner 0.1.20:** Copy for Agent no longer carries the thread lines or the inbox and reply footer; agents talk with Adam on IdeaSpace. Full entry in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Validation.**
  - `node tests/notepad_link.ui.test.js <playwright> <chrome.exe>` 30 of 30: both buttons and their short words; Send asks Ruby with the path; a plain snapshot cropped to the photo; zoomed, the picture is the view; a pen stroke gives Marked Up, its caption and its colour where it is on screen; a big picture in pieces in order; the tainted route on an uncached photo, then reuse; Save Image unaffected; Ruby's answer on the buttons; Ruby's request bakes; no page errors. A planted fault (never marked) failed 4.
  - The Notepad's ImageLink suite (66 of 66) loads this DialogManager and runs Send, the snapshot pieces, the request and the assembled page.
  - Toolbar 208 (it caught the narrow-window overflow first), count 121, measure edit 55, measure options 51, measure persist 21, perspective 31, guides 37, protractor 32, thumbs 15, tool state 20, solver 79, guides unit 15, count unit 28; Ruby: dimension persistence 38, dimensioned save 19, markup persistence 88, photo info 65, tool state 44.
  - **Markup 112 of 113:** "the pen is solid" reads [58,71,84] where it wants under 70. It fails the same on the committed code, so it was there before this change (likely this Edge build's anti-aliasing at that pixel); left as it was.
  - Not yet tried in SketchUp: restart SketchUp (new Ruby in both plugins), then the Notepad checklist section 6.

## Na Noble3d Modelling Tools | Version 0.9.54 - 10-Dec-2026 - Component Editor Tools: Send to Notepad, and Back to the Gallery

- Component Editor Tools 0.6.13. The full entry and checklist are in `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`.
- **Send to Notepad** on the Gallery's and the Index's right-click menus puts a library part in the SketchUp Notepad (1.0.3) as one card, with a JSON block agents use to read and place it in one call each.
- **Back to the Gallery:** a click on that card opens the Gallery on the part, ringed; a window still opening asks for it once loaded.
- New module folder `13__AssetLink`; its round-trip test (67 of 67) runs the real Notepad module, and the page check passes 19 of 19.

## Na Noble3d Modelling Tools | Version 0.9.53 - 10-Dec-2026 - Component Editor Tools: Gallery Landing Page, Nested Filters, 2D Hidden by Default and SVG Icons

- Component Editor Tools 0.6.12. The full entry and checklist are in `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`.
- **Landing page.** All Components, then Building Parts, Fixtures by Room, Furniture by Room and Vale Garden Houses: one illustrated card per type, with counts.
- **Filters.** The ValeVision funnel toggle and its motion open nested one-click lists of categories, types and library folders, with counts and chips, in place of the three dropdowns.
- **2D hidden by default** every time the dialog opens (231 of 771 on the current cache), shown again by the 2D switch.
- **Icons.** 48 house line icons on every button in every tab; the tabs are icon-led. Icon and card folders kept short: the dialog's browser cannot open a path of 260 characters or more.
- **Validation.** Driven offline in headless Edge on the real library cache; VALIDATOR gates V1 to V6 PASS; Ruby syntax and lint clean. Not yet tested inside SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.52 - 01-Dec-2026 - Pattern Texture Baker: Reversible Rasterise / Vectorise (Bake / Unbake) for MAT000E Bespoke Pattern Textures

- Pattern Texture Baker 0.1.0 (`10__PluginModules/37__SourceCode__PatternTextureBaker/`). Full entry in `10__PluginModules/37__SourceCode__PatternTextureBaker/Na__Noble3dModellingTools__PatternTextureBaker__DEVLOG__.md`.
- **Reversible Bake / Unbake / Rebake (`NPB0001`..):** converts heavy 3D vector surface patterns (Rosemary plain tiles, slate, patio, brickwork, stonework, and Dark Grey offset bands) into crisp anti-aliased 24-bit RGB `MAT000E__BakedPattern__NPB####__Fnn` textures corner-locked onto existing coplanar `Sketchup::Face`s (`0` added faces, manifold status preserved, exported automatically in GLB Builder whitecard, indexed, and full modes). Archives the complete 3D vector group/instance/edge/tag/material hierarchy in compressed 16k-char `AttributeDictionary` chunks (`Na__PatternBake__NPB####`) so any slope can be unbaked back to live vectors or rebaked at new `mm_per_px`, `max_texture_px`, `line_width_px`, `contrast`, or `keep_offset_bands_vector` settings in one undo step.
- **UI & Shortcut:** available on **Geometry Tools > Surface Pattern Tools**, **Material Utils > Vector Pattern Baking** (plus Quick Bake / Quick Unbake shortcut commands), and via the new **Bake / Unbake...** button inside **Face Pattern Generator**. Shared engine seam also powers `pattern_texture_bake` in Na SketchUp MCP 1.0.50.
- **Validation.** Offline unit suite (`pattern_texture_baker_unit.rb.test`), `su_ruby.py syntax`, `su_lint.py`, and `node --check` all clean. Not yet tested inside SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.51 - 01-Dec-2026 - Component Editor Tools: Two-Way ValeVision Detail Library Export and SketchUp Reconstruction

- Component Editor Tools 0.6.10. Full entry in `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`.
- **Two-way Object Library 2.1 parity (`Na__McpDetailLibrary`):** exports SketchUp Components, Products, and nested Assemblies (with `ROT###` hinge joints and co-located `.skp` masters) in columnified house JSON, and reconstructs Detail Library records back into SketchUp definitions, DataLib `MAT`/`MTE` materials, styled edges, and nested assembly trees in a single undo step.
- **Validation.** Offline round-trip unit suite (`detail_library_unit.rb.test`), `mcp_operations_unit.rb.test`, `su_ruby.py syntax`, and `su_lint.py` all clean. Not yet tested inside SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.50 - 30-Nov-2026 - Component Editor Tools: Insert Loads Library Files Saved by SketchUp 2027

- Component Editor Tools 0.6.9. The full entry and checklist are in `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`.
- **The problem.** In SketchUp 2026, Insert refused the bath 17_4033 with "Model is of a newer model version": the file was saved by 27.0.267, and Insert loaded without `allow_newer`. 31 library files are like it.
- **The fix.** Both Insert loads go through the Gallery read's own loader, which loads a newer file with `allow_newer: true`, and the status line says which SketchUp saved it. Editing such a file's library data from 2026 is still refused.
- **Validation.** 95 of 95 placement checks, 16 of them new; the committed code fails 11 of them. Not yet tested inside SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.49 - 13-Nov-2026 - Ortho Tab: Point Cloud Ortho Plane From the Clip Box

- To Scale Ortho Texture Maker 3.1.1. The full entry and checklist are in `10__PluginModules/34__SourceCode__ToScaleOrthoTextureMaker/Na__Noble3dModellingTools__ToScaleOrthoTextureMaker__DEVLOG__.md`.
- **Square To: The clip box (its front face).** The active cloud's clip box in the Point Cloud Viewer, level or turned (viewer 0.14.8): the picture is square to its front face, as wide and high as the box, its depth the slab (the slab fields grey out). Turn the box to a wall with the viewer's Turn to Two Points, then Make Plane gives that wall's elevation. Na SketchUp MCP 1.0.35's `point_cloud_ortho_plane view: clip` uses the same code.
- **Validation.** The core's suite 21 of 21 (two new); 12 of 12 Ruby files compile; lint clean; `node --check`. Not yet tested inside SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.48 - 13-Nov-2026 - Ortho Tab: Point Cloud Ortho Plane (Button and Shared Core)

- To Scale Ortho Texture Maker 3.1.0. The full entry and checklist are in `10__PluginModules/34__SourceCode__ToScaleOrthoTextureMaker/Na__Noble3dModellingTools__ToScaleOrthoTextureMaker__DEVLOG__.md`.
- **A Point Cloud Ortho Plane section on the Ortho tab** (Misc Utils > Ortho Reference Planes): square to the current parallel view, a face (click it) or a wall (click two ends, then your side); the slab behind and in front, resolution, background (white), placement (in front of the geometry, or on the face) and offset, fill dots, a name; **Make Plane**. It greys out, saying why, without Na Point Cloud Viewer 0.14.7.
- **One build path.** The capture and the plane live once, in the new `..._PointCloudOrtho__.rb`; Na SketchUp MCP 1.0.34's `point_cloud_ortho_plane` calls the same code. One undo step, "Point Cloud Ortho Plane".
- **Validation.** The core's suite 19 of 19 (`tests/point_cloud_ortho_unit.rb.test`); live in a copy of Kann 64562, the MCP tool's planes pixel-identical to the hand-made ones and the button's view mode making a plane and refusing an oversized picture with the resolution that would fit. The face and wall clicks and the dialog's look not yet seen in SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.47 - 12-Nov-2026 - Agent Outliner 0.1.15 to 0.1.18: Follow, Red Selection, Colours, Quick Name Panel, Icons, Tree by Tag, a Show or Hide Key, Group by Category

- Agent Outliner 0.1.15, 0.1.16 and 0.1.17. The full entries and checklists are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **0.1.15:** Follow the SketchUp selection (a switch, on by default), red selected rows, a Colours switch, Quick Name in a left pop-out panel, 25 icons.
- **0.1.16:** Tree by Tag: tag folders, tags, each tag a card in its colour holding its objects as trees (ran live on Corrett 1.0.1).
- **0.1.17, in this plugin:** a new command, **Show or Hide Agent Outliner** (`toggle_agent_outliner` in the registry's `commands` and `hotkey_bindings`, `quick_launch: false`; routed in the CommandRouter). Bind it in Window > Preferences > Shortcuts. It appears after a SketchUp restart: the menu is registered once. Also `agent_outliner tag_tree` for agents (with Na SketchUp MCP 1.0.31).
- **0.1.18:** Group by Category: each naming category (Configure) a grey bar, each prefix a card in its own colour holding the objects named with it, in Configure's order; No Standard Name last. Tree by Tag and it share one engine. Agents read it with `agent_outliner category_tree` (Na SketchUp MCP 1.0.32).
- **Validation.** 327 of 327 offline Ruby checks, 42 page checks, 60 of 60 deliberate faults; 251 of 251 Ruby files compile. The Show or Hide key not yet pressed in SketchUp; Group by Category not yet seen on a real model.

## Na Noble3d Modelling Tools | Version 0.9.46 - 11-Nov-2026 - Agent Outliner 0.1.14: A Reasoning Effort on Each Message

- Agent Outliner 0.1.14. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **An effort picker beside Send** (Auto, Low, Medium, High, Extra High, Max). The effort travels on the message, in the agents' notice and in the inbox signal.
- **A dispatcher session applies it.** It sets each waking agent's effort with the Claude app's own tool (`set_session_effort`), because a session can't change its own effort. Send's line says whether a dispatcher is running.
- **Validation.** 278 of 278 offline checks; 29 of 29 deliberate faults; 13 of 13 checks of the watcher's exchange; the picker in a browser.

## Na Noble3d Modelling Tools | Version 0.9.45 - 11-Nov-2026 - Agent Outliner 0.1.13: Copy for Agent Copies Straight Away

- Agent Outliner 0.1.13. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Copy for Agent no longer opens a panel.** It copies the full text to the clipboard at once and says so in a toast.
- The panel's markup, styles and code are removed.
- **Validation.** Real clicks and keys on the dialog page in a browser. Not yet clicked inside SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.44 - 11-Nov-2026 - Agent Outliner 0.1.12: [ and ] Open and Close the Tree a Level at a Time

- Agent Outliner 0.1.12. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **The keys:** ] opens the next level of the tree, and [ closes the deepest open one. Shift does every level, like the Expand and Collapse buttons. In the grouped views they open and close the groups.
- **Where they work:** anywhere on the Outliner tab except a text field.
- **Validation.** Real key presses on the dialog page in a browser, fed a three-level model. Not yet pressed inside SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.43 - 11-Nov-2026 - Agent Outliner 0.1.11: Undo and Redo Credited Right; Dead Watches Let Go

- Agent Outliner 0.1.11. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Fixed:** an agent's undo or redo could be recorded as Adam's (for two minutes in the Assembly Studio testbed after a hot reload). The undo's own call stack now decides: it is read at the undo's notice and held for its events, and a held answer expires.
- **Fixed:** the change tracker kept watching component definitions erased later (an undone build, a rebuild): about 200 in the testbed, each one logging "Releasing an observer" when the model closed. They are now dropped after each full pass and skipped quietly on close.
- **Validation.** 267 of 267 offline checks, 25 of 25 deliberate faults caught. Proved live in the testbed window with the fault planted on purpose.

## Na Noble3d Modelling Tools | Version 0.9.42 - 11-Nov-2026 - Agent Outliner 0.1.10: Send Says Who Will See It

- Agent Outliner 0.1.10. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Send says who will see it:** the agent working here, the agents whose inbox watcher is running (named), or, in amber, nobody.
- The footer's "last call" no longer counts the bridge starting or a ping as an agent.
- **Validation.** 254 of 254 offline checks, 18 of 18 deliberate faults caught. Proved live in a throwaway SketchUp window with a watcher.

## Na Noble3d Modelling Tools | Version 0.9.41 - 11-Nov-2026 - Agent Outliner 0.1.9: Send Reaches the Agents Working Here

- Agent Outliner 0.1.9. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Send reaches the agents.** While anything waits for an agent, every Na SketchUp MCP (1.0.28) result carries a short notice of it, so the agent at work hears Adam on its next SketchUp call. It is cached, so it costs microseconds.
- Send's status line says so, or names the reload needed. An idle agent can wait on a watcher script (the inbox signal file).
- **Agents' pictures** sent back to the chat are kept in their own folder, `ChatFromAgents`.
- **Validation.** 249 of 249 offline checks, 16 of 16 deliberate faults caught. Proved live in a throwaway SketchUp window.

## Na Noble3d Modelling Tools | Version 0.9.40 - 11-Nov-2026 - Agent Outliner 0.1.8: Point at an Object for the Chat

- Agent Outliner 0.1.8. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Pick button** in the Chat composer: press it, click an object in SketchUp, and "NAME (id 12345)" goes in the message at the cursor. A pick tool highlights the deepest named object under the cursor; right-click steps out, Ctrl takes the part under the cursor, Shift+click picks several, Esc cancels.
- **Id chips:** "(id 12345)" in any message selects the object (double-click zooms).
- **Validation.** 220 of 220 offline checks, 4 of 4 deliberate faults caught; the composer driven in a browser preview. Not yet run in SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.39 - 11-Nov-2026 - Agent Outliner 0.1.7: Deleted Definitions Skipped by the Observer

- Agent Outliner 0.1.7. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Fixed:** a component definition added and erased in one operation (a rollback trial, a temporary copy) made the Outliner's
  observer log "onComponentAdded failed again ... reference to deleted ComponentDefinition" every time. It now skips it.
- **Validation.** 198 of 198 offline checks. Seen working in SketchUp 2027 on 11-Nov-2026: Element Assembly Studio window builds,
  undo and redo in the testbed window, with no Outliner errors. A window opened before the fix keeps logging the lines until
  Reload Plugin Data or a restart.

## Na Noble3d Modelling Tools | Version 0.9.38 - 11-Nov-2026 - Agent Outliner 0.1.6: The Chat Tab, With Pictures

- Agent Outliner 0.1.6. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Chat tab:** every conversation with agents on the model as a chat app: the Model Chat and every object thread, the agents who took part (by the name they sign with), bubbles, unread badge, filters and search.
- **Pictures:** paste (Ctrl+V), drop or choose; kept in `91__UserConfig__LocalOnly/ChatCache` on this PC; agents get each picture's path and can attach their own (Na SketchUp MCP 1.0.26).
- **Fixed:** new dialog actions answered "Unknown action" after Reload Plugin Data (a guarded route table); now replaced on every load.
- **Validation.** 197 of 197 offline checks; MCP suites pass; the tab driven in a browser preview with pasted, dropped and large pictures. Not yet seen in SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.37 - 11-Nov-2026 - Agent Outliner 0.1.5: The Tag Picker, Tags for Agents, Name Rename Fixed

- Agent Outliner 0.1.5. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Fixed:** double-clicking a Name opened nothing unless the row was already selected (the selecting click redrew the row, so the browser never fired its double-click). The Outliner now tells a double-click itself.
- **Tag picker:** type to find a tag (or make one) for every selected row; from the Tag cell, a Tag button, T, the row menu or the inspector. One undo step.
- **For agents** (Na SketchUp MCP 1.0.25): `agent_outliner tags` and `agent_outliner_edit tag`.
- **Validation.** 171 of 171 offline checks; MCP suites pass; the dialog driven with real mouse clicks in a browser preview. Not yet seen in SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.36 - 11-Nov-2026 - Agent Outliner 0.1.4: Rename in Place, Instance Name Column, Drawing Plane Names

- Agent Outliner 0.1.4. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **Fixed:** the Front faces picker sat on its own row with clipped text; it is now small and inline.
- **Rename:** a double-click anywhere in the Name cell renames (before, only on the text, and often it zoomed instead).
- **New column:** Instance Name beside Definition, edited in place by double-click or a click on the selected row.
- **New quick names:** REF__DrawingPlane__FrontElevation, __RightElevation, __LeftElevation, __RearElevation, __PlanView.
- **Validation.** 159 of 159 offline checks; the dialog driven in a browser preview with no console errors. Not yet seen in SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.35 - 11-Nov-2026 - Image Viewer: Measure Row Grouped; 2D Protractor

- **What Adam asked for.** Two more dividers to group the Measure row (marked on his screenshot: after Dimension, and between Count Points and Angle). Then a 2D protractor tool for angle measurements on drawings.
- **Grouping.** The Measure row is now: Back, then Reference and Dimension, | Count Spans and Count Points, | Angle and Protractor, | Select, Delete and Clear All, then the options.
- **Breakpoint.** The row with its names now needs about 960 px with the pins, so tiles drop their names below 980 px (was 860; tooltips stay). `toolbar.ui.test.js` reads the breakpoint from one constant and now also tries 980 and 981 px.
- **Protractor** (new `ProtractorTool__.js`, inlined after Measurement, `{{PROTRACTOR_SCRIPT}}` in DialogManager and the test harness). It reads the angle between two lines as drawn: plain 2D, no camera correction. The Angle tool is still the one for photos in perspective.
  - **Use.** P or the button. Click the corner, then a point on each line. It reads 0 to 180°, to 0.1°, with an arc and a magenta tag (`#c2185b`, distinct from the dimensions' red and the Angle tool's purple).
  - **Ortho, Shift and snapping.** Ortho (F8) or Shift holds an arm level or plumb from the corner, so a roof pitch is the corner, a level arm, then the roof line. Points snap to dimension ends, guides and count ticks. The middle button pans.
  - **Editing.** Esc steps back a point, then the selection, then leaves the tool. Clicking an arm selects; the corner or an arm's end drags with square grips (3 px threshold, one undo step; Esc puts a drag back). Delete removes.
  - **Clear All.** It clears protractors together with the dimensions in the one undo step (its tooltip says so).
  - **Kept in the model** through the Core as tool `protractor` (ToolStatePersistence: dictionary `…__Protractors`, step "Image Viewer: Protractor"). It is drawn on Save Image, with the selection colour left off.
  - **Icon.** `Icon__ImageViewer__Protractor__.svg`, a half-disc with a needle and arc, in the house line style.
- **Fixed in passing (Core).** One tool's refresh could hand the left button back to panning under another tool. The Measure tool's F8 refresh turned panning on while the Protractor held the canvas, so dragging a grip panned the photo with it and the point never moved. A tool holding the canvas (`claimTool`) now always keeps the left button; the middle button still pans. The tools that capture on the wrapper (Count, Markup, Angle) were never exposed to this.
- **Validation.**
  - `node tests/protractor.ui.test.js <playwright> <chrome.exe> [shots]` 32 of 32: the row's grouping; P; the hints; 40° and 135° read within 0.4; Ortho level and a 47.5° pitch; Shift plumb and 90°; Esc steps; middle pan while placing; select, corner drag, undo; Esc mid-drag; Delete and undo; snapping onto a dimension's end; Clear All with one undo; kept in the model and shown again in a fresh dialog.
  - Toolbar 208, the Ruby tool-state test with three tools, and every other suite pass.
  - Not yet tried in SketchUp: Reload Plugin Data or restart.

## Na Noble3d Modelling Tools | Version 0.9.34 - 11-Nov-2026 - Image Viewer: Ortho Guides

- **What Adam asked for.** In Ortho, draw dashed vertical and horizontal guide lines across the view (as he sketched over an elevation's wall), so a dimension's end can be lined up with the photo: x red, y green, 50% opaque and dashed so they do not hinder seeing the photo.
- **What it does.** While Ortho is in effect (F8 on, or Shift held with it off), a red level line and a green plumb line run the full width and height of the view through:
  - the end being placed;
  - the pointer, before the first point;
  - the end being dragged in Select.
  The colours are the Angle tool's red and green axes (`#d4291c`, `#178a3a`), dashed 7 on 6, at 50% opacity. The lines are drawn at whole device pixels on the pixel grid: a 1.25 px line straddling two rows anti-aliased to about 30%, not the half asked for, as the first test caught. They come and go with F8 and Shift at once, leave when the pointer leaves the photo, and are never on Save Image (they are drawn after the export cut-off).
- **Files.** `Measurement__.js`; checks added to `tests/measure_edit.ui.test.js`.
- **Validation.** `measure_edit.ui.test.js` 55 of 55 (+13). It checks:
  - no guides with Ortho off;
  - through the pointer before the first point;
  - crossing at the free end, level with the first point;
  - green and red each measured as a 50% blend over the photo (±14 per channel) against a screenshot without them;
  - dashed;
  - running the full height;
  - Shift brings them, releasing takes them away;
  - through a dragged end in Select, gone once dropped.
  Every other browser suite still passes. Not yet tried in SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.33 - 11-Nov-2026 - Image Viewer: Middle-Button Pan While Measuring; Reference First

- **What Adam asked for.** Pan with the middle mouse button while drawing dimensions, and put the Reference button first, on the left.
- **Pan.** Dimension, Reference and Select turn panning off so that left-clicks place points. The Core's pan now always takes the middle button whatever tool is on; a tool that turns panning off only takes the left. The middle press is `preventDefault`ed and `auxclick` is swallowed, so CEF does not start its autoscroll. A half-drawn dimension waits through the pan, its first point staying on the photo, and is finished where it was started. Count, Markup and Angle already panned with right or middle and are unchanged.
- **Reference first.** The Measure row is now Back, Reference, Dimension, Count Spans, Count Points, Angle, then Select, Delete, Clear All. You set the scale before you dimension.
- **Files.** `UiBridge__.js`, `UiLayout__.html`; checks added to `tests/measure_edit.ui.test.js`.
- **Validation.** `measure_edit.ui.test.js` 42 of 42 (+6): middle-drag pans by the drag exactly in Dimension with a point placed, in Reference and in Select, where it does not move the dimension under it; the dimension finishes where it was started; a left drag in Dimension still does not pan; Reference then Dimension in the row. Every other browser suite still passes. Not yet tried in SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.32 - 11-Nov-2026 - Image Viewer: Dimensions Edited After They Are Drawn

- **What Adam asked for.** Edit a dimension's points after it is made, with the Select tool, as the TrueVision Layout Editor does: "make dimensions more forgiving if they need updating".
- **Taken from the Layout Editor** (`SheetTools__Grips__`, `__HitResolution__`, `__PointerDrag__`; DEVLOG v2.59-2.60):
  - square end grips;
  - a 14 px grab reach (its `GrabRadiusPx`), and the selected dimension's ends are found first;
  - the other end stays put;
  - object snap while dragging, never onto itself;
  - Ortho and Shift;
  - the reading follows live;
  - a typed exact length;
  - a small drag threshold (3 px);
  - one undo step per edit.
- **Kept simpler or more forgiving here.**
  - No double-click to "open" the dimension: a photo dimension is two points, so the first press on an end grabs it, selected or not.
  - Esc mid-drag puts it back (the Layout Editor commits).
  - Ortho is held from the fixed end, which is what keeps a dimension level or plumb.
  - Dragging the line moves the whole dimension (Shift or Ortho keeps the move level or plumb).
  - Rounding applies to a dragged end, as when drawing.
- **Typed length.** With a dimension selected and a scale set, type digits (optionally `mm`, `cm` or `m`), then Enter. The end last grabbed moves along the line, and the hint shows what has been typed. The digits never reach Fit (0) or 100% (1), and `c` never reaches Count once a digit has been typed. Esc clears the typing. Backspace edits it, or deletes the dimension when nothing is typed.
- **The reference.** Dragging the reference line's end re-scales the photo and keeps its known length, so every other dimension reads in the new scale. Typing a length on the reference re-states its known length and re-scales. Both are one undo step, scale included.
- **Snapping.** Dimension ends are now a snap point (`registerSnap`, "Dimension end") for every tool: new dimensions, counts and Angle lines snap onto them too.
- **Cursors.** A crosshair over an end and a move cursor over a line. They are set by canvas class, because the other tools reset the inline cursor as the pointer moves.
- **Every edit** is handed to the model (`dimensions_save`), as in 0.9.30.
- **Files.** `Measurement__.js` (editing region, `EndFrom` shared by drawing and dragging, grip drawing), `Styles__.css`; new `tests/measure_edit.ui.test.js`.
- **Validation.**
  - `node tests/measure_edit.ui.test.js <playwright> <chrome.exe> [shots]` 36 of 36. It covers: an unselected dimension's end grabbed 10 px off and dragged; the other end fixed; one undo and redo; a 1.5 px press moving nothing; Esc putting a drag back; the line moving it all; Ortho; Shift; Rounding 50; snapping onto another dimension's end; a typed `1250` and `125cm`; Esc and Backspace; moving and typing the reference re-scaling, with undo; deselecting; the cursors; no page errors.
  - Every other suite still passes.
  - Not yet tried in SketchUp.

## Na Noble3d Modelling Tools | Version 0.9.31 - 11-Nov-2026 - Image Viewer: Counts and Angle Work Kept in the Model; Thumbnails Fold Away

- **What Adam asked for.** Keep the Count tool and the Angle tool's work in the model as dimensions now are. The thumbnail strip should fold away to save space (open by default), and its scrollbar should be less obvious when not in use.
- **Thumbnails.** A slim fold tab (14 px, a chevron) between the strip and the photo. It folds the strip away and the photo takes the room (the canvas resizes); click again to open. Open by default, remembered (`Na__ImageViewer__ThumbsFolded`, localStorage where allowed). The scrollbar is 6 px wide with no arrows. It shows soft grey only while the pointer is over the strip, or while it scrolls and for 0.9 s after. That is done with a class (`--inUse`), because Chromium does not repaint a custom scrollbar for a `:hover` on its box (found by screenshot with scrollbars switched on).
- **Counts and Angle work, how.** It goes through the Core, not separate code per tool. A tool registers `registerPersist(name, { serialise(key, conv), materialise(key, state, conv) })`, and the Core does the rest:
  - It sends a photo's state 350 ms after the picture settles, which also catches drags and the wheel. It sends at once before another photo or folder is shown, and never sends the same state twice.
  - It converts points to photo pixels from the top-left and back. Homogeneous vanishing points (x, y, w) move the same way.
  - It scales the state to a resized copy of the same shape and leaves any other shape in the model.
  - It does not send a photo's empty state over the model's copy before that copy has been shown.
- **Ruby.** New `ToolStatePersistence__.rb`, one store for listed tools with one dictionary each: `…__Counts` ("Image Viewer: Counts") and `…__AngleGuides` ("Image Viewer: Angle Guides"). Keys are the photo's path under the folder, as the marks use. Each entry is versioned JSON `{ schema, tool, name, w, h, state }`. The checks are generic: only plain JSON is accepted, depth at most 8, 10,000 items, strings up to 200 characters, 2 MB per photo. A null state removes the photo's key. It is written by the markup's timer and on close, one step per tool, and a failed tool keeps its state for the next try without stopping the other. The folder list carries it (`Na__ImageViewer__OnToolStateLoaded`). All of it is guarded, so it is never in the way of the folder, the marks or the dimensions.
- **Count.** `{ counts:[ { id, kind, a, b, n, vp } ] }`. The count being drawn is left out. Ids are kept and the id counter moves past them.
- **Angle.** `{ lines, meas, guides, lens }`, with points' precision scaled. The lens is kept only when it was set by hand. Restoring solves the photo again, at once when it is already showing.
- **Files.** New `ToolStatePersistence__.rb` (in the Loader), `DialogManager__.rb`, `UiBridge__.js`, `CountTool__.js`, `PerspectiveAngle__.js`, `UiLayout__.html`, `Styles__.css`. New suites: `tests/tool_state_persist.ui.test.js`, `tests/tool_state_persistence.rb.test`, `tests/thumbs_fold.ui.test.js`.
- **Validation.**
  - `tool_state_persist.ui.test.js` 20 of 20: the calibration and the count reach Ruby; a change is sent before the next photo; a fresh dialog shows the same count spaced in the same solved perspective, ticks within 0.01 px; a quarter-size copy takes it scaled, a hand-set vanishing point included; nothing is echoed; deleting the last count sends an empty state.
  - Then `python tests/run_ruby_checks.py tests/tool_state_persistence.rb.test` 44 of 44: the real payloads are written exactly, one step per tool; refusals; removal; one tool failing; the timer, close and folder push.
  - `thumbs_fold.ui.test.js` 15 of 15.
  - Not yet tried in SketchUp: Reload Plugin Data (new Ruby file) or restart.

## Na Noble3d Modelling Tools | Version 0.9.30 - 11-Nov-2026 - Image Viewer: Dimensions and the Reference Scale Are Kept in the Model

- **What Adam found.** Dimensions per image were not recalled when the Image Viewer was opened again. "Are they being serialised to the SketchUp model dictionary, like the image paths?"
- **Cause.** They never were. Only the folder (ModelPersistence) and Markup's strokes (MarkupPersistence) were kept in the model; dimensions and the reference scale lived only in the dialog's memory and went when it closed. Counts and Perspective Angle guides are still in memory only.
- **Now.** New `DimensionPersistence__.rb`, built like MarkupPersistence, in its own dictionary `Na__Noble3dModellingTools__ImageCarousel__Dimensions`: one key per photo (its path under the model's image folder, lower case, the key the marks use), one versioned JSON string `{ schema, name, w, h, dims:[[ax,ay,bx,by]...], scale:{ pxPerMm, unit, ref:[ax,ay,bx,by,mm] } }`, photo pixels from the top-left. Everything the dialog sends is checked and rounded; a photo with nothing left loses its key, and the dictionary goes when empty.
- **When it is written.** Measurement.js sends a photo's dimensions (`dimensions_save`) after every change: reference set, dimension added or deleted, Clear All, undo, redo; never the same twice. The markup's timer writes them a second after the last change, as the undo step "Image Viewer: Dimensions", and the dialog's close writes anything still held. They are in the .skp from the next save of the model.
- **When it comes back.** The folder's image list carries the model's dimensions (`Na__ImageViewer__OnDimensionsLoaded`), ahead of the list. A photo takes them when shown: the same size as they are, another size of the same shape scaled (scale too), any other shape left in the model. This session's dimensions win over the model's. Loading sends nothing back.
- **Robust.** A dimensions failure can never stop a folder loading or the marks being written (guarded, logged).
- **Files.** New `DimensionPersistence__.rb` (in the Loader before the DialogManager), `DialogManager__.rb`, `Measurement__.js`; new suites `tests/measure_persist.ui.test.js` and `tests/dimension_persistence.rb.test`; `markup_persistence.rb.test` loads the new file as the Loader does.
- **Validation.** `node tests/measure_persist.ui.test.js <playwright> <chrome.exe>` 21 of 21 (every change sent; a fresh dialog shows the same lines within 0.001 px, the same scale and readings, a quarter-size copy scaled; nothing echoed), then `python tests/run_ruby_checks.py tests/dimension_persistence.rb.test` 37 of 37 (the dialog's real payload written in one step and read back exactly, refusals, Clear All removes the key, one timer with the marks, close writes, the folder push). Markup persistence 87 (also without the new file loaded), measure options 51, toolbar 185, markup 113, count 121, guides 37, perspective 31, save 19, photo info 63. Not yet tried in SketchUp: Reload Plugin Data (a new Ruby file) or restart, then measure, close and reopen the viewer.

## Na Noble3d Modelling Tools | Version 0.9.29 - 11-Nov-2026 - Image Viewer: Save Image With Its Dimensions, Beside the Original

- **What Adam asked for.** Save a dimensioned version of the image in its own folder beside the original, named `{{ImageName}}__DimensionsAdded__.{{ImageExtension}}`.
- **Where.** A Save Image button in the status bar beside Reveal and Copy Path (file actions live there, and the Measure row was full: a tile there wrapped the bar to two lines at 861-900 px), and Ctrl+S.
- **What is saved.** The photo at its own size, unrotated, with everything drawn on it: dimensions and reference, counts, angles and markup. Half-drawn lines and the markup brush ring are left off. The Core draws it (`renderExport`): the view is swapped for the photo's own frame while the overlays draw, so no tool has export code of its own, and lines and labels are sized as they look at fit (`getRatio` = longest side / 1200). The view comes back exactly as it was.
- **Name and type.** JPG/JPEG (quality 0.92), PNG and WebP keep their type and the extension's own case (`A2Q-15263-3 b&w.JPG` gives `A2Q-15263-3 b&w__DimensionsAdded__.JPG`). GIF, BMP, TIFF and HEIC, which a browser cannot write, are saved as `.png`. A second save replaces the first; the hint says Saved or Replaced, or why not.
- **Tainted canvas.** A photo drawn straight from disk taints the canvas in a file page (headless Chromium does; SketchUp's dialog very likely does). The dialog then asks Ruby for the photo's bytes (`read_image_data`, a data URL) and draws again from those.
- **Ruby.** `save_dimensioned_image` (DialogManager) checks the photo exists and is an image, that the picture's type matches the name, writes only that derived name in the photo's folder (`File.binwrite`), and answers `Na__ImageViewer__OnImageSaved`. Base64 through `pack`/`unpack1('m')`, no `base64` gem. The new file is listed once the folder is loaded again.
- **Files.** `UiBridge__.js` (renderExport, isExporting), `Measurement__.js` (save flow, Ctrl+S), `MarkupTool__.js` (no brush ring on the saved picture), `DialogManager__.rb`, `UiLayout__.html`; new `tests/dimensioned_save.rb.test`.
- **Validation.** `measure_options.ui.test.js` 51 of 51 (the saved picture is 4032 x 3024, the dimensions are on it where they should be, the view unchanged, the taint fallback, Ctrl+S); then `python tests/run_ruby_checks.py tests/dimensioned_save.rb.test` 19 of 19 (writes the dialog's real payload, names, case, PNG fallback, refusals, replace). Toolbar 185, markup 113, count 121, photo info 63, all passing. Not yet tried in SketchUp: that is with Adam (reopen the Image Viewer, measure, Save Image).

## Na Noble3d Modelling Tools | Version 0.9.28 - 11-Nov-2026 - Image Viewer: Dimension Rounding, Ortho on F8, D for a New Dimension

- **What Adam asked for.** Once the reference is set, a rounding button in a new tool options section after its own divider, cycling 5, 10, 50, 100, 500 and 1000 mm snapping; Ortho on F8 as in AutoCAD, locked in the direction of the drag, as in the TrueVision Layout Editor; D for a new dimension; Shift held also ortho.
- **Tool options section.** A divider and a group at the end of the Measure row, shown only while a tool with options is on: Ortho with Dimension or Reference, Rounding with Dimension once the photo has a reference scale. Options set show with a light-blue fill and underline (`--toggled`), never `--active`, so the toolbar does not read a set option as a running tool (Esc still steps home).
- **Rounding.** Click cycles Off, 5, 10, 50, 100, 500, 1000 mm, Off; right-click steps back. The second point slides along the line so the length is a whole number of steps, at least one, in the preview and on the click, so the stored dimension is exact, not just its label. Below 860 px wide the step stays readable under the icon.
- **Ortho.** Ported from the Layout Editor (`32__System__OrthoMode`): Ortho XOR Shift, so Shift locks with Ortho off and frees with Ortho on; the free cursor picks the axis (|dx| >= |dy| goes level) and a snap gives only the coordinate along it; F8 ignores key repeat and re-aims the line at once, as does Shift with the pointer still. Level and plumb are the screen's, so they follow a rotated photo. The hint reads "Ortho on (F8)" and the rounding step; with no tool on F8 shows `<Ortho on>` / `<Ortho off>`.
- **D.** Starts Dimension (opening the Measure set); pressed mid-line it drops the half-drawn dimension and starts again.
- **Kept.** Ortho and the rounding step are stored in localStorage (`Na__ImageViewer__Measure__Ortho`, `Na__ImageViewer__Measure__RoundingMm`) where the dialog allows it; otherwise for the session.
- **Files.** `Measurement__.js`, `UiLayout__.html`, `Styles__.css`; new icons `Icon__ImageViewer__Ortho__.svg` and `Icon__ImageViewer__Rounding__.svg`; new suite `tests/measure_options.ui.test.js`.
- **Validation.** `node tests/measure_options.ui.test.js <playwright> <chrome.exe> [shots]`: 39 of 39 in headless Chromium (D, section visibility, the cycle, whole steps at 50/100/500, one step minimum, F8, the button, Shift both ways, Ortho with Rounding, a rotated photo, no page errors). Existing suites unchanged: toolbar 185, count 121, perspective guides 37, perspective 31, markup 113, all passing. Not yet tried in SketchUp itself: that is with Adam (reopen the Image Viewer).

## Na Noble3d Modelling Tools | Version 0.9.27 - 10-Nov-2026 - Agent Outliner Toolbar Button: a Second Way In

- **What Adam asked for.** "Add A SketchUp UI Icon as a second launch point to open our outliner".
- **What it is.** A second button on the 3D Modelling Tools toolbar, after the NA company icon, that opens the Agent Outliner. Tooltip "Open Agent Outliner"; status bar "Open the Agent Outliner".
- **The icon.** New: an outliner tree (a parent row and two child rows on a trunk) with a speech bubble top-right for the two way threads, where Cube carries its plus. Drawn in the Noble Drawing Tools family (stroke 34, round caps, dots r46, ink #172b3a); one SVG serves both icon sizes. `10__PluginModules/36__SourceCode__AgentOutliner/UiIcons__ToolbarIcons__AgentOutliner/Icon__Noble3dToolbar__AgentOutliner__.svg`; spec and QA in the vector skill's `01__ProductionFiles`.
- **Config-first.** Buttons after the main one now come from a new registry list, `toolbar_items` (`toolbar_item_id`, `command_id`, `toolbar_order`, optional `tooltip`, `icon_file` relative to the Modules folder). Each runs through `RunCommandById`, so its launches are counted under a new source, `toolbar`. A missing icon falls back to the NA company icon, and so does an SVG on a Mac before 2027.
- **Reloads.** SketchUp cannot take a button off a toolbar at run time, so the toolbar keeps the ids of the buttons on it in module variables that survive a reload. Reload Plugin Data appends new registry items and never adds one twice; a removed item stays until a restart.
- **The first reload counts.** The reload that brings this code in is still running the old `ReloadPluginData`, so a step added to that method would only run from the second reload. The sync therefore runs at the start of `na_reset_feature_dialogs_after_reload`, which the old method calls by name after the files have loaded: the button appears on the first Reload Plugin Data.
- **Files.** `ToolbarIconLoader` (rewritten), `ConfigLoader`, `ToolUsageTracker`, `ReloadManager`, `UiCommandRegistry` (the item and a schema note), `CoreAppLoaders__Main` (a comment).
- **Validation.** 247 of 247 Ruby files compile; lint 0 errors; 30 of 30 offline toolbar checks against SketchUp doubles, and 6 of 6 in a first-reload rehearsal (SketchUp started on the old files, then Reload Plugin Data); 10 of 10 deliberate faults caught. The icon lints clean (coverage 13.0%, smallest gap 34) and renders the same in a browser as in resvg (soft IoU 0.997). SketchUp has not drawn the button yet: that is with Adam (Reload Plugin Data, or a restart).

## Na Noble3d Modelling Tools | Version 0.9.26 - 10-Nov-2026 - Agent Outliner 0.1.1: Every Flag and Every Thread for Agents, and a History That Saves

- Agent Outliner 0.1.1. The full entry and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **For agents** (Na SketchUp MCP 1.0.23): `agent_outliner flags` (every flagged object by type, Do Not Touch and Reference included), `agent_outliner threads` (every thread, and whether it waits on an agent or on Adam) and `agent_outliner_edit strip` (the Strip button).
- **Fixed, found live:** no change history had ever been saved. Its file paths were 274 to 292 characters long, and SketchUp's Ruby cannot open 260 or more on Windows, so the New / Updated marks were lost at every restart. File names are now short.
- **Fixed:** a plain Reference, Do Not Touch or Done flag counted as waiting for an agent, against Configure's "waits for an agent" setting.
- **Validation.** 135 of 135 offline checks, 12 of 12 deliberate faults caught; the MCP actions proved in a throwaway SketchUp 2027 window and undone. The dialog itself has still not been opened in SketchUp: that is with Adam.

## Na Noble3d Modelling Tools | Version 0.9.25 - 10-Nov-2026 - Agent Outliner 0.1.0: an Outliner Built for Working With Claude

- New module `10__PluginModules/36__SourceCode__AgentOutliner` (own namespace `Na__AgentOutliner`, as Component Editor Tools keeps its own). The full entry, research table and checklist are in `10__PluginModules/36__SourceCode__AgentOutliner/Na__Noble3dModellingTools__AgentOutliner__DEVLOG__.md`.
- **What Adam asked for.** "build a new improved sketchup outline tailored for helping me working with Claude MCP Agents", with Outliner | Configure | Settings tabs, the hot reloader, quick standard names (CAD__FrontElevation ...: names, not tags), flags, a two way comment system, New / Recent / Updated marks with clear colour grading, columns organised by clicking them, and robust MCP handling.
- **What it is.** A table drawn only where it is on screen, with sortable, resizable, movable columns, a search language, quick filters and grouped views; Quick Name from shared standards; flags and threads on objects and on the model; change tracking that knows an agent's changes (the MCP plugin on the call stack) from Adam's, coloured violet and amber and fading over four bands; Copy for Agent.
- **For agents.** Na SketchUp MCP 1.0.22 adds `agent_outliner` and `agent_outliner_edit`, a thin seam into `06__McpOperations`.
- **Registration.** `ModuleLoaders` (require), `CommandRouter` (`open_agent_outliner`), `UiCommandRegistry` (command, Entity Utils button, shortcut), `ReloadManager` (the Agent Outliner reopens after a reload, its observers kept).
- **Validation.** 247 of 247 Ruby files compile; lint clean; 99 of 99 offline checks with 6 of 6 deliberate faults caught; the dialog driven in a browser against a stub bridge with no console errors. Nothing has been run inside SketchUp yet: that is with Adam.

## Na Noble3d Modelling Tools | Version 0.9.24 - 05-Nov-2026 - Component Editor Tools: Library Save `rename_in_model` Renames the Placed Copy

- Component Editor Tools 0.6.8. The full entry and checklist are in `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`.
- **The problem.** `asset_library_edit save` with `rename_in_model` wrote a correct file, but the placed copy kept its old name: the save's own aborted rename had reserved the new one.
- **The fix.** The rename is now committed first, as one undo step, and the save follows. The placed copy also gets the description, and the result says `renamed_in_model: true`.
- **Validation.** 86 of 86 checks pass, 10 of them new, and 5 of those fail on the old code. It also ran live in a throwaway SketchUp 27.0.267 window on a scratch library. A real model is with the user.

## Na Noble3d Modelling Tools | Version 0.9.23 - 03-Nov-2026 - Component Editor Tools: Tab Turns the Component, Just After the Click

- Component Editor Tools 0.6.7. The full entry and checklist are in `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`.
- **Why.** 0.9.22 moved Insert At Cursor to SketchUp's own placement tool, which passes no keys to Ruby, so Tab rotation was lost.
- **The fix.** A short step straight after the placing click: Tab turns the component 90 degrees about its own origin and blue axis. The next click, Enter, Esc or tool change ends it.
- **Undo.** Each turn appends to the placement, so one Ctrl+Z takes them together.
- **Validation.** 79 checks pass, with 40 deliberate breakages caught. Nothing has been clicked in SketchUp yet: the tool change after a real click, Tab reaching the step and the undo chaining are with the user.

## Na Noble3d Modelling Tools | Version 0.9.22 - 03-Nov-2026 - Component Editor Tools: Insert At Cursor Uses SketchUp's Own Placement Tool

- Component Editor Tools 0.6.6. The full entry and checklist are in `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`.
- **The problem.** Placing from the Gallery felt broken next to the PainterlyNPR Asset Library, got stuck, and took several undos to clear. It was a Ruby tool moving a real instance on every mouse move, outside any operation.
- **The fix.** It now uses `Model#place_component`, as the NPR library does: SketchUp's own preview, inference and gluing, and nothing in the model until the click.
- **Different to use.** Tab no longer rotates during placement, and the 1 inch grid is gone.
- **Insert At Axis** places as before, now as one undo step the first time a file comes in.
- **Validation.** 32 and 7 new checks pass, and the old code fails them. Nothing has been clicked in SketchUp yet: that is with the user.

## Na Noble3d Modelling Tools | Version 0.9.21 - 02-Nov-2026 - Image Viewer: Count Spans and Count Points

- **The problem.** One Count tool read a line of 5 glazing bars as "4", because it counts the spaces between them. Nothing on the photo said so, and the number looked like a miscount.
- **Two tools.** The single Count button in the Measure set is now two:
  - **Count Spans** (C) counts the spaces between points: panels, panes, bricks, courses. It behaves as Count always did.
  - **Count Points** (Shift+C) counts the things at the points, both ends included: transoms, mullions, glazing bars, brick joints.
  - A line of 4 spans has 5 points. Dividing it works the same way in both, and the ticks land in the same places.
- **Clear on the photo.** Whatever is solid is what is counted, in the icons as on the photo.
  - **Spans** are teal blocks along the line, alternately strong and faint like a scale bar. Each number sits on the line inside its span, or beside it where the span is too short.
  - **Points** are indigo beads on the line, with the number level with each bead, so the bar you are lining up is never covered.
  - The total at the end of the line and the tag at the pointer now carry the word: "4 spans", "5 points", never a bare number.
- **Clear in the bar.** The bar is titled Count Spans or Count Points in that colour, and gives the other reading of the same line beside the number: "spans, between 5 points" or "points, with 4 spans between". Its hints name what each tool is for.
- **Typing and stepping** follow what the tool reads. In Count Points, typing 16 makes 16 points. 2 is the fewest (a line has two ends, and 1 is refused with that reason). 999 is the most in either tool.
- **Which is which.** The lit button decides what the next line counts. Clicking an existing count of the other kind selects it, and the bar speaks for it, but the lit button stays as it was.
  - Pressing the other button takes over without stopping. A line still being drawn turns with it; a finished count is let go and keeps its reading.
  - **Count its points instead** / **Count its spans instead** in the bar turns a selected line the other way without redrawing it, on the same ticks. Ctrl+Z turns it back.
- **Dimensions.** With a reference set, Count Spans reads "300 mm each" and Count Points reads "300 mm centres". The overall is the same.
- **Snapping.** Measure names a Count Points tick by its number ("Point 6").
- **Icons.** `Icon__ImageViewer__CountSpans__.svg` (three panels, the middle one solid) and `Icon__ImageViewer__CountPoints__.svg` (beads on a line) replace the tally `Icon__ImageViewer__Count__.svg`, which nothing loads now and which has been removed. Same generator and folders as 0.9.20. CountSpans is 21.9% ink, over the house 11-19%, for its solid panel.
- **Files.** `…__CountTool__.js`, `…__UiLayout__.html` and `…__Styles__.css`. No Ruby changed: closing and reopening Image Viewer is enough once 0.9.20's Reload Plugin has been done. No other tool's code changed.
- **Known limits.**
  - Counts are still kept for the session only, not in the model.
  - The wheel only dials a count while the pointer is over the photo, so not while it is over the count bar. That was already so, but the bar is a little wider now.
- **Validation.**
  - `tests/count_tool.ui.test.js` in headless Chromium: 121 checks (was 63). Both ends counted, the pointer and wheel, typed and stepped limits, the same ticks both ways, beads and blocks read back from screenshot pixels, undo, which button decides what, and dimensions.
  - `tests/toolbar.ui.test.js`: 185 (was 164). Both buttons fit one line wherever the names show (above 860 px).
  - Existing suites pass: solver 79, guides 15, count maths 28, dialog 31, guides dialog 37, markup dialog 113, markup Ruby 86, `photo_info.rb.test` 58.
  - Both tools were also looked at by eye on a crop of the user's own window photo, at 1100 and 720 wide. Spans are drawn differently from the first try: arrowheads made asterisks at the ticks.
  - Native SketchUp testing remains with the user: the sketchup bridge was not connected.

### Validation Checklist
- [ ] Close and reopen Image Viewer. In the Measure set, **Count Spans** and **Count Points** sit between Reference and Angle.
- [ ] Press **Count Points** and drag from the bottom glazing bar of a window to the top one. Scroll until a bead sits on every bar. The end of the line reads the number of bars, such as "5 points".
- [ ] Press **Count Spans** and do the same on the next window. It reads "4 spans", with blocks along the line and the numbers inside them.
- [ ] Press **Count its points instead** in the bar: the same line now reads "5 points", on the same ticks. Press Ctrl+Z: it reads "4 spans" again.
- [ ] Press C, then Shift+C, then Shift+C again: Spans on, Points takes over, then off.
- [ ] Set a reference, then select each count: the bar reads "each" on spans and "centres" on points.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.20 - 02-Nov-2026 - Image Viewer: Top Bar Rebuilt as Toolsets With Icons

- **The problem.** The flat top bar needed 1227 px for its 21 buttons. Markup ran off even at the dialog's default 1200 px; at 900 px five buttons were gone, and at 720 px eight.
- **Home row.** The bar now opens on four pictures: **Folder**, **View**, **Measure** and **Markup**. View and Measure carry a small arrow: they open more tools. Folder and Markup act straight away, as Markup already has its own floating toolbar. The folder button is blue only until there are photos.
- **Toolsets.** Pressing **View** swaps the row for Fit, Fill, 100%, Zoom In, Zoom Out, Rotate Left, Rotate Right and Full Screen. Pressing **Measure** swaps it for Dimension, Reference, Count, Angle, Select, Delete and Clear All. The blue **Back** button on the left names the set you are in; it or **Esc** returns to the home row. A set stays open after a press, so the next tool is one click away.
- **Always on the bar.** Previous, Next, Undo and Redo stay at the right in every state.
- **With a tool running.** The Measure button shows a blue bar when a tool in it is on, so you can leave the set and still see it. Moving to another set does not stop the tool. A shortcut opens the tool's set (C opens Measure with Count on). Esc stops the tool first; a second Esc goes home.
- **Narrow windows.** Above 860 px every tool has its picture and a short name. At 860 px and below the names drop, the buttons become 38 px squares, the names stay as tooltips and the thumbnail rail narrows to 130 px. If the row still cannot fit it wraps rather than running off. The dialog's minimum width comes down from 900 to 640.
- **Icons.** 23 new SVGs in `UiIcons__MenuIcons__ImageViewer`, inlined into the dialog so CSS can turn them white on a button that is on. They take the 60 weight of the GeneralWebAppIcons family: the 34 weight fades at 24 px. The folder is that family's Project Manager icon unchanged; Tape, Dimension, Delete, Clear All and Full Screen redraw the MeasureTools and ToolsMenu Gold Standards at 60; the rest are new. Generator in the graphic skill's `01__ProductionFiles/Icon__ImageViewer__.generator`, copies in its 20-Series `2026-11-02__Noble3dTools__ImageViewerToolbar`.
- **Files.** New `…__ToolbarMenu__.js`, which only reads the tools' `--active` class: no tool's code changed, and every button keeps its id and handler. `…__UiLayout__.html`, `…__Styles__.css` and `…__DialogManager__.rb` (`{{TOOLBAR_MENU_SCRIPT}}`, `{{ICON:name}}`, minimum width).
- **Known limits.**
  - Reload Plugin is needed: until the new DialogManager is loaded, a reopened dialog shows the new layout with its placeholders unfilled.
  - Reveal and Copy Path stay in the status bar: they did not run off the screen.
- **Validation.**
  - New `tests/toolbar.ui.test.js` in headless Chromium: 164 checks. At eight window sizes from 640 to 1920 wide, in all three rows, every button is whole, on screen, separate from the others, with a picture and a name. Every old tool can be reached, plus Back, Esc, shortcuts, running tools, the white icon and the canvas keeping its shape.
  - Existing suites pass: solver 79, guides 15, count maths 28, dialog 31, guides dialog 37, count dialog 63, markup dialog 113, markup Ruby 86, `photo_info.rb.test` 57 (was 35; it now also checks the toolbar script and every icon are inlined). The shared harness opens each nested tool through its set's button, as a person does, at a window 15 px taller so the suites' canvas stays the size their test spots were chosen for.
  - Native SketchUp testing remains with the user: the sketchup bridge was not connected, so this ran in Chromium, not SketchUp's HtmlDialog.
- Run from the module folder: `node tests/toolbar.ui.test.js <playwright> <chrome.exe> [screenshot folder]`.

### Validation Checklist
- [ ] Reload Plugin, then close and reopen Image Viewer. The bar shows Folder, View, Measure and Markup on the left, with Previous, Next, Undo and Redo on the right.
- [ ] Press View: its eight tools replace the row. Press Fit, then Zoom In: the set stays open. Press Back: the home row returns.
- [ ] Press C with the home row showing: the Measure set opens with Count on. Press Back: Measure shows a blue bar. Press Esc: Count stops. Open Measure again and press Esc: home.
- [ ] Drag the window narrow, down to its new 640 px minimum: the names drop, and no button is lost in any row.
- [ ] Press Angle in the Measure set: the panel opens beside the photo and works as before.
- [ ] Press Markup: the floating pen, highlighter and eraser toolbar opens as before.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.19 - 30-Oct-2026 - Tag Utils: Load Standard Tags No Longer Raises NameError

- **Asked for.** Fix the latent NameError bugs that the new SketchUp plugin skill's lint (`su_lint.py`, check NA001) found: "Fix them here" (Adam, 30-Oct-2026).
- **The bug.** `Na__TagUtils__LoadStandardTags` (`09__SourceCode__TagUtils/...TagUtils__Run__.rb`, line 71) called `Na__TagUtils__LoadAllTags` with no receiver and no arguments. Ruby reads a bare capitalised name as a constant, so it raised NameError ("uninitialized constant Na__Noble3dModellingTools::Na__TagUtils::Na__TagUtils__LoadAllTags"). It now calls `self.Na__TagUtils__LoadAllTags`.
- **Reach.** Nothing in the repo calls `Na__TagUtils__LoadStandardTags` today (searched 30-Oct-2026), so no command was failing; the old entry point is fixed so it works if anything calls it again.
- **Validation.**
  - `tagutils__loadstandardtags.rb.test` (session scratchpad) in SketchUp 2026's Ruby 3.2.2 against the offline harness doubles, with the tag loader replaced by a recorder: 3 checks, all passing (Load Standard Tags runs Load All Tags once, with `:all`, and hands back its result; Load All Tags itself is unchanged). The same suite against the committed file fails 2 of 3 with that NameError.
  - `su_ruby.py syntax`: both Tag Utils files compile. `su_lint.py --only NA001`: 0 errors (was 1).
  - Native SketchUp testing remains with the user.

### Validation Checklist
- [ ] Reload Plugin Data, then in a test model run in the Ruby Console `p Na__Noble3dModellingTools::Na__TagUtils.Na__TagUtils__LoadStandardTags`: it loads every standard tag as one undo step, "Load All Tags", and prints a `success: true` result instead of raising NameError.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.18 - 29-Oct-2026 - Image Viewer Markup: Pen, Highlighter and Eraser, Kept in the Model

- New **Markup** button at the right of the Image Viewer toolbar, after Angle. It opens a floating toolbar over the top of the photo: **pen**, **highlighter**, **eraser**, a colours-and-sizes button (the two overlapping circles) and a close button. It opens on the highlighter. Drag the grip at its left edge to move it; it stays inside the photo area.
- **Marking.** Drag on the photo. While Markup is on, **P**, **H** and **E** choose the tool; press the chosen tool again, or the circles, for its options. The pen offers black, red, orange, green, blue and white; the highlighter yellow, green, pink, blue, orange and purple; each in three sizes. The highlighter is translucent, so the photo shows through, and a click makes a dot. Sizes are screen pixels at the moment of marking and scale with the photo from then on. A ring at the pointer shows the size of the mark. Right-drag pans and the wheel zooms without leaving the tool; **Esc** steps back (the stroke in hand, the options, the tool).
- **Eraser.** **Stroke** takes the whole mark it touches. **Part** rubs out only what you pass over, cutting a mark so the round end of each piece stops at the eraser's edge. A drag that touches nothing leaves nothing to undo. **Clear all markup on this photo** is in its options.
- **Undo / Redo.** Marks join the viewer's shared history: Ctrl+Z, Ctrl+Y and the Undo / Redo buttons step through marks with dimensions, counts and angle lines, in the order they were made.
- **Kept in the model.** Every mark is saved in the model's own attribute dictionary `Na__Noble3dModellingTools__ImageCarousel__Markup`, so it travels inside the .skp, as the remembered folder does. One key per photo: its path under the model's image folder, lower case with forward slashes (`front/img_0001.jpg`), so moving or renaming the folder, or opening the model on another machine, still finds the marks once the folder is chosen. Each value is one versioned JSON string: `{"schema":1,"name":"IMG_0001.jpg","w":4032,"h":3024,"strokes":[{"k":"hl","c":"#ffe600","w":83.3,"p":[x,y,x,y,...]}]}`. `k` is the tool (`pen` or `hl`), `c` the colour, `w` the width and `p` the points, both in photo pixels with the origin at the photo's top-left, to 0.01 px. A photo with no marks has no key. They come back with the folder: the dialog is sent the model's marks for the folder's photos ahead of its image list, on opening and on choosing a folder.
- **When it is written.** The dialog sends a photo's marks after every change. Ruby checks and holds them at once (tool kind, colour, every number; 5000 strokes a photo, 20,000 points a stroke, 4 MB a photo; anything it cannot keep is refused to the dialog with the reason), then writes everything held in **one undo step, "Image Viewer: Markup"**, after a second of quiet and again when the dialog closes or Reload Plugin Data resets it. A burst of strokes is one step in SketchUp's Undo list, not one per stroke, and marks the model already holds are not written again. A quiet "Markup saved in the model" under the toolbar says when it has landed.
- **Other sizes.** The photo's own size is saved with its marks. The same photo at another size of the same shape (within 1%) takes the marks scaled. A photo of another shape does not show them; they stay in the model until new marks replace them.
- **Seeing what has marks.** A yellow dot sits on the thumbnail of every marked photo, and the Markup button rings in yellow on one. Marks are drawn under the other tools' lines, so a highlight never hides a dimension.
- **Files.** New `…__MarkupTool__.js` (the tool, the toolbar, the drawing and the dialog side of saving) and `…__MarkupPersistence__.rb` (checking, holding, writing and reading back). `…__UiLayout__.html` and `…__Styles__.css` add the button, the toolbar and its options. `…__UiBridge__.js` gains `getImages` on the Core, for the thumbnail dots. `…__DialogManager__.rb` inlines the script, takes `markup_save`, times the write, flushes on close and sends the marks with the folder. `…__Loader__.rb` loads the new Ruby file. The test harness and `perspective.ui.test.js` inline the new script.
- **The picture's fourth icon.** The pictured toolbar ends with two overlapping circles. Here they are the colours-and-sizes button, and show the pen and highlighter colours chosen. If they were meant for something else, such as shapes, they are one button to change.
- **Known limits.**
  - Measure dimensions, Count counts and Angle lines are still kept for the session only (not yet in the model); only marks are saved.
  - SketchUp's own Undo can step back an "Image Viewer: Markup" write. With the dialog open, the next change writes the dialog's marks again; if the model is rolled back past a write and the dialog is closed without another change, the model has the older marks.
  - Two different photos with the same name and size in the same place under different folders would share marks; the size check does not catch that.
  - Stylus pressure is not used: every mark is one width.
- **Validation.**
  - Dialog, `tests/markup.ui.test.js` in headless Chromium: 113 checks on the synthetic house. The toolbar opens on the highlighter at the top centre; a yellow stroke over the sky reads back as the sky tinted yellow and 24 px wide, a straight drag keeps two points, a wiggly one keeps its shape, a click is a dot; colours and sizes from the options, P / H / E, Esc stepping back; the eraser takes whole marks, takes nothing for a drag that touches none (and leaves no undo step), cuts a mark a pen's reach either side of its path in Part mode, mends on undo and takes all of a mark swept along its length; Clear all and undo; marks grow with the photo on zoom and stay under the pointer; right-drag pans. What is saved: photo path and size, points in photo pixels from the top-left, to 0.01 px. Reopened, in either order of arrival, the marks are the same to 0.01 px and the sky band they are in matches pixel for pixel (7 of 364,180 differ), and nothing is sent back as new; a smaller copy of the photo takes the marks scaled; a photo of another shape does not; thumbnail dots; hand-off to Measure and Count; the grip; the saved notice, and a refused photo being sent again. Four deliberate breaks (no centre offset on save, no pen reach on the part eraser, marks shown on a photo of another shape, an undo step for every eraser drag) are each caught.
  - Ruby, `tests/markup_persistence.rb.test` in SketchUp's bundled Ruby, with a model double that refuses a write outside an undo operation: 86 checks. Keys by folder, a moved folder, a photo outside the folder; the payload the browser test saved is accepted and read back stroke for stroke; one undo step for several photos; unchanged marks make no step; clearing removes the key, then the dictionary; bad payloads refused or trimmed (not JSON, no path or size, too many strokes or points, over 4 MB, NaN and out-of-range numbers, bad kinds, colours and widths); marks held but not yet written win over the model's on read; hand-edited and newer-schema entries ignored; a failed write undoes its step and keeps the marks held; a failure before the step starts aborts nothing (an abort with no step open could undo the user's last action; checked by a deliberate break); the dialog's `markup_save` holds, restarts one timer, flushes on the timer and on close, and tells the dialog; the folder push and the restore carry the marks.
  - `tests/photo_info.rb.test`: 35 (was 32; it now also checks the Markup and Count scripts are inlined byte for byte).
  - Existing suites unchanged: solver 79, guides 15, count maths 28, dialog 31, guides dialog 37, count dialog 63.
  - Native SketchUp testing remains with the user: the Ruby side ran against a model double, not a real SketchUp model.
- Run from the module folder: `node tests/markup.ui.test.js <playwright> <chrome.exe>` first, then `python tests/run_ruby_checks.py tests/markup_persistence.rb.test`, which reads the payload the first one leaves in `tests/out`.

### Validation Checklist
- [ ] Reload Plugin Data, then close and reopen Image Viewer and choose a folder. A **Markup** button sits at the right of the toolbar, after Angle.
- [ ] Click Markup. A pill appears at the top of the photo with pen, highlighter (chosen, with a chevron), eraser and two circles. Drag across a window: a translucent yellow band.
- [ ] Click the highlighter again, choose pink and the widest size, and draw. Press P, circle something in black, then open its options and make the pen red.
- [ ] Press E and drag through the circle: it goes. Ctrl+Z brings it back. In the eraser's options choose Part and rub through a line: it is cut either side of your path.
- [ ] A second after the last stroke, "Markup saved in the model" shows, and **Edit > Undo** in SketchUp names "Image Viewer: Markup".
- [ ] Save the model, close it, reopen it and open Image Viewer (it restores its folder): the marks are on the photos, and the thumbnails have yellow dots.
- [ ] Move or rename the image folder and choose it again: the marks come back with the photos.
- [ ] While Markup is on, press C or click Measure: the toolbar closes and the other tool starts. The marks stay, under its lines.
- [ ] With the dialog focused and Markup on, press P, H and E: the toolbar changes tool and SketchUp's own tool does not (the letters belong to the dialog, as C and T already do). This is the one thing only SketchUp can show.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.17 - 23-Oct-2026 - Face Pattern Generator: X / Y Offset on Every Pattern

- **Offset X / Y on all seven patterns.** Floor Tiling and Stonework already had them; **Patio, Brickwork, Shrub, Slate Roof and Rosemary Tile Roof** now get the same two sliders (+/-1500mm travel, box to +/-20000mm) under a **Pattern Position On Face** section, closed by **Pattern Output To Face** over Trim and Lift where the pattern has them.
- **The pattern slides; the coverage holds.** Each layout now starts one full pattern repeat early and moves forward by the offset wrapped into that repeat: one slab module for Patio, one unit along each course and four courses up for Brickwork (English bond repeats every four), and one tile across and two courses up for Slate and Rosemary (the half-bond stagger repeats every two). Any offset therefore moves the whole pattern rigidly and never opens a gap at a face edge. With no offset the layout is identical to 0.9.16.
- **Slate and Rosemary reach the model too.** Their Apply is rebuilt by the Ruby `SlateBuilder` and `RosemaryBuilder`, not from the preview, so `AppCore` now sends `offset_x_mm` / `offset_y_mm` in their payloads and both builders apply the same wrap. Both work in the face's own 2D frame, after the Rotate 90 step, so the offsets follow the rotated axes as the preview does.
- **Brickwork Artistic** samples its ruin noise in pattern space, so the gaps travel with the bricks.
- **Shrub** has no grid: the offsets move its centre off the middle of the face, and the existing shrink-to-fit still keeps it inside.
- **Validation.**
  - Node, real generators and real `RectClip`, on a 3000 x 2000mm face, at offsets 0/0, 37/-12, 150/90, -220/310, 1000.5/-777 and 19999/-20000: every unit position modulo the pattern repeat matches the zero-offset layout (rigid slide) and every sample point on the face is covered (allowing for joint widths), for Slate (with and without stagger, with a side gap), Rosemary, and Stretcher, Flemish and English brickwork. Patio lines stay on the offset module grid and cover the face. The Shrub centre moves by exactly the offset.
  - The Ruby builders use the same arithmetic. Ruby's float `%` already returns [0, period). They were not run outside SketchUp.
  - Native SketchUp testing remains with the user.

### Validation Checklist
- [ ] Close the Face Pattern Generator, press **Reload Plugin Data**, reopen it on a roof face.
- [ ] **Rosemary Tile Roof**: Offset X / Y appear under **Pattern Position On Face**. Drag Offset X: every course slides sideways together and the verges stay filled. Drag Offset Y: the courses slide up the slope.
- [ ] Apply with an offset set, e.g. X 50 / Y 30: the tiles in the model land exactly where the preview put them. Repeat for **Slate Roof**.
- [ ] Apply a Rosemary or Slate pattern inside a moved and rotated group, with an offset set: tiles still land where the preview showed them.
- [ ] **Brickwork**: Offset Y brings a bed joint onto a cill line; Offset X moves the perps. Artistic mode: the ruin moves with the bricks rather than staying still while they slide.
- [ ] **Patio**: Offset X / Y move the module grid lines (the slab mix still re-rolls on each change).
- [ ] **Shrub**: Offset X / Y move the shrub off centre; pushed against an edge, it shrinks to stay inside the face.
- [ ] Rotate 90°, then offset: the offsets follow the rotated face axes.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.16 - 13-Oct-2026 - Image Viewer Count Tool

- New **Count** tool (toolbar button beside Angle, or **C**) for counting repeated things on a photo: brick courses, bricks in a course, tiles, balusters. It works like SketchUp's Divide crossed with a dimension.
- **Counting.** Drag from where the first one starts to where the last one ends (or click both ends). Then move back along the line toward its start: the first part follows the pointer and the line fills with parts of that size, marked live. Dial it in while watching the ticks against the joints: the **wheel** (while dividing) and **↑ / ↓** add or remove one, and **typing a number** sets it, as in SketchUp's Measurements box. Click or Enter sets the count.
- **Numbers.** Each part gets a bubble beside the line, 01, 02, 03… (three digits past 99). Where they would overlap, every 2nd, 5th or 10th is shown, always with the last. A solid badge at the end of the line gives the total.
- **Perspective.** The parts are equal on the building, not on the photo. Once the photo is calibrated in Angle, a count that follows the blue, red or green axis (or a measured or typed pitch) shrinks its parts toward the far end, so every tick stays on its joint; two blue verticals alone are enough for a vertical count. Without calibration the parts are even on the photo, and dragging any tick onto its joint sets the perspective by hand (**Reset spacing** undoes it). The bar names the spacing in use.
- **Dimensions.** Once Set Reference has given the photo a scale, every part and the whole count are dimensioned in its units: each part's length on the side away from the numbers (once, "each", when they would crowd), the overall after the total, and "75 mm each · 975 mm overall" in the bar. The parts are equal, so each is the whole divided by the count: the gauge comes from all 13 courses rather than from one. A reference drawn along the count is read on the count's own perspective, exactly when it is clicked on two of the count's ticks (Set Reference snaps to them). Anywhere else the photo is read flat, as Measure reads it, and the bar says how to do better.
- **Editing.** Click a count to select it. Drag an end to move it (ends snap to guides, intersections and other counts). Delete removes it, **Clear counts** removes them all, and Undo / Redo cover every change. Counts are kept per photo for the session and stay on the photo under the other tools. Measure and Set Reference snap to count ends and ticks.
- **Bar.** While the tool is active a bar over the photo holds the count (− / number / +), the spacing, the dimensions and the next step. Typed counts are forgiving (14, x14, 14x); anything that cannot be a count (0, 14.5, 1000) is refused with the fix named. Right-drag pans and the wheel zooms without leaving the tool, except while dividing, when the wheel is the dial. Esc steps back: the unfinished line, then the selection, then the tool.
- **Files.** New `…__CountTool__.js` (the tool, its drawing and bar). `…__PerspectiveSolver__.js` gains the counting maths: a line's depth ratio from its vanishing point, ticks at equal real spacing, the perspective a dragged tick implies, a reference read along a count, and the vanishing point of one colour of lines on its own. `…__PerspectiveAngle__.js` offers the photo's directions to the Count tool. `…__Measurement__.js` keeps the reference line with its scale and offers both. `…__UiBridge__.js`: snapping now takes the best point any tool offers (endpoints, ticks and intersections before a point on a guide) and draws a teal tick marker. HTML, CSS and the DialogManager add the button, the bar and the script.
- **Validation.**
  - Counting maths, `tests/count_tool.test.js` (node): 28 checks. Over 626 random lines in 200 synthetic photos the perspective ticks land on the equally spaced 3D points to 1e-12 px, where even spacing misses by up to 2 whole parts. Two drawn verticals alone place the ticks within 0.35 px. A reference on the count's own line gives its length exactly; read flat, the same reference is up to 5% out on the test house.
  - Dialog, `tests/count_tool.ui.test.js` in headless Chromium: 63 checks on the synthetic house (courses every 300 mm), clicking at fit zoom. Up the corner, even spacing misses the courses by up to 13 px; after calibrating, the same count's ticks are within 3.3 px, and one tick dragged onto its course by hand does as well. On the calibrated photo the pointer on the first course reads exactly 15. A 1200 mm reference on four of a count's ticks gives 300.0 mm each and 4500.0 mm overall. Also covers the wheel dial (no zoom while dividing), Up / Down, typing and refusals, undo / redo, Measure snapping to ticks, select, Delete, Clear counts, per-photo counts, tool hand-off and Esc.
  - Existing suites unchanged: solver 79, guides 15, Ruby 32 (no template placeholder left), dialog 31, guides dialog 37.
  - Native SketchUp testing remains with the user.

### Validation Checklist
- [ ] Reload Plugin Data, then close and reopen Image Viewer. The toolbar shows **Count** beside Angle.
- [ ] Press C and drag up a chimney from the bottom bed joint to the top one, then move back down: the count grows as the first part shrinks toward one course. Scroll, or press ↑ / ↓, until every tick sits on a joint, then click. The parts read 01, 02, 03… and the total sits at the end.
- [ ] With the count selected, type 13 and press Enter: it becomes 13. Type 0: refused, with the fix named.
- [ ] Set Reference on one course (e.g. 75), then select the count with the Count tool: each part reads about 75 mm, the overall sits after the total, and the bar reads "75 mm each · … overall".
- [ ] On an uncalibrated photo taken from below, drag a middle tick onto its joint: the other ticks follow onto theirs. Reset spacing puts them back.
- [ ] Calibrate the photo in Angle (two blue verticals will do): a vertical count's spacing reads "In perspective: Blue verticals", or "Blue axis" once fully calibrated.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.15 - 09-Oct-2026 - Image Viewer Perspective Guides

- New **3 Guides** section in the Perspective Angle panel. Guides work like SketchUp's Tape Measure guides, but on the photo: each guide is an infinite 3D line drawn dashed across the photo in perspective. A red guide through one window head shows at a glance whether the other heads, sills or eaves on that wall line up.
- **Making a guide.** Press **T** or click **Guide**. Click a point, then move along a direction and click again. Following SketchUp's inference, the guide snaps to the direction you are moving in and names it: Red axis, Green axis, Blue axis, "Parallel to Pitch 1" (any measured pitch), or a typed pitch such as "47.5° on Red wall". Moving in any other direction makes a free guide through both points. Before calibration, every guide is a free guide.
- **Axis locks, as in SketchUp.** While the Guide tool is active, → locks red, ← green, ↑ blue and ↓ returns to auto; the Auto / Red / Green / Blue buttons do the same. With an axis locked, one click places a guide. Here the arrow keys lock axes instead of changing photo.
- **Pitch guides.** Type a pitch into the Guides box (a bare number is degrees). Guides at that slope on the wall chosen in step 2 then join the inference, for checking a roof against a 45° or 50° line. Enter commits and hands the keys back to the photo. 0°, 90° and anything outside are refused with the fix named.
- **Snapping.** While you place points, a SketchUp-like marker shows the snap: a green dot on an endpoint or guide point, an X on an intersection (guide with guide, or guide with a drawn line), a square on a guide, each with a pale tooltip. Snapping works in Guide, Pitch and Angle, and in the existing **Measure** and **Set Reference** tools, so dimensions can run between guide crossings. Calibration lines never snap: they must follow the photo's own edges.
- **Guides follow the calibration.** A guide keeps its anchor point and its direction type, and re-reads its direction from the calibration every time it is drawn. Adding or moving lines re-aims every guide.
- **Editing.** Drag a guide's anchor to move it. Click a guide to select it; Delete removes it. **Show guides** hides them (and their snapping), and the × clears this photo's guides. Undo and Redo cover guides with everything else. Guides are kept per photo for the session, and stay on the photo, without handles, when the panel is closed. **Clear all** now clears guides too. The old "Perspective guides" checkbox is now **Perspective grid**, so the two can't be confused.
- **Files.** `…__PerspectiveSolver__.js` gains the guide geometry: vanishing points of any direction, slopes on a wall, the visible part of a guide (a guide stops at its vanishing point when that lies inside the photo), intersections and inference. `…__PerspectiveAngle__.js` gains the tool, drawing, snapping and panel. `…__UiBridge__.js` gains a shared snap service (`registerSnap`, `snap`, `setSnapMarker`) and draws the marker above every overlay. `…__Measurement__.js` snaps through it. HTML and CSS add the Guides section.
- **Validation.**
  - Guide geometry, `tests/perspective_guides.test.js` (node): 15 checks over 200 random synthetic photos. With the true camera, a red guide through one point passes through every other point at that height to 1e-12 px, and green and blue guides likewise. A red and a blue guide cross exactly where their 3D lines meet. A guide at the true pitch from the eaves runs through the apex, and its mirror image misses by over 300 px. Inference picks the axis being followed in over 97% of cases and nothing when moving away from every axis.
  - Dialog, `tests/perspective_guides.ui.test.js` in headless Chromium: 37 checks on the synthetic house, clicking at fit zoom. A red guide through one window head passes the other heads within 1.6–1.8 px. A one-click blue guide stays within 3.1 px of plumb. The 47.5° guide from the eaves reaches the apex within 1.5 px. The guide tool and Measure both snap to the red/blue crossing. The suite also covers parallel and free guides, the arrow locks (the photo does not change), select, Delete, Show guides, Clear, Undo/Redo, per-photo guides and the closed panel.
  - Existing suites unchanged: solver 79, Ruby 32, dialog 31.
  - Native SketchUp testing remains with the user.

### Validation Checklist
- [ ] Reload Plugin Data, then close and reopen Image Viewer. The panel shows **3 Guides**.
- [ ] On a calibrated photo, press T, click a first-floor window head corner, move along the wall and click. The red guide should touch every head on that wall.
- [ ] Press ↑, then click a sill corner: a blue guide runs plumb through the head above. Press ↓ to unlock.
- [ ] Click Measure and move near the crossing of a red and a blue guide: an X marker with "Intersection" appears, and the dimension starts exactly there.
- [ ] Type 45 into the Guides box and press Enter, press T, click an eaves corner and move up the verge: the label reads "45.0° on Red wall".
- [ ] Untick Show guides: the guides go and nothing snaps to them.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.14 - 09-Oct-2026 - Image Viewer Perspective Angle (True Roof Pitch)

- New **Angle** button on the Image Viewer toolbar opens the Perspective Angle panel. It measures roof pitches and angles as they are on the building, corrected for the camera's tilt, turn and lens, instead of the 2D angle of lines drawn over the photo. On an oblique gable the 2D angle was off by 16° on average in testing; the corrected pitch by about 0.2°.
- **1. Calibrate the photo.** Draw lines along edges you know, in SketchUp's axis colours: blue verticals (corners, chimney sides, window jambs, downpipes), red level lines on the wall you are measuring (brick courses, eaves, sills, window heads), and optionally green level lines on a wall at 90°. Three lines over two colours, with two in one colour, fix the camera. The status line says what is still missing.
- **2. Measure.** Choose the plane (Red wall, Green wall or Ground) and the tool. **Pitch** is two clicks along a sloping edge and gives its angle above true level. **Angle** is arm end, corner, arm end. Each pitch is drawn as its triangle in perspective (level run, vertical rise and arc), as it lies on the wall, so it can be checked by eye.
- **An honest ±.** Every reading carries a ± (about 95 %) from a Monte Carlo of the clicks and the lens. A point placed zoomed in counts as more precise. A wall seen nearly edge-on shows a wide red ±. Before calibration a reading shows as "2D". The ± covers clicking and camera error, not a building that is out of plumb.
- **Lens.** Auto assumes a phone's main camera (24–26 mm) and lets the lines solve the lens when they can ("the lines solve the lens at 25.5 mm ±0.5"). Presets run from 13 to 120 mm. **Other…** takes a bare number as the 35 mm-equivalent focal length, and an impossible value is refused with the fix named. New `Na__Noble3dModellingTools__ImageCarousel__PhotoInfo__.rb` reads the lens from JPEG, PNG, WebP and TIFF EXIF. PNGs converted from iPhone photos, such as the Phillips site photos, carry none.
- **Checks on the lines.** A line that disagrees with the others is dashed and named ("Red 2 is 4.1 px off the others. Redraw it on a true level edge, or delete it."). **Perspective guides** draw the chosen plane's two vanishing directions across the photo, to check against the brick courses and verticals.
- **Editing.** Drag on the photo to pan and scroll to zoom without leaving a tool. A magnifier follows the pointer while placing or dragging a point. Drag any handle to refine it; where two points coincide, the selected item's handle wins. Click a line or a result to select it; Delete removes it and Esc steps back. Lines and angles are kept per photo for the session (not yet saved in the model). Closing the panel hides the lines and keeps the angles on the photo.
- **Shared with Measure.** Undo and Redo (Ctrl+Z, Ctrl+Y) now live in the viewer core and step back through dimensions and angle lines in the order they were drawn. One tool owns the canvas at a time: starting Measure ends Pitch, and the other way round. Measure dimensions are now kept per photo path instead of per list position, so choosing another folder no longer shows one photo's dimensions on another.
- **Files.** New in `10__PluginModules/14__SourceCode__ImageCarousel/`: `…__PerspectiveSolver__.js` (pure maths: Levenberg–Marquardt over the camera rotation and log focal length with the lens as a prior, plane back-projection, Monte Carlo), `…__PerspectiveAngle__.js` (panel, canvas, magnifier) and `…__PhotoInfo__.rb`. `…__UiBridge__.js` gains the image key, shared history, tool claim, pan and resize. `…__Measurement__.js` uses the shared history. `…__DialogManager__.rb` answers `request_photo_info` and now inlines scripts with the block form of `gsub`, so a backslash in a script can never be read as a replacement escape.
- **Validation.**
  - Solver, `tests/perspective_solver.test.js` (node): 79 checks over random synthetic photos (lens, tilt, turn and roll). Exact without noise. With 1 px click noise, the median error is 0.05–0.28° where the raw 2D angle is off by 2–16°, and the shown ± holds the true value in 94–99 % of cases.
  - Ruby, `tests/photo_info.rb.test` in SketchUp's bundled Ruby: 32 checks. Every module file compiles; EXIF is read from each format and byte order; corrupt, truncated and missing files come back as no lens data; the 15 MB Phillips PNG is read in 2.5 ms; the dialog assembles byte for byte.
  - Dialog, `tests/perspective.ui.test.js` in headless Chromium: 31 checks on a 47.5° gable that the photo shows at 60.5°. It reads 47.6° ±0.7°, the apex 85.1° ±1.4° (true 85°), and the lens solves at 25.5 mm (true 25.8 mm).
  - Real photos: the chimney gable's right verge on two Phillips photos taken from different positions reads 49.7° ±0.4 and 49.8° ±0.5, where the photos show 50.2° and 49.2°. Following that verge's skyline from the side picked up the roof behind it and read 47.7°, so the Pitch hint now says to follow where the tiles meet the brickwork.
  - Native SketchUp testing remains with the user.
- Run the tests from the module folder: `node tests/perspective_solver.test.js`, `python tests/run_ruby_checks.py tests/photo_info.rb.test`, and `node tests/perspective.ui.test.js <playwright> <chrome.exe>` (paths as for the Vegetation Sketcher UI tests).

### Validation Checklist
- [ ] Reload Plugin Data, then close and reopen Image Viewer so the dialog is rebuilt with the new scripts. An **Angle** button sits at the right of the toolbar.
- [ ] On a Phillips photo, click Angle, then Verticals, and draw three or more verticals spread across the photo. Press Esc, choose Red level lines, and draw two or more on the gable or the main wall (eaves, a sill, a brick course). The status turns green: "Calibrated from N lines".
- [ ] Choose Pitch and click the two ends of the chimney gable's verge where the tiles meet the brickwork. Expect about 50° with a small ±, and a different "photo shows" value. The dashed triangle sits on the wall.
- [ ] Tick Perspective guides. The red fan runs with the brick courses and the blue fan with the verticals.
- [ ] Ctrl+Z and Ctrl+Y step back through both Measure dimensions and angle lines. Clicking Measure while Pitch is active ends Pitch.
- [ ] Choose Lens, then Other…, type 26 and press Enter: "26 mm set." Then type 500000: it is refused with the fix named.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.13 - 30-Sep-2026 - Component Library Tools for Agents and Safe Library Loading

- Component Editor Tools 0.6.4. The full entry is in `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`.
- **New `12__McpOperations` folder.** It is the seam the Na SketchUp MCP 1.0.3 calls (`asset_library`, `asset_library_edit`), so agents can use the library as Adam does in the Gallery and Index:
  - browse it, check names and take the next free code;
  - save, rename, move, update and archive assets;
  - apply or revert whole tidy plans.
  Every change is journaled with byte copies, and archives are date-stamped zips in `00__Archive`.
- **Bug fixed: Gallery extraction and Index edits.** They loaded library files into the open model and removed only the top definition. Nested definitions piled up as orphans (877 in one test model), and a component already placed in the model could be deleted along with its copies. Both now load through the new `LibraryManager__SafeLoad__.rb`, inside an operation that is always aborted, so the open model is left exactly as it was.
- **New `07__UserData/Na__ComponentEditorTools__LibraryConvention__.json`.** It holds the library naming and numbering rules: category numbers mirror the SSOT tag numbers, series folders own a thousand, and the definition is named like its file.
- **First use.** `Na__CoreLib__3dAssets` was tidied (67 steps). The audit afterwards found 0 of 58 components off the convention.
- **Validation.** 76 of 76 checks pass in the new `tests/mcp_operations_unit.rb.test` (SketchUp's own Ruby), and 28 of 28 module files compile.

### Validation Checklist
- [ ] Reload Plugin Data, open Component Editor Tools > Gallery: the tidied library shows its new names and folders.
- [ ] Reload Library, then check Window > Model Info > Statistics: the definition count no longer grows.
- [ ] Ask an agent (Na SketchUp MCP) to save a placed component to the library: it proposes the folder, code and name, then saves.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.12 - 30-Sep-2026 - Most-Used Quick Launch Row

- Every tool launch is now counted. Dialog cards, search results, menus and hotkeys all go through `RunCommandById`, so that is where the count is taken. A new row of six tiny cards under the search bar shows your six most-used tools, most used on the left. It re-ranks after every launch. Ties go to the tool used most recently. Hover a card for its full name and launch count.
- New core module `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ToolUsageTracker__.rb` records launches and ranks the row. Tracking errors are logged and never stop a tool from running.
- Usage log: `91__UserConfig__LocalOnly/Na__Noble3dModellingTools__UserConfig__ToolUsageLog__.json`. It holds one entry per tool: `short_name`, `menu_text`, `count`, `by_source` (`dialog` / `quick_launch` / `menu_hotkey`), `first_used` and `last_used`. Tools are sorted most used first, so the file reads as a ranking. Every command is counted, including ones kept off the row. Edit or delete the file to reset. If the file can't be read, it is renamed `.corrupt-<time>.json` and a new log starts.
- `**/91__UserConfig__LocalOnly/` is added to `.gitignore`. Usage stays with each user and PC.
- Registry schema: every command now has a `short_name`, the quick-launch label, 12 characters max. `command_schema_notes` at the top of the registry documents it. Optional `quick_launch: false` keeps a command off the row but still counts it; `open_main_dialog` uses it. A command without a `short_name` falls back to its `menu_text`. The Ruby Console warns when a `short_name` is missing or longer than 12 characters.
- Validation: SketchUp's bundled Ruby compiled every core file. 24 behaviour checks ran against the real registry: short names, ranking, exclusion, tie-break, the source split, the sorted log file, a hand edit, and recovery from an unreadable file. Chromium rendered the real dialog HTML at 400, 560 and 740 px. There was no horizontal scroll, and quick cards send `quick_launch` while tab cards send `dialog`. All 53 short names fit a card at 560 px. Native SketchUp testing remains with the user.

### Validation Checklist
- [ ] Close the main dialog, use Reload Plugin Data, then reopen it. The dialog must be reopened so its callback passes the launch source. A hint shows under the search bar until something is used.
- [ ] Launch a few tools from cards, the menu and a hotkey. The row fills and re-ranks, most used on the left.
- [ ] Open the usage log and check the counts and the `by_source` split.
- [ ] `git status` does not list `91__UserConfig__LocalOnly`.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.11 - 30-Sep-2026 - Image Viewer Remembers Each Model's Folder

- Image Viewer now saves the chosen folder in the model. It uses a custom model dictionary, `Na__Noble3dModellingTools__ImageCarousel` > `last_folder_state`, as the Notepad plugin does with `na_notebook_dictionary`. If you save the model, then reopen it the next day and open Image Viewer, that job's images load without choosing the folder again.
- Per model only. A new model, or one with no saved folder, opens empty and waits for **Select Folder**. Another model never loads this model's folder.
- New module `Na__Noble3dModellingTools__ImageCarousel__ModelPersistence__.rb` holds the dictionary handling. It writes the folder as a small JSON string (`{"schema":1,"folder":"D:/..."}`) and reads it back. The version field leaves room for more fields later. An unreadable value counts as "nothing remembered".
- When the page is ready it calls a `dialog_ready` callback, and Ruby then loads the saved folder. Before this, Ruby could send images before the page could receive them.
- If the saved folder can't be found (drive not mapped, folder moved), a small note at the bottom of the canvas gives the path. It is not a popup, and choosing a folder clears it. The Ruby Console also logs it.
- Choosing a folder is one undo step, *Image Viewer: Remember Folder*. Choosing the same folder again adds no undo step. Select Folder opens the picker at the model's saved folder, if it exists.
- Cancelling Select Folder now leaves the current images alone. Before, it cleared the viewer.
- Validation: SketchUp's bundled Ruby compiled all five module files. It ran 22 behaviour checks against a fake model and dialog: round trip, new-model default, reopen-restore, missing-folder note, cancel and undo-step count. Headless Chromium checked the ready handshake and the note. Native SketchUp testing remains with the user.

### Validation Checklist
- [ ] Reload Plugin Data, open Image Viewer in a saved model, Select Folder, save the model, restart SketchUp, reopen the model and Image Viewer. The same images load.
- [ ] File > New, then open Image Viewer. It is empty, with "No folder selected".
- [ ] Rename the saved folder, reopen the model and Image Viewer. A quiet note gives the missing path. Select Folder clears it.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.10 - 28-Sep-2026 - Paintable Wall Vines

- Added **Vines** to Vegetation Sketcher, with **Wisteria**, **Ivy** and **Leafy climber**. Drag along a face to guide a branching stem; release creates one editable whitecard component and one undo step. Esc cancels an unfinished stroke; Enter or Finish ends painting.
- New controls for brush spread, foliage density, leaf size, flowering branches and wall clearance. Existing plant detail, smoothing, organic seed and debounced live editing apply. Wisteria uses attached hanging, lobed flower clusters; leaves and stems stay lightweight.
- Face frames use transformed geometry and projected world-up, including nested/mirrored/nonuniformly scaled instances. Painted face loops clip stems and leaves at boundaries and openings. A stroke stays on one planar face; use a new stroke around a corner.
- Path and boundary snapshots persist in the existing definition/model dictionaries. Selecting a vine restores its controls; editing retains its placement. New mode and model creation defaults clear the previous painted path. Vines use their own brush and are excluded from forest source capture.
- Drawing meshes use reduced leaf/flower detail, refresh only when the path changes and at most every 150 ms. HTML updates retain the 650 ms quiet period. Stroke bounds: 20 m, 512 points, 2,000 wall-boundary vertices, 12,000 final quads / 6,000 preview quads.
- Fixed a cross-command timing issue: a delayed placement-preference response no longer overwrites pending form edits while changing modes.
- Validation: 501 vegetation Ruby checks, 73 scatter Ruby checks, 119 main-dialog Chromium checks and 26 scatter Chromium checks. Rendered form/UI previews inspected. Native SketchUp wall-painting validation remains for the user.
- Close Vegetation Sketcher, use **Reload Plugin Data**, reopen it and choose **Vines > Paint vines on faces in SketchUp**. Saved vines retain a wall-boundary snapshot; repaint after changing the source wall's geometry.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.9 - 25-Sep-2026 - Vegetation Placement Variation

- New **Placement variation** card in Vegetation Sketcher, shown for Tree and Planting. It works like the Scatter brush ranges. Every click rolls a new **size** (min–max %, default 90–110%), **height stretch** (min–max %, default 95–105%), **turn** (0–360°) and **lean** (0–30°, default 0) for that plant. **Randomise each placement** turns it off, so plants go in at the exact size.
- The roll is the plant's instance transform, as in Scatter. The component keeps its exact base size, so the dialog's dimensions never drift from plant to plant. Entity Info shows each plant's scale. Lean pivots on the base, so the plant stays on the picked point.
- The viewport preview shows the next roll, and the status bar and panel describe it (e.g. *Next plant 104% size, 98% height, 212° turn*). **R** rolls placement again along with the form seed.
- The ranges are a user preference, not part of saved vegetation. They travel on their own debounced command, so editing them never rebuilds or live-updates a selected plant. An out-of-range value or a minimum above its maximum is refused with the fix named, never clamped.
- **Fix, all individually placed vegetation and hedges:** Builder no longer multiplies the world placement by `edit_transform.inverse`. In an open group `add_instance` and `#transformation` are already world, so plants and hedges drawn inside a moved or rotated group were misplaced.
- Validation: 417 vegetation Ruby checks (31 new: range refusal, roll bounds, skew-free matrices, exact lean, dialog/tool path, no base-size drift), 73 scatter Ruby checks, 106 main-dialog Chromium checks (10 new) and 26 scatter Chromium checks. Native SketchUp testing remains with the user.
- Close the dialog, use **Reload Plugin Data**, reopen Vegetation Sketcher and choose **Tree** or **Planting**. The new card sits under Mesh & form.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.8 - 25-Sep-2026 - Whitecard Flowers and Grasses

- Expanded the former Shrub card into **Planting**, with Shrubs, Flowers and Grasses in its Plant type menu. Added Daisy-like clump, Flower spikes, Flat flower clusters, Compact tuft grass, Fountain grass and Plumed grass.
- Added a procedural generator for individual curved/creased blades, leaves, stem tubes, petals, branching clusters and lobed seed heads. White front/back surfaces keep thin foliage lightweight.
- **Light / Balanced / Fuller** detail replaces canopy grid spacing for these plants. Balanced forms use 384–1,534 quads; all final plants stay within 2,000 quads. Drawing previews reduce curve/head detail and stay within 1,000 quads. Existing debounced form updates remain.
- Scatter gains **Load flowers & grasses mix**, with two seeded variants of each type, weighted toward flowers and shorter grasses, a 900 mm brush radius and 500 mm spacing. Shared definitions are created on the first completed stroke and reused by regeneration.
- New types/detail are saved with the existing vegetation and forest dictionaries. Existing shrubs, tree species and source mixes remain readable.
- Validation: 386 vegetation Ruby checks, 73 scatter Ruby checks, 96 main-dialog Chromium checks and 26 scatter Chromium checks. Actual generated previews visually checked. Native SketchUp validation of the new plants remains for the user.
- Close the dialogs and use **Reload Plugin Data**. Reopen **Vegetation Sketcher > Planting > Plant type**, or **Scatter vegetation > Load flowers & grasses mix**.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.7 - 25-Sep-2026 - Planting-Bed Shrubs

- Added six shrub forms to Vegetation Sketcher: Low spreading, Compact cushion, Rounded shrub, Loose flowering form, Upright shrub and Arching shrub. Starting heights range from 250 to 1,400 mm, with editable exact dimensions and repeatable variations.
- Forms use a closed low-poly skin, with stronger clustered/arching silhouettes and smooth model shading. Existing Generic shrubs retain their form. Shrub types persist through components, model defaults and live/manual edits.
- Scatter gains **Load planting-bed mix**: two variations of each form, weighted toward low and medium planting, with a 1,200 mm brush radius, 650 mm spacing and 90–110% scale.
- Loading the mix makes no geometry. The first completed stroke builds the shared sources and plants in one undo operation; later strokes reuse the definitions. Saved source recipes retain the mix without requiring separately planted samples.
- Validation: 229 vegetation Ruby checks, 67 scatter Ruby checks, 73 main-dialog Chromium checks and 22 scatter Chromium checks. Visually inspected the six forms and their seed variations. Native SketchUp testing of this update remains with the user.
- Close the vegetation/scatter dialogs, use **Reload Plugin Data**, then reopen. Choose **Shrub > Shrub type** for individual plants or **Scatter trees & shrubs > Load planting-bed mix** for a complete palette.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.6 - 24-Sep-2026 - Textured Plane to Image

- Added module 35 under Misc Utils > Ortho Reference Planes: **Textured Plane to Image**.
- Select a textured rectangle, or a group that contains one. The command replaces it with a SketchUp Image of the same width, height, and position, so the picture stays visible in wireframe.
- The face must be a four-sided rectangle. The image uses the texture region actually shown on the face, including a crop or tile. One undo restores the face.
- Sub-devlog: `10__PluginModules/35__SourceCode__TexturedPlaneToImage/Na__Noble3dModellingTools__TexturedPlaneToImage__DEVLOG__.md`.

### Validation Checklist
- [ ] Reload Plugin Data, then Misc Utils > Ortho Reference Planes shows Textured Plane to Image.
- [ ] Select a textured rectangular face and run the command. An image sits on the same outline. Wireframe still shows it. One undo restores the face.
- [ ] Select an ortho capture group and run the command. The plane becomes an image inside that group.

### Status
**Written; not yet exercised in SketchUp.** Reload Plugin Data, then run the checklist.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.5 - 24-Sep-2026 - To Scale Ortho Texture Maker

- Ported the standalone To Scale Ortho Texture Maker into module 34, Misc Utils > Ortho Reference Planes.
- The command opens the tool dialog from the Noble menu and hotkey list. Capture still builds a flat textured plane from the parallel viewport, and Export still writes a PNG named with the true-scale millimetre size.
- Existing capture groups keep the `Na__Ortho__` name prefix and `Na__Ortho__Capture` dictionary, so older captures still export.
- Sub-devlog: `10__PluginModules/34__SourceCode__ToScaleOrthoTextureMaker/Na__Noble3dModellingTools__ToScaleOrthoTextureMaker__DEVLOG__.md`.

### Validation Checklist
- [ ] Reload Plugin Data, then Misc Utils > Ortho Reference Planes shows To Scale Ortho Texture Maker.
- [ ] Capture Viewport from a parallel view creates one flat textured group. One undo removes it.
- [ ] Export Texture saves a PNG whose filename includes the millimetre size.

### Status
**Written; not yet exercised in SketchUp.** Reload Plugin Data, then run the checklist.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.4 - 18-Sep-2026 - Vegetation Scatter Brush

- Added **Scatter trees & shrubs** within Vegetation Sketcher, opening a matching Noble HtmlDialog. Capture multiple selected trees/shrubs, assign relative probability weights and paint a parametric forest onto faces or connected terrain.
- Brush controls include radius, minimum spacing, placement chance, plant limit, scale range, random rotation, slope limit, seed and optional alignment to surface normals. Zero source weight excludes that item.
- Dragging draws only a ring and stroke points. Mouse release generates shared component instances in one undo step. Settings stay in HTML until Paint or Regenerate is pressed, keeping form edits out of the Ruby event loop.
- Forest dictionaries retain settings, source mix and painted positions relative to surface instance paths. Explicit regeneration follows current terrain; deleted terrain is rejected before mutation. A hidden source library keeps definitions available after original samples are deleted.
- Added deferred model/selection observers, acknowledged commands, stale-target guards, model-switch palette reset, Escape cancellation and Finish selection. Copied forests are made unique before regeneration.
- Validation: 157 existing Ruby checks and 52 existing Chromium checks; 55 scatter Ruby checks and 17 scatter Chromium checks. Coverage includes weighting, spacing, deterministic layouts, holes, slope limits, transformed terrain, source scale, persistence and brush/controller lifecycle. The actual menu was visually checked in Chromium; native SketchUp brush validation remains for the user.
- Close Vegetation Sketcher and Scatter, use **Reload Plugin Data**, then reopen Vegetation Sketcher and choose **Scatter trees & shrubs**.
- Module guide: `10__PluginModules/32__SourceCode__VegetationSketcher/README.md`.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.3 - 16-Sep-2026 - Vegetation Preview Performance

- Added a 650 ms trailing debounce to form edits and a separate 650 ms quiet period for HTML mesh/progress updates. Only the latest request is built or serialised; drawing reuses the viewport mesh for the panel.
- New input drops older queued slider edits. Draw, Finish and Update carry current settings immediately without a redundant options rebuild. Acknowledgements and selection state remain immediate.
- SketchUp drawing previews use 50% linear resolution (twice the selected grid spacing) and a reduced 1,300-quad cap. Final creation and saved options retain the selected full resolution.
- Hedge previews refresh at most ten times per second during pointer motion, with a trailing refresh for the final cursor position. Inference and native length feedback remain immediate. Repeated clicks no longer rebuild identical meshes; tree movement reuses its cached mesh.
- Pending panel work is cancelled on context changes and close. Pending viewport refreshes are cancelled when leaving or suspending the tool.
- Validation: 157 isolated Ruby checks and 52 Chromium checks. The standard hedge previews at 424 quads and creates at the original 1,696 quads. Native responsiveness awaits the user's SketchUp test.
- Close Vegetation Sketcher, use **Reload Plugin Data**, then reopen.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.2 - 15-Sep-2026 - Vegetation Tree Species

- Added a **Tree type** selector to Vegetation Sketcher: Generic canopy, Douglas fir (*Pseudotsuga menziesii*) and English oak (*Quercus robur*).
- Douglas fir starts at 18 m high with a 7 m spread and a tiered conical crown. English oak starts at 20 m high with a 20 by 18 m lobed crown, stout trunk and spreading scaffold limbs. Dimensions are editable representative specimens, with botanical references in the module guide.
- Species foliage is fitted to entered dimensions after XYZ displacement, so random seeds retain exact overall model scale. Species presets use 200 / 300 mm grids to keep full-size creation within the mesh budget; the existing presets retain 100 mm defaults.
- Species settings round-trip through definitions and model defaults, copied components, selection changes and live edits. Changing type respects paused editing and selection identity; legacy trees remain generic. The UI shows the botanical identity and current dimensions in metres.
- Validation: 134 isolated Ruby checks and 45 Chromium UI/bridge checks, plus visual inspection of both species previews. Native SketchUp validation of these new species remains with the user.
- Close Vegetation Sketcher, use **Reload Plugin Data**, then reopen and choose **Tree > Tree type**.
- Module guide: `10__PluginModules/32__SourceCode__VegetationSketcher/README.md`.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.1 - 15-Sep-2026 - Orient Faces Toward Camera

- Added module 33 under Geometry Tools > Face Orientation: **Orient Faces Toward Camera**.
- Reverses every selected face whose front currently points away from the active camera, including faces nested inside selected groups and components.
- Parallel views (the usual 2D elevation/plan case) use the camera look direction. Perspective views use the vector from each face toward the camera eye.
- Faces already facing the camera, and faces edge-on to the view, are left alone. Shared component copies outside the selection are uniquified before any reverse so they stay untouched.
- Sub-devlog: `10__PluginModules/33__SourceCode__OrientFacesTowardCamera/Na__Noble3dModellingTools__OrientFacesTowardCamera__DEVLOG__.md`.

### Validation Checklist
- [ ] Reload Plugin Data, then Geometry Tools > Face Orientation shows the new button.
- [ ] Select the reversed (red) elevation faces and run the command: they face the camera; one undo restores them.
- [ ] Selecting a whole window group orients nested faces; an unselected copy of a shared component is unchanged.

### Status
**Written; not yet exercised in SketchUp.** Reload Plugin Data, then run the checklist.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.9.0 - 15-Sep-2026 - Vegetation Sketcher

- Added module 32 under Geometry Tools > Landscape Tools: whitecard Hedge, Tree and Shrub presets, configurable quad spacing, rounded forms followed by seeded XYZ displacement, panel and viewport previews, and editable vegetation components.
- Fixed the initial dialog's HTML step mismatch: 3000 mm and hidden preset-only inputs no longer block Draw. Added an acknowledged SketchUp bridge and explicit creation/editing states.
- Added portable definition configuration, instance identity, model defaults, legacy group reads, and deferred selection/model/entity/app observers. Live edits validate their target and preserve independent copies; undo/redo and model changes refresh the panel.
- Smooth model shading defaults on for new vegetation, with a 40.3 degree threshold including smooth normals and coplanar softening. The toggle restores faceted shading when off.
- Hedges now follow connected, level paths with shared miter sections. Arrow-key inference re-anchors at each point. Drag/click adds runs, typed lengths set the next run, Backspace removes a point, and Enter/double-click/right-click/Finish creates the complete hedge in one undo step.
- Saved paths survive live edits; total path length can be scaled without changing width. Excessive turns and intersecting or overlapping runs are checked before creation.
- Validation: 92 isolated Ruby checks and 27 real Chromium UI/bridge checks. The user confirmed the repaired creation workflow works in SketchUp; the latest smoothing and connected-path changes have automated coverage and await native user validation.
- Module guide: `10__PluginModules/32__SourceCode__VegetationSketcher/README.md`.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.9 - 11-Sep-2026 - Group / Component Converter: Common Groups Share One Component

### Update 01 - 22 Identical Groups Became 22 Components
- First live run of 0.8.8: 22 identical groups converted into 22 separate component definitions, so editing one changed nothing else.
- **Group copies become one shared component** only joins groups that still share one definition; these 22 each had their own. **Also merge identical groups** additionally required matching local axes, so moved or rotated copies never matched.

### Update 02 - New Toggle: Common Groups Become One Shared Component
- Groups with the same geometry become instances of one component, however they are moved or rotated, so every placement edits as one. Off by default; includes group copies, and the Group copies toggle greys out while it is on. The 0.8.8 identical-groups toggle is removed - the new one covers it and more.
- Candidates are found the Select Similar way - a signature that ignores position and rotation - but merging *replaces* geometry, so each candidate must also pass a full check. The new `ShapeMatcher` registers the two shapes from their centroids and rarest anchor points, then requires every vertex, edge, face (normal, area, materials, tag) and nested placement to land within 0.002" (about 0.05 mm).
- Each merged group becomes an instance at `group.transformation * offset`, so the shared component sits exactly where each group was. Only proper rotations are produced: a mirrored copy of a handed shape stays separate.
- Prototyped in Python before the Ruby port: 61 synthetic checks, including exact ground-truth offsets for rotated copies, rejected mirrors, a UV sphere and a 3,721-vertex grid.

### Update 03 - __Common and __Unique Naming
- Every definition made by Groups -> Components is named last, once its group count is known: `<group name>__Common` when several groups share it, `<group name>__Unique` when one group has it alone (unnamed groups use `Component`). With Common groups off, every new definition reads `__Unique`.
- Components -> Groups drops those suffixes when naming the group, so round trips do not stack them.
- Preview and conversion now share one merge registry, so the dialog's `__Common` / `__Unique` counts are what the conversion makes. Live common matching is capped for responsiveness and says so when it stops early; the conversion is uncapped.
- Sub-devlog: module version 1.0.1.

### Validation Checklist
- [x] UiBridge.js passes `node --check`; every module file is ASCII.
- [x] Ruby block balance 0 on all ten module files; called-vs-defined and bare-capitalised-call checks clean.
- [x] Headless dialog run against a stubbed DOM reads "1 __Common, shared by 22 groups" with the toggle on and "22 ... each named __Unique" with it off.
- [ ] Reload Plugin Data, then the 22-group case: one `__Common` definition; editing one edits all 22.
- [ ] Rotated and moved copies land exactly where each group was; a mirrored handed shape stays `__Unique`.

### Status
**Written and statically verified; not yet exercised in SketchUp.**

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.8 - 11-Sep-2026 - Group / Component Converter

### Update 01 - New Feature Module: Group / Component Converter
- Entity Utils > Component Containers gains **Group / Component Converter**, a dedicated HtmlDialog in the Mega Explode pattern: live selection observer, in-dialog confirm modal, one undo step.
- Two switches, top of the dialog: **Groups -> Components | Components -> Groups**, then **Current Level Only | Deep Nesting**. Deep Nesting reaches every child and grandchild container as well as the top level.
- The dialog reports how many groups and components sit at each nested level, and exactly how many will convert, from what to what, before anything changes. Every scan simulates both directions at both reaches, so a switch flip redraws instantly; the converter follows the same rules, so the preview count is the count that converts.
- Sub-devlog: `10__PluginModules/31__SourceCode__GroupComponentConverter/Na__Noble3dModellingTools__GroupComponentConverter__DEVLOG__.md` (module version 1.0.0).

### Update 02 - Shared Definitions Handled Deliberately
- Group copies share one definition until edited. A group is made unique before it converts, or before anything inside it changes, so a copy outside the selection is never touched.
- Groups -> Components: **Group copies become one shared component** (on by default) keeps copies as instances of one definition. **Also merge identical groups** (off) extends that to groups made unique since copying, matched on a local geometry fingerprint.
- A group nested inside a shared component converts once inside the definition and every placement follows, as SketchUp's own editor would. The dialog counts the placements outside the selection before you confirm.
- Components -> Groups converts private copies, so other placements stay components. The component's axes survive: its definition is exploded inside a new group at identity, not exploded and regrouped.
- `Group#to_component` deletes the group and drops its name and lock (tt_selection_toys' own group-copy converter works around the same thing), so both are captured and re-applied with tag, material, visibility, shadows and attribute dictionaries.

### Update 03 - Two Old Buttons Retired
- **Convert Components To Groups** (module 05) and **Groups To Component** (module 17) are removed from the registry, command router, module loader and config-loader fallback.
- Their folders are archived, not lost: `00__Archive/Na__Noble3dModellingTools__05__ConvertComponentsToGroups__Retired___11-Sep-2026__.zip` and `00__Archive/Na__Noble3dModellingTools__17__GroupsToComponent__Retired___11-Sep-2026__.zip`.
- Old behaviour maps onto the new dialog. Convert Components To Groups always went deep, so it is Components -> Groups with Deep Nesting. Groups To Component is Groups -> Components with the merge toggles, minus its picker.
- The picker compared bounds *sizes* only, so a group drawn around a different local origin could be replaced at the wrong position. The new identical-geometry match compares local bounds corners, so such groups simply stay separate.
- Keyboard shortcuts bound to the two retired commands need rebinding to **Group / Component Converter**. The stale Extensions menu items stay until SketchUp restarts, and now report an unknown command.

### Validation Checklist
- [x] Registry JSON parses; every button and hotkey binding resolves to a command; the retired IDs are gone.
- [x] Module loader slot 31, router handler, reload-manager dialog reset and config-loader fallback wired.
- [x] UiBridge.js passes `node --check`; every module file is ASCII.
- [x] Ruby block balance is 0 on all nine new files and the four edited core files; called-vs-defined and bare-capitalised-call checks are clean.
- [x] Archives verified before the folders were removed: 5 of 5 files each, CRC and sizes match.
- [ ] Reload Plugin Data, reopen the main dialog: Entity Utils > Component Containers shows the new button; search "convert" finds it.
- [ ] The preview count equals the converted count in all four switch combinations.
- [ ] Group copies merge into one component; a group inside a shared component converts once; the outside-placement note shows.
- [ ] Components -> Groups keeps axes, names, tags and materials; one undo reverses the whole run.

### Status
**Written and statically verified; not yet exercised in SketchUp.**

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.7 - 11-Sep-2026 - Ortho Mirror Lands Where It Is Aimed Inside Nested Groups

### Update 01 - The Mirror Missed Inside a Group
- Reported: used inside a group - worse in deeply nested groups and components - the mirrored copy lands in the wrong place. The tool had no awareness of stacked local axes.
- Cause: `execute_mirror_transformation` pushed the two clicks and the camera direction through `edit_transform.inverse` into the open group's local space, built the mirror plane there, then applied it to the copy. But the selection lives in the active context, and SketchUp reports and reads everything there in **world** coordinates. The conversion was a second one on top of SketchUp's own, so the plane moved by the whole nesting stack's offset and turned by its rotation.
- Fingerprint: open a group moved 1 m along red and mirror across a line parallel to green - the copy lands 2 m out, twice the offset measured across the mirror line. A rotated group gives a skewed copy. At the model root, or in a group sitting at the origin, the conversion is the identity and the mirror was exact - which is how it went unnoticed.

### Update 02 - One Space for Everything
- SketchUp's rule, from the API team: *"In the active drawing context and all its parent coordinate systems all coordinates are global. In all other coordinate systems they are local."* The research is written up in the Noble Drawing Tools devlog, 5.1.2 "Stacked Local Axes"; the Multiple Offset Tool (0.4.5) already works this way.
- The mirror is now built from the world clicks and the world camera direction, and applied with `Entities#transform_entities`, which is documented to read the transform as global in the active context. No conversion at any depth.
- Already correct and unchanged: the preview line, snap markers and dashed axis guide (view drawing is always world), and the arrow-key lock. `world_axis_for_lock` turns the open group's red/green/blue into world directions through `edit_transform` - the whole nesting stack in one matrix - which is now the tool's only use of it.
- The coordinate rule is written into the Tool file header. The Ruby console reports the nesting depth on each mirror.
- Module version 1.2.1.

### Files Modified
- `10__PluginModules/13__SourceCode__OrthoMirrorTool/Na__Noble3dModellingTools__OrthoMirrorTool__Tool__.rb` - header rule; `execute_mirror_transformation` builds and applies in world space
- `10__PluginModules/13__SourceCode__OrthoMirrorTool/Na__Noble3dModellingTools__OrthoMirrorTool__Helpers__.rb` - comments corrected
- `10__PluginModules/13__SourceCode__OrthoMirrorTool/Na__Noble3dModellingTools__OrthoMirrorTool__Constants__.rb` - version 1.2.1

### Validation Checklist
Build the rig first: a box in a group that is **moved and rotated** (not at the origin), a second such group inside it, a third inside that.
- [ ] Model root, Top view: mirror a loose box across a Green-locked line - behaves exactly as before.
- [ ] Open a group moved 1 m along red (not rotated), mirror a box across a line parallel to green - the copy sits mirrored across the drawn line, not 2 m out.
- [ ] Three deep in the moved-and-rotated stack, Top view, Right arrow (Red lock) - the dashed guide follows the group's red axis and the copy mirrors across the drawn line.
- [ ] Same depth: a free diagonal line (no lock); then Front view with a Blue lock.
- [ ] Inside a component with several instances - the copy appears in every instance, in the right place in each.
- [ ] Inside a scaled group - the copy mirrors across the drawn line.
- [ ] Ruby console reads "Inside group/component (3 deep)" at the bottom of the rig.
- [ ] One Ctrl+Z removes the mirror and leaves the original as it was.

### Status
**Implemented, not yet exercised in SketchUp.** Reload Plugin Data, then run the checklist.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.6 - 10-Sep-2026 - Face Pattern Generator: Stone Dressing, Pattern Position, Panel Defaults

### Update 01 - Stonework Gains Corner Bevel and Edge Roughness
- **Corner Bevel (mm)** rounds every corner off with a tangent arc; **Edge Roughness (%)** then breaks the edges up with FBM noise. Bevel runs first, which is the order that turns a cut block into a tumbled, weathered stone rather than a rough block with rounded points.
- Reported as features lost in the port. They were not: a pickaxe across the whole history finds `pRoughness` and `pTumbled` **only in the module devlog's Known Limitations, never in any source file**. The prose came across in the 0.1.0 migration from the Maker.js prototype and the code behind it did not, so this is an implementation rather than a restoration.
- Erosion displaces **inward only**, so a stone already trimmed to the face cannot climb back off it. That is what lets the dressing run after the trim, which matters because `RectClip` clips by Sutherland-Hodgman and needs a convex window - a weathered stone is not one.
- Dressed outlines are ordinary polylines through `GeometryBuilder`, so they reach the model and the DXF, not just the SVG preview. The old "preview-only" limitation is closed.
- New shared module `01__SharedJs/Na__FacePattern__UnitShape__.js`, inlined by DialogManager.

### Update 02 - Pattern Position On Face
- `DynamicUI` gains a `section` control type - a rule plus a subtitle, holding no value and no input. Existing panels are unaffected.
- **Floor Tiling** and **Stonework** both group Setting Out and Offset X / Y under **Pattern Position On Face**, closed off by a **Pattern Output To Face** section over Trim and Lift.
- Stonework gains the Floor Tiling setting-out controls it never had: Setting Out (default **From face corner**) plus Offset X / Y sliders.
- Coursed rows and columns are now generated from indices anchored in pattern space rather than positions walked from the layout edge, so an offset slides the wall rigidly instead of re-rolling it. Uncoursed cannot be indexed - the skyline packer is sequential - so its region snaps to a 500mm lattice and it repacks only when the covered area steps a whole lattice.

### Update 03 - Panel Defaults
- The tool now opens on **Floor Tiling** rather than Patio, and Floor Tiling heads the Pattern Type dropdown.
- Floor Tiling opens on **Running / Brick Bond - 1/2 offset** (Course Offset 50) rather than Stack Bond.
- Stonework opens on **Coursed Rough**, listed first.
- **Density (%)** is hidden unless Render Mode is Artistic, on Stonework and Brickwork both. Each generator reads it only inside its `renderMode === 'artistic'` branch, so in Continuous it was a row that did nothing.

### Update 04 - A Wall That Holds Still While It Is Tuned
- `AppCore` stamps `params.seed` with the clock on every regenerate, so the whole wall re-rolled on each keystroke - roughness and bevel cannot be judged against a layout that will not sit still.
- Stonework now hashes its own seed from a new **Random Seed** box and ignores the clock stamp. Same settings, same wall; change the number to re-roll deliberately. No other pattern is affected.

### Update 05 - Two Pre-Existing Faults Found While Testing
- **Uncoursed stonework left real holes.** The skyline packer discarded any leftover strip narrower than `minW x 0.6` rather than letting it, so a wall was permanently gappy - **21.9% of sample points uncovered** on a 3000 x 2000mm face at a true zero joint. A segment too narrow to re-let is now taken whole. Coverage is 0% uncovered for coursed and uncoursed, from either setting-out.
- **A typed 0 mortar was silently 10mm.** `Number(params.mortar_mm) || 10` treats 0 as absent. Now `|| 0`, so a gapless stone hatch is actually gapless.

### Update 06 - Where This Work Nearly Went
- The first round was written into a git worktree under `.claude/worktrees/`, which SketchUp never loads - the repository *is* the live plugin folder, and SketchUp only scans that folder's root. **Reload Plugin Data** was correctly re-requiring unchanged files the whole time, which read as a broken reload. Everything now sits in the live folder.
- Adding a *new* JS file changes DialogManager's inline list, so the dialog must be closed, **Reload Plugin Data** pressed, and only then reopened. `StoneworkGenerator` checks `typeof shapeApi.na_dressRing === 'function'` and falls back to clean blocks, so a stale blob degrades rather than throwing.
- Sub-devlog: `10__PluginModules/20__SourceCode__FacePatternGenerator/Na__Noble3dModellingTools__FacePatternGenerator__DEVLOG__.md` (module versions 0.6.3 and 0.6.4).

### Validation Checklist
- [x] All JS passes `node --check`; the dialog blob assembled exactly as `DialogManager.na_render_html` builds it (19 scripts) evaluates clean and drives through a DOM stub.
- [x] Bevel tangent points land at exactly the radius asked for (10, 25, 40mm); a bevel larger than the stone is clamped, keeps positive area, stays inside the block.
- [x] Bevel + erosion lies inside the bevel-only ring, which is what proves the bevel ran first.
- [x] Erosion monotone across 0/10/25/40/60/80/100%: always bites deeper, always removes more area, never exceeds the amplitude.
- [x] Nothing leaves the face - zero points more than 0.01mm off the outline on an L-shaped face and a face with an opening, at two dressing levels.
- [x] No two stones touch at any roughness: closest approach 15.00 / 7.15 / 5.15mm at 0 / 50 / 100%, against a 15mm nominal joint.
- [x] Coursed offsets translate every surviving stone exactly, at +37, +150, -220, +1000.5, +90 and -310mm.
- [x] Face fully covered - coursed and uncoursed, corner and centred setting-out.
- [x] Junk values (`NaN`, `Infinity`, text, empty, negative, out-of-range) on roughness, bevel, both offsets and the seed all still draw finite rings.
- [x] Density hides on Continuous, appears on Artistic, hides again, and still reports 50 while hidden - Stonework and Brickwork.
- [x] All seven patterns still generate from their own defaults; the six untouched ones are unchanged.
- [x] Segment budget measured against the 75,000 apply ceiling; the status line warns and names the knobs when a wall goes over.
- [x] Live dialog: Coursed Rough at roughness 97% / bevel 17mm renders tumbled stone against a real face.
- [ ] Live dialog: **Apply to Face** with dressing on - check the group, the edge count and a single undo.
- [ ] Live dialog: **Download DXF** with dressing on.
- [ ] Live dialog: Offset X / Y dragged on Coursed (should slide) and Uncoursed (repacks per 500mm step).

### Status
**Preview exercised in SketchUp.** Apply and DXF with dressing enabled are not yet confirmed in-app.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.5 - 09-Sep-2026 - Mega Explode

### Update 01 - New Feature Module: Mega Explode
- Entity Utils gains **Explode Tools** with **Mega Explode**: recursively explodes every nested group and component in the current selection, including mixed sibling stacks.
- Dedicated HtmlDialog with live selection stats (groups, components, depth, faces, edges, tags, materials) and an in-dialog confirm modal before the explode runs.
- Cleanup toggles are all off by default: move exploded geometry to Untagged (Layer0), strip materials to Default, delete faces and surfaces, delete hidden geometry, unlock locked containers first, and purge unused definitions / materials / tags.
- Sub-devlog: `10__PluginModules/30__SourceCode__MegaExplode/Na__Noble3dModellingTools__MegaExplode__DEVLOG__.md` (module version 1.0.1).

### Update 02 - Hang With Every Cleanup Toggle On
- Live run with every toggle on froze SketchUp. Not expected cost: four bugs stacked after explode.
- Hidden delete called `all_connected` on every remaining face and edge, so each call walked the parent mesh.
- Surface walk treated hidden edges as soft/smooth joins and queued neighbours without a seen-check, so the flood could cover the whole model.
- Survivors were added to the selection one by one, and the live selection observer kept walking stats on every explode mutation.
- Fix: remaining ents and queued containers are deduped by `entityID`; hidden delete only inspects remaining ents and each remaining face's own edges; surface walk is soft/smooth only, marks faces seen before enqueue, and caps at 250,000 faces; reselect adds in batches of 500; the dialog detaches the selection observer for the explode, then reattaches.

### Validation Checklist
- [x] Registry JSON parses; command, button and hotkey binding resolve.
- [x] Module loader, command router and reload-manager dialog reset wired.
- [x] UiBridge.js passes `node --check`.
- [x] Dialog opens from Entity Utils > Explode Tools; search finds "explode".
- [x] Recursive explode of mixed nested stacks is one undo step.
- [ ] Locked containers skipped unless unlock is on.
- [ ] Untagged / strip / purge only run when their toggles are on.
- [ ] Reload Plugin Data, then retest a nested selection with every cleanup toggle on (1.0.1 hang fix).

### Status
**Exercised in SketchUp.** Feature is live; the all-toggles hang is patched in module 1.0.1. Reload Plugin Data before retesting that path.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.4 - 31-Aug-2026 - Face Pattern Generator: Floor Tiling Setting-Out Offset

### Update 01 - Offset X / Offset Y
- Floor Tiling gains **Offset X (mm)** and **Offset Y (mm)** beneath Setting Out: a slider for dragging and a box for typing an exact value, either sign, so a joint can be pulled onto a corner. Slider travel is +/-1500mm; the box accepts +/-20000mm for the rare case that needs more.
- Applied in pattern space, so a rotated layout nudges along its own grid rather than across it. At 0 degrees rotation X and Y read exactly as they look on screen.

### Update 02 - DynamicUI Gains a Slider Control Type
- Third control type alongside number and select: a range paired with a number box, both driving one value, kept in step in both directions. The box keeps the field id so `na_getValues` and the `applies` preset mechanism are untouched; `slider_min` / `slider_max` set the range travel independently of the box limits.
- No existing pattern uses it, so the other six panels are unchanged.
- Sub-devlog: module version 0.6.2.

### Validation Checklist
- [x] Offsets move every vertex by exactly the amount asked, at fractional and negative values.
- [x] Gapless at six offsets across all seven bonds: 100% area, zero overlaps, zero gaps.
- [x] Offset periodic on each layout's own lattice; a 45 degree layout nudges along its own axis.
- [x] Junk values (`NaN`, `Infinity`, text, empty) fall back to 0 rather than emptying the preview.
- [x] Slider/box sync both ways; presets still write correctly; RectClip regression and all other suites still pass.
- [ ] Dragged in the live dialog.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.3 - 31-Aug-2026 - Face Pattern Generator: Face Basis Cannot Collapse Silently

### Update 01 - Face Arriving as 0.0mm x 0.0mm
- Reported straight after 0.8.2: the dialog accepted a face but showed **Face bounds: 0.0mm × 0.0mm** with an empty preview.
- Cleared the dialog JavaScript first — the assembled script blob was run against a DOM stub with a healthy payload and read back the correct bounds with all seven patterns rendering. A payload whose outline collapses to `[0, 0]` reproduces the reported readout exactly, so the outline arrives collapsed rather than being mishandled. `FaceData__.rb`, which builds it, was untouched by 0.8.2.
- Cause in the code: `Geom::Vector3d#normalize!` leaves a zero-length vector unchanged instead of raising, so a degenerate axis seed propagated silently into a zero basis, projecting every vertex onto `[0, 0]`.

### Update 02 - Hardening
- Every axis now goes through `na_unit_vector` (nil, never a zero vector) and the finished frame is checked for orthonormality before use; a basis that cannot be built is a refusal with a message.
- Horizontal faces — the branch every floor takes — now seed X from the longest outer edge, then world X, then world Y, so a slab always yields a valid frame. The original 0.001 pitched/horizontal branch point is preserved deliberately.
- `BuildSelectionPayload` rejects a projected outline smaller than 0.001mm in both directions rather than passing a zero-size face to the dialog.
- Sub-devlog: module version 0.6.1.

### Validation Checklist
- [x] 20,041 face orientations: new basis identical to old wherever old was valid; recovers in the two degenerate cases where old returned nil.
- [x] Ruby block-balance check clean; JS suites and the byte-identical RectClip regression all still pass.
- [ ] `fpg_face_diagnostic.rb` run on the offending face to confirm the root cause.

### Status
**Root cause not yet confirmed on the specific face.** The synthetic sweep never
made the old code collapse — it returned nil instead — so the collapse depends on
live-model behaviour the harness cannot reproduce. The hardening turns a silent
zero into either a recovery or a named error either way.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.2 - 31-Aug-2026 - Face Pattern Generator: Floor Tiling Pattern

### Update 01 - Seventh Pattern Type: Floor Tiling
- Face Pattern Generator gains a **Floor Tiling** pattern for tiled floors and paving: one tile size, one named bond, drawn as a hatch across the selected face. It is the deterministic counterpart to Patio, which randomly packs six weighted module sizes.
- Tile size from presets (300x300, 450x450, 600x600, **600x400**, 900x600, 1000x500, 1200x600, 1200x200 plank, 600x100 and 280x70 parquet blocks, 200x100 paver) or free length and width; editing either number flips the preset to Custom.
- Bonds: Stack (grid, straight in line), Running / Brick 1/2, Running 1/3, Running 1/4, Diagonal Grid 45°, Herringbone square to face, Herringbone 45°, Basketweave. Each preset writes a course offset and a pattern rotation that both stay editable, so any offset percentage and any angle is reachable by hand.
- **Joint defaults to 0** — a gapless hatch, tiles sharing edges — and can be raised for a real grout joint at detail stage. Setting out is centred on the face by default so perimeter cuts balance.

### Update 02 - Supporting Changes
- New file `02__PatternGenerators/Na__FacePattern__FloorTilingGenerator__.js`. No Ruby builder: units are plain polylines, so Apply reuses the generic `GeometryBuilder.ApplyPolylines` path and the Ruby `RectClip` mirror is untouched.
- `Na__FacePattern__RectClip__.js` generalised from axis-aligned rectangles to any convex unit (`na_clipUnitPolygon` / `na_unitPolygonPolylines`), which rotated and herringbone units need; the shared window / opening / full-cover logic now lives in one helper. Output verified byte-identical to the committed version for all five existing patterns across four face shapes with trim on and off.
- `Na__FacePattern__DynamicUI__.js` gains a `showWhen` field descriptor for conditional controls; no existing pattern uses it.
- Sub-devlog: `10__PluginModules/20__SourceCode__FacePatternGenerator/Na__Noble3dModellingTools__FacePatternGenerator__DEVLOG__.md` (module version 0.6.0).

### Validation Checklist
- [x] Dialog script blob assembles as `DialogManager` builds it and evaluates without error; DOM-stub run covers preset writes, custom flip-back, bond presets and `showWhen`.
- [x] 100.000% area coverage, zero overlaps, zero gaps on all eight bonds over rectangular, concave L-shaped and holed faces, and at eight pattern rotations.
- [x] Herringbone gapless at eight tile proportions, not just the classic 2:1.
- [x] No regression: 40 generator/face/trim combinations byte-identical to `HEAD`.
- [ ] Apply and DXF export exercised on a real face in SketchUp.

### Status
**Written and statically verified; not yet exercised in SketchUp.** Apply goes
through the already-proven generic polyline path, but the live round trip has
not been run.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.1 - 30-Aug-2026 - Paint Deep Nested Faces: Default Material Strip Mode

### Update 01 - The Default Material Is nil, Not a Named Material
- SketchUp has **no Material object and no name string for the Default swatch**. The API represents it as `nil` throughout: `Materials#current` returns `nil` when Default is picked, and `face.material = nil` *is* how the default gets applied. There is no `"[Default]"` to look up.
- The bracketed-name quirk that looks like an under-the-hood default name is a different thing — library materials carry names like `[Color A01]` in `#name` while `#display_name` strips the brackets.
- v0.8.0 wrongly read a nil current material as "nothing selected". It is a first class choice and now arms the tool in strip mode.

### Update 02 - Strip Mode
- Default selected clears both sides of every face reached, through the same traversal and the same painter — stripping deep nested faces is a mode, not a second tool. `back_face_rule` gains a third value, `strip_both`.
- The dialog switches verb throughout: **Default** badge, "faces to strip", "Strip 4,539 Faces", and a result line reading "Stripped 4,539 faces back to the default material (front and back both cleared)."
- The Default swatch is drawn as SketchUp draws it — front face colour split diagonally against back face colour, read live from `rendering_options['FaceFrontColor']` and `['FaceBackColor']`, so it tracks the model style.

### Update 03 - Library Material Crash Guard
- Found while researching the above: `Materials#current` returns a material **not in the model** when a swatch is clicked in a material library rather than In Model, and **applying it to an entity BugSplats SketchUp**. v0.8.0 would have hit this the first time a library swatch was used.
- The payload now carries an `in_model` flag so the dialog warns before you commit, and the paint path resolves the material inside the undo operation: use it as is if in-model, reuse a same-named model material if one exists, otherwise copy it in (name, colour, alpha, texture, texture size).
- If the copy cannot be made — built-in textures can return a bare filename with no path — nothing is painted and the message says to paint one face with the Paint Bucket first. A clean refusal rather than a silent colour-only stand-in for a textured material.
- Sub-devlog: module version 1.1.0.

### Validation Checklist
- [x] Ruby files pass the block-balance check; `UiBridge__.js` passes `node --check`.
- [x] Every payload key the JS reads is produced by the probe.
- [x] `Texture#size=` confirmed to accept `[width, height]` against the API docs.
- [ ] Default swatch shows the two-tone preview and strips front and back in one undo step.
- [ ] Library swatch warns, then copies into In Model on paint without crashing.

### Status
**Written and statically verified; not yet exercised in SketchUp.** The API
behaviour above is from the official docs and community sources, not a live run.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.8.0 - 30-Aug-2026 - New Module: Paint Deep Nested Faces

### Update 01 - New Feature Module: Paint Deep Nested Faces
- The face counterpart to the standalone **Na Edge Util - Paint Deep Nested Edges** plugin. Paints every face inside the current selection with the material held in the SketchUp Materials tray, at any nesting depth, and never touches an edge.
- New module at `10__PluginModules/29__SourceCode__PaintDeepNestedFaces/`, ten files, largest 479 lines.
- Sub-devlog: `10__PluginModules/29__SourceCode__PaintDeepNestedFaces/Na__Noble3dModellingTools__PaintDeepNestedFaces__DEVLOG__.md` (module version 1.0.0).

### Update 02 - Live Material Preview, No Library
- This first iteration reads `Sketchup::Materials#current` only — the swatch last clicked in the Materials window — and previews its colour, opacity and name. No SSOT palette is involved yet; library mode is architected for but deliberately deferred.
- A `Sketchup::MaterialsObserver` keeps the preview live: `onMaterialSetCurrent` for picking a new swatch, `onMaterialChange` for editing the colour or opacity of the one already held. Both callbacks ignore their arguments and re-read from the model, because the API documents that `onMaterialSetCurrent` can be handed a nil `materials` and that the material passed to `onMaterialRemove` must not be touched.
- The swatch renders over a checkerboard so alpha reads at a glance. Textured materials show the average texture colour with a caption saying so.

### Update 03 - Deep Nesting Default On
- **On (default)** every face at every level below the selection. **Off** only the faces one level inside each selected container, nested containers below left alone and counted. Directly selected faces are painted in either mode.

### Update 04 - Front and Back Face Standard
- Driven by `Material#use_alpha?`. Opaque materials paint the front and strip the back to default; transparent materials paint both sides so glass reads correctly from either side. The painter asks the MaterialProbe for the verdict, so the applied rule cannot drift from the previewed one.

### Update 05 - Shared Definitions Reported Before You Commit
- Painting inside a component with five placements changes all five. The dialog states the shared definition count and how many other placements would change, before the button is pressed. Optional `Isolate shared components first` calls `make_unique` before descending; off by default, matching native SketchUp behaviour.

### Update 06 - Integration
- Material Utils gains a `Face Painting` group (tool_group_order 30) with two buttons: `Paint Deep Nested Faces` (dialog) and `Paint Faces With Active Material` (one-click repeat, no dialog, shortcut-friendly). Both hotkey-bindable.
- Router handlers, module loader slot 29, and a ReloadManager dialog reset so a hot reload detaches both observers rather than orphaning them.

### Validation Checklist
- [x] All Ruby files pass a block-balance check.
- [x] `UiBridge__.js` passes `node --check`.
- [x] Registry JSON parses; every button and hotkey binding resolves to a command.
- [x] Dialog HTML composes with both placeholders replaced.
- [ ] Dialog opens from Material Utils > Face Painting and previews the tray material.
- [ ] Swatch and back face rule follow a Materials tray change live.
- [ ] Opaque paints front and strips back; transparent paints both sides.
- [ ] Deep Nesting off paints one level only; edges untouched at every depth.
- [ ] Shared component warning matches the real placement count.
- [ ] One undo step reverses the whole paint.

### Status
**Written and statically verified; not yet exercised in SketchUp.** No Ruby
interpreter is available on this machine, so the Ruby was checked structurally
rather than executed. The unticked items above are the in-SketchUp confirmation
still to do.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.7.2 - 25-Aug-2026 - Face Pattern Generator: Trim to Face Edges

### Update 01 - Patterns Now Overshoot the Face and Cut Back to Its Perimeter
- Every tiling pattern previously placed only units that fitted wholly inside the face, so hips, valleys, verges and eaves were left with a ragged untiled band — most obvious on a hipped slate roof, where whole courses went missing up the hip.
- New `Trim to Face Edges` parameter on patio, brickwork, stonework, slate and rosemary, **on by default**. Off restores the old whole-units-only behaviour, which is still useful when uncut modules are wanted.
- New shared clipper `Na__FacePattern__RectClip__.js` with a Ruby mirror `...__FacePatternGenerator__RectClip__.rb`: Sutherland-Hodgman clips the face ring against each unit rectangle's four half-planes, so concave outlines clip correctly. Whole units still apply as component instances; only boundary units become trimmed loose edges.
- Sub-devlog: `10__PluginModules/20__SourceCode__FacePatternGenerator/Na__Noble3dModellingTools__FacePatternGenerator__DEVLOG__.md` (module version 0.5.0).

### Update 02 - Preview and DXF Rings Now Close
- `SvgPreview__.js` used `<polyline>` for every ring, leaving each rectangle a side short in the preview; `DxfExport__.js` wrote *n-1* LINE entities for an *n*-point ring. Both now close rings of three or more points, which matters most for trimmed offcuts whose closing edge is the trim line.

### Validation Checklist
- [x] Clipper geometry verified against hand-computed areas — hip rake, apex triangle, concave L-corner, hole straddle and full-containment cases all exact.
- [x] Trimmed vertices sit at distance 0.000mm from the face perimeter.
- [x] Coverage on a 15532 x 3411mm trapezoidal hip slope: slate 92.1% -> 100.0%, patio 80.1% -> 96.5%, rosemary 97.6% -> 100.0%.
- [x] Brick pieces never land inside a window opening on a wall face with two openings.
- [x] DXF closes a 4-point ring with 4 LINE entities and does not duplicate the closing edge on an already-closed 5-point ring.
- [ ] Apply on a live hipped roof in SketchUp fills the hip and reports both instance and trimmed counts.
- [ ] Trim off still applies whole slates only, matching the previous output.
- [ ] Rosemary base-thickness line follows trimmed tiles at the verge.

### Status
**Geometry verified outside SketchUp; not yet exercised in a live model.** The
Ruby clipper is a line-for-line mirror of the JavaScript one that was tested,
but no Ruby interpreter was available to execute it — the three unticked items
above are the in-SketchUp confirmation still to do.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.7.1 - 25-Aug-2026 - Scene Image Exporter: Windows Folder Writability Fix

### Update 01 - `File.writable?` Wrongly Rejected Documents and Downloads
- Exporting into `C:/Users/<user>/Documents` or `Downloads` failed with "Export folder is not writable". Both folders are writable; the guard was wrong.
- On Windows `File.writable?` maps to `_waccess(path, W_OK)`, which reports the read-only **file** attribute. For directories that attribute is a legacy marker Windows sets on shell folders carrying a `desktop.ini` customisation — verified locally, both folders report `Attributes: ReadOnly, Directory` while accepting writes normally.
- Replaced with a `na_folder_writable?` probe that writes a temp file into the target folder and removes it in an `ensure` block. Correct on Windows and macOS, and it additionally catches permission-denied shares, full disks and read-only mounts that `File.writable?` reports as fine.
- Failure message now names the folder and states what to check instead of asserting it is not writable.

### Update 02 - Misc Utils Ordering
- **Image Export** group `tool_group_order` 5 -> 20, so Scene Image Exporter renders second, below Image Tools > Image Viewer.

### Validation Checklist
- [x] Documents and Downloads are both accepted as export folders. **Confirmed 25-Aug-2026.**
- [x] No `.na_scene_exporter_probe_*.tmp` files remain after a run — Documents, Downloads and Desktop all clean, so the `ensure` cleanup fires.
- [x] Misc Utils lists Image Viewer first, Scene Image Exporter second.
- [ ] A genuinely unwritable folder still reports a clear failure and does not start a run. *(not yet exercised - no unwritable target tested)*

### Status
**Confirmed working in live use, SketchUp 2026, 25-Aug-2026.** First end-to-end
export run completed successfully after the writability fix.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.7.0 - 25-Aug-2026 - New Module: Scene Image Exporter

### Update 01 - New Feature Module: Scene Image Exporter
- New module at `10__PluginModules/27__SourceCode__SceneImageExporter/`, surfaced as **Misc Utils > Image Export > Scene Image Exporter** and exposed to hotkeys. Replaces the animation-export workaround for getting images out of SketchUp: tick the scenes you want, pick a preset, export.
- Wired through `ModuleLoaders__Main__.rb`, `PublicAPI__CommandRouter__.rb` (`scene_image_exporter` handler key), the UI command registry (command + button + hotkey binding), and `ReloadManager` dialog reset.
- Sub-devlog: `10__PluginModules/27__SourceCode__SceneImageExporter/Na__Noble3dModellingTools__SceneImageExporter__DEVLOG__.md`

### Update 02 - Scene Ticks and Export Settings Serialised to a Model Dictionary
- Scene tick state and every export setting are written to a `Na__SceneImageExporter` attribute dictionary on the model, following the plain-string-per-key pattern used by `Na__ComponentEditorTools::Na__LibrarySerializer` so each key stays readable in SketchUp's native attribute inspector. A 30-scene model with 10 ticked reopens with the same 10 ticked.
- Writes run inside a transparent operation, so remembering settings never pollutes the undo stack. Stored scene names are filtered against the live page list on load, so renamed or deleted scenes drop out rather than leaving phantom ticks.

### Update 03 - Export Presets and Render Overrides
- Eleven presets (Standard 4K default, Draft 1080, Presentation 2K, Line Heavy 4K, Fine Line 4K, Transparent 4K, Print A3/A4 @300dpi, Web JPG 2K, Maximum 8K, Custom), ten height steps to the documented 16000 px `write_image` ceiling, and ten aspect modes including live viewport match and A-series.
- Line weight is driven by the `write_image` `:scale_factor` option (SketchUp 2019.2+), which scales edge width, profile weight, text height, arrow heads and stipple patterns. Anti-aliasing is hard-wired on.
- Seven tri-state render overrides (profiles, edge extensions, screen text, dimensions, section plane markers, watermarks, model axes) applied per scene and restored afterwards.

### Update 04 - Batch Run Mechanics
- Scene transitions are suppressed for the run via `model.options['PageOptions']['ShowTransition']`, then restored — this is what turns a 30-scene batch from a fly-through into an instant sequence.
- The run is a chained `UI.start_timer` at two ticks per scene (activate + override, then capture), which keeps the progress bar live, makes Cancel work between scenes, and stops a scene capturing with the previous scene's camera.
- OS folder picker, three overwrite policies (overwrite / skip / numbered suffix), token-based filenames defaulting to `{{ModelName}}__{{SceneName}}__{{Date}}__`, and a per-scene failure log that lets one bad scene fail without aborting the rest.

### Validation Checklist
- [x] Scene Image Exporter button appears under Misc Utils > Image Export.
- [x] Export writes one file per ticked scene. **Confirmed 25-Aug-2026** (see 0.7.1 - required the writability fix first).
- [x] Reload Plugin Data loads the new module and re-renders the dialog without errors.
- [ ] Scene ticks and export settings survive a save / close / reopen cycle.
- [ ] Presets update size, format, line weight and transparency together; manual edits flip the selector to Custom.
- [ ] Line weight multiplier visibly changes edge thickness across its range.
- [ ] Active scene, rendering options and transition setting are restored after every run.

Remaining unticked items are not known failures — they simply have not been
exercised yet. The persistence round-trip is the one most worth confirming, as
it is the whole point of the module.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.6.4 - 28-Jul-2026 - Face Pattern Generator: Rosemary Base Thickness + Side Gap Default

### Update 01 - Rosemary Tile Refinements
- New `Base Thickness (mm)` field (default 10, min 0, max 30) draws the visible tile end as a second line above each course's bottom edge — in both the SVG preview and the applied component definition (definition names now include the base value). Set 0 to disable.
- Rosemary Side Gap / Shunt default changed from 1.5mm to 0mm; the 1.5mm Rosemary linear-cover figure remains as the field hint.
- Sub-devlog: `10__PluginModules/20__SourceCode__FacePatternGenerator/Na__Noble3dModellingTools__FacePatternGenerator__DEVLOG__.md`

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.6.3 - 28-Jul-2026 - Face Pattern Generator: Rotate 90° Face Canvas Button

### Update 01 - Rotate the Face Canvas for Cross-Slope Coursing
- New `⟳ Rotate 90°` toolbar button beside **Refresh Face** in the Face Pattern Generator dialog. Each press rotates the face canvas 90° clockwise in the SVG preview and regenerates the pattern vectors to suit — fixes faces where the auto-derived up-slope axis runs the courses the wrong way.
- Apply stays exact under rotation for all six patterns: polyline patterns round-trip the rotated basis through GeometryBuilder, and the slate/rosemary builders apply the matching in-plane basis rotation (`rotation_steps` in the payload) before placing component courses. Rotation state resets whenever a fresh face is loaded via Refresh Face.
- Sub-devlog: `10__PluginModules/20__SourceCode__FacePatternGenerator/Na__Noble3dModellingTools__FacePatternGenerator__DEVLOG__.md`

### Validation Checklist
- [ ] Rotate 90° button appears beside Refresh Face and cycles 90° → 180° → 270° → 0°.
- [ ] Face outline visibly rotates clockwise in the preview each press and the pattern re-tiles to the new orientation.
- [ ] Apply to Face after rotating places patio/brick/stone/shrub linework matching the rotated preview.
- [ ] Apply to Face after rotating places slate/rosemary component courses matching the rotated preview (no mirroring).
- [ ] Refresh Face resets the rotation to 0°.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.6.2 - 28-Jul-2026 - Face Pattern Generator: Rosemary Plain Tile Roof

### Update 01 - New Pattern Type: Rosemary Tile Roof (British Plain Tiles)
- Face Pattern Generator gains a sixth pattern type for British plain tile (Rosemary style) roofs alongside the existing Slate Roof pattern.
- UK plain tile presets: 265x165mm at 65mm headlap (100mm max gauge, default), 75mm headlap (95mm gauge), and 85mm headlap (90mm gauge), plus Custom; default 1.5mm side shunt matches the Redland Rosemary 166.5mm linear cover.
- New files: `02__PatternGenerators/Na__FacePattern__RosemaryRoofGenerator__.js` (SVG preview) and `Na__Noble3dModellingTools__FacePatternGenerator__RosemaryBuilder__.rb` (applies `Na__FacePattern__RosemaryTile__<width>x<gauge>` component instances in a `Na Face Pattern - Rosemary` group).
- Wired through `UiConfig__.js`, `AppCore__.js`, `DialogManager__.rb`, `Loader__.rb`, `UiLayout__.html`, and the UI command registry tooltip/group description.
- Sub-devlog: `10__PluginModules/20__SourceCode__FacePatternGenerator/Na__Noble3dModellingTools__FacePatternGenerator__DEVLOG__.md`

### Update 02 - Live Preset Selects and Apply Safety Guards (Rosemary + Slate)
- DynamicUI select fields gained a generic `applies` map: choosing a preset now writes its dimensions into the linked number fields, and editing a linked field flips the select back to Custom. Applied to both the new rosemary presets and the existing slate presets, which were previously inert (number-field values always won over the selected preset).
- Both roof builders now clamp side gap to >= 0 and reject non-positive tile/slate widths on Apply, closing a hand-typed-negative-value path that could infinite-loop the course placement inside an open operation and hang SketchUp.

### Validation Checklist
- [ ] Rosemary Tile Roof appears in the Pattern Type dropdown and builds its parameter panel.
- [ ] Preview regenerates on parameter change with half-bond staggered 165mm-wide courses at 100mm gauge (default preset).
- [ ] Apply to Face places rosemary tile component instances in one undo step.
- [ ] Download DXF exports the rosemary preview linework.
- [ ] Reload Plugin Data loads the RosemaryBuilder without errors.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.6.1 - 10-Jul-2026 - Nested Edge State Tools

### Update 01 - New Tool Group: Nested Edge State (Four One-Click Commands)
- Added four Pattern A one-shot commands at `10__PluginModules/26__SourceCode__NestedEdgeStateTools/` for recursively updating edge properties inside the current selection:
  - **Hide Nested Edges** — sets `edge.hidden = true`
  - **Unhide Nested Edges** — sets `edge.hidden = false`
  - **Unsmooth Nested Edges** — sets `edge.smooth = false`
  - **Unsoften Nested Edges** — sets `edge.soft = false`
- Refactored the original prototype script into a modular 4-file split (`Mutator`, `Traversal`, `Run`, `Loader`) following Noble 3D Tools naming and single-responsibility conventions.
- Soft, Smooth, and Hidden are handled as independent SketchUp edge properties, matching Entity Info and the Ruby API semantics.
- Sub-devlog: `10__PluginModules/26__SourceCode__NestedEdgeStateTools/Na__Noble3dModellingTools__NestedEdgeStateTools__DEVLOG__.md`

### Update 02 - Safe Recursive Editing Behaviour
- Accepts directly selected edges, groups, and component instances; recursively walks nested containers with locked-container skipping, depth/cycle guards, and mutation preflight.
- Calls `make_unique` only on branches that actually require a state change, and uniquifies the active editing path when the user is inside an open group/component so unselected shared instances are not affected.
- Uses short-lived attribute tokens to remap the active-level selection after `make_unique`, then removes the temporary dictionary entirely before commit.

### Update 03 - Registry, Router, and Loader Wiring
- Registered four commands, four buttons (`Geometry Tools` > `Nested Edge State`, tool_group_order 45), and hotkey bindings in the JSON-driven UI command registry.
- Wired handlers and module load paths through `Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb` and `Na__Noble3dModellingTools__ModuleLoaders__Main__.rb` (slot 26).

### Validation Checklist
- [x] All four commands appear in Noble 3D Tools dialog under Geometry Tools > Nested Edge State.
- [x] All four commands appear in Extensions > Na__Noble3dModellingTools menu and are hotkey-bindable.
- [x] Selecting a group/component updates every nested edge for the requested property.
- [x] Locked nested containers are skipped and reported in the result message.
- [x] Shared component instances outside the selected hierarchy remain unchanged.
- [x] Each successful command is one Undo step; no-op runs abort cleanly.
- [x] Reload Plugin Data loads the module without errors.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.5.8 - 08-Jul-2026 - Select Similar Filter (Array Selection Tool)

### Update 01 - New Tool: Select Similar Filter
- New Pattern B sub-dialog tool at `10__PluginModules/25__SourceCode__SelectSimilarFilter/` for fast "select an array" workflows: select one or more reference faces/edges, open the dialog, and click **Select Similar** to select every other face/edge at the current editing level matching shape and size within a configurable mm threshold (default 10mm).
- Faces and Edges toggles default to on; matching is scoped strictly to `model.active_entities` (the current open group/component, or the model root), so arrays nested at any depth in the model hierarchy can be filtered without leaking into sibling or child containers.
- Face matching uses an orientation-invariant shape signature (vertex/hole count plus sorted outer-edge lengths within the mm threshold, with a relative-area shear guard) rather than a single area number, so same-area/different-shape faces are correctly rejected while panels varying slightly in both width and height are still caught. Curved faces fall back to an equivalent-side-length compare. Edge matching compares length directly.
- Live "Reference: N face(s), M edge(s) selected" readout via a dedicated `Sketchup::SelectionObserver`, matching the existing `UntagSpecificInSelection` live-dialog pattern.
- Sub-devlog: `10__PluginModules/25__SourceCode__SelectSimilarFilter/Na__Noble3dModellingTools__SelectSimilarFilter__DEVLOG__.md`

### Update 02 - Registry, Router, and Reload Wiring
- Registered command, button (`Selection Tools` > `Select Similar Filter`, tool_group_order 20), and hotkey binding in the JSON-driven UI command registry (`select_similar_filter`).
- Wired handler and module load paths through `Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb` and `Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`.
- Added `Na__SelectSimilarFilter__DialogManager__ResetDialog` and registered it in `Na__Noble3dModellingTools__CoreAppLogic__ReloadManager__.rb`'s `na_reset_feature_dialogs_after_reload`, mirroring the existing Image Viewer precedent, so every **Reload Plugin Data** click leaves a clean dialog state for fast iterative testing of the matching logic.

### Validation Checklist
- [ ] Tool appears in Noble 3D Tools dialog under Selection Tools > Select Similar Filter.
- [ ] Tool appears in Extensions > Na__Noble3dModellingTools menu and is hotkey-bindable.
- [ ] Selecting one panel from a repeated array and clicking Select Similar selects all matching panels, tolerant of small size variation within the threshold.
- [ ] Same-area but differently-shaped faces are not selected.
- [ ] Selection stays confined to the currently open group/component (or model root) and never crosses into nested sub-containers.
- [ ] Reload Plugin Data cleanly resets an open Select Similar dialog.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.5.7 - 01-Jul-2026 - Image Viewer Measurement Tools

### Update 01 - Canvas Measurement Overlay (Reference Scale + Dimensions)
- Added a fully self-contained measurement feature to the Image Viewer (`10__PluginModules/14__SourceCode__ImageCarousel/`) as a new dedicated file, `Na__Noble3dModellingTools__ImageCarousel__Measurement__.js`, kept deliberately separate from the base viewer logic.
- `Na__Noble3dModellingTools__ImageCarousel__UiBridge__.js` gained a small generic `window.Na__ImageViewer__Core` hook (`getCanvas`, `getCtx`, `getIndex`, `getRatio`, `imgToScreen`, `screenToImg`, `requestDraw`, `setPanEnabled`, `registerOverlay`, `onImageChanged`) so feature files can extend the viewer without touching its internals.
- Dimension endpoints are stored in image-space coordinates and projected to screen space through the shared `imgToScreen`/`screenToImg` transform (single-sourced from the existing pan/zoom/rotate math), so dimensions automatically pan, zoom, and rotate in lock-step with the image.
- `Measure` toolbar toggle: click two points to place a dimension line, with a live dashed rubber-band preview between clicks; `Esc` cancels the pending point or exits the mode.
- `Set Reference` toolbar toggle: draw a line of known real-world length, then type its value in a small overlay card. Parser (`Na__ImageViewerMeasure__ParseReference`) treats a bare number as millimetres and recognises `mm` / `cm` / `m` suffixes (e.g. `1345`, `1.35m`, `135cm`).
- Before a reference is set, dimension labels read as `#### units` (raw image-space pixel distance) to make clear the value is arbitrary; once a scale is set, all dimensions on that image relabel live in the reference's unit.
- Dimensions and scale are tracked per image index in memory for the session, so switching images preserves each image's own measurements independently.
- `Clear Dims` toolbar button wipes dimensions and the reference scale for the currently displayed image only.
- New CSS in `Na__Noble3dModellingTools__ImageCarousel__Styles__.css`: active-toggle button state, "has scale" indicator, transient hint banner over the canvas, and the reference-value input card.
- `Na__Noble3dModellingTools__ImageCarousel__DialogManager__.rb` now injects the new script via a `{{MEASUREMENT_SCRIPT}}` placeholder in `na_render_html`, alongside the existing stylesheet/bridge injection — no other Ruby changes were required since folder scanning and path handling were already decoupled from viewer rendering.

### Update 02 - Undo/Redo and Select/Delete for Dimensions
- Added snapshot-based undo/redo history to the Measurement feature, kept per image index (`na_undoByIndex` / `na_redoByIndex`, capped at 50 entries per image). Every mutating action (add, delete, clear, set-reference) pushes a full dims+scale snapshot before mutating and clears the redo stack.
- `Ctrl+Z` undoes and `Ctrl+Y` (or `Ctrl+Shift+Z`) redoes, guarded so the shortcuts do not fire while typing in the reference-value input. New `Undo`/`Redo` toolbar buttons mirror the shortcuts and auto-disable when their stack is empty.
- New `Select` toggle mode: clicking near a dimension line hit-tests screen-space distance to each line segment (`Na__ImageViewerMeasure__FindDimAt`) and selects the closest one within tolerance; the selected dimension renders in a distinct amber highlight with thicker strokes and endpoint handles.
- Selected dimension can be removed via the new `Delete` toolbar button or the `Delete`/`Backspace` key; `Esc` deselects first, then exits Select mode. Deletion pushes an undo snapshot, so it is itself undoable.
- Toolbar order finalised as: `Measure | Set Reference | Select | Delete | Undo | Redo | Clear Dims`.

### Validation Checklist
- [x] Dimension lines pan, zoom, and rotate together with the image via the shared image-space/screen-space transform.
- [x] Labels show `#### units` before a reference scale is set, and relabel into the reference's unit (mm/cm/m) once set.
- [x] Reference parser correctly reads bare numbers as mm and honours mm/cm/m suffixes.
- [x] Each image keeps its own dimensions and reference scale independently for the session.
- [x] Clear Dims only affects the currently displayed image.
- [x] Ctrl+Z / Ctrl+Y undo and redo add, delete, clear, and set-reference actions per image.
- [x] Individual dimensions can be selected by clicking their line and deleted via button or Delete/Backspace key.
- [x] No changes required to `FolderScanner`, `Run`, or `Loader` — feature is fully additive and isolated to its own file.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.5.6 - 24-Jun-2026 - Untag Specific In Selection (Tag Utils)

### Update 01 - Migration of Standalone Plugin to Noble 3D Tools Module
- Migrated standalone `Na__UntagSpecificInSelection__Main__.rb` (487-line monolith in Plugins root) into Noble 3D Modelling Tools as a fully modularised Pattern B sub-dialog tool at `10__PluginModules/22__SourceCode__UntagSpecificInSelection/`.
- New module folder created with 6 files following the SelectedHierarchyTagReporter split-file pattern:
  - `Na__Noble3dModellingTools__UntagSpecificInSelection__Loader__.rb`
  - `Na__Noble3dModellingTools__UntagSpecificInSelection__TagCollector__.rb`
  - `Na__Noble3dModellingTools__UntagSpecificInSelection__Untagger__.rb`
  - `Na__Noble3dModellingTools__UntagSpecificInSelection__SelectionObserver__.rb`
  - `Na__Noble3dModellingTools__UntagSpecificInSelection__DialogManager__.rb`
  - `Na__Noble3dModellingTools__UntagSpecificInSelection__Run__.rb`
- Sub-devlog: `10__PluginModules/22__SourceCode__UntagSpecificInSelection/Na__Noble3dModellingTools__UntagSpecificInSelection__DEVLOG__.md`

### Update 02 - Layer0 Hardcode Fix
- Replaced the hardcoded `"Layer0"` string comparison in the tag collector with an object-identity check against `model.layers[0]`. In SketchUp 2020+ the default untagged layer is named `"Untagged"`, not `"Layer0"`, meaning the original plugin was incorrectly offering `"Untagged"` as a removable tag.

### Update 03 - Recursive Tag Scan Fix
- Fixed a logical error in `TagCollector` where `na_recurse_into_container` was placed after the `next if layer == untagged_layer` guard, causing any group or component sitting on the Untagged layer to be skipped entirely — including all of its tagged children and grandchildren. Tag recording and recursion are now two independent unconditional steps per entity in the main loop.

### Update 04 - HtmlDialog Bridge Modernisation
- Replaced the legacy `window.location = 'skp:callback@'` URL scheme with the modern `window.sketchup.callback()` API throughout the dialog JavaScript.

### Update 05 - Live Selection Observer
- Added `Na__UntagSpecificInSelection__SelectionObserver` (`Sketchup::SelectionObserver` subclass) watching all four selection-change events: `onSelectionAdded`, `onSelectionBulkChange`, `onSelectionCleared`, `onSelectionRemoved`.
- Observer is attached to `model.selection` when the dialog opens and explicitly detached via `set_on_closed` to prevent stale callbacks after close.
- `HandleSelectionChanged` re-collects tags from the new selection and pushes one of three states to the dialog via `execute_script`: rebuilt checklist (`normal`), empty-selection notice, or no-tags notice — all without closing or reloading the dialog.

### Update 06 - Registry, Router, and Loader Wiring
- Registered command, button (`Tag Utils > Tag Operations`, tool_group_order 20), and hotkey binding in the JSON-driven UI command registry:
  - `untag_specific_in_selection` / `Untag Specific In Selection`
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Wired handler and module load paths through:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`

### Update 07 - Standalone Plugin Cleanup
- Deleted `Na__UntagSpecificInSelection__Main__.rb` from the Plugins root following successful testing of the migrated module. No companion loader or modules folder existed for the old plugin (it was a self-contained single file).

### Validation Checklist
- [x] Tool appears in Noble 3D Tools dialog under Tag Utils > Tag Operations.
- [x] Tool appears in Extensions > Na__Noble3dModellingTools menu and is hotkey-bindable.
- [x] Tag collector correctly finds tags at all nesting levels, including inside untagged containers.
- [x] Default untagged layer (model.layers[0]) is never shown in the checklist regardless of SketchUp version.
- [x] Dialog checklist updates live when the SketchUp selection changes while the dialog is open.
- [x] Empty selection and no-tags states show informative status banners in the dialog header.
- [x] Untag operation wraps in a single undoable step; abort fires cleanly on error.
- [x] Standalone `Na__UntagSpecificInSelection__Main__.rb` removed from Plugins root.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.5.5 - 17-Jun-2026 - Component Editor Tools Gallery & Index Visual Polish

### Update 01 - Gallery Card Taxonomy Chips
- Added **Category** and **Type** chips to every Gallery card, rendered as a vertical stack below the component name (Category → Type → Code, each as a full-width block chip with ellipsis truncation).
- Chips use a deterministic color hash (`na_chip_hash` in `UiBridge__.js`) mapping any name string to one of 10 distinct palette slots, so every unique category/type always renders in the same consistent color across both Gallery and Index.
- Shared utility exposed as `window.Na__ComponentEditorTools__ApplyChipColor(el, name)` — applies inline `background`, `borderColor`, and `color` from the palette.
- Folder/path line removed from gallery cards entirely (was wasting vertical space).

### Update 02 - Gallery Card Size & Code Chip Cleanup
- Gallery grid minimum card width widened from `140px` to `168px` (~20%) so thumbnails crop less and titles have more room before truncating.
- Trailing `__` delimiter stripped from code chip display text via `.replace(/_+$/, '')` — stored value is unchanged; `10_2120__` now displays as `10_2120`.

### Update 03 - Index Table Frozen Header
- Index table header now sticks to the top of the table scroll container (Excel-style frozen row).
- `naComponentEditor__IndexTableWrap` changed to `overflow: auto` with `max-height: calc(100vh - 160px)`, making it the definite vertical scroll container.
- `position: sticky; top: 0; z-index: 5` added to `.naComponentEditor__IndexTh`; solid `background: #f8f9fb` ensures headers remain opaque when scrolled.

### Update 04 - Index Category & Type Dropdowns Color-Coded
- Category and Type `<select>` elements in the Index table now receive the same dynamic palette color as the Gallery chips via `ApplyChipColor`, updated live when the user changes a value.
- Both selects carry `font-weight: 600` via CSS modifier classes; all color is applied as inline styles so every distinct category/type name gets a unique consistent color.

### Update 05 - Filter Dropdown Widths
- Category filter widened to `155px` (was `115px`) so long names like "Vale Garden Houses" are no longer clipped.
- Type filter set to `130px`; Folder filter retained at `115px`.
- Width rules now cover both Gallery (`GalleryCategoryFilter` etc.) and Index (`IndexCategoryFilter` etc.) filter dropdowns in a single paired rule.

### Validation Checklist
- [x] Gallery cards show Category chip (green or unique palette color), Type chip, Code chip stacked vertically.
- [x] Same category name always maps to the same color in both Gallery chips and Index dropdowns.
- [x] Code chips display without trailing `__`.
- [x] Index table header stays visible and pinned when scrolling a long component list.
- [x] Index category and type dropdowns update color live when a new value is selected.
- [x] "Vale Garden Houses" (and other long names) visible in full in the category filter dropdown.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.5.4 - 17-Jun-2026 - Component Editor Tools Settings & Gallery UX

### Update 01 - Settings Tab Collapsible Sections
- **Library Exclusions** — the standalone Blocked Folder Names panel replaced with a collapsible `<details>/<summary>` disclosure panel containing two nested subsection cards: **Folder Exclusions** (existing behaviour) and new **File Exclusions** (exact basename match anywhere in the library tree). Collapsed by default, positioned after Plugin Maintenance.
- **Component Categories & Types** — taxonomy management panel wrapped in the same disclosure pattern; collapsed by default.
- New CSS region for disclosure/subsection styling; chip classes reused for both exclusion lists.
- Full file-exclusion stack: `UserConfig__.rb` stores `blocked_file_names`, `Scanner__.rb` filters via `BlockedFile?`, `DialogManager__.rb` registers add/remove callbacks, `UiBridge__.js` exposes bridge functions, `Tab__Settings__.js` renders chips via shared renderer.

### Update 02 - Gallery Header Panel Removed
- Removed the "Component Gallery" panel section (heading + status message + Load/Reload button) from the top of the Gallery tab. Grid now occupies the full tab body.
- **Reload Selection** header button repurposed as **Reload Library** (calls `RefreshLibrary` with confirm prompt).
- **Update Component** header button also guarded with a confirm prompt to prevent accidental triggers.
- Dead code removed from `Tab__Gallery__.js`: `na_gallery_message` helper, `msg_el` block, `na-gallery-btn-load` listener.
- Sub-devlog: `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`

### Validation Checklist
- [x] Both disclosure panels collapse/expand correctly; settings layout clean.
- [x] File exclusions work end-to-end: chip → config → scanner → gallery/index filtered.
- [x] Gallery opens to bare grid; auto-load fires on tab activate.
- [x] Both confirm guards prevent accidental triggers.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.5.3 - 17-Jun-2026 - Component Editor Tools Index UX Improvements

### Update 01 - Index Tab Filter Bar (Matches Gallery)
- Added the same 4-control filter bar (Folder, Category, Type, Search) to the Index tab, displayed in the tab action bar whenever Index is active — mirroring the existing Gallery filter mechanism exactly.
- `TabRouter__.js` — added `naComponentEditor__TabBar--indexActive` class toggle alongside existing `galleryActive`.
- `Tab__Index__.js` — new DOM helpers, taxonomy helpers, populate functions (`na_populate_index_folder_filter`, `na_populate_index_category_filter`, `na_populate_index_type_filter`); `na_rebuild_table` extended to apply folder/category/type filters; `na_render_index` populates all three on data arrival; `na_bind_events_once` binds change listeners; `SetTaxonomy` repopulates index dropdowns.
- `UiLayout__.html` — `naComponentEditor__IndexFilters` div added to tab bar nav; text input removed from index panel toolbar (moved to tab bar).
- `Styles__.css` — `IndexFilters` show/hide rules and sizing (matching GalleryFilters pattern).
- Sub-devlog: `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`

### Update 02 - Index Panel Header Removed
- Removed the "Component Index" panel section (heading, subheading, Load/Reload + Collapse All toolbar) that wasted vertical space at the top of the Index tab.
- Load/Reload and Collapse All buttons moved into the `IndexFilters` bar in the tab action bar, separated by a thin vertical divider.
- `na-index-message` retained as a hidden `<span>` so the JS null-check continues to work.

### Update 03 - Open Component File Action
- New **Open** button added to each Index row's Actions cell. Clicking it opens the row's `.skp` file in a new SketchUp instance using the OS default file association (`start` on Windows, `open` on macOS).
- `Tab__Index__.js` — Open button appended after Insert in `na_build_actions_cell`.
- `UiBridge__.js` — `Na__ComponentEditorTools__OpenComponentFile` bridge function and window export.
- `DialogManager__.rb` — `na_componenteditortools_open_component_file` callback; validates path exists, pushes status, defers shell call via `UI.start_timer(0.0, false)`.

### Validation Checklist
- [x] Index filter bar shows on Index tab, hides on all other tabs.
- [x] Folder dropdown populated from scanned `relative_dir` values; Category/Type from taxonomy.
- [x] Filters combine with text search; category change cascades type dropdown.
- [x] Load/Reload and Collapse All accessible from tab bar in Index mode.
- [x] Open button launches .skp in new SketchUp instance without affecting current session.

## -----------------------------------------------------------------------------

## Na Noble3d Modelling Tools | Version 0.5.2 - 17-Jun-2026 - Component Editor Tools Library Manager Expansion

### Update 01 - Major Feature Expansion: Component Library Manager
- Expanded **Component Editor Tools** (`21__SourceCode__ComponentEditorTools`) from a selection-only inspector into a full **Component Library Manager** with Gallery and Index tabs, disk-backed library scanning, thumbnail caching, and click-to-place insertion — while retaining the original Overview / Attributes / Thumbnail / Settings workflow for the active selection.
- New **Gallery** tab: searchable thumbnail grid with folder, category, and type filters; card click launches drawing-axis placement tool.
- New **Index** tab: sortable/filterable table of all library `.skp` files; double-click inline editing for Code, Gallery Name, Definition Name, File Name, Folder, and Description; cascading Category and Type dropdowns; drill-down edit panel for Notes and custom dictionary fields.
- New **Settings** extensions: components library folder path, Refresh Library, folder/file exclusion lists, and editable **Category → Type** taxonomy with **Populate from Standards** (reads local SSOT Tags file).
- Per-component metadata stored in each definition's `Na__ComponentLibrary` attribute dictionary (`code`, `gallery_name`, `notes`, `category`, `type`, plus user custom fields) — travels with the `.skp` and survives cache reloads.
- Sub-devlog: `10__PluginModules/21__SourceCode__ComponentEditorTools/Na__Noble3dModellingTools__ComponentEditorTools__DEVLOG__.md`

### Update 02 - New Module Files and Subsystems
- `07__UserData/` — user config JSON and category taxonomy JSON.
- `01__AppCore/Na__ComponentEditorTools__AppCore__UserConfig__.rb`
- `01__AppCore/Na__ComponentEditorTools__AppCore__Taxonomy__.rb`
- `08__LibraryManager/` — Scanner, Extractor, Serializer, Editor, PlacementTool.
- `05__UserInterface/Na__ComponentEditorTools__Tab__Gallery__.js`
- `05__UserInterface/Na__ComponentEditorTools__Tab__Index__.js`
- Extended: `DialogManager__.rb`, `PathResolver__.rb`, `UiBridge__.js`, `UiLayout__.html`, `Styles__.css`, `Tab__Settings__.js`, `AppCore__Main__.rb`.

### Update 03 - Index Tab Toolbar Polish (UI Bug Fixes)
- Fixed tab button squishing in Index mode: `flex-shrink: 0` and `white-space: nowrap` added to `.naComponentEditor__TabButton`; `flex-shrink: 0` on `.naComponentEditor__TabDivider` (`Styles__.css`).
- "Load / Reload" and "Collapse All" action buttons moved out of the filter row into the right-hand header actions area, in a new `.naComponentEditor__IndexActions` wrapper shown only when Index tab is active. Existing auditing-tab buttons wrapped in `.naComponentEditor__AuditingActions`. `TabRouter__.js` drives both groups' visibility.
- Sub-devlog: **Version 0.5.1**.

### Validation Checklist
- [x] Settings: browse library folder, Refresh Library, manage blocked folders/files.
- [x] Gallery: load library, search/filter by folder/category/type, click-to-place component.
- [x] Index: sort/filter table, double-click edit cells, category/type dropdowns save to `.skp`.
- [x] Index: Load/Reload and Collapse All buttons positioned cleanly in right header, separate from filters.
- [x] Library data persists in `Na__ComponentLibrary` dict; cache keyed by path + mtime.
- [x] Taxonomy editable in Settings; seedable from SSOT Tags standards file.
- [ ] Bulk category/type assignment across multiple components (future).
- [ ] Phase 2 cleanup: remove standalone `Na__ComponentEditorTools` from Plugins root.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.5.1 - 16-Jun-2026 - Component Editor Tools Migration (Entity Utils)

### Update 01 - Component Editor Tools Migrated as Self-Contained Sub-Dialog Module
- Migrated the standalone `Na__ComponentEditorTools` plugin into Noble 3D Modelling Tools as a self-contained sub-dialog module (`21__SourceCode__ComponentEditorTools`), following the same pattern as FacePatternGenerator, ImageCarousel, and SelectedHierarchyTagReporter. The dialog opens as an independent `UI::HtmlDialog` with 4 tabs (Overview, Attributes, Thumbnail, Settings) and a live `SelectionObserver`, launched from the Entity Utils tab.
- New module folder `10__PluginModules/21__SourceCode__ComponentEditorTools/`:
  - `Na__Noble3dModellingTools__ComponentEditorTools__Loader__.rb` (thin Noble 3D entry point)
  - `01__AppCore/Na__ComponentEditorTools__AppCore__Main__.rb`
  - `01__AppCore/Na__ComponentEditorTools__AppCore__PathResolver__.rb`
  - `01__AppCore/Na__ComponentEditorTools__AppCore__UiBridge__.rb`
  - `01__AppCore/Na__ComponentEditorTools__AppCore__SelectionObserver__.rb`
  - `01__AppCore/Na__ComponentEditorTools__AppCore__DialogManager__.rb`
  - `01__AppCore/Na__ComponentEditorTools__AppCore__PluginReloader__.rb`
  - `02__SelectionInspector/Na__ComponentEditorTools__SelectionInspector__Main__.rb`
  - `03__MetadataEditor/Na__ComponentEditorTools__MetadataEditor__Main__.rb`
  - `04__ThumbnailTools/Na__ComponentEditorTools__ThumbnailTools__Main__.rb`
  - `05__UserInterface/Na__ComponentEditorTools__UiLayout__.html`
  - `05__UserInterface/Na__ComponentEditorTools__Styles__.css`
  - `05__UserInterface/Na__ComponentEditorTools__UiBridge__.js`
  - `05__UserInterface/Na__ComponentEditorTools__TabRouter__.js`
  - `05__UserInterface/Na__ComponentEditorTools__Tab__Overview__.js`
  - `05__UserInterface/Na__ComponentEditorTools__Tab__Attributes__.js`
  - `05__UserInterface/Na__ComponentEditorTools__Tab__Thumbnail__.js`
  - `05__UserInterface/Na__ComponentEditorTools__Tab__Settings__.js`
  - `06__Assets/Na__ComponentEditorTools__Brand__NobleLogo__.png`

### Update 02 - Registry, Router, and Loader Wiring
- Registered command, button, and hotkey binding in the JSON-driven UI registry under the new `Entity Utils > Component Inspection` group (tool_group_order 5, rendering above Component Containers):
  - `open_component_editor` / `Component Editor Tools`
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Wired handler and module load paths through:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`

### Update 03 - Entity Utils Group Consolidation
- Merged the former standalone `Hierarchy Reporting` group (Entity Tree Reporter) into the new `Component Inspection` group alongside Component Editor Tools:
  - Both tools share `tool_group_name: "Component Inspection"` and `tool_group_order: 5`.
  - Component Editor Tools at `button_order: 10`, Entity Tree Reporter at `button_order: 20`.
  - Group description: `Tools for inspecting and editing selected components, groups, and entity hierarchies.`

### Update 04 - Path Adaptations for New Nesting Depth
- Standalone folder structure had `01__AppCore` two levels deep inside the module root (`02__Src__AppModules/01__AppCore/`); new structure is one level deep (`21__SourceCode__ComponentEditorTools/01__AppCore/`). Three files updated:
  - `PathResolver__.rb`: `ModulesRoot` changed from `File.expand_path('../..', __dir__)` to `File.expand_path('..', __dir__)`; `PluginRoot` set to `File.expand_path('../../..', ModulesRoot)` to traverse from module root through `10__PluginModules/`, `Na__Noble3dModellingTools__Modules__/`, to `Plugins/`. Memoization (`||=`) removed to prevent stale-path caching when both standalone and migrated copies are loaded simultaneously.
  - `AppCore__Main__.rb`: `NA_MODULES_ROOT` and `NA_PLUGIN_ROOT` constants updated to match the same depth arithmetic.
  - `PluginReloader__.rb`: glob pattern changed from `Dir.glob(File.join(modules_root, '02__Src__AppModules', '**', '*.rb'))` to `Dir.glob(File.join(modules_root, '**', '*.rb'))`.
  - `AppCore__Main__.rb`: `require_relative` paths updated from `../10__System__SelectionInspector/`, `../20__System__MetadataEditor/`, `../30__System__ThumbnailTools/` to `../02__SelectionInspector/`, `../03__MetadataEditor/`, `../04__ThumbnailTools/`.
  - `UiLayout__.html`: brand logo `src` updated from `../01__AppAssets__ComponentEditorTools/...` to `../06__Assets/...` to match the renamed assets subfolder.

### Validation Checklist
- [x] `Component Inspection` group appears at the top of `Entity Utils` containing both `Component Editor Tools` and `Entity Tree Reporter`.
- [x] Clicking `Component Editor Tools` opens the full 4-tab HtmlDialog; selection auto-populates on Overview tab.
- [x] Brand logo displays correctly in Component Editor dialog header.
- [x] All 4 tabs (Overview, Attributes, Thumbnail, Settings) render and function correctly.
- [x] Standalone `Na__ComponentEditorTools` plugin continues to function in parallel (cleanup deferred to Phase 2).
- [ ] Phase 2 cleanup: delete `Na__ComponentEditorTools__Loader__.rb` and `Na__ComponentEditorTools__Modules__/` from Plugins root.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.5.0 - 16-Jun-2026 - Face Pattern Generator (Geometry Tools)

### Update 01 - Face Pattern Generator Feature Module
- Added a new Geometry Tools feature module that reads one selected SketchUp face, projects it to local 2D millimetre coordinates, previews a chosen architectural surface pattern inside an HtmlDialog SVG viewport, then applies the generated linework back onto the face in a grouped undo-safe operation.
- Five pattern types in one unified dialog: Patio, Brickwork, Stonework, Shrub, and Slate Roof. All use direct SVG polyline rendering with no external library dependency (MakerJS removed).
- New module folder `10__PluginModules/20__SourceCode__FacePatternGenerator`:
  - `Na__Noble3dModellingTools__FacePatternGenerator__Loader__.rb`
  - `Na__Noble3dModellingTools__FacePatternGenerator__Run__.rb`
  - `Na__Noble3dModellingTools__FacePatternGenerator__FaceData__.rb`
  - `Na__Noble3dModellingTools__FacePatternGenerator__DialogManager__.rb`
  - `Na__Noble3dModellingTools__FacePatternGenerator__GeometryBuilder__.rb`
  - `Na__Noble3dModellingTools__FacePatternGenerator__SlateBuilder__.rb`
  - `Na__Noble3dModellingTools__FacePatternGenerator__UiLayout__.html`
  - `Na__Noble3dModellingTools__FacePatternGenerator__Styles__.css`
  - `Na__Noble3dModellingTools__FacePatternGenerator__UiBridge__.js`
  - `Na__Noble3dModellingTools__FacePatternGenerator__UiConfig__.js`
  - `Na__Noble3dModellingTools__FacePatternGenerator__SvgPreview__.js`
  - `Na__Noble3dModellingTools__FacePatternGenerator__AppCore__.js`
  - `01__SharedJs/Na__FacePattern__DynamicUI__.js`
  - `01__SharedJs/Na__FacePattern__Viewport__.js`
  - `01__SharedJs/Na__FacePattern__Noise__.js`
  - `01__SharedJs/Na__FacePattern__RectGeometry__.js`
  - `01__SharedJs/Na__FacePattern__PolygonClip__.js`
  - `01__SharedJs/Na__FacePattern__DxfExport__.js`
  - `02__PatternGenerators/Na__FacePattern__PatioGenerator__.js`
  - `02__PatternGenerators/Na__FacePattern__BrickworkGenerator__.js`
  - `02__PatternGenerators/Na__FacePattern__StoneworkGenerator__.js`
  - `02__PatternGenerators/Na__FacePattern__ShrubGenerator__.js`
  - `02__PatternGenerators/Na__FacePattern__SlateRoofGenerator__.js`
- Sub-devlog: `10__PluginModules/20__SourceCode__FacePatternGenerator/Na__Noble3dModellingTools__FacePatternGenerator__DEVLOG__.md`

### Update 02 - Single-Face Selection and Local 2D Projection (Ruby)
- `FaceData__.rb` enforces a strict single-face constraint (`selection.grep(Sketchup::Face)`, validates exactly one valid face). Opens a messagebox if 0 or more than 1 faces are selected — multi-face selection deferred to a future version.
- Builds an orthonormal local basis per face: slope-first strategy for pitched surfaces (up-slope → Y axis → cross-product X axis), longest-outer-edge fallback for near-horizontal faces. Normal is always flipped to the visible/positive-Z side.
- Projects the outer loop and all inner loops (holes) from world `Geom::Point3d` inches into local `[x_mm, y_mm]` float pairs using `vector.dot(axis) / 1.mm`.
- Serialises `{ outer, holes, bounds, basis }` to JSON and pushes to the dialog via `execute_script` using the standard PNG-to-Linework handshake: JS fires `na_dialog_ready`, Ruby pushes `Na__FacePattern__SetFaceData(payload)`.
- A **Refresh Face** button lets the user re-pick from SketchUp without closing the dialog.

### Update 03 - Unified HtmlDialog SVG Preview (No External Library)
- Dialog follows the PNG To Linework shell: inline `{{STYLESHEET_CONTENT}}` + `{{SCRIPTS_CONTENT}}` substitution via `DialogManager__.rb`. No CDN; all scripts are local files bundled at open time.
- `SvgPreview__.js` renders a two-layer SVG: a dashed grey boundary polyline for the face outline/holes, and solid dark lines for pattern geometry. Y-axis is negated from model Y-up to SVG Y-down during point formatting.
- `Viewport__.js` provides cursor-anchored wheel zoom and drag-pan on the SVG viewBox state, matching the PngToLinework SvgPreview pattern.
- Pattern type dropdown drives `AppCore__.js → UiConfig__.js` to rebuild the dynamic control panel via `DynamicUI__.js` (per-field `<input type="number">` and `<select>` elements), then immediately regenerates the preview.
- Live preview regenerates on every control change without a Ruby round-trip; `Apply to Face` serialises the current polylines and face basis, then sends to Ruby via `sketchup.na_apply_pattern`.

### Update 04 - Shared JS Infrastructure Modules
- `Na__FacePattern__Noise__.js` — Mulberry32 seeded random + bilinear 2D value noise + 3-octave FBM. Consolidates the identical noise functions that were duplicated across the Brickwork and Stonework prototype HTML files.
- `Na__FacePattern__RectGeometry__.js` — `na_makeRectPolyline(x,y,w,h)` (closed `[x,y]` array), `na_clipRectToBounds(...)` (axis-aligned clip returning null on empty result). Replaces the 4-`M.paths.Line` rectangle pattern from the prototypes.
- `Na__FacePattern__PolygonClip__.js` — point-in-polygon ray-cast (`na_pointInFace`), segment-against-ring intersection, polyline clip (`na_clipPolyline`), and centroid-inside-face keeper (`na_keepWhenCentroidInside`). Enables accurate face-polygon clipping without a geometry library.
- `Na__FacePattern__DxfExport__.js` — writes minimal DXF LINE entities to a `Blob` and triggers a filename download. Does not depend on MakerJS.
- `Na__FacePattern__DynamicUI__.js` — JSON-config-driven control panel builder (`na_mount`, `na_setFields`, `na_getValues`). Select and number fields. Fires `onChange` on every input/change event.

### Update 05 - Pattern Generators (JS)
- All generators share the same call signature `na_generate({ faceData, params })` → `{ polylines, status }`.
- Each generates raw rectangles or point arrays over the face bounding box, then clips to the face polygon via `PolygonClip` before returning.
- **Patio** — grid-based greedy tile packer with six weighted tile types (module units 1×1 to 3×2). Centroid-inside-face filter discards tiles outside the boundary.
- **Brickwork** — Stretcher / Flemish / English bond courses generated from face bounds height; Imperial (215×65mm) and Metric (230×76mm) unit systems. Artistic render mode uses FBM noise density masking to scatter missing bricks.
- **Stonework** — Coursed (random-height rows) and Uncoursed/Snecked (skyline packer) stone placement. Three size presets. Tumbled-corner radius and edge roughness parameters (numeric only in preview; Ruby builder handles 3D geometry).
- **Shrub** — Single closed silhouette (Round/Wild/Topiary ellipse base shape) scaled to a user-defined width/height, centred within the face. An interior-point sampler finds a usable centroid for non-rectangular faces (e.g. L-shapes) before attempting up to 5 scaled-down fits.
- **Slate Roof** — Course-array tiling (visible gauge = `(slate_length − headlap) / 2`), half-bond stagger option, six UK presets matching the original Ruby slate script. Preview uses all-corners-inside check; Apply delegates to `SlateBuilder__.rb` for component-instance creation, reusing the battle-tested face-clip logic from the prototype.
- Smoke-tested in Node against rectangular (3000×2000mm) and L-shaped (3000×2000mm notched) faces: all five generators return non-empty polyline arrays.

### Update 06 - SketchUp Apply Pipeline (Ruby)
- `GeometryBuilder__.rb` — receives `{ polylines, basis, lift_mm, close_paths, group_name }` JSON from the dialog. Transforms each local `[x_mm, y_mm]` point to world space via `origin.offset(x_axis, x_mm.mm).offset(y_axis, y_mm.mm).offset(z_axis, lift_mm.mm)`. Builds edges with `entities.add_line` inside a named group wrapped in a single `start_operation`/`commit_operation`. Aborts cleanly if no edges are produced.
- `SlateBuilder__.rb` — receives slate parameters, re-reads the single currently selected face, and runs the same face-basis + populate-with-instances logic as the original `Na__SlateRoofPatternGenerator__V2.rb`. Uses `add_instance` with a cached component definition per unique `width × visible_gauge` combination. All instances placed on one undo step.
- `DialogManager__.rb` routes `na_apply_pattern` callback: `pattern_type == 'slate'` dispatches to `SlateBuilder`, all others to `GeometryBuilder`. Status result is pushed back to the dialog status bar via `Na__FacePattern__SetStatus`.

### Update 07 - Registry, Router, and Loader Wiring
- Registered command, button (Geometry Tools > Surface Pattern Tools, tool_group_order 55), and hotkey binding in the JSON-driven UI registry:
  - `face_pattern_generator` / `Face Pattern Generator`
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Wired handler and module load paths through:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`

### Update 08 - MakerJS Dependency Removed
- Initial implementation attempted to vendor a MakerJS browser-compat shim, but path resolution of the relative `../../01__ExternalDependencies__VersionLocked/…` path failed in the SketchUp Ruby `File.join` / `__dir__` context.
- MakerJS was not actually used: all generators produce raw `[x,y]` polyline arrays that render directly as SVG `<polyline>` elements. The shim and its folder were deleted.
- `DialogManager__.rb` now loads only the local shared JS modules and pattern generators — no external libraries required.

### Validation Checklist
- [x] JSON registry parses; JS files pass `node --check`; IDE lints clean.
- [x] Generator smoke tests pass on rectangular and L-shaped faces for all five pattern types.
- [x] No MakerJS references remain in the Face Pattern Generator module.
- [ ] In-SketchUp: button appears under `Geometry Tools > Surface Pattern Tools`.
- [ ] In-SketchUp: selecting one face and clicking the button opens the dialog with face dimensions shown in the toolbar and the face boundary drawn in the SVG viewport.
- [ ] In-SketchUp: switching pattern type rebuilds controls and live-previews the new pattern.
- [ ] In-SketchUp: `Apply to Face` creates a named group of edges on the face plane; single undo reverts it.
- [ ] In-SketchUp: `Refresh Face` re-reads the current selection without closing the dialog.
- [ ] In-SketchUp: `Download DXF` saves the current polylines as a `.dxf` file.
- [ ] In-SketchUp: `Slate Roof` apply creates component instances with the correct visible gauge, not edge polylines.
- [ ] In-SketchUp: selecting 0 faces or 2+ faces shows a messagebox and does not open the dialog.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.9 - 12-Jun-2026 - PNG To Linework (Import Tools)

### Update 01 - PNG To Linework Feature Module
- Added a new Import Tools feature module that traces transparent-background PNG linework drawings (trees, plants, people, organic shapes) into SketchUp segmented edge components via an interactive HtmlDialog with a live SVG preview. Pipeline: PNG -> SVG preview -> SketchUp model.
- New module folder `10__PluginModules/19__SourceCode__PngToLinework`:
  - `Na__Noble3dModellingTools__PngToLinework__Loader__.rb`
  - `Na__Noble3dModellingTools__PngToLinework__Run__.rb`
  - `Na__Noble3dModellingTools__PngToLinework__DialogManager__.rb`
  - `Na__Noble3dModellingTools__PngToLinework__GeometryBuilder__.rb`
  - `Na__Noble3dModellingTools__PngToLinework__PlacementTool__.rb`
  - `Na__Noble3dModellingTools__PngToLinework__UiLayout__.html`
  - `Na__Noble3dModellingTools__PngToLinework__Styles__.css`
  - `Na__Noble3dModellingTools__PngToLinework__TraceEngine__.js`
  - `Na__Noble3dModellingTools__PngToLinework__SvgPreview__.js`
  - `Na__Noble3dModellingTools__PngToLinework__UiBridge__.js`

### Update 02 - PNG Selection and Alpha-Channel Validation (Ruby)
- `Run__.rb` opens the OS file picker (`UI.openpanel`, PNG filter, last-directory persistence via `Sketchup.read_default`/`write_default`), then validates BEFORE any processing:
  - PNG signature + IHDR header parse (width/height/colour type read directly from the byte stream).
  - Proper alpha-channel check: colour type 4 (grey+alpha) or 6 (RGBA), or a `tRNS` chunk for palette/grey/RGB images. Files without alpha are rejected with an explanatory message box.
  - 25MB file-size guard against oversized base64 data-URI pushes.
- SketchUp Ruby has no PNG decoder, so the raster work runs in the dialog's Chromium canvas: Ruby base64-encodes the file bytes and pushes a `data:image/png;base64,...` URI to JS (data URIs avoid canvas tainting so `getImageData` always works). A second full alpha-variation check runs in JS on the decoded pixels - a fully opaque PNG is rejected even if its header claims alpha.

### Update 03 - Raster-To-Vector Trace Engine (JavaScript)
- `TraceEngine__.js` pipeline, all in millimetres with model Y-up:
  1. Decode to canvas `ImageData`, downscaling to max 2048px dimension (UI-lockup guard).
  2. Binarise on a user alpha threshold (default 128).
  3. Trace mode (dropdown):
     - **Centerline** (default) - Zhang-Suen thinning to a 1px skeleton, then junction/endpoint-aware path walking (union of node-to-node walks + pure-cycle recovery). One edge run per drawn pen line.
     - **Outline** - marching-squares contour extraction with endpoint-hash segment chaining into closed loops. Best for filled silhouettes.
  4. Scale px -> mm from the user's typed real-world image width (e.g. 12000 for a 12m tree row); mm/px and derived output size shown live for tangible scale.
  5. Ramer-Douglas-Peucker simplification + minimum-segment spacing filter (default 5mm) - the primary edge-count control.
  6. Detail Cull - drops whole paths shorter than a total mm length (thins dense foliage confetti; 0 = off).
  7. Centre all polylines on their bounding-box centre (component origin = drawing centre).
  8. FINAL vertex merge (weld) pass - see Update 07.
- Edge-count crash guards: Create button disabled above 50,000 edges (mirrored as a hard limit in the Ruby GeometryBuilder), amber warning above 20,000.

### Update 04 - Live SVG Preview Dialog
- `SvgPreview__.js` reuses the Element Assembly Studio viewBox-state viewport pattern as a standalone copy (no cross-plugin dependency): cursor-anchored wheel zoom, drag pan with 5px click threshold, Reset View fit with 10% padding and wrapper-aspect correction.
- Polylines render as `<polyline>` strings with `vector-effect="non-scaling-stroke"`; SVG Y is negated from model Y-up at render time. Optional source-image underlay (`<image>` at 0.22 opacity, positioned in the same centred mm frame) for trace verification, plus an origin marker.
- Control rows (slider + number-input pairs, `naPngTrace__*` class prefix, light `--na-*` Vale palette) re-trace on a 150ms debounce so scrubbing stays fast and forgiving. Live stats: paths / vertices / edges / scale / output size.

### Update 05 - Geometry Build and Crosshair Placement (Ruby)
- `GeometryBuilder__.rb` converts mm polylines to inch `Geom::Point3d`s on the chosen plane - Vertical X-Z (elevations: trees, people) or Ground X-Y (plans) - and builds a `ComponentDefinition` of plain segmented edges via `entities.add_edges` (no curves), named `Na__PngLinework__<file>__<HHMMSS>`.
- Creation happens inside an OPEN `start_operation`; the placement tool commits on click so create-and-place is ONE undo step, and ESC aborts the operation erasing the component cleanly.
- `PlacementTool__.rb` follows the Noble Drawing Tools placement pattern: `Sketchup::InputPoint` pick, 5mm grid snap (mm-converted rounding), six-arm blue crosshair drawn in `draw`, live instance repositioning via `move!` (records no undo steps), selection + tool pop on click.

### Update 06 - Registry, Router, and Loader Wiring
- Registered command, button, and hotkey binding in the JSON-driven UI registry under a new `Import Tools > Raster Tracing` group (tool_group_order 20, after Vector Import):
  - `png_to_linework` / `PNG To Linework`
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Wired handler and module load paths through:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`
- Fixed a capitalized-method dispatch NameError on first in-SketchUp run (`uninitialized constant ...PickAndValidatePng`): bare capitalized identifiers parse as constants in Ruby, so the same-module call in `Run__.rb` now uses an explicit `self.` receiver (same fix class as v0.2.0 Update 04).

### Update 07 - Final Vertex Merge (Weld) Pass for Junction Tessellation
- Skeleton junctions in centerline mode leave small diamond/box tessellation clusters (visible when zoomed into trunk/branch intersections). Added a vertex weld as the FINAL pipeline step - after tracing, simplification, detail cull, and centring - so it cannot interfere with any earlier step.
- `na_mergeVertices` in `TraceEngine__.js`: union-find clustering over a spatial hash grid (O(n), path-halving), every vertex snapped to its cluster centroid, zero-length segments and fully collapsed polylines dropped. Welding is transitive (chained clusters), which is exactly what collapses junction tessellation chains into single clean nodes.
- New `Vertex Merge Distance (mm)` control (slider 0-100, default 0 = off) in the Linework Complexity group, wired through `UiBridge__.js` (`vertexMergeMm` trace option).
- Browser-harness verification with `PineTrees__BackroundRemvoed__.png` (2172x724 RGBA) at 12000mm / 5mm min segment: weld off = 24,184 edges; weld 8mm = 4,992 edges with tree structure intact and junction diamonds collapsed; weld 20mm = 1,068 edges (aggressive canopy collapse - user-controlled trade-off).

### Update 08 - Aspect-Locked Width / Height Inputs (12m Default Height)
- Added an `Image Height (mm)` input beside `Image Width (mm)` in the Real World Scale group; the pair is aspect-locked to the loaded image's pixel aspect, so editing either dimension updates the other in unison (`na_syncAspectLockedPair` in `UiBridge__.js`, aspect captured from the PNG IHDR pixel dimensions on image load).
- On image load the height now defaults to 12,000mm (12m) and the width is derived from the image aspect (e.g. the 2172x724 pine-tree row loads as 36,000 x 12,000mm).
- The trace engine continues to consume `realWidthMm` only; height is always the derived counterpart, so no pipeline behaviour changed.
- Browser-harness verified: load defaults 36000/12000; width edit 12000 -> height 4000; height edit 6000 -> width 18000; output-size stat tracks.

### Validation Checklist
- [x] JSON registry parses; JS files pass `node --check`; IDE lints clean (Ruby syntax check skipped - `ruby` not on PATH; logic reviewed manually).
- [x] Browser harness (exact DialogManager template substitution + real PNG payload): alpha check passes for RGBA, fully-opaque rejection path works, centerline and outline modes both trace the three pine trees correctly.
- [x] Controls re-trace live on a 150ms debounce; stats and edge-count guards update; Create disabled above 50,000 edges.
- [x] Wheel zoom / drag pan / Reset View verified; Create payload (plane, fileName, centred mm polylines) verified via mocked `sketchup` bridge.
- [x] Vertex merge verified as final pass: junction tessellation collapses, earlier pipeline steps unaffected at 0mm.
- [ ] In-SketchUp: button under `Import Tools > Raster Tracing` opens picker -> dialog -> Create & Place places with crosshair + 5mm snap; ESC cancels and erases; single undo reverts a placement.
- [ ] In-SketchUp: non-alpha PNG is rejected with the explanatory message box before the dialog opens.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.8 - 09-Jun-2026 - Multiple Offset Tool Edge Stickiness Fix

### Update 01 - Offset Edges Now Properly Integrate With Coplanar Faces
- Fixed a geometry stickiness bug in `commit_offset` where the committed offset loop had no face-topology connection to the outer face it sat on. Edges appeared in the correct position but SketchUp never registered them as part of the face, so the parent face was never split and no inner face was created — the same symptom as the native SketchUp `Entities#add_edges` documented limitation ("if the points form a closed loop, the first and last vertex will not merge").
- Root cause: `Entities#add_edges` intentionally creates free-floating edges with no face integration. It does not merge the first/last vertex into a closed ring, and it does not create faces from closed loops. Both `Edge#find_faces` and `Entities#intersect_with` were investigated as fix candidates but are inapplicable here (`find_faces` requires a closed topological ring at the vertex level; `intersect_with` finds intersections between crossing faces, not a polygon sitting inside another face).
- Fix: Replaced `add_edges` with `Entities#add_face(world_points)` — the officially supported SketchUp API method for creating geometry that integrates with existing coplanar topology. `add_face` creates the inner face directly (returned as the result), registers all new edges with the surrounding outer face, and causes SketchUp to punch a proper inner-loop hole in it. This is the same stickiness behaviour produced by the native Offset tool.
- Added a `face.reverse!` guard after `add_face` to realign the face normal to match the outer face direction, preventing inverted front/back on the committed offset face.
- Removed the now-redundant `na_find_inner_face` helper method (previously used to search for an inner face that `add_edges` might create; `add_face` returns the inner face directly).
- File edited: `10__PluginModules/18__SourceCode__MultipleOffsetTool/Na__Noble3dModellingTools__MultipleOffsetTool__Tool__.rb`
- Constants index updated: `na_find_inner_face` removed from `tool_class > core` method index in `Na__Noble3dModellingTools__MultipleOffsetTool__Constants__.rb`.

### Validation Checklist
- [ ] Committing an offset on a flat face produces a border-frame face and a fully filled inner face (no floating/unattached edges).
- [ ] The inner face normal matches the outer face normal (same front/back facing).
- [ ] The surrounding outer face is correctly split into a frame with an inner-loop hole.
- [ ] Offset works at model root and inside an open group/component.
- [ ] Single undo reverts the committed offset cleanly.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.7 - 07-Jun-2026 - Entity Tree Reporter V3 (Folding, Type & Solid Badges)

### Update 01 - Identical Instance Folding (Feature 1)
- Any group of 4 or more sibling container entities that share the same `ComponentDefinition` GUID is now collapsed into a single **Grouped Identical Instances** fold node in the tree, preventing the UI from becoming un-navigatable when a component with thousands of instances (e.g. a leaf) is present.
- The fold node records `instance_count`, `definition_name`, `entity_type_label`, and `is_solid` so all context is visible without expanding.
- All individual child entity nodes are pre-built at report-time and embedded inside the fold node's `children` array — expansion is handled entirely by the browser's native `<details>/<summary>` mechanism with no additional Ruby round-trip.
- Threshold constant `NA_GROUPING_THRESHOLD = 4` added to `TreeData__.rb`; groups of 1–3 identical definitions continue to render as individual cards.
- New Ruby helpers: `na_grouped_container_children` (groups by definition key, dispatches to fold or individual path), `na_grouped_instances_node` (builds the wrapper node hash).
- Both `na_entity_node` (for recursive child containers) and `na_sibling_context_node` now route through `na_grouped_container_children`.

### Update 02 - Group / Component Type Badge (Feature 2)
- Every container entity node now carries an `entity_type_label` field (`'Group'` or `'Component'`) sourced from `EntityText__.rb` via the new `Na__SelectedHierarchyTagReporter__EntityText__EntityTypeLabel` helper.
- The UI renders this as a coloured badge: green for Group, indigo for Component.
- The Markdown clipboard export and Ruby Console report also include the type label.

### Update 03 - Solid / Non-Solid Badge (Feature 3)
- Every container entity node now carries an `is_solid` boolean (or `nil` if indeterminate) sourced from `entity.definition.manifold?` via the new `Na__SelectedHierarchyTagReporter__EntityText__IsSolid` helper.
- Uses the non-deprecated `Sketchup::ComponentDefinition#manifold?` API; the deprecated `Group#manifold?` and `ComponentInstance#manifold?` are intentionally avoided.
- The UI renders this as a coloured badge: green "Solid" or amber "Non-Solid". No badge is shown when the result is `nil` (non-container entities).
- Solid/Non-Solid state is also shown on grouped-instances fold nodes (derived from the first instance's definition).

### Update 04 - CSS Badge Variants And Grouped Instances Styles
- New badge modifiers in `Styles__.css`: `--group` (green), `--component` (indigo), `--solid` (teal-green), `--non-solid` (amber), `--grouped` (purple) for the instance-count badge.
- New `<details>` layout classes: `.naEntityTree__GroupedInstances` (left border purple, shadow), `.naEntityTree__GroupedSummary` (hover highlight, hidden default marker), `.naEntityTree__Children--grouped` (tinted background for expanded content).

### Validation Checklist
- [ ] A component with 4+ instances of the same definition renders as a single collapsed fold card showing count, type, and solid state.
- [ ] Expanding the fold card reveals all individual instance cards.
- [ ] Components of 1–3 identical instances still render as individual cards (no fold).
- [ ] Every Group card shows a green "Group" badge.
- [ ] Every Component Instance card shows an indigo "Component" badge.
- [ ] A closed watertight geometry container shows a green "Solid" badge.
- [ ] A non-manifold or nested-content container shows an amber "Non-Solid" badge.
- [ ] Console report and Markdown clipboard copy both include type and solid info.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.6 - 05-Jun-2026 - Cross-Tab Search Feature (UI)

### Update 01 - Persistent Search Bar
- Added a full-width search input row (`naNoble3d__SearchBar`) rendered directly in `Na__Noble3dModellingTools__UiLayout__.html`, positioned between the tab navigation and the main content area so it is always visible regardless of the active tab.
- Input is `type="search"` (browser-native clear button included), wired via an `input` event listener added in `DOMContentLoaded` in `Na__Noble3dModellingTools__UiBridge__.js`.

### Update 02 - Dedicated Search Results Tab Panel
- `na_build_tab_content_html` in `Na__Noble3dModellingTools__CoreAppLogic__DialogManager__.rb` now prepends a static `<section id="tab-search">` panel before all regular tab panels. The panel contains `#naNoble3dSearchResults` (`naNoble3d__SearchResultsGrid`), which starts empty and is populated entirely at runtime by JavaScript.
- A **Search** tab button (`naNoble3d__TabButton--search`) is appended last in `na_build_tab_buttons_html`, wired to `Na__Noble3d__ShowSearchTab(this)` which switches to the search panel and focuses the input in a single call.

### Update 03 - Real-Time Client-Side Filtering (`Na__Noble3d__SearchTools`)
- All tool cards are server-rendered into the DOM at dialog open (hidden per-tab via CSS). Search works entirely client-side with no Ruby round-trip.
- `Na__Noble3d__SearchTools(query)` in `UiBridge__.js` iterates every `.naNoble3d__ToolCard` element across all non-search panels, lowercases and matches the query against `.naNoble3d__ToolTitle` and `.naNoble3d__ToolDescription` text content, clones each hit via `cloneNode(true)` (preserving the original `onclick` handler), appends a `naNoble3d__SearchResultTab` badge span (reads `data-tab-name`), and renders results into `#naNoble3dSearchResults`. A "No tools found" empty state is shown when no matches exist.
- `na_build_button_cards_html` in `DialogManager__.rb` now adds `data-tab-name="..."` to every rendered card button so the cloned result cards always carry their source tab name.

### Update 04 - Tab State Tracking And Restore
- `naSearchState { lastTabId, lastTabButton }` in `UiBridge__.js` tracks the last active non-search tab.
- `Na__Noble3d__ShowTab` extended: on switching to any non-search tab it records that tab to `naSearchState` and programmatically clears the search input (programmatic `.value = ''` does not fire the `input` event, preventing re-entrancy).
- Clearing the search input (empty query) calls `na__Noble3d__RestorePreviousTab`, which re-activates the last recorded tab. Clicking any regular tab button while search is active clears the input and restores that tab.

### Update 05 - Search UI Styles
- New CSS regions added to `Na__Noble3dModellingTools__Styles__.css`:
  - `naNoble3d__SearchBar` — full-width row, same background and border-bottom as the tab bar.
  - `naNoble3d__SearchInput` — inherits font, accent border + subtle focus ring on focus, muted placeholder text.
  - `naNoble3d__TabButton--search` — dashed accent border, right-aligned via `margin-left: auto`; solid accent fill when active.
  - `naNoble3d__SearchResultsGrid` — same `auto-fit minmax(220px,1fr)` grid as `naNoble3d__ToolGrid`.
  - `naNoble3d__SearchResultTab` — small uppercase accent-coloured badge at the bottom of each result card showing the source tab name.

### Validation Checklist
- [ ] Search bar appears between the tab row and content on every tab; **Search** button is last in the tab bar.
- [ ] Typing a partial name (e.g. "offset") immediately switches to the Search Results tab and shows all matching cards from every tab, each with a source-tab badge.
- [ ] Matching is case-insensitive and searches both title and description text.
- [ ] Clicking a result card executes its command identically to clicking the card on its original tab.
- [ ] Clearing the search input (backspace or the native ✕ button) restores the previously active tab.
- [ ] Clicking any regular tab while search is active clears the search input and switches to that tab.
- [ ] Clicking the Search tab button focuses the search input.
- [ ] No tools found state shows the "No tools found for …" message instead of an empty grid.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.5 - 05-Jun-2026 - Multiple Offset Tool (Geometry Tools)

### Update 01 - Multiple Offset Tool Feature Module
- Added an interactive tool that offsets the outer perimeter of many selected faces at once, each computed in its OWN plane, so non-coplanar selections (e.g. the five faces of a bay window) all inset/expand correctly in a single gesture. SketchUp's native Offset is limited to one face/loop at a time.
- New module folder `10__PluginModules/18__SourceCode__MultipleOffsetTool` (mirrors the OrthoMirrorTool interactive-tool pattern: Constants -> Helpers -> Tool -> Run):
  - `Na__Noble3dModellingTools__MultipleOffsetTool__Loader__.rb`
  - `Na__Noble3dModellingTools__MultipleOffsetTool__Constants__.rb`
  - `Na__Noble3dModellingTools__MultipleOffsetTool__Helpers__.rb`
  - `Na__Noble3dModellingTools__MultipleOffsetTool__Tool__.rb`
  - `Na__Noble3dModellingTools__MultipleOffsetTool__Run__.rb`

### Update 02 - Per-Face Offset Geometry (Helpers)
- Each face gets a local 2D frame derived from its own loop points via a Newell-method normal (`na_build_face_plane_frame`, `na_newell_normal`, `na_first_edge_direction`) rather than a transformed `face.normal`, then offset in that plane.
- Signed perpendicular miter offset (`na_inward_offset_polygon`): positive distance insets inward, negative expands outward; sign is winding-aware via shoelace area (`na_signed_area_2d`).
- Validity guard (`na_offset_polygon_valid?` + `na_point_in_polygon_2d?`): inward results must shrink and stay inside the source; outward must grow. This rejects the "exploded miter" loops that previously shot off to huge sizes.
- Per-face inscribed radius bounds the shared distance (`recompute_max_offset` + `clamp_distance`) so a single value can never blow up the smallest face.

### Update 03 - Coordinate-Space and Units Correctness
- Geometry is read and built in WORLD space: while a group/component is open for editing SketchUp already reports `vertex.position` in world coordinates, so the tool reads vertices directly and adds the loop with `entities.add_edges` in world space (no double `edit_transform`). This fixed the giant/displaced preview seen when working inside groups.
- Internal maths stays in inches (SketchUp's internal unit); user text is parsed via `String#to_l` (honours model units/locale); the stored last-used distance is persisted as a raw inch value and read back with `Float#to_l` to avoid unit-format ambiguity (`...__Run__` `Na__MultipleOffsetTool__StoredDistance` / `__StoreDistance`).

### Update 04 - Fluid Preview / Commit Interaction (Fredo-style)
- Reworked to a preview-then-commit model after researching the SketchUp 2026 VCB regression (API issue #1076 / focus loss): committing inside `onUserText` breaks the next Enter. The tool now NEVER commits on the preview path.
  - Mouse drives a live orange preview (cursor inside a face = inward, outside the perimeter = outward) via `view.pickray` + `Geom.intersect_line_plane`.
  - Typing a value locks the preview to that exact size and overrides the mouse (`@typed`); re-typing freely just updates the preview. A genuine mouse move (beyond `MOUSE_MOVE_TOLERANCE_PX`) releases the lock; stray sub-pixel events are ignored.
  - Commit happens on a left-click OR a double-Enter within `DOUBLE_ENTER_SECONDS` (handled in both `onUserText` and `onReturn`). After commit the tool re-arms on the new inner faces for the next offset; Esc finishes.
- `rearm_vcb_and_focus` re-asserts the VCB label/value and calls `Sketchup.focus` (guarded, deferred via `UI.start_timer`) on activate and after each commit, so typed values register without first clicking the viewport.

### Update 05 - Registry, Router, and Loader Wiring
- Registered command, button, and hotkey binding in the JSON-driven UI registry under a new `Geometry Tools > Offset Tools` group (tool_group_order 35, between Lattice Generation and Edge Cleanup):
  - `multiple_offset_tool` / `Multiple Offset Tool`
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Wired handler and module load paths through:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`
- Shortened the button description to match the concise style of the other tool cards.

### Validation Checklist
- [ ] `Multiple Offset Tool` appears under `Geometry Tools > Offset Tools`; menu item and hotkey binding register.
- [ ] Selecting the five non-coplanar bay-window faces shows a synchronised orange inset preview on all of them; cursor inside insets inward, outside the perimeter expands outward.
- [ ] Typing a value (e.g. 25, then 50, then -15) updates the preview each time and overrides the mouse; a genuine mouse move resumes cursor control.
- [ ] Left-click applies; double-Enter (two Enters within ~1s) applies; each face becomes a border frame + inner face; inner faces are re-selected; single undo reverts a commit.
- [ ] Works at model root and inside an open group/component without displaced/oversized geometry.
- [ ] IDE diagnostics report no linter errors for the module; JSON registry parses.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.4 - 03-Jun-2026 - Flatten 3D To 2D Refinements (Visibility + Entity Utils)

### Update 01 - Camera-Visible Hidden-Line Removal (Flatten 3D To Group)
- `Flatten 3D To Group` now omits edges that are not visible to the camera, so back and occluded linework is no longer projected into the flattened group.
- Added module `Na__Noble3dModellingTools__Flatten3dTo2d__VisibilityFilter__.rb`:
  - A point is visible when a ray cast from just in front of it toward the camera hits no face (`model.raytest`, wysiwyg = respect shown geometry).
  - Each edge is sampled along its length; consecutive visible samples are merged into single sub-segments, giving clean cuts at occlusion boundaries. Per-edge sample count is adaptive (capped) and edge soft/smooth/hidden flags are carried onto every emitted sub-segment.
- `Flatten 3D To Silhouette` is unchanged: its outline is the union of all projected face areas, which is independent of inter-surface occlusion.

### Update 02 - World-Space Projection Pipeline
- Refactored the projection pipeline to work in world space (so `model.raytest` and the camera direction align), converting finished points back into the active edit context via `model.edit_transform.inverse` only at creation time. At the top level this is a no-op.
- `GeometryCollector` now accepts a `base_transform` (passed `model.edit_transform`) so collected coordinates are world-space; builders take an `edit_inverse` and map each projected point to the active context before adding.

### Update 03 - Moved to Entity Utils
- Relocated the `Group / Component to 2D` tool group from `Geometry Tools` to `Entity Utils` (tool_group_order 30, after Component Containers and Hierarchy Reporting):
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`

### Validation Checklist
- [ ] Both Flatten buttons now appear under `Entity Utils > Group / Component to 2D`.
- [ ] In a head-on Parallel Projection view, `Flatten 3D To Group` shows only the front/visible linework; back and occluded edges are gone.
- [ ] Partially occluded edges are cut at the occlusion boundary rather than dropped or kept whole.
- [ ] `Flatten 3D To Silhouette` still produces the union outline with interior holes; originals untouched; single undo reverts either tool.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.3 - 03-Jun-2026 - Flatten 3D To 2D (Geometry Tools)

### Update 01 - Flatten 3D To 2D Feature Module
- Added a new geometry feature module that projects the selected groups/components onto a camera-facing plane while the view is in Parallel Projection, producing a single new flat 2D group. The original 3D geometry is never modified.
- Two public entrypoints / tools:
  - `Flatten 3D To Group` - all linework projected and rebuilt as a 2D group (soft/smooth/hidden edge flags preserved; auto-created faces stripped).
  - `Flatten 3D To Silhouette` - outer face loops projected and merged, interior edges removed, fill stripped, leaving the union outline with interior holes preserved (true stencil). Good for outlines and stencils.
- New module folder `10__PluginModules/15__SourceCode__Flatten3dTo2d`:
  - `Na__Noble3dModellingTools__Flatten3dTo2d__Loader__.rb`
  - `Na__Noble3dModellingTools__Flatten3dTo2d__ViewProjection__.rb`
  - `Na__Noble3dModellingTools__Flatten3dTo2d__GeometryCollector__.rb`
  - `Na__Noble3dModellingTools__Flatten3dTo2d__FlattenBuilder__.rb`
  - `Na__Noble3dModellingTools__Flatten3dTo2d__SilhouetteBuilder__.rb`
  - `Na__Noble3dModellingTools__Flatten3dTo2d__Run__.rb`

### Update 02 - Behaviour and View Handling
- Requires Parallel Projection. In Perspective the tool offers a YES/NO prompt to switch the active view to Parallel Projection (`camera.perspective = false`) and continue, or cancels.
- Projects along the current camera direction (any ortho angle, not just standard Front/Top/etc).
- Geometry is collected in the active drawing context's coordinate space (recursive transform baking), and the world camera direction is mapped into that context via `model.edit_transform`, so the tool is correct at top level and inside nested containers.
- The new 2D group is placed at the front-most extent of the selection (closest to camera) so it stays tight to the originals rather than sitting far back when returning to a 3D view.
- All work is wrapped in a single undoable `start_operation`/`commit_operation`; the new group is selected on success.

### Update 03 - Registry, Router, and Loader Wiring
- Registered commands, buttons, and hotkey bindings in the JSON-driven UI command registry under `Geometry Tools > Group / Component to 2D` (tool_group_order 60):
  - `flatten_3d_to_group` / `Flatten 3D To Group`
  - `flatten_3d_to_silhouette` / `Flatten 3D To Silhouette`
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Wired handlers and module load paths through:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`

### Validation Checklist
- [ ] Both buttons appear under `Geometry Tools > Group / Component to 2D`; both menu items and hotkey bindings register.
- [ ] In a head-on Parallel Projection view, selecting the two window groups and running each tool yields a flat group facing the camera, sitting at the front of the originals; originals untouched; result is selected; single undo reverts it.
- [ ] Perspective view triggers the switch-to-parallel prompt.
- [ ] Silhouette keeps the gap between the window frames as a hole; Flatten To Group keeps full internal linework.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.2 - 02-Jun-2026 - Image Viewer Migration (Misc Utils)

### Update 01 - Image Carousel Module Migration from Vale Design Suite
- Migrated the Vale Design Suite image carousel viewer into Noble3d Modelling Tools as module `14__SourceCode__ImageCarousel`.
- Source reference:
  - `ValeDesignSuite/Utils__NotesAppAndImageViewer/Util__SketchUpModel__InBuiltImageViewingCaraselApp__HtmlDialogue.rb`
- Added dedicated standalone HtmlDialog feature module:
  - `10__PluginModules/14__SourceCode__ImageCarousel/Na__Noble3dModellingTools__ImageCarousel__Loader__.rb`
  - `10__PluginModules/14__SourceCode__ImageCarousel/Na__Noble3dModellingTools__ImageCarousel__Run__.rb`
  - `10__PluginModules/14__SourceCode__ImageCarousel/Na__Noble3dModellingTools__ImageCarousel__DialogManager__.rb`
  - `10__PluginModules/14__SourceCode__ImageCarousel/Na__Noble3dModellingTools__ImageCarousel__FolderScanner__.rb`
  - `10__PluginModules/14__SourceCode__ImageCarousel/Na__Noble3dModellingTools__ImageCarousel__UiLayout__.html`
  - `10__PluginModules/14__SourceCode__ImageCarousel/Na__Noble3dModellingTools__ImageCarousel__Styles__.css`
  - `10__PluginModules/14__SourceCode__ImageCarousel/Na__Noble3dModellingTools__ImageCarousel__UiBridge__.js`
- Split monolithic Vale heredoc into modular Ruby + external HTML/CSS/JS assets, matching the Entity Tree Reporter pattern.

### Update 02 - Misc Utils Tab + Registry, Router, and Loader Wiring
- Added new `Misc Utils` tab (order 60) to the JSON-driven UI command registry.
- Registered command, button, and hotkey binding:
  - `image_carousel` / `Image Viewer`
  - `Misc Utils > Image Tools > Image Viewer`
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Wired handler and module load paths through:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`

### Update 03 - Rebrand, Feature Trim, and Folder Scan Rules
- Removed Vale branding and Vale CSS tokens; replaced with Noble3d `--naImageViewer__*` design tokens and Segoe UI styling.
- Removed slideshow animation feature (Play/Pause button, timer, and Space shortcut).
- Added recursive folder scanner with archive ignore rules:
  - Skips any image whose relative path passes through `00__Archive` or `00__Ignore` at any nesting level.
- Normalised Windows scan paths to forward slashes before `Dir.glob` to avoid backslash glob failures.

### Update 04 - HtmlDialog Bridge and Reload Hardening
- Select Folder uses SketchUp action URL bridge on the button:
  - `onclick="window.location='skp:choose_folder@'; return false;"`
- Ruby folder results are pushed back via `window.SKP_onFolderChosen(...)`.
- Added lightweight HTML bootstrap callback before injected bridge script so Ruby always has a stable JS entry point even if the larger bridge initialises later.
- Fixed older CEF parser issue by avoiding raw backslash regex literals in JS path conversion (`String.fromCharCode(92)`).
- Added `Na__ImageCarousel__DialogManager__ResetDialog` and wired it into reload flow so `Reload Plugin Data` closes stale viewer windows and forces fresh HTML/CSS/JS injection on next open:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ReloadManager__.rb`
- Guarded scanner constants with `const_defined?` to avoid reload warnings during repeated `load`.

### Update 05 - Copy Path Clipboard Fix (SketchUp 2026 API Gap)
- Replaced unavailable `UI.copy_text_to_clipboard` call (not present in this SketchUp Ruby build) with OS clipboard commands:
  - Windows: `clip`
  - macOS fallback: `pbcopy`
- JS-side `document.execCommand('copy')` fallback retained for HtmlDialog clipboard behaviour.
- Ruby callback logs successful copy path to console for verification.

### Validation Checklist
- [x] `Misc Utils` tab appears in the main HtmlDialog.
- [x] `Image Viewer` button opens standalone viewer HtmlDialog from registry command routing.
- [x] `Select Folder` opens native OS folder picker and loads images from selected folder and child folders.
- [x] Images inside `00__Archive` / `00__Ignore` subfolders are excluded from scan results.
- [x] Thumbnail sidebar and main canvas viewer render loaded images correctly.
- [x] Slideshow/play animation controls are removed.
- [x] `Copy Path` copies current image native file path to clipboard without Ruby API error.
- [x] `Reload Plugin Data` resets Image Viewer dialog state and reloads updated viewer assets.
- [x] JavaScript bridge passes `node --check`.
- [x] IDE diagnostics report no linter errors for edited Image Carousel files.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.1 - 25-May-2026 - Entity Tree Reporter Dialog

### Update 01 - Entity Utils Hierarchy Reporter Module
- Added a new Entity Utils feature module for read-only hierarchy and tag inspection:
  - `10__PluginModules/11__SourceCode__SelectedHierarchyTagReporter/Na__Noble3dModellingTools__SelectedHierarchyTagReporter__Loader__.rb`
  - `10__PluginModules/11__SourceCode__SelectedHierarchyTagReporter/Na__Noble3dModellingTools__SelectedHierarchyTagReporter__Run__.rb`
  - `10__PluginModules/11__SourceCode__SelectedHierarchyTagReporter/Na__Noble3dModellingTools__SelectedHierarchyTagReporter__TreeData__.rb`
  - `10__PluginModules/11__SourceCode__SelectedHierarchyTagReporter/Na__Noble3dModellingTools__SelectedHierarchyTagReporter__EntityText__.rb`
  - `10__PluginModules/11__SourceCode__SelectedHierarchyTagReporter/Na__Noble3dModellingTools__SelectedHierarchyTagReporter__ConsoleReport__.rb`
  - `10__PluginModules/11__SourceCode__SelectedHierarchyTagReporter/Na__Noble3dModellingTools__SelectedHierarchyTagReporter__DialogManager__.rb`
- Refactored the original selected hierarchy/tag console reporter into small single-purpose modules for data collection, entity text formatting, console output, dialog lifecycle, and command entry.
- Tree data builder now reports:
  - active model root and active edit context path,
  - selected object or multi-selection roots,
  - nested group/component children,
  - lowest-level loose geometry type/tag summaries,
  - recursive component-definition skip notices.

### Update 02 - Dedicated HtmlDialog Tree Viewer
- Added a self-contained HtmlDialog UI for visual tree traversal:
  - `10__PluginModules/11__SourceCode__SelectedHierarchyTagReporter/Na__Noble3dModellingTools__SelectedHierarchyTagReporter__UiLayout__.html`
  - `10__PluginModules/11__SourceCode__SelectedHierarchyTagReporter/Na__Noble3dModellingTools__SelectedHierarchyTagReporter__Styles__.css`
  - `10__PluginModules/11__SourceCode__SelectedHierarchyTagReporter/Na__Noble3dModellingTools__SelectedHierarchyTagReporter__UiBridge__.js`
- Added `Selected Only` versus `Include siblings at selected level` reporting mode.
- Added `Refresh Tree`, `Print Console Report`, and `Copy Tree Markdown` actions.
- Clipboard export builds Markdown from the current tree data and uses a fallback copy path for older HtmlDialog clipboard behaviour.
- Reworked coloured UI surfaces to a blue/dark-blue palette.
- Updated report timestamps to display as `25-May-2026 - 10:55am`.

### Update 03 - Registry, Router, and Loader Wiring
- Registered the new tool in the JSON-driven UI command registry:
  - `selected_hierarchy_tag_reporter`
  - `Entity Utils > Hierarchy Reporting > Entity Tree Reporter`
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Routed the handler through:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`

### Validation Checklist
- [x] JSON command registry parses successfully after adding command/button/hotkey entries.
- [x] JavaScript bridge passes `node --check`.
- [x] `git diff --check` passes for touched files.
- [x] IDE diagnostics report no linter errors for the edited reporter UI and data files.
- [x] Ruby syntax check was skipped because `ruby` is not available on PATH in the current shell.

## -----------------------------------------------------------------------------
# =============================================================================

## Na Noble3d Modelling Tools | Version 0.4.0 - 15-May-2026 - SSOT Materials/Tags Pipeline + Web Status + Reload Diagnostics

### Update 01 - Standard Data Cache Wrapper + Reload Purge/Prime
- Added shared standard data cache wrapper:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__StandardDataCache__.rb`
- Cache wrapper primes and exposes common SSOT keys used by the plugin:
  - `:materials`, `:edge_materials`, `:tags`, `:components`
- Core app entry points now prime cache before UI/menu/command execution:
  - `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__Noble3dModellingTools__CoreAppLoaders__Main__.rb`
- Reload flow now purges and force-reloads SSOT cache before Ruby reload and reports per-key cache source summary:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ReloadManager__.rb`

### Update 02 - Material Utils Tab + Command Surface + Module Wiring
- Added full Material Utils module:
  - `10__PluginModules/08__SourceCode__MaterialUtils/Na__Noble3dModellingTools__MaterialUtils__Loader__.rb`
  - `10__PluginModules/08__SourceCode__MaterialUtils/Na__Noble3dModellingTools__MaterialUtils__Run__.rb`
- Added Material Utils tab and command/button wiring in the JSON-driven UI registry:
  - `Load Modelling Utility Materials`
  - `Load TrueVision Materials Palette`
  - `Load All Noble Architecture Materials`
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Routed new handler keys through command router and module loader:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`

### Update 03 - Material Builder Reliability Pass (Root Cause Fix + Fallback Paths)
- Fixed default-template inheritance issue that incorrectly propagated `IsDefault=true` and reserved `SketchUpName` into real material entries.
- Changed skip logic to evaluate raw material entries only, preventing false skips.
- Hardened series resolution with:
  - exact-key match,
  - numeric-prefix fallback,
  - force-reload retry,
  - local SSOT fallback when web payload is stale.
- Added detailed diagnostics in command result text (requested/matched series, source, strategy, reload attempt, skip/failure reasons).

### Update 04 - SketchUp Material Translation Expansion (PBR + Texture + Metadata)
- Expanded material application from basic colour/alpha into broader SketchUp 2026 PBR setter coverage:
  - `roughness_factor=`, `metallic_factor=`, `normal_scale=`, `ao_strength=`
  - enable flags where supported (`roughness_enabled=`, `metalness_enabled=`, `normal_enabled=`, `ao_enabled=`)
- Added texture-map setter translation and safe texture path handling (local resolve + remote download cache).
- Added attribute-dictionary metadata persistence per material for SSOT traceability (material ID, series ID, source/version, raw/resolved payload, renderer-only payload, warning summary).

### Update 05 - SSOT Materials JSON Developer Mapping
- Added explicit developer/agent mapping block in materials SSOT meta section:
  - `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Materials__.json`
  - `meta.Na__DataLib__SketchUpApiMapping`
- Mapping documents:
  - identity/control fields,
  - core material fields,
  - PBR factor fields,
  - texture-map fields,
  - metadata-only renderer fields.

### Update 06 - Tag Utils Tab + Multi-Set Tag Loaders (with Line Style/Colour Translation)
- Added full Tag Utils module:
  - `10__PluginModules/09__SourceCode__TagUtils/Na__Noble3dModellingTools__TagUtils__Loader__.rb`
  - `10__PluginModules/09__SourceCode__TagUtils/Na__Noble3dModellingTools__TagUtils__Run__.rb`
- Expanded tag loading into five command entry points:
  - `Load All Tags`
  - `Load Modeling Helper Tags`
  - `Load Line Thickness Tags`
  - `Load TrueVision Minimal Tags`
  - `Load TrueVision All Tags`
- Implemented robust tag filtering strategies (`:all`, group-key subsets, explicit tag-name subsets).
- Added line-style and colour translation pipeline:
  - line style assignment from SSOT (`dash`, `short dash`, etc.) with case-insensitive lookup,
  - direct RGB application where supplied,
  - edge-material-driven fallback colour mapping via `Na__DataLib__CoreIndex__EdgeMaterials__.json`.

### Update 07 - Settings Web Status Tool (Live SSOT Reachability Check)
- Added Web Status module:
  - `10__PluginModules/10__SourceCode__WebStatus/Na__Noble3dModellingTools__WebStatus__Loader__.rb`
  - `10__PluginModules/10__SourceCode__WebStatus/Na__Noble3dModellingTools__WebStatus__Run__.rb`
- Added `Check Web Data Status` command/button in Settings tab.
- Tool now iterates registered DataLib file keys from `Na__DataLib__UrlGenerator`, performs HTTP fetch, validates JSON parse, and returns per-file status summaries for live-data diagnostics.

### Update 08 - Loader/Path Error Fixes During Integration
- Fixed StandardDataCache `require_relative` depth so DataLib cache loader resolves correctly from Plugins root.
- Fixed ComponentEditorTools path resolution/require path issue that was breaking thumbnail tools load:
  - `Na__ComponentEditorTools__AppCore__PathResolver__.rb`
  - `Na__ComponentEditorTools__AppCore__Main__.rb`
- Added safer absolute-path resolution and existence checks for the failing module require path.

### Validation Checklist
- [x] Material Utils tab, commands, buttons, and hotkey entries appear and execute.
- [x] `Load Modelling Utility Materials` no longer fails due to false default inheritance skips.
- [x] Material loader reports source/series diagnostics and handles stale-web fallback paths.
- [x] Tag Utils tab, five tag-loader buttons, and routing paths are fully wired and executable.
- [x] Tag loader applies line style and colour metadata from SSOT/edge-material mappings.
- [x] Settings `Check Web Data Status` reports per-file live availability/JSON validity.
- [x] Reload flow purges/reloads standard cache and reports SSOT source map in summary.
- [x] Edited Ruby/JSON files validated with no introduced lint issues.

## -----------------------------------------------------------------------------
# =============================================================================
## Version 0.3.2 - 14-May-2026 - Entity Utils + Data-Driven Tool Cards

### Update 01 - Convert Components To Groups Module
- Added new Entity Utility module for converting selected SketchUp component instances into groups:
  - `10__PluginModules/05__SourceCode__ConvertComponentsToGroups/Na__Noble3dModellingTools__ConvertComponentsToGroups__Loader__.rb`
  - `10__PluginModules/05__SourceCode__ConvertComponentsToGroups/Na__Noble3dModellingTools__ConvertComponentsToGroups__EntityUtils__.rb`
  - `10__PluginModules/05__SourceCode__ConvertComponentsToGroups/Na__Noble3dModellingTools__ConvertComponentsToGroups__ComponentProps__.rb`
  - `10__PluginModules/05__SourceCode__ConvertComponentsToGroups/Na__Noble3dModellingTools__ConvertComponentsToGroups__Converter__.rb`
  - `10__PluginModules/05__SourceCode__ConvertComponentsToGroups/Na__Noble3dModellingTools__ConvertComponentsToGroups__Run__.rb`
- Refactored the original AI draft into project naming, region blocks, result-hash UI reporting, and small single-purpose helper modules.
- Preserves component instance transform, name, definition fallback name, layer/tag, material, hidden state, shadow settings, and attribute dictionaries where SketchUp allows.
- Recursively converts nested component instances inside selected components while skipping locked entities and existing groups.
- Restores SketchUp selection to the newly converted groups and reports success/failure through the dialog status footer.

### Update 02 - Insert Component In Place Module
- Added new Entity Utility module for Xref-style insertion of external `.skp` component files:
  - `10__PluginModules/06__SourceCode__InsertComponentInPlace/Na__Noble3dModellingTools__InsertComponentInPlace__Loader__.rb`
  - `10__PluginModules/06__SourceCode__InsertComponentInPlace/Na__Noble3dModellingTools__InsertComponentInPlace__Run__.rb`
- Opens a SketchUp file picker, loads the chosen `.skp` into `model.definitions`, and inserts the component at identity transform in root model entities.
- Selects the inserted instance after placement and reports cancel/load/error states through the shared result/status path.

### Update 03 - Entity Utils Tab + Command Registry Wiring
- Added a new `Entity Utils` tab for container/entity tools that are not raw geometry generation tools:
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ConfigLoader__.rb`
- Registered new commands, buttons, and hotkey bindings:
  - `convert_components_to_groups`
  - `insert_component_in_place`
- Wired both tools through:
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
- Mirrored live JSON registry additions into `NA_DEFAULT_CONFIG` so fallback config remains complete.

### Update 04 - Data-Driven Tool Group Sections
- Added data-driven tool grouping metadata to button registry entries:
  - `tool_group_name`
  - `tool_group_description`
  - `tool_group_order`
  - `button_order`
- Updated `Na__ConfigLoader` normalization and tab button sorting to preserve group/order fields from config.
- Updated `Na__DialogManager` to render generic tool group sections from registry data instead of hardcoded UI layout.
- Added visual group separation in `Na__Noble3dModellingTools__Styles__.css`.
- Reordered Geometry Tools groups through config so `Geometry Grouping` appears before `Lattice Generation`.

### Update 05 - Full-Card Interaction UI
- Removed the inner blue action buttons from tool cards.
- Refactored each tool card into the actual interactive button:
  - Tool title at the top.
  - Description text underneath.
  - Whole-card click target for clearer interaction.
- Added generic hover/active/focus feedback:
  - Hover lift.
  - Border highlight.
  - Subtle shadow.
  - Pressed scale animation.
  - Keyboard focus outline.
- Removed stale `naNoble3d__ActionButton` styling and references.

### Update 06 - Config-First Documentation Notes
- Added config-first design notes to the main plugin scripts so future tool tabs, groups, ordering, labels, command IDs, and hotkey exposure remain registry-driven:
  - `Na__Noble3dModellingTools__Loader__.rb`
  - `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__Noble3dModellingTools__CoreAppLoaders__Main__.rb`
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
  - `02__Plugin__CoreAppData/04__PluginHotkeyManager/Na__Noble3dModellingTools__HotkeyManager__.rb`
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ConfigLoader__.rb`
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__DialogManager__.rb`
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__PathResolver__.rb`
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ReloadManager__.rb`
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ToolbarIconLoader__.rb`
  - `05__Plugin__UserInterface/Na__Noble3dModellingTools__UiLayout__.html`
  - `05__Plugin__UserInterface/Na__Noble3dModellingTools__Styles__.css`
  - `05__Plugin__UserInterface/Na__Noble3dModellingTools__UiBridge__.js`

### Validation Checklist
- [x] `Entity Utils` tab appears in the HtmlDialog.
- [x] `Convert Components To Groups` appears under `Entity Utils > Component Containers`.
- [x] `Insert Component In Place` appears under `Entity Utils > Component Containers`.
- [x] Geometry Tools group order is `Geometry Grouping` then `Lattice Generation`.
- [x] Tool group sections render from config metadata, not hardcoded per-command UI.
- [x] Tool cards are full-card buttons with title, description, hover, active, and focus feedback.
- [x] JSON registry parses successfully after all command, tab, group, and button additions.
- [x] IDE lints report no errors for edited Ruby, JSON, HTML, CSS, and JS files.

## -----------------------------------------------------------------------------
# =============================================================================
## Version 0.3.1 - 08-May-2026 - Brand Header + Toolbar Icon

### Update 01 - Brand Header (NA Logo Left, Plugin Title Right)
- Replaced plain `naNoble3d__Header` block in HTML layout with ArchTools-style brand header:
  - `05__Plugin__UserInterface/Na__Noble3dModellingTools__UiLayout__.html`
  - Logo on left via `{{LOGO_FILE_URI}}` placeholder; "3D Modelling Tools" title right-aligned.
- Replaced old `naNoble3d__Header / __Title / __Subtitle` CSS rules with `na-brand-header` block:
  - `05__Plugin__UserInterface/Na__Noble3dModellingTools__Styles__.css`
  - Matches ArchTools `BrandHeader.css` — flex row, 36px logo, 18px/600 right-aligned title.

### Update 02 - Shared Assets Path Resolution
- Added `Na__Common__PluginDependencies` paths to PathResolver:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__PathResolver__.rb`
  - `Na__Noble3dModellingTools__SharedAssetsDirectory` — sibling `Na__Common__PluginDependencies` folder.
  - `Na__Noble3dModellingTools__NaLogoFilePath` — `IMG01__PNG__NaCompanyLogo.png`.
  - `Na__Noble3dModellingTools__NaIconFilePath` — `IMG02__ICN__NaCompanyIcon.png`.

### Update 03 - Logo URI Injection in DialogManager
- Added `{{LOGO_FILE_URI}}` gsub step to `na_render_dialog_html`:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__DialogManager__.rb`
- Added `na_resolve_logo_file_uri` helper — converts Windows path to `file:///...` URI with `%20` space encoding (required because `set_html` has no base URL for relative paths).

### Update 04 - SketchUp Toolbar Button
- Created new ToolbarIconLoader module:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ToolbarIconLoader__.rb`
  - `Na__Noble3dModellingTools::Na__ToolbarIconLoader`
  - Creates `UI::Toolbar` named "3D Modelling Tools" with `IMG02__ICN__NaCompanyIcon.png`.
  - Calls `UI::Toolbar#restore` to respect user-saved toolbar visibility.
  - Guarded with `return if @na_toolbar` to prevent duplicate toolbars on reload.
- Wired into bootstrap:
  - `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__Noble3dModellingTools__CoreAppLoaders__Main__.rb`
  - `require_relative` added; `Na__ToolbarIconLoader.Na__Noble3dModellingTools__CreateToolbar` called inside `Na__Noble3dModellingTools__RegisterHotkeysAndMenu`.

### Validation Checklist
- [x] Dialog header shows NA logo left + "3D Modelling Tools" right.
- [x] Logo resolves from `Na__Common__PluginDependencies` (shared, not copied).
- [x] `file:///` URI encodes spaces — works with `set_html` (no base URL).
- [x] SketchUp toolbar "3D Modelling Tools" appears with NA company icon.
- [x] Toolbar visibility state persists across sessions via `restore`.

## -----------------------------------------------------------------------------
# =============================================================================
## Version 0.3.0 - 08-May-2026 - Auto Group Utility & Auto Group Face Islands Migration

### Update 01 - AutoGroupUtility Module (03__SourceCode__AutoGroupUtility)
- Migrated standalone `Na_AutoGroup.rb` (NaTools::Tools::AutoGroupSolidIslands) into the suite.
- Carved monolithic `self.run` into two focused files:
  - `10__PluginModules/03__SourceCode__AutoGroupUtility/Na__Noble3dModellingTools__AutoGroupUtility__IslandDetector__.rb`
    — `Na__AutoGroupUtility__ExtractRawGeometry` (grep edges + faces, uniq)
    — `Na__AutoGroupUtility__DetectIslands` (all_connected flood-fill loop)
  - `10__PluginModules/03__SourceCode__AutoGroupUtility/Na__Noble3dModellingTools__AutoGroupUtility__Run__.rb`
    — `Na__AutoGroupUtility__Run` public entry point
    — `na_group_island`, `na_validate_manifold`, `na_report_non_solids` private helpers
  - `10__PluginModules/03__SourceCode__AutoGroupUtility/Na__Noble3dModellingTools__AutoGroupUtility__Loader__.rb`

### Update 02 - AutoGroupFaceIslands Module (04__SourceCode__AutoGroupFaceIslands)
- Migrated standalone `Na_AutoGroup_ByIslands.rb` (NaTools::Tools::AutoGroupByIslands) into the suite.
- Re-namespaced four existing helper methods into a dedicated helper file:
  - `10__PluginModules/04__SourceCode__AutoGroupFaceIslands/Na__Noble3dModellingTools__AutoGroupFaceIslands__FaceGrouper__.rb`
    — `Na__AutoGroupFaceIslands__FilterToFacesOnly`
    — `Na__AutoGroupFaceIslands__CreateFaceGroup` (sequential FaceIsland_NNN naming)
    — `Na__AutoGroupFaceIslands__ValidateManifold`
    — `Na__AutoGroupFaceIslands__ApplySelectionDisplayFix` (SketchUp display bug workaround)
  - `10__PluginModules/04__SourceCode__AutoGroupFaceIslands/Na__Noble3dModellingTools__AutoGroupFaceIslands__Run__.rb`
    — `Na__AutoGroupFaceIslands__Run` public entry point
  - `10__PluginModules/04__SourceCode__AutoGroupFaceIslands/Na__Noble3dModellingTools__AutoGroupFaceIslands__Loader__.rb`

### Update 03 - UI + Hotkey Wiring
- Added both commands to command router with handler key dispatch:
  - `02__Plugin__CoreAppData/03__PublicAPI/Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb`
- Added both modules to feature module loader:
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`
- Registered both commands, Geometry Tools tab buttons, and hotkey_bindings in JSON registry:
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Mirrored both commands, buttons, and hotkey_bindings into NA_DEFAULT_CONFIG Ruby fallback:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ConfigLoader__.rb`
- Both commands exposed with `expose_to_hotkeys: true` — appear in SketchUp Shortcuts panel as:
  - `Na Noble3d - Auto Group Utility`
  - `Na Noble3d - Auto Group Face Islands`

### Update 04 - Old Standalone Plugin Deletion
- Deleted superseded standalone plugin files (4 files):
  - `Plugins/Na_AutoGroup.rb`
  - `Plugins/Na_AutoGroup_ByIslands.rb`
  - `Plugins/ValeDesignSuite/04_Dev_SimpleGeomProcessingScripts/Na_AutoGroup.rb`
  - `Plugins/ValeDesignSuite/04_Dev_SimpleGeomProcessingScripts/Na_AutoGroup_ByIslands.rb`

### Validation Checklist
- [x] Both new module folders present under `10__PluginModules`.
- [x] Both feature loaders registered in `ModuleLoaders__Main__`.
- [x] Both handler keys wired in `CommandRouter__`.
- [x] Both commands in JSON `commands[]` with `expose_to_hotkeys: true`.
- [x] Both buttons registered on `Geometry Tools` tab in JSON and `NA_DEFAULT_CONFIG`.
- [x] Both hotkey_bindings entries in JSON and `NA_DEFAULT_CONFIG`.
- [x] Old standalone files deleted from Plugins root and ValeDesignSuite.

## -----------------------------------------------------------------------------
# =============================================================================
## Version 0.2.0 - 08-May-2026 - Menu/Hotkey Recovery + UI Command Execution Fix

### Update 01 - Command Registration Resilience
- Hardened config normalization flow to prevent empty command registry from collapsing menu/hotkey exposure:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ConfigLoader__.rb`
- Added fallback behavior to default command set when runtime command normalization returns zero valid commands.
- Added startup diagnostics for:
  - resolved config path
  - total normalized command count
  - hotkey-visible command count

### Update 02 - Hotkey Manager Stability and Open Dialog Guarantee
- Refactored hotkey registration path:
  - `02__Plugin__CoreAppData/04__PluginHotkeyManager/Na__Noble3dModellingTools__HotkeyManager__.rb`
- Guaranteed `open_main_dialog` is always registered first (fallback command entry when config is incomplete).
- Added per-command registration logging (`Registered` / `Skipped` + reason).
- Routed UI command execution through top-level API to keep module-load behavior consistent.

### Update 03 - Startup Order + Module Loader Error Clarity
- Changed core bootstrap order to register menu/hotkeys before feature module loads:
  - `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__Noble3dModellingTools__CoreAppLoaders__Main__.rb`
- Expanded module loader error reporting with explicit handling for file-level load failures:
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`

### Update 04 - Ruby Singleton Dispatch Fix (Capitalized Method Calls)
- Resolved NameError class of failures caused by Ruby interpreting bare capitalized identifiers as constants.
- Applied `self.` receiver dispatch for same-module singleton calls across core + feature modules.
- Files updated:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ConfigLoader__.rb`
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__PathResolver__.rb`
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__DialogManager__.rb`
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__ReloadManager__.rb`
  - `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Run__.rb`
  - `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Topology__.rb`
  - `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Traversal__.rb`
  - `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Strategy__.rb`
  - `10__PluginModules/02__SourceCode__LatticeMaker/Na__Noble3dModellingTools__LatticeMaker__Run__.rb`
  - `10__PluginModules/02__SourceCode__LatticeMaker/Na__Noble3dModellingTools__LatticeMaker__Input__.rb`
  - `10__PluginModules/02__SourceCode__LatticeMaker/Na__Noble3dModellingTools__LatticeMaker__PlaneMath__.rb`
  - `10__PluginModules/02__SourceCode__LatticeMaker/Na__Noble3dModellingTools__LatticeMaker__SolidOps__.rb`

### Update 05 - HtmlDialog Button Click Execution Repair
- Fixed invalid inline onclick quoting that prevented tab/button JS handlers from firing:
  - `03__Plugin__CoreAppLogic/Na__Noble3dModellingTools__CoreAppLogic__DialogManager__.rb`
- Updated dialog callback command execution to use module-load aware run path before routing command results to status footer.

### Validation Checklist
- [x] `Extensions > Na__Noble3dModellingTools` submenu renders command items.
- [x] `Window > Preferences > Shortcuts` shows Noble3d shortcut-bindable commands.
- [x] `Open Noble3d Modelling Tools` shortcut command is exposed and bindable.
- [x] HtmlDialog tab buttons and action buttons execute commands.
- [x] Startup no longer fails with `Na__ConfigLoader::Na__Noble3dModellingTools__Commands` NameError.

## -----------------------------------------------------------------------------
## Version 0.1.0 - 08-May-2026 - Wiring Validation + Style Alignment Pass

### Update 01 - Full Wiring and Exposure Validation
- Confirmed Plugins-root loader exists and points to core loader:
  - `Na__Noble3dModellingTools__Loader__.rb`
- Revalidated `require_relative` resolution across all Ruby files under `Na__Noble3dModellingTools__Modules__`.
- Revalidated command exposure chain:
  - JSON `commands[].handler_key` values
  - Router `when '<handler_key>'` mappings
  - Button `command_id` references
  - Hotkey binding `command_id` references

### Update 02 - Root-Relative Path Corrections
- Corrected core loader `require_relative` depth for core logic modules:
  - `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__Noble3dModellingTools__CoreAppLoaders__Main__.rb`
- Corrected module loader `require_relative` depth for feature module loaders:
  - `02__Plugin__CoreAppData/02__ModuleLoaders/Na__Noble3dModellingTools__ModuleLoaders__Main__.rb`
- Corrected path resolver root math:
  - `Na__Noble3dModellingTools__CoreAppLogic__PathResolver__.rb`
  - `ModulesRoot` now resolves to plugin `__Modules__` root
  - `PluginRoot` now resolves to SketchUp `Plugins` root

### Update 03 - JSON Formatting Alignment
- Reformatted UI command registry JSON to aligned-colon spacing style:
  - `02__Plugin__CoreAppData/Na__Noble3dModellingTools__CoreAppData__UiCommandRegistry__.json`
- Kept all schema data and command wiring unchanged (formatting-only pass).

### Update 04 - CSS Formatting Alignment
- Refactored stylesheet with region blocks and aligned property/value spacing:
  - `05__Plugin__UserInterface/Na__Noble3dModellingTools__Styles__.css`
- Preserved existing class names and visual behavior.

### Update 05 - Ruby Style Normalization for Feature Modules
- Added full metadata header blocks (`FILE`, `NAMESPACE`, `PURPOSE`, `CREATED`) to all refactor files.
- Added explicit `REGION` / `# endregion` blocks to every feature file (including small loaders).
- Added `END OF FILE` banners consistently.

**SelectQuadFaceRings files updated:**
- `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Loader__.rb`
- `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Selection__.rb`
- `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Topology__.rb`
- `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Traversal__.rb`
- `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Strategy__.rb`
- `10__PluginModules/01__SourceCode__SelectQuadFaceRings/Na__Noble3dModellingTools__SelectQuadFaceRings__Run__.rb`

**LatticeMaker files updated:**
- `10__PluginModules/02__SourceCode__LatticeMaker/Na__Noble3dModellingTools__LatticeMaker__Loader__.rb`
- `10__PluginModules/02__SourceCode__LatticeMaker/Na__Noble3dModellingTools__LatticeMaker__Input__.rb`
- `10__PluginModules/02__SourceCode__LatticeMaker/Na__Noble3dModellingTools__LatticeMaker__PlaneMath__.rb`
- `10__PluginModules/02__SourceCode__LatticeMaker/Na__Noble3dModellingTools__LatticeMaker__SolidOps__.rb`
- `10__PluginModules/02__SourceCode__LatticeMaker/Na__Noble3dModellingTools__LatticeMaker__Run__.rb`

### Validation Checklist
- [x] Root loader present in main Plugins root.
- [x] Root loader points to core app loader.
- [x] All `require_relative` targets resolve.
- [x] JSON handlers are fully implemented in router.
- [x] Button command IDs map to defined commands.
- [x] Hotkey binding command IDs map to defined commands.
- [x] SelectQuadFaceRings files include regions + end-of-file markers.
- [x] LatticeMaker files include regions + end-of-file markers.
- [x] JSON spacing aligned to project style.
- [x] CSS spacing and region formatting aligned to project style.

# =============================================================================
