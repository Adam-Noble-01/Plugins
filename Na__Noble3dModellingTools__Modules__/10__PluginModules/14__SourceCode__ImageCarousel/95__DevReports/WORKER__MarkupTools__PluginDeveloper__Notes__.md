# WORKER__MarkupTools__PluginDeveloper (B): Notes

Session `local_4143e490-393f-4d4d-8987-db3a15ff04f7`, effort xhigh. Newest milestone first, then the study and the
design. IdeaSpace was read only: nothing there was edited, started or served.

## M5 · 14:03 · Adam's keys: A for the Annotation, M for the markup, Shift for a straight pen

- **Done (MANAGER's M5, 13:36, Adam's words: "Annotation should be A Key and m should open markup mode and the pen ,
  holding shift plus drawing should create straight lines"):** A chooses the Annotation, T is left to the Perspective
  tool; M opens the markup on the pen from anywhere (a bubble-phase listener, so the Measure tool's typed "1.2m"
  wins; never in a field or editable text, never with Ctrl, Alt or Meta); Shift draws the pen straight in all three
  types, as it did the highlighter (`NA_STRAIGHT_KINDS`). A pill tool can no longer take A, M or T. Four tooltip
  swaps for A's UiLayout.html sent to the MANAGER.
- **Checked (13:47 to 14:03):** all 25 browser and 10 Ruby suites in the module green (markup.ui 132, markup_looks
  53, markup_registry 34, markup_annotation 94, toolbar 208, vector 69, perspective 31, perspective_guides.ui 37);
  planted faults 64 of 64 caught on a failed check, 9 of them new for M5.
- **Next:** nothing more asked.

## M4 · 12:17 · Hand-back: the sweep, Adam's checklist, the notes complete

- **Done:** the full sweep below; Adam's checklist, marked not yet tested inside SketchUp, in
  `WORKER__MarkupTools__PluginDeveloper__AdamChecklist__.md` beside these notes; these notes complete (section 5).
- **Checked (12:06 to 12:17):** every suite in the module green: 23 browser suites (markup_annotation 93,
  markup.ui 122, markup_looks 42, markup_registry 31, A's new card_menu 54 and capture_new 86, toolbar 208,
  vector 69, vector_bake 50, the rest as before) and 8 Ruby suites (markup_persistence 132, capture_store 107,
  capture_dialog 94, vector_persistence 75, the rest green); planted faults 55 of 55 caught on a failed check. My
  Ruby compiles on SketchUp's own Ruby; the plugin skill's lint finds no error or warning in the module.
- **VALIDATOR V5 (board Post 18, 12:18):** A's card_menu and capture_new suites press Copy Path on the real
  clipboard. My sweep ran them once, about 12:06 to 12:08, before the post: told the MANAGER. My own suites and my
  fault runner copy nothing. I run neither of A's two again until A's harness stub lands.
- **Next:** nothing more asked; I stand by for a VALIDATOR FAIL or Adam's findings from the checklist.

## M3 · 12:03 · The Annotation, the eraser's fade, schema 2 and Forget

- **Done:** the Annotation tool on T, IdeaSpace's leader: two clicks or one drag, the words typed at once, handing,
  the S curve or Technical straight, five ends, three line styles, the box; double-click a note to change its words;
  drag its words or its point to move it (the MANAGER's GO, about 15 minutes: built), each one undo step. The eraser
  fades what it touches and takes it on let go, one undo step; Esc keeps it; notes go whole. Schema 2, `Forget`
  (Post 7) and `Copy` (Post 12) in the Ruby; `onImageForgotten` drops every key A asked for (Post 10). Post 11: a
  looks case with no clean copy offered, so the tainted-photo branch is tested again. Section 4.
- **Checked by 12:03, with A's CardMenu in:** every suite in the module green. Browser: markup_annotation 93 (new,
  writes the note fixture; the words keep the browser's menu with A's CardMenu in), markup.ui 122, markup_looks 42, markup_registry 31, toolbar 208, capture_gallery 59,
  notepad_link 30, vector.ui 69, vector_bake 50, and the other 12 as before. Ruby: markup_persistence 129 (reads the
  dialog's real notes), capture_store 106 (A's "B's Copy" check passes), capture_dialog 88, the other 5 green.
  Planted faults: 55 of 55 caught on a failed check (26 new: annotations, the fade, forgetting, schema 2, Forget,
  Copy); none counted from a crash any more, and Post 11's fault 28 is caught again.
- **Next:** M4, the full sweep, Adam's checklist and the notes complete.

## M2 · 11:21 · The pen and the chisel highlighter, ported

- **Done:** IdeaSpace's three pen types and its chisel highlighter (frayed ends, 0.55 multiply, under the ink, Shift
  straight); its smoothing; its palette rows, weights and sizes; an options panel with a sample drawn on IdeaSpace's
  type tile. Each stroke keeps its weight in mm (`m`), a pen its type (`t`), in the model too. Board Post 8:
  `hasMarks(key)` and `syncMarkers()`. Board Post 6: the capture-key line leads the markup `KeyForPath`. Section 3.
- **Checked:** with C's Polygon in the pill, every suite green: markup.ui 122, markup_looks 39 (new), markup_registry 31,
  markup_persistence.rb 99, capture_store.rb 86 (A's key checks), toolbar 208, vector.ui 69, vector_bake 47, the rest
  as before; `tests/markup_planted_faults.py` (new) catches 29 of 29 planted faults. VALIDATOR V4 fixed in my tests.
- **"The pen is solid":** the old check read the raw drag's corner, which a smoothed line never passes through, so it
  read the antialiased edge. My rework does not make that corner solid (the smoothing eases a sharp corner by about
  14 screen px, as IdeaSpace's does). The check now reads the darkest pixel within 2 px on a straight run: navy
  (23, 43, 58), and it fails with a half-transparent pen planted.
- **Next:** M3, the Annotation tool, the eraser's fade, schema 2 and `Forget`.

## M1 · 10:48 · Study done, the pill's slot and registerTool in place

- **Done:** IdeaSpace's pen, highlighter, eraser and leader (its annotation) studied, port list in section 1, design
  in section 2. The slot, `registerTool`, `open()`, `close()` and `refresh()` built (section 2.8).
- **Checked:** `node --check` clean; markup 112 of 113 (the known "pen is solid" only), toolbar 208, notepad_link 30,
  all as the baseline; the new `tests\markup_registry.ui.test.js` 28 of 28.
- **Next:** M2, the pen (three types) and the chisel highlighter, with tests.

## 1. The Port List

`FH` is `D:\11_RefLib__StudioRepository__RemoteSystem\Na__IdeaVision\02__Src__AppModules\38__System__FreehandAndHighlighter\`,
`LE` is `...\02__Src__AppModules\51__System__LayoutEditor\10__TrueVision__AppRootMirror\02__Src__AppModules\51__System__LayoutEditor\`,
`LL` is `...\02__Src__AppModules\84__Feature__LeaderLine\`.

### 1.1 Capture and Smoothing

| IdeaSpace behaviour | Where | Ported | Left out, and why |
|---|---|---|---|
| Keep a sample only past 0.75 screen px | `FH\Ids__Freehand__Config__.json` 13; `Stroke__.js` 126 | Yes (the viewer's 1.5 px step becomes 0.75) | |
| Coalesced pointer samples | `Stroke__.js` 142 | | The dialog's tools use mouse events; a coalesced read needs pointer events, which would change every other tool's hand-off. A mouse gives no extra samples anyway |
| Pressure, floor 0.15, stored only when it varies | `Stroke__.js` 158, 284; Config 17 | | Mouse events carry no pressure, and Adam marks up in SketchUp with a mouse. The schema leaves room for it |
| Two passes of a 3-point moving average, ends kept | `Stroke__.js` 173; Config 23 | Yes | |
| RDP simplify at 0.6 screen px | `Stroke__.js` 208; Config 25 | Yes (replaces the viewer's 0.45 px) | |
| A click is a dot | `Stroke__.js` 301 | Yes (the viewer already did) | |
| Shift: a straight highlighter band from the start | `Tools__.js` 249-256; Config 71 | Yes | |
| A look never changes the stored points | `README`; `LooksPen__.js` 30 | Yes: every type and look drawn from the same points | |

### 1.2 The Pen

| IdeaSpace behaviour | Where | Ported | Left out, and why |
|---|---|---|---|
| Digital: Catmull-Rom as cubic Beziers, round ends | `Stroke__.js` 374; `LooksPen__.js` 78 | Yes, the default type | The pressure outline (`Stroke__.js` 400): no pressure |
| Technical: one width, corners found over a window, near-straight runs drawn dead straight, curves Catmull-Rom within the run | `LooksPen__.js` 94, 130, 146; recipe in `Looks__.js` | Yes | |
| Sketchy: PainterlyNPR at looseness 0.8 (bow per run, wobble, tremor, overshoot or a missed end, flick, landing dot, tapers, a break, searching lines) | `LooksPen__.js` 179-382; kit `LooksKit__.js` 54-296 | Yes, whole, with its seeded noise | |
| A stroke's seed from its points (FNV-1a), so it draws the same everywhere | `LooksKit__.js` 54 | Yes, on photo px from the top-left, so it is the same after a reload | |
| A stroke with no type is Digital | `README` | Yes: every schema 1 pen stroke is Digital | |
| Five weights Fine 0.35, Thin 0.5, Medium 0.7, Thick 1.0, Heavy 2.0 mm | `67__Feature__StandardSizes\Ids__StandardSizes__Config__.json` 29-33 | Yes, at the photo hand (section 2.1) | |
| Ink row and Soft row, eight each | `FH\Ids__Freehand__Config__.json` | Yes (section 2.7) | |
| The last colour, weight and type remembered | `Tools__.js` 95-125 | Yes, for the session, as the viewer's tools keep theirs | localStorage: the dialog's page has no stable origin |
| The panel: type tiles drawing their own line, two colour rows, the stroke drawn as it will be, a slider snapping to named stops | `Panel__.js`; skill `board-items.md` section 7 | Yes, in the pill's flyout: a type row, a sample drawn on IdeaSpace's tile, two colour rows, and named size buttons in place of the slider (section 3.1) | The colour mixer: the palette covers markup |

### 1.3 The Highlighter

| IdeaSpace behaviour | Where | Ported | Left out, and why |
|---|---|---|---|
| A chisel band: straight edges, flat ends cut a few degrees off square, frayed into bristles; mitred corners (Adam, 25-Nov-2026: "currently the pen stroke is rounded and looks bad") | `Looks__.js` 155, 197; recipe RetractShare to MiterLimit | Yes, the recipe's numbers unchanged | |
| The group carries 0.55 and multiply, so body and comb never double | `Looks__.js` 283; Config 67-68 | Yes: each band drawn opaque on a scratch canvas, laid on with 0.55 multiply | |
| Highlights above the photo and below ink | `README` | Yes: every band first, then the ink, then annotations | |
| Sizes XS 3, S 4.5, M 6, L 9, XL 12 mm, M the standard | Config 60-64 | Yes, at the photo hand | |
| Bands Green, Yellow, Blue, Purple, Pink; main and pastel rows; default Yellow `#ffee00` | Config | Yes (section 2.7) | |
| The live preview has flat ends | `Tools__.js` 222 | Yes | |

### 1.4 The Eraser

| IdeaSpace behaviour | Where | Ported | Left out, and why |
|---|---|---|---|
| Reach: 8 screen px plus half the stroke's width; segment-to-segment distance, so a fast sweep cannot jump a stroke | `Eraser__.js` 47-150; Config 128 | Yes: half the width added; the viewer's three sizes (8, 14, 24 px) stay | |
| Touched strokes fade at once and go on let go, all in one undo step | `Tools__.js` 313-345 | Yes for whole marks | |
| Takes ink and highlight | Config | Yes, and annotations: a touch on the line, the end or the note takes the whole annotation | |
| Locked strokes left | `Eraser__.js` 125 | | The viewer has no locking |
| (The viewer's own) Part mode: rubs out only what it passes | | Kept, for pen and highlighter | |

### 1.5 The Annotation: IdeaSpace's Leader

| IdeaSpace behaviour | Where | Ported | Left out, and why |
|---|---|---|---|
| Two clicks or one drag: the point, then the note; drawn as it will land while the note follows the cursor | `LE\35__System__DrawingTools\Na__LayoutEditor__LeaderTool__.js` header | Yes | Snapping the point: none asked for |
| Text opens at once; Enter a new line, Ctrl+Enter or a click away finishes; emptied text deletes it; Esc abandons with no trace | same | Yes | |
| Handing: the note reads away from the point; right of it left-justified, left of it right-justified | `LE\15__Core__Markup\Na__LayoutEditor__LeaderGeometry__.js` 244, 436 | Yes | |
| Stub, sweep, stub: level stubs (3 mm, at most 25 % of the run), a cubic S with level tangents, tension 0.5 | same 497; `LE\03__Core__Config\Na__LayoutEditor__AppConfig__.json` 444-446 | Yes | |
| Technical leader: the stubs and a straight run | same 520 | Yes, as the Technical type | Sketchy leader wobble (a sine, 568): later if wanted |
| Ends: Circle, Dot, Open arrow, Closed arrow, None; sizes S 1.2, M 1.6, L 2.4, XL 3.6 mm; the line stops at the end (Adam, 26-Nov-2026) | `LL\Ids__LeaderLine__Config__.json`; Geometry 395-430, 638 | Yes | |
| Solid, dashed or dotted; dashed the default | `LL` config; AppConfig 423-424 | Yes | |
| Text box: Off until turned on, colour, opacity 25 to 100 %, extend -0.5 to +4 mm (Adam, 26-Nov-2026) | `LL` config; Geometry 436 | Yes | |
| Text: weight 600, line spacing 1.3, the line lands on the middle of the first line's capitals | AppConfig 415-441 | Yes | Bubbles and specification codes: a sheet feature, not markup |
| The line's colour and weight from the pen's rows and weights | `LL` config | Yes | |
| A click on the words picks the leader first; Enter edits the selected note (Adam, 26-Nov-2026) | DEVLOG v0.0.49 | Double-click a note with the Annotation tool to edit it; drag its words or its point to move it (M3) | A select tool: the viewer's markup has none |

## 2. The Design

### 2.1 Sizes: the Photo Hand

A mark keeps the size it was made at on the screen, as now (`ToImagePx`). IdeaSpace's millimetres become screen px at
4 px a millimetre (IdeaSpace at zoom 1 is 3.78): pen Fine 1.4, Thin 2, Medium 2.8, Thick 4, Heavy 8; highlighter XS 12,
S 18, M 24, L 36, XL 48 (M is the viewer's old Medium, 24); annotation text Caption 12, Body 16, Subheading 24,
Heading 32; the leader's line takes the pen's weights.

### 2.2 The Pen

Types Digital (default), Technical, Sketchy; weights as 2.1, Medium the default; Navy `#172b3a` the default colour, as
IdeaSpace. Old strokes keep their colour and draw as Digital.

### 2.3 The Highlighter

The chisel band, 0.55 multiply, Yellow `#ffee00` at M, Shift straight. Old `hl` strokes draw the new way: same points.

### 2.4 The Annotation (key T, contract 5.6)

As section 1.5. Defaults: Red-orange `#e15c3e` line and text (IdeaSpace's standard leader is red, `#e03131`; the
nearest swatch in the shared palette), Thin, dashed, Circle end at M, Body text, Digital, text box Off.

### 2.5 The Eraser

As section 1.4: Stroke (whole marks, fade then go on let go, one undo step) and Part (pen and highlighter only).

### 2.6 Schema 2

Written as 2, schema 1 read for ever. A pen stroke may carry `t` (`technical` or `sketchy`; none is Digital). An
annotation is `k:'an'` with `p` its point and its landing (`[tipX, tipY, atX, atY]`), `w` the line, `tx` the text,
`fs` the text size, `e` the end and `es` its size, `ls` the line style, `t` the type, and `bx`, `bo`, `be` the box
colour, opacity and extend when the box is on. Every size is photo px, as `w` is now.

### 2.7 The Palette (contract 4.4, for C)

- **Ink:** Navy `#172b3a`, Red-orange `#e15c3e`, Ink `#1e1e1e`, Blue `#2f6fd0`, Green `#2f9e44`, Purple `#7048e8`,
  Sepia `#8a5a3c`, Grey `#868e96`; the first five are the quick row.
- **Soft:** Slate `#5f7a92`, Coral `#f0907a`, Graphite `#6b6b6b`, Cornflower `#7fa7e8`, Sage `#7fc28e`, Lavender
  `#ae9cf0`, Sand `#c9a27e`, Silver `#b9bfc5`.
- **Highlighter main:** Green `#86fa16`, Yellow `#ffee00`, Blue `#6ffff6`, Purple `#b38fff`, Pink `#ff99f8`, Orange
  `#ffa53d`, Red `#ff6b6b`, Sky `#4da6ff`. **Pastel:** `#b8ed8c`, `#fff17e`, `#9be4ed`, `#cab4f2`, `#f6bfef`, Peach
  `#ffce9b`, Coral `#f6b6b6`, Powder blue `#b4d2f6`.
- **Viewer extra:** White `#ffffff` after Silver, for dark photos (IdeaSpace's boards are white, so it has none).
- **Agreed with C, 10:55:** C's polygon presets are Red-orange `#e15c3e`, Yellow `#ffee00`, Blue `#2f6fd0` and Green
  `#2f9e44`, all from this palette. So that no name has two hexes, the highlighter's swatches are named "<colour>
  highlighter" ("Yellow highlighter" is `#ffee00`), and C labels `#e15c3e` Red-orange, as IdeaSpace does. C's tool id
  is `polygon`, its key G through `registerTool`, and its Esc through `escape()`.

### 2.8 The Pill API, as Built (contract 4.2)

`window.Na__ImageViewer__Markup`: `registerTool(def)`, `open(tool?)`, `close()`, `refresh()`, plus `inspect()` (new
`registeredTool` and `registered`) and `serialise()`. `def` is `{ id, button, activate, deactivate, flyout?, key?,
escape?, owner? }`; the header of the region "Tools Other Files Put In The Pill" in `MarkupTool__.js` says what each
does. The slot is `#naImageViewer_markupSlotVector`, after the highlighter, before the eraser (the Annotation button
goes before the slot at M3). The pill holds the canvas claim (`markup`) for every tool in it, so a pill tool need not
claim; if it claims by its own name the pill stays open on it, and any other viewer tool's claim closes the pill and
calls `deactivate`. While a pill tool is chosen, every press on the photo is its own: the pill takes none, draws no
brush, sets no cursor. P, H, E and T stay the pill's.

## 3. M2 as Built

### 3.1 How the Looks Are Drawn

- `MarkupTool__.js`, region "Stroke Looks (Ported From IdeaSpace)": the recipes and functions of `Looks__.js`,
  `LooksPen__.js` and `LooksKit__.js` with their numbers unchanged, building canvas `Path2D`s instead of SVG paths.
  A look works in IdeaSpace's millimetres: a stroke's scale is `z = w / m` (photo px a mm), and it is drawn with
  `ctx.scale(z)`. A stroke with no `m` (every stroke saved before 11-Dec-2026) is read at 0.7 mm (pen) or 6 mm
  (highlighter), so it draws at the width it always had.
- A look is built once per stroke and kept in a `WeakMap` (strokes never change in place). Any error in a look
  falls back to Digital, so no mark is ever lost.
- The seed is FNV-1a over the points to 0.01 photo px, relative to the first point, and the points are rounded to
  0.01 at finish: a Sketchy stroke draws the same after a reload (checked pixel for pixel).
- Divergences: no pressure outline (mouse events carry none; the MANAGER is asking Adam about a pen tablet); a
  Sketchy ribbon's round ends are 8-piece polylines; the panel's sizes are named buttons, not a slider.

### 3.2 The Highlighter on the Photo

- Each band is drawn opaque on a scratch canvas, then laid on the photo at 0.55 with `multiply`, limited to the
  band's own box: it tints and never covers, and never doubles where it crosses itself. Bands first, then ink.
- Yellow over the test sky reads (150, 183, 104): the blue goes, the red and green stay. The old 0.42 alpha blend
  lightened it to (208, 217, 104).

### 3.3 Exports (Save Image, Snapshot to Notepad)

- `renderExport` draws the photo first and the overlays on it: the multiply works as on screen.
- `renderView` (the Snapshot) draws the overlays on a clear layer and lays that on the photo afterwards, where a
  multiply has nothing to multiply. So, when exporting onto a clear layer, the markup blends each band with the photo
  itself and lays it on already blended. Checked: (150, 183, 104), as on screen.
- **It needs a photo it may read back.** The viewer's own photo is a file the page may not read back (it taints a
  canvas: the harness shows the same), which is why the Snapshot retries with a clean copy from Ruby. The markup
  never lays a tainting photo on the layer: it falls back to the plain band, so the Snapshot always saves.
- **Request to A (through the MANAGER), done:** the Core offers `getExportImage()` during an export (A, 0.9.56,
  board Post 9), the clean copy the Snapshot already draws from. The markup asks for it first, so a Snapshot's
  highlighter matches the screen. Tested with A's real member, and with a Core that offers none (board Post 11).

### 3.4 Lessons

- A live stroke's box must not be kept while it grows: kept from the first point, the highlighter drew only its
  start (caught in the first run; now planted fault 7).
- A blank canvas reads (0, 0, 0, 0): a check that counts ink must ask for alpha 255, or a sample that was never drawn
  passes (planted fault 21 was missed until then).
- A thin line read at one rounded pixel lands on its antialiased edge: read the darkest pixel in a small window.
- The pill widens as tools join it (C's Polygon button covered the old test spot, VALIDATOR V4): a test that reads
  the photo near the toolbar now proves its spot is clear first.
- Multiply onto a clear layer is a plain alpha blend: an overlay that blends with the photo must know whether the
  photo is beneath it.
- IdeaSpace's sample line is shaped for its own tile (27 by 11 mm): stretched to 50 by 11 mm, Technical found no
  corners and drew exactly as Digital.

## 4. M3 as Built

### 4.1 The Annotation

- **A note** is `{ k:'an', c, w, m, p:[tipX, tipY, atX, atY], tx, fs, e, es, ls, t?, bx?, bo?, be? }` in image space,
  one record in the same list as the strokes, so the undo, the save, the dot and the eraser need nothing new. Its mm
  scale is `w / m`, so it keeps the size it was made at on the screen, as every mark does.
- **Its layout** is IdeaSpace's (`Na__LayoutEditor__LeaderGeometry__.js`: Head, Path, Hit) with every leader mm x1.6,
  the photo hand: the viewer's Body text is 4 mm where IdeaSpace's leader text is 2.5 mm. Stub 4.8, gap 1.6, a press
  let go nearer than 3.2 mm is a click; end sizes S 2, M 2.5, L 4, XL 6 mm (IdeaSpace's 1.2 to 3.6 x1.6, rounded).
- **The words** are typed in a text box laid over the note in the photo's own frame (the view's matrix as a CSS
  transform), its own text clear and its caret in the note's colour: the canvas draws the words exactly as they will
  be, while they are typed. Keys typed there never reach the tools (every key capture ignores a TEXTAREA).
- **Changing a note:** double-click its words. The options then show the note's own settings and change it, as
  IdeaSpace's panel does for the selected leader; Ctrl+Enter, a click away or another tool keeps the change.
- **Moving:** a press on the words or the point is a move once it travels 2 screen px, so a click or a double-click
  changes nothing. The note as it was goes back for the undo snapshot, then the moved one takes its place: one step.
  Esc puts it back. The end not dragged keeps its exact place (rounding it on every move nudged it, caught by a test).

### 4.2 The Eraser

- **Stroke mode** (IdeaSpace's eraser): what it touches fades to 0.25 (`.ids-is-erasing`) and goes when it is let go,
  in one undo step. Esc keeps what faded. A fill's own alpha now multiplies the mark's, so a faded Sketchy pass fades.
- **Notes** go whole in both modes: a touch on the point, the line or the words. Part mode cuts pens and highlighters.

### 4.3 The Model: Schema 2, Forget and Copy

- Written as 2; schema 1 read as ever; schema 3 refused. A note needs four points, words, a weight and a text size;
  an end, line style or box opacity that is not one takes the default; the words are cut at 2,000 characters, control
  characters dropped, tabs and new lines kept; a box extend is kept up to 20 mm.
- `Na__ImageCarousel__MarkupPersistence__Forget(model, key)` (board Post 7): no rescue, no operation of its own; the
  write first, then the held entry dropped; true when anything went. A failing write raises and leaves the held marks.
- `Na__ImageCarousel__MarkupPersistence__Copy(model, from_key, to_key)` (board Post 12), the twin of `Forget` and of
  C's `Copy`: marks still held are copied in preference to the model's entry, written to the new key exactly; the
  source left as it is; false for nothing to copy, the same key or an entry this store cannot read. A failing write
  raises.

### 4.4 A Forgotten Picture

`onImageForgotten(key)` drops the picture's marks here, the model's entry read for it, its size, its mismatch and its
sent marker, and lets go of any words, note or move in hand for it; nothing more is sent for it. So when an undone
delete brings a capture back, A's dialog sends its marks through `OnMarkupLoaded` and they show (A's request).

### 4.5 Lessons

- A press that may become a drag must not change anything until it travels: a double-click is two presses.
- The canvas's own mousedown calls `preventDefault`, so the text box keeps its focus and a click on the photo
  finishes the words through the tool, not through `blur`. The options panel needs the same, or a click there would
  finish the words before the option could change them.
- A screenshot compare must leave out the toolbar: it floats over the photo, and it is open before a reload and
  closed after.
- The looks test stood a stub in for the Core's `getExportImage` and then deleted the member: once A's real one
  existed, that deleted it for the rest of the page. A stub must put back what it replaced.
- **A crash is not a catch.** While A's new CardMenu script was referenced but not yet on disk, every suite stopped at
  load and the planted-fault script counted all 36 faults it ran then as caught. It now counts only a failed check;
  a suite that stops is reported as CRASHED and counted as missed. Checks that read a tainted canvas or a missing
  model entry now fail and go on, so a fault shows as a failed check, not a crash.

## 5. Hand-Back

### 5.1 What I Changed

| File (in this module) | What |
|---|---|
| `..._MarkupTool__.js` | Mine. The pen's three types, the chisel highlighter, the Annotation, the eraser's fade, the pill and its API, `onImageForgotten`, `inspect()` |
| `..._MarkupPersistence__.rb` | Mine. Schema 2 (weights, pen types, annotations), A's capture-key line, `Forget`, `Copy` |
| `..._UiLayout__.html` | Only the markup bar block: the Annotation button (inline icon) and the pill's slot |
| `..._Styles__.css` | Only rules starting `.naImageViewer__Markup`: the options, the annotation's icon colour, its text box |
| `tests\markup.ui.test.js`, `markup_looks.ui`, `markup_registry.ui`, `markup_annotation.ui` (new), `markup_persistence.rb.test`, `markup_planted_faults.py` | Mine |
| `95__DevReports\` these notes and the checklist | Mine |

Nothing outside the module was edited. IdeaSpace was read only. No commits, no version bump (A bumps).

### 5.2 Left Out, and Why

- **Pen pressure:** mouse events carry none, and Adam marks up with a mouse; the schema leaves room for it (section
  1.1, and the MANAGER's question to Adam about a pen tablet, section 3.1).
- **IdeaSpace's Sketchy leader wobble:** the note's line offers Digital and Technical; the wobble can follow if wanted.
- **A select tool:** the viewer's markup has none; a note is changed by double-click and moved by drag instead.

### 5.3 Running the Tests

From the module folder (Chrome and Python's Playwright driver, as in every suite here):

```text
node tests/markup_annotation.ui.test.js <playwright driver package> "C:/Program Files/Google/Chrome/Application/chrome.exe"
python tests/run_ruby_checks.py tests/markup_persistence.rb.test
python tests/markup_planted_faults.py [--only N] [--from N]
```

Run `markup_annotation.ui` before `markup_persistence.rb.test`: it writes the real note payload the Ruby reads.
