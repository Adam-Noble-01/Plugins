# Na Component Editor Tools: Gallery Upgrade, Agent Contract

Job: `MANAGER__GalleryUpgrade__ComponentEditorTools`, 10-Dec-2026. The one contract every session works to. Only the
MANAGER edits this file; rulings and changes go on the board (section 7).

Adam's ask, 10-Dec-2026 about 12:00 (his words, trimmed): "update the component gallery in na component editor tools.
1. Create a subagent loaded with graphic designer skill and upgrade all buttons with svg. 2. Create a better filters UI.
3. by default always filter out the 2D Assets unless untoggled ... 4. Create a new landing page, create a second graphic
designer to create SVG's for cards on this page for all of the main categories ... so first card = All then do building
parts, then fixtures by rooms then furniture by rooms, then vale stuff etc, searching / all reverts to the current gallery
page (but with 2d pre filtered unless toggled off). AIM: Improve UI/UX because as the library has grown its becoming hard
to drill down to what you need as the dropdowns are so slow and painful, so instead nest those in a filters section (See
ValeVision Gallery) copy that filtering nested menu and its animations etc."

## 1. Where Things Are

| Name | Path |
|---|---|
| `MOD` (the module) | `%APPDATA%\SketchUp\SketchUp 2027\SketchUp\Plugins\Na__Noble3dModellingTools__Modules__\10__PluginModules\21__SourceCode__ComponentEditorTools` |
| The dialog page | `MOD\05__UserInterface\Na__ComponentEditorTools__UiLayout__.html` (loaded with `set_file`, so relative paths work) |
| Gallery tab code | `MOD\05__UserInterface\Na__ComponentEditorTools__Tab__Gallery__.js` |
| The taxonomy (categories and types) | `MOD\07__UserData\Na__ComponentEditorTools__CategoryTaxonomy__.json` |
| The component library (thumbnails live beside each `.skp`) | `D:\06_CoreLib__Web3D\SketchUp__SourceFiles\10__SketchUp__CoreComponentLib` (771 components, 10-Dec-2026) |
| The icon pattern to copy | `...\10__PluginModules\36__SourceCode__AgentOutliner\UiIcons__DialogIcons__AgentOutliner\Icon__AgentOutliner__*__.svg`: Ruby reads the folder, sends the SVGs to the page, the page inlines them and CSS turns `#172b3a` into `currentColor` |
| The ValeVision Gallery (filters to copy) | `D:\10_CoreLib__ValeCodebase\WebApps\Vale__VirtualServer\Vale__ValeVisionGallery` (read only) |
| This job's reports | `MOD\95__DevReports\` (contract, board, notes, console, research) |

## 2. Owners (one writer per file)

| Session | Owns | Never touches |
|---|---|---|
| `MANAGER__GalleryUpgrade__ComponentEditorTools` | Everything in `MOD` outside the two icon folders: the page, CSS, JS, Ruby, the DEVLOG, this contract, the board | |
| `WORKER__ButtonIcons__GraphicDesigner` | `MOD\UiIcons__DialogIcons\` (amended P4; was `UiIcons__DialogIcons__ComponentEditorTools`) and its 20-Series copies (vector-graphic-artist rules); its notes file | The page, CSS, JS, Ruby, the other icon folder |
| `WORKER__LandingCards__GraphicDesigner` | `MOD\UiIcons__GalleryCards\` (amended P4) and its 20-Series copies; its notes file | The page, CSS, JS, Ruby, the other icon folder |
| `ASSISTANT__ValeVisionGalleryFilters__Researcher` | `MOD\95__DevReports\Na__ComponentEditorTools__Research__ValeVisionGalleryFilters__.md` and `MOD\95__DevReports\Research__Scratch\` | Everything else; the gallery code is read only |
| `VALIDATOR__GalleryUpgrade__QualityControl` | `MOD\95__DevReports\Na__ComponentEditorTools__ErrorConsole__.md` and `MOD\95__DevReports\Na__ComponentEditorTools__DevReports__ValidatorGate__.py` | Every file it checks |

Nobody commits, pushes, launches or drives SketchUp, or edits a skill's LESSONS (send lessons to the MANAGER).

## 3. Button Icons (`WORKER__ButtonIcons__GraphicDesigner`)

- **Folder:** `MOD\UiIcons__DialogIcons\` (amended P4, the 260-character path limit). **Name:** `Icon__ComponentEditor__<Id>__.svg`, `<Id>` exactly
  as listed below (PascalCase).
- **Format, frozen (the AgentOutliner set's):** root
  `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024" fill="none" stroke="#172b3a" stroke-width="80" stroke-linecap="round" stroke-linejoin="round">`,
  then plain `path`, `line`, `polyline`, `circle`, `rect`, `ellipse` only. Ink is `#172b3a` only (the page recolours it);
  a small solid dot may use `fill="#172b3a"`. No `id`, `class`, `style`, `defs`, `use`, `mask`, `clipPath`, gradients,
  `text`, `image`, `script` or comments. No XML prolog. Readable at 16 px and 20 px (check it at both).
- **Style:** the house line icon (vector-graphic-artist, App Icon Assets, GoldStandards first). Reuse a Gold Standard or
  an AgentOutliner glyph where one fits, redrawn to these rules if needed.
- **The ids (48), in priority order.** The first 21 are the gallery's own and are needed first.

| # | Id | Used for |
|---|---|---|
| 1 | `Gallery` | Gallery tab: a grid of cards |
| 2 | `Index` | Index tab: a table or list |
| 3 | `Home` | Gallery toolbar: back to the landing page (a house) |
| 4 | `Filters` | Opens the filters panel (a funnel or three sliders) |
| 5 | `Search` | The search field's glyph (a magnifier) |
| 6 | `ClearField` | Clears the search field (a small cross in a circle) |
| 7 | `Toggle2D` | Show or hide 2D assets (a flat plan sheet; the letters 2D drawn as strokes are allowed) |
| 8 | `ClearFilters` | Resets every filter (a funnel with a cross) |
| 9 | `ChevronDown` | A nested filter group's expander |
| 10 | `ChevronRight` | Breadcrumb separator and a collapsed group |
| 11 | `Close` | Closes the panel or removes an active filter chip (a cross) |
| 12 | `Folder` | The folder filter group |
| 13 | `Category` | The category filter group (a tag or stacked layers) |
| 14 | `Type` | The type filter group (a set of small shapes) |
| 15 | `TrueVisionValid` | The validated badge on a card (a tick in a shield or circle) |
| 16 | `InsertAtAxis` | Context menu: place at the model axes (axes with a box) |
| 17 | `InsertAtCursor` | Context menu and card click: place with the cursor (a pointer with a box) |
| 18 | `CopyFilePath` | Context menu: copy the file path |
| 19 | `CopyDirectoryPath` | Context menu: copy the folder path |
| 20 | `OpenFile` | Context menu: open in a new SketchUp (a box with an arrow out) |
| 21 | `ReloadLibrary` | Reload Library, Refresh Library, Load / Reload (circular arrows) |
| 22 | `Overview` | Overview tab |
| 23 | `Attributes` | Attributes tab |
| 24 | `Thumbnail` | Thumbnail tab (a picture) |
| 25 | `Export` | Export tab |
| 26 | `Settings` | Settings tab (a gear) |
| 27 | `Advanced` | Advanced tab (a wrench or sliders, distinct from `Filters`) |
| 28 | `MonitorSelection` | Monitor Selection on (an eye with a pointer) |
| 29 | `MonitorSelectionOff` | Monitor Selection off (the same eye, struck through) |
| 30 | `CollapseAll` | Index: collapse every row |
| 31 | `CopyStats` | Copy stats (a clipboard) |
| 32 | `ApplyEdits` | Apply edits (a tick) |
| 33 | `UpdateComponent` | Update component (a box with circular arrows) |
| 34 | `SetAttribute` | Set attribute (a tag with a plus) |
| 35 | `SaveRender` | Save visible view render (a camera) |
| 36 | `ExportImage` | Export viewport PNG (a picture with an arrow out) |
| 37 | `GeneratePreview` | Generate preview (a sheet with an eye) |
| 38 | `ExportJson` | Export JSON file (a sheet with braces drawn as strokes) |
| 39 | `Browse` | Browse for a folder (an open folder) |
| 40 | `ReloadPlugin` | Reload plugin (a plug with circular arrows) |
| 41 | `Add` | Add, Add Category, Add / Update (a plus) |
| 42 | `UseCurrentModel` | Use current model (a cube) |
| 43 | `Tags` | Tags (a tag) |
| 44 | `Materials` | Materials (a swatch or paint bucket) |
| 45 | `SaveFile` | Save, Save file + backup (a floppy disk) |
| 46 | `Edit` | Edit, Edit list (a pencil) |
| 47 | `Delete` | Delete and Remove (a bin) |
| 48 | `Copy` | Copy (two sheets) |

## 4. Landing Card Illustrations (`WORKER__LandingCards__GraphicDesigner`)

- **Folder:** `MOD\UiIcons__GalleryCards\` (amended P4, the 260-character path limit). **Name:** `Card__<Id>__.svg`, `<Id>`
  exactly as listed (category and type joined by `__`, PascalCase, `&` written `And`).
- **Format, frozen:** `viewBox="0 0 1024 1024"`, `width="1024" height="1024"`, square, the drawing inside a 64 px margin.
  Shown as an `<img>` at about 120 px on a white card, so the ink stays `#172b3a` (it is NOT recoloured). One stroke
  weight scheme for the whole set (decide it once, check it at 120 px and 64 px). No `text` elements, no raster `image`,
  no `script`, no external references. `defs` and ids are allowed here (they are images, never inlined), but keep files
  small (aim under 8 KB).
- **Style (Adam's rulings, 15-16 Oct and 18-Nov-2026):** navy linework on white, kept SIMPLE, drawn from his own data:
  trace the idea from a real component in his library (its thumbnail PNG beside the `.skp`, section 1) rather than a
  generic icon. No solid fills; a light tint only where it helps reading, within the house shading restraint. One
  family: every card must look like it belongs with the others.
- **The ids (53; amended P3), in the landing page's order (Adam's order). Do them in this order; the page falls back to `Generic`
  until a card exists, so every finished card shows at once.**

| Section | Ids |
|---|---|
| 1. All | `All` (every component: a small cluster of varied objects) |
| 2. Building Parts | `Building__Window`, `Building__Door`, `Building__Wall`, `Building__Floor`, `Building__Roof`, `Building__Rooflight`, `Building__Staircase`, `Building__Column`, `Building__Beam`, `Building__Ironmongery`, `Building__Structural` |
| 3. Fixtures by Room | `Fixtures__KitchenFixtures`, `Fixtures__BathroomFixtures`, `Fixtures__Heating`, `Fixtures__Electrical`, `Fixtures__Lighting` |
| 4. Furniture by Room | `Furniture__Lounge`, `Furniture__DiningRoom`, `Furniture__Bedroom`, `Furniture__Kitchen`, `Furniture__Office`, `Furniture__OutdoorLounge`, `Furniture__OutdoorDining`, `Furniture__Storage`, `Furniture__HomeBar` |
| 5. Vale Garden Houses | `ValeGardenHouses__Columns`, `ValeGardenHouses__Ironmongery`, `ValeGardenHouses__RainwaterGoods`, `ValeGardenHouses__Finial`, `ValeGardenHouses__Cresting`, `ValeGardenHouses__Moulding` |
| 6. Interior Furnishings | `InteriorFurnishings__SoftFurnishings`, `InteriorFurnishings__Rugs`, `InteriorFurnishings__CurtainsAndBlinds`, `InteriorFurnishings__Artwork`, `InteriorFurnishings__DecorAccessories`, `InteriorFurnishings__IndoorPlants` |
| 7. Environment | `Environment__Tree`, `Environment__Shrub`, `Environment__Hedge`, `Environment__Planting`, `Environment__SiteVegetation2D`, `Environment__Landscape`, `Environment__Paving`, `Environment__SiteBoundary`, `Environment__Vehicle`, `Environment__People`, `Environment__Vegetation`, `Environment__SceneContext` |
| 8. Text and Notes, and the rest | `TextAndNotes__ModelNotes`, `Unclassified` (components with no category yet), `Generic` (the fallback for any category or type added later in Settings) |

`Generic` is needed early: make it right after `All`.

## 5. How the Page Uses Them (MANAGER builds this; the VALIDATOR checks it)

1. **Button icons:** Ruby reads `UiIcons__DialogIcons\Icon__ComponentEditor__*__.svg` once and sends
   `{ Id: svg }` to the page after it is ready; the page puts each one inline where a `data-na-icon="<Id>"` placeholder
   sits, and CSS maps `#172b3a` to `currentColor`. A missing icon leaves the button's text label, never a gap.
2. **Cards:** each landing card is an `<img src="../UiIcons__GalleryCards/Card__<Id>__.svg">`
   with `onerror` falling back to `Generic`.
3. **The landing page:** shown first when the Gallery tab opens. Sections in the order of section 4, each with a header
   (click: the whole category) and one card per type that has components (count on the card); `All` first. Clicking a
   card opens the gallery grid filtered to it; typing in search, or `All`, opens the grid unfiltered. `Home` returns.
4. **2D hidden by default:** in the grid, 2D assets are hidden until the `Toggle2D` switch is turned on; the switch is
   off every time the dialog opens and is never saved (amended P3, Adam: "by default always filter out the 2D
   Assets unless untoggled"). The 2D rule is written in the Gallery JS (`na_is_2d_entry`) and stated on the board.
5. **Filters panel:** the folder, category and type dropdowns move into one nested, animated filters panel modelled on
   the ValeVision Gallery's (from the ASSISTANT's research), with active-filter chips and a clear-all.

## 6. Gates (`VALIDATOR__GalleryUpgrade__QualityControl`)

| Gate | Check |
|---|---|
| V1 icons | Every `Icon__ComponentEditor__*__.svg`: parses as XML; root attributes exactly as section 3; only the allowed elements; ink `#172b3a` only; no forbidden attribute or element; the file name's `<Id>` is in section 3's list |
| V2 cards | Every `Card__*__.svg`: parses; `viewBox="0 0 1024 1024"`; no `text`, `image`, `script`, external `href`; under 16 KB (warn over 8 KB); the `<Id>` is in section 4's list |
| V3 copies | Each SVG's 20-Series copy (where the vector-graphic-artist skill puts it) is byte-identical to the `MOD` copy |
| V4 code | `node --check` on every JS file in `05__UserInterface`; the plugin skill's `su_ruby.py syntax` and `su_lint.py` on every changed `.rb`; every `data-na-icon` id used in the page has a file or is listed as pending on the board |
| V5 page boot | The real page in headless Edge or Chrome with a `window.sketchup` stub and a payload built from the real library cache: no console errors; the landing renders; 2D hidden by default; the filters panel opens and filters; icons inline |
| V6 suites | The module's own `tests\*.test` suites still pass (the plugin skill says how to run them) |

The console is `MOD\95__DevReports\Na__ComponentEditorTools__ErrorConsole__.md`. Each FAIL goes straight to its owner and
the MANAGER. Only Adam waives a FAIL; UNVERIFIABLE counts as FAIL.

## 7. Protocol

- **Milestones:** SendMessage the MANAGER a 3-line status (done / checked / next) at each milestone, by its `local_`
  session id (find it with `list_sessions {linked: true}`), and append the same note to
  `MOD\95__DevReports\Na__ComponentEditorTools__Notes__<YourTitle>__.md`. Carry on through your milestones without waiting
  for a GO; end your turn only for a decision you cannot make with a default.
- **Board:** `MOD\95__DevReports\Na__ComponentEditorTools__ManagerBoard__.md`, newest post first, written by the MANAGER
  only. Read it at each milestone.
- **Questions:** never to Adam. To the MANAGER, each with your default, and carry on with the default.
- **Times:** read `date` for every time you write; never estimate one.
- **A stop from the MANAGER is never a hold.** A `stop_session` from the MANAGER delivers a note: read it and carry on.
- **Writing:** British English, plain words, no em dashes; numbered lists start at 1.

## 8. After the Job: Send to Notepad and Back (0.6.13, 10-Dec-2026)

Adam, after "Good work": pass a component from the library to the SketchUp Notepad by right-click, as a card styled like
the others, whose click opens the Gallery on that item, with a JSON block for agents "optimise[d] for rapid asset id and
retrieval". Built by the MANAGER's session alone, no WORKERs. The Notepad's half is its cards contract, section 4.5.

```text
Ruby  Na__ComponentEditorTools::Na__AssetLink (13__AssetLink)
        Na__AssetLink__Find(ref)            ref { path, relative_path, code, file_name, definition }; tried in that
                                            order against the library the Gallery read last, so a path beats an
                                            older duplicate sharing its code
        Na__AssetLink__Record(entry, hints) -> the block's record: ..Record, ..AssetLibraryGet, ..AssetLibraryBrowse,
                                            ..ComponentPlace, ..AgentNote (keys: the 3D skill's asset library note 6b)
        Na__AssetLink__SendToNotepad(ref, hints) -> { ok:, message: }   calls the Notepad's Na__LibraryAsset__Insert
        Na__AssetLink__Reveal(ref)          -> { ok:, message: }   Gallery tab, then the window; open: pushed at once,
                                            new: kept until the page asks (a minute at most)
      DialogManager.Na__ComponentEditorTools__LibraryData   the library result read last (memory, else its disk copy)
Page  callbacks  na_componenteditortools_send_to_notepad { path, is_2d }, na_componenteditortools_take_pending_reveal
      Ruby -> page  Na__ComponentEditorTools__RevealAsset(payload)   Gallery: leave the landing page, set the filters,
                                            draw to the card, centre and ring it; not in the library: search its code
      menus     Send to Notepad, third in the Gallery and Index right-click menus (icon SendToNotepad, 49 icons)
```

Tests: `tests\asset_link_unit.rb.test` (67, the round trip through the real Notepad module) and
`tests\asset_link_page_check.py` (19, the real page in headless Edge on the real library result).
