# Na Noble3d - Component Editor Tools - Development Log
# =============================================================================
# Module : 21__SourceCode__ComponentEditorTools
# Plugin : Na Noble3d Modelling Tools
# Tab    : Entity Utils > Component Inspection

## Overview

HtmlDialog tool for inspecting and editing the selected SketchUp component
instance/definition (Overview, Attributes, Thumbnail tabs), plus a disk-backed
**Component Library Manager** (Gallery + Index tabs) that scans a configured
`.skp` library folder, caches extracted metadata and thumbnails, supports
inline classification and metadata edits written back to each component file,
and places library components into the active model with SketchUp's own
component placement tool, or at the drawing axes origin.

Per-component library metadata lives in the `Na__ComponentLibrary` attribute
dictionary on each definition (code, gallery_name, notes, category, type, and
user custom fields). Category → Type taxonomy is user-editable in Settings and
seedable from the shared SSOT Tags standards file.

Parent migration entry: main devlog **Version 0.5.1** (16-Jun-2026).

# =============================================================================
# VERSION HISTORY
# =============================================================================

# Na Noble3d Modelling Tools - Component Editor Tools
## Version 0.6.13 - 10-Dec-2026 - Send to Notepad: Library Parts in the SketchUp Notepad, and Back to the Gallery

- **What Adam asked for.** "create an api and right click handling to pass a component from my component library to the notebook ... style the chip in the same way as the other and if its clicked it opens the asset browser to that item so there is two way interactivability, on the agent side make it easy for agents to locate the asset being referenced so create a helpful json block etc like the camera tool but to optimise for rapid asset id and retrieval". Built in one session, without WORKERs.
- **Send to Notepad (right-click, Gallery and Index).** Third in both menus, after the two inserts, with its own icon (a spiral pad with an arrow going in, `UiIcons__DialogIcons/Icon__ComponentEditor__SendToNotepad__.svg`; 49 icons now).
  - The page sends the entry's path and the Gallery's own 2D verdict (`na_componenteditortools_send_to_notepad`). Ruby builds the record and hands it to the Notepad: `Na__SketchUpNotepad::Na__LibraryAsset.Na__LibraryAsset__Insert` (Notepad 1.0.3), which shows it as one card.
  - The status line says whether it went. A Notepad that is not loaded, or a part not in the library the Gallery read last, is said plainly.
- **The record agents read (`13__AssetLink`, new).** `Na__AssetLink__Record(entry, hints)` writes, in this order:
  - `SketchUp__LibraryAsset__Record`: the code without its trailing underscores, the name (gallery name, else the definition without its code), definition, category, type, 2D (true, false or null), description, file name, path inside the library, full path, the SketchUp that saved it, library root, set, folder, the thumbnail path (only if the file exists) and when it was sent;
  - `..AssetLibraryGet` and `..AssetLibraryBrowse`: the SketchUp MCP `asset_library` arguments that read it in one call (get by the path inside the library; browse by the code in its set);
  - `..ComponentPlace`: the `component_place` arguments (the full path and a name);
  - `..AgentNote`: one sentence on using them, and that the paths are this PC's.
- **Back to the Gallery (the Notepad card's click).** `Na__AssetLink__Reveal(ref)` finds the entry by path, then path inside the library, then code, file name and definition name, so a path beats an old duplicate that shares its code. It sets the Gallery tab, then opens the dialog or brings it forward.
  - An open window gets the reveal at once (`Na__ComponentEditorTools__RevealAsset`).
  - A new window: Ruby keeps the reveal and the page asks for it once it has loaded (`na_componenteditortools_take_pending_reveal`), so nothing is pushed into a page still loading. One older than a minute is dropped.
  - The Gallery leaves the landing page, clears the search and the folder, sets the part's category and type (and 2D, for a 2D part), draws far enough to reach it, scrolls it to the middle and rings it: a steady blue ring with three soft pulses over 2.6 s, shown whether or not Windows asks for reduced motion. It stays armed for 2.5 s, so the tab's own refresh cannot lose it; any filter, search, 2D or Home change cancels it.
  - A part not in the library: the Gallery searches for its code or name, and the status line says so.
- **Files.**
  - New: `13__AssetLink/Na__ComponentEditorTools__AssetLink__Main__.rb`, `tests/asset_link_unit.rb.test`, `tests/asset_link_page_check.py` and the icon.
  - Changed: `01__AppCore/...AppCore__Main__.rb` (require), `...DialogManager__.rb` (two callbacks and `Na__ComponentEditorTools__LibraryData`, the library read last, from memory or its disk copy), `05__UserInterface/...UiBridge__.js`, `...Tab__Gallery__.js`, `...Tab__Index__.js` and `...Styles__Gallery__.css`.
- **Validation.**
  - `tests/asset_link_unit.rb.test`: 67 of 67, the whole round trip included through the REAL Notepad module: the block it writes, its JSON read back, the card's reveal and the Gallery's push, a Notepad still loading. Four planted faults (code before path, open and closed windows swapped, waiting blocks at the caret, the heading words) each fail it.
  - `tests/asset_link_page_check.py`, the real page in headless Edge with the real 771-entry library result: 19 of 19. The menu item is third with its icon; the path and 2D are sent from the Gallery and the Index; the landing page gives way; the card is drawn, ringed, in view, and the ring goes after its pulses; a 2D part turns 2D on; a missing part is searched by its code; a new window asks once and opens on the Gallery; no page errors.
  - The module's suites: syntax 30 files, advanced 31, detail library 34, MCP operations 102, placement 95, placement bridge 7. `tests/standards_unit.rb.test` still stops at "32 real material recipes loaded", as before; `tests/standards_ui.test.js` needs jsdom, which this PC does not have.
  - `su_ruby.py syntax` (Ruby 3.2.2) and `su_lint.py` clean (0 errors, 0 warnings); `node --check` on every changed script.

### Validation Checklist
- [ ] Restart SketchUp (the Notepad has no Reload Plugin Data of its own, and reads its part and file lists once), then open the Notepad and the Component Editor's Gallery.
- [ ] Right-click a gallery card: Send to Notepad is third, with its icon. Click it: an Asset card appears at the Notepad's caret, and the Gallery's status line says it was sent.
- [ ] Close the Notepad and send another: the Notepad opens and the card goes at the end of the note.
- [ ] The same from the Index tab's right-click menu.
- [ ] Click the Asset card in the Notepad: the Gallery opens on that component, ringed. Then try it with the Component Editor closed.
- [ ] The card's Open button shows the JSON, and its "Show in component library" does the same as the click.

Status: IMPLEMENTED - NOT YET VERIFIED IN SKETCHUP 2027

# Na Noble3d Modelling Tools - Component Editor Tools
## Version 0.6.12 - 10-Dec-2026 - Gallery Upgrade: Landing Page, Nested Filters, 2D Hidden by Default, SVG Icons on Every Button

- **What Adam asked for.** "update the component gallery in na componenet editor tools": SVG icons on every button, "a better filters UI", 2D assets filtered out "unless untoggled", and a new landing page, "first card = All then do building parts, then fixtures by rooms then furniture by rooms, then vale stuff etc", with search and All going to the gallery grid "(but with 2d pre filtered unless toggled off)". The filters to copy the ValeVision Gallery's "filtering nested menu and its animations", because "the dropdowns are so slow and pinfull".
- **How it was made.** A MANAGER session with two graphic designer WORKERs (button icons, landing cards), an ASSISTANT researching the ValeVision Gallery's filters (read only) and a VALIDATOR (gates V1 to V6). Their contract, board, notes, research and error console are in `95__DevReports/`.
- **Landing page (new, `Gallery__Landing__.js`).**
  - All Components first, with its count and how many 2D assets are hidden.
  - Then Building Parts, Fixtures by Room, Furniture by Room, Vale Garden Houses, the other taxonomy categories, any extra data category A to Z, and Unclassified.
  - One card per type that holds components, each with its own picture and count. A type that holds only 2D assets shows dimmed, with "N in 2D".
  - A card opens the grid filtered to it; "See all" opens the whole category; typing in the search opens the grid; Home comes back.
- **Filters (new, `Gallery__FilterPanel__.js`), in place of the three dropdowns.**
  - The ValeVision funnel toggle with its own motion: the label folds over 0.3 s and fades over 0.2 s; the panel opens over 0.3 s (ease) with a 0.25 s fade.
  - Inside, nested one-click lists: Categories with their types, and Library folders as set, section and series. Each choice shows how many components it would give, with the other filters applied.
  - Picking a category clears its type, picking a type sets its category, and a second click clears a choice.
  - Chips under the title show what is on (with Clear all), the toggle's badge counts them, and Escape or a click outside closes the panel.
  - The ValeVision Gallery's own drawer holds plain dropdowns, so the nesting, counts and chips are new here (the researcher's proposal, section 6.2).
- **2D hidden by default.** The 2D switch in the gallery toolbar is off every time the dialog opens and is never saved.
  - 2D means: a folder named `...2dAssets` or ending `__2D`; a file name part `2D`, `Plan2D`, `Elevation2D` or `Section2D`; or a type with "2D" in it. Names such as `FloorShaker2Drawer` stay in.
  - On the 30-Nov library cache that hides 231 of 771: 208 in `Na__CoreLib__2dAssets`, 3 site vegetation and 20 entourage people.
  - The grid's header says how many are hidden. A grid left empty by the switch offers "Show N 2D assets".
- **Search.** Every word must match one of: the code, gallery name, definition name, file name, description, category or type. It runs 120 ms after typing, and Escape clears it.
- **Icons on every button.** 48 house line icons in `UiIcons__DialogIcons/Icon__ComponentEditor__<Id>__.svg`.
  - Ruby reads them (`na_componenteditortools_get_icons`, `Na__ComponentEditorTools__IconSet`) and `Na__ComponentEditorTools__UiIcons__.js` puts them inline, so CSS colours them: navy on white, white on the blue active state (plugin skill L071).
  - The tabs are icon-led: the active tab also shows its name, and every name is in the tooltip and the aria-label (plugin skill L070).
  - The page's own 30 buttons have icons, and so do the Index and Settings rows, Copy Stats, Monitor Selection, the context menu and the Advanced editor's row buttons.
- **Card pictures.** 53 illustrations in `UiIcons__GalleryCards/Card__<Category>__<Type>__.svg`, drawn in the house line style from the library's own families where they exist (the range cooker, the pedestal sink, the scroll-arm sofa, Vale's column, finial and hopper). Home Office borrows Office. A type without its own picture borrows the nearest one, or else Generic.
- **The 260-character path limit (found and fixed in this version).**
  - With the first, longer folder names, the dialog's browser could not open 17 cards with paths of 260 to 273 characters (`net::ERR_FILE_NOT_FOUND`), so they showed the plain picture. The icons were only 5 characters inside the limit.
  - Both folders and the card names were shortened, so every icon and card path is now 235 characters or fewer.
  - The icon reader skips and names any icon over the limit, instead of losing the whole set (plugin skill L187).
- **Smaller changes.**
  - A click on a button's icon or label lands on the button, which keeps the four delegated "Enable Monitor Selection" buttons working (L188).
  - In a narrow dialog the gallery tools wrap onto their own line, and the grid's header stays pinned while scrolling.
- **Found in passing, not changed.** The main stylesheet `Na__ComponentEditorTools__Styles__.css`, untouched by this version, uses three colours it never defines: `--naComponentEditor_TabPanel` (line 686), `--naComponentEditor_Muted` (lines 1477, 1514 and 1649) and `--naComponentEditor_BgAlt` (line 1519). Those lines draw with no background, or in the normal text colour instead of the muted one. The fix is three definitions in its `:root` block, left for Adam to decide. The new gallery styles use only defined colours, and none of ValeVision's (its `--Vale_BorderMedium` is undefined there too, so its own borders never draw).
- **Files.**
  - New in `05__UserInterface/`: `Na__ComponentEditorTools__UiIcons__.js`, `...Gallery__Landing__.js`, `...Gallery__FilterPanel__.js`, `...Styles__Icons__.css` and `...Styles__Gallery__.css`.
  - New folders: `UiIcons__DialogIcons` (48) and `UiIcons__GalleryCards` (53).
  - Changed: `...UiLayout__.html`, `...Tab__Gallery__.js` (rewritten), `...Tab__Index__.js`, `...Tab__Settings__.js`, `...Tab__Advanced__.js`, `...GeometryClipboard__.js`, `...UiBridge__.js`, `01__AppCore/...DialogManager__.rb` and `...PathResolver__.rb`.
  - The Index tab's own filters are unchanged.
- **Validation.**
  - The page driven offline in headless Edge (Playwright) with the real 771-entry cache:
    - 540 shown with 231 2D hidden;
    - Bathroom Fixtures 142, or 212 with 2D on (70 badged 2D);
    - People offers "Show 20 2D assets", and showing them gives 20;
    - the folder Vale Garden Houses, Columns gives 40, and the search "sofa" gives 71;
    - Escape and a click outside close the panel, and the grid's header stays pinned after a 900 px scroll;
    - 156 of 156 icon holders painted, every visible button on all 8 tabs and all 3,859 Index row buttons have their icons;
    - no failed file loads, no page errors.
  - VALIDATOR gates V1 to V6 PASS: icons, cards, the 20-Series copies, code, the page, and the module's suites. Its path-length FAIL was raised at 12:34 and closed at 12:41.
  - `tests/standards_unit.rb.test` still stops at "32 real material recipes loaded", as it did before this job.
  - `su_ruby.py syntax` and `su_lint.py` clean on both Ruby files (0 errors, 0 warnings), and `node --check` clean on every changed script.

### Validation Checklist
- [ ] Reload Plugin Data (Settings, Reload Plugin), then open the Gallery tab.
- [ ] The landing page lists All Components, then Building Parts, Fixtures by Room, Furniture by Room and Vale Garden Houses, every card with its own picture (none with the plain cube except "Other").
- [ ] Bathroom Fixtures opens the grid with 142 and no 2D; the 2D switch shows all 212.
- [ ] Close and reopen the dialog: the 2D switch is off again.
- [ ] Filters: open, expand Fixtures by Room, pick a type, and check the chip and the badge; Escape and a click outside close it.
- [ ] Type a word in the search on the landing page: the grid opens with the matches; Home goes back.
- [ ] Every tab shows its icon, the active tab its name too, and hovering shows each name.
- [ ] Right-click a card: the menu items have icons, and Insert At Cursor places it.
- [ ] The Ruby Console shows no "[Na__ComponentEditorTools] Icon ... skipped" line.

Status: IMPLEMENTED - NOT YET VERIFIED IN SKETCHUP 2027

# Na Noble3d Modelling Tools - Component Editor Tools
## Version 0.6.11 - 04-Dec-2026 - Two-Way 06__Profiles Export, ProfileSweepInstance Assemblies & Governance Defaults

- **What changed.** Extended `12__McpOperations/Na__ComponentEditorTools__McpOperations__DetailLibrary__.rb` (`Na__McpDetailLibrary`) and `Main__.rb` (`1.1.0`) for Object Library 2.2 (`06__Profiles` and `ProfileSweepInstance` roof/lantern members):
  - Added `Na__ComponentEditorTools__ExportDetailProfile`: exports flat `Z = 0` cross-section faces or vertical `+Z` extruded reference columns anchored to `00__OriginPoint` (`03 - Datum`), normalising `face.outer_loop` to CCW and inner chamber hole loops to CW, ear-clipping `Region__Triangles` and `Region__AreaSqMm`, generating the deterministic `300 mm` `+Z` `Geometry3d` stub + `Views2d__TopPlan`, and emitting `Na__Asset__Plan2D__Top` (`Line` segments, `ArcCount: 0`) for direct Lantern Designer `SectionLoopBuilder` parity.
  - Updated `ExportDetailAssembly` (`WalkAssemblyChildren`) and `ImportDetailToSketchUp` for two-way `ProfileSweepInstance` (`Node__Sweep` start/end datum points, `Sweep__UpSuVector`, mitre/plumb cut planes, and split-arris vs smooth-moulding normals).
  - Registered `44_1000..44_3000`, `45_1000..49_1000`, `50_1000`, and `30_2xxx` series bands in `DefaultSeriesFolder` / `DefaultClassification`, and changed the default export governance status from `'Approved Standard'` to `'Under Review'` (`L055`).
- **Validation.** Offline `su_lint.py` (`0` errors, `0` warnings), `su_ruby.py syntax` (`7/7` clean), `tests/detail_library_unit.rb.test` (`34 of 34` passed), and `tests/mcp_operations_unit.rb.test` (`86 of 86` passed). Not yet tested inside SketchUp.

# Na Noble3d Modelling Tools - Component Editor Tools
## Version 0.6.10 - 01-Dec-2026 - Two-Way ValeVision Detail Library (Object Library 2.1) Export and Reconstruction

- **What Adam asked for.** Full MCP and two-way SketchUp parity for `ValeVision | Detail Library`: export individual Components and Products or whole nested Assemblies from SketchUp 2027 in house-style columnified JSON alongside co-located `.skp` source masters, and reconstruct any Detail Library asset or assembly JSON back into editable SketchUp definitions for human editing and auditing.
- **Added `12__McpOperations/Na__ComponentEditorTools__McpOperations__DetailLibrary__.rb` (`Na__McpDetailLibrary`):**
  - `Na__ComponentEditorTools__ExportDetailAsset`: captures `00__OriginPoint` local coordinates, smooth `face.mesh(7)` normals, styled edges (`soft`, `smooth`, `hidden`, `MTE###` edge colours), and 2D Front/Right/Top orthographic linework into `DetailAsset__Record__*` JSON, saves the `.skp` into `ServerData__SourceCadFiles/`, and updates `ObjectLibrary__MasterIndex__.json`.
  - `Na__ComponentEditorTools__ExportDetailAssembly`: walks nested assembly groups/instances, exports unique `NN_NNNN` child parts once, decomposes instance transforms (`PositionSuMm`, `RotationSuDeg`, `Scale`), turns `ROT###` hinge linework helpers into `HingePivot` joints, saves the `.skp` master, and writes columnified `AssemblyData__.json`.
  - `Na__ComponentEditorTools__ImportDetailToSketchUp`: reads any `Vale__Id` or JSON record from `10__ObjectLibrary__ValeStandards/`, resolves `MAT###` and `MTE###` colours from `Na__Common__DataLib__CoreSuEntityStandards`, and rebuilds linked `ComponentDefinition`s, `00__OriginPoint` markers, `ROT###` hinge helpers, and nested assembly instances in one undo step.
- **Validation.** Offline `tests/detail_library_unit.rb.test`, `tests/mcp_operations_unit.rb.test`, `tests/syntax.rb.test`, `su_ruby.py syntax`, and `su_lint.py` all clean. Not yet tested inside a live SketchUp window.

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.6.9 - 30-Nov-2026 - Insert Loads Library Files Saved by SketchUp 2027

- **What Adam asked for.** "Look into my asset browser plugin for some reason it won't let me load this particular bath asset." Inserting 17_4033 (Freestanding Bath and Tap Assembly) from the Gallery in SketchUp 2026 showed `RuntimeError: Model is of a newer model version that can be opened, but some information might be lost. Use 'allow_newer: true' option to load the file.`
- **The cause.** 17_4033 was saved by SketchUp 27.0.267. `DefinitionList#load` refuses a file saved by a newer SketchUp unless it is given `allow_newer: true`, and both Insert loads (At Cursor and At Axis) called it without. The Gallery's own read has passed `allow_newer: true` since 17-Nov-2026, which is why the card showed with its thumbnail while Insert failed.
- **How many files.** On 30-Nov-2026, 31 of the library's 714 `.skp` files (archive folders skipped) carry 27.0.267, and Insert failed on all of them in this SketchUp for the same reason:
  - bathroom: 17_4032, 17_4033 and the bath filler 17_4043;
  - chimney pots 13_2031 to 13_2034, the wall lantern 17_7001, the finial 50_2022;
  - outdoor dining: 18_9002 (3D and Plan2D), 18_9051, 18_9061;
  - silhouette people 60_0301 to 60_0306 and 60_0321 to 60_0326;
  - Vale columns 10_2021, 10_2022, 10_2601, 10_2602, 10_6003, 10_6004.
  The Gallery cache read all 31 without error (`newer_version: true`, `file_version: 27.0.267`).
- **The fix.**
  - A new `Na__LibrarySafeLoad.LoadForPlacement` loads through the same `na_load` as the Gallery's read: a plain load first, and only a file SketchUp refuses as newer is loaded again with `allow_newer: true`. It still runs inside `WithoutIdNotices`, so the 17-Nov speed-up stands.
  - Insert At Cursor and Insert At Axis both use it. The undo steps are unchanged: "Na Library - Load" then SketchUp's placement, or the one "Insert At Axis" step.
  - After the usual words, the status line says which SketchUp saved such a file: "Saved by SketchUp 2027 (27.0.267): SketchUp 2026 leaves out anything it cannot hold."
  - `SavedByText` is now the one place that words the saving version; the edit refusal (`na_newer_message`) uses it too.
- **What stays the same.**
  - Editing a newer file's library data from this SketchUp is still refused, with the version named: saving it back would lose what 2026 cannot hold.
  - A file this SketchUp wrote loads exactly as before, without `allow_newer`.
  - Any other load error still aborts and is reported as before.
- **Not changed, same cause (Adam's call).** These still load a newer file without `allow_newer`:
  - `12__McpOperations/...McpOperations__Catalogue__.rb`: the `asset_library` details read and the audit's deep name read;
  - Noble 3D Tools' Insert Component In Place (`06__SourceCode__InsertComponentInPlace`).
- **Also in these files since 0.6.8, without an entry of their own:** the 17-Nov-2026 Agent Outliner speed-ups (Refresh in steps, loads without id notices, reads with `allow_newer`), commit e227fcd3.
- **Validation.**
  - `tests/placement_unit.rb.test`: 95 of 95 under Ruby 3.2.2, 16 of them new. Against the committed code the same suite fails exactly the 11 newer-file checks (84 of 95).
  - `tests/mcp_operations_unit.rb.test` 86 of 86; `tests/advanced_unit.rb.test` 31; `tests/syntax.rb.test` 28 files; `su_ruby.py syntax` 6 of 6 in `08__LibraryManager`; `su_lint.py` clean on both files.
  - `tests/standards_unit.rb.test` stops at "32 real material recipes loaded", and `tests/advanced_integration.rb.test` runs only inside SketchUp. Neither loads the files changed here.
  - That SketchUp 2026.2 loads these very files with `allow_newer: true` is shown live by the Gallery cache written at 18:07 on 30-Nov-2026.
- **What offline cannot prove.** The placement in SketchUp and the status line's look. The header reader is stubbed in the suite, because the offline Ruby has no UTF-16LE converter. Not run under Ruby 3.4: SketchUp 2027 is not installed on this PC.

### Validation Checklist

- [ ] Reload Plugin Data in Na Noble3d Modelling Tools in the window you insert from: each SketchUp window keeps the code it loaded.
- [ ] Gallery, 17_4033, Insert At Cursor: the status line ends "Saved by SketchUp 2027 (27.0.267): ...", the bath follows the cursor, a click places it and Tab turns it.
- [ ] Ctrl+Z once takes the placement; a second Ctrl+Z takes the "Na Library - Load" step.
- [ ] Insert At Axis with 17_4043 (the filler): placed at the axes origin, and one Ctrl+Z takes it.
- [ ] Insert a 2026 file such as 17_4031: no "Saved by" note.

Status: IMPLEMENTED - NOT YET VERIFIED IN SKETCHUP 2026

## Version 0.6.8 - 05-Nov-2026 - Library Save: `rename_in_model` Renames the Placed Copy

- **What Adam asked for.** Filing the Northway columns (10_2601, 10_2602), `asset_library_edit save` with `rename_in_model` wrote a correct file, but the placed copy kept its old name, with the note "the name is still reserved in this SketchUp session". He said "Yes, fix them".
- **The cause.** It could never have worked on a new name. `SaveDefinition` applied the name inside its always-aborted operation to write the file, and a rename that `abort_operation` takes back leaves the name reserved in that model. `RenameInModel` then asked for the same name and got `...#1`.
- **The fix.** With `rename_in_model`, the rename is committed first, as one undo step, and the save follows. By then the definition already has the name, so `ApplyName` does nothing inside the aborted operation and nothing is reserved.
- **Two smaller changes in the same place.**
  - The placed copy now gets the `description` as well as the library data, so the file and the copy match. L153 of the skill used to do that by hand.
  - The result says `renamed_in_model: true`. Before, success was silent and only a failure left a note.
- **What stays the same.**
  - A plain save still leaves the model unchanged, and still reserves the name in that model, because the file has to be written under it. To rename the placed copy as well, pass `rename_in_model` on that first save. Renaming it later still means saving and reopening the model.
  - A name another definition already holds in the model: the save writes the file, renames nothing in the model, and says so in a note, as before.
- **New failure wording.** If SketchUp cannot write the file after the rename, the error says the component was already renamed and that Ctrl+Z puts it back.
- **Validation.**
  - `mcp_operations_unit`: 86 of 86 pass, 10 of them new. The fake model now reserves a name a rollback took back, as SketchUp does. On the old code 5 of the new ones failed.
  - Live, in a throwaway SketchUp 27.0.267 window on a scratch library, with the real library untouched: the placed copy took the exact name with no `#1`, the file read back right through the C API, one Ctrl+Z took back only the rename, and Redo restored it. Saving again over its own file, a plain save, a name clash and `revert` all behaved as above.

### Validation Checklist

- [ ] Run Reload Plugin Data in Na Noble3d Modelling Tools in each window that was already open. A new window has the fix already.
- [ ] Save one component with `rename_in_model` in a real model. The Outliner should show the library name, and one Ctrl+Z should put the old one back.

## Version 0.6.7 - 03-Nov-2026 - Insert At Cursor: Tab Turns the Component, Just After the Click

- **What Adam asked for.** Tab rotation back. 0.6.6 lost it by moving to SketchUp's own placement tool.
- **Why it comes after the click.** SketchUp's tool passes no keys to Ruby, and Ruby cannot turn its preview. A preview drawn in Ruby could turn, but would give up the native feel 0.6.6 was for.
- **How it works.**
  - A `ToolsObserver` sees the placement tool end. A new instance of the definition means it was placed; none means it was cancelled.
  - A small Ruby tool then holds the keyboard until the next click, Enter, Esc or tool change. Each Tab turns the component 90 degrees, and holding Tab turns it once.
  - It has no mouse move handler, so it cannot bring back what 0.6.6 removed: it writes only when Tab is pressed.
  - The new component is selected, so M or Q carry straight on with it. Any other key goes to SketchUp as usual.
- **The turn.** About the component's own origin (where you clicked) and its own blue axis. The old tool turned about the drawing axes' blue. They are the same on a normal placement, and a component glued to a wall stays on the wall.
- **Coordinates.** It reads the instance's own `transformation` and gives the rotation to its parent's `transform_entities`. Both are world in an open context and local otherwise, so they always agree and nothing is converted.
- **Undo.** Each Tab is a transparent operation appended to the placement, so one Ctrl+Z takes the placement and its turns together. There is no undo for a single turn: four Tabs bring it back round.
- **What is different to use.**
  - The click that ends the step does what the Select tool's click would: it selects what is under it, or clears the selection. A double-click or a box drag started with that click does not register, so the next one is the first that works.
  - Esc in the step finishes and keeps the component. Esc while placing still cancels.
  - The dialog line now follows the placement, replacing the 0.6.6 note that it stays on "click in the model": it says when it is placed or cancelled, and clears when the step ends.
- **Files.** `08__LibraryManager/...__PlacementTool__.rb` (two new classes: `...__PlacementWatch` and `...__PlacedTurnStep`), `tests/placement_unit.rb.test`. Signatures are unchanged and the dialog's JS did not change.
- **Validation.**
  - `tests/placement_unit.rb.test`: 79 of 79 under Ruby 3.2.2, 47 of them new. 40 deliberate breakages were each caught; the first run let one through (a closed model), so that check was strengthened. The committed code cannot finish the suite, because the step does not exist there.
  - `tests/placement_bridge.test.js` 7 of 7; `tests/mcp_operations_unit.rb.test` 76 of 76; `tests/syntax.rb.test` 28 files.
  - Live in 27.0.267, with nothing placed: the file compiles under Ruby 3.4.9. `place_component` then `select_tool(nil)` showed the tool is `ComponentTool` 21013, its event fires before `place_component` returns, and `SelectionTool` 21022 follows. That started and ended a tool in the open model, from and back to Select.
  - Not run: the suites under Ruby 3.4. Nothing has been clicked in SketchUp, so the tool change after a real placing click is simulated in the tests, along with Tab reaching the step and the undo chaining. Those lead the checklist.

### Validation Checklist
- [ ] Reload Plugin Data, then place something. After the click, the status bar says Tab turns it, and the component is selected.
- [ ] Press Tab with no extra click. It turns 90 degrees about the point you clicked. Four Tabs bring it back.
- [ ] Hold Tab. It turns once.
- [ ] Place, Tab twice, Ctrl+Z once. The placement and the turns all go, and earlier work stays.
- [ ] Place, then press Esc or Enter, then click empty space. Each ends the step, and the component stays.
- [ ] Place, then click another object. It is selected, as with the Select tool.
- [ ] Place, then press M. The Move tool picks up the new component straight away.
- [ ] Place, then click another card. The new preview starts as normal, and Tab works after that placement.
- [ ] Click a card, then Esc, or pick another tool. No step comes up, and the dialog says the placement was cancelled.
- [ ] Orbit with the middle button during the step. Tab still works afterwards.
- [ ] Place and Tab inside a box in a group that is moved AND rotated, nested three deep, and in a scaled group. It turns on the spot, about that group's blue axis.
- [ ] A window with Glue To set: place it on a wall and press Tab. It turns in the plane of the wall and stays glued.

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.6.6 - 03-Nov-2026 - Insert At Cursor: SketchUp's Own Placement Tool

- **What Adam asked for.** Placing an asset from the PainterlyNPR Asset Library feels far nicer than from this Gallery. Insert At Cursor felt broken, sometimes got stuck, and took several undos to clear. Insert At Axis works well and stays.
- **Why it felt broken.** Insert At Cursor was a Ruby tool that added a real instance at the origin and moved it, instead of previewing it. From the code unless marked:
  - Every mouse move changed the model outside any operation, so each one was its own undo step.
  - The `InputPoint` could pick the instance under the cursor, so the component chased its own geometry.
  - Every pick was rounded to a 1 inch grid, so snaps to endpoints and edges missed.
  - `deactivate` did not remove the instance: changing tool, or clicking another card, left it stranded in the model.
  - `getExtents` called `Entities#each` with no block. Checked live in 27.0.267: that raises `LocalJumpError`, so it failed every time SketchUp asked for the extents.
- **The fix.** Insert At Cursor now does what the NPR library does, `Model#place_component(definition, false)`:
  - The preview is SketchUp's and the model is untouched until the click. Esc or a tool change leaves nothing behind.
  - Inference, Glue To and Cut Opening behave as they do from the Components panel, and it places into whatever group is open.
  - This file computes no transformation, so there is nothing to convert twice (the coordinate rule).
- **One addition the NPR library does not have.** `Sketchup.focus` hands the keyboard to the model window straight after, so Esc and the arrow locks should work without a click in the model first.
- **Also taken from the NPR library.**
  - A file already in the model is reused, with no disk read and no undo step. This plugin finds it by file path (`LoadedDefinitionFor`); the NPR library finds it by name.
  - A new file loads as one named step (`Na Library - Load <file>`).
  - The dialog paints "Getting <file> ready..." before it calls Ruby, because a big file blocks SketchUp while it loads.
- **Insert At Axis.** It places as before, but the load and the instance are now one operation: one undo the first time a file comes in, where it was two.
- **What is different to use.**
  - Tab no longer rotates during placement. SketchUp's tool does not pass keys to Ruby, so rotate after placing.
  - The 1 inch grid is gone; SketchUp's inference decides where it lands.
  - The first placement of a new file is two undo steps: the placement, then the load. Later placements are one. The NPR library is the same.
  - The status line stays on "click in the model" after the click, because nothing tells Ruby the native tool has finished.
- **Files.** `08__LibraryManager/...__PlacementTool__.rb` (rewritten; the Ruby tool class is gone), `05__UserInterface/...__UiBridge__.js`, new `tests/placement_unit.rb.test` and `tests/placement_bridge.test.js`. The two public signatures are unchanged, so `DialogManager` did not change. After Reload Plugin Data the old class stays in memory until SketchUp restarts, but nothing uses it.
- **Validation.**
  - `tests/placement_unit.rb.test`: 32 of 32 under Ruby 3.2.2. The old code fails 20 of them, and 11 deliberate breakages of the new code were each caught.
  - `tests/placement_bridge.test.js`: 7 of 7. The old bridge fails it.
  - `tests/mcp_operations_unit.rb.test`: 76 of 76.
  - Live and read-only in 27.0.267: the file compiles under Ruby 3.4.9; 14 of 14 library definitions in an open model were found by their own path; a full scan took 0.1 ms.
  - Not run: the suites under Ruby 3.4, because the offline runner cannot boot SketchUp 2027's DLL. Nothing has been clicked in SketchUp: the feel, `Sketchup.focus` and the undo counts are in the checklist for Adam.

### Validation Checklist
- [ ] Reload Plugin Data, then close and reopen the dialog (its JS is built in when it opens).
- [ ] Gallery: click a card and move into the model. The preview follows smoothly and snaps to endpoints and faces exactly.
- [ ] Press Esc without clicking in the model first. It cancels and nothing is left behind.
- [ ] Click a card, then press an arrow key while moving. The axis lock works straight away.
- [ ] Click a card, then pick another tool. Nothing is left at the origin. Click a card, then click a different card. The new asset replaces the preview.
- [ ] Place an asset already in the model, then Ctrl+Z once. It is gone. Your earlier work is still there, and earlier undo steps still work.
- [ ] Place an asset new to the model. Ctrl+Z removes the placement, and a second Ctrl+Z (`Na Library - Load...`) removes the load.
- [ ] Place into a box inside a group that is moved AND rotated, nested three deep, and into a scaled group. It lands where you click, square to that group.
- [ ] Change the drawing axes with the Axes tool and place an asset. Check it lines up with the new axes, as the old tool did.
- [ ] Index tab: the Insert button, double-clicking a thumbnail and the right-click Insert At Cursor all behave the same.
- [ ] Insert At Axis, first time for a file: one Ctrl+Z removes it. It still lands on the drawing axes origin, including in an open group.
- [ ] A component with Glue To set (a window): it glues to a wall and cuts its opening.
- [ ] A large library file: the status line says "Getting ... ready..." before SketchUp pauses.

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.6.5 - 26-Oct-2026 - Multi-Machine Studio Library Root Fallback

- **What Adam asked for.** He works between two studio machines where the component library root lives at either `D:/06_CoreLib__Web3D/SketchUp__SourceFiles/10__SketchUp__CoreComponentLib` or `D:/30__Weblib__3dAssets/SketchUp__SourceFiles/10__SketchUp__CoreComponentLib`.
- **Automatic fallback.** `Na__UserConfig.Na__ComponentEditorTools__LibraryPath` (`01__AppCore/Na__ComponentEditorTools__AppCore__UserConfig__.rb`) and `07__UserData/Na__ComponentEditorTools__UserConfig__.json` (`components_library_fallback_paths`) now check if the primary `components_library_path` exists on disk, and if not, automatically select the existing studio root on the current machine.
- **Tests.** Fixed Windows 8.3 short temp path expansion (`File.realpath(Dir.mktmpdir(...))`) in `tests/mcp_operations_unit.rb.test`; 76/76 checks pass.

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.6.4 - 30-Sep-2026 - Library Tools for Agents (12__McpOperations) and Safe Library Loading

### Overview
Adam asked for agents to use the library the way he does in the Gallery and Index, and to save new assets with the right folder, number and name. The new `12__McpOperations` folder is the seam the Na SketchUp MCP (1.0.3, tools `asset_library` / `asset_library_edit`) calls. Building it exposed a data-loss bug in how the Gallery loaded library files, so that is fixed too. The same tools then tidied `Na__CoreLib__3dAssets`: 67 steps, journaled.

### Update 01 - Safe Library Loading (Extractor and Editor)
Three things were checked live in SketchUp 2026.2 on 30-Sep-2026:
- `DefinitionList#load` brings every nested definition with it (20 for the fleur-de-lis finial). The Extractor removed only the top one, so each Reload Library left orphans in the open model. The finial test model had gathered 877 unused definitions.
- Loading a path that is already loaded returns the **same** definition, placed instances and all. `definitions.remove` on it deletes those instances.
- A name clash, even with a name SketchUp still reserves from an earlier rename in the session, renames the loaded definition (`...Type-01` became `...Type-#1`). Saving it back writes the `#1` into the file. That is how `#1` and `#4` names reached several library files.

The fixes:
- New `08__LibraryManager/Na__ComponentEditorTools__LibraryManager__SafeLoad__.rb`:
  - `WithTemporaryDefinition` loads inside `start_operation ... abort_operation`, which takes everything back out.
  - `LoadedDefinitionFor` finds a file already loaded in the model.
  - `ApplyName` sets a name and proves it held, moving a visible clash aside only inside an aborted operation.
  - `Na__LibraryInUseError` refuses a placed file when asked to.
- `Extractor.ExtractFromFile` and `Editor.LoadEditSaveRemove` now use it. Nothing is removed any more, so a placed component can never be deleted. The Editor puts a `#n`-suffixed load name back to the file name before saving.
- Proved live: the Gallery's own extraction re-read 49 renamed files in 24 s, and the model's definition count did not change (908 before, 908 after). A load plus thumbnail inside the operation also aborts cleanly.

### Update 02 - 12__McpOperations: The Agent Seam
- `...__Main__.rb` is the seam: `Na__McpOperations.Na__ComponentEditorTools__McpRead(action, params)` / `...McpEdit`, and `Na__McpOperationsError` (code, message, hint, details).
- `...__Convention__.rb` handles names and codes:
  - parse into kinds (filed, placeholder, short or letter code, old prefix, unfiled, uncoded);
  - name issues (trailing `__`, runs of underscores, spaces, line breaks, `#n` suffixes, segment characters, known typos);
  - folder issues (code versus category folder, bare series folders, series thousands);
  - mechanical fixes;
  - series and family ranges, and the next free numbers (codes ending in 0 are kept for folder bases).
- `...__Catalogue__.rb` does overview, browse, get (with the Gallery thumbnail), next_code, check_name and audit. It reads file names and the extract cache only, and opens files only in `get` and a deep `audit`.
- `...__Plan__.rb` runs every change as a plan:
  - It is played first on a virtual copy of the file list: targets must be free (case-insensitive), names must follow the convention, placed components are refused, no code may be used twice by a touched file, and no path may exceed Windows' 259 characters.
  - Then it is applied in order within a time budget. It keeps a journal under `<library>/00__Archive/00__McpLibraryJournals/<id>/` with byte copies of rewritten files, originals kept for archives, and removed files. `revert` walks it backwards, and nothing is deleted.
- `...__AssetOps__.rb` does save, rename, move, update, archive, create_folder and refresh as one-step plans.
- `...__Archive__.rb` writes Adam's archive style (30-Sep-2026): a single-entry zip made with Ruby's own zlib into the set's `00__Archive` as `<name>__30-Sep-2026.zip`. The zip is read back and compared before the original moves into the journal.
- `DialogManager` gains `Na__ComponentEditorTools__ForgetLibraryCache`. After a change on disk the next Gallery or Index visit re-scans, and an open dialog shows a status line.

### Update 03 - Library Convention Config
- New `07__UserData/Na__ComponentEditorTools__LibraryConvention__.json`. It holds the rules as data:
  - the default set, the journal folder, holding folders and unfiled prefixes;
  - the archive date suffix, the allowed segment pattern and word fixes;
  - the category numbers with their tag names (existing and proposed) and taxonomy defaults;
  - series taxonomy defaults.
- The numbering it records was read from Adam's Na and Va libraries:
  - category folders mirror the SSOT tag numbers (08 and 09 site, 11-19 building elements, 60 entourage);
  - a series folder `NN_S000__Name` owns its thousand;
  - a flat category numbers in hundreds families.

### Update 04 - The First Tidy (Na__CoreLib__3dAssets)
- Journal `20260930-142039__Na-CoreLib-3dAssets-tidy-30-Sep-2026` holds the 67 steps:
  - 5 new folders and 7 series folders given their prefix;
  - 34 code fixes: 27/28/29 prefixes (the Proposed tag numbers) back to 17/18/19, four uses of 13_2025, 04_ and ADR codes, 85_85, and loose root files filed;
  - 2 definition-name fixes and 12 trailing `__` names;
  - the older Covered Type-06 pot zipped to `00__Archive/13_2025__ChimneyPot__Covered__Type-06__30-Sep-2026.zip`;
  - rip-downs, orphan `.skb` backups and the old naming example parked.
- Blank Category / Type library data was filled from the folder. Nothing was overwritten.
- Checked afterwards, headless through `11__HeadlessLibrary/capi.py`: 58 visible files. Every definition name matches its file, every name is `NN_NNNN__...__`, no code is used twice, and every code matches its category folder. The zip passes `testzip` and matches the kept original.
- The first run stopped at step 39. A journal backup path was 260 characters, and SketchUp's Ruby cannot open that. The sofa file was untouched. Journal file names now shorten themselves when needed, and the dry run refuses long target paths. The run then continued from the journal.

### Update 05 - Tests
- New `tests/mcp_operations_unit.rb.test` (76 checks). It uses a throwaway library in a temp folder and a fake SketchUp model with rollback, and covers the convention, catalogue, dry runs, clashes, duplicate codes, the placed-component refusal, apply and exact-byte revert, save, rename, archive zips, long paths and SafeLoad. Run it with the Na SketchUp MCP runner:
  `python <Plugins>/Na__SketchUpMcp__Modules__/40__Tests__Validation/Na__SketchUpMcp__Tests__RunRubyChecks__.py <this module>/tests/mcp_operations_unit.rb.test`
- `tests/syntax.rb.test`: 28 files compile. `advanced_unit` 31 of 31 pass. Two older suites did not run offline, and neither is affected by this change. `standards_unit` expects 32 SSOT materials, but the materials file changed in commit e8fc6f3. `advanced_integration` runs only inside SketchUp (it calls `UI.start_timer`).

### Validation Checklist
- [ ] Reload Plugin Data, open the Gallery: the renamed components show under their new names and folders (switch tabs once if it was already open).
- [ ] Reload Library in the Gallery, then check Window > Model Info > Statistics: the definition count does not grow. Purge Unused clears the 877 orphans left in `02__BespokeFinialTest` by the old code.
- [ ] Index: edit a Gallery Name on a component placed in the open model. The placed copies stay.
- [ ] Open `Na__CoreLib__3dAssets/00__Archive/13_2025__ChimneyPot__Covered__Type-06__30-Sep-2026.zip` in Explorer: it holds the .skp.

---

## 24-Sep-2026 — Advanced editor SSOT dropdowns

- Query reads the shared local Tags and Materials JSON collections directly. Each
  editor row has a grouped dropdown, collection search and description. Query again
  refreshes the collection; changes to its source files invalidate pending swaps.
- Retag all uses creates/reuses the chosen standard tag and reassigns all matching
  entities, including nested and unused definitions. Original tags remain available.
- Swap all uses builds the selected material through Noble's existing material
  builder, with default inheritance, colour, opacity, PBR and renderer metadata.
  Face fronts/backs and group/component materials are reassigned. Selecting Default
  clears direct assignments, allowing SketchUp's usual material inheritance.
- A same-named material is refreshed from a fresh SSOT recipe; its original is
  retained under a unique `__BeforeSSOT` name and all its uses move to the new one.
  This prevents old textures or PBR maps leaking into the standard material.
- Each swap is one undoable operation with entity/assignment verification. An
  incomplete material/tag build aborts the transaction. Save file + backup remains
  the explicit disk-save step. SSOT files themselves are read-only.
- Regression checks: actual SSOT parsing and material recipes, nested/front/back
  replacement, missing/existing target tags, stale data, failed build rollback,
  protected default tag, grouped dropdown filtering and callback payloads. Native
  SketchUp visual verification is separate from the isolated Ruby/DOM tests.

API references: [material properties](https://ruby.sketchup.com/Sketchup/Material.html),
[entity assignments](https://ruby.sketchup.com/Sketchup/Drawingelement.html),
[face back materials](https://ruby.sketchup.com/Sketchup/Face.html#back_material=-instance_method).


# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.6.3 - 12-Aug-2026 - Export Tab: 2D Projection Fixes (Faceted Curves + Seam Stragglers)

### Overview
Two pre-existing defects in the 2D projection pipeline, both surfaced while auditing the first 1.2.0 exports of `47_1001__ValeRoofSystem__RidgeBlock__StandardOctagonalBlock__`. Neither was caused by the 0.6.2 edge-style work — the 3D capture and the 2D projection are separate paths — but both corrupted the Top Plan badly enough to block sign-off.

### Update 01 - Faceted ArcCurves must not export as arcs
- Octagons, hexagons and coarse "circles" are all `Sketchup::ArcCurve`, with the radius being the **circumradius** and every vertex sitting exactly on the circumcircle. `BuildViewPaths` only tested `is_a?(Sketchup::ArcCurve)`, so all 8 straight sides of the octagonal shaft were emitted as 45° arcs — 8 × 45° = 360°, drawing a circle right through the block outline.
- Confirmed from the export data: arc endpoints are the octagon corners (±27.96, ±67.5), chord 55.918 mm against an arc length of 57.383 mm, so every side bulged out by 1.5 mm.
- **First attempt used `Curve#is_polygon?` and failed.** The follow-up audit export still contained all 8 arcs. That method records how a curve was *created*, not how it looks, and returns false for a "circle" drawn with 8 sides or for an exploded or copied polygon. Wrong discriminator.
- `CurveIsFaceted` now measures tessellation density normalised to a full turn — `edge_count * 2PI / sweep` — and treats anything below `NA_ARC_MIN_SEGMENTS_PER_TURN` (16, i.e. chords departing their arc by more than about 2% of radius) as faceted. Independent of how the curve was built, and identical whether the group holds one 8-edge curve or eight 1-edge curves (both resolve to 8 per turn). `is_polygon?` retained as an additional trigger.
- Classification check: octagon 8/turn and 12-sided 12/turn export as lines; SketchUp's default 24-segment circle, fine circles and part-arcs export as true arcs, so lathe rings are unaffected.
- The same circumcircle property also fools the chain circle refit — a 12-sided shape fits a circle with zero radial residual. Faceted segments are tagged `:no_circle_fit`, `FitChainsToCircles` skips any chain containing one, and `DedupeSegments` propagates the tag onto a surviving coincident duplicate so it cannot be laundered away. Tagging rather than raising `NA_CIRCLE_FIT_MIN_POINTS` keeps genuine part-circle chains refittable.

### Update 02 - Hidden-edge cull now samples edge interiors
- Symptom: a scatter of 1-6 mm stragglers inside the octagon in Top Plan. Diagnosis from the export — every straggler was a lathe-ring fragment from the turned base (radii 10.5 / 12.2 / 26.2 / 26.9 / 33.7 / 36.2 / 42.8 mm) and **every one had an endpoint at exactly y = 0.000**, symmetric at ±x. That is the revolve seam plane.
- Cause: `SamplePointVisible` was called on the two endpoints only. A revolve's seam vertices sit exactly on the plane where its faces meet; `model.raytest` is unreliable along that plane, so a buried seam vertex read back as the first surface hit and kept the whole edge. The existing "straggler linework" comment in `OcclusionCullEdges` was describing this same failure mode.
- Fix: new `EdgeSurvivesOcclusion` samples at 25/50/75% along the span (`NA_OCCLUSION_SAMPLE_FRACTIONS`) and keeps the edge if any interior sample reaches the camera. Interior samples sit clear of the seam, so stragglers cull; a genuinely half-buried silhouette edge still has a visible interior sample and survives whole, preserving the original intent. Edges below `NA_OCCLUSION_MIN_SPAN_IN` (0.5 mm) cannot carry meaningful interior samples and fall back to the old endpoint test.
- Measured on the ridge block: plan lines 74 → 24. Of the 50 removed, 24 were sub-5 mm seam stragglers and 24 were a second concentric ring correctly hidden beneath the top one. The 24 that remain are a real 0.2 mm chamfer ring.
- Cost: up to 3 casts per edge instead of 2, with early exit on the first visible sample. `NA_OCCLUSION_MAX_EDGES` guard unchanged.


# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.6.2 - 12-Aug-2026 - Export Tab: Authored Edge Style Capture (schema 1.2.0)

### Overview
Exported components now carry the **authored** SketchUp edge state — soften, smooth, hide and edge colour — so a component can be styled in SketchUp, consumed by the Lantern Designer web app, and rebuilt back in SketchUp with the same linework. Previously an angle-based softening filter was the only option downstream, which cannot express intent (a deliberately hidden edge and a shallow-angle edge are indistinguishable to a threshold).

### Update 01 - Root cause: hidden geometry was culled before it could be flagged
- `CollectMeshTree` ran every entity through `EntityExcluded` (hidden? or invisible tag) *before* recording it. `IsHidden` was written on every edge but could only ever be `false`, and hidden faces silently vanished from the mesh.
- New constant `NA_CAPTURE_HIDDEN_GEOMETRY` (default true): the Mesh3D traversal now records hidden entities and entities on invisible tags and flags them instead of dropping them. Flip to false to restore the pre-1.2.0 visible-only mesh.
- The three 2D projection views are deliberately unchanged — those are a display projection, so hidden and invisible-tag linework correctly stays out of them.

### Update 02 - Per-edge style bundle (`Na__Edge__*`)
- `IsSoft` / `IsSmooth` / `IsHidden` / `CastsShadows`, plus `TagName`, `TagVisible`, `MaterialName`, `HasOwnMaterial`, `ColorHex`, `ColorRgba` and the owning `Na__Object__NodeId`.
- `Na__Edge__IsDisplayed` is the precomputed answer to "does SketchUp draw this line": `!soft && !hidden && tag visible`. Consumers read one boolean instead of re-deriving SketchUp's precedence rules.
- Per SketchUp's documented behaviour, **smooth alone does not hide an edge** — it only blends the shading. SketchUp's Soften/Smooth slider sets soft and smooth together, which is why the two are usually confused. `IsDisplayed` follows SketchUp, not the GLB builder's stricter linework rule (which also drops smooth-only edges).
- Legacy flat `IsSoft` / `IsSmooth` / `IsHidden` / `CastsShadows` keys are still written alongside, so existing readers of 1.1.0 exports keep working.

### Update 03 - Per-face and per-node state
- Faces gain `Na__Face__IsHidden`, `Na__Face__IsDisplayed`, `Na__Face__TagName`, `Na__Face__TagVisible`, `Na__Face__BackMaterial`.
- Hierarchy nodes gain `Na__Object__IsHidden`, `Na__Object__TagVisible`, `Na__Object__MaterialName`, so a hidden group re-imports hidden.

### Update 04 - Loose edges no longer discarded
- The vertex position index was built only from face loops, so linework with no adjacent face failed the `next unless start_vid && end_vid` guard and was dropped from Mesh3D entirely.
- `RegisterLooseEdgeVertices` runs after the face pass and registers those endpoints as linework-only vertices (`IsLineworkOnly: true`, placeholder +Z normal — never referenced by a face, so it cannot leak into shading).
- `CaptureMesh` bails only when faces *and* edges are both empty, so pure-linework components export.

### Update 05 - Edge uniqueness now per node
- Dedupe key was the undirected vertex pair alone, collapsing coincident edges from different nested groups into one record. Now keyed by `(node_id, vertex pair)` so each container keeps its own edges and can be rebuilt correctly.

### Update 06 - Counts, legend and preview
- `Na__Geometry__Counts` adds `HiddenEdgeCount`, `DisplayedEdgeCount`, `ColouredEdgeCount`, `HiddenFaceCount`, `LineworkVertexCount`.
- New `Na__Geometry__EdgeStyleLegend` writes the soft/smooth/hidden contract into every export, so the web loader and the SketchUp re-importer share one authoritative definition. Includes the note that vertex normals are already averaged across smoothed edges by `face.mesh(7)`, so smooth shading is baked in and needs no downstream recomputation.
- `Tab__Export__.js` — the isometric preview honours `IsDisplayed`, paints authored `ColorHex`, and dashes hidden edges so the captured state is visible before export. Summary panel gains an Edge Styles row.
- `meta.schemaVersion` → `1.2.0`; `fieldPrefixes` documents `Na__Edge__` and `Na__Face__`.


# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.6.1 - 05-Aug-2026 - Export Tab: Multi-View Asset JSON Exporter

### Overview
New **Export** tab (between Thumbnail and Settings) that generates the unified Na asset JSON for the selected component: three fixed-axis 2D projections (Front / Right / Top), full 3D mesh with per-vertex normals, and the nested object hierarchy. Four live SVG viewports render directly from the generated JSON payload, so the preview is exactly the data that exports. Workflow: Monitor Selection capture, Generate Preview, visual check, Export JSON File (savepanel, remembered directory).

### Update 01 - New Module: 09__ExportTools
- `Na__ComponentEditorTools__ExportTools__Main__.rb` — capture engine and serializer, namespace `Na__ComponentEditorTools::Na__ExportTools`.
- Geometry read from the definition entities in definition space; local 0,0,0 from a nested `00__OriginPoint` group (bounding box bottom centre fallback with warning).
- 2D projection: silhouette + camera-facing hard edge classification, raytest hidden-edge cull (endpoint sampling along the view direction; origin-marker and foreign hits recast past, any other nearer hit occludes, faces and edges alike, since revolved parts share seam planes and seam rays only ever meet edge hits), exact ArcCurve paths, least squares circle refit of tessellated chains (Kasa fit, min 10 points, 0.02mm residual), collinear merge.
- 3D capture mirrors the Element Assembly Studio unified exporter: `face.mesh(7)` per-vertex normals, real edge records with soft/smooth flags, `Na__Asset__ObjectHierarchy3D` with local/world matrices.
- Product code = leading digit block of the component name (e.g. `50_1001`), written to `Na__Asset__Metadata__Id` and `Na__Asset__ValeSpec__ProductCode`. Output filename mirrors the component name with the Na double underscore suffix.
- Column-aligned Na JSON serializer (three-stage style) with inline matrix rows.

### Update 02 - Dialog Wiring
- `AppCore__Main` — requires the new module.
- `DialogManager` — callbacks `na_componenteditortools_export_generate_preview` and `na_componenteditortools_export_write_json`; `PushExportPreview` pushes `Na__ComponentEditorTools__ReceiveExportPreview` (preview document has mesh faces stripped, viewports only need vertices and edges; the export writes the full held document).

### Update 03 - UI
- `UiLayout` — Export tab button, tab panel (capture overlay, action row, four viewport cards, Export Summary and Warnings panels), script include.
- `Tab__Export__.js` — SVG renderers: 2D paths (lines/arcs/circles/polygons, y negated, CCW arcs drawn with sweep-flag 0, non-scaling strokes, origin crosshair) and fixed isometric 3D wireframe (hard edges solid, soft light, soft skipped above 30k edges). Fresh selection payloads invalidate the held preview and disable the export button.
- `TabRouter` — `export` registered as an auditing tab; `UiBridge.js` — outgoing calls, receive handlers, render fan-out; `Styles.css` — viewport grid, stroke classes, warning chips, disabled button state.

### Update 04 - Fixed: Arc Winding and Occlusion Stragglers
Two bugs found auditing the first real export (`50_1001__Finial__Ball__`) against the live SketchUp model, both fixed and re-verified on a second, more complex asset (`50_2001__Finial__Spire__` — 157/159 elevation lines, clean single-circle top plan, 3576 mesh edges).
- **Arc winding was reversed on screen.** `Tab__Export__.js` negates world Y to draw in SVG's y-down space; that reflection also reverses the direction an arc travels, so a path authored as sweep-flag 1 for a CCW world arc drew backwards after the flip. Fixed to sweep-flag 0.
- **Occlusion let seam-aligned rays leak through.** The original cull recast past every edge hit on the theory that an edge isn't a face and shouldn't occlude. But on lathe-turned assets every revolved part shares the same segment count, so a ray descending through a shared seam plane meets *only* edge hits all the way down — sphere top, sphere bottom, collar, neck — burns the whole recast budget, and fails open to "visible". Fixed: any nearer hit occludes, edge or face alike; only origin-marker hits and hits outside the selected instance are recast past. Recast budget raised 6 → 16 to keep those legitimate skip-chains resolving. `ExportTools__Main__.rb` `OcclusionCullEdges` / `SamplePointVisible`.

### Overview
Added a persistent **TrueVision Valid** boolean flag to every component in the library. The flag is stored in the `Na__ComponentLibrary` attribute dictionary on the `.skp` file — alongside the existing `code`, `gallery_name`, `notes`, `category`, and `type` core keys — and survives the full load → edit → save_as → re-extract round-trip. A toggle checkbox column in the Index table and a white-circle `✓` badge overlaid on thumbnails in both the Gallery and Index provide the visual interface.

### Update 01 - Serializer: `truevision_valid` Core Key
- `Na__ComponentLibrary` core-keys constant extended: `NA_CORE_KEYS = %w[code gallery_name notes category type truevision_valid]`.
- `ReadFromDefinition` — reads `dict['truevision_valid'].to_s` (yields `'true'`, `'false'`, or `''`); included in returned hash as `'truevision_valid'`.
- `WriteToDefinition` — writes `data_hash['truevision_valid'].to_s` to `dict['truevision_valid']`.
- `WriteSingleField` — already handles any non-`code` key generically; no change required.
- Error-fallback hash updated with `'truevision_valid' => ''`.

### Update 02 - Extractor: Forward Flag into Result Hash
- **Root cause fix:** `ExtractFromFile` assembled the result hash from `library_data` but never included `'truevision_valid'`. After a single-field save the component was re-extracted and the `updated_entry` pushed to JS lacked the key, so `entry.truevision_valid` was `undefined` and the checkbox re-rendered unchecked.
- `'truevision_valid' => library_data['truevision_valid']` added to the `ExtractFromFile` result hash.
- `ErrorResult` fallback hash also gets `'truevision_valid' => ''` for consistency.

### Update 03 - Editor: Route `truevision_valid` Through `UpdateField`
- `NA_FIELD_LABELS` extended: `'truevision_valid' => 'TrueVision Valid'`.
- `UpdateField` `when` clause extended: `when 'code', 'gallery_name', 'notes', 'category', 'type', 'truevision_valid'` — routes single-field checkbox saves through the existing `WriteSingleField` → `LoadEditSaveRemove` → `save_as` path.

### Update 04 - Index Tab: TrueVision Valid Column & Thumbnail Badge
- New `na_build_tv_badge()` helper — creates a `.naComponentEditor__TvValidBadge` `<span>` containing `✓`.
- `na_build_thumbnail_cell` — appends the badge when `entry.truevision_valid === 'true'`.
- New `na_build_truevision_cell(entry)` — builds a `<td class="naComponentEditor__IndexTd--tvValid">` containing a 16 px checkbox (`accent-color: #1f7a42`). `change` event: immediately updates `entry.truevision_valid` in memory, updates `checkbox.title`, and calls `na_save_field(entry, 'truevision_valid', 'true'/'false')` → `UpdateField` → disk write → re-extract → `ReceiveEntryUpdate`.
- `na_build_main_row` — new cell inserted between Description and Actions.
- Edit-row `colSpan` updated from `10` → `11`.
- `na_save_library_data` payload extended with `truevision_valid: entry.truevision_valid || ''` so the drill-down **Save Library Data** button also persists the flag.

### Update 05 - Gallery Tab: TrueVision Thumbnail Badge
- `na_build_card` — after appending the `<img>` to `thumb_wrap`, if `entry.truevision_valid === 'true'` a `.naComponentEditor__TvValidBadge` `<span>` is appended to `thumb_wrap` as an absolute overlay.

### Update 06 - HTML: TrueVision Valid Column Header
- New `<th class="naComponentEditor__IndexTh naComponentEditor__IndexTh--tvValid">TrueVision Valid</th>` inserted between Description and Actions in the Index `<thead>`.

### Update 07 - CSS: Badge & Column Styles
- `position: relative` added to `.naComponentEditor__GalleryThumbWrap` — enables absolute badge placement over gallery thumbnails.
- `position: relative` added to `.naComponentEditor__IndexTd--thumb` — same for index thumbnail cells.
- New `#region | TrueVision Valid Badge`:
  - `.naComponentEditor__TvValidBadge` — `position: absolute; top: 4px; right: 4px; z-index: 10; width/height: 18px; border-radius: 50%; background: rgba(255,255,255,0.88); color: #1f7a42; font-size: 12px; font-weight: 700; pointer-events: none; box-shadow: 0 1px 3px rgba(0,0,0,0.18)`.
- `.naComponentEditor__IndexTh--tvValid` — 90 px wide, centred.
- `.naComponentEditor__IndexTd--tvValid` — 90 px wide, centred, `padding: 4px 6px`.
- `.naComponentEditor__IndexTvCheckbox` — 16 px checkbox, `accent-color: #1f7a42`.

### Validation Checklist
- [ ] Checking a TrueVision Valid checkbox persists across a library reload (the `.skp` dict is written correctly).
- [ ] Unchecking removes the badge from both thumbnail and gallery card on next render.
- [ ] Badge appears top-right on gallery card thumbnails when `truevision_valid: 'true'`.
- [ ] Badge appears top-right on index table thumbnail cells when `truevision_valid: 'true'`.
- [ ] Components with no prior `Na__ComponentLibrary` dict show the checkbox unchecked (no crash).
- [ ] "Save Library Data" in the drill-down panel also persists the current checkbox state.

---

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.6.0 - 19-Jun-2026 - Component Geometry Audit Panel & Monitor Selection Toggle

### Overview
Added a full recursive **Component Geometry** audit panel to the Overview tab, a one-shot **Monitor Selection** toggle that gates the expensive geometry traversal, and per-panel capture overlays across the three selection-dependent auditing tabs. A new **Copy Stats** feature serialises all geometry stats to columnised plain text for quick reference.

### Update 01 - Geometry Auditor (`Na__ComponentEditorTools__SelectionInspector__GeometryAudit__.rb`)
- New module `Na__ComponentEditorTools::Na__GeometryAudit` in `02__SelectionInspector/`.
- `Na__ComponentEditorTools__BuildGeometryStats(instance)` performs a single-pass `case/when is_a?` recursive traversal of the entire component/group hierarchy (`definition.entities`, descending into nested `Group` and `ComponentInstance`).
- Collected stats: `faces`, `edges`, `triangles` (`face.mesh.count_polygons` flag 0), `quads` (4-vertex outer loop), `soft_edges`, `smooth_edges`, `hidden_edges`, `non_manifold_edges`, `nested_groups`, `nested_components`, `unique_definitions`, `construction_lines`, `construction_points`, `texts`, `dimensions`, `images`, `section_planes`, `attribute_dicts`, `attribute_keys`, `total_face_area`, `is_solid` (`definition.manifold?`).
- Material lists (`face_materials`, `edge_materials`): unique entries deduped by display name, each carrying `{name, textured, texture_file}` from `Material#materialType` / `Material#texture`.
- `tags`: unique `entity.layer.display_name` values collected at every level.
- All entity classifiers wrapped in individual `rescue` so a corrupt entity never crashes the panel. Full entry-point also rescue-wrapped.
- `AppCore__Main__.rb` — `require_relative` for the new file inserted before `SelectionInspector__Main__`.

### Update 02 - SelectionInspector Payload: `include_geometry` / `captured`
- `Na__ComponentEditorTools__BuildPayload` gains optional keyword arg `include_geometry: false`.
- When `true` and `Na__GeometryAudit` is defined, `geometry:` key is added to the payload by calling `Na__GeometryAudit.Na__ComponentEditorTools__BuildGeometryStats`.
- Payload always includes `captured: bool` (mirrors `include_geometry`). The JS uses this to toggle the `naComponentEditor--awaitingCapture` body class driving capture overlays.

### Update 03 - DialogManager: Monitor Selection State & Gated Observer
- Added `@na_monitoring_enabled = false` module-level state.
- `Na__ComponentEditorTools__HandleSelectionChanged` now returns immediately unless monitoring is armed. When armed and a new valid instance is detected: builds full payload with `include_geometry: true`, pushes it, sets `@na_monitoring_enabled = false` (auto-disarm), updates selection key, pushes monitoring state to JS. Wrapped in `rescue` for observer robustness.
- `Na__ComponentEditorTools__BuildAndPushPayload(include_geometry: false)` — default open/request stays geometry-free; edit result re-pushes pass `include_geometry: true` (via `HandleActionResult`) to keep the geometry panel alive after edits.
- `Na__ComponentEditorTools__SetMonitoring(enabled)` + `Na__ComponentEditorTools__PushMonitoringState` — toggles state, pushes "Click a component in the model…" status when arming, calls JS `Na__ComponentEditorTools__ReceiveMonitoringState({enabled})`.
- New callback `na_componenteditortools_set_monitoring` registered in `BindCallbacks`.
- `ShowDialog` now calls `PushMonitoringState` to initialise the button on load.

### Update 04 - HTML: Monitor Toggle, Moved Update Component, Geometry Panel, Capture Overlays
- **Header:** "Update Component" replaced with `#na-component-btn-monitor-selection` (`naComponentEditor__MonitorBtn naComponentEditor__MonitorBtn--off`).
- **Overview Editable Fields:** "Update Component" button added alongside "Apply Edits" (functionality unchanged via same `na_componenteditortools_update_component` callback).
- **Overview tab:** New **Component Geometry** panel placed at the top (before Editable Fields), containing: a flex header row with title/subheading and a **Copy Stats** button (`#na-component-btn-copy-stats`), two 2-column grids (Polygon Stats / Edge Stats; Nested Entities / Misc & Topology), Face Materials list, Edge Materials list, Tags Used list.
- **Capture overlays:** Semi-transparent sticky overlay with "Enable Monitor Selection" CTA button added inside Overview, Attributes, and Thumbnail tab panels — shown/hidden by CSS body-class gating.
- New `<script src="Na__ComponentEditorTools__GeometryClipboard__.js">` added before the Overview tab script.

### Update 05 - UiBridge JS: Monitoring Integration
- `Na__ComponentEditorTools__State` gains `monitoringEnabled` field.
- `Na__ComponentEditorTools__SetMonitoring(enabled)` — outgoing call to `na_componenteditortools_set_monitoring`.
- `Na__ComponentEditorTools__ReceiveMonitoringState({enabled})` — updates button label + `--on`/`--off` classes.
- `Na__ComponentEditorTools__ReceivePayload` — toggles `naComponentEditor--awaitingCapture` body class based on `payload.captured !== true`.
- DOMContentLoaded: binds monitor toggle button click (toggle state → `SetMonitoring`); delegates all `naComponentEditor__CaptureOverlayBtn` clicks to `SetMonitoring(true)`.
- Both new functions exported on `window`.

### Update 06 - Overview Tab JS: Geometry Panel Renderer
- New private helpers in `Tab__Overview__.js`: `na_geom_stat_row`, `na_material_chip`, `na_tag_chip`, `na_render_material_list`, `na_render_tag_list`.
- New `na_render_geometry_panel(geometry)` function populates all six geometry sub-containers (counts, edges, nested, misc, face materials, edge materials, tags). Clears gracefully to prompt text when `geometry` is `null`.
- `Na__ComponentEditorTools__Render` calls `na_render_geometry_panel(payload.geometry || null)` at end of both the ok and not-ok branches.

### Update 07 - Geometry Clipboard (`Na__ComponentEditorTools__GeometryClipboard__.js`)
- New standalone module for plain-text clipboard serialisation.
- `na_build_plain_text(geometry, component_name)` formats all stats into `### Section\nKey                  =  Value` blocks, with a 20-character padded key column — matching the plain-text spec in the brief (see example below).
- Each section: Polygon Stats, Edge Stats, Nested Entities, Misc & Topology, Face Materials, Edge Materials, Tags Used.
- `Na__ComponentEditorTools__CopyGeometryStats()` reads `window.Na__ComponentEditorTools__CurrentPayload()`, builds the plain text, writes via `navigator.clipboard.writeText` with `document.execCommand('copy')` fallback for SketchUp's older WebView.
- Button briefly shows green `✓ Copied!` or red `✗ Failed` then resets to original label.
- DOMContentLoaded binds `#na-component-btn-copy-stats` → `CopyGeometryStats`.

**Example clipboard output:**
```
Component: _Kreslas+Domo+prekyba
---------------------------------

### Polygon Stats
Faces                =  312
Triangles            =  628
Quads                =  0
Total Face Area      =  45231.2mm²
Solid?               =  No

### Edge Stats
Edges                =  29436
Soft                 =  28162
Smooth               =  28162
Hidden               =  0
Non-manifold         =  0
```

### Update 08 - CSS Additions
- **Monitor button:** `naComponentEditor__MonitorBtn--off` (muted grey) / `--on` (green accent with pulsing `box-shadow` keyframe animation).
- **Capture overlay:** `naComponentEditor__CaptureOverlay` — sticky dark frosted-glass banner (`backdrop-filter: blur(4px)`); shown only when `body.naComponentEditor--awaitingCapture` is set AND the relevant tab panel carries `--active`. Message text with highlighted keyword.
- **Geometry panel header:** `naComponentEditor__GeomPanelHeader` flex row (heading/subheading left, Copy Stats button right).
- **Copy button states:** `naComponentEditor__GeomCopyBtn--success` (green) / `--fail` (red) transient feedback.
- **Geometry chips:** `naComponentEditor__GeomSubheading`, `naComponentEditor__MetaValue--stat` (tabular-nums), `naComponentEditor__GeomChip`, `naComponentEditor__GeomTagChip`, `naComponentEditor__GeomList`, `naComponentEditor__GeomTagList`.

### Validation Checklist
- [ ] Dialog opens with Monitor Selection: Off and all three auditing tabs show capture overlays.
- [ ] Clicking the header toggle arms monitoring (button turns green with pulse); status bar says "Click a component…".
- [ ] Selecting a component fires geometry audit, populates all geometry sub-panels, hides overlays, auto-disarms toggle.
- [ ] Clicking any overlay's "Enable Monitor Selection" button also arms monitoring.
- [ ] After a monitored capture, Apply Edits / Update Component re-pushes payload with geometry (panel stays populated).
- [ ] Copy Stats copies correctly columnified plain text; button flashes green "✓ Copied!".
- [ ] Geometry panel is first visible section in Overview tab.
- [ ] Monitor Selection: Off renders in muted grey; On renders in green with animation.

---

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.5.4 - 17-Jun-2026 - Copy Path & Folder Edit Bug Fix

### Update 01 - Copy File Path: Index Tab Actions Button
- New **Copy Path** button added as the 4th action in each Index row's Actions cell (after Open).
- Clicking copies the full `.skp` file path (native Windows backslash format) to the clipboard and shows a `'File path copied to clipboard'` success toast in the status bar (auto-clears after 3 s).
- Clipboard write uses a hidden `<textarea>` + `document.execCommand('copy')` for the HtmlDialog context, with a Ruby `IO.popen('clip')` / `pbcopy` fallback bridge call.
- `Tab__Index__.js` — three new helpers in a *Clipboard & Toast Helpers* region: `na_extract_dir_from_path` (retained for future use), `na_copy_text_via_dom`, `na_show_copy_toast`. `na_build_actions_cell` extended with `copy_btn`.
- `UiBridge__.js` — `Na__ComponentEditorTools__CopyComponentPath(component_path)` outgoing bridge fires `na_componenteditortools_copy_component_path`; exported on `window`.
- `DialogManager__.rb` — `na_componenteditortools_copy_component_path` callback; private `Na__ComponentEditorTools__CopyPathToClipboard(path)` helper: normalises to native path, writes via `IO.popen('clip')` on Windows / `pbcopy` on macOS, `puts` on success, `UI.messagebox` on error.
- `Styles__.css` — `.naComponentEditor__IndexTh--actions` widened from `110px` to `160px` to accommodate 4 buttons.

### Update 02 - Copy File Path: Gallery Right-Click Context Menu
- Right-clicking any Gallery card suppresses the native browser context menu and shows a custom floating menu with one item: **Copy File Path**.
- Clicking the item copies the full `.skp` file path and shows the same toast as the Index button.
- `Tab__Gallery__.js` — *Clipboard & Toast Helpers* region (same `na_copy_text_via_dom` / `na_show_copy_toast` pattern). *Context Menu* region: `na_context_menu_el` singleton, `na_get_context_menu` (lazy-creates a `<div id="na-gallery-context-menu">` appended to body), `na_show_context_menu` (positions menu at cursor, prevents overflow beyond viewport), `na_hide_context_menu`. `na_build_card` gains a `contextmenu` listener. `na_bind_events_once` registers a document-level `click` listener that dismisses the menu.
- `Styles__.css` — new `#region | Gallery - Right-Click Context Menu`: `.naComponentEditor__ContextMenu` (fixed, z-index 9999, border + shadow, hidden by default), `.naComponentEditor__ContextMenuItem` (hover accent).

### Update 03 - Bug Fix: relative_dir Edit Creates Duplicate Table Row
- **Root cause:** `RefreshSingleCacheEntry` compared paths with a strict forward-slash exact match. On Windows, drive-letter case differences between `UI.select_directory` output (e.g. `c:/`) and `Dir.glob` output (`C:/`) caused the lookup to return `nil`, so the new entry was appended to `@na_library_cache['entries']` without removing the old one. A subsequent `HandleGetIndex` then pushed both entries to JS, rendering the component twice. A parallel exact-match failure in `ApplyEntryUpdate` also caused an immediate in-table duplicate.
- `DialogManager__.rb` — `RefreshSingleCacheEntry`: after the exact-match `index` search fails, a second case-insensitive pass is attempted. If still `nil`, `entries.reject!` purges any stale entry matching either the old or new path (case-insensitive) before appending — guaranteeing no duplicate survives in the cache.
- `Tab__Index__.js` — `ApplyEntryUpdate`: same two-stage lookup (exact then case-insensitive) before concluding `index === -1`. When genuinely not found, filters out stale old/new path variants before pushing. Also calls `na_populate_index_folder_filter()` before `na_rebuild_table()` so the folder filter dropdown updates immediately to reflect the post-move folder structure (removes emptied folders, adds the new one).

### Validation Checklist
- [x] Index tab: Copy Path button appears as 4th action; clicking copies full .skp path in backslash format; toast appears and auto-clears.
- [x] Gallery tab: Right-click on card shows context menu; "Copy File Path" copies full path; toast appears; clicking outside dismisses menu.
- [x] Both clipboard paths include filename (e.g. `D:\Library\Folder\Component.skp`), not just directory.
- [x] Editing `relative_dir` inline moves file on disk and updates the single row in place — no duplicate row appears.
- [x] Folder filter dropdown updates immediately after a `relative_dir` edit (emptied source folder drops; new folder appears).
- [x] Other field edits (code, gallery_name, def_name, file_name, description) unaffected.

---

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.5.3 - 17-Jun-2026 - Settings UX Refinements & Gallery Cleanup

### Update 01 - Settings Tab: Collapsible Library Exclusions Panel
- Replaced the standalone **Blocked Folder Names** panel with a collapsible **Library Exclusions** section using native `<details>/<summary>` (collapsed by default, positioned after Plugin Maintenance).
- Two nested subsection cards inside the disclosure: **Folder Exclusions** (existing `blocked_folder_names` behaviour; UI label only) and new **File Exclusions** (`blocked_file_names` list).
- File exclusions use exact `File.basename` match anywhere in the library tree — mirrors the folder segment-match approach.
- `UiLayout__.html` — old blocked panel removed; `naComponentEditor__SettingsDisclosure` parent added with two `naComponentEditor__ExclusionSubsection` children; distinct element IDs for folder and file list/input/button.
- `Styles__.css` — new `#region | Settings - Library Exclusions Disclosure`: chevron `::before` rotates 90° when open; `SettingsDisclosureBody` top-border separator; `ExclusionSubsection` nested card; reuses all existing chip classes.
- `Tab__Settings__.js` — `na_render_blocked_list` replaced by shared `na_render_exclusion_list(list_el, names, empty_message, on_remove)`; `na_render_config` drives both lists; file input + Add button wired with Enter key support.
- `UiBridge__.js` — `Na__ComponentEditorTools__AddBlockedFile` / `RemoveBlockedFile` added and exported on `window`.
- `UserConfig__.rb` — `blocked_file_names: []` added to defaults (auto-merges for existing configs); `BlockedFiles`, `AddBlockedFile`, `RemoveBlockedFile` accessors added.
- `DialogManager__.rb` — `na_componenteditortools_add_blocked_file` and `na_componenteditortools_remove_blocked_file` callbacks registered; push config + status on success.
- `Scanner__.rb` — `BlockedFile?` predicate added; `CollectSkpFiles` and `FolderList` both apply file exclusions; folders that become empty after file exclusions automatically drop from the Gallery folder filter.

### Update 02 - Settings Tab: Component Categories & Types Now Collapsible
- Wrapped the **Component Categories & Types** panel body in the same `naComponentEditor__SettingsDisclosure` pattern (collapsed by default). No JS or CSS changes required — reuses disclosure styles from Update 01.
- `UiLayout__.html` — `<details>/<summary>` wrapper added; description paragraph and all taxonomy controls moved inside `naComponentEditor__SettingsDisclosureBody`.

### Update 03 - Gallery Tab: Header Panel Removed & Button Repurposed
- Removed the redundant **Component Gallery** panel (heading, status message, Load/Reload button) from the top of the Gallery tab. Grid now displays immediately with no preceding panel.
- **Reload Selection** header button repurposed as **Reload Library** — triggers `RefreshLibrary()` guarded by `window.confirm` ("This will re-scan and re-extract all component files and may take a moment").
- **Update Component** header button also guarded with a `window.confirm` prompt to prevent accidental triggers from its proximity to Reload Library.
- `UiLayout__.html` — gallery panel block removed; button label updated to "Reload Library".
- `Tab__Gallery__.js` — `na_gallery_message()` DOM helper removed; `msg_el` update in `na_render_gallery` removed; `na-gallery-btn-load` click listener removed. Auto-load via `OnTabActivate → GetGallery()` unchanged.
- `UiBridge__.js` — `na-component-btn-header-refresh` click handler rewired from `RequestSelection` to `RefreshLibrary` with confirm; `na-component-btn-update-component` wrapped in confirm.

### Validation Checklist
- [x] Library Exclusions disclosure collapsed on open; expands to reveal both subsection cards.
- [x] Folder exclusion add/remove and persistence unchanged.
- [x] File exclusion chips appear, persist, and excluded files disappear from Gallery/Index after Refresh Library.
- [x] Existing configs without `blocked_file_names` load cleanly with an empty file list.
- [x] Component Categories & Types collapses/expands cleanly; taxonomy CRUD unaffected.
- [x] Gallery tab opens directly to grid; auto-load on tab activate still fires.
- [x] Reload Library confirm appears; cancel aborts; confirm triggers full re-scan.
- [x] Update Component confirm appears; cancel aborts; confirm writes changes.

---

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.5.2 - 17-Jun-2026 - Index UX: Filter Bar, Panel Cleanup, Open File Action

### Update 01 - Index Tab Filter Bar
- Added a Gallery-style 4-control filter bar (Folder, Category, Type, Search) to the Index tab, shown in the tab action bar whenever Index is active.
- `TabRouter__.js` — `na_apply_tab_classes` now also toggles `naComponentEditor__TabBar--indexActive` class; CSS uses this to show/hide the Index filter bar.
- `UiLayout__.html` — `naComponentEditor__IndexFilters` div inserted in the tab bar `<nav>` (sibling to `GalleryFilters`); text input (`na-index-filter`) moved from the panel toolbar into this bar.
- `Styles__.css` — new `#region | Tab Bar - Index Filters` block; display/flex rules, select min-widths (140 px), search width (160 px).
- `Tab__Index__.js` additions:
  - **DOM helpers:** `na_index_folder_filter`, `na_index_category_filter`, `na_index_type_filter`.
  - **Taxonomy helpers:** `na_index_category_names`, `na_index_types_for`, `na_index_all_types`.
  - **Populate functions:** `na_populate_index_folder_filter` (derives unique `relative_dir` values from loaded entries), `na_populate_index_category_filter`, `na_populate_index_type_filter` (scoped to selected category, preserves selection).
  - `na_render_index` — calls all three populate functions after `na_all_entries` is set.
  - `na_rebuild_table` — extended to read and apply folder/category/type values on top of the existing text filter.
  - `na_bind_events_once` — change listeners on all three new selects; category change cascades type repopulate.
  - `Na__ComponentEditorTools__SetTaxonomy` — repopulates index category and type filters when taxonomy arrives.

### Update 02 - Index Panel Header Removed
- Removed the `naComponentEditor__Panel` section (heading "Component Index", subheading, Load/Reload + Collapse All toolbar) from the top of the Index tab body — was wasting a significant amount of vertical space.
- Load/Reload (`na-index-btn-load`) and Collapse All (`na-index-btn-collapse-all`) buttons relocated into the tab action bar.
- `na-index-message` retained as a hidden `<span>` so existing JS null-check in `na_render_index` continues to work without errors.

### Update 03 - Open Component File Row Action
- New **Open** button added to each Index row's Actions cell (after Insert), allowing the `.skp` file to be opened in a new SketchUp instance directly from the Index.
- `Tab__Index__.js` — `na_build_actions_cell` appends an Open button that calls `window.Na__ComponentEditorTools__OpenComponentFile(entry.path)`.
- `UiBridge__.js` — `Na__ComponentEditorTools__OpenComponentFile(component_path)` outgoing bridge function fires `na_componenteditortools_open_component_file`; exported on `window`.
- `DialogManager__.rb` — `na_componenteditortools_open_component_file` callback: validates file exists, pushes status message, defers OS shell call via `UI.start_timer(0.0, false)` (`start "" "path"` on Windows, `open "path"` on macOS). No blocking of the HtmlDialog callback thread.

---

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.5.1 - 17-Jun-2026 - Index Tab Toolbar Polish

### Update 01 - Tab Button Squishing Fix
- Root cause: `.naComponentEditor__TabButton` and `.naComponentEditor__TabDivider` had no `flex-shrink: 0`. When Index mode activated, `.naComponentEditor__IndexFilters` appeared as a wide sibling flex item in the same row (~700 px across 3 selects + search), and the flex algorithm compressed the tab buttons to make room.
- Fix: added `flex-shrink: 0` and `white-space: nowrap` to `.naComponentEditor__TabButton`; `flex-shrink: 0` to `.naComponentEditor__TabDivider` (`Styles__.css`).

### Update 02 - Load / Reload & Collapse All Moved to Right Header
- "Load / Reload" and "Collapse All" were crammed into `.naComponentEditor__IndexFilters` alongside the 3 filter selects and search input, causing visual clutter and layout pressure.
- Moved both buttons into `.naComponentEditor__HeaderActions` inside a new `.naComponentEditor__IndexActions` wrapper div. The existing auditing-tab buttons ("Update Component", "Reload Library") are wrapped in a new `.naComponentEditor__AuditingActions` div.
- `TabRouter__.js` — `na_apply_tab_classes` updated: `HeaderActions` is now shown for both auditing tabs and the Index tab; `AuditingActions` vs `IndexActions` inline display is toggled to show only the relevant group per active tab.
- `Styles__.css` — `.naComponentEditor__AuditingActions` and `.naComponentEditor__IndexActions` flex wrapper rules added; `flex-shrink: 0` added to `HeaderActions`; orphaned `.naComponentEditor__IndexFiltersDivider` rule removed.
- `UiLayout__.html` — `IndexFilters` now contains only the 3 filter selects and search input; `IndexActions` div in `HeaderActions` holds the two action buttons.

---

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.5.0 - 17-Jun-2026 - Category & Type Taxonomy

### Update 01 - Taxonomy Module and Persistence
- New `01__AppCore/Na__ComponentEditorTools__AppCore__Taxonomy__.rb` — manages the editable Category → Type hierarchy persisted to `07__UserData/Na__ComponentEditorTools__CategoryTaxonomy__.json`.
- Default baked categories: **Building**, **Fixtures**, **Furniture**, **Interior Furnishings**, **Vale Orangery**, **Vale Conservatory**, **Environment** — each with a contextual type list so dropdowns stay short (e.g. Furniture → Lounge / Dining Room / Bedroom; Vale Orangery → Door Handle / Roof Lantern / Finial).
- **Populate from Standards** reads local `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Tags__.json`, derives **Building** types from `{Existing,Proposed}Building__{X}` tag names and **Environment** types from site/landscape/vegetation tags, then merges with bespoke Furniture/Vale defaults.
- `PathResolver__.rb` — added `CategoryTaxonomyFilePath` and `DataLibTagsFilePath`.
- `AppCore__Main__.rb` — requires Taxonomy module after UserConfig.

### Update 02 - Serializer, Extractor, and Single-Field Editor Routes
- `Na__ComponentLibrary` core keys extended: `category`, `type` (alongside `code`, `gallery_name`, `notes`).
- `LibraryManager__Serializer__.rb` — read/write for category and type; `WriteSingleField` supports surgical single-key writes without clobbering other dictionary keys.
- `LibraryManager__Extractor__.rb` — merges `category` and `type` into every cache entry.
- `LibraryManager__Editor__.rb` — `UpdateField` routes `category` and `type` through serializer single-field write + `save_as`.

### Update 03 - Index Category & Type Dropdown Columns
- `Tab__Index__.js` — two new columns after Gallery Name: **Category** and **Type** as cascading `<select>` dropdowns populated from taxonomy. Changing category auto-clears type when it no longer belongs to the new category. Saves via `UpdateField` → disk → single-entry re-extract.
- `UiLayout__.html` — sortable Category and Type column headers; edit-row `colSpan` increased to 9.
- `Styles__.css` — `IndexSelect`, column widths, select-cell padding.

### Update 04 - Gallery Category & Type Filters
- `Tab__Gallery__.js` — **All Categories** and **All Types** filter dropdowns in toolbar; type list cascades from selected category (or shows union of all types when no category selected). Filters combine with existing search and folder filter.
- `UiLayout__.html` — category and type `<select>` elements in gallery toolbar.
- `Styles__.css` — gallery filter min-widths.

### Update 05 - Settings Taxonomy Management UI
- `UiLayout__.html` — new **Component Categories & Types** panel: Populate from Standards button, per-category type chip list with remove, Add Type row, Add Category row.
- `Tab__Settings__.js` — `RenderTaxonomy` builds category blocks with type chips and CRUD inputs.
- `DialogManager__.rb` — callbacks: `get_taxonomy`, `add_category`, `remove_category`, `add_type`, `remove_type`, `seed_taxonomy`; pushes taxonomy on dialog open via `PushTaxonomy`.
- `UiBridge__.js` — `ReceiveTaxonomy` fans out to Settings, Index, and Gallery; outgoing `GetTaxonomy`, `AddCategory`, `RemoveCategory`, `AddType`, `RemoveType`, `SeedTaxonomy`.

---

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.4.0 - 17-Jun-2026 - Index Double-Click Inline Editing

### Update 01 - Double-Click Editable Table Cells
- Replaced always-on inline `<input>` cells (which lost focus on full table re-render) with **double-click-to-edit** pattern for all data columns: Code, Gallery Name, Definition Name, File Name, Folder, Description.
- Enter commits; Escape or blur-without-Enter cancels. Description uses `<textarea>` (Shift+Enter for newline).
- `na_editing_active` guard prevents full table rebuild from clobbering an in-progress edit.

### Update 02 - Single-Field Save Router (`UpdateField`)
- New `LibraryManager__Editor__.rb` method `Na__ComponentEditorTools__UpdateField` — routes one field at a time:
  - `code`, `gallery_name`, `notes`, `category`, `type` → serializer single-field write to `Na__ComponentLibrary` dict.
  - `def_name` → `definition.name`.
  - `description` → `definition.description`.
  - `file_name` → rename `.skp` on disk (sanitised, auto `.skp` suffix, refuse overwrite).
  - `relative_dir` → move file under library root (creates dirs, refuse overwrite).
- `DialogManager__.rb` — `na_componenteditortools_update_field` callback; `HandleUpdateField` always re-extracts the component from disk and pushes `ReceiveEntryUpdate` (success or failure reverts cell from "Saving…" state).
- `UiBridge__.js` — `UpdateField` outgoing, `ReceiveEntryUpdate` incoming; Index `ApplyEntryUpdate` patches one row in `na_all_entries` without full reload.

### Update 03 - Bug Fix: `TypeError: no implicit conversion of true into String`
- Root cause: `UpdateLibraryData` block implicitly returned `true` from `WriteToDefinition`; `LoadEditSaveRemove` treated that as `new_save_path` → `definition.save_as(true)`.
- Fix: explicit `nil` return at end of `UpdateLibraryData` block (same pattern as `UpdateMetadata`).

---

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.3.0 - 17-Jun-2026 - Per-Component Library Data (DC Dictionary)

### Update 01 - `Na__ComponentLibrary` Serializer
- New `08__LibraryManager/Na__ComponentEditorTools__LibraryManager__Serializer__.rb`.
- Dictionary: `Na__ComponentLibrary` on component **definition**.
- Core keys: `code`, `gallery_name`, `notes` (+ later `category`, `type`). Any other key = custom field.
- `Na__ComponentEditorTools__DeriveCode(name)` — regex extracts prefix like `03_11__`, `27_4003__`, `90_9031__` from definition name.
- `ReadFromDefinition` — read-only; display `code` = stored override OR derived.
- `WriteToDefinition` — writes core + custom; `deleted_custom_keys` array removes custom keys.

### Update 02 - Extractor and Editor Integration
- `LibraryManager__Extractor__.rb` — merges `code`, `code_stored`, `code_derived`, `gallery_name`, `notes`, `custom` into each cache entry (read-only extraction).
- `LibraryManager__Editor__.rb` — `UpdateLibraryData` via LoadEditSaveRemove → serializer write → `save_as` → remove temp definition; Live Component guard.

### Update 03 - Index Tab: Code, Gallery Name, Notes, Custom Fields
- `Tab__Index__.js` — Code (col 1) and Gallery Name (col 2) columns; default sort by `code`; drill-down edit panel for Notes + Custom Fields (add/delete); separate **Save Library Data** vs **Save Definition & Description** buttons.
- `DialogManager__.rb` — `na_componenteditortools_update_library_data` callback.
- `Styles__.css` — inline inputs, custom field rows, code badge.

### Update 04 - Gallery Display Overrides
- `Tab__Gallery__.js` — `gallery_name` overrides card title when set; code badge; search includes code/gallery_name.

### Cache Policy (confirmed)
- Cache key: `"#{path}::#{mtime}"` (mtime only).
- Extraction is read-only — reload cannot wipe bespoke DC data.
- Only explicit edits or file mtime change trigger re-extraction.
- **Refresh Library** purges cache and rebuilds.

---

# Na Noble3d Modelling Tools — Component Editor Tools
## Version 0.2.0 - 17-Jun-2026 - Component Library Manager (Phase 1)

### Update 01 - User Config and Settings Tab Extensions
- New `07__UserData/Na__ComponentEditorTools__UserConfig__.json` — `components_library_path`, `blocked_folder_names`, `blocked_file_names`.
- New `01__AppCore/Na__ComponentEditorTools__AppCore__UserConfig__.rb` — read/write user config with defaults (`00__Archive` blocked by default).
- Settings tab: library folder browse, **Refresh Library**, folder/file exclusion lists (disclosure panel).

### Update 02 - Library Manager Ruby Subsystem (`08__LibraryManager/`)
- **Scanner** — recursive `.skp` discovery honouring blocked folder/file lists; per-file meta (`path`, `file_name`, `relative_dir`, `mtime`, `cache_key`).
- **Extractor** — load definition temporarily, read name/description/attributes/thumbnail, remove definition; mtime-keyed extract cache + disk `LibraryCache__.json`.
- **Editor** — LoadEditSaveRemove pattern: load → yield edits → `save_as` → remove from model definitions.
- **PlacementTool** — click-to-place library component with drawing-axis placement.
- **Serializer** — (added in 0.3.0; see above).

### Update 03 - Gallery and Index Tabs
- `UiLayout__.html` — Gallery and Index tabs after Settings divider; tab action bar unchanged for selection-based tabs.
- `Tab__Gallery__.js` — searchable thumbnail grid, folder filter, click card → placement tool.
- `Tab__Index__.js` — sortable/filterable table, Edit drill-down panel, Insert action.
- `DialogManager__.rb` — scan/refresh/get_gallery/get_index/insert/rename/update_metadata callbacks; in-memory `@na_library_cache` + disk `LibraryLastResult__.json`; tab activate serves cache instead of full re-scan.

### Update 04 - Windows HtmlDialog and Path Fixes
- `UI.start_timer(0.0, false)` after `UI.select_directory` — fixes "Selecting library folder…" stuck status on Windows HtmlDialog.
- Cancel branch resets status to "Ready."
- Scanner path normalisation: `tr('\\', '/')` before `Dir.glob` and relative path logic — fixes subfolders not found on Windows.

### Update 05 - AppCore Wiring
- `AppCore__Main__.rb` — requires Scanner, Serializer, Extractor, Editor, PlacementTool in order.
- `PathResolver__.rb` — library cache, thumbnail cache, last-result JSON paths under `Sketchup.temp_dir/Na__ComponentEditorTools__LibraryCache/`.
- `UiBridge__.js` — gallery/index/config push handlers and Ruby callback wrappers.

---

# Module File Map (current)

#### AppCore (`01__AppCore/`)

| File | Responsibility |
|------|---------------|
| `...__Main__.rb` | Module constants, require chain, public `OpenDialog` / `ReloadPluginData` |
| `...__PathResolver__.rb` | UI, user data, library cache, DataLib SSOT paths |
| `...__UiBridge__.rb` | Ruby ↔ JS JSON execute helpers, callback registration |
| `...__UserConfig__.rb` | Persistent library path and exclusion lists |
| `...__Taxonomy__.rb` | Category → Type hierarchy load/save/CRUD/SSOT seed |
| `...__DialogManager__.rb` | HtmlDialog lifecycle, all JS callbacks, monitoring toggle, library cache push |
| `...__PluginReloader__.rb` | Hot reload all module `*.rb` files |
| `...__SelectionObserver__.rb` | Selection-changed → payload push (gated by monitoring state) |

#### Selection Inspector (`02__SelectionInspector/`)

| File | Responsibility |
|------|---------------|
| `...__Main__.rb` | Selection queries, payload builder (`include_geometry` / `captured`) |
| `...__GeometryAudit__.rb` | Recursive geometry stats traversal — faces, edges, materials, tags, solid |

#### Library Manager (`08__LibraryManager/`)

| File | Responsibility |
|------|---------------|
| `...__Scanner__.rb` | Discover `.skp` files, build entry meta + folder list |
| `...__Extractor__.rb` | Temp-load definitions, extract metadata/thumbnails, cache |
| `...__Serializer__.rb` | Read/write `Na__ComponentLibrary` attribute dictionary |
| `...__Editor__.rb` | On-disk edits: rename, metadata, library data, single-field updates |
| `...__SafeLoad__.rb` | Loads a library file inside an always-aborted operation; in-use detection; name that holds |
| `...__PlacementTool__.rb` | Insert At Cursor (SketchUp's own placement tool, then Tab turns it) and Insert At Axis |

#### MCP Operations (`12__McpOperations/`)

| File | Responsibility |
|------|---------------|
| `...__Main__.rb` | The seam the Na SketchUp MCP calls (`McpRead` / `McpEdit`) and `Na__McpOperationsError` |
| `...__Convention__.rb` | Parse, check and build names and codes; series and family ranges; next free numbers |
| `...__Catalogue__.rb` | overview, browse, get, next_code, check_name, audit |
| `...__Plan__.rb` | Checked, journaled, revertible changes on disk (create, rename, move, archive, rewrite, save) |
| `...__AssetOps__.rb` | save, rename, move, update, archive, create_folder, refresh as one-step plans |
| `...__Archive__.rb` | Date-stamped single-file zips into a set's `00__Archive`, proved before use |

#### User Interface (`05__UserInterface/`)

| File | Responsibility |
|------|---------------|
| `...__UiLayout__.html` | Tab shell: Overview, Attributes, Thumbnail, Settings \| Gallery, Index |
| `...__Styles__.css` | Full dialog styling including index table, gallery grid, taxonomy manager, geometry panel, TrueVision badge |
| `...__UiBridge__.js` | Global state, incoming handlers, outgoing SketchUp callbacks, monitoring toggle |
| `...__TabRouter__.js` | Tab activation and Gallery/Index on-activate data fetch |
| `...__Tab__Overview__.js` | Selection-based instance/definition field editor + geometry panel renderer |
| `...__GeometryClipboard__.js` | Plain-text clipboard serialiser for geometry stats |
| `...__Tab__Attributes__.js` | Attribute dictionary read/write UI |
| `...__Tab__Thumbnail__.js` | Viewport render and thumbnail export |
| `...__Tab__Settings__.js` | Library path, exclusions, taxonomy CRUD, plugin reload |
| `...__Tab__Gallery__.js` | Thumbnail grid with search + category/type/folder filters + TrueVision badge overlay |
| `...__Tab__Index__.js` | Sortable table, double-click edit, category/type dropdowns, TrueVision Valid checkbox column + thumbnail badge |

#### User Data (`07__UserData/`)

| File | Purpose |
|------|---------|
| `Na__ComponentEditorTools__UserConfig__.json` | Library path, blocked folders/files |
| `Na__ComponentEditorTools__CategoryTaxonomy__.json` | Category → Type lists (auto-created on first run) |
| `Na__ComponentEditorTools__LibraryConvention__.json` | Library naming and numbering rules, tag and taxonomy maps, archive style (read by `12__McpOperations`) |

# =============================================================================
# END OF FILE
# =============================================================================
