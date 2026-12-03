# AGENTS.md - Na SketchUp MCP

These are instructions for AI coding agents working **on** this plugin: Codex / GPT, Claude Code, Cursor, Gemini, Copilot and others.
**To model in SketchUp through the server, read `85__Docs__AgentReference/Na__SketchUpMcp__AgentGuide__.md` instead.** The server also serves it as the MCP resource `sketchup://guide/agent`.

## What This Is

A local MCP server that lets any MCP client inspect and edit the model open in SketchUp 2026/2027 on Windows. It has 104 tools, and every SketchUp API call it makes is checked against the official API index.

```
MCP client --stdio--> Python server (30__McpServer__Python, stdlib only)
           --TCP 127.0.0.1:8385..8394, one JSON object per line, session token-->
           Ruby bridge inside SketchUp (04__ + 06__ + 10__, UI.start_timer pump)
           --> SketchUp Ruby API (main thread only)
```

Each SketchUp window is its own process with its own bridge. It writes `91__UserConfig__LocalOnly/Connections/Na__SketchUpMcp__Connection__<pid>.json` (port and token); the Python server reads those files to find it.

## Layout

| Path | Holds |
|---|---|
| `../Na__SketchUpMcp__Loader__.rb` | The file SketchUp boots. It requires `02__Plugin__CoreAppData/01__CoreAppLoaders/Na__SketchUpMcp__CoreAppLoaders__Main__.rb` (menu, toolbar, observers, auto-start) |
| `02__Plugin__CoreAppData/` | `AppConfig` (defaults and limits); **`ToolRegistry` (the single source of truth for every tool)**; the generated `SketchUpApiIndex` and `RubyCoreNames` (never edit these by hand) |
| `03__Plugin__CoreAppLogic/` | PathResolver, ConfigLoader (AppConfig + user settings), ActivityLog, DialogManager (status dialog), ReloadManager |
| `04__Plugin__BridgeCore/` | SocketServer (non-blocking pump), ConnectionFile, ClaimManager (PID-scoped read/write claims), CommandRouter (routes, undo wrapping, batches), McpError, ApiSelfTest |
| `05__Plugin__UserInterface/` | Status dialog HTML, CSS and JS |
| `06__Plugin__BridgeHelpers/` | Params, Units, LinearMath, **Coordinates**, EntityResolver, Traversal, Serializer, Creation |
| `10__BridgeHandlers/` | One file per tool family. Each public method is `Na__Handlers__X__Y(params, ctx)` and returns a Hash |
| `30__McpServer__Python/` | The MCP server: protocol, registry, schema validation, tool runner, bridge client, API index and lint, resources and prompts |
| `35__VisionWorker__Python/` | The match photo vision worker (1.0.40): numpy, SciPy and OpenCV, run by the server as a child process so the server itself stays standard library only |
| `40__Tests__Validation/` | Validators and test suites (below) |
| `80__DevTools__ApiIndexBuilder/` | Rebuilds the API index from SketchUp's `ruby-api-stubs`, and the Ruby core names from SketchUp's own Ruby |
| `85__Docs__AgentReference/` | Server instructions, agent guide, client setup, the modelling skill, third-party notices |
| `91__UserConfig__LocalOnly/` | Created at runtime: connection files, captures, user settings. Git-ignored |

## Commands

Run these from this folder. There is no system Ruby: the Ruby checks use SketchUp's bundled Ruby 3.2 DLL. All five must pass before you hand work back.

```bash
python 40__Tests__Validation/Na__SketchUpMcp__Tests__ValidateApiUsage__.py
python 40__Tests__Validation/Na__SketchUpMcp__Tests__RunRubyChecks__.py
python -B 40__Tests__Validation/Na__SketchUpMcp__Tests__PythonServer__.py
python 30__McpServer__Python/Na__SketchUpMcp__Server__Main__.py --check
node --check 05__Plugin__UserInterface/Na__SketchUpMcp__UiBridge__.js
```

The vision worker has its own end-to-end test (a synthetic house through a known camera, lens and crop); PythonServer
runs it too when the Python has numpy, SciPy and OpenCV:

```bash
python 35__VisionWorker__Python/Na__SketchUpMcp__VisionWorker__MatchPhoto__.py --selftest
```

- **`ValidateApiUsage`: "no invented API".** It checks that:
  - every registry `api` dependency exists in the index;
  - every `.method` call in the bridge is SketchUp API, Ruby 3.2 core or stdlib, or defined here;
  - every `Sketchup::`/`Geom::`/`UI::` constant, top-level constant and `Length::` unit exists;
  - every tool has a route, and every route has a method.
- **`RunRubyChecks`** compiles every `.rb` file, then runs the `*.rb.test` suites. The `.rb.test` extension keeps Reload Plugin Data from ever loading a test into SketchUp.
- **`PythonServer`** covers MCP protocol behaviour against a fake bridge: both protocol eras, validation, errors, images, resources and prompts.

## Hard Rules

1. **Never invent SketchUp API.** Look up each class and method with `ruby_api_lookup` or in `02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__SketchUpApiIndex__.json` before you use it. Add every method a tool cannot work without to that tool's registry `api` list; the live self-test probes them when the bridge starts. Anything newer than the index (SketchUp 2026.2 additions) must be checked live with `ruby_api_lookup {live: true}`.
2. **The coordinate rule.**
   - Every public coordinate is world space. SketchUp's rule: "In the active drawing context and all its parent coordinate systems all coordinates are global. In all other coordinate systems they are local."
   - Use only `Na__Coordinates` / `Na__Creation` / `Na__Serializer` for conversions, and never write transformation maths inside a handler.
   - A new group inside an open context must be pinned to identity before world points go in (`Na__Coordinates__PinGroupToIdentity`).
   - Test changes in the matrix under Live Testing below: a wrong conversion is invisible at the origin, and two opposite errors cancel in translation-only groups.
3. **Undo.** Handlers never call `start_operation`. The router wraps each mutating call in one `start_operation("MCP: <title>", true)` and aborts it on any exception. Tools that manage undo themselves have `"operation": false` in the registry.
4. **Refuse, don't guess.** Raise `Na__McpError.new(code, message, hint)` with a hint that names the fix. Refuse out-of-range values; never clamp them silently. The codes are listed in `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__McpError__.rb`.
5. **Main thread, never blocking.** No threads, blocking reads or `sleep` in the bridge, and no modal UI (`UI.messagebox` and the like) in handlers. The timer pump must return quickly on every tick.
6. **Python is stdlib only, 3.9+.** stdout is the MCP channel, so never `print`: log to stderr through the logger.
7. **The registry is the contract.**
   - Descriptions stay at or under 2,048 characters (currently at most about 950).
   - Every `input_schema` has `additionalProperties: false`, and reuses `common_schemas` through `{"$use": "name"}`.
   - Tool names match `[a-z][a-z0-9_]*`.
8. **Naming and style (the Na__ plugin conventions).**
   - Files are `Na__SketchUpMcp__<Area>__<Purpose>__.<ext>`, and modules `Na__SketchUpMcp::Na__<Name>`.
   - Public methods are `Na__<Module>__<Action>`. Always call them with an explicit receiver (`self.` or the module): a capitalised bare call parses as a constant and raises NameError.
   - Private helpers are `na_snake_case`.
   - Indent 4 spaces. Every file has the header block, `REGION | ...` / `endregion` blocks and the `END OF FILE` footer. Match the density of the surrounding comments.
9. **Edit the live Plugins folder**, never a git worktree: SketchUp only loads the live folder.
10. **Reload Plugin Data uses `load`.** Methods and constants deleted from the source survive until SketchUp restarts. Replace an override explicitly, or ask the user to restart.
11. **CRLF files.** Some files may have Windows line endings, which break exact-match edit tools. Patch those with a small Python script (read, `replace`, write), never a shell heredoc.
12. **Keep the user's models safe.** Don't commit, push, or change the user's MCP client configs unless asked.

## Adding or Changing a Tool

1. Registry (`02__Plugin__CoreAppData/Na__SketchUpMcp__CoreAppData__ToolRegistry__.json`): add name, title, `runs_on`, `handler_key`, `mutates`, `operation`, `timeout_s`, annotations, the `api` list, description and `input_schema`. Add it to `toolsets.core` only if a small client really needs it.
2. Handler: add a public `Na__Handlers__<Family>__<Action>(params, ctx)` in `10__BridgeHandlers/`.
   - Read parameters only through `Na__Params`, lengths through `Na__Units`, ids through `Na__EntityResolver`, and parents through `Na__Creation__Prepare` or `Na__Coordinates__ResolveContainer`.
   - Return world coordinates in `ctx[:unit]`.
   - Push notes for the agent onto `ctx[:warnings]`.
3. Route: add it to `NA_HANDLER_ROUTES` in `04__Plugin__BridgeCore/Na__SketchUpMcp__BridgeCore__CommandRouter__.rb`. A new file also needs its `require_relative` in the CoreAppLoaders main file.
4. Run the five commands above.
5. In SketchUp use **Extensions > Na SketchUp MCP > Reload Plugin Data**, then restart the MCP server. A running server notices a changed registry file and sends `notifications/tools/list_changed`.
6. Live test (below), then add a devlog entry.

## The Component Library Seam (asset_library, asset_library_edit)

- **Where the rules live.** Both tools are thin. `10__BridgeHandlers/Na__SketchUpMcp__Handlers__AssetLibrary__.rb` resolves the component to save and forwards everything else to Adam's Component Editor Tools. That module is `../Na__Noble3dModellingTools__Modules__/10__PluginModules/21__SourceCode__ComponentEditorTools/12__McpOperations`, and its entry point is `Na__ComponentEditorTools::Na__McpOperations.Na__ComponentEditorTools__McpRead` / `...McpEdit`.
- **Its refusals.** `Na__McpOperationsError` carries a code, message, hint and details, and the handler turns it into `Na__McpError`. If that plugin is not loaded, both tools refuse with `unsupported`.
- **The convention** (names, codes, taxonomy defaults, the archive date suffix) lives in `07__UserData/Na__ComponentEditorTools__LibraryConvention__.json`, not in code.
- **Undo.** The library code opens files inside its own operation, which it always aborts. So `asset_library` does not mutate, `asset_library_edit` has `"operation": false`, and both are in `NA_BATCH_FORBIDDEN`.
- **Validation.** `ValidateApiUsage` counts every def in that module as defined, and checks the `12__McpOperations` files and the library SafeLoad like the bridge itself. The seam's own suite runs with SketchUp's Ruby:
  ```bash
  python 40__Tests__Validation/Na__SketchUpMcp__Tests__RunRubyChecks__.py ../Na__Noble3dModellingTools__Modules__/10__PluginModules/21__SourceCode__ComponentEditorTools/tests/mcp_operations_unit.rb.test
  ```
- **Reloading.** A change to the seam needs Reload Plugin Data in Na Noble3d Modelling Tools (the Component Editor dialog's Settings, or the main plugin), as well as in this plugin.

## The Element Assembly Studio Seam (entity_studio, entity_studio_edit)

- **Where the rules live.** Both tools are thin, like the library seam. `10__BridgeHandlers/Na__SketchUpMcp__Handlers__EntityStudio__.rb` resolves what the call names (`instance_id`, a wall by `wall_id` / `path` with its reported-to-world transform, `opening`, `run`, `position`, `direction`, `outside`) and forwards to Adam's Element Assembly Studio Pro 2.6.0 (also called Entity Studio Pro): `../Na__ArchTools__ElementAssemblyStudioPro__Modules__/02__Src__AppModules/60__System__McpOperations` (7 files: Main, Catalogue, Validation, SideEffects, Openings, Elements, Presets), entry points `Na__AssemblyStudio::Na__McpOperations.Na__AssemblyStudio__McpRead` / `...McpEdit`. It returns a placed element as `instance_object`; the handler swaps it for its id and world bounds.
- **One build path.** The seam calls the plugin's shared pipelines (`na_pipeline_*` in the WindowSystem DialogCallbacks, the InteriorDoorSystem and Cabinetry DialogRouters), which the dialog's own handlers call too. Never build through an engine directly from here: the pipeline adds the fuse, edge colour, name and save steps.
- **Settings.** Generated from the dialog's own control files into `02__AppData/Na__AssemblyStudio__ParameterCatalogue__.json` (`65__Dev__DevTools/...ParameterCatalogue__.js`, `--check`). Values are refused, never clamped. The dialog's JS-only rules have Ruby twins in the seam that name the JS they mirror.
- **Its refusals.** `Na__AssemblyStudio::Na__McpOperationsError` (code, message, hint, details) becomes `Na__McpError`. Without the plugin, both tools refuse with `unsupported`.
- **Undo.** The pipelines open and commit their own operation with the dialog's names, so `entity_studio_edit` has `"operation": false` and is in `NA_BATCH_FORBIDDEN`. `build` refuses inside an open group (a `dry_run` does not).
- **Test model.** `../Na__ArchTools__ElementAssemblyStudioPro__Modules__/65__Dev__DevTools/TestModels/Na__AssemblyStudio__McpTestbed__.skp`: open it in its own window (`sketchup_open_window`), never test in Adam's models.
- **Validation.** `ValidateApiUsage` counts every def under `02__Src__AppModules` as defined, and checks the `60__System__McpOperations` files like the bridge.
- **Reloading.** A change to the seam needs Element Assembly Studio's Reload Scripts (or `entity_studio_edit {action: "reload"}`) as well as this plugin's Reload Plugin Data.

## The Assembly Run Seam (assembly_run, assembly_run_edit; 1.0.36 to 1.0.38)

- **What a run is.** Element Assembly Studio Pro 2.7.0's Assembly Run Studio: ONE master component (`ARN001__AssemblyRun__<name>`) holding a path, its legs, the spans along each leg (each an instance of a panel type's one element) and the columns and corners between them. Modes Frames and Cabinets. The plugin's `85__Docs__AppDocumentation/Na__AssemblyStudio__Architecture__.md`, section "Assembly Runs", is the reference.
- **Where the rules live.** `10__BridgeHandlers/Na__SketchUpMcp__Handlers__AssemblyRun__.rb` is thin: it resolves `instance_id` to the run's instance, `path` and `side` to model points, and forwards to `Na__AssemblyStudio::Na__McpOperations.Na__AssemblyStudio__McpRunRead` / `...McpRunEdit` in `../Na__ArchTools__ElementAssemblyStudioPro__Modules__/02__Src__AppModules/60__System__McpOperations/Na__AssemblyStudio__McpOperations__Runs__.rb`. Layout rules, limits and refusals are the plugin's; never copy one here. An older plugin is refused with the version needed.
- **Lengths.** `path`, `path_local` and `side` follow the call's `units`. Inside `settings`, `panel_types`, `legs` and `corners` every length is mm, as the dialog stores them.
- **Undo.** The run pipeline opens one operation and the element pipelines join it (`Na__OperationScope` in the plugin), so a run of any size is one step. `assembly_run_edit` has `"operation": false`, is in `NA_BATCH_FORBIDDEN` here and in `Server__ToolRunner__.py`, and has `timeout_s: 300`.
- **Panels.** A span is an ordinary element: `entity_studio inspect` and `entity_studio_edit update` take its `instance_id` (from `assembly_run inspect`). Its width and height (and side frames on a fused run) are the run's, and a change to them there is refused with the fix. An `update` with a run open for editing closes it first: in an open context SketchUp writes world coordinates.
- **What a panel is, and which way a run faces (1.0.37, plugin 2.7.2).** `set_span_type` with `product` changes one span's product (a new type when it shares its type, else its own type changes); `update` may give a built type another `product`. Either way the element is built again from that product's start. `flip_side` turns a run inside out by storing its path reversed, so leg and span numbers change: read them again with `inspect` before the next call that names a span. The rules are `Na__RunEdits` in the plugin (`na_set_span_product!`, `na_set_type_product!`, `na_flip_side!`), shared with the dialog.
- **One cill, and a fused framework in one piece (1.0.38, plugin 2.7.3).** `JoinCills` (on unless false; always on when fused) builds one cill and one internal window board along the run, mitred round every corner, in place of each panel's own; `CillHeight_mm` and `CillProjection_mm` size the cill. `FuseFramework` builds every frame member (window heads and bottom rails, mullions, jambs, blocks, corner posts) as one solid round frameless windows. `inspect` and `layout` report the stretches (`cills`, `boards`). Where they break and why: the plugin's `Na__RunCills` header. A joined panel's own cill and board, and a fused window's head and bottom, belong to the run: `entity_studio_edit update` refuses them.
- **Test model.** As the Element Assembly Studio seam: a copy of its testbed in its own window. Never build runs in Adam's models to try something.
- **Reloading.** As the Element Assembly Studio seam. New plugin files (2.7.0 adds a folder) need SketchUp restarted once.

## The Point Cloud Viewer Seam (point_cloud_state, point_cloud_clip, point_cloud_view, point_cloud_slice, point_cloud_fit, point_cloud_check, point_cloud_heightmap; point_cloud_ortho_plane through the Ortho module)

- **Where the rules live.** Every point cloud tool is thin. `10__BridgeHandlers/Na__SketchUpMcp__Handlers__PointCloud__.rb` reads the call's lengths into inches, turns `ids` into world bounds for `around`, picks the capture path for images and passes `per_inch`. Everything else is in Adam's Na Point Cloud Viewer: `../Na__PointCloudTools__PointCloudViewer__Modules__/02__Src__AppModules/95__System__McpOperations`, entry points `Na__PointCloudViewer::Na__McpOperations.Na__PointCloudViewer__McpRead` / `...McpEdit`. It multiplies every length it returns by `per_inch`, so results are in the call's units.
- **Its refusals.** `Na__PointCloudViewer::Na__McpOperationsError` (code, message, hint, details) becomes `Na__McpError`. Without the viewer (0.13.1 or newer), every one refuses with `unsupported`.
- **Undo.** The viewer writes a clip box in its own operation ("Point Cloud: ..."), so `point_cloud_clip` has `"operation": false`, reports `undo_step`, and is in `NA_BATCH_FORBIDDEN`. `point_cloud_view` changes view settings only (no model change, not undone by a rollback). `point_cloud_state` and `point_cloud_slice` do not mutate.
- **The engine.** Counts use `napc_box_count`, images `napc_render_png`; histograms, density images and points use the ABI 9 calls `napc_box_grid` and `napc_box_points` (viewer 0.14.0, ARCHITECTURE section 29), one pass over the cloud whatever the bins or pixels. With a viewer before 0.14.0, `points` and `density` refuse with `unsupported`.
- **Overlays (1.0.13, viewer 0.14.1).** `point_cloud_slice overlay_ids`: the handler collects world edge segments (through `Na__Serializer` / `Na__Coordinates`, soft and hidden edges left out) and the seam draws them in red. `view_capture include_point_cloud`: after `write_image`, with the capture's camera still set, the seam's `composite` draws the clouds on show over the file in place (the live overlay's camera maths; SketchUp keeps the vertical field of view for any image shape). A composite problem is a warning, never a failed capture.
- **Fitting (1.0.14, viewer 0.14.2).** `point_cloud_fit` reads lengths here and calls the seam's `fit`, which takes an even sample of the box from `napc_box_points` and fits it in pure Ruby (`95__System__McpOperations/Na__PointCloudViewer__McpOperations__Fit__.rb`: RANSAC, then least squares on the inliers). Its own suite: `tests/mcp_fit_unit.rb.test`.
- **Checking (1.0.15, viewer 0.14.3).** `point_cloud_check` turns every visible face under `ids` into world triangles (`Face#mesh`, `Na__Serializer__ToWorld`, the face's world normal), each labelled with its part (a group or component directly inside an id), and the seam's `check` measures an even sample of the cloud against them (`...McpOperations__Check__.rb`: a grid of cells `reach` wide; suite `tests/mcp_check_unit.rb.test`).
- **Heights (1.0.16, viewer 0.14.4).** `point_cloud_heightmap` reads lengths, the path and file names here (`na_save_path`, `na_image_path`; a grid-only key on a profile, or the reverse, is refused before the viewer is asked) and calls the seam's `heightmap` or `profile`, which bin an even sample of the box (a profile reads one box per piece of its path) in pure Ruby (`...McpOperations__Height__.rb`: a counting sort, percentiles by pc_terrain.py's rank rule, its rasters.npz layout for files; suite `tests/mcp_height_unit.rb.test`).
- **A parameter added to an existing tool (1.0.19).** List it in the registry's top-level `property_since` (`"tool.parameter": "x.y.z"`, the bridge version that reads it). A window not yet reloaded would ignore it and answer as if it were not there; the server pings that window's bridge before such a call and refuses it with the fix (Reload Plugin Data).
- **Angled slices (1.0.19, viewer 0.14.6).** `frame` on `point_cloud_slice` and `point_cloud_heightmap`: `na_frame` turns the origin into inches and an `id` into that group's world origin and axes (`Na__Serializer__ToWorld`); the seam folds the frame into the cloud's transform (`...McpOperations__Frame__.rb`), so the engine needs no change. It refuses `unsupported` unless the viewer lists 'frame' in `NA_FEATURES`.
- **Turned clip boxes (1.0.35, viewer 0.14.8, feature 'turned_clip').** A cloud's own clip box may be turned: `turned` (origin, x_axis, y_axis and its own min/max, inches) beside `min`/`max`, which are then the level box round it (`50__System__ClipBox/Na__PointCloudViewer__ClipBox__Turned__.rb`, ARCHITECTURE section 37). `point_cloud_clip` box with `frame` sets one (`na_clip_frame`, then the seam's `na_clip_turned_box`), `state` reports it under `clip.turned`, and `composite` draws a saved one by the same fold. Refused `unsupported` without the feature.
- **Ortho planes (1.0.34, viewer 0.14.7, feature 'ortho'). `composite` takes, for that render only, `clouds`, a turned clip box (`clip_frame` with `clip_min` / `clip_max`: the cloud's transform and the camera are both folded into the frame, so the engine's level box is level there; the Crop and Cut view is off for it), `look` (`point_size_px`, `opacity_percent`, `colour_mode`) and `dot_px` (output pixels, 1 to 64). Nothing is written to a cloud's record. A new read, `spacing` (framed), gives the points' spacing from an even grid of cells: the median and `spacing_sparse` (the 25th percentile). Only the Ortho module calls these today (next section).
- **Review rules (1.0.17, viewer 0.14.5).**
  - A key sent as `null` is not given: read presence with `Na__Params__Has`, never `params.key?`.
  - What the check and the overlays measure or draw is what SketchUp shows (`na_shown?`: not hidden, tag and tag folders on; `na_walk_shown` never enters a hidden group).
  - A capture's `save_path` must carry the image's extension (`na_capture_path`).
  - The composite follows a scene the call activated only outside an MCP operation (`ctx[:in_operation]`).
- **Validation.** `ValidateApiUsage` counts every def and `attr_*` accessor in the viewer's modules as defined, and checks the seam like the bridge. The seam's own suite runs with SketchUp's Ruby:
  ```bash
  python 40__Tests__Validation/Na__SketchUpMcp__Tests__RunRubyChecks__.py ../Na__PointCloudTools__PointCloudViewer__Modules__/02__Src__AppModules/95__System__McpOperations/tests/mcp_operations_unit.rb.test
  ```
- **Reloading.** A change to the seam needs the viewer's Reload Plugin (Settings) as well as this plugin's Reload Plugin Data.

## The Ortho Module Seam (point_cloud_ortho_plane, 1.0.34)

- **Where the rules live.** One build path, two front doors. The capture and the plane live in Noble 3D Tools' Ortho module: `../Na__Noble3dModellingTools__Modules__/10__PluginModules/34__SourceCode__ToScaleOrthoTextureMaker/Na__Noble3dModellingTools__ToScaleOrthoTextureMaker__PointCloudOrtho__.rb`, entry `Na__Noble3dModellingTools::Na__ToScaleOrthoTextureMaker__PointCloudOrtho.Na__ToScaleOrthoTextureMaker__PointCloudOrtho__Make(spec)` (inches), with the frame makers beside it (`__FrameStandard`, `__FrameWall`, `__FrameCamera`, `__FrameFace`, `__AutoV`). The Ortho tab's Point Cloud Ortho Plane button (`..._PointCloudOrthoButton__.rb`) calls the same entry. The handler (`Handlers__PointCloud`, region Ortho Plane: `Na__Handlers__PointCloud__OrthoPlane`, `na_ortho_*`) only reads lengths, the view, wall or frame, and forwards; `Na__PointCloudOrthoError` (code, message, hint, details) becomes `Na__McpError`.
- **It calls the viewer** through its public seam (`composite`, `spacing`, `histogram`, and `state` for view `clip`), and refuses `unsupported` unless the viewer lists 'ortho' in `NA_FEATURES` (0.14.7).
- **View `clip` (1.0.35, Noble 3D Tools 0.9.49):** `__FrameClip` reads the cloud's clip box from the viewer's `state` and gives the frame square to its front face, its size as the extent and its depth as the slab; the handler's `from_clip` fills extent and depth only where the call leaves them out.
- **Undo.** The capture hides the model inside an operation it always aborts, then the plane is ONE operation of its own ("Point Cloud Ortho Plane"). So the tool has `"operation": false` and is in `NA_BATCH_FORBIDDEN` (Ruby and Python).
- **The plane** follows Adam's decisions (spec section 12): a textured face on white, in front of the geometry along the view (ray tests, existing `REF__DrawingPlane__` planes skipped, depth on the 5 mm grid from the model origin), `REF__DrawingPlane__<View>__PointCloudOrtho__<name>` on `06__Drawings`, stamped with `Na__Ortho__Capture` so the tab's Export works on it.
- **Validation.** `ValidateApiUsage` checks the Ortho module's `*PointCloudOrtho*.rb` files as a partner root (`NA_ORTHO_ROOT`). The core's own suite runs with SketchUp's Ruby:
  ```bash
  python 40__Tests__Validation/Na__SketchUpMcp__Tests__RunRubyChecks__.py ../Na__Noble3dModellingTools__Modules__/10__PluginModules/34__SourceCode__ToScaleOrthoTextureMaker/tests/point_cloud_ortho_unit.rb.test
  ```
- **Reloading.** A change to the core needs Noble 3D Tools' Reload as well as this plugin's Reload Plugin Data; a change to the viewer's side, the viewer's Reload Plugin too.
- **Spec:** `85__Docs__AgentReference/Specs/Na__SketchUpMcp__Spec__PointCloudOrthoPlane__.md`.

## The TrueVision GLB Builder Seam (truevision_export, truevision_export_edit, truevision_publish)

- **Where the rules live.** All three tools are thin. `10__BridgeHandlers/Na__SketchUpMcp__Handlers__TrueVisionExport__.rb` checks the action, drops keys sent as `null` and forwards to Adam's TrueVision GLB Builder: `../Na__TrueVision__GlbBuilderUtility__Modules__/07__Plugin__McpOperations` (2.14.0), entry points `TrueVision3D::GlbBuilderUtility::Na__McpOperations.Na__GlbBuilder__McpRead` / `...McpEdit` / `...McpPublish`, and `Na__GlbBuilder__McpActions` for the action lists. The registry's `action` enums, the handler's constants and that list must stay the same, one for one (a BridgeCore check compares all three).
- **Its refusals.** `TrueVision3D::GlbBuilderUtility::Na__McpOperationsError` (code, message, hint, details) becomes `Na__McpError`. Without the GLB Builder 2.14.0, every one refuses with `unsupported`.
- **The split is the safety.** `truevision_export` only reads (`fetch_r2` starts a job that lists R2 and changes nothing there). `truevision_export_edit` changes this model and this computer's files. `truevision_publish` reaches the live site: every action but `push_dry_run` needs `confirm` = the linked project's code, and so does every deletion in the edit tool. Never pass `confirm` unless the user asked for exactly that push, purge or deletion.
- **What it reuses.** The tab actions run the dialog's own handlers, handed `Na__McpDialog`, which records the status lines, reports and R2 reports they push and passes every script on to the real dialog when it is open. So a rule changed in the GLB Builder changes here too.
- **Undo.** Edit and publish have `"operation": false`: the seam opens one "TrueVision: ..." step per model setting (aborted when the handler ends on an error or warning), and the Scene Sync and point cloud settings open their own. Both tools are in `NA_BATCH_FORBIDDEN`.
- **Jobs.** Pushes, the dry run, R2 fetch and purge, and point cloud renders run as the GLB Builder's CloudJob, a Fiber resumed by a UI timer. The call answers at once; `truevision_export {action: "job"}` follows it. Never block inside SketchUp waiting for one: the bridge runs on the same thread, so the job would never move.
- **No message boxes.** A modal stops the bridge. The seam takes folders as parameters and calls three keywords added for it, each defaulting to the dialog's behaviour: `Na__UserInterface__BuildModelStatus(prune:)`, `Na__SitePlan__Write(on_stale:)` and `Na__DynamicReloader__ReloadAllScripts(quiet:)`.
- **Child processes.** Inside SketchUp 2026 a child's stdout never arrives (`Open3.capture3` or a file redirect), so anything that must read a child's answer has the child write a file (the seam's `python` check does).
- **Validation.** `ValidateApiUsage` counts every def in the GLB Builder (its `00__ArchivedVersions` left out) as defined, and checks the `07__Plugin__McpOperations` files like the bridge. BridgeCore loads the real seam beside this plugin for its checks.
- **Reloading.** A change to the seam needs the GLB Builder's Reload Scripts (or `truevision_export_edit {action: "reload"}`) as well as this plugin's Reload Plugin Data.

## The Agent Outliner Seam (agent_outliner, agent_outliner_edit)

- **Where the rules live.** Both tools are thin. `10__BridgeHandlers/Na__SketchUpMcp__Handlers__AgentOutliner__.rb` checks the action, drops keys sent as `null`, hands over the open model (`model_object`) and forwards to Adam's Agent Outliner (Na Noble3d Modelling Tools): `../Na__Noble3dModellingTools__Modules__/10__PluginModules/36__SourceCode__AgentOutliner/06__McpOperations`, entry points `Na__AgentOutliner::Na__McpOperations.Na__AgentOutliner__McpRead` / `...McpEdit`, and `Na__AgentOutliner__McpActions` for the action lists. The registry's `action` enums, the handler's constants and that list must stay the same, one for one (BridgeCore compares all three).
- **Its refusals.** `Na__AgentOutliner::Na__McpOperationsError` (code, message, hint, details) becomes `Na__McpError`. Without the Agent Outliner both tools refuse with `unsupported`.
- **What it reads.** Flags and comment threads live on each object in the dictionary `Na__AgentOutliner__Notes` (and on the model for its own thread); change history and what has been read live beside the model on this PC (`91__UserConfig__LocalOnly/ModelHistory`), never in it. The Outliner tells an agent's changes from Adam's by this plugin's files on the Ruby call stack (`engine.agent_stack_markers` in its AppConfig): keep request handling synchronous, or the change reads as Adam's.
- **Undo.** `agent_outliner_edit` has `"operation": false`: the seam opens one "MCP: Agent Outliner Edit" step only when it writes the model (a comment, flag, status, name or strip) and reports it as `undo`; `acknowledge` writes nothing into the model. The edit tool is in `NA_BATCH_FORBIDDEN`, and like every `mutates` tool it is refused in read-only mode, `acknowledge` included.
- **Validation.** `ValidateApiUsage` counts every def in the Agent Outliner as defined and checks its `06__McpOperations` files like the bridge. The Agent Outliner's own offline suite (doubles, mutation runner) is described in its DEVLOG.
- **Reloading.** A change to the seam needs the Agent Outliner's Reload Plugin Data (its Settings tab) or Noble 3D Tools' own, as well as this plugin's. The seam's action lists are replaced on every load (`remove_const`, then assign): never guard them with `unless defined?`, or a reload keeps the old list until a restart.
- **The waiting notice (1.0.28, Agent Outliner 0.1.9).** It is not a tool. `CommandRouter.na_with_notice` asks `Na__Handlers__AgentOutliner__Notice(model)` after every tool, error paths included, and never for `ping` or `api_probe`. That forwards to the seam's `Na__AgentOutliner__McpNotice`, and the answer goes on the response as `outliner`. The ToolRunner puts it first in the result JSON, or as an error's last line `Outliner: {...}`.
  - The seam caches it per model against `Na__Notes__Revision` (moved by every note write, an acknowledge, undo, redo, an abort, the standards saved), the tracker's notes digests and the counted objects' `valid?`. A call costs microseconds; never add a scan to it.
  - nil when nothing waits, when the seam is older than 0.1.9, or on any fault. A notice must never fail a call.
  - **Older servers (1.0.29).** A server before 1.0.28 drops the `outliner` key. So the server says it shows the notice itself, with `features: ["outliner"]` in every request (`BridgeClient`). For a request without it, the router also adds `Na__Handlers__AgentOutliner__NoticeLine` to `warnings` (or the notice to an error's `details`). Sessions started before an update then hear Adam as soon as the window's bridge is reloaded. Keep the `features` key on every request.
  - **Idle sessions** are not reached by any of this: an MCP server cannot wake a session that is not calling it. The 3D skill's `scripts/outliner_watch.py`, left running in the background, is what wakes them. It keeps `ModelHistory/Watch__<pid>.json` heartbeats, which the Agent Outliner's Send line counts.
- **Agents' pictures (1.0.28, Agent Outliner 0.1.9).** `images` on comment / reply are copied into `91__UserConfig__LocalOnly/ChatFromAgents` as `agt_...`, apart from Adam's pasted `ChatCache/img_...`. `Na__Chat__Path` picks the folder by the prefix.
- **A new action is a new value, not a new parameter** (1.0.23: `flags`, `threads`, `strip`). Add it to the registry enum, the handler's list and the seam's list, and to `property_since` as `"agent_outliner.action=<value>"`, so a window that has not reloaded is refused with "Reload Plugin Data" instead of a bare "unknown action".
- **Paths on Windows.** The Agent Outliner's local data sits about 195 characters deep, and SketchUp's Ruby cannot open a path of 260 or more (`Errno::ENOENT`). Keep any file name it writes short (its history files are `History__<20 characters>__<crc>.json`).

## The Profile Path Tracer Seam (profile_tracer, profile_tracer_edit, profile_tracer_library)

- **Where the rules live.** All three tools are thin. `10__BridgeHandlers/Na__SketchUpMcp__Handlers__ProfileTracer__.rb` checks the action, drops keys sent as `null`, resolves `path` (world points, one run or several), `path_edge_ids` (world segments; a curve's edge brings the whole curve, a group its own edges), `parent_id` (`Na__Coordinates__ResolveContainer`), `wrapper.origin` and `profile_face_id`, and hands over the model, `per_inch` and two resolvers, `world_of` (an instance's definition coordinates to world) and `path_of`. Everything else is in Adam's Na Profile Path Tracer (1.6.17): `../Na__ProfileTools__ProfilePathTracer__Modules__/02__Src__AppModules/60__System__McpOperations`, entry points `Na__ProfileTools__ProfilePathTracer::Na__McpOperations.Na__ProfileTracer__McpRead` / `...McpEdit` / `...McpLibrary`, and `Na__ProfileTracer__McpActions` for the action lists (read, edit, library, edit_no_undo). The registry's enums, the handler's constants and that list must stay the same, one for one (BridgeCore compares all three).
- **Its refusals.** `Na__ProfileTools__ProfilePathTracer::Na__McpOperationsError` (code, message, hint, details) becomes `Na__McpError`. Without the tracer every tool refuses with `unsupported`.
- **Undo, and batches.** `profile_tracer_edit` has `"operation": false` and opens "MCP: Profile Tracer Edit (<action>)" itself with `Na__CommandRouter__WithOperation`, so inside `batch_execute` it joins the batch's step. That works because the tracer's engines take `wrap_in_operation: false` (1.6.17: the build, the rebuild, the swap, the local-profile writers) and the seam never opens an operation. `open_dialog` and `reload` change no model and open no step; `reload` is refused inside a batch. `profile_tracer_library` writes files, not the model: it is in `NA_BATCH_FORBIDDEN`, and `overwrite` / `delete` need `confirm` = the key.
- **The coordinate rule.** A trace's parent space is world space as built. Built into a closed container it is pinned with that container's reported-to-world inverted (`parent_transformation:`), so it is what the dialog would make with the container open; reverse puts the flip on top of the pin. Read back, world = `world_of(trace)` x stored point.
- **Edge colours.** The sweep paints Adam's MTE edge materials from the tracer's registry, which used to load only when its dialog opened. The seam calls `Na__EdgeColours__EnsureLoaded` (the local DataLib cache, no download) before every sweep; without it the sweep falls back to raw `Na__ProfileEdge__<hex>` materials.
- **Validation.** `ValidateApiUsage` counts every def under the tracer's `02__Src__AppModules` as defined and checks the `60__System__McpOperations` files like the bridge. BridgeCore loads the real seam and runs its pure maths (edge chaining, stretch, scale).
- **Reloading.** A change to the seam needs the tracer's Reload Plugin Files (Settings tab, or `profile_tracer_edit {action: "reload"}`) as well as this plugin's Reload Plugin Data. Its action lists are replaced on every load (`remove_const`, then assign).

## The Sketch and Site Tools (1.0.30: sketch_read, input_pick, proposal_preview, geometry_offset_band, model_snapshot, model_diff, image_rectify; 1.0.33: image_flatten)

- **Why.** Corrett 64610 (12-Nov-2026): an agent turned a drone photo into a planting bed in three rounds; Adam redrew it in twelve minutes as plain parallel offsets of his terrace edge. These tools let him give intent fast and let an agent build a rule in one call. The rule they serve: precise inputs (CAD, drawings, orthophotos, scans, the model) are matched exactly; a site photo is only a reference, and the agent asks.
- **Where the rules live.** All plan maths is pure Ruby on plain arrays in `06__Plugin__BridgeHelpers/Na__SketchUpMcp__BridgeHelpers__PlanGeometry__.rb` (`Na__PlanGeometry`): chaining, line and arc fitting (with Adam's segment budget), parallel offsets (mitred, radial on arcs), end caps and insets, band outlines, a Hartley-normalised homography, polygon clipping, footprint overlap by scanline and outline distance. It has no SketchUp API, so `Tests__BridgeCore` checks it offline. The handlers are `Handlers__SketchIntake` (sketch_read, input_pick, proposal_preview), `Handlers__OffsetBand`, `Handlers__ModelDiff` and `Handlers__PhotoReference`.
- **Coordinates.** Edges are read to world through `Na__Serializer__ToWorld`; bands, proposals and photos go in through `Na__Creation` (world to reported) or at the root, pinned to the identity. Live 12-Nov-2026: the same bands built at the root and inside a moved, rotated, non-uniformly scaled group three deep had identical world vertices (404 of 404, 0.0 mm); a proposal drawn with a rotated group open landed on its world points. `Group#volume` is in the parent's units, so a band's reported volume is scaled by the container's determinant.
- **Waiting for Adam happens in the Python server.** `input_pick` and `proposal_preview` with `action: "wait"` are polled by `ToolRunner.na_wait` (short `result` / `status` calls every 0.5 s / 2 s) until he finishes, cancels or answers, an Agent Outliner notice arrives, or `wait_s` runs out. Never block in the bridge. The pick tool (`Na__PickTool`) is a plain SketchUp tool: InputPoint picks, red rubber band, Backspace, Enter or double-click, Esc; switching tools cancels it.
- **Undo.** sketch_read, input_pick, model_snapshot and model_diff never change the model. geometry_offset_band and image_rectify are one router step each. proposal_preview has `"operation": false`: its drawing and clearing open their own "MCP: Proposal Preview" step, and its question is the Agent Outliner's own step, so it cannot sit inside a batch. input_pick and proposal_preview are in `NA_BATCH_FORBIDDEN` (Ruby and Python).
- **image_rectify.** The photo becomes a material; `Face#position_material` with four pins gives SketchUp's projective mapping, checked live against the fit through a `UVHelper` (`mapping_check_px` 0.0 on the Corrett drone photo, 12 pairs). The face covers the image's footprint, kept clear of the horizon and cut to `region`. `path` is the image here, so it is kept away from `Na__Creation__Prepare` (which reads `path` as an instance path).
- **image_flatten (1.0.33).** Adam: "flatten out images, so you know the width of the window opening so you can draw a rough theoretical rectangle, warp the window to suit and create a image mapped to a rectangle to draw over, similar to sketchups texture markers". The pins (`corners`) and any known `points` fix a homography from the rectangle's plane to the photo (`Na__PlanGeometry`: an unknown height solved by least squares, else estimated from perspective); the photo's pixels are warped into a new PNG in pure Ruby on `Sketchup::ImageRep` bytes (top row first, BGR(A) on Windows; about 1.4 s a megapixel, 4 MP by default), saved never over a file (job folder's `01__ReferenceFiles/20__AgentProduction/11__Photos__Flattened` by default) and mapped plainly onto one face, `REF__PhotoPlane__<name>`, with the rectangle's outline in its own group. `ImageRep` refuses WebP and ignores a JPEG's EXIF orientation, so the handler reads the orientation and turns upright pins back to raw pixels. Live tests ran in a copy of Kann 64562 opened with `copy_to` (zero-trace), including the nested, rotated and scaled coordinate matrix.
- **Test windows.** Live tests ran in copies opened with `sketchup_open_window copy_to` (a Corrett copy and a blank template) and closed afterwards. A question posted from a proposal copies its picture into the Agent Outliner's `ChatFromAgents`: test the `ask` route in a blank model and delete the test picture.

## The Match Photo Tools (1.0.40: match_photo_solve, match_photo, match_photo_edit)

- **Why.** Adam, Cooper 62712, 25-Nov-2026: SketchUp's Match Photo done by an agent, his way (two red and two green
  axis lines, the longest and farthest apart, the origin on a known corner, the photo scaled to the mass he has), with
  the photo enhanced before it is embedded and the agent's fitted lines drawn on it, dotted, "so Adam can monitor the
  agent and see if its picked stupid perspective lines".
- **The API facts (SketchUp 2027, tested).**
  - No calibration in the Ruby API.
  - `Pages#add_matchphoto_page` keeps the camera given and sets its aspect ratio to the photo's.
  - A new scene's camera takes the view's `fov_is_height?` (false once a Match Photo scene has been shown), so
    `na_hold_focal` sets whichever fov gives the solved focal.
  - SketchUp shows the new scene once the call returns, even when the router rolls it back: `na_create` puts the
    user's scene and camera back on any refusal, and with `activate: false`.
- **Where the rules live.**
  - `match_photo_solve` (server): `30__McpServer__Python/Na__SketchUpMcp__Server__MatchPhoto__.py` (stdlib: the job,
    the out folder, the child process, the result shape) and the worker
    `35__VisionWorker__Python/Na__SketchUpMcp__VisionWorker__MatchPhoto__.py` (everything else: EXIF, enhancement,
    snapping, lens, centre of view, vanishing points, refine, readings, plus or minus, overlay, LSD suggestions).
  - The worker's Python is the server's own unless `defaults.vision_python` names another. Missing modules are refused
    `unsupported` with the pip line.
  - `match_photo` and `match_photo_edit` (bridge): `10__BridgeHandlers/Na__SketchUpMcp__Handlers__MatchPhoto__.rb`.
    Pinhole maths on plain arrays (`Na__LinearMath`), the record in the page's `Na__SketchUpMcp__MatchPhoto`
    dictionary, and the proof through `View#screen_coords` mapped through the photo's letterbox.
- **The proof.** `create` and `update` read SketchUp's own projection back at the given tests and nine points spread
  over the photo, and raise over `max_miss_px` (0.05), so the router rolls the scene back.
- **Coordinates.** Photo pixels are the upright photo's (0..W, a pixel's centre at +0.5). The worker's results and
  the scene are in the UNDISTORTED, possibly padded, scene photo's pixels. World lengths are mm in the worker; the
  bridge tools follow `units`.
- **Validation.**
  - BridgeCore loads the handler and checks its maths: projection against rays, the cam.json rotation vector near a
    half turn, the lexicon names.
  - PythonServer checks the schemas and a refusal with no SketchUp, and runs the worker's `--selftest` when it can.
- **Undo.** `match_photo_edit` is one router step; camera changes are not undone, so it restores the view itself.

## Keep-Id Booleans, Hidden-Tag Captures and Face Loops (1.0.41)
- **Why.** Cooper 62712 (25-Nov-2026): captures came out under a Match Photo scene's photo, hiding drawing planes for a capture needed a rollback batch, and keeping a wall's and roof's ids through Booleans meant a transplant helper copied into three kits.
- **`solid_boolean keep_id`** (union and subtract, a closed group target): the boolean runs on `na_copy(target)`, then `06__Plugin__BridgeHelpers/Na__SketchUpMcp__BridgeHelpers__Transplant__.rb` (`Na__Transplant`) clears the target and adds the result's faces again through `Na__Coordinates__SiblingToSibling` (both instances are in one parent, so the open-context correction cancels), or places and explodes the result's definition when a face will not add again or is textured (L1465). It refuses unless the target comes out a solid of the result's volume, so the router's abort leaves the model as it was. Edge colours follow L1152 through a grid lookup that BridgeCore checks offline.
- **`view_capture hide_tags`.** A tag's visibility is an undo step of its own, so the tags are hidden inside `Na__CommandRouter__WithAbortedOperation` (an operation that is always aborted) and shown again in an ensure. Inside a batch the batch's own operation holds it.
- **Match Photo scenes.** The API cannot hide a Match Photo scene's photo: `View#camera=` (the view's camera or a new one), `zoom_extents`, a temporary scene (it inherits the photo) and a transparent background all keep it, and RenderingOptions has no key for it (tested 25-Nov-2026). `view_capture` reports `match_photo` and warns when a camera was passed; `match_photo_overlay: true` silences the warning. Never switch the user's scene to get round it.
- **`geometry_faces`** (read only, `Handlers__Measure`): world face loops through `Na__Serializer__ToWorld`, world normals, `plane_offset`, area, filtered by a world box or a direction; what SketchUp shows (`Na__Handlers__PointCloud.na_shown?`) unless `include_hidden`.

## Scratch Windows (1.0.42: sketchup_scratch_open, sketchup_scratch_close)
- **Why.** ValeVision 3D's `vv3d_furnishings_import_skp` and live trials need an EMPTY window that is nobody's work. On 25-Nov-2026 a WORKER made one by hand five times, about two minutes each with one hung close (the 3D skill's lesson L1570).
- **Where.** `30__McpServer__Python/Na__SketchUpMcp__Server__ScratchWindow__.py`, server side only (no bridge change). It opens through `Na__WindowLauncher__Open` and talks to the new window's own bridge with `na_window_request`, as `sketchup_close_window` does.
- **Open.** A fresh copy of `Temp01a - Simple.skp` (beside the SketchUp.exe this server belongs to, `resources\en-US\Templates`, else any language folder) in `91__UserConfig__LocalOnly/ScratchWindows`, named `Na__SketchUpMcp__ScratchWindow__<stamp>__<hex>.skp`, so the title bar says what it is. The window's bridge then erases every root entity (the scale figure) and purges unused definitions and materials in ONE undo step, guarded in Ruby by a check that the open model is that copy. `select` defaults to true: a later call then lands in the scratch window, never in Adam's model.
- **The ledger.** `Na__SketchUpMcp__Scratch__<pid>.json` beside the copies: pid, the process's creation time (`GetProcessTimes`), the copy's path and the window the server used before. It is the only proof of ownership: a window without a record, a pid whose creation time differs (Windows reused it) or a window whose open model is no longer the copy is refused `not_scratch` before anything is sent to it. Stale records are cleared, with their copies, on the next open.
- **Close.** `Model#close(true)` then `Sketchup.quit` on a timer from the window's own bridge (Ruby eval must be on there), behind the same Ruby path check; never saved. Once the process has gone, the copy and its record are deleted and a server that used the window goes back to the one it used before. `force: true` ends the process with `TerminateProcess`, only when its bridge does not answer and the record proves it; a refusal (read-only, eval off) is never forced.
- **Elsewhere.** `sketchup_status` marks a scratch window `scratch: true`; `sketchup_close_window` on one names `sketchup_scratch_close` in its refusal.
- **Tests.** PythonServer runs the close path against a real stand-in process (a sleeping Python child that the fake bridge ends on the quit call): the refusals, the reused pid, a window already gone, force, the reselect and the tidy-up. Opening is proved live only (it starts SketchUp).
- **CLI.** `python 30__McpServer__Python/Na__SketchUpMcp__Server__ScratchWindow__.py open | close <pid> [--force] | list`, for a session whose MCP client has not been restarted.

## Live Testing Without Leaving a Trace
- The user's SketchUp is live and may hold paid work. Only read, or use **zero-trace batches**. Never save, open or close their models.
- **Zero-trace batch.**
  - Send `batch_execute` with `rollback: true` (bridge 1.0.5+). Every step runs and its result comes back in `result.steps`, then the whole batch is rolled back. The activity log records it as `ok - Trial: ...`, so the user does not read it as an error.
  - Bridges before 1.0.5 ignore `rollback`, and the batch would be kept. Check `bridge_version` with `ping` first. For an older bridge, end the atomic batch with a step that always fails, e.g. `{"tool": "entity_get", "arguments": {"ids": [987654321]}}`; the results then come back in `error.details.steps`, and the log shows FAILED.
  - Camera changes and scene activation are **not** undone: note the view first and restore it.
- **A trial's abort can catch someone else's change** (1.0.24, Brown 60795). `abort_operation` ends whatever SketchUp has open, so a trial run while Adam is mid-edit, or straight after another session's `transaction: false` Ruby, may take their change with it: the Agent Outliner logged a trial's abort against lantern parts it never touched. Before a trial in a window others are using, check `agent_outliner {action: "changes"}` for the last minutes; prefer a throwaway window.
- **Coordinate test matrix.** A box inside a group that is moved **and** rotated, nested three deep, plus one non-uniformly scaled group. Compare the reported world positions and volumes against hand calculations.
- **Hand it over.** Final in-app checks go to the user as a short checklist in the devlog entry. Don't spend long verifying inside SketchUp yourself.

## Devlog

`Na__SketchUpMcp__DEVLOG__.md`: newest entry first. Each entry's heading is `## Na SketchUp MCP | Version x.y.z - DD-Mon-YYYY - Title`, followed by bullets, then a `### Validation Checklist`.
- Bump the **patch** number only (`1.0.1`, `1.0.2`, ...), and keep `bridge_version` in AppConfig and `server.version` in the registry in step.
- Read the top of the devlog and `git status` immediately before adding a version, because another session may have added one.

## Reference

- SketchUp Ruby API: https://ruby.sketchup.com (index source: https://github.com/SketchUp/ruby-api-stubs, MIT).
- To rebuild the API index after a SketchUp release: `git clone --depth 1 https://github.com/SketchUp/ruby-api-stubs.git <dir>`, then `python 80__DevTools__ApiIndexBuilder/Na__SketchUpMcp__ApiIndexBuilder__.py --stubs <dir>`, then rerun `ValidateApiUsage`.
- MCP specification: https://modelcontextprotocol.io/specification. The server supports 2024-11-05 to 2025-11-25 and 2026-07-28.
