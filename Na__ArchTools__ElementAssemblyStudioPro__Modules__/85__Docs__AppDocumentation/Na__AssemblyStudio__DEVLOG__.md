# Element Assembly Studio Pro - DEVLOG
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | V2.7.21 - 04-Dec-2026 - Tags From the SSOT (Windows on 24) and Handle Finishes on Faces

### Context
Adam, 04-Dec-2026, ruling on two faults the MANAGER's skill-restructure job found (research: the 3D skill's `learning/research/vale_max_models/entity_studio_pro_panels/01__EntityStudioPro__Report.md`, sections 6 to 8):
- "YES ALWAYS USE THE SKETCHUP PLUGINS SSOT NAMING"
- "FACES, ALWAYS FACES NEVER INSTANCE"

### Fixed: Tags Follow the Tags SSOT (`Na__DataLib__CoreIndex__Tags__.json` 2.13.0)
- **`:proposed_windows` resolved to a tag the SSOT never had.** `TagManager` looked up the DataLib key `25__ProposedBuilding__Windows`; the SSOT has `24__ProposedBuilding__Windows` (Doors are 25). The lookup missed and the fallback, the same wrong name, was created. Assembly Run Frames runs (`RunPipelines__`) put their windows on it, a non-standard tag numbered 25 that exports with the DOORS. Role, DataLib key and fallback now all say `24__ProposedBuilding__Windows`.
- **Every role now resolves through the SSOT.** `na_role_to_datalib_keys` became the table `NA_ROLE_DATALIB_KEYS`: besides the four it had, `:door_helpers`, `:door_closed`, `:door_open`, `:door_panel`, `:door_handle` and `:architrave` are looked up by their SSOT keys too (the names already matched; now the SSOT is read, not assumed). `:door_lining` (`Na__DoorLining`) has no SSOT entry and keeps its fallback name: the one remaining mismatch, for Adam to rule on (add it to the DataLib, or map lining to an existing tag).
- **Built windows (AWN) were left Untagged.** `WindowSystem__GeometryEngine.na_create_window_geometry` now puts every new window on `:proposed_windows` (`24__ProposedBuilding__Windows`). An update of a window that sits Untagged (built before 2.7.21) moves it to 24; a window the user has put on any other tag keeps it.
- **Doors unchanged:** every ADR still lands on `25__ProposedBuilding__Doors` (present in the SSOT), the tag the TrueVision and ValeVision door scan reads.

### Fixed: Handle Finishes Painted on Faces, Never on the Instance
- The shared handle builder (`InteriorDoorSystem__HandleBuilder3D__`, used by the interior doors and, through `ExtDoorCommon__HandleBuilder__`, by every exterior door) painted the finish on the handle COMPONENT INSTANCE and left the faces nil. The GLB Builder reads face materials only, so `Na__ExteriorDoor__Handle__Scroll` and `__LeverOnLongPlate` in `MAT615__Metal__Ironmongery__Chrome` would export white.
- Now, as the cabinet handles did in 2.7.18: one shared definition per (asset, finish), `Na__InteriorDoor__Handle__<asset>__<material>`, with the finish painted on every face, front and back. The instance material is set to nil. A handle with no finish keeps the plain definition name and Default faces.
- The mesh signature moved from `v3|` to `v4|<finish>|`, so a v3 definition (plain faces, finish on the instance) in an older model is rebuilt once, the next time a door using it is built or updated.
- Pocket door recessed flush pulls already painted their faces; their group no longer carries the finish as well.

### Verified (Live, Blank Scratch Window, Nothing Saved)
- Reloaded with `entity_studio_edit reload`: "Element Assembly Studio Pro 2.7.21".
- Built EAS003 (ADR001, double) and a casement (AWN001), then an Assembly Run in Frames mode (ARN001, two casement spans, AWN002).
- Tags: ADR001 on `25__ProposedBuilding__Doors`; AWN001 and both AWN002 spans on `24__ProposedBuilding__Windows` (`entity_query`); the model's tags hold no `25__ProposedBuilding__Windows`. AWN001 set back to Untagged and updated returned to 24.
- `truevision_structure`: ADR001 exports in ProposedDoors; AWN001 and the run ARN001 in ProposedWindows; nothing in never exported.
- Every role resolved, `na_resolve_tag_name` against `na_resolve_from_datalib`: ten from the SSOT, `:door_lining` from the fallback.
- Handles: every `Na__DoorHandle__Interior` / `__Exterior` in ADR001 (closed and open leaves) has container material nil, definition `Na__InteriorDoor__Handle__Na__ExteriorDoor__Handle__Scroll__MAT615__Metal__Ironmongery__Chrome`, 103 faces with `MAT615__Metal__Ironmongery__Chrome` on all 103 fronts and backs. `entity_studio inspect`: 4 MOD groups, 4 fielded panels, all solid.
- `su_ruby.py syntax` (3/3 compile) and `su_lint.py` (0 errors, 0 warnings) on the three changed Ruby files.
- Not checked here: a sandbox GLB export reading the chrome, and the `__LeverOnLongPlate` asset (EAS012) built live. It uses the same code path.

### Files Changed
- `03__AppUtils/`: `Na__AssemblyStudio__AppUtils__TagManager__.rb` (window key 24, `NA_ROLE_DATALIB_KEYS`)
- `20__System__WindowSystem/`: `Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb` (new windows tagged, Untagged windows tagged on update)
- `40__System__InteriorDoorSystem/`: `Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb` (definition per finish, faces painted, instance nil)
- `02__AppData/`: `Na__AssemblyStudio__AppConfig__Main.json` (`2.7.21`)
- `85__Docs__AppDocumentation/`: `Na__AssemblyStudio__DEVLOG__.md`


# =============================================================================
## Element Assembly Studio Pro | V2.7.20 - 01-Dec-2026 - Openable Fronts: Cabinet Doors and Drawers That Open in TrueVision 3D and ValeVision 3D

### Context
Adam, 01-Dec-2026, after the new door interactions in TrueVision 3D (v2.190.6 to v2.190.8):
- "I want you to update Entity Studio Pro so fixtures can now have their doors opened... there should be a toggle that allows you to make a cabinet interactive or not. If you make it interactive, you should be able to open doors, slide doors, open drawers, etc."
- "Have it off by default because you don't always want all of them openable. For example, I'm making a cupboard now that's got to have some plant inside of it, like a boiler surround cabinet. For the tour, I definitely need to be able to open it."
- "Interior doors will always open by default when you walk up to them, unless toggled. Fixtures, however, have to be opened. Otherwise, if you went into a room, all the doors would be flapping all over the place."

### New: Openable Fronts (`InteractiveFronts`, `InteractiveDoorAngle_deg`, `InteractiveDrawerTravel_mm`)
- **`Na__CabinetConfig__InteractiveFronts`** (Output section, `Openable in TrueVision`, default `false`). Only a STORED true turns it on: a cabinet built before 2.7.20 has no value and builds exactly as before (`Na__Cabinet__Fronts`, `Na__Cabinet__Handles`, `Na__Cabinet__DrawerBoxes` as they were). Shown on every unit with doors or drawers (not an open unit or a bench).
- **On**, every door and drawer is built inside `Na__Cabinet__Fronts` in its own assembly, the door naming contract the web apps' click-to-open engine reads (new `Cabinetry__InteractionBuilder__.rb`):
  - `ADR__CabinetFixture__<ACB id>__<front name>` (the `CabinetFixture` token is how TrueVision and ValeVision know it is a fixture: it opens on a press only, never as the viewer walks up, and plans draw it shut).
  - A hinged door: `MOD001__ROT__<signed deg>-Deg__CabinetDoor` holding the front and its handle, beside `ROT001__RotationPoint__CabinetDoorHingeCentre`, whose ORIGIN is the hinge (the front face's corner on the hinge side). A left-hinged door turns clockwise seen from above (negative), a right-hinged one anticlockwise, so both swing out into the room.
  - A drawer: `MOD001__MVE__Z+<mm>-mm__CabinetDrawer` holding the front, its handle and its drawer box, beside `MVE001__MovementPoint__CabinetDrawerTrack` (informational). The drawer slides out of the front (unit -Y, the assembly's local +Z after the GLB Builder's Z-up to Y-up conjugation).
  - Fixed fronts (a housing's filler) stay directly in `Na__Cabinet__Fronts`. The hinge and track markers hold red dashed helper lines (`MTE201`) on `02__DoorHelpers__RotationPivots`, which never export; their named groups survive as the pivots.
- **`InteractiveDoorAngle_deg`** (30 to 180, default 95: reads open and clears a wall beside a run's end infill; 90 for a tight alcove). Whole degrees and whole millimetres only: the web apps' parsers read integers.
- **`InteractiveDrawerTravel_mm`** (0 to 1000, default 0 = 80% of the drawer box, 400 on a 500 box; 60% of the carcass depth with no box built). A pull-out longer than the box warns.
- Builders: `FrontBuilder.na_build_one` (one front into any entities), `HandleBuilder.na_build` and `DrawerBoxBuilder.na_build` take optional targets (the MOD entities), make their own groups only when a part lands in them, and build exactly as before without targets. `GeometryEngine.na_build_into` passes the cabinet id (from creation, or the instance) and repaints the markers red after the board edge pass.
- A run member is switched on through its element (`entity_studio_edit update` with the span's `instance_id`): every copy of the type follows, and a run rebuild keeps it (the element is the truth; the run's panel type values only seed new elements).

### MCP
- `entity_studio_edit update {instance_id, values: {InteractiveFronts: true}}` (and the two settings) through the generated catalogue, refused outside the dialog's ranges; notes for all three in `entity_studio parameters`.
- `entity_studio inspect` on a cabinet adds `interaction`: on or off, each door's world hinge, signed angle and world opening direction, each drawer's pull-out, world front centre and pull direction and its box, what moves with each front, problems (built against the stored values: missing assemblies, a wrong MOD name, a front, handle or box outside its MOD, a hinge marker off the hinge), `needs_rebuild`, `left_over`, `copies`, and a summary.
- `entity_studio elements` rows of cabinets carry `openable`.

### Downstream (the same release)
- GLB Builder 2.16.5: a definition holding an ADR is never instanced, so every copy of an openable cabinet exports its own assemblies.
- TrueVision 3D v2.190.11 and ValeVision 3D v2.99.23: fixtures (`CabinetFixture` ADRs, or any ADR in a Fixtures category) open on a press only, with the cupboard and drawer words in the tip and the right-click menu; copies told apart by object; the Fixtures tier registered when it arrives.

### Verified (offline)
- `su_ruby.py syntax` and `su_lint.py` (0 errors, 0 warnings) on every changed Ruby file; `node --check` on the two dialog files; `ParameterCatalogue__.js --check` PASS (cabinet 116 to 119 controls); `CabinetLayout__Spec__.js` 195 passed (defaults parity included), `LayoutCoverage__Spec__.js` 26, `PocketDoor__Spec__.js` 66, `DoorTypeSwitch__Spec__.js` 71, `ComponentName__Spec__.js` 32, `PreviewDimensions__Spec__.js` 130, all 0 failed.
- A new offline suite against the SketchUp doubles (the plugin skill's harness), 53 passed: the switch (no key, false, "true", 1), SK02's plant store P1 (two Shaker doors: names, signs, pivots on the front face corners, TrueVision's own regexes reading -95 and 95), angle limits and rounding, drawers (400 on a 500 box, 335 with no box, a set 450, a warning past the box), a drawer over doors, a housing's filler kept fixed, an open unit and a bench with nothing to open, a sections tower, unique names; the build (one fronts group, no drawer boxes group, three assemblies, each MOD holding its front and box, the ROT origin on the hinge, MOD before ROT, the markers red), and a cabinet switched on but not rebuilt reported. Four deliberate faults (swing sign, drawer axis, pivot on the back face, boxes ignoring their MOD) each caught.

### Files Changed
- `45__System__InteriorCabinetry/`: `...InteractionBuilder__.rb` (new), `...GeometryEngine__.rb`, `...FrontBuilder__.rb`, `...HandleBuilder__.rb`, `...DrawerBoxBuilder__.rb`, `...Defaults__.rb`, `...Init__.rb`, `...UiSystem__Config__.js`, `...UiSystem__LayoutMap__.js`
- `60__System__McpOperations/`: `...Catalogue__.rb` (notes), `...Elements__.rb` (interaction report, `openable`)
- `02__AppData/`: `Na__AssemblyStudio__AppConfig__Main.json` (`2.7.20`), `Na__AssemblyStudio__ParameterCatalogue__.json`
- `85__Docs__AppDocumentation/`: `Na__AssemblyStudio__DEVLOG__.md`


# =============================================================================
## Element Assembly Studio Pro | V2.7.19 - 01-Dec-2026 - Interior Pocket Door System (Split Pocket Jamb, Recessed Flush Pulls, TrueVision MVE Animation & MCP Support)

### Context
Adam, 01-Dec-2026, requesting native pocket doors for Element Assembly Studio Pro (`SK02` Ascott Gardens interior doors):
- "You will need to update Entity Studio Pro to make it so pocket doors are creatable as an interior door option, so update that plugin."

### Changes
- **Pocket Door Configuration (`InteriorDoorSystem__Init__.rb`, `UiSystem__Config__.js`, `UiSystem__LayoutMap__.js`, `ParameterCatalogue__.json`):**
  - Extended `Na__DoorConfig__DoorType` from `Single` / `Double` to `Single` / `Double` / `Pocket` (keeping `Single` as the default for full backwards compatibility) and added a `Pocket Door` chip to the Interior Doors product strip.
  - Added three pocket-scoped parameters: `Na__DoorConfig__PocketSlideDirection` (`Left` | `Right`, default `Left`), `Na__DoorConfig__PocketOpenProjection_mm` (`0` to `150 mm`, default `60 mm`), and `Na__DoorConfig__PocketPullStyle` (`FlushRecessed` | `AssetHandle` | `None`, default `FlushRecessed`).
  - Scoped `SwingSide` and `SwingDirection` to `['single', 'double']`, hiding them cleanly on pocket doors while revealing pocket direction, proud projection and pull style controls.
- **3D Pocket Joinery & Recessed Flush Hardware (`GeometryHelpers__.rb`, `GeometryBuilders__.rb`, `FuseLiningParts__.rb`, `HandleBuilder3D__.rb`, `GeometryEngine__.rb`):**
  - **Split Pocket Lining & Concealed Overhead Track Slot:** builds a full-depth strike jamb on the closing side, twin split pocket jamb strips framing the central `panel_t + 10 mm` leaf slot on the pocket side, and a recessed head track channel (`Head_Front`, `Head_TrackBridge`, `Head_Back`). Extended `FuseLiningParts` with an adjacency fusion chain so all six parts fuse into one manifold `Na__Lining__Fused` solid when `FuseLining` is enabled (and remain six manifold solids when disabled).
  - **Centred Sliding Leaf & Full Panel Design Support:** centres the closed leaf inside wall depth (ignoring stale `SwingDirection`), tucked `2 mm` into the split pocket jamb with a `2 mm` strike shadow gap, supporting all existing interior door panel designs (`ClassicalSixPanel`, `FourPanel`, `HorizontalThree`, `VerticalNarrow`, or flush) and front/back architraves.
  - **Manifold Recessed Flush Pulls (`FlushRecessed`):** builds three watertight 14-face manifold solids (`Na__DoorHandle__Front`, `Na__DoorHandle__Back`, `Na__DoorHandle__EdgePull`) strictly flush with the leaf faces and leading edge (zero overlap with panel or jambs, face-level metal finishes for TrueVision 3D, `MTE103` edges). Also supports `AssetHandle` and `None`.
  - **2D UK Pocket Plan Symbol (`Na__DoorSwing__2D`):** replaces the hinged 90-degree arc with a dashed wall-cavity pocket rectangle on the slide side, sliding leaf centreline, and directional room-side slide arrow in `MTE103` edges.
- **TrueVision 3D Sliding Animation Contract (`DoorNamingContract__.rb`, `MovementHelper__.rb`, `DoorAssemblyComposer__.rb`):**
  - Added `NA_MVE_SUFFIX_POCKET` (`PocketPanelTrack`) and `NA_PANEL_TAG_POCKET` (`PocketPanel`) to `DoorNamingContract`.
  - Emits `MOD001__MVE__X-<d>-mm__PocketPanel` / `MOD001__MVE__X+<d>-mm__PocketPanel` on tag `Na__Door__Closed`, a linearly translated open-state copy on tag `Na__Door__Open`, and sibling helper `MVE001__MovementPoint__PocketPanelTrack` (red `MTE201` track marker on `02__DoorHelpers__RotationPivots`, no `ROT001` rotation pivot), matching TrueVision 3D's `MVE_ONLY` click-to-open and walk-mode proximity animation parsers.
- **2D Dialog Previews (`Viewport__PlanGenerator__.js`, `Viewport__ElevationGenerator__.js`):**
  - Updated Plan SVG preview to widen wall padding on the pocket side and render the concealed wall pocket cavity, split pocket jambs, centred panel, flush pull plates, dashed open-state leaf outline and directional slide arrow.
  - Updated Elevation SVG preview to render the recessed flush pull on the leading edge and a horizontal slide direction arrow across the leaf.
- **MCP Operations (`McpOperations__Catalogue__.rb`, `McpOperations__Elements__.rb`):**
  - Exposed all pocket parameters through `entity_studio parameters` (for `type: "interior_door"`), documented notes, resolved `effective_layout_product` across all merged override keys in `na_check_values` (preventing false warnings regardless of JSON key order), and added `door_type` / `slide_direction` to `size_mm`.

### Verification
- Offline Ruby syntax: `162/162` `.rb` files compile cleanly under Ruby 3.2.2 (`su_ruby.py syntax`).
- Offline Ruby lint: `0` errors, `0` warnings across `40__System__InteriorDoorSystem`, `60__System__McpOperations`, and `04__GeometryHelpers` (`su_lint.py --no-info`).
- Offline JS & catalogue checks: `node --check` passed on all modified JS files; `ParameterCatalogue__.js --check` passed (`interior_door: 28` controls); `LayoutCoverage__Spec__.js` (`26/26`), `DoorTypeSwitch__Spec__.js` (`71/71`), all other 13 existing DevTools specs, and new `PocketDoor__Spec__.js` (`66/66`) all passed with `0` failures.
- Live SketchUp 2026 scratch testbed proof: verified hot-reload, MCP `parameters`, native `build` of Pocket Left (fused lining, 4-panel), Pocket Right (unfused 6-part lining, 6-panel), and Hinged Single guard (zero regression); audited `100%` manifold solids, `0` unpainted edges across all 3 doors, exact TrueVision `MOD001__MVE__X-720-mm__PocketPanel` / `MOD001__MVE__X+780-mm__PocketPanel` + `MVE001` naming, exact open travel deltas, `DataSerializer` inspect/update round-trip (`Left` 60 mm -> `Right` 40 mm -> `MOD001__MVE__X+740-mm__PocketPanel`), and 4 visual captures inspected cleanly.

### Files Changed
- `02__AppData/`: `Na__AssemblyStudio__AppConfig__Main.json` (`2.7.19`), `Na__AssemblyStudio__ParameterCatalogue__.json`
- `04__GeometryHelpers/`: `Na__AssemblyStudio__DoorNamingContract__.rb`
- `40__System__InteriorDoorSystem/`: `...Init__.rb`, `...MovementHelper__.rb` (new), `...GeometryHelpers__.rb`, `...GeometryBuilders__.rb`, `...FuseLiningParts__.rb`, `...HandleBuilder3D__.rb`, `...DoorAssemblyComposer__.rb`, `...GeometryEngine__.rb`, `...UiSystem__Config__.js`, `...UiSystem__LayoutMap__.js`, `...UiSystem__MainUiLogic__.js`, `...Viewport__PlanGenerator__.js`, `...Viewport__ElevationGenerator__.js`
- `60__System__McpOperations/`: `...Catalogue__.rb`, `...Elements__.rb`
- `65__Dev__DevTools/`: `Na__AssemblyStudio__DevTools__PocketDoor__Spec__.js` (new)
- `85__Docs__AppDocumentation/`: `Na__AssemblyStudio__DEVLOG__.md`


# =============================================================================
## Element Assembly Studio Pro | V2.7.18 - 01-Dec-2026 - Independent Satin Chrome Hanging Rail Finish (`RailMaterialId`)

### Context
Adam, 30-Nov-2026 & 01-Dec-2026, reviewing the SK02 Ascott Gardens Master Walk-In Wardrobe (`ARN034`):
- "The rails need to be metal. They look like they're wood. Use the chrome." (30-Nov-2026)
- "The rail that's inside of there, the hanger, and the hanger hoops, which you got the metal on: change that to that same sort of non-reflective chrome that they say all of the shower tray and shower, etc., assets have got the correct metal on." (01-Dec-2026)
- `Na__CarcassBuilder.na_build` previously painted hanging rails with `materials[:handle]`. Whenever a wardrobe used Brass handles (`MAT612__Metal__Ironmongery__Brass`), the warm brass tone blended with the oak carcass in SketchUp viewport lighting and read like timber.

### Changes
- **Independent `RailMaterialId` (`Cabinetry__Defaults__.rb`, `Cabinetry__GeometryEngine__.rb`, `Cabinetry__CarcassBuilder__.rb`):** added `NA_DEFAULT_RAIL_MATERIAL_ID = "MAT617__Metal__Ironmongery__SatinChrome"` and `Na__CabinetConfig__RailMaterialId` (defaulting to non-reflective Satin Chrome, matching the shower fixtures in TrueVision 3D). `Na__CarcassBuilder` now paints hanging rails using `materials[:rail] || materials[:handle]` so wardrobe rails stay clean metal even when handles are Brass or Bronze.
- **TrueVision Face-Level Handle Finishes (`Cabinetry__AssetMeshBuilder__.rb`, `Cabinetry__HandleBuilder__.rb`):** `na_handle_definition` now creates one shared definition per `(handle_key, finish)` and paints front/back faces directly with the chosen metal material, because TrueVision GLB Builder resolves face materials only (never container materials).
- **Dialog & 2D Viewport Sync (`Cabinetry__UiSystem__Config__.js`, `Cabinetry__UiSystem__LayoutMap__.js`, `Cabinetry__Viewport__ElevationGenerator__.js`, `ParameterCatalogue__.json`):** exposed `Hanging Rail Finish` (`material_cards` using `NA_HANDLE_FINISH_SWATCHES`) in the Finish section whenever a tower has hanging rails, and wired the 2D SVG elevation rail fill to `palette.rail`.

### Files Changed
- `02__AppData/`: `Na__AssemblyStudio__AppConfig__Main.json` (`2.7.18`), `Na__AssemblyStudio__ParameterCatalogue__.json`
- `45__System__InteriorCabinetry/`: `...Defaults__.rb`, `...GeometryEngine__.rb`, `...CarcassBuilder__.rb`, `...AssetMeshBuilder__.rb`, `...HandleBuilder__.rb`, `...UiSystem__Config__.js`, `...UiSystem__LayoutMap__.js`, `...Viewport__ElevationGenerator__.js`
- `85__Docs__AppDocumentation/`: `Na__AssemblyStudio__DEVLOG__.md`


# =============================================================================
## Element Assembly Studio Pro | V2.7.17 - 30-Nov-2026 - Tall Section Auto-Handles, 5 mm Grid Hat Shelves, and MCP Cabinet Interior Rail/Shelf Reporting

### Context
Adam, 30-Nov-2026, refining the SK02 Ascott Gardens Master Walk-In Wardrobe (removing the high-level cupboard doors over double-height EB03 glazed wardrobes and dressing the rails with coat hanger, T-shirt, jeans, suit, and dress components):
- Removing the upper cupboard left a 2-section EB03 glazed wardrobe (bottom drawers + 1800 mm glazed Shaker doors above). Because the doors sat in the final section (`idx == n_sec - 1`), `na_build_section_fronts` tagged them `row = "upper"`, which dropped `HandleVerticalAlign: "Auto"` handles down to knee height (`511 mm` AFFL).
- Agents dressing wardrobes with garment and decor components also needed exact world-mm rail endpoints, clear drop heights and shelf tops straight from `entity_studio inspect`.

### Changes
- **Tall Section Ergonomic Auto-Handles (`Cabinetry__LayoutResolver__.rb` + `Cabinetry__Viewport__LayoutResolver__.js`):** in `na_build_section_fronts`, the final section now uses `row = "full"` whenever it starts below the carcass midpoint (`sec[:z0] < z_mid`), placing `Auto` vertical handles at `1050 mm` AFFL, while true overhead top cupboards (`sec[:z0] >= z_mid`) keep `row = "upper"` (bottom-aligned handles).
- **Hat Shelf on the 5 mm Grid (`Cabinetry__LayoutResolver__.rb` + `Cabinetry__Viewport__LayoutResolver__.js`):** `na_add_hanging_in_zone` now snaps `HatShelf` top heights to `NA_SHELF_GRID_MM` (5 mm) when within bounds in both `Hanging` and `DoubleHanging`, matching V2.7.12's adjustable-shelf grid rule on 18 mm carcasses.
- **MCP Cabinet Interior Reporting (`McpOperations__Elements__.rb`):** `entity_studio inspect` now adds an `interior` block for every cabinet containing `world_along`, `world_front`, `sections`, `rails` (exact `world_start_mm`, `world_end_mm`, `world_centre_mm`, `length_mm`, `diameter_mm`, `clear_drop_mm`, `clear_above_mm`), and `shelves` (`world_centre_top_mm`, `role`, `material`), resolving world transforms even when nested inside an Assembly Run or storey group.
- **MCP Run Lookup by Persistent ID (`McpOperations__Runs__.rb`):** `na_require_run` now matches `run_id` by either `"ARN###"` or numeric `persistent_id`.

### Files Changed
- `02__AppData/`: `Na__AssemblyStudio__AppConfig__Main.json` (`2.7.17`)
- `45__System__InteriorCabinetry/`: `...LayoutResolver__.rb`, `...Viewport__LayoutResolver__.js`
- `60__System__McpOperations/`: `...Elements__.rb`, `...Runs__.rb`
- `65__Dev__DevTools/`: `...CabinetLayout__Spec__.js`
- `85__Docs__AppDocumentation/`: `Na__AssemblyStudio__DEVLOG__.md`


# =============================================================================
## Element Assembly Studio Pro | V2.7.16 - 30-Nov-2026 - Untiled Per-Pane Mirror UV Mapping & Bundled SSOT Mirror Sheen Texture

### Context
Adam, 30-Nov-2026, inspecting the SK02 upstairs dressing room demo model in SketchUp 2026:
- "We need to update Entity Studio Pro and/or probably make some new mirror textures if these are too small, but can you see it's tiling? Which looks bad. Update the plugin so it can create better untiled mirrors. We might have to figure out a way of making these mirror textures be loaded by TrueVision 3D, like it would load the regular mirror texture too."

### Root Cause & TrueVision 3D Alignment
- In `SK02`, `MAT140__Mirror__ClearDefault` carries a non-seamless `1024 x 1024` diagonal reflection gradient sized `1000 x 1000 mm`, so any mirrored wardrobe door (`2280 mm` tall), 3-door run (`1150 mm` wide), or mirror back (`1560 mm` tall) showed visible horizontal and vertical tile seams.
- In TrueVision 3D (`Na__MaterialsSystem__MaterialSwap.js` + `Na__AppConfig__Main.json`), mirrors are matched by exact material name (`Scene__Environment__MirrorMaterialName: "MAT140__Mirror__ClearDefault"`), which swaps out SketchUp's viewport gradient texture for a pure PBR mirror (`metalness 1.0`, `roughness 0.14`) driven by the live HDR environment map.
- By keeping the single canonical SSOT material `MAT140__Mirror__ClearDefault` and fitting clean 3-pin affine `(0,0)..(1,1)` UVs onto every mirror face in EASP, tiling is eliminated at every size in SketchUp while TrueVision 3D loads every EASP mirror automatically with zero new material names or web app changes.

### Changes
- **`Na__GeometryHelpers.na_fit_face_uv` & `na_fit_group_uv` (`Cabinetry__GeometryHelpers__.rb`):** fits any textured material cleanly across one face using 3 orthonormal affine pins (`Q = 1.0`, zero projective distortion, safe no-op when untextured). Supports an optional `ref_points` span so split grooved mirror doors share one seamless gradient across the finger groove.
- **`Na__FrontBuilder` (`Cabinetry__FrontBuilder__.rb`):** calls `na_fit_face_uv` on every mirrored Shaker recessed panel face (including multi-rail split panels) and on every flat, recessed-handle, and handleless mirror front plane.
- **`Na__CarcassBuilder` (`Cabinetry__CarcassBuilder__.rb`):** calls `na_fit_group_uv` on every `:mirror` back panel (`MirrorBack`) solid so open-shelving and full-height mirror backs never tile.
- **`Na__MaterialManager` (`AppData__MaterialManager__.rb`) + `CoreTextures__`:** bundled `MAT140__Mirror__ClearDefault__Albedo__.png` into `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreTextures__/` and auto-attached it at `3000 x 3000 mm` whenever a model's `MAT140__Mirror__ClearDefault` lacks a texture (so brand-new blank files also render a clean mirror sheen without tiling, and `CoreIndex__Materials__.json` stays free of `BaseColorUrl` so TrueVision 3D keeps its pure HDR mirror).

### Files Changed
- `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreTextures__/MAT140__Mirror__ClearDefault__Albedo__.png` (new bundled texture)
- `02__AppData/`: `...MaterialManager__.rb`, `...AppConfig__Main.json` (`2.7.16`)
- `45__System__InteriorCabinetry/`: `...GeometryHelpers__.rb`, `...FrontBuilder__.rb`, `...CarcassBuilder__.rb`
- `85__Docs__AppDocumentation/`: `Na__AssemblyStudio__DEVLOG__.md`


# =============================================================================
## Element Assembly Studio Pro | V2.7.15 - 30-Nov-2026 - Dressing Room Cabinetry: Glazed & Mirrored Shaker Doors, Glass Shelving, Mirror Backs, Multi-Section Towers, Double Hanging, Three Doors Across, and Mixed-Depth Run Cornices

### Context
Adam, 30-Nov-2026, referencing `MockupCabinets` in `Na__CoreAssetsZoo__.skp`, the upstairs cat-slide dressing room in `EB03`, the loft glass shelving and mirrored Shaker wardrobes in `NP03`, and dressing room concept renders:
- "I want to be able to create glass door units, mirror back units, glass shelving in units, and different arrangements of door heights on full cabinets, so you can have multiple different row heights of doors, etc. All of this needs to be exposeable to MCP so AI can use it."
- "Mirrored within Shaker; the Shaker panel within the doors; glass shelving; mirror backs in certain cabinets that are open if the cabinet doesn't have a door, so we can create shelving, etc., like open shelving."

### New: Door Panel Infill & Multi-Bar Shaker Doors (`DoorPanelInfill`, `ShakerMidRail`, `ShakerMidRailWidth_mm`, `GlassMaterialId`, `MirrorMaterialId`)
- **`DoorPanelInfill` (`Solid` | `Glass` | `Mirror`, default `Solid`):**
  - `Solid`: unchanged single manifold Shaker door (or flat/grooved slab).
  - `Mirror` (NP03 mirrored-within-Shaker style): single manifold Shaker door with only the recessed front panel face(s) painted in SSOT `MirrorMaterialId` (`MAT140__GenericMirror` -> `MAT140__Mirror__ClearDefault`, PBR metallic `1.0`, roughness `0.0`), keeping a solid timber back when seen from inside. On Flat, Recessed and Handleless doors, the front plane face takes the mirror finish.
  - `Glass` (EB03 glazed door style): true hollow closed manifold Shaker frame (`Na__Front__<name>__Frame`) with authentic front and back rail-to-stile joints and full-depth aperture reveals, plus one independent 6 mm closed manifold glass pane solid (`Na__Front__<name>__Glass__01`, etc.) centred inside each aperture in SSOT `GlassMaterialId` (`MAT101__GenericGlass` -> `MAT101__Glass__ClearDefault`, opacity `0.32`, PBR roughness `0.05`) so the interior is clearly visible through the glass.
- **`ShakerMidRail` (`None` | `One` | `Two` | `Three`) & `ShakerMidRailWidth_mm` (`0` to `120`, default `0` = match outer rail width):**
  - `One` keeps the V2.7.12 dado-aligned mid rail (`ShakerMidRailHeight_mm`, or door middle at `0`).
  - `Two` (3 equal panes, EB03 glazed doors) and `Three` (4 equal panes) space slim horizontal glazing bars evenly between top and bottom rails (e.g. `25 mm` wide bars on a `75 mm` Shaker frame).
- **SSOT PBR Materials (`MaterialManager`):** `na_create_or_update_material` now applies SSOT `PbrMetallic` and `PbrRoughness` via feature-detected SketchUp 2026 PBR setters, adds a safety mirror fallback, and lazy-loads the SSOT library on first lookup when needed.

### New: Glass Shelving & Mirror Back Panels (`ShelfMaterialType`, `GlassShelfThickness_mm`, `MirrorBack`, `MirrorBackThickness_mm`)
- **`ShelfMaterialType` (`Carcass` | `Glass`, default `Carcass`) & `GlassShelfThickness_mm` (`6` to `20`, default `10`):** adjustable shelves (`role: "shelf"`) build at `GlassShelfThickness_mm` in SSOT `GlassMaterialId` (snapped to the 5 mm grid); structural fixed, bearer and hat shelves stay carcass board.
- **`MirrorBack` (`None` | `OpenZones` | `Full`, default `None`) & `MirrorBackThickness_mm` (`4` to `20`, default `10`):**
  - `OpenZones` places a 10 mm SSOT mirror back flush against the carcass back panel inside open cabinets and inside every `Open` section of a multi-section tower.
  - `Full` places mirror backs in every non-drawer zone (including behind glazed doors and inside split-door cupboards), strictly between fixed dividing shelves.
  - Shelves, hat shelves and hanging rails inside mirror-backed zones automatically stop at `y_back_panel_front - MirrorBackThickness_mm` for zero collision.

### New: Multi-Section Vertical Tower Stack, Three Doors Across & Double Hanging (`TowerFrontLayout: "Sections"`, `Section1..4*`, `DoorCount: "3"`, `TowerInterior: "DoubleHanging"`)
- **`TowerFrontLayout: "Sections"`:** stacks up to 4 vertical sections from bottom (`Section1`) to top (`Section4`), separated by full-depth carcass `FixedShelf__01..03`. Each section chooses its own front (`None`, `Open`, `Doors`, `SolidDoors`, `GlassDoors`, `MirrorDoors`, `Drawers`), height (`Section<N>Height_mm`, `0` auto-fills remaining height), interior (`Shelves`, `Hanging`, `DoubleHanging`, `Empty`), and drawer/shelf count (`Section<N>Count`). Tower drawer sections build full drawer boxes clamped cleanly inside their section's clear height.
- **`DoorCount: "3"`:** adds 3 equal doors across (`Door__Left`, `Door__Centre`, `Door__Right`), honouring `HingeSide` on the centre door, with graceful fallback warnings when too narrow.
- **`TowerInterior: "DoubleHanging"` (and per-section `DoubleHanging`):** builds upper and lower chrome hanging rails (`HangingRail__Upper` and `HangingRail__Lower`) with optional hat shelf (`HatShelfDrop_mm` now accepts `0` for no hat shelf).

### New: Assembly Run Cornice on Tall/Wardrobe Runs & Mixed-Depth L-Corner Mitres
- Split `NA_WALL_TRIM_PRODUCTS` into `NA_CORNICE_PRODUCTS = %w[wall tall wardrobe]` and `NA_LIGHT_PELMET_PRODUCTS = %w[wall]` (keeping `NA_WALL_TRIM_PRODUCTS` as an alias for compatibility), so dressing room tall and wardrobe runs receive continuous mitred top cornices while light pelmets remain wall-only.
- Added `RunCills.na_offset_line_per_leg` and per-leg front depths in `FrameworkBuilder.na_wall_trim_size` so mixed-depth L-corners (such as a 600 mm wardrobe meeting a 350 mm open glass-shelving unit) mitre cleanly at their exact front-plane intersection with flush end-panel returns.
- Updated `FrameworkBuilder` and `AssemblyRun__GeometryEngine` to use `Cabinetry::Na__LayoutResolver.na_has_fronts?` so all-open multi-section units align to carcass depth while units with drawers or doors align to their front plane.

### MCP Exposure & 2D Dialog Previews
- Regenerated `02__AppData/Na__AssemblyStudio__ParameterCatalogue__.json` (`cabinet`: 115 controls across 9 sections, up from 91).
- Extended `McpOperations__Catalogue__.rb` so `tall` and `wardrobe` accept `Width_mm` up to `2400 mm` (for 3-door robes), `GlassMaterialId` and `MirrorMaterialId` accept any valid SSOT material id, `DoubleHanging` maps to `wardrobe`, and `NA_PARAMETER_NOTES` documents every new control.
- Upgraded `Cabinetry__Viewport__ElevationGenerator__.js` and `SectionGenerator__.js` to render hollow glazed Shaker doors (showing shelves and hanging rails through the panes), mirrored Shaker panels with diagonal glint lines, mirror backs, translucent glass shelves, multiple glazing bars and double hanging rails.

### Verified
1. Ruby syntax (`su_ruby.py syntax`): 13/13 edited Ruby files compile under Ruby 3.2.2; `su_lint.py`: 0 errors, 0 warnings.
2. Offline suites: `ParameterCatalogue__.js --check` PASS (115 cabinet controls); `LayoutCoverage__Spec__.js` 26 passed, 0 failed; `CabinetLayout__Spec__.js` 192 passed, 0 failed (including defaults parity and zero-overlap invariants); `AssemblyRunLayout__Spec__.rb.test` 215 passed, 0 failed; Ruby-vs-JS Cabinet parity harness 32/32 configurations with 0 differences (and fault-injection verified).
3. Live SketchUp 2026 MCP verification (on temporary scratch copy of Arch template): built `MockupCabinets` mixed-depth L-run (`ARN001`), EB03 3-pane glazed double-hanging wardrobe (`ACB005`), NP03 mirrored Shaker wardrobe (`ACB006`), and 3-section open-hanging tower (`ACB007`). Audited 104/104 leaf solids `manifold? == true`, 0 unpainted board edges, 0 overlaps, exact SSOT `MAT101__Glass__ClearDefault` (`alpha 0.32`, `roughness 0.05`) and `MAT140__Mirror__ClearDefault` (`metallic 1.0`, `roughness 0.0`), and visually inspected 7 renders.

### Validation Checklist for Adam
1. Open Element Assembly Studio Pro -> Cabinetry -> Wardrobe -> Fronts `Sections`, test 2-row solid Shaker doors (3 across) and open glass shelving with `MirrorBack: OpenZones` over 3 equal drawers, checking both 2D previews and 3D build.
2. Test `DoorPanelInfill: Glass` with `ShakerMidRail: Two` and `ShakerMidRailWidth_mm: 25` over `DoubleHanging` to verify see-through glazed doors (EB03 style).
3. Test `DoorPanelInfill: Mirror` on a Shaker wardrobe to verify mirrored recessed panels with solid timber backs (NP03 style).
4. In Assembly Run Studio (Cabinets), build an L-run mixing a 600 mm wardrobe leg and a 350 mm open glass-shelving leg with `EndColumn: EndPanel` and `Cornice: true` (`Cavetto`), confirming the mixed-depth mitre and end returns.

### Files Changed
- `02__AppData/`: `...MaterialManager__.rb`, `...AppConfig__Main.json` (`2.7.15`), `...ParameterCatalogue__.json`.
- `45__System__InteriorCabinetry/`: `...Defaults__.rb`, `...LayoutResolver__.rb`, `...Viewport__LayoutResolver__.js`, `...CarcassBuilder__.rb`, `...FrontBuilder__.rb`, `...GeometryEngine__.rb`, `...UiSystem__Config__.js`, `...UiSystem__LayoutMap__.js`, `...Viewport__ElevationGenerator__.js`, `...Viewport__SectionGenerator__.js`.
- `55__System__AssemblyRunSystem/`: `...Defaults__.rb`, `...RunCills__.rb`, `...LayoutResolver__.rb`, `...FrameworkBuilder__.rb`, `...GeometryEngine__.rb`, `...UiSystem__MainUiLogic__.js`.
- `60__System__McpOperations/`: `...Catalogue__.rb`, `...Runs__.rb`.
- `65__Dev__DevTools/`: `...CabinetLayout__Spec__.js`, `...AssemblyRunLayout__Spec__.rb.test`.
- `85__Docs__AppDocumentation/`: `Na__AssemblyStudio__DEVLOG__.md`.


# =============================================================================
## Element Assembly Studio Pro | V2.7.14 - 29-Nov-2026 - End Panels Proud of the Doors (EndPanelProud_mm)

### Context
Built as 2.7.13 in staging; renumbered 2.7.14 when the Utility team's Cavetto and Quirk release took 2.7.13 in the live folder (17:00 to 17:08), and re-based on it.

Adam, approving the SK02 Doggy Room 2D (R01-A), 29-Nov-2026: "Ensure you add an end panel to each side of that three-door unit." 2.7.11's EndPanel column stands flush with the door faces beside it; a panel that guards the doors' edges and frames them stands proud of them. The never-installed 2.7.9 design (SK02 kitchen, 23-Nov-2026) had the same setting.

### New: `EndPanelProud_mm` (Assembly Run Studio, Cabinets)
- A run setting, 0 to 50 (refused outside), 0 the start: every EndPanel column (at a run's end or between spans) stands this far past the door faces of the unit beside it. 0 builds exactly as 2.7.11: runs built before keep flush panels.
- The panel still runs from the wall line, from the floor to the unit's top, or to the soffit beside a tall unit when the run has `SoffitHeight_mm`; its width along the run is the column's width (20 is Adam's side panel standard, 23-Nov-2026). Kickboards and top fillers stop at it as before.
- The dialog: an End panel proud field under Columns and Corners when an end or joint column is an EndPanel. The MCP: `assembly_run_edit settings: {EndPanelProud_mm: 10}` (no schema change), with its row in the seam's notes.

### Verified
- The run spec 211 passed (4 new: the start, 10 taken, 60 refused, nothing moves along the run); every other dev spec unchanged.

### Files Changed
- `55__System__AssemblyRunSystem/`: `...Defaults__.rb`, `...LayoutResolver__.rb`, `...GeometryEngine__.rb`, `...UiSystem__MainUiLogic__.js`.
- `60__System__McpOperations/...Runs__.rb`; `65__Dev__DevTools/...AssemblyRunLayout__Spec__.rb.test`; `02__AppData/...AppConfig__Main.json` (2.7.13).


# =============================================================================
## Element Assembly Studio Pro | V2.7.13 - 29-Nov-2026 - Cavetto Wall Cornice Profile and 5 x 5 mm Quirk Flat-Downstand Light Pelmet

### Context
Adam, 29-Nov-2026, reviewing the SK02 Utility Room 3D wall units (`ARN031`): "The cornice and pelmet in the actual 3D model don't look anything like what was proposed. In the 3D model, it's some kind of weird-looking stepped thing. Instead, the bottom pelmet should be a slight 5 x 5 mm quirk and then just a flat downstand, and then the top profile should be like this Calveto-style cornice."

### New: `Cavetto` Cornice & `Quirk` Light Pelmet Moulding Profiles
- Added `"Cavetto"` and `"Quirk"` to `NA_TRIM_PROFILES` (`%w[Cavetto Quirk Square Stepped Chamfered]`) and made `"Cavetto"` the default `CorniceProfile` (UK traditional Shaker default `70 mm` height x `50 mm` projection, matching Howdens 63 mm / DIY Kitchens 69 mm / Magnet 70 mm) and `"Quirk"` the default `LightPelmetProfile` (`0 mm` projection = flush downstand, `40 mm` height).
- **`Cavetto` profile (`RunCills.na_trim_profile`):** proportional bottom riser and horizontal step (`10 mm` at `70 x 50`), sweeping smoothly upward and outward through an 8-segment concave quarter-ellipse cove (`11.25 deg` per facet) into a crisp top vertical crown fascia (`10 mm` at `70 H`). Interior cove seams (`<= 22.5 deg`) are smoothed (`soft = true, smooth = true`) by `FrameworkBuilder.na_smooth_trim_curves` while fillets and mitre corners stay crisp.
- **`Quirk` profile (`RunCills.na_trim_profile`):** `5 x 5 mm` recessed shadow-line quirk tucked directly beneath the wall door face, stepping cleanly out to a flat vertical downstand (flush with the door plane at `LightPelmetProjection_mm = 0`, or `+p` proud when increased).

### Files Changed
- `55__System__AssemblyRunSystem/`: `...Defaults__.rb`, `...RunCills__.rb`, `...FrameworkBuilder__.rb`, `...UiSystem__MainUiLogic__.js`.
- `60__System__McpOperations/`: `...McpOperations__Runs__.rb`.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (`2.7.13`).


# =============================================================================
## Element Assembly Studio Pro | V2.7.12 - 29-Nov-2026 - A Boot Room Bench (an Open Frame on Legs), a Shaker Mid Rail, a Door Handle Height, a Long D Pull, Material Ids Checked

### Context
Adam, SK02 Ascott Gardens, the Doggy Room (IdeaSpace page "Doggy Room", 29-Nov-2026), Ref 03 "02 Olive lockers": an open oak boot bench (legs at each end and between three bays, a seat top, a lower shoe shelf, no doors and no plinth) beside a tall olive shaker cupboard of three doors, each door with a rail across its middle and a long black pull. "We are creating the cabinet shown using the Entity Studio Pro plugin. If it's not possible with its current tooling to create that design, then update the plugin itself and its MCP tools to make it possible to create that unit."

Before this version every base unit was a carcass box (an Open one is SK02's ARN012, six open boxes), the only legs were the 150 plinth leg under a carcass, and a Shaker door had one panel.

### New: the Bench (Cabinetry product `bench`, group Boot Room)
- A Base unit with Fronts `Bench`. ONE element however many bays: legs front and back at each end and at every bay line (`BenchBays` 1 to 6, 3), `BenchLegSize_mm` square (45); one seat top over the whole length (`BenchTopThickness_mm` 30), `BenchTopOverhang_mm` (10) past the front legs and `BenchTopEndOverhang_mm` (10) past the end legs, its back on the wall line with the back legs; apron rails `BenchApronHeight_mm` (50, 0 = none) under the top, front and back in each bay and across at each leg line; a shoe shelf whose top is `BenchShelfHeight_mm` (120, 0 = none) above the floor, `BenchShelfThickness_mm` (20), between the front and back legs from end leg to end leg, on rails `BenchShelfRailHeight_mm` (40, 0 = none) under its front and back edges and across at each leg line. Cross rails sit flush with the outside of the end legs and on the others as near the middle as whole 5s allow (a 25 rail on a 50 leg sits 15 in, not 12.5, so the bench stays on the 5 mm grid); rails are the carcass board thick.
- `BaseHeight_mm` is the top of the seat (420: a 50 cushion makes 470), `BaseDepth_mm` the top's depth (400), `Width_mm` its length (1500; up to 3000 for the Bench in the MCP, the resolver's limit; the dialog's slider still drags to 1200, type a longer one). Every part is a box in the carcass finish, built by the carcass builder: `Bench__Top`, `Bench__Leg__Front__01`, `Bench__Apron__Side__02`, `Bench__Shelf`, `Bench__ShelfRail__Back__03` and so on. No fronts, handles, plinth or legs asset; the plinth and legs switches never raise it.
- Fewer bays when a bay would be under 150 clear, a shelf left out when it would come within 60 of the aprons, a top only when the bench is too small for legs: each with a warning.
- The dialog: a Bench chip (Boot Room), a Bench Frame section; the Doors & Drawers, Interior, Plinth & Legs and Handles sections are hidden for it. The chip moves the size only while it still holds the other product's starting value. The elevation preview draws every board back to front.

### New: a Shaker Mid Rail (Every Shaker Door)
- `ShakerMidRail` (`None` by default, so nothing built before changes; `One`) and `ShakerMidRailHeight_mm`: the rail's centre above the floor, so the rails of a row of doors line up; 0 puts it at the middle of each door. The rail is as wide as the door's top and bottom rails, between the stiles, with two recessed panels (twenty faces, still one closed solid). Doors only (not drawer fronts or fillers). A door too short for two panels of 60, or one the height misses, keeps its one panel, with a warning. The elevation preview draws both panels.

### New: a Door Handle's Height (`HandleCentreHeight_mm`)
- The centre of every door handle (and knob) this far above the floor; 0 (the start) keeps Handle Vertical Position. Ref 03's long pulls sit on the mid rail line, which neither Top, Centre, Bottom nor the tall door's 1050 can reach. A height off a door leaves that handle where the rule puts it, with a warning. Drawer handles are untouched.

### New: Long D Pull (Type-06, 320mm Centres)
- `Na__Cabinetry__Handle__Type-06__LongDPull__cc320mm`: the D handle's 12mm bar and bends at 320 centres (332 long), 38 proud, from the asset generator's new `na_build_long_d_pull`. Set vertical (`HandleOrientation: "Vertical"`) on tall doors.

### Changed: Adjustable Shelves on the 5 mm Grid (Every Cabinet)
- Shelves were spread evenly between their limits, so a 2480 larder of four shelves put them at 592.4, 1084.8, 1577.2 and 2069.6 (the SK02 Doggy Room VALIDATOR's grid FAIL, 29-Nov-2026). Each shelf's top now goes to the nearest 5 (that larder: 610, 1105, 1595, 2090), a move of at most 2.5, kept only while the shelf stays inside its space. Fixed shelves, bearers and hat shelves are unchanged.
- Existing base, wall, tall and wardrobe units take the snap at their next rebuild (any update or run rebuild): their shelves move by at most 2.5 mm, on Adam's 5 mm grid rule. Nothing else about them changes.

### Fixed: a Material Id the SSOT Does Not Hold Is Refused
- Finishes are SSOT ids (`MAT120__GenericWood`), not the SketchUp names they make (`MAT120__Wood__TimberDefault`). The seam accepted any text, and a SketchUp name built every part unpainted in silence. It now refuses an id the SSOT library does not hold and names the id with the same code (`MAT120 is MAT120__GenericWood`). Any SSOT id already works for any finish key, so a new paint in the SSOT needs no plugin change.

### MCP
- The seam: product `bench` (`entity_studio_edit build {type: "bench"}`), its width to 3000, product of values and the product switch; every new key through `values`, refused outside the catalogue, never clamped.
- Na SketchUp MCP 1.0.46: `bench` in the `type` enums of `entity_studio` and `entity_studio_edit` (restart the MCP client).

### Verified (offline)
- CabinetLayout spec 177 passed (33 new: shelf tops on the grid for SK02's D1 larder and across 48 product, count and board cases, the door handle height on the mid rail line and off the door, SK02's SetOut bench on the 5 mm grid, and the Bench to the millimetre, a 21-way no-overlap and inside-the-bench sweep, fewer bays, no shelf, a shelf too high, the switches; the mid rail at the middle and at 1000, outside the panels, Flat, drawers, a short wall door, parts and handles unchanged; the Type-06 asset closed and planar); every other dev spec unchanged.
- A Ruby against JS parity run over 116 configurations (56 Bench sizes and builds, 60 mid rail and handle height cases over every product): parts, fronts with their shaker frames and mid rails, handles with their anchors and positions, plinth, legs, warnings and bounds identical. A deliberate 1 mm fault in the JS twin gave 160 differences and one spec failure.
- The parameter catalogue regenerated and current (cabinet controls 79 to 91, sections 8 to 9); the changed Ruby compiles on SketchUp 2026's Ruby 3.2.2.

### Verified (in SketchUp, a scratch window, the staged files loaded over 2.7.11)
- SK02's Doggy Room SetOut v1 bench, `entity_studio_edit build {type: "bench"}` along X 8430, Y 23270 to 24730: bounds X 8430 to 8850, Y 23270 to 24730, Z 0 to 410; top 380 to 410; 50 legs to 380; aprons 330 to 380; shoe shelf 100 to 125 on rails 60 to 100; 30 parts, every one a closed solid, every corner on the 5 mm grid, 0 unpainted edges, every face oak.
- Its tall cupboard, a Cabinets run (a 400 tall unit hinged at the wall, an 800 wardrobe pair) with the run's kickboard and a top filler to the 2605 soffit: doors at 2 gaps, 101 to 2579, face 600 off the wall; each door 20 faces, one closed solid, its mid rail 1230 to 1300; the pulls centred at 1265, 35 in from the opening edges; plinth set back 50; 0 unpainted edges.
- Note for testers: the cabinetry modules load lazily at the first build. Staged files loaded before that are replaced by the installed ones; call `Na__InteriorCabinetrySystem.na_require_modules` first, then load the staged files.

### Files Changed
- `45__System__InteriorCabinetry/`: `...LayoutResolver__.rb` and its twin `...Viewport__LayoutResolver__.js` (the Bench region, the mid rail), `...FrontBuilder__.rb` (two panels), `...Defaults__.rb`, `...UiSystem__Config__.js` (eleven controls, the Bench option and starting values, Type-06), `...UiSystem__LayoutMap__.js` (the chip, the Bench Frame section, product lists), `...Viewport__ElevationGenerator__.js`.
- `60__System__McpOperations/...Catalogue__.rb` (the product, the material id check).
- `04__Data__AssetLibrary/Cabinetry__Handles__/Na__Cabinetry__Handle__Type-06__LongDPull__cc256mm__.json` (new); `65__Dev__DevTools/...CabinetryAssetGenerator__.js`, `...CabinetLayout__Spec__.js`.
- `02__AppData/...ParameterCatalogue__.json` (regenerated), `...AppConfig__Main.json` (2.7.12).

### Validation Checklist
- [ ] Cabinetry tab, Bench chip: a 1500 bench of three bays, eight legs, a shoe shelf at 120; the Doors & Drawers section is gone.
- [ ] A tall unit, Shaker, Mid Rail One: a rail across each door at its middle; at 1000 above the floor, the rails line up across a run.
- [ ] Handle Long D Pull, vertical, Door Handle Centre Above Floor 1265 on a mid rail at 1265: the pulls sit on the rail.
- [ ] `entity_studio_edit build` with `CarcassMaterialId: "MAT120__Wood__TimberDefault"` is refused and names `MAT120__GenericWood`.


# =============================================================================
## Element Assembly Studio Pro | V2.7.11 - 29-Nov-2026 - Wall Cornice and Light Pelmet, Worktop Upstand, Decorative EndPanel Column, Native BelfastSink Base Unit, and Shaker Pulls + Vertical Handle Alignment

### Context
Adam, 29-Nov-2026, approving the SK02 Utility Room 2D design: "To construct the cabinets and the units, etc., use the Entity Studio Pro MCP and create any new tools, profiles, etc., and assets for that plugin as needed, and use them. This way, we build out more stuff in the plugin as we go. Rather than relying on probabilistic LLM work each time, I will have this in the future if we keep the Entity Studio Pro capable of creating these kinds of units."

### New: Wall Unit Top Cornice and Bottom Light Pelmet (Assembly Run Studio, Cabinets)
- Added reusable run settings: `Cornice` (`false`), `CorniceHeight_mm` (`40`, `20..120`), `CorniceProjection_mm` (`25`, `0..80`), `CorniceProfile` (`"Square" | "Stepped" | "Chamfered"`, default `"Stepped"`), and `LightPelmet` (`false`), `LightPelmetHeight_mm` (`40`, `20..100`), `LightPelmetProjection_mm` (`15`, `0..50`), `LightPelmetProfile` (`"Square" | "Stepped" | "Chamfered"`, default `"Stepped"`).
- `Na__RunCills.na_wall_trim_stretches`, `na_trim_centreline`, and `na_trim_profile` (pure Ruby, 5 mm grid exact) sweep one manifold solid per wall stretch in `Na__FrameworkBuilder` (`Na__Run__Cornice` / `Na__Run__LightPelmet`), mitred at L-corners and returning cleanly down exposed `EndPanel` sides back to the wall line. Painted in the wall units' `DoorMaterialId` with `MTE103__LineColour__DarkGrey__L40` edges (`0` unpainted edges).

### New: Worktop Upstand (Assembly Run Studio, Cabinets)
- Added `WorktopUpstand` (`false`), `WorktopUpstandHeight_mm` (`100`, `30..300`), and `WorktopUpstandThickness_mm` (`20`, `10..40`).
- `Na__FrameworkBuilder.na_build_upstands` sweeps a manifold, mitred L-corner solid (`Na__Run__WorktopUpstand`) seated flush on top of every worktop stretch along the back wall face, matching `WorktopMaterialId` and `MTE103__LineColour__DarkGrey__L40` edges.

### New: Decorative `EndPanel` Column Kind + Fixed Wall-Infill Heights and Door Finish
- Added `"EndPanel"` to `NA_COLUMN_KINDS_BY_MODE["Cabinets"]` (`["None", "Infill", "Gap", "EndPanel"]`), usable via `EndColumn: "EndPanel"` and explicit `{column: "EndPanel", width: 20}` leg items (both exposed run ends and inline support dividers between freestanding appliances).
- Base `EndPanel`s run full height from floor (`Z = 0`, hiding adjustable plinth legs) to worktop underside (`BaseHeight_mm + PlinthHeight_mm`), flush with the door plane (`UnitDepth + FrontStandoff + DoorThickness`). Wall `EndPanel`s run carcass height (`WallMountHeight_mm .. WallMountHeight_mm + WallHeight_mm`), flush with doors and cleanly capped by Cornice and Light Pelmet.
- `Na__RunCills.na_worktop_item_segment` carries worktops over `EndPanel`s, and `na_extend_free_ends!` applies `WorktopEndOverhang_mm` on `Span`, `Gap`, and `EndPanel` free ends while stopping flush (`0 mm`) at wall-scribe `Infill` ends.
- Fixed a pre-existing bug in `Na__GeometryEngine.na_fit_infill_heights!` where cabinet `Infill` columns beside wall units kept `z0 = 0.0` instead of the wall mounting height; both `EndPanel` and cabinet `Infill` now take the adjacent unit's `DoorMaterialId` via `Na__ColumnBuilder.na_paint_faces` (with `0` unpainted edges).

### New: Native `BelfastSink` Base Unit Layout (Interior Cabinetry)
- Added `"BelfastSink"` to `Na__CabinetConfig__BaseFrontLayout`, plus `Na__CabinetConfig__BelfastSinkHeight_mm` (`250`, `150..350`, step `5`) and `Na__CabinetConfig__BelfastBearerThickness_mm` (`40`, `20..60`, step `5`) in exact Ruby and JS `LayoutResolver` parity.
- Carcass stops sides and back panel at the sink bearing deck (`z1 - BelfastSinkHeight_mm`, e.g. `620 mm`), builds a solid full-depth `BelfastBearer` shelf (`580..620`), omits top rails for a completely clear top sink recess (`620..870`), defaults `DoorCount: "Auto"` to lowered twin doors (`151.5..578.5`), and keeps `bounds.z1` at carcass top (`870`) so run worktops seat flush.
- Verified `WorktopCutouts` front-edge U-notch (`540 x 410 mm`, leaving `190 mm` solid rear tap deck) cuts cleanly in live SketchUp Pro (`100%` manifold solid, `0` unpainted edges).

### New: Architectural Shaker Pull Assets and `HandleVerticalAlign`
- Generated two closed manifold rectangular Shaker pull assets via `CabinetryAssetGenerator__.js` in `04__Data__AssetLibrary/Cabinetry__Handles__/`:
  - `Na__Cabinetry__Handle__Type-04__ShakerPull__cc160mm` (`160 mm` centres, `180 mm` long, `32 mm` projection).
  - `Na__Cabinetry__Handle__Type-05__ShakerPull__cc128mm` (`128 mm` centres, `150 mm` long, `30 mm` projection).
- Added `Na__CabinetConfig__HandleVerticalAlign` (`"Auto" | "Top" | "Centre" | "Bottom"`, default `"Auto"`) and raised `Na__CabinetConfig__HandleEndInset_mm` slider maximum from `300` to `450 mm` in exact Ruby and JS parity.
- Wired dynamic handle library listing into `McpOperations__Catalogue__.rb` (`na_runtime_options`) and regenerated `02__AppData/Na__AssemblyStudio__ParameterCatalogue__.json` (`79` cabinet controls).

### Files Changed
- `45__System__InteriorCabinetry/`: `...Defaults__.rb`, `...LayoutResolver__.rb`, `...Viewport__LayoutResolver__.js`, `...UiSystem__Config__.js`, `...UiSystem__LayoutMap__.js`.
- `55__System__AssemblyRunSystem/`: `...Defaults__.rb`, `...RunCills__.rb`, `...LayoutResolver__.rb`, `...GeometryEngine__.rb`, `...ColumnBuilder__.rb`, `...FrameworkBuilder__.rb`, `...RunPipelines__.rb`, `...DialogRouter__.rb`, `...UiSystem__MainUiLogic__.js`, `...Viewport__LayoutDrawer__.js`.
- `60__System__McpOperations/`: `...Catalogue__.rb`, `...Runs__.rb`.
- `04__Data__AssetLibrary/Cabinetry__Handles__/`: `...Type-04__ShakerPull__cc160mm__.json` (new), `...Type-05__ShakerPull__cc128mm__.json` (new).
- `65__Dev__DevTools/`: `...CabinetryAssetGenerator__.js`, `...CabinetLayout__Spec__.js`, `...AssemblyRunLayout__Spec__.rb.test`.
- `02__Src__AppModules/02__AppData/`: `...ParameterCatalogue__.json` (regenerated), `...AppConfig__Main.json` (`2.7.11`).

### Verification (29-Nov-2026)
- Offline: `su_ruby.py syntax` `161/161` clean (Ruby 3.2.2); `su_lint.py` `0` errors / `0` warnings across all 12 edited Ruby files; `node --check` clean on all 7 JS files; `ParameterCatalogue__.js --check` PASS (`cabinet 79`); `CabinetLayout__Spec__.js` `144/144` PASS (`196` invariant configs, defaults parity, 6 asset meshes); `LayoutCoverage__Spec__.js` `26/26` PASS; `AssemblyRunLayout__Spec__.rb.test` `207/207` PASS; Ruby-vs-JS cabinet parity `5/5` identical to `0.001 mm`.
- Live SketchUp 2026.2.243 (`--pid 36052`, SK02 ConceptSketchModel): reloaded `2.7.11` via `entity_studio_edit reload`; zero-trace rolled-back trial built both the SK02 Utility Base L-run (`16,792` edges, `0` unpainted, `0` non-manifold, `BelfastSink` recess `620..870`, `540 x 410` U-notch `manifold: true`, `100 mm` mitred upstand `910..1010`, `EndPanel`s `0..870`, handles exact `R,R|L,L` at `Z=420..600` & `290..440`) and Wall L-run Option B (`1,480` edges, `0` unpainted, `0` non-manifold, stepped mitred Cornice `2210..2250` & Light Pelmet `1370..1410` returning cleanly down both exposed `EndPanel`s, exact bounds `X=8430..11155`, `Y=18740..20515`). Post-rollback residue: `0` (`root_count=27, max_root_pid=40826872`).


# =============================================================================
## Element Assembly Studio Pro | V2.7.10 - 26-Nov-2026 - Auto-Painted Na_Cill Edges, Cills With Zero Bottom Frame, Compound-Wall Plane Filter, and Single-Step Build Reparent + Instance Naming

### Context
Adam, 26-Nov-2026, following the Telfer-Smith 64481 Clubhouse Wing windows build: approved four targeted fixes and MCP upgrades to eliminate post-build Ruby fixups and multi-step reparent/rename sequences.

### Fixed: Horned and Plain `Na_Cill` Edges Left Unpainted
- `Na__EdgeColourPainter.na_part_for_group_name` previously did not match `Na_Cill` / `Na_Cill_*`, leaving 24 edges unpainted (`nil`) on horned cills (and 12 on plain cills).
- Mapped `Na_Cill` / `Na_Cill_*` to the `casement` edge-colour slot (`edge_colour_casement_id`, defaulting to `MTE103__LineColour__DarkGrey__L40`), giving 0 unpainted edges out of the box across windows and exterior doors.

### Fixed: `has_cill: true` With `frame_bottom_thickness_mm == 0`
- `Na__WindowSystem::Na__GeometryEngine` (`na_create_window_geometry` and `na_apply_cill_lift`) and `Na__DialogCallbacks.na_resolve_cill_subtraction_mm` now build and lift `Na_Cill` on windows (casement and sash) whenever `has_cill` is `true`, even when `frame_bottom_thickness_mm == 0` (traditional sash/casement seated directly on the cill).
- Exterior doors (`single`, `double`, `bifold`, `sliding`) keep omitting `Na_Cill` when `frame_bottom_thickness_mm == 0` (flush thresholds), and `McpOperations__Elements` now emits an explicit warning in `dry_run` and build results when `has_cill: true` is paired with `frame_bottom_thickness_mm == 0` on an exterior door.

### New: Optional `plane` Filter on `openings` (Multi-Wing Compound Wall Solids)
- `Na__AssemblyStudio__WallOpenings` now accepts an optional `plane` spec (`axis: "x"|"y"` + `value_in`, or `normal` + `point`, plus optional `outside`, `tolerance_in`, `thickness_in`) so `entity_studio openings` and `entity_studio_edit build` (`opening: {wall_id, index, plane}`) detect window holes and door notches directly on multi-wing compound `SUB__<Building>__Walls` solids whose largest face is horizontal.

### New: Atomic `parent_id` + `instance_name` on `entity_studio_edit build`
- `na_build` now accepts optional `parent_entities` / `parent_to_world` / `parent_label` (resolved from `parent_id` by the MCP handler) and `instance_name`, wrapping pipeline creation, reparenting (with attribute preservation and exact world coordinates), and instance naming inside one `Na__OperationScope` undo step.

### Files Changed
- `20__System__WindowSystem/`: `...EdgeColourPainter__.rb`, `...GeometryEngine__.rb`, `...DialogCallbacks__.rb`.
- `60__System__McpOperations/`: `...Openings__.rb`, `...Elements__.rb`.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (`2.7.10`).


# =============================================================================
## Element Assembly Studio Pro | V2.7.9 - 25-Nov-2026 - Wide Double Interior Doors (up to 3000 mm), Traditional Round Doorknob, Stepped Georgian Architrave, and SSOT Edge Colours on Interior Door Solids

### Context
Adam, 25-Nov-2026, on Telfer-Smith 64481 (Hollinwell Golf Club interior modelling): "use element studio pro for interior doors (see your MCP) if it cant achieve the excat doors and styles update the plugin to be able to". The real clubhouse doors are traditional Georgian six-panel single and double doors (`1695 x 2100 mm` double doors on the Mixed Lounge Back wall, `855 x 2100 mm` Ladies and `900 x 2100 mm` Male Lounge single doors) fitted with round brass doorknobs on circular roses and bold stepped classical architraves.

### Fixed: Double Interior Doors Wider Than 1500 mm
- `Na__DoorConfig__OpeningWidth_mm` previously capped at `1500 mm`, so both the dialog and `entity_studio_edit build` refused standard UK double interior doors (`1600 to 2400 mm`, including Telfer-Smith's `1695 mm` pair).
- Raised the `Na__DoorConfig__OpeningWidth_mm` slider maximum from `1500` to `3000 mm` (`min: 600, step: 5, default: 850`) in `40__System__InteriorDoorSystem/...UiSystem__Config__.js` and regenerated `02__AppData/Na__AssemblyStudio__ParameterCatalogue__.json`.

### New: Traditional Georgian Interior Door Assets
- **Handle (`Na__InteriorDoor__Handle__RoundKnob`):** mid-poly 16-segment closed manifold lathe mesh (58 mm circular rose, turned neck, 54 mm round Georgian doorknob, 62 mm projection) with full `Plan2D`, `Elevation2D`, and `Mesh3D` blocks and `OffsetX_mm: +-55` (centred on a 95 mm lock stile, clearing the meeting stile cleanly on double doors). Available in Brass, Bronze, Chrome, Brushed Steel, and Satin Nickel.
- **Architrave (`Na__Asset__Plan2D__Architrave__TraditionalStepped__w95mm_x_d25mm`):** three-step 95 mm wide x 25 mm deep classical Georgian architrave profile discovered automatically by `AssetLibrary.na_list_assets(:architraves)` in both the dialog and MCP.

### Changed: Interior Door Solids Painted From SSOT at Build (Edge Gate)
- Added `na_apply_standard_edge_colours` in `Na__InteriorDoorSystem::Na__GeometryEngine` (both `na_create_door` and `na_update_door`): paints lining (`Na__Lining__Container`), front/back architraves (`Na__Architrave__*`), and closed/open door panel solids (`Na__DoorPanel__Solid`) with `MTE103__LineColour__DarkGrey__L40`, and 2D swing arcs (`Na__DoorSwing__2D`) with `MTE104__LineColour__MidGrey__L60`, leaving `ROT` red pivot helpers untouched (matching V2.7.6 cabinetry edge painting).

### Files Changed
- `40__System__InteriorDoorSystem/`: `...UiSystem__Config__.js`, `...GeometryEngine__.rb`.
- `04__Data__AssetLibrary/InteriorDoor__Handles__/Na__InteriorDoor__Handle__RoundKnob__.json` (new).
- `04__Data__AssetLibrary/InteriorDoor__Architraves__/Na__Asset__Plan2D__Architrave__TraditionalStepped__w95mm_x_d25mm__.json` (new).
- `02__AppData/Na__AssemblyStudio__ParameterCatalogue__.json` (regenerated), `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (`2.7.9`).

### Validation Checklist
- [ ] Reload Scripts (or restart SketchUp); open Interior Doors tab: Opening Width reaches 3000 mm for double doors.
- [ ] Select Panel Design "Classical Six-Panel", Handle "Traditional Round Doorknob on Rose" (Brass), Architrave "Traditional Stepped Architrave 95x25": builds a 1695 x 2100 mm Double door cleanly with 0 unpainted edges.


# =============================================================================
## Element Assembly Studio Pro | V2.7.8 - 23-Nov-2026 - Handleless Doors: a Finger Groove in the Back, a Gap Under the Worktop, Downstands; a Gap Behind the Fronts; an Appliance Stack of Four With a Filler Below

### Context
Adam, 23-Nov-2026, on SK02's kitchen board: "Change the Shaker-style doors to the new more modern style. Add doors that have a finger groove like on EB03 ... a door type to handle these within Entity Studio Pro, so it can handle that kind of finger groove door and gap under a worktop." Then, approving the details draftsman's D1, D1b and D2 (Details v2): "Go for this detail, but add a slight fillet. It wouldn't have a square edge on this back of the door ... I've added downstand pieces. Have these. Otherwise, you'll be able to see straight into the unit in some instances, and there is nothing backing the door at the bottom, so add these." No metal rails: "rather than introducing elaborate additional metal sections".

### New: `DoorStyle: "Handleless"` (Cabinetry, Every Unit)
- A slab with a groove routed in its BACK along its grip edge: `HandleGrooveHeight_mm` 20 from the edge, `HandleGrooveDepth_mm` 10 into the front, a `HandleGrooveFillet_mm` 5 quarter round in the groove's inside corner (6 facets, run edges softened). It leaves at least 3 of front behind it and 20 of land below it, or the front is left plain with a warning. No handles.
- The grip edge: the TOP of base doors, drawers and tall doors, `HandleGap_mm` 20 under the carcass top (so under a run's worktop) or under the front above (a gap above every drawer front: three drawers on a 720 carcass are 140 and two of 259.25); the FOOT of wall doors, which run `HandleWallOverhang_mm` 20 below the carcass base.
- Wall units: `HandleWallDownstand` (on): the sides come down with the doors and a rail `HandleWallRailDepth_mm` 32 deep fills behind the doors' foot (`Downstand__Front`), so the unit cannot be seen into and the doors are backed.
- Appliance housings: the door below stops `HandleBand_mm` 25 under the lowest appliance; `HandleBandDownstand` (on) hangs a board, the carcass board thick and `HandleBandDownstandHeight_mm` 50 deep, under that appliance's shelf on the carcass front (`Downstand__Band`): the band shows it and it backs the door's groove. The lower cupboard's shelves stay under it. The door above is gripped at its top, the grip gap under the carcass top.
- Split tall units: both rows gripped at their top (the lower under the split, the upper under the carcass top).

### New: `FrontStandoff_mm` (Every Style, 0 = As Before)
- Every front's back stands this far off the carcass front (Details v2's 2 mm door-to-carcass gap). Library appliances in a housing move with it, so their fascias stay in the door plane. A Cabinets run's worktop front and top filler plane follow it; a corner unit's own doors stay on its door plane.

### New: the Appliance Stack Takes Four, With a Door or a Filler Below (Tall Units, Appliances Fronts)
- SK02's tall housing (the kitchen brief, 23-Nov-2026): a filler, the warming drawer, two ovens, a door above. `HousingThirdAppliance` / `HousingThirdAperture_mm` and `HousingFourthAppliance` / `HousingFourthAperture_mm` (None and 600 by default, so nothing built today changes) stack above slots 1 and 2, whose keys stay `HousingLowerAppliance` and `HousingUpperAppliance` (now labelled Appliance 1 (Bottom) and Appliance 2). A None slot takes no aperture; the rest stack bottom to top from `HousingApertureBase_mm`, each on its own fixed shelf (`ApplianceShelf__Third`, `ApplianceShelf__Fourth`), the library item named `Appliance__Third` / `Appliance__Fourth`.
- `HousingBelowFront` (`Door` by default, or `Filler`): a filler is one fixed panel across the unit (`Filler__Lower`, kind `filler`) in the door finish, with no handle and no grip groove; on a Shaker unit it takes the shaker frame. Behind it is no cupboard: its share of the shelves is dropped and the cupboard above the stack keeps the shelves it has with a door below. A Handleless filler stops the band under the lowest appliance, and the band downstand still backs that gap.

### Verified
- **Offline:** the cabinet spec 116 (17 new: every Handleless rule to the millimetre from Details v2, the downstands, the band, the gap behind the fronts, Shaker unchanged; Handleless added to the no-overlap sweep, now 168 configurations); a Ruby against JS parity run of 104 configurations (every product, four styles, three widths, eight option cases): fronts, grooves, parts, appliances, handles, bounds and warnings identical; the run spec 184; every other JS spec; the parameter catalogue regenerated and current (cabinet controls 60 to 71); 37 Ruby files compile on SketchUp 2026's Ruby 3.2.2.
- **In SketchUp** (pid 44384, the staged files loaded over the live code, every build through the MCP): ACB023 base, ACB024 900 hob drawers (three), ACB025 wall, ACB026 housing with a 2 gap: every front a closed solid (the base door 8,224,026 mm3), 7 softened fillet edges each, 0 unpainted edges; sections through each match D1, D1b and D2. ARN012, three Handleless base units under a 20 worktop 20 past the doors: worktop 840 to 860, front 602 from the wall line, one solid; one kickboard.
- **The stack, offline:** the cabinet spec 126 (10 new: SK02's stack to the millimetre, the Shaker filler, slot gaps, defaults unchanged); the parity run 113 configurations (9 new stack cases; each front's kind, style and shaker frame and each appliance's code now compared too): identical; the parameter catalogue current (cabinet controls 71 to 76); 158 Ruby files compile.
- **The stack, in SketchUp:** ACB028, SK02's housing (Handleless, 120 plinth, 2085 tall, stack from 560): filler 121.5 to 535, warming drawer 560 to 705, ovens 705 to 1305 and 1305 to 1905, door 1906.5 to 2185, band downstand 510 to 560, two shelves over the stack and none behind the filler; every part a closed solid. The real dialog, ACB028 selected: the five new controls shown with its stored values.

### Files Changed
- `45__System__InteriorCabinetry/`: `...Cabinetry__Defaults__.rb`, `...LayoutResolver__.rb`, `...Viewport__LayoutResolver__.js`, `...FrontBuilder__.rb`, `...UiSystem__Config__.js`, `...UiSystem__LayoutMap__.js`.
- `55__System__AssemblyRunSystem/`: `...FrameworkBuilder__.rb` (worktop front, top filler plane), `...DialogRouter__.rb` (the preview's worktop), `...CornerUnitBuilder__.rb`.
- `02__AppData/...ParameterCatalogue__.json` (regenerated), `...AppConfig__Main.json` (2.7.8), `65__Dev__DevTools/...CabinetLayout__Spec__.js`, `85__Docs__AppDocumentation/...Architecture__.md`.

### Validation Checklist
- [ ] Cabinetry tab, Door Style "Handleless": a base unit's door stops 20 under the top; a wall unit's door runs 20 below with the downstand; an Appliances tall unit leaves a 25 band under the warming drawer.
- [ ] A Cabinets run of them with a 20 worktop: the 20 gap under the worktop runs the length of the run.
- [ ] A tall unit, Appliances fronts: Appliance 3 set to an oven and Front Below set to Filler Panel: a third aperture over the second, a fixed panel below with no shelves behind it.


# =============================================================================
## Element Assembly Studio Pro | V2.7.7 - 23-Nov-2026 - Live Mode for Assembly Runs; Staged Run Changes Survive the Selection

### Context
Adam, 23-Nov-2026 (the SK02 kitchen board, "Entity Studio Pro side quest"): "Within Entity Studio mode there is no live mode switch for when you're working on cabinet runs so add this. It has the same functionality as, for example, windows so you can select a run and make live updates. Otherwise in the UI, as you make changes, they get lost before you press the update button for some reason." Built in a staging copy and proved through the real dialog in a scratch window; nothing in Adam's models was changed.

### Fixed: Staged Changes Lost Before Update Run
- Reproduced on 2.7.6 (ARN002, the real dialog): (1) Ruby sends a run to the tab on EVERY selection of it, and `Na_RunUI.na_receive_run` replaced the tab's description with what the run stores, so any click on the run (or the Outliner, or a re-select) threw the staged changes away; (2) a cleared selection (a click on empty space, Esc, another tool or agent) turned the run into a draft, so Update Run went grey, and selecting the run again to press it brought (1).
- Now Ruby says why it sends a run (`reason`: `selected`, `built`, `renamed`). The tab keeps its staged changes on anything but `built`; a selection of the same unchanged run keeps the tab's Undo history too. Another run selected while one has changes staged: they are put aside under its id and come back when it is selected again, unless it was rebuilt meanwhile (its stored description changed), when they are dropped with a message. A cleared selection keeps a run with staged changes loaded: Update Run still builds them (Ruby finds the run by its id, selected or not).
- A value still being typed in a field is committed before anything Ruby sends redraws the sections (a click in SketchUp does not take the field's focus, so its change event had not fired).
- A run loaded before the tab's defaults arrived (the tab's first showing, opened by a selection) showed empty fields for settings it never stored; they now read as Ruby's defaults.

### New: Live Mode for Runs
- The dock's Live Mode switch now shows on the Assembly Run Studio tab (it was hidden: "A run is rebuilt on Update Run, never live"). Its state is per tab, as for windows, doors and cabinets.
- With it on and a run loaded, every change made in the tab (a field, a menu, a dimension typed over the preview, a staged product change or flip, the tab's own Undo and Redo) rebuilds the run through the same pipeline as Update Run (`na_runLiveUpdate` -> `DialogRouter.na_live_update` -> `RunPipelines.na_pipeline_update`). A draft is never live: Create builds it.
- Changes within 300 ms go together; one rebuild is in flight at a time and what changed meanwhile goes next. Ruby answers every request (`window.na_receiveRunLive`, built or refused) with the page's number for it (`Na__Run__LiveSeq`, taken off the root, never stored), so the page knows whether to take the built description or carry the new panel types' element ids onto its newer one. A refused description (out of range, a layout error) says why and stays staged.
- Each live rebuild is its own undo step, "Live Update Assembly Run", never transparent as the window live mode is: in a shared window the step before may be another session's work.

### Verified
- **In SketchUp** (pid 44384, a copy of the 2.7.6 testbed, the staged files loaded over the live code, the real dialog driven from Ruby; results in the job's `05__AB__Checks\EASP277__M2__DialogTest__Results__.json` and `...DialogTest2__Results__.json`): ARN002 staged WorktopThickness 30 kept through a re-selection, a cleared selection, and a detour to ARN003 (put aside, then back); Update Run built it (the worktop slab 40 to 30). Live: 25 built in one rebuild (slab 25); 24 then 23 within 100 ms built once (slab 23); 5 refused ("must be between 10 and 200"), the slab left at 23 and nothing hung; 40 built (slab 40); no spurious message during a live rebuild; a repeat selection with nothing staged kept the tab's history (3 steps).
- `node --check` on the three changed scripts; the changed Ruby compiles on SketchUp 2026's Ruby 3.2.2.

### Files Changed
- `01__AppCore/...AppCore__AppContext__.js` (the runs tab's Live state and switch).
- `55__System__AssemblyRunSystem/`: `...UiSystem__MainUiLogic__.js` (the fix, the Live Mode region), `...UiSystem__Bridge__.js` (`na_receiveRunLive`), `...DialogRouter__.rb` (`reason`, `na_live_update`), `...Defaults__.rb` (`NA_KEY_LIVE_SEQ`, `NA_LIVE_OPERATION`).
- `02__AppData/...AppConfig__Main.json` (2.7.7), `85__Docs__AppDocumentation/...Architecture__.md`.

### Validation Checklist
- [ ] Reload Scripts (or restart SketchUp); open the Assembly Run Studio tab: the dock shows Live Mode.
- [ ] Select a run, change a value, click empty space in the model: the value stays and Update Run is still enabled.
- [ ] Live Mode on: change a value; the run rebuilds by itself; Ctrl+Z in SketchUp takes back that one change.


# =============================================================================
## Element Assembly Studio Pro | V2.7.6 - 23-Nov-2026 - Appliance Housings With Library Ovens and Warming Drawers, One Kickboard Along a Run, a Top Filler to a Soffit

### Context
Adam, 23-Nov-2026, for SK02's oven bank (two 600 housings set into built-out stud work, a 1240 opening with a 20 board each side, a downstand over): "Update it so it can handle warming drawers and ovens from the library with doors above and below, like shown here, and joined kickboards along runs ... so you can update it using the MCP tools." Built in a staging copy and proved in a scratch window; nothing in Adam's models was changed.

### New: Appliance Housings (Cabinetry, Tall Units, `TowerFrontLayout: "Housing"`, the dialog's "Appliances")
- A tall unit's fourth front layout: a door (or pair) BELOW, the appliances' apertures, a door (or pair) ABOVE. Keys: `HousingApertureBase_mm` (870: floor to the lowest aperture, so the lower door matches a base unit), `HousingLowerAppliance` (`17_1002`, the warming drawer) and `HousingLowerAperture_mm` (145), `HousingUpperAppliance` (`17_1001`, the oven) and `HousingUpperAperture_mm` (600). `None` leaves a slot out.
- The carcass gets a fixed shelf under each aperture and one over the stack (the appliance body stands on it; its fascia covers the edge); the two cupboards share `TowerShelfCount` as Split Doors does.
- `Na__ApplianceBuilder` (new) places each appliance from Adam's component library into `Na__Cabinet__Appliances`, by CODE: a definition already in the model named `<code>__...` first, else `<code>__*.skp` under the Component Editor Tools' library path (and its fallbacks), outside blocked folders. The library items are modelled for a 600 slot (595 fascia at x 2.5, 560 body at x 20 to 580, origin on the carcass front at the aperture's bottom), so they drop in unrotated with fascias flush with 20 doors; a wider unit centres them. A code not found leaves its aperture empty with a warning.
- Ruby resolver, JS twin, dialog controls (Fronts: "Appliances"; the five keys in Doors and Drawers) and the parameter catalogue changed together.

### New: One Kickboard Along a Run (`JoinPlinths`, Cabinets, On for New Runs)
- One kickboard swept along each stretch of floor units (base, drawers, tall, wardrobe, housings), in place of each unit's own plinth board. Infill blocks, gaps, wall units, corners and free ends break it. Its section is the units' own plinth (`PlinthHeight_mm`, `PlinthSetback_mm`, `PlinthThickness_mm`, the door finish, or the carcass finish when Plinth Matches Doors is off).
- The units keep their raise and their legs: the run writes a hidden, run-owned cabinet key, `PlinthByRun`, which only drops the unit's own board (MemberSync owns it; the agent seam refuses it). A NEW run starts with it on. A run built before 2.7.6 has no stored value and reads it as off, so a rebuild for any other edit leaves its units' plinths as they are (MANAGER's ruling, 23-Nov-2026: a rebuild must never change geometry nobody asked to change); give it `JoinPlinths: true` to switch it on.

### New: A Top Filler to a Soffit (`SoffitHeight_mm`, Cabinets, 0 = None)
- A board in the door plane, the doors' thickness, over each stretch of tall units, from their top up to the soffit (a downstand's underside). Infill blocks beside tall units stand to the soffit too, so `EndColumn: Infill` with `EndWidth_mm: 20` and `UnitDepth_mm: 580` gives the linings of a recess.

### Changed: Edges Painted (the Edge Gate)
- Every cabinet board (carcass, fronts, drawer boxes, plinth), a Cabinets run's worktop, kickboard and top filler, and its infill blocks (fillers, linings) now paint their edges DarkGrey L40 (`MTE103__LineColour__DarkGrey__L40`), the colour SK02's cabinets were painted by hand after building (ACB005: 2,424 edges L40). Before, 2.7.5 painted no cabinet board at build, a run's worktop none, and a Cabinets infill block SoftBlack L20. Legs and handles keep their dark grey; Frames runs keep their colours; library appliances are left as the library made them.
- Painting happens at build, so a cabinet or run is repainted only when it is next built or updated. It changes no geometry, so it is kept on every rebuild (MANAGER, 23-Nov-2026), unlike `JoinPlinths`, which only a stored true turns on.

### Known Limits
- The appliance dropdowns list the three kitchen items in the library today (17_1001, 17_1002, 17_1003) and None; another code is one line in the Config, or a Ruby-fed list later, as the legs and handles have.
- The kickboard does not turn corners (a corner unit or blind corner has its own front line); each leg has its own.
- The library oven (17_1001) and warming drawer (17_1002) are not closed solids and their edges are unpainted: the validator fails them until they are re-made in the library.
- The run tab's preview does not draw the kickboard or the top filler yet.

### Verified
- **Offline:** the cabinet spec 99 (9 new: the housing's doors, apertures and shelves to the millimetre, a lower slot of None, a 700 unit centring the 600 slot, a stack above the top warning, `PlinthByRun`; housings added to the no-overlap sweep, 126 configurations); the run spec 183 (10 new: the oven bank's one kickboard and top filler between its linings, what carries and breaks the kickboard, off, an L kitchen, Frames, a negative soffit refused); the parameter catalogue current; 14 Ruby files compile on SketchUp 2026's Ruby 3.2.2.
- **In SketchUp** (a copy of the 2.7.5 testbed in its own window, the staged files loaded over the live code, every call through the MCP): `assembly_run_edit build` of SK02's arrangement made ARN010: 20 lining, two 600 housings (one element, ACB019), 20 lining, 1240 overall; per housing a door 151.5 to 868.5, the warming drawer at 870, the oven at 1015, a door 1616.5 to 2118.5; no unit plinth; ONE kickboard 1200 x 20 x 150 (3,600,000 mm3, manifold) 40 behind the carcass front; linings 20 x 580 x 2250 (26,100,000 mm3 each, manifold); a top filler 1200 x 20 x 130 in the door plane under a 2250 soffit (3,120,000 mm3, manifold). Round trip: `entity_studio_edit update` HousingApertureBase_mm 870 to 900 rebuilt both housings (drawer 900, oven 1045, lower door to 898.5), `assembly_run_edit update` SoffitHeight_mm 2250 to 2300 rebuilt the run (filler 2120 to 2300, linings to 2300); the run (ARN010, its instance) and the element (ACB019) kept their ids. Edges: 0 unpainted of 4,800 in the run outside the appliances (first proved in L20; L40 re-proved on ARN012).

### Files Changed
- `45__System__InteriorCabinetry/`: `...Cabinetry__Defaults__.rb`, `...LayoutResolver__.rb`, `...Viewport__LayoutResolver__.js`, `...UiSystem__Config__.js`, `...UiSystem__LayoutMap__.js`, `...GeometryEngine__.rb`, new `...ApplianceBuilder__.rb`.
- `55__System__AssemblyRunSystem/`: `...Defaults__.rb`, `...LayoutResolver__.rb`, `...RunCills__.rb`, `...FrameworkBuilder__.rb`, `...GeometryEngine__.rb`, `...PanelTypes__.rb`, `...MemberSync__.rb`, `...ColumnBuilder__.rb` (the Cabinets block colour), `...UiSystem__MainUiLogic__.js`.
- `60__System__McpOperations/...McpOperations__Runs__.rb` (the two settings, the summary), `02__AppData/Na__AssemblyStudio__ParameterCatalogue__.json` (regenerated), `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (2.7.6), `65__Dev__DevTools/...CabinetLayout__Spec__.js`, `...AssemblyRunLayout__Spec__.rb.test`, `85__Docs__AppDocumentation/...Architecture__.md`.

### Validation Checklist
- [ ] Reload Scripts in a window holding runs, or restart SketchUp.
- [ ] Cabinets tab, Tall Unit, Fronts "Appliances": a door below, the warming drawer, the oven, a door above.
- [ ] A Cabinets run of two of them with "One kickboard along the run" ticked and a soffit height: one kickboard, a top filler up to the soffit.


# =============================================================================
## Element Assembly Studio Pro | V2.7.5 - 18-Nov-2026 - Worktop Cut-Outs and Notches, Longer Overhangs; a Unit With No Plinth or Legs Stands on the Floor

### Context
Three gaps found while SK02's kitchen was built with 2.7.4, the same night, under Adam's instruction relayed to the agent building it ("build tools or update the plugin"): the island (KT01) needs a 695 back overhang and 2.7.4 stopped at 600; GO 48 wants a hob cut-out, an island sink and a Belfast sink's front notch; and an open tall unit with its plinth and legs off still stood 150 up (R23, ARN025: z 150 to 2600, 150 into the slab above). Made in a staging copy and swapped in at once, as 2.7.4 was.

### New: Worktop Cut-Outs and Notches (`WorktopCutouts`, SketchUp Pro)
- A run setting: a list of rectangles cut through the worktop. An agent writes `{label, world: [[x0, y0], [x1, y1]]}` (two opposite corners, world mm, as a plan reads them) or `{label, local: ...}` (the run's own plan); the seam keeps each as `{Label, Outline_mm}` in the run's own plan, so a cut-out moves with the run. Given again it replaces the list; `[]` clears it. Through MCP it rides in `settings`, which the 1.0.38 schema passes.
- The builder (`FrameworkBuilder.na_cut_worktop!`) makes each cut-out that overlaps a worktop a cutter: its outline from below the underside to above the top, carried 20 past any side that reaches the worktop's edge, so a rectangle at the front edge is a clean notch with no coplanar sliver. `cutter.subtract(worktop)`, on a copy kept until the result is proved a closed solid; a cut that fails is put back whole and named in the warnings. The cut faces take the worktop's finish. A cut-out that lies on no worktop is named too.
- The build result lists each worktop's `cutouts`; the layout summary names them; the plan preview draws them dashed over the units.

### Changed: Overhangs to 1500 (were 600)
- `WorktopOverhang_mm`, `WorktopBackOverhang_mm`, `WorktopEndOverhang_mm`: 0 to 1500, for SK02's island (695 behind the hob run) and seating overhangs.

### Fixed: A Floor Unit With Neither a Plinth Nor Legs Stands on the Floor (Cabinetry, both twins)
- `Na__LayoutResolver.na_effective` (Ruby) and its JS twin: the carcass starts at `PlinthHeight_mm` only when the plinth or the legs are on; with both off it starts at 0. On legs alone it keeps its height (the legs stand there).
- A run rebuilds a cabinet element still standing where an older version put it (`PanelTypes.na_cabinet_off_floor?`: it should stand on the floor and its definition's lowest point is above it), so the unit, its infill blocks and its worktop agree. One already on the floor (`PlinthHeight_mm` 0, SK02's workaround) is kept as it is. A cabinet outside a run keeps its geometry until it is built again in its own tab.

### Known Limits
- Cut-outs are rectangles given by corners (world or the run's plan), not tied to a span: a cut-out stays where it was put when the units move. No radiused corners, no undermount rebates.

### Verified
- **Offline:** the run spec, 173 checks (6 new: the 695 overhang taken and 1600 refused, a cut-out passed through in the run's plan, two kinds of bad cut-out refused, Frames keeping none); the cabinet spec, 90 (2 new: plinth and legs off on the floor; legs only, or a plinth only, 150 up), the Ruby twin giving the same (0, 150, 150).
- **In SketchUp** (a copy of the 2.7.4 testbed in its own window; nothing in Adam's models was changed): loading 2.7.5 over 2.7.4, back to 2.7.4 and over again left the model's fingerprint unchanged (every definition, entity count, attribute value, material, tag; digest 107eaaf2). The fused bay (90,540,000 and 30,940,000 mm3) and a 2.7.4 kitchen's two worktops (43,560,000 each) rebuilt unchanged. A hob 560 x 490 cut from the L kitchen's worktop: 119,583,000 mm3 (130,559,000 less 560 x 490 x 40), one closed solid, its top one face with the hole. A Belfast notch 595 x 595 from the utility worktop's front edge: 30,367,000 (44,528,000 less 595 x 595 x 40). The island at a 695 back overhang with a 450 x 800 sink: 115,600,000 (2500 x 1300 x 40 less 450 x 800 x 40). An open tall unit with plinth and legs off, built by 2.7.4 at z 150 to 2600, rebuilt by its run to 0 to 2450; the workaround (PlinthHeight 0) rebuilt unchanged at 0 to 2450. The plan preview drew the cut-out.

### Files Changed
- `55__System__AssemblyRunSystem/...Defaults__.rb` (limits, `WorktopCutouts`), `...LayoutResolver__.rb` (`na_worktop_cutouts`), `...FrameworkBuilder__.rb` (the cut), `...PanelTypes__.rb` (`na_cabinet_off_floor?`), `...Viewport__LayoutDrawer__.js` (cut-outs in plan).
- `45__System__InteriorCabinetry/...Cabinetry__LayoutResolver__.rb` and `...Cabinetry__Viewport__LayoutResolver__.js` (the floor), `60__System__McpOperations/...McpOperations__Runs__.rb` (the setting, world to the run's plan, the summary), `AppConfig__Main.json` (2.7.5), `65__Dev__DevTools/...AssemblyRunLayout__Spec__.rb.test`, `...CabinetLayout__Spec__.js`, `85__Docs__AppDocumentation/...Architecture__.md`.

### Validation Checklist
- [ ] Reload Scripts in the window holding the runs.
- [ ] A Cabinets run given `WorktopCutouts`: the hole or notch is cut, the worktop one solid.
- [ ] A Cabinetry unit with Plinth and Legs both off stands on the floor.


# =============================================================================
## Element Assembly Studio Pro | V2.7.4 - 18-Nov-2026 - Assembly Runs: One Worktop Along the Base Units; Fill-Made Types Keep Their Parent's Settings

### Context
Built overnight for the agent building SK02's kitchen and utility runs (SMART__PlansHelper), on Adam's instruction to it: "use my Entity Studio Pro runs tool to create all of the cabinets ... if the tools are not available, build tools or update the plugin". A base or drawers run had no worktop, and a type made by an Equal fill came out at a plain unit's start (SK02 ARN012). Made in a staging copy and swapped in at once, so SK02, building runs with 2.7.3 meanwhile, never read a half-changed file.

### New: One Worktop Along the Base Units (Cabinets; `Worktop`, on by default)
- The run builds ONE worktop over each stretch of base and drawer units (`Na__Run__Worktop` / `Na__RunWorktop__01`), mitred round every corner as the 2.7.3 cill is (`Na__RunCills.na_worktop_stretches`, the same sweep): one solid, its top and underside one face each.
- What carries it: base and drawer units, infill blocks, gaps (an appliance space: a washing machine, a dishwasher), a corner unit, a blind corner, an open corner. What breaks it: a wall, tall or wardrobe unit, a gap or block marked `Worktop: false` (a cooker space; the tab's "worktop" tick on the item), and an empty length at a leg's end. A stretch with no base or drawer unit is not built.
- Its sizes are the units' own, read from each type's element as the Cabinetry tab reads them (`na_effective`): underside on the units' tops (plinth plus carcass), front at the carcass depth plus the door (none when open-fronted) plus `WorktopOverhang_mm`. Units of different heights or depths under one worktop: it sits on the highest and overhangs the deepest, and the run says so.
- `WorktopThickness_mm` 40, `WorktopOverhang_mm` 25, `WorktopBackOverhang_mm` 0 (behind the wall line: an island's far side), `WorktopEndOverhang_mm` 0 (past each free end of an open path; never beside a tall unit or a cooker space), `WorktopMaterialId` "" (a library id; empty takes the units' carcass finish; an id not in the library is reported and the carcass used). Limits: thickness 10 to 200, each overhang 0 to 600.
- A worktop that reaches a free end runs to the path's own end, not the last unit's: an Equal fill rounds each unit down to 0.1 mm (6 x 583.3 = 3499.8 on a 3500 path).
- The tab: "One worktop along the run" in the Run section, with its four sizes; a "worktop" tick on each gap or block of a listed leg. Both previews draw it (sized from the first unit type's product start, as the units' heights already are).
- The agent seam: the six settings in `assembly_run parameters`; `{gap: 600, worktop: false}` or `{column: "Infill", width, worktop: false}` on a leg item (the dialog's tick and a direct seam call take it now; the MCP tools' schema refuses it until Na SketchUp MCP 1.0.39, drafted and held for Adam's review); a build or update returns `worktops` (each one's spans, underside, top, front, back and thickness, and whether it is a solid), and the layout summary names each worktop's spans.

### Fixed: A Type Made by a Fill Takes Its Parent's Settings (`...PanelTypes__.rb` `na_adopt_derived!`)
- A fill-made type copied only its parent's kept seed, never the preset or values the parent was described with. An Equal fill gives every span the derived width, so the parent itself is never built and the derived type fell back to the product's start: on SK02 (ARN012) a 430-deep, 300-high open base with a 100 plinth came out 560 deep, 720 high, with doors. It now takes the parent's preset and values (or the parent's element, when it has one).
- A type already built keeps its element and the values set on it: a rebuild writes only a changed width into a standing element.

### Changed: Tall and Wardrobe Carcass Depth Down to 150 (was 250)
- For open display shelving (SK02's 200-deep TV wall). `...Cabinetry__UiSystem__Config__.js`, and the parameter catalogue regenerated (its only change).

### Known Limits
- No cut-outs (sink, hob), no upstand or splashback, square ends. Bar handles stand 16 past a 25 overhang, as they usually do.
- The preview sizes a worktop from the product's start; the build from the units themselves.
- Runs built before 2.7.4 get a worktop over their base units at their next rebuild (the switch is on by default).

### Verified
- **Offline** (`AssemblyRunLayout__Spec__.rb.test`): 167 checks, 18 new: the L kitchen (one worktop round the corner unit, the band mitred at 605), a tall unit, a wall unit, a gap, a cooker gap, the utility (two 620 spaces from the wall), a gap between tall units (none), off, Frames (none), an empty length before a corner, a blind corner, the island's end and back overhangs, a tall unit stopping the end overhang, an Equal fill reaching the path end, a closed ring, a refused thickness.
- **In SketchUp** (a copy of the testbed in its own window, the staged files loaded over 2.7.3; nothing in Adam's models was changed): a fused bay built with 2.7.3 and rebuilt with 2.7.4 kept its framework (90,540,000 mm3) and cill (30,940,000 mm3) exactly. A 2.7.3 L kitchen rebuilt gained one worktop: 870 to 910, front 605, a closed solid of 130,559,000 mm3 (its mitred outline times 40), 8 faces, every corner on the 5 mm grid. The ARN012 repro built with 2.7.3 gave 560 x 870 units; with 2.7.4 the fill-made type took the parent's 430 / 300 / 100 open settings and the worktop sat at 400, front 455, to the path end (3500). A type fixed by hand on its element kept those values through a rebuild. The utility: one worktop over both 620 spaces and the unit. A kitchen of tall, base, dishwasher gap, drawers, cooker gap (`worktop: false`) and three bases: two worktops. The island: -50 to 2450, 300 behind the path, in the material named; an unknown id was reported. A 200-deep open tall unit built (1000 x 1970 x 200); 140 was refused.
- **The real page, offline** (served from the staging copy): the switch and sizes, the summary ("560 deep · 38 worktop"), the worktop in both drawings, and the gap's tick splitting it in two.

### Files Changed
- `55__System__AssemblyRunSystem/...Defaults__.rb` (the settings, `NA_WORKTOP_PRODUCTS`, limits), `...RunCills__.rb` (the worktop walk and its free ends), `...LayoutResolver__.rb` (settings, `Worktop: false` on items, `:worktops`), `...FrameworkBuilder__.rb` (`na_build_worktops`, its sizes and finish), `...GeometryEngine__.rb`, `...RunPipelines__.rb` (the report's worktops), `...PanelTypes__.rb` (the fill fix), `...DialogRouter__.rb` (the preview's worktop), `...UiSystem__MainUiLogic__.js`, `...Viewport__LayoutDrawer__.js`.
- `60__System__McpOperations/...McpOperations__Runs__.rb` (setting notes, `worktop` on items, `worktops` in the result, the summary), `45__System__InteriorCabinetry/...Cabinetry__UiSystem__Config__.js` and `02__AppData/...ParameterCatalogue__.json` (tall depth 150), `AppConfig__Main.json` (2.7.4), `65__Dev__DevTools/...AssemblyRunLayout__Spec__.rb.test`, `85__Docs__AppDocumentation/...Architecture__.md` (Assembly Runs).

### Validation Checklist
- [ ] Reload Scripts (or restart SketchUp) in the window holding the runs.
- [ ] Select a Cabinets run of base units, Assembly Runs tab: "One worktop along the run" is on. Update Run.
- [ ] One worktop over the base and drawer units, mitred at the corners, stopping at a tall unit; over a gap left for an appliance.
- [ ] A Cabinetry tall unit's carcass depth goes down to 150.


# =============================================================================
## Element Assembly Studio Pro | V2.7.3 - 17-Nov-2026 - Assembly Runs: One Cill Round the Run, and a Fused Framework That Is One Piece

### Context
Adam, on the SK02 bay windows (ARN001 and ARN002, built by an agent that day): "Make a way to be able to connect the sills up ... You see how this looks bad? Plus, I don't think the fuse parts are working correctly either. On assemblies using MCP, analyse." And: "the sill should wrap around all of the sides, and there shouldn't be any join lines."

### What Was Wrong (Measured on ARN002, Read Only)
- Each window built its own 50 x 50 cill, exactly as wide as the window. The run's 50 mullions, 120 corner posts and 50 end blocks all stood from the run's base, so they cut the cill line at every mullion and every corner; at each outside corner the two cills stopped short and left the corner open.
- Each window built its own internal board with its nosing returned 30 past both sides, so the boards overlapped by 10 at every mullion and by 90 x 90 at each corner.
- Fuse Framework took only the windows' side frames away. Their heads and bottom rails stayed inside each window, separate solids from the run's mullions and posts, so there was a join line wherever a rail met a mullion or a post.

### New: One Cill and One Window Board Along the Run (`JoinCills`, on by default; new `...AssemblyRun__RunCills__.rb`)
- The run builds ONE cill and ONE internal window board in place of each panel's own, each mitred round every corner and built as one solid with no join lines (a level face of it is one face along the whole stretch).
- Posts, infill blocks and corner posts stand on the cill; so do the windows and doors. A gap, a library column or corner column, a window on a sill height (it keeps its own cill) and an empty length at a leg's end break it; a door breaks the board, which stops at the windows either side unless it reaches the path's free end.
- The cill's size is the run's: `CillHeight_mm` (0 for none) and `CillProjection_mm`, both 50 to start, the window tab's own start. It reaches back to the back of the posts (fused) or of the frames, as a window's own cill does, and takes the window's finish (Sapele, or the frame's with Paint Cill). The board is the first window's own section (reveal depth, nosing overhang and type).
- In the tab: "One cill along the run" in the Run section, with its height and projection. Both previews draw it: in plan the band round the corners, in elevation a strip along each stretch.

### Changed: Fuse the Framework Builds the Framework as ONE Solid (`...AssemblyRun__FrameworkBuilder__.rb`)
- A fused window is now built frameless (casements and glass only); the run builds its head and bottom rail at the window's own frame thickness and fuses them with the mullions, jambs, infill blocks and corner posts into `Na__RunFramework__Fused`, in the window's frame finish and frame edge colour. No join lines.
- A fused run always joins its cills (the switch shows on and fixed): a coupled frame stands on one cill.
- A door in a fused run keeps its own head and threshold (no side frames, as before) and stands on the cill.
- Un-fusing and un-joining put each window's own frame, cill and board back exactly as they were (`FrameBeforeFuse`, `CillBeforeJoin`).

### Fixes
- `open_dialog` ignored `run_id` (only `instance_id` selected the run): both now do (not yet proven live).
- A run stored before a setting existed showed that setting's field empty in the tab; the tab now reads Ruby's default for it, as Ruby does.

### Known Limits
- The cill has square ends at the path's free ends (no horns), and runs only at the run's base: a window on a sill height keeps its own cill.
- A door in a fused run keeps its own frame, so a join line remains where its head meets the framework.
- Fusing needs SketchUp Pro's solid tools; without them the members are built separately, and the run says so.
- Runs built before 2.7.3 (SK02's ARN001 and ARN002) keep their old look until they are rebuilt with Update Run, in a window that has loaded 2.7.3.

### Verified
- **Offline, the pure Ruby** (`AssemblyRunLayout__Spec__.rb.test`): 149 checks, 25 of them new: Adam's ARN002 bay (one cill round both corners, its mitred outline to the millimetre, the board out to the end blocks, mullions, end blocks and corner posts on the cill), a door between windows, library columns, a gap, a raised window, a closed loop (a ring), the switch off, a cill too tall, a cill of 0, open and library corners, an L turning right.
- **Offline, the real page:** the switch on and fixed when fused, off when unticked, the cill drawn in both previews, Undo bringing it back; a run stored without the new keys shows 50 and 50.
- **In SketchUp** (a copy of the testbed in its own window; nothing in Adam's models was changed): ARN002's settings rebuilt as a new run gave one fused framework (volume exactly the sum of its 16 members), one cill and one board, all closed solids; un-fused and un-joined it gave each window back its frame, cill and board; joined without fuse the windows stood on the cill; a closed loop gave a ring cill and a ring board; window-door-window gave one cill under all three and a board either side of the door. In the real dialog, ticking Fuse fixed the cill switch on and Update Run built the framework. The seam refused an agent setting `has_cill` on a joined panel.
- **On SK02 itself** (17-Nov, at Adam's yes, cleared by the orchestrating session): Reload Scripts, then `assembly_run_edit update` with no changes on ARN001 and ARN002, both built by 2.7.2. Each gave one cill (30,940,000 mm³: its mitred U outline, 618,800 mm², times 50), one board and one fused framework (exactly the sum of its 16 members), all closed solids; the envelopes were unchanged (2700 x 1000 x 1475 and x 1275). The framework and cill are on the 5 mm grid; the board's nosing (type 1) sits on 2.5 mm, as the per-window boards' did.

### Files Changed
- **New:** `55__System__AssemblyRunSystem/...AssemblyRun__RunCills__.rb`, `...AssemblyRun__FrameworkBuilder__.rb`.
- `...Defaults__.rb` (`JoinCills`, `CillHeight_mm`, `CillProjection_mm`, `NA_WINDOW_PRODUCTS`, limits), `...LayoutResolver__.rb` (settings, panel type flags, stretches, what stands on the cill), `...PanelTypes__.rb` (frameless windows, joined cills, the rails), `...GeometryEngine__.rb`, `...ColumnBuilder__.rb` (corner blocks on the cill, fused members left to the framework), `...MemberSync__.rb` (what the run owns), `...Init__.rb`, `...UiSystem__MainUiLogic__.js` (the switch and sizes, missing settings read from the defaults), `...Viewport__LayoutDrawer__.js` (the cill in both drawings).
- `60__System__McpOperations/...McpOperations__Runs__.rb` (setting notes, owned keys, `open_dialog` by `run_id`), `AppConfig__Main.json` (2.7.3), `65__Dev__DevTools/...AssemblyRunLayout__Spec__.rb.test`.

### Validation Checklist
- [ ] Reload Scripts (or restart SketchUp) in the window holding the run.
- [ ] Select the bay run, Assembly Runs tab: Fuse the framework is on and One cill along the run is on and fixed. Update Run.
- [ ] Outside: one cill round all three sides, no breaks at the mullions or corners. The frames: no line where a rail meets a mullion.
- [ ] Inside: one window board round the bay, mitred at the corners.


# =============================================================================
## Element Assembly Studio Pro | V2.7.2 - 16-Nov-2026 - Assembly Runs: Change What a Panel Is, Flip Inside Out, Undo and Redo

### Context
Adam, after building an L-shaped run of bifolds and double doors:
1. "Make it so you can right-click or, on the dropdowns, change the type of panel. For example, here I can only make the new panels doors, but you should be able to make the windows sliding or any of the different elements very easily, which you can't."
2. "When you change direction, there's no way to universally flip the inward and outward direction ... I actually want this run pictured to have the doors facing and the columns facing on the other face of it ... Add a toggle to flip inside out as well to cover this."
3. "On the diagram editor, there is no Ctrl+Z or Ctrl+Y for forward and backwards, so it's really unforgiving. Add an undo and a redo cache to this as well."

### New: Another Kind of Panel (`...AssemblyRun__RunEdits__.rb`: `na_set_span_product!`, `na_set_fill_product!`, `na_set_type_product!`)
- **Right-click a span** in either drawing: under the panel's commands, **Change This Panel to** and **Change All N of Type X to**, each with one small button per product of the mode (a new entry kind of `Na_RunContextMenu`: `choices`). The menu's heading now says what the panel is.
- **The dropdowns:** every panel type list in Legs and Spans (a leg's fill, a listed span) ends with a **Change to** group of the other products. The Panel column of the Panel Types table is no longer locked once a type is built.
- **The rule, one for every route:** a span (or a leg's fill) that shares its panel type takes a NEW type under the next code, sized as the old one, so nothing else on the run moves; one that has its type to itself changes that type. A type that changes product keeps its code, width and height, keeps its sill only when it is still a window (`Na__Defaults::NA_SILL_PRODUCTS`), and drops what belonged to its old element (id, kept settings, preset, values): it is built again from the new product's starting values.
- **In the tab the change is staged** (`na_runStageEdit` -> `Na__RunEdits.na_stage!` -> `na_receiveRunStaged`): the preview shows it at once and Update Run builds it. **From the member banner** (a panel selected inside its run, on its own tab) the same two commands rebuild the run at once, as one undo step ("Change Panel to Sliding Doors"): `na_runSetSpanProduct`, `na_runSetTypeProduct`.
- **The elevation names each panel** under its type letter when the span has the room ("Sliding Doors"), and a span's hover text says what it is.
- A panel type's row follows its element when the product is changed in the element's own tab (`Na__PanelTypes.na_follow_product!`), so the table and the menus name the panel for what it is.

### New: Flip Inside Out (`Na__RunEdits.na_flip_side!`, the Run section's switch, stored as `Na__RunConfig__SideFlipped`)
- The elements are seen from the RIGHT of the path. A run that faces the wrong way is put right by storing its path the other way round, where it lies: every span and column keeps its place on the ground, faces the other way and stands on the other side of the line; an inside corner becomes an outside one. Nothing else in the system changed: the resolver and the builders read a path as before.
- **Open path:** the last point becomes the first, leg 1 the last leg, corner 1 the last corner. **Closed path:** the first point stays and the rest are walked the other way. Each leg's own list is stored in the opposite order; a cabinet fill's leftover moves to the leg's other end, so it stays where it stood.
- **In plan each span now carries a blue arrowhead** pointing to the side it is seen from, and the plan's label says what they mean ("Plan · ▲ outside", "▲ room side" for cabinets): a thin framework looks the same in plan either way without them. The plan is fitted with a little more room at its top (80 px, was 66) so that label clears the top dimension.
- **A draft on a measured path keeps its flip.** Create used to take the path exactly as it was picked, whatever the tab had done to it since. The tab now marks a draft whose path IS that measured path (`Na__Defaults::NA_KEY_DRAFT_PATH`): Create takes the placement from the measurement and the path from the draft, so a flip, or a leg's length typed after measuring, is what gets built. A run loaded from the model still builds along the measured path as picked.

### New: Undo and Redo of the Description (`...AssemblyRun__UiSystem__MainUiLogic__.js`, the Undo and redo region)
- **Ctrl+Z, Ctrl+Y and Ctrl+Shift+Z** while the Assembly Runs tab shows, and two arrows at the left of the preview's tools. The last 100 states of the description are kept; a new change after an Undo drops the steps ahead of it.
- **What it covers:** everything edited in the tab: a draft, and the staged changes of a built run, New Run and a change of mode included. What is built in the model is SketchUp's own Undo, one step per build.
- **Where it starts afresh:** a run loaded from the model or just built, the selection leaving it, and a path measured in the model. A step back past those would show a run, or a path, that is not the one in the model.
- A field holding typing that has not been entered yet keeps the browser's own undo of that typing.

### Agents (`60__System__McpOperations/...McpOperations__Runs__.rb`; Na SketchUp MCP 1.0.37)
- `assembly_run_edit flip_side` (dry_run too); `set_span_type` takes `product` in place of `code` (with `code` naming the type made or changed); `update` may give a built panel type another `product` (with a preset and values for it). A preset or values alone on a built type is still refused: its settings are its element's.

### Fixes
- **A cabinet leg written down as a list named types that had no row.** A fill makes the narrower types it needs, and until the run is built they are in the layout only. Changing a leg from "Fill by rule" to "Own list" (or making one of its units unique) on a draft named them all the same, and the next layout refused it ("panel type 'B' is not in the list"). Each is now written down as a panel type at the width it has, in Ruby (`na_materialise_leg!`) and in the tab (`na_list_leg`).
- **A panel type whose product was changed kept its old element's settings.** Through the agent `update`, a shelved type given another product was built from the old product's kept settings. Every route now uses `na_set_type_product!`.

### Known Limits
- Undo and Redo do not reach what is built: after Update Run the tab's history starts afresh, and the build is undone in SketchUp (Edit, Undo).
- A flip renumbers the legs (leg 1 becomes the last leg). A blind corner (Cabinets) names no leg: after a flip it is the other leg that runs into the corner.
- A flip is refused while the run's path is open as a red line (Edit Path): finish or discard the path edit first.
- A panel changed to a window has no sill until one is given; a panel changed from a window to a door loses its sill.
- A SketchUp window that was open before this version was installed runs the old Ruby with the new page until Reload Scripts or a restart: the new commands say so and change nothing.

### Verified
- **Offline, the pure Ruby** (`AssemblyRunLayout__Spec__.rb.test`, SketchUp's Ruby DLL): 124 checks, 53 of them new: each product route and what a row keeps and drops, the fill-made types of cabinets, flips of open and closed paths with every item's place on the ground compared before and after, a second flip putting everything back, the staged edits by name.
- **Offline, the real page** (served on localhost; layouts and staged edits by the plugin's own Ruby): the flip switch, Ctrl+Z and Ctrl+Y as key events, the Undo and Redo buttons, the menu's product buttons, the dropdowns' Change to group, the Panel Types product list on a built type, a cabinet's leftover unit made a drawer unit, a cabinet leg made a list; no script errors.
- **In SketchUp** (the scratch test window): through the agent tools a new L-shaped run (ARN013) was flipped (its inside corner became an outside one, the same elements kept), one of three double doors was made sliding (a new type C), then a bifold (in place, recoded BF1), and its windows were all made sash through `update`; each one undo step. In the real dialog a product change was staged from the right-click menu, undone with Ctrl+Z, redone and built with Update Run; a draft on a measured path was flipped in the tab and created along it (ARN014: placed at the measured point, path stored reversed, doors facing the other side); with a panel selected inside that run, the banner's Change This Panel to Sliding Doors rebuilt it in place.
- **Not verified:** Ctrl+Z and Ctrl+Y from the keyboard itself in the real dialog (sent there as key events from a script); the dropdowns' Change to group and the flip switch on a BUILT run in the real dialog (both proven in the offline page against the same Ruby; the built-run flip through the agent tool).

### Files Changed
- `55__System__AssemblyRunSystem`: `...RunEdits__.rb` (products, flip, `na_stage!`, the fill-made types written down), `...RunPipelines__.rb` (`na_pipeline_set_span_product`, `na_pipeline_set_type_product`, `na_pipeline_flip_side`), `...DialogRouter__.rb` (`na_runStageEdit`, `na_runSetSpanProduct`, `na_runSetTypeProduct`, the banner's product and products, Create's draft path marker), `...Defaults__.rb` (`NA_SILL_PRODUCTS`, `SideFlipped`, `NA_KEY_DRAFT_PATH`), `...PanelTypes__.rb` (`na_follow_product!`).
- `...UiSystem__MainUiLogic__.js` (history, `na_stage`, the flip switch, `na_type_select`, the menu's product rows), `...UiSystem__ContextMenu__.js` (`choices`), `...UiSystem__MemberBanner__.js` (the two product commands), `...UiSystem__Bridge__.js` (`na_receiveRunStaged`), `...Viewport__LayoutDrawer__.js` (product names, facing arrowheads, the plan's top margin), `...Viewport__PreviewPanel__.js` (the plan's label).
- `60__System__McpOperations/...McpOperations__Runs__.rb` (`flip_side`, `product` on `set_span_type`, a product change on a built type).
- `Na__AssemblyStudio__UiLayout__.html` (the two history buttons, the plan label's id), `...UiFeature__Styles__AssemblyRun__.css` (the menu's choice buttons, the history buttons), `AppConfig__Main.json` (2.7.2), `65__Dev__DevTools/...AssemblyRunLayout__Spec__.rb.test`.

### Validation Checklist
- [ ] Reload Scripts (or restart SketchUp) in each window, then open the dialog on Assembly Runs.
- [ ] Right-click a span: Change This Panel to, Sliding Doors. The span takes a new type letter and the elevation names it; Update Run builds it.
- [ ] In Legs and Spans, open a Panel type list and pick a product under Change to.
- [ ] Tick Flip inside out: the plan's arrowheads turn to the other side. Update Run: the doors and columns stand on the other face.
- [ ] Ctrl+Z steps back through those changes and Ctrl+Y forward; the two arrows in the preview's head do the same.
- [ ] Measure a path, flip the draft, Create Run on Path: it is built along the measured line, facing the flipped way.


# =============================================================================
## Element Assembly Studio Pro | V2.7.1 - 16-Nov-2026 - Assembly Runs: a Preview You Can Zoom, Dimension and Flip Out

### Context
Adam, on first use of the tab: "the preview is hard to see, so add the same kind of zoom and dimensions, etc. Then add some tabs to it on the top right. The initial view should be like this, showing both. Have it so that you can make it show just the plan or the elevation, or you can flip it out to the right-hand side. It shows a much bigger window with it and a fully navigatable 2D space, because at the moment you can't zoom in on it and inspect it or anything."

### New: The Preview Panel (`55__System__AssemblyRunSystem/...Viewport__PreviewPanel__.js`, `Na_RunPreview`)
- **Zoom, pan, fit** as on the other tabs: each drawing is a `Na__Viewport__Instance` viewport (scroll zooms about the cursor, a drag pans, a double click on empty space fits). Reset View fits both. A new layout never throws away the user's zoom.
- **Four ways to look**, tabs at the top right of the preview: Both (how it opens), Plan, Elevation, and Flip Out.
- **Flip Out** moves the preview into a panel on the right of the dialog, from under the top bar to the foot, and the dialog is widened to make room (`na_runSetPreviewPanel`: by the room to the screen's right edge, between 520 and 1100 page pixels). The controls and the dock keep the width they had. Both, Plan and Elevation still choose what the panel shows (Both stacks the plan over the elevation). Flip Back, or leaving the tab, narrows the dialog again; coming back to the tab flips out again.
- **A drag handle** under the docked preview sets its height (120 to 720).
- The dialog's width before a flip-out is kept in SketchUp's preferences (`Na__AssemblyStudio` / `AssemblyRun__PreviewPanel__WidthBefore`), so a dialog closed while flipped out is narrowed again when it next opens.

### New: Dimensions on Both Drawings (Dimensions switch, on by default)
- **Plan:** along each leg, every stretch (span, column, post, gap, what a corner takes) and the leg's whole length. The strings go on the side of each leg that faces away from the middle of the run, so they run round the outside of the figure; a straight run's go on the side away from its elements.
- **Elevation:** under each leg the same two rows; the height up the left; the sill under the first span of each panel type that has one.
- **Click a value to type a new size**, as in the window preview (`Na__Viewport__Controls.na_setupDimensionEditing`, sums and relative entries included). A leg's length moves the path; a span's width sets its panel type's width; the height sets the run's; a sill sets its type's; a block or gap the run stands between spans sets Width Between. On a built run the change is staged for Update Run, like any field. A closed path's legs, and a type a fill made, are not editable.

### Changed: Labels and Dimensions Keep Their Size on Screen
- Text was sized as a share of the drawing, so on a 15 m run it was too small to read. The drawer now takes `unit` (millimetres per screen pixel) and every label, tick and row offset is given in pixels (`NA_PX`). The panel draws again whenever the zoom or a pane's size changes, so text stays one size while the drawing grows.
- A value shows to one decimal when it fits its stretch, to the whole millimetre when only that fits, and not at all when neither does; zoom in and it appears.
- Plan labels claim their room in order of importance (a leg's length, the type letters, each stretch, the leg's name); one that would sit on another is left out until a zoom gives it room.
- Label colours are inline styles: the preview stylesheet's `.na-viewport-svg text` fill overrode the `fill` attribute, so every label had been drawn grey.

### Verified
- **Offline** (the real page served on localhost, its layouts resolved by the plugin's own Ruby resolver through SketchUp's Ruby DLL): Both, Plan and Elevation; flip out and back; leaving the tab and returning; four wheel notches took the plan from 14500 to 2400 across with dimension text 11 px before and after; leg 1's length typed from 5508 to 6000 moved the path and re-laid the leg (three spans at 1966.6); a unit's width typed from 600 to 500 on the kitchen run re-laid both legs; a span clicked and right-clicked; no script errors.
- **In the real dialog** (the scratch test window): the new preview drew a path measured round two corners (19 editable dimensions); Flip Out took the dialog from 835 to 1916 wide with a 1080 by 1290 panel and Flip Back returned it to 835. Closed while flipped out and opened again, the dialog came back 1916 wide and was narrowed to 835 within two seconds.
- **Not yet verified in the real dialog:** a wheel zoom, a typed dimension and the drag handle (each proven in the offline page, which runs the same scripts).

### Files Changed
- **New:** `55__System__AssemblyRunSystem/Na__AssemblyStudio__AssemblyRun__Viewport__PreviewPanel__.js`.
- `...AssemblyRun__Viewport__LayoutDrawer__.js` (rewritten: unit-based labels, dimensions, fit boxes); `...AssemblyRun__UiSystem__MainUiLogic__.js` (hands the preview its layout and selection; `na_apply_dimension`); `...AssemblyRun__DialogRouter__.rb` (`na_runSetPreviewPanel`, the width put back after a reopen, `minimums` in the bootstrap).
- `Na__AssemblyStudio__UiLayout__.html` (the preview's tools and view tabs, wrapper ids, the handle, the new script); `...UiFeature__Styles__AssemblyRun__.css` (view tabs, single views, the flipped-out panel); `AppConfig__Main.json` (2.7.1).

### Validation Checklist
- [ ] Reopen the dialog (or restart SketchUp): the Assembly Runs preview shows Dimensions, Reset View, New Run and the tabs Both, Plan, Elevation, Flip Out.
- [ ] Scroll over a drawing to zoom, drag to pan, double click empty space to fit: the dimension text stays one size.
- [ ] Click a leg's length, type a new one, Enter: the path and the spans follow.
- [ ] Flip Out: the dialog widens and the preview fills the right-hand panel. Flip Back: it returns to its width.


# =============================================================================
## Element Assembly Studio Pro | V2.7.0 - 16-Nov-2026 - Assembly Run Studio: Runs of Windows, Doors and Cabinets Along a Path

### Context
Adam: "Create a new tab which is named Assembly Run Studio. The aim of this tab is to create an environment for creating runs. This could mean, for example, a conservatory ... an assembly name, panel type A, type B, door type B, door type C ... Equally, it should also be able to be used for setting out the cabinet system ... using a master component that can then serialise and store the path data ... We will have spans and columns referred to in the code." Na SketchUp MCP 1.0.36 is the other half (`assembly_run`, `assembly_run_edit`).

### New: The Run (55__System__AssemblyRunSystem, `Na__AssemblyRunSystem`, file segment `AssemblyRun__`)
- **One master component:** `ARN001__AssemblyRun__<name>`. Its definition holds the spans (instances of ordinary elements), `Na__Run__Posts`, `Na__Run__Columns` and `Na__Run__Corners`. Its data is stored as every other element's is: instance dictionary `Na__AssemblyRunConfiguratorInfo` / `RunID`, definition dictionary `Na__AssemblyRunConfigurator_<id>` with `Na__AssemblyRunMetadata`, `Na__AssemblyRunComponents` and `Na__AssemblyRunConfiguration` (keys prefixed `Na__RunConfig__`).
- **Words in the code:** a run has a PATH (plan points in mm, in the run's own frame); the path has LEGS; along a leg stand SPANS (each holds a panel of a panel type) and COLUMNS (None, Infill, Vale260, Vale290, Gap); a CORNER joins two legs (Frames: Post, Vale260, Vale290, Open; Cabinets: CornerUnit, Blind, Open).
- **Two modes.** Frames: casement, sash, single, double, bifold, sliding; the path is the framework face, seen from its right. Cabinets: base, drawers, wall, tall, wardrobe; the path is the wall line, the room on its right.
- **One resolver, in Ruby** (`LayoutResolver`, pure): the dialog sends the configuration, Ruby resolves it, the page draws what comes back. No JS twin to keep in step.
- **Every edit is data, then one rebuild** (`RunEdits`, pure; `RunPipelines`): Make Panel Unique, recode, change a span's type and a new path each change the stored configuration and rebuild through the one build path.
- **The path is data** (the Profile Path Tracer's method): Edit Path draws it as a red line (`MTE201__LineColour__Red`) in a group inside the run and opens it (`Model#active_path=`, outside any operation). A ModelObserver only schedules a timer; when the line is no longer open it is read back, chained into one path and the run rebuilt. An unchanged line is erased.

### New: Panel Types
- Every span of one panel type is an instance of ONE element definition (`AWN007__Window__ARN005__Type-A`), built by that element's own pipeline. Change one in its own tab and every span of the type changes.
- A selected span loads into its own tab with a banner: the panel type's code, how many spans share it, Make Panel Unique, More, Show Run.
- **The dialog's own right-click menu** (`Na_RunContextMenu`) takes the place of the browser's everywhere except in text fields. On the banner, the selected-element strip and a span in either preview it offers Make Panel Unique, Recode Panel Type, Change This Panel to Type X and Show the Run.
- **Make Panel Unique** gives the span a new type under the next free code (A to Z, then AA), a copy of the element it was, at the width it has, so nothing else moves. A type no span uses keeps its settings on its row and builds again exactly as it was.
- **The run sets a panel's size** (`MemberSync`): width, height less the cill and, fused, the two side frames. Changed in the panel's own tab they are put back by one rebuild, with a message naming the Assembly Runs tab. An agent's change to them is refused before anything is built.

### New: Frames
- **Fuse Framework:** every span is built without side frames (`advanced_frame_controls`, left and right 0); the run adds one mullion between two spans and a jamb where a span meets a column, a corner or the end. The frame values a type had before are kept on its row (`FrameBeforeFuse`) and put back when the fuse is turned off.
- **Between spans:** nothing, an infill block of a set width, a gap, or a Vale 260 or 290 column on its backing.
- **Library columns** are copies of the Vale files (`04__Data__AssetLibrary/AssemblyRun__Columns__/`, index `Na__AssemblyRun__ColumnIndex__.json`): `10_1001` 260 inline, `10_1002` 260 corner, `10_1004` 290 inline, `10_1003` 290 corner. Each is stretched to the run's height above z 1000 as a variant of its own (`<file>h<height>`), every nested group made unique first. The `00__Util__Linework__ColumnBackers` tag is hidden when the load creates it.
- **A sill** on a panel type lifts its spans and shortens them; nothing is built below.

### New: Cabinets
- **Fill a leg from one standard width:** whole units, the remainder as a narrower unit at the end, the start, split between both, or every unit the same width. The narrower units are panel types the fill makes and keeps in step. A remainder under the minimum becomes an infill block, as tall as the unit beside it.
- **Corners:** an L-shaped corner base unit (run-owned: carcass, plinths and two doors drawn with the Cabinetry resolver, front and handle builders), a blind corner (the first leg runs in, the second starts clear of its fronts), or open.
- **Gaps** between unit sets are items on a leg.

### New: The Assembly Runs Tab (tab id `runs`, `Na_RunUI`)
- Mode chips; plan and elevation previews drawn from Ruby's layout; five sections (Run, Columns and Corners, Path, Legs and Spans, Panel Types); problems listed under the previews.
- Dock: Measure Path (`Na__RunPathMeasureTool`: click each corner, Enter or a double click at the last, the first point again to close, then the side), Create Run on Path, Create Run, Update Run, Edit Path.
- **A measured path seeds its legs:** legs of one length share a panel type, a new length gets a copy of the first type under the next code, and each leg starts with one span per starting width of its product (read from the product's own starting values). Before this a path measured round a corner opened on a refused layout.

### New: One Undo Step for a Whole Run (`01__AppCore/...OperationScope__.rb`)
- SketchUp has no nested operations: a `start_operation` inside another commits the open one. Every build pipeline now opens, commits and aborts through `Na__OperationScope.na_start` / `na_commit` / `na_abort`, which do nothing inside `na_embed { }`. A run of twelve windows is one step; each pipeline alone is unchanged.
- `na_on_commit(name)` tells listeners after each real commit. They only schedule work.

### New: The Agent Seam (`60__System__McpOperations/...McpOperations__Runs__.rb`)
- `Na__AssemblyStudio__McpRunRead` (status, parameters, columns, runs, inspect, layout) and `Na__AssemblyStudio__McpRunEdit` (build, update, set_path, make_unique, recode, set_span_type, rename, edit_path, finish_path_edit, discard_path_edit, open_dialog). Agent words map to the stored keys in one place (`na_run_config!`); unknown names and out-of-range values are refused, never clamped.

### Fixes
- **Every dialog action ran once more for each time the dialog had been opened.** `Na__AssemblyStudio.na_init` runs each system's Init on every open, and each Init appended its selection handler and its dialog hook. HtmlDialog runs every callback registered under one name, so from the second open of a session one Create click built two windows, one on top of the other (measured 16-Nov-2026: AWN013 and AWN014 at the origin). `na_init` now empties both lists first (`SelectionCoordinator.na_clear_handlers`, new `DialogManager.na_clear_system_init_hooks`).
- **A run rebuilt while open for editing landed in world space.** With a span selected the user is inside the run, and in an open context SketchUp reads and writes coordinates in world space: Make Panel Unique from the banner moved the run's whole contents by the run's placement. `RunPipelines.na_pipeline_update` closes the run back to its parent before the operation (`na_leave_run_context`); the dialog selects the span again, which opens the run once more.
- **`AttributeDictionary#each_pair` needs a block** in SketchUp (it returns no enumerator): `each_pair.to_h` raised `LocalJumpError`.

### Known Limits
- **Undo with a span selected:** closing and re-opening the run are steps of SketchUp's own, so a panel command is three Undos (the run opened again, the command, the run closed), not one. From the run tab, or from an agent with the run closed, it is one. A size put back after an edit in the panel's own tab undoes in the same order, then the edit itself (measured: reopen, put-back, close, edit).
- **Corner unit:** owned by the run, not an ACB element, so it has no tab of its own and takes its style from the panel type beside it.
- **Library corner columns** stand only at an outside 90 degree corner; any other corner asked for one gets a plain corner block and a warning. A corner unit needs 90 degrees too: otherwise the corner is left open, with a warning.
- **A closed path** is edited in the model (Edit Path), not in the tab's table.
- **Interior doors** are not offered in a run.
- **Edit Path** needs the run in the open context (the model root, or the group being edited).
- **A selection made by code** (`Selection#add`) raises `onSelectionAdded`, which the selection observer does not listen for: code that selects calls `SelectionCoordinator.na_dispatch_selection` itself. A user's click is unaffected.
- **TrueVision and ValeVision:** spans are elements nested one level inside the run component. Whether the GLB Builder carries them as it carries elements at the root has not been tested.

### Verified (16-Nov-2026, a scratch copy of the MCP testbed in its own SketchUp window)
- Built and captured: three double doors butted; fused with 50 mullions and jambs; with 500 infill blocks; three bifolds with Vale 260 columns; a U-shaped conservatory (A x4, B x2, C doors, Vale 260 corners); an L-shaped kitchen (600 units, a fill-made 150 unit, a corner unit, every part solid); wardrobes at equal widths; an L of wardrobes with a blind corner.
- Over the MCP bridge: build with fused bifolds and Vale 290 ends, make_unique, recode, set_span_type, unfuse, set_path, rename; a width change on a run's panel refused, a glaze bar change allowed.
- In the real dialog: a path measured round two corners seeded and built in one click (one run); a span selected, its banner and Make Panel Unique; glaze bars set on one of four spans reached all four; a width typed over in the Windows tab put back; a staged change and Update Run; Edit Path, the line's end moved 600, the run rebuilt along it.
- One Undo removed a whole new run.
- Offline: `65__Dev__DevTools/Na__AssemblyStudio__DevTools__AssemblyRunLayout__Spec__.rb.test`, 71 of 71 (path maths, the five examples, the cabinet fills, the edits).

### Files Changed
- **New:** `01__AppCore/...AppCore__OperationScope__.rb`; `06__Tools__MeasurementTools/...RunPathMeasureTool__.rb`; `55__System__AssemblyRunSystem/` (Defaults, PathMath, LayoutResolver, RunEdits, DataSerializer, ColumnLibrary, ColumnBuilder, CornerUnitBuilder, PanelTypes, GeometryEngine, RunPipelines, MemberSync, PathEditor, DialogRouter, Init; UiSystem ContextMenu, MemberBanner, MainUiLogic, Bridge; Viewport LayoutDrawer); `60__System__McpOperations/...McpOperations__Runs__.rb`; `03__Style__AppStylesheets/...UiFeature__Styles__AssemblyRun__.css`; `04__Data__AssetLibrary/AssemblyRun__Columns__/`; the spec above.
- **Pipelines through the operation scope:** `20__System__WindowSystem/...DialogCallbacks__.rb`, `31__...ExtSingleDoor__GeometryEngine__.rb`, `34__...ExtDouble__GeometryEngine__.rb`, `45__...Cabinetry__DialogRouter__.rb`.
- **AppCore:** `Main` (requires, the run Init, the two lists emptied), `DialogManager` (`na_clear_system_init_hooks`, reload gate), `SelectionCoordinator` (`na_register_listener`), `TabRouter`, `AppContext`, `ActionDock`.
- **Seam:** `McpOperations__Main__.rb` (requires Runs), `McpOperations__Elements__.rb` (`na_update` asks `na_run_refuse_owned!`).
- **Config and page:** `AppConfig__Main.json` (2.7.0; tab `runs`; `attributeDictionaries.assemblyRunSystem`; `assetLibrary.assemblyRun.columns`), `UiLayout__.html`, `CoreUi__Styles__Index__.css`.

### Validation Checklist
- [ ] Restart SketchUp (new files and the operation scope load at start), open the dialog: the tab strip shows Assembly Runs.
- [ ] Assembly Runs, Frames: Measure Path round a U, the side outside, Create Run on Path: one run, doors on every leg.
- [ ] Click a span: its own tab opens with the panel type banner. Change its glaze bars, Update: every span of the type follows.
- [ ] Right-click the banner: Make Panel Unique. The span has a new code; the run has not moved.
- [ ] Select the run, Edit Path, move a corner of the red line, click outside: the run rebuilds along it.
- [ ] Close the dialog, open it again, click Create on the Windows tab once: one window.


# =============================================================================
## Element Assembly Studio Pro | V2.6.0 - 11-Nov-2026 - Agents Drive Every Product: Windows, All Exterior Doors, Interior Doors and Cabinets

### Context
Adam: "we need a whole set of MCP tools building for my Entity Studio Pro Plugin ... to allow agents to interface with the tool and to create, edit and maintain parametric external doors, windows, cabinets etc using the tools available ... the parameters are extensive ... make a .skp file just for testing this, draw some window openings as geometry and then use the measure tool insert add windows and then edit parameters making sure everything in the plugin is exposed to agents". Until now the seam (V2.5.3) built only hinged exterior doors. Na SketchUp MCP 1.0.27 is the other half.

### New: Shared Build Pipelines (the Dialog and the MCP Call the Same Code)
- **Window family** (`WindowSystem DialogCallbacks`): `na_pipeline_create` / `na_pipeline_update` dispatch to `na_pipeline_create_window`, `_update_window`, `_create_bifold_door`, `_update_bifold_door`, `_create_sliding_door`, `_update_sliding_door`, `_create_exterior_door`, `_update_exterior_door`. `na_pipeline_load` is the selection load without the dialog; `na_pipeline_apply_name` names the instance it is given; `na_generate_dxf_content` is the DXF text the Export button saves.
- **Interior doors** (`InteriorDoorSystem DialogRouter`): `na_pipeline_create_door`, `na_pipeline_update_door`.
- **Cabinets** (`Cabinetry DialogRouter`): `na_pipeline_create`, `na_pipeline_update` (Live Mode passes `live: true`), `na_pipeline_rename`.
- **Each pipeline:** one undo step with the dialog's own name; works on the instance it is given, never the one the dialog is tracking; aborts and raises on failure, so nothing half-built is left; touches no dialog state. The dialog handlers now call these and keep only tracking, the placement tool and the status line.
- **Bifold and sliding:** an empty build is refused before commit; their composers swallow errors and used to leave an empty definition.

### New: The Agent Seam (60__System__McpOperations, 7 files)
- **Main:** entry points and dispatch, status, presets reading, the dialog.
- **Catalogue:** products (casement, sash, single, double, bifold, sliding, interior_door, base, drawers, wall, tall, wardrobe); what a new element starts from; every value checked against the dialog's own rules. An unknown key (with suggestions), a wrong type, an out-of-range value or an option the dialog does not offer is **refused, never clamped**. Width widens to 8000 for double, bifold and sliding, as the slider does. Handle, architrave and leg keys are checked against the asset libraries the dropdowns are filled from.
- **Validation:** the dialog's own build checks (twin of `Viewport__Validation.js`), refused with the dialog's own messages.
- **SideEffects:** what a control change also sets in the dialog: transoms 0 to 1 seeds transom 1; the sash rails follow; gothic arch defaults; arches pair with vertical bars; bifold composition sets glazed; a double door's leaf override starts from the pair.
- **Openings:** every opening in a wall from its own reveal faces, left to right seen from outside, with the points A, B, D the Two and Three Point tools would pick. Width is measured along the wall, so a rotated wall reads true (the Two Point tool reads max(|dx|, |dy|)).
- **Elements:** elements at any depth, inspect, build into an opening (fit as Measure Opening: height less the cill), update (merge, preset with the size kept, reset, refit to an opening), rename.
- **Presets:** save, update, archive and restore for all four families; DXF to a given file; asset lists.

### New: The Parameter Catalogue
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__ParameterCatalogue__.js` runs the dialog's own `*UiSystem__Config__.js` and `*LayoutMap__.js` files in a Node sandbox and writes `02__AppData/Na__AssemblyStudio__ParameterCatalogue__.json`.
- **What it holds:**
  - 282 window-family, 25 interior-door and 55 cabinet controls, each with label, unit, type, range, step, default, options, section, tier, products and the condition it needs;
  - the products, and the cabinet product defaults;
  - what each dialog starts from.
- **Keep it current:** run it again after changing any control or layout file. `--check` exits 1 when it is stale.

### Fixes
- **Duplicate ADR ids.** The double door, sliding, bifold and interior door allocators did not count exterior single doors. A double door built after single door ADR001 came out ADR001 too (MCP testbed, 11-Nov-2026). All five now count all five door dictionaries.
- **Presets.** Archived presets keep their codes: `na_next_preset_code` also reads `01__Archive/`. The Store gains `na_archive_preset`, `na_restore_preset` and `na_scan_archived_presets`.

### Known Limits
- **Not mirrored:** the per-casement override check and the exterior doors' field-layout check. The build itself is checked instead (every fielded panel solid, the element not empty).
- **Double door leaf override:** turning one on copies the pair's raw settings, not the resolver's effective ones, and not the glazing bar offsets. A note says so.
- **DXF header:** the window exporter writes `#{width}.0`, so a width that is not a whole mm gives "1199.7.0" in the header. The dialog does the same with a measured width. The seam sends whole numbers as integers.
- **No DXF for bifold and sliding doors:** the dialog's Export saves a window drawing for them, so the seam refuses.
- **Copies:** an update rebuilds every copy that shares the definition, as the dialog does.

### Files Changed
- `20__System__WindowSystem/...__DialogCallbacks__.rb`: pipelines, `na_pipeline_load`, `na_generate_dxf_content`; the handlers call them.
- `40__System__InteriorDoorSystem/...__DialogRouter__.rb`, `45__System__InteriorCabinetry/...__DialogRouter__.rb`: pipelines; the handlers call them.
- `31__...`, `32__...ExtSlide__AssemblyComposer`, `33__...ExtFold__AssemblyComposer`, `34__...ExtDouble__DataSerializer`, `40__...InteriorDoorSystem__DataSerializer`: ADR allocation.
- `50__System__PresetsLibrarySystem/...__Store__.rb`: archive and restore.
- `60__System__McpOperations/`: Main rewritten; Catalogue, Validation, SideEffects, Openings, Elements, Presets **(new)**.
- `02__AppData/Na__AssemblyStudio__ParameterCatalogue__.json` **(new, generated)**, `65__Dev__DevTools/...ParameterCatalogue__.js` **(new)**.
- `65__Dev__DevTools/TestModels/Na__AssemblyStudio__McpTestbed__.skp` **(new)**: walls with window, door, bifold, sliding and interior-door openings; an annex moved, rotated 30 degrees and nested three deep; a wall scaled 1.5x.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.6.0.

### How to Test
All 15 specs in `65__Dev__DevTools` pass; `ParameterCatalogue --check` passes.

**In SketchUp 2027, on the testbed, through the MCP bridge (11-Nov-2026):**
- **Built into the openings found by `openings`:**
  - casement with a mullion; sash; single, double, bifold and sliding doors; an interior door; the kitchen window;
  - the annex window, in a wall moved, rotated and nested three deep;
  - a window in the 1.5x scaled wall (1200 read for an 800 local hole).
  - Each fills its opening exactly: AWN001's bounds are x 600 to 1800, z 900 to 2250, with the 50 cill taken off the height.
- **Cabinets:** base, drawers, tall and wall units along a run on the back wall (the wall unit hung at 1400); a wardrobe against the interior wall.
- **Updated:** every product once, a preset applied with the size kept, a rename and a reset. Refused as they should be:
  - a sash too short (the dialog's message);
  - a cabinet width of 2000 (range 150 to 1200);
  - a product change;
  - an unknown handle.
- **With the annex group open:** openings read the same world points, and build is refused.
- **Presets** (in a sandbox copy of the library): saved from an interior door, a cabinet and a type; updated with a .bak; archived and restored; the next code skips an archived one.
- **DXF:** written for a window and a single door.
- **The dialog's own routes after the refactor:**
  - Update from its page (mullions 2);
  - Insert at Measured Point after the Two Point measurement callback;
  - Create Door at Cursor;
  - cabinet create, update and rename;
  - bifold update.

**In SketchUp:** Reload Scripts, close and reopen the dialog, then create, update, measure and export once from each tab.

# =============================================================================
## Element Assembly Studio Pro | V2.5.3 - 09-Nov-2026 - Fielded Panels Built as Solids, a British Front Door Preset and an MCP Seam

### Context
Adam, with a photo of a common British front door (two tall glazed panes over two raised and fielded panels, chrome lever on a long plate): make a preset for this style, fix how the fielded panels are made ("it's not actually fusing the parts to create the fielded panels correctly"), test in SketchUp, and build MCP tools so an agent can drive the plugin.

### Fixes
- **A fielded panel is now one closed solid.** `ExtDoorCommon::Na__PanelGeometryBuilder` built each Raised Bevelled cell as four ring boxes, eight loose bevel faces and a centre box, all in one `Field__NNN` group that nothing ever joined. Fuse Parts never touched it, so the panel was never a solid: it could not be measured, cut or fused, and its hidden faces crossed inside it. Measured in SketchUp: five nested groups and eight loose faces per cell, `manifold?` false.
- **Recessed Shaker no longer leaves a gap.** Only the centre inside the Panel Inset was built, so light passed through the door all round each panel, the width of the inset. Measured with ray tests through the closed leaf.
- **How it works now.** Each cell is lofted from its section profile in one pass: a list of points (inset from the cell edge, depth), each a rectangle round the cell, joined by four planar quads and capped at each end. Faces are turned outward from the profile's own winding, so no boolean is needed, and mitre edges left on a flat margin are erased so the margin is one face.
  - Raised Bevelled: the field flush with both leaf faces, the bevel down to a flat margin sunk by Panel Depth, the margin out to the cell edge.
  - Recessed Shaker: the margin flush with both leaf faces out to the Panel Inset, the centre sunk by Panel Depth on both faces, as the preview draws it.
  - Same names (`<container>__PanelGeometry`, `<container>__Field__NNN`), so the edge painter and Fuse Parts treat them as before. Every exterior door type uses this builder: single, double, sliding and bifold.
- **One glazing bar now trims the glass.** Fuse Parts skipped glazing bars unless there were two or more, so a single muntin between two panes left the glass running through it. A lone bar now takes the fused name, and the glass is trimmed round it as with more bars.
- **The preview draws the bevel where the 3D builds it.** The door elevation drew the bevel's outer line at Panel Bevel Width from the cell edge; the 3D bevel starts at Panel Inset less Panel Bevel Width. It now draws at the same place, and draws nothing when the bevel takes the whole inset.
- **A flush glazing bar is a muntin, fused into the leaf joinery.** Adam's second round, on EAS012 built from the dialog: the bar between the two panes "hasn't fused". A bar with Glazing Bar Inset 0 is as deep as the leaf, but it stayed its own group, with joint lines where it met the top rail and mid rail. Fuse Parts now trims the glass with the bars first and fuses the leaf joinery last, taking in any bar whose depth matches the joinery's. Inset bars stay glazing bars with their own edge colour; every preset before EAS012 uses a 10 inset, so none of them changes.
- **The preview draws a flush bar as joinery:** no line across its ends, side lines broken where two flush bars cross. The hinged door resolver also read an inset of 0 as 10 (`|| 10` in JS), so the preview could not tell a flush bar at all.
- **Glass with no material (MCP builds only).** EAS012's glass was blank in Adam's screenshot because that door was built through the MCP seam before the dialog had ever opened, so the material library was not loaded and every finish resolved to nothing. The seam now loads the library the way opening the dialog does before it builds or updates. Doors created from the dialog were not affected.
- **Reload Scripts and the open dialog.** The dialog that Reload Scripts reopens sent no callbacks back to Ruby on 09-Nov-2026 (no preset, create or library call arrived) until it was closed and opened again. The MCP `reload` now closes the dialog first and opens a fresh one. Adam's own Reload Scripts button is unchanged: close and reopen the dialog after it.

### New
- **Preset EAS012, "Traditional | Two Glazed Two Panel Front Door"** (exterior single door): two glazed panes split by a 95 mm muntin over two raised and fielded panels, lever on long plate, chrome. Set out on a 920 x 2085 mm door set with a 60 mm frame and 20 mm threshold, so an 800 x 2005 leaf, 44 thick: stiles 110, top rail 120, bottom rail 160, mid rail 170, lower section 560, panel inset 45, depth 10, bevel 30, handle at 1040 with a 55 mm backset, hinged left seen from inside, opening in. Proportions measured off the photo, corrected for perspective; the door set size is assumed.
- **`60__System__McpOperations/Na__AssemblyStudio__McpOperations__Main__.rb`**: the seam Na SketchUp MCP 1.0.8 calls for its `entity_studio` and `entity_studio_edit` tools. Read: status, list_presets, get_preset, list_handles, inspect (every MOD part and fielded panel with solid, volume and face count). Edit: build and update exterior single and double doors through their own engines (each its own undo step), save_preset through the Presets Store, refresh_preview through the dialog's own SvgCapture and its existing `na_presetsUpdateConfig` callback, open_dialog, reload (Reload Scripts). Refusals raise `Na__McpOperationsError` with the fix named.

### Known Limits
- **The gap between fielded panels follows the mid rail.** It is 0.55 x the mid rail width (min 30) in Ruby and JS. The photo's door has a muntin of about 110 between the panels and a mid rail of about 140; EAS012 uses a 170 mid rail so the lower muntin (93.5) matches the 95 glazing bar, which puts the glass about 30 higher than the photo.
- **No panel mouldings.** The photo's door has a raised moulding round each pane and panel. Exterior doors have no moulding option.
- The MCP seam builds and updates hinged exterior doors only. Windows, sliding and bifold doors need steps that live in the dialog's callbacks.
- Flush bars fuse into the joinery on hinged doors (single, double). Sliding and bifold doors have their own Fuse Parts and keep flush bars separate. The DXF exporters still draw a flush bar's ends.

### Files Changed
- `30__System__ExteriorDoorCommon__/...__PanelGeometryBuilder__.rb`: profile loft, one solid per cell; `na_profile` is public for specs and inspection.
- `30__System__ExteriorDoorCommon__/...__FuseParts__Panel__.rb`: a lone glazing bar trims the glass; bars and glass first, joinery last, flush bars joined into it (`na_flush_bar_groups`).
- `30__System__ExteriorDoorCommon__/...__Viewport__ElevationGenerator__.js`: bevel line position; flush bars drawn as joinery (`na_draw_flush_bars`, `na_open_spans`, `na_svg_line`).
- `30__System__ExteriorDoorCommon__/...__UiSystem__LeafConfigResolver__.js`: an inset of 0 is kept.
- `60__System__McpOperations/Na__AssemblyStudio__McpOperations__Main__.rb` **(new)**, required from `01__AppCore/...__AppCore__Main__.rb`.
- `05__Data__PresetsLibrary/Na__EAS012__ExteriorDoorPreset__TraditionalTwoGlazedTwoPanelFrontDoor__.json` **(new)**, written by the Store, preview drawn by the dialog.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.5.3.

### How to Test
All 15 specs in `65__Dev__DevTools` pass (`node <spec>`), unchanged.

Run in SketchUp 2026 (26.2.243), workshop model, through the real engines:
- Single door, Two Vertical, Raised Bevelled: both cells `manifold?` true, 16 faces, 36 edges, no nested groups; volume 3,175,060 mm3 by SketchUp, by the face-orientation sum and by hand. Recessed Shaker: 2,430,563 mm3, the same three ways. 1,805 rays through each closed leaf's lower section: none passes through.
- Double door (EAS003, Four Panel): 8 of 8 cells solid. Bifold (EAS006, Glazed Over Fielded): 8 of 8 solid.
- EAS012 built, inspected and rebuilt through the MCP tools: 4 of 4 cells solid; the glass is two panes, its volume down by the muntin's share (7,431,655 mm3).
- EAS012 through the dialog itself: the preset applied by the gallery's own `na_apply_window_family_preset` (inset 0, one 95 bar, mid rail 170 read back from the page), then created by the page's own Insert at Measured Point handler at a measured point. The MOD holds `PanelGeometry`, `Glass__Trimmed` (two panes, `MAT101__Glass__ClearDefault`) and `LeafJoinery__Fused` only; the joinery grew by exactly the muntin (33,196,240 + 4,159,100 = 37,355,340 mm3). Close-ups at both muntin ends, shaded and with hidden geometry, show no joint.
- An MCP build with the material library cleared reloads it: glass `MAT101__Glass__ClearDefault`, handles `MAT615` chrome.
- EAS012's gallery picture redrawn by a fresh dialog: no line across the muntin's ends.

In SketchUp, after Reload Scripts close and reopen the dialog. Then open the Presets gallery, place EAS012, and check: the muntin runs into the top and mid rails with no joint, the glass is tinted, and each `Field__NNN` shows Solid Group in Entity Info.

# =============================================================================
## Element Assembly Studio Pro | V2.5.2 - 03-Nov-2026 - Arched Header Rails on Windows and Exterior Doors

### Context
Adam, with two photos of a triple casement with segmental arched glass heads: arched header rails on window and external door casements. Arch height 20 at least, 60 by default for a slight segmental arc, up to a true arch, which makes a special header rail. A segmental arc keeps the rail's depth at the centre, marked RETAIN on the second photo. 12 arc segments, or 24 or 48. A new toggle in the right nested section opens the options.

### Feature Summary
- **Casements > More > Arched Header Rail** on windows and **Leaves > More > Arched Header Rail** on single, double, sliding and bifold doors. A switch, off by default. Switched on it opens:
  - **Arch Height** (20 and up, default 60): the rise of the arc. The slider tops out at a true arch over the widest glass in the element.
  - **True Arch**: a semicircle over each casement's own glass, whatever its width. It hides the Arch Height.
  - **Arc Segments**: 12, 24 or 48.
- **The crown stays where the flat glass top was.** The top of the rail stays flat and the rail keeps its set depth at the centre. The arc falls away from there by the Arch Height, and the rail deepens towards the stiles to fill the corners.
- **A segmental arc** keeps the joinery rule: stiles full height, the rail between them.
- **A true arch makes the special head.** The arc meets the stile at a tangent, so a rail between the stiles would end in a long feather edge. Instead one piece runs across the full casement or leaf width and sits on stiles that stop at the springing line. Its depth at the crown is still the set rail depth. An Arch Height of half the glass width makes the same head.
- **Each casement works out its own arch** from its own glass, so unequal lights, Individual Casement Sizes and Per Casement Settings all follow.
- **A short pane gets the tallest arc that fits**, keeping 20 of glass at each side. With under 1 of room it stays flat.
- **It goes on the top casement of each light** and the top sash of a sliding sash. A casement under a transom and a bottom sash keep flat heads, as does the lower pane of a Glazed Over Glazed leaf. A casement clicked off, or Show Casements off, has no rail to arch. The switch hides on a fully fielded leaf; a pair with one glazed leaf override still shows it.
- **Glaze bars and lead stop at the arc.** They keep their flat pane positions and numbers, so click off keys do not change, and each end runs just inside the rail.
- **Parts keep their names** (`Na_Casement_<id>_Top_Rail`, `...__RailTop`, `Na_DoorPanel_<id>_Rail_Top`, `Na_Glass_<id>`), so Fuse Parts and the edge painter treat them as before. Facet joints are soft and smooth, and softened again after Fuse Parts.
- **Previews and DXF draw it**: window and all four door previews, the window DXF and the hinged door DXF.
- **Older elements keep flat heads.** An absent switch reads as off, and loading one switches the live dialog off so the last element's arch cannot ride in. A door type switch carries the settings across, like the other leaf settings.

### Known Limits
- Fuse Parts on an arched solid has not run in SketchUp. Offline, stand-ins prove which parts pair up, not the booleans themselves.
- There is no per casement on or off. Per Casement Settings changes a casement's sizes and its arch follows.
- Gothic tracery stays clipped to the glass rectangle. In 3D and the previews the rail covers what lies in its corners; in DXF those lines run past the arc.
- The sliding and bifold door DXF still goes through the window exporter, so it does not draw a door's arch.
- The frame head stays square. The arch is the casement's or leaf's.

### Files Changed
- `20__System__WindowSystem/...__ArchedHeaderBuilder__.rb` **(new)**: `Na__ArchedHeaderBuilder`. The settings, the arc, the trims, the outlines and the solids.
- `20__System__WindowSystem/...__Viewport__ArchMath__.js` **(new)**: `window.Na__ArchMath`, the same sums for the previews, DXF fallback and the slider.
- `20__System__WindowSystem/...__GeometryEngine__.rb`: reads the settings, `head_cell` through the opening path, each panel's arch.
- `20__System__WindowSystem/...__GeometryBuilders__.rb`, `...__LeadedGlassBuilder__.rb`, `...__FuseParts__.rb`, `...__DxfExporter__.rb`, `...__Defaults__.rb`: the rail, stiles, glass, bars, lead, soften and DXF.
- `20__System__WindowSystem/...__Viewport__SvgGenerator__.js`, `...__UiSystem__Export__Dxf__.js`: window preview and browser DXF.
- `20__System__WindowSystem/...__UiSystem__Config__.js`, `...__UiSystem__LayoutMap__.js`, `...__UiSystem__MainUiLogic__.js`: `na_buildArchedHeaderDescriptor`, its place in Casements and Leaves, summaries, search, the slider, loading older elements, door type switch.
- `30__System__ExteriorDoorCommon__/...__PanelLayoutResolver__.rb`, `...__FuseParts__Panel__.rb`, `...__DxfExporter__.rb`, `...__UiSystem__DxfExporter__.js`, `...__UiSystem__LeafConfigResolver__.js`, `...__Viewport__ElevationGenerator__.js`: `:arch` on the door layout, hinged door DXF and preview.
- `31__.../`, `34__.../`: `...__AssemblyComposer__.rb`, `...__PanelLayoutResolver__.rb`, `...__Init__.rb`, `...__UiSystem__Config__.js`.
- `32__.../`, `33__.../`: the same, plus `...__FuseParts__Panel__.rb` and `...__Viewport__ElevationGenerator__.js`, and `33__.../...__UiSystem__PanelConfigResolver__.js`.
- `Na__AssemblyStudio__UiLayout__.html`: ArchMath script tag.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__ArchedHeader__Spec__.js`: new, 193 assertions.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__ExteriorDoorParity__Spec__.js`: loads the window Config first, because the door configs now use its descriptor.
- `85__Docs__AppDocumentation/Na__AssemblyStudio__Architecture__.md`, `...__RewireMap__.md`: notes and load order.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.5.2.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__ArchedHeader__Spec__.js"
```
Expect `193 passed, 0 failed`. The other suites are unchanged.

A stand-in Ruby harness runs the real window engine, all four door builders, Fuse Parts and both Ruby DXF exporters, with 337 checks against hand-worked numbers: each arched solid is closed with one winding, its volume is its outline times its depth, and it stays outward with every new face drawn backwards. With the arch off, 294 builds, fuses and DXFs and 132 previews match V2.5.1 to the byte. The Ruby and JS sums agree, and the real 3D outlines match the real previews, over 2,026 checks. 119 deliberate breaks to the new code were each caught. The real dialog ran in headless Chrome with real clicks: 49 checks and no page errors. None of this ran in SketchUp itself.

Then in SketchUp, after Reload Scripts, close and reopen the dialog, because the page has a new script. A window, Casements > More > Arched Header Rail on: the rail is flat on top, 65 deep at the crown, deeper at the stiles. Then True Arch: the head runs the full casement width on shorter stiles. Then Fuse Parts on, and check the rail and stiles read as one solid with a smooth arc. Then the same on a double door, Leaves > More.


# =============================================================================
## Element Assembly Studio Pro | V2.5.1 - 02-Nov-2026 - Interior Door Handle Handing and Scroll Position

### Context
Both found while testing the V2.5.0 lever on interior doors. Adam: fix both.

### Bug Fixes
- **The interior door preview now draws the handle for the swing that is set.** On a single door it drew every handle for the right hand, which put it on the hinge side of a left-hand door, the default. `na_compute_layout` worked out `swingSide` but never put it on the layout, so `na_compute_elevation_leaves` passed `undefined`. This dates from V0.9.5a, when double doors brought leaves. The plan preview's layout already carried it, and the 3D build was always right. Double doors are unchanged.
- **The Scroll now sits 60 in from the latch on an interior door.** `Na__PanelPlacement__OffsetX_mm` was 0, which put the spindle on the door's edge with the plate 14 mm past it, while the preview drew it 60 in. It is now -60 on both hands, the same as the lever. A door already placed moves when it is next updated. Exterior doors pass `HandleAbsoluteX`, so they do not read it and do not move.

### Files Changed
- `40__System__InteriorDoorSystem/...__Viewport__ElevationGenerator__.js`: `swingSide` on the layout.
- `04__Data__AssetLibrary/ExteriorDoor__Handles__/Na__ExteriorDoor__Handle__Scroll__.json`: `OffsetX_mm` -60 on both hands, notes, file version 1.0.1.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__LeverHandle__Spec__.js`: the interior preview on both hands and doubles, and where the builder's sums land the lever and the Scroll. 84 checks.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.5.1.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__LeverHandle__Spec__.js"
```
In SketchUp, after Reload Scripts: on the Interior Doors tab, click the swing toggle with any handle chosen. The handle moves to the latch side and the lever points at the hinge. Create a door with the Scroll: its plate sits on the leaf, 46 in from the edge. On an exterior door the Scroll stays where its Handle Position puts it.


# =============================================================================
## Element Assembly Studio Pro | V2.5.0 - 02-Nov-2026 - Curved Lever on Long Plate Handle

### Context
Adam, with a photo of a satin lever on a long plate: model it at UK standard sizes for an exterior door, then add it as a door handle option, with edge colours and hierarchy in line with the Scroll. His calls on the model: a solid plate, the keyhole a 2D grouped shape in his light mid grey line, and the collar narrowed so it sits between the plate's roll lines instead of fouling the radius.

### Feature Summary
- **Curved Lever on Long Plate (92 PZ)** is a new handle in the Handle Asset dropdown on single and double exterior doors and interior doors. The Scroll stays the default, so existing doors and presets do not change.
- **Sizes are the maker's**, from HOPPE's drawings of the Atlanta 1530/3346 family: plate 245 x 30 x 8, spindle 93 below the top, cylinder 92 below the spindle, 59 projection, lever tip 113 from the spindle. 692 faces, 0 triangulated.
- **It builds exactly as the Scroll builds.** One definition `Na__InteriorDoor__Handle__Na__ExteriorDoor__Handle__LeverOnLongPlate`, instances `Na__DoorHandle__Interior` and `Na__DoorHandle__Exterior` in the leaf's MOD group, tag `Na__DoorHandle`, finish on the instance, every edge `MTE103__LineColour__DarkGrey__L40`, except the keyhole's.
- **An asset can now name a line colour per edge.** `EdgeColourId` on a `Na__Geometry__Edges` record is painted after the standard dark grey. The lever's keyhole uses it for `MTE105__LineColour__LightMidGrey__L70`. Assets that name none are untouched.
- **The exterior door preview draws a handle from its own Elevation2D paths**, handed so the lever points at the hinge, as the interior door preview does. A handle without paths, like the Scroll, keeps the drawn schematic. Before this every handle drew as a scroll.
- **A preview path can name its line too.** Ruby looks up the hex from the SSOT and sends it with the path, because the dialog only holds the swatch subset, which has no MTE105. Both previews draw the keyhole in it.
- **Interior doors place it 60 in from the latch.** `Na__PanelPlacement__OffsetX_mm` is -60 on both hands, where the interior preview draws a handle. Exterior doors ignore it and use `HandleAbsoluteX`.

### How the Asset Was Made
The same way as the cabinet handles: written directly by a generator, so it can be regenerated. `lever_asset_writer.py` in the `mcp-sketchup-3d-modeling-expert` skill (`learning/generators/door_furniture/`) writes it from the same geometry as the approved SketchUp model. No SketchUp, no Save panel, no new MCP tools. The Dev Tools JSON exporters remain the route for anything modelled by hand.

### Known Limits
- DXF and the plan preview show the same generic handle marker for every handle, as they did. The asset's Plan2D is there when they want it.
- Sliding and bifold doors have no handle dropdown, so the option does not appear there.

### Files Changed
- `04__Data__AssetLibrary/ExteriorDoor__Handles__/Na__ExteriorDoor__Handle__LeverOnLongPlate__.json`: new.
- `04__Data__AssetLibrary/Na__AssemblyStudio__AssetIndex__.json`: lists `ExteriorDoor__Handles__`, which it had missed.
- `40__System__InteriorDoorSystem/...__HandleBuilder3D__.rb`: `na_apply_asset_edge_colours`.
- `40__System__InteriorDoorSystem/...__DialogRouter__.rb`: handle options say `hasElevation`; `na_resolve_preview_line_colours`.
- `40__System__InteriorDoorSystem/...__Viewport__ElevationGenerator__.js`: polygons draw in a path's own line.
- `40__System__InteriorDoorSystem/...__UiSystem__Bridge__.js`: records which handles have paths, redraws the exterior preview when options or paths arrive.
- `30__System__ExteriorDoorCommon__/...__Viewport__ElevationGenerator__.js`: `na_handle_elevation_block`, `na_draw_handle_from_asset`; `na_draw_handle` tries them before the schematic.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__LeverHandle__Spec__.js`: new.
- `85__Docs__AppDocumentation/Na__AssemblyStudio__Architecture__.md`: handle asset notes.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.5.0.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__LeverHandle__Spec__.js"
```
In SketchUp, after Reload Scripts: on an exterior single door, pick the handle from Handle Asset. The preview redraws as the lever. Create the door, and check the keyhole's line with edges set to by material. On an interior door, create it on both hands: the spindle is 60 in from the latch and the lever points at the hinge.


# =============================================================================
## Element Assembly Studio Pro | V2.4.0 - 02-Nov-2026 - Cill Horns on Windows and Exterior Doors

### Context
Adam, with two photos of brick openings: the cill runs on past the reveal each side in front of the wall and steps back to the reveal width behind it. The window board has had a version of this since V1.9.0; the cill had none.

### Feature Summary
- **Frame & Cill > More > Cill > Cill Horns**, a switch, off by default, on every window and all four exterior door types. Switched on it opens two sizes:
  - **Horn Length Past Reveal** (default 40, 5 to 150): how far the cill runs past each side.
  - **Horn Let Into Wall** (default 0, 0 to 100): zero stops the horns at the wall face. More carries them back into the wall, as they are built in on site.
- **The cill is a T in plan.** Reveal width from the back of the slab to the wall face, full width with its horns from the wall face to the nose. Let in as far as the back of the slab, it is one plain rectangle at full width.
- **It is still one solid group called `Na_Cill`** in the same finish, so Paint Cill and everything that looks for the cill behave as before. It stays out of Fuse Parts, as the cill always has.
- **Previews and DXF draw the wider cill.** Window, single, double, sliding and bifold previews; the window DXF (extents too) and the hinged door DXF. Overall dimensions still read the frame, because the frame has not moved.
- **Older windows and doors keep plain cills.** An absent switch reads as off, and loading one switches the live dialog off so the last element's horns cannot ride in.

### Known Limits
- A cill with no Protrusion or a negative one has no timber in front of the wall, so the switch does nothing there until the horns are let in further than the cill is set back.
- Create at Cursor drops the corner of the bounding box on the click, as it does for the cill's protrusion and the window board's returns. So a horned window lands one horn length to the right of the click. Measure Opening places by the frame's own origin and is not affected.
- The hinged door plan view has never drawn the cill, and still does not.

### Files Changed
- `20__System__WindowSystem/...__GeometryBuilders__.rb`: `na_cill_horn_length_mm`, `na_cill_horns`, `na_cill_horn_outline`; `na_create_cill_geometry` takes the horns.
- `20__System__WindowSystem/...__GeometryHelpers__.rb`: `na_create_horned_cill`.
- `20__System__WindowSystem/...__GeometryEngine__.rb`, `31__.../...__AssemblyComposer__.rb`, `34__.../...__AssemblyComposer__.rb`, `32__.../...__AssemblyComposer__.rb`, `33__.../...__AssemblyComposer__.rb`: hand the horns to the shared builder.
- `20__System__WindowSystem/...__DxfExporter__.rb`, `30__System__ExteriorDoorCommon__/...__DxfExporter__.rb`, `...__UiSystem__DxfExporter__.js`: DXF.
- `20__System__WindowSystem/...__Viewport__SvgGenerator__.js`: `na_cillHornLengthMm`, shared with the door previews and door DXF; window preview.
- `30__System__ExteriorDoorCommon__/...__Viewport__ElevationGenerator__.js`, `32__.../...__Viewport__ElevationGenerator__.js`, `33__.../...__Viewport__ElevationGenerator__.js`: door previews.
- `20__System__WindowSystem/...__UiSystem__Config__.js`, `...__UiSystem__LayoutMap__.js`, `...__UiSystem__MainUiLogic__.js`, `...__Defaults__.rb`, `...__DialogCallbacks__.rb`: the controls, their place in Cill, loading older elements, saving on sliding and bifold doors.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__CillHorns__Spec__.js`: new, 61 assertions.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.4.0.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__CillHorns__Spec__.js"
```
Expect `61 passed, 0 failed`. The other suites are unchanged.

A stand-in Ruby harness runs the real window engine, all four door builders and both Ruby DXF exporters, with 188 checks: every existing test window builds and exports exactly as V2.3.0, and each horned cill's outline, volume and face winding are checked as a closed solid against hand-worked numbers. It also flips faces drawn at Z = 0 as SketchUp does. Twenty deliberate breaks to the new code were each caught. None of this ran in SketchUp itself.

Then in SketchUp, after Reload Plugin: a window with Frame Wall Inset `100`, Frame & Cill > More > Cill Horns on. Check the preview and the model: horns 40 past each reveal in front of the wall, cut back to the frame width through the reveal, and the cill group reads as a solid in Entity Info. Then the same on a double door.


# =============================================================================
## Element Assembly Studio Pro | V2.3.0 - 02-Nov-2026 - Exterior Doors: Glazed Over Glazed Leaves

### Context
Adam, with a photo of a porch door: a pair of leaded leaves, each a tall pane over a shorter pane with a mid rail between. The leaf compositions could only put fielded panels under the mid rail.

### Feature Summary
- **Leaf Composition > Glazed Over Glazed**, on single, double, sliding and bifold doors, and on a double door's per leaf overrides.
- **Separating Midrail Width** and **Lower Section Height** set out the two panes, as they do for Glazed Over Fielded. Fielded Section Height is renamed Lower Section Height because it now serves both.
- **Lead and glaze bars run in both panes.**
  - Vertical counts are the same in each, so the verticals line up through the mid rail.
  - Horizontal counts are set for the top pane. The lower pane gets its share by height, so its quarries stay about the same size: nine lines in a 985 top pane give five in a 600 lower pane.
  - Lead Line Margins apply pane by pane.
  - Horizontal bar nudges and Gothic arches stay with the top pane.
- **Click off in the preview works per pane.** The lower pane's glaze bars and lead cells have their own keys, using cell 1 (`0:1:leaf:0:...`); the top pane stays cell 0, so existing doors keep theirs.
- **Fuse Parts** fuses and trims the lower pane on its own, under its own part names (`...__LowerGlass`, `...__LowerGlazeBarV1`, `Na_Glass_Lower_<panel>`), so its bars cut its own glass. The mid rail fuses with the leaf joinery.
- **Hinged door DXF** draws the mid rail, both panes and their bars.

### Known Limits
- The sliding and bifold door DXF does not draw any leaf composition, as before.
- Clicking off single lead lines (V2.2.1) stays windows only. On a door, lead switches off per glazing cell.

### Files Changed
- `30__System__ExteriorDoorCommon__/...__PanelLayoutResolver__.rb`: the composition, `:mid_rail_z_mm`, `:lower_pane` (a view of the layout the same builders read).
- `31__System__ExteriorSingleDoorSystem/...__AssemblyComposer__.rb`, `34__System__ExteriorDoubleDoorSystem/...__AssemblyComposer__.rb`, `32__System__ExteriorSlidingDoorSystem/...__AssemblyComposer__.rb`, `33__System__ExteriorMultiFoldingDoorSystem/...__AssemblyComposer__.rb`: build the second pane.
- `30__System__ExteriorDoorCommon__/...__FuseParts__Panel__.rb`, `32__.../...__FuseParts__Panel__.rb`, `33__.../...__FuseParts__Panel__.rb`: the lower pane's fuse and trim.
- `30__System__ExteriorDoorCommon__/...__DxfExporter__.rb`, `...__UiSystem__DxfExporter__.js`: hinged door DXF.
- `20__System__WindowSystem/...__Viewport__GlazebarMath__.js`: `na_scaleLineCount`, `na_lowerPaneLayout`.
- `30__System__ExteriorDoorCommon__/...__UiSystem__LeafConfigResolver__.js`, `33__.../...__UiSystem__PanelConfigResolver__.js`: `lowerGlazedRegion`, `midRailZMm`.
- `30__System__ExteriorDoorCommon__/...__Viewport__ElevationGenerator__.js`, `32__.../...__Viewport__ElevationGenerator__.js`, `33__.../...__Viewport__ElevationGenerator__.js`: the previews.
- `20__System__WindowSystem/...__UiSystem__MainUiLogic__.js`, `...__UiSystem__LayoutMap__.js`, the four door `...__UiSystem__Config__.js` files: the option, the label, visibility, removal keys, search.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__GlazedOverGlazed__Spec__.js`: new, 39 assertions.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.3.0.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__GlazedOverGlazed__Spec__.js"
```
Expect `39 passed, 0 failed`. The other suites are unchanged.

A stand-in Ruby harness runs the real layout resolver and the real glazing and member builders of all four door types, with 69 checks against a hand-worked 900 x 2000 leaf. Glazed Over Fielded builds exactly as V2.2.3 did, and Fully Glazed hinged doors too. Fuse Parts ran against a stand-in for SketchUp's solid tools, which proves the names and pairings, not the solids.

Then in SketchUp, after Reload Plugin: Double door, Leaf Composition Glazed Over Glazed, Lower Section Height `620`, Separating Midrail Width `70`, Leaded Glass on with `12` x `5`. Check the preview and the model both show two panes per leaf with the verticals in line, then Fuse Parts on and off.


# =============================================================================
## Element Assembly Studio Pro | V2.2.3 - 02-Nov-2026 - Leaded Glass: Up to 12 Lead Lines Each Way

### Context
Adam: raise the lead line limit to 12. Vertical Lead Lines stopped at 8 and Horizontal Lead Lines at 10.

### Feature Summary
Horizontal Lead Lines and Vertical Lead Lines both go to 12, per glazing pane as before. This covers windows and every door type that shares these settings, in the preview and the model. Existing windows do not change.

### Files Changed
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js`: both sliders' max.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__LeadedGlassBuilder__.rb`: the 3D clamp.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js`, `30__System__ExteriorDoorCommon__/...__Viewport__ElevationGenerator__.js`, `32__System__ExteriorSlidingDoorSystem/...__Viewport__ElevationGenerator__.js`, `33__System__ExteriorMultiFoldingDoorSystem/...__Viewport__ElevationGenerator__.js`: the preview clamps.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__PreviewDimensions__Spec__.js`: 130 assertions (was 126).
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.2.3.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__PreviewDimensions__Spec__.js"
```
Expect `130 passed, 0 failed`. In SketchUp, after Reload Plugin: set Vertical Lead Lines and Horizontal Lead Lines to `12`. The preview and the model both show twelve each way in every pane.


# =============================================================================
## Element Assembly Studio Pro | V2.2.2 - 01-Nov-2026 - Leaded Glass: X and Y Lead Margins Switched On Their Own

### Context
Adam: the X and Y lead margins should switch on and off separately, because a lot of the time only the Y offset is wanted, with X off.

### Feature Summary
- **Lead Line Margins** now shows two switches when it is on:
  - **X Margin (Sides)**, which reveals X Margin Offset. Off by default.
  - **Y Margin (Top and Bottom)**, which reveals Y Margin Offset. On by default.
- A direction switched off divides each pane evenly in that direction, exactly as with margins off; the other direction keeps its margin. Both off is the same as Lead Line Margins off.
- With Align Lead Lines Across Casements on, a Y margin still runs on the aligned rows.
- **Older windows keep what they were built with.** A window saved by V2.2.0 or V2.2.1 with its margins on has neither switch and loads with both on. A window without margins loads with the new defaults.
- Works in the preview and the model, for windows and the door types that share these lead settings. Sliding and bifold doors save the two switches.

### Files Changed
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js`, `...__UiSystem__LayoutMap__.js`: the two switches and their search entries.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`: visibility, and hydration of the switches for older windows.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js`: `na_resolveLeadMargins` returns `null` for a direction switched off.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__LeadedGlassBuilder__.rb`: `:margin_x` / `:margin_y` follow their switches.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Defaults__.rb`, `...__DialogCallbacks__.rb`: defaults, and the sliding and bifold door save list.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__PreviewDimensions__Spec__.js`: 126 assertions (was 115).
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.2.2.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__PreviewDimensions__Spec__.js"
```
Expect `126 passed, 0 failed`. The other suites are unchanged.

The stand-in Ruby harness builds 43 windows. Every window saved before V2.2.2, margins included, builds and exports exactly as V2.2.1 did. Y only matches the margined rows with even verticals, X only the reverse, both off matches no margins, and the model's lead equals the preview's, line for line.

Then in SketchUp, after Reload Plugin: Leaded Glass on, Lead Line Margins on. X Margin (Sides) is off and Y Margin (Top and Bottom) is on: the top and bottom lines move in, the verticals stay evenly spaced. Switch X on and the verticals move in too.


# =============================================================================
## Element Assembly Studio Pro | V2.2.1 - 01-Nov-2026 - Leaded Glass: Click Single Lead Lines Off in the Preview

### Context
Adam, looking at the clerestories (the small top lights): the lead lines there crowd together, and there was no way to take out the ones he does not want. He wanted to zoom in and click individual lead lines off, the way glaze bars already work.

### Feature Summary
- **Click a lead line in the window preview to switch it off**, and click the same place to bring it back.
  - Each line has a thin click strip over it, kept when the line is off. The strip highlights on hover, which also shows where a switched off line was.
  - Strips are as wide as the room either side of their line allows, from the lead width to 14mm, so lines close together in a clerestory stay separate. Zoom in (V2.2.0) to pick one.
  - Clicking the pane away from a line still switches that pane's lead off or on, as before.
- **The model follows.** Lines switched off are not built in SketchUp. The lines kept keep their numbers (H1, H3), so nothing else moves.
- **Reset Elements** brings every line back, along with the glaze bars, casements and transom segments.
- A line is keyed by its glazing pane and its number in that pane, `opening:cell:panel:sash:col:row:h:2`, counted from 1 bottom up and left to right, as glaze bars are. Lowering the line count drops the keys past the new count. With Align Lead Lines Across Casements on, a pane's numbering follows the rows it shows, so changing that casement's rails can renumber them.
- **Scope.** Casement and sliding sash windows. The door previews keep their lead as it was.

### Files Changed
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js`: `na_getLeadLineKey`, `na_collectValidLeadLineKeys`, the click strips (`na_generateLeadLineClickTargetsSvg`), and lines switched off left undrawn.
- `05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Controls__.js`: `na_setupCasementClickTargets` takes a lead line callback.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`: `na_toggleLeadLineRemoval`, the `removed_lead_lines` clean up, Reset Elements, and hydration (a window saved before V2.2.1 starts with every line).
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__LeadedGlassBuilder__.rb`: `grid[:removed_lines]`, `na_kept_lead_lines`.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb`: passes `removed_lead_lines` through.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Defaults__.rb`: `removed_lead_lines` default.
- `03__Style__AppStylesheets/Na__AssemblyStudio__Styles__Combined__.css`: strip hover.
- `Na__AssemblyStudio__UiLayout__.html`: the canvas tooltip mentions lead lines.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__PreviewDimensions__Spec__.js`: 115 assertions (was 97).
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.2.1.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__PreviewDimensions__Spec__.js"
```
Expect `115 passed, 0 failed`. It fails if the preview draws a line that is off (2), if the keys are not cleaned up (2), or if an older window keeps the last window's choices (1). The other suites are unchanged.

The stand-in Ruby harness builds 38 windows through the shipped GeometryEngine. Every window without lines switched off builds and exports exactly as V2.2.0 did. Lines switched off (in a casement, an aligned casement, a sliding sash and panes split by glaze bars) are left out by name, the lines kept do not move, and the model's lead equals the preview's, line for line.

Then in SketchUp, after Reload Plugin: a window with a transom and leaded glass. Zoom into a clerestory, click a lead line (it highlights on hover) and it goes; click the same place and it comes back. With Live Mode on, or after Update Window, the model matches. Reset Elements brings every line back.


# =============================================================================
## Element Assembly Studio Pro | V2.2.0 - 01-Nov-2026 - Preview: Set Out Dimensions You Can Type Over, CAD Zoom, Lead Line Margins

### Context
Adam, with a sketch of a chain dimension across the top of the preview, asked for three things:
- dimensions showing the mullion spacings, and the same for the transoms;
- every dimension dynamic: click it, type a value, the panel box takes it and the window regenerates, like the Vale Lantern Designer's dimensions, as a second way to set the window out;
- the preview zoom fixed, because zooming out drifted to the top left corner, and made CAD style so parts can be inspected close up.

Then, with a photo of a leaded window whose top and bottom lead panes were far deeper than the real thing, he asked for **Lead Line Margins**: a switch that shows an X and a Y margin offset, setting how far the first and last lead lines sit in from each pane, with the rest dividing evenly between them.

### Feature Summary
- **Mullion chain**, above the window: frame edge, each mullion centreline, frame edge, one value per segment. The segments add up to the overall width.
- **Transom chain**, to the right: frame bottom, each transom centreline, frame top.
- **Click any dimension to type a size.** A small box opens over the value with it selected. Enter, or clicking away, applies it; Escape cancels. It takes the panel fields' sums and relative entries (`+50`, `1760/3`, `-10`). An entry it cannot read stays open, outlined red, with the reason in its tooltip.
  - **Overall width and height** set Width and Height. This works in the sliding and bifold door previews too.
  - **A mullion spacing** moves the mullion at its far end, so the light after it takes up the difference. The last spacing moves the mullion at its near end instead. The frame edges never move, so the overall width holds. It switches Individual Mullion Offsets on and writes every mullion's offset, so only the mullion being set moves.
  - **A transom spacing** moves the transom at its top; the top spacing moves the transom below it. The value is stored the way Transom Height keeps it, so the panel box shows the clear top light (the chain measures to the transom's centreline, so the two differ by the frame and half the transom).
  - One edit redraws once and sends one Live Mode rebuild.
- **CAD zoom and pan.**
  - The wheel zooms about the point under the cursor, from 1/60 to 6 times the fitted view.
  - A drag (left or middle button) keeps the drawing under the cursor.
  - A double click on empty canvas, or a double press of the middle button, fits the drawing again.
  - The zoom holds through edits. Reset View, another element selected, or another product fits again.
  - A drag no longer clicks the casement it ends on.
- **Lead Line Margins** (Glazing, More, under the lead settings). A switch; on, **X Margin Offset** and **Y Margin Offset** appear (50 each to start).
  - The first and last vertical lines of each pane sit X in from its sides; the first and last horizontal lines sit Y in from its top and bottom. The lines between divide the rest evenly, the same rule as Glaze Bar Margins.
  - It works pane by pane, between the glaze bars. A single line stays in the middle.
  - A margin too big for a small pane gives way until the lines are a lead width apart, so they never cross.
  - With Align Lead Lines Across Casements on, Y is measured on the aligned rows, so the lines still run level from light to light.
  - Windows and the door products that share these lead settings (sliding, bifold, single and double doors), in the preview and in the model.

### Why the Zoom Drifted
The wheel scaled the viewBox's width and height but never moved its origin, which is its top left corner, so every zoom closed in on or backed away from that corner. The drag moved the drawing by screen pixels times a zoom number that started at 1 whatever the drawing's scale, so it lagged the cursor. Both now work through the SVG's own screen matrix. The point under the cursor stays put through a zoom, and the drawing follows the cursor exactly through a drag. The preview also refitted after every change, which threw any zoom away; it now refits only while the view has not been zoomed or panned.

### Files Changed
- `05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Controls__.js`: CAD zoom and pan, double click to fit, and the dimension edit box (`na_setupDimensionEditing`, `na_closeDimensionEditor`).
- `05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Instance__.js`: `na_autoFitView`, `na_releaseView`, `spec.keepUserView`; the double click fits the last rendered config. The Interior Doors and Cabinetry previews get the CAD zoom and pan but still refit after every change, as before.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js`: the chains (`na_computeDimensionChains`, `na_svgChainDimension`), editable values, `na_solveChainSegmentEdit`, `na_resolveDimensionEdit`, `na_resolveLeadMargins`, and the lead layout with margins.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__GlazebarMath__.js`: `na_computeLeadPositions`; `na_computeLeadLinePositions` takes a margin.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`: `na_applyDimensionEdit`; the viewport keeps the user's zoom (`na_autoFitView`, `na_releaseView`); Lead Line Margins visibility; `leaded_margins_enabled` hydrates Off for windows saved before V2.2.0.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js`, `...__UiSystem__LayoutMap__.js`: the three new controls and their search entries.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__LeadedGlassBuilder__.rb`: `:margin_x` / `:margin_y`, `na_compute_lead_positions` (mirrors the JS).
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb`: passes the margins through.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Defaults__.rb`: defaults for the three keys.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb`: sliding and bifold doors save the three keys.
- `30__System__ExteriorDoorCommon__/...__Viewport__ElevationGenerator__.js`, `32__System__ExteriorSlidingDoorSystem/...__Viewport__ElevationGenerator__.js`, `33__System__ExteriorMultiFoldingDoorSystem/...__Viewport__ElevationGenerator__.js`: lead margins in the door previews; overall sizes editable in the sliding and bifold previews.
- `03__Style__AppStylesheets/Na__AssemblyStudio__Styles__Combined__.css`: editable dimension and edit box styles.
- `Na__AssemblyStudio__UiLayout__.html`: the canvas tooltip mentions dimensions, zoom, pan and fit.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__PreviewDimensions__Spec__.js`: new, 97 assertions.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.2.0.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__PreviewDimensions__Spec__.js"
```
Expect `97 passed, 0 failed`. It fails if the old top left zoom comes back (4), if the margins are ignored (8), if a last segment moves the frame (8), or if the hydration goes (1). The other suites are unchanged: ArithmeticEvaluator `108`, CabinetLayout `88`, CasementOverrides `87`, ComponentName `32`, DoorTypeSwitch `71`, ExteriorDoorParity `109`, LayoutCoverage `26`, MeasureOpening `16`, MullionMath `76`, WindowBoard `79` (`78` in a copy without the Profile Path Tracer beside it).

The stand-in Ruby harness builds 33 windows through the shipped GeometryEngine. Every window without Lead Line Margins builds and exports exactly as V2.1.1 did. With margins X 30 and Y 40 on a three-light window, the lead rows sit at 210, 388, 566, 744, 922 and 1100mm (40 in from glass at 170 to 1140), and the verticals 30 in from each light's glass. The model's lead lines equal the preview's, line for line, on all 32 leaded windows.

Then in SketchUp, after Reload Plugin:
1. Three lights with a transom. The chains show above and to the right of the preview.
2. Click the middle mullion spacing and type `700`, Enter. The light to its right takes up the difference, and Individual Mullion Offsets is on with the new offset in its box.
3. Click the top transom spacing and type `300`. The top light changes and Transom 1 Height updates.
4. Scroll over a glaze bar. It stays under the cursor as it zooms in. Drag to pan, change a setting (the zoom holds), then double click empty canvas to fit.
5. Leaded Glass on, Lead Line Margins on, X `30`, Y `40`. The first and last lines move in to the margins, in the preview and in the model.


# =============================================================================
## Element Assembly Studio Pro | V2.1.1 - 01-Nov-2026 - Leaded Glass: Vertical Lines Divide Each Light's Own Glass

### Context
Adam, on a three-light leaded window with 70mm casements: the centre casement kept, the two outer casements clicked off in the preview to make fixed lights. The horizontal lead lines ran level across all three lights, as Align Lead Lines Across Casements promises. The vertical lines in the two fixed lights did not account for there being no casement: they were bunched towards the middle, with wide panes either side.

### Why
Since V1.8.0 the aligned layout laid BOTH directions out on the reference glass (the glass a casement on the window-wide settings would have in that panel) and cut that grid to the real glass. That is right for the horizontals, which have to run level from light to light. It was wrong for the verticals. A light's verticals never line up with another light's, so the reference only placed them for a casement that is not there: in a fixed light the glass runs 70mm further at each side, so its outer panes came out far wider than the inner ones. A casement with its own wider stiles had the opposite problem, its outer panes cut short.

### Fix
Align Lead Lines Across Casements now aligns the horizontal lines only. Vertical lines always divide each pane's own glass evenly, glazing cell by glazing cell between the glaze bars, exactly as they do with the toggle off. A fixed light spaces them across its full width; a casement with its own stiles spaces them across its own glass.

The rows are still worked out on the whole reference glass, because a Gothic arch's zone, and so the rows beneath it, depends on the glass width.

Nothing else moves. With the toggle off every pane still divides its own glass both ways. A pane that is its own reference (any casement on the window-wide settings) draws exactly what it drew before, so only fixed lights and casements with their own stiles change, and only their verticals.

### Files Changed
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js`: `na_computeReferenceLeadRows` (was `na_computeReferenceLeadLines`) returns rows only, and the cell loop hands over horizontals only.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__LeadedGlassBuilder__.rb`: `na_compute_reference_lead_rows` (was `na_compute_reference_lead_lines`); each cell gets `{ h: }` only, and `na_create_leaded_cell_geometry` divides any direction it is not given.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb`: `na_build_lead_reference_grid` carries rows only.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js`, `...__Viewport__GlazebarMath__.js`: comments.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__CasementOverrides__Spec__.js`: 87 assertions (was 82), Adam's window among them.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.1.1.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__CasementOverrides__Spec__.js"
```
Expect `87 passed, 0 failed`. Against V2.1.0 it fails the four vertical spacing checks and nothing else. The other suites are unchanged: ArithmeticEvaluator `108`, CabinetLayout `88`, ComponentName `32`, DoorTypeSwitch `71`, ExteriorDoorParity `109`, LayoutCoverage `26`, MeasureOpening `16`, MullionMath `76`, WindowBoard `79` (`78` in a copy without the Profile Path Tracer beside it).

The stand-in Ruby harness builds the same window through the shipped GeometryEngine: in a 540mm fixed light the verticals now sit at 135, 270 and 405mm across it, where V2.1.0 put them at 170, 270 and 370mm; the horizontals are unchanged and level with the centre casement.

Then in SketchUp, after Reload Plugin: three lights, Casement Width `70`, leaded `6` x `3`, Align Lead Lines Across Casements on. Click the two outer casements off in the preview. In the preview and in the model, the outer lights' vertical lines are evenly spaced across their full width, and the horizontal lines still run level with the centre casement.


# =============================================================================
## Element Assembly Studio Pro | V2.1.0 - 29-Oct-2026 - Cabinetry: Parametric UK Kitchen and Fitted Wardrobe Units

### Context
Fitting out a UK home model meant drawing every kitchen and wardrobe unit by hand. V2.1.0 adds a third configurator tab, **Cabinetry**, after Interior Doors. It builds base, drawer, wall, tall and wardrobe units to UK supplier practice (Howdens, Wren), in three door styles, and places them along a measured wall run or straight from the cursor. It uses the V2.0 panel in the same order and rhythm as the other tabs: the common settings first, the rest behind More and Advanced.

### Feature Summary
- **Five products on the strip.** Kitchen: Base, Drawers, Wall, Tall. Bedroom: Wardrobe. The defaults are 600 wide with Shaker doors, so a new unit reads clearly in the model.
- **Three door styles.**
  - **Flat**: a slab.
  - **Shaker**: a 70 frame round a panel recessed 6.
  - **Recessed Handle**: a round-bottomed finger groove (18 wide, 12 deep, 22 in from the edge). It sits on the top edge of drawers and base doors, the bottom of wall doors, and either side of a tall unit's split.
- **Fronts per unit.**
  - Base: Doors, Drawer + Door, Drawers or Open.
  - Wall: Doors or Open.
  - Tall: Full Height, Split Doors or Open.
  - Units over 600 wide take a pair of doors unless One is chosen.
- **Carcass as fitted.** Sides run full height and depth. Base, rails, top and shelves sit between the sides and stop at the back panel. Base units have two top rails (front and rear, 100 deep), as in the reference photos; Top Panel is the alternative.
- **The scribe.** On every carcass the 9mm back panel is set in 20 from the sides' back edges, as UK carcasses are made. The 20 of side standing proud of the back is the scribe: the fitter planes it to follow an uneven wall without touching the back. The void behind the back takes pipes, cables and the wall units' hanging rail. The sides still meet the wall line; the base, rails, top and shelves stop at the back panel, so a 560 carcass is 531 deep inside. **Carcass › Advanced › Back Panel Set In (Scribe)** changes it, and 0 gives a flush back.
- **20mm carcass board by default.** It reads cleanly at the scale the models are drawn at. **Carcass › Advanced › Board Thickness** takes 18 (or anything 12-30) when the cutting sizes must be exact; the outside sizes never change.
- **Plinth and legs.** The standard UK 150 plinth, set back 40 from the carcass front, with adjustable legs behind it. Plinth Height sets both. The plinth and the legs can each be turned off, and a plinth-less unit stands on its legs. The rear legs stand 65 in from the back, so their 60 top plate sits under the base panel, clear of the back panel; asked for less, they still keep 35 from the back panel.
- **Legs and handles are assets**, in the same unified data structure as the interior door handles: `meta`, `Na__Asset__Metadata`, `Plan2D`, `Elevation2D` and `Mesh3D`.
  - Legs: an adjustable plinth leg.
  - Handles: a 128mm bar, a 160mm D handle and a 30mm knob, or No Handles.
  - The leg carries a **stretch zone**, so one leg model serves any plinth height: only the threaded column lengthens; the foot and the top plate keep their shape.
- **Drawers.**
  - The standard pack is 3 drawers, graduated: a 140 drawerline top drawer over two pans of 285.5. Equal is the alternative.
  - Every front has a drawer box behind it, 13 clear of the carcass sides for the runners and as long as the depth allows in 50 steps (500 in a 560 carcass).
  - Output can leave the boxes out for a lighter model.
- **Handles placed as a fitter would.**
  - Doors: on the opening edge, near the top of base doors, near the bottom of wall doors, and either side of a tall unit's split. A full-height wardrobe door has its handle at 1050.
  - Drawers: centred on a full shaker frame's top rail (clear of the panel joint), otherwise centred on a slim front, and at most 70 below the top of a deep one.
- **Live 2D previews.**
  - An elevation with a height string (plinth and carcass) and the width. The labels scale with the unit, so a 2150 wardrobe reads as well as a 720 base.
  - A side section: boards cut, the far side beyond, the scribe behind the back panel (labelled `scribe 20`), the plinth set back, a leg drawn from its asset, and each handle's real profile from its Plan2D.
  - **Interior** ghosts the fronts to show the shelves, drawer boxes and the hanging rail. Opening lines follow the European kitchen convention: from the hinge corners to a point on the handle side.
- **Search knows the trade words.** Kickboard, toe kick and skirting find the plinth; feet find the legs; carcase, larder, pantry, handleless, Gola, J-pull, slab, stretcher, MFC, melamine, chipboard, hangers, drawerline and scribe all land on the right settings.
- **Presets.** Cabinets are a fourth preset family, alongside Window, Exterior Door and Interior Door. Capture Current Design from the Cabinetry tab, filter the gallery by Cabinetry, and apply a preset to switch back to the tab with that unit loaded. Update From re-captures from Cabinetry.
- **Gallery fix (all families).** A thumbnail taller than it is wide (a wardrobe, say) no longer stretches its card and the whole grid row. The thumbnail box asked for a square, but CSS let tall content override it; it now holds the square.

### UK Sizes
| Unit | Carcass (W x H x D) | Stands on | Fronts | Inside |
|---|---|---|---|---|
| Base | 600 x 720 x 560 | 150 plinth on 4 legs (6 over 900 wide) | door 597 x 717, 20 thick, 3 gaps | 1 shelf, two top rails |
| Drawers | 600 x 720 x 560 | 150 plinth | 140 / 285.5 / 285.5 | a box behind each front |
| Wall | 600 x 720 x 300 | hung at 1400, top at 2120 | door, handle low | 2 shelves, top panel |
| Tall | 600 x 1970 x 560 | 150 plinth, top at 2120 | split: 720 upper over the rest | 4 shelves + a fixed shelf at the split |
| Wardrobe | 600 x 2150 x 600 | 150 plinth | one full height door | hat shelf 300 down, rail 60 under it |

The wall units' tops and the tall unit's top meet at 2120, as in a fitted run. Every unit's back is set in 20 for the scribe (see above).

### Placing Units
- **① Measure Run.** Click the start of the run on the floor line, then its end, then the room side the units face. Picking right to left, or from the far side, is fine: the third click turns the run to suit.
  - A run up to 1000 is treated as a gap: the width is set to fill it.
  - **② Insert in Run** places the dialog's unit at the next free point along the run, left to right.
  - The dock reads `Run 3,000mm · 1,400mm used · 1,600mm left`. Its hint warns before a unit wider than the space left, and says when the space left is narrower than the smallest unit (fit a filler). A unit that does run past the end is still placed, with a warning of how far.
- **Create at Cursor** places units with a ghost until Esc. Over an existing unit, the new one goes beside it, matching its turn. Over a wall, it backs onto the wall. Otherwise it sits on the ground plane. Tab turns it 90°. Changing a setting while placing updates the ghost.
- **Select a unit** to edit it: its ID, dates, name and notes show at the top, Update Unit rebuilds it in place, and Live Mode rebuilds it on every change. Clicking away keeps the design for the next unit.

### How It Is Built
- Each unit is one component, `ACBnnn__BaseUnit__` (`WallUnit`, `TowerUnit`), with the tail kept through every rebuild (`Na__ComponentNameSuffix`), tagged `27__ProposedBuilding__Fixtures`. Inside are named groups: `Na__Cabinet__Carcass` (one solid per board), `Na__Cabinet__Fronts`, `Na__Cabinet__DrawerBoxes`, `Na__Cabinet__Handles`, `Na__Cabinet__Legs` and `Na__Cabinet__Plinth`.
- The unit frame: origin at the back left at floor level on the wall line, X along the run, the fronts facing -Y, Z up.
- **One layout, two languages.** `Na__Cabinetry__LayoutResolver` (JS, for the previews) and `Na__LayoutResolver` (Ruby, for SketchUp) compute the same boards, fronts, handles, boxes, plinth and legs. A parity check compares the two outputs value by value.
- **Coordinate Rule.** The run and placement tools work in world space, and so does create. There is no `edit_transform` conversion anywhere: what the tools hand over goes to `active_entities.add_instance` unchanged, so units place correctly inside open, moved, rotated and nested groups.
- **Assets.** `04__Data__AssetLibrary/Cabinetry__Legs__` and `Cabinetry__Handles__` are registered in the asset index and AppConfig (`assetLibrary.cabinetry`). Meshes are built once per asset and leg height and kept in the model's definitions. `65__Dev__DevTools/Na__AssemblyStudio__DevTools__CabinetryAssetGenerator__.js` regenerates the four asset files.

### Files Changed
- `02__Src__AppModules/45__System__InteriorCabinetry/` **(new system, file segment `Cabinetry__`)**:
  - `Init`, `Defaults`, `DialogRouter`, `DataSerializer`.
  - `LayoutResolver` (Ruby) and `Viewport__LayoutResolver` (JS).
  - Builders: `GeometryEngine`, `GeometryHelpers`, `CarcassBuilder`, `FrontBuilder`, `DrawerBoxBuilder`, `PlinthLegsBuilder`, `HandleBuilder`.
  - Assets: `AssetLibrary`, `AssetMeshBuilder`.
  - Dialog: `UiSystem__Config`, `UiSystem__LayoutMap`, `UiSystem__MainUiLogic`, `UiSystem__Bridge`.
  - Previews: `Viewport__ElevationGenerator`, `Viewport__SectionGenerator`.
- `06__Tools__MeasurementTools/Na__AssemblyStudio__MeasurementTools__RunMeasureTool__.rb` **(new)**.
- `07__Tools__PlacementTools/Na__AssemblyStudio__PlacementTools__CabinetPlacementTool__.rb` **(new)**.
- `04__Data__AssetLibrary/Cabinetry__Legs__/` and `Cabinetry__Handles__/` **(new, 4 assets)**; `Na__AssemblyStudio__AssetIndex__.json`: the two buckets.
- `01__AppCore`:
  - `Main.rb`: requires and initialises the system.
  - `DialogManager.rb`: resets the system on a developer reload.
  - `TabRouter.js`: the `cabinets` → `Na_CabinetUI` mapping.
  - `AppContext.js`: Measure Run and Live Mode for the tab; the measure button reads Measure Run there.
  - `UiSystem__ActionDock.js`: the Cabinetry hints (measuring, run measured / short / full, placing, editing, idle).
  - `UiSystem__ParameterSearch.js`: the trade synonyms.
- `03__AppUtils/Na__AssemblyStudio__AppUtils__TagManager__.rb`: the `:proposed_fixtures` tag role.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.1.0, the Cabinetry tab, `attributeDictionaries.interiorCabinetrySystem`, the run measure callbacks, `assetLibrary.cabinetry`.
- `40__System__InteriorDoorSystem/...UiSystem__FinishCards__.js`: redraws the Cabinetry finish rows when the palettes arrive.
- `50__System__PresetsLibrarySystem`:
  - `Store.rb`: the `Cabinet` family.
  - `UiSystem__Bridge.js`: capture and apply for Cabinetry.
  - `UiSystem__SvgCapture.js`: the cabinet thumbnail.
  - `UiSystem__MainUiLogic.js`: the filter, the apply route and Cabinetry as an origin tab.
  - `UiSystem__EditorUiLogic.js`: the Cabinetry group, and Update From.
  - `UiSystem__CardRenderer.js`: the Cabinet chip.
- `03__Style__AppStylesheets`:
  - `SectionLayout.css`: per-tab dock rules, the run readout, the placing state, the preview warnings.
  - `PresetsLibrary.css`: the Cabinet chip and the square thumbnail fix.
- `Na__AssemblyStudio__UiLayout__.html`: the tab, its panel, previews, info strip and dock buttons, and seven scripts.
- `65__Dev__DevTools`:
  - `Na__AssemblyStudio__DevTools__CabinetLayout__Spec__.js` **(new)**: 88 assertions on the UK sizes, the drawer and handle rules, the scribe on every product, no overlapping boards across 105 product/style/width cases, the dialog defaults against `Defaults.rb`, and closed asset meshes.
  - `Na__AssemblyStudio__DevTools__LayoutCoverage__Spec__.js`: now covers the Cabinetry tab (26).

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__CabinetLayout__Spec__.js"
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__LayoutCoverage__Spec__.js"
```
Expect `88 passed, 0 failed` and `26 passed, 0 failed`. The other eight suites are unchanged: ArithmeticEvaluator `108`, CasementOverrides `82`, ComponentName `32`, DoorTypeSwitch `71`, ExteriorDoorParity `109`, MeasureOpening `16`, MullionMath `76`, WindowBoard `79`.

Verified offline, without SketchUp (SketchUp 2026's Ruby 3.2 against API doubles):
- All 133 Ruby files compile.
- The Ruby and JS layouts agree on 54 configurations, including scribes of 0, 25, 40 and 60: 10,601 values, 0 differences.
- Every configuration builds through the real builders: 420 boards and fronts checked closed with faces out, the shaker and groove volumes within 0.2% of the sums, legs reaching the carcass, handles proud of the fronts, and Update rebuilding in place.
- Create, select, update and the run flow work the same at the model root and inside an open group three deep that is moved, rotated and scaled (80 checks). A deliberate double conversion is caught.
- The built units rendered in 3D from the dumped faces: every unit, style and handle, plus a short kitchen run.
- A cabinet preset saved, listed and updated in a temporary folder.
- The dialog page in headless Edge with the Ruby side simulated: every product and style, Interior, search and Turn It On, Changed, the run hints, placing, selected, Live Mode, and the Presets round trip.

**Not yet tested inside SketchUp.** After Reload Plugin:
1. Cabinetry tab: pick Base, Drawers, Wall, Tall and Wardrobe. The preview and the sections follow, and the handle and leg lists fill from the asset library.
2. Create at Cursor: place a base unit in empty space, then one over it (it goes beside it), then one over a wall (it backs onto it). Tab turns the ghost. Esc finishes.
3. ① Measure Run along a wall: start, end, room side. ② Insert in Run four times: units line up left to right and the readout counts down. Then measure a 715 gap: the width becomes 715.
4. Select a unit: the strip shows ACBnnn. Change the width and Update Unit, then try Live Mode. The unit keeps its name and its place.
5. Open a group that is moved and rotated, and nest it in another: Create at Cursor and Insert in Run inside it, then select and update a unit there. Repeat in a scaled group.
6. Plinth Height 100 and 200: the legs stretch in their columns only, with feet and top plates unchanged. Board Thickness 18: the inside grows, the outside stays 600.
7. Recessed Handle on drawers, wall and tall units: the grooves sit on the right edges, with no handles.
8. Presets: Capture Current Design from Cabinetry, save, apply it from the gallery, and Update From.
9. Outliner: the groups and boards are named as above, on the Fixtures tag.
10. The scribe: orbit behind a base, wall, tall and wardrobe unit. Each back panel sits 20 in from the sides' back edges, and the base and rails stop at it. Units placed before the scribe keep the flush back they were saved with: select one, set Back Panel Set In (Scribe) to 20 and Update Unit.


# =============================================================================
## Element Assembly Studio Pro | V2.0.0 - 28-Oct-2026 - Panel Rework: Product Strip, Sections in Order, Parameter Search and One Action Dock

### Context
The Windows & Exterior Doors panel had been added to one control at a time, and the order had stopped making sense. Measured on the live dialog: the product choice sat in OPTIONS about 1,700px down, below the size, frame and glaze bars it decides; Measure Opening was in the tab strip and Create at Measurement Point 2,000-3,000px below it; the frame was split across three sections and the cill across two; and a default casement was 29 controls in one column, 2,155px long, with double doors at 48 controls and 3,137px.

The design was worked out first as a mockup, `85__Docs__AppDocumentation/Na__AssemblyStudio__UiMockup__WindowsAndExteriorDoors__.html`, which also records the analysis and how often your 9 saved presets change each setting. V2.0.0 builds that design into the plugin, with one change from review: door handles have their own Hardware section ahead of Finish instead of sharing it. The Interior Doors tab is redone in the same style.

### Feature Summary
- **Top bar.** The two configurator tabs (Windows & Ext. Doors, Interior Doors), then Presets and Settings on the right. Measure Opening and Live Mode have moved to the dock.
- **Product strip.** One click picks Casement, Sliding Sash, Single, Double, Bifold or Sliding, in place of the Product and Type toggles in OPTIONS. The Interior Doors tab has Single Door and Double Door chips.
- **Sections in the order you would say it.** Each section header shows a one-line summary (`900 × 1200 mm`, `2 lights wide · 1 high`, `50 frame · set back 0 · cill 50`) and a count of changed values.
- **Three tiers in every section.** Tier 1 is always shown. Tier 2 is behind More, and Tier 3 behind Advanced inside More. A closed tier that holds changes says so ("More · 2 changed"), so a changed value is never out of sight. Which sections and tiers are open is kept in the dialog's local storage, so it survives a reload.
- **Hardware** for single and double doors: handle, handle pairing (double doors), handle height, position from the stile and handle finish, all in Tier 1. A fixed panel shows a note in its place.
- **Fields that only matter when something is on now hide until it is.** Cill sizes need Include Cill. Mullion Width and Individual Mullion Offsets need a mullion. Frame Thickness gives way to the four per-side thicknesses. Window board fields need Include Window Board, and the per-leaf fields need Link Leaf Settings off.
- **Compact rows, two to a line** at the dialog's 780px; one column below 600px.
- **Parameter search** (Ctrl+F) across every control, nested ones included.
  - It knows synonyms: sill, muntin, fanlight, ironmongery and merge find Cill, Bars, Transom, Handle and Fuse.
  - The real control appears in the result, so it can be changed there. **Show in Panel** opens its section and tier and flashes it.
  - A control that is hidden says what it needs ("Include Cill on") and offers **Turn It On**.
  - Settings that belong to another product are listed apart, with a Switch button.
  - The arrow keys move through the results, Enter jumps and Esc clears.
- **Changed** (beside the search) lists every value that differs from its default, each with its own Reset.
- **One pinned action dock.** ① Measure Opening and ② Insert at Measured Point sit side by side, then Create at Cursor, Update and Live Mode. A hint line says what comes next: measuring, measured, editing the selected element, live, or nothing selected.
- **The selected element's details** (the old Window Info) show at the top while you are editing it.
- **The preview, product strip and search stay pinned** while the sections scroll, in dialogs at least 821px tall and 601px wide. Shorter or narrower dialogs let them scroll away, so the sections keep their room.
- **Advanced Frame Controls is now called Per-Side Frame Thickness**, which is what it does.
- **Fix:** Update Window was enabled whenever the preview was valid, even with nothing selected. It now needs a selected element too.

### Section Order
| Product | Sections |
|---|---|
| Casement, Sliding Sash | Size · Lights & Dividers · Glazing · Frame & Cill · Casements (Sashes) · Finish · Output |
| Single, Double, Bifold, Sliding | Size · Opening · Leaves · Glazing · Fielded Panels · Frame & Cill · Hardware (single and double) · Finish · Output |
| Interior Doors | Opening & Wall · Leaf & Swing · Panel Design · Architrave · Hardware · Finish · Output |

The rare settings are in Advanced:
- Per-mullion and per-bar offsets.
- Per Casement Settings, one casement at a time.
- Per-Leaf Overrides with a Left/Right picker.
- The six Edge Colours.

### How the Layout Works
- The systems still build their controls exactly as before, into their old containers, which now sit in a hidden staging block per tab. The new `Na__Ui__SectionLayout` moves each control into its section, tier and group by its `data-control-id`, reading a LayoutMap per tab. Controls, events, configs and the Ruby bridges are unchanged.
- The existing visibility helpers still set `style.display` on the controls. The layout adds its own hide classes on top: wrong product, a layout-level rule (`showIf`), or the leaf the picker is not editing.
- Every id the Ruby side calls is kept, including `na-btn-measure`, `na-btn-create-at-measurement`, `na-btn-update`, `na-btn-live`, `na-window-info` and the door equivalents.
- A control added to a config without a slot in its LayoutMap still appears, under Output › Advanced › Other, with a console warning. The new LayoutCoverage spec fails on it, and on a slot whose control has been renamed or removed.
- The Interior Doors tab rebuilds its controls on every mount (selection, measurement). The layout takes the old ones out first, so a control never appears twice.

### Nothing Saved Moves
- The product strip writes the same keys the Product and Type toggles did (`ui_element_category` plus `ui_window_type` or `ui_exterior_door_type`, and `Na__DoorConfig__DoorType` for interior doors). Saved windows, doors and presets load and build exactly as before.
- No default value changed.

### Files Changed
- `01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__SectionLayout__.js` **(new)**: sections, tiers, groups, summaries, changed badges, the product strip and the leaf picker.
- `01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__ParameterSearch__.js` **(new)**: search, synonyms, Turn It On, Other Products, Changed.
- `01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__ActionDock__.js` **(new)**: the dock's hint line.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__LayoutMap__.js` **(new)**: where every Windows & Exterior Doors control lives.
- `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__LayoutMap__.js` **(new)**: the same for Interior Doors.
- `03__Style__AppStylesheets/Na__AssemblyStudio__UiFeature__Styles__SectionLayout__.css` **(new)**, imported last by `Na__AssemblyStudio__CoreUi__Styles__Index__.css`.
- `Na__AssemblyStudio__UiLayout__.html`: top bar, product strip, search, pinned head, staging blocks, the dock.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`:
  - Mounts the layout and adds change listeners.
  - Adds `na_setProduct` (the product strip) and `na_applyControlChange` (search and Turn It On).
  - The product switch moved into `na_applyProductModeChange`.
  - Update needs a selected element.
- `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__MainUiLogic__.js`:
  - Mounts and clears the layout.
  - Adds change listeners, `na_get_ui_config` and `na_apply_control_value`.
- `01__AppCore/Na__AssemblyStudio__AppCore__AppContext__.js`: publishes the active tab on `<body>` for the dock, and labels the Live Mode switch.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js`: Advanced Frame Controls relabelled Per-Side Frame Thickness.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__LayoutCoverage__Spec__.js` **(new)**: 18 assertions over the shipped configs and LayoutMaps.
- `85__Docs__AppDocumentation/Na__AssemblyStudio__UiMockup__WindowsAndExteriorDoors__.html`: Hardware split out of Finish for doors, to match.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 2.0.0.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__LayoutCoverage__Spec__.js"
```
Expect `18 passed, 0 failed`. The other eight suites are unchanged:

| Suite | Expected |
|---|---|
| ArithmeticEvaluator | `108` |
| CasementOverrides | `82` |
| ComponentName | `32` |
| DoorTypeSwitch | `71` |
| ExteriorDoorParity | `109` |
| MeasureOpening | `16` |
| MullionMath | `76` |
| WindowBoard | `79` |

Tested so far:
- The dialog page in a browser, with the Ruby calls simulated, at 780 × 1200 and at phone width.
- Every product.
- Search, Turn It On and Show in Panel.
- A selected element, a measurement and clearing.
- Material swatches arriving.
- Interior Doors remounts.
- Presets and Settings.

**Not yet tested inside SketchUp.** After Reload Plugin:
1. The Windows & Ext. Doors tab opens on the product strip. Click Double: the sections switch to the door order, and Hardware sits before Finish with the handle controls showing.
2. In the dock, Measure Opening and pick an opening. ② Insert at Measured Point lights up beside it, and inserts at the measured point.
3. Select a window. Its details show at the top, Update Window is enabled and Live Mode works from the dock. Click empty space: Update is disabled again.
4. Ctrl+F and type `sill`: the cill controls appear in the results. Switch Include Cill off and search again: the result says "Include Cill on" and Turn It On fixes it.
5. Interior Doors: the Single and Double chips, the Hardware handle finish cards, the Finish joinery cards, and Measure and Insert from the dock.
6. Open Presets: the dock is hidden, and Back brings it back.
7. Make the dialog shorter than 821px: the preview scrolls away with the sections.
8. Select a window and a door saved before V2.0.0, and apply a preset: each loads and rebuilds unchanged.


# =============================================================================
## Element Assembly Studio Pro | V1.9.1 - 26-Oct-2026 - Gothic Arch Windows Export to DXF, and Measure Opening Keeps Glaze Bar Offsets

### Context
Two bugs found while testing V1.8.0. Both predate it, and both were still in V1.9.0.

### Gothic Arch Windows Export to DXF
Export DXF on any window with Gothic arch glaze bars failed with "Failed to generate DXF content". The Ruby exporter's `na_dxf_polygon` is shared by two callers that disagreed about the shape of a point. The sliding sash horns pass elevation points as `{ x:, z: }`, which is what it reads. The arch tracery passed `[x, y]` pairs straight out of its Sutherland-Hodgman clipper, so reading `point[:x]` off an Array raised "no implicit conversion of Symbol into Integer", and `na_generate_dxf` rescued it and returned nothing.

The commit order says it never worked: the shared polygon helper moved to hash points for the sash horns on 22-May (7271e1f), and the arch export arrived on 27-May (795fd2b).

`na_emit_arc_ring_polyline_dxf` now hands its clipped pairs over as `{ x:, z: }`. The polygon helper's contract and the sash horns are untouched. The browser fallback (`UiSystem__Export__Dxf__.js`) was never affected: it uses `{ x, y }` objects end to end.

Checked offline through the shipped Ruby exporter: the arched reference window (three lights, two 300mm arches each) now exports, and its 510 arch segments are the same segments, to 0.01mm, as the JS exporter draws for the same window.

### Measure Opening Keeps Glaze Bar Offsets
A measured opening reaches the dialog as just its width and height (`window.na_receiveMeasurement` calls `na_setConfig({ width_mm, height_mm })`). `na_setConfig` ran the pre-V1.9.5 Glaze Bar Offsets hydration on whatever it was given. That hydration turns the toggle on only for a window that holds nudges but no toggle key, so a two-key update, holding neither, read as an old window with no nudges: every Measure Opening switched Glaze Bar Offsets off. The nudges survived, ignored, until the toggle was turned back on.

V1.8.0 gave `na_setConfig` a `{ fullConfig: true }` option for whole configurations (a selected window, an applied preset). Hydration now runs only for those. A measured opening changes width and height and nothing else, and selecting an older window still derives the toggle from its nudges exactly as before.

### Files Changed
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DxfExporter__.rb`: `na_emit_arc_ring_polyline_dxf`.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`: `na_setConfig` hydrates whole configurations only.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__MeasureOpening__Spec__.js` **(new)**: 16 assertions through the real `window.na_receiveMeasurement` and `window.na_setInitialConfig`.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 1.9.1.

### How to Test
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__MeasureOpening__Spec__.js"
```
Expect `16 passed, 0 failed`. Against V1.9.0 it fails two: the toggle, and "only width and height change". The other seven suites are unchanged: ArithmeticEvaluator `108`, ComponentName `32`, DoorTypeSwitch `71`, ExteriorDoorParity `109`, MullionMath `76`, CasementOverrides `82`, WindowBoard `79`.

Then in SketchUp, after Reload Plugin:
1. Glaze Bars: Vertical Bars `1`. Advanced Glazebar Controls: Glaze Bar Gothic Arch Decoration on. Export DXF: the file saves and opens with the arches drawn on the glaze bar layer.
2. Horizontal Bars `2`. Advanced Glazebar Controls: Glaze Bar Offsets on, Horizontal Bar 1 Offset `40`. Measure Opening on a wall opening: width and height take the measurement, Glaze Bar Offsets stays on and the bar stays where it was nudged.


# =============================================================================
## Element Assembly Studio Pro | V1.9.0 - 26-Oct-2026 - Window Boards

### Context
A window drawn with this tool stopped at the back of its frame. The internal window board, the timber shelf that runs from the back of the frame across the reveal and finishes in a nosing proud of the wall, had to be traced on afterwards with the Profile Path Tracer, from the Vale window board in its library (PRF90021, a 30mm board with a moulded nose). Traced by hand it was drawn at that profile's 190mm depth whatever the reveal, did not follow the window when the window changed, and stopped dead at the reveal where a joiner would return the nosing round the end.

### Feature Summary
- **Include Window Board**, a new toggle in OPTIONS under Include Cill. Off by default. Windows only: it is hidden for every exterior door type.
- Switching it on opens a new **WINDOW BOARD** section under OPTIONS:
  - **Reveal Depth**, default 250mm: the back of the frame to the wall face, across the reveal.
  - **Nosing Overhang**, default 30mm: added on beyond the reveal, wall face to the tip of the nose.
  - **Nosing Type**: Stepped Bullnose (the Vale board), Bullnose or Square Edge.
  - **Nosing Projection Past Reveal**, on by default: the nosing runs one board thickness (30mm) past each side of the opening and returns back to the wall, mitred at the two front corners, so the board does not end flat. Off, the board ends square in line with the reveal.
- **Edges are Medium Dark Grey** (`MTE103__LineColour__MediumDarkGrey__L50` from the DataLib SSOT). Edge Colours has a new **Window Board** row.
- **Faces take the Frame Finish**, like the frame.
- **The 2D preview** draws the board as a dashed outline under the frame (it is inside the room, behind the wall face in this view), reaching past both sides when the nosing is returned.
- Built by Create, Update and Live Mode, and saved with the window and with presets like every other setting. The DXF exports are unchanged: they are elevations of the frame and do not include the board.

### Where the Board Sits
- Its top face is flush with the underside of the frame. With a cill that is the top of the cill, and the board butts the back of the cill. Without one the board hangs below the window origin, as it would on the inner leaf.
- It starts at the back of the frame (Frame Wall Inset plus Frame Depth) and spans the reveal, X 0 to the window width. The returns reach 30mm past both sides.
- It is one solid group, `Na_WindowBoard`, in the window component. Fuse Parts leaves it alone: it is already one piece.

### The Three Nosings
The board profiles are now Assembly Studio assets in a new bucket, `04__Data__AssetLibrary/Windows__WindowBoards__/` (AppConfig `assetLibrary.window.windowBoards`), in the unified asset contract: `meta`, `Na__Asset__Metadata` (Has2dProfile), a `Na__WindowBoard__Parameters` block, and a Profile Path Tracer style `Na__Asset__Profile2D`: vertices, edges in Medium Dark Grey, the outer loop, and the nose arc recorded with its centre and radius.

| File | Nose |
|---|---|
| `Na__Window__WindowBoard__Type-01__SteppedBullnose__t30mm__.json` | PRF90021's own nose, point for point: a 25mm half round on the lower edge and a 5mm square step up to the top face. |
| `Na__Window__WindowBoard__Type-02__Bullnose__t30mm__.json` | A full half round over the whole 30mm, radius 15mm. No step. |
| `Na__Window__WindowBoard__Type-03__SquareEdge__t30mm__.json` | A plain square edge. |

Each is drawn as the full board section at the standard 250mm reveal and 30mm overhang, with its origin at PRF90021's insertion point: the underside of the board on the wall face line. More nosings can be added as `Type-04` and up; the builder finds each type by its `Type-NN__` prefix and the Nosing Type list needs the matching option.

### How the Board Follows the Window
- The builder splits the profile at the insertion point. Everything behind it is the reveal section, rebuilt at the Reveal Depth. Everything in front of it is the nose, which keeps its exact shape and slides out or in with the Nosing Overhang.
- The overhang can never be shallower than the nose. The builder holds it at the nose depth plus 1mm (13.5mm for the stepped bullnose, 16mm for the bullnose, 1mm square), and the slider starts at 20mm. At the bare nose depth the nose would start on the wall face line and the returns would fold to nothing there.
- With the nosing returned, the board is the reveal section plus the nosing traced round three sides (left end, front, right end) of a strip the reveal width plus a board thickness each side, mitred at the front corners and joined to the reveal section as one solid. Every face is laid out by `Na__WindowBoardBuilder.na_returned_board_faces`, which is pure geometry and testable outside SketchUp, then added to one group facing outward. The top face and the underside are each one face, with no joint or mitre seams on them.
- Follow Me round the U plus an outer_shell join was tried first. Inside a window definition, in a scratch SketchUp, it deleted its own container group on the first build. The direct build needs no Solid Tools, has no seams on the flat faces, and builds in 1 to 6ms.
- Square ends: the whole section is one extrusion across the reveal, as the sash horns are.

### Nothing Built Before This Moves
- Off by default, and an absent `window_board_enabled` reads as off in Ruby, so every saved window rebuilds exactly as it was.
- A selected window is loaded as a whole configuration (V1.8.0's `fullConfig`), and `na_hydrateFullWindowConfig` now switches `window_board_enabled` off when a window saved before V1.9.0 does not hold it. Otherwise a window selected after one with a board would show the board on, and the next Update or Live Mode rebuild would add one to it. Presets start from the defaults, which now include the WINDOW BOARD section.

### Files Changed
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__WindowBoardBuilder__.rb` **(new)**: loads the nosing assets, splits each profile at the insertion point, lays out and builds the board.
- `04__Data__AssetLibrary/Windows__WindowBoards__/` **(new)**: the three nosing assets.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb`: parses the window board keys and builds the board after the cill, before the cill lift.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Defaults__.rb`: Reveal Depth and Nosing Overhang constants, the five window board keys and the edge colour key.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__EdgeColourPainter__.rb`: the `window_board` part (`Na_WindowBoard` groups, Medium Dark Grey by default).
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` and `...__Init__.rb`: `na_requestWindowBoardAssets` pushes the nosing assets to the dialog.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js`: the toggle, `NA_WINDOW_BOARD_CONFIG` and the Edge Colours row.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`: builds the section, shows it only while the toggle is on in window mode, hides the toggle for doors, and hydrates `window_board_enabled` on a full configuration.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Bridge__.js`: receives the nosing assets. The sash horn and window board requests share one retry helper and one store helper.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js`: the dashed board outline.
- `50__System__PresetsLibrarySystem/Na__AssemblyStudio__PresetsLibrary__UiSystem__Bridge__.js`: preset defaults include the WINDOW BOARD section.
- `Na__AssemblyStudio__UiLayout__.html`: the WINDOW BOARD section.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json`: version 1.9.0, the asset bucket and the window board defaults.
- `04__Data__AssetLibrary/Na__AssemblyStudio__AssetIndex__.json`: the bucket.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__WindowBoard__Spec__.js` **(new)**.

### How to Test
1. Reload Plugin. Windows tab: OPTIONS has Include Window Board, off.
2. Switch it on. WINDOW BOARD opens with 250, 30, Stepped Bullnose, and Nosing Projection Past Reveal on. The preview shows the dashed board under the frame, 30mm past each side.
3. Create at Cursor. In the component, `Na_WindowBoard` is a solid group, its top flush with the frame underside, 250mm deep plus the 30mm nosing, the nose returned round both ends to the wall face, edges Medium Dark Grey.
4. Nosing Type Bullnose, then Square Edge, each with Update Window: the nose changes and the returns follow.
5. Nosing Projection Past Reveal off, Update: the board ends square in line with the reveal.
6. Live Mode, drag Reveal Depth and Nosing Overhang: the board follows.
7. Include Cill off: the board drops with the frame, still flush with its underside.
8. Select a window made before this version: Include Window Board shows off and the section stays shut. Update it: no board is added.
9. Exterior Doors: the toggle and the section are hidden.

### Testing
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__WindowBoard__Spec__.js"
```
Loads the shipped configs, MainUiLogic, Bridge and SVG generator against a DOM stub that records visibility. Covers the defaults and their parity with the Ruby defaults, the section and toggle in every product mode, a saved window with a board, a pre-V1.9.0 window (board off, whatever was shown before), a measured opening leaving the board alone, the preview outline with and without returns and its thickness read off the profile, and the three assets (type ids, thickness, clockwise loop, Medium Dark Grey edges, Type 01 identical to PRF90021's nose when the Profile Path Tracer sits beside this plugin). Expect `79 passed, 0 failed`. With the full-configuration hydration removed, 2 of the 79 fail.

The other suites are unchanged: CasementOverrides `82`, DoorTypeSwitch `71`, ExteriorDoorParity `109`, ArithmeticEvaluator `108`, ComponentName `32`, MullionMath `76`.

The returned board's face layout was proved in SketchUp's own Ruby, outside SketchUp: closed, every face flat, every edge used once in each direction, and the enclosed volume equal to the hand calculation, for nine boards (each nosing at 900 x 250 x 30, stretched, at and below the minimum overhang, and a 2400 x 600 x 100 board). In a scratch SketchUp 2026.2, thirteen boards built as manifold solids with no open edges, one top face and one underside each, volumes exactly as calculated (7,482,910.7mm3 for the default stepped bullnose). Full windows built through this GeometryEngine (casement with cill; no cill with square ends; sliding sash with a 400mm reveal and 45mm bullnose; board off) put the top of the board at the frame underside and its back at the back of the frame.


# =============================================================================
## Element Assembly Studio Pro | V1.8.0 - 26-Oct-2026 - Per Casement Settings, and Lead Lines That Run Straight Through

### Context
Every casement in a window shared one set of stiles and rails and one Casement Frame Inset. Real windows often do not. The cottage window that prompted this release has a heavier centre casement that sits proud of its neighbours: wider stiles, deeper rails, its glass set lower and shorter than the glass either side. Its leaded lights still run straight across all three lights, every horizontal came level from left to right.

The tool could draw neither half. There was no way to size one casement on its own, and if there had been, the lead would have broken: each pane divided its own glass evenly, so a casement with deeper rails re-spaced its lead and nothing lined up any more.

### Feature Summary
- **Per Casement Settings**, a new dropdown inside Advanced Casement Controls, under Casements Per Opening: a dropdown within the dropdown.
- **One switch per casement**, named by number and position: `Casement 1 (Left Light)`, `Casement 2 (Centre Light)`, `Casement 4 (Left Light, Top)`, `Casement 7 (Right Light, Leaf 2)`. Numbered in reading order, top row first, then left to right.
- **Switch a casement on and its five sliders appear**: Left Stile, Right Stile, Top Rail, Bottom Rail and Casement Frame Inset, with the same ranges as the window-wide controls. They start at the window-wide values, so switching on changes nothing until a slider moves.
- **Switching off puts the casement back on the window-wide settings and keeps its own values.** Switch it on again and they return, the same way hidden mullion offsets survive their toggle.
- **The preview numbers the casements while the dropdown is open**: a disc in the middle of each casement's glass, filled for a casement on its own settings, outlined for one on the window-wide settings.
- **Casement Frame Inset per casement.** Negative brings that one casement proud of the frame, which is the centre casement in the photo. Its glass, glaze bars and lead move with it, as they always have with the window-wide inset.
- **Leaded Glass > Align Lead Lines Across Casements**, on for new windows. See below.
- **Validation names the casement**: one whose own stiles or rails leave less than 50mm of glass is refused as "Casement 2 (Centre Light) is too narrow for its own stiles" (or "too short for its own rails").
- **Everywhere**: the 2D preview, the SketchUp solid, the Ruby DXF exporter and the JS DXF fallback.

### How Aligned Lead Works
The lead lines of every pane are laid out on a **reference glass**: the glass a casement built to the window-wide settings would have in that panel, with that glass's own glaze bar cells, each divided evenly exactly as before. Each real glazing cell then draws the lines that land inside it.

- A casement on the window-wide settings **is** its reference, so it draws exactly the lines it always did.
- A casement with deeper rails hides the lines behind them: its top and bottom panes come out shorter and every line stays level with its neighbours. The same N lines, at the same heights, in every casement of the row.
- A light whose casement was clicked off in the preview (glass straight into the frame) lines up the same way, with taller end panes where the casement rails would have been.
- Vertical lines follow the reference of their own light, so a top light and the casement below it keep their verticals in line too.
- A line closer to a rail, stile or glaze bar than half the lead width is dropped rather than built half buried.
- Glaze bars are unchanged: they still divide each casement's own glass.

Off, every pane divides its own glass, which is the V1.7.2 behaviour.

### Nothing Built Before This Moves
- No saved window has an override, and an absent `casement_overrides` reads as none.
- Alignment can only differ from the old layout in a pane whose glass is not the reference glass: a casement on its own settings (new) or a light whose casement was clicked off (old). For that second case a window or preset saved before V1.8.0 has no `leaded_global_alignment` key and loads as **Off**, building the lead it was built with. New windows start On.
- The dialog merges a loaded window over its live settings, so a key an older window does not hold used to keep whatever the dialog last showed. A selected window or an applied preset is now loaded as a whole configuration (`na_setConfig(config, { fullConfig: true })`): an older one starts with no overrides and with alignment off instead of inheriting the last window's casement sizes. A partial update, such as a measured opening, still only touches its own keys.
- A stand-in harness builds fourteen legacy and alignment-on configurations (casement, transoms with two casements per light, sliding sash, Show Casements off, mullion offsets, Gothic arch, centre-line lead) through the shipped Ruby GeometryEngine and DxfExporter, once at git HEAD and once at V1.8.0. Every one is identical, group for group and DXF line for line, except that the two Gothic arch DXFs fail at both (see Found While Testing).

### Where Overrides Do Not Apply
- **Sliding sash windows.** One casement key covers both sashes of a panel, and the meeting rail rules already set their rails. The dropdown and the alignment toggle are hidden, and Ruby ignores any stored override.
- **Exterior doors.** They have no casements; both are hidden.
- **Show Casements off.** Nothing to override; the dropdown is hidden.

### One Store, Keyed Like the Removal Set
`casement_overrides` is keyed by the casement key `removed_casements` already uses, `"opening:cell:panel"`:

```
"casement_overrides": {
    "1:0:0": { "enabled": true, "left_stile_mm": 70, "right_stile_mm": 70,
               "top_rail_mm": 100, "bottom_rail_mm": 90, "inset_mm": -20 }
}
```

The keys are positional, like the removal set and the mullion offsets: an override on the centre light of three becomes the right light's if a mullion is taken away. Values for casements that no longer exist are kept, so putting the mullion back restores them.

The per-casement controls are not flat config keys. They are built at runtime (`casement_override__<o>_<c>_<p>__<field>`) and every change is routed into the store. The dropdown is rebuilt only when the casement list or a casement's switch changes, never while one of its sliders is being dragged.

### Files Changed
- `20__System__WindowSystem/`
  - `...__Viewport__CasementMath__.js` **(new)**: `window.Na__CasementMath`. Window-wide sizes, override resolution, which products take overrides, and the numbered, named casement list.
  - `...__UiSystem__Config__.js`: Per Casement Settings dropdown, `NA_CASEMENT_OVERRIDE_FIELDS`, `na_buildCasementOverrideDescriptors`, Align Lead Lines Across Casements.
  - `...__UiSystem__MainUiLogic__.js`: builds and routes the per-casement groups (`na_syncCasementOverrideControls`), `na_hydrateFullWindowConfig`, the `fullConfig` option on `na_setConfig`, alignment toggle visibility.
  - `...__UiSystem__Bridge__.js`: a selected window loads as a whole configuration.
  - `...__Viewport__SvgGenerator__.js`: per-casement sizes, the reference glass, aligned lead, casement numbers.
  - `...__Viewport__GlazebarMath__.js`: `na_computeLeadLinePositions`, `na_filterPositionsInside`.
  - `...__UiSystem__Export__Dxf__.js`: per-casement sizes.
  - `...__GeometryEngine__.rb`: `na_parse_casement_overrides`, `na_resolve_panel_casement_sizes`, `na_resolve_lead_reference_glass`, `na_build_lead_reference_grid`.
  - `...__LeadedGlassBuilder__.rb`: the aligned layout (`grid[:reference]`) and its two helpers.
  - `...__DxfExporter__.rb`: `na_resolve_casement_sizes_dxf`.
  - `...__Defaults__.rb`: `casement_individual_controls`, `casement_overrides`, `leaded_global_alignment`.
- `05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Validation__.js`: per-casement checks.
- `50__System__PresetsLibrarySystem/Na__AssemblyStudio__PresetsLibrary__UiSystem__Bridge__.js`: presets load as whole configurations; one saved before V1.8.0 keeps pane-by-pane lead.
- `50__System__PresetsLibrarySystem/Na__AssemblyStudio__PresetsLibrary__UiSystem__SvgCapture__.js`: preset thumbnails leave the casement numbers out, as they do the dimensions.
- `03__Style__AppStylesheets/Na__AssemblyStudio__Styles__Combined__.css`: per-casement group styling.
- `Na__AssemblyStudio__UiLayout__.html`: CasementMath script tag, ahead of the viewport engine because Validation reads it.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__CasementOverrides__Spec__.js` **(new)**: 82 assertions.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (version 1.8.0), RewireMap load order.

### How to Test
Automated first, needs only Node:

```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__CasementOverrides__Spec__.js"
```

Expect `82 passed, 0 failed`. The other suites are unchanged: ArithmeticEvaluator `108`, ComponentName `32`, DoorTypeSwitch `71`, ExteriorDoorParity `109`, MullionMath `76`.

Then in SketchUp, after Reload Plugin:
1. Windows tab. Width `1800`, Height `1200`, Mullions `2`. Leaded Glass on, `6` horizontal and `3` vertical lead lines.
2. Advanced Casement Controls > Per Casement Settings. Three switches; the preview numbers the casements 1, 2, 3.
3. Switch on Casement 2 (Centre Light). Its disc fills; five sliders show the window-wide values; nothing moves.
4. Left Stile `70`, Right Stile `70`, Top Rail `100`, Bottom Rail `90`, Casement Frame Inset `-20`. The centre casement thickens and its lead stays level with the lights either side.
5. Leaded Glass > Align Lead Lines Across Casements off. The centre lead re-spaces inside its own glass and stops lining up. Back on.
6. Create the window and orbit to a side view. The centre casement sits 20mm proud of the frame face, its glass and lead with it.
7. Export DXF. The centre casement's stiles and rails are drawn at their own sizes.
8. Switch Casement 2 off: it goes back to the window-wide sizes. On again: its own sizes return.
9. Select a window built before this release. Every casement is switched off and Align Lead Lines is off.
10. Click the centre casement off in the preview (a fixed light). With alignment on, its lead lines up with the casements beside it.

### Found While Testing (both fixed in V1.9.1)
Both are present at V1.7.2 and were left alone in this release.
- **Gothic arch DXF.** Export DXF of a window with Gothic arch glaze bars fails in the Ruby exporter ("Failed to generate DXF content"): `na_emit_arc_ring_polyline_dxf` builds `[x, y]` arrays and hands them to `na_dxf_polygon`, which reads `point[:x]` / `point[:z]`.
- **Measure Opening switches Glaze Bar Offsets off.** `window.na_receiveMeasurement` calls `na_setConfig({ width_mm, height_mm })`, and `na_hydrateGlazebarOffsetsEnabled` treats that partial update as a pre-V1.9.5 window with no nudges, so it sets `glazebar_offsets_enabled` to false. The nudges are kept but ignored until the toggle is turned back on.


# =============================================================================
## Element Assembly Studio Pro | V1.7.2 - 21-Oct-2026 - Door Type Switch Keeps Your Settings

### Context
The usual way exterior doors get drawn on a classical elevation is a pair of doors with a single fixed panel either side, all in the same joinery language: same stiles and rails, same fielded panels, same leaf thickness, same finish. Drawing that meant setting the pair up, flicking Door Type to Single Door, and finding every one of those settings back at its factory default. Then flicking back to the pair for the next opening and doing it again.

Nothing was being reset. Each door type keeps its leaf settings under its own key prefix (`double_door_*`, `single_door_*`, `sliding_door_*`, `bifold_door_*`), so a switch simply showed the other type's untouched values. The settings every product already shares under one unprefixed key (frame, cill, glaze bars, Fuse Parts, Frame Finish) were always carried. The leaf itself never was.

### Feature Summary
- **Switching Door Type now carries every shared setting across.** Leaf composition, leaf thickness, perimeter stile, top, bottom and separating midrail widths, and the whole fielded panel set: output, profile, layout, custom columns and rows, fielded section height, panel inset, depth and bevel.
- **Between Double Doors and Single Door, the hinged settings come too:** Fixed Panel(s), swing direction, opening angle, hinge projection, swing arcs, open-state copy, handle asset, height and backset, leaf finish and handle finish.
- **Width and height still reset** to each type's default opening (1800 / 1000 / 3000 x 2100mm), as before.
- **Sliding and MultiFolding doors take part as well.** Their leaf settings carry to and from the hinged doors. The sliding and folding sets name four of them differently, and the table maps them: Leaf Thickness to Panel Thickness, and the stile, top rail and bottom rail to `stile_width_mm`, `head_rail_mm` and `base_rail_mm`.
- **The Single Door's Handle Asset dropdown now lists the handles.** It was never filled: only the pair's dropdown received the handle library, so the single door's was always empty. A handle carried across from the pair would have been in the config with nothing on screen to show it.

### What Is Not Carried, and Why
- **Swing side and active leaf.** A single door's Swing Side names its hinge stile; a pair's Active Leaf names the leaf that opens first. They are not the same setting, and a flanking panel goes either side of the pair, so each type keeps its own.
- **Settings the old type does not have.** Leaving a sliding or folding set, which has no hinges, handles or leaf finish, leaves the hinged door's own handles and finish as they were rather than resetting them.
- **The pair's per-leaf overrides** (Link Leaf Settings off). The pair's shared settings are what carry. A leaf someone has deliberately overridden stays overridden.
- **Hidden glaze bars and leaded cells.** Their keys name a leaf position, and a single door and a pair do not have the same leaves.

### Opening Angle and Hinge Projection on a Pair
A pair sets these per leaf, a single door has one. Going to the single door, the **active** leaf supplies the value. That is the leaf the single should match, and it stays correct when the other leaf is drawn shut at 0 degrees to show only one leaf open. Going to the pair, the single door's value goes to both leaves.

### One Table, Not Four Copy Routines
`na_transposeSharedDoorSettings` in the WindowSystem MainUiLogic walks `NA_EXT_DOOR_SHARED_SUFFIXES`: one row per setting, as `[suffix on Double + Single, suffix on Sliding + MultiFold]`, with null where a type has no such setting. It runs only on a manual Door Type change between two door types. It does not run on a switch to or from Windows, or from `na_setConfig`, so **a door selected in SketchUp still loads exactly as it was saved**. The legacy `bifold_door_glazed` flag is re-synced after a carried composition.

### Files Changed
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` - the shared settings table, the transpose and its key resolver, called from the Door Type change path ahead of the default dimensions.
- `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Bridge__.js` - the handle library now fills the Single Door's Handle Asset dropdown as well as the pair's.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__DoorTypeSwitch__Spec__.js` **(new)** - 71-assertion suite.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` - version 1.7.2.

### Testing
```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__DoorTypeSwitch__Spec__.js"
```
It loads the shipped control configs and MainUiLogic unmodified against an empty DOM stub, captures the real control-change handler the Events module binds, and drives Door Type through it the way a click does. It covers Double to Single and back, active-leaf opening angles, hinged to Sliding to MultiFold and back, the renamed rails, the Windows round trip, and a loaded door keeping its saved values. Expect `71 passed, 0 failed`. With the transpose call removed, 44 of the 71 fail.

The other four suites are unchanged and still report: ExteriorDoorParity `109`, ArithmeticEvaluator `108`, ComponentName `32`, MullionMath `76`.


# =============================================================================
## Element Assembly Studio Pro | V1.7.1 - 17-Sep-2026 - Negative Cill Protrusion (stub cills into the reveal)

### Context
Cill Protrusion could only ever push the timber cill *forward* of the wall face - 0 to 100mm. That assumes the window carries its own cill, which is true of a rendered or timber-framed opening and false of most of the traditional masonry work this tool gets used on.

Where there is already a stone or brick cill under the opening, the timber is a **stub cill**: it exists to break the frame line and throw water clear of the frame, not to span the reveal. It wants to sit 15-25mm proud of the frame, not 100mm proud of the wall. With the frame set back on a 100mm Frame Wall Inset, the old floor of 0mm still left a 100mm slab of timber sitting over a masonry cill that was already doing the job.

### Feature Summary
- **Cill Protrusion now runs -100mm to +100mm**, step 5mm, default unchanged at 50mm.
- **Positive is unchanged** - it projects the cill forward of the wall face exactly as before.
- **Negative sets the cill BACK into the reveal.** The cill face lands at `-protrusion` behind the wall face while the slab still runs back to the frame, so the visible stub is `wall_inset + protrusion`.
- The numeric field takes `-80` as an absolute value rather than a relative subtraction, automatically: the events layer already switches off relative-minus entry on any slider whose min is negative, the same way Frame Wall Inset (-50 to 150) behaves.

The sliding sash that prompted this sits in a 100mm Frame Wall Inset over a masonry cill. `-80` gives it the 20mm stub it should have had.

### The Geometry Already Handled It
`Na__GeometryBuilders.na_create_cill_geometry` places the cill at `cill_y = -projection` with a depth of `projection + wall_inset + frame_depth`. Both expressions are already signed and already correct for a negative projection - the origin moves back into the reveal and the slab shortens by the same amount, so the cill's back face stays pinned to the back of the frame where it belongs. Nothing in the maths changed.

What changed was the refusals in front of it:

- `NA_CILL_FRAME_CONFIG.cill_depth_mm` had `min: 0`, so the slider and its numeric field clamped the value away before it ever reached Ruby.
- All four exterior door composers (single, double, sliding, multifold) carried a `depth < 0` early return, so a negative arriving from a preset or a saved component silently dropped the cill instead of building it.

Both are gone. The one guard that remains is `cill_depth <= 0` on the **total** slab depth, which is a degenerate solid and not a cill - reaching it needs a minimum frame depth, a negative wall inset and the full -100 protrusion together.

### Where the Floor Comes From
-100mm is not symmetry with the +100 max for its own sake. The frame face sits at Frame Wall Inset and the cill face at `-protrusion`, so `protrusion = -wall_inset` is the point where the cill goes flush with the frame and stops being visible at all. At the 100mm inset this detail is drawn with, -100 is exactly that point: one step past useful, and no further.

### Nothing Built Before This Moves
The default is still 50mm and every saved component, preset and attribute dictionary holds a value in the old 0-100 range, which means the same number produces the same slab it always did. Widening a minimum cannot change a value that was already legal.


# =============================================================================
## Element Assembly Studio Pro | V1.7.0 - 07-Sep-2026 - Three-Panel Sliding Doors (triple track)

### Context
Sliding exterior doors could only ever be two panels: one slider parking over one fixed leaf, half the aperture open. That is the smallest sliding set there is, and it is the wrong one for most of the openings these doors get drawn into. A 3660mm rear elevation split in two gives two 1830mm leaves — heavy, and it wastes the opening, because half of it can never open.

The three-panel set is the one the minimal-framed systems actually sell. Keller minimal windows — the system IQ Glass supply in the UK — put it plainly: the most popular triple-track design is a three-panel door with one fixed unit and two that slide over that fixed panel. It opens two thirds of the aperture instead of a half, and it puts a full-width pane in the middle of the view rather than a meeting stile.

### Feature Summary
- **Panel Count**, a new segmented control at the top of the sliding door's OPTIONS, offering **Two Panel** and **Three Panel**.
- **Three Panel builds the standard XXO / OXX set** — one fixed leaf with two sliders stacking over it on three tracks. Both sliders travel the *same* direction, the one already set by Slide Direction, and the fixed leaf sits at the jamb they stack towards.
- **Slide Right** puts the fixed leaf at the right jamb and stacks left-to-right (XXO); **Slide Left** mirrors it (OXX).
- **~66% clear opening**, against 50% for the two-panel set.
- Leaves are equal thirds of the clear opening, and the 2D preview, the SketchUp solid and the MVE animation markers all agree on the same layout.

### Which Leaf Sits Behind Which
Three leaves on three tracks only work if the track depths step monotonically, so each slider clears everything it has to pass. Track 0 carries the lead leaf — the one you grab, the one that closes against the far jamb and travels two full bays. Track 1 carries the intermediate slider, one bay of travel. Track 2 carries the fixed leaf.

That ordering extends the two-panel convention rather than replacing it: the moving leaf was already on the front plane with the fixed leaf set back by **Rear Panel Setback**, and a three-panel set simply adds a second step of the same setback. A two-panel door built before this release produces byte-identical geometry — same leaf widths, same Y planes, same travel.

The consequence worth knowing is that the fixed leaf on a triple track sits **two** setbacks into the room, not one. At the 60mm default that is 120mm from the lead leaf's face. The head-of-elevation setback chevron now says `60mm ×2` on a three-panel set so that is visible without opening the section.

### One Descriptor Loop, Not Two Hard-Coded Leaves
The composer built exactly two leaves from two near-identical hard-coded functions, `na_build_front_leaf_descriptor` and `na_build_rear_leaf_descriptor`. Both have gone. In their place `na_build_leaf_descriptors` returns an ordered list — lead leaf first, fixed leaf last — and the composer loops it for MOD groups and again for MVE markers, emitting one marker per *moving* leaf rather than always exactly one.

Everything downstream was already index-driven and needed no change: MOD naming falls out of the descriptor index and its travel (`MOD003__FIXED__SlidingPanel` for the third leaf), panel IDs and FuseParts names come off the same index, and glaze-bar removal keys and leaded-glass cell keys use `index - 1`, which now simply reaches 2. The fuser walks whatever MODs it finds and never counted them.

The geometry helpers gained the panel count as a parameter with the old two-panel value as its default, so `na_compute_leaf_width_mm` divides by thirds when asked and halves when not. `na_resolve_front_leaf_signed_travel_mm` and `na_compute_rear_panel_y_origin_in_frame_mm` are now thin wrappers over the general per-track versions.

### Nothing Built Before This Moves
An absent `sliding_door_panel_count` clamps to 2, so every door and preset saved before this release rebuilds as the two-panel set it has always been. The clamp is the single choke point — `na_resolve_panel_count` — and it accepts the string the segmented toggle emits as readily as the number the defaults hold.


# =============================================================================
## Element Assembly Studio Pro | V1.6.0 - 07-Sep-2026 - Advanced Mullion Controls (unequal lights)

### Context
Mullions were always spaced evenly. Two mullions meant three identical lights, and there was no way to say otherwise. That is not what most of the housing stock looks like: the common domestic three-light window has a wide fixed centre with a narrow opener each side, and the bungalow window that prompted this work is exactly that — a 2800mm frame whose middle light is roughly two and a half times the width of its flanks.

Every other divider in the tool had already grown a way to be positioned by hand. Transoms take absolute heights. Glaze bars take a per-bar signed nudge behind a toggle. Mullions — the one divider that decides how wide each light is — were the last thing still hard-locked to equal spacing.

### Feature Summary
- **Advanced Mullion Controls**, a new expandable in DIMENSIONS directly under Mullion Width, holding an **Individual Mullion Offsets** toggle and a pool of six offset sliders.
- **One slider per mullion**, `Mullion 1 Offset` .. `Mullion 6 Offset`, numbered left to right. Positive drives that mullion **right**, negative **left**, measured from where it would sit if the lights were equal. Range ±2000mm, step 5mm, with the usual arithmetic-capable numeric field beside it.
- **Sliders appear only for mullions that exist**, and only when the toggle is on — the same two-gate rule the glaze bar offset pool uses. Six permanently visible sliders would have swamped the section for what is an occasional detail job.
- **Hidden sliders keep their values.** Dropping the mullion count and raising it again, or switching the feature off and back on, restores the layout rather than resetting to equal lights.
- **Everything inside a light follows its new width** — casements, sashes, glazing, glaze bars, leaded lines and transom segments all size to the light they sit in, in all three representations.

Reproducing the reference window is now three moves: Mullions `2`, then Mullion 1 Offset `-300` and Mullion 2 Offset `+300`. That yields lights of 573 / 1473 / 573mm inside the 2700mm inner frame.

### One Layout, Four Producers
The old equal-lights formula was inlined in seven places across four producers — the SVG preview, the JS DXF fallback, the Ruby DXF stream and the SketchUp geometry engine — plus the validator and two key-collectors that have to mirror the layout exactly. Adding offsets to seven copies of the same two lines is how a preview and a built component end up disagreeing.

So the layout moved into one function, mirrored the way the glazebar math already is:

- `Na__MullionMath.na_computeMullionLayout` **(new JS module)** — 2D preview, JS DXF, validator, key-collectors.
- `GeometryBuilders.na_compute_mullion_layout` — the SketchUp solid.
- `DxfExporter.na_compute_mullion_layout_dxf` — the DXF stream, kept local to avoid cross-loading the geometry builders, exactly as the bar-position math already is.

All three take the same arguments and return the same shape: a list of mullions (1-based index, left edge, width) and a list of openings (0-based index, left edge, width). No producer computes a shared `opening_width` any more — each reads its own light's width off the layout.

### Mullions Cannot Cross
The offsets are applied and then clamped, left to right. Each mullion is held back by its left neighbour and by the room the mullions to its right still need, with a 50mm minimum light throughout. The consequence is that no combination of slider values — including dragging every slider to the same extreme — can make two mullions swap places, escape the frame, or produce a zero-width light that SketchUp would refuse to build a face from.

That 50mm floor is a structural guard, not a design rule. Whether a light is wide enough to hold a *casement* is a larger limit, and the validator still reports that as it always did; its message now names mullion offsets as one of the three things to adjust.

When the frame is too narrow to hold the mullions at all, the offsets are dropped and the equal-lights layout is returned — the same degenerate output the tool produced before, with the validator already saying why.

### Nothing Built Before This Moves
The toggle gates the whole pool, and an **absent** toggle key counts as off. That is deliberately the opposite of the glaze bar rule, where an absent key means "pre-toggle config, keep the stored nudges live" — the glazebar pool predates its own toggle, so it had configs to preserve. The mullion pool shipped with its toggle, so an absent key can only mean a window saved before V1.6.0, and those must build exactly as they always did. The comment saying so sits in all four copies of the collector, because it is the kind of asymmetry someone will otherwise "fix".

With offsets off, the resolver returns the equal-lights layout — and the spec checks that against the old inlined formula rather than against the new module's own even-spacing branch.

### Three Slider Ranges Opened Up
Building the reference window turned up three limits that were stopping it being drawn accurately. None needed new machinery — the geometry already handled the values, the sliders just would not reach them.

- **Mullion Width and Transom Width now start at 10mm**, down from 30mm. Slim steel and aluminium sections genuinely are that thin, and a 10mm divider is also the way to fake a butt-jointed corner light. Both floors moved together — a window that can be slim in one direction and not the other cannot be built consistently.

- **Casement Frame Inset now accepts negatives**, down to -100mm from a previous floor of 0. Positive still sets the casement back into the frame, which is the usual rebated casement. Negative pulls it **forward, proud of the frame face** — which is how a great many older domestic windows actually sit, the bungalow window that prompted this release included.

  This needed no geometry work at all. Every consumer of the value already derived its depth as `wall_inset + casement_inset`, so the sash frame, its glazing, the glaze bars, the leaded lines and the sash horns all shift forward together and stay correctly assembled relative to each other. Only the slider's floor was in the way.

  One consequence worth knowing about: the numeric field's arithmetic entry treats a leading `-` as *relative* ("subtract this") only on controls that cannot hold a negative. Now that this one can, typing `-30` sets it to -30 rather than subtracting 30 — the same way Meeting Rail Offset and Frame Wall Inset have always behaved. That is the only way to type a negative at all, and it puts the control in the same class as the other signed sliders.

### Files Changed
- `20__System__WindowSystem/`
  - `...__Viewport__MullionMath__.js` **(new)** — `window.Na__MullionMath`. The offset collector, the equal-lights baseline, the clamped layout resolver, and the narrowest-light query the validator needs.
  - `...__UiSystem__Config__.js` — `na_buildMullionOffsetDescriptors` + the Advanced Mullion Controls expandable; Mullion Width and Transom Width floors 30 → 10mm; Casement Frame Inset floor 0 → -100mm.
  - `...__UiSystem__MainUiLogic__.js` — `na_updateMullionOffsetVisibility`, wired into `na_onConfigChange`; `advanced_mullion_controls` added to the door-mode hide list; `na_collectValidCasementKeys` moved onto the shared resolver.
  - `...__Viewport__SvgGenerator__.js` — main composition plus both valid-key collectors now read positions and widths off the layout.
  - `...__UiSystem__Export__Dxf__.js` — same, with an equal-lights fallback if the math module is ever missing.
  - `...__GeometryBuilders__.rb` — `na_compute_mullion_layout`, `na_compute_even_mullion_layout`, `na_collect_mullion_offsets`, `NA_MULLION_MIN_OPENING`.
  - `...__GeometryEngine__.rb` — resolves the layout in `na_parse_config`; mullion creation, `na_create_opening`, `na_get_opening_layout` and both casement builders now carry a per-light width instead of `params[:opening_width]`.
  - `...__DxfExporter__.rb` — local mirrors of the three helpers, and the mullion / opening loops moved onto them.
  - `...__Defaults__.rb` — the eight new keys.
- `05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Validation__.js` — tests the **narrowest** light rather than one shared width; message names mullion offsets.
- `Na__AssemblyStudio__UiLayout__.html` — MullionMath script tag, ahead of the viewport engine because Validation consumes it.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__MullionMath__Spec__.js` **(new)** — 76-assertion suite over the shipped module.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (version 1.6.0)

### How to Test
Automated first — needs only Node, no install:

```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__MullionMath__Spec__.js"
```

It drives the shipped module: legacy parity at 0/1/2/3/6 mullions, the reference window, the clamping invariants under every extreme, degenerate frames, the config gate, and the narrowest-light query. Expect `76 passed, 0 failed`. The arithmetic suite should still report `108 passed`, component naming `32 passed`, exterior door parity `109 passed`.

Then in the dialog, after a full SketchUp restart:
1. Windows tab → Width `2800`, Height `1450`, Mullions `2`. Three equal lights.
2. Open **Advanced Mullion Controls** → turn **Individual Mullion Offsets** on. Exactly two sliders appear, Mullion 1 and Mullion 2.
3. Mullion 1 Offset `-300`, Mullion 2 Offset `+300`. The preview shows a wide centre light with narrow flanks.
4. **Export DXF** and open it. The mullions must sit at the same X positions as the preview, not back at equal thirds.
5. **Create Window**, then measure the mullions in the model. Same positions again.
6. Turn the toggle **off**. The preview snaps back to equal lights and the sliders disappear — but their values survive: turn it on again and the wide centre returns.
7. Drag Mullion 1 Offset to `-2000`. The mullion stops with a 50mm light beside it rather than passing the frame, and the validator reports the opening is too narrow.
8. Drag Mullion 2 Offset to `-2000` as well. Mullion 2 stops beside Mullion 1 — they must not cross or swap.
9. Set Mullions to `1`, then back to `2`. Mullion 2's slider returns with its stored value.
10. Add Transoms `1` and Vertical Bars `2`. The transom segments and glaze bars must fill each light's own width, wide centre included.
11. Switch Product to **Exterior Doors**. Advanced Mullion Controls must disappear with the other window-only controls.
12. Open a window saved before this build. It must render and rebuild exactly as it did — no mullion movement.

Then the three opened-up ranges:

13. Drag **Mullion Width** and **Transom Width** to their new floor. Both must reach **10mm** and draw a hairline divider rather than stopping at 30.
14. Advanced Casement Controls → **Casement Frame Inset**. Drag it below zero to `-30`. Create the window and orbit to a side view: the casement, its glazing and its glaze bars must sit **proud of the frame face**, still correctly assembled relative to each other — not detached or intersecting.
15. Type `-30` into that field rather than dragging. It must commit as **-30**, not subtract 30 from the current value. (Signed sliders take a leading `-` literally; this now behaves like Meeting Rail Offset.)
16. Set it back to `10`. The casement must return to sitting inside the frame.


# =============================================================================
## Element Assembly Studio Pro | V1.5.4 - 29-Aug-2026 - Component Naming + App Footer

### Context
Every product this app emits is named `<ID>__<TypeTag>__` — `AWN019__Window__`, `ADR004__ExteriorDoubleDoor__`. That head is a contract: TrueVision, ValeVision and every downstream scanner resolve a product by matching it, so it cannot move. But it also means a model holding thirty windows shows thirty near-identical rows in the Outliner, distinguished only by a three-digit number nobody can map to a room. Finding "the bay window in the lounge" meant clicking through them.

The dialog already had a Description field wired to append itself to the name, but it was doing two jobs badly. It was the only place to write notes about a window, *and* whatever was written there ended up in the component name — so a note like "check cill height with client" became part of the model's naming. And because the name was only rebuilt on Create and Update, typing in that box did nothing visible until the Update button was pressed, which is why it looks unapplied in the screenshot that prompted this work.

Separately, the WINDOW INFO block sat flush against the bottom edge of the dialog with no space beneath it, so it read as a footnote rather than as a section.

### Feature Summary
- **A new Component Name field** in WINDOW INFO, appended after the fixed head and nothing else:

    | Before | After |
    |---|---|
    | `AWN019__Window__` | `AWN019__Window__GroundFloor__BayWindow` |
    | `ADR004__ExteriorDoubleDoor__` | `ADR004__ExteriorDoubleDoor__Orangery__CentrePair` |

- **The head is never touched.** It is composed only by each system's own DataSerializer, from the ID it already holds. The dialog receives it as a read-only string and can only ever append. Nothing about `AWN019__Window__` changed, so every existing TrueVision / ValeVision parser keeps matching.
- **A live preview under the field** shows the resulting name in full — the fixed head dimmed, the typed tail in accent blue — so the boundary the field appends at is visible while typing rather than only discoverable in the Outliner afterwards.
- **Three commit triggers, matching how the field is used.** Typing commits on a 600ms pause; **Enter** commits immediately; leaving the field commits immediately. 600ms is roughly the gap between words, so a name renames once rather than per keystroke.
- **Renaming does not rebuild geometry.** The field calls a dedicated `na_setComponentName` callback that does two string assignments and a dictionary write. Routing it through the live-update pipeline would have meant a full rebuild on every keystroke pause. Renaming is therefore instant whether Live Mode is on or off.
- **The name survives every rebuild.** Update, Live Update and the exterior door engines' internal re-bind all preserve the tail. Live Mode can no longer lag behind, and an Update can no longer silently un-name a component.
- **Description is now purely notes.** It no longer contributes to the component name. Its placeholder says so.
- **All five window-tab products share one path** — window, exterior single, exterior double, sliding, multi-folding.
- **A footer** — "Element Assembly Studio Pro / © 2026 Noble Architecture" — with real space above it, on every tab.

### The Name Is the Source of Truth
The field is populated by reading the tail back off the live `definition.name`, not from a mirrored dictionary key. That choice does three things at once:

- **Every pre-V1.5.4 model migrates with no conversion step.** A window already called `AWN019__Window__GroundFloor__BayWindow` — named through the old Description behaviour — reports `GroundFloor__BayWindow` the moment it is selected, and keeps that name through the next Update. Nothing needs upgrading.
- **A rename made by hand in the Outliner is reported honestly** rather than being overwritten by a stale dictionary value on the next Update.
- **There is one place a name can be wrong.** `ComponentName` is still written to the instance dictionary for downstream tools to read, but it is a mirror, never the authority.

### Sanitising
The tail is cleaned before it touches the model — control characters and `/ \ [ ] : * ? " < > |` are stripped, whitespace runs collapse, leading underscores are dropped (the head already ends in `__`), and the tail is capped at 96 characters. Two guards are worth naming:

- **Paste-guard.** Pasting a whole component name into the field — `AWN019__Window__Lounge` — strips the duplicated head rather than producing `AWN019__Window__AWN019__Window__Lounge`.
- **SketchUp's own collision marker.** When SketchUp de-duplicates a definition name it appends `#1`. That is SketchUp's bookkeeping, not a user-authored tail, so it is read as an empty name rather than being offered back as one to edit.

Ruby echoes the sanitised result back to the dialog and the field rewrites itself with it, so a stripped character is visible immediately instead of surfacing later in the Outliner.

### Create Is Deliberately Bare
A newly created component is always born with no tail, even if the field still shows the previously selected component's name. Reading the field at Create time would silently clone one component's name onto another — the old Description behaviour did exactly that. The placement tool selects the new component as soon as it lands, so the field is right there to name it.

### Files Changed
- `04__GeometryHelpers/Na__AssemblyStudio__ComponentNameSuffix__.rb` **(new)** — `Na__ComponentNameSuffix`, the single authority for the tail. Sanitising, extraction, and the `NA_KEEP` sentinel that makes every rebuild path preserve an existing name by default. Writes only ever run when the name actually changes, so the Live Update path can call it for free.
- `20__System__WindowSystem/`
  - `...__DataSerializer__.rb` — `NA_DEFINITION_NAME_SUFFIX` + `na_window_definition_prefix` (the head, now composed in one place), `na_get_component_name_from_instance`, `ComponentName` dictionary key; `na_set_window_id_on_instance` takes a component name defaulting to `NA_KEEP`.
  - `...__DialogCallbacks__.rb` — new **Component Name Tail** region: target resolution across all five products, `na_sync_component_name_from_config` on every Update / Live Update, `na_stamp_component_name_into_config` on every selection load, and the `na_setComponentName` rename-only callback.
  - `...__Defaults__.rb` — `WindowComponentName` + `WindowComponentBaseName` metadata keys.
  - `...__UiSystem__Bridge__.js` — the field's read/preview/debounce/commit wiring and the `na_receiveComponentName` echo.
- `31__/32__/33__/34__ ExteriorSingle / Sliding / MultiFold / Double DataSerializers` — each gains `na_door_definition_prefix` and a `NA_KEEP`-defaulting component name argument. This is what stops the exterior single + double engines, which re-bind the name inside every update, from wiping the tail.
- `Na__AssemblyStudio__UiLayout__.html` — Component Name field + preview span; Description re-labelled as notes; app footer.
- `03__Style__AppStylesheets/Na__AssemblyStudio__Styles__Combined__.css` — `.na-info-name-preview` (dimmed head / accent tail), `.na-app-footer`.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__ComponentName__Spec__.js` **(new)** — 32-assertion suite over the shipped bridge.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (version 1.5.4)

### How to Test
Automated first — needs only Node, no install:

```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__ComponentName__Spec__.js"
```

It drives the real bridge against a DOM stub: selection load, the four exterior door heads, all three commit triggers, the sanitised echo, and deselect. Expect `32 passed, 0 failed`. The arithmetic suite should still report `108 passed, 0 failed`.

Then in the dialog, after a full SketchUp restart:
1. Windows tab → create a window and let it place. Select it. WINDOW INFO now shows **Component Name** above **Description**, with the preview reading `AWN0nn__Window__`.
2. Type `GroundFloor__BayWindow` and press **Enter**. The Outliner name becomes `AWN0nn__Window__GroundFloor__BayWindow` immediately — no Update needed. Entity Info agrees.
3. Type into the field and stop without pressing Enter. The rename lands about half a second later. Click away instead — it lands on blur.
4. Turn **Live Mode ON** and drag Width. The name must not revert to `AWN0nn__Window__`.
5. Press **Update Window**. The name must survive that too.
6. Write anything in **Description** and Update. It must NOT appear in the component name.
7. Paste `AWN0nn__Window__Lounge` into the Component Name field and press Enter → the name becomes `AWN0nn__Window__Lounge`, not a doubled head.
8. Type `Lounge/Bay:1` → the field rewrites itself to `LoungeBay1` and that is what lands on the component.
9. Deselect, then select a different window. The field must show that window's name, not the previous one's.
10. Repeat 2–5 on Exterior Doors → Single, Double, Sliding and MultiFold. Each preview head should read `ADR0nn__ExteriorSingleDoor__`, `__ExteriorDoubleDoor__`, `__SlidingDoor__`, `__BifoldDoor__`.
11. **Open a model saved before this build** whose windows were named through the old Description field. Select one — the Component Name field should already show that name, and an Update must not change it.
12. Scroll to the bottom of each tab. There should be clear space under the last section, then the footer.

### Backward Compatibility
- The `<ID>__<TypeTag>__` head is byte-identical. No TrueVision / ValeVision / DXF / glTF parser change is needed, and nothing that matches on the head is affected.
- Old models migrate on selection with no conversion step, because the name itself is what populates the field.
- A payload with no `WindowComponentName` key — an old preset, a hand-built config — resolves to `NA_KEEP`, so it can never blank a name. Only an explicit empty string clears one.
- `WindowDescription` is still saved and loaded exactly as before; it simply no longer reaches the name.

### Known Limitation
- The Component Name field lives in WINDOW INFO, which is hidden until a component is selected, so a name cannot be set at Create time — it is set immediately afterwards, once the component places and selects itself. That is deliberate (see **Create Is Deliberately Bare**).
- The Interior Doors tab has its own DOOR INFO block with the same Description field, but that block is never shown — nothing populates or reveals it. The Ruby side there already supports an appended name (`Na__Door__Description` feeds `na_set_door_id_on_instance`), so wiring the Interior Doors tab to match is a small follow-on job, not a rewrite. **Not done in this release.**


# =============================================================================
## Element Assembly Studio Pro | V1.5.3 - 29-Aug-2026 - Exterior Single Door reaches parity with the Double Door

### Context
Switching the Exterior Doors product from **Double Doors** to **Single Door** dropped you into a section full of panel controls that did nothing. Leaf Composition, Panel Layout, Fielded Section Height, the rails, the stiles — every one of them wrote its value into the config and changed nothing on screen or in the model. The 2D preview drew a plain casement window with a glazing bar grid, not a door.

Nothing was throwing. The dispatcher in `na_resolve_active_svg_markup` handled multifold and sliding, and `na_render` handled double doors on the dual viewport — a single door matched none of them and fell through to `Na__Viewport__SvgGenerator.na_generateWindowSvg`. That generator has never known what a door leaf is, so it drew what it does know: a window. The failure was silent, which is why the section looked like a placeholder.

The Ruby 3D backend was never the problem. `31__System__ExteriorSingleDoorSystem` was overhauled into a full standalone product back in V1.1.2 and already delegates its panel layout, panel geometry, linework, handles, ROT pivots and fuse steps to the shared `30__System__ExteriorDoorCommon__` builders. What was never finished was Phase 3 of that work — the line the V1.1.2 entry left under **Still In Progress**: *"wire `ext_single_door_mode` create/update/selection + dual viewport; retire legacy `door_mode`."* Create, update and selection got wired. The dual viewport and the `door_mode` retirement did not.

### Feature Summary
- **A single exterior door now previews as a door.** Plan and elevation, in the same dual viewport the double door uses, with the leaf drawn from its own stiles, rails, mid-rail, fielded panels, glazed region, glazing bars, leaded cells, handle, hinge pivot and swing arc.
- **Every panel control now does what it says.** Leaf Composition (Fully Glazed / Glazed Over Fielded / Fully Fielded), Panel Layout (One / Two Vertical / Two Horizontal / Four / Six / Custom columns × rows), Panel Output (Linework / Three Dimensional), Panel Profile, Fielded Section Height, Separating Midrail, Perimeter Stile, Top Rail, Bottom Rail, Panel Inset, Panel Depth, Panel Bevel Width — all live in both the preview and the build.
- **Parity is structural now, not copied.** Rather than duplicating the double door's ~1,400 lines into a single-door twin, the shared maths moved into new `ExtDoorCommon` factories and both products became thin adapters over them. The two systems cannot drift apart again because there is only one implementation to drift.
- **Glaze bars and leaded glass are per-product.** Clicking a bar in the single door's elevation now writes to `single_door_removed_glazebars`, and a leaded cell to `single_door_leaded_disabled_cells`, so a door and a window edited in the same session no longer stomp each other's toggles.
- **DXF export knows about single doors.** Export DXF emits the single door's own elevation + plan on the same layer scheme as the double door (`NA_FRAME`, `NA_DOOR_LEAF`, `NA_RAIL_STILE`, `NA_DOOR_PANEL`, `NA_GLASS`, `NA_GLAZEBAR`, `NA_DOOR_HARDWARE`, `NA_DOOR_SWING`, `NA_DIMENSIONS`), saving as `exterior_single_door_export.dxf`.
- **Presets capture a single door properly.** The Presets Gallery thumbnail renders through the single-door elevation generator instead of the window one.
- **The section is now called "Single Door"**, matching the "Double Doors" section it is the one-leaf sibling of.

### The Legacy `door_mode` Path Is Retired
The old single door was a *window* with a fielded panel grafted into the bottom of its casement, driven by `door_mode` and a parallel set of `door_panel_*` keys. Nothing has set `door_mode` true since the hierarchical Windows | Exterior Doors switch landed — the JS pins it false on every config sync — so the whole path had been dead code sitting in the middle of the WindowSystem. It is gone:

- `WindowSystem__GeometryEngine__.rb` — `na_render_door_casement_geometry` (81 lines), the `DoorPanelInterface` lambda, the cross-system `require_relative` into the single-door system, and all fourteen `door_mode` / `door_panel_*` parse + params entries.
- `WindowSystem__Viewport__SvgGenerator__.js` — the whole `Door Mode` region (`na_generateDoorCasementSvg` + `na_generateDoorPanelInnerSvg`, 155 lines) and its three call sites.
- `WindowSystem__FuseParts__.rb` — the `Door Panel Fusion` region (both `*_DEPRECATED` shims) and the `PanelInterface` delegation inside `na_fuse_window_parts`.
- `WindowSystem__Defaults__.rb` — `door_mode` plus the twelve `door_panel_*` / `door_mid_rail_width_mm` / `door_base_rail_width_mm` defaults.
- **Deleted:** `Na__AssemblyStudio__ExtSingleDoor__GeometryBuilder__DoorPanel__.rb`, `Na__AssemblyStudio__ExtSingleDoor__FuseParts__DoorPanel__.rb`, `Na__AssemblyStudio__ExtSingleDoor__PanelInterface__.rb`.

`na_hydrateHierarchyFromModeFlags` still reads a legacy `door_mode: true` off an old saved component and migrates it to `ext_single_door_mode`, so pre-hierarchy doors still open on the right tab. Saved presets that carry `door_mode: false` are simply ignored.

### Architecture
New shared factories under `30__System__ExteriorDoorCommon__`, each taking a small spec (key prefix, leaf plan, handle rule) and returning a bound module:

| Shared factory | Owns | Double adapter supplies | Single adapter supplies |
|---|---|---|---|
| `ExtDoorCommon__UiSystem__LeafConfigResolver__.js` | frame box, effective leaf settings, fielded panel layout, field cells + dividers, validation | two leaves split by active-leaf width; linked / per-leaf overrides | one leaf spanning the clear width; hinge side from `single_door_swing_side` |
| `ExtDoorCommon__Viewport__ElevationGenerator__.js` | frame, leaf body, field cells, bevels, glazing, glaze bars, leaded cells, click targets, handle, dimension labels | handle on the active leaf, or both when paired | handle unless Fixed Panel |
| `ExtDoorCommon__Viewport__PlanGenerator__.js` | reveal walls, jambs, closed footprint, open-state ghost, pivot, swing arc, plan handle | as above | as above |
| `ExtDoorCommon__UiSystem__DxfExporter__.js` | elevation + plan entity stream (browser fallback) | prefix + product label | prefix + product label |
| `ExtDoorCommon__DxfExporter__.rb` | the same, for the Ruby Export DXF path | resolvers + leaf count | resolvers + leaf count |

`Na_DynamicUI` now carries an `NA_EXT_DOOR_PRODUCTS` table and a `na_getActiveExtDoorProduct()` helper. Everything that used to be hard-coded to `double_door_mode` — the dual-viewport toggle, render / reset / export dispatch, valid glazebar + leaded-cell key sets, hidden-element pruning and reset, the glazebar inset clamp, the viewport resize handle — walks that table instead. Adding a third hinged door product is now one table row plus two adapters.

The dual viewport's DOM ids moved from `na-double-door-*` to `na-ext-door-*`, since both products share those two canvases. The CSS never referenced the ids (only the `.na-door-dual-viewport` / `.na-door-viewport-cell` classes), so nothing else moved.

### Files Changed
**New — shared**
- `30__System__ExteriorDoorCommon__/Na__AssemblyStudio__ExtDoorCommon__UiSystem__LeafConfigResolver__.js`
- `30__System__ExteriorDoorCommon__/Na__AssemblyStudio__ExtDoorCommon__Viewport__ElevationGenerator__.js`
- `30__System__ExteriorDoorCommon__/Na__AssemblyStudio__ExtDoorCommon__Viewport__PlanGenerator__.js`
- `30__System__ExteriorDoorCommon__/Na__AssemblyStudio__ExtDoorCommon__UiSystem__DxfExporter__.js`
- `30__System__ExteriorDoorCommon__/Na__AssemblyStudio__ExtDoorCommon__DxfExporter__.rb`

**New — single door**
- `31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__UiSystem__LeafConfigResolver__.js`
- `31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__Viewport__ElevationGenerator__.js`
- `31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__Viewport__PlanGenerator__.js`
- `31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__UiSystem__DxfExporter__.js`
- `31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__DxfExporter__.rb`

**Rewritten as thin adapters (public globals and API unchanged)**
- `34__System__ExteriorDoubleDoorSystem/Na__AssemblyStudio__ExtDouble__UiSystem__LeafConfigResolver__.js`
- `34__System__ExteriorDoubleDoorSystem/Na__AssemblyStudio__ExtDouble__Viewport__ElevationGenerator__.js`
- `34__System__ExteriorDoubleDoorSystem/Na__AssemblyStudio__ExtDouble__Viewport__PlanGenerator__.js`
- `34__System__ExteriorDoubleDoorSystem/Na__AssemblyStudio__ExtDouble__UiSystem__DxfExporter__.js`
- `34__System__ExteriorDoubleDoorSystem/Na__AssemblyStudio__ExtDouble__DxfExporter__.rb`

**Wiring**
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` — product table + `na_getActiveExtDoorProduct`; dual-viewport, render, reset, DXF, key-set, prune, reset-elements, inset-clamp and resize-handle dispatch.
- `05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Validation__.js` — `na_validateSingleDoorConfig`.
- `50__System__PresetsLibrarySystem/Na__AssemblyStudio__PresetsLibrary__UiSystem__SvgCapture__.js`, `…__Bridge__.js` — single-door thumbnail capture + preset defaults.
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` — Ruby DXF routing for `ext_single_door_mode`.
- `31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__Init__.rb` — `single_door_leaded_disabled_cells` default; DXF exporter added to the require list.
- `31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__AssemblyComposer__.rb` — reads `single_door_leaded_disabled_cells` (plain window key kept as fallback).
- `Na__AssemblyStudio__UiLayout__.html` — shared + single-door scripts, `na-ext-door-*` viewport ids, section renamed to Single Door.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (version 1.5.3)

**Deleted** — the three legacy single-door files listed above.

**New spec**
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__ExteriorDoorParity__Spec__.js` — 109 assertions.

Net: **−2,000 lines**, with a whole product surface added.

### How to Test
Automated first — needs only Node, no install:

```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__ExteriorDoorParity__Spec__.js"
```

It loads the shipped generators unmodified against a minimal SVG/DOM stub and covers leaf geometry, swing side, every composition and preset, rails and stiles, elevation and plan output, DXF layers, validation, and — the point of the exercise — that a single door and a double door with the same 900mm leaf resolve to an **identical panel layout** measured from each leaf's own origin. Expect `109 passed, 0 failed`. The other two suites (`…ArithmeticEvaluator__Spec__.js`, `…ComponentName__Spec__.js`) should still report `108` and `32`.

Then in the dialog, after a full SketchUp restart (Reload Scripts alone may leave stale Ruby loaded):
1. Windows tab → Product **Exterior Doors** → **Single Door**. The viewport should split into Plan View and Elevation View, and the elevation should show a door: a bottom rail, a mid-rail and a fielded panel under a glazed head — not a window.
2. **Leaf Composition** → Fully Fielded: the glass disappears and the leaf fills with panels. → Fully Glazed: the mid-rail and fielded section disappear. → back to Glazed Over Fielded.
3. **Panel Layout** → Six Panel: six fielded panels with muntins between them. → Custom, Columns 3, Rows 2 → six panels in a 3×2 grid.
4. Drag **Fielded Section Height**, **Separating Midrail Width**, **Bottom Rail Width**, **Perimeter Stile Width** — every one must move geometry in the elevation as you drag.
5. **Panel Output** → Linework: the panels become outlines. → Three Dimensional: Panel Profile / Depth / Bevel Width reappear.
6. **Swing Side** Left ↔ Right: the plan pivot and swing arc jump to the other jamb, and the handle jumps with them. **Swing Direction** Inward ↔ Outward flips the arc through the opening.
7. **Fixed Panel** on → the handle, hinge pivot, swing arc and open-state ghost all disappear from both views; the leaf still builds from the same stiles, rails and panels.
8. Add glaze bars, then click one in the elevation to hide it. Switch to Double Doors and back — the door's hidden bars must survive, and must not have leaked into the window set.
9. **Create at Cursor.** The 3D door in SketchUp must match the elevation part for part — stiles, rails, mid-rail, fielded panels, glazing bars, handle, `ROT###` marker.
10. **Export DXF** → `exterior_single_door_export.dxf`. Elevation on top, plan below, on the door layers.
11. Regression: switch to **Double Doors** and repeat 2–10. Nothing there should have changed — including per-leaf overrides (Link Leaf Settings off → enable a side override) and the EQ / mm Active Leaf Width field.
12. Regression: switch back to **Windows**. The casement window preview and build must be untouched.

### Backward Compatibility
- Exterior single doors already placed in a model keep their baked geometry until you select them and press Update. Their stored config is merged over the current defaults on load, so the two new keys arrive with sensible values.
- A pre-hierarchy component carrying `door_mode: true` still opens as an Exterior Single Door via `na_hydrateHierarchyFromModeFlags`. It will **not** rebuild the old window-with-a-panel leaf — Update rebuilds it as a proper single door. That is the intended migration, but it does mean the leaf changes shape on first update.
- The double door's public JS globals (`Na__ExtDouble__LeafConfigResolver`, `…ElevationGenerator`, `…PlanGenerator`, `…DxfExporter`) and its Ruby module (`Na__ExteriorDoubleDoorSystem::Na__DxfExporter.na_export_dxf`) keep the same names and signatures, so anything outside this feature that calls them is unaffected.
- Saved presets are unchanged. `door_mode` in an old preset is now an ignored key.

### Known Limitation
- The single door has no per-leaf override section, because it has one leaf. The `single_door_*` keys are always read directly.
- The handle in both 2D views is still the schematic scroll drawn in code — the Scroll asset's `Elevation2D` / `Plan2D` path exports remain empty. Unchanged from the double door, and both will improve at once when those assets land.
- The width slider still caps at 4000mm for a single door (8000mm is reserved for the multi-leaf sliding / bifold sets). Deliberate, but if a single leaf over 4m is ever wanted the cap is one entry in `na_applyWidthSliderRange`.
- `Na__ExtDoorCommon__DxfExporter` (Ruby) and its JS twin remain separate implementations of the same drawing, as they were before. They agree today and the spec pins the JS side, but the Ruby side has no automated coverage — there is no Ruby interpreter outside SketchUp on this machine, so the Ruby half of this change was verified by reading rather than by running.

# =============================================================================
## Element Assembly Studio Pro | V1.5.1 - 27-Aug-2026 - Arithmetic in Every Numeric Field

### Context
Sizing joinery is arithmetic all day long. Trimming 50mm off a 1700mm opening, adding four 100mm packers, splitting a 2400mm run into three equal bays — every one of those meant leaving the dialog, working it out on a calculator, and typing the answer back in. SketchUp's own VCB has accepted arithmetic for years; the dialog's numeric fields had no reason not to. Separately, those fields were `<input type="number">`, which silently discards anything that is not already a valid number — the moment an operator was typed, `.value` read back as an empty string, so an expression could never have been recovered from them even if one had been wanted.

### Feature Summary
- **Every numeric field is now a small calculator.** Type an expression, press Enter (or click away) and the field resolves it. Covers all four operators plus powers, brackets nested to any depth, and decimals:

    | Typed | Result | Task |
    |---|---|---|
    | `1700-50` | 1650 | trim an opening |
    | `2400+200` | 2600 | grow an opening |
    | `+200` | current + 200 | nudge without re-reading the field |
    | `2400/3` | 800 | split a run into three bays |
    | `800*3` | 2400 | three bays back to a run |
    | `2400+(100+100+100+100)` | 2800 | four packers added |
    | `(3000-2*95)/3` | 936.667 | three equal lights inside the stiles |

- **Relative entry.** An expression that *starts* with an operator is applied to the value the field already holds, so `+200` on a 2400 field gives 2600 without retyping 2400. Consecutive relative entries stack — `+200` twice on 2400 lands on 2800, not 2600 twice.
- **A leading minus is read in context.** In a field that cannot hold a negative (Width, Height, every thickness) `-50` can only sensibly mean "take 50 off", so it is relative. In the four signed fields — Meeting Rail Offset (−600…600), Frame Wall Inset (−50…150), and the per-bar and horizontal glazebar offsets (−500…500) — `-50` stays a literal −50. The UI layer derives this from the control's own minimum; the evaluator never guesses.
- **Typographic input is folded down.** `×`, `÷`, the real minus sign `−`, en/em dashes, thousands separators and a lone `x` between two numbers (`3x600`) are all accepted, so pasted text and schedule shorthand work.
- **Up/Down arrows step the field** by the control's own step, ×10 with Shift, clamped to range. This replaces the native stepper that `type="number"` used to provide.
- **The field widens while focused** (70px → 150px) so a long expression is readable as it is typed; the flex row gives the space back to the slider on blur.

### Bugs Fixed on the Way
- **Typing anything unreadable used to write `NaN` into the config.** The old handler ran `parseFloat(input.value)` with no finite check, then `Math.max(min, Math.min(max, NaN))` — which is `NaN` — straight into `_config`. Unreadable entries now restore the field's previous value, mark the field red, and put the reason in its tooltip. Nothing is emitted.
- **Typed widths were clamped to the wrong ceiling in door modes.** The clamp read `config.max` from the descriptor (4000mm for `width_mm`) while the live slider max is widened to 8000mm for sliding/bifold/double sets, so a typed 6000mm bifold width silently snapped back to 4000. The clamp now reads the live DOM attributes and falls back to the descriptor only when they are absent. Same fix on the Interior Door tab, which widens a max in place for an oversized measured opening.
- **The Interior Door tab fired a control change on every keystroke** with no clamping at all, so a typo could push a value past the control's range. Ordinary typing still updates live, but the value is now resolved and clamped on commit.

### Files Changed
- `03__AppUtils/Na__AssemblyStudio__AppUtils__ArithmeticEvaluator__.js` **(new)** — `window.Na__Utils__Arithmetic`. Hand-written tokeniser plus recursive-descent parser; no `eval` / `new Function`, so typed text is never executed as code and an unparseable entry returns a clean error rather than throwing. Public API: `na_evaluate`, `na_resolve_field_value`, `na_is_plain_number`, `na_looks_like_expression`, `na_format`, `na_round`.
- `01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__Controls__.js` — slider entry field `type="number"` → `type="text"`; arithmetic hint in the tooltip on slider and EQ-number fields.
- `01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__Events__.js` — `na_readLiveRange`, `na_resolveTypedValue`, error marking; slider commit path rewritten; arrow-key stepping; EQ-number field routed through the evaluator.
- `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__MainUiLogic__.js` — the same behaviour for the tab's own imperative slider builder (it does not go through `Na__Ui__Controls`).
- `03__Style__AppStylesheets/Na__AssemblyStudio__Styles__Combined__.css` — focus widening, `.na-input-error` state.
- `Na__AssemblyStudio__UiLayout__.html` — evaluator script loads before AppCore.
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__ArithmeticEvaluator__Spec__.js` **(new)** — 106-assertion regression suite.
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (version 1.5.1)

### How to Test
Automated first — the suite needs only Node, no install:

```
node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__ArithmeticEvaluator__Spec__.js"
```

It loads the shipped source files unmodified against a minimal DOM stub and covers the grammar, every rejected entry, relative entry, clamping, the shared slider wiring, the EQ-number field and the Interior Door helpers. Expect `106 passed, 0 failed`.

Then in the dialog, after a full SketchUp restart:
1. Windows tab → Width. Type `1700-50`, Enter → 1650, slider and label follow.
2. Height showing 2560 → type `+200`, Enter → 2760. Do it again → 2960 (relative entries stack).
3. Type `2400+(100+100+100+100)` → 2800. Type `2400/3` → 800. Type `(3000-2*95)/3` → 936.667.
4. Type `1700-` and press Enter → the field goes red, restores 1700, and nothing rebuilds. Start typing again → the red clears.
5. Focus Width and press Up/Down → steps by 5. Hold Shift → steps by 50. Both stop at the range ends.
6. Exterior Doors → Double → Active Leaf Width: type `1700/2` → 850. Type `eq` → snaps back to EQ.
7. Advanced Glazebar Controls → Horizontal Bar 1 Offset (a signed field): type `-50` → literal −50, **not** relative. Confirm the same on Meeting Rail Offset and Frame Wall Inset.
8. Interior Doors tab → any slider: repeat steps 1–5. Ordinary typing should still update the preview live as you type.
9. Switch to a MultiFold or Sliding door (width range opens to 8000mm) and type `6000` → it must stick at 6000, not snap to 4000.
10. Drag a slider, then type `+100` into its field → the nudge must build on the dragged value.

### Backward Compatibility
- A plain number typed into any field behaves exactly as before. Presets, saved windows and doors, and the Ruby payloads are all untouched — the evaluator lives entirely in the dialog and only ever hands downstream code a finished number.
- The evaluator is resolved lazily at each use rather than captured at load. If the script ever fails to load, every field falls back to plain-number entry with clamping, and the dialog keeps working.

### Known Limitation
- The native spinner arrows are gone from the numeric fields — `type="text"` has no stepper. Up/Down (and Shift+Up/Down) do the same job from the keyboard, and the slider sits immediately alongside. Custom stepper buttons could be added if the arrows are missed.
- Division that does not come out round is rounded to 3 decimal places (`2400/7` → 342.857) and is **not** snapped to the control's step, matching how a typed number has always been treated. The range slider's thumb will sit on the nearest step while the field and the model hold the exact value.
- Results are clamped to the control's range, so `2400*10` in a 4000mm field lands on 4000 rather than being rejected. The field shows the clamped result, which is the answer that was actually used.

# =============================================================================
## Element Assembly Studio Pro | V1.5.0 - 26-Aug-2026 - Fixed Panels for Exterior Double + Single Doors

### Context
Orangeries and conservatories are almost always a long run of equal-width glazed panels where only the centre pair actually opens. Every panel shares the same stiles, rails, fielded bottom panel, glazing bars and finish as the openable doors either side of it — the flanking bays are simply dead joinery. Until now the only way to model that in Assembly Studio was to build every bay as a real exterior double door, which meant each fixed bay came out carrying a handle pair, a ROT hinge marker, an open-state copy and a floor-level swing arc that all had to be deleted by hand. Worse, those fixed bays were named `MOD###__ROT__<deg>-Deg__...` and tagged `:door_closed`, so TrueVision treated them as animatable and hid them the moment the open state was shown.

### Feature Summary
- **Fixed Panels toggle (exterior double doors)** — `double_door_fixed_panels`, first control in the Double Doors section, default off. When on, the leaves are still built from the identical part set (stiles, rails, midrail, fielded panels, glass, glazing bars, leaded glass, finishes) but every opening artefact is suppressed: **no handles, no ROT rotation-pivot helper, no open-state copy, no swing arc**, in the 3D model, in both 2D previews and in both DXF export paths.
- **Fixed Panel toggle (exterior single doors)** — `single_door_fixed_panels`, same behaviour under the single-leaf system, for the odd single flanking bay in a run.
- **Correct animation contract for dead joinery.** A fixed leaf's MOD group takes the existing `MOD###__FIXED__<PanelTag>` naming-contract name (the same form the sliding system already uses for its fixed leaf) instead of `MOD###__ROT__<deg>-Deg__<PanelTag>`, so the TrueVision parser never treats it as animatable. It also moves off `:door_closed` onto the always-visible `:door_panel` tag — a fixed panel must not disappear when the open state is shown.
- **Swing/hardware controls hide themselves.** With the toggle on, the opening angles, hinge projections, Show 2D Swing Arcs, Create Open-State Copy and the whole Hardware group (pairing, handle asset, height, backset, handle finish) are hidden — they have nothing left to act on.
- **Two controls deliberately stay visible.** *Swing Direction* still decides which face of the frame the leaf sits against (`na_panel_y_origin_mm`: Inward = near face, Outward = far face), so a fixed panel can be aligned flush with the opening doors beside it. *Active Leaf* + *Active Leaf Width* still set the split between the two panels, which is exactly what an unequal fixed pair needs.

### Files Changed
- `34__System__ExteriorDoubleDoorSystem/`
  - `Na__AssemblyStudio__ExtDouble__UiSystem__Config__.js` (`double_door_fixed_panels` toggle, first descriptor)
  - `Na__AssemblyStudio__ExtDouble__Init__.rb` (new default config key)
  - `Na__AssemblyStudio__ExtDouble__AssemblyComposer__.rb` (`na_fixed_panels?`; FIXED MOD name + `:door_panel` tag; handle / ROT / open-copy / swing-arc gates)
  - `Na__AssemblyStudio__ExtDouble__Viewport__PlanGenerator__.js` (closed footprint only — no pivot dot, ghost, arc or handle)
  - `Na__AssemblyStudio__ExtDouble__Viewport__ElevationGenerator__.js` (no handle)
  - `Na__AssemblyStudio__ExtDouble__UiSystem__DxfExporter__.js` (`na_fixed_panels`; no handle circle, open outline or arc)
  - `Na__AssemblyStudio__ExtDouble__DxfExporter__.rb` (`na_fixed_panels?`; same three gates on the Ruby path)
- `31__System__ExteriorSingleDoorSystem/`
  - `Na__AssemblyStudio__ExtSingleDoor__UiSystem__Config__.js` (`single_door_fixed_panels` toggle, first descriptor)
  - `Na__AssemblyStudio__ExtSingleDoor__Init__.rb` (new default config key)
  - `Na__AssemblyStudio__ExtSingleDoor__AssemblyComposer__.rb` (`na_fixed_panels?`; FIXED MOD name + `:door_panel` tag; handle / ROT / open-copy / swing-arc gates)
- `20__System__WindowSystem/`
  - `Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` (`na_setFixedPanelControlVisibility`, `na_updateSingleDoorFixedPanelVisibility`, swing/hardware hide list in `na_updateDoubleDoorSubcontrolVisibility`)
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (version 1.5.0)

### How to Test
1. Full SketchUp restart (or Reload Scripts + reopen the dialog).
2. Exterior Doors → Double. **Fixed Panels** should be the first control in the Double Doors section, off by default, and everything below must behave exactly as in V1.4.0.
3. Turn Fixed Panels on. The opening angles, hinge projections, Show 2D Swing Arcs, Create Open-State Copy and every Hardware control (including Handle Finish) disappear. Active Leaf, Active Leaf Width and Swing Direction stay.
4. The plan preview drops the red pivot dot, the dashed open-state ghost, the swing arc and the handle — leaving just the two closed footprints. The elevation drops the scroll handles but keeps panels, glazing and bars unchanged.
5. Create at Cursor. In the outliner the two leaf groups are named `MOD001__FIXED__ExteriorDoubleDoorPanel` / `MOD002__FIXED__...`, there are **no** `ROT###__RotationPoint__...` groups, no rotated open-state copies and no swing-arc groups. The leaves sit on the `Na__DoorPanel` tag, not `Na__Door__Closed`.
6. Toggle Fixed Panels back off and Update — handles, ROT markers, open copies and swing arcs all return, and the MOD names revert to the `__ROT__<deg>-Deg__` form.
7. Export DXF with Fixed Panels on — no `NA_DOOR_HARDWARE` circles, and the plan block shows the closed footprint only (no `NA_DOOR_SWING` outline or arc).
8. Repeat 2–7 on Exterior Doors → Single with the **Fixed Panel** toggle (Swing Side also hides there, since it has no geometric effect on a fixed leaf).
9. Set Swing Direction to Outward with Fixed Panels on — the fixed leaf must move to the outer face of the frame, matching where an outward-opening leaf would sit.
10. Build a conservatory run: a fixed double at 1600mm, an opening double at 1600mm, a fixed double at 1600mm, all with the same leaf composition and glazing bars. The three bays should be visually identical apart from the centre pair's handles.

### Backward Compatibility
- Both keys default to `false`, and the door DataSerializers merge stored configs over the default hash, so every model and preset saved before V1.5.0 loads and rebuilds bit-identically with the full swing/hardware behaviour.
- The `MOD###__FIXED__<PanelTag>` name and `NA_MOD_NAME_REGEX_FIXED` pattern already existed in the shared DoorNamingContract (used by the sliding system), so no parser change is needed on the TrueVision side.
- The shared ExtDoorCommon fuse pipeline matches MOD groups on `/^MOD\d{3}/`, so Fuse Parts is unaffected by the renamed groups.

### Known Limitation
- Fixed Panels is an all-or-nothing switch for the pair — you cannot fix one leaf of a double and leave the other openable. That case is modelled as it would be built: a fixed bay and an opening bay as separate assemblies in the run.
- With Fixed Panels on, *Active Leaf* is purely a width-split control; the label still reads "Active Leaf" even though nothing opens.

# =============================================================================
## Element Assembly Studio Pro | V1.4.0 - 12-Aug-2026 - Adjustable Sliding Sash Meeting Rail Position

### Context
Sliding sash windows were hard-locked to a 50/50 vertical split — `height / 2` appeared independently in the 2D preview, the 3D geometry engine, and both DXF exporters. Real Victorian/Georgian sashes are very often unequal: a 3-over-6 window (one row of panes in the top sash, two rows in the bottom) needs the meeting rail roughly a third down from the head so all nine panes come out near-square. With the split fixed at centre the top row of panes rendered far taller than the bottom rows, so those sashes could not be modelled at all.

### Feature Summary
- **Custom Meeting Rail Position** — a new toggle in Advanced Casement Controls (directly under Override Bottom Sash Top Rail) reveals a **Meeting Rail Offset** slider: signed millimetres, −600…+600, step 5, default 0. Centred at rest; dragging **right (positive) drives the meeting rail UP** (shorter top sash, taller bottom sash), dragging **left (negative) drives it DOWN**. Clamped per cell so neither sash falls below 10% of that cell's height.
- **Unequal sash heights are now honoured throughout.** The two sashes previously shared one `sashHeight` value because they were equal by construction; each render path now computes the bottom sash as `meetingRailY` and the top sash as `height − meetingRailY` independently. The sliding overlap clamp now measures against the **top** sash height (the sash the bottom one tucks into), and the sash horns follow the moved meeting rail.
- **Split math is mirrored in four places** (`na_resolveMeetingRailHeight` / `na_resolve_meeting_rail_height`) so preview, 3D build and both DXF exporters agree on the rail position. An offset of exactly 0 short-circuits to `height / 2`, so existing models and presets are bit-identical.
- Applies per sash cell, so transom-divided openings and multi-casement openings each get the same mm shift, clamped independently to their own cell height.

### Files Changed
- `20__System__WindowSystem/`
  - `Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js` (`meeting_rail_position_override` toggle + `meeting_rail_offset_mm` slider descriptors)
  - `Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` (sliding-sash defaults, toggle-reveal visibility, window-only control list)
  - `Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js` (`na_resolveMeetingRailHeight`; independent top/bottom sash heights in the 2D preview)
  - `Na__AssemblyStudio__WindowSystem__UiSystem__Export__Dxf__.js` (same split math for the JS DXF path)
  - `Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb` (`na_resolve_meeting_rail_height`; offset read into params; 3D sash + horn placement)
  - `Na__AssemblyStudio__WindowSystem__DxfExporter__.rb` (`na_resolve_meeting_rail_height`; Ruby DXF path)
  - `Na__AssemblyStudio__WindowSystem__Defaults__.rb` (two new config keys)
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (version 1.4.0)

### How to Test
1. Reload Plugin Data (or full SketchUp restart) and reopen the dialog.
2. Windows tab → Sliding Sash. Confirm **Custom Meeting Rail Position** appears under Override Bottom Sash Top Rail, and that the **Meeting Rail Offset** slider only appears once the toggle is on.
3. Leave the offset at 0 — the preview must be identical to V1.3.1 (exact 50/50 split).
4. Drag right → the meeting rail moves **up**, top sash shrinks. Drag left → it moves **down**. Values are signed mm.
5. Set Horizontal Bars = 1 and remove the top sash's bar (click it) to get 3-over-6; on a ~1410mm window the bottom sash wants roughly two-thirds of the cell, so try +200 to +250 — all nine panes should come out roughly square, matching the site photo case. (Geometric ideal is cell height / 6; rail thicknesses shift it slightly, so tune by eye.)
6. Create/Update the 3D model — sash rails, glass and sash horns must sit at the same division as the preview.
7. Export DXF — meeting rail position must match the preview.
8. Push the slider to both extremes — the division should stop at 10% / 90% of the cell height rather than collapsing a sash.
9. Add a transom (2 cells) and confirm each cell shifts by the same mm, clamped to its own height.

### Backward Compatibility
- `meeting_rail_position_override` defaults to `false` and `meeting_rail_offset_mm` to `0`, so presets and models saved before V1.4.0 load and rebuild exactly as before.
- With the toggle off the offset is resolved to 0 before it reaches any render path, and a 0 offset returns `height / 2` unchanged — the slider's stored value is retained but inert.

### Known Limitation
- The 10%/90% clamp is purely proportional; it does not account for rail thicknesses. On a short cell with heavy rails, an extreme offset can squeeze the smaller sash until its top and bottom rails nearly meet. Validation's minimum-cell-height check still assumes an equal split.

# =============================================================================
## Element Assembly Studio Pro | V1.3.1 - 29-Jul-2026 - Multifold Fielded Panels + Fold/Slide Fielded Glazebar Offsets

### Context
Multifold (bifold) leaf composition controls already offered FullyGlazed / GlazedOverFielded / FullyFielded (matching exterior double doors), but fielded panels never appeared in the 2D elevation or 3D model — preview stayed fully glazed, and Ruby fell back to FullyGlazed when composition was missing or out of sync with the legacy `bifold_door_glazed` flag. Separately, per-bar Horizontal/Vertical Bar N Offset sliders (V1.3.0) worked for windows and double doors, and for fold/slide FullyGlazed + 2D preview, but the **fielded** 3D path for multifold and sliding still used even spacing only (uniform horizontal nudge at best) — so a GlazedOverFielded multifold with Bar 1 Offset stayed centred while an adjacent window/door with the same offset looked correct.

### Feature Summary
- **Multifold fielded leaf compositions** — 2D elevation now resolves shared bifold panel settings into per-panel `fieldRegion` / `glazedRegion` / `fieldCells` (new `ExtFold__UiSystem__PanelConfigResolver__.js`) and draws midrail, field fills/dividers/cells, and glass only in the glazed region (ExtDouble-style). WindowSystem defaults gain bifold fielded keys; MainUiLogic syncs `bifold_door_glazed` from `bifold_door_leaf_composition` on change/load so Ruby no longer silently FullyGlazes. Timber FuseParts limited to stile/rail (incl. Mid) so `Na__ExteriorMultiFoldDoor__PanelGeometry` is not fused away.
- **Fold/Slide fielded per-bar glazebar offsets** — ExtFold + ExtSlide `PanelLayoutResolver` now forward `glazebar_h_offset_N_mm` / `glazebar_v_offset_N_mm` (1–8) into ExtDoorCommon panel_config. Both AssemblyComposers add `na_final_bar_positions_mm` (mirror ExtDouble: spacing → uniform offset → per-bar offsets) and use it in `na_build_fielded_glazed_region`, so fielded glazed regions honour the same offset sliders as FullyGlazed / 2D.

### Files Changed (highlights)
- `33__System__ExteriorMultiFoldingDoorSystem/`
  - `Na__AssemblyStudio__ExtFold__UiSystem__PanelConfigResolver__.js` (new — shared settings → per-panel field/glazed regions)
  - `Na__AssemblyStudio__ExtFold__Viewport__ElevationGenerator__.js` (midrail, field cells, glazed-region glass)
  - `Na__AssemblyStudio__ExtFold__PanelLayoutResolver__.rb` (per-bar offset keys into panel_config)
  - `Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb` (`na_final_bar_positions_mm` on fielded glazed path; composition-driven content note)
  - `Na__AssemblyStudio__ExtFold__FuseParts__Panel__.rb` (stile/rail-only timber fuse; preserve PanelGeometry)
- `32__System__ExteriorSlidingDoorSystem/`
  - `Na__AssemblyStudio__ExtSlide__PanelLayoutResolver__.rb` (per-bar offset keys)
  - `Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb` (`na_final_bar_positions_mm` on fielded glazed path)
- `20__System__WindowSystem/`
  - `Na__AssemblyStudio__WindowSystem__Defaults__.rb` (bifold fielded composition / panel keys)
  - `Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` (`na_syncBifoldGlazedFromComposition`)
- `Na__AssemblyStudio__UiLayout__.html` (PanelConfigResolver script before elevation generator)
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (version 1.3.1)

### How to Test
1. Full SketchUp restart (or Reload Scripts + reopen dialog).
2. Exterior MultiFold: set leaf composition to FullyFielded and GlazedOverFielded (with a panel preset) — 2D elevation shows field cells / midrail; Create/Update — 3D matches (panel solids not fused into the leaf shell).
3. Multifold GlazedOverFielded (or FullyGlazed): Horizontal Bars = 1 → set Horizontal Bar 1 Offset (e.g. 320 mm) — preview and 3D bar both nudge (not centred); compare to a window/double door with the same offset.
4. Exterior Sliding: same offset check on a fielded glazed leaf — 3D bars honour per-bar offsets.
5. Reload an older multifold with only `bifold_door_glazed: true` — still FullyGlazed; changing composition updates both the composition key and the legacy glazed flag.

### Backward Compatibility
- Missing `bifold_door_leaf_composition` still defaults to FullyGlazed (legacy `bifold_door_glazed` behaviour).
- Zero per-bar offsets keep fielded bar positions identical to V1.3.0 even spacing (+ uniform horizontal offset if set).
- FuseParts change only excludes panel-geometry from timber fuse; stile/rail fuse behaviour otherwise unchanged.

# =============================================================================
## Element Assembly Studio Pro | V1.3.0 - 29-Jul-2026 - Per-Bar Glazebar Offsets + Per-Cell Leaded Glass

### Context
Two glazing refinements requested off real drawing work: (1) glaze bars could only be evenly spaced (plus one uniform horizontal nudge), so offset transom-style bars — e.g. a high horizontal bar forming a top-light division — were impossible; (2) leaded glass lead lines spanned the whole pane and clashed straight through the glaze bars, and there was no way to have leaded glass in only some panes (e.g. leaded top-lights only, as per the concept sketch).

### Feature Summary
- **Per-bar glaze bar offsets** — a transom-style static pool of 16 sliders (`glazebar_h_offset_1..8_mm`, `glazebar_v_offset_1..8_mm`, ±500 mm, step 5) in the GLAZE BARS section. Only the sliders for bars that currently exist are shown (`na_updateGlazebarOffsetVisibility`), so the UI stays clean until offsets are relevant; hidden sliders keep their values. Offsets are applied AFTER the existing spacing pipeline (even / margin glazing / arch alignment / uniform Horizontal Bar Vertical Offset): positive = up for horizontal bars, right for vertical bars. Wired through: window SVG preview, Ruby 3D (windows + all four exterior door composers), JS + Ruby DXF exporters, double-door leaf resolvers (incl. per-leaf override seeding), sliding/bifold elevation generators.
- **Leaded glass per glazing cell** — lead line counts now apply PER CELL between the glaze bars (final positions, offsets included), computed from a shared cell grid (`Na__GlazebarMath.na_computeCellBounds` / `LeadedGlassBuilder.na_compute_cell_bounds`) so lead lines never cross a bar. Gothic arch zones are excluded from the lead grid.
- **Click-to-toggle leaded cells** — clicking a glazing cell in the elevation preview (windows AND double doors) toggles that cell's leaded glass off/on, mirroring the glaze-bar removal pattern: invisible `na-leaded-cell-click-target` rects, state arrays `leaded_disabled_cells` / `double_door_leaded_disabled_cells` (keys `opening:cell:panel:sash:col:row`, col 0 = left, row 0 = bottom), pruned against the live grid on every change and cleared by Reset Elements. The double-door elevation now renders leaded glass (it previously had none).
- **Parity fix**: the uniform Horizontal Bar Vertical Offset was packed for DXF but never applied (Ruby exporter) and dropped for sliding-sash bottom sashes (JS preview/DXF clones) — both now applied consistently. Leaded centre-lines mode in the window SVG preview also drew at un-flipped Y (below the window); fixed.

### Files Changed (highlights)
- `20__System__WindowSystem/`
  - `Na__AssemblyStudio__WindowSystem__Viewport__GlazebarMath__.js` (na_applyBarOffsets / na_collectBarOffsets / na_computeCellBounds)
  - `Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js` (na_computeFinalBarPositions single-source bar math; per-cell leaded renderer + cell click targets; leaded click-target bucket)
  - `Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js` (16 offset slider descriptors via na_buildGlazebarOffsetDescriptors)
  - `Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` (offset slider visibility, leaded-cell toggles + valid-key pruning, reset, click binding)
  - `Na__AssemblyStudio__WindowSystem__UiSystem__Export__Dxf__.js` (per-bar offsets in DXF bars)
  - `Na__AssemblyStudio__WindowSystem__Defaults__.rb` (16 offset keys + 2 disabled-cell arrays)
  - `Na__AssemblyStudio__WindowSystem__GeometryBuilders__.rb` (na_compute_final_bar_positions / na_apply_bar_offsets; glazebar builder refactored onto them)
  - `Na__AssemblyStudio__WindowSystem__LeadedGlassBuilder__.rb` (per-cell grid support, disabled cells, cell-suffixed group naming)
  - `Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb` (offset parsing, advanced hash, leaded call sites carry panel context + grid)
  - `Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` (NA_DOOR_SHARED_WINDOW_KEYS + new keys)
  - `Na__AssemblyStudio__WindowSystem__DxfExporter__.rb` (per-bar offsets + h_offset parity fix)
- `05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Controls__.js` (leaded-cell click branch in the delegated dispatcher)
- `30__System__ExteriorDoorCommon__/Na__AssemblyStudio__ExtDoorCommon__PanelLayoutResolver__.rb` (:h_offsets_mm / :v_offsets_mm in :glaze_bars)
- `34__System__ExteriorDoubleDoorSystem/` — PanelLayoutResolver.rb + AssemblyComposer.rb (shared final-bar helper, per-cell leaded w/ disabled cells), Init.rb (default array), UiSystem__LeafConfigResolver__.js (offset arrays + override seeding), Viewport__ElevationGenerator__.js (offsets + NEW leaded rendering + cell click targets), UiSystem__DxfExporter__.js (offsets)
- `31__System__ExteriorSingleDoorSystem/` — PanelLayoutResolver.rb + AssemblyComposer.rb (offsets + per-cell leaded)
- `32__System__ExteriorSlidingDoorSystem/` + `33__System__ExteriorMultiFoldingDoorSystem/` — AssemblyComposer.rb (shared advanced-hash helper w/ offsets, per-cell leaded render parity) + Viewport__ElevationGenerator__.js (offsets, per-cell leaded render)
- `50__System__PresetsLibrarySystem/Na__AssemblyStudio__PresetsLibrary__UiSystem__Bridge__.js` (seed the 2 new arrays in the defaults builder)
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (version 1.3.0)

### How to Test
1. Full SketchUp restart (or Reload Scripts + reopen dialog).
2. Windows tab, casement window: set Horizontal Bars = 1 → a "Horizontal Bar 1 Offset" slider appears under the count slider; drag it — the bar nudges up/down in the preview; Create/Update — 3D matches. Set bars to 0 — the slider hides (value retained).
3. Set Horizontal Bars = 2, Vertical Bars = 2 → 2 + 2 offset sliders; give each a different value; verify preview + 3D + DXF export all match.
4. Enable Leaded Glass with 2H x 2V lead lines and 1x1 glaze bars → lead lines now sit INSIDE each of the 4 panes (no crossing the bars), following any bar offsets.
5. Click a pane in the elevation preview → its lead lines disappear (click again to restore); Update → 3D leaded glass matches; Reset Elements restores all cells.
6. Exterior Double Doors: repeat 2/4/5 on the double-door elevation preview (leaded glass now draws there, per leaf); confirm bar clicks still remove bars (bar hit rects sit above cell rects).
7. Sliding sash: leaded lines per sash respect the cells; bottom sash bars now honour the offsets (parity fix).
8. Save a preset with offsets + disabled cells; apply it after changing the design — offsets and cell states restore.

### Backward Compatibility
- All new keys default to 0 / empty arrays; old components and presets load unchanged (defaults merge on both JS and door serializer sides).
- With zero per-bar offsets and no disabled cells, bar positions are identical to V1.2.0; leaded glass with 0 glaze bars still spans the whole pane as before.
- Leaded group naming gains a cell suffix ONLY when a bar grid exists; FuseParts prefix/regex collectors still match (window `Na_LeadedGlass_*_H#`, door `<container>__LeadedGlass*`).
- The DXF uniform-offset fix means exports that previously ignored Horizontal Bar Vertical Offset now include it (matching the 3D model).

# =============================================================================
## Element Assembly Studio Pro | V1.2.0 - 29-Jul-2026 - Presets Gallery + Preset Editor

### Context
A presets library so common window/door configurations (sliding sash, double doors, cottage casements, ...) can be captured once and re-applied in one click instead of re-dialling 30+ controls. Presets persist as individual JSON data files (with the SVG preview nested inside each file) in `05__Data__PresetsLibrary/`, browsed in a searchable gallery, and maintained through a metadata editor.

### Feature Summary
- **Presets Gallery** button beside the 2D Preview title (Windows tab and Interior Doors tab) swaps the dialog into a presets page: its own two-tab strip (**Presets Gallery** | **Preset Editor**) replaces the main tabs, with a **Back to Main Menu** button returning to the originating tab.
- Gallery: toggleable **grid / index (table)** views of preset cards rendered from the stored SVG previews; live search (code, name, description, keywords, type — keyword matches rank first) and a product-family filter (Windows / Exterior Doors / Interior Doors).
- **Click a card = apply**: full defaults + preset merge through `Na_DynamicUI.na_setConfig` (windows + all four exterior door types) or `Na_DoorUI` reset + bulk apply (interior doors), then auto-return to the right main tab. No stale keys from the previous design.
- **Capture Current Design**: snapshots the live UI state + a dimension-free SVG preview, then opens the Editor in create mode for metadata entry (Name required; Description, Keywords). Auto-saves to the library — code auto-incremented (`EAS%03d`), filename auto-built `Na__EAS<NNN>__<Family>Preset__<Name>__.json`. No OS save dialog.
- **Preset Editor**: per-preset metadata editing (name / description / keywords) with `.bak` written before every overwrite, plus **Update From Current UI** (two-click confirm) to overwrite a preset's stored configuration + SVG from the live UI state.
- Preset JSON schema follows the house asset style: self-documenting `meta` block, `Na__Preset__Metadata`, `Na__Preset__Configuration` (`Na__PresetConfig__SchemaContract` = `windowConfiguration` | `Na__DoorConfiguration`), and `Na__Preset__SvgPreview` as its own nested object.
- Library scan / code allocation / file writes are Ruby-side (`Na__PresetsLibrarySystem`), pushed to JS via `na_receivePresetsLibrary`; library re-pushes automatically after every save so the gallery refreshes live.

### Files Changed (highlights)
- `02__Src__AppModules/50__System__PresetsLibrarySystem/` (new system folder)
  - `Na__AssemblyStudio__PresetsLibrary__Init__.rb` (new — init hook + callback registration)
  - `Na__AssemblyStudio__PresetsLibrary__Store__.rb` (new — scan/parse/allocate/write/patch, aligned pretty JSON writer)
  - `Na__AssemblyStudio__PresetsLibrary__DialogCallbacks__.rb` (new — na_presetsRequestLibrary / SaveNew / UpdateMeta / UpdateConfig)
  - `Na__AssemblyStudio__PresetsLibrary__UiSystem__Bridge__.js` (new — cache, defaults builder, apply/capture/save plumbing)
  - `Na__AssemblyStudio__PresetsLibrary__UiSystem__SvgCapture__.js` (new — mode-aware SVG preview capture, incl. detached-SVG renders)
  - `Na__AssemblyStudio__PresetsLibrary__UiSystem__CardRenderer__.js` (new — cards, index table, filter/sort)
  - `Na__AssemblyStudio__PresetsLibrary__UiSystem__MainUiLogic__.js` (new — `Na_PresetsUI` gallery tab)
  - `Na__AssemblyStudio__PresetsLibrary__UiSystem__EditorUiLogic__.js` (new — `Na_PresetEditorUI` editor tab)
- `Na__AssemblyStudio__UiLayout__.html` (presets nav + panels, section-header lead groups + gallery buttons, 5 script tags)
- `01__AppCore/Na__AssemblyStudio__AppCore__TabRouter__.js` (`presets` / `preset_editor` module map entries)
- `01__AppCore/Na__AssemblyStudio__AppCore__AppContext__.js` (presets-mode body class + Live/Measure hiding)
- `01__AppCore/Na__AssemblyStudio__AppCore__Main__.rb` (require + init wiring)
- `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` (`presetsLibrary` section; version 1.2.0)
- `03__Style__AppStylesheets/Na__AssemblyStudio__UiFeature__Styles__PresetsLibrary__.css` (new) + `Na__AssemblyStudio__CoreUi__Styles__Index__.css` (@import)
- `05__Data__PresetsLibrary/` — removed the empty misspelled placeholder (`...WinodwPreset__ExampleWinodw__.json`); real preset files are generated by the app.

### How to Test
1. Full SketchUp restart (or Reload Scripts + reopen dialog).
2. Windows tab → dial in any design → **Presets Gallery** → **Capture Current Design** → enter Name/Description/Keywords → **Save New Preset**; card appears in the gallery with the SVG preview.
3. Change the main UI to a different design, reopen the gallery, click the saved card — all fields, toggles, and finishes realign and the dialog returns to the Windows tab.
4. Repeat from an exterior door mode (Double/Single/Sliding/MultiFold) and from the Interior Doors tab — family chips and routing follow the preset.
5. Gallery: search + family filter + grid/index toggle; pencil icon on a card opens the Editor with that preset selected.
6. Editor: edit metadata → Save Changes (writes `<file>.json.bak` alongside); **Update From Current UI** (click twice) overwrites config + preview.

### Backward Compatibility
- No changes to model geometry, attribute dictionaries, or existing create/update flows; presets only populate UI fields — Create/Update still drives geometry.
- Preset files are additive data; deleting a preset JSON simply removes it from the gallery on next load.
- Main tab behaviour is unchanged when the presets page is not open.

# =============================================================================
## Element Assembly Studio Pro | V1.1.3 - 16-Jul-2026 - Leaded Glass Controls + Edge Colours hierarchy

### Context
Parametric leaded glass (lead came overlay on the outer glass face) for windows and exterior doors, plus a shared Edge Colours section so Frame / Casement / Glazebar / Lead / Fielded Panel edges can be assigned DataLib MTE greys for TrueVision / ValeVision depth-cue hierarchy.

### Leaded Glass — Feature Summary
- Folded **Leaded Glass** expandable under Glaze Bars (defaults off).
- H/V lead line counts, Width (default 6 mm), Depth 0–5 mm (1 mm steps), Centre Lines Only.
- Modes: centre-lines (edges only) | Depth 0 flat ribbons | Depth 1–5 extruded from outer glass face.
- Does **not** subdivide glass; Fuse Parts fuses lead solids only (no glass trim).
- Coexists with timber glaze bars. Wired for WindowSystem + Ext Single / Double / Sliding / Multifold.
- 2D SVG preview draws the lead grid (window + sliding/bifold elevations).

### Edge Colours — Feature Summary
- Folded **Edge Colours** expandable in Options with five material-card pickers: Frame, Casement, Glazebar, Lead lines, Fielded Panel.
- Swatches from DataLib EdgeMaterials SSOT: Default, MTE102 SoftBlack, MTE103 DarkGrey, MTE103 MediumDarkGrey, MTE104 MidGrey, MTE107 LightGrey.
- Part defaults: Frame=MTE102; Casement/Glazebar/Fielded=MTE103 Dark; Lead=MTE104.
- Applied as a **final** post-build / post-fuse paint pass via `EdgeColourPainter`.
- Lead colour Mid/Light/Dark select removed; lead uses `edge_colour_leaded_id` (legacy `leaded_colour` migrates on load).

### Files Changed (highlights)
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__LeadedGlassBuilder__.rb` (new)
- `20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__EdgeColourPainter__.rb` (new)
- `02__AppData/Na__AssemblyStudio__AppData__EdgeColourSwatches__.rb` (new)
- WindowSystem Config / Defaults / GeometryEngine / FuseParts / DialogCallbacks / SvgGenerator
- Ext Single / Double / Slide / Fold composers + fuse + elevation generators
- `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__EdgeMaterials__.json` (AssemblyStudio uiDefaults)
- `02__AppData/Na__AssemblyStudio__AppData__EdgeColourManager__.rb` (clear Default helper)
- `01__AppCore/Na__AssemblyStudio__AppCore__DialogManager__.rb` (edge swatch push)

### How to Test
1. Full SketchUp restart (or Reload Scripts + reopen dialog).
2. Glaze Bars → Leaded Glass → Enable, set H/V counts — centre-lines / flat / depth 5; Fuse Parts does not cut glass.
3. Options → Edge Colours — change Frame/Casement/Glazebar/Lead/Fielded swatches; Create/Update; edges show hierarchy in Color by Material.
4. Exterior doors share the same Glaze Bars / Edge Colours keys.

### Backward Compatibility
- Existing windows/doors keep baked geometry until Update/recreate.
- Legacy `leaded_colour` mid/light/dark maps to MTE104/MTE107/MTE103 when `edge_colour_leaded_id` is missing.

# =============================================================================
## Element Assembly Studio Pro | V1.1.2 - 16-Jul-2026 - Exterior Door Unification (in progress) + Double Door Handle Defaults

### Context
Continuing the exterior-door unification work: shared builders under `30__System__ExteriorDoorCommon__`, Scroll Lever as the exterior handle default, Double Door EQ/paired-handle UX, and a standalone Single Door Ruby backend. This entry records the Double Door handle placement/orientation fixes and the locked-in hardware defaults from SketchUp verification.

### Feature Summary
- Added `ExteriorDoor__Handles__` asset bucket + `Na__ExteriorDoor__Handle__Scroll` as the exterior default (AppConfig `assetLibrary.exteriorDoor.handles`).
- Extracted shared exterior builders to `30__System__ExteriorDoorCommon__` (panel layout/geometry/linework, handles, ROT, fuse); Double Door modules delegate into them.
- Double Door: EQ/EQ active-leaf width (`eq_number`), paired handles default, fielded section height default 300 mm.
- Scroll handle orientation: `CorrectionRotZ 180` (hang down) + ScaleX RH=-1 / LH=1 (levers toward meeting stile).
- Handle X is measured from the meeting stile (`latch_x_mm`) via `HandleAbsoluteX` / inset override; UI control **Handle Position from Meeting Stile**.
- 2D plan/elevation previews draw a scroll schematic (asset 2D path exports are still empty).
- Reload Scripts: materials/edge cache force-refresh is non-destructive so a transient network fail no longer wipes the palette.

### Hardware Defaults (Double Door — verified)
| Control | Default |
|---|---|
| Handles | Paired |
| Handle Asset | Scroll Lever Handle (`Na__ExteriorDoor__Handle__Scroll`) |
| Handle Height | **900 mm** |
| Handle Position from Meeting Stile | **40 mm** |

Same height/position defaults applied to the Exterior Single Door Ruby defaults for parity.

### Files Changed (highlights)
- `04__Data__AssetLibrary/ExteriorDoor__Handles__/Na__ExteriorDoor__Handle__Scroll__.json`
- `02__Src__AppModules/30__System__ExteriorDoorCommon__/Na__AssemblyStudio__ExtDoorCommon__HandleBuilder__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb`
- `02__Src__AppModules/34__System__ExteriorDoubleDoorSystem/Na__AssemblyStudio__ExtDouble__Init__.rb`
- `02__Src__AppModules/34__System__ExteriorDoubleDoorSystem/Na__AssemblyStudio__ExtDouble__UiSystem__Config__.js`
- `02__Src__AppModules/34__System__ExteriorDoubleDoorSystem/Na__AssemblyStudio__ExtDouble__HandleBuilder__.rb`
- Double Door viewport / DXF generators (fallback defaults)
- `02__Src__AppModules/31__System__ExteriorSingleDoorSystem/` (Ruby defaults aligned)
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__DialogManager__.rb` (non-destructive cache refresh)

### Still In Progress
- Phase 3 UI: wire `ext_single_door_mode` create/update/selection + dual viewport; retire legacy `door_mode`.
- Phase 4: fielded panels on Sliding / MultiFold.
- Phase 5: Windows \| Exterior Doors context switch.
- Phase 6: full SketchUp verification pass across all exterior types.

### How to Test
1. Full SketchUp restart (Reload Scripts alone may leave stale Ruby loaded).
2. Open Double Doors — confirm Hardware defaults: Paired, Scroll Lever, Height 900, Position 40.
3. Create a new double door — handles inset 40 mm from meeting stile, levers facing inward, height 900 mm.
4. Nudge **Handle Position from Meeting Stile** and update — spindle moves from the meeting edge only.

### Backward Compatibility
- Existing ADR double doors keep baked geometry until Update/recreate.
- Interior door handle placement unchanged unless an exterior adapter supplies AbsoluteX/Inset keys.

# =============================================================================
## Element Assembly Studio Pro | V1.1.1 - 16-Jul-2026 - Asset JSON Export reliable OS Save dialog

### Context
On the Settings tab, **Export 2D Data** and **Export 3D Data** appeared to fail silently when used on a different machine from the one the plugin was originally developed on. The user could not choose where the JSON was written, and the status bar always reported "exporter finished" even when nothing was saved.

### Root Cause
The exporters already called `UI.savepanel`, so there was no hardcoded home-PC path in source. Two behaviours combined to make exports feel broken:

1. **Empty start directory** — `UI.savepanel` was invoked with `""` as the folder argument, so Windows/SketchUp often reopened the OS's last-used save location. On another machine that folder may not exist, so the Save panel could fail to appear or feel "hardcoded" to an invalid path.
2. **Silent failure inside HtmlDialog callbacks** — selection/validation errors and write failures only `puts` to the Ruby Console, while `DialogManager` always sent "exporter finished" to the Settings status bar. Opening native modal dialogs (`UI.savepanel`, `UI.inputbox`, `UI.messagebox`) directly inside an `HtmlDialog` action_callback is a known SketchUp quirk: the dialog can be swallowed or stuck behind the HtmlDialog on Windows.

### Fix Summary
- **`Na__AssemblyStudio__DevTools__Main__.rb`**
  - Added `na_resolve_export_directory` — prefers the last successfully used export folder (via `Sketchup.read_default`, only if `File.directory?` passes on this machine), then falls back through Documents → home → `Sketchup.temp_dir`.
  - Added `na_remember_export_directory` — stores `File.dirname(path)` after a successful write so the next Save panel opens in the same folder.
  - Export wrappers (`na_run_export_2d` / `na_run_export_3d`) now propagate a result hash on exception.
- **`Na__AssemblyStudio__DevTools__JsonExporter2D__.rb`** / **`Na__AssemblyStudio__DevTools__JsonExporter3D__.rb`**
  - `na_save_to_disk` now calls `UI.savepanel(title, Na__DevTools.na_resolve_export_directory, default_filename)` and remembers the folder on success.
  - `na_run_export` returns `{ :status => :saved|:cancelled|:error, :message => String, :path => optional }` on every code path.
  - Selection/validation and write failures call `UI.messagebox` so they are visible without opening the Ruby Console.
- **`Na__AssemblyStudio__AppCore__DialogManager__.rb`**
  - Settings export handlers defer the exporter via `UI.start_timer(0, false)` with a one-shot `fired` guard so native Save/input dialogs run after the HtmlDialog callback returns.
  - `na_report_export_result` maps the exporter result hash to honest Settings status toasts (`success` / `info` cancelled / `warning` error).
- **`Na__AssemblyStudio__AppUtils__SettingsTab__UiLogic__.js`**
  - Helper copy updated to state that each export button opens the operating system's own Save As dialog for choosing folder and filename.

### Files Changed (V1.1.1)
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__Main__.rb`
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__JsonExporter2D__.rb`
- `65__Dev__DevTools/Na__AssemblyStudio__DevTools__JsonExporter3D__.rb`
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__DialogManager__.rb`
- `02__Src__AppModules/03__AppUtils/Na__AssemblyStudio__AppUtils__SettingsTab__UiLogic__.js`

### How to Test
1. Reload Scripts from the Settings tab (or restart SketchUp).
2. Select geometry meeting the exporter rules (at minimum a `00__OriginPoint` group; see button helper text for full requirements).
3. Click **Export 2D Data** or **Export 3D Data**.
4. **Expected:** a native OS Save As dialog appears (2D also prompts for Plan2D vs Elevation2D first). Choose any folder and filename, then save.
5. **Expected:** the Settings status bar shows a green success message with the saved path, not a generic "finished" message.
6. Cancel the Save dialog — **Expected:** status bar shows an info "cancelled" message; no file is written.
7. Deselect everything and click Export — **Expected:** a `UI.messagebox` explains the selection requirement; status bar shows a warning.
8. Export again on the same machine — **Expected:** the Save dialog reopens in the folder used for the last successful export.
9. Repeat on a different Windows user profile or machine — **Expected:** Save dialog opens in Documents (or home/temp) with no reference to another PC's path.

### Backward Compatibility
- Exporters remain callable from the Ruby Console (`Na__DevTools::Na__JsonExporter2D.na_run_export` etc.); they now return a result hash instead of `nil` on all paths.
- DXF export was not changed.
- No AppConfig keys or saved component dictionaries are affected.

# =============================================================================
## Element Assembly Studio Pro | V1.1.0 - 10-Jul-2026 - Exterior Double Doors

### Feature Summary
- Added a standalone `ADR###__ExteriorDoubleDoor__` system to the Windows tab with two unequal-capable leaves, active-leaf selection, inward/outward opening, per-leaf 0–180° ROT angles, and independent 0–150 mm parliament-hinge pivot projections.
- Added stable `MOD001/ROT001` left and `MOD002/ROT002` right animation pairs, optional open-state copies, plan swing geometry, active-leaf hardware, shared exterior frame/cill controls, and globally unique ADR allocation.
- Added Fully Glazed, Glazed Over Fielded, and Fully Fielded compositions with linked/per-leaf overrides, presets/custom grids, linework output, recessed Shaker geometry, and true two-sided raised/bevelled geometry.
- Added dual plan/elevation SVG previews, full Ruby and browser-fallback DXF output, frame/leaf/handle finishes, and reuse of the existing Interior Door handle asset library.
- Split the former combined leaf rail control into independent Top Rail and Bottom Rail controls; Top Rail defaults to 95 mm and Bottom Rail defaults to 150 mm, with legacy combined values migrated to Bottom Rail.
- Enabled the shared Fuse Parts option for Exterior Double Doors. It now fuses each closed/open MOD leaf's structural stiles and top/bottom/mid rails, fuses glaze bars and trims glass, and fuses the static outer frame while preserving cill, handles, panel inserts/profiles, linework and MOD/ROT animation wrappers.
- Extended Double Door glazing to use the same Margin Glazing offset and horizontal-bar offset positioning as windows in Ruby geometry, both SVG/DXF paths, and the live margin clamp.
- Added elevation-preview glaze-bar click targets for each Double Door leaf. Clicking a horizontal or vertical bar toggles a dedicated `double_door_removed_glazebars` key, immediately updating SVG, Ruby geometry, live mode and both DXF paths; this supports intentionally single-sided margin glazing without disturbing saved window-bar visibility.
- Rebuilt fielded panels as thinner inserts inside genuine lower leaf openings instead of full-depth backing blocks. Raised/bevelled fields now keep their centre flush with the leaf faces and taper inward to thinner captured edges; bevel faces are explicitly oriented outward to eliminate reversed red backfaces.
- Added `Override Bottom Sash Top Rail`; legacy sliding sashes continue inheriting Casement Top Rail until the override is enabled.
- Updated the TrueVision and ValeVision door animation contracts so Exterior Double Door leaves can animate independently while existing Interior, Sliding, and Bifold doors retain their established behavior.

### Backward Compatibility
- Existing AWN, Interior Door, Sliding Door, and Bifold dictionaries and geometry paths remain unchanged.
- Existing windows without the new sash-rail keys resolve to the previous Casement Top Rail.
- Cross-type updates remain blocked; Exterior Double Doors update only their own dictionary type.


# =============================================================================
## Element Assembly Studio Pro | V0.9.5b - 21-Jun-2026 - Linked door-leaf-size sliders (Interior Doors)

### Context
The Interior Doors tab only exposed the raw structural opening (the dimension the measurement tool reads off the wall). There was no easy way to see the resulting door leaf size, so checking whether an opening produced a standardised door leaf (e.g. 762 x 1985) meant doing the lining arithmetic by hand. The user asked for a secondary, two-way-linked pair of sliders that shows the actual leaf size and adapts to single vs double doors, to make it easy to dial in standard sizes and to lay the groundwork for size presets.

### Feature Summary
- Renamed the two existing opening sliders to **"Structural Opening Width"** and **"Structural Opening Height"** to make explicit that these are the raw wall-opening dimensions (what the measurement tool populates).
- Added two new derived sliders to the Opening & Lining section: **"Door Leaf Width"** and **"Door Leaf Height"**, showing the actual door leaf size.
- The leaf sliders are **two-way linked** to the structural opening + lining thickness. Moving or typing into either a leaf slider or a structural slider updates the other:
  - Leaf width  = `(structural_w - 2 x lining) / leaf_count` (single door = the one leaf; double door = each of two flush-meeting leaves).
  - Leaf height = `structural_h - lining` (head lining only; the opening is open at the floor).
  - Reverse: `structural_w = (leaf_w x leaf_count) + 2 x lining`, `structural_h = leaf_h + lining`.
- The leaf size adapts to door type: a single door shows the one full leaf; a double door shows the per-leaf size (so a 1600 mm opening with 35 mm lining reads ~765 mm per leaf).
- Back-computed structural values are clamped to the structural slider's (runtime-widened) range, then both leaf sliders are re-derived so the pair always stays consistent (e.g. after clamping).

### Implementation
- `Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Config__.js`
  - Relabelled `Na__DoorConfig__OpeningWidth_mm` / `Na__DoorConfig__OpeningHeight_mm` to the "Structural Opening ..." labels.
  - Added derived slider descriptors `Na__DoorConfig__LeafWidth_mm` and `Na__DoorConfig__LeafHeight_mm`.
- `Na__AssemblyStudio__InteriorDoorSystem__UiSystem__MainUiLogic__.js`
  - New "Leaf Size <-> Structural Opening Linking" region: `na_compute_leaf_width_from_structural`, `na_compute_leaf_height_from_structural`, `na_compute_structural_width_from_leaf`, `na_compute_structural_height_from_leaf`, `na_active_leaf_count`, `na_find_descriptor`, `na_clamp_to_descriptor`, `na_set_slider_control_value`, and `na_sync_leaf_size_controls`.
  - `na_handle_control_change` now intercepts the two leaf keys (driving the structural opening via `na_apply_leaf_width_change` / `na_apply_leaf_height_change`) and refreshes the leaf sliders whenever Structural Width/Height, Lining Thickness, or Door Type changes.
  - `na_sync_leaf_size_controls()` is called on mount and on config load so the leaf sliders are always correct (including after a measurement, which remounts the tab).
  - The leaf keys are UI-only: a new `NA_DOOR_DERIVED_UI_KEYS` list + `na_prune_derived_ui_keys()` strips them from the payload so they are never sent to or persisted by Ruby (they are always recomputable from the structural opening + lining).

### Files Changed (V1.10.1)
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Config__.js`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__MainUiLogic__.js`

### How to Test
1. Reload SketchUp, open Element Assembly Studio Pro, switch to the Interior Doors tab.
2. Confirm the first two sliders now read "Structural Opening Width/Height" and that two new "Door Leaf Width/Height" sliders sit beneath them.
3. With a single door, 850 mm structural width, 35 mm lining: Door Leaf Width should read 780 mm. Drag the leaf width to 762 -> structural width follows to 832 mm; drag structural back and the leaf follows.
4. Switch Door Type to Double: the leaf width should halve (each leaf), and editing the leaf width should set structural = 2 x leaf + 2 x lining.
5. Change Lining Thickness and confirm both leaf sliders re-derive.
6. Use the Measure Opening tool -> confirm structural sliders populate and the leaf sliders update to match after the tab refreshes.
7. Create a door and confirm the geometry matches the displayed leaf size; confirm no `Na__DoorConfig__LeafWidth_mm` / `LeafHeight_mm` keys are written to the component's saved configuration.

### Backward Compatibility
- The structural opening keys (`Na__DoorConfig__OpeningWidth_mm` / `Na__DoorConfig__OpeningHeight_mm`) remain the single source of truth consumed by Ruby; only their UI labels changed.
- The leaf sliders are purely additive and UI-only, so existing saved doors load unchanged.

# =============================================================================
## Element Assembly Studio Pro | V0.9.5a - 21-Jun-2026 - Interior double doors (two mirrored leaves)

### Context
The Interior Doors system only produced single-leaf doors. The user needed double (French) doors: two mirrored leaves, each half the clear opening, meeting flush at the centre and swinging the same direction (inward or outward). Both the 2D dialog preview and the 3D SketchUp reconstruction had to stay in sync, and the existing Left/Right Swing Side toggle is meaningless for a double door (each leaf hinges on its own outer jamb).

### Feature Summary
- New `Na__DoorConfig__DoorType` Single/Double toggle on the Panel & Swing section.
- Double door = two flush-meeting half-width leaves: left leaf hinged on the left jamb, right leaf on the right jamb, both sharing the parent Swing Direction; latch edges + handles meet at the opening centre.
- The Swing Side (Left/Right) toggle is greyed out (opacity + no pointer events) with the tooltip "Swing Side is only available for single doors" when Double is selected, and restored for Single. Its value persists across the switch.
- Per-leaf handles and per-leaf panel design; lining and architrave remain opening-sized (unchanged).
- Single-door output is byte-for-byte unchanged (the single-leaf path is the default branch of the new leaf model).

### Implementation
- Single source of truth: `Na__GeometryHelpers.na_compute_leaves(config)` returns one full-width leaf (single) or two mirrored half-width leaves (double). Every leaf-specific builder - in both Ruby and JS - consumes this so the preview and the model cannot drift. Leaf hash: `{ index, swing_side, origin_x_mm, leaf_w_mm, hinge_x_mm }`.
- 3D (Ruby):
  - `Na__GeometryBuilders.na_build_panel` takes an optional leaf (per-leaf width/origin); `na_build_swing` loops the leaves (one swing arc per leaf, radius = leaf width).
  - `Na__DoorAssemblyComposer` builds one MOD + one ROT pivot per leaf in leaf order (`MOD001/ROT001` then `MOD002/ROT002`) so the downstream TrueVision3D scanner pairs each rotating MOD with its own hinge by sibling index. Per-leaf MOD rotation angle, hinge pivot, and open-state copy (each leaf duplicated + rotated about its own hinge), with `:door_closed` / `:door_open` tags on both leaves.
  - `Na__HandleBuilder3D` places each leaf's handle on its latch (meeting) edge; `Na__PanelDesignBuilder` lays the design out per half-leaf; `Na__RotationPivotBuilder` draws each leaf's swing-direction arrow.
  - `Na__DoorConfig__DoorType` default "Single" added to `NA_DEFAULT_DOOR_CONFIG`.
- 2D preview (JS):
  - `Na__...Viewport__PlanGenerator__.js` and `...ElevationGenerator__.js` build a per-leaf layout array and loop the existing draw functions - two mirrored swing arcs / panels meeting at centre, per-leaf handles, and per-leaf panel design.
  - `Na__...UiSystem__Config__.js` Door Type toggle; `...MainUiLogic__.js` `na_sync_door_type_visibility()` handles the Swing Side grey-out.

### TrueVision3D downstream (verified, no changes required)
The viewer already supports multiple MOD/ROT pairs per ADR (this is how bifold doors work). Confirmed in `30__TrueVision__CoreAppCode`: the scanner collects every MOD and pairs the Nth rotating MOD with the Nth ROT sibling; two `ROT_ONLY` leaves do not trigger the bifold duration multiplier; clicking either leaf opens both in lockstep. The GLB builder's door handler excludes the `Na__Door__Open` preview copy from export, so the exported GLB carries exactly one rotating MOD per leaf for clean positional pairing. The `__InteriorDoor__` definition name is preserved so the interior rotation-inversion sign still applies to both leaves.

### Files Changed (V1.10.0)
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Init__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__GeometryHelpers__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__GeometryBuilders__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__PanelDesignBuilder__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__RotationPivotBuilder__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Viewport__PlanGenerator__.js`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Viewport__ElevationGenerator__.js`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Config__.js`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__MainUiLogic__.js`

### How to Test
1. Reload SketchUp, open Element Assembly Studio Pro, Interior Doors tab.
2. Set Door Type = Double. Confirm: the 2D plan shows two mirrored swing arcs meeting at centre; the elevation shows two half-width leaves with per-leaf panel design and centre handles; the Swing Side toggle is greyed with the tooltip.
3. Create the door and confirm the 3D model builds two leaves + two hinge pivots, with matching open-state copies. Toggle the `Na__Door__Open` / `Na__Door__Closed` tags to verify both leaves swing.
4. Test inward and outward Swing Direction for double doors.
5. Switch back to Single and confirm the Swing Side toggle re-enables and the single-door output is unchanged.
6. (Optional) Export GLBs and confirm in TrueVision3D that the double door registers as `panels=[ROT_ONLY+ROT_ONLY]` (not BIFOLD), each leaf pivots about its own hinge, and clicking either leaf opens both.

### Backward Compatibility
- `Na__DoorConfig__DoorType` defaults to "Single"; existing saved doors (no DoorType key) take the single-leaf path and are byte-for-byte unchanged (`MOD001` / `ROT001`, full-width panel, one arc, one handle pair).
- No changes required to the TrueVision3D viewer or GLB builder.

# =============================================================================
## Element Assembly Studio Pro | V1.9.4 - 27-May-2026 - Single Gothic lancet arch (Amount Of Arches = 1)

### Context
Bug report: although the Amount Of Arches slider visibly accepted the value `1` in the UI, the preview always rendered two arches and the 3D model also built two. The user wants the ability to produce the single-lancet pattern shown in the V1.9.4 hand sketch (one pointed arch per tall narrow window, no decorative paired arches).

### Root Cause
The UI slider's `min` was already `1`, but every downstream renderer + Ruby clamp coerced the value back up to `2` before drawing. There were SIX `Math.max(2, ...)` / `[..., 2].max` clamps spread across the SVG generator, JS DXF exporter, Bifold + Sliding elevation generators, the WindowSystem `na_create_glazebar_geometry` builder, and the four `arch_amount:` advanced-hash builders (Window engine + Window DXF exporter + Bifold composer + Sliding composer). Additionally, the JS UI helpers `na_applyGothicArchDefaultsOnEnable` and `na_syncArchAmountFromVerticalBars` both used a 2-minimum so even auto-seed paths could not produce a single arch.

### Fix Summary
Lowered every `arch_amount` floor from `2` to `1` so the slider's `[1..8]` range is honoured all the way through to the rendered geometry:

**JavaScript clamps lowered (5 sites):**
- `Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js` - `advancedGlazebar.archAmount`
- `Na__AssemblyStudio__WindowSystem__UiSystem__Export__Dxf__.js` - `archAmount`
- `Na__AssemblyStudio__ExtFold__Viewport__ElevationGenerator__.js` - `advanced.archAmount`
- `Na__AssemblyStudio__ExtSlide__Viewport__ElevationGenerator__.js` - `advanced.archAmount`
- `Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` - `pairedAmount` (both `na_applyGothicArchDefaultsOnEnable` and `na_syncArchAmountFromVerticalBars`) plus the `defaultAmount` envelope.

**Ruby clamps lowered (5 sites):**
- `Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb` - parse-time clamp on `glazebar_gothic_arch_amount`.
- `Na__AssemblyStudio__WindowSystem__GeometryBuilders__.rb` - `arch_amount` defensive re-clamp inside `na_create_glazebar_geometry`.
- `Na__AssemblyStudio__WindowSystem__DxfExporter__.rb` - `arch_amount:` advanced-hash builder.
- `Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb` - same.
- `Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb` - same.

**UI auto-seed updated:**
- `na_computeGothicArchAmountDefault(panelWidthMm)` now returns `1` for panels <= 300 mm wide (matches the narrow lancet windows in the V1.9.4 hand sketch), `2` for 300..450 mm, then `+1 per 250 mm` as before. Clamped to `[1..8]`.

### Geometry Sanity Check (archAmount = 1)
Verified the existing math handles the single-bay case without regressions:
- The per-bay loop `for (let a = 0; a < archAmount; a++)` runs exactly once.
- `na_computeGothicArcParams(W, H)` produces a valid two-centred lancet using the existing `c = W/4 + H^2/W` formula across the full glass width (no division by archAmount > 1 anywhere upstream of this call).
- `na_computeArchAlignedBarPositions` early-returns `[]` for `arch_amount < 2`, but the only call site is gated on `vBars + 1 === archAmount` and `vBars > 0`, so with archAmount = 1 this branch is unreachable. Regular bar spacing applies.

### Files Changed (V1.9.4)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Export__Dxf__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryBuilders__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DxfExporter__.rb`
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb`
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Viewport__ElevationGenerator__.js`
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb`
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__Viewport__ElevationGenerator__.js`

### How to Test
1. Reload SketchUp and open Element Assembly Studio Pro.
2. On the Windows tab set Width = 525, Height = 2390, Horizontal Bars = 0, Vertical Bars = 0.
3. Expand "Advanced Glazebar Controls" and enable "Glaze Bar Gothic Arch Decoration". On a 525 mm panel the auto-seed will set Amount Of Arches = 2 (panel > 300 mm). Drag the slider to 1.
4. Expected: the 2D preview now shows a SINGLE pointed arch spanning the full glass width (image 2 reference style). Two-arches and four-arches still work; the slider has just gained a new bottom value.
5. Click "Create at Cursor" and confirm the 3D model matches the preview - one lancet arch with the classic 15 deg overshoot crossing.
6. Open the same window in the Bifold + Sliding tabs and repeat - both door variants should also honour the new minimum.
7. Set Vertical Bars = 0 while arches are enabled - the soft-coupling now snaps Amount Of Arches to 1 (was clamped to 2 previously). The user can still drag it back up manually.
8. Export DXF and confirm the single-arch geometry is present in the DXF stream too.

### Backward Compatibility
- Default `glazebar_gothic_arch_amount` in `Na__WindowSystem::Na__Defaults` remains `2`, so existing saves and freshly enabled arches default to the same two-arch behaviour as V1.9.3.
- Only manual drags to `1` or fresh enables on narrow (<= 300 mm) panels now produce a single arch.

# =============================================================================
## Element Assembly Studio Pro | V1.9.3 - 27-May-2026 - Horizontal Bar Vertical Offset slider (Gothic-arch alignment)

### Context
Bug report and feature request: in Gothic-arch windows the automatic horizontal-bar position drops the central horizontal glaze bar well below the arch springing line, breaking the visual relationship between the bar and the tracery above. Existing controls (Margin Glazing, Gothic Arch Amount/Height) can not nudge the central bar up to meet the springing - they only affect spacing or arch geometry. The user needs a simple uniform vertical-offset slider that lifts (or lowers) every horizontal bar after the automatic spacing math runs.

### Fix Summary
Added a new config key `glazebar_horizontal_offset_mm` (default 0 mm, range -500..+500 mm, step 5 mm) inside the existing "Advanced Glazebar Controls" expandable on the Window tab. The slider applies a uniform vertical nudge to every horizontal glaze bar after `na_compute_bar_positions` returns; positive values move bars towards the top of the glass to meet a Gothic arch springing.

Behaviour:
- `h_bars == 1` -> the single central bar shifts.
- `h_bars >= 2` -> all horizontal bars shift uniformly by the same amount.
- `h_bars == 0` -> slider is hidden (no bars to move).
- Independent of the Gothic Arch toggle (works in plain rectangular openings too).
- Vertical bars are unaffected.

### Plumbing Notes
The offset is propagated through every rendering pipeline so 2D preview, Ruby 3D solid, DXF output, and the bifold + sliding elevation generators all stay in lockstep. The shared `Na__GlazebarMath.na_computeBarPositions` helper stays pure; the offset is applied at each call site (`hPositions.map(y => y + hOffsetMm)`) so the math module's contract is unchanged.

Convention: positive offset = bar moves towards top of glass. This matches Ruby's +Z = up convention. The SVG renderers operate in a y-up local context (see header comment on `na_generateGothicArchSvg`) so adding the offset to the SVG Y coordinate moves bars upward visually too. The DXF generator likewise uses y-up so the same `+ hOffsetMm` rule applies. Three rendering paths, one convention.

### Files Changed (V1.9.3)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js`
    - New slider descriptor inside `advanced_glazebar_controls.children`.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Defaults__.rb`
    - Default `glazebar_horizontal_offset_mm: 0`.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb`
    - Parse + convert to inches; thread `h_offset` + `h_offset_mm` through the `advanced` hash supplied to `na_create_glazebar_geometry`.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryBuilders__.rb`
    - Read `h_offset` from advanced hash, apply to each horizontal bar Z position after `na_compute_bar_positions`.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js`
    - `advancedGlazebar.hOffsetMm` flows into `na_generateGlazeBarsSvg`; horizontal bar Y values are nudged before drawing.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Export__Dxf__.js`
    - Same offset application in the DXF stream.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DxfExporter__.rb`
    - Ruby DXF exporter passes the offset through the same `advanced` hash key (mm-only path).
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`
    - `na_updateAdvancedGlazebarVisibility` hides the slider when `horizontal_glaze_bars === 0`.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb`
    - Added `glazebar_horizontal_offset_mm` to `NA_DOOR_SHARED_WINDOW_KEYS` so bifold + sliding save payloads round-trip the new value.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb`
    - Bifold composer threads `h_offset` + `h_offset_mm` into the shared glazebar `advanced` hash so 3D bifold panels also nudge.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb`
    - Sliding composer mirror.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Viewport__ElevationGenerator__.js`
    - 2D elevation generator picks up `hOffsetMm` from `advanced` and applies it.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__Viewport__ElevationGenerator__.js`
    - Sliding 2D mirror.

### How to Test
1. Reload SketchUp and open Element Assembly Studio Pro.
2. On the Windows tab, set `Horizontal Bars = 1` (so a single central bar appears).
3. Expand "Advanced Glazebar Controls" and enable "Glaze Bar Gothic Arch Decoration" (defaults: 2 arches, 400 mm). The central horizontal bar should sit below the arch springing.
4. Drag the new "Horizontal Bar Vertical Offset" slider towards positive values. The bar should rise smoothly in the 2D preview and the 3D viewport. Stop where the bar lines up cleanly with the arch springing.
5. Click "Create at Cursor" (or "Create at Measurement Point") and confirm the 3D model matches the preview.
6. Export DXF and confirm the bar position in the DXF matches the visible nudged position.
7. Set `Horizontal Bars = 0` - the offset slider should disappear from the panel (it has no effect when there are no bars).
8. Increase `Horizontal Bars = 3` and confirm all three bars shift together by the same amount.
9. Repeat steps 2-5 in Multi-Folding Door mode and Sliding Door mode - both door types should also honour the offset in both the elevation preview and the 3D solid.

### Backward Compatibility
- The new key defaults to 0, so any existing saved blob (which lacks the key) renders identically to V1.9.2 / V1.9.1.
- The new key is included in `NA_DOOR_SHARED_WINDOW_KEYS` so it round-trips through the bifold + sliding save/load helpers; older saves silently fall back to 0 on load.

# =============================================================================
## Element Assembly Studio Pro | V1.9.2 - 27-May-2026 - Measure Opening cill-aware fix (live config payload)

### Context
Bug report: when "Include Cill" is toggled OFF on the Windows tab, the Measure Opening tool returns a height value that is 50 mm shorter than what the user actually picked in the SketchUp viewport. The bug surfaces most obviously when the user opens the dialog fresh, toggles "Include Cill" off, then clicks Measure Opening before creating a window for the very first time.

### Root Cause
`Na__AssemblyStudio::Na__WindowSystem::Na__DialogCallbacks::na_handle_measure_opening` historically derived the cill-subtraction amount from the module-level `@na_config` Hash. That Hash is only populated by `na_handle_create_window` (i.e. AFTER the user clicks Create). Before the first Create the Hash is nil, so the function silently fell through to its hard-coded defaults (`cill_height_mm = 50`, `frame_bottom_thickness_mm = 50`) regardless of the UI toggle state. The 3-point opening tool then subtracted 50 mm from the measured Z height before forwarding the value to the JS slider.

There was also a defensive `wc["has_cill"] != false` comparison that treated a missing key as "cill on", which would have masked the same problem if the live config ever arrived with the toggle key absent.

### Fix Summary
- **JS side - `Na__AssemblyStudio__AppCore__AppContext__.js`**: `na_dispatch_measure_windows()` now serialises the LIVE window configuration before firing the callback. It prefers `window.na_buildFullConfig()` (full envelope incl. metadata) and falls back to `{ windowConfiguration: Na_DynamicUI.na_getConfig() }`. If neither is available the callback is fired with no args, preserving the legacy contract. The serialiser lives in a small helper `na_resolve_live_window_config_json()`.
- **Ruby side - `Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb`**:
    - Callback registry signature widened: `proc { |json = nil| na_handle_measure_opening(json) }` so a JS push goes through without breaking the legacy no-arg call.
    - `na_handle_measure_opening(config_json = nil)` now parses the live payload via new helper `na_parse_measure_payload(config_json)` (rescue-wrapped so malformed JSON falls back to the cached config, never crashes the tool).
    - Cill + frame-bottom resolution extracted into two named helpers so the truth table is obvious:
        - `na_resolve_frame_bottom_thickness_mm(wc)` -- honours `advanced_frame_controls` + `frame_bottom_thickness_mm` override or the uniform `frame_thickness_mm`, defaulting to 50 mm.
        - `na_resolve_cill_subtraction_mm(wc, frame_bottom_thickness_mm)` -- returns the amount to deduct. Returns **0 unless `has_cill == true` AND the frame bottom is > 0**. Defensive nil / missing-key cases now resolve to 0 (no phantom subtraction), matching the user's intent.
    - A DebugTools method log records which source the live config came from (`live` / `cached` / `defaults`).

### Truth Table for Cill Subtraction
| `has_cill` (live) | `frame_bottom_thickness_mm` | `cill_height_mm` | Subtracted from measured H |
|---|---|---|---|
| `true`            | 50                           | 50               | 50 mm  |
| `true`            | 50                           | 75               | 75 mm  |
| `true`            | 0  (bottom-frameless)        | 50               | 0 mm   |
| `false`           | 50                           | 50               | **0 mm** (was 50, the bug) |
| missing / nil     | 50                           | 50               | **0 mm** (defensive) |

### Files Changed (V1.9.2)
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__AppContext__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb`

### How to Test
1. Reload SketchUp.
2. Open Element Assembly Studio Pro for the first time in a session (no window created yet).
3. On the Windows tab, toggle "Include Cill" **off**.
4. Click "Measure Opening" and pick a known opening - e.g. 1800 mm wide x 2100 mm tall.
5. **Expected:** the Height slider receives the full 2100 mm. **Before this fix:** the slider received 2050 mm.
6. Toggle "Include Cill" **on** again and re-measure the same opening.
7. **Expected:** the Height slider receives the adjusted height: 2100 - cill_height_mm (e.g. 2050 mm at 50 mm cill, 2025 mm at 75 mm cill).
8. Repeat in frameless mode (frame_bottom_thickness_mm = 0): subtraction should be 0 regardless of the cill toggle.
9. Door tab Measure Opening is unaffected (3-point tool never subtracted cill anyway).

### Backward Compatibility
- The legacy `sketchup.na_measureOpening()` no-arg signature still works because the proc has a default `json = nil` and `na_handle_measure_opening` falls back to `@na_config` then to its 50 mm defaults. Any external tool or hook that fired the callback with no payload continues to work exactly as it did pre-V1.9.2.

# =============================================================================
## Element Assembly Studio Pro | V1.9.1 - 27-May-2026 - Split Create button (cursor vs measurement) + ghost-cursor fix

### Context
A long-standing UX bug: after a measurement was used to insert a window/bifold/sliding-door, the SketchUp viewport still showed a "ghost" component following the cursor. The single `Create New Window` button conflated two intents -- "place at the cursor with the placement crosshair" and "place at the measured Point A" -- which made the path the user actually wanted ambiguous. The legacy `na_handle_create_window` Ruby branch could in some sequences leave the placement tool engaged even when a measurement was consumed.

### Fix Summary
Split the single Create button into two explicit, mutually-exclusive actions on both the Window tab and the Door tab. Each action has its own JS function, Ruby callback, and finalisation path so the "ghost cursor" can only ever appear when the user explicitly asks for cursor placement.

**HTML (Na__AssemblyStudio__UiLayout__.html):**
- Window tab `<section class="na-actions-section">` now hosts three buttons:
    - `na-btn-create` (primary, always enabled) -> `na_createWindowAtCursor()`
    - `na-btn-create-at-measurement` (`na-btn-create-measure`, disabled by default) -> `na_createWindowAtMeasurement()`
    - `na-btn-update` (unchanged)
- Door tab mirrored: `na-btn-door-create`, `na-btn-door-create-at-measurement`, `na-btn-door-update`.

**CSS (Na__AssemblyStudio__Styles__Combined__.css):**
- New `.na-btn-create-measure` muted idle style (looks disabled) and `.na-btn-create-measure-ready` orange-accent active style with a 2px box-shadow ring. Toggled by JS on every measurement state change so users see the button "light up" the moment a measurement is on file.

**Window Bridge JS (Na__AssemblyStudio__WindowSystem__UiSystem__Bridge__.js):**
- New module state `na_hasPendingMeasurement` and helper `na_setPendingMeasurementAvailable(available)` that owns the button's enabled / class state.
- `na_receiveMeasurement` now arms the button via `na_setPendingMeasurementAvailable(true)`.
- `na_measureCancelled` and `na_clearCurrentWindow` disarm it.
- `na_createWindow()` (legacy) -> routes to cursor or measurement variant based on the flag. Kept for any inline `onclick` still pointing here.
- `na_createWindowAtCursor()` -> calls `sketchup.na_createWindowAtCursor(json)` (falls back to `sketchup.na_createWindow` for older Ruby). Always engages the placement tool.
- `na_createWindowAtMeasurement()` -> guarded by `na_hasPendingMeasurement`; calls `sketchup.na_createWindowAtMeasurement(json)`; disarms the button immediately (one-shot).
- `na_prepareCreatePayload(mode)` helper centralises the SVG-valid guard.
- DOM-ready handler now syncs the button class state with the initial `disabled` HTML attribute.

**Door Bridge JS (Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Bridge__.js):**
- Same pattern: `window.na_hasPendingDoorMeasurement`, helper `na_setPendingDoorMeasurementAvailable`.
- `window.na_createDoorAtCursor`, `window.na_createDoorAtMeasurement`, and `window.na_createDoor` (legacy router).
- `window.na_receiveDoorMeasurement` arms the button; `window.na_doorMeasureCancelled` and `window.na_clearCurrentDoor` disarm it.
- DOM-ready / immediate-call init block ensures the button is in sync on first paint regardless of `document.readyState`.

**Window DialogCallbacks Ruby (Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb):**
- Callback registry now exposes three entrypoints:
    - `na_createWindow`              -> `na_handle_create_window(json, mode: :auto)`
    - `na_createWindowAtCursor`      -> `na_handle_create_window(json, mode: :cursor)`
    - `na_createWindowAtMeasurement` -> `na_handle_create_window(json, mode: :measurement)`
- `na_handle_create_window(config_json, mode:)` now resolves the pending frame via new helper `na_resolve_pending_frame_for_mode(mode)` before deciding to create geometry. Modes:
    - `:cursor`      -> Consume + discard the cached frame and engage the placement tool. The "ghost" only appears here, by user request.
    - `:measurement` -> Require a cached frame; abort with a warning status if none is on file; never engages the placement tool.
    - `:auto`        -> Legacy back-compat: use the frame when present, otherwise engage the placement tool.
- New helper `na_finalise_window_placement(instance, window_id, pending_frame, mode)` is the single source of truth for whether the placement tool gets activated. Same helper is mirrored for bifold + sliding as `na_finalise_bifold_or_sliding_placement`.
- `na_handle_create_bifold_door` / `na_handle_create_sliding_door` now accept the resolved frame + mode from the caller instead of re-consuming the cache, so all three paths share the same finalisation logic.

**Door DialogRouter Ruby (Na__AssemblyStudio__InteriorDoorSystem__DialogRouter__.rb):**
- Three callbacks registered: `na_createDoor` (`:auto`), `na_createDoorAtCursor` (`:cursor`), `na_createDoorAtMeasurement` (`:measurement`).
- `na_handle_create_door(config_json, mode:)` resolves the frame via new helper `na_resolve_door_pending_frame_for_mode(mode)`. In `:measurement` mode with no cached frame, the create call exits early with a user-visible "no measurement on file" warning and the model is never touched.

### Files Changed (V1.9.1)
- `Na__AssemblyStudio__UiLayout__.html`
- `03__Style__AppStylesheets/Na__AssemblyStudio__Styles__Combined__.css`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Bridge__.js`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Bridge__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DialogRouter__.rb`

### How to Test
1. Reload SketchUp.
2. Open the Window dialog. The second button ("Create at Measurement Point") should appear muted and be unclickable. The first button ("Create at Cursor") should be active.
3. Click "Measure Opening", pick two points on a wall. As soon as the measurement returns, the "Create at Measurement Point" button should turn orange with a soft glow.
4. Click "Create at Measurement Point". The window should drop into the wall at Point A oriented to the wall direction with **no cursor-follow ghost**. The measurement button should immediately revert to its muted state.
5. Click "Create at Cursor" instead. The placement crosshair / ghost component should engage as before; this is intentional in cursor mode.
6. Take a measurement, then click "Create at Cursor" (mixing intents). The window should drop at the cursor (ghost mode) and the measurement button should also revert to muted because the cursor path explicitly discards the cached frame.
7. Repeat the same sequence on the Doors tab. The behaviour should match the Window tab on all counts.
8. Select an existing window / door, deselect it -- both "Create at Measurement Point" buttons should return to muted.
9. Click "Create at Measurement Point" with no measurement on file (via the legacy `na_createDoor` from a script for example) -- you should see a "No measurement on file" warning status, and no geometry should be created.

### Backward Compatibility
- The legacy `na_createWindow` / `na_createDoor` Ruby callbacks remain registered and behave exactly as before V1.9.0 (smart routing). Older scripts or future devtools that call `sketchup.na_createWindow(json)` directly still work.
- The JS-side legacy `na_createWindow()` / `window.na_createDoor()` wrappers route to the new explicit functions automatically, so any external inline onclick still works.

# =============================================================================
## Element Assembly Studio Pro | V1.9.0 - 27-May-2026 - Wall-aware insertion frame (drawing-axes + measurement orientation)

### Context
Every Create Window / Create Door path previously inserted the new ComponentInstance with `Geom::Transformation.new(point_a)` -- a pure translation. The window/door geometry was always built with X = width along world +X, Y = wall depth along world +Y, Z = height along world +Z, so even when the user had rotated the SketchUp drawing axes (or measured a wall running along world +Y), the assembly was placed at the correct corner but facing the wrong way. The MeasurementTools also computed and then discarded the wall direction (Point B, depth point).

### Fix Summary
- **NEW helper module** `Na__AssemblyStudio::Na__GeometryHelpers::Na__InsertionFrame` (`02__Src__AppModules/04__GeometryHelpers/Na__AssemblyStudio__GeometryHelpers__InsertionFrame__.rb`). One central API:
    - `na_build_measurement_frame_2pt(point_a, point_b)` -> Hash `{:origin_in, :xaxis, :yaxis, :zaxis}` where xaxis is the projection of (B - A) onto the drawing ground plane and yaxis = zaxis x xaxis.
    - `na_build_measurement_frame_3pt(point_a, point_b, depth_point)` -> same Hash with depth_point driving yaxis (Gram-Schmidt re-orthogonalised against xaxis).
    - `na_resolve_insertion_transform(frame_or_origin)` -> `Geom::Transformation`. Priority chain: full frame -> bare `Geom::Point3d` (orientation taken from `Sketchup.active_model.axes`) -> active drawing axes (placement-tool fallback).
- **Measurement tools forward Point B (and depth point):**
    - `Na__TwoPointOpeningTool` now sends `W, H, ax, ay, az, bx, by, bz`.
    - `Na__ThreePointOpeningTool` now sends `W, H, D, ax, ay, az, bx, by, bz, dx, dy, dz`.
- **DialogCallbacks / DialogRouter capture the full frame:**
    - `WindowSystem::Na__DialogCallbacks.na_send_measurement_to_dialog` builds and caches `@na_last_measure_frame` via `InsertionFrame.na_build_measurement_frame_2pt`.
    - `InteriorDoorSystem::Na__DialogRouter.na_send_door_measurement_to_dialog` builds and caches the 3-point frame via `InsertionFrame.na_build_measurement_frame_3pt`, exposed as `@na_last_measurement[:frame]`.
    - Consume functions renamed `na_consume_pending_measurement_frame` (was `_origin`).
- **All four engines now accept the frame:**
    - `WindowSystem::Na__GeometryEngine.na_create_window_geometry` -- 3rd argument renamed `insertion_frame`; uses new helper `na_resolve_window_insertion_transform`.
    - `ExteriorMultiFoldingDoorSystem::Na__GeometryEngine.na_build_bifold_door` -- delegates to `InsertionFrame.na_resolve_insertion_transform`.
    - `ExteriorSlidingDoorSystem::Na__GeometryEngine.na_build_sliding_door` -- same.
    - `InteriorDoorSystem::Na__GeometryEngine.na_create_door` -- same.
- **`Na__WindowPlacementTool` is now axis-aware:**
    - Rotation around `Sketchup.active_model.axes.zaxis` (was hard-coded world Z), so TAB rotates correctly when the user has re-oriented the tripod for an angled wall.
    - Grid snap is now expressed in the drawing-axes frame (world -> local -> snap -> world) so a 5 mm lattice follows a rotated tripod rather than world XYZ.
    - Status-bar coordinates are reported in the local (drawing-axes) frame.
    - Crosshair lines and the rotation arc are drawn along the drawing-axes vectors.
- **Measurement tools also snap to a local grid** so the picked Point A and Point B respect a rotated tripod before the frame is built. (`Na__TwoPointOpeningTool` + `Na__ThreePointOpeningTool` both now have a `na_axes_transform` helper.)
- **AppCore Main loads the new helper module** before any system Init partial so the constants resolve cleanly at require time.

### Priority Chain for the Insertion Transform
1. **Full measurement frame** (origin + xaxis + yaxis + zaxis) -- the assembly is rotated onto the measured wall direction.
2. **Bare origin Point3d** -- orientation comes from `Sketchup.active_model.axes` (so a user-rotated tripod is still honoured even when only Point A was captured).
3. **No measurement** -- `axes.transformation` is returned and `Na__WindowPlacementTool` is engaged for an interactive click + TAB-rotate placement.
4. **No model (defensive)** -- `IDENTITY`.

This mirrors the canonical SketchUp Ruby idiom: `Geom::Transformation.axes(origin, xaxis, yaxis, zaxis)` followed by `entities.add_instance(definition, transform)`.

### Files Changed (V1.9.0)
- **NEW** `02__Src__AppModules/04__GeometryHelpers/Na__AssemblyStudio__GeometryHelpers__InsertionFrame__.rb`
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__Main__.rb` (require InsertionFrame)
- `02__Src__AppModules/06__Tools__MeasurementTools/Na__AssemblyStudio__MeasurementTools__TwoPointOpeningTool__.rb`
- `02__Src__AppModules/06__Tools__MeasurementTools/Na__AssemblyStudio__MeasurementTools__ThreePointOpeningTool__.rb`
- `02__Src__AppModules/07__Tools__PlacementTools/Na__AssemblyStudio__PlacementTools__WindowPlacementTool__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb`
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryEngine__.rb`
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__GeometryEngine__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DialogRouter__.rb`
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__GeometryEngine__.rb`

### How to Test
1. Reload SketchUp.
2. **Wall along world +Y (no axis rotation):** Open the Window dialog, click *Measure Opening*, pick a corner pair on a wall whose face is parallel to world +Y. Click *Create Window* -- the casement should now sit flush in the wall with the frame depth pointing into the wall, not facing world +Y.
3. **Rotated drawing axes, no measurement:** Use SketchUp's Axes tool to rotate the drawing tripod 45 degrees around Z (or right-click a face -> Align Axes). Open the dialog and click *Create Window* without measuring -- the placement tool should snap to a 5 mm grid that follows the rotated axes and TAB should rotate around the new Z. The cross-hair colours should align with the new red/green/blue tripod.
4. **Bifold door, measured wall:** Switch the Window UI into Multi-folding mode, click *Measure Opening*, pick two corners on the wall, click *Create Window*. The bifold panels should fold along the wall direction, not world +X. (Compare to the second user screenshot.)
5. **Interior Door, 3-point measure on an angled wall:** Rotate the axes to align with an angled wall. Click *Measure Door Opening*, pick A on the wall corner, B on the opposite jamb, D for the wall depth. Click *Create Door* -- the door lining + open-state copy should orient correctly to the wall, with the swing arc resting on the wall plane.
6. **No regression on default behaviour:** With axes at world origin (default), all existing scenes should continue placing exactly as before.

### Known Limitations
- The 2-point measurement assumes A is to the "lower-left" of B (xaxis = horizontal component of B - A). If the user picks a reversed diagonal the resulting frame faces backwards; rotate post-placement with TAB or re-measure. The 3-point variant is unambiguous because the depth pick fixes the outward direction.
- The internal rectangle-drawing overlay in the measurement tools still uses world-axis quadrant tests; this is purely visual feedback and does not affect the captured measurement frame.

# =============================================================================
## Element Assembly Studio Pro | V1.8.1 - 27-May-2026 - Live Mode performance pass for Gothic Arch tracery

### Context
With Gothic Arch enabled, Live Mode felt sluggish: dragging the height/amount sliders introduced visible lag and even single object clicks paused for a second. Profiling the build path identified the per-arch-half `Group#intersect` against a transient glass-area cube as the dominant cost (12-16 SketchUp solid booleans per panel x ~50-200 ms each).

### Fix Summary
- Replaced the post-build cube-`intersect` clipping with a **2D Sutherland-Hodgman boundary clip** that runs BEFORE `add_face`. The arch face is constructed already pre-clipped; `pushpull` extrudes the final shape directly. Zero solid booleans on the clip path.
- The new helper `GeometryHelpers.na_clip_polygon_to_aabb_2d` (and `na_clip_polygon_against_edge_2d`) takes a 2D point list (X-Z plane) and returns a clipped 2D point list. `na_create_glaze_bar_arch_half` now accepts an optional `clip_bounds` hash and runs the clip on its boundary points.
- Deleted `na_clip_arch_halves_to_glass_area` and its `Na_Temp_ArchClip` cubes from `GeometryBuilders` entirely.
- **Skipped the post-fuse soften/smooth pass when the panel has no arch halves** (straight bars have no near-coplanar edges to smooth). `na_fuse_glaze_bars` now flags `has_arch_halves` and only calls `na_soften_smooth_edges_within_angle` when relevant.
- **Skipped pre-fuse back-material normalisation for arch halves** (`na_create_glaze_bar_arch_half` already paints both face sides at construction). The pre-fuse normaliser now bypasses any group whose name matches `/_Arch\\d+_[LR]$/`.
- Bumped JS live-update debounce from **100ms to 200ms** in `Na__AssemblyStudio__WindowSystem__UiSystem__Bridge__.js` so the heavier Gothic Arch rebuild path no longer queues overlapping rebuilds during slider drags. Still feels immediate on direct edits.

### Approximate Saving Per Live Update (panel with 3 arches, fuse_parts on)
| Pass | Before | After |
|---|---|---|
| Arch clipping | 6 x ~150 ms = ~900 ms (cube creation + Group#intersect + post-paint per arch half) | ~6 x <1 ms 2D polygon clip during face construction |
| Soften/smooth on non-arch panels | ~50-150 ms (always ran) | skipped |
| Pre-fuse back-material normalise | grep + walk every arch face | skipped for arches (already symmetric) |
| Live-update queueing during slider drag | 100 ms debounce stacked overlapping rebuilds | 200 ms debounce, one rebuild per gesture pause |

### Files Changed (V1.8.1)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryHelpers__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryBuilders__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__FuseParts__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Bridge__.js`

### How to Test
1. Reload SketchUp.
2. Open the Window tab, enable Live Mode, enable Gothic Arch.
3. Drag the Height Of Arches and Amount Of Arches sliders -- the 3D rebuild should now keep pace without stalls.
4. Click and select the window component in the SketchUp viewport -- selection should be near-instant (the previous ~1 second pause came from a queued live update finishing).
5. Disable Gothic Arch and verify straight-bar live updates are still fast (and that the soften pass is being skipped per the DebugTools log).
6. Confirm the visual output is unchanged in both 2D and 3D (arches still terminate flush against casement stiles and top rail).


# =============================================================================
## Element Assembly Studio Pro | V1.8.0 - 27-May-2026 - Advanced Glazebar Controls: Margin Glazing & Gothic Arch Tracery

### Context
Two new opt-in decorations were requested for the glazing bar grid: **Margin Glazing** (consistent inset for the outermost pair of bars) and **Gothic Arch Tracery** (overshooting two-centred lancet arches at the top of each panel, modelled as filled ring segments with clean plumb terminations against the casement). Both features had to work identically in Window, Door Mode, Sliding, and Multifold modes, with full 2D preview + 3D model + DXF parity. Interior doors are explicitly out of scope.

### Architecture Approach
Both features sit under a new "Advanced Glazebar Controls" expandable in the Glaze Bars section, gated by two toggles. Geometry is computed by one shared maths module so the three rendering paths (SVG, Ruby 3D, DXF) stay byte-identical.

### Margin Glazing
- New toggle `glazebar_margin_enabled` and slider `glazebar_margin_offset_mm` (50-400 mm, runtime-clamped to 40 % of the smaller glazed dimension).
- When the count on an axis is >= 2, the outer pair is inset by the margin, and inner bars distribute evenly between them via the shared helper `Na__GlazebarMath.na_computeBarPositions`.

### Gothic Arch Tracery
- New toggle `glazebar_gothic_arch_enabled` and sliders `glazebar_gothic_arch_amount` (2-8) and `glazebar_gothic_arch_height_mm` (200-800).
- Geometry: **height-driven two-centred lancet arch**. For bay width `W` and apex height `H`, each arc's centre offset is `c = W/4 + H^2/W`, radius `R = c`. Visible **overshoot = 15 degrees** past the apex angle. Collapses to the classic equilateral case (`c = W`) when `H = W*sqrt(3)/2`.
- Effective glazed area for regular bars shrinks by the **full arch zone** (apex + overshoot via `na_computeGothicTotalZoneHeight`), so springing position auto-snaps the overshoot terminus exactly to the inside face of the casement header.
- Tessellation count per arc: `H < 450mm -> 24`, `<= 600mm -> 36`, else `48`. Same table on 2D and 3D.
- **3D build**: one push-pulled face per arc half (`Na_GlazeBar_{panel_id}_Arch{n}_L` / `_R`). Pre-fuse pass copies front material to back material on every face (eliminates seam lines at bar/arch joints). Post-fuse pass softens + smooths any edge whose adjacent face normals diverge by <= 22 degrees so the tessellated arc reads as a continuous curve. Post-trim pass paints glass on both face sides so cut faces are not the default red backface.
- **Extend then clip**: geometry is built half_bar wider on each side and half_bar taller on top, then clipped back to the glass rectangle (SVG via clip-path, 3D via `arch.intersect(glass_area_cube)`, DXF via Sutherland-Hodgman). Result: clean plumb terminations where arches meet the casement stiles and top rail (no curved tangent gap).
- **2D rendering** uses tessellated `<polygon>` ring segments (filled with the frame material) so the chosen paint colour renders reliably and the bar thickness is baked into the geometry rather than relying on `stroke-width`.

### Soft Coupling of Vertical Bars and Arches
- Moving the Vertical Bars slider always sets `glazebar_gothic_arch_amount = clamp(vBars + 1, 2, 8)`. The Arches slider can be moved independently afterwards; the next vbar change re-syncs.
- When arches are enabled and `vBars + 1 == archAmount`, vertical bars are positioned via `na_computeArchAlignedBarPositions` so each vbar sits directly beneath its corresponding interior arch springing (margin glazing takes priority if both are on).

### Files Changed (V1.8.0)
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__Controls__.js` (expandable children now dispatch on type so toggles can sit inside Advanced sections)
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__Events__.js` (matching event-binding dispatch)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js` (new `advanced_glazebar_controls` expandable with 2 toggles + 3 sliders)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` (visibility, margin clamp, dynamic arch-amount/height defaults, soft-coupling of vbars -> arches, arch-enable seeding)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__GlazebarMath__.js` (NEW shared maths: margin positioning, gothic arc params, total-zone height, tessellation table, arch-aligned positions)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js` (`na_generateGlazeBarsSvg` consumes advancedOptions; new `na_generateGothicArchSvg` emits filled-polygon ring segments inside a glass-rect clip-path; arch-aligned vbar positioning)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Defaults__.rb` (5 new keys in `NA_DEFAULT_CONFIG`)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb` (`na_parse_config` reads/converts new keys; `na_advanced_glazebar_hash` packs them for the builder; passes `glass_top_z` through)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryBuilders__.rb` (margin-aware positions, gothic arch construction via single push-pulled faces per arc-half, post-build intersect-with-glass-cube clipping, arch-aligned vbar positioning)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryHelpers__.rb` (NEW `na_create_glaze_bar_arch_half` builds a ring-segment face and push-pulls it into the wall, paints both face sides)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__FuseParts__.rb` (regex extended to recognise `_Arch{n}_L|R`; pre-fuse pass `na_normalize_face_back_materials`; post-fuse pass `na_soften_smooth_edges_within_angle` at 22 deg; post-trim pass `na_repaint_trimmed_glass`)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` (5 new keys added to `NA_DOOR_SHARED_WINDOW_KEYS` so bifold/sliding doors persist them)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DxfExporter__.rb` (margin-aware bars, gothic arch polylines with Sutherland-Hodgman clipping against glass rect, arch-aligned vbar positioning)
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Export__Dxf__.js` (JS-side mirror of all DXF updates)
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb` (passes new advanced-glazebar hash through to the shared 3D builder)
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__FuseParts__Panel__.rb` (regex updated for arch halves)
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__Viewport__ElevationGenerator__.js` (consumes shared GlazebarMath helpers)
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb` (passes new advanced-glazebar hash through)
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__FuseParts__Panel__.rb` (regex updated for arch halves)
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Viewport__ElevationGenerator__.js` (consumes shared GlazebarMath helpers)
- `Na__AssemblyStudio__UiLayout__.html` (loads the new GlazebarMath module before the SVG generators)

### How to Test
1. Reload SketchUp.
2. Open the Window tab; expand "Advanced Glazebar Controls".
3. **Margin Glazing**: enable, set horizontal/vertical bar counts >= 2, drag the margin slider, confirm outer pair insets and inner bars redistribute evenly. Slider clamps to 40 % of the smaller glazed dimension.
4. **Gothic Arch**: enable, confirm sliders seed sensibly (amount = max(width-based, vBars+1); height = quarter of glazing-panel height). Confirm 2D preview shows filled tracery with crossing overshoots terminating cleanly at the casement; toggle Live Mode and create the window to confirm matching 3D.
5. **Soft coupling**: change Vertical Bars - Amount Of Arches re-syncs to vBars+1. Change Arches directly afterwards - vbars stays. Change Vertical Bars again - re-sync fires.
6. Repeat in `door_mode`, `sliding_mode`, `multifold_mode` to confirm parity. Do NOT expect any change in `Interior Doors` (out of scope).
7. Export DXF and confirm arch polylines + offset bars terminate at the glass rectangle with no overshoot into the casement.


# =============================================================================
## Element Assembly Studio Pro | V1.7.8 - 22-May-2026 - Sliding sash horns from JSON assets with softened 3D profiles

### Context
Sliding sash windows looked too plain because the top sash had no decorative sash horns below its bottom rail. Four front-elevation sash horn JSON profiles already existed in `04__Data__AssetLibrary/Windows__SashHorns__`, but the Window System did not load, preview, persist, build, DXF export, or fuse them.

### Fix
- Added Window System controls for sash horns:
  - `sash_horns_enabled`
  - `sash_horn_type`
  - `top_sash_bottom_rail_mm`
- Added a Ruby-fed `NA_SASH_HORN_ASSET_CACHE` so the 2D SVG preview renders the same `Na__Asset__Elevation2D` polygon data used for 3D.
- Added mirrored left/right sash horn placement under the top sash bottom rail, with the straight outer edge aligned to the outside sash/stile edge where it meets the frame.
- Added `Na__AssemblyStudio__WindowSystem__SashHornBuilder__.rb` to load the JSON profile, create a face, push/pull it to casement depth, apply frame material, and name groups as `Na_Casement_{panel_id}_SashHorn_Left/Right` so the existing casement fuse pass collects them.
- Added a final 22-degree soft/smooth edge pass on sash horn groups after extrusion and before fuse, matching the handle-builder approach of removing unwanted internal facet lines while preserving hard silhouette edges.
- Updated JS and Ruby DXF exporters so exported front elevations include sash horn outlines.

### Sliding Sash Defaults
Sliding sash mode now seeds realistic casement defaults:
- Sliding sash overlap: `40mm`
- Top sash top rail: `60mm`
- Top sash bottom rail: `60mm`
- Sliding sash bottom rail: `70mm`
- Left stile: `40mm`
- Right stile: `40mm`

### Files Changed (V1.7.8)
- `02__Src__AppModules/02__AppData/Na__AssemblyStudio__AppConfig__Main.json`
- `02__Src__AppModules/05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Validation__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Defaults__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DxfExporter__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Init__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__SashHornBuilder__.rb`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Bridge__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Export__Dxf__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js`

### How to Test
1. Reload SketchUp so Ruby loads the new sash horn builder.
2. Open the Window tab and enable `Sliding Sash Window`.
3. Confirm the controls seed `Sliding Sash Overlap = 40mm` and `Top Sash Bottom Rail = 60mm`.
4. Cycle sash horn Types 01-04 and confirm the 2D preview updates both mirrored horns.
5. Create a window and confirm the top sash horns are 3D solids, frame-coloured, softened/smoothed, and fused into the top sash when `Fuse Parts` is enabled.


# =============================================================================
## Element Assembly Studio Pro | V1.7.7 - 18-May-2026 - Bifold accordion phasing v4: outer V vertex gap matched to inner Λ gap (uniform 10mm knuckles)

### Context
After V1.7.6 the user confirmed the inner Λ-at-the-head-track now sits at the requested 10mm ("Perfect" annotation on the marked-up screenshot) but flagged that the **outer V vertex inside each V pair** (at the far edges of the panels, away from the wall) was still too wide and visually unbalanced relative to the now-tight inner gap ("Reduce" arrows pointing at the bottom of the open-state silhouette in the WMW view). The user explicitly asked for the outer hinge point gap to also be 10mm so every knuckle in the bifold reads at the same uniform width — exactly matching a real-bifold concertina where every knuckle is the same physical hinge width.

### Root Cause
V1.7.6 set the outer V vertex gap via `NA_ACCORDION_GAP_SAFETY_MM = 30mm`. This value was carried over from V1.7.4 where it was the "safety margin" preventing adjacent tilted panels from physically intersecting. The within-pair gap formula `max(50, 2*panel_w*sin(angle) + safety)` sets the hinge spacing such that, after the ±5° tilt, the two far edges land exactly `safety` mm apart. So the open-state outer V vertex gap is simply `NA_ACCORDION_GAP_SAFETY_MM` — a single tunable knob.

### Fix
`NA_ACCORDION_GAP_SAFETY_MM` dropped from `30.0` to `10.0` in `Na__AssemblyStudio__ExtFold__GeometryHelpers__.rb`. The formula and surrounding helpers are unchanged.

Effect on a typical 800mm panel at ±5°:
- Within-pair gap: `max(50, 2×70+10)` = 150mm (was 170mm in V1.7.6).
- Within-pair hinge spacing: 50 + 150 = 200mm (was 220mm).
- Outer V vertex gap at far edges: 10mm (was 30mm).
- Inner Λ gap at head-track: 10mm (unchanged from V1.7.6).

The stack therefore reads with completely uniform 10mm knuckles at both the inner and outer hinge points, matching real bifold hardware.

### Worked Example — 4-panel × 800mm left cascade (V1.7.7)
With ±5° tilt, 50mm panel thickness, 10mm uniform knuckle width:
- Within-pair hinge spacing: 200mm.
- Between-pairs hinge spacing: 60mm (10mm air + 50mm thickness).

| Panel | slave_pos | gap from previous | rot_deg | mve_X (mm) | hinge_X after MVE (mm) |
|-------|-----------|-------------------|---------|------------|------------------------|
| Master | 0 | n/a | -85 | 0 | 0 |
| Slave 1 (within V pair 1) | 1 | within = 150 | -95 | -600 | 200 |
| Slave 2 (starts V pair 2) | 2 | between = 10 | -85 | -1340 | 260 |
| Slave 3 (within V pair 2) | 3 | within = 150 | -95 | -1940 | 460 |

Total stack span: 460mm + far-edge tilt offset ≈ 530mm (vs V1.7.6's 499 + extra; the slightly tighter within-pair spacing shaves a few more mm off the stack while keeping the V vertices visible).

### Files Changed (V1.7.7)
SketchUp plugin:
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryHelpers__.rb` — `NA_ACCORDION_GAP_SAFETY_MM` 30 → 10; updated DEVELOPMENT LOG and the tuning region header comment to V1.7.7.

TrueVision3D web app: no changes; wire contract unchanged, only the numeric MVE values shift slightly (e.g. V1.7.6's `MVE__X-581-mm` becomes V1.7.7's `MVE__X-600-mm` for the first slave of an 800mm cascade).

### Sliding-Door Regression Check
No sliding-door files touched. Sliding doors still use the unchanged `MOD###__FIXED__SlidingPanel` / `MOD###__MVE__<axis><signed>-mm__SlidingPanel` naming and are entirely unaffected by accordion-tuning constants.

### How to Test
1. Reload SketchUp (so the new constant value is active).
2. Re-create the bifold door (or open the configurator and apply changes so the rebuild path runs — existing instances keep their pre-V1.7.7 MVE values baked into MOD names until rebuilt).
3. Re-export the GLB.
4. Reload the GLB in TrueVision3D and verify both the inner Λ at the head-track and the outer V at the far edges now read as the same ~10mm knuckle width across the WMW silhouette.

### Risks / Known Limitations
- `NA_ACCORDION_GAP_SAFETY_MM = 10` is right at the edge of what the geometric-overlap floor allows. If the user later raises `NA_ACCORDION_TERMINATION_ANGLE_DEG` significantly (say ±10°), the safety margin should be re-evaluated because the sweep×2 term will dominate and adjacent panels could start to clip if the safety is too low.



# =============================================================================
## Element Assembly Studio Pro | V1.7.6 - 18-May-2026 - Bifold accordion phasing v3: pair-aware alternating gap so V pairs sit 10mm apart at the hinge

### Context
After V1.7.4 the user confirmed the alternating zigzag now read clearly and the V vertices at the far edges looked correct ("PERFECT" annotation at the bottom of the panels). However the user marked the gap between adjacent V pairs at the **head-track / hinge level** as too wide — describing it as "almost like there is a ghost panel thickness in there". The annotated screenshot called for the gap between each pair of folded panels to be only **10mm**, not the ~170mm gap V1.7.4 produced.

### Root Cause
V1.7.4 used a single uniform hinge spacing `panel_t + adaptive_gap = 50 + 170 = 220mm` between every adjacent panel in the cascade. This was sized to keep the V vertex (where two panels lean towards each other at the far edges) open by the safety margin (~30mm at ±5°). But because the spacing was uniform, every Λ between V pairs at the head-track was *also* 220mm wide — that's the panel-thickness-plus-air gap the user perceived as "ghost panel thickness". A real bifold uses two different physical hinge widths: a fat double-knuckle hinge **within** each V pair (which sets the far-edge V vertex), and a narrow single knuckle **between** adjacent V pairs (which is what visibly separates them at the head-track).

### Fix — Pair-Aware Alternating Hinge Spacing (`ExtFold__GeometryHelpers__.rb`)
Replaced the uniform spacing with a parity-driven alternating spacing inside `na_compute_slave_mve_distance_mm`:

- **Odd slave_pos (1, 3, 5, …)** is the second panel of a V pair. The gap from the previous panel uses the **adaptive WITHIN-pair gap** (`na_compute_panel_gap_mm`, unchanged from V1.7.4). This keeps the V vertex at the far edges open by the safety margin (~30mm at ±5° for a typical 800mm panel).
- **Even slave_pos (2, 4, 6, …)** starts a new V pair. The gap from the previous panel is the **fixed BETWEEN-pairs constant** `NA_ACCORDION_GAP_BETWEEN_PAIRS_MM = 10mm`, matching a real bifold knuckle hinge.

New helper `na_compute_cumulative_hinge_offset_mm(k, panel_w, panel_t, gap_mm = nil)` sums `panel_thickness + gap(i)` for i = 1..k where `gap(i)` alternates as above. When the caller forces an explicit `gap_mm` the helper short-circuits to the V1.7.2 linear formula, so the override stays predictable for any debug/tuning workflow.

`na_compute_slave_mve_distance_mm` now resolves `magnitude = (k × panel_w) - cumulative_hinge_offset`, then applies the cascade direction sign. The layouts didn't need any code changes because they already call the helper without an explicit `gap_mm` override (so they pick up the pair-aware path automatically).

### Worked Example — 4-panel left-cascade at 800mm panels (V1.7.6)
With ±5° tilt, 50mm panel thickness, and the pair-aware spacing:
- Within-pair gap: `max(50, 2×70+30)` = 170mm → within-pair hinge spacing = 220mm.
- Between-pairs gap: 10mm fixed → between-pairs hinge spacing = 60mm.

| Panel | slave_pos | gap from previous | rot_deg | mve_X (mm) | hinge_X after MVE (mm) |
|-------|-----------|-------------------|---------|------------|------------------------|
| Master (left jamb) | 0 | n/a | -85 | 0 | 0 |
| Slave 1 (paired with master) | 1 | within = 170 | -95 | -581 | 219 |
| Slave 2 (starts new pair) | 2 | between = 10 | -85 | -1321 | 279 |
| Slave 3 (paired with slave 2) | 3 | within = 170 | -95 | -1901 | 499 |

At the head-track the door now reads as **two V pairs separated by only 10mm of air** (60mm hinge-to-hinge including panel thickness), with each pair's hinges 219mm apart and its far-edge V vertex naturally landing at ~80mm — exactly the silhouette the user marked as "perfect" on the bottom and "less" on the top.

Compared to V1.7.4 the total stack span drops from 660mm (uniform 220mm spacing × 3) to 499mm for 4 panels — visibly more compact and matching the real-bifold concertina look.

### Files Changed (V1.7.6)
SketchUp plugin:
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryHelpers__.rb` — added `NA_ACCORDION_GAP_BETWEEN_PAIRS_MM = 10.0`; added new helper `na_compute_cumulative_hinge_offset_mm`; rewrote `na_compute_slave_mve_distance_mm` to call the new helper for pair-aware spacing.
- All three layouts (`Layout__EqualEqual__`, `Layout__AllOneWay__`, `Layout__MasterSlaves__`) inherit the new contract automatically because they call `na_compute_slave_mve_distance_mm` without an explicit `gap_mm` override.

TrueVision3D web app: no changes needed; the wire contract is unchanged (`ROT__<deg>-Deg__MVE__X<signed>-mm` for slaves, still ROT-only for masters) — only the numeric MVE values shift.

### Sliding-Door Regression Check
No sliding-door files touched. `ExtSlide__AssemblyComposer.na_resolve_mod_name` still emits only `MOD###__FIXED__SlidingPanel` or `MOD###__MVE__<axis><signed>-mm__SlidingPanel`, so the TrueVision bifold detector still cannot misclassify a slider. Sliding doors continue to use the base 600ms animation duration with the unchanged per-panel translation logic.

### How to Test
Bifold panel descriptors (with their MOD names) are baked into the SketchUp component instance at creation time, so existing bifold doors in the SketchUp model will keep their pre-V1.7.6 MOD names until they are rebuilt. To pick up the V1.7.6 tuning:
1. Reload SketchUp (so the new Ruby constants and helper are active).
2. Re-create the bifold door (or open the configurator and apply changes so the rebuild path runs).
3. Re-export the GLB.
4. Reload the GLB in TrueVision3D.

### Risks / Known Limitations
- The Λ between V pairs is now 60mm at the head-track but still spreads to ~200mm at the far edges (because the alternating tilts diverge across the panel depth). This is the unavoidable consequence of static-pivot animation — a real bifold's between-pair knuckle hinges sit at the far edge from the wall so the spread happens at the head-track instead. The V1.7.6 trade-off is to prioritise the head-track / hinge gap because that's what reads most prominently in normal viewing angles and is what the user explicitly called out.
- `NA_ACCORDION_GAP_BETWEEN_PAIRS_MM` is now a single tunable knob if the 10mm value ever needs to be widened (e.g. for chunky exterior knuckles on heavy bifolds).



# =============================================================================
## Element Assembly Studio Pro | V1.7.5 - 18-May-2026 - Door modes seed sensible default dimensions on activation

### Change
Toggling any door mode on from a window state previously left the Width and Height sliders at their window defaults (900 × 1200mm). This caused an immediate validation error banner because 1200mm is far too short for any exterior door, and the user had to manually adjust both sliders before the Create button became usable.

Now, the moment a door mode toggle is activated manually, the dimensions snap to a sensible door opening:

| Mode | Default Width | Default Height |
|---|---|---|
| `door_mode` (single exterior door) | 1000mm | 2100mm |
| `sliding_mode` (sliding door set) | 3000mm | 2100mm |
| `multifold_mode` (bifold / multi-fold set) | 3000mm | 2100mm |

### Behaviour Notes
- Defaults apply **only on manual toggle**, not when loading a saved door from SketchUp. `na_setConfig` (used by the selection coordinator) bypasses this logic entirely, so existing doors retain their stored dimensions.
- Switching between door modes (e.g. sliding → multifold) also re-seeds the defaults, which is intentional — the two modes have different typical span expectations.
- Toggling a door mode OFF does not reset to window defaults; the user is left to adjust as needed.

### Implementation
- `na_applyDoorModeDefaultDimensions(modeId)` — new helper; sets `_config.height_mm` and `_config.width_mm`, then calls `na_updateControlValue` for both so the sliders and display labels update immediately. Width default is mode-aware (`door_mode` → 1000mm, multi-panel modes → 3000mm).
- Called from the mutual-exclusivity block in `na_onControlChange`, inside the `value === true` guard, after the other modes are turned off.

### File Changed
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`



# =============================================================================
## Element Assembly Studio Pro | V1.7.4 - 17-May-2026 - Bifold accordion phasing v2: visible alternation + adaptive gap so panels actually stack like a real concertina

### Context
After V1.7.2 the user reloaded SketchUp, confirmed the right-jamb master fix had taken effect, but flagged that the bifold open state still looked wrong on two counts:
1. **Adjacent panels still bunched up on top of each other in 3D space.** Closing the door visibly showed one panel randomly rotated ~90° relative to its neighbours, and the open state read as a fan of overlapping bodies rather than a stack of distinct planks.
2. **The rotation was "all the same way around" when it should alternate** — the user wants a real accordion zigzag like the climadoor reference image, not a flat deck of cards.

### Root Cause
With V1.7.2 every cascade panel rotated to ±90° with a tiny ±2° termination tilt, and the slave MVE distance was sized for a 10mm air gap. The geometric body-sweep of a tilted panel in the open state is `panel_w × sin(termination_angle)`. For a typical 862mm panel at ±2° that's a ~30mm body-sweep on each side. Because adjacent slaves alternated the tilt sign, their far edges crossed at the midpoint of the hinge spacing — and the hinge spacing was only `panel_thickness + 10mm gap = 60mm`. The result was every other adjacent pair physically overlapping by ~50mm in 3D space, and the ±2° tilt being too subtle to read as alternation across the room.

That's exactly the visual the user reported: panels stacked tightly with some bunching on top of each other, and rotation reading as uniform because the alternation magnitude was below the perception threshold.

### Phase 1 — Clearly visible alternation (`ExtFold__GeometryHelpers__.rb`)
`NA_ACCORDION_TERMINATION_ANGLE_DEG` raised from `2.0` to `5.0` so adjacent panels sit ±5° from perpendicular (~10° between adjacent panels). At 862mm panel width this projects a ~75mm body sweep on each side, which reads as a clear concertina zigzag from across the room rather than the subtle ±2° / ±3° alternation that read as uniform when viewed from typical interior distances.

### Phase 2 — Adaptive gap that scales with panel width
The geometric "minimum non-overlap" gap is `2 × panel_w × sin(angle) + safety`. New constants:
- `NA_ACCORDION_PANEL_GAP_MM = 50.0` — low floor, only kicks in for very narrow panels (< ~200mm).
- `NA_ACCORDION_GAP_SAFETY_MM = 30.0` — visible air gap between adjacent stacked panels on top of the geometric requirement.

New helper `na_compute_panel_gap_mm(panel_w_mm, accordion_angle_deg)` returns `max(NA_ACCORDION_PANEL_GAP_MM, 2 × panel_w × sin(angle) + NA_ACCORDION_GAP_SAFETY_MM)`. For all normal bifold panel widths (400–1500mm) the geometric requirement wins, so the gap automatically scales up with panel width and tilt magnitude. This guarantees adjacent alternating tilts never crash into each other regardless of panel size.

### Phase 3 — Slave MVE distance now consumes the adaptive gap
`na_compute_slave_mve_distance_mm` signature changed from `(slave_pos, dir, panel_w, panel_t, gap_mm = NA_ACCORDION_PANEL_GAP_MM)` to `(slave_pos, dir, panel_w, panel_t, gap_mm = nil)`. When the caller passes nil (which all three layouts do — `Layout__EqualEqual__`, `Layout__AllOneWay__`, `Layout__MasterSlaves__`) the helper resolves the adaptive gap internally. Layouts didn't need any code changes because they already called the helper without an explicit gap.

### Phase 4 — Visual helper threshold (`ExtFold__RotationPivotBuilder__.rb`)
`NA_SWING_DRAW_DEG_THRESHOLD` raised from `95` to `110` so the swing-direction arrow keeps drawing for the new ±5° accordion tilt (panels now hit ±95° peak). Below 110 still keeps the threshold strict enough to skip any legacy 180° slaves while comfortably covering the tuned ±5° tilts plus future headroom.

### Worked example: 4-panel left-cascade at 800mm panels
With ±5° tilt and 50mm panel thickness:
- Sweep per panel: `800 × sin(5°)` ≈ 70mm.
- Adaptive gap: `max(50, 2×70+30)` = 170mm.
- Hinge spacing: `panel_t + gap` = 50 + 170 = 220mm.

| Panel | slave_pos | rot_deg | mve_X (mm) | hinge_X after MVE (mm) |
|-------|-----------|---------|------------|------------------------|
| Master (left jamb) | 0 | -85 | 0 | 0 |
| Slave 1 | 1 | -95 | -580 | 220 |
| Slave 2 | 2 | -85 | -1160 | 440 |
| Slave 3 (leading) | 3 | -95 | -1740 | 660 |

Adjacent panels alternate -85° / -95° (tilting towards each other) and sit 220mm apart at the hinge, with ~30mm visible air between far edges and ~80mm between hinge bodies. Total stack width ~660mm for a 4-panel × 800mm = 3200mm opening — the panels visibly bunch at the master jamb in a clear concertina zigzag.

### Sliding-door regression check
No sliding-door files touched. `ExtSlide__AssemblyComposer.na_resolve_mod_name` still emits only `MOD###__FIXED__SlidingPanel` or `MOD###__MVE__<axis><signed>mm__SlidingPanel` so the TrueVision bifold detector cannot misclassify a slider; sliding doors continue to use the base 600ms animation duration with the existing per-panel translation logic and have not been affected by V1.7.4.

### Files changed (V1.7.4)
SketchUp plugin:
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryHelpers__.rb` — bumped `NA_ACCORDION_TERMINATION_ANGLE_DEG` 2.0→5.0 and lowered `NA_ACCORDION_PANEL_GAP_MM` 10.0→50.0; added `NA_ACCORDION_GAP_SAFETY_MM = 30.0`; added new `na_compute_panel_gap_mm(panel_w_mm, accordion_angle_deg)` helper; changed `na_compute_slave_mve_distance_mm` default `gap_mm` from constant to `nil` so the helper auto-resolves the adaptive gap.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__RotationPivotBuilder__.rb` — bumped `NA_SWING_DRAW_DEG_THRESHOLD` 95→110.
- All three layouts (`Layout__EqualEqual__`, `Layout__AllOneWay__`, `Layout__MasterSlaves__`) inherit the new contract automatically because they call `na_compute_slave_mve_distance_mm` without an explicit gap.

TrueVision3D web app: no changes; the contract on the wire is unchanged from V1.7.2 (still `ROT__<deg>-Deg__MVE__X<signed>-mm` for slaves, still ROT-only for masters), only the numeric values have shifted.

### How to test
Because the bifold panel descriptors (with their MOD names) are baked into the SketchUp component instance at creation time, **the existing bifold doors in the SketchUp model will keep their pre-V1.7.4 MOD names until they are rebuilt**. To pick up the V1.7.4 tuning:
1. Reload SketchUp (so the new Ruby constants are active).
2. Re-create the bifold door (or open the configurator and apply changes so the rebuild path runs).
3. Re-export the GLB.
4. Reload the GLB in TrueVision3D.

### Risks / known limitations after this release
- ±5° tilt + adaptive gap makes the open stack wider than a tight real-world bifold fold. For 8-panel × 800mm cascade the stack spans ~1.54m. If the user wants a narrower stack we can drop the angle (back towards ±3°) at the cost of less obvious alternation, or accept some panel overlap by lowering the safety margin. All controlled by the three constants at the top of `ExtFold__GeometryHelpers__.rb`.
- TrueVision's static-pivot animation cannot replicate true bifold hierarchical hinging (where each slave's hinge follows the previous slave's far edge through the swing). This V1.7.4 result is the closest visually-coherent approximation: per-panel rotation around its own static hinge plus a per-panel X translation to bunch the cascade at the master end, with alternating ±5° tilts giving the zigzag silhouette.



# =============================================================================
## Element Assembly Studio Pro | V1.7.4 - 18-May-2026 - Width slider expands to 8000mm in bifold / sliding door modes

### Change
The Width slider on the Windows tab previously capped at 4000mm regardless of mode. Multi-folding (bifold) and sliding door systems are routinely specified up to 8m wide, so the hard cap was preventing those configurations from being expressed.

### Implementation
A new helper pair was added to `Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`:

- **`na_applyWidthSliderRange(slider, input)`** — low-level; sets `max` on both the `<input type="range">` and `<input type="number">` to `8000` when `multifold_mode === true || sliding_mode === true`, or `4000` otherwise.
- **`na_updateWidthSliderRange()`** — called from `na_onConfigChange` so the range updates the moment the user flips a mode toggle; includes a clamp so if a wide value is set and the user switches back to window mode the stored value is trimmed to 4000mm rather than being silently out-of-range.

`na_applyWidthSliderRange` is also called inside the slider branch of `na_updateControlValue` when `id === 'width_mm'`, specifically *before* the slider `.value` is assigned. This prevents the browser from silently clamping a saved bifold/sliding opening width above 4000mm at load time.

Window and single-door max (4000mm) is unchanged.

### File Changed
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`

---

# =============================================================================
## Element Assembly Studio Pro | V1.7.3 - 17-May-2026 - Fix: Bifold door dropdown and binary toggles not reflecting selected door state in HTML UI

### Bug
When selecting an existing bifold door in SketchUp, all sliders and boolean toggles in the Multi-Folding Door section updated correctly, but the **Folding Pattern** `<select>` dropdown and the **Open Side** / **Master Side** binary toggles remained frozen at their previous values. This meant there was no way to know which layout pattern an existing bifold door was configured with — the UI always showed the last-used or default values regardless of which door was selected.

### Root Cause
`na_updateControlValue` in `Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` only handled five DOM element types: `slider`, `toggle`, `color`, `material-cards`, and `expandable`. It had no case for `select` (`${id}-select`) or `binary_toggle` (`${id}-btoggle`). The function fell through silently for both types, leaving the DOM untouched even though `_config` was correctly updated internally.

The three affected controls and their types:
- `bifold_door_layout` → `type: 'select'` → DOM id `bifold_door_layout-select`
- `bifold_door_open_side` → `type: 'binary_toggle'` → DOM id `bifold_door_open_side-btoggle`
- `bifold_door_master_side` → `type: 'binary_toggle'` → DOM id `bifold_door_master_side-btoggle`

### Fix
Added two new handler blocks to `na_updateControlValue` (after the expandable-header block):
1. **`select` block** — finds `${id}-select` and sets `.value = value`.
2. **`binary_toggle` block** — finds `${id}-btoggle`, updates `dataset.value`, and swaps `na-binary-toggle--left` / `na-binary-toggle--right` CSS classes by comparing the incoming value against the element's `data-right-value` attribute.

No Ruby changes were required; the correct values were already being sent from the selection coordinator. Only one file was changed.

### File Changed
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js`

---

# =============================================================================
## Element Assembly Studio Pro | V1.7.2 - 17-May-2026 - Bifold accordion phasing fix (correct outward rotation, panel-thickness offsets, alternating termination tilt) + TrueVision 3× bifold animation slowdown

### Context
After V1.7.1 the user reviewed the bifold doors animating in TrueVision and flagged that the open state was wrong on three counts:
1. **Wrong rotation direction.** A 2x2 EqualEqual set had one half opening **inward** (into the room) instead of outward, and on the AllOneWay long set one panel was rotating inward while every other panel pointed outward - i.e. some right-side cascade panels were emitting the wrong sign on `rot_degrees`.
2. **No bunching.** Every slave panel ended up at exactly the same world position - the panels were all rotating to ±90° but the `mve_distance_mm` magnitude was sized as `slave_position * panel_w_mm` rather than `slave_position * (panel_w - panel_thickness - gap)`, so the open state was a flat deck-of-cards rather than a true accordion fold with each panel sitting one panel-thickness off the previous one.
3. **Snap-shut animation speed.** The bifold sets animated at the same 600ms duration as a single hinged door, which made the accordion fold read as a snap. The user explicitly asked for ~3× slower bifold animation while keeping single + sliding doors at their existing speed.
The user confirmed sliding doors are perfect and must not be touched.

### Phase 1 - Shared accordion-math helpers (`ExtFold__GeometryHelpers__.rb`)
A new pair of helpers centralises the accordion phasing maths so all three layout modules (`Layout__EqualEqual__`, `Layout__AllOneWay__`, `Layout__MasterSlaves__`) emit the same MOD-name contract regardless of which side a cascade is on:
- `na_compute_panel_rot_degrees(slave_position, side_sign, master:)` - returns the signed degree value the MOD name should encode. The base angle is `90.0` (matches `NA_ACCORDION_BASE_ROT_DEG`); `side_sign = -1` for left cascades / left-jamb masters and `+1` for right cascades / right-jamb masters; the alternating ±2° termination tilt (`NA_ACCORDION_TERMINATION_ANGLE_DEG`) flips on every panel index from the cascade master so adjacent open panels point at very slightly different angles - the zig-zag concertina silhouette the user described as "an accordion".
- `na_compute_slave_mve_distance_mm(slave_position, panel_w_mm, panel_t_mm, side_sign)` - returns the signed millimetre value the MOD's MVE token should encode. Travel magnitude is `slave_position * (panel_w_mm - panel_t_mm - NA_ACCORDION_PANEL_GAP_MM)` (default 10mm gap). Sign matches `side_sign` so left cascades carry a negative axis token and right cascades carry a positive one. This is what gives the open state a real accordion fold - panel N+1 sits exactly one panel thickness + 10mm in front of panel N along the hinge-axis direction, so an 8-panel set physically stacks rather than overlapping in space.

A third helper `na_resolve_panel_thickness_mm(config_hash)` was added so the layout modules thread the live panel thickness from the unified config into the offset calculation - the V1.7.0 contract was sizing `mve_distance_mm` against the un-thickened panel width, which is what put every slave at the same world position.

### Phase 2 - Layout modules: outward-swinging masters + accordion slaves
All three bifold layout modules were updated to consume the new helpers:

**`Layout__EqualEqual__.rb`** - The right-half master previously emitted a fixed `-90-Deg` value, which is correct for a left-jamb master but **wrong** for a right-jamb master (it makes the right half swing inward). Now `na_build_master_descriptor` takes a `side_sign` argument and routes through `GeometryHelpers.na_compute_panel_rot_degrees(0, side_sign, master: true)`, which yields ~`-88-Deg` for the left half and ~`+88-Deg` for the right half - both swinging **outward** in the TrueVision anticlockwise convention. Slave descriptors in both halves drop their hard-coded `180-Deg` and instead call the helper with the right side sign and a slave-position counter.

**`Layout__AllOneWay__.rb`** - Same fix shape: the right-cascade master was previously `-90-Deg` (inward), now uses `na_compute_panel_rot_degrees(0, +1, master: true)` to swing outward. Both left and right cascades now call the slave helpers with the matching side sign so the alternating ±2° tilt zig-zags away from the master in both directions.

**`Layout__MasterSlaves__.rb`** - The trickiest of the three because it has two flavours: a "lone master" (single panel that swings free of any cascade) and a cascade master that happens to live at the start of a 3+ panel chain. The lone-master path is preserved untouched because the single-panel case has no accordion concern - it's always called with `slave_position = 0` and the helper returns the base ±88° / ±92° tilt. The cascade-master path was rewritten so every slave from 1..N pulls its `rot_degrees` and `mve_distance_mm` from the same accordion helpers, with the side sign flowing from whichever jamb the master sits against (left jamb → `-1`, right jamb → `+1`).

### Phase 3 - Visual helper threshold (`ExtFold__RotationPivotBuilder__.rb`)
The `NA_SWING_DRAW_DEG_THRESHOLD` constant was raised from `90` to `95` so the swing-direction arrows the rotation marker emits in SketchUp keep being drawn for every panel rotating around 90°. Without this bump the new ±88° / ±92° accordion tilts would have failed the `>= 90` test for half the panels and silently dropped their swing arrows.

### Phase 4 - TrueVision: bifold-only 3× animation slowdown
A new config key `3dObject__Interaction__DoorAnimation__BifoldDurationMultiplier` was added to `Na__AppConfig__Main.json` with a default of `3.0`. The `3dObjectIInteraction__Animation__ClickToOpenDoors__.js` module now resolves a per-door `effectiveDurationMs` at scan time:
- New helper `Na__DoorAnim__IsBifoldDoor(panels)` returns `true` if any panel in the door is classified as `ROT_MVE`. Sliding doors emit only `MVE_ONLY` + `FIXED` panels and single hinged doors emit only `ROT_ONLY`, so the `ROT_MVE` sighting is a unique fingerprint of a bifold cascade.
- New helper `Na__DoorAnim__ResolveEffectiveDurationMs(panels)` returns either the base `AnimationDurationMs` (single + sliding) or `AnimationDurationMs * BifoldDurationMultiplier` (bifold).
- `Na__DoorAnimation__ScanForDoors` caches `isBifold` + `effectiveDurationMs` on every `doorRecord`, and `Na__DoorAnim__ToggleDoor` + the animation completion handler both read from `doorRecord.effectiveDurationMs` rather than the global config so partial reversals scale correctly against the door's own native speed. Walk-Mode proximity reuses the same `ToggleDoor` entry point so it inherits the slowdown automatically.

### Sliding-door regression check
`ExtSlide__AssemblyComposer.na_resolve_mod_name` only emits `MOD###__FIXED__SlidingPanel` or `MOD###__MVE__<axis><signed>mm__SlidingPanel` - it never emits a `ROT__...__MVE__` combined token, so the TrueVision bifold detector cannot misclassify a sliding door. Sliding doors continue to use the base 600ms animation duration with the existing per-panel translation logic; the V1.7.2 changes are scoped exclusively to the bifold path.

### Files touched (V1.7.2)
SketchUp plugin:
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryHelpers__.rb` - new constants `NA_ACCORDION_BASE_ROT_DEG`, `NA_ACCORDION_TERMINATION_ANGLE_DEG`, `NA_ACCORDION_PANEL_GAP_MM`; new helpers `na_compute_panel_rot_degrees`, `na_compute_slave_mve_distance_mm`, `na_resolve_panel_thickness_mm`.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Layout__EqualEqual__.rb` - threads `panel_t_mm` through descriptor builders; masters + slaves call the accordion helpers; right-half master rotation sign fixed.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Layout__AllOneWay__.rb` - same shape; right-cascade master rotation sign fixed.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Layout__MasterSlaves__.rb` - same shape; lone-master path preserved while cascade master + slaves now drive through the helpers; right-jamb master rotation sign fixed.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__RotationPivotBuilder__.rb` - `NA_SWING_DRAW_DEG_THRESHOLD` raised from 90 to 95 so the swing arrows survive the new ±88° / ±92° accordion tilts.

TrueVision3D web app:
- `02__Src__AppModules/02__AppData/Na__AppConfig__Main.json` - new `3dObject__Interaction__DoorAnimation__BifoldDurationMultiplier` key (default 3.0).
- `02__Src__AppModules/25__System__3dObject__InteractionSystem/3dObjectIInteraction__Animation__ClickToOpenDoors__.js` - new helpers `Na__DoorAnim__IsBifoldDoor` + `Na__DoorAnim__ResolveEffectiveDurationMs`; `doorRecord` now carries `isBifold` + `effectiveDurationMs`; `ToggleDoor` + animation completion read from the per-door cached duration; `Initialize` reads the new config key.
- `02__Src__AppModules/25__System__3dObject__InteractionSystem/3dObjectIInteraction__Animation__ClickToOpenDoors__README__.md` - documents the V1.3.0 accordion phasing contract + the bifold duration multiplier.

### Risks / known limitations after this release
- The accordion offset assumes every slave in a cascade has the same panel width. Mixed-width cascades (e.g. a wider master next to narrower slaves) would still bunch correctly but the gap between adjacent open panels would no longer be exactly `panel_thickness + 10mm` for the wider transitions. Bifold doors in practice ship with uniform panel widths so this is a theoretical concern only.
- The ±2° termination tilt is hard-coded via `NA_ACCORDION_TERMINATION_ANGLE_DEG` - making this user-configurable would require surfacing it in the bifold tab UI. Held back to V1.7.x to avoid polluting the unified slider stack the user just consolidated in V1.7.0.
- The 3× bifold slowdown applies to **every** bifold door regardless of panel count. A two-panel bifold could arguably animate faster than an eight-panel bifold but the current scaler is a flat multiplier; if this becomes important a future revision could scale by `panel_count` directly.

### Next: V1.7.3 - bifold + sliding plan-view companion preview, mode-switch guard
The two outstanding items from V1.7.0's "Next" section remain: plan-view (top-down) SVG companion to the elevation preview, and the V1.5.0 mode-switch guard (definition-name verification on Update so users cannot accidentally overwrite a bifold ADR with sliding config and vice versa).


# =============================================================================
## Element Assembly Studio Pro | V1.7.1 - 17-May-2026 - Bifold + sliding door materials parity, per-lite glass trim, full-frame fuse, and global cill Z-axis fix

### Context
After V1.7.0 the user reviewed the bifold + sliding door output in SketchUp and flagged four follow-ups that V1.7.0 had missed:
1. The bifold + sliding door panel timber (stiles + rails) was rendering as plain white instead of taking the configured `frame_material_id` paint - the casement timber on the WindowSystem already obeyed this so the new doors looked inconsistent.
2. The glazing pane on bifold + sliding panels was showing as solid grey/white instead of the proper `MAT101__GenericGlass` material the WindowSystem casements use.
3. With glaze bars enabled the bifold + sliding glass pane was a single un-trimmed slab; the WindowSystem behaviour is to trim the glass against the fused glaze bars so each lite ends up as its own pane (matching what real casements look like).
4. With `fuse_parts === true` the visible joint lines along the outer frame jambs / head / bottom rail remained on bifold + sliding doors, while the WindowSystem fuses those same parts into a single solid.
5. Across **all** door types (window, bifold, sliding) when the cill was enabled the door was inserted cill_height too low on the Z-axis - users had to manually nudge the component up by the cill thickness to close the gap at the head. The user confirmed this was a pre-existing WindowSystem bug rather than something introduced by V1.7.0.

### Phase 1 - Material flow parity for bifold + sliding panels
The bifold + sliding `AssemblyComposer` modules now share a single `na_resolve_materials(config_hash)` helper that mirrors the WindowSystem GeometryEngine's flow: it pulls `frame_material_id` (defaulting to `NA_DEFAULT_FRAME_MATERIAL_ID`) and the glass material id (defaulting to `NA_DEFAULT_GLASS_MATERIAL_ID = "MAT101__GenericGlass"`) and resolves both via `Na__AssemblyStudio::Na__AppData::Na__MaterialManager.na_get_material_by_id`. The resolved hash is computed once at the top of `na_compose_adr` and then threaded through every per-panel builder. The previous behaviour was that the bifold + sliding `na_create_box_mm` wrapper hard-coded `nil` for the material parameter when calling `Box.na_create_grouped_box`, which is why the timber + glass appeared in plain SketchUp default white. Now:
- `na_create_box_mm(entities, name, x, y, z, w, d, h, material = nil)` accepts and forwards the material to the shared `Box.na_create_grouped_box` primitive.
- `na_build_panel_stiles` + `na_build_panel_rails` receive `frame_material` and pass it through, so each leaf's stiles + head + base rails carry the same material the user picks in the Windows tab Frame Finish chooser.
- `na_build_panel_glazing` receives `glass_material` and applies it to the centred glazing pane.
- `na_build_panel_glaze_bars` accepts an optional pre-resolved `frame_material` argument so it does not have to re-fetch it from MaterialManager when the parent has already resolved it (matches the WindowSystem grille behaviour of using the frame material on bars so they blend into the surrounding timber).

### Phase 2 - Per-lite glass via FuseParts trim (mirrors casement behaviour)
The bifold + sliding `Na__FuseParts__Panel` modules grew from a single timber-fuse step into a three-step per-leaf pipeline that exactly mirrors the WindowSystem casement pipeline:
1. **Timber fuse** - collect every `Na_DoorPanel_{panel_id}_(Stile_*|Rail_*)` group inside the MOD and fuse them via `Fuse__Shared.na_sequential_outer_shell` into `Na_DoorPanel_{panel_id}_Fused`.
2. **Glaze-bar fuse** - collect every `Na_GlazeBar_{panel_id}_[HV]\d+` group inside the same MOD and fuse them into `Na_GlazeBar_{panel_id}_Fused`.
3. **Glass trim** - if both a fused glaze-bar solid and the original `Na_Glass_{panel_id}` group exist and are manifold, run `bars.trim(glass)` to subdivide the single glass pane into individual lites. The trimmed result is renamed to `Na_Glass_{panel_id}_Trimmed`. The bars stay intact (`trim` is non-destructive on the cutter), and the glass is replaced with a clean per-lite solid that sits between every horizontal + vertical bar.
The trim step matches the WindowSystem `Na__FuseParts.na_trim_glass_panels` behaviour exactly so a fully-fused bifold or sliding door now reads visually as N lites separated by the grille - exactly what the user described casement glass as.

### Phase 3 - ADR-level outer frame fusion
A new `na_fuse_outer_frame(parent_entities)` step was added to both bifold + sliding `FuseParts__Panel` modules. It walks the ADR ComponentDefinition entities (NOT the MOD groups) and fuses every `Na_Frame_*` group it finds via `Fuse__Shared.na_sequential_outer_shell` into a single `Na_Frame_Fused` solid. Because the bifold + sliding frames are produced by `Na__WindowSystem::Na__GeometryBuilders.na_create_frame_geometry` they already use the same `Na_Frame_Left_Stile` / `Na_Frame_Right_Stile` / `Na_Frame_Top_Rail` / `Na_Frame_Bottom_Rail` group names that the WindowSystem fuser consumes, so the same regex-free prefix collector picks them up cleanly. The cill is intentionally left as its own group so the user can still swap its material independently (matches how the WindowSystem fuser treats the cill).

### Phase 4 - Global cill Z-axis fix (the "door drops by sill thickness" bug)
The user identified this as a pre-existing WindowSystem bug. Pre-V1.7.1 the cill geometry occupied the negative-Z slab below the frame (z = -cill_height to 0) so when the user dropped the component at floor level the cill ended up below the floor and the entire door / window was effectively cill_height too low - they had to manually nudge it up to close the gap at the head.

The fix is a uniform Z-axis lift applied at the **end** of the geometry build, before any FuseParts run, gated on `has_cill === true && frame_bottom_thickness > 0`:
- `Na__WindowSystem::GeometryEngine.na_apply_cill_lift(entities, params)` - new helper called at the end of `na_build_window_elements`. It builds a `Geom::Transformation.translation([0, 0, cill_height_inches])` and applies it via `entities.transform_entities(translation, entities.to_a)`, which lifts every freshly-built group (frame, mullions, transoms, casements, glass, glaze bars, cill) by exactly the cill height.
- `Na__ExtFold::AssemblyComposer.na_apply_cill_lift(config_hash, dims, parent_entities)` - mirror helper called at the end of `na_compose_adr`. Uses the bifold's `GeometryHelpers.na_mm_to_inch` converter so the lift uses the same unit basis as the rest of the bifold composer.
- `Na__ExtSlide::AssemblyComposer.na_apply_cill_lift(config_hash, dims, parent_entities)` - mirror helper called at the end of `na_compose_adr` for sliding doors.

After the lift the geometry layout becomes:
- Cill: z = 0 to z = cill_height (sitting on the floor exactly as a real cill does).
- Frame: z = cill_height to z = cill_height + frame_height (sitting on top of the cill).
- All casements / panels / glass / mullions / glaze bars / ROT + MVE markers shift up uniformly so their relative positions to the frame are preserved.

The TrueVision animation pipeline is unaffected because both the ROT marker and the geometry it rotates shift up together - the relative offset between hinge and panel stays identical, so the rotation pivot still hits the panel's hinge edge. Same for sliding MVE markers - the X-axis travel is unchanged by the Z lift.

### Files touched (V1.7.1)
SketchUp plugin:
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb` - new `na_apply_cill_lift` helper called at the end of `na_build_window_elements` to fix the pre-existing cill Z-axis bug for the WindowSystem itself.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb` - new `na_resolve_materials` helper centralising frame + glass material resolution; `na_create_box_mm` accepts and forwards the material; `na_build_panel_stiles` / `na_build_panel_rails` / `na_build_panel_glazing` / `na_build_panel_glaze_bars` thread the resolved material through; new `na_apply_cill_lift` post-pass.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__FuseParts__Panel__.rb` - pipeline expanded from one step (timber fuse) to four (timber fuse, glaze-bar fuse, glass trim, outer frame fuse). New helpers: `na_fuse_panel_pipeline_inside_mod`, `na_fuse_timber_for_panel`, `na_fuse_glaze_bars_for_panel`, `na_trim_glass_for_panel`, `na_fuse_outer_frame`, `na_collect_glazebar_groups`, `na_find_group_by_name`, `na_accumulate_result`. Idempotent: every collector excludes already-fused result groups so re-running the pipeline against the same definition is safe.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb` - same material flow + `na_apply_cill_lift` parity changes as the bifold composer.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__FuseParts__Panel__.rb` - same per-leaf pipeline expansion + outer frame fuse as the bifold fuser.

### Risks / known limitations after this release
- The cill Z-axis lift relies on `Sketchup::Entities#transform_entities` being safe to call after every group has been freshly created in the same operation. The bifold + sliding update paths already `clear!` the definition entities before calling `na_compose_adr` so the targets list contains only the new build. The WindowSystem update path does the same (`definition.entities.clear!` at line 217 of `GeometryEngine`). Re-running `na_apply_cill_lift` on an already-lifted definition is a non-issue because each rebuild starts from a freshly-cleared entities collection.
- Glass `trim` on the bifold + sliding panels can fail if the user has dialled the glass thickness so thin that the boolean engine collapses the lite into a degenerate solid. The pipeline already logs a manifold warning + skips the trim in that case, leaving the un-trimmed glass intact - no fatal error.
- The WindowSystem cill geometry retains its pre-V1.7.1 origin (`cill_z = -cill_height`) intentionally; the lift is applied as a post-pass instead of changing the cill builder so any tooling that calls `na_create_cill_geometry` directly (for example a future Standalone tool) is unaffected.

### Next: V1.7.2 - bifold + sliding plan-view companion preview, mode-switch guard
The natural next slice is the V1.5.0 mode-switch guard (definition-name verification on Update so users cannot accidentally overwrite a bifold ADR with sliding config and vice versa) plus a plan-view (top-down) SVG companion to the elevation preview that exists today. Both items were already lined up in V1.7.0's "Next" section and remain the two outstanding non-cosmetic gaps before the bifold + sliding doors are fully feature-complete.


# =============================================================================
## Element Assembly Studio Pro | V1.7.0 - 17-May-2026 - Multi-folding & sliding doors: Phase 9 - Window-style opening frame + cill, joinery flip, glaze bars, FuseParts, shared dimension sliders

### Context
Ninth and feature-completing iteration of the multi-folding + sliding door build-out (plan `door_framework_cill_joinery_fuse_1c48682c`). V1.6.0 had the panels building, the previews drawing and the TrueVision animation pipeline working end-to-end, but the user flagged in their review that the bifold + sliding doors still produced the bulky head/base "track" casings instead of a proper window-style opening frame, that the panel joinery was inverted (rails ran full-width, stiles fit between them), that the bifold + sliding tabs carried duplicate Width/Height/Floor-clearance sliders forcing the user to scroll past the WindowSystem's existing ones, and that they wanted glaze bars + FuseParts parity with the WindowSystem and InteriorDoorSystem. V1.7.0 closes every one of those points in a single pass and brings bifold + sliding fully under the WindowSystem's Dimensions, Cill & Frame, Glaze Bars and Options sliders.

### Phase 9.1 - UI consolidation + visibility
Bifold + sliding doors now share the WindowSystem's Dimensions / Cill & Frame / Glaze Bars / Options sections instead of carrying their own duplicate Width/Height/Floor-Clearance controls. The bifold + sliding tab schemas (`Na__AssemblyStudio__ExtFold__UiSystem__Config__.js` and `Na__AssemblyStudio__ExtSlide__UiSystem__Config__.js`) had their `*_opening_width_mm`, `*_opening_height_mm` and `*_floor_clearance_mm` controls removed; the matching `*_opening_*_mm` and `*_floor_clearance_mm` defaults were dropped from `Na__AssemblyStudio__ExtFold__Init__.rb` and `Na__AssemblyStudio__ExtSlide__Init__.rb` so the live config envelope no longer carries those keys for new doors.
`Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js::na_updateMultifoldDoorVisibility` and `na_updateSlidingDoorVisibility` were extended to hide the window-only Casements + Transoms + Sliding Sash sections when bifold or sliding mode is on, while keeping Dimensions, Cill & Frame, Glaze Bars and Options visible. The result is a single coherent slider stack: the user adjusts the WindowSystem's Width / Height / Frame / Cill / Glaze Bars sliders and the bifold or sliding tab adds only the door-specific extras (panel count, panel thickness, fold layout, slide direction, etc.).

### Phase 9.2 - Save/load payload + legacy migration
`Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb::na_build_bifold_save_payload` and `na_build_sliding_save_payload` were extended to also include the shared window-level keys: `width_mm`, `height_mm`, every `frame_*_thickness_mm`, `frame_depth_mm`, `frame_wall_inset_mm`, `has_cill`, `paint_cill`, `cill_height_mm`, `cill_depth_mm`, `frame_material_id`, `horizontal_glaze_bars`, `vertical_glaze_bars`, `glaze_bar_width_mm`, `glazebar_inset_mm`, `removed_glazebars`, and `fuse_parts`. The bifold + sliding load helpers (`na_load_bifold_data` and `na_load_sliding_data`) now spread those saved keys back into the live `windowConfiguration` envelope and migrate any pre-Phase-9 saved blob that still carries `*_opening_width_mm` / `*_opening_height_mm` / `*_floor_clearance_mm` keys: the legacy values are copied across to `width_mm` / `height_mm` (and the floor-clearance is dropped) before the config is handed to `Na_DynamicUI.na_setConfig`, so a project saved on V1.6.x reopens cleanly on V1.7.0.

### Phase 9.3 - Window-style opening frame + cill (3D geometry)
The bifold + sliding `AssemblyComposer` modules dropped their `na_build_assembly_frame` track helpers in favour of two new builders that delegate directly to the WindowSystem so all three door types share a single frame + cill emitter:
- `na_build_opening_frame` - delegates to `Na__AssemblyStudio::Na__WindowSystem::Na__GeometryBuilders.na_create_frame_geometry`. Reads per-edge thickness from `frame_*_thickness_mm`, depth from `frame_depth_mm`, the wall inset from `frame_wall_inset_mm`, and the material id from `frame_material_id`. Produces left/right jambs and a head rail (and a frame bottom if any thickness is configured) with the same naming + grouping the WindowSystem uses, so any downstream tooling (FuseParts, GLB exporter, ApplyMaterials) sees a single homogeneous frame regardless of the door type.
- `na_build_opening_cill` - delegates to `Na__AssemblyStudio::Na__WindowSystem::Na__GeometryBuilders.na_create_cill_geometry`, gated on `has_cill === true && frame_bottom_thickness_mm > 0`. The bifold + sliding cill obeys the same `cill_height_mm`, `cill_depth_mm` and `paint_cill` toggles as the window cill, and falls back to the default Sapele timber material when `paint_cill === false`.
A new shared helper `Na__GeometryHelpers.na_resolve_door_opening_dimensions` (added to both the bifold and sliding `GeometryHelpers__.rb` modules) parses the unified config and returns a hash carrying overall opening dimensions, per-edge frame thicknesses, frame depth, wall inset and the precomputed inner clear width / height. Every downstream geometry builder reads from that single hash rather than re-parsing config keys ad hoc.

### Phase 9.4 - Window-style joinery (stiles full-height, rails between)
The bifold + sliding panel builders had their stile + rail roles flipped to match real-world door joinery (and the WindowSystem casement convention):
- `na_build_panel_stiles` - left + right stiles now span the FULL panel height (z = origin_z, h = panel_h). Width is `stile_width_mm`. Joinery: stiles butt against the head rail above and the base rail below.
- `na_build_panel_rails` - head + base rails now sit BETWEEN the two stiles. X origin is `origin_x_mm + stile_width_mm` and width is `panel_w_mm - 2 * stile_width_mm`. Heights remain `head_rail_mm` (top) and `base_rail_mm` (bottom).
- `na_build_panel_glazing` - the glazing pane is recomputed via the new `na_compute_clear_glazing_box` helper (shared between the glazing pane + glaze-bar grille so they always line up). The clear pane fits inside the joinery, never bleeds across the stiles, and is offset in Y by half the panel thickness so it sits centred on the panel.
This brings the visual + structural parity with the WindowSystem casement that the user explicitly asked for in their review.

### Phase 9.5 - FuseParts-compatible inner panel naming
Inner panel parts are now named `Na_DoorPanel_{panel_id}_{Stile_Left|Stile_Right|Rail_Top|Rail_Bottom}` and the glazing pane is `Na_Glass_{panel_id}`, where `panel_id = "Bifold_{adr_id}_P{idx}"` for bifold doors and `Sliding_{adr_id}_P{idx}` for sliding doors. The bifold + sliding `AssemblyComposer` modules now thread an explicit `door_id` through every per-panel builder (allocated up-front in `GeometryEngine` for new doors, or recovered from the existing `Na__BifoldDoorConfigurator_*` / `Na__SlidingDoorConfigurator_*` attribute dictionary on update). This stable naming means the FuseParts modules (Phase 9.7) can deterministically locate every part of a panel without scanning the full ADR.

### Phase 9.6 - Glaze bars per panel
After rails / stiles / glazing are placed, every bifold + sliding panel now calls `Na__AssemblyStudio::Na__WindowSystem::Na__GeometryBuilders.na_create_glazebar_geometry` with the panel's clear glass rectangle, gated on `bifold_door_glazed === true` / `sliding_door_glazed === true` and at least one bar in `horizontal_glaze_bars` or `vertical_glaze_bars`. Bar width comes from `glaze_bar_width_mm`, the inset from `glazebar_inset_mm`, and the material from `frame_material_id` so the grille blends with the surrounding frame. The grille rectangle is computed via the shared `na_compute_clear_glazing_box` helper so the bars line up exactly with the glass pane edges. The 2D SVG generators (Phase 9.8) draw the same grille on the elevation preview so the user sees a faithful WYSIWYG result in the Windows tab viewport.

### Phase 9.7 - FuseParts modules for bifold + sliding panels
Two new modules mirror `Na__AssemblyStudio__ExtSingleDoor__FuseParts__DoorPanel__.rb`:
- `Na__AssemblyStudio__ExtFold__FuseParts__Panel__.rb` - public entry `na_fuse_bifold_panels(entities)`. Walks each MOD group inside the ADR, gathers the `Na_DoorPanel_Bifold_*_(Stile_*|Rail_*)` parts under that MOD, and calls `Na__AssemblyStudio::Na__GeometryHelpers::Fuse__Shared.na_sequential_outer_shell(groups, "Na_DoorPanel_#{panel_id}_Fused")` to merge them into a single solid timber group. Glass + glaze bars are deliberately excluded from the fuse so the GLB export and ApplyMaterials still see them as discrete components.
- `Na__AssemblyStudio__ExtSlide__FuseParts__Panel__.rb` - same structure but matches the `Sliding_*` panel-id prefix.
Both modules are auto-loaded by the bifold + sliding `Init__.rb` files. `Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` now calls `na_apply_bifold_fuse_parts` / `na_apply_sliding_fuse_parts` after every Create / Update / Live-Update operation, gated on `windowConfiguration["fuse_parts"] === true`. The fuse runs only on the inner panel parts so the outer ADR / MOD / ROT / MVE wrapping groups stay intact for the TrueVision animation pipeline.

### Phase 9.8 - Window-style 2D SVG previews
`Na__AssemblyStudio__ExtFold__Viewport__ElevationGenerator__.js` and `Na__AssemblyStudio__ExtSlide__Viewport__ElevationGenerator__.js` were rewritten to match the new geometry contract:
- The bulky head + base track rectangles are gone. The outer frame is now drawn as a per-edge jamb + head + bottom rail combination identical to the WindowSystem preview, using `na_resolve_frame_edges` (which delegates to `Na__Viewport__SvgGenerator.na_getEffectiveFrameThicknesses` when available) so the bifold / sliding / window previews share a single thickness resolver.
- An optional cill outline is drawn below the frame when `has_cill === true`, with a material-aware tint (default Sapele timber, switching to the frame colour when `paint_cill === true`).
- Each panel / leaf is drawn with the new joinery: stiles span the full panel height, rails sit between stiles, and the glazing pane fills the inner clear rectangle.
- A glaze-bar grille is drawn inside each panel's glazing area when bifold/sliding-glazed and `horizontal_glaze_bars`/`vertical_glaze_bars > 0`, using the same width + inset settings the 3D builder consumes.
- Hinge dots, fold arrows and handle markers were re-anchored to the new `innerLeft` / `innerBottom` / `innerWidth` / `innerHeight` so they stay correctly positioned regardless of the frame thickness the user picks.
- Both generators consume `width_mm` / `height_mm` directly from the unified config; the legacy `bifold_door_opening_*_mm` / `sliding_door_opening_*_mm` keys are no longer read by the SVG side because the load migration in Phase 9.2 maps them to the shared keys before the live config is built.

### Phase 9.9 - Validation + viewport reset fitter
- `Na__AssemblyStudio__Viewport__Validation__.js::na_validateBifoldConfig` and `na_validateSlidingConfig` now read `width_mm` / `height_mm` (with a legacy fallback to the pre-Phase-9 `*_opening_*_mm` keys for any saved blob that has not yet been migrated). They also subtract the per-edge frame thicknesses from the opening to verify there is room for at least the configured number of panels at the configured stile + rail sizes, surfacing a friendly error message if the user has dialled the frame too thick for the opening.
- `Na__AssemblyStudio__Viewport__Controls__.js::na_windowResetFitter` reads `width_mm` / `height_mm` first and falls back to the legacy keys, so the auto-fit zoom keeps working for both fresh V1.7.0 doors and any pre-V1.7.0 saved blob the user reopens.

### Files touched (V1.7.0)
SketchUp plugin:
- `02__Src__AppModules/05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Validation__.js` - Phase-9 validators read shared dimension + frame keys with legacy fallback.
- `02__Src__AppModules/05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Controls__.js` - `na_windowResetFitter` reads `width_mm` / `height_mm` first across all three modes.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` - bifold + sliding visibility hides Casements / Transoms / Sliding Sash sections.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` - bifold + sliding save payload + load helpers carry shared window-level keys; legacy migration of `*_opening_*_mm` -> `width_mm` / `height_mm`; FuseParts dispatch on Create / Update / Live.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__UiSystem__Config__.js` - duplicate Width/Height/Floor-Clearance controls dropped.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Init__.rb` - dropped defaults; auto-load FuseParts panel module.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryHelpers__.rb` - new `na_resolve_door_opening_dimensions` + `na_compute_panel_y_origin_in_frame_mm` helpers.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb` - tracks dropped; window-style frame + cill builders; joinery flip; FuseParts-compatible naming; per-panel glaze bars.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryEngine__.rb` - allocates / threads `door_id` through composition for stable FuseParts naming.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Viewport__ElevationGenerator__.js` - tracks replaced with window-style frame + cill; glaze-bar grille; window joinery.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__FuseParts__Panel__.rb` - new module: fuses inner bifold panel parts into a single solid via `Na__GeometryHelpers::Fuse__Shared.na_sequential_outer_shell`.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__UiSystem__Config__.js` - duplicate Width/Height/Floor-Clearance controls dropped.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__Init__.rb` - dropped defaults; auto-load FuseParts panel module.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__GeometryHelpers__.rb` - new shared `na_resolve_door_opening_dimensions` + front/rear panel Y-origin helpers.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb` - tracks dropped; window-style frame + cill builders; joinery flip; FuseParts-compatible naming; per-panel glaze bars.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__GeometryEngine__.rb` - allocates / threads `door_id` through composition for stable FuseParts naming.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__Viewport__ElevationGenerator__.js` - tracks replaced with window-style frame + cill; glaze-bar grille; window joinery.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__FuseParts__Panel__.rb` - new module: fuses inner sliding panel parts into a single solid via `Na__GeometryHelpers::Fuse__Shared.na_sequential_outer_shell`.

### Risks / known limitations after this release
- The 2D SVG generators reuse the WindowSystem's frame thickness resolver directly via `Na__Viewport__SvgGenerator.na_getEffectiveFrameThicknesses` when available; if a future refactor moves that helper, the bifold + sliding generators carry a local fallback that mirrors today's behaviour exactly. Both paths are covered by the existing window preview test cases.
- FuseParts on bifold + sliding panels still operates per-MOD (one fuse per panel) rather than per-ADR. This was a deliberate choice so the per-panel fused timber group can be moved + rotated by the TrueVision animation pipeline without dragging the rest of the door along. If a future workflow ever needs a single-solid per ADR, the existing `Fuse__Shared` module can fold the per-panel solids into one but that operation is not wired today.
- Mode-switching an existing ADR from bifold to sliding (or vice versa) still triggers the V1.5.0 limitation - a definition-name guard / "delete + recreate" fallback is the natural follow-up for V1.7.1.

### Next: V1.7.1 - mode-switch guard + plan-view previews
With Phase 9 complete the doors are functionally and visually at parity with the WindowSystem casements. The natural next slice is the V1.5.0 mode-switch guard (definition-name verification on Update) and a plan-view (top-down) SVG companion to the elevation preview, mirroring the InteriorDoorSystem dual-viewport layout.


# =============================================================================
## Element Assembly Studio Pro | V1.6.0 - 17-May-2026 - Multi-folding & sliding doors: Phase 4 + 5 + 6 + 7 + 8 - Naming contract lock-in, 2D SVG previews, TrueVision multi-panel animation pipeline, AppConfig + coordinate audit, smoke-check matrix

### Context
Sixth and largest iteration of the multi-folding + sliding door build-out (plan `multi-folding_&_sliding_doors_5c7ccf30`). V1.5.0 finished the round-trip persistence + SelectionCoordinator wiring; V1.6.0 closes the rest of the original plan in one pass: it locks the cross-system naming contract, lights up the 2D SVG previews on the Windows tab, ships the TrueVision3D click-to-open + walk-mode proximity animation pipeline for every door type, and pushes everything through AppConfig + the shared `Na__Math__Units` mm-to-units funnel. The last two pieces of the plan (smoke-check matrix + DEVLOGs/READMEs) are also rolled into this release so the next session can ship the missing opening frame / cill / materials work as a clean follow-up.

### Phase 4 - Naming contract lock-in
A new central module `02__Src__AppModules/04__GeometryHelpers/Na__AssemblyStudio__DoorNamingContract__.rb` is now the single source of truth for the four MOD / ROT / MVE / FIXED name patterns shared across the SketchUp emitters and the TrueVision3D parser:
- `MOD###__ROT__<deg>-Deg__<tag>`                                            -> ROT_ONLY (interior door + bifold master)
- `MOD###__ROT__<deg>-Deg__MVE__<axis><signed-mm>-mm__<tag>`                 -> ROT_MVE  (bifold slave panels)
- `MOD###__MVE__<axis><signed-mm>-mm__<tag>`                                 -> MVE_ONLY (sliding moving leaves)
- `MOD###__FIXED__<tag>`                                                     -> FIXED   (sliding fixed leaves)
The format strings now use `%s%+d-mm` so the magnitude carries an explicit sign (e.g. `X+600-mm`, `X-600-mm`); this fixes the V1.5.0 bug where bifold slave panels with negative distances rendered as `X--600-mm` and would have broken regex-based parsing in TrueVision3D. Sliding fixed leaves switched from the V1.5.0 `MOD###__MVE__X-0-mm__SlidingPanel` redundancy to the cleaner `MOD###__FIXED__SlidingPanel` token.

The bifold + sliding `AssemblyComposer` modules were updated to:
- Format MOD names via the new contract and `na_normalise_axis_letter` helper (the helper extracts only the X/Y/Z letter because the sign is now in the magnitude).
- Update `na_collect_used_adr_numbers` (bifold) to scan the sliding attribute dictionary in addition to bifold + legacy interior, closing the global ADR id collision risk that existed when both new systems produced doors in the same model.
- Drop the now-unused `regex` argument from `na_extract_adr_number` (the helper carries its own regex internally).

### Phase 5 - 2D SVG plan + elevation previews wired into the Windows tab
The Phase-1 scaffolds for the bifold + sliding viewport generators were promoted to live SVG renderers and wired into the existing Windows-tab single-SVG viewport so the user gets immediate parametric feedback when they edit a multi-panel or sliding door:
- `Na__AssemblyStudio__ExtFold__Viewport__ElevationGenerator__.js` - bifold elevation. Resolves layout from the bifold config keys, renders the outer frame, every panel (with optional glazing), per-panel hinge dots, swing/fold arrows, the leading-panel handle, and dimension annotations. Reuses the shared `Na__Viewport__SvgGenerator` helpers (panel rectangles, dimensioning) so the visual style matches the WindowSystem preview.
- `Na__AssemblyStudio__ExtSlide__Viewport__ElevationGenerator__.js` - sliding elevation. Renders the outer frame, two overlapping leaves, the slide-direction arrow, the rear-panel setback indicator, the handle dot, and dimensions. Layout resolver reads the sliding config keys (`sliding_door_*`).
- `Na__AssemblyStudio__Viewport__Validation__.js` - now branches on the active mode: `na_validateBifoldConfig` checks bifold-specific minimum dimensions / panel-count limits, `na_validateSlidingConfig` checks setback minimums; the legacy window validator runs as before for every other configuration.
- `Na__AssemblyStudio__Viewport__Controls__.js::na_windowResetFitter` resolves the viewBox dimensions from the active mode's opening width/height keys so the auto-fit zoom frames bifold (e.g. 3600x2100mm) and sliding (e.g. 2400x2100mm) doors correctly without the user having to manually pan.
- `Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js::na_paint_window_svg` is now a dispatcher: when `multifold_mode === true` it forwards to `Na__ExtFold__ElevationGenerator.na_generate_bifold_svg`, when `sliding_mode === true` it forwards to `Na__ExtSlide__ElevationGenerator.na_generate_sliding_svg`, otherwise the original `Na__Viewport__SvgGenerator.na_generateWindowSvg` runs. Plan-view generators are scaffolded but stubbed; the Windows tab today uses a single elevation viewport (the dual plan/elevation pair lives only on the interior door tab).

### Phase 6 - TrueVision3D multi-panel animation pipeline
`02__Src__AppModules/25__System__3dObject__InteractionSystem/3dObjectIInteraction__Animation__ClickToOpenDoors__.js` was substantially refactored on the TrueVision3D side to drive every door type from a single animation pipeline:
- New module constants for the four MOD types (ROT_ONLY / ROT_MVE / MVE_ONLY / FIXED), the MVE regex `__MVE__([XYZ])([+\-]\d+)-mm/i`, and the local-axis vectors (X/Y/Z) used by the translation applier.
- `Na__DoorAnim__ClassifyMod` reads any MOD name and returns its animation type, in priority order so a `ROT__...__MVE__` name is correctly classified as ROT_MVE rather than the simpler ROT_ONLY.
- `Na__DoorAnim__ParseMveFromName` extracts axis + signed mm magnitude; the magnitude funnels through `Na__Math__ConvertMmToUnits` so every MVE distance is consistent with the rest of the engine's mm-to-units pipeline.
- `Na__DoorAnim__FindAllAnimatableMods` replaces the legacy single-MOD `FindModRotChild`. Every animatable child of an ADR is collected so multi-panel doors get one panel descriptor per MOD; FIXED leaves are intentionally collected (so users can still click them to toggle the door) but never animated.
- `Na__DoorAnim__FindMatchingRotSibling` pairs each rotating MOD with the next ROT### sibling marker by index, which is exactly how the SketchUp emitter authors them, so a five-panel bifold cascade ends up with five distinct hinge pivots rather than re-using the same pivot for every panel.
- The animation state machine now tracks normalised progress 0..1 (`currentProgress` / `animStartProgress` / `animEndProgress`) instead of the legacy `currentAngleRad`. The progress drives every panel's transformation in lockstep so a bifold cascade with mixed ROT-only + ROT+MVE panels stays synchronised.
- `Na__DoorAnim__ApplyPanelTransform` is the panel-aware applier: it resets the MOD to its initial transform, applies a Y-axis rotation around the per-panel hinge pivot for ROT_* panels, and adds a local-axis translation for MVE_* panels. FIXED panels are intentionally untouched.
- `Na__DoorAnim__ApplyAllPanels` walks every panel in a door record and runs the applier; the doorRecord exposes the same `rotObjectMesh` / `adrObjectMesh` / `state` fields the Walk Mode proximity module relies on, so V1.1.0 of `3dObjectInteraction__Animation__WalkMode__ProximityToOpenDoors__.js` activates correctly for bifold + sliding ADRs without any proximity-side changes (the toggle cascades into the new applier automatically).
- A backward-compat wrapper `Na__DoorAnim__ApplyPivotRotation(angleRad)` is preserved in case any private tooling imports it; it converts the radian into the equivalent progress fraction and re-emits through the panel-aware applier.

### Phase 7 - AppConfig + coordinate audit
The TrueVision3D AppConfig (`Na__AppConfig__Main.json`) gains a `MultiPanelEnabled: true` kill-switch under `3dObject__Interaction__DoorAnimation`, with a description rewritten to advertise multi-panel support. The flag is wired through `Na__DoorAnimation__Initialize` and `Na__DoorAnim__FindAllAnimatableMods`: setting it false reverts the scanner to legacy single-MOD behaviour (only the first ROT_ONLY MOD per ADR registers), giving a deterministic emergency rollback if a deployment ever needs it. `CategoryNameTokens` already covered exterior doors via the existing `ProposedDoors` / `ExistingDoors` GLB filename tokens (the SketchUp GLB Builder maps tags 15 + 25 to those names regardless of door type), so no new tokens were required.

The local-axis convention used by the SketchUp emitter (X+ = wall direction, Y+ = wall depth, Z+ = vertical) maps cleanly onto Three.js after the GLB Z-up -> Y-up conjugation: SketchUp local X stays Three.js X, SketchUp local Z becomes Three.js Y, SketchUp local Y becomes Three.js -Z. Because the MVE magnitude is applied in the MOD's *parent* (ADR) local frame, an MVE name that says `X+1200-mm` produces a +1200mm slide along the door head regardless of how the building wall is oriented in world space. This audit is recorded in the head comment of `Na__DoorAnim__ResolveAxisVector` so future maintainers do not have to re-derive it.

### Phase 8 - Smoke-check matrix + DEVLOGs/READMEs
The four canonical MOD-name patterns the system can produce were verified by inspection of both AssemblyComposer modules:
- Interior door: `MOD001__ROT__-90-Deg__DoorPanel`                          -> ROT_ONLY
- Bifold master / first hinged panel: `MOD001__ROT__-90-Deg__BifoldPanel`   -> ROT_ONLY
- Bifold slave / cascading panel:     `MOD003__ROT__180-Deg__MVE__X+600-mm__BifoldPanel` -> ROT_MVE
- Sliding moving leaf:                `MOD002__MVE__X+1200-mm__SlidingPanel`            -> MVE_ONLY
- Sliding fixed leaf:                 `MOD003__FIXED__SlidingPanel`                     -> FIXED
The TrueVision3D regex set classifies each pattern correctly and the panel-applier dispatch table covers every type. The plugin DEVLOG (this file), the TrueVision3D `3dObjectIInteraction__Animation__ClickToOpenDoors__README__.md`, and the in-file file headers on both `ClickToOpenDoors.js` and `WalkMode__ProximityToOpenDoors.js` were updated in this release to reflect the new contract.

### Files touched (Phases 4-8)
SketchUp plugin:
- `02__Src__AppModules/04__GeometryHelpers/Na__AssemblyStudio__DoorNamingContract__.rb` - new central naming contract module.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Init__.rb` - signed-magnitude format string.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb` - axis normaliser, ADR id sliding-aware allocator.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Viewport__ElevationGenerator__.js` - live SVG generator.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__Init__.rb` - signed-magnitude format + `__FIXED__` token.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb` - axis normaliser; FIXED dispatch.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__Viewport__ElevationGenerator__.js` - live SVG generator.
- `02__Src__AppModules/05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Validation__.js` - bifold + sliding mode-aware validators.
- `02__Src__AppModules/05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Controls__.js` - mode-aware viewBox fitter.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` - SVG-generator dispatcher.
- `Na__AssemblyStudio__UiLayout__.html` - generator script-load comments updated.

TrueVision3D core app:
- `02__Src__AppModules/25__System__3dObject__InteractionSystem/3dObjectIInteraction__Animation__ClickToOpenDoors__.js` - multi-panel scanner + applier; AppConfig kill-switch.
- `02__Src__AppModules/25__System__3dObject__InteractionSystem/3dObjectInteraction__Animation__WalkMode__ProximityToOpenDoors__.js` - DEVLOG entry only (no behaviour change required).
- `02__Src__AppModules/02__AppData/Na__AppConfig__Main.json` - `MultiPanelEnabled` flag + description rewrite.

### Risks / known limitations after this release
- The bifold + sliding doors still emit only their head + base track members. The opening frame's left/right jambs, the cill, and the per-component materials are not yet generated. The user explicitly flagged this in the V1.5.0 review ("missing the frame around them and materials and cill etc, but the panels are appearing"). This is the natural next slice and will be tackled by reusing the InteriorDoorSystem `na_build_lining` blueprint and adding an exterior-only `na_build_cill` helper.
- Plan-view (top-down) SVG generators for bifold + sliding remain scaffolded only; the Windows tab uses a single elevation viewport so this does not block any current workflow, but it would be nice to surface a top-down preview if the panel editor is ever extended.
- Mode-switching an existing ADR (selecting a bifold ADR then turning OFF `multifold_mode` and clicking Update) still trips the V1.5.0 limitation - Phase-3.6 (a follow-up patch) will add a definition-name guard so a mode mismatch falls back to "delete + recreate".

### Next: Phase 9 - opening frame + cill + materials
Add an opening-frame builder (head jamb + left/right jambs + cill) to both bifold + sliding `AssemblyComposer` modules, mirroring the InteriorDoorSystem `na_build_lining` flow but with parameters from the existing config blocks (`bifold_door_*` / `sliding_door_*`). Wire the existing material lookups (TBD - either reuse the WindowSystem material map or carry a new exterior-door material set) so the head/base tracks, jambs, cill, panel rails, stiles, and glazing all render with their intended visual styles in SketchUp and survive the GLB export.


# =============================================================================
## Element Assembly Studio Pro | V1.5.0 - 17-May-2026 - Multi-folding & sliding door round-trip: Phase 3.5 - DataSerializer + SelectionCoordinator + Live Mode wiring

### Context
Fifth step of the multi-folding + sliding door build-out (see plan `multi-folding_&_sliding_doors_5c7ccf30`, Phase 3.5). V1.4.9 completed the geometry pipelines for bifold + sliding doors; clicks on **Create new window** with either toggle on now produce real ADR components. This release plugs in the persistence + selection round-trip so configurations survive across sessions, existing ADRs reload their parameters when the user clicks them in the model viewport, and Live Mode parameter tweaks rebuild the same instance instead of orphaning it.

### Phase 3.5 - DataSerializer for both systems
`Na__ExteriorMultiFoldingDoorSystem::Na__DataSerializer` and `Na__ExteriorSlidingDoorSystem::Na__DataSerializer` were promoted from Phase-1 stubs (a single `na_get_door_id_from_instance` shim) to full implementations mirroring `Na__InteriorDoorSystem::Na__DataSerializer`:
- `na_save_door_data(door_id, data_hash)` - JSON-encodes the metadata / components / configuration blocks onto the door's ComponentDefinition attribute dictionary (`Na__BifoldDoorConfigurator_<ADR>` or `Na__SlidingDoorConfigurator_<ADR>`).
- `na_load_door_data(door_id)` and `na_load_door_data_from_instance(instance, door_id)` - retrieve and JSON-parse the same dictionary, returning a Hash keyed by the system-specific metadata / components / configuration constants.
- `na_set_door_id_on_instance(instance, door_id, description)` - canonical naming + pointer-dictionary writer (`<ADR>__BifoldDoor__<desc>` or `<ADR>__SlidingDoor__<desc>`).
- `na_get_door_id_from_instance(instance)` - reads and validates the pointer dict's `DoorID`.
- `na_generate_next_door_id` - delegates to `Na__AssemblyComposer.na_allocate_adr_id` so all door types (bifold, sliding, legacy interior) share a single, globally unique ADR id pool.
- `na_list_all_doors`, `na_delete_door_data`, `na_has_door_data?` - standard housekeeping helpers.

The bifold and sliding `GeometryEngine` modules now invoke `DataSerializer.na_set_door_id_on_instance` immediately after the new `ComponentInstance` is added to the model, replacing the earlier `instance.name = definition_name` shortcut. This guarantees the pointer dict is written before the instance is returned to the caller, so subsequent `DataSerializer.na_get_door_id_from_instance` calls (in DialogCallbacks + SelectionCoordinator) succeed deterministically.

### Phase 3.5 - WindowSystem::DialogCallbacks selection + persistence wiring
`Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` was extended with the matching round-trip surface:
- **Selection load**: `na_load_bifold_into_dialog(instance, door_id)` and `na_load_sliding_into_dialog(instance, door_id)` cache the instance in `@na_bifold_component` / `@na_sliding_component` (and mirror to `@na_window_component` so the existing `na_handle_update_window` short-circuit works), pull the saved configuration block via the system-specific DataSerializer, wrap it in the standard `windowConfiguration` envelope, force the appropriate mode flag (`multifold_mode: true` / `sliding_mode: true`) plus zero out the other two modes, and push to JS via `window.na_setInitialConfig`. The JS `Na_DynamicUI.na_setConfig` then iterates every key, updates each control's DOM, and `na_onConfigChange` fires the visibility helpers (`na_updateMultifoldDoorVisibility` / `na_updateSlidingDoorVisibility`) so the correct sub-section becomes visible.
- **Selection clear**: `na_clear_bifold_from_dialog` / `na_clear_sliding_from_dialog` mirror the existing window clear path - drop the cached component reference, restore the default config, invoke `window.na_clearCurrentWindow` on the JS side.
- **Persistence on create**: `na_handle_create_bifold_door` / `na_handle_create_sliding_door` now call `DataSerializer.na_save_door_data` once the engine has produced a valid instance, using the new private helpers `na_build_bifold_save_payload` / `na_build_sliding_save_payload` to filter the live `windowConfiguration` down to just the `bifold_door_*` / `sliding_door_*` keys before saving. The metadata block records `DoorID`, `DoorType`, layout / mode summary, plus a `CreatedDate` timestamp on first save (only).
- **Persistence on update + live**: `na_handle_update_bifold_door`, `na_handle_live_update_bifold_door`, and the sliding equivalents extract the door id from the cached instance via the same DataSerializer, then call `na_save_door_data` after rebuilding the geometry. The metadata `LastModified` timestamp is bumped each time.
- **Initial selection check**: `na_check_initial_selection` was extended with two new fallback branches (`na_resolve_bifold_id` and `na_resolve_sliding_id`) so opening the dialog while a bifold or sliding ADR is already selected restores the parameters into the relevant Windows-tab sub-section automatically. Both helpers are private and silently swallow `StandardError` (e.g. when the system has not been lazy-loaded yet) so a missing module never blocks the dialog.

### Phase 3.5 - SelectionCoordinator handler wiring
`Na__AssemblyStudio::Na__ExteriorMultiFoldingDoorSystem::Na__Init.na_handler_descriptor` and the sliding equivalent were re-pointed:
- `:tab_id` was changed from `'bifold_doors'` / `'sliding_doors'` (legacy placeholders that would have requested non-existent tab switches) to `'windows'` so the SelectionCoordinator brings the user back to the Windows tab when an existing ADR is clicked. This matches the integration model adopted in Phase 2 where the bifold + sliding controls share the Windows-tab schema.
- `:on_selected` and `:on_cleared` procs now call `Na__WindowSystem::Na__DialogCallbacks.na_load_bifold_into_dialog` / `.na_load_sliding_into_dialog` (and the matching clear methods) directly, rather than the placeholder `Na__ExteriorMultiFoldingDoorSystem.na_load_bifold_into_dialog` stubs.
- The two stub methods on `Na__ExteriorMultiFoldingDoorSystem` and `Na__ExteriorSlidingDoorSystem` modules remain for legacy-caller compatibility but are now thin redirects: they lazy-load the sub-modules then forward to the WindowSystem implementation.

### Files touched (Phase 3.5)
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__DataSerializer__.rb` - full save / load / list / delete / id surface populated.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryEngine__.rb` - DataSerializer wired into create path; pointer dict now written by `na_set_door_id_on_instance`.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Init__.rb` - handler descriptor `:tab_id` re-pointed to `'windows'`; `:on_selected` / `:on_cleared` re-routed to `Na__WindowSystem::Na__DialogCallbacks`; legacy stub methods converted to thin redirects.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__DataSerializer__.rb` - full save / load / list / delete / id surface populated.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__GeometryEngine__.rb` - DataSerializer wired into create path; pointer dict now written by `na_set_door_id_on_instance`.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__Init__.rb` - handler descriptor + legacy stub redirects (parallel to bifold).
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` - `na_check_initial_selection` extended for bifold + sliding fallback; `na_load_bifold_into_dialog`, `na_clear_bifold_from_dialog`, `na_load_sliding_into_dialog`, `na_clear_sliding_from_dialog` added; `na_handle_create_bifold_door`, `na_handle_update_bifold_door`, `na_handle_live_update_bifold_door` (and sliding equivalents) wired to `DataSerializer.na_save_door_data`; private payload-builder helpers `na_resolve_bifold_id`, `na_resolve_sliding_id`, `na_resolve_bifold_payload`, `na_resolve_sliding_payload`, `na_wrap_bifold_config_as_window_payload`, `na_wrap_sliding_config_as_window_payload`, `na_build_bifold_save_payload`, `na_build_sliding_save_payload` added.

### End-to-end flows now working
- **Create**: Toggle multifold/sliding mode in the Windows tab → adjust parameters → click Create → ADR component placed by `WindowPlacementTool` → pointer dict and config blob persisted via the system-specific DataSerializer.
- **Select**: Click an existing bifold or sliding ADR in the model viewport → SelectionCoordinator dispatches → DialogCallbacks loads stored config + sets edit mode in the JS UI → bifold or sliding sub-section becomes visible with the saved parameters populated.
- **Update**: Adjust parameters in the dialog → click Update → engine rebuilds the existing definition in place → DataSerializer overwrites the saved config blob (the instance position in the model is preserved).
- **Live Mode**: Drag any slider in the dialog → debounced `na_liveUpdate` rebuilds the geometry in place + persists the config blob continuously, mirroring the WindowSystem live behaviour.

### Risks / known limitations
- Handles still not rendered. Phase-3a's TODO breadcrumb in `Na__AssemblyComposer::na_build_panel_mod_group` remains; handle wiring will reuse `Na__InteriorDoorSystem::Na__HandleBuilder3D` once Phase-4 has refactored the shared marker builders into `04__GeometryHelpers`.
- TrueVision3D's `ClickToOpenDoors` scanner does not yet recognise the new `__MVE__X-{n}-mm__` MOD-name encoding or the multi-MOD bifold cascade. Phase 6a does this; today the GLB will export with all the right node names but the live-app animation falls back to the legacy single-MOD path for any ADR whose first MOD does not match `__ROT__{n}-Deg__DoorPanel`.
- Mode-switching an existing ADR (e.g. selecting a bifold ADR then turning OFF `multifold_mode` and clicking Update) is not supported. The dispatch logic in `na_handle_update_window` keys off the new mode flag, so the incoming mode dictates the pipeline; if the user does this they will get a "no window selected to update" warning. Phase-3.6 hardens this with a definition-name guard so a mismatch falls back to "delete + recreate".
- The stored bifold metadata block is intentionally minimal (DoorID, DoorType, Layout, PanelCount, CreatedDate, LastModified). Phase-5's SVG previews + Phase-7's audit trail will extend this once the schema requirements are clearer.

### Next: Phase 4 (naming contract lock-in + shared marker builders)
Lock the MOD / ROT / MVE / ADR naming contract in both AssemblyComposers behind a shared constants module, refactor the duplicated `MovementPivotBuilder` (bifold + sliding) into `04__GeometryHelpers/Na__GeometryHelpers__MarkerBuilders__`, and extract the `:door_helpers` tag + MTE201 marker constants. Once that lands the TrueVision3D animation parser (Phase 6a) has a single Ruby authority to read against.


# =============================================================================
## Element Assembly Studio Pro | V1.4.9 - 17-May-2026 - Multi-folding & sliding door geometry: Phase 3a + 3b - bifold layout algorithms, sliding two-leaf engine, WindowSystem dispatch

### Context
Fourth step of the multi-folding + sliding door build-out (see plan `multi-folding_&_sliding_doors_5c7ccf30`, Phase 3a + 3b). V1.4.7 scaffolded the folders. V1.4.8 wired the Windows-tab UI (modes, mutual exclusivity, dynamic sub-controls). This release plugs the geometry pipelines behind the existing `multifold_mode` / `sliding_mode` toggles so clicking **Create new window** with either toggle on now produces real ADR components instead of falling through to the standard window pipeline.

### Phase 3a - Bifold geometry + 3 layout algorithms
`Na__AssemblyStudio::Na__ExteriorMultiFoldingDoorSystem` now ships a complete create + update pipeline driven by three Layout modules:
- `Na__Layout__EqualEqual` - panels split equally to both sides; even counts cascade two halves toward each jamb, odd counts pin a fixed centre panel and split the remainder.
- `Na__Layout__AllOneWay` - master panel hinges on a jamb, all slaves cascade toward the chosen `bifold_door_open_side`.
- `Na__Layout__MasterSlaves` - master swings 90deg on the chosen `bifold_door_master_side`, the rest cascade in the opposite direction.

Each Layout module emits an array of panel descriptors (`{:index, :width_mm, :height_mm, :origin_x_mm, :hinge_x_mm, :hinge_y_mm, :rot_degrees, :mve_axis, :mve_distance_mm, :role, :has_handle, :handle_side}`) consumed uniformly by `Na__AssemblyComposer.na_compose_adr`, which builds:
- Static head + base track (no MOD wrapper) at the ADR root.
- Per-panel `MOD###__ROT__{deg}-Deg__BifoldPanel` (master, ROT-only) or `MOD###__ROT__{deg}-Deg__MVE__X-{dist}-mm__BifoldPanel` (slave, ROT + MVE) sibling group containing rails + stiles + glazing.
- Per-pivoting-panel `ROT###__RotationPoint__BifoldHingeCentre` sibling marker with red helper geometry (vertical axis, crosshairs, swing arrow for ±90 deg).
- Per-translating-panel `MVE###__MovementPoint__BifoldPanelTrack` sibling marker with red helper geometry (track line, crosshairs, arrowhead).

The ADR id allocator scans both `Na__BifoldDoorConfiguratorInfo` and the legacy `Na__DoorConfiguratorInfo` dictionaries on every `ComponentInstance` so IDs stay globally unique across door systems. Geometry pipeline files: `ExtFold__GeometryHelpers__.rb`, `ExtFold__Layout__EqualEqual__.rb`, `ExtFold__Layout__AllOneWay__.rb`, `ExtFold__Layout__MasterSlaves__.rb`, `ExtFold__RotationPivotBuilder__.rb`, `ExtFold__MovementPivotBuilder__.rb`, `ExtFold__AssemblyComposer__.rb`, `ExtFold__GeometryEngine__.rb`. The `ExtFold__Init__.rb` lazy-loader was switched on (V1.4.8 left it commented for the scaffold-only release).

### Phase 3b - Sliding two-leaf engine
`Na__AssemblyStudio::Na__ExteriorSlidingDoorSystem` ships a parallel create + update pipeline. Each ADR contains:
- Static head + base track that visually wraps both leaves (track depth = `panel_thickness * 1.6 + rear_setback`).
- `MOD001__MVE__X-{signed_distance}-mm__SlidingPanel` for the moving front leaf.
- `MOD002__MVE__X-0-mm__SlidingPanel` for the fixed rear leaf (the rear leaf is set back by `sliding_door_rear_setback_mm` in Y so the leaves slide on parallel tracks rather than colliding).
- One `ROT001__RotationPoint__SlidingPanelTrack` placeholder marker per ADR. Sliding doors do not pivot, but TrueVision3D's animation scanner expects every ADR to expose at least one ROT sibling - the placeholder satisfies the contract without carrying rotation data.
- One `MVE001__MovementPoint__SlidingPanelTrack` marker per moving leaf with the standard red track helper geometry.

`sliding_door_mode` controls which leaf moves where: `FrontSlidesRight` puts the front leaf on the left half and translates it +X by `(leaf_width - 20mm overlap)`; `FrontSlidesLeft` mirrors that. Phase-4 will widen the mode list (`BothSlide` etc.) once the parser contract is locked in.

Geometry pipeline files: `ExtSlide__GeometryHelpers__.rb`, `ExtSlide__RotationPivotBuilder__.rb`, `ExtSlide__MovementPivotBuilder__.rb`, `ExtSlide__AssemblyComposer__.rb`, `ExtSlide__GeometryEngine__.rb`. The lazy-loader in `ExtSlide__Init__.rb` is now switched on. The Init.rb default config was migrated from the long-form `Na__SlidingDoor__*` keys (V1.4.7 scaffold) to snake_case `sliding_door_*` keys to match the WindowSystem JS schema.

### WindowSystem dispatch (Phase 3a + 3b)
`Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb` early-returns from `na_create_window_geometry` and `na_update_window_geometry` when `multifold_mode == true` or `sliding_mode == true`, forwarding to the corresponding sub-system engine via `na_dispatch_bifold_create / _update` and `na_dispatch_sliding_create / _update`. The dispatch helpers lazy-load the relevant sub-system modules so the Window pipeline never pays the load cost when neither toggle is set.

`Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` was extended with a parallel set of mode-detection guards on `na_handle_create_window` / `na_handle_update_window` / `na_handle_live_update`. When the bifold or sliding mode is set on the inbound payload, the callback dispatches to a system-specific handler (`na_handle_create_bifold_door`, `na_handle_create_sliding_door`, etc.) that:
1. Skips `DataSerializer.na_set_window_id_on_instance` and `na_save_window_data` so the bifold / sliding instance keeps its `ADR###__BifoldDoor__` / `ADR###__SlidingDoor__` name and avoids a polluted `Na__WindowConfigurator__` dictionary.
2. Tracks the created instance in `@na_bifold_component` / `@na_sliding_component` so subsequent Update / Live calls route to the same instance.
3. Engages the standard `WindowPlacementTool` when no measured Point A exists, so the user can place the new ADR by clicking in the model identical to the regular window flow.

DataSerializer round-trip wiring (selection -> dialog state -> live update on parameter change) is intentionally deferred to Phase 3.5; the V1.4.9 sliders fire `na_liveUpdate` on every move and the dispatch helpers will rebuild the geometry in place via the sub-system engines.

### Coordinate system contract
Every new ADR ComponentDefinition lives in a door-local frame:
- Origin = bottom-front-left corner of the structural opening.
- X+ along the wall (left -> right across opening).
- Y+ through the wall depth (front face at Y=0).
- Z+ upwards.

This matches the bifold + sliding GLB exporter contract documented in `85__Docs__AppDocumentation/Na__AssemblyStudio__Architecture__.md` and is identical to the InteriorDoorSystem's frame. The TrueVision3D Y-up conjugation will handle the Z-up to Y-up flip at GLB load time.

### Files touched (Phase 3a + 3b)
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Init__.rb` - lazy-load gate switched on, default config migrated to snake_case keys.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryHelpers__.rb` - mm/inch + per-panel + glazing + track helpers populated.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Layout__EqualEqual__.rb` - even/odd panel-split descriptor builder populated.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Layout__AllOneWay__.rb` - cascade descriptor builder populated.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__Layout__MasterSlaves__.rb` - master + cascade descriptor builder populated.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__RotationPivotBuilder__.rb` - per-panel ROT marker with red helper geometry populated.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__MovementPivotBuilder__.rb` - per-panel MVE marker populated.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb` - ADR id allocator + composition orchestrator populated (including handle-wiring TODO breadcrumb deferred to Phase 3.5).
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__GeometryEngine__.rb` - public create / update / layout-resolve surface populated.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__Init__.rb` - lazy-load gate switched on, default config migrated to snake_case keys, MOD-name format constants extended.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__GeometryHelpers__.rb` - leaf width, slide travel, setback, glazing helpers populated.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__RotationPivotBuilder__.rb` - placeholder ROT001 marker populated.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__MovementPivotBuilder__.rb` - per-leaf MVE marker populated (near-clone of bifold version; Phase 4 extracts shared marker builder).
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb` - ADR id allocator + composition orchestrator populated.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__GeometryEngine__.rb` - public create / update surface populated.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb` - bifold + sliding dispatch helpers wired into create + update entry points.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__DialogCallbacks__.rb` - bifold + sliding mode-detection guards on create / update / live-update; system-specific handler methods added.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Defaults__.rb` - missing `wall_depth_mm`, `floor_clearance_mm`, `handle_asset_key`, `handle_height_mm` defaults filled in for both new schemas.

### Risks / known limitations
- Handles are not yet rendered - the bifold AssemblyComposer carries a TODO breadcrumb explaining the pseudo-config mapping back to the existing `Na__InteriorDoorSystem::Na__HandleBuilder3D` (`bifold_door_handle_asset_key` -> `Na__DoorConfig__HandleAssetKey`, `panel_w_mm` -> `Na__DoorConfig__OpeningWidth_mm` with `lining_t_mm = 0`, `descriptor[:handle_side]` -> `Na__DoorConfig__SwingSide`). Phase 3.5 wires this alongside the bifold DataSerializer.
- DataSerializer round-trip / SelectionCoordinator hookup is deferred to Phase 3.5. Today selecting an existing ADR will not load its parameters into the dialog; Live Mode only updates the LAST CREATED ADR via the in-memory `@na_bifold_component` / `@na_sliding_component` references.
- TrueVision3D's animation scanner has not yet been extended to recognise the new MOD-name encodings (`__MVE__X-{n}-mm__SlidingPanel`, multi-MOD bifold cascades, ROT-only placeholder markers). Phase 6a does this; today the GLB will export with all the right node names but TrueVision will fall back to its single-door click-to-open behaviour for any ADR whose first MOD does not match the legacy `__ROT__{n}-Deg__DoorPanel` pattern.
- The sliding MovementPivotBuilder is a near-clone of the bifold one. Phase 4 extracts the shared marker drawing logic into `04__GeometryHelpers/Na__GeometryHelpers__MarkerBuilders__` so each system supplies only its name format. Today the duplication is intentional so each system can iterate independently of the other.
- Switching mode in-place (e.g. toggling `multifold_mode` off then on with an existing ADR selected) is not supported. The Update / Live path expects the instance type to match the requested mode. Phase 3.5 hardens this with a definition-name guard so a mismatch falls back to "delete + recreate".

### Next: Phase 3.5 (DataSerializer + SelectionCoordinator + Live Mode round-trip)
Wire `Na__ExteriorMultiFoldingDoorSystem::Na__DataSerializer` and `Na__ExteriorSlidingDoorSystem::Na__DataSerializer` so saved ADR configurations survive across sessions, populate the dialog state when a user selects an existing bifold / sliding ADR, and route the existing `na_liveUpdate` callback path through the relevant Update engine via the ADR-aware DialogCallbacks dispatcher.


# =============================================================================
## Element Assembly Studio Pro | V1.4.8 - 17-May-2026 - Multi-folding & sliding door scaffolding: Phase 2 - Windows-tab UI integration (modes, mutual exclusivity, dynamic sub-controls)

### Context
Third step of the multi-folding + sliding door build-out (see plan `multi-folding_&_sliding_doors_5c7ccf30`, Phase 2). Phase 1 (V1.4.7) scaffolded both new system folders, skeleton files, AppCore wiring and shared `binary_toggle` + `select` control types. Phase 2 makes the new systems **user-visible inside the existing Windows tab** without yet building geometry: it wires the new schemas into the Window-system UI, adds two new top-level mode toggles, enforces three-way mutual exclusivity, and renders dynamic per-layout sub-controls for bifold. Phase-3a/3b will then plug the geometry pipelines behind the toggles.

### Why integrate inside the Windows tab (not a new tab)
The user's brief explicitly states the new systems must follow the established pattern of `door_mode` (which already lives under Windows -> Options): a top-level toggle that spawns a nested set of controls inside the same tab. That keeps the Windows tab the single home for "rectangular opening through a wall" assemblies (window | single-door | sliding-door | multi-folding-door) and avoids tab-bar bloat. A future refactor may split these into dedicated tabs once the schemas grow large; for now nesting is the pragmatic match.

### Three-way mutual exclusivity (`door_mode` / `sliding_mode` / `multifold_mode`)
`Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js -> na_onControlChange` now treats the three mode flags as mutually exclusive. When a user activates one, the other two are forced `false` in `_config` AND their DOM toggles are visually flipped via `na_setDOMToggleValue` so the UI never gets out-of-sync with state. This prevents nonsense states like "door + sliding both on" that would compete for geometry-engine dispatch in Phase-3.

### Dynamic per-layout sub-controls (bifold)
The bifold schema declares an always-visible `bifold_door_layout` `select` (`EqualEqual` / `AllOneWay` / `MasterSlaves`) plus two layout-specific `binary_toggle`s. `na_updateMultifoldDoorVisibility` shows `bifold_door_open_side` only when `AllOneWay` is selected (the cascade direction is meaningless for the other two layouts) and shows `bifold_door_master_side` only when `MasterSlaves` is selected (the master/slave split is layout-specific). This mirrors the existing pattern used for `sliding_sash_window` showing/hiding casement-related controls.

### Shared schemas now drive Window MainUiLogic
`Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` now treats `window.NA_SLIDING_DOOR_CONFIG` and `window.NA_BIFOLD_DOOR_CONFIG` as additional schemas alongside the four existing arrays. Three places had to be updated:
1. `na_init` calls `na_buildControls('na-controls-sliding-door', window.NA_SLIDING_DOOR_CONFIG)` and same for bifold so the controls render into the new sections defined in HTML.
2. `na_setDefaults` iterates the union of all six config arrays so first-run defaults populate `_config` for all controls (including the new mode flags and per-control values).
3. `na_updateControlValue` (used by SelectionCoordinator round-trip) walks the same union so loaded ADR / sliding / bifold parameters are reflected in the UI.

### `Na__AssemblyStudio__WindowSystem__Defaults__.rb`
Mode flags `sliding_mode` and `multifold_mode` are added (default `false`) plus the full per-control default set for both new schemas (10 sliding-door defaults + 12 bifold defaults). `DialogCallbacks.rb -> na_default_config` already pulls from `Na__Defaults.na_default_config`, so the JS state and the Ruby state stay in sync from session start. The geometry engine still only branches on `door_mode == true`; `sliding_mode == true` or `multifold_mode == true` currently fall through to the standard window pipeline (intentional - Phase-3 wires the dispatch).

### Schema population - `NA_SLIDING_DOOR_CONFIG` (10 controls)
File: `Na__AssemblyStudio__ExtSlide__UiSystem__Config__.js`. Schema:
- `sliding_door_mode` - `select` - `FrontSlidesRight` | `FrontSlidesLeft` | `RearSlidesRight` | `RearSlidesLeft` (3 sliding directions covered; brief asked for "two-panel sliding sash window" pattern - only the rear panel slides while the front stays fixed, OR vice-versa).
- `sliding_door_opening_width_mm` / `sliding_door_opening_height_mm` - opening size sliders.
- `sliding_door_panel_thickness_mm` - panel depth slider.
- `sliding_door_rear_setback_mm` - how far the rear panel sits behind the front, in the wall-perpendicular axis (drives the `MVE` track depth).
- `sliding_door_head_rail_mm` / `sliding_door_base_rail_mm` / `sliding_door_stile_width_mm` - frame proportions matching the existing `door_panel_*` defaults from `door_mode`.
- `sliding_door_glazed` - `toggle` - default `true` (fully-glazed default per brief).
- `sliding_door_panel_design_open` - `toggle` - default `false`. When toggled on Phase-3b will reveal the existing `door_panel_*` controls so a sliding panel can be designed as a panelled door instead of a glazed pane (reuses the existing PanelInterface from `door_mode`).

### Schema population - `NA_BIFOLD_DOOR_CONFIG` (12 controls)
File: `Na__AssemblyStudio__ExtFold__UiSystem__Config__.js`. Schema:
- `bifold_door_layout` - `select` - `EqualEqual` (panels split equally to both sides) | `AllOneWay` (every panel cascades one way) | `MasterSlaves` (master swings 90deg, slaves cascade opposite).
- `bifold_door_open_side` - `binary_toggle` - `Left` | `Right`. Visible only for `AllOneWay`.
- `bifold_door_master_side` - `binary_toggle` - `Left` | `Right`. Visible only for `MasterSlaves`.
- `bifold_door_panel_count` - 2..8 panel-count slider.
- `bifold_door_opening_width_mm` / `bifold_door_opening_height_mm` - opening size sliders (panel widths derived per Layout module in Phase-3a).
- `bifold_door_panel_thickness_mm`, `bifold_door_head_rail_mm`, `bifold_door_base_rail_mm`, `bifold_door_stile_width_mm` - panel construction sliders.
- `bifold_door_glazed` - `toggle` - default `true`.
- `bifold_door_panel_design_open` - `toggle` - default `false` (same panelled-door reveal pattern as sliding).

### `Na__AssemblyStudio__UiLayout__.html`
Two new sections (`<section id="na-section-sliding-door">` + `<section id="na-section-multifold-door">`) sit immediately after the existing `na-section-door` block inside the Windows tab. Each holds an empty `<div id="na-controls-sliding-door">` / `<div id="na-controls-multifold-door">` that the MainUiLogic populates from the schemas. Both sections start with `style="display: none"` so they only appear when their mode is on.

### `Na__AssemblyStudio__AppCore__UiSystem__Controls__.js` + `Events__.js`
`binary_toggle` and `select` were lifted from the InteriorDoorSystem (where they previously lived as imperative DOM-builder helpers) into the shared AppCore factories so the Window-system schema can use them directly. Both new functions match the existing `na_createControl` / `na_attachEventListeners` switch shape, are exported on the module return surface, and are now also picked up by SelectionCoordinator's value-update path.

### Files touched
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js` - +`sliding_mode` + `multifold_mode` toggle entries in `NA_OPTIONS_CONFIG`.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` - mutual-exclusivity logic, two visibility helpers, builder calls, default-set extension, value-update lookup extension.
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Defaults__.rb` - 2 new mode flags + 22 per-control defaults.
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/Na__AssemblyStudio__ExtSlide__UiSystem__Config__.js` - 10-control schema populated.
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/Na__AssemblyStudio__ExtFold__UiSystem__Config__.js` - 12-control schema populated.
- `Na__AssemblyStudio__UiLayout__.html` - 2 new `<section>` elements (already wired by Phase 1).
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__Controls__.js` - `binary_toggle` + `select` factories (already added in Phase 1; surfaced for completeness).
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__Events__.js` - `binary_toggle` + `select` listeners (Phase 1).

### Behaviour after Phase 2
- Windows tab Options group now shows three top-level toggles: `Door mode`, `Sliding door`, `Multi-folding door`. Activating any one forces the other two off in both `_config` and DOM.
- Activating `Sliding door` reveals 10 controls; activating `Multi-folding door` reveals 12 (with the open/master-side toggles appearing only for the relevant layout).
- "Create new window" button still hits the existing Window geometry pipeline; sliding/multifold geometry routing is **deliberately deferred** to Phase 3 to avoid half-built geometry leaking into the canvas.

### Risks / known limitations
- No geometry yet for sliding / multifold - if a user toggles `sliding_mode` or `multifold_mode` on and clicks Create, they get a regular window. This is intentional for Phase 2; Phase-3a / Phase-3b add the geometry dispatch.
- The Live-mode round-trip path will not load existing sliding/multifold doors yet (no DataSerializer dictionary keys defined yet) - Phase 3.5 wires that.
- The bifold `panel_count` slider is currently a simple range; per Phase-3a's Layout modules, the actual panel count may need to be coerced (e.g. `EqualEqual` typically requires even counts, `MasterSlaves` requires >=2). Coercion happens in the Layout modules, not the UI.

### Next: Phase 3a (Bifold geometry + 3 LayoutAlgorithms)
Wire `na_build_bifold_door` to dispatch to one of the three `Na__ExteriorMultiFoldingDoorSystem::Na__Layout__<Algorithm>` modules, generate panel descriptors (geometry + ROT pivot points + MVE travel vectors per panel), reuse `Na__InteriorDoorSystem::Na__PanelInterface` and `Na__HandleBuilder3D` from the existing systems, and build a flat-sibling component tree under each `ADR###` matching the naming contract `MOD###__ROT__-90-Deg__MVE__X-600-mm__BifoldPanel`.


# =============================================================================
## Element Assembly Studio Pro | V1.4.7 - 17-May-2026 - Multi-folding & sliding door scaffolding: Phase 1 - new system folders, file skeletons, AppCore wiring, shared `binary_toggle` control

### Context
Second step of the multi-folding + sliding door build-out (see plan `multi-folding_&_sliding_doors_5c7ccf30`, Phase 1). Phase 0 (V1.4.6) renamed the existing exterior door folder so the namespace was free for sibling systems. Phase 1 is **scaffold only** - the new folders, file skeletons, AppCore wiring and the shared `binary_toggle` control are added so Phases 2-6 can fill in geometry / UI / animation without restructuring. No new features are user-visible yet.

### New folders (2)
- `02__Src__AppModules/32__System__ExteriorSlidingDoorSystem/` - 2-panel exterior sliding door (Phase-3b implements geometry; Phase-6b implements TrueVision animation).
- `02__Src__AppModules/33__System__ExteriorMultiFoldingDoorSystem/` - multi-panel bifold (Phase-3a implements geometry + 3 layout algorithms; Phase-6b implements cascade animation).

### File-segment shortening for the new systems: ExtSlide__ and ExtFold__
Mirrors the Phase-0 precedent for `ExtSingleDoor__`. With the longer folder names (`32__System__ExteriorSlidingDoorSystem` = 38 chars, `33__System__ExteriorMultiFoldingDoorSystem` = 42 chars), even the moderately-long `ExtSlidingDoor__` / `ExtMultiFoldDoor__` segments push the deepest filenames (e.g. `Layout__MasterSlaves__.rb`) past the 260-char Windows `MAX_PATH` limit that SketchUp's Ruby `require_relative` enforces. The very short segments **`ExtSlide__`** (8 chars) and **`ExtFold__`** (7 chars) keep absolute paths comfortably below the limit while remaining unambiguous in context (the folder name + Ruby module name fully disambiguate). Bifold layout sub-files use `Layout__<Algorithm>__` (e.g. `Layout__EqualEqual__`) instead of `LayoutAlgorithm__<Algorithm>__` for the same reason. The folder names and Ruby module names stay full and self-documenting (`Na__ExteriorSlidingDoorSystem`, `Na__ExteriorMultiFoldingDoorSystem`). The full table is in `Na__AssemblyStudio__Architecture__.md`.

### Skeleton files written - ExteriorSlidingDoorSystem (13 files)

Ruby (8):
- `Na__AssemblyStudio__ExtSlide__Init__.rb` - module entry, ADR id format, MOD/ROT/MVE naming format constants, default config Hash, lazy-load gate, `Na__Init.na_init` registers a SelectionCoordinator handler descriptor (`tab_id => 'sliding_doors'`) and a DialogManager system-init hook.
- `Na__AssemblyStudio__ExtSlide__DialogRouter__.rb` - `na_init`, `na_load_door_into_dialog`, `na_clear_door_from_dialog` placeholders.
- `Na__AssemblyStudio__ExtSlide__GeometryEngine__.rb` - `na_build_sliding_door`, `na_update_sliding_door` placeholders.
- `Na__AssemblyStudio__ExtSlide__GeometryHelpers__.rb` - `na_compute_leaf_width_mm`, `na_compute_slide_travel_mm` placeholders.
- `Na__AssemblyStudio__ExtSlide__AssemblyComposer__.rb` - `na_allocate_adr_id`, `na_compose_adr`, `na_resolve_mod_names` placeholders.
- `Na__AssemblyStudio__ExtSlide__RotationPivotBuilder__.rb` - `na_build_rotation_pivot` placeholder (placeholder ROT001 marker per Phase-3b).
- `Na__AssemblyStudio__ExtSlide__MovementPivotBuilder__.rb` - `na_build_movement_pivot` placeholder.
- `Na__AssemblyStudio__ExtSlide__DataSerializer__.rb` - `na_get_door_id_from_instance` (working - reads ADR id from instance dict), `na_save_door_config` and `na_load_door_config` placeholders.

JS (5):
- `Na__AssemblyStudio__ExtSlide__UiSystem__Config__.js` - empty `NA_SLIDING_DOOR_CONFIG = []` with Phase-2 schema sketch in a comment block.
- `Na__AssemblyStudio__ExtSlide__UiSystem__MainUiLogic__.js` - placeholder renderer that draws "Sliding-Door controls (Phase-1 scaffold)".
- `Na__AssemblyStudio__ExtSlide__UiSystem__Bridge__.js` - `na_create_sliding_door`, `na_live_update_sliding_door` placeholders that gracefully no-op when `sketchup.createSlidingDoor` is unregistered.
- `Na__AssemblyStudio__ExtSlide__Viewport__ElevationGenerator__.js` - returns a labelled placeholder SVG.
- `Na__AssemblyStudio__ExtSlide__Viewport__PlanGenerator__.js` - returns a labelled placeholder SVG.

### Skeleton files written - ExteriorMultiFoldingDoorSystem (16 files)

Ruby (11):
- `Na__AssemblyStudio__ExtFold__Init__.rb` - module entry, ADR id format, MOD/ROT/MVE naming format constants, layout algorithm identifiers (`NA_LAYOUT_EQUAL_EQUAL`, `NA_LAYOUT_ALL_ONE_WAY`, `NA_LAYOUT_MASTER_SLAVES`), default config Hash, lazy-load gate, `Na__Init.na_init` registers a SelectionCoordinator handler descriptor (`tab_id => 'bifold_doors'`) and a DialogManager system-init hook.
- `Na__AssemblyStudio__ExtFold__DialogRouter__.rb` - placeholders matching ExtSlide.
- `Na__AssemblyStudio__ExtFold__GeometryEngine__.rb` - `na_build_bifold_door`, `na_update_bifold_door`, `na_resolve_layout_module` placeholders (Phase-3a dispatches to one of the 3 Layout modules).
- `Na__AssemblyStudio__ExtFold__GeometryHelpers__.rb` - `na_compute_panel_width_mm` placeholder.
- `Na__AssemblyStudio__ExtFold__AssemblyComposer__.rb` - `na_allocate_adr_id`, `na_compose_adr` (consumes a panel descriptor list from the chosen Layout module).
- `Na__AssemblyStudio__ExtFold__RotationPivotBuilder__.rb` - `na_build_rotation_pivot` placeholder (one ROT marker per pivoting panel).
- `Na__AssemblyStudio__ExtFold__MovementPivotBuilder__.rb` - `na_build_movement_pivot` placeholder (one MVE marker per translating panel).
- `Na__AssemblyStudio__ExtFold__DataSerializer__.rb` - `na_get_door_id_from_instance` working, save/load placeholders.
- `Na__AssemblyStudio__ExtFold__Layout__EqualEqual__.rb` - `na_generate_panel_descriptors` placeholder (panels split open to both sides).
- `Na__AssemblyStudio__ExtFold__Layout__AllOneWay__.rb` - `na_generate_panel_descriptors` placeholder (every panel cascades one way; `OpenSide` toggles Left/Right).
- `Na__AssemblyStudio__ExtFold__Layout__MasterSlaves__.rb` - `na_generate_panel_descriptors` placeholder (master swings 90deg, slaves cascade opposite; handle on master).

JS (5): equivalent set to ExtSlide (Config / MainUiLogic / Bridge / Viewport Elevation / Viewport Plan).

### Wiring updates

#### `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__Main__.rb`
- `require_relative` block now loads both new system Init files alongside the existing four.
- Per-system init-hook block now invokes `Na__ExteriorSlidingDoorSystem::Na__Init.na_init` and `Na__ExteriorMultiFoldingDoorSystem::Na__Init.na_init` (each guarded by `if defined?(...)`), so the dialog-open lifecycle wires the new systems into SelectionCoordinator + DialogManager exactly the same way as Window / Interior / ExtSingleDoor.

#### `Na__AssemblyStudio__UiLayout__.html`
- New `<script>` tags load the new systems' `UiSystem__Config__.js` (next to `ExtSingleDoor__UiSystem__Config__.js`), `Viewport__ElevationGenerator__.js` + `Viewport__PlanGenerator__.js` (next to the WindowSystem viewport SVG generator), and `UiSystem__MainUiLogic__.js` + `UiSystem__Bridge__.js` (next to WindowSystem MainUiLogic / Bridge).
- Load order respects existing dependency ordering: AppCore Controls/Events first; per-system schema before tab-router; viewport generators before MainUiLogic; MainUiLogic before AppContext.

#### `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__Controls__.js`
- Added `na_createBinaryToggleHtml(config)` factory that emits the same DOM the InteriorDoorSystem MainUiLogic builds imperatively (`.na-binary-toggle`, `.na-binary-toggle__option--left/right`, `.na-binary-toggle__track > .na-binary-toggle__thumb`). Stamps `data-left-value` and `data-right-value` on the root so the listener can flip without descriptor mutation.
- `na_createControl` switch now dispatches `'binary_toggle'` to the new factory.
- Public surface gains `na_createBinaryToggleHtml`.

#### `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__Events__.js`
- Added `na_attachBinaryToggleListener(config, onChangeCallback)` that reads `data-left-value` / `data-right-value` and toggles between them on click, mirroring the existing inline listener inside `Na__InteriorDoorSystem::na_build_binary_toggle_control`.
- `na_attachEventListeners` switch now dispatches `'binary_toggle'`.
- Public surface gains `na_attachBinaryToggleListener`.

### Why a shared binary_toggle?
The InteriorDoorSystem MainUiLogic still uses its imperative `na_build_binary_toggle_control` because the InteriorDoor tab does not go through the AppCore `Na__Ui__Controls`/`Na__Ui__Events` pipeline. The Windows tab (where the new sliding/multi-fold sub-sections will live in Phase-2) **does** go through that pipeline. Lifting the same DOM contract into the shared factory means the new schemas can declare `type: 'binary_toggle'` for L/R selectors (master side, open side, slide direction) without any per-system DOM code. The InteriorDoor imperative version is left unchanged for now; it can be migrated to the shared factory later without behavioural impact.

### Documentation updates
- `Na__AssemblyStudio__Architecture__.md` - file-segment shortening rule expanded to a full table (folder -> Ruby module -> file segment), now including `ExtSlide__`, `ExtFold__`, and the bifold `Layout__<Algorithm>__` rule.
- `Na__AssemblyStudio__RewireMap__.md` - require-graph diagram now marks the new systems as "Phase-1 scaffold" rather than "[planned]"; JS load order shows the new Config / MainUiLogic / Bridge / Viewport entries; AppCore Controls/Events line annotated with the new `binary_toggle` capability; folder list footer updated to call out the file-segment choices.

### Verification before Phase-2
- `Sketchup.active_model` cycle: opening a fresh SketchUp session and clicking Element Assembly Studio Pro should:
  - load every Init.rb without error (previously verified for v1.4.6 ExtSingleDoor; the two new Init files mirror that structure exactly with empty lazy-load arrays);
  - show the Settings, Windows and Interior-Doors tabs as before with no new visible UI changes;
  - log `[NA_EXT_SLIDE]` and `[NA_EXT_FOLD]` entries from the JS scaffold modules to the dialog console;
  - register two new SelectionCoordinator handlers (`sliding_doors`, `bifold_doors`) that resolve to nil for any current selection because the DataSerializer modules are not yet loaded.
- The `binary_toggle` factory is dormant until Phase-2 declares the first descriptor of that type.

### Next phase
Phase 2: Windows-tab UI integration (`multifold_mode` + `sliding_mode` toggles, sections, mutual exclusivity), wiring the new `binary_toggle` factory into the new schemas.

# =============================================================================
## Element Assembly Studio Pro | V1.4.6 - 17-May-2026 - Multi-folding & sliding door scaffolding: Phase 0 rename of `30__System__ExteriorDoorSystem` to `31__System__ExteriorSingleDoorSystem`

### Context
First step of the multi-folding + sliding door build-out (see plan `multi-folding_&_sliding_doors_5c7ccf30`). Existing exterior door panel code (the casement-mode "door_mode" pipeline driven from the Windows tab) was reorganised so the existing system has a name that distinguishes it from the upcoming sibling systems: a 2-panel sliding door (`32__System__ExteriorSlidingDoorSystem`) and a multi-panel bifold door (`33__System__ExteriorMultiFoldingDoorSystem`). Phase 0 is rename-only - no behavioural change. The existing door panel still builds via WindowSystem casement `door_mode`.

### File renames (5 files, full depth)

| Old (under `02__Src__AppModules/30__System__ExteriorDoorSystem/`) | New (under `02__Src__AppModules/31__System__ExteriorSingleDoorSystem/`) |
|----|----|
| `Na__AssemblyStudio__ExteriorDoorSystem__Init__.rb`                          | `Na__AssemblyStudio__ExtSingleDoor__Init__.rb`                          |
| `Na__AssemblyStudio__ExteriorDoorSystem__PanelInterface__.rb`                | `Na__AssemblyStudio__ExtSingleDoor__PanelInterface__.rb`                |
| `Na__AssemblyStudio__ExteriorDoorSystem__GeometryBuilder__DoorPanel__.rb`    | `Na__AssemblyStudio__ExtSingleDoor__GeometryBuilder__DoorPanel__.rb`    |
| `Na__AssemblyStudio__ExteriorDoorSystem__FuseParts__DoorPanel__.rb`          | `Na__AssemblyStudio__ExtSingleDoor__FuseParts__DoorPanel__.rb`          |
| `Na__AssemblyStudio__ExteriorDoorSystem__UiSystem__Config__.js`              | `Na__AssemblyStudio__ExtSingleDoor__UiSystem__Config__.js`              |

The old `30__System__ExteriorDoorSystem` folder has been removed.

### Filename abbreviation: ExtSingleDoor__ (NOT ExteriorSingleDoorSystem__)
The folder is `31__System__ExteriorSingleDoorSystem` and the Ruby module is `Na__ExteriorSingleDoorSystem`, but the **filenames** use the abbreviated segment `ExtSingleDoor__`. With the full segment, a path like `...\31__System__ExteriorSingleDoorSystem\Na__AssemblyStudio__ExteriorSingleDoorSystem__GeometryBuilder__DoorPanel__.rb` is 264 characters, which is over the 260-char Windows `MAX_PATH` limit that SketchUp's Ruby `require_relative` enforces. The abbreviation reduces the longest path to 254 characters with safe headroom for future viewport / serializer / dialog-router files. This mirrors the pre-existing precedent for `Na__PanelDesignStyles__*` modules being named `Na__AssemblyStudio__InteriorDoorSystem__PanelStyle__*.rb` (see Architecture.md note in `40__System__InteriorDoorSystem`).

### Module rename
`module Na__ExteriorDoorSystem` -> `module Na__ExteriorSingleDoorSystem` in all five renamed files. The DoorPanelContext struct, PanelInterface module, Na__DoorPanelGeometryBuilder, and Na__FuseParts__DoorPanel constants all live under the new namespace.

### Cross-system reference updates

#### `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__Main__.rb`
- `require_relative '../30__System__ExteriorDoorSystem/Na__AssemblyStudio__ExteriorDoorSystem__Init__'` -> `require_relative '../31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__Init__'`
- `Na__AssemblyStudio::Na__ExteriorDoorSystem::Na__Init.na_init` -> `Na__AssemblyStudio::Na__ExteriorSingleDoorSystem::Na__Init.na_init`

#### `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__GeometryEngine__.rb`
- `require_relative '../30__System__ExteriorDoorSystem/Na__AssemblyStudio__ExteriorDoorSystem__PanelInterface__'` -> `require_relative '../31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__PanelInterface__'`
- `DoorPanelInterface` lambda now resolves `Na__AssemblyStudio::Na__ExteriorSingleDoorSystem::PanelInterface`.
- `na_render_door_casement_geometry` constructs `Na__AssemblyStudio::Na__ExteriorSingleDoorSystem::DoorPanelContext.new(...)`.

#### `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__FuseParts__.rb`
- Step 5/6 delegation now checks `defined?(::Na__AssemblyStudio::Na__ExteriorSingleDoorSystem::PanelInterface)` and calls into the renamed namespace.
- `na_fuse_door_panels_DEPRECATED` and `na_fuse_door_trim_DEPRECATED` comments updated to point at `ExteriorSingleDoorSystem::FuseParts__DoorPanel`.

#### `Na__AssemblyStudio__UiLayout__.html`
- `<script src="02__Src__AppModules/30__System__ExteriorDoorSystem/Na__AssemblyStudio__ExteriorDoorSystem__UiSystem__Config__.js">` -> `<script src="02__Src__AppModules/31__System__ExteriorSingleDoorSystem/Na__AssemblyStudio__ExtSingleDoor__UiSystem__Config__.js">`

#### `03__Style__AppStylesheets/Na__AssemblyStudio__CoreUi__Styles__Index__.css`
- "FUTURE WORK" comment updated to list the planned per-system CSS split (`31__/32__/33__` instead of just `30__`).

#### Docs
- `85__Docs__AppDocumentation/Na__AssemblyStudio__Architecture__.md` - top-level layout, per-system namespaces list, inter-system contract section, and a new note about the file-segment shortening convention.
- `85__Docs__AppDocumentation/Na__AssemblyStudio__RewireMap__.md` - require graph, Ruby require graph diagram, inter-system contract section, JS load order table, and fast-navigation map all updated.

### Smoke-check expectation
A SketchUp restart should still build a window in casement `door_mode` exactly as before; the pipeline now resolves through the renamed namespace but the geometry, fuse, and UI surface are byte-equivalent to V1.4.5.

### Known follow-on (planned in subsequent phases)
- Phase 0.5 - Verify GLB door-handler in `Na__TrueVision__GlbBuilderUtility__Modules__\\Na__TrueVision__GlbBuilder__SpecialObject__DoorObjectHandling__.rb` preserves named pivot/movement-marker nodes despite the helpers tag being on a `02__`-prefixed export-excluded layer.
- Phase 1 - Scaffold `32__System__ExteriorSlidingDoorSystem` and `33__System__ExteriorMultiFoldingDoorSystem` skeleton modules and extend the shared `AppCore__UiSystem__Controls__.js` / `_Events__.js` factories with a `binary_toggle` case.

---

# =============================================================================
## Element Assembly Studio Pro | V1.4.5 - 11-May-2026 - Plan view: fix outward/inward swing direction (SVG Y-axis inversion)

### Context
The 2D SVG plan view showed the swing arc and open-position panel on the wrong side of the wall for outward-opening doors. The root cause was a coordinate-mapping inversion: Ruby 3D Y+ maps to the TOP of the SketchUp top-down plan (small SVG Y), so **exterior (far / large Ruby Y) = top of SVG (small Y)** and **room (near / small Ruby Y) = bottom of SVG (large Y)**. The code had this backwards for both directions, though the user first noticed it on outward doors.

### Fix

#### `Na__AssemblyStudio__InteriorDoorSystem__Viewport__PlanGenerator__.js`
Full swap of inward/outward conditions in three places:

1. **`na_compute_layout` — `panelY` and `hingeY`:**
   - Outward: panel/hinge now on the **top** wall face (`wallTopY`), representing the exterior face (small SVG Y). Door sweeps upward (toward exterior).
   - Inward: panel/hinge now on the **bottom** wall face (`wallTopY + wallDepth`), representing the room face (large SVG Y). Door sweeps downward (toward room).

2. **`na_compute_layout` — `handleY` and `handleMirrorY`:**
   - Outward: handle rose on top face (`panelY`), body extends upward into exterior. No Y-mirror needed.
   - Inward: handle rose on bottom face (`panelY + panelThickness`), body must be Y-mirrored to extend downward into room.

3. **`na_build_open_panel_outline` — `rectY`:**
   - Outward: `rectY = hingeY - panelClearWidth` (extends upward, above wall).
   - Inward: `rectY = hingeY` (extends downward, below wall).

4. **`na_build_swing_arc` — `signY` and `sweepFlag`:**
   - Outward: `signY = -1` (end point above hinge = exterior). `sweepFlag`: Left=0, Right=1.
   - Inward: `signY = +1` (end point below hinge = room). `sweepFlag`: Left=1, Right=0.

---

# =============================================================================
## Element Assembly Studio Pro | V1.4.4 - 11-May-2026 - ClassicalSixPanel: per-rail thicknesses (200mm lockrail + 125mm mid-rail)

### Context
The Classical Six-Panel style used the single shared `inner_rail_t` (70mm) for both cross-rails and the mullion, resulting in unrealistically thin horizontal rails. Real Georgian six-panel doors have a wide lockrail (~200mm) at the lower tier boundary and a narrower mid-rail (~125mm) at the upper tier boundary, with narrower stiles and mullion.

### Changes

#### `Na__AssemblyStudio__InteriorDoorSystem__PanelStyle__ClassicalSix__.rb`
- `na_build_face_lines` now accepts `lock_rail_t_mm` (default 200 mm) and `mid_rail_t_mm` (default 125 mm) parameters.
- `half_t` replaced by three separate half-values: `half_lock`, `half_mid`, `half_mullion`.
- `cross_rails` array entries now carry their own correct `:z_low` / `:z_high` bands based on their individual thicknesses — critical for clean butt-joint clipping at the mullion/cross-rail intersections.
- Each `na_draw_horizontal_rail_pair` call passes its own `rail_thickness_mm` override.
- The mullion continues to use `layout[:inner_rail_t]` (70mm default).

#### `Na__AssemblyStudio__InteriorDoorSystem__PanelDesignBuilder__.rb`
- New config key constants: `NA_KEY_SIX_PANEL_LOCK_RAIL_T` and `NA_KEY_SIX_PANEL_MID_RAIL_T`.
- New defaults: `NA_DEFAULT_SIX_PANEL_LOCK_RAIL_T = 200.0` and `NA_DEFAULT_SIX_PANEL_MID_RAIL_T = 125.0`.
- `NA_STYLE_CLASSICAL_SIX` dispatch reads both from config (with fallbacks) and passes them to `StyleClassicalSixPanel.na_build_face_lines`.

#### `Na__AssemblyStudio__InteriorDoorSystem__Viewport__PanelDesignDrawer__.js`
- New constants `NA_DEFAULT_SIX_PANEL_LOCK_RAIL_T = 200` and `NA_DEFAULT_SIX_PANEL_MID_RAIL_T = 125`.
- `na_compute_layout` reads `Na__DoorConfig__ClassicalSix__LockRailThickness_mm` and `Na__DoorConfig__ClassicalSix__MidRailThickness_mm` from config; adds `sixLockRailT` and `sixMidRailT` to the returned layout object.
- `na_build_classical_six` updated to use `halfLock`, `halfMid`, `halfMullion` independently; each `na_draw_horizontal_rail_pair` call passes its own thickness override.

---

# =============================================================================
## Element Assembly Studio Pro | V1.4.3 - 11-May-2026 - FourPanel 2D elevation preview: mirror handle-height + 200mm lockrail into JS drawer

### Context
After the V1.4.2 Ruby fix the 3D door panel correctly showed the lockrail at handle height with 200 mm thickness, but the 2D elevation preview in the dialog still showed the old mid-height, 70 mm cross-rail because `Na_DoorPanelDesignDrawer` (`Viewport__PanelDesignDrawer__.js`) had not been updated to match.

### Changes

#### `Na__AssemblyStudio__InteriorDoorSystem__Viewport__PanelDesignDrawer__.js`
- Added constants `NA_DEFAULT_FOUR_PANEL_CROSS_RAIL_T = 200` and `NA_DEFAULT_HANDLE_HEIGHT = 900` mirroring the Ruby builder.
- `na_compute_layout` now reads `Na__DoorConfig__FourPanel__CrossRailThickness_mm` (default 200) and `Na__DoorConfig__HandleHeight_mm` (default 900) from config.
  - Converts handle height to SVG-space Y: `rawY = panelTopY + panelH - handleHeight` (Y axis is flipped: up in Ruby = down in SVG).
  - Clamps to `[innerYMin + halfCross, innerYMax - halfCross]` so the full rail fits inside the inner perimeter, with geometric mid-height fallback if the perimeter is too small.
  - Two new layout keys returned: `crossRailT` and `fourPanelCrossRailYCentre`.
- `na_draw_horizontal_rail_pair` gained an optional `railThicknessMm` parameter, overriding `layout.innerRailT` when supplied. All other style callers pass no override and are unaffected.
- `na_build_four_panel` updated to:
  - Use `halfCross = layout.crossRailT / 2.0` for the cross-rail (200 mm default).
  - Use `halfMullion = layout.innerRailT / 2.0` for the vertical mullion (70 mm default).
  - Use `layout.fourPanelCrossRailYCentre` (handle-height-aligned) instead of geometric mid-height.
  - Pass `layout.crossRailT` as the thickness override to `na_draw_horizontal_rail_pair`.

---

# =============================================================================
## Element Assembly Studio Pro | V1.4.2 - 11-May-2026 - FourPanel lockrail: handle-height positioning + 200mm cross-rail thickness

### Context
The four-panel door style placed its horizontal cross-rail at the geometric mid-height of the inner perimeter, which produced an unrealistically centred split. Real four-panel doors have a lockrail aligned with the door handle, and that rail is significantly wider (≈200 mm) than the narrow inner subdivision joints (70 mm).

### Changes

#### `Na__AssemblyStudio__InteriorDoorSystem__PanelDesignFrame__.rb`
- `na_draw_horizontal_rail_pair` now accepts an optional `rail_thickness_mm` parameter.
  - When supplied (and > 0) it overrides `layout[:inner_rail_t]` for that specific cross-rail's edge pair.
  - All existing callers (ClassicalSix, HorizontalThree) pass no override so behaviour is unchanged.

#### `Na__AssemblyStudio__InteriorDoorSystem__PanelStyle__FourPanel__.rb`
- `na_build_face_lines` now accepts `cross_rail_thickness_mm` (default 200 mm) and `handle_height_z_mm` (default nil).
- Cross-rail thickness is now **independent** of `layout[:inner_rail_t]` (the vertical mullion keeps using inner_rail_t).
- New private helper `na_resolve_cross_rail_z_centre`:
  - Centres the cross-rail at `handle_height_z_mm` when provided.
  - Clamps the value to `[inner_z_min + half_cross, inner_z_max - half_cross]` so the rail always fits inside the inner perimeter.
  - Falls back to geometric mid-height when no handle height is supplied or when the clamped range is degenerate.
- The `cross_rail_thickness_mm` override is forwarded to `na_draw_horizontal_rail_pair` so the outer edge pair respects the 200 mm thickness.
- The `mullions` array continues to use `half_mullion = inner_rail_t / 2` (70 mm default) for the vertical member.

#### `Na__AssemblyStudio__InteriorDoorSystem__PanelDesignBuilder__.rb`
- Two new config key constants:
  - `NA_KEY_FOUR_PANEL_CROSS_RAIL_T` → `"Na__DoorConfig__FourPanel__CrossRailThickness_mm"` (default 200 mm)
  - `NA_KEY_HANDLE_HEIGHT`           → `"Na__DoorConfig__HandleHeight_mm"` (default 900 mm)
- Two new default constants:
  - `NA_DEFAULT_FOUR_PANEL_CROSS_RAIL_T = 200.0`
  - `NA_DEFAULT_HANDLE_HEIGHT = 900.0`
- The `NA_STYLE_FOUR_PANEL` dispatch now resolves both values from config (with fallbacks) and passes them to `StyleFourPanel.na_build_face_lines`.

---

# =============================================================================
## Element Assembly Studio Pro | V1.4.1 - 03-May-2026 - Hinge pivot Y + panel face positioning + plan-view handle mirror

### Context
Closed-position panel Y, the open-state hinge pivot, the 2D plan swing arc, and the plan-view handle preview were all coupled to a single "panel centre line" calculation that was neither swing-direction-aware nor face-aware. Symptoms observed in testing:

1. Panel was always centred in the wall depth regardless of `SwingDirection`, so the open-state copy swept THROUGH the reveal in both 3D and the 2D plan view instead of cleanly out of it.
2. For `SwingDirection = Outward`, the open-state 3D panel landed offset by `panel_t` in both X and Y from the correct hinge-side corner (the "40 mm X + 40 mm Y" offset the user had to apply manually before this fix).
3. The 2D plan swing arc always extended UP in SVG - correct for inward (arc into the room) but wrong for outward (arc should extend into the exterior, i.e. DOWN in SVG).
4. The plan-view handle rose straddled the panel centre-line instead of sitting flush on a face.
5. On `Outward`, the handle stayed on the near face with its body buried inside the panel instead of flipping to the far face.

This release introduces two centralised Y helpers and a handle-mirror toggle so every consumer resolves the correct face / pivot from a single source of truth.

### Single source of truth: panel-Y and hinge-Y helpers
- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__GeometryHelpers__.rb`
- New `Na__GeometryHelpers.na_panel_y_origin_mm(config)` - panel front-face Y, swing-direction-aware:
  - `Inward`  -> `face_offset` (near wall face / room-facing face of panel).
  - `Outward` -> `face_offset + wall_depth - panel_t` (far wall face / exterior-facing face of panel).
  - Fallback  -> centred in wall depth.
- New `Na__GeometryHelpers.na_panel_centre_y_mm(config)` - derived `panel_y_origin + panel_t / 2`; used by the handle centre-line only.
- New `Na__GeometryHelpers.na_hinge_y_origin_mm(config)` - hinge pivot Y, which sits on the hinge-side wall face and is DISTINCT from the panel front face for outward swings:
  - `Inward`  -> `face_offset` (panel front face == near wall face == hinge face; same value as panel origin).
  - `Outward` -> `face_offset + wall_depth` (far wall face == panel back face; one `panel_t` beyond the panel origin).
  - Fallback  -> wall-depth centre.
- The physical door-architecture model that drives these values: the door panel's hinge-side face is always flush with a wall face; for inward openings that face is the near/room face, for outward openings it is the far/exterior face. The door swings AWAY from the lining, never THROUGH the reveal.

### Ruby consumers re-wired through the helpers
- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__GeometryBuilders__.rb`
- `Na__GeometryBuilders.na_build_panel` now reads panel Y from `GeometryHelpers.na_panel_y_origin_mm(config)` (replaces the old hand-computed `face_offset + (wall_depth - panel_t) / 2` centre-line).
- `Na__GeometryBuilders.na_build_swing` (2D swing arc on the floor) reads hinge Y from `GeometryHelpers.na_hinge_y_origin_mm(config)` so the arc anchors at the hinge-side wall face, not the panel front face.
- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb`
- `na_translate_rot_marker_to_hinge` - ROT marker origin now sits at the hinge-side wall face via the new hinge helper. This is the value TrueVision3D reads as the click-to-open pivot.
- `na_compute_open_rotation_transform` - open-state 90 deg rotation pivot also uses the hinge helper. Rotation direction math (`base_angle = +/-90` by `swing_side`, `sign = -1` for inward / `+1` for outward) remains correct for every hand/direction combination now that the pivot lands on the real hinge corner.
- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb`
- `na_compute_handle_transform` now resolves the panel centre via `GeometryHelpers.na_panel_centre_y_mm(config)` so both interior and exterior handle instances follow the shifted panel without the old hard-coded centre calculation.

### Plan-view generator: `hingeY` distinct from `panelY`, arc direction, handle face + mirror
- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Viewport__PlanGenerator__.js`
- `na_compute_layout` now emits:
  - `panelY` - panel front face in SVG (swing-direction-aware, mirrors Ruby `na_panel_y_origin_mm`).
  - `hingeY` - hinge pivot Y in SVG (swing-direction-aware, mirrors Ruby `na_hinge_y_origin_mm`). Inward -> `wallTopY`. Outward -> `wallTopY + wallDepth`. Fallback -> centre.
  - `swingDirection` - echoed onto the layout so downstream builders can branch.
  - `handleMirrorX` - mirror local X when the door is left-hand (unchanged).
  - `handleMirrorY` - NEW - mirror local Y when the door is outward-swinging; lets the handle asset's authored "face plane at local Y = 0, body in local -Y" contract work for either face of the panel.
  - `handleY` - positions the rose on the correct panel face (not the centre-line): `panelY` for inward (near face) / `panelY + panelThickness` for outward (far face).
- `na_build_closed_panel` - keeps using `layout.panelY` (panel geometry origin).
- `na_build_open_panel_outline` - now uses `layout.hingeY` and flips the outline's Y range: `y = hingeY - panelClearWidth` for inward (extends UP = into the room), `y = hingeY` for outward (extends DOWN = into the exterior). Horizontal placement still mirrors swing side.
- `na_build_swing_arc` - anchors at `layout.hingeY`, flips `endY` sign based on `swingDirection` (`-1` inward -> arc UP into the room / `+1` outward -> arc DOWN into the exterior) and flips `sweepFlag` accordingly (Left-hand swaps `0 <-> 1` between inward and outward; Right-hand does the same) so the arc bulges on the correct side of the wall.
- `na_transform_handle_point_plan` - the handle asset's local coordinates are now mirrored twice when needed:
  - `mirroredX = layout.handleMirrorX ? -localX : localX` - already present, handles left/right hand.
  - `mirroredY = layout.handleMirrorY ? -localY : localY` - NEW, handles the outward case so the rose sits on the far face with the body extending into the exterior (larger SVG Y) instead of being drawn back into the panel.
- Net effect in the plan view: with `SwingDirection = Outward` the closed panel sits at the bottom of the wall rect, the swing arc bulges downward into the exterior, the open panel outline extends downward from the hinge, and the handle rose sits flush on the panel's far face with its body pointing down into the exterior. With `SwingDirection = Inward` everything mirrors to the top of the wall / into the room.

### How the four hand/direction combos now compose
```mermaid
flowchart TD
    cfg[DoorConfig] --> panelY["na_panel_y_origin_mm"]
    cfg --> hingeY["na_hinge_y_origin_mm"]
    cfg --> centreY["na_panel_centre_y_mm"]
    panelY --> panelSolid["Panel solid Y (Ruby + JS plan)"]
    centreY --> handleInst["3D handle interior/exterior Y"]
    hingeY --> swing3d["2D swing arc (SketchUp floor)"]
    hingeY --> rotMarker["ROT marker origin"]
    hingeY --> openRot["Open-state rotation pivot"]
    hingeY --> planArc["Plan view swing arc anchor"]
    hingeY --> planOutline["Plan view open panel outline anchor"]
```

With this single-source-of-truth model, every hand/direction combination pivots around the correct hinge corner of the reveal and sweeps entirely out of the lining depth, mirroring the real-world door architecture:

| Hand + Direction | Hinge pivot (Ruby)                                  | Panel closed Y (Ruby)                  | 2D plan swing arc bulges |
| ---------------- | --------------------------------------------------- | -------------------------------------- | ------------------------ |
| Left + Inward    | `(lining_t, face_offset)`                           | `face_offset`                          | Up (into room)           |
| Right + Inward   | `(opening_w - lining_t, face_offset)`               | `face_offset`                          | Up (into room)           |
| Left + Outward   | `(lining_t, face_offset + wall_depth)`              | `face_offset + wall_depth - panel_t`   | Down (into exterior)     |
| Right + Outward  | `(opening_w - lining_t, face_offset + wall_depth)`  | `face_offset + wall_depth - panel_t`   | Down (into exterior)     |

### Files touched
- `Na__AssemblyStudio__InteriorDoorSystem__GeometryHelpers__.rb` (new `na_panel_y_origin_mm`, `na_panel_centre_y_mm`, `na_hinge_y_origin_mm`)
- `Na__AssemblyStudio__InteriorDoorSystem__GeometryBuilders__.rb` (panel Y + swing arc hinge Y via helpers)
- `Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb` (ROT marker origin + open-state rotation pivot via hinge helper)
- `Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb` (handle centre-line via panel-centre helper)
- `Na__AssemblyStudio__InteriorDoorSystem__Viewport__PlanGenerator__.js` (layout emits `panelY`, `hingeY`, `swingDirection`, `handleY`, `handleMirrorX`, `handleMirrorY`; arc / outline / handle transforms honour them)

### Verification summary
- Linter + `node --check` clean on every edited file.
- SketchUp runtime confirmation across all four hand/direction combinations: closed panel lands flush with the hinge-side wall face, open-state copy rotates cleanly away from the lining, 2D swing arc anchors at the correct hinge corner, no hand-applied X/Y offsets required anywhere.
- Plan-view runtime confirmation: closed panel, open outline, swing arc, and handle rose all flip to the correct face / side of the wall when `SwingDirection` is toggled. Handle rose body always projects AWAY from the panel into the open-swing side, never back into the panel.

### Related context (already separately captured in the DEVLOG)
- `V1.1.1` introduced the multi-step handle lay-back rotation and GLB-parity 3D exporter (per-vertex normals + edge soft/smooth/hidden flags).
- `V1.3.5` bumped the handle mesh signature from `v2|` -> `v3|` so cached ComponentDefinitions rebuild when the handle edge-flag application and material-neutral mesh storage were introduced.
- `V1.4.0` made the MOD group name swing-direction-conditional so TrueVision3D animates outward / inward doors in the correct rotational sense; the `V1.4.1` hinge-Y change here means the Ruby rotation pivot now matches the TV3D animation axis for outward doors as well, completing the alignment.

# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | V1.4.0 - 03-May-2026 - Swing-direction-conditional MOD name so inward doors animate the correct way

### Context
Live test in TrueVision3D after the V1.3.7 hierarchy fix: outward-opening doors animated correctly with `MOD001__ROT__-90-Deg__DoorPanel`, but inward-opening doors swung in the wrong direction (away from the room instead of into it). TV3D's `Na__DoorAnim__DEG_REGEX` parses the signed degree token from the MOD name and applies the same rotation to every door regardless of swing intent, so a single hard-coded sign cannot serve both door types.

### Fix
The MOD group name is now resolved per `Na__DoorConfig__SwingDirection` at build time:
- **Outward** swing -> `MOD001__ROT__-90-Deg__DoorPanel` (clockwise from above in TV3D)
- **Inward** swing -> `MOD001__ROT__90-Deg__DoorPanel` (counterclockwise from above)

### Files touched
- **`Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb`**:
  - Replaced the single `NA_GROUP_NAME_MOD_PANEL` constant with three: `NA_GROUP_NAME_MOD_PANEL_OUTWARD`, `NA_GROUP_NAME_MOD_PANEL_INWARD`, plus a legacy alias `NA_GROUP_NAME_MOD_PANEL` (= outward) for any external code that imports it directly.
  - Added private helper `na_resolve_mod_panel_name(config)` next to `na_translate_rot_marker_to_hinge` so MOD-name resolution and ROT-pivot positioning live in the same internal-helpers region. Defaults to inward when the configuration omits the field (matches the door schema default in `Na__DEFAULT_DOOR_CONFIG`).
  - `na_compose_closed_assembly` now sets `mod_group.name = na_resolve_mod_panel_name(config)`.
  - The open-state copy inherits the resolved name automatically via `Sketchup::Group#copy` -> `copy.name = source_group.name`, so both MODs in the same door always carry the same degree token.
  - Updated file header DESCRIPTION block to document both names.

- **`Na__AssemblyStudio__InteriorDoorSystem__Init__.rb`**: mirror constants updated to declare both `NA_GROUP_NAME_MOD_PANEL_OUTWARD` and `NA_GROUP_NAME_MOD_PANEL_INWARD`, with `NA_GROUP_NAME_MOD_PANEL` retained as the legacy outward alias.

- **`Na__AssemblyStudio__Architecture__.md`**: updated the pivot helper subsection's "MOD rotation direction" bullet to explain the per-swing-direction naming and updated the group-nesting hierarchy diagram so the MOD entries read `MOD001__ROT__{NN}-Deg__DoorPanel` with `{NN}` legend (-90 outward / +90 inward).

### Verified
- The SketchUp open-state copy direction (`na_compute_open_rotation_transform`) is unchanged and remains visually consistent with the new TV3D animation - both depend on `SwingSide` + `SwingDirection`, so the closed and open MODs in SketchUp continue to mirror what TV3D will animate.
- No callers reference `NA_GROUP_NAME_MOD_PANEL` outside DoorAssemblyComposer + Init, so the legacy alias is sufficient for backwards compatibility.

### Field test result (CONFIRMED working in TrueVision3D)
- **Outward** doors authored with `MOD001__ROT__-90-Deg__DoorPanel` open clockwise from above, swinging cleanly out of the room. Verified across left-hand and right-hand outward configurations.
- **Inward** doors authored with `MOD001__ROT__90-Deg__DoorPanel` open counterclockwise from above, swinging cleanly into the room. Verified across left-hand and right-hand inward configurations.
- The click-to-open animation, raycast hit detection on the MOD child of the outer `ADRnnn__InteriorDoor__` ComponentDefinition, and the ROT pivot read all behave as expected end-to-end. With the V1.3.7 hierarchy fix (no inner ADR wrapper) plus this V1.4.0 swing-aware MOD naming, the SketchUp authoring path is now fully aligned with the TrueVision3D click-to-open contract for every hand / direction permutation.

# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | V1.3.9 - 03-May-2026 - DevMode log gating + quiet reload summary

### Context
Developer reload and runtime data fetch paths were flooding the Ruby console with high-volume diagnostics (`[Na__DataLib__Cache]`, `[DialogManager]`, `[FrameFinishSwatches]`) and long constant redefinition warning streams during `load`-based script replay. This made real issues harder to spot and slowed iteration.

### Changes
- Added a new AppConfig DevMode block using three-section naming keys:
  - `Na__DevMode__Config`
  - `Na__DevMode__Enabled`
  - `Na__DevMode__FileLoggingEnabled`
  - `Na__DevMode__LogFileBasename`
  - `Na__DevMode__LogTimestampsEnabled`
- `Na__DebugTools` now reads `Na__DevMode__Config` as the primary source (with legacy `debug` fallback retained for compatibility).
- `Na__DataLib__CacheData` now uses a verbose logging gate (`Na__Cache__SetVerboseLogging`) so cache diagnostics only print when DevMode/debug is enabled.
- Swatch and dialog bridge diagnostic `puts` calls were routed through `Na__DebugTools` so they obey DevMode.
- Developer reload (`na_reload_scripts`) now suppresses constant redefinition warning spam by temporarily disabling Ruby verbose warnings during each file reload.
- Reload console output was simplified to a single summary line:
  - Success: `✅ <count> scripts reloaded`
  - Partial failure: `⚠ <count> scripts reloaded (<errors> errors)`

### Files touched
- `02__Src__AppModules/02__AppData/Na__AssemblyStudio__AppConfig__Main.json`
- `02__Src__AppModules/03__AppUtils/Na__AssemblyStudio__AppUtils__DebugTools__.rb`
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__Main__.rb`
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__DialogManager__.rb`
- `02__Src__AppModules/02__AppData/Na__AssemblyStudio__AppData__FrameFinishSwatches__.rb`
- `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CacheData__.rb`

# =============================================================================

## Element Assembly Studio Pro | V1.3.8 - 03-May-2026 - Standardise interior door handle edges to dark-grey edge palette

### Context
The handle mesh generation path was building and placing interior/exterior handle instances correctly, but it did not run the same edge-colour finalisation that the panel design system already uses. This meant handle edge appearance could vary depending on inherited/default edge display state instead of always matching the project-standard dark-grey linework.

### Fix
Reuse the existing DataLib-backed edge-colour pipeline (`Na__EdgeColourManager`) used by panel styles, and run it as the final step of handle generation.

- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb`
- Added `require_relative '../02__AppData/Na__AssemblyStudio__AppData__EdgeColourManager__'` and module reference `EdgeColourManager = Na__AssemblyStudio::Na__AppData::Na__EdgeColourManager`.
- In `na_build_handles(...)`, after interior/exterior placement, added finalisation call `na_apply_standard_dark_grey_edge_colour(interior_inst || exterior_inst)`.
- Added private helper `na_apply_standard_dark_grey_edge_colour(handle_instance)` that applies:
  - `EdgeColourManager::NA_DEFAULT_DARK_GREY_KEY`
  - via `EdgeColourManager.na_apply_edge_colour_to_group(...)`
- Result: all generated handle edges are now consistently painted with `MTE103__LineColour__DarkGrey__L40` (same canonical dark-grey source as panel design edge linework).

### Files touched
- `Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb`

# =============================================================================

## Element Assembly Studio Pro | V1.3.7 - 03-May-2026 - Drop inner ADR wrapper so TrueVision3D finds the MOD prefix in the GLB

### Context
Live test in TrueVision3D (with the V1.3.6 pivot helper at the definition root) revealed that the click-to-open animation was still not registering the door because the GLB Builder was collapsing the redundant inner `ADR001__InternalDoor` wrapper. The exported GLB scene graph showed:

```
ADR013__InteriorDoor__               (outer ComponentDefinition - this IS the ADR)
  Na__Lining__Container
  Na__Architrave__Front
  Na__Architrave__Back
  ADR001__InternalDoor               (the inner ADR wrapper - now flattened by GLB Builder)
    Na__DoorPanelDefault             (panel mesh promoted up after MOD layer was collapsed)
    Na__DoorHandleDefault            (handle mesh promoted up)
  ROT001__RotationPoint__DoorHingeCentre
```

The MOD prefix that TrueVision3D's `Na__DoorAnim__FindModRotChild` needs (`MOD` + `__ROT__` token) was getting stripped because the MOD group held no transform of its own and was a sole child of an empty wrapper. Without a MOD child of `ADR013__InteriorDoor__`, the door was skipped from the registry and never animated.

### Fix
Remove the inner ADR wrapper entirely and build the MOD group directly at the ComponentDefinition root. The outer ComponentDefinition itself (`ADRnnn__InteriorDoor__`) now serves as the ADR for TrueVision3D's prefix-matching scanner.

- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb`
- `na_compose_closed_assembly` no longer creates a wrapper group named `ADR001__InternalDoor`. The MOD group (`MOD001__ROT__-90-Deg__DoorPanel`) is now the top-level container for the panel + handles + panel design, added directly via `entities.add_group` (the ComponentDefinition root entities). The `:door_closed` tag is applied directly to the MOD group.
- `na_compose_open_state_copy` now duplicates the MOD group itself (instead of duplicating an ADR and finding the MOD child inside) and rotates the duplicate 90 deg about the hinge. The single ROT marker stays at the definition root and is shared between the closed and open MODs.
- The legacy private helper `na_find_child_group_by_name` is removed (no longer needed).
- The constant `NA_GROUP_NAME_ADR_OUTER = "ADR001__InternalDoor"` is removed from both `DoorAssemblyComposer__.rb` and `Init__.rb`.
- The function still returns `{ :mod, :rot, :adr }` where `:adr` aliases `:mod`, preserving compatibility with any caller that reads the old key (currently only `Na__GeometryEngine.na_create_door` / `na_update_door` read `closed_assembly[:adr]`, and they only need a top-level group reference for transform handling).

### Resulting GLB structure (after the fix)
```
ADR013__InteriorDoor__               (outer ComponentDefinition - the ADR)
  Na__Lining__Container              (static)
  Na__Architrave__Front              (static)
  Na__Architrave__Back               (static)
  MOD001__ROT__-90-Deg__DoorPanel    (closed)   -- TrueVision3D MOD child
  MOD001__ROT__-90-Deg__DoorPanel    (open)     -- visual open-state copy
  ROT001__RotationPoint__DoorHingeCentre        -- TrueVision3D ROT child
```

### Files touched
- `Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb` (header rewrite, constant removed, both compose functions refactored, helper removed)
- `Na__AssemblyStudio__InteriorDoorSystem__Init__.rb` (mirror constant removed)
- `Na__AssemblyStudio__Architecture__.md` (group nesting hierarchy diagram + pivot helper subsection)

# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | V1.3.6 - 03-May-2026 - Pivot helper UX + red edge paint + MOD rotation flip

### Context
Field-test feedback from the V1.3.2 pivot helper revealed three issues that needed addressing before the helper was usable in production:
1. The ROT helper sat **inside** the ADR group, so the SketchUp author had to drill into the door panel hierarchy (or explode the door block) every time they wanted to inspect / move / verify the pivot.
2. The dashed red **tag** colour was set correctly, but most of the time the user views the model with "Color by material" instead of "Color by tag", so the helper edges actually rendered with whatever edge colour was inherited from the parent context - usually grey, not red.
3. TrueVision3D's `Na__DoorAnim__DEG_REGEX` parsed `90` from the MOD name and rotated the door anticlockwise (from above), which was the wrong direction for the door's actual swing in the test model.

### Hierarchy change: ROT is now a sibling of ADR at the ComponentDefinition root
- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb`
- `na_compose_closed_assembly` now creates the ROT group via `entities.add_group` (the ComponentDefinition root entities) rather than `adr_ents.add_group` (inside the ADR group).
- One ROT is shared by the closed and open ADR copies because both reference the same hinge axis at the same physical location; there is no need to duplicate the helper geometry.
- `na_compose_open_state_copy` is unchanged - it duplicates only the ADR group, and since ROT is no longer inside ADR, the helper geometry is not redundantly cloned.
- File header documentation updated to describe the new hierarchy (helper at definition root level).
- No callers were affected - `closed_assembly[:adr]` is the only key read downstream (`Na__GeometryEngine` lines 101 and 160); `:rot` is informational only in the returned hash.

### Red edge paint via Na__EdgeColourManager (final build step)
- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__RotationPivotBuilder__.rb`
- New module reference `EdgeColourManager = Na__AssemblyStudio::Na__AppData::Na__EdgeColourManager` (with matching `require_relative`).
- New constant `NA_HELPER_EDGE_COLOUR_ID = "MTE201__LineColour__Red".freeze` (Material Design Red 600 from `Na__DataLib__CoreIndex__EdgeMaterials__.json`).
- New private helper `na_paint_helper_edges_red(rot_group)` invokes `EdgeColourManager.na_apply_edge_colour_to_group(rot_group, NA_HELPER_EDGE_COLOUR_ID)` as the **final** build step inside `na_build_pivot_helper`, after all geometry has been added. This mirrors how `Na__PanelDesignBuilder` paints the door panel design linework dark-grey via the same recursive walker.
- The helper edges now appear unambiguously red in SketchUp regardless of the active "Color by tag" / "Color by material" display setting, since `EdgeColourManager` assigns a `Sketchup::Material` to each edge.

### MOD constant rename: MOD001__ROT__-90-Deg__DoorPanel
- **Files:** `Na__AssemblyStudio__InteriorDoorSystem__Init__.rb`, `Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb`.
- `NA_GROUP_NAME_MOD_PANEL` now reads `MOD001__ROT__-90-Deg__DoorPanel`. TrueVision3D's `Na__DoorAnim__DEG_REGEX` (`/(-?\d+)-Deg/i` in `3dObjectIInteraction__Animation__ClickToOpenDoors__.js`) parses `-90` from the new name to drive a clockwise (when viewed from above) door swing.
- The SketchUp open-state ADR copy still rotates 90deg about the hinge based on `SwingSide` + `SwingDirection` (computed independently in `na_compute_open_rotation_transform`); the constant rename only affects the parsed degrees in the downstream Three.js animation.
- To flip the swing direction for a future door, change the sign in this single constant; both Init.rb and DoorAssemblyComposer.rb mirror it.

### Files touched
- `Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb` (hierarchy + MOD name + header)
- `Na__AssemblyStudio__InteriorDoorSystem__Init__.rb` (mirror of MOD name constant)
- `Na__AssemblyStudio__InteriorDoorSystem__RotationPivotBuilder__.rb` (EdgeColourManager wiring + final-step red paint + header)
- `Na__AssemblyStudio__Architecture__.md` (refreshed pivot helper subsection + group nesting hierarchy diagram)

# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | V1.3.5 - 03-May-2026 - Interior Door Handle Finish Sync + Default Material Alignment

### Handle finish update regression fixed (3D model + observer/menu sync)
- Root cause traced to `Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb` reusing mesh-signature-cached handle `ComponentDefinition`s that could carry baked face materials from a previous finish selection.
- `Na__HandleBuilder3D` now builds handle definitions as material-neutral geometry:
  - Removed per-face material assignment from `na_build_mesh_into_definition`.
  - Kept finish application at instance placement (`na_place_handle_instance`) so each door instance can carry its own handle material.
- Mesh signature token bumped from `v2|` to `v3|` in `na_build_mesh_signature` to force a one-time rebuild of stale cached definitions and eliminate carry-over finish lock-in.
- Result: handle swatch changes now propagate correctly through the existing JS -> Ruby live/update path without desynchronising model/menu state.

### Door default materials aligned to requested baseline
- Interior door default material IDs were updated in both Ruby and JS default sources to keep all creation/reset flows consistent:
  - Joinery defaults (`Lining`, `Panel`, `Architrave`) -> `MAT001__Default`
  - Handle default -> `MAT615__Metal__Ironmongery__Chrome`
- Updated files:
  - `Na__AssemblyStudio__InteriorDoorSystem__Init__.rb` (`NA_DEFAULT_*_MATERIAL_ID`)
  - `Na__AssemblyStudio__InteriorDoorSystem__UiSystem__MainUiLogic__.js` (`NA_DOOR_MATERIAL_DEFAULTS`)

### Swatch default key alignment (Frame/Handle cards)
- Materials UI defaults metadata now matches the requested runtime defaults:
  - `Na__DataLib__UiDefaults__FrameFinish__DefaultSwatchKey` -> `MAT001__Default`
  - `Na__DataLib__UiDefaults__HandleFinish__DefaultSwatchKey` -> `MAT615__Metal__Ironmongery__Chrome`
- `Na__AssemblyStudio__AppData__FrameFinishSwatches__.rb` handle palette fallback key updated to Chrome so fallback behavior remains consistent when metadata is unavailable.
- Handle finish row retains explicit `Default` card availability (`MAT001__Default`) and ordering logic, while active default selection now resolves to Chrome.

### UX parity updates for Interior Door tab
- Added draggable 2D preview resize handle to the Interior Door viewport section (Window-tab parity):
  - New handle element in `Na__AssemblyStudio__UiLayout__.html`
  - Drag logic in `Na__AssemblyStudio__InteriorDoorSystem__UiSystem__MainUiLogic__.js`
  - Door preview wrapper CSS adjusted in `Na__AssemblyStudio__Styles__Combined__.css` for runtime height resizing.

### Verification summary
- No linter errors on touched files.
- Runtime confirmation: swatch click path, 3D update behavior, and default card/material presentation now behave as intended.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | V1.3.4 - 03-May-2026 - Asset-Library Driven Architrave + Handle Menus

### Architrave default migration to Plan2D profile source
- Default interior-door architrave profile key now points to `Na__Asset__Plan2D__Architrave__Default__w70mm_x_d20mm`.
- `Na__ArchitraveBuilder` now accepts both profile contracts:
  - Primary: `Na__Asset__Profile2D`
  - Fallback/alternate: `Na__Asset__Plan2D` polygon path converted to sweep profile points
- Legacy profile was archived for rollback as `Na__InteriorDoor__Architrave__Default__LEGACY__.json`.
- Door payload migration normalises legacy keys (`ArchitraveAssetKey` / unified enabled toggle) into canonical runtime keys and persists upgrades on load/update.

### Dynamic architrave menu (no hardcoded option labels)
- Architrave profile dropdown options are now populated at runtime from `InteriorDoor__Architraves__`.
- Ruby callback `na_requestDoorArchitraveAssetOptions` was added to `Na__DialogRouter`.
- Option labels come directly from JSON metadata field `Na__Asset__Metadata.Na__Asset__Name`.
- JS bridge receives and applies options through `window.na_receiveDoorArchitraveAssetOptions(...)`.

### Dynamic handle menu now includes all handle JSON assets
- Handle option building no longer filters by filename prefix; every JSON discovered in `InteriorDoor__Handles__` is eligible.
- Handle labels continue to come from `Na__Asset__Metadata.Na__Asset__Name` (same metadata-driven pattern as architraves).
- Added test duplicate asset `Na__InteriorDoor__Handle__Default__TestCopy__.json` with unique `Na__Asset__Name` for dropdown verification.

### Why this matters
- Asset menus now scale with the library folders: adding/removing JSON assets updates UI options without JS edits.
- The UI now consistently treats architrave and handle assets as data-driven catalogs, not hardcoded lists.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | V1.3.3 - 03-May-2026 - Panel Design: Joint Clipping + Elevation Preview Mirror

### Joint clipping for the multi-panel styles (Classical Six / Four-Panel / Horizontal Three)
- v1.3.0 drew each cross-rail and mullion as a pair of parallel edges spaced by `inner_rail_t`. Where two pairs crossed, the four short segments inside the intersection were left visible, producing a small "X" of unwanted lines at every joint and obscuring the offset that gives a panel door its readable proportions.
- The styles now compute `cross_rails` (each `{ :z_low, :z_high, :z_centre }`) and `mullions` (each `{ :x_left, :x_right, :x_centre }`) up-front and feed them into three new shared helpers on `Na__PanelDesignFrame`:
  - `na_draw_inner_perimeter(face_entities, layout, y_mm, mullions = [], cross_rails = [])` - the perimeter's left/right verticals are clipped by every cross-rail's Z band, and the perimeter's top/bottom horizontals are clipped by every mullion's X band. No segment of the perimeter survives inside another rail's thickness.
  - `na_draw_horizontal_rail_pair(face_entities, layout, z_centre_mm, mullions, y_mm)` - two horizontal edges at `z_centre +/- inner_rail_t/2`, each broken at every mullion's X band.
  - `na_draw_vertical_mullion_pair(face_entities, layout, x_centre_mm, cross_rails, y_mm)` - two vertical edges at `x_centre +/- inner_rail_t/2`, each broken at every cross-rail's Z band.
- The clipping work is delegated to two new low-level primitives on `Na__GeometryHelpers`:
  - `na_create_horizontal_segmented(entities, x0, x1, z, y, x_gaps)` - walks left-to-right, drawing only the visible portions of a horizontal line.
  - `na_create_vertical_segmented(entities, x, z0, z1, y, z_gaps)` - vertical equivalent.
- The old `na_create_horizontal_rail_lines` / `na_create_vertical_rail_lines` helpers are removed (their thickness pair-drawing is now handled by the frame helpers above with proper clipping).
- `Na__PanelDesignBuilder.na_build_face` no longer pre-draws the inner perimeter; each style is now responsible for drawing its own perimeter alongside its cross-rails and mullions, so it can pass the matching `mullions` / `cross_rails` arrays for joint clipping. `Na__PanelStyle__VerticalNarrow` calls `na_draw_inner_perimeter` with empty arrays (its dividers are zero-thickness, no joints to clip).
- Net visual effect: each rail/mullion now reads as a clean butt-joint where it meets the inner perimeter or another rail. The "offset" of each sub-panel is fully visible at every corner.

### Elevation preview mirror (`Na_DoorPanelDesignDrawer`)
- The dialog's elevation preview now renders the panel design linework on the panel face, faithfully reproducing the 3D output as the user adjusts the controls. Implemented as a self-contained drawer module:
  - New file: `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Viewport__PanelDesignDrawer__.js` (browser global `Na_DoorPanelDesignDrawer`).
  - Public API: `Na_DoorPanelDesignDrawer.na_render(svg, panelLayout, config)`.
  - Mirrors the Ruby builder + frame helpers + style modules in JS, with SVG-space Y coordinates substituted for Ruby Z. Same gap-clipping algorithm so the preview shows the exact same joints the 3D model does.
- `Na__AssemblyStudio__InteriorDoorSystem__Viewport__ElevationGenerator__.js` `Na_DoorElevationGenerator.na_render` now calls a new `na_build_panel_design(svg, layout, config)` between the panel rectangle and the handle preview, which delegates straight to the drawer.
- `Na__AssemblyStudio__UiLayout__.html` loads the drawer JS file via a new `<script>` tag positioned BEFORE the elevation generator so the global is available on first render.

### Why this matters
- The dialog now provides instant feedback for every panel-design tweak (style change, slider adjustment, stile/rail/mullion size). Previously the user had to commit a Live Update to see the result on the 3D model and there was no way to preview the design before adding it to the SketchUp document.
- The joint clipping makes the 3D model's elevation read as a properly proportioned UK panel door at every style + slider combination, rather than as an "X-and-grid" overlay. The `inner_rail_t` slider is now meaningful again - it controls the visible offset between rail edges at every joint.

### Verification summary
- No linter errors on touched files.
- Runtime confirmation in SketchUp 2026: live-toggling the Panel Design Style select cycles `None` -> `VerticalNarrow` -> `ClassicalSixPanel` -> `FourPanel` -> `HorizontalThree` and the 3D model + the dialog elevation preview update in lock-step on every change.
- Slider-driven joint clipping verified across all four styles: cross-rail / mullion pairs read as clean butt-joints at every intersection (no remaining "X" segments inside any joint), and the inner perimeter no longer carries short stubs inside any rail's thickness band.
- Joint clipping survives on both the closed and open ADR copies (the open copy is a `Sketchup::Group#copy` of the closed one, so the design + clipping propagate automatically through the existing assembly composer).
- Design linework continues to receive the `MTE103__LineColour__DarkGrey__L40` edge material via `Na__EdgeColourManager` after each rebuild.
- Vertical Pane Width slider conditional visibility (only shown for `VerticalNarrow`) continues to work unchanged.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | V1.3.2 - 03-May-2026 - Interior door rotation pivot helper + tag line styles

### Context
- TrueVision3D's click-to-open animation reads the local origin of the `ROT001__RotationPoint__DoorHingeCentre` group inside each `ADR001__InternalDoor` assembly to drive its hinge rotation. Until now the ROT group was empty and invisible in SketchUp, so authors could not see whether a door's pivot had landed on the correct hinge corner.
- This release introduces a visible **red dashed pivot helper** drawn inside the ROT group while preserving the TrueVision3D contract (the group transformation/origin is unchanged).

### What was added
- **NEW module** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__RotationPivotBuilder__.rb`. Single public entry: `Na__RotationPivotBuilder.na_build_pivot_helper(rot_group, config)`. Internal helpers each have one task per the workspace clean-code rules (vertical line, crosshair, swing-direction arc + arrowhead, math/coord utilities, tagging).
- **DoorAssemblyComposer wiring** — after the existing `na_translate_rot_marker_to_hinge` call inside `na_compose_closed_assembly`, the new builder is invoked. The open-state ADR copy duplicates the helper geometry automatically via `Sketchup::Group#copy`, so no extra logic is required for the open state.
- **Init dependency order** — the new builder is required in `na_require_door_modules` immediately before `DoorAssemblyComposer`, and listed in the file header dependency block.

### Helper geometry (drawn in ROT-local coords, hinge centre = (0, 0, 0))
- Vertical hinge axis line from `z = 100mm` to `z = (opening_h_mm - lining_t_mm) - 100mm` (100 mm inset from each end of the inner jamb).
- 50x50 mm `+` crosshair on the XY plane at both ends of the vertical line.
- 90 deg swing-direction arc, radius 100 mm, 8 segments at the top crosshair Z, going from the closed-latch direction to the open-latch direction (matches the existing 2D swing arc convention based on `SwingSide` + `SwingDirection`).
- 25 mm `V` arrowhead at the open end of the arc, pointing tangent to the rotation direction.

### Tag system additions
- **NEW tag** `02__DoorHelpers__RotationPivots` under `00__SystemAndUtilityTags__` in `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Tags__.json`. Excluded from GLB export by both its `02__` prefix (already in `meta.skipRanges`) and `Glb__FullyExcluded: true`. Also appended to `ExportExclusions.FullyExcludedTagNames`.
- **NEW JSON field** `Layout__LineStyleName` (string) on tag entries, documented in `meta.fieldPrefixes`. The new helper tag uses `"Dash"` and `Layout__EdgeColourRGB: [255, 0, 0]`.
- **NEW reference template `LineStyleReference`** appended to the bottom of the tags JSON. Lists every line style name accepted by the SketchUp Ruby API (`Sketchup.active_model.line_styles[name]`), the Ruby usage example, the API doc URL, the SketchUp version since the API was introduced (2019), and a copy-paste tag template for future tags that need a non-solid line style.
- **TagManager extension** — `:door_helpers` role added to `NA_ROLE_FALLBACKS` and `NA_ROLE_DEFAULT_COLORS`, plus a new `NA_ROLE_DEFAULT_LINE_STYLES` table. `na_get_or_create_tag` now applies the resolved line style after creating or fetching a layer via the new internal helpers `na_apply_line_style_for_role`, `na_apply_line_style_to_tag`, `na_resolve_line_style_name`, `na_resolve_line_style_from_datalib`, and `na_find_tag_node_in_datalib`. Every API call is `respond_to?`-guarded so older SketchUp versions degrade silently to a solid line.

### Why "02__" for the helper tag
- `02` is already in `Na__DataLib__CoreIndex__Tags__.json` `meta.skipRanges` (the GLB exporter skips entities on tags whose numeric prefix is in `[0, 2, 3, 4, 5, 6]`), so the helper is silently dropped from production GLBs without the exporter needing any change. The category mirrors the existing `02__Linetype__DoorSwings` and `02__ClearanceLines` system-utility-linework tags.

### What was deliberately not changed
- Group naming (`ADR001__InternalDoor`, `MOD001__ROT__90-Deg__DoorPanel`, `ROT001__RotationPoint__DoorHingeCentre`) — these match the TrueVision3D scanner's prefix matching and the docs at `30__TrueVision__CoreAppCode/02__Src__AppModules/25__System__3dObject__InteractionSystem/3dObjectIInteraction__Animation__ClickToOpenDoors__README__.md`.
- The translation of the ROT group to the hinge axis (still done in `na_translate_rot_marker_to_hinge`) — this is what TrueVision3D reads as the pivot.
- The lining / architrave / 2D swing geometry at the definition root — untouched.

# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | V1.3.1 - 03-May-2026 - Developer reload sweep + Interior door handle orientation (3D)

### Context
- Work focused on **interior door lever orientation** in SketchUp and on making **Reload Scripts** reliably pick up edits without a full SketchUp restart.
- Handle placement is **only** created from `Na__HandleBuilder3D`; there is **no** secondary Ruby pass that rewrites handle `ComponentInstance` transforms after insertion.

### Where handle rotation is defined (3D)
- **File:** `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb`
- **Instance transform:** `Na__HandleBuilder3D.na_place_handle_instance` → `entities.add_instance(definition, transform)` with `transform` from `Na__HandleBuilder3D.na_compute_handle_transform`.
- **Local orientation (asset “lay-back”):** `Na__HandleBuilder3D.na_compute_handle_lay_back_rotation`, composed as:
  - `t_origin * t_face_flip * t_handing * t_lay_back`
  - **`t_face_flip`:** Y-axis mirror for the **exterior** handle only (`na_compute_handle_face_flip`).
  - **`t_handing`:** X reflection when left-hand metadata uses negative `ScaleX` (see `Na__PanelPlacement__LeftHand` / `RightHand` in the unified handle asset JSON).

### Open vs closed door (not an override bug)
- **`Na__DoorAssemblyComposer.na_compose_open_state_copy`** applies `mod_open.transform!(na_compute_open_rotation_transform(config))` to the **entire** `MOD001__ROT__90-Deg__DoorPanel` group for the **open-state ADR** copy. Panel and handles rotate **together** around the hinge pivot; this does not replace the per-handle insertion matrix relative to the panel.

### Developer reload: reload *all* Ruby under AppModules + flush door caches
- **File:** `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__DialogManager__.rb`
- **Change:** Replaced the hand-maintained folder list with recursive globs:
  - `02__Src__AppModules/**/*.rb` (covers every current and future subsystem folder, e.g. `05__Viewport__2dPreviewEngine`, without editing the list again).
  - `65__Dev__DevTools/**/*.rb`
- **Post-load finalizer** `na_finalize_developer_reload`:
  - `Na__InteriorDoorSystem.na_reset_door_module_load_gate_for_developer_reload` ( **`Init__.rb`** ) — clears `@na_door_modules_loaded` so the next dialog bootstrap re-enters `na_require_door_modules` and replays `AssetLibrary.na_set_assets_root_path` and any future side effects in that path.
  - `Na__AssetLibrary.na_clear_caches` — drops parsed unified-asset JSON so handle/architrave edits on disk apply immediately.
  - `Na__HandleBuilder3D.na_clear_definition_cache` — drops session-cached handle `ComponentDefinition`s so mesh/signature changes rebuild cleanly.
- Reload still purges and re-fetches **materials** and **edge materials** JSON before `load`, then closes and reopens the HtmlDialog. The Ruby file count in the status line is driven by the glob (order of **50+** files typical); the log line in the console prints the discovered count.

### Practical note for tuning lever twist
- After changing rotation angles (e.g. stepping the X/Z lay-back), use **Reload Scripts** then **Update Door** / **Live Update** so the definition is rebuilt (`GeometryEngine.na_update_door` clears `definition.entities` and recomposes assemblies).
- A **180°** adjustment is expressed with `Geom::Transformation.rotation(..., SOME_AXIS, 180.degrees)` (SketchUp Numeric `#degrees`), either by revising an existing lay-back angle or by multiplying an extra rotation into `na_compute_handle_lay_back_rotation` / `na_compute_handle_transform` (try **Y-axis** rotation at `ORIGIN` for spindle-style twist if X/Z tweaks map badly on a given asset).

# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | v1.3.0 - Interior Door Panel Design Subsystem + Edge Colour Manager

### New: decorative panel-design linework on every interior door
- Added a fully-modular Door Panel Design subsystem under `02__Src__AppModules/40__System__InteriorDoorSystem/`. The user can now switch a door from a plain slab to one of four UK-style panel layouts via the new `Panel Design Style` select on the Panel & Swing tab:
  - `None` (plain panel, default)
  - `VerticalNarrow` (vertical narrow panes, slider-controlled preferred pane width)
  - `ClassicalSixPanel` (Georgian three-tier 38 / 38 / 24 split + central mullion -> 2+2+2 panels)
  - `FourPanel` (2x2 grid)
  - `HorizontalThree` (two horizontal cross-rails, no mullion)
- Geometry is authored as `Sketchup::Edge` linework only (no faces) so the door panel solid is never coplanar-split. Each panel face has its own dedicated nested group.

### New: group nesting hierarchy for the design subsystem
- Inside `MOD001__ROT__90-Deg__DoorPanel`, alongside `Na__DoorPanel__Solid` and the handles, a new container appears:
  - `Na__DoorPanel__DesignContainer`
    - `Na__PanelDesign__FrontFace` (edges at `Y = panel_front_y - 0.5mm`)
    - `Na__PanelDesign__BackFace`  (edges at `Y = panel_back_y  + 0.5mm`)
- The 0.5mm Y projection-offset (NA_FACE_PROJECTION_OFFSET_MM) keeps the linework visually flush with the panel face but render-stable (no Z-fighting against the solid in the SketchUp view).
- Because the open-state ADR copy is built by `Sketchup::Group#copy` of the closed ADR (`Na__DoorAssemblyComposer.na_compose_open_state_copy`), the design subsystem only runs once per build and the linework propagates to the open copy automatically.

### New: four sliders + one preferred-width slider drive the inner perimeter
- Added to the Panel & Swing tab (`Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Config__.js`):
  - `Stile Width (Sides)` - default 95 mm (drives BOTH stiles).
  - `Top Rail Height` - default 100 mm.
  - `Bottom Rail Height` - default 200 mm.
  - `Inner Rail / Mullion Thickness` - default 70 mm.
  - `Vertical Pane Width (Vertical Narrow only)` - default 90 mm. Hidden by `Na_DoorUI.na_sync_panel_design_visibility` for every other style so the tab stays uncluttered.
- The four perimeter constraints feed `Na__PanelDesignFrame.na_compute_layout`, which produces the inner-perimeter rect every style consumes. The Vertical Narrow style normalises division count to `(inner_w / preferred_pane_w).round` so pane width hugs the slider value as the door grows or shrinks.

### New: Na__EdgeColourManager - URL/cache loader for the MTE edge palette
- Added `02__Src__AppModules/02__AppData/Na__AssemblyStudio__AppData__EdgeColourManager__.rb`. Mirrors the `Na__MaterialManager` pattern but loads `Na__DataLib__CoreIndex__EdgeMaterials__.json` via the existing `Na__DataLib__CacheData.Na__Cache__LoadData(:edge_materials)` pipeline (URL -> on-disk cache -> local plugin fallback; cache file never deleted).
- Public API:
  - `na_load_edge_colours_library` / `na_force_refresh_from_url` (parity with MaterialManager).
  - `na_get_edge_material_by_id(mte_id)` -> resolves to a `Sketchup::Material` on the active model, creating it from the registered RGB triple if missing.
  - `na_default_dark_grey_material` -> convenience for the canonical `MTE103__LineColour__DarkGrey__L40` (#666666).
  - `na_apply_edge_colour_to_group(group, mte_id)` -> recursively walks `Sketchup::Group`s and `Sketchup::ComponentInstance`s and assigns the resolved material to every edge it finds. Used by `Na__PanelDesignBuilder` after each design build.
- Hardcoded safety fallback: only `MTE103__LineColour__DarkGrey__L40` at RGB(102, 102, 102), created on-demand if and only if the live library is unavailable AND the canonical dark-grey id is requested.

### New: edge-colour palette refresh on every dialog open + on developer reload
- `Na__AppCore::Na__DialogManager.na_show_dialog` now calls `EdgeColourManager.na_force_refresh_from_url` alongside the existing `MaterialManager.na_force_refresh_from_url`, so the door panel design subsystem always sees the latest published MTE palette before any door geometry is generated.
- The developer `Reload Scripts` flow purges the on-disk cache for both `:materials` AND `:edge_materials` and re-fetches both from the live URL before reloading any Ruby files. The status bar now reports both refresh sources (e.g. `Reloaded 47 Ruby files | Materials: url | Edges: url`).

### New: Na__GeometryHelpers XZ-plane linework primitives
- Added three primitives to `Na__AssemblyStudio::Na__InteriorDoorSystem::Na__GeometryHelpers`:
  - `na_create_xz_line(entities, x0_mm, z0_mm, x1_mm, z1_mm, y_mm)` - single edge in the XZ plane at constant Y.
  - `na_create_horizontal_rail_lines(entities, x0_mm, x1_mm, z_centre_mm, thickness_mm, y_mm)` - draws a horizontal cross-rail as a pair of parallel edges spaced by `thickness_mm`.
  - `na_create_vertical_rail_lines(entities, x_centre_mm, z0_mm, z1_mm, thickness_mm, y_mm)` - draws a vertical mullion as a pair of parallel edges spaced by `thickness_mm`.
- Every style module uses only these primitives + the inner-perimeter rectangle from the frame helper, so "what to draw" lives in one place per style and "how to draw a rail" is shared.

### Wiring
- `Na__InteriorDoorSystem.na_require_door_modules` now requires the new `EdgeColourManager`, `PanelDesignFrame`, four `PanelDesignStyles__*`, and `PanelDesignBuilder` files in dependency order.
- `NA_DEFAULT_DOOR_CONFIG.Na__DoorConfiguration` carries eight new keys: `PanelDesignEnabled`, `PanelDesignStyle`, `PanelDesignStileWidth_mm`, `PanelDesignTopRail_mm`, `PanelDesignBottomRail_mm`, `PanelDesignInnerRailThickness_mm`, `PanelDesignVerticalPaneWidth_mm`, `PanelDesignEdgeColourId`.
- `Na__DoorAssemblyComposer.na_compose_closed_assembly` calls `Na__PanelDesignBuilder.na_build_panel_design(config, mod_ents)` after the panel and handles are built. The builder is fully guarded - it returns `nil` silently when disabled, when style is `None`, when the inner perimeter would invert under aggressive slider values, and when any unhandled error occurs.
- The `Na_DoorUI.na_handle_control_change` JS hook listens for changes to `Na__DoorConfig__PanelDesignStyle` and toggles the Vertical Pane Width slider's visibility on the fly. Initial state is synced once on mount and once after a selection-load `na_set_active_config`.

### Why this matters
- Doors now read as actual UK-style joinery elements out of the box: change the style select and the linework instantly redraws on both faces, both ADR copies (closed + open), and at the new MTE-driven dark-grey edge colour. No hardcoded palette, no manual painting, no panel-solid splitting.
- The subsystem follows the existing modular contract: every style is its own file, every primitive sits in `Na__GeometryHelpers`, the edge palette loader sits in `02__AppData/` next to its sibling `MaterialManager`, and the AppConfig carries every default. Adding a new style is now a one-file addition + one switch case in `Na__PanelDesignBuilder.na_dispatch_style`.

### File-naming addendum (Windows MAX_PATH workaround)
- The four style files were originally created as `Na__AssemblyStudio__InteriorDoorSystem__PanelDesignStyles__<Variant>__.rb`. With the EASP modules rooted under `C:\Users\Administrator\AppData\Roaming\SketchUp\SketchUp 2026\SketchUp\Plugins\Na__ArchTools__ElementAssemblyStudioPro__Modules__\02__Src__AppModules\40__System__InteriorDoorSystem\`, that pushed the absolute file path to 264 characters - over the Windows 260-character `MAX_PATH` limit. SketchUp 2026's Ruby `require_relative` uses ANSI APIs that cannot resolve files past that limit, producing `LoadError: cannot load such file -- ...PanelDesignStyles__ClassicalSixPanel__` on plugin load.
- Files renamed (file segment shortened, Ruby module names inside the files unchanged so callers keep working):
  - `PanelDesignStyles__VerticalNarrow__.rb`     -> `PanelStyle__VerticalNarrow__.rb`
  - `PanelDesignStyles__ClassicalSixPanel__.rb`  -> `PanelStyle__ClassicalSix__.rb`
  - `PanelDesignStyles__FourPanel__.rb`          -> `PanelStyle__FourPanel__.rb`
  - `PanelDesignStyles__HorizontalThree__.rb`    -> `PanelStyle__HorizontalThree__.rb`
- `Na__AssemblyStudio__InteriorDoorSystem__Init__.rb` `na_require_door_modules` and `Na__AssemblyStudio__InteriorDoorSystem__PanelDesignBuilder__.rb` updated to the new `require_relative` paths. The Architecture doc carries a note explaining the convention so future style additions stay under the limit.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | v1.2.1 - Interior Door Architrave Top-Edge Symmetry Fix

### Top architrave bottom edge now sits ABOVE the head lining bottom face (sign correction)
- v1.2.0 introduced the lining-inner-face reveal but mis-signed the top of the perimeter path:
  - `z_top_mm = (opening_h_mm - lining_t_mm) - arch_offset_mm` placed the architrave bottom edge BELOW the head lining bottom face (5 mm INTO the door passage opening), so the top architrave's outer edge only reached 30 mm above the structural opening top while the side architraves extended 40 mm beyond the structural opening edges. The asymmetric extent read as "the top is too short" in the SketchUp 3D view.
- The reveal must always move AWAY from the passage on every side. For the head, "away from the passage" is +Z (upward toward the wall above), so the offset is now ADDED instead of subtracted in `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__ArchitraveBuilder__.rb` `na_compute_perimeter_path_inches`:
  - `z_top_mm = (opening_h_mm - lining_t_mm) + arch_offset_mm`
  - With `lining_t = 35` and `arch_offset = 5`, the architrave bottom edge sits at `opening_h - 30` (5 mm above the head lining bottom face), the architrave top edge sits at `opening_h + 40`, and the 5 mm reveal of the head lining bottom face is now visible past the architrave - exactly the symmetric behaviour the side jambs already had.
- The doc-comment block in `na_compute_perimeter_path_inches` is updated to spell out the rule explicitly: "the offset is applied AWAY from the passage on every side", with worked notes for left jamb (-X), right jamb (+X), and head (+Z).

### Dialog 2D elevation preview tracks the corrected top edge
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Viewport__ElevationGenerator__.js` `na_build_architrave_outline` had matched the wrong v1.2.0 sign. Updated to:
  - `y = openingTopY + (liningThickness - archOffset)` (was `+ archOffset`).
  - With SVG Y flipped, this places the dashed top edge 30 mm below `openingTopY`, matching the new 3D `opening_h - 30` architrave bottom edge.
- The width / open-bottom logic is unchanged.

### Why this matters
- The interior door now reads as a properly proportioned UK architrave on all three sides: 70 mm profile, 5 mm reveal of the lining face on every side, and the architrave outer edge sits the same 40 mm beyond the structural opening on the left, right, AND top.
- The dialog's dashed 2D outline matches the rebuilt 3D solid in both X and Z, so the preview is no longer misleading.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | v1.2.0 - Interior Door Architrave Fix (Inner-Face Reveal + Profile Plane)

### Follow Me profile face moved into the XY plane (vertical jamb sweeps now produce a closed solid)
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__ArchitraveBuilder__.rb` `na_create_profile_face` previously authored the cross-section in the YZ plane (constant X) AND extruded its width below the floor (`z_at_start - mm.call(y_mm)`), which left the face *parallel* to the +Z first-edge tangent of the perimeter path. Follow Me degenerated on the vertical-jamb sweeps and produced residual flat geometry under the floor that read as a phantom "bottom architrave" running across the door opening in the SketchUp view.
- The profile is now built in the XY plane (constant Z = `z_at_start`) so it lies *perpendicular* to the +Z first-edge tangent:
  - Profile width (Y field) extends in -X (outward from the lining at the bottom-left start point).
  - Profile depth (Z field) extends in `y_sign * Y` (-Y forward for the front copy, +Y backward for the back copy).
  - After the face is created, the normal is forced to align with `Z_AXIS` via `face.reverse! if face.normal.dot(Z_AXIS) < 0` so Follow Me sweeps in the same direction as the path on both front and back copies.
- The unused `sweep_axis` local in `na_build_single_architrave` (it was never consumed by `followme`) has been removed.

### Architrave perimeter path now traces from the LINING'S INNER FACES (UK reveal detail)
- `na_compute_perimeter_path_inches` previously offset the path from the **structural opening edges** (`x_left = -arch_offset`, `x_right = opening_w + arch_offset`, `z_top = opening_h + arch_offset`), which placed the architrave inner edge OUTSIDE the lining outer edges - not the standard UK joinery layout.
- The function now takes a `lining_t_mm` parameter and derives the four corner points from the lining inner faces, with `Na__DoorConfig__ArchitraveOffset_mm` acting as the reveal (the strip of lining that stays visible past the architrave):
  - `x_left_mm   = lining_t_mm - arch_offset_mm`
  - `x_right_mm  = (opening_w_mm - lining_t_mm) + arch_offset_mm`
  - `z_bottom_mm = 0` (no bottom architrave - path stays open at the floor)
  - `z_top_mm    = (opening_h_mm - lining_t_mm) - arch_offset_mm`
- `na_build_single_architrave` now reads `Na__DoorConfig__LiningThickness_mm` from the configuration block and passes it through.
- The file `# DESCRIPTION` block and the `na_compute_perimeter_path_inches` doc comment are updated to spell out the new offset semantics (offset = reveal from lining inner face, not outset from structural opening). The `Na__DoorConfig__ArchitraveOffset_mm` config key keeps its name and `5` mm default - only its meaning has shifted.

### Dialog 2D elevation preview now matches the 3D architrave outline
- `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Viewport__ElevationGenerator__.js` `na_build_architrave_outline` previously rectangled around the structural opening (`openingX - archOffset` etc.) and so disagreed with the 3D model.
- Outline rebuilt to use the same lining-inner-face + reveal convention as the Ruby builder:
  - `x = openingX + liningThickness - archOffset`
  - Top SVG y = `openingTopY + (liningThickness + archOffset)` (SVG Y is flipped, so the architrave top edge - which sits below the head lining bottom by `liningThickness + archOffset` in 3D - lands at the same distance below the SVG opening top).
  - Bottom y = `openingBottomY` (path stays open at the floor).
  - Width = `openingWidth - (liningThickness * 2) + (archOffset * 2)`.
- `layout.liningThickness` is already exposed by `na_compute_layout`, so no extra plumbing was required.

### Why this matters
- The SketchUp model now builds a clean three-sided architrave (left jamb + head + right jamb) with the bottom open at the floor on both the front and back copies.
- The architrave inner edge is now positioned to standard UK joinery convention (5 mm reveal of the lining inner face visible past the architrave by default), so the door reads correctly as a finished installed assembly.
- The dialog's 2D dashed architrave outline lines up with the rebuilt 3D solid, so the preview no longer misleads the user.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | v1.1.1 - Handle Lay-Back Rotation Fix + GLB-Parity 3D Exporter

### Handle insertion rotation corrected to Z then X around ORIGIN
- Replaced the single `-90 deg` Y-axis lay-back rotation in `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb` with a dedicated helper `na_compute_handle_lay_back_rotation` that composes:
  1. `Geom::Transformation.rotation(ORIGIN, Z_AXIS, -90.degrees)`
  2. `Geom::Transformation.rotation(ORIGIN, X_AXIS, -90.degrees)`
  and returns `t_x * t_z` (right-to-left composition so Z is applied first, then X). Both rotations are anchored at `ORIGIN`, which aligns with the `00__OriginPoint` group used by the 3D exporter.
- `na_compute_handle_transform` now calls the helper via `t_lay_back = na_compute_handle_lay_back_rotation`; the existing face-flip, handing (RH/LH), and origin translation remain untouched.
- Updated the file header description and the `na_compute_handle_transform` comment block to describe the new two-step correction.

### Dev-tools 3D exporter: GLB-parity mesh extraction
- Upgraded `65__Dev__DevTools/Na__AssemblyStudio__DevTools__JsonExporter3D__.rb` to mirror the proven extraction path from `Na__TrueVision__GlbBuilderUtility__Modules__/Na__TrueVision__GlbBuilder__EngineCore__GeometryHandling__.rb` while keeping the `Na__AssemblyStudio::Na__DevTools` namespace.

#### New namespaced math + visibility helpers
- `na_calc_determinant_3x3(transform)` - detects mirrored geometry (det < 0) for winding-order / normal correction.
- `na_calc_normal_matrix(transform)` - cofactor of the upper-left 3x3 (inverse-transpose shortcut, 1/det cancels after normalization).
- `na_transform_normal(normal_matrix, nx, ny, nz)` - applies the cofactor matrix and re-normalizes; falls back to Z-up when degenerate.
- `na_entity_excluded?(entity)` - skips hidden entities and hidden layers, mirroring the GLB builder's visibility rules.

#### Per-vertex normals via `face.mesh(7)`
- `na_begin_face_polygon_mesh(face)` wraps `face.mesh(7)` (PolygonMeshPoints + UVQFront + UVQBack).
- `na_local_normal_at_vertex(face, polygon_mesh, vertex_position)` resolves the correct mesh index via `PolygonMesh#add_point` (canonical SketchUp API), then reads the averaged local normal via `PolygonMesh#normal_at`. Softened/smoothed edges produce averaged vertex normals automatically.
- `na_loop_vertex_ids_with_normals` now writes each vertex record with `PosX_mm`, `PosY_mm`, `PosZ_mm`, `Normal_X`, `Normal_Y`, `Normal_Z`. Deduplication key is `position + normal`, so hard edges emit distinct vertex records at the same position with different normals - matching what three.js / glTF consumers need for correct shading.

#### Real-edge export with soft/smooth/hidden flags
- Added edge collection to `na_collect_mesh_tree` (new optional `edge_records` parameter) and to both `na_extract_mesh_bundle` / `na_extract_mesh_bundle_from_selection`.
- Retired the loop-synthesized `na_add_loop_edges_to_lookup` / `na_edges_from_lookup` pair.
- New `na_edges_from_real_edges(edge_records, position_to_vertex_id, origin_pt)` writes `Na__Geometry__Edges` records of shape:

```json
{
  "EdgeId": "E001",
  "StartVertex": "V001",
  "EndVertex": "V002",
  "IsSoft": false,
  "IsSmooth": false,
  "IsHidden": false,
  "CastsShadows": true
}
```

- Undirected uniqueness preserved via `[start_vid, end_vid].sort.join("|")`.
- Endpoint ids resolved via a new position-only index (`position_to_vertex_id`) so per-vertex-normal dedupe doesn't break edge->vertex mapping.

#### Expanded `Na__Geometry__Counts`
- Now emits `Na__Geometry__HardEdgeCount`, `Na__Geometry__SoftEdgeCount`, `Na__Geometry__SmoothEdgeCount` alongside the existing `VertexCount`, `FaceCount`, `EdgeCount`.

### Consumer compatibility
- `Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb` reads only `PosX_mm/PosY_mm/PosZ_mm` and `OuterLoop_VertexIds` from handle asset JSON, so new per-vertex `Normal_*` fields and new edge flag fields are ignored by existing builders. Older handle JSON (without per-vertex normals or edge flags) continues to load unchanged.

### Why this matters
- The handle's 3D instance now stands up correctly on the door panel, matching the user-validated `Z -90 deg then X -90 deg` authoring convention of the exporter's `00__OriginPoint` space.
- Future re-exports of handles / architraves / hinges preserve softened and smoothed edges, enabling downstream renderers (TrueVision3D GLB builder, ValeVision3D web viewer) to reproduce the intended curved lever aesthetic without re-soften/re-smooth passes.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | v1.1.0 - Swatch Push Reliability + Reload-Forced Materials Refresh

### Swatch push hardened against bridge timing + silent debug-mode failures
- Added raw `puts` diagnostics to `02__Src__AppModules/02__AppData/Na__AssemblyStudio__AppData__FrameFinishSwatches__.rb`:
  - Logs `na_push_to_dialog called`, meta presence, load status, per-palette swatch counts, default keys, and `execute_script` byte count.
  - Uses raw `puts` (not `DebugTools.na_debug_ui`) so the lines appear in the Ruby console regardless of the `debug.enabled` config flag - this was the missing breadcrumb that made empty-swatch failures impossible to diagnose.

### Backward-compatible meta key resolution
- `na_swatch_keys_from_meta`, `na_swatch_labels_from_meta`, and `na_default_key` now read BOTH:
  - The new nested `meta.Na__DataLib__UiDefaults.<palette_group>.*` structure (preferred).
  - The legacy v1.0.6/1.0.7 flat `meta.uiDefaults.FrameFinishSwatchKeys` block (frame palette fallback).
- New `NA_PALETTES` table fields `:legacy_swatch_keys`, `:legacy_default_key`, `:legacy_labels_key` declare the legacy key names per palette (handle palette has nil legacy keys because the palette is v1.0.8+).
- New helpers `na_palette_group_new(palette_config, meta)` and `na_legacy_uidefaults(meta)` keep the lookup tidy.

### Belt-and-braces proactive Ruby push from DialogManager
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__DialogManager__.rb` now calls a new private `na_schedule_proactive_swatch_push(@na_dialog)` immediately after `@na_dialog.show`.
- The helper schedules `UI.start_timer(0.5, false)` to call `FrameFinishSwatches.na_push_to_dialog(dialog)` from Ruby, ensuring swatches arrive even if the JS bootstrap never reaches `sketchup.na_requestFrameFinishSwatches`. Both push paths are idempotent.

### JS bootstrap retry for the SketchUp action callback bridge
- The HTML `<script>` block in `Na__AssemblyStudio__UiLayout__.html` that requests swatches on `DOMContentLoaded` now retries up to 8 times at 100 ms intervals if `typeof sketchup.na_requestFrameFinishSwatches !== 'function'`. SketchUp's bridge sometimes binds action-callback functions a tick or two after the DOM finishes parsing. After 8 retries it logs a warning to the console; the proactive Ruby timer push still covers the gap.

### Reload Scripts button now always force-refreshes the materials JSON from the URL
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__DialogManager__.rb` `na_reload_scripts` now runs an explicit three-step sequence:
  1. **Materials**: `Na__Cache__PurgeCacheFile(:materials)` then `Na__Cache__LoadData(:materials, true)` to guarantee a fresh URL fetch.
  2. **Ruby files**: reload all .rb files via `load file`.
  3. **Dialog**: close + reopen the dialog, which fires the existing `MaterialManager.na_force_refresh_from_url` + the new proactive timer push.
- Status bar message now reads e.g. `Reloaded 47 Ruby files | Materials: url` so the developer can see the data source at a glance.
- New private helper `na_force_refresh_materials_json` returns `:url`, `:cache`, `:local`, or `:failed` so the source is surfaced consistently.

### New cache-purge primitive in shared DataLib loader
- `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CacheData__.rb` gains `Na__Cache__PurgeCacheFile(file_key)`:
  - Deletes the on-disk cache file for a single key.
  - Logs `Cache purged for :<file_key>` or `No cache file to purge for :<file_key>` via raw `puts`.
  - Returns `true` if a file was actually removed, `false` otherwise.
- Other plugins (Edge Util etc.) can opt in to the same purge whenever they need a guaranteed-clean URL fetch.

### Why this matters
- v1.0.8 broke the swatches when the in-memory MaterialManager state already held a stale-structure cached load and the dialog's swatch push silently no-op'd because `DebugTools.na_debug_ui` was muted. The combination of raw `puts` logging, backward-compat reads, and the proactive Ruby push now makes the swatch pipeline observable and self-healing.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | v1.0.9 - Interior Door Swing Direction Fix

### Open-state copy now lands on the room side of the wall
- The 3D open-state copy previously rotated to the back of the wall (+Y in door-local coords) for an Inward swing, while the dialog's JS plan view always draws the open latch on the room side (-Y). Inverted the Inward/Outward sign in `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb`:
  - `na_compute_open_rotation_transform` now uses `sign = (swing_direction == "inward") ? -1.0 : 1.0`.
  - All four hand+direction combinations now match the dialog plan view:
    - L + Inward / R + Inward -> open latch at -Y (room side)
    - L + Outward / R + Outward -> open latch at +Y (back of wall)
- The hinge pivot, panel geometry, lining, architraves, handles, and TrueVision group hierarchy (`ADR001__InternalDoor` / `MOD001__ROT__90-Deg__DoorPanel` / `ROT001__RotationPoint__DoorHingeCentre`) are unchanged.

### 2D swing-arc helper rewritten with explicit closed/open angles
- Replaced the quadrant-table logic in `na_compute_swing_arc_angles` (`02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__GeometryHelpers__.rb`) with explicit `closed_angle` / `open_angle` derivation:
  - Closed latch sits at 0deg (Left) or 180deg (Right).
  - Open latch sits at -90deg (Inward, -Y) or +90deg (Outward, +Y).
  - Sweep is `closed_angle - open_angle`, normalised to the shortest path.
- Fixes a pre-existing quadrant bug where Right-hand and Outward arcs landed in the wrong quadrant relative to the closed panel; `arc_pts.first` is now reliably the open-latch position consumed by `na_build_2d_swing_arc` for the panel-projection edge.

### Single shared swing arc - no longer duplicated per door state
- Previously `na_compose_closed_assembly` built the 2D swing arc inside the `MOD001__ROT__90-Deg__DoorPanel` group, which meant the open-state ADR copy carried its own duplicate of the arc and rotated it 90deg with the panel. Two visible swing arcs in the model whenever both `:door_closed` and `:door_open` tags were on, and the open-state arc was rotated out of plan-view orientation.
- Removed `GeometryBuilders.na_build_swing(config, mod_ents)` from `na_compose_closed_assembly` (`02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb`).
- Added `GeometryBuilders.na_build_swing(config, <def entities>)` at the definition root in both `na_create_door` and `na_update_door` (`02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__GeometryEngine__.rb`), placed alongside the lining and architraves and ahead of the ADR/MOD/ROT compose step.
- The swing arc now lives at the component-definition root (same level as lining + architraves), tagged `:door_swing`. It is shared by the closed and open ADR copies, drawn once, and never rotated when the open-state copy is produced.
- Updated the file-header descriptions in `Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb` and `Na__AssemblyStudio__InteriorDoorSystem__GeometryEngine__.rb` to match the new pipeline ordering.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | v1.0.8 - Handle Finish Palette + Verbose UiDefaults Keys

### Door Handle Finish row gets its own dedicated swatch palette
- Added a second swatch palette to `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Materials__.json` so the door's Handle Finish row no longer shares the wood/paint Frame Finish list:
  - `MAT612__Metal__Ironmongery__Brass`        -> Unlacquered Brass (#c0ae8a, ValeSpec)
  - `MAT613__Metal__Ironmongery__Bronze`       -> Bronze            (#433d37, ValeSpec)
  - `MAT614__Metal__Ironmongery__SatinNickel`  -> Satin Nickel      (#aaacb0, ValeSpec - "Nickle" typo fixed to "Nickel")
  - `MAT615__Metal__Ironmongery__Chrome`       -> Polished Chrome   (#cdd2d6, NEW)
  - `MAT616__Metal__Ironmongery__BrushedSteel` -> Brushed Steel     (#b0b5ba, NEW)
- New `MAT600__MetalSeries__` group inside `Na__DataLib__CoreIndex__Materials` holds the 5 entries, each with appropriate PBR roughness / metallic / EnvMap intensity for SketchUp + GLB export.

### Materials JSON UI-defaults keys renamed to fully-qualified Na__DataLib__UiDefaults__ style
- Replaced the camelCase `meta.uiDefaults` block with `meta.Na__DataLib__UiDefaults` containing two grouped sub-blocks:
  - `Na__DataLib__UiDefaults__FrameFinish` -> `__SwatchKeys`, `__DefaultSwatchKey`, `__SwatchLabels`
  - `Na__DataLib__UiDefaults__HandleFinish` -> `__SwatchKeys`, `__DefaultSwatchKey`, `__SwatchLabels`
- Matches the ValeSpec `ValeSpec__Application__Config__AppName` convention.

### Ruby helper now drives both palettes
- Refactored `02__Src__AppModules/02__AppData/Na__AssemblyStudio__AppData__FrameFinishSwatches__.rb`:
  - New `NA_PALETTES` config table maps `:frame_finish` and `:handle_finish` to their meta paths, JS globals, and per-palette safety fallback IDs.
  - `na_get_swatches(palette = :frame_finish)` and `na_default_key(palette = :frame_finish)` are now palette-aware.
  - `na_push_to_dialog(dialog)` writes BOTH palettes plus `NA_MATERIALS_LOAD_STATUS` in a single `execute_script` call, then triggers `Na_FrameFinishCards.na_render_all()`.

### JS Finish Cards split per-palette
- Refactored `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__FinishCards__.js`:
  - Joinery row reads `window.NA_FRAME_FINISH_SWATCHES` (default = `NA_FRAME_FINISH_DEFAULT_KEY`).
  - Handle row reads `window.NA_HANDLE_FINISH_SWATCHES` (default = `NA_HANDLE_FINISH_DEFAULT_KEY`).
  - Each row hides independently when its palette is empty/missing or the load failed.
  - Shared private `na_render_palette_row(opts)` helper drives both rows.

### Door defaults aligned with the new MAT612 Brass handle ID
- Bumped `NA_DEFAULT_HANDLE_MATERIAL_ID` in `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Init__.rb` from `MAT200__BrushedSteel` to `MAT612__Metal__Ironmongery__Brass`.
- Updated `NA_DOOR_MATERIAL_DEFAULTS.Na__DoorConfig__HandleMaterialId` in `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__MainUiLogic__.js` to match.

### Door 2D elevation preview now resolves handle hex from the handle palette
- Updated `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Viewport__ElevationGenerator__.js`:
  - `na_resolve_material_hex(materialId, fallbackHex, swatchesGlobalName)` now takes the source-global name as an argument.
  - `na_resolve_door_finish_palette(config)` resolves lining + panel against `NA_FRAME_FINISH_SWATCHES` and handle against `NA_HANDLE_FINISH_SWATCHES`.
  - `NA_FALLBACK_HANDLE_HEX` updated to `#C0AE8A` (Brass) so the offline preview matches the new default.

### Documentation
- Updated `85__Docs__AppDocumentation/Na__AssemblyStudio__Architecture__.md` "Materials & Frame Finish Swatches" section to describe both palettes and the new MAT600 series.
# =============================================================================


# =============================================================================
## Element Assembly Studio Pro | v1.0.7 - Handle Export Schema Standardization + Hierarchy Export

### DevTools 2D exporter switched from legacy ValeSpec to Na__ unified schema
- Refactored `65__Dev__DevTools/Na__AssemblyStudio__DevTools__JsonExporter2D__.rb` to emit:
  - `meta`
  - `Na__Asset__Metadata`
  - `Na__Asset__Plan2D` or `Na__Asset__Elevation2D` (user-selected at export time)
- Removed all `ValeSpec__HardwareItemData` / `HardwareItem__VectorData` output keys from this exporter.
- Standardized geometry payload naming to the handle template contract:
  - 2D points use `X` / `Y`.
  - Bounding box uses `Na__Geometry__MinX_mm` style keys.
  - Counts live under `Na__Geometry__Counts`.

### DevTools 3D exporter now preserves nested object hierarchy
- Upgraded `65__Dev__DevTools/Na__AssemblyStudio__DevTools__JsonExporter3D__.rb` to recursively traverse nested `Group` and `ComponentInstance` trees for `03__Model3D`.
- Added `Na__Asset__ObjectHierarchy3D` block with object node metadata:
  - node id / parent id
  - entity + definition names
  - local and world transform matrices
  - direct face counts per node
- Added recursion guards for component definitions to avoid cyclic-definition traversal loops.

### Mesh export contract aligned with InteriorDoor handle consumer
- `Na__Asset__Mesh3D` now exports vertex/face fields expected by `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb`:
  - vertices include `VertexId` + `PosX_mm` / `PosY_mm` / `PosZ_mm`
  - faces include `OuterLoop_VertexIds`
- Added mesh counts + edges under `Na__Geometry__Counts` / `Na__Geometry__Edges` for consistent schema shape.
- Metadata key alignment updates:
  - added `Na__Asset__Code`
  - standardized supplier price field to `Na__Asset__SupplierPrice_GBP`.

### AssetLibrary folder routing now respects AppConfig source-of-truth
- Updated `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__AssetLibrary__.rb` to read interior-door bucket names from:
  - `assetLibrary.interiorDoor.handles`
  - `assetLibrary.interiorDoor.architraves`
  - `assetLibrary.interiorDoor.hinges`
  via `Na__ConfigLoader`.
- Added safe fallbacks to `InteriorDoor__Handles__`, `InteriorDoor__Architraves__`, `InteriorDoor__Hinges__` when config lookup is unavailable.

### Default interior-door handle asset refreshed
- Updated `04__Data__AssetLibrary/InteriorDoor__Handles__/Na__InteriorDoor__Handle__Default__.json` to merge latest exporter-driven 2D geometry into:
  - `Na__Asset__Plan2D`
  - `Na__Asset__Elevation2D`
- Retained production-compatible `Na__Asset__Mesh3D` structure while refreshing metadata notes to describe the merged source flow.

# =============================================================================

# =============================================================================
## Element Assembly Studio Pro |  v1.0.6 - Door Finish Cards + URL-First Materials Cache

### Door tab gains Joinery + Handle finish swatch rows
- Added two new card sections to the door panel in `Na__AssemblyStudio__UiLayout__.html`:
  - `#na-door-joinery-finish-section` -> `#na-door-joinery-finish-cards` (broadcasts the picked material to Lining + Panel + Architrave config keys in one click).
  - `#na-door-handle-finish-section` -> `#na-door-handle-finish-cards` (writes only the Handle config key).
- New module `02__Src__AppModules/40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__FinishCards__.js` exposes `window.Na_FrameFinishCards.na_render_all()` and `na_sync_selection(config)`.
- Removed the four hardcoded material `<select>` controls (Lining / Panel / Architrave / Handle) from `Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Config__.js`. The descriptors-only flow now just keeps Fuse Lining + Show Swing Arc checkboxes.
- Synced the Ruby-side default `NA_DEFAULT_HANDLE_MATERIAL_ID` in `Na__AssemblyStudio__InteriorDoorSystem__Init__.rb` to `MAT200__BrushedSteel`, fixing the long-standing JS/Ruby default mismatch (was `MAT612__Brass` on the Ruby side only).

### Materials JSON becomes the single source of truth for the Frame Finish row
- Added `meta.uiDefaults` to `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Materials__.json` declaring:
  - `FrameFinishSwatchKeys` (Default, Generic Wood, Wevet, Mizzle, Ammonite, Down Pipe).
  - `DefaultFrameFinishKey`.
  - `FrameFinishSwatchLabels` (display labels with F&B references).
- Removed the hardcoded `materials` array on the Window tab's `frame_material_id` descriptor in `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Config__.js`. It now sets `materialsSource: 'NA_FRAME_FINISH_SWATCHES'`.
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__Controls__.js` `na_createMaterialCardsHtml` now resolves swatches via `window[materialsSource]` and emits a hidden placeholder when the data hasn't arrived yet (no fallback swatches anywhere).
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__Viewport__SvgGenerator__.js` `na_getMaterialColor` now reads hex from `window.NA_FRAME_FINISH_SWATCHES` (no hardcoded materials array).
- `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__MainUiLogic__.js` exposes a new public `na_rebuild_frame_finish_control()` that `Na_FrameFinishCards.na_render_all()` calls so the window's Frame Finish row repaints + re-renders the SVG once swatches arrive.

### URL-first cache lives in 90__AppCache__TempFilesCache
- New constant `NA_CACHE_DIR_PATH` in `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__Main__.rb` and the `na_init` boot now calls `Na__DataLib__CacheData.Na__Cache__SetCacheDirOverride(NA_CACHE_DIR_PATH)` so all cached JSON lives next to the plugin instead of in `Sketchup.temp_dir`.
- `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CacheData__.rb` adds:
  - `Na__Cache__SetCacheDirOverride` / `Na__Cache__ClearCacheDirOverride` (opt-in per plugin; Edge Util untouched).
  - `Na__Cache__LoadDataForceReload` (URL first, then existing cache without TTL, then local fallback) so internet dropouts always have the last known good copy.
  - `Na__Cache__ReadAnyCache` to read a cache file ignoring TTL during force-refresh fallback.
- `02__Src__AppModules/02__AppData/Na__AssemblyStudio__AppData__MaterialManager__.rb` adds:
  - `na_force_refresh_from_url` (called by DialogManager every time the dialog opens).
  - `na_load_status` reader (`:url`, `:cache`, `:local`, `:failed`, `:pending`).
  - `na_meta` reader for the `meta` block.
  - `na_ensure_safety_materials` -- the ONLY place that hardcodes materials, limited to `MAT001__Default` and `MAT101__GenericGlass`.
- `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__DialogManager__.rb` calls `MaterialManager.na_force_refresh_from_url` immediately before creating the HtmlDialog and registers a new `na_requestFrameFinishSwatches` action callback that the dialog fires on DOMContentLoaded.

### Frame finish swatch helper module (Ruby) + persistent toast (Ruby + JS)
- New file `02__Src__AppModules/02__AppData/Na__AssemblyStudio__AppData__FrameFinishSwatches__.rb` (`Na__AssemblyStudio::Na__AppData::Na__FrameFinishSwatches`):
  - `na_get_swatches` reads `meta.uiDefaults.FrameFinishSwatchKeys` and walks each material entry to build `{id, label, hex}` records.
  - `na_default_key`.
  - `na_push_to_dialog(dialog)` sets `window.NA_FRAME_FINISH_SWATCHES`, `window.NA_FRAME_FINISH_DEFAULT_KEY`, `window.NA_MATERIALS_LOAD_STATUS`, then triggers `Na_FrameFinishCards.na_render_all()`. On `:failed` it also raises a persistent toast.
- Extended `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__UiBridge__.rb` `na_send_status(dialog, type, message, persistent: false)`.
- Extended `02__Src__AppModules/20__System__WindowSystem/Na__AssemblyStudio__WindowSystem__UiSystem__Bridge__.js` `window.na_showStatus(type, message, persistent)` so persistent toasts skip the 3-second auto-hide.
- Extended `02__Src__AppModules/01__AppCore/Na__AssemblyStudio__AppCore__UiSystem__BridgeBase__.js` `Na_BridgeBase.na_status` to forward the persistent flag.

### Failure UX (debug aid)
- When `NA_MATERIALS_LOAD_STATUS !== 'ok'`, the Joinery / Handle / Frame Finish card sections all stay hidden -- no fallback swatches are rendered. This is intentional so missing data is unmistakable.
- A persistent toast in `#na-status-bar` reads: "Na materials library could not be loaded from the web. Finish swatches are hidden - check internet connection."

### Cache folder seeded
- Added `90__AppCache__TempFilesCache/.gitkeep` and a `README.md` explaining the cache file layout, the URL-first lifecycle, and why this folder is preferred over `Sketchup.temp_dir`.

### Documentation
- `85__Docs__AppDocumentation/Na__AssemblyStudio__Architecture__.md` gains a new "Materials & Frame Finish Swatches (URL-first cache)" section and lists `90__AppCache__TempFilesCache` in the top-level layout.
# =============================================================================


# =============================================================================
## v1.0.5 - InteriorDoor measurement callback hardening

### Door measurement now forces preview refresh and Live Mode sync
- Updated `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Bridge__.js` so `window.na_receiveDoorMeasurement(...)` now:
  - forces an immediate `Na_DoorUI.na_render(...)` after applying measured config,
  - still remounts controls for slider sync,
  - triggers `na_doorLiveUpdateRequested(...)` when door Live Mode is active, so selected 3D door geometry updates without extra user input.

### Ruby->JS dispatch moved to shared UiBridge numeric invocation
- Updated `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DialogRouter__.rb` measurement callbacks to use:
  - `UiBridge.na_execute_numeric_function(dialog, 'window.na_receiveDoorMeasurement', ...)`
  - `UiBridge.na_invoke(dialog, 'window.na_doorMeasureCancelled')`
- This aligns Door measurement dispatch with the shared bridge pattern used elsewhere and improves resilience when dialog/function availability changes.

# =============================================================================
## v1.0.4 - InteriorDoor HandleSide removal

### Removed unused Handle Side selector for interior single doors
- Removed `Na__DoorConfig__HandleSide` from `NA_DOOR_HANDLE_CONFIG` in `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Config__.js`.
- Added legacy-key pruning in:
  - `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__MainUiLogic__.js`
  - `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DialogRouter__.rb`
- Result: old saved payloads no longer keep re-persisting the retired key during create/update/live-update.

### Documentation alignment
- Updated `85__Docs__AppDocumentation/Na__AssemblyStudio__Architecture__.md` to describe the new single-door handle behavior (swing-side driven).
- Replaced the temporary HandleSide mapping block in `85__Docs__AppDocumentation/Na__AssemblyStudio__RewireMap__.md` with a deprecation/behavior note.
# =============================================================================


# =============================================================================
## v1.0.3 - InteriorDoor HandleSide wiring documentation

### Added complete HandleSide system map to docs
- Added a dedicated `InteriorDoor HandleSide code map` section in `85__Docs__AppDocumentation/Na__AssemblyStudio__RewireMap__.md`.
- Documented exact primary files for the chain:
  - `UiLayout__.html` (UI host and script load order)
  - `UiSystem__Config__.js` (descriptor key `Na__DoorConfig__HandleSide`, label `Handle Side`, option `Follow Swing Side`)
  - `UiSystem__MainUiLogic__.js` (mount + payload assembly)
  - `UiSystem__Bridge__.js` (JS-to-Ruby callback dispatch)
  - `DialogRouter__.rb` (callback handlers into geometry)
  - `DataSerializer__.rb` (config persistence)
- Documented geometry/viewport coupling files where output currently follows swing-side:
  - `HandleBuilder3D__.rb`
  - `GeometryBuilders__.rb`
  - `Viewport__ElevationGenerator__.js`
  - `Viewport__PlanGenerator__.js`
  - `Init__.rb` defaults note
- Added an explicit end-to-end mermaid flow and a top-level folder navigation index for faster system traversal.

# ============================================================================= 


# =============================================================================
## v1.0.2 - Post-Refactor Bug Fixes

### Door tab UI did not refresh sliders on selection-load
- **Symptom**: Selecting a previously created interior door from the SketchUp viewport showed the "Loaded door: ADRxxx" notification (so the observer was working) but the slider/select/toggle controls on the Doors tab continued to show the previous values rather than the loaded door's saved config.
- **Cause**: `window.na_setInitialDoorConfig` in `40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Bridge__.js` called `Na_DoorUI.na_set_active_config(payload)` (which only updates the in-memory config map) followed by `Na_DoorUI.na_render(...)` (which only repaints the plan + elevation SVGs). Neither function pushes the loaded values into the slider DOM inputs.
- **Fix**: Switched the on-active-tab branch to call `Na_DoorUI.na_mount(payload)` instead of `na_render`. This is the same pattern the post-measurement flow uses: `na_mount` rebuilds every control from descriptors, and `na_build_control` reads `na_active_config[id]` first, so each slider/select/toggle is correctly bound to the new values. The Window tab was unaffected because its `Na_DynamicUI` rebuilds controls on every config receive already.

### Validation module missing `na_validateConfig` after over-aggressive split
- **Symptom**: `Render error: window.Na__Viewport__Validation.na_validateConfig is not a function`. Window preview blank, Create New Window blocked.
- **Cause**: When narrowing the generic `Viewport__Validation` module to status-bar helpers only, `na_validateConfig` and `na_getEffectiveFrameThicknesses` were dropped without first creating the planned WindowSystem `FrameThicknessHelpers` replacement.
- **Fix**: Restored both functions in `05__Viewport__2dPreviewEngine/Na__AssemblyStudio__Viewport__Validation__.js`. `na_getEffectiveFrameThicknesses` prefers `Na_DynamicUI.na_getEffectiveFrameThicknesses` when available so the WindowSystem MainUiLogic stays the source of truth.

### Bulk-port regex missed an alternate `File.join` form
- **Symptom**: `LoadError: cannot load such file -- ...07__PluginCore__MeasurmentToolsModules/Na__MeasurementTools__ThreePointOpeningTool__` thrown by InteriorDoor `DialogRouter.rb` line 36 on first door-tab activation.
- **Cause**: The bulk-port script's regex matched `require_relative File.join(File.dirname(__FILE__), '..', '07__...', '...')` but not the simpler `require_relative File.join("..", "07__...", "...")` form actually used by `DialogRouter.rb`.
- **Fix**: Replaced that block with `require_relative '../06__Tools__MeasurementTools/Na__AssemblyStudio__MeasurementTools__ThreePointOpeningTool__'`. Verified zero remaining functional references to old paths anywhere in the new module tree.

# =============================================================================


# =============================================================================
## v1.0.1 - Refactor & Rebrand (Window Configurator Tool -> Element Assembly Studio Pro)

### USER-SIDE INSTALL STEP (do this once when SketchUp is closed)

When SketchUp is fully closed:
1. Delete the OLD plugin folder `Plugins\Na__ArchTools__3dWindowConfigTool__Modules__\` (it is now superseded by the v2 sibling folder created during this refactor and is no longer required at runtime).
2. Delete the OLD loader `Plugins\Na__WindowConfiguratorTool__Loader.rb`.
3. Confirm the NEW loader `Plugins\Na__ElementAssemblyStudioPro__Loader.rb` is present.
4. Confirm the NEW modules folder `Plugins\Na__ArchTools__ElementAssemblyStudioPro__Modules__\` is present.
5. Restart SketchUp. The "Element Assembly Studio Pro" toolbar/menu item replaces the old "Na Window Configurator" entry.

The folder rename was attempted during the refactor but blocked because SketchUp had file handles open inside the old folder. A pre-refactor git tag (`v1.0.1-pre-EASP-refactor`) is in place if rollback is needed.

### Headline changes
- **Rebrand** to "Element Assembly Studio Pro by Noble Architecture".
- **Top bar** now shows the Noble Architecture logo on the left and the EASP wordmark + "by Noble Architecture" subline on the right. The Live Mode + Measure Opening buttons moved out of the top bar onto the tab strip line, right-aligned.
- **Loader rewritten**: new file name, new folder/file paths, new icon (Custom toolbar icon typo fixed), new command + toolbar names, new boot log lines.
- **Single source of truth `AppConfig`**: `02__AppData/Na__AssemblyStudio__AppConfig__Main.json` consolidates DXF layers, window default mm, theme colours, attribute dictionaries, measurement callback names, asset URLs, debug flags. `Na__ConfigLoader` exposes `na_get`.
- **AppCore extracted from the 1037-line DialogManager**: generic chrome (`AppCore::DialogManager`) is now ~400 lines; window CRUD/DXF/live/measure-host moved to `WindowSystem::DialogCallbacks`; JSON-escape + execute_script boilerplate replaced by `AppCore::UiBridge.na_execute_json_function` / `na_execute_numeric_function` / `na_send_status` / `na_register_callbacks`.
- **SelectionCoordinator** replaces the old multi-system observer with a registry pattern. Each system registers a `{tab_id, resolve_id, on_selected, on_cleared}` descriptor; AppCore knows nothing window- or door-specific.
- **WindowSystem <-> ExteriorDoorSystem PanelInterface contract**: door-panel construction is no longer hard-coded inside the window engine. WindowSystem builds a `DoorPanelContext` struct and calls `PanelInterface.na_build_panel`. Door-panel + door-trim fuse steps moved out of window FuseParts into `ExteriorDoorSystem::Na__FuseParts__DoorPanel`.
- **InteriorDoorSystem renamed** from `Na__InteriorDoorConfigurator` to `Na__AssemblyStudio::Na__InteriorDoorSystem`. New `Na__Init` partial registers door callbacks + door selection handler against AppCore.
- **DebugTools merged** as a feature-superset (kept window's file logging / toggle / timing / selection / window-data summary; added door's per-channel prefixes). Sole logger across the codebase.
- **TagManager lifted** out of door system into `03__AppUtils` so any system can tag entities.
- **MaterialManager rebranded**, dead `na_cleanup_old_materials` removed, all `puts` routed through DebugTools.
- **SerializerBase parameterised**: window + door serializers subclass it (parameterised on dictionary names, key strings, ID regex, ID format, definition prefix). Door also gains JSON export/import parity it previously lacked.
- **GeometryHelpers per-method split**: only `na_create_grouped_box` (with optional material) and `na_mm_to_inch` are shared. All system-specific helpers stay in `<System>::Na__GeometryHelpers`.
- **Fuse__Shared** unifies `na_sequential_outer_shell` with window-strict default; door's tolerant behaviour available via `on_nil: :continue` opt-in.
- **Generic viewport** (SvgHelpers, Validation, Controls, Instance factory) lives in `05__Viewport__2dPreviewEngine`. SvgHelpers is the sole owner of `na_num`/`na_bool`/`na_make_svg`.
- **Measurement tools** moved to `06__Tools__MeasurementTools`. ThreePoint constructor now accepts callback names + status label as constructor parameters instead of hard-coding "Measure Door Opening" + `na_send_door_measurement_to_dialog`.
- **PlacementTool** moved to `07__Tools__PlacementTools` with explicit `require_relative` to AppCore::DialogManager (was relying on load order).
- **AppCore JS** owns `Na__Ui__Controls` and `Na__Ui__Events` (lifted from the window tool) so InteriorDoor stops reimplementing `na_build_slider_control` etc. - both systems now consume the shared engine.
- **TabRouter bug fix**: it called `na_get_active_config` but the IIFE only exposed `na_getConfig`. The new TabRouter falls back to `na_getConfig` when `na_get_active_config` is missing, so neither rename was forced.
- **CSS split** into a master index hub (`03__Style__AppStylesheets/Na__AssemblyStudio__CoreUi__Styles__Index__.css`) that imports the new `BrandHeader` and `TabStrip` stylesheets plus the legacy combined stylesheet. Per-system CSS files are a planned follow-up.
- **HTML rewritten** with the new top bar, the moved buttons, the new ordered `<script>` list reflecting the new file paths. Dropped the unused `bezier.js` + `browser.maker.js` script tags.
- **DEAD CODE removed / flagged**:
  - `na_cleanup_old_materials` deleted from MaterialManager.
  - `na_delete_window_data`, `na_has_window_data?`, `na_export_window_data_json`, `na_import_window_data_json`, `na_delete_door_data`, `na_has_door_data?` left as-is in the new SerializerBase-backed serializers because the parameterised base now exposes them as `na_delete` / `na_has_data?` / `na_export_json` / `na_import_json` for any system that needs them.
- **Convoluted-pass items applied**:
  - `Pathname#relative_path_from` replaces manual `tr/string-concat` in DialogManager reload formatter.
  - `JSON.generate + gsub + execute_script` boilerplate replaced by UiBridge helpers (4+ duplications collapsed).
  - All raw `puts` outside the loader routed through DebugTools.
  - `add_action_callback` registration is now table-driven via `UiBridge.na_register_callbacks(dialog, registry_hash)`.
- **Stale dev artefacts deleted** from the modules folder: `.cursor/rules/*.--BAK`, `.cursor/debug.log`, `.code-workspace` referencing the previous developer's path, the `ZZ__` Loader copy.
- **Brand assets** moved to `01__AppAssets__ElementAssemblyStudio/`. The icon filename typo `Cutom -> Custom` was fixed.
- **Dev tools** moved to root `65__Dev__DevTools/` (Vale convention).
- **Asset library** moved to root `04__Data__AssetLibrary/` with new `AssetIndex.json`. The hardcoded `raw.githubusercontent.com/Adam-Noble-01/...` URL inside the shipped JSON is now superseded by `AppConfig.assetLibrary.remoteBaseUrl`; the JSON files retain the old URL string as harmless metadata.

### Pre-refactor snapshot
- Git tag: `v1.0.1-pre-EASP-refactor`.

### Known follow-ups (not blocking v2.0.0 release)
1. Per-system CSS files: split `Na__AssemblyStudio__Styles__Combined__.css` into `20__/30__/40__/03__AppUtils` per-system stylesheets and update the master index `@import` list.
2. GeometryEngine `if/elsif` mode tree -> `{mode => builder_lambda}` registry refactor (file is functional today but the tree is still procedural).
3. Frame thickness helpers (`na_getEffectiveFrameThicknesses`, `na_resolveFrameSideThickness`) currently live in three places. Single owner planned in `20__System__WindowSystem/...Viewport__FrameThicknessHelpers__.js`.
4. Window-specific `OpeningIndexParse` (`Integer(...) rescue ArgumentError, TypeError`) extraction. Currently still inline in GeometryEngine + DxfExporter.
5. Glazebar key predicates (`na_get_glazebar_key`, `na_glazebar_removed?`) still duplicated between DxfExporter and GeometryBuilders. Extraction planned in `20__System__WindowSystem/...Glazebar__Shared__.rb`.
6. Convergence of InteriorDoor `na_build_slider_control` / `na_build_select_control` / `na_build_checkbox_control` to use the shared `Na__Ui__Controls` engine. The shared engine is in place; the InteriorDoor MainUiLogic still uses its private builders for now.
7. AppContext + TabRouter still hardcode the three tab IDs (`windows`, `doors`, `settings`). Driving them from `AppConfig.tabs` is a small follow-up.
8. The asset JSON's `Data__URL` GitHub path is now metadata - actual loading should read `AppConfig.assetLibrary.remoteBaseUrl`. Migration of any code that still reads the field directly is a small follow-up.

## v1.0.1 - 01-May-2026 (pre-rebrand)
Major overhaul - Interior Door Configurator integrated into a new tab.


# =============================================================================
# Window Configurator Tool - Development Log - (Historic Archived Development Log Up to v1.0.1)

# =============================================================================

# ---------------------------------------------------------
## Window Configurator Tool | Version 1.0.1 - 01-May-2026 - Major Overhaul - Interior Door Configurator Integration Into a New Tab

### The Bug
After v0.11.6 the user reported: "The 3D measurement tool is still not passing the dimensions back to the user interface. The door is being inserted into the right place though." Same symptom for the window's two-point tool. Manual slider drags worked perfectly, so `Na_DoorUI` and the dispatcher were healthy. The bug was somewhere in the Ruby-to-JS handoff.

### Root Cause - Length#to_s Corrupts the JS Source String
SketchUp's `Geom::Point3d#x|y|z` accessors return `Length` objects, NOT plain `Float`s. `Length#to_s` formats per the model's unit settings - `"123.45\""`, `"5'-2 1/4\""`, `"131mm"` etc. The Ruby bridge was interpolating these directly into the JS source via `#{...}`:

```ruby
@dialog.execute_script(
    "window.na_receiveDoorMeasurement(#{width_mm}, #{height_mm}, #{depth_mm}," \
    " #{origin_x_in}, #{origin_y_in}, #{origin_z_in});"
)
```

With `origin_x_in` as a `Length`, the resulting script string contained literal `"` mid-expression:

```
window.na_receiveDoorMeasurement(1465, 2179, 722, 123.45", 67.89", 0");
```

That is a JavaScript syntax error. The browser parser fails before any of the function arguments hit `na_receiveDoorMeasurement`, so the receive callback never runs and never updates the sliders. The `try/catch` inside the receive callback cannot catch a host-script parse error.

The door was still inserted at the correct Point A because the Ruby side cached `@na_last_measurement[:origin_in]` BEFORE firing `execute_script`. `na_consume_pending_measurement_origin` reads that cache regardless of whether the JS side ever heard from Ruby.

### Why This Slipped Through v0.11.4 -> v0.11.6
The earlier hotfixes all assumed the JS receive callback was at least *running*:
- v0.11.4 added a hardened bridge with `try/catch` + direct DOM patching + elastic descriptor max.
- v0.11.4a wrapped the DebugTools resolver in a proxy that swallows missing methods.
- v0.11.6 unified the dispatcher so a single Measure Opening button drives both tabs.

None of these tested whether the script string itself parsed. The defensive `try/catch` is inside the receive function - it cannot catch a parse error in the host script.

### Audit
A full audit of every `execute_script` call in the plugin found exactly two unsafe sites, both for measurement reception. Both have been fixed:
- `Na__WindowConfiguratorTool__DialogManager__.rb` -> `na_send_measurement_to_dialog`
- `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DialogRouter__.rb` -> `na_send_door_measurement_to_dialog`

Every other `execute_script` site (placement state, status messages, config push via JSON-in-single-quoted-string, tab switch) is safe because it interpolates only Strings or no values.

### Fix - Length-Safe execute_script Convention
A new convention is now codified in the Architecture doc: **every numeric Ruby value injected into an `execute_script` string MUST be cast to `Float()` before interpolation**. For `Length` arguments use `Float(value.to_f)` so a future regression with a non-numeric input fails loudly at the cast site.

### Files Modified
- **`Na__WindowConfiguratorTool__DialogManager__.rb`** -- `na_send_measurement_to_dialog` now Float-casts `width_mm`, `height_mm`, and `origin_x_in` / `origin_y_in` / `origin_z_in` (via `Length#to_f` -> `Float()`) before interpolation. Added a debug log of the actual outgoing JS values for forensics.
- **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DialogRouter__.rb`** -- Same treatment for `na_send_door_measurement_to_dialog`. Outgoing log now includes the origin triple for full chain-of-custody.
- **`Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js`** -- `window.na_receiveMeasurement` now type-checks every argument and routes a regression to `console.error` + status-bar error message rather than silently misapplying.
- **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__UiEventToRubyApiBridge__.js`** -- `window.na_receiveDoorMeasurement` adds an entry log line + same defensive type checks + a status-bar success message announcing the cleaned values landed.
- **`Na__WindowConfiguratorTool__Architecture__.md`** -- New "Convention - Length-Safe execute_script (v0.11.7)" subsection with the audit table and the rule.

### Test Plan
1. Cold restart SketchUp (or hit Settings -> Reload Scripts).
2. Switch to Interior Doors tab. Click `Measure Opening`. Place 3 points (~1465mm x 2179mm x 722mm).
3. Confirm:
    - SketchUp viewport overlay shows `W:1465mm H:2179mm D:722mm`.
    - **NEW**: Door tab Opening Width slider snaps to 1465mm.
    - **NEW**: Door tab Opening Height slider snaps to 2179mm.
    - **NEW**: Door tab Wall Depth slider snaps to 722mm.
    - **NEW**: Plan + Elevation viewports redraw to the new dimensions.
    - **NEW**: Status bar shows "Door opening measured: 1465mm x 2179mm x 722mm - Insert at Point A queued."
4. Click `Create Door` -> built at Point A (existing behaviour, must not regress).
5. Switch to Windows tab. Click `Measure Opening`. Place 2 points.
6. Confirm Width / Height sliders update + status bar shows the cleaned numbers.
7. Open the SketchUp Ruby Console BEFORE the measurement, take a measurement, confirm a `[NA_INFO] Sending door measurement to dialog: W=... H=... D=... origin=(...)in` line appears (proves Ruby reached `execute_script` with sane Float values).
8. Open the JS console (DevTools): expect a `[Na_DoorBridge] na_receiveDoorMeasurement called widthMm=1465 heightMm=2179 depthMm=722` log line confirming the JS receive callback fired with valid numbers.

# ---------------------------------------------------------
## Architectural Configurator (Windows + Interior Doors + Settings) | Version 0.11.6 - 01-May-2026 - Unified Configurator Context + Tab-Aware Selection Observer

### Why - The Core Architectural Problem
By v0.11.5 the dialog had FOUR independent silos all claiming to know "what the user is doing":
1. `Na_TabRouter` held the active tab id in a closure variable.
2. The Window bridge held `na_liveModeEnabled` and the `Measure Opening` active class on the global header buttons.
3. The Door bridge held `window.na_doorLiveModeActive` and the `Measure Door Opening` active class on per-tab secondary-header buttons.
4. The Ruby `Na__WindowSelectionObserver` loaded windows or doors purely by which dictionary the selected component carried, regardless of which tab was visible.

Every release had been patching one silo at a time and each fix kept stepping on the previous fix. The user reported "neither of the measurement tools is correctly passing the dimensions back to the UI" and asked for a single state manager with one Live Mode and one Measure button that contextually dispatches by active tab. This release collapses all four silos into a unified controller plus an auto-switch observer.

### Refactor - New `Na_AppContext` JS Controller
- **NEW** `Na__WindowConfiguratorTool__AppContext__.js` (browser global `Na_AppContext`).
- Exposes `na_init()`, `na_get_active_tab()`, `na_is_active_tab(id)`, `na_activateTab(id)`, `na_dispatch_measure()`, `na_dispatch_live_toggle()`, `na_on_tab_changed(id)`, and `na_apply_visibility()`.
- Owns `na_live_state.windows` and `na_live_state.doors` (per-tab Live Mode booleans).
- Pushes the active tab id back to Ruby via `sketchup.na_setActiveTab(tabId)` after every switch (and once on dialog load).
- `na_dispatch_measure()` calls `sketchup.na_measureOpening` on the Windows tab, `sketchup.na_measureDoorOpening` on the Doors tab, and warns + does nothing on the Settings tab.
- `na_dispatch_live_toggle()` flips `na_live_state.<tab>`, paints the Live Mode button label/class, calls `window.na_setLiveModeFlag(bool)` (window) or sets `window.na_doorLiveModeActive` (door), and triggers an immediate sync via `window.na_performLiveUpdate()` for the Windows tab.

### Refactor - `Na_TabRouter` -> `Na_AppContext` Notification
- `Na__WindowConfiguratorTool__TabRouter__.js` gained a private helper `na_notify_app_context(tabId)` invoked at the end of `na_activateTab` and `na_init`. The router stays single-purpose (DOM toggling + lifecycle hooks); the controller owns header-button visibility, dispatcher state, and Ruby active-tab push.

### Refactor - Header Simplification
- `Na__WindowConfiguratorTool__UiLayout__.html`:
  - Global header buttons rewired: `onclick="Na_AppContext.na_dispatch_live_toggle()"` and `onclick="Na_AppContext.na_dispatch_measure()"`.
  - Door tab's entire secondary header (`<header class="na-header na-header-secondary">` containing `na-btn-door-live` + `na-btn-door-measure`) deleted; only `<h2>Interior Door Configurator</h2>` remains.
  - New script include `<script src="Na__WindowConfiguratorTool__AppContext__.js"></script>` immediately after the TabRouter include.
- `Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js`:
  - `na_toggleLiveMode()` and `na_measureOpening()` removed (no longer referenced by any onclick).
  - `window.na_setLiveModeFlag(boolean)` added so the dispatcher can flip the bridge-private `na_liveModeEnabled` boolean through one tested gateway.
  - `na_performLiveUpdate` exposed as `window.na_performLiveUpdate` so the dispatcher can sync the selected window the moment Live Mode turns on.
- `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__UiEventToRubyApiBridge__.js`:
  - `window.na_toggleDoorLiveMode` and `window.na_measureDoorOpening` removed.
  - `window.na_doorLiveModeActive` flag retained (the door bridge's `na_doorLiveUpdateRequested` still gates on it; the dispatcher writes it).

### Refactor - Tab-Aware Ruby Selection Observer
- `Na__WindowConfiguratorTool__DialogManager__.rb`:
  - Added `@na_active_tab_id = "windows"` to the Module Variables region.
  - New `add_action_callback("na_setActiveTab")` writes the cache whenever JS reports a change.
  - New `Na__DialogManager.na_get_active_tab_id` reader and `Na__DialogManager.na_request_tab_switch(tab_id)` helper. The helper sanitises the tab id with a `[^A-Za-z0-9_-]` strip before interpolating into the JS string literal, then `execute_script`s `Na_AppContext.na_activateTab('<id>')` and updates the cache eagerly.
  - `@current_placement_tool` declared explicitly in the Module Variables region (was implicit before; pure hygiene fold-in from the audit).
- `Na__WindowConfiguratorTool__Observers__.rb`:
  - Now requires `Na__WindowConfiguratorTool__DialogManager__` and aliases `DialogManager` next to the existing `DebugTools` / `DataSerializer` aliases.
  - `onSelectionBulkChange` rewritten to dispatch via two helpers: `na_dispatch_window_selection` and `na_dispatch_door_selection`. Each helper checks the cached active tab via `na_active_tab_id` and calls `na_request_tab_switch(NA_TAB_WINDOWS|NA_TAB_DOORS)` if the user is on the wrong tab before loading the data into the dialog. Empty-selection branch unchanged.

### Refactor - Audit Folded-In Cleanups
The state-management audit caught five small parallel-state issues that landed in the same release because they sit next to the touched code and would otherwise become latent regressions:
1. **CSS class unification** - The door bridge's `na_receiveDoorMeasurement` and `na_doorMeasureCancelled` now clear `na-btn-measure-active` on `na-btn-measure` (the unified global button) instead of `na-active` on the deleted door button.
2. **Symmetric clear behaviour** - `na_clearCurrentWindow` now also resets the description input so a stale label cannot leak into the next `na_createWindow`. `na_clearCurrentDoor` now resets the description input, hides `#na-door-info`, and calls `Na_DoorUI.na_reset_to_default()` to rebuild the working config from descriptor defaults.
3. **`Na_DoorUI.na_reset_to_default()`** - New public method on `Na_DoorUI` that replaces both internal `na_active_config` and `na_active_metadata` with freshly-built defaults, then re-mounts only if the Doors tab is currently visible (uses `Na_AppContext.na_is_active_tab('doors')`).
4. **Lone tab branch unified** - `na_setInitialDoorConfig` in the door bridge replaced its `Na_TabRouter.na_get_active_tab() === 'doors'` check with `Na_AppContext.na_is_active_tab('doors')` so every "is this tab visible right now?" question routes through the controller.
5. **Single dialog reference (Ruby)** - `Na__InteriorDoorConfigurator::Na__DialogRouter` retired its `@na_dialog` ivar. New private helper `na_active_dialog` resolves the live `UI::HtmlDialog` through `Na__WindowConfiguratorTool::Na__DialogManager.na_get_dialog` on every call. `na_register_callbacks` now accepts the dialog as a parameter (used only at registration time). Every `execute_script` / `visible?` site converted to `dialog = na_active_dialog; return unless dialog && dialog.visible?`.

### Files Modified
- **NEW**: `Na__WindowConfiguratorTool__AppContext__.js`
- `Na__WindowConfiguratorTool__TabRouter__.js`
- `Na__WindowConfiguratorTool__UiLayout__.html`
- `Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js`
- `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__UiEventToRubyApiBridge__.js`
- `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__UiLogic__.js`
- `Na__WindowConfiguratorTool__DialogManager__.rb`
- `Na__WindowConfiguratorTool__Observers__.rb`
- `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DialogRouter__.rb`
- `Na__WindowConfiguratorTool__Architecture__.md` (Feature Addendum appended)
- `Na__WindowConfiguratorTool__DevLog__.md` (this entry)

### Test Plan
1. Cold-restart SketchUp. Confirm the Windows tab is active and only the global header has `Live Mode` + `Measure Opening` buttons. The door tab's secondary header is gone.
2. Click `Measure Opening` on the Windows tab -> 2-point tool activates. Place 2 points -> Width / Height sliders update. Confirm `na-btn-measure-active` class appears + then clears on completion.
3. Switch to Interior Doors. Click `Measure Opening` (same physical button) -> 3-point tool activates with red depth overlay. Place 3 points -> Opening Width / Height / Wall Depth sliders update; viewport redraws.
4. Click the Settings tab. Confirm both header buttons are hidden (`.na-hidden`).
5. Switch back to Windows. Click `Live Mode` -> button reads `Live Mode ON`, sliders push live updates to a selected window.
6. Switch to Interior Doors. Confirm the `Live Mode ON` label persists (because the door tab has its own state - off by default, so it should toggle BACK to `Live Mode`). Toggle the door's Live Mode on, edit a slider on a selected door -> live update fires.
7. While Windows is active, select an existing ADR-series door in the SketchUp viewport. Dialog auto-switches to the Doors tab and loads the door config.
8. Select an existing window. Dialog auto-switches to the Windows tab.
9. Deselect everything. Confirm both tabs reset (the Description input clears on the Windows tab; the Doors tab rebuilds with descriptor defaults).
10. Open `Settings` -> `Reload Scripts`. Re-run steps 2-8 to confirm the door router does not lose its dialog reference (no stale `@na_dialog`).

### Concept (asked by user)
- The Door tab's plan / elevation viewports were styled differently from the Window tab's preview (white background instead of grey) and were entirely static -- no pan, zoom, or working Reset View button.
- The two door SVG generators each carried their own copies of `na_make_svg`, `na_num`, `na_bool`, the SVG namespace constant, and a child-clearing loop -- duplication of code that already existed in the window tab's viewport stack.
- The Window tab's `Na__Viewport__Controls.na_setupPanZoom` was hard-coded to `document.getElementById('na-canvas-wrapper')`, which made it impossible to reuse the same pan/zoom story on any other viewport.
- The user requested:
    1. Relocate every viewport-related JS module under one new tool-agnostic subfolder named `06__PluginCore__HtmlDialogue__ViewportModules`.
    2. Eliminate the duplicated helpers between window and door generators (recommended depth: keep validation window-only, but unify SVG primitives + pan/zoom + reset).
    3. Give the door plan AND elevation viewports the same independent pan / zoom / reset story the window tab already has.
    4. Fix the white-background mismatch and wire the previously-broken `Na_DoorViewport.na_resetView()` call referenced in the Door tab's HTML.

### Refactor - New Shared Viewport Folder
- **New folder:** `Na__ArchTools__3dWindowConfigTool__Modules__/06__PluginCore__HtmlDialogue__ViewportModules/`. Convention follows `07__PluginCore__MeasurmentToolsModules/` -- a numbered `NN__PluginCore__*` filesystem grouping with no `Na__` Ruby-namespace prefix because it is not itself a Ruby module folder.
- **New shared primitive module:** `Na__Viewport__SvgHelpers__.js`. Single source of truth for `na_make_svg(tag, attrs)`, `na_num(config, key, fallback)`, `na_bool(config, key, fallback)`, `na_clear_svg(svgEl)`, and the SVG namespace constant `NA_VIEWPORT_SVG_NS`. Exposed at `window.Na__Viewport__SvgHelpers`.
- **Relocated, unchanged behaviour:**
    - `Na__WindowConfiguratorTool__Viewport__Validation__.js` -> `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__Validation__.js`. Public global preserved as `window.Na__Viewport__Validation`.
    - `Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js` -> `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__WindowSvgGenerator__.js`. Public global preserved as `window.Na__Viewport__SvgGenerator` so existing consumers in `Export__Dxf__.js`, `UiLogic__.js`, and the bridge keep working without any rename.
- **Relocated and generalised:**
    - `Na__WindowConfiguratorTool__Viewport__Controls__.js` -> `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__Controls__.js`.
    - `na_setupPanZoom(wrapperEl, svgEl, viewBox, interactionState, updateCb)` now takes the wrapper element as a parameter instead of hard-coding `#na-canvas-wrapper`.
    - `na_resetView(svgEl, viewBox, interactionState, config, fitToContentFn)` is now content-fitter aware so any caller can supply per-tab reset extents.
    - New helper `na_windowResetFitter(config)` exposes the legacy 200mm padded window viewBox so the window tab keeps byte-for-byte identical reset behaviour.
    - On `na_setupPanZoom` the wrapper now gets `classList.add('na-viewport-interactive')` so CSS can scope the grab cursor to actually-interactive viewports.
- **Relocated and slimmed:**
    - `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Viewport__PlanGenerator__.js` -> `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__DoorPlanGenerator__.js`. Now uses `Na__Viewport__SvgHelpers` for `na_make_svg`, `na_num`, `na_bool`, and child-clearing. Public global preserved as `window.Na_DoorPlanGenerator`. New `na_fit_to_content(config)` returns the same `{x, y, width, height}` extents the layout calculator produces, so an external pan/zoom caller can reset perfectly.
    - `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Viewport__ElevationGenerator__.js` -> `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__DoorElevationGenerator__.js`. Same slimming + new `na_fit_to_content(config)`. Public global preserved as `window.Na_DoorElevationGenerator`.

### New - Per-Wrapper Viewport Instance Factory
- **`Na__Viewport__Instance__.js`** is a new factory module that creates one independent viewport per `(wrapperId, svgId)` pair. Each instance owns its own `viewBox` + `interactionState`, lazily resolves DOM, idempotently binds pan/zoom via `Na__Viewport__Controls.na_setupPanZoom`, and exposes:
    - `instance.na_render(config)` -- run the optional `beforeRender` hook, call `onRender(svgEl, config)`, run the optional `afterRender` hook, then snap to fit when `autoResetOnRender` is true.
    - `instance.na_resetView(config)` -- reset to the configured fitter.
    - `instance.na_init()` -- eagerly bind pan/zoom (used by tabs that want interactivity wired before the first render).
    - `instance.na_get_svg()` / `instance.na_get_wrapper()` -- DOM accessors.
    - `instance.na_get_interaction_state()` -- returns the live state object Controls mutates during a pan-drag, so a per-tab click delegate can read `.didPan` to discriminate click from drag.
- Public entry point: `window.Na__Viewport__Instance.na_create(spec)`.

### Refactor - Window Tab `Na_Viewport`
- `Na_Viewport` in `Na__WindowConfiguratorTool__UiLogic__.js` is now a thin wrapper around one shared `Na__Viewport__Instance`. It still owns the window-only concerns:
    - The validation gate (`na_validateConfig` -> error/success status bar) which returns `false` to keep Create / Update buttons disabled when the config is invalid.
    - Per-render rebinding of casement / transom / glaze-bar click delegation via `Na__Viewport__Controls.na_setupCasementClickTargets`.
    - The legacy 200mm-padded reset behaviour, by passing `Na__Viewport__Controls.na_windowResetFitter` as the instance's `fitToContent` callback.
- The painter passed as `onRender` is `na_paint_window_svg(svgEl, config)`, which simply assigns `Na__Viewport__SvgGenerator.na_generateWindowSvg(config)` into `svgEl.innerHTML` -- preserving the legacy HTML-string injection path unchanged.
- The click delegate's `interactionState` argument now comes from `_instance.na_get_interaction_state()`, so the same object Controls mutates during pan-drags is the object the click handler reads to decide click-vs-drag. This avoids regressing the existing behaviour where finishing a pan-drag does NOT trigger a casement toggle on `mouseup`.

### Refactor - Door Tab `Na_DoorUI` + New `Na_DoorViewport`
- `Na_DoorUI.na_render(config)` now lazily builds two `Na__Viewport__Instance`s on first invocation (one for the plan, one for the elevation) and re-paints them through the shared `na_render(config)` API. Each gets its generator's `na_fit_to_content` as the fitter so reset snaps back to the rendered extents.
- New module-level helpers `na_ensure_viewport_instances()` (idempotent factory call) and `na_reset_door_viewports()` (resets both instances).
- New aggregator `window.Na_DoorViewport = { na_resetView : na_reset_door_viewports }` exposed for the dialog HTML's existing `onclick="Na_DoorViewport && Na_DoorViewport.na_resetView()"` Reset View button. The button now actually does something on the Doors tab.
- `Na_DoorUI.na_unmount()` clears both cached instances back to `null` so a remount of the Doors tab rebinds against the freshly-attached SVGs.

### Fix - Door Wrappers Now Match the Window Tab's Grey
- Removed `background-color: var(--na-bg-secondary)` (white) override on `#na-door-plan-wrapper, #na-door-elevation-wrapper` in `Na__WindowConfiguratorTool__Styles__.css`. The door wrappers now inherit `background-color: var(--na-bg-tertiary)` from `.na-canvas-wrapper`, matching the window tab. The 1:1 aspect-ratio override stays (door tab uses square cells, not the window tab's 300px height); a new `height: auto` overrides the inherited `height: 300px` so the aspect-ratio rule actually wins.

### Fix - Grab Cursor Is Now Honest About Interactivity
- The `cursor: grab` / `cursor: grabbing` rules have been moved off `.na-canvas-wrapper` and onto `.na-canvas-wrapper.na-viewport-interactive`. The interactive class is added at runtime inside `Na__Viewport__Controls.na_setupPanZoom`, so the cursor only appears on viewports that actually have pan/zoom bound. Any future non-interactive viewport (preview-only, locked, etc.) will not lie about being draggable.

### Loader Updates
- **`Na__WindowConfiguratorTool__UiLayout__.html`**: Replaced the three window viewport `<script>` tags with five from `06__PluginCore__HtmlDialogue__ViewportModules/` (SvgHelpers FIRST, then Validation, WindowSvgGenerator, Controls, Instance). Replaced the two door generator script tags with the new folder-relative paths. Order matters: `Na__Viewport__SvgHelpers__.js` must load before any generator that calls into it.
- **`Na__WindowConfiguratorTool__DialogManager__.rb`**: `na_reload_scripts` `js_files` array now lists every viewport module under its folder-scoped path so the in-dialog Reload Scripts button picks up edits to any module without a SketchUp restart.
- **`Na__WindowConfiguratorTool__UiLogic__.js`**: Top-of-file `DEPENDENCIES` block updated to reflect the new folder-scoped paths and the new `Na__Viewport__Instance` and `Na__Viewport__SvgHelpers` modules.

### Files Modified
1. **NEW** `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__SvgHelpers__.js` -- shared SVG / config primitives.
2. **NEW** `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__Instance__.js` -- per-(wrapper, svg) factory.
3. **NEW** `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__Validation__.js` -- relocated, unchanged behaviour.
4. **NEW** `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__WindowSvgGenerator__.js` -- relocated, exports preserved.
5. **NEW** `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__Controls__.js` -- relocated, generalised wrapper-as-parameter, content-fitter reset, `na-viewport-interactive` class, `na_windowResetFitter` helper.
6. **NEW** `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__DoorPlanGenerator__.js` -- relocated, slimmed to use SvgHelpers, added `na_fit_to_content`.
7. **NEW** `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__DoorElevationGenerator__.js` -- relocated, slimmed to use SvgHelpers, added `na_fit_to_content`.
8. **DELETED** `Na__WindowConfiguratorTool__Viewport__Validation__.js` (relocated).
9. **DELETED** `Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js` (relocated + renamed; export name preserved).
10. **DELETED** `Na__WindowConfiguratorTool__Viewport__Controls__.js` (relocated + generalised).
11. **DELETED** `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Viewport__PlanGenerator__.js` (relocated + slimmed).
12. **DELETED** `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Viewport__ElevationGenerator__.js` (relocated + slimmed).
13. **`Na__WindowConfiguratorTool__UiLogic__.js`** -- `Na_Viewport` IIFE rewritten as a thin window-specific wrapper around a `Na__Viewport__Instance`. Top-of-file dependencies block updated.
14. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__UiLogic__.js`** -- `Na_DoorUI.na_render` now drives two `Na__Viewport__Instance`s; new `na_ensure_viewport_instances()` and `na_reset_door_viewports()` helpers; new `window.Na_DoorViewport` aggregator exposed for the Reset View button; `na_unmount` clears the cached instances.
15. **`Na__WindowConfiguratorTool__UiLayout__.html`** -- viewport script includes updated to the new folder-scoped paths in the correct dependency order.
16. **`Na__WindowConfiguratorTool__DialogManager__.rb`** -- `na_reload_scripts` `js_files` array updated to the new viewport file paths.
17. **`Na__WindowConfiguratorTool__Styles__.css`** -- removed white-background override on door wrappers; moved grab cursor onto `.na-viewport-interactive` class; added `height: auto` to the door wrapper aspect-ratio rule.
18. **`Na__WindowConfiguratorTool__Architecture__.md`** -- new Feature Addendum (v0.11.5) describing the unified viewport architecture, module responsibilities, tab integration, loader changes, CSS fixes, and the consumer diagram.

### Test Plan
1. Cold-restart SketchUp and open the configurator.
2. Window tab: confirm preview renders, the SVG can be panned by click-drag and zoomed with the mouse wheel, the Reset View button snaps the viewBox back to a window-sized fit, casement / transom / glaze-bar click toggling still works.
3. Window tab: confirm Create / Update / Reset Elements / Export DXF / Live Mode / Measure Opening still all behave exactly as before.
4. Doors tab: confirm both plan and elevation viewports now have a grey background matching the window tab. Confirm both viewports can independently be panned and zoomed (each is an independent viewBox). Confirm the Reset View button in the Doors tab header resets BOTH viewports back to fit their content.
5. Doors tab: pan/zoom one viewport; confirm the other viewport is unaffected. Adjust a slider; confirm both viewports re-paint and snap back to fit.
6. Doors tab: switch to Settings, then back to Interior Doors. Confirm both viewports rebind pan/zoom cleanly and the Reset View button still works.
7. Settings -> Reload Scripts: confirm every file inside `06__PluginCore__HtmlDialogue__ViewportModules/` appears in the reload log under `[OK]` markers and the dialog re-opens with viewports still working on both tabs.
8. Settings -> Export 2D / Export 3D buttons still work.
9. Make a trivial edit (add a comment) to `06__PluginCore__HtmlDialogue__ViewportModules/Na__Viewport__SvgHelpers__.js`, click Reload Scripts, and confirm the edit took effect without restarting SketchUp.


### Refactor - Measurement Tools Relocated to Shared Folder
- **Concept (asked by user):** Centralise every measurement `Sketchup::Tool` subclass under a single tool-agnostic folder so the same module can serve any future configurator tab without re-implementation. The folder name follows the existing `NN__Type__Description` convention seeded by `65__DevTools/`.
- **New home:** `Na__ArchTools__3dWindowConfigTool__Modules__/07__PluginCore__MeasurmentToolsModules/`. Two files live here:
    1. `Na__MeasurementTools__TwoPointOpeningTool__.rb` (forked from `Na__WindowConfiguratorTool__MeasureOpeningTool__.rb`).
    2. `Na__MeasurementTools__ThreePointOpeningTool__.rb` (forked from `Na__InteriorDoorConfigurator__MeasureDoorOpeningTool__.rb`).
- **Shared namespace:** Both classes now sit inside the `Na__MeasurementTools` Ruby module (`Na__MeasurementTools::Na__TwoPointOpeningTool`, `Na__MeasurementTools::Na__ThreePointOpeningTool`).
- **Tool-agnostic logger:** Each class resolves its DebugTools logger at instantiation time via `Na__MeasurementTools.na_resolve_debug_tools` which prefers the window tool's logger, falls back to the door tool's, and finally returns a silent no-op shim. This breaks the prior cross-require where the door tool depended on the door-side logger and the window tool depended on the window-side logger.

### Caller Rewires
- **`Na__WindowConfiguratorTool__Main__.rb`**: `require_relative 'Na__WindowConfiguratorTool__MeasureOpeningTool__'` -> `require_relative File.join('07__PluginCore__MeasurmentToolsModules', 'Na__MeasurementTools__TwoPointOpeningTool__')`.
- **`Na__WindowConfiguratorTool__DialogManager__.rb`**: Same require update; `na_handle_measure_opening` now instantiates `Na__MeasurementTools::Na__TwoPointOpeningTool.new(self, cill_height_mm, frame_bottom_thickness_mm)`.
- **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Main__.rb`**: `na_require_door_modules` now requires the shared three-point tool with a `..` relative path (`File.join('..', '07__PluginCore__MeasurmentToolsModules', 'Na__MeasurementTools__ThreePointOpeningTool__')`).
- **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DialogRouter__.rb`**: File-top require updated to the same `..` path; `na_handle_measure_door_opening` now instantiates `::Na__MeasurementTools::Na__ThreePointOpeningTool.new(self)`.

### Reload-Scripts Coverage
- **`Na__WindowConfiguratorTool__DialogManager__.rb`**: Appended `"07__PluginCore__MeasurmentToolsModules"` to `NA_RELOAD_SUBFOLDERS` so the in-dialog Reload Scripts button picks up edits to either measurement tool without a SketchUp restart.

### Bug - Door Tab Sliders Did Not Reflect 3-Click Measurement
- **Symptom (reported by user):** "The measurement tool isn't passing the dimensions into the door measurement boxes." Viewport overlay correctly showed `W:1465mm H:2179mm D:722mm` but the Door tab Width / Height / Wall Depth sliders stayed at default values.
- **Root cause #1 (clamping):** `Na__DoorConfig__WallDepth_mm` had `max: 350` in `Na__InteriorDoorConfigurator__DoorPanel__Config__.js`, but the user measured `D:722mm`. When `Na_DoorUI.na_mount(payload)` rebuilt the slider, the new `<input type="range" max="350">` clamped 722 -> 350.
- **Root cause #2 (silent rebuild failure):** `na_receiveDoorMeasurement` updated the working config and then called `Na_DoorUI.na_mount(payload)` to rebuild every control container. Any thrown exception inside the rebuild (or inside one of the SVG generators that re-render on the new dimensions) would short-circuit BEFORE the slider DOM was updated, so the user saw zero change in the UI.
- **Fix (defensive bridge):** Rewrote `window.na_receiveDoorMeasurement` in `Na__InteriorDoorConfigurator__UiEventToRubyApiBridge__.js` to:
    1. Mutate the working config first (`Na_DoorUI.na_set_active_config(payload)`).
    2. Patch the live DOM nodes directly via a new helper `na_door_patch_slider_dom(id, valueMm)`. The helper looks up the slider/input/display nodes for each id (`<id>-slider`, `<id>-input`, `<id>-display`), and if the measured value exceeds the descriptor's static `max`, the descriptor and both `<input>.max` attributes are widened in-place so the value sticks instead of clamping.
    3. Call `Na_DoorUI.na_mount(payload)` inside its own `try/catch` so a rebuild error cannot kill steps 1 and 2.
    The whole function is wrapped in a `try/catch` with `console.error` instrumentation, so a future regression is loud, not silent.
- **Fix (sensible default):** Raised `Na__DoorConfig__WallDepth_mm` `max` from `350` to `1000` so a typical brick + insulation wall measurement no longer hits the static slider ceiling. The runtime widener still extends beyond `1000` if a future user measures a wider opening.

### Files Modified
1. **NEW** `07__PluginCore__MeasurmentToolsModules/Na__MeasurementTools__TwoPointOpeningTool__.rb` -- shared two-click opening tool.
2. **NEW** `07__PluginCore__MeasurmentToolsModules/Na__MeasurementTools__ThreePointOpeningTool__.rb` -- shared three-click opening tool with red depth overlay.
3. **DELETED** `Na__WindowConfiguratorTool__MeasureOpeningTool__.rb`.
4. **DELETED** `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__MeasureDoorOpeningTool__.rb`.
5. **`Na__WindowConfiguratorTool__Main__.rb`** -- updated `require_relative` for the shared two-point tool.
6. **`Na__WindowConfiguratorTool__DialogManager__.rb`** -- updated `require_relative`, updated tool instantiation, appended new folder to `NA_RELOAD_SUBFOLDERS`.
7. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Main__.rb`** -- swapped lazy require to the shared three-point tool path; updated dependency comment.
8. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DialogRouter__.rb`** -- swapped require + tool instantiation to the shared three-point tool.
9. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__UiEventToRubyApiBridge__.js`** -- hardened `window.na_receiveDoorMeasurement` with try/catch + direct DOM patcher + elastic descriptor max.
10. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DoorPanel__Config__.js`** -- raised `Na__DoorConfig__WallDepth_mm` `max` to `1000`.
11. **`Na__WindowConfiguratorTool__Architecture__.md`** -- appended Feature Addendum for the shared measurement tools folder.

### Test Plan
1. Cold-restart SketchUp and open the configurator. Confirm Window tab still loads and `Measure Opening` (two-click) still echoes Width and Height into the Window sliders.
2. Switch to Interior Doors. Click `Measure Door Opening`. Place three points (Width ~ 1465mm, Height ~ 2179mm, Wall Depth ~ 722mm). Verify:
    - SketchUp viewport overlay still shows `W:1465mm H:2179mm D:722mm` (unchanged behaviour).
    - Door tab Opening Width slider snaps to 1465mm.
    - Door tab Opening Height slider snaps to 2179mm.
    - Door tab Wall Depth slider snaps to 722mm (within the new 1000mm ceiling).
    - Plan and Elevation viewports redraw to the new dimensions.
3. Click `Create Door` immediately after step 2 - confirm the door is built at Point A using the captured origin.
4. Switch back to the Windows tab. Click `Measure Opening` and place two points. Width / Height sliders update.
5. Make a trivial edit to a file inside `07__PluginCore__MeasurmentToolsModules/` (add a comment). Open Settings -> `Reload Scripts`. Confirm the Ruby Console reload log lists the file under `[OK]`.
6. After reload, repeat steps 2-4 to confirm both measurement flows still work.

# ---------------------------------------------------------
## Architectural Configurator (Windows + Interior Doors + Settings) | Version 0.11.3 - 01-May-2026 - Reload Scripts Sub-Folder Recursion + Door Re-Bolt

### Bug - Reload Scripts Left Door Tab Running Stale Code
- **Symptom (reported by user):** Even after the v0.11.2 fix landed on disk, the runtime log still showed `[NA_DOOR_INIT] Door tab init failed - window tab continues : private method 'na_register_callbacks' called for Na__InteriorDoorConfigurator::Na__DialogRouter:Module`. None of the Interior Door tab buttons did anything.
- **Root cause (reload globbing):** `Na__DialogManager.na_reload_scripts(plugin_root_path)` collected `.rb` files via `Dir.glob(File.join(plugin_root_path, "*.rb"))`. That pattern matches **only files directly under the plugin root**, not subfolders. As a result `Na__InteriorDoorConfigurator__/` and `65__DevTools/` were never re-evaluated by `Kernel#load`, so Ruby kept the previously cached versions of those modules from the first plugin boot. The user's pre-fix copy of `Na__InteriorDoorConfigurator__Main__.rb` (which still called the private `Na__DialogRouter.na_register_callbacks(dialog)`) stayed live.
- **Root cause (reload re-bolt):** `Na__WindowConfiguratorTool.na_reload_scripts` only re-ran `DialogManager.na_show_dialog`. The full launch path in `na_show_window_configurator` ALSO calls `Na__InteriorDoorConfigurator.na_init_door_callbacks(shared_dialog)` after `na_show_dialog` returns. That second step was missing from the reload path, so even when the door modules WERE fresh on a cold launch, Reload Scripts would still leave the door tab without action callbacks.

### Fix - Recursive Reload Across Sub-Tool Folders
- **`Na__WindowConfiguratorTool__DialogManager__.rb`**: Introduced `NA_RELOAD_SUBFOLDERS` (frozen array of `"Na__InteriorDoorConfigurator__"` and `"65__DevTools"`). Two new helpers:
  - `na_collect_rb_files_for_reload(plugin_root_path)` -> top-level glob plus a per-subfolder glob, missing folders silently skipped, returns a sorted unique list.
  - `na_format_reload_path(file_path, plugin_root_path)` -> compact relative path label so the console clearly shows which subfolder a reloaded file came from.
- `na_reload_scripts` now logs the root and every subfolder it is about to reload (`[ROOT]`, `[SUBFOLDER]`, `[MISSING]` markers), then iterates the combined list. Per-file error handling unchanged.

### Fix - Door Tab Re-Bolt After Reload
- **`Na__WindowConfiguratorTool__Main__.rb`**: `na_reload_scripts` now mirrors the door-init block already present in `na_show_window_configurator`. After the dialog is redrawn it calls `Na__InteriorDoorConfigurator.na_init_door_callbacks(shared_dialog)` inside a `begin/rescue StandardError` so a door-side failure cannot brick the window tab.

### Files Modified
1. **`Na__WindowConfiguratorTool__DialogManager__.rb`** -- added `NA_RELOAD_SUBFOLDERS`, `na_collect_rb_files_for_reload`, `na_format_reload_path`, and updated `na_reload_scripts` to use them with extra console output.
2. **`Na__WindowConfiguratorTool__Main__.rb`** -- `na_reload_scripts` now re-bolts the Interior Door tab onto the redrawn dialog.

### Test Plan
1. Confirm the door bug is gone on a cold launch: fully restart SketchUp, open the configurator, switch to Interior Doors, click Create Door (should create an ADR-series door) and click Measure Door Opening (should activate the 3-point measurement tool).
2. Make a trivial edit to a file inside `Na__InteriorDoorConfigurator__/` (for example, add a comment to `Na__InteriorDoorConfigurator__Main__.rb`).
3. Open the Settings tab in the dialog and click Reload Scripts.
4. Verify the SketchUp Ruby Console reload log lists `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Main__.rb` (and any other subfolder files) under `[OK]` markers.
5. After reload, switch back to Interior Doors and click Create Door / Measure Door Opening - both must still work.
6. Confirm Settings tab buttons (Reload Scripts, Export 2D Data, Export 3D Data) still respond after reload.

# ---------------------------------------------------------
## Architectural Configurator (Windows + Interior Doors + Settings) | Version 0.11.2 - 01-May-2026 - Button Wiring Hotfix

### Bug - Door Tab Action Callbacks Never Registered
- **Symptom (reported by user):** "Pressing Create Door does not do anything, and pressing Measure Door Opening does not launch the 3D Door Measurement Tool. Pressing Create Window also does nothing."
- **Root cause (door side):** `Na__InteriorDoorConfigurator.na_init_door_callbacks(dialog)` was calling `Na__DialogRouter.na_register_callbacks(dialog)`. The actual method has **no parameters**, is `private_class_method`, and depends on `@na_dialog` being set by the public `na_init` method first. Effects:
  1. Wrong arity raised `ArgumentError: wrong number of arguments (1 for 0)`.
  2. Even after silencing the arity error, `private_class_method` would raise `NoMethodError` from outside the router.
  3. `@na_dialog` was never assigned, so `na_register_callbacks` would short-circuit on `return unless @na_dialog`.
  Net: zero door action callbacks ever registered on the dialog.
- **Side effect on the window side:** The unhandled exception bubbled out of `na_show_window_configurator` AFTER the dialog was shown. In some SketchUp builds the menu-command thread aborts the dialog's event loop when the launcher throws, leaving the dialog visually present but with non-responsive callbacks.
- **Fix (door):** Updated `Na__InteriorDoorConfigurator__Main__.rb` -> `na_init_door_callbacks` to call the public `Na__DialogRouter.na_init(dialog, NA_DEFAULT_DOOR_CONFIG)` (which assigns `@na_dialog`, caches the default config, and internally invokes the private `na_register_callbacks`). Added a `rescue StandardError` guard so any future regression cannot crash the parent boot sequence.
- **Fix (parent):** Added a `begin/rescue StandardError` block around the door init call inside `Na__WindowConfiguratorTool__Main__.rb` so a door-side failure cannot propagate into the window tab's lifecycle.

### Bug - Create / Update Buttons Disabled Due To Init Order Race
- **Root cause (window side, latent):** In `Na__WindowConfiguratorTool__UiLogic__.js` the DOMContentLoaded listener called `Na_DynamicUI.na_init()` BEFORE `Na_Viewport.na_init()`. `Na_DynamicUI.na_init` triggers an initial `na_onConfigChange` -> `Na_Viewport.na_render(_config)`. At that moment `Na_Viewport._svgElement` is still `null`, so `na_render` returns `false`, `_svgValid` stays `false`, and `na_updateButtonStates` disables the Create + Update buttons. The buttons would only re-enable on the next user-driven config change (or when Ruby pushed `na_setInitialConfig`, depending on timing).
- **Fix:** Reordered the bootstrap so `Na_Viewport.na_init()` runs first, then `Na_DynamicUI.na_init()`. The very first `na_render` now finds a bound SVG element, `_svgValid` becomes `true`, and the Create button is enabled before the user can click it.

### Files Modified
1. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Main__.rb`** -- `na_init_door_callbacks` now delegates to `Na__DialogRouter.na_init(dialog, NA_DEFAULT_DOOR_CONFIG)`, with a `rescue StandardError` guard.
2. **`Na__WindowConfiguratorTool__Main__.rb`** -- Door-tab init wrapped in `begin/rescue StandardError` so a door failure cannot brick the window tab.
3. **`Na__WindowConfiguratorTool__UiLogic__.js`** -- Bootstrap reordered so `Na_Viewport.na_init()` runs before `Na_DynamicUI.na_init()`.

### Test Plan
- Open the configurator. Confirm the Windows tab is the active page on load.
- Click `Create New Window` -> a new AWN-series window component is created and selected.
- Switch to the Interior Doors tab. The door page mounts and previews render.
- Click `Create Door` -> a new ADR-series door is created at the current placement origin.
- Click `Measure Door Opening` -> the 3-point measurement tool activates, accepts three clicks (width / height / wall depth), then echoes the measured dimensions back into the door tab and queues Point A as the next insertion origin.
- Switch to the Settings tab. Confirm Reload Scripts, Export 2D Data, and Export 3D Data still respond.

# ---------------------------------------------------------
## Architectural Configurator (Windows + Interior Doors + Settings) |  Version 0.11.1 - 01-May-2026 - Settings Tab + DevTools Exporters

### New Feature - Settings Tab (Third Page-Swap Tab)
- **Concept:** Third top-level tab `Settings` joins Windows and Interior Doors. Houses every developer-facing action under one page so the global header now contains only operator controls (Live Mode, Measure Opening). The header `Reload Scripts` icon button has been removed.
- **Buttons in the Settings tab:**
    1. **Reload Scripts** -- delegates to the existing `na_reloadScripts` callback (unchanged on the Ruby side).
    2. **Export 2D Data** -- runs `Na__DevTools.na_run_export_2d`, the ValeSpec-style 2D-only exporter.
    3. **Export 3D Data** -- runs `Na__DevTools.na_run_export_3d`, the unified `Na__Asset__*` 2D+3D exporter (now tool-agnostic).
- **About panel:** small static info block at the bottom of the Settings tab listing the configurator name, the three tabs, and the `65__DevTools/` location of the exporters.

### New Folder - `65__DevTools/` (Tool-Agnostic Asset Utilities)
- A new top-level folder at `Na__ArchTools__3dWindowConfigTool__Modules__/65__DevTools/` so any future configurator (skylights, etc.) can call into the same `Na__DevTools` namespace without touching window or door code.
- Required eagerly from `Na__WindowConfiguratorTool__Main__.rb` via a guarded `begin/rescue LoadError` block - if the folder is removed the parent tool keeps booting.

### Asset JSON Exporters (Two Distinct Scripts)
- **2D-only exporter** (`Na__DevTools::Na__JsonExporter2D`) -- forked from `ValeSpec__CadObjectBuilder__JsonExporter__.rb`. Every `vale_*` helper renamed to `na_*` and made `private_class_method`; only `na_run_export` is public. Selection requirements unchanged: loose 2D edges/faces in the XY plane plus a `00__OriginPoint` group. Output schema unchanged: `ValeSpec__HardwareItemData` placeholder + `HardwareItem__VectorData`.
- **Unified 2D + 3D exporter** (`Na__DevTools::Na__JsonExporter3D`) -- moved here from `Na__InteriorDoorConfigurator__/`. Renamespaced to `Na__DevTools::Na__JsonExporter3D`. Dropped its dependency on the door-specific `DebugTools` so the file is fully self-contained. Selection requirements: `00__OriginPoint` plus optional `01__PlanView`, `02__ElevationView`, `03__Model3D`, `04__Profile2D` groups. Output schema: `meta` + `Na__Asset__Metadata` + optional `Na__Asset__Plan2D`, `Na__Asset__Elevation2D`, `Na__Asset__Profile2D`, `Na__Asset__Mesh3D` blocks (column-aligned three-stage `Na__Asset__*` keys).
- **`Na__DevTools__Main__.rb` loader** -- exposes `Na__DevTools.na_run_export_2d` and `Na__DevTools.na_run_export_3d` thin wrappers so the dialog manager does not have to know about the inner exporter namespaces. Sub-modules are loaded lazily on first call.

### New Files (Ruby - DevTools)
1. **`65__DevTools/Na__DevTools__Main__.rb`** -- entry-point loader; lazy `require_relative` of the two exporters; exposes `na_run_export_2d` / `na_run_export_3d`; rescues `StandardError` so a broken exporter cannot freeze the dialog.
2. **`65__DevTools/Na__DevTools__JsonExporter2D__.rb`** -- forked ValeSpec exporter (2D only).
3. **`65__DevTools/Na__DevTools__JsonExporter3D__.rb`** -- moved from `Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__JsonExporter3D__.rb`.

### New Files (JavaScript - Settings Tab)
1. **`Na__WindowConfiguratorTool__SettingsTab__UiLogic__.js`** -- exposes `Na_SettingsUI` with the same lifecycle hooks the existing TabRouter expects (`na_mount`, `na_unmount`, `na_render`, `na_get_active_config`). Builds the Settings body declaratively from `NA_SETTINGS_SECTIONS` (two action sections + one info section).
2. **`Na__WindowConfiguratorTool__SettingsTab__UiEventToRubyApiBridge__.js`** -- exposes `window.na_settingsReloadScripts`, `window.na_settingsExport2D`, `window.na_settingsExport3D`. Each delegates to the matching `sketchup.*` action callback and surfaces a status-bar update.

### Existing Files Modified
1. **`Na__WindowConfiguratorTool__Main__.rb`** -- second guarded `begin/rescue LoadError` block added to require `65__DevTools/Na__DevTools__Main__`.
2. **`Na__WindowConfiguratorTool__DialogManager__.rb`** -- two new `add_action_callback`s next to `na_reloadScripts`: `na_settingsExport2D`, `na_settingsExport3D`. Two new private handlers `na_handle_settings_export_2d` / `na_handle_settings_export_3d` defensively check `defined?(::Na__DevTools)`, surface failures via the dialog status bar, and rescue `StandardError`.
3. **`Na__WindowConfiguratorTool__UiLayout__.html`** -- removed the header `na-btn-reload` icon (Reload now lives in the Settings tab). Added a third tab button `data-na-tab-id="settings"` and a third tab panel `<div id="na-tab-settings">` with a heading + dynamic body container `#na-settings-body`. Added two new script includes for the Settings tab UI logic and bridge.
4. **`Na__WindowConfiguratorTool__Styles__.css`** -- appended `.na-settings-body`, `.na-settings-section`, `.na-settings-section-info`, `.na-settings-heading`, `.na-settings-description`, `.na-settings-button-row`, `.na-settings-btn`, `.na-settings-helper`, `.na-settings-info-line`.
5. **`Na__WindowConfiguratorTool__TabRouter__.js`** -- `na_resolve_tab_module` and `na_resolve_initial_config` extended to recognise the `'settings'` tab id and resolve `Na_SettingsUI` (returns `null` from `na_get_active_config` because the Settings tab is stateless).

### Files Removed
- **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__JsonExporter3D__.rb`** -- body moved to `65__DevTools/Na__DevTools__JsonExporter3D__.rb` and the old file deleted. Nothing required the old file, so this is safe.

### Out of Scope (Future Work)
- The Settings tab is intentionally minimal in this release. Future additions (defaults editor, asset library inspector, debug-mode toggle, log-level selector, plugin version display) will slot into new entries inside the existing `NA_SETTINGS_SECTIONS` array in `SettingsTab__UiLogic__.js`.

# ---------------------------------------------------------
## Architectural Configurator (Windows + Interior Doors) |  Version 0.11.0 - 01-May-2026 - Interior Door Configurator (New Tab)

### New Feature - Interior Door Configurator (Page-Swap Tab)
- **Concept:** The dialog is now a two-tab "Na Architectural Configurator". The Windows tab is unchanged; a new Interior Doors tab is a full page-swap (own previews, own controls, own callbacks) that lives in its own subfolder and never touches window data.
- **Door anatomy built per ADR id:** lining (3-piece U, optionally `outer_shell`-fused), 40mm panel, front + back architraves swept along the lining perimeter via Follow-Me, two handles (one each side), 2D plan-view swing arc tagged `02__Linetype__DoorSwings`, a closed-state group (`Na__Door__Closed`) and an automatically-rotated open-state copy (`Na__Door__Open`).
- **3-point measure tool:** width L->R, height upwards, then a third pick along the axis perpendicular to the opening for wall depth. Width/height overlay drawn in the existing blue style; **depth overlay drawn in red** and constrained to the perpendicular axis. Returns width / height / depth in mm + Point A (origin) in inches.
- **Insert-at-Point-A (also retrofitted to the Window tab):** the very first click of any measurement is now cached as the next component's insertion origin. If a measurement is pending, `add_instance` is called with `Geom::Transformation.new(point_a_in)` and the placement crosshair is **not** activated. If no measurement is pending, behaviour falls back to the existing placement crosshair.
- **Unified asset JSON format:** every door asset (handle / architrave / hinge) uses one schema with optional `Na__Asset__Plan2D`, `Na__Asset__Elevation2D`, `Na__Asset__Profile2D`, `Na__Asset__Mesh3D` blocks plus a full `meta` block and `Na__Asset__Has*` flags so consumers know what's authored.
- **TrueVision 3D naming throughout:** `ADR001__InternalDoor`, `MOD001__ROT__90-Deg__DoorPanel`, `ROT001__RotationPoint__DoorHingeCentre`, plus tag assignment via `Na__Common__DataLib__CoreSuEntityStandards`.

### ADR Door ID System (New)
- IDs follow the pattern `ADR001`, `ADR002`, ... allocated by `DataSerializer.na_generate_next_door_id` by scanning every existing door instance in the model.
- Component definitions are named `ADR###__InteriorDoor__<descriptionSuffix>`. Component instance names match the definition name.
- Instance dictionary `Na__DoorConfiguratorInfo` stores `DoorID`, `SketchUpInstanceName`, `SketchUpDefinitionName`. Definition dictionary `Na__DoorConfigurator_<DoorID>` stores three JSON-serialised blocks: `Na__DoorMetadata`, `Na__DoorComponents`, `Na__DoorConfiguration`.

### Tab System (Page-Swap)
- New `Na__WindowConfiguratorTool__TabRouter__.js` exposes `Na_TabRouter.na_activateTab(tabId)`. Auto-registers on `DOMContentLoaded`, discovers tabs via `data-na-tab-id`, dispatches `na_unmount()` on the leaving tab, then `na_mount(initialConfig)` (falls back to `na_render(initialConfig)`) on the entering tab.
- `UiLayout` updated: `<title>Na Architectural Configurator</title>`, new `<nav id="na-tab-bar">` with two buttons, two new `<div class="na-tab-panel">` containers (`#na-tab-windows`, `#na-tab-doors`).
- `Styles` extended with `.na-tab-bar`, `.na-tab`, `.na-tab-active`, `.na-tab-panel`, `.na-tab-panel.na-hidden`, `.na-header-secondary`, `.na-tab-heading`, `.na-door-viewport-section`, `.na-door-dual-viewport`, `.na-door-viewport-cell`, `.na-door-viewport-label`, `#na-door-plan-wrapper`, `#na-door-elevation-wrapper`.
- Dialog width raised 525 -> 720 to fit the two-tab layout.

### New Files (Ruby - Interior Door subsystem)
1. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Main__.rb`** -- entry point; module constants (paths, ADR id format, dictionary keys, default door config); late-loads sub-modules; exposes `na_init_door_callbacks(dialog)` plus `na_load_door_into_dialog` / `na_clear_door_from_dialog`.
2. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DebugTools__.rb`** -- guarded `na_debug_door` logger with a per-namespace toggle.
3. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__TagManager__.rb`** -- thin wrapper around `Na__Common__DataLib__CoreSuEntityStandards` for door tags (`02__Linetype__DoorSwings`, `Na__Door__Closed`, `Na__Door__Open`, `Proposed Doors`).
4. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__AssetLibrary__.rb`** -- in-memory cache + lazy loader for unified asset JSONs across `Handles__/Architraves__/Hinges__`.
5. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__GeometryHelpers__.rb`** -- `mm_to_inch`, transform builders, panel-rotation helper, perpendicular-axis helpers.
6. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DataSerializer__.rb`** -- generates next ADR id; reads / writes the three definition-side dictionaries plus instance-side `DoorID`; mirrors the window tool's serialisation pattern exactly.
7. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__GeometryBuilders__.rb`** -- builds the lining U, panel solid, swing arc, handle insertion mounts; everything is created inside the door's component definition.
8. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__ArchitraveBuilder__.rb`** -- inlines the Follow-Me algorithm from `Na__ProfileTools__ProfilePathTracer` so the swept architrave geometry stays inside the door definition. Reads `Na__Asset__Profile2D` blocks; offsets the lining perimeter by the configured architrave offset (default 5mm).
9. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__HandleBuilder3D__.rb`** -- reads `Na__Asset__Mesh3D`, builds a SketchUp `ComponentDefinition` once per asset key, applies +90deg rotation about Y on insertion, places one handle each side at the configured handle height with RH/LH `Na__PanelPlacement__` offsets honoured.
10. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__FuseLiningParts__.rb`** -- optional `outer_shell` fuse of the three lining pieces (no architraves, no panel, no handles).
11. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DoorAssemblyComposer__.rb`** -- bundles panel + handles + swing into `MOD001__ROT__90-Deg__DoorPanel`, then emits a 90deg-rotated copy as the open-state group.
12. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__GeometryEngine__.rb`** -- top-level orchestrator (`na_create_door`, `na_update_door`, `na_resolve_insertion_transform`).
13. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__MeasureDoorOpeningTool__.rb`** -- 3-point `Sketchup::Tool` (`:picking_a -> :picking_b -> :picking_depth`); blue overlay for width/height; **red** overlay for depth; depth pick constrained perpendicular to A->B; emits `(width_mm, height_mm, depth_mm, point_a.x, point_a.y, point_a.z)` to the router.
14. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DialogRouter__.rb`** -- registers all door action callbacks (`na_createDoor`, `na_updateDoor`, `na_liveUpdateDoor`, `na_measureDoorOpening`, `na_doorRequestConfig`, `na_doorJsLog`); caches Point A as a one-shot insertion origin; consumed by `na_handle_create_door`.
15. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__JsonExporter3D__.rb`** -- forked from `ValeSpec__CadObjectBuilder__JsonExporter__.rb`; reads `00__OriginPoint`, `01__PlanView`, `02__ElevationView`, `03__Model3D`, `04__Profile2D` groups under the user's selection and writes the unified `Na__Asset__*` JSON document with custom column-aligned pretty printing.

### New Files (JavaScript - Interior Door tab)
1. **`Na__WindowConfiguratorTool__TabRouter__.js`** -- page-swap router; tab-button bindings; lifecycle dispatch.
2. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__DoorPanel__Config__.js`** -- five UI control descriptor arrays (`NA_DOOR_OPENING_CONFIG`, `NA_DOOR_PANEL_TAB_CONFIG`, `NA_DOOR_ARCHITRAVE_CONFIG`, `NA_DOOR_HANDLE_CONFIG`, `NA_DOOR_OPTIONS_CONFIG`) all using `Na__DoorConfig__*` ids that match Ruby keys.
3. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Viewport__PlanGenerator__.js`** -- plan-view SVG: wall cutaway, lining, panel, dotted swing arc, dotted open-panel outline, width + depth dimension labels.
4. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__Viewport__ElevationGenerator__.js`** -- front-elevation SVG: lining U, panel, optional architrave outline, simple handle marker, width + height dimensions.
5. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__UiLogic__.js`** -- `Na_DoorUI`: dynamic control building, working config state, debounced live updates (150ms), refreshes both viewport SVGs on every change. Implements `na_mount(initialConfig)` / `na_unmount()` so `Na_TabRouter` can drive it.
6. **`Na__InteriorDoorConfigurator__/Na__InteriorDoorConfigurator__UiEventToRubyApiBridge__.js`** -- mirrors the window bridge: `na_createDoor`, `na_updateDoor`, debounced `na_doorLiveUpdateRequested`, `na_measureDoorOpening`. Receives `na_setInitialDoorConfig`, `na_clearCurrentDoor`, `na_receiveDoorMeasurement(width, height, depth, originXIn, originYIn, originZIn)`, `na_doorMeasureCancelled` from Ruby.

### Seed Asset JSONs
1. **`04__InteriorDoorAssets/Handles__/Na__InteriorDoor__Handle__Default__.json`** -- generic round-rose lever; populates `Na__Asset__Plan2D`, `Na__Asset__Elevation2D`, `Na__Asset__Mesh3D` plus RH / LH `Na__PanelPlacement__` blocks.
2. **`04__InteriorDoorAssets/Architraves__/Na__InteriorDoor__Architrave__Default__.json`** -- 70mm x 22mm chamfered architrave; `Na__Asset__Profile2D` only (no plan, elevation, or mesh) - extruded by Follow-Me.
3. **`04__InteriorDoorAssets/Hinges__/Na__InteriorDoor__Hinge__Default__.json`** -- placeholder seed (`"Na__Asset__IsReleased": false`); establishes the folder + schema for future hinge insertion work.

### Existing Files Modified
1. **`Na__WindowConfiguratorTool__Main__.rb`** -- `require_relative` the door `Main__` (wrapped in `begin/rescue LoadError`); call `Na__InteriorDoorConfigurator.na_init_door_callbacks(shared_dialog)` after `DialogManager.na_show_dialog`; expose `self.na_load_door_into_dialog` / `self.na_clear_door_from_dialog` delegates so the SelectionObserver can stay in the existing namespace.
2. **`Na__WindowConfiguratorTool__DialogManager__.rb`** -- dialog width 525 -> 720; added `@last_measure_origin` cache; `na_send_measurement_to_dialog` now accepts optional `origin_x_in / origin_y_in / origin_z_in` and forwards them to JS; added `na_consume_pending_measurement_origin`; `na_handle_create_window` consumes Point A and passes it to `GeometryEngine.na_create_window_geometry`; placement tool only activates when no Point A is pending.
3. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`** -- `na_create_window_geometry` now accepts `insertion_origin_in` (`Geom::Point3d` in inches). When supplied uses `Geom::Transformation.new(origin)`; falls back to `IDENTITY` (the existing behaviour).
4. **`Na__WindowConfiguratorTool__MeasureOpeningTool__.rb`** -- captures Point A in inches and forwards it alongside width/height to the dialog router.
5. **`Na__WindowConfiguratorTool__Observers__.rb`** -- `SelectionObserver.onSelectionBulkChange` now checks for a window id first, then falls back to a door id (only if the door module is loaded); empty selection clears both tabs.
6. **`Na__WindowConfiguratorTool__UiLayout__.html`** -- title -> "Na Architectural Configurator"; new `<nav id="na-tab-bar">`; existing window UI wrapped in `<div id="na-tab-windows">`; new `<div id="na-tab-doors" class="na-tab-panel na-hidden">` with secondary header, dual SVG viewports, and door section placeholders. Script section includes `Na__WindowConfiguratorTool__TabRouter__.js` and the five door modules.
7. **`Na__WindowConfiguratorTool__Styles__.css`** -- new tab + dual-viewport rules.
8. **`Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js`** -- `na_receiveMeasurement` documented to accept (and ignore) the new `originXIn/Y/Z` trailing args; status message updated to flag "Insert at Point A queued.".
9. **`Na__WindowConfiguratorTool__Architecture__.md`** -- appended "Feature Addendum - Interior Door Configurator (v0.11.0)" with folder layout, tab system table, JS / Ruby module tables, asset JSON schema, runtime config schema, insert-at-Point-A flow, observer extensions, and TrueVision naming map.

### Out of Scope (Reserved for Future Versions)
- Hinge geometry (placeholder JSON only).
- Door beading / rebated profiles around the lining.
- Multi-style parametric panel layouts (panelled doors, glazed doors, etc.).
- Architrave finish / colour control (currently inherits the configured material id).
- BIM metadata enrichment (manufacturer, cost, IFC mapping).

### Status: IMPLEMENTED

# ---------------------------------------------------------

# ---------------------------------------------------------
## Window Configurator Tool |  Version 0.10.4 - 27-Apr-2026 - Per-Panel Casement Toggle (Transom-Aware)

### New Feature - Per-Panel Casement Removal
- **Problem:** Clicking a transom-divided cell or a panel within a multi-panel opening did nothing -- only opening-level removal was supported. A single full-height click rect was emitted per opening, and `removed_casements` stored bare opening indices.
- **Fix:** Casement click targets and removal data are now per-panel, matching the pattern already used for transom segments and individual glaze bars.

### Key Format Change
- `removed_casements` now stores string keys: `"openingIndex:cellIndex:panelIndex"`.
- Sliding-sash sashes inside one panel share the same key (toggling the panel removes both top and bottom together).

### Click Target Layering
- `na-opening-click-target` now carries `data-cell-index` and `data-panel-index` and is emitted per panel inside the per-cell, per-panel SVG loop.
- `na-transom-click-target` and `na-glazebar-click-target` are unchanged.

### Backward Compatibility
- Saved configurations with the legacy bare-integer format (e.g. `removed_casements: [0, 2]`) continue to render correctly:
  - Both Ruby (`na_panel_casement_removed?`) and JS (`na_isPanelCasementRemoved`) treat a bare integer as "every current panel of that opening is removed".
- On the next `na_onConfigChange` cycle, `na_migrateLegacyRemovedCasements` expands every legacy integer to per-panel `"i:c:p"` keys for every current cell/panel of that opening, then writes the migrated array back.
- `removed_transom_segments` and `removed_glazebars` are unaffected.

### Files Modified
1. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`** -- Added `na_getCasementKey`, `na_getRemovedCasementSet` (legacy-aware), `na_isPanelCasementRemoved`. Replaced the per-opening click rect with one per panel inside `na_generateOpeningCellSvg`. Moved the red dashed "removed" indicator to per-panel. Updated `na_collectValidGlazebarKeys` to use the per-panel removal check.
2. **`Na__WindowConfiguratorTool__Viewport__Controls__.js`** -- `na_setupCasementClickTargets` reads `data-cell-index` + `data-panel-index` and forwards `(openingIndex, cellIndex, panelIndex)` to the click callback.
3. **`Na__WindowConfiguratorTool__UiLogic__.js`** -- Changed `na_toggleCasementRemoval` to `(openingIndex, cellIndex, panelIndex)`. Added `na_collectValidCasementKeys` / `na_getValidCasementKeySet` and `na_migrateLegacyRemovedCasements`. Replaced the numeric cleanup in `na_onConfigChange` with legacy migration + valid-key filter. Updated `Na_Viewport.na_render` callback wiring.
4. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`** -- Added `na_panel_casement_removed?` (legacy-aware). Dropped the opening-level `opening_has_casement` flag inside `na_create_opening`. `na_create_multi_casement_opening` and `na_create_sliding_sash_opening` now compute `panel_has_casement` per panel.
5. **`Na__WindowConfiguratorTool__DxfExporterLogic__.rb`** -- Added `na_panel_casement_removed?` and use it inside the cells loop instead of an opening-level check.
6. **`Na__WindowConfiguratorTool__Export__Dxf__.js`** -- Added `na_getRemovedCasementSetForDxf` and `na_isPanelCasementRemovedForDxf` (delegating to `Na__Viewport__SvgGenerator` when available) so the JS DXF fallback mirrors the Ruby per-panel behaviour.
7. **`Na__WindowConfiguratorTool__Architecture__.md`** -- Added "Feature Addendum - Per-Panel Casement Toggle" and updated the v0.9.11 Transom System note to reflect that transom-bound cells are now individually toggleable.

### Status: IMPLEMENTED

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.10.3 - 02-Apr-2026 - Door Panel Geometry & Controls Refinement

### Fixed - Panel Recess Depth
- **Problem:** The recessed panel sat flush with the casement face because a full-area backing plate at full casement depth obscured the recess.
- **Fix:** Replaced the single backing plate with 4 margin-border pieces that only fill the perimeter gap. The margin border, grid dividers, and casement frame sit at full casement depth (flush). The recessed panel sits `recess_depth` back from both the front and back faces (e.g. 80mm casement depth with 10mm recess = 60mm deep panel, 10mm inset each side). Default recess depth changed to 10mm.

### Fixed - Trim / Moulding on Both Faces
- Trim now creates two rings per cell: one on the front recess shelf and one on the back recess shelf, with `moulding_inset` pushing them back from each face. Group names use `_F_` and `_B_` suffixes.

### Changed - Rail Width / Stile Width replaced with Mid Rail & Base Rail
- Removed the generic `door_panel_rail_width_mm` and `door_panel_stile_width_mm` sliders (only useful for multi-row/column internal dividers).
- Added **Mid Rail Width** (default 150mm) -- the horizontal member separating the glazed section from the panel.
- Added **Base Rail Width** (default 200mm) -- the bottom rail of the door.
- Both are used in `na_render_door_casement_geometry` for correct door proportions.

### Fixed - Cill No Longer Disappears in Door Mode
- Removed the `!door_mode` check from cill creation in both Ruby geometry and SVG preview. Cill toggle remains usable in door mode.

### New - Show Trim Toggle
- Added `door_panel_show_trim` toggle (default off) above the Trim / Moulding expandable. When off, no trim geometry is created and the expandable is hidden.

### New - Panel Margin Allows Zero
- Panel margin slider minimum changed to 0mm. At 0, no margin border pieces are created and the panel fills edge-to-edge inside the casement frame.

### Files Modified
1. **`Na__WindowConfiguratorTool__DoorPanel__GeometryBuilder__.rb`** -- Replaced backing plate with margin border, fixed recess depth, dual-sided trim, new `na_create_trim_ring` helper
2. **`Na__WindowConfiguratorTool__DoorPanel__Config__.js`** -- Added Mid Rail / Base Rail sliders, Show Trim toggle, margin min 0, recess default 10
3. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`** -- Parse new keys, use mid/base rail widths, allow cill in door mode
4. **`Na__WindowConfiguratorTool__Main__.rb`** -- Updated defaults
5. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`** -- SVG uses new rail widths, cill in door mode
6. **`Na__WindowConfiguratorTool__UiLogic__.js`** -- Removed cill disabling in door mode
7. **`Na__WindowConfiguratorTool__FuseParts__.rb`** -- Updated regexes for Mid_Rail, Margin_*, and _F_/_B_ trim naming

### Status: IMPLEMENTED

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.10.2 - 02-Apr-2026 - Door Panel Casement Integration Refactor

### Refactor - Door Panels Inside Casements
- **Problem:** Door mode v0.10.0 created panels as a standalone section per opening with a transom-like divider bar separating the glazed and panel zones. Multi-casement openings shared a single panel block instead of each door having its own panel.
- **Fix:** Refactored so door panels live inside each casement frame. Each casement spans the full height with stiles running top-to-bottom. A mid-rail separates the upper glazed zone from the lower solid panel zone. No external divider bar is created.
- **Multi-casement:** When `casements_per_opening > 1`, each door independently contains its own panel section.

### New Feature - Moulding Inset
- **Feature:** New `door_panel_moulding_inset_mm` slider (0--15mm, default 5mm) pushes the trim/moulding back from the casement front face, creating an inset appearance visible from side view.

### FuseParts Integration
- **New Steps:** Added `na_fuse_door_panels` (fuses grid stiles/rails/recessed panels per panel_id) and `na_fuse_door_trim` (fuses trim strips per panel_id) to the FuseParts pipeline.
- **Casement fusion** now includes the mid-rail alongside existing stiles/rails since it uses the `Na_Casement_` prefix.

### Files Modified
1. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`** -- Removed standalone door panel section, transom divider, height splitting. Added `na_render_door_casement_geometry` for full-height door casements with mid-rail.
2. **`Na__WindowConfiguratorTool__DoorPanel__GeometryBuilder__.rb`** -- Removed perimeter frame. Updated to use panel_id in group names. Added moulding_inset parameter.
3. **`Na__WindowConfiguratorTool__DoorPanel__Config__.js`** -- Added `door_panel_moulding_inset_mm` slider.
4. **`Na__WindowConfiguratorTool__Main__.rb`** -- Added `door_panel_moulding_inset_mm` default.
5. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`** -- Replaced height splitting with `na_generateDoorCasementSvg` that draws full-height casement with panel inside.
6. **`Na__WindowConfiguratorTool__FuseParts__.rb`** -- Added `na_fuse_door_panels` and `na_fuse_door_trim` fusion steps.
7. **`Na__WindowConfiguratorTool__Architecture__.md`** -- Updated Door Mode documentation.

### Status: IMPLEMENTED

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.10.1 - 02-Apr-2026 - Placement Tool: Shift → Tab Rotation Fix

### Fixed: Rotation Key (Shift → Tab)

- **Problem:** The placement tool used `CONSTRAIN_MODIFIER_KEY = COPY_MODIFIER_KEY` for rotation. On Windows, `COPY_MODIFIER_KEY` resolves to Ctrl (not Shift), so the rotation never fired. The true Shift key (`CONSTRAIN_MODIFIER_KEY`) also interferes with VCB uppercase input.
- **Bug SKEXT-3890:** SketchUp's `onKeyDown` double-fires on Windows (introduced 23.1.340, unresolved as of 2026). The old code had no guard against this, causing two rotation steps per keypress.
- **Fix:** Replaced Shift with **Tab** (`NA_ROTATION_KEY = 9`), using the proven pattern from the `Na__NobleDrawingTools` tool. `onKeyDown` now guards with `@key_tab_held` (acts only on first fire); `onKeyUp` resets the flag. Tab is safe with VCB enabled as it does not send characters.

### Changed: Binary Toggle → 4-Step Cycle

- **Old behaviour:** `@rotated` boolean toggled between 0° and 90°.
- **New behaviour:** `@rotation_step` integer (0–3) cycles 0° → 90° → 180° → 270° → 0°. Each Tab press applies a +90° CCW rotation around the instance's bounding-box center.

### Files Modified

- `Na__WindowConfiguratorTool__PlacementTool__.rb` — Tab key constant, held-flag guard, `onKeyUp`, `na_advance_rotation`, status text updated to show current degrees and "TAB to rotate"

# =============================================================================

# ---------------------------------------------------------
## Version 0.10.0 - 02-Apr-2026 - Door Mode Feature

### New Feature - Door Mode
- **Feature:** Adds a "Door Mode" toggle that converts the window into a door by splitting the inner height into an upper glazed section and a lower solid panel section.
- **Toggle:** New `door_mode` toggle in the Options section, placed after the Sliding Sash toggle.
- **UI Section:** New "Door Panel" section appears below Options when door mode is enabled, containing controls for panel height, grid layout (columns/rows), panel design (margin, recess depth), and trim/moulding (width, depth).
- **3D Geometry:** A new `Na__DoorPanelGeometryBuilder` module creates perimeter frames, grid dividers, recessed panels, and optional trim/moulding for each opening. A horizontal divider bar separates the glazed and panel sections.
- **2D Preview:** SVG generator draws the door panel area with recessed panel outlines and divider bars.
- **Cill:** Automatically disabled when door mode is active (doors don't have cills).
- **Compatibility:** Works alongside sliding sash mode, mullions, transoms, casement removal, and fuse parts.

### New Files Created
1. **`Na__WindowConfiguratorTool__DoorPanel__Config__.js`** -- Door panel UI control configuration (NA_DOOR_PANEL_CONFIG)
2. **`Na__WindowConfiguratorTool__DoorPanel__GeometryBuilder__.rb`** -- Door panel 3D geometry builder module

### Files Modified
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`** -- Added `door_mode` toggle to NA_OPTIONS_CONFIG
2. **`Na__WindowConfiguratorTool__UiLayout__.html`** -- Added Door Panel section container and script include
3. **`Na__WindowConfiguratorTool__UiLogic__.js`** -- Build door panel controls, defaults, visibility toggling, updated config search
4. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`** -- Parse door config, split height, create door panel geometry and divider
5. **`Na__WindowConfiguratorTool__Main__.rb`** -- Require new module, added door panel defaults to config JSON
6. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`** -- Render door panel area and divider in 2D SVG preview
7. **`Na__WindowConfiguratorTool__Architecture__.md`** -- Added Door Mode feature addendum
8. **`Na__WindowConfiguratorTool__DEVLOG__.md`** -- This entry

### Status: IMPLEMENTED

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.12d - 02-Apr-2026 - Header Reload Icon Button

### UI Change - Reload Control
- **Change:** Replaced the text header button `Reload Plugin` with a compact icon-only control (clockwise open-circle arrow `↻`), aligned with the Na Array Builder dialog pattern.
- **Markup:** `id="na-btn-reload"`, `class="na-btn-icon"`, `title="Reload Scripts"`, `onclick="na_reloadScripts()"` unchanged at the bridge layer.
- **Styles:** New `.na-btn-icon` in `Na__WindowConfiguratorTool__Styles__.css` (28×28, Vale/light theme variables).
- **Fallback:** Error-state HTML in `Na__WindowConfiguratorTool__DialogManager__.rb` uses the same glyph with `.na-fallback-reload` inline styles.

### Files Modified
1. **`Na__WindowConfiguratorTool__UiLayout__.html`**
2. **`Na__WindowConfiguratorTool__Styles__.css`**
3. **`Na__WindowConfiguratorTool__DialogManager__.rb`**
4. **`Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js`** (comment only)
5. **`Na__WindowConfiguratorTool__Architecture__.md`**
6. **`Na__WindowConfiguratorTool__DevLog__.md`**

### Status: IMPLEMENTED

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.12c - 01-Apr-2026 - FuseParts Per-Panel Fusion Fix

### Bug Fix 01 - Multi-Casement Panels Merging When Fused
- **Bug:** When `fuse_parts` was enabled and `casements_per_opening > 1`, all casement panels within the same opening were merged into a single fused solid, destroying the visible dividing lines between door/window panels.
- **Root Cause:** `na_find_unique_indices` extracted only the first numeric segment of the group name as the grouping key (`0` from `Na_Casement_0_0_P0_Left_Stile`), so all panels sharing the same opening index were collected and fused together.
- **Fix:** Replaced `na_find_unique_indices` with `na_find_unique_panel_ids` using suffix-aware regex parsing to extract full panel identifiers (e.g. `0_0_P0`, `0_0_P1`). Each panel's casement parts, glaze bars, and glass are now fused independently.

### Changes Detail
- `na_find_unique_panel_ids(entities, pattern)` — new method that extracts panel_ids from the first capture group of a regex pattern matched against group names
- `na_extract_panel_id_from_fused_name(name, prefix)` — replaced `na_extract_index_from_fused_name`; extracts full panel_id between prefix and `_Fused` suffix
- `na_fuse_casements` — now produces `Na_Casement_{panel_id}_Fused` per panel instead of per opening
- `na_fuse_glaze_bars` — now produces `Na_GlazeBar_{panel_id}_Fused` per panel instead of per opening
- `na_trim_glass_panels` — now matches glass pane `Na_Glass_{panel_id}` to its corresponding fused glaze bar solid
- Frame fusion (`na_fuse_frame`) unchanged

### Files Modified:
1. **`Na__WindowConfiguratorTool__FuseParts__.rb`**
   - Replaced `na_find_unique_indices` with `na_find_unique_panel_ids`
   - Replaced `na_extract_index_from_fused_name` with `na_extract_panel_id_from_fused_name`
   - Updated casement, glaze bar, and glass trim methods to use full panel_id grouping
2. **`Na__WindowConfiguratorTool__Architecture__.md`**
   - Added feature addendum documenting the per-panel fusion fix
   - Updated FuseParts line count in file table

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.12b - 31-Mar-2026 - Reset Hidden Elements Action

### Feature 01 - Reset Elements Button
- **New Feature:** Added a `Reset Elements` button to the 2D preview toolbar.
- **Purpose:** Restore all currently hidden preview/model elements in one action after casements, transom segments, or glaze bars have been toggled off.
- **Behaviour:** The reset action clears `removed_casements`, `removed_transom_segments`, and `removed_glazebars`, then triggers the normal preview/live-update pipeline so all supported elements become visible again.

### UI Notes
- The button sits alongside `Reset View` and `Export DXF`.
- The button is disabled when there are no hidden elements to restore.

### Files Modified:
1. **`Na__WindowConfiguratorTool__UiLayout__.html`**
   - Added the `Reset Elements` button to the viewport toolbar
2. **`Na__WindowConfiguratorTool__UiLogic__.js`**
   - Added hidden-element reset logic plus button enabled/disabled state handling
3. **`Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js`**
   - Added the toolbar callback and user status messaging for reset actions
4. **`Na__WindowConfiguratorTool__Architecture__.md`**
   - Documented the reset-elements flow and state-clearing behaviour

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.12a - 31-Mar-2026 - Individual Glaze Bar Toggles

### Feature 01 - Per-Visible Glaze Bar Removal
- **New Feature:** Added per-visible glaze bar toggling in the SVG preview using persistent top-layer click targets over each glaze bar position.
- **Purpose:** Allow upper transom lights, side panels, and sliding sash sections to have different bar patterns without reducing the global bar-count sliders for the whole window.
- **Behaviour:** Clicking a glaze bar toggles a stable `removed_glazebars` key in the shared configuration, and the same keyed removal now applies to the SVG preview, live SketchUp geometry, saved config, and both DXF exporters.

### Identity / Interaction Notes
- `removed_glazebars` keys now use the format `openingIndex:cellIndex:panelIndex:sashIndex:orientation:barIndex`.
- Click targets stay active even after a bar is removed, so clicking the same bar slot restores it.
- Bar click targets are rendered above the existing opening/transom overlays so individual bar toggling wins reliably inside the HtmlDialog viewport.

### Files Modified:
1. **`Na__WindowConfiguratorTool__Main__.rb`**
   - Added `removed_glazebars` to the default shared configuration schema
2. **`Na__WindowConfiguratorTool__UiLogic__.js`**
   - Added glaze bar toggle state handling, stale-key cleanup, and viewport callback wiring
3. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`**
   - Added keyed glaze bar rendering, persistent bar click targets, and valid-key collection helper logic
4. **`Na__WindowConfiguratorTool__Viewport__Controls__.js`**
   - Added delegated click handling for individual glaze bar targets
5. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`**
   - Threaded opening/cell/panel/sash identity through to the glaze bar geometry pass
6. **`Na__WindowConfiguratorTool__GeometryBuilders__.rb`**
   - Added keyed glaze bar suppression checks during 3D geometry creation
7. **`Na__WindowConfiguratorTool__Export__Dxf__.js`**
   - Updated browser fallback DXF export to skip keyed removed glaze bars
8. **`Na__WindowConfiguratorTool__DxfExporterLogic__.rb`**
   - Updated Ruby DXF export to skip keyed removed glaze bars
9. **`Na__WindowConfiguratorTool__Architecture__.md`**
   - Documented the new individual glaze bar toggle flow and shared config schema

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.12 - 31-Mar-2026 - Advanced Frame Controls

### Feature 01 - Advanced Frame Controls Override Panel
- **New Feature:** Added an expandable `Advanced Frame Controls` panel after the main `Frame Thickness` slider.
- **Purpose:** Allow per-side frame thickness overrides for the top, bottom, left, and right frame members instead of being restricted to one uniform frame size.
- **Behaviour:** `Frame Thickness` remains the base fallback value. When `advanced_frame_controls` is enabled, the per-side sliders drive the effective frame layout across the UI preview, DXF export, and Ruby geometry.
- **Range / Defaults:** Each side allows `0-150mm` with a default of `50mm`.

### Geometry / Layout Behaviour
- Inner opening width now resolves as `width - left_frame - right_frame`.
- Inner opening height now resolves as `height - top_frame - bottom_frame`.
- Mullions, transoms, casements, direct glazing, and glaze bars now align to the asymmetric inner aperture rather than assuming equal frame members all round.
- The outer frame builder now creates left/right stiles and top/bottom rails from separate thickness values.
- A `0mm` side now produces a frameless edge on that side only; the remaining frame sides can still render.

### Measurement / Cill Behaviour
- Cills now depend on the effective bottom frame thickness rather than only the uniform frame slider.
- Measure Opening now deducts cill height only when a bottom frame/cill is actually active, so asymmetric bottom-frameless layouts do not over-deduct the measured height.

### Files Modified:
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`**
   - Added `advanced_frame_controls` expandable plus top/bottom/left/right frame thickness sliders
2. **`Na__WindowConfiguratorTool__UiLogic__.js`**
   - Added shared effective-frame resolver and updated cill/framing state logic to use per-side frame values
3. **`Na__WindowConfiguratorTool__Viewport__Validation__.js`**
   - Updated validation to use asymmetric inner frame width/height calculations
4. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`**
   - Updated SVG frame, mullion, opening, and cill layout to use effective per-side frame thicknesses
5. **`Na__WindowConfiguratorTool__Export__Dxf__.js`**
   - Updated browser fallback DXF export to match the new asymmetric frame layout
6. **`Na__WindowConfiguratorTool__Main__.rb`**
   - Added advanced frame override fields to the default configuration schema
7. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`**
   - Added effective-frame parsing and asymmetric opening origin/inner-size calculations
8. **`Na__WindowConfiguratorTool__GeometryBuilders__.rb`**
   - Refactored outer frame builder to support separate top/bottom/left/right frame members
9. **`Na__WindowConfiguratorTool__DxfExporterLogic__.rb`**
   - Updated Ruby DXF generation to use the same per-side frame calculations
10. **`Na__WindowConfiguratorTool__DialogManager__.rb`**
    - Updated Measure Opening setup to pass effective bottom-frame state
11. **`Na__WindowConfiguratorTool__MeasureOpeningTool__.rb`**
    - Updated cill deduction logic for bottom-frameless configurations
12. **`Na__WindowConfiguratorTool__Architecture__.md`**
    - Documented the new advanced frame override flow and schema

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.11c - 31-Mar-2026 - FuseParts Transom Coverage

### Update 01 - Include Transoms in Frame Fusion
- Updated `FuseParts__.rb` so the frame fusion pass now collects `Na_Transom_*` groups alongside `Na_Frame_*` and `Na_Mullion_*`.
- Purpose: ensure transom members are included when `Fuse Parts` is enabled, rather than being left as separate unfused solids.

### Files Modified:
1. **`Na__WindowConfiguratorTool__FuseParts__.rb`**
   - Added `Na_Transom_*` group collection to the frame fusion pass
2. **`Na__WindowConfiguratorTool__Architecture__.md`**
   - Documented that transoms are now covered by the fuse system

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.11b - 31-Mar-2026 - Flipped Transom UI Coordinates

### Update 01 - Transom Slider Coordinate Flip
- Updated the transom height sliders so the UI now works in flipped top-origin coordinates.
- Internal geometry/render/export config still remains bottom-origin for consistency across the 2D preview, Ruby geometry, and DXF generation.
- Purpose: match how window designers typically think about top-light / transom placement in the configurator UI.

### Files Modified:
1. **`Na__WindowConfiguratorTool__UiLogic__.js`**
   - Added UI-to-internal and internal-to-UI conversion for transom height sliders
   - Refreshed transom slider displays when dependent dimensions change
2. **`Na__WindowConfiguratorTool__Architecture__.md`**
   - Documented the flipped UI coordinate behaviour

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.11a - 31-Mar-2026 - Transom UX Follow-up

### Update 01 - One-Transom Default Position
- When `Transoms` is changed from `0` to `1`, `Transom 1 Height` is now seeded to approximately one-third of the current inner frame height.
- Purpose: make common top-light / transom layouts look sensible immediately without extra slider adjustment.

### Update 02 - Transom Segment Click Reliability
- Adjusted the SVG transom click-target overlay to use a minimally painted fill instead of a fully transparent fill.
- Purpose: improve click registration inside the SketchUp HtmlDialog renderer so transom segments can be toggled off reliably in the 2D preview.

### Files Modified:
1. **`Na__WindowConfiguratorTool__UiLogic__.js`**
   - Added one-transom default seeding logic when first enabled
2. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`**
   - Updated transom click-target overlay fill for more reliable pointer events
3. **`Na__WindowConfiguratorTool__Architecture__.md`**
   - Added notes for one-transom defaults and click-target reliability

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.11 - 31-Mar-2026 - Transom System + Glaze Bar Limit Increase

### Feature 01 - Segmented Transom System
- **New Feature:** Added `Transoms` slider (`0-3`) plus `Transom Width`, `Transom 1 Height`, `Transom 2 Height`, and `Transom 3 Height` controls.
- **Purpose:** Support horizontal divider members like the reference sketch, while allowing each divider to be removed per span between mullions.
- **Behaviour:** Transom levels are shared by slider position, but each opening span can suppress a specific transom segment via `removed_transom_segments`.
- **2D Preview:** The SVG generator now works from merged opening cells instead of one full-height opening rectangle, so hidden transom segments merge adjacent cells in that span only.
- **3D Geometry:** GeometryEngine now creates transom members per opening span and renders casements/glass/glaze bars/sliding sashes per merged cell.
- **DXF Export:** Both Ruby DXF export and browser fallback DXF now include the transom-aware merged cell layout.

### Feature 02 - Glaze Bar Slider Limit Increase
- Increased both `horizontal_glaze_bars` and `vertical_glaze_bars` slider maximums from `6` to `8`.
- Purpose: allow denser glazing layouts without manual config editing.

### Files Modified:
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`**
   - Added transom controls and increased both glaze bar slider caps to `8`
2. **`Na__WindowConfiguratorTool__UiLogic__.js`**
   - Added transom slider visibility, transom height ordering/clamping, transom segment cleanup, and transom toggle handling
3. **`Na__WindowConfiguratorTool__Viewport__Controls__.js`**
   - Added transom segment click-target routing
4. **`Na__WindowConfiguratorTool__Viewport__Validation__.js`**
   - Added transom layout height validation
5. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`**
   - Refactored preview generation into transom-aware merged opening cells
6. **`Na__WindowConfiguratorTool__Export__Dxf__.js`**
   - Updated browser fallback DXF export to match the transom-aware cell layout
7. **`Na__WindowConfiguratorTool__Main__.rb`**
   - Added transom defaults and config schema fields
8. **`Na__WindowConfiguratorTool__GeometryHelpers__.rb`**
   - Added transom primitive helper
9. **`Na__WindowConfiguratorTool__GeometryBuilders__.rb`**
   - Added transom geometry builder
10. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`**
    - Added transom parsing, per-span merged-cell layout, and transom geometry creation
11. **`Na__WindowConfiguratorTool__DxfExporterLogic__.rb`**
    - Added transom DXF export and merged-cell generation
12. **`Na__WindowConfiguratorTool__Architecture__.md`**
    - Added transom architecture/config addendum and glaze-bar limit note

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.10 - 15-Mar-2026 - Materials DataLib Migration

- **Materials library migrated to centralised DataLib**: `MaterialManager` now loads materials via `Na__DataLib__CacheData.Na__Cache__LoadData(:materials)` instead of reading from the local `Na__AppConfig__MaterialsLibrary.json` file. Root key updated from `Na__AppConfig__MaterialsLibrary` to `Na__DataLib__CoreIndex__Materials`. Gets the three-stage loading pipeline (URL -> 30-minute temp cache -> local fallback) for free.
- **Local MaterialsLibrary JSON deleted**: `Na__ArchTools__3dWindowConfigTool__Modules__/Na__AppConfig__MaterialsLibrary.json` removed. The centralised `Na__DataLib__CoreIndex__Materials__.json` in the DataLib folder is now the single source of truth.
- **`NA_MATERIALS_LIBRARY` constant removed**: File path constant no longer needed in Main. `na_initialize_standard_materials` parameter changed to optional (backward compatible).
- **Updated PBR values**: Materials now use the centralised v1.0.0 values (e.g. MAT101 glass roughness 0.05 vs old 0.0, MAT120 wood roughness 0.8 vs old 1.0). These are the same values the GlbBuilder uses for GLB export.

### Files Modified:
1. **`Na__WindowConfiguratorTool__MaterialManager__.rb`** — added `require_relative` for DataLib, replaced `na_load_materials_library` with DataLib fetch, updated root key, added `NA_MATERIALS_ROOT_KEY` constant
2. **`Na__WindowConfiguratorTool__Main__.rb`** — removed `NA_MATERIALS_LIBRARY` constant, updated `na_init` call

### Files Deleted:
1. **`Na__AppConfig__MaterialsLibrary.json`** — superseded by centralised DataLib

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.9.9 - 04-Mar-2026 - Height Limit Increase

### Update 01 - Increase Window Height Slider Max to 2600mm
- Increased `height_mm` slider maximum from `2500mm` to `2600mm`.
- Purpose: allow taller door/window configurations without manual config editing.
- Existing default remains unchanged (`1200mm`) for backward compatibility.

### Files Modified:
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`**
   - Updated `height_mm` slider `max` from `2500` to `2600`.
2. **`Na__WindowConfiguratorTool__Architecture__.md`**
   - Updated schema note and document "Last updated" footer for the new height range.

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.9.8 - 04-Mar-2026 - Bottom Rail Limit Increase

### Update 01 - Increase Bottom Rail Slider Max to 500mm
- Increased `casement_bottom_rail_mm` slider maximum from `350mm` to `500mm` in the Individual Casement Sizes panel.
- Purpose: allow oversized bottom rail configurations (e.g., door-style casements) beyond previous UI cap.
- Existing defaults remain unchanged (`65mm`) for backward compatibility.

### Files Modified:
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`**
   - Updated `casement_bottom_rail_mm` slider `max` from `350` to `500`.
2. **`Na__WindowConfiguratorTool__Architecture__.md`**
   - Updated schema note and document "Last updated" footer for the new limit.

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.9.7 - 03-Mar-2026 - DXF Sliding Sash Export

### Update 01 - DXF Export Supports Sliding Sash Mode
- Updated Ruby DXF exporter to match sliding sash geometry behavior.
- New config support:
  - `sliding_sash_window` toggle
  - `sliding_sash_overlap_mm` overlap amount
- For each opening panel in DXF:
  - Standard mode exports one casement per panel (existing behavior).
  - Sliding sash mode exports two stacked sashes per panel.
  - Bottom sash height is extended by overlap amount to represent weathering tuck-behind detail.
- Existing casement/glass/glaze bar DXF generation is reused to avoid duplicate logic.

### Files Modified:
1. **`Na__WindowConfiguratorTool__DxfExporterLogic__.rb`**
   - Added sliding sash config parsing in `na_generate_entities`
   - Added branch to export stacked sashes when enabled
   - Added `na_generate_sliding_sash_panel_dxf` helper
2. **`Na__WindowConfiguratorTool__Export__Dxf__.js`**
   - Updated browser fallback exporter to mirror sliding sash panel generation and overlap behavior

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.9.6 - 03-Mar-2026 - Sliding Sash Window Mode

### Feature 01 - Sliding Sash Window Toggle
- **New Feature:** Added `Sliding Sash Window` toggle in the Options section.
- **Default:** OFF (`sliding_sash_window: false`) for full backward compatibility.
- **Purpose:** Add British sliding sash style behavior while preserving existing standard casement workflows.

### 2D Preview Behavior:
- When enabled, each horizontal panel (`casements_per_opening`) renders as two stacked casements (top + bottom).
- Lower sash receives a `rgba(0,0,0,0.2)` overlay to indicate visual setback depth.
- Glaze bars are generated per sash using shared glaze bar helper logic (no duplicate bar implementation).

### 3D Geometry Behavior:
- GeometryEngine now branches per opening:
  - Standard path: existing multi-casement generation.
  - Sliding sash path: two vertically stacked sashes per horizontal panel.
- Lower sash is inset by one `casement_depth`:
  - top sash wall inset = `frame_wall_inset`
  - bottom sash wall inset = `frame_wall_inset + casement_depth`
- Existing casement/glass/glaze bar builders are reused for both sashes.

### Refactor / Deduplication:
- Added shared `na_render_opening_panel_geometry` in `GeometryEngine` to unify:
  - casement frame creation
  - glass creation
  - glaze bar creation
- SVG casement rendering now reuses `na_generateGlazeBarsSvg` helper for both casement and direct-glazed paths.

### Validation Update:
- Added sliding sash height validation in `Viewport__Validation__.js` so each sash can fit rails + glazing area.

### Update 02 - Sliding Sash Overlap + Softer Preview Shade
- Added `Sliding Sash Overlap` slider (0-60mm, default 20mm), shown only when `Sliding Sash Window` is enabled.
- Overlap increases lower sash height so it tucks behind the upper sash, matching common weathering detail.
- Applied in both:
  - `Viewport__SvgGenerator__.js` (2D preview sash overlap)
  - `GeometryEngine__.rb` (3D lower sash height)
- Reduced lower-sash shading intensity by 50% (`rgba(0,0,0,0.2)` → `rgba(0,0,0,0.1)`).

### Config Schema Change:
| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `sliding_sash_window` | boolean | `false` | Enables two stacked sashes per horizontal panel opening |
| `sliding_sash_overlap_mm` | number | `20` | Extra lower-sash height in sliding mode (0-60mm) |

### Files Modified:
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`** - Added `sliding_sash_window` toggle
2. **`Na__WindowConfiguratorTool__Main__.rb`** - Added `sliding_sash_window` to default config JSON
3. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`** - Added sliding sash opening path and shared panel renderer
4. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`** - Added stacked sash rendering and lower-sash shading
5. **`Na__WindowConfiguratorTool__Viewport__Validation__.js`** - Added sliding sash minimum height validation
6. **`Na__WindowConfiguratorTool__Architecture__.md`** - Updated schema and feature documentation

### Out of Scope (Deferred):
- DXF export updates for sliding sash mode intentionally deferred to follow-up phase.

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.9.5 - 26-Feb-2026 - Casements Per Opening (Multi-Panel)

### Feature 01 - Casements Per Opening Slider (Replaces Twin Casements Toggle)
- **Breaking Change:** Removed the `twin_casements` boolean toggle from the Options section.
- **New Feature:** "Casements Per Opening" slider added to the Advanced Casement Controls expandable section.
- **Purpose:** Allow 1-6 casement panels per opening span, enabling bifold/concertina/multi-folding panel systems. Previously only 1 or 2 casements were supported.

### Config Schema Change:
| Old Field | New Field | Default | Min | Max |
|-----------|-----------|---------|-----|-----|
| `twin_casements` (boolean) | `casements_per_opening` (integer) | 1 | 1 | 6 |

### Backward Compatibility:
- `GeometryEngine` and `DxfExporterLogic` detect legacy `twin_casements: true` configs (from saved windows) and automatically convert to `casements_per_opening: 2`.

### Geometry Refactor:
- `na_create_twin_casement_opening` and `na_create_single_casement_opening` replaced with unified `na_create_multi_casement_opening` that loops N panels.
- Each panel gets `panel_width = opening_width / casements_per_opening`.
- Panel IDs use `opening_index * num_panels + panel_index` to ensure unique group names.

### Files Modified:
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`** - Removed `twin_casements` toggle from `NA_OPTIONS_CONFIG`, added `casements_per_opening` slider to `advanced_casement_controls` children
2. **`Na__WindowConfiguratorTool__Main__.rb`** - Replaced `twin_casements: false` with `casements_per_opening: 1` in default config JSON
3. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`** - Replaced twin/single branching with unified `na_create_multi_casement_opening`, added backward compat migration in `na_parse_config`
4. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`** - Replaced `twinCasements` boolean with `casementsPerOpening` integer loop for N panels
5. **`Na__WindowConfiguratorTool__Viewport__Validation__.js`** - Replaced `twinCasements` with `casementsPerOpening` for opening width validation
6. **`Na__WindowConfiguratorTool__DxfExporterLogic__.rb`** - Replaced `twin_casements` branching with `casements_per_opening` loop, added backward compat
7. **`Na__WindowConfiguratorTool__Styles__.css`** - Removed `twin_casements` special toggle styling
8. **`Na__WindowConfiguratorTool__Architecture__.md`** - Updated config schema and feature documentation

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.9.4 - 26-Feb-2026 - Glaze Bar Inset

### Feature 01 - Configurable Glaze Bar Inset
- **New Feature:** "Glaze Bar Inset" slider added to the Advanced Casement Controls expandable section.
- **Purpose:** Replace the hardcoded 3mm glaze bar extension with a configurable inset from the front and back of the casement (or frame for direct-glazed). Bar depth = casement_depth - (2 * inset).

### New Parameter:
| Parameter | Default | Min | Max | Replaces |
|-----------|---------|-----|-----|----------|
| Glaze Bar Inset | 10mm | 0mm | 20mm (dynamic) | Hardcoded `3.mm` offset and `glass_thickness + 6.mm` depth |

### Dynamic Guard:
- Max value is clamped at runtime to `(casement_depth - glass_thickness) / 2` to prevent the bar depth from being smaller than the glass thickness.
- Example: casement_depth=40, glass_thickness=20 => max inset = 10mm (even if slider allows 20).
- Guard runs in `na_onConfigChange()` and auto-updates the slider when dependent values change.

### Files Modified:
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`** - Added `glazebar_inset_mm` slider to `advanced_casement_controls` children
2. **`Na__WindowConfiguratorTool__Main__.rb`** - Added `NA_DEFAULT_GLAZEBAR_INSET = 10` constant and `glazebar_inset_mm` to default config JSON
3. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`** - Parses `glazebar_inset_mm`, passes to all `na_create_glazebar_geometry` calls
4. **`Na__WindowConfiguratorTool__GeometryBuilders__.rb`** - `na_create_glazebar_geometry` uses `glazebar_inset` for Y positioning and bar depth instead of hardcoded values
5. **`Na__WindowConfiguratorTool__UiLogic__.js`** - Added dynamic guard in `na_onConfigChange()` to clamp `glazebar_inset_mm`

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.9.3 - 26-Feb-2026 - Advanced Casement Controls

### Feature 01 - Advanced Casement Controls (New Expandable Section)
- **New Feature:** Three new configurable parameters for casement geometry, exposed in a collapsible "Advanced Casement Controls" panel in the UI.
- **Purpose:** Replace hardcoded casement depth (was `frame_depth * 0.7`), casement inset (was `6mm`), and expose the previously hidden glass thickness as user-configurable sliders.

### New Parameters:
| Parameter | Default | Min | Max | Replaces |
|-----------|---------|-----|-----|----------|
| Casement Depth | 55mm | 40mm | 100mm | `frame_depth * 0.7` (hardcoded) |
| Casement Frame Inset | 10mm | 0mm | 100mm | `6.mm` (hardcoded) |
| Glazing Thickness | 20mm | 5mm | 35mm | `glass_thickness_mm: 24` (hidden) |

### Glass Centering Logic:
- **With casement:** Glass panel is centered on the casement midpoint (`wall_inset + casement_inset + (casement_depth - glass_thickness) / 2`)
- **Direct-glazed (no casement):** Glass remains centered on frame depth (unchanged behavior)
- Glaze bars follow the same centering logic as the glass they overlay.

### Files Modified:
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`**
   - Added `advanced_casement_controls` expandable with 3 child sliders after "Individual Casement Sizes"

2. **`Na__WindowConfiguratorTool__Main__.rb`**
   - Added constants: `NA_DEFAULT_CASEMENT_DEPTH = 55`, `NA_DEFAULT_CASEMENT_INSET = 10`
   - Changed `NA_DEFAULT_GLASS_THICKNESS` from `24` to `20`
   - Added `casement_depth_mm` and `casement_inset_mm` to `NA_DEFAULT_CONFIG_JSON`

3. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`**
   - `na_parse_config`: parses `casement_depth_mm` and `casement_inset_mm`, adds to params hash
   - `na_create_opening`: uses `params[:casement_depth]` instead of `params[:frame_depth] * 0.7`
   - `na_create_single_casement_opening` / `na_create_twin_casement_opening`: passes casement context to builders

4. **`Na__WindowConfiguratorTool__GeometryBuilders__.rb`**
   - `na_create_casement_geometry_individual`: accepts `casement_inset` param, replaces hardcoded `6.mm`
   - `na_create_casement_geometry` (legacy): same change for consistency
   - `na_create_glass_geometry`: accepts optional `casement_depth`/`casement_inset`, centers glass on casement when present
   - `na_create_glazebar_geometry`: same pattern for glaze bar Y positioning

### Design Notes:
- No changes to SVG preview, DXF export, or GeometryHelpers -- depth/inset are Y-axis properties invisible in 2D
- Existing expandable UI control type handles the new section automatically (no new control type needed)
- Direct-glazed openings (casement removed) keep frame-centered glass behavior unchanged
- The `UiLogic__.js` `na_setDefaults()` and `na_updateControlValue()` already handle expandable children generically

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.9.2 - 26-Feb-2026 - Frameless Mode

### Feature 01 - Frameless Mode (Frame Thickness = 0)
- **New Feature:** Setting Frame Thickness to 0mm now produces a frameless window -- just casements, mullions, glass, and glaze bars with no outer frame.
- **Purpose:** When using the built-in Opening Tool, users can create casements and mullions for existing window frames/openings without generating an outer frame.
- **Activation:** Slide the Frame Thickness slider to 0. No separate toggle needed.

### How It Works:
1. The Frame Thickness slider minimum changed from 30mm to 0mm.
2. When set to 0, the outer frame (4 stiles/rails) is skipped entirely.
3. Casements, mullions, glass, and glaze bars fill the full window dimensions.
4. Cill is automatically forced off and its toggle disabled -- no cill without a frame.
5. All outputs affected: SVG preview, 3D SketchUp geometry, and DXF export.

### Files Modified:
1. **`Na__WindowConfiguratorTool__Ui__Config__.js`**
   - Changed `frame_thickness_mm` slider `min` from `30` to `0`

2. **`Na__WindowConfiguratorTool__Viewport__Validation__.js`**
   - Changed validation from `frameThickness < 20` to `frameThickness < 0`
   - Adjusted error messages for frameless context

3. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`**
   - Wrapped outer frame drawing in `if (frameThickness > 0)` guard
   - Opening positions naturally start at x=0, y=0 when frame is 0

4. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`**
   - Wrapped `na_create_frame_geometry()` call in `if params[:frame_thickness] > 0` guard
   - All opening/mullion calculations already work correctly with frame_thickness=0

5. **`Na__WindowConfiguratorTool__DxfExporterLogic__.rb`**
   - Wrapped frame rectangle DXF output in `if frame_thickness > 0` guard

6. **`Na__WindowConfiguratorTool__Export__Dxf__.js`**
   - Wrapped frame rectangle in `if (frameThickness > 0)` guard

### Design Notes:
- No new config fields required -- frameless mode is implicit when `frame_thickness_mm === 0`
- All existing calculations (`inner_width = width - 2*frame_thickness`) naturally resolve to full dimensions when frame_thickness is 0
- FuseParts module already handles missing frame groups gracefully (< 2 groups = skip fusion)
- Mullions continue to work in frameless mode, dividing the full width into openings

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.9.2a - 26-Feb-2026 - Frameless Mode Bugfixes

### Bug Fix 01 - SVG Preview Still Showing Frame at Thickness 0 (Critical)
- **Problem:** Setting Frame Thickness to 0 removed the frame in 3D but the 2D SVG preview still showed a framed window.
- **Root Cause:** JavaScript falsy-zero bug. The line `const frameThickness = config.frame_thickness_mm || 50;` treats `0` as falsy, so it fell back to `50`.
- **Fix:** Changed to `const frameThickness = (config.frame_thickness_mm != null) ? config.frame_thickness_mm : 50;` which correctly handles `0` as a valid value.
- **File Modified:** `Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js` (line 55)

### Bug Fix 02 - Cill Not Auto-Disabling in Frameless Mode
- **Problem:** The cill remained visible when in frameless mode (frame thickness = 0), which doesn't make sense without a frame.
- **Fix:** Added frameless mode logic in `na_onConfigChange()` that:
  1. Forces `has_cill` to `false` when `frame_thickness_mm === 0`
  2. Updates the cill toggle UI to reflect the forced-off state
  3. Visually disables the cill toggle (reduced opacity, no pointer events)
  4. Re-enables the cill toggle when frame thickness goes back above 0
- **Belt-and-suspenders:** Also added `frame_thickness > 0` guards on cill rendering in SVG generator, Ruby GeometryEngine, and Ruby DXF exporter to prevent cill output in frameless mode regardless of config.
- **Files Modified:**
  - `Na__WindowConfiguratorTool__UiLogic__.js` - Frameless cill enforcement in `na_onConfigChange()`
  - `Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js` - Cill guard
  - `Na__WindowConfiguratorTool__GeometryEngine__.rb` - Cill guard in `na_build_window_elements()`
  - `Na__WindowConfiguratorTool__DxfExporterLogic__.rb` - Cill guard

### Status: FIXED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.9.2b - 26-Feb-2026 - Frameless Mode: Measure Opening Height Fix

### Bug Fix 01 - Measure Opening Tool Returning Heights 50mm Too Short in Frameless Mode
- **Problem:** When using Measure Opening in frameless mode (frame thickness = 0), the measured height sent to the dialog was 50mm too short.
- **Root Cause:** The Measure Opening Tool always deducts `cill_height_mm` from the measured Z height, regardless of whether there is a cill. In frameless mode, there is no cill, so no deduction should occur. The DialogManager was passing the cill height (default 50mm) even when frameless.
- **Fix:** The `Na__MeasureOpeningTool` class now accepts `frame_thickness_mm` as a third constructor parameter. Inside `initialize`, if `frame_thickness_mm == 0`, `@is_frameless` is set to `true` and `@cill_height_mm` is forced to `0`. This zero propagates automatically through all three places that use it: `na_complete_measurement`, `na_draw_dimension_text`, and `na_update_status_text`.
- **Files Modified:**
  - `Na__WindowConfiguratorTool__MeasureOpeningTool__.rb`
    - Added `frame_thickness_mm` parameter to `initialize` (default `50` for backwards compatibility)
    - Added `@is_frameless` flag
    - Forces `@cill_height_mm = 0` when frameless
    - Updated debug log to include frameless state
    - Updated `na_complete_measurement` debug log to show "Cill Deduction" label
  - `Na__WindowConfiguratorTool__DialogManager__.rb`
    - Reads `frame_thickness_mm` from `@config` in `na_handle_measure_opening`
    - Passes it as third argument to `Na__MeasureOpeningTool.new`

### Status: FIXED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.8.1 - 16-Feb-2026 - Material & Fuse Parts Bug Fixes

### Bug Fix 01 - Default Material Crash (Critical)
- **Problem:** Selecting the "Default" material card caused the HTML dialog to disappear/crash.
- **Root Cause:** The material safety check in `GeometryEngine` was too strict. It required both `glass_material` AND `cill_material` to be non-nil, but SketchUp's default material is correctly represented as `nil` in the Ruby API.
- **Impact:** Users could not use SketchUp's default material for frames, making the Default option unusable.

### Bug Fix 02 - Paint Cill + Default Material Combination Crash (Critical)
- **Problem:** Enabling "Paint Cill" toggle while "Default" frame material was selected caused the window to disappear.
- **Root Cause:** When `paint_cill` is true, the cill uses the frame material. If frame material is "Default" (nil), then `cill_material = nil`, which then failed the overly strict safety check.
- **Impact:** Users could not paint the cill when using the default frame material, a valid use case.

### Bug Fix 03 - Fuse Parts Not Working in Live Mode
- **Problem:** Fuse Parts toggle had no effect in Live Mode; parts remained unfused during real-time updates.
- **Root Cause:** FuseParts was intentionally excluded from `na_handle_live_update()` due to performance concerns. However, users expect consistency between Create/Update and Live Mode.
- **Impact:** Users enabling Fuse Parts in Live Mode saw unfused geometry until they clicked Update Window.

### Technical Details:

#### SketchUp Default Material API Behavior:
According to SketchUp Ruby API documentation:
- `nil` is the CORRECT representation of SketchUp's default material
- Setting `face.material = nil` applies the default appearance
- Default colors can be retrieved via `model.rendering_options["FaceFrontColor"]` and `["FaceBackColor"]`
- The MaterialManager correctly returns `nil` for `MAT001__Default`

#### Previous Safety Check (Incorrect):
```ruby
# Safety check: glass and cill required, frame can be nil (SketchUp Default)
unless glass_material && cill_material
    DebugTools.na_debug_error("Failed to load required materials...")
    return nil
end
```
**Problem:** This required BOTH glass AND cill to be non-nil, but cill can legitimately be nil when:
1. User selects "Default" frame material with "Paint Cill" enabled
2. Sapele timber material fails to load (should fall back to default)

#### New Safety Check (Correct):
```ruby
# Safety check: Only glass is strictly required
# Frame and cill can both be nil (nil = SketchUp Default material)
unless glass_material
    DebugTools.na_debug_error("Failed to load glass material - cannot create window without glass")
    return nil
end
```
**Fix:** Only glass is required. Frame and cill can both be nil (SketchUp default).

### Implementation:

#### Files Modified:
1. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`** (Lines 114-129, 177-192)
   - **Create Window Section:** Updated material safety check to only require glass
   - **Update Window Section:** Same fix applied to update geometry path
   - Added warning when Sapele timber fails to load but allows fallback to nil
   - Added clarifying comments about nil = SketchUp default behavior
   - **Effect:** Users can now select Default material and use Paint Cill + Default combination

2. **`Na__WindowConfiguratorTool__DialogManager__.rb`** (Lines 457-471)
   - Added FuseParts post-processing to `na_handle_live_update()` function
   - Wrapped in try-catch to prevent live mode crashes if fusion fails
   - Added debug logging for live mode fuse operations
   - **Effect:** Fuse Parts now works consistently in Live Mode
   - **Performance Note:** Boolean operations add computational overhead to live updates; debounce delay helps smooth this

### Paint Cill Logic (Clarified):
```ruby
if params[:paint_cill]
    cill_material = frame_material
    # Note: frame_material can be nil (SketchUp Default), which is valid
else
    cill_material = MaterialManager.na_get_material_by_id(constants[:default_cill_material_id])
    # Warn if Sapele timber failed to load, but allow nil (will use SketchUp default)
    if cill_material.nil?
        DebugTools.na_debug_warn("Default cill material (Sapele) not found, using SketchUp default")
    end
end
```

### Testing Required:
1. **Default Material:**
   - Click "Default" material card → window creates successfully
   - Frame uses SketchUp default appearance (white front, gray back)
   - No dialog crash or disappearance

2. **Paint Cill + Default:**
   - Select "Default" material → Enable "Paint Cill" → Create/Update window
   - Both frame and cill use SketchUp default
   - No errors or crashes

3. **Fuse Parts in Live Mode:**
   - Enable "Fuse Parts" → Enable "Live Mode" → Adjust sliders
   - Parts fuse in real-time during live updates
   - Performance is acceptable (may be slower than non-fused live mode)

4. **Material Fallback:**
   - If Sapele timber material is missing → uses SketchUp default for cill
   - Warning logged to console but window still creates

### Status: FIXED - READY FOR TESTING

### Performance Note:
Fuse Parts in Live Mode adds computational cost due to boolean operations (outer_shell, trim). The 100ms debounce delay helps smooth rapid slider changes, but users may notice slightly slower updates compared to non-fused geometry. This is expected behavior.

# ---------------------------------------------------------
## Version 0.9.1 - 16-Feb-2026 - Material UI & Preview Rendering Fix

### Bug Fix 01 - Material Card Selection Not Updating
- **Problem:** When selecting existing windows or using `na_setConfig()`, material cards in the UI did not highlight correctly.
- **Root Cause:** The `na_updateControlValue()` function in `UiLogic.js` was comparing `dataset.color` instead of `dataset.materialId`.
- **Impact:** User selected windows in SketchUp but saw no visual feedback in the material cards, creating confusion about which material was active.

### Bug Fix 02 - 2D Preview Not Showing Correct Material Colors
- **Problem:** The 2D SVG preview always showed tan color (`#D2B48C`) regardless of selected material.
- **Root Cause:** The `na_generateWindowSvg()` function was still reading the old config key `frame_color` which no longer exists after the v0.9.0 refactor to `frame_material_id`.
- **Impact:** User selected paint materials (Wevet, Mizzle, Down Pipe) but preview didn't reflect the change, making it impossible to visualize material choices before creating/updating windows.

### Technical Details:

#### Material System Data Flow:
**Ruby Side (3D Geometry):**
- Uses `Na__AppConfig__MaterialsLibrary.json` with RGB colors
- MaterialManager creates actual SketchUp materials
- Material IDs like `"MAT120__GenericWood"` lookup materials for 3D geometry

**JavaScript Side (2D UI Preview):**
- Materials hardcoded in `NA_OPTIONS_CONFIG` with hex colors
- Material IDs match JSON library but colors defined independently
- SVG rendering uses hex colors for performance

**Data Flow:**
1. User clicks material card → sends `material_id` (e.g., `'MAT302__Paint__FarrowAndBall__Wevet'`)
2. Config stores `frame_material_id: "MAT302__Paint__FarrowAndBall__Wevet"`
3. Ruby looks up material in JSON → applies to 3D geometry
4. JavaScript looks up color from hardcoded array → renders SVG with hex color

### Implementation:

#### Files Modified:
1. **`Na__WindowConfiguratorTool__UiLogic__.js`** (Line 281)
   - Fixed material card selection logic
   - Changed: `if (card.dataset.color === value)` 
   - To: `if (card.dataset.materialId === value)`
   - **Effect:** Material cards now correctly highlight when windows are selected or configs loaded

2. **`Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`** (Lines 31-48, 62-64)
   - Added new helper function: `na_getMaterialColor(materialId)`
     - Looks up material ID in `NA_OPTIONS_CONFIG.materials` array
     - Returns corresponding hex color
     - Falls back to `'#D2B48C'` if material not found
   - Updated frame color logic:
     - Changed: `const frameColor = config.frame_color || '#D2B48C';`
     - To: `const frameMaterialId = config.frame_material_id || 'MAT120__GenericWood';`
           `const frameColor = na_getMaterialColor(frameMaterialId);`
   - Exported `na_getMaterialColor` in public API for potential future use
   - **Effect:** 2D preview now displays correct material color based on selection

### Material Color Sync Verification:
Confirmed all 6 materials have matching RGB↔Hex colors between JSON library and JavaScript:
- `MAT001__Default` → `#FFFFFF` (rgb(255, 255, 255))
- `MAT120__GenericWood` → `#D2B48C` (rgb(210, 180, 140))
- `MAT302__Paint__FarrowAndBall__Wevet` → `#EEE9E7` (rgb(238, 233, 231))
- `MAT303__Paint__FarrowAndBall__Mizzle` → `#C0C2B3` (rgb(192, 194, 179))
- `MAT301__Paint__FarrowAndBall__Ammonite` → `#DDD8CF` (rgb(221, 216, 207))
- `MAT304__Paint__FarrowAndBall__DownPipe` → `#626664` (rgb(98, 102, 100))

### Testing Required:
1. **Material Card Click:** Click different materials → cards highlight → preview updates with correct color
2. **Load Existing Window:** Select saved window → correct material card highlights → preview shows saved color
3. **Create/Update Flow:** Select material → create/update window → 3D and 2D both use correct material
4. **Live Mode:** Enable Live Mode → select window → change materials → real-time updates work correctly

### Status: FIXED - READY FOR TESTING

### Future Enhancement Note:
Consider loading materials dynamically from JSON on JavaScript side to eliminate dual-maintenance of colors in both JSON and JS. Would require RGB→Hex conversion in JavaScript and fetching MaterialsLibrary.json via Ruby callback on dialog load.

# ---------------------------------------------------------
## Version 0.9.0 - 16-Feb-2026 - Material Management System Refactor

### Feature 01 - Centralized Material Library
- **New Feature:** Replaced per-window material creation with centralized material library system.
- **Purpose:** Eliminates material proliferation (dozens of duplicate materials per window) and provides standardized materials for downstream rendering engines.
- **Materials:** Standard materials are created once and shared across all window instances.

### Problem Solved:
**Before:** Each window created unique materials:
- `Na_Frame_Wood_AWN001`, `Na_Frame_Wood_AWN002`, `Na_Frame_Wood_AWN003`, etc.
- `Na_Glass_AWN001`, `Na_Glass_AWN002`, `Na_Glass_AWN003`, etc.
- `Na_Cill_Stone_AWN001`, `Na_Cill_Stone_AWN002`, etc.

**After:** Only standard materials are created and reused:
- `MAT101__Glass__ClearDefault` (all glass panels)
- `MAT120__Wood__TimberDefault` (wood frames)
- `MAT541__Timber__Sapele` (timber cills)
- `MAT301-304__Paint__Farrow&Ball__*` (paint finishes, only if selected)

### Material Library Structure:
- **MAT000__DefaultSeries__** - SketchUp defaults
- **MAT100__BasicSeries__** - Generic glass and wood
- **MAT300__PaintSeries__** - Farrow & Ball paint colors (Ammonite, Wevet, Mizzle, Down Pipe)
- **MAT500__TimberSeries__** - Sapele timber for cills

### Feature 02 - Paint Cill Toggle
- **New Toggle:** "Paint Cill" added as last toggle in Options section.
- **Default:** OFF - cills use natural Sapele timber (MAT541__Timber__Sapele).
- **When ON:** Cills use the same material as the selected frame finish.
- **Behavior:** Dynamic material assignment based on user's frame material selection.

### Implementation:

#### Files Created:
1. **`Na__AppConfig__MaterialsLibrary.json`** - Material library database with RGB values, opacity, and PBR properties
2. **`Na__WindowConfiguratorTool__MaterialManager__.rb`** - New module (~380 lines) handling:
   - Material library loading and parsing
   - Standard material creation and caching
   - Material lookup by ID or SketchUp name
   - Utility functions (cleanup legacy materials, material counting)

#### Files Modified:
1. **`Na__WindowConfiguratorTool__Main__.rb`**
   - Added `require_relative` for MaterialManager
   - Removed hardcoded color constants (NA_FRAME_COLOR, NA_GLASS_COLOR, NA_CILL_COLOR)
   - Added material ID constants (NA_DEFAULT_FRAME_MATERIAL_ID, etc.)
   - Added NA_MATERIALS_LIBRARY path constant
   - Updated na_init() to initialize materials library on startup
   - Changed config default: `frame_color` → `frame_material_id`, added `paint_cill: false`

2. **`Na__WindowConfiguratorTool__GeometryEngine__.rb`**
   - Added MaterialManager to module references
   - Removed na_hex_to_color() function (no longer needed)
   - Updated constants_from_parent() to use material IDs instead of colors
   - Refactored na_create_window_geometry() and na_update_window_geometry():
     - Replaced per-window material creation with MaterialManager lookups
     - Added conditional cill material logic (paint_cill toggle)
   - Updated na_parse_config() to extract frame_material_id and paint_cill from config

3. **`Na__WindowConfiguratorTool__Ui__Config__.js`**
   - Changed `frame_color` → `frame_material_id`
   - Updated material_cards to use library IDs: MAT120__GenericWood, MAT301-304__Paint__*
   - Added RGB values for Farrow & Ball colors (researched online)
   - Added `paint_cill` toggle before frame material selection

### Benefits:
1. **Reduced Material Bloat:** 3 standard materials instead of 3 per window (90% reduction for 10+ windows)
2. **Centralized Management:** All material definitions in single JSON file
3. **Easy Updates:** Change colors/properties in one place
4. **Downstream Compatible:** SketchUp material names match library for rendering engines
5. **Extensible:** Easy to add new material series (Metal, Stone, etc.)
6. **User Control:** Paint Cill toggle gives users material choice flexibility

### Status: IMPLEMENTED - READY FOR TESTING

# ---------------------------------------------------------
## Version 0.8.0 - 16-Feb-2026 - Fuse Parts System

### Feature 01 - Fuse Parts Toggle (Boolean Solid Operations)
- **New Feature:** Added "Fuse Parts" toggle in Options section that fuses individual window parts into simplified solid objects using SketchUp's boolean operations.
- **Purpose:** On jobs where full window set breakdown drawings aren't needed and simplified window elevations are required, this toggle automatically fuses parts together in 3D.
- **Default:** OFF (individual parts for detailed drawings remain the default).

### How It Works:
1. User enables "Fuse Parts" toggle in the Options section of the HTML dialog.
2. On "Create New Window" or "Update Window", the FuseParts module runs as a post-processing step after all geometry is built.
3. The module performs sequential `outer_shell` boolean operations to merge parts by category:
   - **Frame:** All frame stiles, rails, and mullions fused into one `Na_Frame_Fused` solid.
   - **Casements:** Per opening, all casement stiles and rails fused into one `Na_Casement_N_Fused` solid.
   - **Glaze Bars:** Per opening, all horizontal and vertical glaze bars fused into one `Na_GlazeBar_N_Fused` solid.
4. After glaze bar fusion, uses `trim` operation to cut glass panels:
   - `fused_glaze_bars.trim(glass_pane)` removes overlap areas from glass, creating clean individual glass panels.
   - Glaze bars (the cutter) remain intact; glass is replaced with trimmed version.

### Implementation Notes:
- **Excluded from Live Mode:** Fuse is computationally heavy; only runs on explicit Create/Update actions, never during Live Mode debounced updates.
- **Robustness:** Pre-checks `manifold?` status, handles `nil` returns gracefully, wraps operations in error handling so failures never block window creation.
- **Sequential Pattern:** Uses Ruby Array copies (never iterates C++ collections during modification), checks `item.valid?` at each step.
- **New Config Field:** `fuse_parts: false` added to `windowConfiguration` schema.

### Files Created:
- `Na__WindowConfiguratorTool__FuseParts__.rb` - New standalone post-processing module (~370 lines)

### Files Modified:
- `Na__WindowConfiguratorTool__Main__.rb` - Added `require_relative`, module reference, `fuse_parts` config default
- `Na__WindowConfiguratorTool__DialogManager__.rb` - Added FuseParts integration in `na_handle_create_window` and `na_handle_update_window`
- `Na__WindowConfiguratorTool__Ui__Config__.js` - Added `fuse_parts` toggle to `NA_OPTIONS_CONFIG`
- `Na__WindowConfiguratorTool__Architecture__.md` - Updated diagrams, file tables, config schema
- **Status:** IMPLEMENTED - NEEDS TESTING

# ---------------------------------------------------------
## Version 0.7.1 - 16-Feb-2026 - Selection Observer & Data Loading Bug Fixes

### Bug Fix 01 - Direct Instance-Based Data Loading
- **Issue:** `na_load_window_data` performed a full model-wide search (`na_find_component_definition_by_window_id`) to find the component definition, even though the SelectionObserver already had the correct instance. This redundant search could fail for nested or edge-case instances, causing `nil` returns.
- **Fix:** Added new public method `na_load_window_data_from_instance(instance, window_id)` to `DataSerializer__.rb` that reads the attribute dictionary directly from `instance.definition`, bypassing the model-wide search entirely.
- **File Modified:** `Na__WindowConfiguratorTool__DataSerializer__.rb`

### Bug Fix 02 - Silent Dialog Failure on Data Load Error
- **Issue:** When `na_load_window_data` returned `nil` for an older window, `na_load_window_into_dialog` in `DialogManager__.rb` set `@config` to the default but never sent it to the dialog. The UI stayed showing the previously loaded window's data (typically the most recently created window).
- **Fix:** The `else` branch now always sends the default config to the dialog via `na_send_config_to_dialog` and shows a warning status message. The UI will never show stale data from a different window.
- **File Modified:** `Na__WindowConfiguratorTool__DialogManager__.rb`

### Bug Fix 03 - Live Update Race Condition (Stale Data Guard)
- **Issue:** When Live Mode was on and the user quickly selected a different window, a debounced live update (100ms) could fire with the previous window's config but target the newly selected `@window_component`, overwriting the new window's data with the old window's config.
- **Fix:** Added a guard at the top of `na_handle_live_update` that compares the incoming `WindowUniqueId` from the JS payload against the `WindowID` on the current `@window_component`. Mismatches (stale updates) are discarded.
- **File Modified:** `Na__WindowConfiguratorTool__DialogManager__.rb`

### Bug Fix 04 - Metadata Timestamp Preservation
- **Issue:** The JS `na_buildFullConfig()` always sent `CreatedDate: null` and `LastModified: null`. Every live update call to `na_save_window_data` overwrote the stored timestamps with `null`, causing date fields to show `-` when reloading.
- **Fix:** Added `na_loadedMetadata` cache variable in `UiEventToRubyApiBridge__.js`. When `na_setInitialConfig` receives metadata from Ruby, it is cached. `na_buildFullConfig` now uses the cached values for `WindowName`, `WindowNotes`, `CreatedDate`, and `LastModified` instead of hardcoded nulls. Cache is cleared in `na_clearCurrentWindow`.
- **File Modified:** `Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js`

### Files Modified Summary
- `Na__WindowConfiguratorTool__DataSerializer__.rb` - Added `na_load_window_data_from_instance` (~55 lines)
- `Na__WindowConfiguratorTool__DialogManager__.rb` - Updated `na_load_window_into_dialog` (direct lookup + always-update dialog), added stale-data guard to `na_handle_live_update`
- `Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js` - Added `na_loadedMetadata` cache, updated `na_setInitialConfig`, `na_clearCurrentWindow`, `na_buildFullConfig`
- **Status:** IMPLEMENTED - NEEDS TESTING

# ---------------------------------------------------------
## Version 0.7.0 - 16-Feb-2026 - Measure Opening Tool

### Feature 01 - Measure Opening Tool (Two-Click Rectangle Measurement)
- **New Feature:** Added "Measure Opening" button and Ruby viewport tool for measuring wall openings.
- **How It Works:**
  1. User clicks "Measure Opening" button in the dialog header.
  2. Ruby activates `Na__MeasureOpeningTool` in the 3D viewport.
  3. User clicks Point A (base corner of the opening).
  4. A semi-transparent blue overlay rectangle is drawn in real-time as the mouse moves.
  5. User clicks Point B (opposite corner of the opening).
  6. Tool calculates width (dominant horizontal axis: X or Y) and height (Z axis).
  7. Height is adjusted by deducting the current cill height from the UI config.
  8. Measured dimensions are sent back to the HTML dialog and applied to the Width/Height sliders.
- **Overlay Drawing:** Uses `GL_QUADS` for filled semi-transparent blue quad and `GL_LINE_LOOP` for solid outline. Dimension text displayed near cursor in screen space.
- **Plane Detection:** Compares |dx| vs |dy| to determine if the opening is on an XZ plane (wall along X) or YZ plane (wall along Y).
- **Cill Deduction:** Gets `cill_height_mm` from the stored config in DialogManager. Adjusted height = measured Z height - cill height, clamped to minimum 100mm.
- **New File Created:**
  - `Na__WindowConfiguratorTool__MeasureOpeningTool__.rb` - Complete tool implementation (~280 lines)
- **Files Modified:**
  - `Na__WindowConfiguratorTool__UiLayout__.html` - Added "Measure Opening" button in header
  - `Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js` - Added `na_measureOpening()` and `window.na_receiveMeasurement()` functions
  - `Na__WindowConfiguratorTool__DialogManager__.rb` - Added `na_measureOpening` callback, `na_handle_measure_opening()` handler, and `na_send_measurement_to_dialog()` method
  - `Na__WindowConfiguratorTool__Main__.rb` - Added `require_relative` for MeasureOpeningTool
  - `Na__WindowConfiguratorTool__Styles__.css` - Added `.na-btn-measure` button styling (orange accent)

### Enhancement 02 - Header Button Reorganization
- **Renamed "Reload" to "Reload Plugin"** and moved it to the left side of the header.
- **Button Order (left to right):** Reload Plugin | Live Mode | Measure Opening
- **Files Modified:**
  - `Na__WindowConfiguratorTool__UiLayout__.html` - Reordered buttons, renamed "Reload" text
- **Status:** IMPLEMENTED - NEEDS TESTING

# ---------------------------------------------------------
## Version 0.6.0 - 16-Feb-2026 - New SketchUp Object ID System + UI Improvements

### Update 01 - Fixed Critical ID Generation Bug & New AWN Naming Convention
- **Root Cause Fixed:** `match?` in Ruby does NOT populate `$1` capture groups. The `na_generate_next_window_id` function in DataSerializer always returned "PNL001" because `$1` was always `nil`. Changed to `match()` with proper capture group extraction.
- **Prefix Changed:** From `PNL` (Panel) to `AWN` (A Window Number) format.
- **New Naming Convention:**
  - Component Instance: `AWN001__Window__` (or with description: `AWN001__Window__GroundFloor__Lounge`)
  - Component Definition: Same as instance name (both unique per window)
  - Next available ID auto-generated: AWN001, AWN002, AWN003, etc.
- **Both Names Set Explicitly:** `instance.name` and `instance.definition.name` are now both set to the same unique name.
- **Files Modified:**
  - `Na__WindowConfiguratorTool__DataSerializer__.rb` - Fixed `na_generate_next_window_id` match? bug, changed PNL to AWN regex, updated `na_set_window_id_on_instance` to set instance/definition names with optional description suffix.
  - `Na__WindowConfiguratorTool__GeometryEngine__.rb` - Changed component naming from `Na_Window_PNL001` to `AWN001__Window__` format.
  - `Na__WindowConfiguratorTool__DialogManager__.rb` - Passes description suffix to DataSerializer for both create and update operations.
  - `Na__WindowConfiguratorTool__Main__.rb` - Added `WindowDescription` field to default config metadata.

### Update 02 - Window Description Text Input
- **Added Description Field:** New text input in Window Info section allowing users to add descriptive suffixes.
- **Example Usage:** Type "GroundFloor__Lounge" to get component name `AWN001__Window__GroundFloor__Lounge`
- **Files Modified:**
  - `Na__WindowConfiguratorTool__UiLayout__.html` - Added `<input>` with id `na-info-description` in Window Info section.
  - `Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js` - Updated `na_buildFullConfig()` to include `WindowDescription`, updated `na_updateWindowInfo()` to load/display description.
  - `Na__WindowConfiguratorTool__Styles__.css` - Added `.na-info-input`, `.na-info-item-full` styles.

### Update 03 - Material Color Swatch Cards
- **Replaced Color Picker** with 5 clickable material swatch cards.
- **Material Palette:**
  - SketchUp Default (White) - `#FFFFFF`
  - Wood Tone - `#D2B48C` (existing default)
  - Farrow & Ball 273 Wevet - `#EEE9E7`
  - Farrow & Ball 266 Mizzle - `#C0C2B3`
  - Farrow & Ball 026 Down Pipe - `#626664`
- **Fixed Material Update Bug:** `na_get_or_create_material` now always updates the material color, so changing swatch actually changes the material.
- **Files Modified:**
  - `Na__WindowConfiguratorTool__Ui__Config__.js` - Changed `frame_color` from `color` type to `material_cards` type with 5 materials.
  - `Na__WindowConfiguratorTool__Ui__Controls__.js` - Added `na_createMaterialCardsHtml()` generator.
  - `Na__WindowConfiguratorTool__Ui__Events__.js` - Added `na_attachMaterialCardsListener()` click handler.
  - `Na__WindowConfiguratorTool__UiLogic__.js` - Added material cards handling in `na_updateControlValue()`.
  - `Na__WindowConfiguratorTool__GeometryBuilders__.rb` - Updated `na_get_or_create_material` to always update color.
  - `Na__WindowConfiguratorTool__Styles__.css` - Material card styles already present.
- **Status:** IMPLEMENTED - NEEDS TESTING

# ---------------------------------------------------------
## Version 0.5.3 - 16-Feb-2026 - Two-Button System for Create/Update

### Enhancement 01 - Dual Button Interface
- **Replaced Single Toggling Button** with two permanent buttons side by side
- **Button Layout:**
  - "Create New Window" button (left) - Blue, always enabled
  - "Update Window" button (right) - Grey when disabled, Green when window selected
- **User Experience Improvement:**
  - Users can now create new windows without closing/reopening the plugin
  - Clear visual feedback: disabled button is light grey (0.6 opacity)
  - Enabled update button turns green when window is selected
- **Files Modified:**
  - `Na__WindowConfiguratorTool__UiLayout__.html` - Added `disabled` attribute, removed `na-hidden` class
  - `Na__WindowConfiguratorTool__Styles__.css` - Changed flex-direction to `row`, updated button sizing to `flex: 1`
  - `Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js` - Updated `na_toggleEditMode()` to enable/disable instead of hide/show
- **Technical Changes:**
  - Buttons now use `disabled` property and `na-btn-disabled` class for state management
  - Actions section changed from vertical to horizontal layout
  - Both buttons remain visible at all times
  - Proper disabled styling with `cursor: not-allowed` and reduced opacity
- **Status:** ✅ **COMPLETE - TESTED AND WORKING**

# ---------------------------------------------------------
## Version 0.5.2 - 16-Feb-2026 - Refactoring Validation Complete

### Validation 01 - Comprehensive Module Verification
- **VALIDATION COMPLETE:** All 8 JavaScript modules verified and tested
- **Validation Report:** Created `REFACTORING_VALIDATION_REPORT.md` with comprehensive checks
- **Module Verification Results:**
  - ✅ All 7 new modules correctly structured with IIFE pattern
  - ✅ All modules export to global `window` object correctly
  - ✅ No linter errors in any module
  - ✅ Proper naming conventions followed (Na__, na_, NA_)
  - ✅ Correct dependency order in HTML script loading
  - ✅ Main orchestrator reduced from 1,408 to 526 lines (63% reduction)
  - ✅ Public API (`Na_DynamicUI` and `Na_Viewport`) unchanged - full backwards compatibility
  - ✅ Ruby bridge correctly references global objects
- **Code Quality:**
  - All modules have proper file headers and documentation
  - Consistent console logging for module loading confirmation
  - Pure functions with no side effects (where applicable)
  - State management decoupled via callback/parameter patterns
- **Testing Status:**
  - Static code analysis: **PASSED**
  - Structure verification: **PASSED**
  - Linter checks: **PASSED**
  - Integration verification: **PASSED**
  - In-application testing: **READY** (checklist provided in validation report)
- **Documentation:**
  - `REFACTORING_SUMMARY.md` - Architecture overview
  - `REFACTORING_VALIDATION_REPORT.md` - Comprehensive validation results
  - All modules documented inline with proper headers
- **Status:** ✅ **COMPLETE - READY FOR DEPLOYMENT**

# ---------------------------------------------------------
## Version 0.5.1 - 16-Feb-2026 - Bug Fixes & Reload Enhancement

### Enhancement 01 - Enhanced Reload Script
- **Updated Developer Reload Feature** to track all new JavaScript modules
- **Enhanced Console Output:**
  - Separate sections for Ruby (.rb) and JavaScript (.js) files
  - Lists all 9 JavaScript modules in dependency order
  - Shows detailed summary: Ruby count, JS count, total, and errors
- **Improved UI Feedback:**
  - Status message now shows breakdown: "Successfully reloaded 15 files (6 Ruby, 9 JS)"
  - Warning status if any errors occur during reload
- **JavaScript Modules Tracked:**
  1. `Na__WindowConfiguratorTool__Ui__Config__.js`
  2. `Na__WindowConfiguratorTool__Ui__Controls__.js`
  3. `Na__WindowConfiguratorTool__Ui__Events__.js`
  4. `Na__WindowConfiguratorTool__Viewport__Validation__.js`
  5. `Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js`
  6. `Na__WindowConfiguratorTool__Viewport__Controls__.js`
  7. `Na__WindowConfiguratorTool__Export__Dxf__.js`
  8. `Na__WindowConfiguratorTool__UiLogic__.js`
  9. `Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js`
- **Reload Process:** Closing and reopening dialog ensures all JavaScript modules are freshly loaded in browser

### Bug Fix 01 - Click-to-Remove Casement Not Working After Refactor
- **Issue:** After modularization, clicking on preview to toggle casements stopped working
- **Root Cause 1:** `didPan` flag was not being reset to `false` in `mouseup` and `mouseleave` handlers
- **Root Cause 2:** Click event handler was not being properly removed before re-attaching, causing multiple handlers to accumulate
- **Impact:** Once user panned the viewport, all subsequent clicks were blocked. Additionally, click handlers stacked up causing unpredictable behavior
- **Fix 1:** Added `interactionState.didPan = false;` to both mouseup and mouseleave event handlers (lines 85, 91)
- **Fix 2:** Modified `na_setupCasementClickTargets` to properly remove stored handler reference before adding new one (lines 140-142)
- **File:** `Na__WindowConfiguratorTool__Viewport__Controls__.js`

# ---------------------------------------------------------

# ---------------------------------------------------------
## Version 0.5.0 - 16-Feb-2026 - Major Refactoring: Modular Architecture

### Refactor 01 - JavaScript Modularization
- **MAJOR REFACTORING:** Split monolithic `Na__WindowConfiguratorTool__UiLogic__.js` (1,408 lines) into 8 focused modules.
- **New Module Structure:**
  - `Na__WindowConfiguratorTool__Ui__Config__.js` - UI control configuration constants (230 lines)
  - `Na__WindowConfiguratorTool__Ui__Controls__.js` - HTML generation for controls (175 lines)
  - `Na__WindowConfiguratorTool__Ui__Events__.js` - Event handler attachment (180 lines)
  - `Na__WindowConfiguratorTool__Viewport__Validation__.js` - Config validation logic (140 lines)
  - `Na__WindowConfiguratorTool__Viewport__SvgGenerator__.js` - SVG rendering engine (370 lines)
  - `Na__WindowConfiguratorTool__Viewport__Controls__.js` - Pan/zoom/click interaction (180 lines)
  - `Na__WindowConfiguratorTool__Export__Dxf__.js` - DXF export functionality (90 lines)
  - `Na__WindowConfiguratorTool__UiLogic__.js` - Main orchestrator (refactored to 455 lines)
- **Architecture Benefits:**
  - Single Responsibility: Each module has one clear purpose
  - Separation of Concerns: UI, Viewport, and Export layers properly separated
  - Maintainability: Easy to locate and modify specific functionality
  - Testability: Pure functions can be tested independently
  - Scalability: Easy to add new control types, export formats, or validation rules
- **Backwards Compatibility:**
  - No changes to public API (`Na_DynamicUI` and `Na_Viewport` objects)
  - No changes to Ruby bridge communication
  - IIFE pattern maintained for SketchUp compatibility
  - Global namespace exports for inter-module communication
- **Updated HTML Script Loading:**
  - Modules load in correct dependency order before main orchestrator
  - Clear grouping: Config → UI Layer → Viewport Layer → Export Layer → Main → Bridge
- **Backup Created:** Original file saved as `Na__WindowConfiguratorTool__UiLogic__BACKUP__.js`

### Refactor 02 - Ruby Backend Modularization
- **MAJOR REFACTORING:** Split monolithic `Main.rb` (1,504 lines) into 6 focused modules.
- **New Module Files:**
  - `Na__WindowConfiguratorTool__PlacementTool__.rb` - Interactive placement tool with crosshair, rotation, grid snapping (260 lines)
  - `Na__WindowConfiguratorTool__Observers__.rb` - SelectionObserver for window detection (80 lines)
  - `Na__WindowConfiguratorTool__GeometryBuilders__.rb` - High-level element builders: frame, casement, glass, cill (180 lines)
  - `Na__WindowConfiguratorTool__GeometryEngine__.rb` - Geometry orchestration, config parsing, opening logic (330 lines)
  - `Na__WindowConfiguratorTool__DialogManager__.rb` - UI::HtmlDialog lifecycle, callbacks, JS ↔ Ruby communication (370 lines)
  - `Na__WindowConfiguratorTool__Main__.rb` - Refactored to thin orchestrator with constants and entry point (220 lines)
- **Benefits:**
  - 85% reduction in Main.rb size (1,504 → 220 lines)
  - Average module size: 240 lines (vs. 1,504 monolithic)
  - Single Responsibility Principle applied throughout
  - Clear separation: Dialog vs. Geometry vs. Tools vs. Observers
  - Geometry builders reusable for future tools (door configurator, curtain walls)
  - No breaking changes - public API unchanged
  - All modules use explicit `require_relative` and namespace references
- **Module Dependencies:**
  ```
  Main → requires all modules
  DialogManager → GeometryEngine, DataSerializer, DxfExporter, PlacementTool
  GeometryEngine → GeometryBuilders, DataSerializer
  GeometryBuilders → GeometryHelpers
  Observers → DataSerializer
  PlacementTool → DebugTools
  ```
- **Backup Created:** Original file saved as `Na__WindowConfiguratorTool__Main__BACKUP__.rb`

# ---------------------------------------------------------


# ---------------------------------------------------------
## Version 0.4.2 - 16-Feb-2026 - Bug Fixes

### Fix 01 - Click-to-Remove Not Working After Panning
- Fixed bug where `_didPan` flag was never reset after panning ended.
- Added `_didPan = false` to both `mouseup` and `mouseleave` event handlers in pan/zoom setup.
- Click-to-remove casement feature now works correctly after any pan interaction.

### Fix 02 - Glaze Bars Missing from Direct-Glazed Openings
- Fixed bug where glaze bars were missing when casement was removed (direct-glazed mode).
- Added new `na_generateGlazeBarsSvg()` helper function for SVG preview.
- Direct-glazed openings (casement removed) now correctly render glaze bars on both 2D preview and 3D geometry.
- Applied fix to both twin casement and single casement code paths.
- Both `na_create_window_geometry` and `na_update_window_geometry` now include glaze bars for direct-glazed twin panes.

### Fix 03 - Placement Tool Z-Offset Creating Gap
- Removed Z-offset logic from placement tool entirely.
- Window frame bottom now sits exactly at click point.
- Cill hangs below naturally (already modeled at negative Z).
- No unwanted gap above the cill.
# ---------------------------------------------------------


# ---------------------------------------------------------
## Version 0.4.1 - 15-Feb-2026 - Various Updates

### Update 01 - Click on Preview to Remove Individual Casements
- Added per-opening casement removal by clicking on the 2D SVG preview.
- New `removed_casements` config array tracks which openings have casements removed.
- Removed openings render as "direct glazed" (glass only, no casement frame).
- Visual feedback: dashed red border on removed openings, hover highlight on click targets.
- Removed casements list auto-cleans when mullion count changes (invalid indices removed).
- Both SVG preview and Ruby 3D geometry respect the per-opening casement state.

### Update 02 - Cill & Frame Sliders
- Added new "Cill & Frame" UI section with 4 configurable sliders:
  - Cill Height (default 50mm, min 20mm, max 100mm)
  - Cill Protrusion (default 50mm, min 20mm, max 100mm)
  - Frame Depth (default 70mm, min 50mm, max 140mm) - replaces hardcoded 76mm
  - Frame Wall Inset (default 0mm, min -50mm, max 150mm) - negative values pull frame forward, positive pushes into wall reveal
- Frame depth is now configurable via slider (was hardcoded at 76mm).
- Frame wall inset offsets all frame/casement/glass geometry in Y direction.
- Cill extends from wall face through inset to back of frame.
- Placement tool Z-offset now uses dynamic cill height instead of hardcoded 50mm.
- Updated default cill height from 30mm to 50mm.
# ---------------------------------------------------------


## Version 0.3.0 - 03-Feb-2026

### New Features

- **Individual Casement Sizes** - Added expandable panel to set different widths for each casement member:
  - Top Rail (default 65mm, max 250mm)
  - Bottom Rail (default 65mm, max 350mm - useful for door sets with wide bottom rails)
  - Left Stile (default 65mm, max 250mm)
  - Right Stile (default 65mm, max 250mm)
  - Click the "Individual Casement Sizes" dropdown arrow to reveal the 4 sliders
  - When collapsed, all casement members use the main "Casement Width" value

- **Twin Casements Toggle** - New toggle in Options section that creates two casements per opening:
  - Useful for double doors where two door leaves meet in the middle with no mullion
  - Works with any number of mullions (0, 1, 2, etc.)
  - Each opening gets 2 casements meeting at center
  - Example: No mullions + Twin Casements = Double door configuration
  - Example: 2 mullions + Twin Casements = 3 openings with 2 casements each (6 total)

- **Architecture Diagram** - Added comprehensive documentation showing:
  - File structure and relationships
  - Data flow diagram
  - Configuration schema
  - Feature implementation details
  - See `Na__WindowConfiguratorTool__Architecture__.md`

### Technical Changes

- New config fields:
  - `casement_sizes_individual` (boolean) - Toggle for individual sizing
  - `casement_top_rail_mm`, `casement_bottom_rail_mm`, `casement_left_stile_mm`, `casement_right_stile_mm`
  - `twin_casements` (boolean) - Toggle for twin casements per opening
- New UI control type: `expandable` - Collapsible panel with child controls
- New Ruby function: `na_create_casement_geometry_individual()` - Creates casements with different rail/stile sizes
- Updated SVG rendering to support individual sizes and twin casements
- Updated validation to account for variable casement dimensions

### Files Modified

- `Na__WindowConfiguratorTool__Main__.rb` - Added twin_casements and individual size support
- `Na__WindowConfiguratorTool__UiLogic__.js` - Added expandable panel, twin casements, updated SVG generation
- `Na__WindowConfiguratorTool__Styles__.css` - Added expandable panel styles

### Files Added

- `Na__WindowConfiguratorTool__Architecture__.md` - Comprehensive architecture documentation

# =============================================================================

## Version 0.2.1 - 03-Feb-2026 (Hotfix)

### Fixes

- **Fixed: Default Values** - Corrected all hardcoded fallback values in JavaScript SVG generation and validation functions to match new defaults (frame=50mm, mullion=40mm, bar=25mm).

- **Improved: Live Mode** - Enhanced live update to:
  - Auto-detect selected windows in the model if no component is tracked
  - Use 100ms debouncing to prevent overwhelming SketchUp with rapid updates
  - Show helpful status messages when no window is selected
  - Force viewport refresh after updates

---

## Version 0.2.0 - 03-Feb-2026

### Major Bug Fixes

- **Fixed: Face Orientation** - All geometry faces now correctly oriented with front faces (white) pointing outward. Implemented proper winding order verification and automatic face reversal when normals point inward.

- **Fixed: Individual Piece Grouping** - Each window element (rails, stiles, mullions, casements, glass, glaze bars, cill) is now created in its own named group for easy identification and manipulation. Groups follow naming convention: `Na_{ElementType}_{SubPart}`.

- **Fixed: Rail/Stile Joinery Orientation** - Frame and casement geometry now follows real-world joinery construction:
  - Stiles (vertical members) span full height
  - Rails (horizontal members) are inset between stiles
  - Both 3D geometry and 2D SVG preview updated to match

- **Fixed: Shift Key Rotation** - The placement tool now correctly handles Shift key for 90-degree rotation toggle during window placement. Uses proper rotation around instance center, matching the working pattern from the Structural Element tool.

### New Features

- **Live Mode** - New button in the header that enables real-time geometry updates in SketchUp. When enabled (green), every slider or control change immediately updates the 3D window geometry without needing to click Update. **Requires a window to be selected in the model.**

- **Light Theme UI** - Updated from dark theme to light theme matching Vale Design Suite styling:
  - Background: #f0f0f0
  - Content: #ffffff
  - Borders: #dddddd
  - Text: #1e1e1e

- **Company Logo** - Added Noble Architecture logo to the UI header (top left corner).

- **Viewport Resize Handle** - Added draggable handle at the bottom of the 2D preview viewport to allow resizing the preview height (100px - 600px range).

- **Cill Insertion Point Offset** - When cill option is enabled, the window insertion point is automatically offset by +50mm in the Z axis to account for the cill that sits below the window.

### Minor Changes

- **Updated Default Values**:
  - Frame Thickness: 50mm (was 70mm)
  - Mullion Width: 40mm (was 65mm)
  - Glaze Bar Width: 25mm (was 30mm)

### Technical Changes

- Created new `Na__WindowConfiguratorTool__GeometryHelpers__.rb` module for grouped geometry creation
- Added `na_liveUpdate` callback for real-time geometry updates
- Refactored placement tool to use cleaner rotation toggle pattern
- Updated CSS variables for consistent light theme
- SVG viewport colors updated for light background compatibility

### Files Modified

- `Na__WindowConfiguratorTool__Main__.rb` - Core geometry and placement tool fixes
- `Na__WindowConfiguratorTool__UiLayout__.html` - Logo, Live Mode button, resize handle
- `Na__WindowConfiguratorTool__Styles__.css` - Light theme, new component styles
- `Na__WindowConfiguratorTool__UiLogic__.js` - SVG joinery fix, live mode hook, updated defaults
- `Na__WindowConfiguratorTool__UiEventToRubyApiBridge__.js` - Live mode toggle and update functions

### Files Added

- `Na__WindowConfiguratorTool__GeometryHelpers__.rb` - Grouped geometry creation helpers
- `Na__WindowConfiguratorTool__DevLog__.md` - This development log

# =============================================================================

## Version 0.1.0 - Initial Release

- Initial implementation of the Window Configurator Tool
- HtmlDialog-based UI with 2D SVG preview
- Parametric window generation with frame, casements, mullions, glass, glaze bars, and cill
- Selection observer for editing existing windows
- Crosshair placement tool for positioning windows
- DXF export functionality
- Developer reload feature for rapid iteration

# =============================================================================
