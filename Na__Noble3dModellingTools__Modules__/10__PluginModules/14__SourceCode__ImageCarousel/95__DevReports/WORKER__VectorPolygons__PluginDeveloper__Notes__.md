# WORKER__VectorPolygons__PluginDeveloper (C): Notes

Session `local_96e6223e-b54c-4ee3-a76f-17300cce2dbd`, effort high. Newest milestone first below the study.

## M3 · 11:07 · Hand-back

- **Done:** the tool in B's pill (G, its button between Highlighter and Eraser, its presets in the pill's flyout);
  baked through the real Save Image and Snapshot to Notepad buttons; works on a viewport capture; new suite
  `tests\vector_bake.ui.test.js`; 3 more planted faults for the pill.
- **Checked:** `vector.ui` 69/69, `vector_bake.ui` 35/35, `vector_persistence.rb` 56/56; with my tool loaded B's
  `markup_registry.ui` 28/28, `notepad_link.ui` 30/30, `toolbar.ui` 208/208, A's `capture_gallery.ui` 28/28;
  `vector_persistence.rb` now 59/59 (Forget per board post 7); planted faults 31 planted, 31 caught on the final
  code (11:06); 13 Ruby files compile. Screenshot of the tool in the pill:
  `tests\out\vector_pill_screenshot.png`.
- **Not mine, seen at 11:06:** `markup_persistence.rb` 90/2, both in its real-payload part reading
  `tests\out\markup_payload.json` written at 11:03 by another session's markup.ui run (B's stroke data).
- **Known, for B's tests:** `markup.ui` 108/113 with my button in the pill: 4 come from the wider pill (button order,
  list, width 263 px, the sky spot and the highlighter tint now under the pill), 1 is the known pen check. B told.

### Files (mine, all new)

| File | What |
|---|---|
| `Na__Noble3dModellingTools__ImageCarousel__VectorTool__.js` | The polygon tool |
| `Na__Noble3dModellingTools__ImageCarousel__VectorPersistence__.rb` | Polygons in the model |
| `tests\vector.ui.test.js`, `tests\vector_bake.ui.test.js` | Browser suites |
| `tests\vector_persistence.rb.test` | Ruby suite (SketchUp 2026's Ruby) |
| `tests\vector_planted_faults.py` | Planted faults, each in a temp copy |

Marked blocks `NA-JOB 11-Dec-2026 | WORKER__VectorPolygons` in: UiLayout.html (1), DialogManager.rb (3: page
assembly, the two callbacks, one flush line), Loader.rb (1), Styles.css (1, at the end), tests\perspective_ui_harness.js
(1).

### Checklist For Adam (in SketchUp)

1. Open the Image Viewer, choose a photo folder, press Markup, then the polygon button (or G).
2. Click the corners of an area; close it by clicking the first corner, pressing Enter or double-clicking. It fills in
   Red-orange at 25% with a solid edge.
3. Backspace takes the last corner off while drawing; Esc drops the polygon being drawn.
4. Press the polygon button again: pick Yellow, Blue or Green, and 10, 25, 50 or 75% fill.
5. Click a polygon to select it: change its colour or fill from the same options, or press Delete. Ctrl+Z and
   Ctrl+Y undo and redo each step.
6. Polygons appear in Save Image, Snapshot to Notepad and a capture's Send to Notepad.
7. Close and reopen the viewer, then the model: the polygons come back with the photo.
8. Capture the viewport, draw a polygon on the capture, then delete the capture: its polygons go, and one Ctrl+Z in
   SketchUp brings both back.

### M3 Decisions

1. **No owner name in the pill:** B's registry test uses a stand-in tool named 'vector', so owner 'vector' collided
   with it; the pill holds the claim for its tools, so the polygon tool registers with no owner.
2. **Forget per board post 7** (A's ask, 10:59; MANAGER's ruling, 11:02): no rescue and no operation of its own; it
   writes the model first and drops the held entry after, so A's capture delete aborts whole on a failure and loses
   no unsaved polygons. Checks: a failing write raises, the entry and the held polygons are still there after the
   abort. `vector_persistence.rb` 59/59; planted faults for "opens its own operation" and "drops before the write"
   both caught.
3. **The thumbnail's marked dot is the Markup tool's** and shows pen and highlighter marks only; polygons do not set
   it. Left as is (not asked for); a question for Adam below.

### Marked Dot (board post 8, 11:08: polygons count as marks)

- `hasMarks(key)` is in the `registerTool` def (and on `window.Na__ImageViewer__Vector`): true for polygons shown,
  or still in the model for an image not yet opened.
- `markup.syncMarkers()` is called, guarded until B's lands, after every add, recolour, delete, clear, undo, redo,
  load and forget.
- Checks in `vector_bake.ui` (now 45/45): hasMarks for each case, a redraw asked at each step; the dot and the
  Markup button themselves are checked automatically once B's `syncMarkers` lands (the suite notes it until then).
- Planted faults now 33: two more for the marks, both caught.
- **11:21, B's `syncMarkers` landed:** `vector_bake.ui` 47/47 with the dot and the Markup button checked for real;
  `vector.ui` 69/69; B's `markup.ui` 122/0 and `markup_registry.ui` 31/0 with my tool loaded (FAIL V4 cleared on
  B's side).

### Dead-Key Guard (board post 10, 11:24)

- `vector_save` in the DialogManager now starts `next if na_capture_gone?(payload)`, so polygons sent while a
  capture's delete is being asked about are dropped, as A's other callbacks do. A's `ForGoneCapture?` reads the
  payload's `path`, which every polygon payload carries.
- Checks in `vector_persistence.rb` (now 64/64): refused for a capture the model no longer holds, passed for one it
  holds and for a photo, the guard is the block's first line, and an undone delete loads the polygons again.
- Check in `vector_bake.ui` (now 50/50): after a forget, the capture listed again is asked about again, and the
  model's answer brings its polygons and marks back.
- Planted faults 35, 0 missed (11:30): two new, the guard removed and the asked-again list not cleared.
- `capture_store.rb` 86/0, `markup_registry.ui` 31/0, `vector.ui` 69/0; 13 Ruby files compile, lint clean.

## M2 · 10:54 · Engine, persistence and offline suites

- **Done:** `...__VectorTool__.js` (the tool, in B's pill), `...__VectorPersistence__.rb` (its own dictionary,
  Queue, Flush, LoadForPaths, Forget, dialog glue), tests `vector.ui.test.js`, `vector_persistence.rb.test`,
  `vector_planted_faults.py`; NA-JOB blocks in UiLayout, DialogManager (render, callbacks, one flush line), Loader,
  the harness and the end of Styles.css (A told first, A agreed).
- **Checked:** `vector.ui` 69/69 in headless Edge; `vector_persistence.rb` 56/56 on SketchUp 2026's Ruby (2027's Ruby
  does not boot embedded, a known limit of su_ruby.py); markup, dimension and tool-state Ruby suites unchanged
  (90, 40, 46); 11 Ruby files compile; su_lint clean; `vector_planted_faults.py` 27 planted, 27 caught (18 page, 9 Ruby), each in a temp copy.
- **Next:** M3, the bake check through the real Save Image and Snapshot buttons, the flyout seen in B's pill, the
  hand-back checklist.

### M2 Decisions

1. **The last colour and opacity are kept for the session only** (MANAGER ruling 2). The Core's `registerPersist`
   is per image (its job is keyed to the image showing, UiBridge `PersistSchedule` line 304), so it does not fit a
   per-tool setting; no localStorage key.
2. **B's pill API as built** (MarkupTool.js lines 799-870), not the contract's draft: `registerTool({ id:'polygon',
   button, activate, deactivate, flyout, escape, key:'g', owner:'vector' })`. The pill holds the canvas claim, so
   the tool claims only when it is on its own (no pill). Esc goes through `escape` (the polygon in hand, then the
   selection, then the pill steps back); Enter, Backspace, Delete and Ctrl+Z are caught in capture phase by the tool.
3. **Loading by asking:** the tool sends `vector_load` with the images it has not asked about, on each image change,
   so A's folder push (`na_push_folder_images_to_dialog`) needs no new line.
4. **Capture keys:** `KeyForPath` asks A's frozen `Na__ImageCarousel__CaptureStore__KeyForPath` first when it is
   loaded (CaptureStore lines 20-26, 61-72); tested with A's real file.
5. **Forget** opens no operation; A calls it inside the capture delete step. The page side drops the key from
   memory on `onImageForgotten` and sends nothing more for it.

### M2 Lessons (for the MANAGER to file)

1. A Ruby method whose name starts with a capital letter, called bare with no receiver and no brackets, is read as a
   constant: `return nil unless Na__Foo__HasPending` raises NameError. Call it as `self.Na__Foo__HasPending` or with
   `()`. The suite caught it; the syntax check and lint did not.
2. B's floating pill sits over the top centre of the photo (image x -435 to 435, y -1472 to -1313 on the harness
   photo); clicks there land on the pill. Test points for any pill tool must avoid it.
3. A `file://` photo taints the export canvas, so a bake test reads pixels from `renderExport(source)` given a
   same-origin canvas of the photo's size.

## M1 · 10:40 · Study and design done

- **Done:** IdeaSpace's vector drawing studied (section 1); the design written (section 2).
- **Checked:** every claim below has its file and line in IdeaSpace or the viewer.
- **Next:** M2, the engine and its persistence with offline suites, built behind my own test hook until B posts
  `registerTool`.

## 1. The Study: What IdeaSpace Does for Polygons, Fills, Opacity and Presets

IdeaSpace draws polygons with TrueVision's Layout Editor (the TrueVision-first rule), styled by IdeaSpace's own strip
and menus. Root: `D:\11_RefLib__StudioRepository__RemoteSystem\Na__IdeaVision\02__Src__AppModules\`, `LE` below is
`51__System__LayoutEditor\10__TrueVision__AppRootMirror\02__Src__AppModules\51__System__LayoutEditor\`.

| What | IdeaSpace / TrueVision does | Where |
|---|---|---|
| Drawing | Click a point per corner; the shape draws as it grows, a rubber band from the last point to the cursor | `LE\35__System__DrawingTools\Na__LayoutEditor__ShapeTool__.js` lines 14-21 |
| Closing | Click the first point again closes a polygon; Enter, double-click or right-click finish; Escape abandons | same, lines 19-21, 285-290, 343-360 |
| The close test | Asks whether the RESOLVED point lands within the close radius of the first vertex, never whether the raw cursor is near it (the fix for triangles left from rectangles), and only with 3 or more points | same, lines 225-253 |
| Close radius | 10 screen px | `LE\03__Core__Config\Na__LayoutEditor__AppConfig__.json` line 404 (`CloseRadiusPx`) |
| Taking a corner off | Backspace or Ctrl+Z takes the last vertex off (the first one abandons the shape); Ctrl+Y puts it back | ShapeTool lines 28-33, 394-440 |
| One undo step | The shape is created silently on the first click and announced once on finishing | ShapeTool lines 28-30, 360 |
| A shape always shows | A shape being drawn always shows its edges; "No fill turns the edges on: TrueVision never lets a shape be invisible" | ShapeTool lines 37-40; `71__Feature__ItemStyleMenus\README__ItemStyleMenus__.md` section 3.2 |
| Fill and opacity | `Shape__FillColour` (hex or null) and `Shape__FillOpacity` (0 clear to 1 solid); edges solid unless asked | `LE\07__Core__SheetData\Na__LayoutEditor__SheetModel__Shapes__.js` lines 216-263; AppConfig lines 398-402 |
| Transparency steps | 0, 25, 50, 75, 90 % transparency (opacity = 1 - percent / 100) | `71__Feature__ItemStyleMenus\Ids__ItemStyleMenus__Config__.json`, `TransparencyPercent` |
| Fill presets | Plain (White, Light grey, Silver, Slate, Navy) and Tints (Yellow #ffe299 first, Orange, Pink, Green, Blue) | `80__Feature__VectorStroke\Ids__VectorStroke__Config__.json`, `VectorStroke__Fill__Presets` |
| Line colours | The pen's five dots: navy #172b3a, red-orange #e15c3e, ink #1e1e1e, blue #2f6fd0, green #2f9e44 | `38__System__FreehandAndHighlighter\Ids__Freehand__Config__.json` line 39 |
| Highlighter colours | Adam's survey bands: Green #86fa16, Yellow #ffee00, Blue #6ffff6, Purple #b38fff, Pink #ff99f8, then Orange #ffa53d, Red #ff6b6b, Sky #4da6ff, with a pastel row under | same, lines 84-102 |
| The quick row | One row of colour dots, weights, styles and fills, plus a door to the full panel; on a selected shape one choice is one undo step | `80__Feature__VectorStroke\README__VectorStroke__.md` items 1-4 (Adam, 03-Dec-2026) |
| Right-click styles | Fill colour, Fill transparency, Line colour, Line weight, Line style (Adam, 19-Nov-2026: "POLYGONS: add a right click menu that nests tools for assigning fill colour, transparency, Linework colour etc.") | `71__Feature__ItemStyleMenus\README__ItemStyleMenus__.md` |
| Snapping | TrueVision snaps to linework and holds axes; Adam asked for NONE here ("no snapping sysems required") | ShapeTool lines 14-18 |

What I take: the click-per-corner drawing with the rubber band, the resolved-point close test at 10 screen px,
Backspace for the last corner, one undo step per finished polygon, edges always drawn in the fill's colour, the 0 to
90 % transparency steps (as opacity), and the swatches from IdeaSpace's own palette. What I leave: snapping, axis
locks, typed lengths, gradients, line styles, groups and layers (none of them asked for; all are TrueVision sheet
features).

## 2. The Design

### 2.1 Files (mine, contract 2.1)

- `Na__Noble3dModellingTools__ImageCarousel__VectorTool__.js`: the tool, its overlay, history, persistence calls, the
  button in B's slot and its flyout presets. Self-contained like the Count and Markup tools.
- `Na__Noble3dModellingTools__ImageCarousel__VectorPersistence__.rb`: module
  `Na__Noble3dModellingTools::Na__ImageCarousel__VectorPersistence`, its own dictionary
  `Na__Noble3dModellingTools__ImageCarousel__Vector`, a mirror of `MarkupPersistence__.rb` (Queue, Flush,
  LoadForPaths, Forget, DiscardPending, KeyForPath).
- Tests: `tests\vector.ui.test.js` (page, headless Edge, through `perspective_ui_harness.js`) and
  `tests\vector_persistence.rb.test` (SketchUp's Ruby through `run_ruby_checks.py`).
- A region at the end of `Styles__.css` (`/* REGION | Vector Tool (WORKER__VectorPolygons) */`).
- Marked blocks in A's shell (contract 3): `{{VECTOR_TOOL_SCRIPT}}` in DialogManager and UiLayout and the harness, the
  `require_relative` in the Loader, and in DialogManager the callbacks `vector_save` and `vector_load` plus one line in
  `na_flush_markup` so the polygons flush with the marks (and on close).

### 2.2 The Data

- In memory, per image key: `{ k:'pg', c:'#rrggbb', a:0.25, w:<edge width, image px>, p:[x,y, x,y, ...] }`, points
  in the viewer's image space (origin at the centre), exactly as the markup strokes. A polygon is never edited in
  place: recolour or delete swaps it, so the Core's shared history snapshots are plain copies of the list.
- In the model: one key per image, one JSON string:
  `{ "schema":1, "name":"IMG_0001.jpg", "w":4032, "h":3024, "polygons":[ { "k":"pg", "c":"#e15c3e", "a":0.25, "w":3.2, "p":[...] } ] }`,
  points in photo pixels from the top-left to 0.01, so a copy of the photo at another size (same shape) takes them
  scaled and another shape leaves them in the model (the markup's rule).
- Ruby checks everything: kind, colour, opacity 0.05 to 1, width, 3 to 2,000 corners, 2,000 polygons and 2 MB per
  image.

### 2.3 Drawing (contract 5.5, TrueVision's rules)

1. G or the button picks the tool. Click a corner; a rubber band follows the cursor, with the fill shown as it would be.
2. Close: a click whose point lands within 10 screen px of the first corner (3 corners or more), a double-click, or
   Enter. Backspace takes the last corner off; Esc cancels the polygon (then, a second Esc, the selection, then the
   tool). No snapping.
3. Select: with nothing being drawn, a click inside a polygon (or within 6 px of its edge), topmost first, selects
   it: a dashed outline and its corners. A click on the photo outside every polygon starts a new one; a click inside
   the selected polygon starts a new one there, so polygons can sit on polygons.
4. Delete or Backspace deletes the selected polygon; a swatch or an opacity click recolours it. Each is one undo
   step in the Core's shared history (Ctrl+Z, Ctrl+Y).
5. Right-drag pans and the wheel zooms without leaving the tool, as in Markup.
6. Overlay: every polygon is drawn by my registered overlay, so Save Image and Snapshot to Notepad bake them; the
   selection and the rubber band are never drawn while exporting.

### 2.4 Presets (contract 4.4; to agree with B)

Primary colours at 25 % fill with a solid 2 screen px edge of the same colour, from IdeaSpace's own palette:

| Name | Hex | IdeaSpace source |
|---|---|---|
| Red-orange | `#e15c3e` | the pen's and the Board's red-orange (Freehand config line 39, ItemStyleMenus Board row) |
| Yellow | `#ffee00` | the highlighter's Yellow survey band (Freehand config line 87) |
| Blue | `#2f6fd0` | the pen's and the Board's blue |
| Green | `#2f9e44` | the pen's and the Board's green |

Fill opacity choices in the flyout: 10, 25 (default), 50 and 75 %, IdeaSpace's transparency steps read as opacity.
The last colour and opacity are remembered in this browser, like IdeaSpace's strips (`Ids__Vector__LastColour`).

### 2.5 Interfaces I use and give

- Core: `registerOverlay`, `registerHistory('vector', …)`, `onHistoryChanged`, `onImageChanged`, `claimTool` /
  `releaseTool`, `getImageKey`, `getImageSize`, `imgToScreen`, `screenToImg`, `getZoom`, `getRatio`, `isExporting`,
  and A's `onImageForgotten` once posted (feature-detected).
- B: `Na__ImageViewer__Markup.registerTool({ id:'polygon', button, activate, deactivate, flyout })`, the slot
  `#naImageViewer_markupSlotVector`. Until it exists, `window.Na__ImageViewer__Vector.setActive(true)` is my test hook.
- Mine for others: `window.Na__ImageViewer__Vector` (`inspect`, `serialise`, `setActive`), and in Ruby
  `Na__ImageCarousel__VectorPersistence__Forget(model, key)`, which deletes the key and anything held for it WITHOUT
  opening an operation, so A calls it inside A's own one undo step.
- A's capture key: my `KeyForPath` asks A's helper first, once its name is on the board (contract 4.1).

### Copy for Duplicate (board post 12, contract 4.8, 11:42)

- `Na__ImageCarousel__VectorPersistence__Copy(model, from_key, to_key)`, the twin of `Forget`: no rescue and no
  operation of its own, so A's one Duplicate step aborts whole on a failure. Anything held for the source wins over
  the model's older entry (the caller flushes first anyway); the source is left as it is. True when anything was
  copied; false for nothing to copy, a missing model, an empty key, or a copy to itself.
- The entry is copied as it is, so its stored `name` is the source image's file name. Nothing reads it back (load
  keys by path), so it is left alone.
- Checks in `vector_persistence.rb` (now 75/75): nothing to copy, copied, the source kept, one step of the caller's,
  loads by the new capture's path, held wins and stays held, a failed write raises and leaves nothing.
- Planted faults 38, 0 missed: three new (Copy opens its own operation, Copy rescues a failed write, Copy ignores
  what is held). `capture_store.rb` 86/0; 13 Ruby files compile, lint clean.
