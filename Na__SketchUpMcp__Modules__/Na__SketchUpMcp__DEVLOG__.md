# Na SketchUp MCP - Development Log
# =============================================================================

## Version History

## Na SketchUp MCP | Version 1.0.56 - 10-Dec-2026 - `face_pattern_apply`, Three New `whitecard_detail_audit` Checks, and `collision_audit` Synthetic Control Fallback

### Context
Stephenson-Green 63867 Vale Whitecard build retrospective (10-Dec-2026):
1. Applying Rosemary/Slate tile patterns via `ruby_eval` to gable walls without splitting host wall solids, while colouring all tile edges in `MTE107__LineColour__LightGrey__L85`, stripping sloped verge z-fighting edges, adding a crisp `MTE103__LineColour__DarkGrey__L40` defining bottom border, and naming every instance `Tile__001..NNN` required bespoke multi-step scripts instead of one atomic tool.
2. Three architectural QA defects surfaced during whitecard review: overhanging lantern/orangery roofs terminating in razor-thin knife-edge tails instead of a vertical fascia eaves plate (`>= 20 mm`, Vale standard `30 mm`), round rainwater pipes with sharp unradiused mitre bends instead of smooth multi-segment UK elbow arcs (Adam, `09-Dec-2026`), and vertical wall-applied hanging tiles lacking an `L40` Dark Grey defining border along their free bottom horizontal transition edge (Adam, `10-Dec-2026`).
3. `collision_audit` (`run_control: true`) returned false-negative `control_passed: false` on complex/curved Orangery solids whose micro-shifted self-copy failed native `Solid#intersect`.

### Changed
- **`face_pattern_apply` (bridge, new, mutating, 1 undo step `MCP: Apply Face Pattern`; 110th tool):** Added `10__BridgeHandlers/Na__SketchUpMcp__Handlers__FacePattern__.rb`. Wraps Adam's `Na__Noble3dModellingTools::Na__FacePatternGenerator__RosemaryBuilder` and `SlateBuilder` in one router-managed undo step. Supports either `face_id` (existing planar face, preserving holes, defaulting to sibling container so host solids stay manifold) OR `polygon` (`>= 3` coplanar world points, building and erasing a temporary host face inside the new wrapper group so gable walls are never split or mutated). Fetches/creates SSOT MTE edge materials from local DataLib (`MTE107__LineColour__LightGrey__L85` default, `0` unpainted edges), supports `strip_boundary_segments`, `defining_border` (`"bottom"` or explicit segments painted in `MTE103__LineColour__DarkGrey__L40`), and `name_instances` (`Tile__001..NNN` on `Untagged`).
- **`whitecard_detail_audit` enhanced (3 new deterministic geometric checks, 7 total):** Extended `10__BridgeHandlers/Na__SketchUpMcp__Handlers__WhitecardAudit__.rb` with 100% backwards compatibility for all 4 existing checks plus:
  - `lantern_eaves_plate`: inspects `*Lantern*Roof*` and `SUB__Orangery__Roof` overhanging solids (`>= 20 mm` past kerb/upstand or soffit step) to verify a vertical fascia eaves plate face (`>= 20 mm` tall, Vale standard `30 mm`).
  - `round_rwp_sharp_elbows`: inspects round rainwater pipe solids (`*RainwaterPipe*`, `*ValleyDownpipe*`, `*Downpipe*`, `>= 8`-sided circular tube bands) for sharp unradiused axial turns (`>= 22 deg` default) across hard mitre rings or abutting open ends without intermediate elbow arc segments.
  - `hanging_tile_border_l40`: inspects vertical wall-applied `Na Face Pattern` groups (`|nz| <= 0.15`, skipping pitched roof patterns) to confirm `>= 70%` Dark Grey (`L40`) defining border coverage along the free bottom horizontal transition edge.
  - Registered new check enum values and optional threshold parameters in `property_since` (`1.0.56`) and extended `Server__ToolRunner__.py` `na_too_old` to guard array enum items on older bridges.
- **`collision_audit` synthetic positive-control fallback:** Updated `10__BridgeHandlers/Na__SketchUpMcp__Handlers__CollisionAudit__.rb` so `run_control: true` still runs the real largest-solid self-overlap test first, and whenever a complex/curved solid self-copy fails native `Solid#intersect` (or no manifold solid within `max_faces` exists), automatically falls back inside the same aborted operation to a deterministic `100 x 100 x 100 mm` overlapping cube pair (`500,000 mm3` expected intersection), reporting `control_mode: "synthetic_fallback"` and `largest_solid_self_test_note`.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__AppConfig__.json` (`bridge_version` `1.0.56`)
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (`server.version` `1.0.56`, 110 tools, `property_since`, new `face_pattern_apply`, updated `whitecard_detail_audit` & `collision_audit`)
- `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__SketchUpMcp__CoreAppLoaders__Main__.rb`
- `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__CommandRouter__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__FacePattern__.rb` (new)
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__WhitecardAudit__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__CollisionAudit__.rb`
- `30__McpServer__Python/Na__SketchUpMcp__Server__ToolRunner__.py`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__ValidateApiUsage__.py`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__BridgeCore__.rb.test`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__PythonServer__.py`
- `AGENTS.md` (tool count `110`)

### Validation Checklist for Adam
1. Run **Extensions > Na SketchUp MCP > Reload Plugin Data** (`1.0.56`) in any open SketchUp window started before this update, and restart the MCP client so `face_pattern_apply` (`110` tools) and the 3 new `whitecard_detail_audit` checks register cleanly.
2. Offline validation suites (`ValidateApiUsage`, `RunRubyChecks` syntax + BridgeCore, `PythonServer`, `Server__Main --check`, `node --check UiBridge__.js`) all passed.
3. Live SketchUp in-app test (not yet run inside SketchUp, queued so Adam's live windows remain untouched): apply `face_pattern_apply` on a vertical gable polygon with `defining_border: "bottom"` and `strip_boundary_segments`, then run `whitecard_detail_audit` and `collision_audit` on a complex Orangery model.

## Na SketchUp MCP | Version 1.0.55 - 08-Dec-2026 - Coplanar Seam Audit & Hide, Door Animation Readiness Audit, Botanical Leaf Back-Face Audit & Repair, and MAX_PATH-Safe `component_place` Staging

### Context
Production quality-gate automation and Windows MAX_PATH reliability across Vale architectural whitecard and TrueVision3D door/interior builds:
1. Visible coplanar abutment seam lines between separate abutting solids (e.g. vertical wall-to-parapet and horizontal cornice-to-deck joints) required manual hiding while preserving material boundaries and manifold solid integrity.
2. Door animation QA for TrueVision3D (`ADR###`, whole-integer `MOD###__(ROT|MVE|FIXED)`, paired `Na__Door__Closed`/`Na__Door__Open`, `ROT###` pivot-to-stile distance, mirrored determinant sign, stranded doors on wall/untagged layers, and open-leaf 3D swing clearance) required ad-hoc checks.
3. Single-sided botanical foliage assets nested inside furniture (`28__`) and interior decor (`29__`) exposed red back-faces unless backed with an offset reversed-winding `SUB__LeafBackSheet` group.
4. Deeply nested component library `.skp` files approaching or exceeding Windows `MAX_PATH` (260 characters) failed `Sketchup::DefinitionList#load`.

### Changed
- **`coplanar_seam_audit` & `coplanar_seam_hide` (bridge, new; 105th & 106th tools):** Added `10__BridgeHandlers/Na__SketchUpMcp__Handlers__CoplanarSeams__.rb`. Recursively collects visible leaf face containers via `Na__Serializer__ToWorld` (honouring `exclude_tag_patterns` and `exclude_name_patterns`), identifies coplanar boundary edges overlapping by `>= min_overlap_mm` between separate solids with matching outward normals (and matching material when `require_same_material: true`), and hides them strictly via `edge.hidden = true` (never erasing edges, 100% manifold-safe, 1 undo step, supports `dry_run: true` and `make_unique` for shared `ComponentDefinition`s).
- **`door_animation_audit` (bridge, new, read-only; 107th tool):** Added `10__BridgeHandlers/Na__SketchUpMcp__Handlers__DoorAudit__.rb`. Audits every door on `25__ProposedBuilding__Doors` and `15__ExistingBuilding__Doors` (flat or inside `90..93` storeys), scans `10__/11__/20__/21__/Untagged` for stranded/misnamed doors (by name, `ConfiguratorInfo` attributes, or `Na__Door__Closed`/`Na__Door__Open` children), and verifies canonical `ADR###` and whole-integer `MOD###__(ROT|MVE|FIXED)` grammar, no single-child wrapper collapse, paired closed/open leaves, `02__DoorHelpers__RotationPivots` & `02__Linetype__DoorSwings` presence, `ROT###` world origin distance to hinge stile edge, positive transform determinant sign, and 5 mm-inset `Na__Door__Open` 3D SAT swing clearance against `11__/21__/28__` obstacles.
- **`foliage_backface_audit` & `foliage_backface_repair` (bridge, new; 108th & 109th tools):** Added `10__BridgeHandlers/Na__SketchUpMcp__Handlers__FoliageBackface__.rb`. Recursively traverses visible `28__` furniture and `29__` interior decor to arbitrary nesting depth, deduplicates by `ComponentDefinition`, detects open-sheet botanical definitions (`border_edges > 0`) lacking `SUB__LeafBackSheet`, and idempotently builds an `Untagged` `SUB__LeafBackSheet` group with averaged-vertex-normal `-offset_mm` shifted reversed-winding faces (`material = nil`, `back_material = nil`), interior edge softening (`<= soften_deg`), and `edge_colour` (`MTE104__LineColour__MidGrey__L60`) in one undo step (supports `dry_run: true`).
- **MAX_PATH-safe `component_place` staging:** Added `na_load_definition_maxpath_safe(model, skp_path)` in `10__BridgeHandlers/Na__SketchUpMcp__Handlers__Components__.rb`. Normalises separators, checks existence via `\\?\` extended paths when `>= 230` chars, reuses unchanged already-loaded definitions matching path/stem, stages long `.skp` files into `<tmpdir>/na_skp_<hex>/c.skp` (`< 80` chars), renames the loaded definition cleanly to the source `.skp` stem, and cleans up the staging directory in `ensure`.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__AppConfig__.json` (`bridge_version` `1.0.55`)
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (`server.version` `1.0.55`, 109 tools, 5 new tools, updated `component_place` description)
- `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__SketchUpMcp__CoreAppLoaders__Main__.rb`
- `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__CommandRouter__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__CoplanarSeams__.rb` (new)
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__DoorAudit__.rb` (new)
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__FoliageBackface__.rb` (new)
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__Components__.rb`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__BridgeCore__.rb.test`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__PythonServer__.py`
- `AGENTS.md` (tool count `109`)

### Validation Checklist for Adam
1. Run **Extensions > Na SketchUp MCP > Reload Plugin Data** (`1.0.55`) in any open SketchUp window started before this update, and restart the MCP client so all 5 new tools (`109` total) register cleanly.
2. All 5 offline validation suites (`ValidateApiUsage`, `RunRubyChecks` syntax + BridgeCore, `PythonServer`, `Server__Main --check`, `node --check UiBridge__.js`) passed.
3. Live scratch-window verification queued for MANAGER validator.

## Na SketchUp MCP | Version 1.0.54 - 03-Dec-2026 - `match_photo_bundle`, `terrain_ground_lines`, `junction_closeup_audit` Top-Down Plan Panel, and `20__AgentProduction` Default Folder Policing

### Context
Spink & Goodman 64260 Vale Whitecard retrospective (03-Dec-2026, Adam's 7/10 review):
1. `image_flatten` and `match_photo_solve` defaulted to `<job>/01__ReferenceFiles/11__Photos__Flattened` and `12__Photos__MatchPhoto`, polluting the top-level `01__ReferenceFiles` reference root whenever an agent omitted `save_path` / `out_dir`.
2. Regenerating deduplicated, exterior-only `Terrain__WallGroundIntersections__` (`MTE102__LineColour__SoftBlack__L20`, `casts_shadows: false`) after manual terrain tweaks required ~15 minutes of custom Ruby ray-clipping instead of a one-call native tool.
3. Multi-view site photogrammetry (combining existing `PM01..PM04` Match Photo scenes with additional site photos, sharing lens focal length, triangulating unknown 3D features, and projecting SketchUp wireframes onto every angle simultaneously) required bespoke Python scripts.
4. Auditing stepped chimney plans (H-section vs staggered Z-plan) and patio radii from oblique 3/4 views alone hid footprint geometry errors that an orthographic Top-Down Plan panel catches immediately.

### Changed
- **Server-side default folder policing (`image_flatten` and `match_photo_solve`):** Changed `NA_FLAT_SUBFOLDER` in `10__BridgeHandlers/Na__SketchUpMcp__Handlers__PhotoReference__.rb` to `01__ReferenceFiles/20__AgentProduction/11__Photos__Flattened` and `NA_SUBFOLDER` in `30__McpServer__Python/Na__SketchUpMcp__Server__MatchPhoto__.py` to `01__ReferenceFiles/20__AgentProduction/12__Photos__MatchPhoto`, preventing root-folder pollution even when `save_path` / `out_dir` are omitted.
- **`junction_closeup_audit` upgraded (`include_top_down_plan`):** Added optional boolean `include_top_down_plan` (globally and per-junction override) in `10__BridgeHandlers/Na__SketchUpMcp__Handlers__View__.rb` (`Na__Handlers__View__TopDownPlanCameraSpec` + `na_junction_top_down_camera`) and `30__McpServer__Python/Na__SketchUpMcp__Server__ToolRunner__.py`. Renders an orthographic Top-Down Plan (`+Y` Plan North, looking straight down `-Z` well above the target bounds) paired cleanly beside the 3D close-up (and site photo when present, auto-selecting 3 columns for `[3D | TOP-DOWN PLAN | PHOTO]` or 2 columns for `[3D | TOP-DOWN PLAN]`). Registered `"junction_closeup_audit.include_top_down_plan": "1.0.54"` in `property_since`.
- **`terrain_ground_lines` (bridge, new, mutating, 1 undo step; 103rd tool):** Added `10__BridgeHandlers/Na__SketchUpMcp__Handlers__TerrainGroundLines__.rb`. Extracts upward-facing visible top faces from `terrain_id` into a temporary world-space triangulated copy (never mutating or passing the real terrain solid to `intersect_with`), intersects `target_ids`, optionally clips buried interior seams via +Z odd-even raycast occlusion (`clip_occluded: true`), merges overlapping/touching collinear 3D segments, replaces old `Terrain__WallGroundIntersections__` under `parent_id`, and emits one flat edges-only group painted `MTE102__LineColour__SoftBlack__L20` (`casts_shadows: false`, `Untagged`). Supports `dry_run: true` and guarantees `terrain_unchanged: true`.
- **`match_photo_bundle` (server + vision worker + bridge `match_photo action="wireframe"`, new, read-only; 104th tool):**
  - Added read-only `action: "wireframe"` on `match_photo` (`10__BridgeHandlers/Na__SketchUpMcp__Handlers__MatchPhoto__.rb`) to extract visible world-space hard edges per persistent ID.
  - Added `35__VisionWorker__Python/Na__SketchUpMcp__VisionWorker__Bundle__.py` (numpy / OpenCV / SciPy): EXIF-upright photo reading, PnP initialisation (`IPPE` / `SQPNP` / `EPNP`), joint TRF/LM bundle adjustment sharing 35mm-equivalent focal length per `focal_group` across landscape and portrait shots, multi-view 3D triangulation (`triangulate`), near-plane-clipped multi-group wireframe projection, labelled multi-panel contact sheet generation, and `match_photo_edit`-ready `scene_arguments`.
  - Added stdlib-only `30__McpServer__Python/Na__SketchUpMcp__Server__MatchPhotoBundle__.py` bridging optional `existing_scenes` (`PM01..PMnn`) and `overlay_group_ids` / `overlay_groups` (with per-call `pid` routing) into the vision worker, saving to `<job>/01__ReferenceFiles/20__AgentProduction/12__Photos__MatchPhoto` by default.
- **Windows stdio subprocess safety fix:** Added `stdin=subprocess.DEVNULL` to child vision worker calls in both `Server__MatchPhoto__.py` and `Server__MatchPhotoBundle__.py` so worker-thread `subprocess.run` never deadlocks on the main thread's blocking MCP `stdin` pipe on Windows.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__AppConfig__.json` (`bridge_version` `1.0.54`)
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (`server.version` `1.0.54`, 104 tools, `property_since`, 2 new tools, 4 upgraded tool schemas/descriptions)
- `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__SketchUpMcp__CoreAppLoaders__Main__.rb`
- `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__CommandRouter__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__PhotoReference__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__View__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__MatchPhoto__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__TerrainGroundLines__.rb` (new)
- `30__McpServer__Python/Na__SketchUpMcp__Server__MatchPhoto__.py`
- `30__McpServer__Python/Na__SketchUpMcp__Server__MatchPhotoBundle__.py` (new)
- `30__McpServer__Python/Na__SketchUpMcp__Server__ToolRunner__.py`
- `35__VisionWorker__Python/Na__SketchUpMcp__VisionWorker__Bundle__.py` (new)
- `40__Tests__Validation/Na__SketchUpMcp__Tests__BridgeCore__.rb.test`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__PythonServer__.py`
- `AGENTS.md` (tool count `104`, `20__AgentProduction` default path)

### Validation Checklist for Adam
1. Run **Extensions > Na SketchUp MCP > Reload Plugin Data** (`1.0.54`) in any open SketchUp window started before this update, and restart the MCP client so `terrain_ground_lines` and `match_photo_bundle` (`104` tools) register cleanly.
2. Offline suites (`ValidateApiUsage` 104 tools / 414 API deps, `RunRubyChecks` 68/68 compile + 229/229 BridgeCore, `PythonServer` 95/95, `Server__Main --check`, `node --check UiBridge__.js`, and `VisionWorker__Bundle__.py --selftest`) all passed.
3. Live verification performed in an isolated blank scratch SketchUp 2027 window (closed cleanly without saving; Adam's open `SpinkGoodman` window was untouched): verified `terrain_ground_lines` (`dry_run` + live + `replace_existing`, exterior-only clipping with buried inner partition removed, `0` terrain mutations), `junction_closeup_audit {include_top_down_plan: true}`, and `match_photo {action: "wireframe"}` + `match_photo_bundle` live `overlay_group_ids`.

## Na SketchUp MCP | Version 1.0.53 - 02-Dec-2026 - Per-Call `pid` Routing, `sketchup_scratch_open` Model Cloning, `edge_colour_repair`, `whitecard_detail_audit`, and `junction_closeup_audit`

### Context
Trusted 64687 Vale Whitecard retrospective (02-Dec-2026, Adam's 6/10 review):
1. Sequential agent queueing against a single locked `.skp` window slowed production; workers need one-call model cloning into isolated scratch SketchUp windows and per-call `pid` routing so parallel sessions never fight over global `selected_pid`.
2. Post-Boolean Solid Tools operations left unpainted `NIL` edges that required ad-hoc `ruby_eval` scripts before `edge_colour_audit` could pass.
3. Whole-building elevation screenshots missed tight architectural junctions (flush gable chimney `CH2` bridged by a continuous roof verge, 3D protruding Velux frames on the existing host roof, straight-through downpipes notching the orangery plinth brickwork, and chunky eaves).

### Changed
- **Per-call `pid` routing on every bridge tool (zero global `selected_pid` race):** Extended `Na__BridgeClient__Target(pid=None)` / `Na__BridgeClient__Request(..., pid=None)`, injected optional `pid` into every bridge-backed tool schema in `Server__ToolRegistry__.py`, and routed per-call `pid` in `Server__ToolRunner__.py` (including `batch_execute`, `ruby_eval`, `sketchup_status`, and all audit/capture tools) without mutating global `selected_pid`. Refuses missing/dead PIDs without falling back.
- **`sketchup_scratch_open` upgraded (`clone_from_pid` / `clone_path`):** Supports one-call cloning of a live window via non-mutating `Sketchup::Model#save_copy` (`clone_from_pid`) or copying an existing `.skp` on disk (`clone_path`) into `ScratchWindows/` without erasing geometry. Defaults `select` to `false` when cloning so global selection stays on the main window; tracked in the scratch ledger so `sketchup_scratch_close` discards and deletes the clone cleanly. Added `--clone-from-pid` and `--clone-path` CLI flags.
- **`edge_colour_repair` (bridge, new, mutating, 1 undo step; 100th tool):** Added `Na__Handlers__EdgeAudit__Repair` and `Na__Handlers__EdgeAudit__PickDominantMaterial` in `10__BridgeHandlers/Na__SketchUpMcp__Handlers__EdgeAudit__.rb`. Repairs unpainted `NIL` edges in `inherit_dominant` mode (group dominant -> ancestor dominant -> optional `fallback_material`) or `force_material` mode, with optional `repaint_red`, `hide_origin_points`, and `dry_run: true`.
- **`whitecard_detail_audit` (bridge, new, read-only; 101st tool):** Added `10__BridgeHandlers/Na__SketchUpMcp__Handlers__WhitecardAudit__.rb`. Runs 4 geometric architectural QA checks: `chimney_breaks_verge`, `existing_velux_protrusion`, `rwp_cuts_plinth`, and `existing_roof_eaves_thickness`.
- **`junction_closeup_audit` (bridge + pure-stdlib Python stitcher, new, read-only; 102nd tool):** Added `Na__Handlers__View__JunctionCloseupAudit` in `10__BridgeHandlers/Na__SketchUpMcp__Handlers__View__.rb` and extended `30__McpServer__Python/Na__SketchUpMcp__Server__ContactSheet__.py` with aspect-preserving pure-stdlib 2x2 box-filter resize (`Na__ContactSheet__FitRgb`) and `keep_source: true` so site photo PNGs paired side-by-side with 3D junction close-ups are never modified or deleted. Supports explicit `junctions` (with optional `photo_path`) and `auto_detect` discovery.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__AppConfig__.json` (`bridge_version` `1.0.53`)
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (`server.version` `1.0.53`, 102 tools, `sketchup_scratch_open` clone params, 3 new tools)
- `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__SketchUpMcp__CoreAppLoaders__Main__.rb`
- `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__CommandRouter__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__EdgeAudit__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__WhitecardAudit__.rb` (new)
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__View__.rb`
- `30__McpServer__Python/Na__SketchUpMcp__Server__BridgeClient__.py`
- `30__McpServer__Python/Na__SketchUpMcp__Server__ToolRegistry__.py`
- `30__McpServer__Python/Na__SketchUpMcp__Server__ToolRunner__.py`
- `30__McpServer__Python/Na__SketchUpMcp__Server__ScratchWindow__.py`
- `30__McpServer__Python/Na__SketchUpMcp__Server__ContactSheet__.py`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__BridgeCore__.rb.test`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__PythonServer__.py`
- `AGENTS.md` (tool count `102`)

### Validation Checklist for Adam
1. Run **Extensions > Na SketchUp MCP > Reload Plugin Data** (`1.0.53`) and restart the MCP client so `edge_colour_repair`, `whitecard_detail_audit`, `junction_closeup_audit`, per-call `pid`, and `sketchup_scratch_open` cloning (`102` tools) register cleanly.
2. Offline suites (`ValidateApiUsage`, `RunRubyChecks`, `PythonServer`, `Main --check`, `node --check UiBridge__.js`) all passed.
3. Live verification performed against a disposable scratch clone of `Trusted__WhiteCardModel__0.2.0__AGENT-BACKUP__.skp` (defect detection, 1-undo edge repair, photo-paired junction sheet, clean scratch close) and read-only against `Trusted__WhiteCardModel__0.3.0__.skp` (clean pass).

## Na SketchUp MCP | Version 1.0.52 - 02-Dec-2026 - Native 3D Collision Audit (`collision_audit`), Multi-Angle Turnaround Contact Sheets (`view_capture_turnaround`), Self-Intersection & Under-Segmented Topology Checks, and `expected_model` Multi-Window Safety Guard

### Context
VG03 Vale Rainwater Goods build (`Vale__DetailLibrary__AssetsZoo__1.2.0__.skp`, 02-Dec-2026):
1. Validating `124` overlapping solid pairs required ad-hoc `ruby_eval` scripts and tripped SketchUp Ruby's `entities.grep(Sketchup::Vertex) == []` trap until switched to Edge endpoints.
2. Concave inner-hopper cavity blisters were invisible from standard isometric captures and required manual underside and Hidden Geometry inspection.
3. Coarse 12-segment (`30 deg`) M8 fixing bolts passed the `22.5 deg` unsmoothed-curve check because `30 deg > 22.5 deg`, yet looked visibly faceted up close.
4. Opening a second project window (`Trusted__WhiteCardModel__0.2.0__`) alongside `AssetsZoo` risked silent cross-window writes unless every mutating call checked `model.title`.

### Changed
- **`collision_audit` (bridge, new, 98th tool):** Added `10__BridgeHandlers/Na__SketchUpMcp__Handlers__CollisionAudit__.rb`. Runs zero-trace native `Solid#intersect` checks inside an always-aborted operation using Edge-endpoint world AABBs, optional `cross_ids`, positive self-overlap control, and hard guards (`max_leaves`, `max_pairs`, `max_faces`, `budget_s`). Forbidden inside `batch_execute`.
- **`view_capture_turnaround` (bridge + pure-stdlib Python stitcher, new, 99th tool):** Added `Na__Handlers__View__CaptureTurnaround` in `10__BridgeHandlers/Na__SketchUpMcp__Handlers__View__.rb` and pure-stdlib PNG decoder/composer `30__McpServer__Python/Na__SketchUpMcp__Server__ContactSheet__.py`. Captures up to 12 angles (default: `iso`, `front`, `right`, `top`, `bottom`, `bottom_hidden` with temporary `DrawHidden: true`), stitches them into one labelled contact-sheet PNG, restores camera and rendering options cleanly with zero undo steps, and deletes temp panels.
- **`topology_audit` enhancements:** Added `under_segmented_max_deg` (default `35.0`, reporting advisory `under_segmented_edges` in `(smooth_angle_deg, 35.0]` to catch 12-seg bolts/beads) and `check_self_intersection: true` (zero-trace `intersect_with` self-probe inside an aborted operation to catch hollow inner-cavity poke-throughs).
- **`expected_model` guard:** Added optional `expected_model` substring guard on `ruby_eval` and `batch_execute` (`Na__CommandRouter__CheckExpectedModel`), refusing with `context_error` before opening any operation if the active model title/path does not match.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__AppConfig__.json` (`bridge_version` `1.0.52`)
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (`server.version` `1.0.52`, 99 tools, `property_since`)
- `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__SketchUpMcp__CoreAppLoaders__Main__.rb`
- `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__CommandRouter__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__CollisionAudit__.rb` (new)
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__Ruby__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__TopologyCleanup__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__View__.rb`
- `30__McpServer__Python/Na__SketchUpMcp__Server__ContactSheet__.py` (new)
- `30__McpServer__Python/Na__SketchUpMcp__Server__ToolRunner__.py`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__BridgeCore__.rb.test`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__PythonServer__.py`
- `AGENTS.md` (tool count `99`)

### Validation Checklist for Adam
1. Run **Extensions > Na SketchUp MCP > Reload Plugin Data** (`1.0.52`) and restart the MCP client so `collision_audit` and `view_capture_turnaround` (`99` tools) register cleanly.
2. Offline suites (`ValidateApiUsage`, `RunRubyChecks`, `PythonServer`, `Main --check`, `node --check UiBridge__.js`) all passed.
3. Live check in SketchUp: run `view_capture_turnaround` on a rainwater hopper (verify 6-panel grid with underside + Hidden Geometry), `collision_audit` on a rainwater assembly (verify `0.0 mm3` + zero undo steps), and `topology_audit(check_self_intersection: true)`.

## Na SketchUp MCP | Version 1.0.50 - 01-Dec-2026 - Reversible Pattern Texture Baker (`pattern_texture_bake`) for MAT000E Bespoke Pattern Textures

### Context
Telfer-Smith 64481 survey roof session (01-Dec-2026): pushing 125,115 3D vector Rosemary tile and offset-band edges to ValeVision 3D produced ~250,000 GPU `LineSegments2` fat-line triangles per frame and slowed browser rendering severely. Adam requested an optional reversible final step across Noble 3D Tools (`0.9.52`) and SketchUp MCP (`1.0.50`) to bake approved 3D vector patterns onto coplanar host faces as `MAT000E__` bespoke textures while archiving the vector hierarchy inside the `.skp` for one-step Unbake or Rebake.

### Changed
- **`pattern_texture_bake` (bridge, new, 95th tool):** Added `10__BridgeHandlers/Na__SketchUpMcp__Handlers__PatternBake__.rb`, forwarding cleanly to `Na__Noble3dModellingTools::Na__PatternTextureBaker__Engine` (`0.9.52+`). Supports `action`: `status` (read-only candidate + `NPB####` archive inspection), `bake` (rasterise coplanar vector groups onto existing host `Sketchup::Face`s as `MAT000E__BakedPattern__NPB####__Fnn` corner-locked textures + compress vector groups/instances/edges/tags into `Na__PatternBake__NPB####` chunks), `unbake` (restore full 3D vector hierarchy and original face materials), and `rebake` (re-render stored `NPB####` records with updated `mm_per_px`, `max_texture_px`, `line_width_px`, `contrast`, `background_hex`, or `keep_offset_bands_vector` in one undo step), plus `dry_run: true`.
- **`ValidateApiUsage` partner check:** Registered `37__SourceCode__PatternTextureBaker` (`RasterEngine`, `DataSerializer`, `Engine`) so every SketchUp API call and constant inside the shared baker engine is verified offline against the official SketchUp API index.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__AppConfig__.json` (`bridge_version` `1.0.50`)
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (`server.version` `1.0.50`, 95 tools, `pattern_texture_bake`)
- `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__SketchUpMcp__CoreAppLoaders__Main__.rb`
- `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__CommandRouter__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__PatternBake__.rb` (new)
- `40__Tests__Validation/Na__SketchUpMcp__Tests__ValidateApiUsage__.py`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__PythonServer__.py` (+1 test, tool count `95`)
- `AGENTS.md` (tool count `95`)

### Validation Checklist for Adam
1. Run **Extensions > Na Noble3d Modelling Tools > Settings > Reload Plugin Data** (`0.9.52`) and **Extensions > Na SketchUp MCP > Reload Plugin Data** (`1.0.50`), then restart the MCP client so `pattern_texture_bake` (`95` tools) loads.
2. Offline suites (`ValidateApiUsage`, `RunRubyChecks`, `PythonServer`, `Main --check`, `su_lint.py`, and `pattern_texture_baker_unit.rb.test`) all passed.
3. Live inside SketchUp (not yet tested by agent): select `SUB__HostDwelling__Roof` or open **Pattern Texture Baker** (`Geometry Tools > Surface Pattern Tools` or `Face Pattern Generator > Bake / Unbake...`), run Bake, verify `Ctrl+Z` / Unbake / Rebake, and export via Cloud Sync to ValeVision 3D.

## Na SketchUp MCP | Version 1.0.49 - 01-Dec-2026 - Topology Audit & Cleanup, Headless SKP Inspect & Diff, Native Bridge Claims, DXF Filtering and CAD Fidelity A/B Overlays

### Context
Cooper 62712 Scheme-02 retrospective (27-Nov-2026 to 01-Dec-2026):
1. `CooperS02__GableFramework__` shipped with `84` visible coplanar hard split edges on flat bargeboard and cheek faces; catching and fixing coplanar seams and `22.5 deg` curved-surface smoothing required custom Ruby rather than a dedicated read-only audit and one-undo cleanup tool.
2. Auditing 61 `Va__CoreLib__3dAssets` SKPs and diffing Cooper `0.2.0` vs `0.9.0` (while live SketchUp held another project) required bespoke Python `ctypes` scripts against `SketchUpAPI.dll`.
3. `cad_fidelity_audit` (1.0.45) handled vertical `x`/`y` elevation edges only, leaving horizontal roof/floor plans (`plane: "z"`), swept-profile projection checks (`na_profile_vs_cad.rb`), and Red-over-Blue A/B PNG visual overlays split across external scripts.
4. Cooper Scheme-02's ASCII DXF declared `$INSUNITS=1` (inches) on 1:1 mm geometry and carried 2,395 entities (mixed existing blue/black + red Scheme-02 revision lines) plus empty DXF layers that had to be cleaned after import.
5. Concurrent multi-agent sessions relied on Ruby-loaded `na_agent_coord.rb` (which prints constant warnings on reload and resets on crash) instead of a native PID-scoped claim lock in the MCP bridge.

### Changed
- **`topology_audit` (bridge, new, read-only; 90th tool) and `geometry_cleanup` (bridge, new, mutating, 1 undo step; 91st tool):** Added `10__BridgeHandlers/Na__SketchUpMcp__Handlers__TopologyCleanup__.rb`. Detects and cleans internal coplanar hard split edges between parallel flat faces (preserving material/tag boundaries when `preserve_materials: true`), applies the `22.5 deg` curved-surface smoothing rule (`soft=true, smooth=true`), optionally erases stray 0-face edges, skips helper groups (`00__OriginPoint`, `01__/02__ClearanceLines`, `Na__BoundingBox__Selection`), and returns `{faces, edges, coplanar_hard_edges, unsmoothed_curved_edges, open_edges, non_manifold_edges, stray_edges, manifold, det, volume_mm3}` with `dry_run: true` and `make_unique: true` support.
- **`bridge_claim` (bridge, new, read/write lock; 92nd tool):** Added `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__ClaimManager__.rb` and `10__BridgeHandlers/Na__SketchUpMcp__Handlers__Claim__.rb`. PID-scoped exclusive `write` and shared `read` claims with monotonic auto-expiring TTL (`5..3600 s`, default `300 s`), FIFO queue with writer anti-starvation, `heartbeat`, `force` preemption, `status`, and a 60-entry handoff `note` ring buffer. Survives Reload Plugin Data without losing state or constant warnings. Optional `wait_s` polls cleanly inside `Server__ToolRunner__.py` so SketchUp's main thread is never blocked. Refused inside `batch_execute`.
- **`skp_inspect_headless` (server, new, read-only; 93rd tool) and `skp_diff` (server, new, read-only; 94th tool):** Added `30__McpServer__Python/Na__SketchUpMcp__Server__HeadlessSkp__.py` (pure Python 3.9+ stdlib `ctypes` binding to `SketchUpAPI.dll`). Runs inside an isolated `--worker` child subprocess so `SUInitialize`/`SUTerminate` always execute on the child's main thread and never touch any open SketchUp window. Supports single-file inspection (versions, roots, definitions, faces/edges/coplanar/unsmoothed/unpainted counts, `Na__*` attributes, tags, scenes, and `distinct_x/y/z_mm` planes for `target_name`), recursive directory audits (skipping `00__Archive`/`00__Retired`/`95__TEMP__Ripdown`), and full structural revision diffs (`root_name` child diffs + `definition_name` plane diffs).
- **`dxf_import` upgraded (`force_units`, `color_filter`, `strip_empty_layers`):** Added pure Ruby ASCII DXF pre-processing (`Na__Handlers__ModelFile__PrepareFilteredDxf`) using binary I/O (safe under SketchUp's embedded Ruby 3.2 without `enc/trans` ISO-8859-1 converters). Patches `$INSUNITS`/`$MEASUREMENT` and/or filters `ENTITIES` by AutoCAD ACI codes/aliases (resolving `ByLayer` from `TABLES/LAYER` and grouping `POLYLINE`/`INSERT`...`SEQEND`) into a temporary copy under `91__UserConfig__LocalOnly/TempDxf` (deleted in `ensure`, source never modified). Optional `strip_empty_layers: true` removes newly created empty DXF tags inside the same undo step. Added `"Sketchup::Layers#remove"` to `dxf_import` API deps and `property_since` entries at `"1.0.49"`.
- **`cad_fidelity_audit` upgraded (`plane: "z"`, `profile_checks`, Red-over-Blue A/B PNG overlays):** Added horizontal `plane: "z"` (Top/Roof/Floor plan inference and projection), `profile_checks` (pure Ruby swept-profile projection delta check at every height band, default `2.0 mm` gate, unifying `na_profile_vs_cad.rb`), and zero-mutation Red-over-Blue A/B PNG rendering via new pure-stdlib `30__McpServer__Python/Na__SketchUpMcp__Server__CadOverlay__.py` (`ab_output_path`, `ab_mode: "overlay" | "stacked"`, `ab_width_px`, `return_ab_image`). Added `property_since` entries at `"1.0.49"`.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__AppConfig__.json` (`bridge_version` `1.0.49`)
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (`server.version` `1.0.49`, 94 tools, 5 new tools, `dxf_import` + `cad_fidelity_audit` upgrades, 9 `property_since` entries)
- `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__SketchUpMcp__CoreAppLoaders__Main__.rb`
- `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__ClaimManager__.rb` (new)
- `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__CommandRouter__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__TopologyCleanup__.rb` (new)
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__Claim__.rb` (new)
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__ModelFile__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__CadFidelity__.rb`
- `30__McpServer__Python/Na__SketchUpMcp__Server__CadOverlay__.py` (new)
- `30__McpServer__Python/Na__SketchUpMcp__Server__HeadlessSkp__.py` (new)
- `30__McpServer__Python/Na__SketchUpMcp__Server__ToolRunner__.py`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__BridgeCore__.rb.test` (+4 suites)
- `40__Tests__Validation/Na__SketchUpMcp__Tests__PythonServer__.py` (+4 tests, tool count `94`)
- `AGENTS.md` (tool count `94`, `ClaimManager`)

### Validation Checklist for Adam
1. Run **Extensions > Na SketchUp MCP > Reload Plugin Data** in any open SketchUp window (bridge reports `1.0.49`), and restart the MCP client so all `94` tools load (`sketchup_status` reports server `1.0.49`, `94` tools).
2. `ValidateApiUsage` (94 tools, 368 API dependencies, 63 Ruby files, 87 routes), `Main --check` (`1.0.49`, 94 tools), `node --check`, and `su_lint.py` (7 Ruby files: 0 errors, 0 warnings) all passed.
3. `RunRubyChecks`: 64/64 Ruby files compile under Ruby 3.2.2; `BridgeCore` 222 passed (all 4 new 1.0.49 suites pass; only pre-existing sibling plugin `glb builder` action-list mismatch failed).
4. `PythonServer`: 89/89 pass including live headless `skp_inspect_headless` and `skp_diff` over stdio against Cooper `0.2.0` vs `0.9.0` (`CooperS02__GableFramework__` `faces: [81, 30]`, `coplanar_hard_edges: [84, 4]`, X width `275.0 -> 285.0 mm`); note pre-existing 1.0.48 `test_open_window_skp_version_parser_and_newer_major_refusal` expects `27.0.267` to be refused as newer than installed SketchUp and therefore fails on machines running SketchUp 2027.
5. In a scratch window (`sketchup_scratch_open`), verify live: `topology_audit` + `geometry_cleanup` (Ctrl+Z undo restores edges cleanly), `bridge_claim` (`acquire`/`status`/`release`), `dxf_import` with `force_units: "mm"` + `color_filter: [1]` + `strip_empty_layers: true`, and `cad_fidelity_audit` with `plane: "z"` + `return_ab_image: true`.

## Na SketchUp MCP | Version 1.0.48 - 30-Nov-2026 - UV Fit on Paint, Clean Capture Overrides, Recursive Geometry Isolation and .skp Version Guard

### Context
SK02 Ascott Gardens Master En-Suite session (30-Nov-2026):
1. Painting `MAT140__Mirror__ClearDefault` (`1000 x 1000 mm`) onto a `1130 x 1020 mm` backlit mirror tiled into a visible cross seam because `material_apply` had no UV fitting mode (`Face#position_material`).
2. Capturing close-up Whitecard interiors and verifying mirror texture UVs on `SK02 0.4.2` required temporary `DisplayFog`, `EdgeColorMode`, `RenderMode` and `Texture` overrides without leaving undo steps or altering Adam's active style (backlog `L564`).
3. Softening the `174` unsmoothed fold edges on a local copy of `17_4082` hand towels exposed two gaps in `geometry_edit`: `make_unique: true` only isolated the top-level instance (leaving nested shared sub-groups linked across copies) and recursive collection walked into `00__OriginPoint` and `02__ClearanceLines` helper groups.
4. Opening a `.skp` template saved in a newer major SketchUp version (`27.0.267`) on SketchUp 2026 (`26.2.243`) triggered a blocking modal dialog, and heavy models occasionally exceeded the `1.0 s` model-read ping timeout.

### Changed
- **`material_apply` (`uv_fit`):** Added optional `uv_fit` (`none` | `stretch` | `cover` | `contain`) using `Sketchup::Face#position_material` with an upright planar basis so textured materials (mirrors, screens, artwork) fit once across each planar face with zero tiling seams. Added `Na__Handlers__Materials__UvBounds` (unit-tested offline) and `property_since["material_apply.uv_fit"] = "1.0.48"`.
- **`view_capture` (`clean_capture` and `rendering_options`, resolves `L564`):** Added optional `clean_capture: true` (temporarily sets `DisplayFog: false`, `InactiveHidden: false`, `InactiveFade: 0.0`) and `rendering_options` (any validated SketchUp `RenderingOptions` keys) applied for the shot only inside an always-aborted operation and restored in `ensure` with zero undo trace. Hardened `na_coerce` for `Float` keys so non-numeric values return `invalid_params` instead of raising `NoMethodError`. Added `property_since` entries at `"1.0.48"`.
- **`geometry_edit` (recursive `make_unique` and `skip_helpers`):** `make_unique: true` with `recursive: true` now walks nested groups and components to isolate shared nested definitions before editing. Added `skip_helpers` (default `true`) to skip `00__OriginPoint`, `01__ClearanceLines`, `02__ClearanceLines` and `Na__BoundingBox__Selection` containers during recursive edits. Added `property_since["geometry_edit.skip_helpers"] = "1.0.48"`.
- **`sketchup_open_window` (`.skp` header version guard):** Reads the `{major.minor.patch}` header before copying or launching `SketchUp.exe` and refuses `.skp` files saved in a newer major SketchUp version with `incompatible_version` unless `ignore_version: true`.
- **`BridgeClient`:** Raised `NA_MODEL_READ_TIMEOUT_S` from `1.0 s` to `2.5 s` for busy heavy models.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__AppConfig__.json` (`bridge_version` `1.0.48`)
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (`server.version` `1.0.48`, four tool schemas/descriptions, `property_since`, `material_apply` API deps)
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__Materials__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__View__.rb`
- `10__BridgeHandlers/Na__SketchUpMcp__Handlers__GeometryEdit__.rb`
- `30__McpServer__Python/Na__SketchUpMcp__Server__WindowLauncher__.py`
- `30__McpServer__Python/Na__SketchUpMcp__Server__BridgeClient__.py`
- `40__Tests__Validation/Na__SketchUpMcp__Tests__BridgeCore__.rb.test` (+3 checks)
- `40__Tests__Validation/Na__SketchUpMcp__Tests__PythonServer__.py` (+2 checks)

### Validation Checklist for Adam
1. Run **Extensions > Na SketchUp MCP > Reload Plugin Data** in any open SketchUp window (and restart the MCP client when ready to use the new schema parameters directly).
2. `ValidateApiUsage` (349 API dependencies, 60 Ruby files), `PythonServer` (86 tests), `Main --check` (89 tools, `1.0.48`), `node --check`, and a live scratch SketchUp 26.2.243 trial (UV corners `[[0,0],[1,0],[1,1],[0,1]]`, restored `RenderingOptions`, isolated nested `geometry_edit`) all passed.

## Na SketchUp MCP | Version 1.0.47 - 29-Nov-2026 - Runs Take an EndPanel Column (Element Assembly Studio Pro 2.7.11 and 2.7.14)

### Context
Adam, approving the SK02 Doggy Room 2D, 29-Nov-2026: "Ensure you add an end panel to each side of that three-door unit." The plugin has built EndPanel columns since 2.7.11, but the tool schema's `column` list (Infill, Vale260, Vale290, Gap) refused them in a leg's items.

### Changed
- `assembly_run` and `assembly_run_edit`: `legs[].items[].column` takes `EndPanel`; its description says what it builds. The settings descriptions name `EndPanelProud_mm` (plugin 2.7.14), which passes through `settings` with no schema change.
- The Ruby bridge is unchanged (still 1.0.45). An MCP client must restart before `EndPanel` validates; until then `su_bridge.py call assembly_run_edit` reaches it.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (two enums, their descriptions, the settings descriptions, server version 1.0.47).

## Na SketchUp MCP | Version 1.0.46 - 29-Nov-2026 - entity_studio and entity_studio_edit Take type "bench" (Element Assembly Studio Pro 2.7.12)

### Context
Adam, SK02 Doggy Room (IdeaSpace, 29-Nov-2026): "We are creating the cabinet shown using the Entity Studio Pro plugin. If it's not possible with its current tooling to create that design, then update the plugin itself and its MCP tools to make it possible to create that unit." Element Assembly Studio Pro 2.7.12 adds a Bench cabinet product (an open boot room bench: legs at each bay line, one seat top, aprons, a shoe shelf on rails) and a Shaker mid rail.

### Changed
- `entity_studio` and `entity_studio_edit`: `type` takes `bench`. The bridge passes it to the plugin's seam unchanged; a window whose plugin is older than 2.7.12 refuses it itself ("Unknown type 'bench'") and names the types it has, so no `property_since` entry is needed.
- The mid rail (`ShakerMidRail`, `ShakerMidRailHeight_mm`) and the Bench keys (`BenchBays`, `BenchLegSize_mm`, `BenchTopThickness_mm`, `BenchTopOverhang_mm`, `BenchTopEndOverhang_mm`, `BenchApronHeight_mm`, `BenchShelfHeight_mm`, `BenchShelfThickness_mm`, `BenchShelfRailHeight_mm`) go through `values`, checked against the plugin's parameter catalogue: no schema change.
- Runs (`assembly_run_edit` `panel_types`) do not take `bench` yet.
- The Ruby bridge is unchanged (its `bridge_version` stays 1.0.45). The MCP client must restart before `bench` validates.

### Files Changed
- `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` (two enums, one description, server version 1.0.46).

## Na SketchUp MCP | Version 1.0.45 - 27-Nov-2026 - Two-Way CAD Fidelity Audit (cad_fidelity_audit)

- **Why** (Cowell 58110, 27-Nov-2026). Auditing built 3D elevations against placed vertical CAD drawings needed both directions checked in one fast read-only call rather than ad-hoc `ruby_eval` scripts:
  - Recall (`CAD -> Model`) catches missing geometry (omitted Porch surrounds, missing lugs, missing purlins);
  - Precision (`Model -> CAD`) catches hallucinated or generalised geometry (synthetic alternating-block surround templates, semicircular arches substituted onto pointed Gothic CAD openings, oversized wedge purlins).
- **`cad_fidelity_audit`** (bridge, new, read-only; 89 tools). Dedicated two-way elevation fidelity audit in `Handlers__CadFidelity`:
  - Accepts `cad_group` (persistent id or group name/substring), `model_targets` (one or more persistent ids, group names, or tag names), optional `plane` (`"x"` or `"y"`, auto-inferred from `cad_group` bounds if omitted), `depth_range` or `band_depth` (default `350.0` mm each side), `tol_mm` (default `6.0`), `min_edge_mm` (default `15.0`), `sample_step_mm` (default `15.0`), `min_recall` (default `90.0`), `min_precision` (default `90.0`), `max_median` (default `4.0`), optional `clip_pad_mm`, optional named `regions` (`[{name, u0, u1, z0, z1}]`), `include_hidden` (default `false`), `include_soft` (default `false`), `max_offenders` (default `15`), and `units`.
  - Extracts visible world-space edges safely across closed, nested, and open groups via `Na__Coordinates__ReportedToWorld`, projects and clips segments onto the elevation plane, and scores exact two-way point-to-segment distances using a 2D spatial grid with exact fallback.
  - Returns `pass`, `fail_reasons`, `cad_to_model_pct` (Recall), `model_to_cad_pct` (Precision), combined `median_mm`/`p90_mm`/`p95_mm`/`max_mm`, per-direction stats, per-region breakdown, top `uncovered_cad` and `extra_model` segment coordinates, and a concise `summary`.
- **Where.** `Handlers__CadFidelity` (new), `CoreAppLoaders__Main`, `CommandRouter`, `ToolRegistry` (version `1.0.45`, 89 tools), `AppConfig` (`bridge_version` `1.0.45`), `Tests__BridgeCore`, `Tests__PythonServer`, `AGENTS.md`, `AgentGuide`.
- **Versions.** `bridge_version` and `server.version` are `1.0.45`. 89 tools.
- **Verified offline** (live SketchUp PID 333232 holding Cowell 0.4.0 left untouched):
  - ValidateApiUsage passed (89 tools, 345 API dependencies, 60 Ruby files, 84 routes).
  - RunRubyChecks: 61 of 61 Ruby files compile under Ruby 3.2.2; BridgeCore 216 passed, 0 failed (3 new checks covering exact-match pass + plane inference + depth clipping, missing Porch surround Recall fail, synthetic alternating-block Precision fail, semicircular arch on Gothic opening dual fail, oversized wedge purlin Precision fail, and per-region breakdown + routing).
  - PythonServer: 84 tests OK (updated tool count to 89 and added `test_cad_fidelity_audit_schema_and_roundtrip`).
  - `--check`: 89 tools on `1.0.45`; `node --check` passed; `su_lint.py --no-info`: 0 errors.
- **Status:** IMPLEMENTED AND VERIFIED OFFLINE (live SketchUp window PID 333232 untouched).

### Validation Checklist
- [ ] Reload Plugin Data in SketchUp (`Extensions > Na SketchUp MCP > Reload Plugin Data`): status dialog shows bridge `1.0.45`.
- [ ] Restart the MCP client: `sketchup_status` shows server `1.0.45` and 89 tools, with `cad_fidelity_audit` listed.
- [ ] In a scratch window (`sketchup_scratch_open`) or read-only on a built model, call `cad_fidelity_audit` on a vertical `CAD__*Elevation*` group against `model_targets` and confirm Recall, Precision, median mm, and offender coordinates match `scripts/cad_fidelity_gate.py`.

## Na SketchUp MCP | Version 1.0.44 - 26-Nov-2026 - wall_opening_edit, edge_colour_audit, and Entity Studio Plane/Reparent Upgrades

- **Why** (Telfer-Smith 64481, 26-Nov-2026). Four friction points showed up during Clubhouse Wing window modelling and Orangery column detailing:
  - cutting rectangular window openings or trimming jamb faces on a manifold wall solid required ad-hoc `ruby_eval` scripts with manual solid verification and edge repainting;
  - checking SSOT edge-colour hygiene (`NIL` unpainted edges and stray `MTE201__LineColour__Red` helpers) across a finished assembly required ad-hoc `ruby_eval` audit scripts;
  - `entity_studio {action: "openings"}` refused compound multi-wing `SUB__<Building>__Walls` solids whose largest face is horizontal;
  - building a window into an opening, naming it and reparenting it into its building group took three separate tool calls and undo steps.
- **`wall_opening_edit`** (bridge, new; 88 tools). Dedicated rectangular wall opening cutter and filler in `Handlers__WallOpening`:
  - Accepts either explicit world boxes `{min, max, through_axis?, overcut?}` or wall-plane openings `{plane: {axis, value/value_mm, depth/depth_mm, outside}, span: [u0, u1], z: [z0, z1], overcut?}` with `operation: "cut" | "fill"`.
  - Works on a copy of the manifold wall Group, verifies `manifold?` at every step, paints newly cut reveal faces and unpainted reveal edges using the wall's dominant materials (falling back to SSOT `MTE102__LineColour__SoftBlack__L20`), transplants back via `Na__Transplant` (`keep_id: true` by default) to preserve `persistent_id`, name, tag, material and attributes, verifies positive signed volume, non-zero volume delta (unless `allow_noop: true`) and optional `expected_volume_delta_mm3`, and rolls back the entire undo step automatically on any failure.
- **`edge_colour_audit`** (bridge, new, read-only). Fast SSOT edge-colour audit in `Handlers__EdgeAudit`:
  - Audits `ids` (or the whole model when omitted), deduplicating shared component definitions and returning `clean`, `total_edges`, `unpainted_edges`, `red_edges` (excluding `00__OriginPoint` helpers), overall `materials` tally and per-group breakdown (`only_issues`, `include_hidden`, `include_soft`, `max_depth`, `limit`).
- **`entity_studio` and `entity_studio_edit` upgrades** (`Handlers__EntityStudio`, paired with Element Assembly Studio Pro `2.7.10`):
  - Optional `plane` filter (`{axis: "x"|"y", value_mm/value, outside?, tolerance_mm?}` or `{normal, point, outside?}`) on `entity_studio {action: "openings"}` and `entity_studio_edit {opening: {wall_id, index, plane}}` so compound multi-wing `SUB__Walls` solids detect and fit openings directly without Ruby.
  - Optional `parent_id` (or `parent_path`) and `instance_name` on `entity_studio_edit {action: "build"}`, reparenting and renaming the built assembly inside ONE atomic undoable step (`Na__OperationScope`) and reporting the target placement in `dry_run`.
  - New `1.0.44` parameters gated in `property_since` (`entity_studio.plane`, `entity_studio_edit.parent_id`, `entity_studio_edit.parent_path`, `entity_studio_edit.instance_name`) alongside the two new tools.
- **Where.** `Handlers__WallOpening` (new), `Handlers__EdgeAudit` (new), `Handlers__EntityStudio`, `CoreAppLoaders__Main`, `CommandRouter`, `ToolRegistry` (version `1.0.44`, 88 tools), `AppConfig` (`bridge_version` `1.0.44`), `Tests__BridgeCore`, `Tests__PythonServer`, `AGENTS.md`.
- **Versions.** `bridge_version` and `server.version` are `1.0.44`. 88 tools.
- **Status:** IMPLEMENTED AND VERIFIED OFFLINE (live SketchUp window holding Telfer-Smith left untouched).

### Validation Checklist
- [ ] Reload Scripts in Element Assembly Studio Pro (`2.7.10`) and Reload Plugin Data in Na SketchUp MCP (`Extensions > Na SketchUp MCP > Reload Plugin Data`): status dialog shows bridge `1.0.44`.
- [ ] Restart the MCP client: `sketchup_status` shows server `1.0.44` and 88 tools, with `wall_opening_edit` and `edge_colour_audit` listed.
- [ ] Test `entity_studio {action: "openings", wall_id, plane: {axis: "x", value_mm: ...}}` on a compound multi-wing `SUB__Walls` solid and `entity_studio_edit {action: "build", ..., parent_id, instance_name}` in a scratch window.
- [ ] Test `wall_opening_edit` cut + undo and `edge_colour_audit` in a scratch window.

## Na SketchUp MCP | Version 1.0.43 - 26-Nov-2026 - DXF Import With Unit Check (dxf_import) and view_capture save_path

- **Why** (Cowell 58110, 26-Nov-2026). Two small gaps slowed down Step 01 CAD set-up and capture workflows:
  - `AUDITED__CAD cowell.dxf` carried `$INSUNITS=1` (inches) and `$MEASUREMENT=0` (imperial) while its coordinates (`$EXTMIN` to `$EXTMAX`, `78,952 x 26,915`) were millimetres; importing cleanly with an automatic header unit check and world mm bounds readback needed a dedicated tool;
  - `view_capture` with `save_path` refused when parent folders did not yet exist, did not accept an `output_path` alias, and the Python server popped `image_file` when setting `saved_to`.
- **`dxf_import`** (bridge, new; 86 tools). Dedicated DXF/DWG importer in `Handlers__ModelFile`:
  - Parameters: `path` (required `.dxf` or `.dwg`), `show_summary` (default `false`), `check_dxf_header` (default `true`), `operation_name` (default `"Import DXF"`, prefixed with `"MCP: "` unless already prefixed).
  - Pure Ruby ASCII DXF header parser (`Na__Handlers__ModelFile__ParseDxfHeader`) reads `$INSUNITS`, `$MEASUREMENT`, `$EXTMIN` and `$EXTMAX` before importing (stopping at `ENDSEC`, skipping binary DXF and non-`.dxf` files cleanly, ignoring `1e20` uninitialised AutoCAD sentinels).
  - Unit mismatch checker (`Na__Handlers__ModelFile__CheckDxfUnits`) detects `$INSUNITS=1` (inches) or `2` (feet) with millimetre-scale extents (and compares raw extents against imported `size_mm` to distinguish `1:1 mm` from `25.4x` scaling), `$INSUNITS=6` (metres) scaled `1000x`, `$INSUNITS=4` (mm) with tiny extents, `$INSUNITS=0` (unitless), and `$INSUNITS`/`$MEASUREMENT` header contradictions.
  - Wraps `model.import(path, { show_summary: show_summary })` in one undo step (`Na__CommandRouter__WithOperation`) and returns `{ ok, path, added: [{ id, type, name, def_name, min_mm, max_mm, size_mm }], added_total, new_definitions, dxf_header, unit_warning, active_tool, summary }` using `Na__Serializer` and `Na__Units` for open-group-safe world mm bounds. Any `unit_warning` is also appended to `ctx[:warnings]`.
  - Refuses `.skp` (pointing to `component_place skp_path`), non-DXF/DWG extensions (pointing to `model_file`), and missing files.
- **`view_capture` `save_path` (and `output_path` alias)** (`Handlers__View` and `Server__ToolRunner`):
  - Accepts `save_path` or alias `output_path` (refusing conflicting values if both are given; `view_capture.output_path` gated at `1.0.43` in `property_since`, leaving `save_path` backward compatible with older bridges).
  - Automatically creates missing parent directories via `Na__PathResolver__EnsureDirectory` before writing, preserves the existing extension match and `overwrite: false` safety checks, keeps the file on disk (`keep_file: true`), and returns `saved_to` alongside `image_file` in both the Ruby bridge response and the Python MCP server response.
  - Preserves 100% backward compatibility when `save_path` and `output_path` are omitted (temp file returned inline and deleted, neither `image_file` nor `saved_to` emitted).
- **Where.** `Handlers__ModelFile` (`Na__Handlers__ModelFile__DxfImport`, `ParseDxfHeader`, `CheckDxfUnits`), `Handlers__View` (`na_requested_save_path`, auto-mkdir in `na_capture_path`, `saved_to` in result), `CommandRouter` (`dxf_import` route), `Server__ToolRunner` (`na_extract_images` keeps `image_file` alongside `saved_to` when `keep_file` is true), `ToolRegistry` (version `1.0.43`, 86 tools, `property_since`), `AppConfig` (`bridge_version` `1.0.43`), `Tests__BridgeCore`, `Tests__PythonServer`, `AGENTS.md`, `AgentGuide`, and the 3D skill's regenerated `references/tool-catalogue.md`.
- **Versions.** `bridge_version` and `server.version` are `1.0.43`. 86 tools.
- **Verified offline** (live SketchUp PID 705728 holding Cowell was not reloaded or touched):
  - ValidateApiUsage passed (86 tools, 324 API dependencies, 57 Ruby files, 81 routes).
  - RunRubyChecks: 58 of 58 Ruby files compile; BridgeCore 211 passed, 0 failed (4 new checks covering `view_capture` auto-mkdir + `output_path` alias, DXF ASCII/binary/sentinel header parsing, unit mismatch detection, and mocked `dxf_import` one-step undo + world mm bounds).
  - Verified `Na__Handlers__ModelFile__ParseDxfHeader` and `CheckDxfUnits` read-only on real `AUDITED__CAD cowell.dxf` (`$INSUNITS=1`, `$MEASUREMENT=0`, span `78952.159 x 26914.933`, warning emitted).
  - PythonServer: 81 tests OK (3 new tests: `save_path`/`output_path` keeping file + returning `saved_to` and `image_file`, `dxf_import` schema & roundtrip, and `output_path` older-bridge refusal via `property_since`).
  - `--check`: 86 tools on 1.0.43; `node --check` passed; `su_lint.py --no-info`: 0 errors.
- **Status:** IMPLEMENTED - NOT YET VERIFIED INSIDE LIVE SKETCHUP 2027 (left live Cowell window PID 705728 untouched during active modelling).

### Validation Checklist
- [ ] Reload Plugin Data in SketchUp (`Extensions > Na SketchUp MCP > Reload Plugin Data`): status dialog shows bridge 1.0.43.
- [ ] Restart the MCP client (or Antigravity / Claude Code): `sketchup_status` shows server 1.0.43 and 86 tools, with `dxf_import` listed.
- [ ] In a scratch window (`sketchup_scratch_open`), call `dxf_import` on a `.dxf` with `$INSUNITS=1` and mm extents: confirms one undo step (`MCP: Import DXF`), `added[0].size_mm` in mm, `dxf_header` populated, and `unit_warning` shown.
- [ ] Call `view_capture` with `save_path` pointing inside a new subfolder that does not yet exist: confirms parent folder is created automatically, image stays on disk, and response includes both `saved_to` and `image_file`.
- [ ] Call `view_capture` without `save_path`: confirms existing behaviour (inline image returned, temporary capture file deleted).

## Na SketchUp MCP | Version 1.0.42 - 25-Nov-2026 - Scratch Windows: sketchup_scratch_open and sketchup_scratch_close

- **Why** (ValeVision 3D Furnishings job, 25-Nov-2026). `vv3d_furnishings_import_skp` needs an EMPTY window that is nobody's work. A WORKER made one by hand five times, about two minutes each with one hung close: copy SketchUp 2027's `Temp01a - Simple.skp`, open the copy with the window launcher, erase its scale figure, then close it with `Model#close(true)` and `Sketchup.quit` from its own bridge, because `sketchup_close_window` refuses a window with unsaved changes (the 3D skill's lesson L1570). Now it is one call each way.
- **`sketchup_scratch_open`** (server, new). Copies the Simple template beside this server's SketchUp.exe (`resources\en-US\Templates`, else any language folder) to `91__UserConfig__LocalOnly/ScratchWindows/Na__SketchUpMcp__ScratchWindow__<stamp>__<hex>.skp`, opens the copy in a new window through `Na__WindowLauncher__Open`, and has that window's own bridge erase every root entity (the figure, Colin) and purge the definitions and materials it leaves, in ONE undo step ("MCP: Scratch Window: Erase Scale Figure"). The Ruby first checks that the open model is the copy, so it can never erase in another model. Returns the pid, the copy's path, what was erased and what is left (0 entities, 0 definitions, 0 materials, 1 tag). `select` defaults to true, so later calls land in the scratch window and never in the user's model; `timeout_s` as `sketchup_open_window`.
- **`sketchup_scratch_close`** (server, new). Closes a scratch window without a prompt and without saving, then deletes its copy and puts the server back on the window it used before. Refused (`not_scratch`), with nothing sent to the window:
  - a pid with no scratch record (any window this tool did not open);
  - a pid Windows has reused (its process creation time differs from the one recorded);
  - a scratch window that now has another model open (that may be someone's work).
  `force: true` ends the process (`TerminateProcess`) only when its bridge does not answer and the record proves it is the scratch window; a refusal such as read-only or Ruby eval off is never forced. A window already gone only has its copy and record cleared.
- **The record.** `Na__SketchUpMcp__Scratch__<pid>.json` beside the copies (pid, creation time, copy, template, the window used before). Stale records are cleared, with their copies, on the next open.
- **Also.** `sketchup_status` marks a scratch window `scratch: true`. `sketchup_close_window` on one says to use `sketchup_scratch_close`. Server instructions (2046 of 2048 characters: two lines shortened to make room), the agent guide's tool map and AGENTS.md (85 tools, a new section).
- **Where.** The new `30__McpServer__Python/Na__SketchUpMcp__Server__ScratchWindow__.py` (with a CLI: `open`, `close <pid> [--force]`, `list`); `Server__ToolRunner__` (the two routes, the status mark, the close hint); the registry (two entries: 676 and 457 characters; their `api` lists name the Ruby they send). No bridge Ruby changed; `bridge_version` moves with the server as AGENTS.md asks.
- **Versions.** `bridge_version` and `server.version` are `1.0.42`. 85 tools.
- **Not part of this entry.** At 18:06 a commit "mINOR" swept this work part-done (the registry, the new module and the ToolRunner) together with other sessions' Cloud Sync edits. The test, docs, AppConfig and this entry came after it and are uncommitted.
- **Verified offline.**
  - ValidateApiUsage passed (85 tools).
  - RunRubyChecks: 58 of 58 files compile; BridgeCore 207 of 207.
  - PythonServer 78 OK (10 new: the close path against a real stand-in process, every refusal, force, reselect, the status mark, the close hint, the template finder and the Ruby quoting).
  - `--check`: 85 tools on 1.0.42; `node --check` passed. The Ruby the tools send compiles (`su_ruby.py syntax`).
- **Verified live** (the real MCP server over stdio, warm SketchUp 2027; the only other window was Adam's Telfer-Smith model, pid 37332, and it received pings and one read-only `sketchup_status` only).
  - The manual recipe first: open 13.2 s, erase 26 ms in Ruby, close clean.
  - Four open and close runs: open 16.4, 14.0, 17.4 and 16.2 s (the launch 11 to 13 s, the erase call 1.8 to 4.9 s while the new window finishes starting); close 2.1 to 2.2 s each. Each window, read through its own pid, had 0 root entities, 0 definitions and 0 materials; each copy was deleted; the server was back on pid 37332 after every close; the scratch folder was empty at the end.
  - `sketchup_scratch_close` on pid 37332 was refused `not_scratch` without contacting that window. The window list before and after the runs was the same single window.
- **Not yet verified:** a cold open (no SketchUp running: about 110 s by hand); `force` against a real hung SketchUp; the tools from a restarted MCP client's own tool list.

### Validation Checklist
- [ ] Restart the MCP client (or Claude Code): `sketchup_status` shows server 1.0.42 and 85 tools, with `sketchup_scratch_open` and `sketchup_scratch_close` listed.
- [ ] Ask an agent for a scratch window: a new SketchUp opens titled `Na__SketchUpMcp__ScratchWindow__...`, empty, and your own windows are untouched.
- [ ] Ask it to close the scratch window: it goes without a Save prompt, and `91__UserConfig__LocalOnly\ScratchWindows` is empty.
- [ ] Ask it to close one of YOUR windows with `sketchup_scratch_close`: it refuses and leaves the window alone.

## Na SketchUp MCP | Version 1.0.41 - 25-Nov-2026 - solid_boolean keep_id, view_capture hide_tags and the Match Photo Warning, geometry_faces

- **Why** (Cooper 62712, rebuilding the right rear gablet). Three gaps cost time on every whitecard job, and Adam asked which MCP tools would have made the job easier:
  - every capture after Adam switched to his PM02 Match Photo scene came out under the photo, and switching his scene is not allowed (scene changes are not undone);
  - hiding the drawing planes for a clean capture needed a `batch_execute rollback` with `tag_manage`;
  - keeping the walls' and roof's ids through Booleans meant copying a transplant helper that now exists in three kits (existing_dormers, existing_roofs, bargeboards_gablets).
- **`solid_boolean keep_id: true`** (union and subtract, a closed group target).
  - The boolean runs on a COPY of the target; the result's faces then go back into the original group, so its persistent id, name, tag, material, attributes and axes survive (L692). `result_name` renames it.
  - The new helper `Na__Transplant` (`06__Plugin__BridgeHelpers/Na__SketchUpMcp__BridgeHelpers__Transplant__.rb`) is the kits' proven route: clear the target, add every result face again through result to target, cut its holes, turn its normal to the result's, keep its materials, tag and hidden flag.
  - It falls back to place-and-explode (L1465) when a face will not add again (a sliver), when the re-added faces do not close into the result's solid, or when a face is textured (re-adding loses the texture positioning).
  - Either way the target must come out a solid of the result's volume, or the call is refused and the model is left as it was. A result the engine left open is refused too.
  - Edge colours follow L1152: an edge lying on an old edge between the same face planes keeps the old colour (Adam's hand repaints); other edges keep the result's own colour (the tools'), or take the target's commonest edge colour. The lookup is a grid of cells, pure Ruby on plain arrays, checked offline.
  - The result reports `kept_id` and `transplant` (method, any fallback, colour counts, faces, edges).
  - Refused: intersect, trim, split and outer_shell; a component instance (other copies may share its definition); a target open for editing.
  - `Na__Coordinates__SiblingToSibling`: from's definition coordinates into to's, for two instances in one parent (both transformations are reported in that parent's space, so the open-context correction cancels).
- **`view_capture hide_tags: [names]`** (a `*` or `?` matches any characters): those tags are hidden for the capture and shown again. A tag's visibility is an undo step of its own (tested), so the hiding runs inside an operation that is always aborted (`Na__CommandRouter__WithAbortedOperation`, new), and the tags are shown again in an ensure; inside a batch the batch's own operation holds it. A tag already hidden stays hidden and is reported as `already_hidden`. Unknown names, a pattern that matches nothing, and Untagged are refused before anything changes.
- **Match Photo scenes.** The brief asked for a `match_photo_overlay: false` that suppresses the photo without changing the active scene. **The Ruby API cannot do it** (tested 25-Nov-2026 in a test model with a `PM01__` scene from `Pages#add_matchphoto_page`):
  - `View#camera=` with the view's own camera or a new `Sketchup::Camera` keeps the photo;
  - `View#zoom_extents` keeps it;
  - a temporary plain scene added inside an aborted operation keeps it (the new scene inherits the photo);
  - a transparent background drops the photo behind the model but still shows it through the faces;
  - RenderingOptions has no key for it (the API index lists `ROPSetPhotomatch...` change codes, but no key reads back);
  - only another scene (Adam's call) or an orbit by hand ends it. Even a newly added plain scene leaves the photo drawn.
  So `view_capture` now says so: `match_photo` in the result (scene, `detected_by` name / record / camera, `photo_drawn`, `camera_passed`), a warning when a camera was passed, and the summary says "under the Match Photo scene's photo". `match_photo_overlay` defaults to false with a camera and true without one; true silences the warning. The detection: the scene's name (`PMnn__`), `match_photo_edit`'s record on it, or a 2D camera kept at a photo's aspect ratio.
- **`geometry_faces`** (new, read only; 83 tools). For named solids (`ids` or `names` with `*` patterns) it returns every face's outer loop and holes in world points, world normal, `plane_offset` (normal . point), world area, material, tag and the part it sits in. It filters by a world `box` (`overlap` or `inside`) and by `facing` (a direction, default 5 degrees). It reads through each face's own path, so moved, rotated, scaled and nested groups come back where they really are, and it skips hidden faces, groups and tags unless `include_hidden`. `max_faces` defaults to 500 (up to 5000), and `matched` says how many there were. Agents wrote this in `ruby_eval` on every job.
- **Where.**
  - `Handlers__Booleans` (`keep_id`, `na_check_keep_id`, `na_keep_id_finish`).
  - The new `BridgeHelpers__Transplant` (and its `require_relative` in CoreAppLoaders).
  - `BridgeHelpers__Coordinates` (`SiblingToSibling`).
  - `Handlers__View` (`hide_tags`, Match Photo detection and warning).
  - `Handlers__Measure` (region geometry_faces).
  - `CommandRouter` (the `geometry_faces` route, `Na__CommandRouter__WithAbortedOperation`).
  - The registry: `solid_boolean` (description 1678 characters), `view_capture` (1243), `geometry_faces` (996). `property_since`: `view_capture.hide_tags`, `view_capture.match_photo_overlay` and `solid_boolean.keep_id` at 1.0.41.
  - BridgeCore (9 new checks: the edge lookup), the Python server test (83 tools), AGENTS.md (83 tools and a new section), the agent guide (ids, tool map, a keep_id and geometry_faces recipe, captures, pitfalls), the server instructions (2046 of 2048 characters).
- **Versions.** `bridge_version` and `server.version` are `1.0.41`. 83 tools. The held cooker-gap draft (1.0.39's note) would now be 1.0.42.
- **Not part of this entry.** Before this work, the working tree already held another session's uncommitted, undescribed changes (14:52 to 14:54): `tag_manage mirror_visibility` (Handlers__Tags and its registry entry) and `entity_studio_edit place_copies` with `stations` (Handlers__EntityStudio). They were left exactly as found; they ship in these files but are not described or tested here.
- **Found, not fixed.** `view_capture scene:` switching to a DIFFERENT scene leaves an undo step: one `model_undo` straight after a capture that switched from a plain scene to `PM01__Test` did not reach the step made before it. A capture that hides tags, or names the scene already active, leaves none. This was already so before 1.0.41.
- **Verified offline.**
  - ValidateApiUsage passed (83 tools, 314 dependencies; 57 bridge files).
  - RunRubyChecks: 58 of 58 files compile; BridgeCore 207 of 207 (9 new).
  - PythonServer 68 OK.
  - `--check`: 83 tools on 1.0.41; `node --check` passed.
- **Verified live.** A copy of SketchUp's AEC template in its own window, Reload Plugin Data there only, calls sent with `su_bridge.py` (this session's MCP client still ran 1.0.40), every model-changing check a rolled-back trial. The window was closed afterwards and nothing was saved.
  - `keep_id` subtract at the root: id, name, tag and attribute kept; 2.7 m3 as hand-calculated; the hand-red edge kept; 12 edge colours kept, 4 the cutter's, 8 the commonest.
  - Three deep in groups that are moved and rotated (30 degrees about z, 15 about x, 45 about z): 1.25 m3 as hand-calculated, and its 10 faces in world coordinates identical to SketchUp's own new-group result. With the walls' own group open: the same bounds and volume.
  - A non-uniformly scaled target (1.5, 1.0, 0.8): 1.2 m3, faces identical to SketchUp's own result.
  - Union with a pier: 4.5 m3, faces identical.
  - A textured face: placed and exploded, the texture coordinate at a test point 1.5, 0.3333 before and after.
  - A face forced to fail on adding: the explode fallback, the same volume, name, tag, attribute and colours.
  - Refusals: intersect, split, a component instance, the target open. A plain subtract still gives a new id with the target's properties.
  - `geometry_faces`: the three-deep rotated wall's and the scaled wall's corners within 0.0007 mm of a hand calculation (the output rounding), at the root and with a group open; normals within 5.3e-7; plane offsets within 0.0012 mm. Name patterns, `facing`, both box modes and the refusals behaved.
  - `hide_tags`: the walls on the tag left the image and came back; outside a batch one `model_undo` after the capture removed the step made before it, so no undo step was left; inside a rollback batch the tag was visible after the capture step. Patterns, an already hidden tag (stayed hidden, reported) and the refusals behaved.
  - Match Photo: the warning with a camera, none with `match_photo_overlay: true` or without a camera, a warning with false and no camera, nothing for a plain scene, and the warning with `hide_tags` together.
- **Not yet verified:** the three changes through an MCP client's own tool list (the client must restart to read the registry); a real Adam scene named `PM02__...`; `keep_id` on a whitecard-sized roof with hundreds of hand-coloured edges.

### Validation Checklist
- [ ] Reload Plugin Data in each SketchUp window: the status dialog shows bridge 1.0.41.
- [ ] Restart the MCP client (or Claude Code): `sketchup_status` shows server 1.0.41 and 83 tools, and `geometry_faces` is listed.
- [ ] In a test model, ask an agent to cut a window out of a wall "keeping its id": one `solid_boolean` with `keep_id: true`; the Outliner shows the same wall (same name), and your hand-painted edges keep their colours.
- [ ] Ask for a capture "with the drawing planes hidden": `view_capture hide_tags: ["06__Drawings"]`; the tag is on again afterwards, and Ctrl+Z does not show a tag step.
- [ ] With a PM scene active, ask for a capture from another angle: the agent should tell you the photo is drawn over it and ask you to click a plain scene, not switch it itself.

## Na SketchUp MCP | Version 1.0.40 - 25-Nov-2026 - Match Photo by Numbers: match_photo_solve, match_photo, match_photo_edit

- **What Adam asked for** (Cooper 62712): "See if there is a way to use SketchUp Match Photo feature atomously". His method: two red and two green axis lines, as far apart and as long as he can see, the origin on a known corner, then the photo scaled to the mass he has. Then "build robust tooling in MCP", with a step before the photo is embedded: "edge sharpening, edge feature contrast enhancement, noisy element dampening and even pre alignment of accurately fitted transparent dotted helper lines ... it also helps Adam monitor the agent".
- **The API facts (SketchUp 2027, tested 25-Nov-2026).**
  - The Ruby API has no Match Photo calibration: no axis bars, grips, origin or scale.
  - `Pages#add_matchphoto_page(photo, camera, name)` makes a real Match Photo scene and keeps the camera given; the camera's aspect ratio becomes the photo's.
  - A new scene's camera takes the VIEW's `fov_is_height?`: true in a fresh view, false once a Match Photo scene has been shown. So the focal is held, never the fov number.
  - SketchUp shows the new scene once the call returns, even when the scene is then rolled back.
- **`match_photo_solve`** (server). Adam's method by numbers, in a vision worker run as a child process (`35__VisionWorker__Python`, numpy, SciPy and OpenCV; the server stays standard library only):
  - the photo upright (EXIF), and enhanced: non-local means, guided-filter texture damping, CLAHE; the unsharp mask for display only;
  - every rough line snapped sub-pixel, with curve-aware outliers and weak samples dropped, and checked against OpenCV's LSD;
  - the vanishing points, focal, rotation and the eye from origin and scale, then a robust refine on every line (world-known CAD lines, direction-only lines, free coordinates with ranges);
  - the lens (division model) and, with `principal_point: "solve"`, a cropped photo's centre of view, fitted with the camera and kept only at three sigma (backward elimination);
  - checks, measures and derived readings with plus or minus from refits (whole-line jitter), and the ACCURACY STOP at 25 mm;
  - extra lines suggested from LSD;
  - the scene photo: undistorted, enhanced, padded when the centre of view is off the middle, with the agent's fitted lines on it dotted (solid where measured), the origin, the scale point, the horizon and a legend.

  It writes to `<job>/01__ReferenceFiles/12__Photos__MatchPhoto` by default, never over a file.
- **`match_photo`** (bridge, read): `list`, `camera` (as a pinhole and as pe_camera_fit's cam.json, so a hand-aligned Match Photo becomes measurable), `project`, `measure` (a raytest onto the model, or a plane, with what a pixel spans there).
- **`match_photo_edit`** (bridge, one undo step).
  - `create`: proved through `View#screen_coords` at the given tests and nine spread points, and refused and rolled back over 0.05 px. It refuses an existing name and an EXIF-rotated photo. `activate` defaults to true, as SketchUp does; false puts the user back on their scene and camera. A refused create never leaves the view moved.
  - `update` and `delete`: only scenes this tool made.
  - The record is kept on the page (`Na__SketchUpMcp__MatchPhoto`).
- **Versions.** `bridge_version` and `server.version` are `1.0.40`. 82 tools. New tools only, so no `property_since`. AppConfig gains `defaults.vision_python` (empty: the server's own Python) and `vision_timeout_s` (170). The held cooker-gap draft (1.0.39's note) is still not applied; it would now be 1.0.41.
- **Verified offline.**
  - ValidateApiUsage passed.
  - BridgeCore 198 of 198 (8 new: projection and rays, the cam.json rotation vector, the names).
  - PythonServer 68 OK (3 new: the schemas, a refusal with no SketchUp, the worker's own self-test).
  - `--check` shows 82 tools.
  - The worker's `--selftest`: a synthetic house through a known camera and lens gives the focal within 0.2 %, the eye within 0.16 % and the lens at -0.0606 for -0.060; a cropped copy finds the centre of view within 5 px, focal within 0.16 %.
- **Verified live** (a copy of Cooper 62712 in its own window, through su_bridge while this server still ran 1.0.39).
  - The solve on Property image 1 (1156 x 728, no EXIF): 19 lines at 0.46 px rms; the lens and the centre of view tested and dropped; the ACCURACY STOP raised (the apex 87 mm off the CAD, the Right face good only to +-164 mm).
  - `create` agreed to 0.0019 px at 12 points; `list`, `camera` (matches the solve), `project` and `measure` (plane and model) all answered.
  - `update`, `delete` and every refusal behaved; the horizontal-fov case agreed to 0.0019 px; `activate: false` kept the view through SketchUp's own switch.

### Validation Checklist
- [ ] Reload Plugin Data in each SketchUp window: the status dialog shows bridge 1.0.40.
- [ ] Restart the MCP client (or Claude Code): `sketchup_status` shows server 1.0.40 and 82 tools, and `match_photo_solve` answers (the server answers it, so it needs the restart).
- [ ] `python 35__VisionWorker__Python/Na__SketchUpMcp__VisionWorker__MatchPhoto__.py --deps` names numpy, SciPy and OpenCV, and `--selftest` ends `==> OK`.
- [ ] In a test model, open a `PM01__` scene this tool made and try Camera > Edit Matched Photo: does SketchUp show usable axis bars?

## Na SketchUp MCP | Version 1.0.39 - 23-Nov-2026 - Assembly Runs: One Kickboard, a Top Filler to a Soffit; Appliance Housings Through values

- **What Adam asked for** (of Element Assembly Studio Pro 2.7.6, for SK02's oven bank): ovens and warming drawers from the library in tall housings with doors above and below, and joined kickboards along runs, all driven through these tools.
- **What agents get.** Two run settings pass through `settings`: `JoinPlinths` (Cabinets; one kickboard per stretch of floor units: on for a new run, off for a run built before 2.7.6 until given true) and `SoffitHeight_mm` (Cabinets; a top filler over tall units up to a soffit, and infill blocks beside them to it; 0 none). A housing is a tall panel type with `values`: `TowerFrontLayout: "Housing"`, `HousingUpperAppliance` / `HousingLowerAppliance` (library codes, `17_1001` the oven and `17_1002` the warming drawer by default, or `None`), `HousingApertureBase_mm`, `HousingUpperAperture_mm`, `HousingLowerAperture_mm`; `entity_studio parameters` lists them from the plugin's catalogue. A build's `counts` gain `plinths` and `top_fillers`, its summary names them.
- **Where.** The registry only: both run tools' `settings` description names the two settings. The rules are the plugin's (`Na__RunCills.na_product_stretches`, `Na__FrameworkBuilder.na_build_plinths` / `na_build_top_fillers`, `Na__ApplianceBuilder`).
- **The held cooker-gap draft.** The `worktop` flag on leg items that was drafted as "1.0.39" on 18-Nov-2026 was never applied (its patch is gone with that session's scratchpad); it would now be 1.0.40.
- **Versions.** `bridge_version` and `server.version` are `1.0.39`. 79 tools. No new parameters, so no `property_since` entry: a window on bridge 1.0.38 takes the calls as they are.
- **Verified live** (a copy of the EASP testbed in its own window, through this server's own tools while it still ran 1.0.38: settings and values pass straight through): the SK02 oven bank built, a door height changed and the run rebuilt, ids kept (EASP 2.7.6's DEVLOG has the numbers).

### Validation Checklist
- [ ] Reload Plugin Data: the MCP status dialog shows bridge 1.0.39.
- [ ] Restart the MCP client: `assembly_run parameters` lists JoinPlinths and SoffitHeight_mm.

## Na SketchUp MCP | Version 1.0.38 - 17-Nov-2026 - Assembly Runs: One Cill Round the Run, a Fused Framework in One Piece

- **What Adam asked for** (of Element Assembly Studio Pro 2.7.3, on the SK02 bay windows): the cills joined up, wrapping round every side with no join lines, and Fuse the framework working as it should.
- **What agents get.** Three run settings pass through `settings` as they are: `JoinCills` (on unless false; always on when fused), `CillHeight_mm`, `CillProjection_mm`. `FuseFramework` now builds the frame members as ONE solid round frameless windows. `assembly_run inspect` and `layout` report `cills` and `boards` (the stretches, with each cill's mitred outline), and a build's `counts` gain `framework`, `cills` and `boards`. `entity_studio_edit update` on a span refuses the values the run now owns (a joined panel's `has_cill` and `window_board_enabled`, a fused window's head and bottom).
- **Fix (in the plugin's seam):** `assembly_run_edit open_dialog` with `run_id` now selects that run; it took only `instance_id`.
- **Where.** The registry only: both tools' `settings` description names the three settings; `assembly_run_edit`'s description says what Fuse and the joined cill build (2048 characters, the limit). The rules are the plugin's (`Na__RunCills`, `Na__FrameworkBuilder`).
- **Versions.** `bridge_version` and `server.version` are `1.0.38`. 79 tools.
- **Verified offline:** ValidateApiUsage passed; BridgeCore 190 of 190; PythonServer 65 OK; `--check` 79 tools on 1.0.38.
- **Verified live** (a copy of the testbed in its own window, through this server's tools while it still ran 1.0.37: the new settings pass straight through, so they needed no restart): `build` of Adam's ARN002 settings gave one fused framework, one cill and one board, all closed solids; `update` with `FuseFramework` and `JoinCills` false put each window's own frame, cill and board back; a closed loop and window-door-window built as described; the refusal on `has_cill` (a dry run). The `open_dialog` fix was made after these checks and is not yet proven live. The 1.0.38 registry text is seen only after the MCP client restarts.

### Validation Checklist
- [ ] Reload Scripts in Element Assembly Studio (2.7.3), then Reload Plugin Data here: the status dialog shows bridge 1.0.38.
- [ ] Restart the MCP client: `sketchup_status` shows server 1.0.38.
- [ ] `assembly_run_edit open_dialog` with only `run_id`: the tab shows that run.
- [ ] Ask an agent to "join the cills on that bay": `assembly_run_edit update` with `settings: {JoinCills: true}` (or fused, already joined).

## Na SketchUp MCP | Version 1.0.37 - 16-Nov-2026 - Assembly Runs: flip_side, and a Product on set_span_type

- **What Adam asked for** (of the dialog, Element Assembly Studio Pro 2.7.2): to change what a panel is "very easily" ("make the windows sliding or any of the different elements"), and "a toggle to flip inside out" for a run built facing the wrong way. Agents get the same two through the same rules.
- **`assembly_run_edit flip_side`** (`instance_id` or `run_id`; `dry_run`): the run is turned inside out where it stands. Its elements face the other way and stand on the other side of its path, which is stored reversed, so the legs are numbered from the other end and an inside corner becomes an outside one. One undo step, "Flip Run Inside Out". Refused while that run's path is open as a red line.
- **`set_span_type` takes `product`** in place of `code`: that one span becomes the product. A span that shares its panel type takes a new type (the next code, or `code`), sized as the old one; a span with its type to itself changes that type. Built from the product's starting values. One undo step, "Change Panel to Sliding Doors".
- **`update` may give a built panel type another `product`** (with a `preset` and `values` for it): every span of the type is built again from that product's start. A preset or values alone on a built type is still refused, with the fix.
- **Where.** `Handlers__AssemblyRun` (`flip_side` in its action lists); the registry: `assembly_run_edit` gains the action, the `product` property and a description of 2046 characters (limit 2048); `property_since` `assembly_run_edit.action=flip_side` and `assembly_run_edit.product` at 1.0.37. The rules are the plugin's (`...McpOperations__Runs__.rb`, `Na__RunEdits`); an Element Assembly Studio older than 2.7.2 refuses `flip_side` by name.
- **Versions.** `bridge_version` and `server.version` are `1.0.37`. 79 tools.
- **Verified offline:** ValidateApiUsage passed; BridgeCore 190 of 190; PythonServer 65 OK; `--check` 79 tools on 1.0.37.
- **Verified live** (the scratch test window, bridge 1.0.37 after Reload Plugin Data, calls sent with `su_bridge.py`): a new L-shaped Frames run with a right turn was flipped (dry run, then for real: its Post corner turned from inside to outside, the same elements kept); one of three double doors made sliding (new type C), then a bifold with `code: "BF1"` (in place); `update` made its three casements sash windows; the refusals for the product a span already is, a product of the other mode, neither `code` nor `product`, and values alone on a built type.
- **Not yet verified:** the new action and property through an MCP client's own tool list (the client must be restarted to read the registry).

### Validation Checklist
- [ ] Reload Scripts in Element Assembly Studio (2.7.2), then Reload Plugin Data here: the MCP status dialog shows bridge 1.0.37.
- [ ] Restart the MCP client, then ask an agent to "flip that run so the doors face the other way": one `assembly_run_edit flip_side`.
- [ ] Ask it to "make the middle doors sliding": `set_span_type` with `product: "sliding"`.

## Na SketchUp MCP | Version 1.0.36 - 16-Nov-2026 - Assembly Runs (assembly_run, assembly_run_edit)

- **What Adam asked for.** A new tab in Element Assembly Studio Pro, Assembly Run Studio, for runs of his windows, doors and cabinets along a path (conservatories, rows of doorsets, kitchens, wardrobes), with "full support for MCP ... Expand this so agents can use the tools." Element Assembly Studio Pro 2.7.0 is the other half.
- **`assembly_run` (read):** status, parameters, columns, runs, inspect, layout. `layout` resolves a description without building it (each leg's items with stations and widths, each panel type's width, warnings and errors). `inspect` gives each span's key (`L1S2`) with its element's `instance_id`, which `entity_studio inspect` and `entity_studio_edit update` take.
- **`assembly_run_edit` (change):** build, update, set_path, make_unique, recode, set_span_type, rename, edit_path, finish_path_edit, discard_path_edit, open_dialog. One undo step per call with the plugin's own name, however many elements it builds, so it has `"operation": false`, is in `NA_BATCH_FORBIDDEN` (bridge and Python runner) and has `timeout_s: 300`.
- **A run's panel keeps the run's sizes.** `entity_studio_edit update` on a span refuses a change to its width or height (and, on a fused run, its side frames), naming `assembly_run_edit update` as the fix. Every other setting of the panel is changed there and reaches every span of its type. The `entity_studio_edit` description says so (1898 characters).
- **Where.** `10__BridgeHandlers/Na__SketchUpMcp__Handlers__AssemblyRun__.rb` (resolves `instance_id`, `path` and `side` to an instance and model points, forwards to the plugin's seam, refuses with the version needed when the plugin is older than 2.7.0); two routes in `CommandRouter`; the registry (`assembly_run` description 1731 characters, `assembly_run_edit` 2031); `CoreAppLoaders__Main__`; `Server__ToolRunner__.py` (batch refusal); AGENTS.md; the agent guide.
- **Versions.** `bridge_version` and `server.version` are `1.0.36`. 79 tools.
- **Verified offline:** ValidateApiUsage passed (79 tools; 8 Element Assembly Studio seam files checked); RunRubyChecks 56/56 files compile, BridgeCore 190 of 190; PythonServer 65 OK; `--check` 79 tools on 1.0.36.
- **Verified live** (a scratch copy of the Element Assembly Studio testbed in its own SketchUp window, bridge 1.0.36, calls sent over the bridge with `su_bridge.py`, because the session's MCP client had started on 1.0.35): build with fused bifolds and Vale 290 end columns, the path turned round by `side`; make_unique, recode, set_span_type; update (unfuse, 100 infill joints); set_path; rename; an L of wardrobes with a blind corner; a cabinets leg whose 100 remainder became an infill block as tall as its wardrobes. Through the client's own `entity_studio_edit`: a width change on a run's panel refused, a glaze bar change built on both copies.
- **Not yet verified:** the two new tools called through an MCP client's own tool list (the client must be restarted to list them); `edit_path` driven by an agent while Adam moves the line.

### Validation Checklist
- [ ] Restart SketchUp (Element Assembly Studio 2.7.0 loads new files at start), or Reload Plugin Data here after it: the MCP status dialog shows bridge 1.0.36.
- [ ] Restart the MCP client: `assembly_run` and `assembly_run_edit` are listed (79 tools).
- [ ] Ask an agent for "three sets of bifold doors with Vale 260 columns between them along this line": one `assembly_run_edit build`, one undo step.
- [ ] Ask it to "make the middle one unique and give it glazing bars": `make_unique`, then `entity_studio_edit update` on that span.

## Na SketchUp MCP | Version 1.0.35 - 13-Nov-2026 - Turned Clip Boxes (point_cloud_clip frame); Ortho Planes From the Clip Box

- **What Adam asked for.** After 1.0.34's ortho planes (turned clips for one capture only), asked whether to build a turned clip box kept in the Point Cloud Viewer for his own viewing: "Yes, build it". Viewer 0.14.8 keeps one (the Clipping tab's Turn row, Turn to Two Points, Level); this release lets agents read, set and use it.
- **`point_cloud_clip` takes `frame`** (action box only): `min` and `max` are then in the frame (origin with angle, x_axis and y_axis, or a group's id, read as a slice's frame), giving a TURNED clip box saved in each cloud's record, ONE undo step as before. A frame along the model axes gives a level box. Refused `unsupported` without the viewer's `turned_clip` feature (0.14.8), and refused with any other action. `point_cloud_state` reports a turned box under `clip.turned` (origin, unit axes, plan angle, its own min, max and size) beside the level box round it; clip scenes the same.
- **`point_cloud_ortho_plane` view `clip`:** the active cloud's clip box (or `clouds[0]`'s), level or turned: the picture square to its front face (its own -y side, looking along its own +y), its width and height the extent and its depth the slab, unless `extent` or `depth` say otherwise. A box turned to a wall in the viewer gives that wall's elevation in one call. Needs Noble 3D Tools 0.9.49 (`__FrameClip`), refused `unsupported` without it.
- **Where.** `Handlers__PointCloud` (`na_clip_frame`; the Clip handler refuses `frame` off action box; `NA_ORTHO_VIEWS` gains clip; the Ortho Plane handler's `from_clip`); the registry (`point_cloud_clip`: `frame`, description 1225 characters; `point_cloud_ortho_plane`: view clip, description 2033 characters); `property_since` `point_cloud_clip.frame` and `point_cloud_ortho_plane.view=clip` at 1.0.35; AGENTS.md; the agent guide.
- **Versions.** `bridge_version` and `server.version` are `1.0.35`. 77 tools.
- **Verified offline:** ValidateApiUsage passed (77 tools; the Ortho module checked as a partner root); RunRubyChecks 55/55 files compile, BridgeCore 190 of 190; PythonServer 65 OK; `--check` 77 tools on 1.0.35; `node --check`. The viewer's turned clip box suite 20 of 20 and seam suite 87 of 87 (0.14.8); the ortho core 21 of 21 (two new checks: a box turned along Kann's east wall gives that wall's elevation frame, slab and extent; a level box gives a Front elevation; no box or an unknown cloud refused).
- **Not yet verified:** any of it live (no SketchUp was driven: Adam tests in SketchUp); the seam's `clip_box` with a frame and `view: clip` are proven by compile, the API check and their parts' suites, not called end to end.

### Validation Checklist
- [ ] Reload Plugin in the Point Cloud Viewer, Reload in Noble 3D Tools, then Reload Plugin Data in Na SketchUp MCP (or restart SketchUp): the MCP status dialog shows bridge 1.0.35.
- [ ] Restart the MCP client, then ask an agent to "turn the clip box along the east boundary wall": `point_cloud_clip {action: box, frame: {...}}` turns it; the Clipping tab shows the angle.
- [ ] Ask for "an ortho plane of the clip box": `point_cloud_ortho_plane {view: clip}` places the wall's elevation in front of the model.

## Na SketchUp MCP | Version 1.0.34 - 13-Nov-2026 - Point Cloud Ortho Planes (point_cloud_ortho_plane); image_place Fixed

- **What Adam asked for.** On Kann 64562 (the upper garden and its two boundary walls, a cloud derived from Google Earth) the route that worked was "Pointcloud -> Scaled 2D Image -> 2D Linework -> (Eventually 3D)": an aligned parallel camera, clip boxes, bigger and opaque points, a picture placed in the model as a plane, linework drawn over it. Image planes in the model "worked EXCELLENTLY for me to in model reference and check your workings". He agreed a tool for it (spec `85__Docs__AgentReference/Specs/Na__SketchUpMcp__Spec__PointCloudOrthoPlane__.md`) and decided: a textured face on white, in front of the geometry, turned clip boxes in the viewer, and a button on the Ortho tab. Then: "Build point_cloud_ortho_plane tool and Ortho button".
- **`point_cloud_ortho_plane` (new tool; 77 tools).** One call makes the scaled, square-on picture and places it:
  - **what it is square to:** `view` (top, bottom, front, back, left, right, through `origin`), `wall` (`a` and `b` along the face in plan and `look_from` on your side: the picture runs left to right as seen from there, `v` is the model's z) or `frame` (`origin`, `x_axis` = picture right, `y_axis` = picture up);
  - **`extent {u, v}`** from the origin (a wall's default: its length plus 500 each end, and as high as the cloud reaches, from a histogram's 1st and 99th percentiles plus 500), **`depth [behind, front]`**, the slab kept, as a turned clip box for this capture only (default 1000 each), **`resolution`** (default 10 mm a pixel);
  - **`fill`** (default true) sizes the dots so they meet: `ceil(1.3 x spacing / resolution)` pixels, the spacing read from the sparse quarter of the slab (the 25th percentile of points in 250 mm cells, so thin areas don't speckle); `dot_px` sets them by hand; `look` sets size, opacity and colour for this capture;
  - **zero trace:** the model is hidden inside an undo operation that is aborted, the camera is put back, the clouds' looks and clip boxes are never touched, and two crosses drawn on white prove the pixel map (`calibration_px`, refused above 1.0 px);
  - **the PNG** goes in the job's `01__ReferenceFiles/12__PointCloud__Orthos` (the first `NNNNN__` folder above the saved model; beside a loose model in `PointCloudOrthos`; the temp folder, with a warning, for an unsaved one) as `<Client>__PointCloudOrtho__NN__<View>__<name>__<res>mmPx__<dd-Mon-yyyy>.png`, never over a file (`save_path` to choose);
  - **the plane:** a textured face on white (`background: transparent` on request), edges hidden, facing the camera, in front of the model's geometry along the view (24 x 24 ray tests from the slab's front, existing `REF__DrawingPlane__` planes skipped, 100 mm clear, its depth rounded out to a whole 5 mm from the model origin), or on the frame itself (`plane {at: frame}`), plus `offset`; named `REF__DrawingPlane__<View>__PointCloudOrtho__<name>` (PlanView, UnderView, Front/Back/Left/RightElevation; Left faces -X) on `06__Drawings`, carrying the Ortho tab's `Na__Ortho__Capture` data, so its Export works on it; ONE undo step, "Point Cloud Ortho Plane". `place: false` writes the PNG only.
  - **reply:** the PNG, pixels, frame, the pixel map rule, camera, dot size, spacing, points drawn, pixels covered, `calibration_px`, `turned_clip`, the plane's name, depth and what it sits in front of.
- **One build path, two front doors.** The capture and placement live once, in Noble 3D Tools' Ortho module (`34__SourceCode__ToScaleOrthoTextureMaker/..._PointCloudOrtho__.rb`, `Na__ToScaleOrthoTextureMaker__PointCloudOrtho__Make`); the handler only reads lengths and forwards, and the Ortho tab's new Point Cloud Ortho Plane button (Noble 3D Tools 0.9.48) calls the same code. It needs Na Point Cloud Viewer 0.14.7 (`ortho` in its features: per-render turned clips and looks, and `spacing`), and refuses `unsupported` naming the version without it.
- **`image_place` fixed.** It handed its params, whose `path` is the image file, to `Na__Creation__Prepare`, which read `path` as an instance path and refused (`'path' must be an array, got String`), alone and in a batch. It now passes them without `path` to `Prepare` and `ApplyCommonProperties`, as `image_rectify` does. Found on Kann, where the wall planes had to be placed by `ruby_eval`.
- **Where.** `Handlers__PointCloud` (new region Ortho Plane: `Na__Handlers__PointCloud__OrthoPlane`, `na_ortho_*`; `NA_ORTHO_VIEWS`, `NA_ORTHO_DEPTH_MM`, `NA_ORTHO_WALL_MARGIN_MM`); `Handlers__Annotations` (`image_place`); the router and `NA_BATCH_FORBIDDEN` (Ruby and Python: the capture's aborted operation can't nest in a batch); the registry (description 1887 characters); ValidateApiUsage (`NA_ORTHO_ROOT`, the Ortho module checked as a partner root); the Python server test (77 tools); AGENTS.md; the agent guide; the spec.
- **Versions.** `bridge_version` and `server.version` are `1.0.34`. 77 tools. A new tool, so no `property_since` keys.
- **Verified offline:** ValidateApiUsage passed (77 tools, 286 dependencies; 2 Ortho module files checked, 12 defining); RunRubyChecks 55/55 files compile, BridgeCore 190 of 190; PythonServer 65 OK; `--check` 77 tools; `node --check`. The shared core's own suite 19 of 19 (Noble 3D Tools 0.9.48) and the viewer seam 87 of 87 (0.14.7).
- **Verified live** (a copy of Kann 64562 in its own window, the plugins reloaded there, closed afterwards):
  - **plan**, the hand-made upper garden plane's extent at 10 mm a pixel with its dot size (12.59 px): 1450 x 1900 px, pixel-identical to the hand-made `Kann__PointCloudOrtho__01` (correlation 1.0, mean difference 0.0); calibration 0.0 px;
  - **the east and west boundary walls** (`wall`, 3.76 degrees off the axes, depth [900, 700]): one render each, with a turned clip, matching the four-segment composites made by hand; Left and Right elevations named as Adam's face words; calibration 0.0 px;
  - **zero trace:** after four planes, the camera, scene, clip boxes and looks as before and no root left hidden; one Ctrl+Z removed only the last plane;
  - **the planes:** on `06__Drawings`, edges hidden, the texture 2900 x 1500 for 29 x 15 m, the `Na__Ortho__Capture` data read by the Ortho tab's Export;
  - **the 5 mm grid:** a plan plane first landed at z 16905.6 (rounded from the slab, not the model origin); fixed and rerun: z 16905.0.
- **Not yet verified:** Adam's window still runs bridge 1.0.33 until Reload Plugin Data; a fresh agent session's tool list (a running server keeps the list it started with); `image_place` live after the fix; a plane made with a group open.

### Validation Checklist
- [ ] Reload Plugin Data in Na Point Cloud Viewer, Noble 3D Tools and Na SketchUp MCP (or restart SketchUp): the MCP status dialog shows bridge 1.0.34.
- [ ] Restart the MCP client: `point_cloud_ortho_plane` is listed (77 tools).
- [ ] Ask an agent for a plan ortho of a cloud: `REF__DrawingPlane__PlanView__PointCloudOrtho__<name>` appears on `06__Drawings`, white, in front of the terrain, its PNG in the job's `01__ReferenceFiles\12__PointCloud__Orthos`.
- [ ] One Ctrl+Z removes the plane ("Point Cloud Ortho Plane") and nothing else; the clouds' clip boxes and looks are as they were.
- [ ] `image_place` places a PNG without the "'path' must be an array" refusal.

## Na SketchUp MCP | Version 1.0.33 - 12-Nov-2026 - Flatten a Photo onto a Rectangle (image_flatten)

- **What Adam asked for.** On Kann 64562 an agent began scaling a door off a site photo by eye, to find where its bottom was (the CAD elevation stops on a sloping cut). Adam stopped it: "build a MCP tool that allows you to flatten out images, so you know the width of the window opening so you can draw a rough theoretical rectangle, warp the window to suit and create a image mapped to a rectangle to draw over, similar to sketchups texture markers".
- **`image_flatten` (new tool; 76 tools).** SketchUp's free-pin Position Texture then Make Unique Texture, done by a tool:
  - `corners`: the rectangle's four corners in the photo (the texture pins), as viewers show it; `rectangle`: where they go (the origin corner, `x_axis`, `y_axis`, the known `width`, and `height` when known);
  - without `height`, it is solved from `points` (known positions with their pixels: `at` from the origin corner, or `world`) by least squares; with no points it is estimated from the corners' perspective (Zhang and He, 2007) and flagged as rough;
  - the photo's pixels are warped through the fitted homography into a new square-on PNG (`Na__PlanGeometry__WarpPixels`: bilinear, alpha 0 outside the photo), never written over: `save_path`, else the job folder's `01__ReferenceFiles/11__Photos__Flattened` (the first `NNNNN__` folder above the saved model), else `91__UserConfig__LocalOnly/PhotoPlanes`; named `<name>__<dd-Mon-yyyy>.png`;
  - placed as `REF__PhotoPlane__<name>`: one face over the rectangle plus `margin`, mapped plainly (front and back, four pins), its edges hidden, opacity 0.75, and the rectangle's outline in a group of its own (`Rectangle__<w>x<h>`); the image is never mirrored against the photo, and the face's front looks back at the camera;
  - reports the fit at every pin and point in pixels and on the plane, the height and where it came from (the perspective estimate and its focal length beside it), the output's pixel size and coverage, and SketchUp's own mapping read back through a UVHelper; the source, pins, rectangle and fit are kept on the group (`Na__SketchUpMcp__PhotoPlane`).
- **SketchUp facts found building it (2027, live):** `Sketchup::ImageRep#data` is top row first, BGR(A) on Windows; `load_file` reads PNG and JPEG but refuses WebP ("failed to load image"); it ignores a JPEG's EXIF orientation (a portrait phone photo loads 4000 x 3000), so the tool reads the orientation itself (`Na__PlanGeometry__JpegOrientation`) and turns upright pins back to raw pixels (`__UprightToRaw`); a pure-Ruby bilinear warp runs at about 1.4 s a megapixel, so the output is capped at 4 MP by default (`max_pixels`, up to 16 MP).
- **Where.** `Na__PlanGeometry` (new region Photo Flattening: `RectangleAspect`, `SolveRectangleHeight`, `JpegOrientation`, `UprightToRaw`, `WarpPixels`; `na_dot3`, `na_cross3`); `Handlers__PhotoReference` (`Na__Handlers__PhotoReference__Flatten` and its `na_flat_*` helpers); the registry; the router; the agent guide; AGENTS.md.
- **Versions.** `bridge_version` and `server.version` are `1.0.33`. 76 tools. A new tool, so no `property_since` keys.
- **Verified offline:** ValidateApiUsage passed (76 tools, 280 dependencies); RunRubyChecks 55/55 files compile, BridgeCore 190 of 190 (11 new: a rectangle's proportions in perspective recovered to 1e-6 with its focal length; a square-on view keeps the side ratio; crossed corners caught; an unknown height solved to under 0.01 from four points; an identity warp copies, a warp off the photo is transparent, half a pixel blends two; EXIF orientation in both byte orders, none, and upright-to-raw for orientations 3, 6 and 8); PythonServer 65 OK (tool count 76); `--check` 76 tools.
- **Verified live** (a copy of Kann 64562 in its own window, zero-trace trials, closed afterwards): the rear door under the oriel from the 4000 x 3000 site photo (ultra-wide, the door near its edge), 4 corners and 12 glazing bar crossings from the CAD: height solved 2765.8 (threshold 2725.2), fit 0.94 px rms, worst 7.1 mm on the plane; output 396 x 905 px at 3.4 mm a pixel; SketchUp's mapping 0.0 px off; the CAD's yellow linework sits on the photo's bars. Given height (2765) and perspective only (2468.1, 11 % short: weak perspective on a narrow door near the edge of an ultra-wide photo); the default folder with no job folder; WebP, crossed corners and an existing `save_path` refused with the fix named. Coordinate matrix: built inside a group moved and rotated, nested three deep with a non-uniform scale, the face and outline land on the same world corners as at the root (to 0.01 mm).
- **Verified live in Kann itself** (after Reload Plugin Data in Adam's window, one batch, one undo step "Door under the oriel: flattened photo and remainder linework"): from the original JPEG (EXIF orientation 6, handled) the same fit as the trial (height 2765.8, 0.94 px rms, mapping 0.0 px); the PNG written to `64562__Kann__Whitecard/01__ReferenceFiles/11__Photos__Flattened/Front__DoorUnderOriel__12-Nov-2026.png`; the door's remainder drawn over it in red (`SUB__LineworkDetailing__Front__DoorUnderOriel`, 30 edges meeting the CAD's lines where its cut stops). After the run the saved path's slashes were made consistent (`na_flat_job_folder`), live at the next reload.
- **Not yet verified:** a fresh agent session's tool list (a running server keeps the list it started with; `su_bridge.py call image_flatten` reaches the bridge meanwhile).

### Validation Checklist
- [ ] Extensions > Na SketchUp MCP > Reload Plugin Data: the status dialog shows bridge 1.0.33.
- [ ] Restart the MCP client: `image_flatten` is listed (76 tools).
- [ ] In Kann, `REF__PhotoPlane__Front__DoorUnderOriel` shows the door square-on behind the yellow CAD lines; its PNG is in `01__ReferenceFiles\11__Photos__Flattened`.
- [ ] Right-click the photo plane > Texture > Position: the four pins sit on the image's corners (a plain mapping, not distorted).
- [ ] One Ctrl+Z removes the photo plane ("MCP: Flatten Photo onto a Rectangle").

## Na SketchUp MCP | Version 1.0.32 - 12-Nov-2026 - Agent Outliner: Group by Category for Agents (agent_outliner category_tree)

- **What Adam asked for.** After the Agent Outliner's new Group by Category view ("Create a group by category that appears the same as the group by tag so coloured regions"), asked whether agents should read it too: "Yes, add it".
- **`agent_outliner` gains `category_tree`** (Agent Outliner 0.1.18 does the work in its seam, `Na__Payloads.Na__Payload__CategoryTree`):
  - the view's structure: each naming category from Adam's Configure tab holds its prefixes, both in his Configure order; each prefix a card of the objects whose names start with it, as trees; No Standard Name last; a prefix no longer in Configure under Other; Elevation Faces never (a face is a segment, not a prefix);
  - Tree by Tag's rules with the prefix in place of the tag: an object heads its prefix's card unless something above it carries the same prefix; No Standard Name lists only top-level unnamed objects; a child with another prefix carries its own `prefix` and heads that card too;
  - each card: prefix, label, category, colour, meaning, `objects_named`, `top_objects`, `items`; each object as in `tag_tree`;
  - `prefix` reads one card (any case, a trailing `__` allowed, "No Standard Name" for the unnamed card), `depth` 0 to 8 (default 1, or 3 with `prefix`), `limit`.
- **Where.** The registry (`agent_outliner`: the action, `prefix`, `depth` now says both views; a description clause, 2015 characters), `property_since` (`agent_outliner.action=category_tree`, `.prefix` at 1.0.32), the handler's `NA_READ_ACTIONS`, the agent guide.
- **Versions.** `bridge_version` and `server.version` are `1.0.32`. 75 tools.
- **Verified offline:** BridgeCore 179 of 179 (the registry offers exactly the handler's actions); PythonServer 65 OK (the action, `prefix`, the description length asserted); ValidateApiUsage passed; the Agent Outliner suite's 9 `category_tree` checks and 4 deliberate faults (its own devlog, 0.1.18).
- **Not yet verified live.** Reload Plugin Data in Noble 3D Tools and in the MCP, then a fresh agent session (a running server keeps the tool list it started with).

## Na SketchUp MCP | Version 1.0.31 - 12-Nov-2026 - Agent Outliner: Tree by Tag for Agents (agent_outliner tag_tree)

- **What Adam asked for.** With a screenshot of the Agent Outliner's new Tree by Tag view on Corrett 1.0.1: "Update the MCP tools and the 3D Modeling expert skill to ensure agents can also reference and see this and this structure as i belove this is a powerful way to categorise and group things".
- **`agent_outliner` gains `tag_tree`** (Agent Outliner 0.1.17 does the work in its seam, `Na__Payloads.Na__Payload__TagTree`):
  - the same structure as the view: tag folders (nested ones nest), then tags, then each tag's objects as trees; levels by name, Untagged first, tags with no objects left out;
  - an object heads its tag's card unless something above it carries the same tag; Untagged lists only top-level untagged objects (an untagged part of a tagged group is listed inside that group); a child on another tag carries its own `tag` and heads that tag's card too;
  - each card: tag, label, colour, shown, folder, `objects_on_tag`, `top_objects`, `items`; each object: id, name, type, `tag` (only when on another tag), `hidden`, `within` (where a card's top object sits), `children`, `inside` (a count past `depth`), `more`;
  - `tag` reads one card (any case; Untagged for the untagged card), `depth` 0 to 8 (default 1, or 3 with `tag`), `limit` objects in all (default 300); `listed` and `truncated` say what was cut.
- **Where.** The registry (`agent_outliner`: the action, `tag` and `depth`, a shorter description line for tags and pictures to stay under 2048 characters), `property_since` (`agent_outliner.action=tag_tree`, `.tag`, `.depth` at 1.0.31), the handler's `NA_READ_ACTIONS`, the agent guide (the table and "Start a job from Adam's notes").
- **Versions.** `bridge_version` and `server.version` are `1.0.31`. 75 tools.
- **Verified offline:** BridgeCore 179 of 179 (the registry offers exactly the handler's actions); PythonServer 65 OK (the action, `tag` and `depth` asserted in `test_agent_outliner_tools`); ValidateApiUsage passed; the Agent Outliner suite's 10 `tag_tree` checks and 4 deliberate faults (its own devlog, 0.1.17).
- **Not yet verified live.** Reload Plugin Data in Noble 3D Tools and in the MCP, then a fresh agent session (a running server keeps the tool list it started with).

## Na SketchUp MCP | Version 1.0.30 - 12-Nov-2026 - Sketch and Site Tools: Seven New Tools So a Site Photo Never Becomes a Spec

- **What Adam asked for.** After the Corrett 64610 planting bed failed ("You failed, and badly": an agent spent three rounds turning a drone photo into a bed, and he redrew it himself in twelve minutes as plain parallel offsets of his terrace edge): "Build all of the Proposed MCP Tools and update your skills to intercept earlier on. Precision IS need on CAD / SketchUp Reference Geom given / Photoplanes etc but if I give a site photo its just a reference and the agent must ask for more early on rather than trying to be too surgical on a site photograph." The six tools came from the job's audit (the 3D skill's `learning/retrospectives/2026-11-12__Corrett-64610__PlantingBed__Failure.md`).
- **The seven tools (68 -> 75):**
  - `sketch_read`: Adam draws rough lines and notes and selects them; the agent gets them as world polylines split into straight runs and fitted arcs, a `clean_path` resampled to his segment budget, and the numbers in his notes ("1100", "1.1m", "150 wall") with the line each sits beside. Groups are read into at any depth.
  - `input_pick`: Adam clicks points in SketchUp with full inference (a plain SketchUp tool: red rubber band, Backspace, Enter or double-click, Esc); `round_to` snaps to his 5 mm grid. `wait` is polled by the server.
  - `proposal_preview`: the gate. A red 2D proposal (`PROPOSAL__<name>` at the root, labels for the numbers, `z` to lift it above the paving), a top-view picture, the question posted beside it in his Agent Outliner with the picture, `wait` until he answers there, `status`, `clear`, `list`.
  - `geometry_offset_band`: a rule into geometry in one call. Bands at parallel offsets from a path (`path_points`, or `path_ids` for one drawn line): solids (`hollow` ring walls, `end_inset`), or lines (`line_only`); ends square or on `start_line` / `end_line`; arcs offset radially so bands stay concentric; softened, edge-painted, and every solid manifold or nothing is built.
  - `model_snapshot` / `model_diff`: record objects (bounds, volume, counts, edge and face material tallies, plan footprint by level, children) and measure two versions against each other: plan overlap (IoU), outline distance, bounds moved, volume, which edge colours changed; children paired by name, then by overlap. Live or from a saved snapshot of another window or moment.
  - `image_rectify`: a site photo laid flat on the ground (or any plane) by a homography from four or more pixel/model pairs, for context only, with the fit in pixels and in ground distance.
- **Where the code is.**
  - `06__Plugin__BridgeHelpers/...PlanGeometry__.rb` (`Na__PlanGeometry`): all plan maths, pure Ruby on plain arrays, so the offline suite checks it.
  - `10__BridgeHandlers/...SketchIntake__.rb`, `...OffsetBand__.rb`, `...ModelDiff__.rb`, `...PhotoReference__.rb`; routes and `NA_BATCH_FORBIDDEN` (input_pick, proposal_preview) in the CommandRouter; requires in CoreAppLoaders.
  - `ToolRunner.na_wait`: `input_pick` / `proposal_preview` `wait` polls the bridge every 0.5 s / 2 s until done, an Agent Outliner notice, or `wait_s`. Never inside SketchUp.
- **Found and fixed while testing.**
  - Whole-number input fell into Ruby integer division (a 1,000 square read as 0.8 m2): every vector helper returns floats.
  - A split could leave an arc's last facet plus the tangent line after it as one 17.8 m arc within 15 mm: an arc must now have even spacing (no segment over three times the median). A regression check bites when the rule is removed.
  - Rounded `clean_path` points 0.1 mm apart made SketchUp refuse the face ("Duplicate points"): paths and outlines drop points closer than 0.5 mm / 0.05 mm.
  - `Group#volume` is in the parent's units: a band inside a scaled group now reports world volume.
- **Versions.** `bridge_version` and `server.version` are `1.0.30`. 75 tools. New tools, not new parameters, so no `property_since` keys.
- **Verified offline:**
  - ValidateApiUsage passed (75 tools, 273 dependencies, 55 Ruby files).
  - BridgeCore 179 of 179 (30 new Plan Geometry checks: chaining and snap, circle and run fitting, the budget, clean paths, mitred and radial offsets, caps, insets, slanted and far end lines, refusals, rings, self-crossing, homography and inverse, clipping, footprint overlap with holes, outline distance).
  - PythonServer 65 OK (4 new: the pick wait polls with `result` until done and never sends `wait_s` to SketchUp; it gives up at `wait_s`; the proposal wait returns on Adam's answer; both are refused in a batch). `--check` 75 tools. `node --check` passed.
- **Verified live (a copy of Corrett 1.0.1 and a blank template, each in its own window, closed after):**
  - `geometry_offset_band` along Adam's terrace edge, ends on y 19438 and x 11790, wall `0-1270 hollow 150`, bed `150-1120 end_inset 150`, lawn line at 2300, rebuilt his redraw: wall 531 L (his 524), bed 874.4 L (his 873.5); `model_diff` plan overlap 98 %, outlines median 2 mm apart (132 mm at most, where his ring narrows at the east end).
  - The same bands built at the root and inside a moved, rotated, non-uniformly scaled group three deep: identical world vertices (404 of 404, 0.0 mm) and volumes.
  - `sketch_read` of lines drawn inside that group: arc centre (20000, 5000), radius 3000.0, sweep 90.0, then the 2,000 straight; a freehand arc drawn at 4,500 +/- 6 read as 4,498.6; the note "lawn 1100 beyond" gave 1100 and its nearest line; a dimension gave its world length 1100 (its text, measured in the scaled group, says 608).
  - `proposal_preview` with a rotated group open landed on its world points; `ask` posted the question and picture in the Agent Outliner; a reply written through the Outliner's own `Na__Notes__Comment` (by: user) was picked up by the server's real `na_wait` 4.2 s later.
  - `input_pick`: two clicks through the tool's own InputPoint picking at real screen positions, Enter: points back, rounded to 5, Select tool restored; Esc: "cancelled".
  - `image_rectify` of the Corrett drone photo on the terrace plane (12 pairs projected through the camera fitted for the job): fit 0.0 px, SketchUp's mapping read back through a UVHelper 0.0 px off: four pins give a true perspective mapping. The photo's bed and bridge sit under Adam's ring.
  - Refusals read right: two lines given as `path_ids`, `hollow` on a closed path, an offset folding inside a tight curve.
- **What offline cannot prove:** Adam's real clicking and typing in `input_pick` (simulated through the tool's own callbacks), and his Agent Outliner reply typed in the dialog (simulated through its note writer).

### Validation Checklist

- [ ] In each SketchUp window: Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.30), then restart the MCP server in Claude (the new wait loop is server code).
- [ ] Draw a rough line and a note ("1100 bed") anywhere, select both, ask an agent to `sketch_read` them: it should say the line's runs and 1100 back to you.
- [ ] Ask an agent to `input_pick` two points: click them (Backspace, Enter, Esc all work), and it should have them.
- [ ] Ask an agent for a `proposal_preview` with a question: answer it beside the PROPOSAL__ object in the Agent Outliner, and the agent should carry on.

## Na SketchUp MCP | Version 1.0.29 - 11-Nov-2026 - Agent Outliner: Sessions Started Before the Update Hear Adam Too

- **What happened.** At 13:58 Adam reloaded Telfer-Smith (bridge 1.0.28, Agent Outliner 0.1.9), wrote "Can you see now? if so send screenshot" and pressed Send. The status line said "Sent: agents working in this window see it on their next SketchUp call. Last agent call 13:57:24", but nobody answered. "Nope nothing". Two causes:
  - **No agent was calling SketchUp.** The notice rides on an agent's next call, and an MCP server cannot wake an idle Claude session. The "last agent call" was the bridge starting (`bridge_start`). The fix is in the Agent Outliner (0.1.10) and the 3D skill's watcher.
  - **Every running session had the old server.** A Claude session started before 1.0.28 runs the old ToolRunner, which drops the `outliner` key. A busy agent would not have seen it either until its client restarted.
- **The fix here: a copy for older servers.** From 1.0.29 the server says in every request that it shows the notice itself (`features: ["outliner"]`, `BridgeClient`).
  - For a request without that, the router (`na_with_notice(response, command, ctx, request)`) also adds the notice as one warning line, which every server already passes on. On an error it goes into the error's details.
  - The line comes from `Na__Handlers__AgentOutliner__NoticeLine`, e.g. `Adam WROTE TO YOU in the Agent Outliner (3 waiting, model chat, 2 min): "Can you see now? ..." Read it before your next change: agent_outliner {action: "inbox"}; then reply or acknowledge.`
  - So once a window's bridge is reloaded, every session working there hears him on its next call, with no client restart. A 1.0.29 server gets it once, first in the JSON, as before.
- **Answered in Telfer.** A read-only check of Telfer (pid 856288, bridge 1.0.28) showed the notice on the raw response: 3 waiting, his 13:58 message first. A screenshot of his current view went to his Model Chat as a `comment` (not `reply`, so his 13:31 lantern instruction stays unread for the orangery session).
- **Versions.** `bridge_version` and `server.version` are `1.0.29`. Still 68 tools.
- **Validation:**
  - ValidateApiUsage passed.
  - BridgeCore 149 of 149 (3 new: the warning line and error details for a request without features; once only for one with them; the line's wording).
  - PythonServer 61 OK (1 new: requests carry `features: ["outliner"]`).
  - `--check` 68 tools; `node --check` passed.
  - The Agent Outliner's suite 254 of 254, and 18 of 18 deliberate faults caught.
- **Live, in a throwaway template window (pid 863908, closed after):**
  - a watcher (`outliner_watch.py --who "Claude (wake test)"`) was running when a message was sent through the dialog's route. Send said "Sent: the agent working here sees it on its next SketchUp call (last call 14:05:08); 1 waiting agent (Claude (wake test)) wakes now.", and the watcher ended, re-invoking this session;
  - **this session's own MCP server, still 1.0.27,** showed it in `sketchup_status` as `"warnings": ["Adam WROTE TO YOU in the Agent Outliner (1 waiting, model chat, just now): \"Wake test: can you see this?\" ..."]`;
  - the 1.0.29 server had it first in the JSON and no warning copy;
  - `acknowledge` cleared it.

### Validation Checklist

- [ ] In each SketchUp window: Noble 3D Tools > Reload Plugin Data (Agent Outliner 0.1.10), then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.29). Agents already running then hear you on their next call; no client restart is needed.
- [ ] Send while no agent is working: the line says "no agent is working here ... or watching" (amber), so you know to prod one in Claude.
- [ ] Ask an agent to leave its inbox watcher running when it stops, then Send. The line says "1 waiting agent (Claude (...)) wakes now", and the agent answers.

## Na SketchUp MCP | Version 1.0.28 - 11-Nov-2026 - Agent Outliner: Send Reaches the Agents Working in the Window

- **What Adam asked for.** "Should the Send button in the plugin not do that?", after his 13:15 model chat message on Telfer-Smith 64481 waited unread while the agent made about 15 SketchUp calls. The chat was pull-only: an agent heard him only when it thought to call `agent_outliner`. Then: "Add the ability for Claude to share images back to me ... may require a second cache folder for incoming images". The dialog's side is Agent Outliner 0.1.9 (Noble 3D Tools 0.9.41).
- **The waiting notice.** While anything in the Agent Outliner waits for an agent (Adam's comment, a For Agent / Question / Check This flag), every tool result carries `outliner`:
  - `waiting` (how many), `from`, `at`, `ago`, `where` ("model chat" or "<name> (id N)"), `text` (the latest message, first 120 characters), `pictures` and `threads` when there are any, `kind` for a flag;
  - `read`: `agent_outliner {action: "inbox"}`, and a `note` saying to read it before the next change, then reply or acknowledge.
  - It goes **first** in the result's JSON, so an agent reads it before the result and the 45,000 character cap never cuts it; on an error it is the last line, `Outliner: {...}`. `sketchup_status` and `batch_execute` carry it too.
  - **Silent when nothing waits**, and never on `ping` or `api_probe`. A reply or `acknowledge` ends it at once (the edit's own result already has none). So does undo of his message.
- **Cheap.** The Agent Outliner works it out (`Na__AgentOutliner__McpNotice`, cached per model) only when a note is written, an agent acknowledges, undo, redo or an abort happens, the standards are saved, or an object it counted is gone. Measured live: 8 microseconds a call from the cache; 1.7 ms to work it out again in a model of 3,001 objects.
- **Where:**
  - `Handlers__AgentOutliner`: `Na__Handlers__AgentOutliner__Notice(model)` forwards to the seam. nil without the Agent Outliner, with one older than 0.1.9, or on any fault: no notice, never an error;
  - `CommandRouter`: `na_with_notice` puts it on every response, the two error paths included;
  - `ToolRunner`: `na_with_notice` / `na_notice` put it first, and `na_error_result(notice:)` as the last line.
  - **Both directions stay compatible:** a bridge before 1.0.28 sends no `outliner`, so nothing is added; a server before 1.0.28 ignores the key.
- **Pictures back to Adam.** `agent_outliner_edit comment` / `reply` with `images` (since 1.0.26) now copy into their own folder, `ChatFromAgents`, named `agt_...`, beside his `ChatCache`. The description says to save a `view_capture` with `save_path` first: the server deletes an unsaved capture once it is inlined.
- **Versions.** `bridge_version` and `server.version` are `1.0.28`. Still 68 tools; no new parameter, so no `property_since` key.
- **Validation:**
  - `ValidateApiUsage` passed (the Agent Outliner seam checked).
  - `RunRubyChecks`: 50 of 50 compile. BridgeCore 146 of 146, 8 new: no Agent Outliner, no notice; the seam's answer passed on; an empty answer, a fault or a seam without `McpNotice` (0.1.8) gives none; `na_with_notice` on a tool but not on ping or api_probe; an error response through `Dispatch` carries it, ping does not.
  - PythonServer: 60 OK, 4 new: the notice leads entity_query, sketchup_status and batch_execute results; it ends an error; it survives the text cap; an older bridge gives none and no error.
  - `--check`: 68 tools at 1.0.28. `node --check` passed.
  - The Agent Outliner's suite: 249 of 249, and 16 of 16 deliberate faults caught.
- **Live, in a throwaway window** (a copy of the Simple template, pid 754708, opened and closed by the session; never Adam's models):
  - both Reload Plugin Data;
  - an empty model: no notice;
  - a message sent through the dialog's own `comment` route: Send said "Sent: agents working in this window see it on their next SketchUp call. Last agent call 13:49:44." The next `model_info` led with the notice, and an `entity_get` error ended with it;
  - `outliner_watch.py` woke on it;
  - a `view_capture` sent back with `reply`: it landed as `ChatFromAgents/agt_20261111_135145_5413.png`, and the reply cleared the notice;
  - `acknowledge` cleared a second message; `model_undo` cleared a third.
  - All through this folder's 1.0.28 server over stdio.
- **Seen, not caused by this change:** that `view_capture` of a 640 x 400 view took 70.0 s inside SketchUp (its own log line: a new window drawn in the background). The next connection was reset once (`connection_lost` during the `property_since` ping), then every call worked.

### Validation Checklist

- [ ] Restart the MCP client (Claude Code) in each session, so its server is 1.0.28 (`sketchup_status` shows `"version":"1.0.28"`).
- [ ] In each SketchUp window: Noble 3D Tools > Reload Plugin Data (Agent Outliner 0.1.9), then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.28). The Telfer window is still on 1.0.24.
- [ ] Type in the Model Chat while an agent is modelling, and press Send. The status reads "Sent: agents working in this window see it on their next SketchUp call", and the agent should mention your message within a call or two.
- [ ] Ask an agent for a screenshot in the chat: the picture appears in the Chat tab, and Settings lists the "Pictures agents sent" folder.

## Na SketchUp MCP | Version 1.0.27 - 11-Nov-2026 - Entity Studio: Every Window, Door and Cabinet

- **What Adam asked for:** "the ultimate MCP to allow agents to interface with the tool and to create, edit and maintain parametric external doors, windows, cabinets etc using the tools available ... making sure everything in the plugin is exposed to agents". The plugin side is Element Assembly Studio Pro 2.6.0: its dialog and this MCP now share one build pipeline per system.
- **entity_studio (read).** New actions:
  - `parameters` (type: every setting the dialog shows, with range, options, start value, section and what it needs; generated from the dialog's own control files);
  - `elements` (every placed element at any depth);
  - `openings` (wall_id: every opening in a wall, left to right seen from outside, with the points the opening tools would pick; `outside` / `outside_point`, `path`);
  - `assets` (handles, architraves, hinges, cabinet handles and legs, sash horns, window boards, finishes, edge colours).
  - `inspect` covers every product and shows the values that differ from a new one; `list_presets` takes `type` and `archived`.
- **entity_studio_edit.** Covers windows (casement, sash), all four exterior doors, interior doors and cabinets (base, drawers, wall, tall, wardrobe).
  - **build:** `type` and/or `preset`, into `opening` {wall_id, index} or {point_a, point_b, point_d}, sized as Measure Opening would (`fit`); or at `position` + `direction`; cabinets on a `run` + `run_offset`. Also `name` and `dry_run`.
  - **update:** values, preset with the size kept, `reset`, refit to an opening; returns the changed values.
  - **New actions:** `rename`, `export_dxf` (`file`, `overwrite`), `update_preset`, `archive_preset`, `restore_preset`. `open_dialog` takes `instance_id`.
  - **Values:** checked against the dialog's own ranges, options and build rules, refused (never clamped) with every problem named.
- **The handler** resolves the wall with `Na__Coordinates__ReportedToWorld` (container path + the wall), so moved, rotated, nested, scaled and open walls all read true. It also converts points and `run_offset` from the call's units.
- **Where:**
  - `ToolRegistry` (both tools rewritten; 32 `property_since` keys at 1.0.27);
  - `Handlers__EntityStudio`;
  - `PythonServer` tests (2 new: an older bridge is refused the additions with the fix, the current one takes them);
  - `AGENTS.md` and `AgentGuide`.
  - The rules live in the plugin's seam (`60__System__McpOperations`, now 7 files). Still 68 tools.
- **Versions.** `bridge_version` and `server.version` are `1.0.27`.
- **Validation:**
  - ValidateApiUsage passed: 7 Element Assembly Studio seam files, 137 defining.
  - RunRubyChecks: 50 of 50 compile; BridgeCore 138 of 138.
  - PythonServer: 56 OK.
  - `--check`: 68 tools at 1.0.27.
  - Live, on the plugin's testbed through `su_bridge.py`: every product built into its opening, updated, renamed and inspected, presets in a sandbox, DXF, refusals. See the plugin's V2.6.0 devlog.

### Validation Checklist

- [ ] Restart the MCP client (Claude Code) so the server knows the new actions and parameters.
- [ ] In SketchUp: Element Assembly Studio Reload Scripts (close and reopen its dialog), then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.27).
- [ ] Ask an agent to list a wall's openings (`entity_studio openings`) and put a casement into one; one Ctrl+Z removes it.
- [ ] Ask it to change a setting on a placed door (`entity_studio_edit update`) and open the dialog on it (`open_dialog`, instance_id).

## Na SketchUp MCP | Version 1.0.26 - 11-Nov-2026 - Agent Outliner: Pictures in the Chat

- **What Adam asked for:** "Add a dedicated Chat Tab which charts the ongoing conversation in a typical chatbot interface and shows all active agents chats associated with the current model. ensure pasting images is possible". The dialog's side is Agent Outliner 0.1.6 (Noble 3D Tools 0.9.38).
- **Reading:** a thread entry may carry `images`: each with `file`, `w`, `h`, `bytes`, `name`, and for agents `path` (his chat folder on this PC) and `exists`. An agent opens the path with its own image reader to see the screenshot he pasted. `threads` lines count `images` and list the `agents` who wrote.
- **Writing:** `agent_outliner_edit comment` / `reply` take `images`, absolute paths of picture files (PNG, JPEG, GIF or WebP; 15 MB each; 8 at most). They are checked and copied into the chat folder before anything is written, so a bad file refuses the call and leaves the model alone. `text` may be left out when pictures are given.
- **Sign every entry** (`author`): the Chat tab lists each agent by that name, with its chats and when it last wrote.
- **Where:** `ToolRegistry` (`images`, one `property_since` key, both descriptions), `AgentGuide` (an example and the map row). The work is in the seam (`Na__ChatCache`, `na_import_images`). Still 68 tools.
- **Versions.** `bridge_version` and `server.version` are `1.0.26`.
- **Validation.** BridgeCore 138 of 138 (1 new: `images` in the schema and `property_since`); PythonServer 54 OK; ValidateApiUsage passed; `--check` 68 tools at 1.0.26. The seam's suite: 197 of 197, with an agent's picture copied and its bad files refused. Not yet called live.

### Validation Checklist

- [ ] Restart the MCP client (Claude Code) so the server knows `images`.
- [ ] In SketchUp: Noble 3D Tools Reload Plugin Data, then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.26).
- [ ] Paste a screenshot into the Model Chat and ask an agent what it shows (it reads the path through `agent_outliner thread` with `model: true`).
- [ ] Ask an agent to reply with a `view_capture` picture: it appears in the chat.

## Na SketchUp MCP | Version 1.0.25 - 11-Nov-2026 - Agent Outliner: Every Tag, and Putting Objects on One

- **What Adam asked for:** "Create an effective efficient system for changing the tag of a item or a selection of items and ensure tagging is easily exposed to agents too." The dialog's side is Agent Outliner 0.1.5 (Noble 3D Tools 0.9.37): a Tag picker.
- **For agents:**
  - `agent_outliner tags` lists every tag: name, colour, shown (its folders too), folder path, and how many groups, components, images and section planes are on it, plus the untagged count.
  - `agent_outliner_edit tag` puts objects on one tag (`ids`, `tag`; "Untagged" or "" for none) as one "MCP: Agent Outliner Edit" step. A missing tag is refused `not_found` with the model's tags named; `create: true` makes it in the same step. Already there: no undo step.
- **Where:** `ToolRegistry` (two enum values, `tag` and `create`, four `property_since` keys at 1.0.25, two `api` entries), the handler's action lists, `AgentGuide` (map row, two example calls). The work is in the seam (`06__McpOperations`, `EntityActions.Na__Actions__SetTag`). Still 68 tools.
- **Versions.** `bridge_version` and `server.version` are `1.0.25`.
- **Validation.** BridgeCore 137 of 137 (1 new: the four `property_since` keys and the two parameters); PythonServer 54 OK (the new enum values and parameters asserted); ValidateApiUsage passed (the Agent Outliner seam's 2 files, 17 defining); `--check` 68 tools at 1.0.25. The seam's own suite: 171 of 171. Not yet called live.

### Validation Checklist

- [ ] Restart the MCP client (Claude Code) so the server knows `tags` and `tag`.
- [ ] In SketchUp: Noble 3D Tools Reload Plugin Data, then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.25).
- [ ] Ask an agent "which tags are in the model?" (`agent_outliner tags`), then to move two objects onto a tag; one Ctrl+Z takes the move back.

## Na SketchUp MCP | Version 1.0.24 - 11-Nov-2026 - Profile Path Tracer: Read, Edit and Library Tools

- **What Adam asked for** (Brown 60795, after the masonry orangery): "ALWAYS use [Na Profile Path Tracer] for elements like entabeture extrusion, wall cappings, cornices, covings, skirtings, windowboards, and anything else requiring a standardised profile ... create a new MCP subfolder in the plugin with ALL TOOLS POSSIBLE to allow you to interface with the plugin and to create, edit, make new profile presets etc." The tracer paints and smooths the edges itself, keeps the path and the profile on the trace, and lets him refine either in its editors. Use the closest library profile; he decides case by case what goes into the library.
- **The seam lives in the tracer** (1.6.17, `02__Src__AppModules/60__System__McpOperations`, four files), entry points `Na__ProfileTools__ProfilePathTracer::Na__McpOperations.Na__ProfileTracer__McpRead` / `McpEdit` / `McpLibrary`, and `Na__ProfileTracer__McpActions` for the action lists. The new handler (`Handlers__ProfileTracer__.rb`) checks the action, drops `null` keys and resolves only what the MCP can: `path` into world points, `path_edge_ids` into world segments (a curve's edge brings the whole curve, a group its own edges), `parent_id` into the container (entities and reported-to-world), `wrapper.origin`, `profile_face_id`; and it hands the seam two resolvers, `world_of` and `path_of`, built on `Na__Coordinates`. Without the tracer every tool refuses and names the fix.
- **Three tools, split by risk** (68 tools):
  - `profile_tracer` (read-only): `status`, `profiles` (query; `near {width, height}` ranks the closest sizes), `profile` (outline [[y, z]], arcs, edge colours, JSON; `profile_edit` previews a reshape), `traces`, `trace` (the world path as Edit Path draws it), `check_path`.
  - `profile_tracer_edit`: `create` (profile from `profile_key`, `profile_from` a trace, `profile_outline`, `profile_json` or `profile_face_id`; `profile_edit` scale / size / stretch / flip / datum into a local profile; `reverse`, `rotation_step`, `toggles`, `origin_offset`, offsets; `parent_id`; `wrapper` makes Adam's `SUB__...` group with the reference path edges, `reference_path_material` paints them), `set_path`, `set_placement`, `swap_profile`, `set_local_profile`, `revert_local`, `regenerate`, `recreate` (the only way to change reverse), `rename`, `delete`, `open_dialog`, `reload`.
  - `profile_tracer_library` (files only): `save_new`, `overwrite`, `set_meta`, `rename_file`, `redatum`, `flip`, `delete`. `overwrite` and `delete` need `confirm` = the key; `delete` sets the file aside as `.deleted__<time>` unless `permanent: true`.
- **One undo step, and batchable.** `profile_tracer_edit` has `"operation": false` and opens "MCP: Profile Tracer Edit (<action>)" itself through `Na__CommandRouter__WithOperation`, so inside `batch_execute` it joins the batch's step. That needed the tracer's engines to stop opening their own operations: `wrap_in_operation:` keywords (1.6.17) on the build, the rebuild, the swap and the local-profile writers, each defaulting to the dialog's behaviour. `open_dialog` and `reload` open no step; `reload` is refused inside a batch. `profile_tracer_library` is in `NA_BATCH_FORBIDDEN`.
- **Where the work is done.** `10__BridgeHandlers/Na__SketchUpMcp__Handlers__ProfileTracer__.rb` (new); `CommandRouter` (three routes, one batch refusal); `CoreAppLoaders` (one require); `ToolRegistry` (three tools, `server.version`); `AppConfig` (`bridge_version`); `ValidateApiUsage` (the tracer as a checked partner); `BridgeCore` and `PythonServer` tests; AGENTS.md (the seam); the Agent Guide (tool map).
- **Versions.** `bridge_version` and `server.version` are `1.0.24`. 68 tools.
- **Validation.**
  - `ValidateApiUsage` passes: 68 tools, 245 API dependencies; 4 tracer seam files checked like the bridge, 46 defining.
  - `RunRubyChecks`: 50 of 50 compile; `BridgeCore` 136 (15 new: the refusal without the tracer, actions refused before the seam, world points from one run or several, routes and the batch rule, the registry's lists equal to the handler's and the real seam's, read-only mode, `reload` refused in a batch, a seam refusal carried through, and the seam's own edge chaining, branch splitting, stretch and scale maths).
  - `PythonServer` 54 (1 new); `--check` 68 tools; `node --check` passes.
  - **Live in Brown (pid 549572)**, after both reloads: every read action; a zero-trace trial of 14 edit steps (create into the live walls with a wrapper and Adam's local profile, then set_placement, set_local_profile with a stretch, set_path, revert_local, swap_profile, regenerate, recreate with reverse off, rename, traces, delete), all rolled back; every library action on a throwaway profile, then removed. The real build: one batch, one undo step "MCP: Brown Scheme-3: parapet capping by Profile Path Tracer", 0.52 s. The capping is identical to Adam's REFERENCE CAPPING HERE trace, 10 m lower: bounds, 0.8989339 m3, 159 faces, 369 edges, 71 L20 + 298 L40.
  - **Found and fixed live:** a library code ending in `__` slipped past the "already in the library" check (the plugin's cleaner trims it), and wrote a second file beside the profile it copied (removed). New codes now clash with any key that cleans to the same code.

### Validation Checklist

- [ ] Restart the MCP client (Claude Code) so the server lists 68 tools.
- [ ] In each SketchUp window: the Profile Path Tracer's Reload Plugin Files (Settings tab), then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.24). A restart does both.
- [ ] Select a trace, open the tracer, Draw Profile > From Model: Live is on straight away (the tracer's own 1.6.17 change).
- [ ] Ask an agent for a skirting along a few edges: it should pick a library profile with `profile_tracer profiles`, build it with `profile_tracer_edit create`, and one Ctrl+Z should take it away.

## Na SketchUp MCP | Version 1.0.23 - 10-Nov-2026 - Agent Outliner: Every Flag, Every Thread, Strip, and a History That Saves

- **What was asked.** From the Brown 60795 session: investigate Adam's Agent Outliner, build every MCP tool it still needs (read: summary, flags, threads, names; write: flags, threads, standard names), each write one undo step and refused in read-only mode, and prove each one in a test model.
- **What 1.0.22 already had** (built earlier the same day, not yet run inside SketchUp): `agent_outliner` with summary, inbox, changes, thread, prefixes, find; `agent_outliner_edit` with comment, reply, resolve, reopen, flag, unflag, acknowledge, name. Three gaps:
  - no way to list **every flagged object**: `inbox` shows only For Agent, Question and Check This, so an agent never saw Adam's Do Not Touch or Reference flags;
  - no list of **every thread** with who it waits on: an agent could not find its own unanswered questions;
  - no **Strip**, the Outliner's button that takes a standard prefix off again.
- **New actions**, all in the Agent Outliner's seam (0.1.1), the handler forwarding as before:
  - `agent_outliner {action: "flags"}`: every flagged object grouped by flag type, in the standards' order, each type with its meaning and count (empty ones too, so "no Do Not Touch objects" is an answer); each object with id, path and who set the flag; a flag type since dropped from the standards still shows. `flag` (an id or label) and `by` (user or agent) narrow it.
  - `agent_outliner {action: "threads"}`: every thread on one line (the model's too): open or resolved, `waiting_on` agent (Adam's comments or flag no agent has acknowledged) or user (open, and the last comment is an agent's), counts, flag, and the last word cut to 240 characters. Sorted: on an agent, on Adam, other open, resolved; newest first. `status` and `waiting_on` narrow it.
  - `agent_outliner_edit {action: "strip"}`: any standard prefix taken off (`REF__Wall` becomes `Wall`), one "MCP: Agent Outliner Edit" undo step, none when nothing changes. A name that was exactly a label (CAD__FrontElevation) is left empty, as the button does, and a warning says which.
- **An older window is refused with the fix.** `property_since` now also takes values: `"agent_outliner.action=flags"`. Before a call, the server pings the window's bridge and refuses a 1.0.22 window with "Reload Plugin Data" instead of the bridge's bare "unknown action". Listed: the three new actions and the new parameters `status`, `waiting_on`, `flag` (`ToolRunner.na_too_old`).
- **Found live and fixed in the Agent Outliner (0.1.1)**, both from 0.1.0:
  - **No history was ever saved.** The ModelHistory folder is about 195 characters deep, and 0.1.0's file names took the path to 274 to 292 characters. SketchUp's Ruby cannot open 260 or more on Windows (`Errno::ENOENT`, proved in the test window: a 276 character path refused, a 238 character one written). So Adam's change marks and an agent's acknowledgements were lost at every restart. Files are now `History__<20 character stem>__<crc>.json` (about 243 with `.tmp`), and a key held over a reload is cut to the same name.
  - **A plain Do Not Touch, Reference or Done flag waited for an agent.** Configure says only the ticked types ("waits for an agent") go to the inbox; the flag's thread entry ignored that. Now a flag entry waits only for an inbox type, or when Adam typed his own note with it.
- **Reload safe.** The seam's action lists were guarded constants, so Reload Plugin Data would have kept 0.1.0's lists until a restart. They are now replaced on every load.
- **Where the work is done.** `Handlers__AgentOutliner__.rb` (action lists); `ToolRegistry` (enums, `status`, `waiting_on`, `flag`, descriptions, `property_since`, `server.version`); `AppConfig` (`bridge_version`); `ToolRunner` (values in `property_since`); `BridgeCore` and `PythonServer` tests; Agent Guide; AGENTS.md. In the Agent Outliner: `McpOperations__Main`, `McpOperations__Payloads`, `Naming` (`Strip` takes `operation_name:`), `Notes` (inbox flags), `HistoryStore` (short names), version 0.1.1; see its DEVLOG.
- **Versions.** `bridge_version` and `server.version` are `1.0.23`. 65 tools (unchanged: new actions, not new tools).
- **Validation.**
  - Offline: `ValidateApiUsage` passes (65 tools, 234 API dependencies, the seam checked); `RunRubyChecks` 49 of 49 compile, `BridgeCore` 121 (3 new: read-only refuses every edit action before the seam and lets reads through; every `property_since` key names a real tool, parameter and value at or below this bridge; the new actions are listed; and a stale 0.1.0 action list is replaced when the seam loads); `PythonServer` 53 (2 new: a 1.0.22 bridge refused `flags`, `threads` and `strip` with "needs 1.0.23" and "Reload Plugin Data", nothing sent, while `summary` still goes; a 1.0.23 bridge served); `--check` 65 tools.
  - The Agent Outliner's suite: 135 of 135 (36 new) and 12 of 12 deliberate faults caught (6 new).
  - **Live, in a throwaway window** (a copy of SketchUp's Simple template in the session scratchpad, pid 596180; Adam's window untouched): bridge 1.0.23, Agent Outliner 0.1.1, `api_self_test` 234 with none unavailable; both Reload Plugin Data commands from `ruby_eval` (47 and 17 files, no errors, the action lists equal in the seam and the handler). Four test groups, Adam-side notes written as `by: user`, then: `threads` (3, all waiting on an agent; after the fix the plain Do Not Touch waits on nobody), `threads waiting_on agent`, `flags`, `flags flag: "Do Not Touch"` (by label), `inbox` (the Do Not Touch no longer in it), `prefixes` (the REF box), `summary` (history file `History__AoTrial__AgentOutlin__e7a426a9.json`, 239 characters, saved); `reply` (acknowledged 2, the thread then waiting on Adam, one `model_undo` took it out); `strip` on `REF__AO Trial - Survey Box` (renamed, undo named "MCP: Agent Outliner Edit", one `model_undo` put it back); `strip` on a plain name (no step); `name` CAD__FrontElevation then `strip` (empty name and the warning; two undos restored "AO Trial - Wordy"); read-only mode (an in-memory switch that ended by itself after 25 s): `strip` and `acknowledge` refused `read_only`, `flags` answered; refusals for `status: "closed"` and `flag: "urgent"` with their hints. Then every step undone: one component left, no `Na__AgentOutliner__Notes` anywhere; the copy saved in the scratchpad, the window closed, its history file deleted.
  - Not run live: the version refusal against a real 1.0.22 window (proved with a fake bridge), and anything in Adam's own window.

### Validation Checklist

- [ ] Restart the MCP client (Claude Code) so the server is 1.0.23 (the tool list is still 65; the new actions appear in `agent_outliner` and `agent_outliner_edit`).
- [ ] In each SketchUp window: Noble 3D Tools' Reload Plugin Data (or the Agent Outliner's Settings > Reload Plugin Data), then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.23). A restart does both.
- [ ] Flag a group Do Not Touch in the Agent Outliner: it is not in the agent inbox, and an agent's `agent_outliner flags` lists it.
- [ ] After a restart, the New and Updated marks of the last session are still there (the history now saves: look for `History__<model>__<crc>.json` in the Agent Outliner's `91__UserConfig__LocalOnly/ModelHistory`).

## Na SketchUp MCP | Version 1.0.22 - 10-Nov-2026 - The Agent Outliner: Adam's Flags, Threads and Change History for Agents

- **What Adam asked for.** An outliner "tailored for helping me working with Claude MCP Agents": flags and a two way comment system, "so agent -> user and user -> agent", New / Recent / Updated marks for what he or an agent changed, standard names such as CAD__FrontElevation, "and build robust MCP handling".
- **The seam lives in the Agent Outliner** (Na Noble3d Modelling Tools 0.9.25, `10__PluginModules/36__SourceCode__AgentOutliner/06__McpOperations`), as the Component Editor Tools', Point Cloud Viewer's and GLB Builder's do. The new handler (`Handlers__AgentOutliner__.rb`) only checks the action, drops keys sent as `null`, passes the open model, moves warnings onto the response and turns the seam's refusals into `Na__McpError`. Without the Agent Outliner both tools refuse and name the fix.
- **Two tools, split by risk:**
  - `agent_outliner` (read-only, the 64th): `summary` (start here), `inbox` (what Adam flagged or asked, with each object's id, path, tag, size, standard name meaning and whole thread), `changes` (made, changed or erased, by whom and which fields, since the agent's last acknowledge or a cursor; `by: "user"` gives Adam's own corrections), `thread`, `prefixes` (what each standard name means and which objects carry it), `find` (the Outliner's search language).
  - `agent_outliner_edit` (the 65th): `comment`, `reply`, `resolve`, `reopen`, `flag`, `unflag`, `acknowledge` (this PC only, no undo step), `name` (standard names only, never tags).
- **Who did it.** The Agent Outliner reads the Ruby call stack inside each observer callback: this plugin's folder on the stack means an agent's request is running (ruby_eval included), so every object an agent makes or changes is marked as the agent's, with the handler's name (`Primitives__CreateSolid`). Nothing in this plugin had to change for it.
- **Server instructions unchanged**: they are at 2,045 of their 2,048 characters. The tool descriptions and a new Agent Guide recipe ("Start a job from Adam's notes") carry the advice instead.
- **Where the work is done.** `10__BridgeHandlers/Na__SketchUpMcp__Handlers__AgentOutliner__.rb` (new); `CommandRouter` (two routes, one batch refusal); `CoreAppLoaders` (one require); `ToolRegistry` (two tools, `server.version`); `AppConfig` (`bridge_version`); `ValidateApiUsage` (the Agent Outliner as a checked partner); `BridgeCore` and `PythonServer` tests; the Agent Guide (tool map, recipe) and AGENTS.md (the seam).
- **Versions.** `bridge_version` and `server.version` are `1.0.22`. 65 tools.
- **Validation.**
  - `ValidateApiUsage` passes: 65 tools, 234 API dependencies; 2 Agent Outliner seam files checked like the bridge, 17 defining.
  - `RunRubyChecks`: 49 of 49 compile; `BridgeCore` passes 118, 10 of them new: the refusal without the Agent Outliner, actions refused before the seam is asked, `null` keys dropped and the model passed, routes and the batch refusal, the registry's action lists equal to the handler's and to the real seam's, a seam refusal carried through with its code, hint and details.
  - `PythonServer`: 51 tests pass (65 tools; one new test for the pair's schemas and hints). `--check`: 65 tools, and it pinged the running SketchUp 2027 (bridge still 1.0.21 until reloaded). `node --check` passes.
  - The Agent Outliner's own suite: 99 checks, and 6 of 6 deliberate faults caught (its DEVLOG, 0.1.0).
- **Not yet tested inside SketchUp.**

### Validation Checklist

- [ ] Restart the MCP client (Claude Code) so the server lists 65 tools.
- [ ] In SketchUp 2027, Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.22), and Noble 3D Tools' Reload Plugin Data (Agent Outliner 0.1.0; a restart adds its menu item).
- [ ] Flag a group For Agent in the Agent Outliner with a comment; ask an agent to "check the outliner inbox" and reply.
- [ ] The reply shows in the Outliner's thread, in the agent colour, marked New; the group is no longer waiting.
- [ ] Ask the agent to build a box: it shows NEW, by agent, in the Outliner. Rename it yourself: UPDATED, by you; `agent_outliner changes by: "user"` lists the rename.

## Na SketchUp MCP | Version 1.0.21 - 09-Nov-2026 - The TrueVision GLB Builder, From Status To Push

- **What Adam asked for.** "It might be worth you building some MCP tools for TrueVision GLB Exporter, my plugin. Look in the plugins folder and build out an MCP folder in there with all of the MCP tools, so agents can access absolutely all of the tools available for pushing, handling, and checking statuses, etc."
- **The seam lives in the GLB Builder** (2.14.0, its new `07__Plugin__McpOperations` folder), as Element Assembly Studio's and the Point Cloud Viewer's do. The new handler (`Handlers__TrueVisionExport__.rb`) only checks the action, drops keys sent as `null`, moves the seam's warnings onto the response and turns its refusals (`TrueVision3D::GlbBuilderUtility::Na__McpOperationsError`) into `Na__McpError`. Without the GLB Builder 2.14.0 all three tools refuse and name the fix.
- **Three tools, split by risk, so a client's permissions can be set per tool:**
  - `truevision_export` (read-only, the 61st): `status` (start here), `manifest`, `project`, `site_plan`, `scenes`, `point_clouds`, `job`, `r2_inventory`, `fetch_r2` (a job that lists the project's GLBs in R2; changes nothing there), `logs`, `python`, `config`.
  - `truevision_export_edit` (the 62nd, 26 actions): this model and this computer only. Exports into any folder or into the linked project (the previous export archived first), file toggles, the project link and portal root, scheme folders (set, create, duplicate, delete), site plan stores and the site plan export, Scene Sync and point cloud settings and renders, `open_dialog`, `reload`.
  - `truevision_publish` (the 63rd): `push_dry_run`, `push`, `export_and_push`, `write_scenes_and_push`, `export_point_clouds_and_push`, `purge_r2_folder`, `open_pipeline`.
- **The dialog's own code and gates.** The tab actions run the dialog's handlers, handed a recording stand-in for the dialog (it reads their status lines and reports, and passes every script on to the real dialog when it is open). Every publish action but the dry run, and every deletion, needs `confirm` = the linked project's code, as the dialog's modals ask. Exports refuse while a group is open; anything that starts a job or writes into the project refuses while a job runs.
- **Jobs.** R2 work and point cloud renders run as the GLB Builder's CloudJob (a Fiber on a UI timer). The call answers at once; `truevision_export {action: "job"}` follows the job to its report. Nothing waits inside a call: the bridge and the job share SketchUp's one thread.
- **Undo and batches.** Edit and publish have `"operation": false`: the seam writes model settings as one "TrueVision: ..." step each, and the Scene Sync and point cloud settings open their own, so both tools are in `NA_BATCH_FORBIDDEN`.
- **Fixed: `truevision_structure` was one file short** wherever a model has linetype linework (`02__Linetype__` tags with edges): SK02 showed 37 where the GLB Builder writes 38. With the GLB Builder loaded it now lists those files from the GLB Builder's own plan; without it, a model with such tags gets a warning naming `truevision_export manifest`.
- **Fixed: `entity_reparent`'s summary** read "into inside ..." for a destination inside a group; it now reads "into ...".
- **Found in the GLB Builder, not fixed (its owner's call).** Inside SketchUp 2026 a child process's stdout never reaches Ruby (`Open3.capture3` and a file redirect alike: `print("hello")` came back empty with exit 0). So the Point Cloud tab's Check Python button says "Python cannot write WebP yet" while Pillow writes WebP fine. `truevision_export python` has Python write its own answer file.
- **Where the work is done.** `10__BridgeHandlers/Na__SketchUpMcp__Handlers__TrueVisionExport__.rb` (new); `CommandRouter` (three routes, two batch refusals); `CoreAppLoaders` (one require); `ToolRegistry` (three tools, `server.version`); `AppConfig` (`bridge_version`); `Handlers__TrueVision__.rb` (linetype files); `ValidateApiUsage` (the GLB Builder as a checked partner, its archived versions left out). In the GLB Builder: the seam folder, and three keywords with the old behaviour as default (`BuildModelStatus prune:`, `Na__SitePlan__Write on_stale:`, `ReloadAllScripts quiet:`); see its DevLog, 2.14.0.
- **Versions.** `bridge_version` and `server.version` are `1.0.21`. 63 tools.
- **Validation.**
  - `ValidateApiUsage` passes: 63 tools; 4 GLB Builder seam files checked like the bridge. It caught the edit tool's first description at 2,182 characters (now 2,039) and a regex read as a method call.
  - `RunRubyChecks`: 48 of 48 compile; `BridgeCore` passes 109, 12 of them new: the refusal without the GLB Builder, actions refused before the seam is asked, `null` keys dropped, warnings moved, routes and batch refusals, the registry's action lists equal to the handler's AND to the real seam's, a seam refusal carried through with its hint and details, a fault inside the GLB Builder answered as `glb_builder_error`, and an unconfirmed push refused before anything runs.
  - `PythonServer` passes 50, 1 new: the three tools listed under 2,048 characters, scenes by name or id together, and the schemas refusing a bad type, an action of another tool and a stray key.
  - The seam's own offline suite (SketchUp's Ruby, session scratchpad): 50 checks.
  - Live on SK02 (pid 20528; the seam loaded with `ruby_eval load`, then Reload Plugin Data; calls through `su_bridge.py`, since this session's server predates the tools): every read action; a self-test CloudJob followed through `job` (1 s); `export_folder` wrote 38 GLBs and the log into a scratch folder in 9.8 s; `select_files` switched one file off as one undo step, and `model_undo` left no trace; ten refusals. SK02 is not linked to a project, so link, schemes, the site plan export, scene writes, point cloud renders, pushes and the purge were not run: each would change Adam's model, his project folders or the live site.

### Validation Checklist

- [ ] Restart the MCP client (Claude Code) so the server lists 63 tools.
- [ ] In each SketchUp window, Reload Plugin Data (1.0.21), and the GLB Builder's Reload Scripts (2.14.0).
- [ ] Ask an agent for "the TrueVision status" of a linked project model.
- [ ] Ask for a dry run of that project's push: `job` reports what would be uploaded and deleted, and nothing is.
- [ ] Ask for the R2 inventory (`fetch_r2`, then `r2_inventory`) and compare it with the Project tab.

## Na SketchUp MCP | Version 1.0.20 - 09-Nov-2026 - `view_set` and `view_capture`: a Key Sent as null Is Not Given

- **What Adam asked for.** "Yes, fix both": the two faults the point cloud review found outside its own tools.
- **The fault.** A key a client sends as `null` passes the schema check. The view handlers then read it as given and false:
  - `view_set {xray: null}` switched X-ray off, and `show_hidden_geometry: null` hid hidden geometry;
  - `section_display {planes: null}` hid section planes;
  - `null` values in `rendering_options` or `shadows` were written into SketchUp as false (a `null` shadow `time` failed to parse);
  - `camera: null` counted as a camera request, so `view_set` reported a camera change and `view_capture` took the restore path.
- **The fix** (`Handlers__View__.rb`): presence is read with `Na__Params__Has`, nested keys included. `na_set_options` drops `null` values, and `na_shadow_changes` skips them. No `params.key?` is left in the View handler.
- **Versions.** `bridge_version` and `server.version` are `1.0.20`. The tool count is unchanged (60).
- **Validation.** `RunRubyChecks`: 47 of 47 compile; `BridgeCore` passes 97, with 1 new check covering:
  - the camera check;
  - `xray` and `show_hidden_geometry`;
  - `section_display`'s keys;
  - shadows with a `null` time;
  - `na_set_options` leaving a setting untouched.
  `ValidateApiUsage`, `PythonServer` (49), `--check` and `node --check` pass.

### Validation Checklist

- [ ] In each SketchUp window, Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.20).

## Na SketchUp MCP | Version 1.0.19 - 09-Nov-2026 - Point Cloud Slices at Any Angle (`frame`)

- **What Adam asked for.** Angled slices, once the point cloud tools were triple-checked (1.0.17).
- **`frame`** on `point_cloud_slice` (every action) and `point_cloud_heightmap` (grid and profile), a new common schema:
  - `origin` (a model point, default the model origin), then `angle` (degrees anticlockwise from +x about the vertical) or `x_axis` with an optional `y_axis`; or `id` alone, whose group or component gives its world origin and axes.
  - With a frame, `min`, `max`, the view, `axis`, `path` and every position in and out are in the frame. `top` looks down the frame's z and `front` along its +y. The reply echoes the frame: origin, unit axes, and the rule back to the model.
  - Uses: walls not square to the model (a histogram across a wall at 37 degrees finds its two faces); sections along or across such a wall; a roof's slope (a heightmap in the roof's frame reads its sag).
  - A points `.npz` keeps model mm in `p` (the kit) and adds the frame's in `f`. `overlay_ids` edges are moved into the frame.
- **Where the work is done.** The handler converts the origin's units and resolves `id` (`Na__Serializer__ToWorld`). Point Cloud Viewer 0.14.6 makes the frame and folds it into the cloud's local -> model transform, so the engine works in the frame unchanged. An older viewer refuses `frame` with `unsupported`, naming 0.14.6.
- **A window not yet reloaded refuses `frame` instead of ignoring it.**
  - Found live: the SK02 helper reopened as pid 49160 on bridge 1.0.18, which took a framed `point_cloud_slice`, ignored the frame and counted the box at the model origin: 0 points, no warning. Any parameter added to an existing tool had this hazard.
  - Now the registry's top-level `property_since` lists each parameter added later and the bridge version it needs; for now `point_cloud_slice.frame` and `point_cloud_heightmap.frame`, both 1.0.19. Before a call that uses one, the server pings the window's bridge (the live version: a data reload never rewrote the connection file, and now does), and refuses an older bridge with the fix: Reload Plugin Data. Batch steps are checked the same way.
  - Live on 49160 before its reload: refused, nothing sent.
- **Versions.** `bridge_version` and `server.version` are `1.0.19`. The tool count is unchanged (60 with the TrueVision session's 1.0.18).
- **Validation.**
  - Offline: `ValidateApiUsage`, `RunRubyChecks` (`BridgeCore` with 2 new checks: an older viewer refused, units and id rules), `PythonServer`, `--check`, `node --check`. The viewer's seam suite has 9 frame checks against a stand-in engine that applies the transform as the real one does; its frame suite has 8.
  - The real engine DLL against numpy (a wall at 37 degrees): counts and grids equal, points to 1e-12 mm.
  - Offline after the guard: `PythonServer` 49 (2 new: an older bridge refused a frame, in a call and in a batch step, with nothing sent; a current one served), `BridgeCore` 96, 47 of 47 compile, `ValidateApiUsage`, `--check` (60 tools).
  - Live, read-only:
    - through the seam in 22360:
      - the plumb wall at x 17,325 in a frame turned 90 degrees reads its face at -0.4 mm, with the same counts as the plain histogram;
      - a 100 mm section at 37 degrees through the house: the renderer and the density grid agree on 99.9% of pixels.
    - through the real server in 49160 after its reload:
      - the same wall at -0.4 mm, 14,089 points in the peak bin;
      - the 37 degree section returned inline (115,014 points);
      - a heightmap in a turned frame;
      - a points `.npz` with `p` (model, x averaging 17,324.8) and `f` (frame, y averaging 0.2);
      - `frame {id}` from a group;
      - a frame on `point_cloud_fit`, and an angle given with axes, both refused.

### Validation Checklist

- [ ] In each other window, run the viewer's Reload Plugin, then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.19). 22360 is done.
- [ ] In SK02, ask for `point_cloud_slice {action: "density", view: "front", resolution: 10, frame: {origin: [15000, 14000, 0], angle: 37}, min: [0, -50, 0], max: [6000, 50, 3000]}`: a section cut at 37 degrees through the house.

## Na SketchUp MCP | Version 1.0.18 - 09-Nov-2026 - TrueVision Structure, Moving Into Groups, Windows Opened and Closed

- **What Adam asked for.** A skill job that takes any model he is working on, classifies every object, tags it and nests it the way TrueVision reads a model, learned from the latest RB05, EB03 and NP03 models: "Physically open those models ... Build any MCP tools that are missing." Then: close the models once the data is in, because each open SketchUp uses a lot of memory.
- **`sketchup_open_window`** (server-side, the 57th tool): opens a .skp in a NEW SketchUp window, so every window already open keeps its model and unsaved work (`model_file open` replaces the model in the window in use). `copy_to` (a folder or a .skp path) copies the file first and opens the copy, so the original is never open. It waits until that process's bridge answers with the model open, then selects it (`select: false` stays). A file already open in a window is used as it is. A copy over an existing file needs `overwrite`; a copy that is open in a window is refused. SketchUp.exe is the version whose Plugins folder the server runs from. Inside a Windows job the process breaks away when allowed.
- **`sketchup_close_window`** (server-side, the 58th): closes a window the way File > Exit does: its own bridge runs `Sketchup.quit` on a timer, and the tool waits for the process to end. Unsaved changes are refused; `discard_unsaved_changes` (only with the user's agreement) runs `Model#close(true)` first.
- **`truevision_structure`** (read-only, the 59th): reads the model as the TrueVision GLB Builder exports it. It reports:
  - the storey containers (root groups on the 90-93 tags) and their element groups by tag;
  - the flat files, and the GLB file names with the project prefix;
  - everything TrueVision will never see, with the reason: untagged, skip-range or excluded tags at the root; children of a storey that are untagged or on a non-element tag; loose faces and edges directly in a storey (the exporter skips them silently);
  - category tags nested inside exported elements (they export with the element);
  - storeys split across containers with different transforms (the exporter uses the first one's);
  - the files toggled off in the model's export selection.

  The rules come from the GLB Builder's own `Na__ExportConfig__*` readers when it has loaded them (no network call is ever started from the bridge), else from the Tags SSOT file, read the way the exporter reads it. `include_objects` lists every object for classifying (name, definition, library code, ADR/AWN assembly, tag, storey, world bounds, faces, children, dictionaries). `analyse_faces` adds face area by orientation (up, down, vertical, sloped), the heights of upward faces (a stair's treads, `median_rise_mm`), the commonest materials, and the model's floor levels. `save_path` writes it all to JSON.
- **`entity_reparent`** (the 60th): moves groups and components into another group or component, or a `new_group {name, tag}`, keeping each exactly where it is. SketchUp cannot move entities between contexts, so each is placed again from its definition (name, tag, material, hidden, locked, shadow flags and instance attributes copied) and the original erased; new ids come back in order.
  - Measured on NP03: a group comes back as a `Group` carrying its definition's attribute dictionaries; a component keeps its definition; shift 0.0 mm.
  - Refused: loose geometry, anything open, an id inside another id, a source inside a component used more than once (it would leave every copy), a destination inside what moves, a shared destination.
  - It warns when a moved object was glued to a face (any opening it cut closes).
- **`tag_manage action: "create_standard"`**: tags from the Tags SSOT, made by Adam's TagUtils (`na_create_or_update_tag`: SSOT line style, colour and TagUtils metadata), fed from the local SSOT files. A name not in the SSOT is refused with the SSOT tags of that number. Existing tags are left alone unless `update_existing`. Without TagUtils it applies the SSOT line style and colour and says so.
- **Fixed: closed windows listed as live.** Five closed SK02 and JW02 windows showed `live: true` because their connection files named port 8385, which a running window had taken. Where several files claim one port, a file whose process has gone is live only when the bridge answering on that port is that process, checked by ping with the file's own token. Stale files are removed.
- **Fixed: the server instructions were cut short.** At 2,390 characters they were truncated to 2,048, so clients lost the closing rules, from "discard unsaved work" on. Rewritten at 2,012 characters with every rule kept, plus one line for the new tools.
- **Where the work is done.**
  - `30__McpServer__Python/Na__SketchUpMcp__Server__WindowLauncher__.py`: open and close, with a CLI the skill can use before the server is restarted.
  - `10__BridgeHandlers/Na__SketchUpMcp__Handlers__TrueVision__.rb`: the structure.
  - `Handlers__EntityEdit__.rb`: reparent. `Handlers__Tags__.rb`: create_standard.
  - `ValidateApiUsage` counts TagUtils' definitions as a partner seam.
- **First runs on Adam's models** (copies in a scratch folder, opened with the new launcher, then closed with the new close):
  - RB05 main house 0.9.8 (28 MB): 3 storeys, 25 element groups, 55 files, 1,635 objects, 4.7 s.
  - EB03 proposed: 37 element groups, 77 files, 10 s.
  - EB03 existing: its ground floor is split over two storey containers with different transforms, so the greenhouse exports with the first container's transform. One existing door sits at the root and exports outside every storey.
  - NP03 planning model: 53 files, 4.8 s.
- **Versions.** `bridge_version` and `server.version` are `1.0.18`. 60 tools; AGENTS.md and the agent guide say so (guide table, and a recipe for nesting into a storey container).
- **Validation.**
  - `ValidateApiUsage` passes: 60 tools, TagUtils partner.
  - `RunRubyChecks`: 47 of 47 files compile, and `BridgeCore` passes 94, 14 of them new: the export rules from the SSOT, reasons at the root and inside a storey, the file prefix and names, save_path checks.
  - `PythonServer` passes 47, 10 of them new: tool count 60; the stale file on a taken port; open_window refusing a non-.skp, a missing file, an open copy and an existing copy, and using the window that already has the file; close_window refusing an unknown pid and unsaved changes, quitting a saved window through its own bridge, and discarding only when told. `--check` passes.
  - Live through the real server and bridge (NP03 copy, rolled back): `create_standard` made `93__Storey__ThirdFloor`; `entity_reparent` moved a wall group and a window into a new storey group with 0.0 mm shift; `truevision_structure` then listed `Storey__ThirdFloor` with both elements and four more files. The model was unchanged after.
  - The open and close code paths ran on four real windows through the launcher's CLI. The server-side tool route goes live when the MCP server restarts.

### Validation Checklist

- [ ] Restart the MCP client (Claude Code) so the server loads 1.0.18: `sketchup_open_window` and `sketchup_close_window` answer on the server side.
- [ ] In each SketchUp window, Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.18).
- [ ] Ask "open a copy of NP03's planning model": a second window opens with the copy, and your own window keeps its model. Then ask to close it.
- [ ] Ask for `truevision_structure` on a project model, and compare its file list with the last TrueVision export.
- [ ] In a scratch copy, `entity_reparent` a wall into a new group: it should not move by a millimetre.

## Na SketchUp MCP | Version 1.0.17 - 09-Nov-2026 - The Point Cloud Tools, Triple-Checked

- **What Adam asked for.** "Triple-check the tools you've made already, and then, once happy they are robust enough, move on to angle slices."
- **How they were checked.**
  - Four reviewers read the code cold, each one layer: the engine's box queries and their bindings, the viewer's seam, the fitting, check and heightmap maths, and these handlers with their schemas and docs.
  - Offline edge cases: units (mm, m, in, ft), empty and one-point boxes, all five views, paths that double back or are shorter than a step.
  - Hostile live calls through the real server in the SK02 helper window (22360), read-only: about 20 bad calls, a 3 M-cell heightmap from 5 M points (18.6 s), a 50-point zigzag profile (4.4 s), the stair check on 100,000 points (9.8 s).
  - The cloud drawn into a capture was checked the right way up against a density image of the same box: 0.57 correlation as drawn, 0.03 flipped.
- **What this plugin fixes.**
  - A key sent as `null` is not given: `point_cloud_view {shown: null}` no longer hides every cloud, and a `null` `save_path` or `image_path` no longer keeps a temp capture.
  - Capture paths (`view_capture`, `point_cloud_slice` image and density, the check's heatmap) refuse a `save_path` whose extension is not the image's: `write_image` chose the encoder from the extension, so `shot.jpg` held JPEG bytes labelled PNG.
  - `point_cloud_check` and the overlays leave out hidden groups, hidden faces and edges, and anything on a hidden tag or in a closed tag folder, as SketchUp draws them (`na_shown?`, `na_walk_shown`). An id that is itself hidden is measured, with a warning.
  - The check's heatmap no longer refuses the whole check when its group has no visible edges, or too many; the edges are left off with a warning, naming `ids`, not `overlay_ids`.
  - `view_capture include_point_cloud`:
    - any error while drawing the clouds is a warning, never a lost capture;
    - with `scene`, the viewer applies that scene's cloud look before drawing (its own timer ran 0.1 s too late), except inside `batch_execute`, where SketchUp cannot nest the viewer's undo step (a warning says so);
    - captures over 12 MP keep no clouds, with a warning (the blend runs in Ruby).
  - Registry: `point_cloud_fit`, `point_cloud_check`, `point_cloud_heightmap` and `view_capture` describe the new rules. Stale "view_capture never shows a cloud" lines are corrected in ServerInstructions, AgentGuide, AGENTS.md and the `point_cloud_state` description.
- **What the viewer fixes (0.14.5).** Its DEVLOG has the detail:
  - points on a box's faces counted by histograms and density images;
  - model edges on a picture's right or bottom border drawn;
  - per-pixel sizes, bins and chart scales returned exact;
  - grid lines on the right pixel;
  - two clouds with the same name refused;
  - a transparent capture blended properly;
  - an empty model check refused;
  - fitted lengths full length (they were 2% short);
  - one rule for line and plane directions;
  - small circles fitted;
  - fits refined until they stop changing, with a warning when a curve settles on two circles;
  - the box fit's residuals;
  - the right sign at sharp ridges;
  - big sloping faces indexed fast;
  - profiles sampled at one rate with the right number of stations;
  - side views ranked by nearness;
  - a failed clip scene write kept in step.
- **Not fixed here (follow-ups):**
  - the engine's `napc_cloud_destroy` does not take the render mutex: latent, needs a second Ruby thread, which nothing starts; it needs an engine build;
  - `view_set` still treats `xray: null` and `show_hidden_geometry: null` as false (a base tool, out of this job);
  - the skill's SKILL.md still says captures never show the cloud (lines 269 and 448).
- **Versions.** `bridge_version` and `server.version` are `1.0.17`. Still 56 tools.
- **Validation.**
  - `ValidateApiUsage` passes (5 viewer seam files). `RunRubyChecks`: 46 of 46 compile; `BridgeCore` 80 (6 new: visibility walk, capture extensions, null keys, the check's edges, save and image paths). `PythonServer` 37, `--check` and `node --check` pass.
  - The viewer's suites: seam 72, heightmaps 15, fit 18, check 10, frames 8; its harness main 197, boxes 84, hotkeys 134, multi 96.
  - On the real engine DLL, 600 points exactly on box faces: the histogram now counts 600 (it counted 444), density images 600 (326).
  - Live in 22360 after both reloads, the clouds staying loaded: the hostile calls again; the stair check unchanged (rms 16.1, mean +7.8); a sampled diagonal profile reads one 44.3% share of every piece. The bullnose settles on 173.4 mm at a 10 mm tolerance, the same as an independent least-squares fit; at 3 mm it settles on two circles (145.8 and 164.1 mm) and says so.

### Validation Checklist

- [ ] In each other window, run the viewer's Reload Plugin, then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.17). 22360 is done.
- [ ] Ask for `point_cloud_fit {shape: "circle", axis: "z", tolerance: 3, max_radius: 250, min: [16300, 12040, 80], max: [16540, 12300, 160]}` in SK02: the reply warns that the bullnose settles on two circles.

## Na SketchUp MCP | Version 1.0.16 - 09-Nov-2026 - `point_cloud_heightmap`: Heights per Cell and Along a Path

- **What Adam asked for.** "Heightmaps next", the next tool on the list.
- **`point_cloud_heightmap`** (read-only, the 56th tool):
  - `action: "grid"` (default): the box `min`, `max` in cells `resolution` wide (default 50 mm), seen along `view` (default top). Each cell gets the `stats` asked for: min, max, mean, median or p<percent> (default p2, p50, p98; p2 finds the ground under grass, p98 the tops).
  - Returns each statistic's range, the best plane's slope (percent, 1 in N, the way it falls, and from the top its azimuth), the cell mapping, the shown statistic inline up to 2,500 cells, and a picture: blue (low) to red (high), shaded, contoured, white where empty, `overlay_ids` in magenta.
  - `save_path`: a `.npz` in the terrain kit's rasters.npz layout (the terrain session asked for it: x0, y1, res, W, H, count, z02 ... in model mm, NaN where empty; `colours` adds rgb_top and rgb_low), or from the top an `.asc` ESRI grid.
  - `action: "profile"`: heights along `path` (2 to 50 points) in a corridor `width` wide (default 100 mm), stations `step` long (default 50 mm): start, end and rise, the least-squares slope, the steepest metre, the stations inline up to 1,000, and a picture (chainage across, height up, exaggerated to show falls). `save_path`: `.csv` or `.npz`.
  - `image_path` keeps the picture. A grid-only key on a profile, or the reverse, is refused before the viewer is asked.
- **Where the work is done.** The handler reads lengths, the path and file names (`na_save_path`, `na_image_path`). The rest is in Point Cloud Viewer 0.14.4 (`Na__McpHeight`, pure Ruby: a counting sort on an even sample, percentiles by pc_terrain.py's rank rule). The engine is unchanged. An older viewer refuses with `unsupported`.
- **Checked against the kit.** The terrain kit agrees to the last digit: the same box of the SK02 GeoSLAM cloud (x 2,000 to 6,000, y 6,000 to 12,000 mm, 46,531 points, all of them) through `pc_terrain.py rasters --res 50` and through the heightmap gave the same 80 x 120 grid, the same counts, z02, z10, z50, z90 and z98 equal to 0.0 mm, and the same rgb_top and rgb_low.
- **Versions.** `bridge_version` and `server.version` are `1.0.16`. 56 tools; AGENTS.md and the agent guide say so.
- **Validation.**
  - `ValidateApiUsage` passes (4 viewer seam files). `RunRubyChecks`: 46 of 46 files compile, and `BridgeCore` passes 77 (3 new: the other action's keys refused, save and image paths, an older viewer refused). `PythonServer` 37 (count 56), `--check` and `node --check` pass.
  - The viewer's suites: heights 15, seam 62, fit 14, check 8; its harness main 197 and boxes 84.
  - Live in the SK02 helper window (pid 22360), read-only, after both reloads, with the clouds staying loaded: 1,000,000 of 37.1 M points into 90 x 148 cells of 250 mm took 2.1 s; 5,000,000 into 224 x 368 cells of 100 mm, 10.7 s; a profile up the SK02 staircase (x 16,950, y 11,800 to 15,500, a 300 mm corridor, 20 mm stations): 185 stations from 181,054 points in 0.7 s, every tread a step, the soffit of the flight above as a grey diagonal; through the real server over stdio, 56 tools, a heightmap and a profile with their pictures inline, and a resolution on a profile refused.

### Validation Checklist

- [ ] In each other window, run the viewer's Reload Plugin, then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.16). 22360 is done.
- [ ] Ask for `point_cloud_heightmap {min: [1600, -3900, -1800], max: [24000, 32900, 8700], resolution: 100}` in SK02 with the GeoSLAM cloud: the house, the cars on the drive and the garden falling west should read at a glance.
- [ ] Ask for `point_cloud_heightmap {action: "profile", path: [[16950, 11800], [16950, 15500]], width: 300, step: 20, stats: ["p10", "p50", "p98"]}`: every tread should show as a step.

## Na SketchUp MCP | Version 1.0.15 - 09-Nov-2026 - `point_cloud_check`: How Well the Model Sits on the Scan

- **What Adam asked for.** "Model-to-cloud check", the next tool on the list.
- **`point_cloud_check`** (read-only, the 55th tool):
  - Measures an even sample of the cloud round the groups, components or faces in `ids` against their faces. The box is their world bounds plus `margin` (default 100 mm), or `min` and `max`.
  - Points within `reach` (default 50 mm) are measured; farther ones count as away.
  - Returns overall rms, mean, p50, p95, max and the share within `tolerance` (default 10 mm); the same per part (each group or component directly inside an id, the worst first); the worst spots; and warnings.
  - Sign: positive means the scan lies outside the faces (the model is too small there), negative inside (the model is proud).
  - With `view` and `resolution` it adds a heatmap (green within tolerance, red outside, blue inside, pale grey away) with the model's edges, returned inline.
- **Where the work is done.** The handler turns the faces into world triangles (`Face#mesh` through `Na__Serializer__ToWorld` and the face's world normal), labelled by part. The rest is in Point Cloud Viewer 0.14.3 (`Na__McpCheck`, pure Ruby: a grid of cells `reach` wide, exact nearest triangle). The engine is unchanged. An older viewer refuses with `unsupported`.
- **First real run.** the SK02 staircase (`Staircase__MainStair__`, 1,420 faces, 14 parts) against the GeoSLAM cloud: 8,901 of 20,000 points within 50 mm, rms 16.1 mm, 53% within 10 mm, mean +7.8 mm (the scan outside the faces). The worst spots are the lower treads at +15 to +21 mm, the carpet the survey notes as reading 10 to 15 mm proud. The worst part is the landing base rail (rms 27), the closest the landing handrail (rms 10.2). 2.7 s.
- **Versions.** `bridge_version` and `server.version` are `1.0.15`. 55 tools; AGENTS.md and the agent guide say so.
- **Validation.**
  - `ValidateApiUsage` passes (3 viewer seam files). It caught my registry dependency named `Sketchup::PolygonMesh`; that is `Geom::PolygonMesh#polygons`.
  - `RunRubyChecks`: 46 of 46 files compile, and `BridgeCore` passes 74 (1 new: an older viewer refuses the tool). `PythonServer` 37 (count 55), `--check` and `node --check` pass.
  - The viewer's suites: check 8, seam 53.
  - Live in the SK02 helper window (pid 22360), read-only, after both reloads, with the clouds staying loaded:
    - the staircase check above, and its heatmap looking along the stair;
    - through the real server over stdio: 55 tools, a check with its heatmap inline, and a reach under tolerance refused;
    - 5,000 points gave rms 15.9 and mean +7.6, against 16.1 and +7.8 at 20,000.

### Validation Checklist

- [ ] In each other window, run the viewer's Reload Plugin, then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.15). 22360 is done.
- [ ] Ask for `point_cloud_check {ids: [<staircase id>], view: "right", resolution: 8}` in SK02. The lower treads should read red (the carpet), and the landing base rail is the part to look at first.

## Na SketchUp MCP | Version 1.0.14 - 09-Nov-2026 - `point_cloud_fit`: Shapes From the Points

- **What Adam asked for.** "Shape fitting next", the second tool on the list after the overlays.
- **`point_cloud_fit`** (read-only, the 54th tool): a plane (any, or held horizontal or vertical), a line, a circle or a cylinder along x, y or z, or a box turned about an axis (a post's width, depth and turn), fitted to the points of a box.
  - Each comes with rms, p95 and `inlier_share`, in the call's units.
  - Warnings when under 30% of the points fit, and when a circle covers under 60 degrees or sits near `max_radius`. Its default `max_radius` is the box's larger side.
  - The rules and the maths are in Point Cloud Viewer 0.14.2 (`Na__McpFit`, pure Ruby, on an even sample from `napc_box_points`), so the engine is unchanged.
  - A viewer before 0.14.2 refuses with `unsupported`.
- **Checked on real data before shipping.** The SK02 GeoSLAM stair, offline through SketchUp's Ruby and then live:
  - tread 5 level 1,197.1, where its histogram peaks;
  - riser 5 at y 13,200.3;
  - the wall plumb to 0.03 degrees;
  - the bullnose, boxed to its curve: r 166.4 at (16,539.5, 12,274.2), rms 1.7. An independent scipy fit gave r 168.5 to 171.9.
  - With its straight riser in the box the circle came out 398 mm over 45 degrees, so that case now warns. The skill's survey table says r 159 at (16,535, 12,267): worth a look.
- **Docs.** AGENTS.md and the agent guide said 51 tools since 1.0.9; they now say 54.
- **Versions.** `bridge_version` and `server.version` are `1.0.14`.
- **Validation.**
  - `ValidateApiUsage` passes (2 viewer seam files checked). `RunRubyChecks`: 46 of 46 files compile, and `BridgeCore` passes 73 (2 new: an older viewer refuses the tool, and an unknown shape is refused first). `PythonServer` 37 (count 54), `--check` (54 tools) and `node --check` pass.
  - The viewer's suites: fitting 14, seam 49.
  - Live in the SK02 helper window (pid 22360), at Adam's word, read-only. The MCP__Workshop__ test window had been closed. I reloaded the viewer (its clouds came back from cache within seconds) and then the MCP:
    - six fits, 0.1 to 0.7 s each, equal to the offline ones;
    - the tangent warning fired on the box with the riser and stayed quiet on the curve alone;
    - through the real server over stdio: 54 tools, a fit, an unknown shape refused by the schema, and a fit inside a rollback trial.
  - Nothing in the model changed, and its look and clip box are as they were.

### Validation Checklist

- [ ] In each other SketchUp window, run the viewer's Reload Plugin (Settings), then Extensions > Na SketchUp MCP > Reload Plugin Data. A window still on viewer 0.13 code also needs Reload All for its clouds. The SK02 helper (22360) is done.
- [ ] Ask an agent for `point_cloud_fit {shape: "plane", orientation: "horizontal", min, max}` on a floor you know the level of. It should agree within a few millimetres.
- [ ] Look at the bullnose radius: the scan says 166 to 172 mm on the carpet face, the survey table 159.

## Na SketchUp MCP | Version 1.0.13 - 09-Nov-2026 - The Model and the Point Cloud in One Picture

- **What Adam asked for.** Asked which tools would help agents most with the point clouds, he chose the first on the list: "Yes, overlay first". Until now an agent could not see the cloud and its model together, so every check against the scan went through the skill's `pc_kit.py` composites.
- **`view_capture include_point_cloud: true`.** After `write_image`, while the capture's camera is still set, the Point Cloud Viewer's seam (0.14.1) draws the clouds on show over the file in place. It uses the live overlay's camera maths and each cloud's own look, clip box and point budget, so the clouds sit on the model exactly as on screen. Works for png and jpg, and for transparent captures. The result's `point_cloud` says what was drawn (clouds, points, pixels covered, ms).
  - **Measured before relying on it.** SketchUp's `write_image` keeps the camera's vertical field of view for any image shape: three cubes captured at 1600 x 800 and 800 x 1000, perspective and parallel, landed within 1.2 px of the formula. Given float sizes, write_image ignores them and writes the screen's physical size. This handler always passes whole numbers.
  - **A problem never costs the capture.** An older viewer, the overlay switched off, no cloud loaded or an engine error each come back as a warning, with the plain capture.
- **`point_cloud_slice overlay_ids`** (image and density): every visible edge of those entities, at any depth, drawn in red over the slice, projected the same way. Soft and hidden edges are left out, and the coordinate rule stays in `Na__Serializer` / `Na__Coordinates`. `overlay_clip: true` keeps only the parts inside the box. The result's `overlay` says how many edges reached the picture. `overlay_ids` with count, histogram or points is refused, and so is a viewer before 0.14.1.
- **Versions.** `bridge_version` and `server.version` are `1.0.13`. Still 53 tools. The viewer is 0.14.1, its engine unchanged.
- **Validation.**
  - `ValidateApiUsage` passes. `RunRubyChecks`: 46 of 46 files compile, and `BridgeCore` passes 71 (1 new: `overlay_ids` refused on count and by an older viewer). The stand-in `Geom::Point3d` in that suite gained `to_a`, which the real class has. `PythonServer` 37 and `--check` (53 tools) pass. The viewer seam's suite passes 43.
  - Live in `MCP__Workshop__` (pid 23284) after both reloads, with `exterior_shell.las` imported and removed after. One rollback trial (7 steps, model unchanged) made a 12 x 8 x 6 m box on the fixture's walls:
    - composites in perspective (1280 x 800) and parallel front (900 x 900), as png, jpg and transparent png. In the front view the cloud fills rows 150 to 750 and the box's edges are at rows 149 and 750;
    - density, top, with the box's edges: the red rectangle sits on the walls, within the one pixel their noise spans at 20 mm a pixel; an image of the front wall slab with `overlay_clip` drew 8 of the 12 edges.
    - Overlay off: the capture came back with the note and a warning. The real server over stdio: both options in the schemas, the composite returned inline, and `overlay_ids` on count refused.
  - Not run: windows other than the workshop (each needs both reloads).

### Validation Checklist

- [ ] In each SketchUp window, run Point Cloud Viewer > Settings > Reload Plugin, then Extensions > Na SketchUp MCP > Reload Plugin Data (1.0.13). A window still on 0.13 code needs Reload All for its clouds too (the 0.14.0 engine is new to it).
- [ ] In SK02, `view_capture {scene: "STAIRS-POINTCLOUD", include_point_cloud: true}` should show the stair and the GeoSLAM points together, as on your screen.
- [ ] `point_cloud_slice {action: "density", view: "right", resolution: 5, overlay_ids: [<balustrade id>], min, max}` should draw the balustrade's edges in red on the stair's density.

## Na SketchUp MCP | Version 1.0.12 - 09-Nov-2026 - `point_cloud_slice`: Points, Density and One-Pass Histograms

- **What Adam asked for.** The follow-up 1.0.9 proposed, "Point cloud viewer: native box points and density grid", done "here". He agreed: the viewer's engine moves to ABI 9; histograms in one pass; points in the reply or in a `.npz`; density on a log scale.
- **The engine (Na Point Cloud Viewer 0.14.0).** Two native calls, `napc_box_points` and `napc_box_grid`, and the seam that uses them. The viewer's devlog and ARCHITECTURE section 29 have the details.
- **`point_cloud_slice`, three changes:**
  - `points`: `limit` points (default 1,000), an even sample of the box because the viewer stores clouds shuffled. Up to 1,500 come back in the reply, in the call's units (1,500 is about 36,000 characters, under the server's 45,000). With `save_path`, up to 5,000,000 go to a `.npz` (`p`: x, y, z in model mm, float64; `c`: colour) that numpy and the skill's `pc_kit.py --pts` read. `save_path` must be a `.npz` in a folder that exists, and is never replaced without `overwrite`.
  - `density`: the same frame, grid and pixel-to-mm mapping as `image`, but each pixel counts the points behind it, darker = more. Log scale by default (`scale: "linear"` otherwise), clipped at the 99.5th percentile. It reports `max_per_pixel` and `p99_5_per_pixel`, and comes back inline like `image`.
  - `histogram`: one pass over the cloud whatever the bins, up to 10,000 (was 200 at one pass per bin). The last bin keeps the box's far face, so the bins add up to what `count` gives.
- **An older viewer.** With a viewer before 0.14.0, `points` and `density` refuse with `unsupported` and name the version to install. With 0.13.1 (the first seam) `count`, `histogram` (one pass per bin, at most 200) and `image` still work, as in 1.0.9.
- **Versions.** `bridge_version` and `server.version` are `1.0.12`. Still 53 tools.
- **Validation.**
  - `ValidateApiUsage` passes. `RunRubyChecks`: 46 of 46 files compile, `BridgeCore` passes 70 (2 new: the `.npz` path rules, and the refusal from an older viewer). One 1.0.9 check took `points` as its example of an unknown action; it now uses `cut`. `PythonServer` 37 and `--check` (53 tools) pass.
  - The viewer's suites: native 39, seam 35, harness main 197, boxes 84, multi 96, hotkeys 134.
  - Live in `MCP__Workshop__` (pid 23284) after both reloads, with `exterior_shell.las` imported and removed after:
    - histograms: the same peaks and counts as 1.0.9's per-bin ones (walls at -5,993.1 and +6,007.7 with 1,426 and 1,462 points on 100 mm bins; 724 at +6,000.9 on 2 mm bins). 10,000 bins in one call add up to 240,000, the box's count; before the far-face fix they were 21 short, the points exactly on the box's top face;
    - points: 5 inline; 2,000 inline refused, naming `save_path`; all 120,027 of the box to a `.npz`, equal to `pc_kit.py extract` from the same cache (same points, same order, within 0.0002 mm, same colours), and `pc_kit.py hist` reads it;
    - density, top and front: the walls black where every point falls, the face-on walls a light speckle;
    - the real server over stdio: the new enum and schema, the density PNG inline, 1,500 points in 35,829 characters, `limit` 5,000,001 and `scale` "cube" refused by the schema, a missing folder refused, and both new actions inside a rollback trial.
  - Both SK02 windows (pids 13892 and 22360), still on viewer 0.13 code, refused the new DLL once and kept their engines and both clouds (checked read-only).
  - Left behind: the workshop (not saved) still holds the empty viewer index record from 1.0.9. Nothing else.

### Validation Checklist

- [ ] In each SketchUp window, run Point Cloud Viewer > Settings > Reload Plugin, then Reload All for its clouds (the engine is new), then Extensions > Na SketchUp MCP > Reload Plugin Data. The status dialog should read 1.0.12.
- [ ] In SK02, `point_cloud_slice {action: "density", view: "right", resolution: 5, grid: 100, min, max}` round the stair should show the treads, risers and spindle row darker than the walls behind.
- [ ] `point_cloud_slice {action: "points", limit: 2000000, save_path: "<folder>/stair.npz", min, max}` writes a file that `pc_kit.py render --pts` draws.
- [ ] When you're happy, commit the Plugins repo, including the rebuilt DLL, and pull it on the 2027 machine.

## Na SketchUp MCP | Version 1.0.11 - 09-Nov-2026 - `geometry_create_lines`, `geometry_drape`, and Quad Edges

- **What Adam asked for.** After the first SK02 terrain (regions cut into the mesh): "create a surface that's correctly contoured and smoother. Then create a separate group and drape edges (basically, project edges down), so we can create nice arcs and smooth Bezier's ... using soft black, dark grey, and mid grey, pick out the different features and actually draw them in 2D. Then project that onto the surface, but keep everything in a proper SketchUp group so everything doesn't stick to each other." He also asked for "a nice quadrilateral mesh", built as a solid block.
- **`geometry_create_lines` (new).** Many polylines in one call. Each is welded into one curve by default (`Entities#add_curve`), painted with its own material (the SSOT edge greys), and put in a new group so nothing merges or splits. `geometry_draw` could only draw one unwelded polyline per call, and painted faces only.
- **`geometry_drape` (new).** It projects edges straight down onto a surface, like Sandbox Drape, but writes new edges into their own group and imprints nothing.
  - The surface is every upward face of `surface_ids`, at any depth, through `Face#mesh` in world space. Where faces overlap in plan the highest wins, so a solid's top is used and its bottom ignored.
  - Each source segment is cut at every plan crossing with a triangle edge, and each piece takes the plane of its triangle, so it lies exactly on the surface.
  - Each source curve, or chain of loose edges, becomes one welded curve and keeps its material. Source z is ignored, and parts off the surface are measured and left out.
  - The plan maths is three pure functions (`SegmentCross`, `Barycentric`, `PlaneZ`), now checked offline.
- **`geometry_create_mesh`: `smooth_edges` and `quad_edges`.** `smooth_edges` are drawn but shade smooth (soft off, smooth on): a visible quad grid on a smooth surface. `quad_edges` are QuadFace Tools' dividing edges (soft, smooth, `casts_shadows` false, per `TT_QuadFaceTools/entities.rb` `divider_props?`), so two triangles read as one quad there. Order of application: hard, smooth, soft, quad.
- **Versions.** `bridge_version` and `server.version` are `1.0.11`. 53 tools.
- **Validation.**
  - `ValidateApiUsage` passes. `RunRubyChecks`: 46 of 46 files compile, BridgeCore 68 passed (6 new: segment crossing, barycentric weights, plane height, a run split across two triangles, a run partly off the surface, the two routes). `PythonServer`: 37 tests OK (tool count 53). `--check`: 53 tools.
  - Live in MCP__Workshop__ (pid 23284), after Reload Plugin Data, as zero-trace trials:
    - a 4 x 4 bumpy quad grid with both lists: 16 quad dividers and 40 smooth visible grid edges, and QuadFace Tools recognised all 32 triangles;
    - 3 polylines (1 welded curve, 1 unwelded, 1 two-point), draped onto the grid: 3 pieces, 16 edges, materials carried, every draped vertex on the surface (raytest 0.000 mm), and the 600 mm off the surface reported;
    - a capture of hard and smooth-visible grids side by side: the second shades smoothly with its grid still drawn.

### Validation Checklist

- [ ] Reload Plugin Data in each open window: the status dialog should read 1.0.11.
- [ ] New Claude session: `geometry_create_lines` and `geometry_drape` are listed.
- [ ] Draw a few 2D lines over a terrain with `geometry_create_lines`, then `geometry_drape` them onto it: the draped group sits on the surface, and moving it shows the terrain untouched underneath.

## Na SketchUp MCP | Version 1.0.10 - 09-Nov-2026 - `geometry_create_mesh` Softens and Hardens Single Edges

- **What Adam asked for.** "Utilise MCP tools as much as possible, if any tools that you need at your disposal are missing. Build them", while asking for a sandbox-style terrain from his point clouds (SK02 Ascott Gardens). A sandbox terrain hides each grid square's triangle diagonal and keeps the grid lines. `smooth` / `smooth_angle` can't do that: on near-flat ground the diagonals and the grid lines meet at the same tiny angles.
- **Two optional parameters.** `soft_edges` and `hard_edges` are lists of `[i, j]` vertex-index pairs. After `smooth`, `hard_edges` set soft and smooth off, then `soft_edges` set both on. Edges are matched by their end positions in the build frame, the same points the polygons were built from, so it works at any nesting and in world or local coords. `result.mesh` reports `hard_set`, `soft_set` and `pairs_not_found`. A pair that is not a polygon side (or whose faces were skipped) is counted, never guessed, and named in a warning.
- **It also serves furniture.** Lesson L141 (pillows: "harden the seam ring and soften every other edge explicitly") needed exactly this: until now it took a separate `ruby_eval`.
- **Where.** `Na__SketchUpMcp__Handlers__Geometry__.rb` (`na_edge_flags`), and the registry's description and schema (each list up to 400,000 pairs).
- **Versions.** `bridge_version` and `server.version` are `1.0.10`. Still 51 tools.
- **Validation.**
  - `ValidateApiUsage` passes. `RunRubyChecks`: 46 of 46 files compile, BridgeCore 62 passed. `PythonServer`: 37 tests OK. `--check` passes.
  - Live in the MCP__Workshop__ window (pid 23284), after Reload Plugin Data (bridge 1.0.10): a zero-trace trial of a 2 x 2 sandbox grid with `smooth` 30 and both lists. Of 16 edges, `smooth` softened 8. `hard_edges` put one interior grid line back to hard, so 7 were soft, 4 of them the diagonals. A pair that is not an edge was counted and warned.
  - The skill's terrain kit (`learning/generators/terrain/pc_terrain.py build --soften param`) writes these lists. For a bridge before 1.0.10 it uses `--soften ruby`: a rule-based `ruby_eval` step in the same batch, which is how SK02's terrain was built in the 0.4.2 window (bridge 1.0.7).

### Validation Checklist

- [ ] Reload Plugin Data in each open window: the status dialog should read 1.0.10.
- [ ] Start a new Claude session: `sketchup_status` reports server 1.0.10, and `geometry_create_mesh` lists `soft_edges` and `hard_edges`.
- [ ] Build a 2 x 2 grid with its 4 diagonals in `soft_edges`: with hidden geometry off, the grid lines show and the diagonals don't.

## Na SketchUp MCP | Version 1.0.9 - 09-Nov-2026 - Point Cloud Tools: `point_cloud_state`, `point_cloud_clip`, `point_cloud_view`, `point_cloud_slice`

- **What Adam asked for.** On the SK02 stair balustrade: "build MCP tools as you might require for manipulating the point cloud, clipping boxes, and what point is visible". That session built a kit in the modelling skill (`na_pc_kit.rb` through `ruby_eval`, `pc_kit.py` reading the viewer's `.napc` cache with numpy) and proved it live. This version turns it into four MCP tools, so any session can read the clouds, set clip boxes and measure without scripts of its own. Adam agreed the names and shape: four tools, the rules in the viewer, the viewer's DLL as it is.
- **A thin seam, like the library and Element Assembly Studio.** The rules live in Na Point Cloud Viewer 0.13.1 (`02__Src__AppModules/95__System__McpOperations`, entry points `Na__PointCloudViewer__McpRead` and `...McpEdit`, refusals `Na__McpOperationsError`). `Na__SketchUpMcp__Handlers__PointCloud__.rb` reads lengths in the call's units, turns `ids` into world bounds, picks the capture path and passes `per_inch`, so results come back in the call's units. Without the viewer, every tool refuses with `unsupported` and names the version to install.
- **`point_cloud_state`** (read-only): per cloud its id, name, colour, shown, loaded, points, file, source unit, look, bounds, clip box, the clip scene showing (and whether its box was changed since) and every clip scene. Also `cache` (the `.napc` path and whether it exists) and `local_to_model` (12 numbers, inches) for the skill's offline numpy kit; the terrain session asked for these two. Plus the overlay, the point budget and the active cloud.
- **`point_cloud_clip`** (`"operation": false`, not allowed in `batch_execute`):
  - `box`, `around` (entity ids, grown by the viewer's selection margin and rounded outwards onto its 5 mm grid, exactly as Clip Box Around Selection), `on`, `off`, and `scene` (a clip scene by id or name, or `full`).
  - Each is ONE undo step of the viewer's own ("Point Cloud: MCP Clip Box", "Point Cloud: Clip On" and so on), reported as `undo_step`. A call that changes nothing leaves none.
  - `box` and `around` switch those clouds and the overlay on, as Draw Clip Box does.
- **`point_cloud_view`** (view settings only, no undo step): shown, point_size_px, opacity_percent, colour_mode, point_budget, overlay, and `reload` (the viewer's own Reload of the clouds that are not loaded). Values outside the viewer's limits are refused, not clamped.
- **`point_cloud_slice`** (read-only), on the viewer's native engine as it is:
  - `count`: every point in a box, exact (`napc_box_count`).
  - `histogram`: points per bin along x, y or z; peaks with a weighted centre finer than a bin; percentiles p1 to p99. Each bin is one pass over the cloud: 28 ms a pass, measured read-only on SK02's 42.7 M-point RealityCapture cloud (pid 13892). So at most 200 bins, about 6 s on that cloud.
  - `image`: the viewer's renderer (`napc_render_png`), parallel along a model axis, the box as its clip box, written as a greyscale PNG (white paper, black points, a grid with every fifth line darker), with `u` and `v` mappings from pixel to model. It comes back inline, as `view_capture` does. The nearest point wins each pixel, so it shows shape, not density.
  - Not yet: the points themselves and density images. They need two native calls in the viewer's DLL (proposed: `napc_box_points`, `napc_box_grid`, ABI 9).
- **Validation knows the viewer.** `ValidateApiUsage` counts every def in the viewer's modules as defined and checks its seam like the bridge. It now also counts `attr_accessor`, `attr_reader` and `attr_writer` names as defined, because the viewer's slots are plain attributes.
- **Versions.** `bridge_version` and `server.version` are `1.0.9`. The registry has 51 tools. The viewer is 0.13.1 (its own devlog).
- **Validation.**
  - `ValidateApiUsage` passes: 51 tools, 195 API dependencies; 1 viewer seam file checked, 47 defining. `RunRubyChecks`: 46 of 46 files compile, and `BridgeCore` passes 62 (5 new: the refusal without the viewer, unknown actions, `per_inch`, the routes, the batch rule). `PythonServer` passes 37 (the tool count is now 51). `--check` and `node --check` pass.
  - The viewer seam's own suite (`95__System__McpOperations/tests/mcp_operations_unit.rb.test`) passes 23. The viewer's harness passes on the changed tree: hotkeys 134, boxes 84, multi 96, main 197.
  - Live in the `MCP__Workshop__` window (pid 23284, SketchUp 26.2.243) after both reloads. The viewer's fixture `exterior_shell.las` (240,000 points, 12 x 8 x 6 m) was imported for the trial and removed after:
    - state on an empty model and on a loaded one; count: all 240,000, and 120,027 in one half;
    - histogram along x: walls at -5,993 and +6,008 on 100 mm bins, and +6,000.9 on 2 mm bins (the fixture's wall is at 6,000);
    - images, top and left: the walls fall on the pixels the mapping gives (x -6,000 at column 10 of a box from -6,200 at 20 mm a pixel);
    - box; off; off again (no undo step); on; scene by name, by id, `full`, `full` again (no undo step); around with a 50 mm margin, the default and in metres. Three undos and three redos each restored the viewer's state. Refused as they should be: too thin a box, an unknown cloud, an unknown scene, and point_cloud_clip in a batch;
    - view: look, shown, budget, overlay and reload changed; out-of-range values refused; the look put back;
    - the real server over stdio: 51 tools, schemas expanded, point_size_px 11 refused by the schema, the image returned inline, and the read tools inside a rollback trial.
  - Left behind by the trial: the workshop (not saved) holds an empty viewer index record (`Na__PointCloudViewer__Clouds`, no clouds). The fixture's point cache (4.8 MB) and the workshop's local backups are in the viewer's git-ignored folders. No project model was changed.
  - Not run: a fresh Claude session listing the tools (a running server must restart), and the SketchUp 2027 copy (on the other machine: it gets this through git).

### Validation Checklist

- [ ] In each open SketchUp window, run the Point Cloud Viewer's Reload Plugin (Settings), then Extensions > Na SketchUp MCP > Reload Plugin Data. The status dialog should read 1.0.9.
- [ ] Start a new Claude session in an SK02 model. `point_cloud_state` should list the GeoSLAM and RealityCapture clouds with your clip scenes.
- [ ] `point_cloud_clip {action: "box", min: [...], max: [...]}` should clip the clouds on show, and one Ctrl+Z should put your box back. `point_cloud_clip {action: "scene", scene: "<your scene>"}` returns to your clip scene.
- [ ] `point_cloud_slice {action: "image", view: "right", resolution: 5, grid: 100, min, max}` round the stair should match your STAIRS-POINTCLOUD scene.
- [ ] When you're happy, commit the Plugins repo and pull it on the 2027 machine.

## Na SketchUp MCP | Version 1.0.8 - 09-Nov-2026 - `entity_studio` and `entity_studio_edit`: Element Assembly Studio Pro From an Agent

- **What Adam asked for.** "You will need to build MCP tools to be able to orchestrate the SketchUp plugin Entity Studio Pro", to make a preset for a common British front door and fix its fielded panels.
- **Two tools, one thin seam,** the way `asset_library` reaches Component Editor Tools. The rules stay in Element Assembly Studio Pro 2.5.3 (`02__Src__AppModules/60__System__McpOperations`); `Na__SketchUpMcp__Handlers__EntityStudio__.rb` resolves `instance_id` and `position`, calls `Na__AssemblyStudio::Na__McpOperations`, swaps the instance it returns for its id and world bounds, and turns `Na__McpOperationsError` into `Na__McpError`. Without the plugin both tools refuse with `unsupported` and name the fix.
- **`entity_studio`** (read-only): `status`, `list_presets` (filter family or text), `get_preset` (values, narrowed by `keys` or `prefix`), `list_handles` (asset keys as the dropdowns show them), `inspect` (every MOD part and every fielded panel cell of a placed element: solid, volume_mm3, faces, nested_groups; containers flagged).
- **`entity_studio_edit`** (`"operation": false`, not allowed in `batch_execute`):
  - `build` and `update`: exterior single and double doors from a preset and/or flat config `values`, through the door engines, which open and commit their own undo operation ("Create Exterior Single Door"), so `model_undo` steps 1 removes a build. `build` refuses inside an open group: the engines place at the model root.
  - `save_preset`: through the Presets Store (next EASnnn code, file name, pretty writer).
  - `refresh_preview`: the open dialog draws the gallery picture with its own SvgCapture and stores it through its existing `na_presetsUpdateConfig` callback. It lands a moment after the call; `get_preset` `has_preview` confirms it.
  - `open_dialog`, `reload` (Adam's Reload Scripts). `reload` closes an open dialog first and opens a fresh one, because the dialog Reload Scripts reopens sent no callbacks back.
  - `build` and `update` load the plugin's material library first. Without it every finish resolved to nothing, and the first EAS012 built this way had blank glass.
  - Windows, sliding, bifold and interior doors are refused by build and update: their creation steps live in the dialog's callbacks.
- **Validation also checks the new partner.** `ValidateApiUsage` counts every def in Element Assembly Studio's modules as defined and checks its seam like the bridge.
- **Versions.** `bridge_version` and `server.version` are `1.0.8`. The registry has 47 tools.
- **Validation.**
  - `ValidateApiUsage` passes: 47 tools, 187 API dependencies; 1 Element Assembly Studio seam file checked, 131 defining. `RunRubyChecks`: 45 of 45 files compile, `BridgeCore` passes 57. `PythonServer`: 37 pass (the tool count assertion is now 47). `--check` and `node --check` pass.
  - Live in the SketchUp 2026 workshop window, bridge reloaded, every action called through the bridge: `status`, `list_presets`, `get_preset`, `inspect`, `build` (ADR003, 4 of 4 fielded panels solid), `update`, `reload`, `save_preset` (EAS012), `open_dialog`, `refresh_preview` (picture stored, `has_preview` true).
  - Not run: a fresh client session listing the two tools. A running server must restart before its client sees them.

### Validation Checklist

- [ ] Run Extensions > Na SketchUp MCP > Reload Plugin Data (and Element Assembly Studio's Reload Scripts) in each open window. The status dialog should read 1.0.8.
- [ ] Start a new Claude session: `sketchup_status` reports server 1.0.8, and `entity_studio {action: "status"}` names Element Assembly Studio Pro 2.5.3.
- [ ] `entity_studio_edit {action: "build", preset: "EAS012", position: [0, 0, 0]}` places the British front door; one Ctrl+Z removes it.

## Na SketchUp MCP | Version 1.0.7 - 05-Nov-2026 - The Server Stays on Its Window

- **What Adam asked for.** "Do this task here: Stop the MCP following the newest SketchUp window."
- **The fault.** With no pid selected, `Na__BridgeClient__Target` returned the newest live window on every call, so opening a second SketchUp window silently moved every later call to it. While filing the entourage people, opening the SK02 workshop sent seven library saves to the wrong window. They were refused only because the component was not there; a model edit would have landed in the wrong model.
- **The fix.** When it first needs a window, the server takes the newest live one and stays on it until `select_pid` changes it. Opening another window never moves it.
- **When that window closes, it refuses.** It does not pick another, because the next call could be an edit meant for the window that closed. The message names what is open: "The SketchUp window this server was using (pid N) is no longer running its bridge, so nothing was sent. Open now: pid N (Title), pid N (Title)."
  - A bridge restarting in the same window, as Reload Plugin Data does, is still reached, because the pid is the same.
  - After SketchUp is closed and reopened, the first call is refused until `select_pid`. That is one extra step, and it means someone has said which model they mean.
- **`sketchup_status` says which window, from the first call.**
  - `selected: true` and `selected_pid` mark the window in use, not only after `select_pid`.
  - Titles are the model open now, read with a ping limited to one second. The connection file can be out of date: McpTemp showed a blank title all morning on 05-Nov-2026. A window too busy to answer keeps what its file says. Each status call adds a `ping` row to every open window's activity log.
  - `windows_note` appears when more than one window is open.
- **Each client session has its own server, so its own window.** Two sessions can work in two windows. A server that is already running keeps the old behaviour until it is restarted.
- **Also.** The "not connected" hint no longer names SketchUp 2026. The `sketchup_status` description, the agent guide and the header comments say how this works now.
- **Versions.** `bridge_version` and `server.version` are `1.0.7`. All the code is in the Python server; on the Ruby side only a comment changed.
- **Validation.**
  - `ValidateApiUsage` passes: 45 tools, 182 API dependencies. `RunRubyChecks`: 44 of 44 files compile, and `BridgeCore` passes 57. `--check` and `node --check` pass.
  - `PythonServer`: 37 tests pass, 13 of them new. On the old code 10 of the new ones failed, the first with `['ping'] != ['ping', 'geometry_create_solid']`: the create call had gone to the new window. The other 3 guard what must not change: `select_pid`, a restarted bridge and `NA_SKETCHUP_MCP_PID`.
  - Live, 15 of 15 checks: the real server over stdio, real bridges at 1.0.7 and two throwaway windows, with read-only calls. The second window was sent no work. When the window in use closed, the call was refused and named the windows open, and `select_pid` recovered. The window already open was left alone.
  - Not run: the 2026 Plugins folder, which is an older copy at 1.0.4 and does not have this fix.

### Validation Checklist

- [ ] Start a new Claude session, or reconnect the server. `sketchup_status` should report server 1.0.7.
- [ ] With one model open, call `sketchup_status`, then open a second SketchUp window. The next call should still report the first model.
- [ ] Close the first window. The next call should be refused and name the second window, and `select_pid` should bring it back.

## Na SketchUp MCP | Version 1.0.6 - 05-Nov-2026 - `entity_get` Answers for Definitions, Materials and Tags

- **What Adam asked for.** Filing the Northway columns (10_2601, 10_2602) turned up two plugin faults, and he said "Yes, fix them". This version is the first. The second, `asset_library_edit save` with `rename_in_model`, is in Component Editor Tools 0.6.8 (Na Noble3d Modelling Tools 0.9.24).
- **The crash.** `entity_get` on a definition id raised `NoMethodError: undefined method 'instances' for an instance of Sketchup::DefinitionList`, and the whole call failed, whichever other ids were in it. Materials and tags had the same fault, through `Sketchup::Materials` and `Sketchup::Layers`, though the tool's description lists all three.
- **The cause.** `Na__Coordinates__ContainerPathForEntity` treated any parent other than the model as a definition. Measured live on 27.0.267, these three have a collection as their parent. Older SketchUp versions were not checked.
- **The fix.** Only a parent that is a `ComponentDefinition` has a container. Anything else has an empty path, as a root entity does, so no coordinates change.
- **A second fault, found by the live test.** With the crash gone, a definition came back with no `name`. The API makes `ComponentDefinition` a `Drawingelement`, and `na_add_names` skips those. It now names a definition.
- **Versions.** `bridge_version` and `server.version` are `1.0.6`.
- **Validation.**
  - `ValidateApiUsage` passes: 45 tools, 182 API dependencies. `RunRubyChecks`: 44 of 44 files compile. `PythonServer`: 24 tests. `--check` and `node --check` pass.
  - `BridgeCore`: 57 pass, 7 of them new. On the old code 3 of the new ones failed, with the same `NoMethodError` Adam's call raised. The other 4 guard what must not change.
  - Live, 27 of 27 checks in a throwaway SketchUp 27.0.267 window that booted bridge 1.0.6:
    - definition, material and tag ids in one call, with the definition's name, size and `parent: model root`;
    - a face in a group moved and rotated, nested three deep: bounds 900..1000, 2010..2050, z 300 and area 4000 mm2, as worked by hand;
    - a face in a group scaled 2 x 3: bounds -500..-300, 0..300 and area 60000 mm2, as worked by hand.

### Validation Checklist

- [ ] Run Extensions > Na SketchUp MCP > Reload Plugin Data in each window that was already open. A new window has the fix already. The status dialog should read 1.0.6.
- [ ] Restart the MCP client if `sketchup_status` still reports server 1.0.5.

## Na SketchUp MCP | Version 1.0.5 - 01-Nov-2026 - Zero-Trace Trials Without FAILED Rows (`batch_execute` rollback)

- **What Adam asked for.** "Check the MCP plugin in my SketchUp folders itself and make sure any of these errors listed here are corrected." His activity log from the bed range session (`SK02__ModelingHelper__AssetOptimisation__`) had six FAILED rows:
  - four `batch_execute ... FAILED - Batch step N (entity_get) failed: No entity for ids: 987654321. Every step was undone (atomic batch).`, at 13:03:55, 13:29:09, 13:35:33 and 13:38:39;
  - 13:03:35 `FAILED - Batch step 0 (ruby_eval) failed: TypeError: reference to deleted Group`;
  - 13:00:36 `FAILED - Batch step 0 (ruby_eval) failed: ArgumentError: cannot remove an instance in the active editing path`.
- **The four `987654321` rows were zero-trace trials, not faults.** The skill's `su_bridge.py trial` ended every trial with `entity_get [987654321]`, a step that always fails, so that SketchUp would undo the batch. The log could only record that as FAILED.
- **`batch_execute rollback: true` makes the trial a feature** (CommandRouter `na_run_batch`, new `na_with_rollback`):
  - every step runs inside one operation that is always aborted, so no undo step is left;
  - the results come back in `result.steps`, with `rolled_back: true`;
  - the log reads `ok - Trial: N step(s) ran, then every step was undone; the model is unchanged.`;
  - a step that really fails inside a trial is logged as `FAILED - Trial step N (...) failed: ... Nothing was changed (trial).`;
  - `rollback` with `atomic: false` is refused, since a trial keeps nothing;
  - camera moves and scene activation are still not undone, as before.
  - The registry has `rollback` in the schema and one sentence in the description.
- **The two `ruby_eval` rows were the agent's own code**, fixed in the skill's generators rather than the plugin:
  - names are now read before `erase_entities`, because a deleted entity raises on access;
  - the rebuild step stops with a plain message when the asset is open for editing (`model.active_path`), instead of SketchUp's ArgumentError.
- **Skill side.**
  - `su_bridge.py trial` sends `rollback: true` to bridge 1.0.5 and newer. It checks `bridge_version` with `ping` first, because an older bridge would ignore the flag and keep the batch.
  - Older bridges keep the sentinel step.
- **Docs.** AGENTS.md (Live Testing Without Leaving a Trace) and the agent guide (Undo, Safety and Timeouts).
- **Versions.** `bridge_version` and `server.version` are `1.0.5`.
- **Validation.**
  - `ValidateApiUsage` passes: 45 tools, 182 API dependencies, 4,372 method calls, 214 constants and 45 routes, with 7 partner files checked.
  - All 44 Ruby files compile. BridgeCore passes 50 of 50. PythonServer passes 24 of 24: `test_batch_validation` now also sends a rollback batch, and one with `rollback: "yes"`, which is refused. `--check` and `node --check` pass.
  - **Live** in `SK02__ModelingHelper__AssetOptimisation__1.2.0__` (pid 31588), after Reload Plugin Data (42 files, 0 errors):
    - a two-step trial came back rolled back and logged `ok - Trial: 2 step(s) ran...`;
    - a trial with a failing step logged `FAILED - Trial step 1 ... Nothing was changed (trial).`;
    - `rollback` with `atomic: false` was refused;
    - the definitions (309) and root entities (33) were unchanged, with no trial geometry left.

### Validation Checklist
- [ ] Restart the MCP server or client, so it reports 1.0.5 and shows `rollback` on `batch_execute`.
- [ ] Use Extensions > Na SketchUp MCP > Reload Plugin Data in every other open SketchUp window. Only the asset optimisation workshop was reloaded.
- [ ] Ask an agent for a zero-trace trial. The status dialog shows `ok - Trial: ...`, not FAILED.
- [ ] The two FAILED rows at about 15:32 in the workshop's log were the deliberate negative tests above, not faults.

## -----------------------------------------------------------------------------

## Na SketchUp MCP | Version 1.0.4 - 26-Oct-2026 - `list_entities` Tool Alias & Multi-Machine Component Library Path Fallback

- **What Adam asked for.**
  - Activity log showed `08:52:17 list_entities 0 FAILED - Unknown bridge command 'list_entities'.` because agents frequently guess `list_entities` when querying entities in the active context (`entity_query`).
  - Activity log showed `08:52:54 asset_library 2 FAILED - The library folder does not exist: D:/06_CoreLib__Web3D/SketchUp__SourceFiles/10__SketchUp__CoreComponentLib` when working on his second studio machine where the library is at `D:\30__Weblib__3dAssets\SketchUp__SourceFiles\10__SketchUp__CoreComponentLib`.
- **`list_entities` added as a first-class bridge tool (45 tools in all).**
  - Registered `list_entities` in `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json` with the full `entity_query` input schema and API dependency list.
  - Routed `'list_entities' => [:Na__Handlers__Query, :Na__Handlers__Query__EntityQuery]` in `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__CommandRouter__.rb`.
- **Multi-machine library root resolution in Component Editor Tools (`0.6.5`).**
  - `Na__UserConfig.Na__ComponentEditorTools__LibraryPath` in `01__AppCore/Na__ComponentEditorTools__AppCore__UserConfig__.rb` now checks whether `components_library_path` exists on disk, and if not, automatically falls back across `components_library_fallback_paths` (`D:/06_CoreLib__Web3D/SketchUp__SourceFiles/10__SketchUp__CoreComponentLib` and `D:/30__Weblib__3dAssets/SketchUp__SourceFiles/10__SketchUp__CoreComponentLib`).
- **Versions.** `bridge_version` and `server.version` are `1.0.4`.
- **Validation.**
  - `ValidateApiUsage` passes: 45 tools, 182 API dependencies, 4,365 method calls, 214 constants and 45 routes, with 7 partner files checked.
  - All 44 Ruby files compile. BridgeCore passes 50 of 50, PythonServer passes 24 of 24, and `mcp_operations_unit.rb.test` passes 76 of 76.

### Validation Checklist
- [x] Reload Plugin Data in SketchUp (`pid 7668`) and call `list_entities` via `su_bridge.py`.
- [x] Call `asset_library {"action": "overview"}` on Machine B (`D:/30__Weblib__3dAssets/...`) and verify it resolves automatically.

## -----------------------------------------------------------------------------

## Na SketchUp MCP | Version 1.0.3 - 30-Sep-2026 - Component Library Tools (asset_library, asset_library_edit)

- **What Adam asked for.** Agents should be able to use his component library through his own Component Editor Tools (Gallery, Index, renaming), and save new assets into it with the right number, folder and name.
- **Two new tools, 44 in all.**
  - `asset_library` (read-only) has these actions:
    - `overview`: sets, category and series folders, counts, the next free code per series, the tag and taxonomy maps, and recent journals.
    - `browse`: filtered, paged, and uses the Gallery's extract cache.
    - `get`: definition name, size, library data, a naming check and, optionally, the Gallery thumbnail as an image.
    - `next_code`, `check_name` and `audit`.
  - `asset_library_edit` has `save`, `rename`, `move`, `update`, `archive`, `create_folder`, `apply_plan`, `revert` and `refresh`.
- **A thin seam.** `10__BridgeHandlers/Na__SketchUpMcp__Handlers__AssetLibrary__.rb` resolves the component to save (definition, definition_id or instance_id) and forwards everything else to Component Editor Tools 0.6.4 (`12__McpOperations`, Na Noble3d Modelling Tools 0.9.13). Its `Na__McpOperationsError` becomes an ordinary `Na__McpError`. Without that plugin, both tools refuse with `unsupported` and name the fix.
- **Undo and batches.**
  - The library code opens files inside its own operation, which it always aborts. So `asset_library` is non-mutating, `asset_library_edit` has `"operation": false`, and both are in `NA_BATCH_FORBIDDEN` with the reason.
  - `apply_plan` stops itself after `time_budget_s` (default 45 s) and marks the call as already explained, so the router's slow-call warning does not fire twice.
- **Validator.**
  - `ValidateApiUsage` now counts every def in the Component Editor Tools module as defined.
  - It also checks the 7 files the library tools run inside SketchUp (`12__McpOperations`, and the new library SafeLoad) just like the bridge.
  - `NA_ALLOWLIST` became a reasoned dict. Its only entries are the three stdlib zlib calls used for archive zips (`crc32`, `deflate`, `inflate`).
- **Docs.** The agent guide has a Library row in the tool map, a "Save a component to Adam's library" recipe and a pitfall (library tools stand alone). The server instructions carry one line, AGENTS.md has a seam section, and the README counts are updated.
- **Versions.** `bridge_version` and `server.version` are 1.0.3.
- **Validation.**
  - `ValidateApiUsage` passes: 44 tools, 176 API dependencies, 4,361 method calls, 214 constants and 44 routes, with 7 partner files checked.
  - All 44 Ruby files compile. BridgeCore passes 50 of 50, and the Python server passes 24 of 24.
  - The seam's own suite, `mcp_operations_unit.rb.test` in the Component Editor Tools tests folder, passes 76 of 76.
  - **Live** in `02__BespokeFinialTest` after Reload Plugin Data in both plugins:
    - the live API self-test found 176 of 176 dependencies;
    - `overview` and `audit` read the real library;
    - a 67-step tidy of `Na__CoreLib__3dAssets` passed its dry run and was applied (journal `20260930-142039__Na-CoreLib-3dAssets-tidy-30-Sep-2026`);
    - the audit afterwards found 0 of 58 components breaking the convention.

### Validation Checklist
- [ ] Restart the MCP server or client, so it lists 44 tools and reports 1.0.3.
- [ ] Ask an agent for "the next free code for a ridge finial". It calls `asset_library next_code` (series 13_5000) and gets 13_5002.
- [ ] Ask it to save a placed component to the library. It checks the name, agrees it with you, saves, and the Gallery shows the new file after you switch tabs.
- [ ] `asset_library_edit revert` with that save's journal moves the new file into the journal's `removed/` folder.

## -----------------------------------------------------------------------------

## Na SketchUp MCP | Version 1.0.2 - 30-Sep-2026 - Booleans Fail Fast and Explain; Meshes Always Face Out

- **What the activity log showed** (Adam's `MCP__Testing__`, an agent building a 3,863-face scroll corbel):
  - A `solid_boolean` subtract ran 29.4 s, then failed with "produced nothing", which wrongly blamed overlap.
  - Another subtract ran 29.7 s and left a result with holes. The next union refused it with a bare "Not a solid (manifold): id 16732341".
  - A `view_capture` took 30.8 s.
  - The agent also made 7 separate union calls where one call with 7 `tool_ids` would do.
- **Checked live, read-only.** Neither timelapse plugin was running, so the ~30 s calls are SketchUp itself: its solid engine on dense curved meshes, and one slow render. The corbel and the other remaining solids measured as sound, with positive volumes.
- **`solid_boolean` now checks before SketchUp's engine runs:**
  - A non-solid operand is described in counts by the new `Na__SolidHealth` (`06__.../Na__SketchUpMcp__BridgeHelpers__SolidHealth__.rb`), e.g. "id 17075860 (Trial open box) has 4 open edges (holes)". The fix is in the hint.
  - An inside-out operand (signed volume ≤ 0) is refused, with the `reverse_faces` call that fixes it.
  - For subtract, trim, intersect and split, a tool whose world box does not reach the target is skipped with a warning. When it is the only tool, the call is refused at once with both boxes, instead of after a 30 s engine run.
  - Operands over 2,000 faces get a warning that the engine is slow.
- **After the engine:**
  - A failure names the tool it failed on, the seconds taken and the face count, plus the usual causes. These are coplanar faces (let cutters pass 1 mm beyond), tiny edges and dense curves.
  - A result that is not a solid is reported in the same call: "The result is NOT a solid: ... Undo this step". The summary says so too.
  - Every call returns `seconds`, and a warning is added over 10 s.
- **`geometry_create_mesh` fixes winding.**
  - Each shell is made consistent: a shared edge must run opposite ways in its two faces (`Edge#reversed_in?`), SketchUp's own Orient Faces rule.
  - Closed shells are turned outward (signed volume Σ d·area/3 > 0).
  - The result reports `shells`, `closed_shells`, `faces_flipped` and `shells_turned_outward`, and warns about open shells.
- **Slow calls.**
  - `view_capture` reports `render_seconds` and a readable summary ("Captured 1280 x 800 png (245 KB) in 0.4 s", instead of a list of keys in the activity log). It warns with advice over 10 s.
  - The router warns on any call over 15 s that its handler hasn't already explained.
- **Batches.** Each step keeps its own `warnings`, so they survive when an atomic batch fails.
- **Activity log text.** `entity_query` reads "12 matches, 12 returned.", and `entity_delete` says "1 entity" / "2 entities" instead of "entit(ies)".
- **Docs.**
  - The `solid_boolean` description asks for all tools in one call and explains the checks and the density limits.
  - The `geometry_create_mesh` description explains the orientation fix.
  - The agent guide's pitfalls cover cutters passing 1 mm beyond, dense meshes, undoing a non-solid result at once, and meshes.
- **Versions.** `bridge_version` and `server.version` are 1.0.2.
- **Validation.**
  - All 43 Ruby files compile. BridgeCore passes 50 of 50, including 5 new orientation checks on a cube of doubles: outward, two wrong faces, inside out, wrong first face, open box.
  - `ValidateApiUsage` passes (3,361 calls). The Python server passes 24 of 24.
  - **Live in `MCP__Testing__` after Reload Plugin Data**, three zero-trace trials that SketchUp rolled back completely:
    - an inside-out cube mesh was turned outward, and a cube with two wrong faces had those two flipped; both measured +8,000,000,000 mm³;
    - unnamed solids were named "Box 1000 x 1000 x 1000", "Cylinder 600 x 600 x 900" and "Extruded rectangle 1200 x 600 x 300";
    - a subtract kept the target's name and gave the exact volume, 840,000,000 mm³;
    - a cutter 19 m away was refused instantly with both boxes;
    - an open box was refused as "has 4 open edges (holes)".

### Validation Checklist
- [ ] Restart the MCP server or client, so agents see the new tool descriptions. SketchUp already reloaded 1.0.2 in `MCP__Testing__`; other windows need Reload Plugin Data.
- [ ] Ask an agent to cut a cylinder out of a box whose top face lies exactly on the cylinder's top. The error names the tool and suggests extending it 1 mm. Extended, the subtract works.
- [ ] Rebuild the scroll corbel. Any boolean result with holes is flagged in the same call, and the agent undoes it rather than hitting "Not a solid" on the next step.
- [ ] `view_capture` shows "Captured ... in N s" in the activity log.

## -----------------------------------------------------------------------------

## Na SketchUp MCP | Version 1.0.1 - 30-Sep-2026 - Every Object Gets an Outliner Name

- **The problem.** Agent-made objects showed in the Outliner as a column of plain "Group" entries (Adam's `MCP__Testing__` model), so nothing could be found by name. A group was only named when the agent passed `name`.
- **The fix, in the bridge.** Every group or component it creates now gets a name.
  - The agent's `name` always wins.
  - Without one, `Na__Creation__EnsureName` (in `06__.../Na__SketchUpMcp__BridgeHelpers__Creation__.rb`) names it from its kind and world size in the call's unit, and adds a warning telling the agent to pass `name` next time. Examples:
    - `Box 1200 x 600 x 150`
    - `Extruded rectangle 6000 x 4000 x 2700`
    - `Mesh 3000 x 2000 x 450`
    - `3D text "NOBLE"`
    - `Group 4000 x 215 x 2400` for `group_create`
    - `Cut solid ...` / `Union ...` for a boolean whose target had no name
  - A component gets the name on its definition, so the Outliner shows `<Box 1200 x 600 x 150>` the way it shows any component. One named only through `definition_name` is left alone.
  - SketchUp 2026 already names new section planes (`Section 1`, `Section 2`...), which a live trial confirmed. That name is kept. Only a section left blank would get `Plan section at 1200` / `Section at x = 3000`.
- **Copies keep their name.** `entity_transform` copies and arrays of groups now set the source's name, tag, material, shadow flags and attributes explicitly, as component copies already did. `Group#copy`'s documentation doesn't promise them.
- **Agents are told to name.**
  - The `name` parameter's description, five creation tools, `result_name` and `section_plane` now say the name is how the user finds the object in the Outliner.
  - It is in the server instructions (1,794 of 2,048 characters), the agent guide (now "The Seven Rules", plus a pitfall) and the bundled `sketchup-modelling` skill.
  - Agents are asked to follow the naming style already in the model's Outliner.
- **Versions.** `bridge_version` and the registry `server.version` are now 1.0.1.
- **Validation.**
  - SketchUp's Ruby compiles all 42 files.
  - BridgeCore passes 45 of 45, including 10 new naming checks: sizes in mm and m, flat faces dropping the zero axis, rounding noise, plan and vertical section names, and oblique sections.
  - `ValidateApiUsage` passes (3,261 calls, 209 constants).
  - The Python server passes 24 of 24.
  - Not yet run in SketchUp: see the checklist.

### Validation Checklist
- [ ] **Reload Plugin Data** in SketchUp, then restart the MCP server or client so it picks up the new descriptions.
- [ ] Ask an agent for a box without naming it. The Outliner shows `Box 1200 x 600 x 150`, and the tool result carries the "No name was given" warning.
- [ ] Ask for "a wall called Wall - North". The Outliner shows exactly that.
- [ ] Copy a named group 3 times with `entity_transform copies: 3`. All four show the same name.
- [ ] Subtract an unnamed cutter from an unnamed box. The result shows `Cut solid ...`; with a named target it keeps the target's name.

## -----------------------------------------------------------------------------

## Na SketchUp MCP | Version 1.0.0 - 30-Sep-2026 - First Release: A Local MCP Server for SketchUp 2026

- **New plugin.** It lets any MCP client inspect, model and present the SketchUp model open on this PC: Claude Code, Claude Desktop, Codex (GPT-6 Astra), Cursor, VS Code and Gemini CLI. `Na__SketchUpMcp__Loader__.rb` boots `Na__SketchUpMcp__Modules__/`, laid out like Noble 3D Tools: `02__` data, `03__` core logic, `04__` bridge core, `05__` UI, `06__` helpers, `10__` handlers, `30__` Python server, `40__` tests, `80__` dev tools, `85__` docs, `91__` local config.
- **Architecture.**
  - A Python MCP server (stdlib only, Python 3.9+) talks stdio to the client and TCP to a Ruby bridge inside SketchUp.
  - The TCP link is 127.0.0.1 on port 8385, or the next free port of 10. Each request and reply is one JSON line and carries a per-session token.
  - The bridge is a non-blocking `UI.start_timer(0.05)` pump with a re-entrancy guard. It uses no threads and never blocks a read, so an idle or slow client can't freeze SketchUp.
  - Each SketchUp window (a separate process on Windows) writes `91__UserConfig__LocalOnly/Connections/Na__SketchUpMcp__Connection__<pid>.json`. `sketchup_status` lists every window and `select_pid` chooses one.
- **42 tools**, defined in one registry, `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json`:
  - status and model info;
  - model settings, file operations and purge;
  - query, get, outliner and collections;
  - selection and edit context;
  - measuring and ray tests;
  - drawing, nine manifold primitives, EntitiesBuilder meshes, push/pull and Follow Me;
  - geometry edits and solid booleans;
  - annotations, images and section planes;
  - groups and components;
  - transforms, delete and properties;
  - attributes, materials (including PBR), tags and scenes;
  - view get, set and capture (images returned to the agent);
  - undo and redo, send_action, Ruby eval, API lookup, and atomic batches with `"$0.id"` references.

  `--toolset core` keeps the 22 essentials for clients that limit tool counts.
- **Units and coordinates.**
  - Everything is world coordinates in mm (or `units`), degrees and persistent ids, at every nesting depth, inside open, rotated, mirrored and scaled groups.
  - It uses the stacked-local-axes rule from Noble Drawing Tools 5.1.2. `06__Plugin__BridgeHelpers/Na__SketchUpMcp__BridgeHelpers__Coordinates__.rb` holds the one formula. New groups are pinned to identity, and push/pull distances are divided by the scale along the normal.
- **Undo and safety.**
  - Each model change is one `start_operation("MCP: <Tool>", true)`, aborted on any error.
  - Batches are atomic by default.
  - The status dialog and Extensions menu have **Read-Only Mode** and **Allow Ruby Eval** switches.
  - File tools never overwrite or discard unless told to explicitly. Exporter and importer summary dialogs are forced off, and modal dialogs are answered automatically during eval.
  - A connection whose first line isn't JSON is dropped, which blocks browser attacks.
- **"No invented API", enforced in four layers.**
  - `02__.../..SketchUpApiIndex__.json` is generated from SketchUp's MIT `ruby-api-stubs`: 156 classes, 2,087 methods, up to 2026.1.
  - `40__Tests__Validation/Na__SketchUpMcp__Tests__ValidateApiUsage__.py` fails on any unknown method, constant, `Length::` unit, `SnapTo_*` / `PAGE_USE_*` name or route. A deliberately planted invented method, class and constant were all caught.
  - `ruby_eval` code is linted against the index.
  - When the bridge starts, it probes every tool's `api` list in the live SketchUp and refuses any tool whose dependency is missing.
- **Agent files for every model.**
  - `AGENTS.md` for coding agents, and `CLAUDE.md`, which imports it.
  - `85__Docs__AgentReference/`:
    - `Na__SketchUpMcp__ServerInstructions__.md`, which the server sends to every client;
    - `Na__SketchUpMcp__AgentGuide__.md` (also the resource `sketchup://guide/agent`);
    - `Na__SketchUpMcp__ClientSetup__.md`;
    - `Skills/sketchup-modelling/SKILL.md`, an open-format Agent Skill for Claude Code and Codex.
  - `../.mcp.json` registers the server for Claude Code sessions opened in the Plugins folder.
- **Prior-art survey** of about 40 GitHub projects, Trimble's connector, and the Blender and Rhino bridges:
  - **Trimble.** The official "SketchUp connector for Claude" (28-Apr-2026) is remote and works on cloud models only. There is no official local MCP.
  - **mhyrr/sketchup-mcp** (472★) is the template nearly everyone copied, and it was rejected:
    - no licence file;
    - a blocking `client.gets` on the UI thread, which freezes SketchUp;
    - Python and Ruby out of step on connections;
    - booleans that call `Entities#subtract`, which doesn't exist;
    - no undo operations;
    - results thrown away.
  - **zinin/sketchup-mcp2** (MIT) is the best-engineered one. It still had eval on by default with no auth, wasn't coordinate-safe inside open groups, and used deprecated `send_action` for undo.
  - Ideas were adopted from zinin, Ringophilia and dcc-mcp (all MIT), plus the forks' timer-reentry and modal-guard fixes. **No third-party code was copied.** Notices are in `85__.../Na__SketchUpMcp__ThirdPartyNotices__.md`.
  - **Port 9876** is used by Blender MCP and most SketchUp bridges, and a fixed port collides when a second SketchUp window opens. So this bridge uses 8385 with a port search and per-process discovery.
- **Bugs found by live testing and fixed:**
  - Spheres were not manifold (`Math.sin(π)` is not exactly 0); the poles are now exact.
  - World bounds were inflated inside rotated or scaled parents; they now use the tight bounds of the real geometry.
  - Text reported a material.
  - A 2-point rectangle ignored `normal`.
  - The live checks also caught an invented `copy_with_parent_safety` call and an undocumented `material.texture = nil`. Both were removed before release.
- **Validation.**
  - `ValidateApiUsage` passed: 42 tools, 167 API dependencies, 41 Ruby files, 3,210 method calls, 207 constants and 42 routes.
  - SketchUp's bundled Ruby 3.2.2 compiled all 42 `.rb` files. `Na__SketchUpMcp__Tests__BridgeCore__.rb.test` passed 35 of 35: linear maths, units, params, and the socket server over real TCP (token, HTTP drop, idle client, api_probe).
  - `Na__SketchUpMcp__Tests__PythonServer__.py` passed 24 of 24 MCP protocol tests against a fake bridge. `--check` reached the live bridge.
  - The live self-test in SketchUp Pro 26.2.243 found all 167 dependencies.
  - **Live, zero-trace.** Each check was an atomic batch whose last step fails, so SketchUp rolled everything back:
    - primitive volumes matched their formulas exactly;
    - a box placed at a world point inside a 45°-rotated group, inside a 30°-rotated, moved, 2×1.5×1-scaled group, landed exactly there;
    - booleans, `move_to` and extrusion direction were correct;
    - `view_capture` returned an inline PNG and restored the camera;
    - Reload Plugin Data reloaded 40 files with 0 errors.
  - The Untitled template window was checked afterwards: its geometry, materials, tags and scenes were unchanged, and its camera and active scene were restored.
- **Known limits.**
  - Push/pull *inside an open, non-uniformly scaled group* follows the scale-along-normal rule but has not been measured live (see the checklist).
  - The API index stops at SketchUp 2026.1. For 2026.2 additions, confirm with `ruby_api_lookup {live: true}`.
  - Windows only (tested); the code has no Mac-specific paths, but Mac is untested.
  - `sketchup_send_action` is kept for picking native tools. SketchUp 2026.2 deprecates `send_action`.
  - Models opened before this plugin was installed have no bridge until SketchUp restarts.

### Validation Checklist
- [ ] Restart SketchUp. **Extensions > Na SketchUp MCP** shows **Bridge Running** ticked. The Status Dialog shows the port, and the API self-test reports 0 unavailable.
- [ ] Claude Code: approve `.mcp.json` when asked, or run the `claude mcp add` line from the Status Dialog. `claude mcp list` shows `sketchup` connected. Ask "What's in my SketchUp model?"; it calls `sketchup_status` and `outliner_tree`, then shows a capture.
- [ ] Open a second model. `sketchup_status` lists two instances, and `select_pid` switches between them.
- [ ] In a scratch model, make a group that is moved and rotated, nested three deep. Ask the agent for a 500 mm box at a world point you chose, inside the innermost group. Check it with the Tape Measure.
- [ ] **Unmeasured case.** Double-click into a non-uniformly scaled group (e.g. scale 2 in X only). Ask the agent to push/pull a face inside by 500 mm along X. The Tape Measure should read exactly 500.
- [ ] Each agent change is one Ctrl+Z step named `MCP: ...`. A failed batch leaves nothing behind.
- [ ] With **Read-Only Mode** on, a create call is refused as `read_only` and `view_capture` still works. With **Allow Ruby Eval** off, `ruby_eval` is refused.
- [ ] Codex (GPT-6 Astra): `codex mcp add ...` plus the timeouts from `Na__SketchUpMcp__ClientSetup__.md`. Ask it for `sketchup_status`.
- [ ] Quit SketchUp. Its `Na__SketchUpMcp__Connection__<pid>.json` disappears from `91__UserConfig__LocalOnly/Connections`.
- [ ] `git status` does not list `91__UserConfig__LocalOnly` or `__pycache__`.

## -----------------------------------------------------------------------------
