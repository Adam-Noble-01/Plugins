# GLB Builder Utility - Development Log

**Main File:** [`Na__TrueVision__WhitecardModel__GlbBuilderUtility__Main__.rb`](../Na__TrueVision__WhitecardModel__GlbBuilderUtility__Main__.rb)

---


## Version History

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.16.7 - 10-Dec-2026
#### Always Export `ROT###` and `PIV###` Pivot Markers as Transform-Only Nodes (Even When Tagged `02__DoorHelpers__RotationPivots`)

- On `Harvey__MaxModel__0.3.0__.skp`, both exterior double door assemblies (`ADR001` and `ADR002`) had their `ROT001` and `ROT002` hinge-pivot groups tagged `02__DoorHelpers__RotationPivots` (which is `Glb__FullyExcluded: true` in DataLib and hidden in SketchUp).
- `DoorObjectHandling` (`Na__DoorHandler__ChildExportDecision`) previously fell through to `tag_in_exclusion_list` for any `ROT` group whose container carried `02__DoorHelpers__RotationPivots`, silently stripping `ROT001` and `ROT002` from `ProposedDoors__MeshModel__.glb` and `ProposedDoors__LineworkModel__.glb`. Without `ROT002`, ValeVision 3D fell back to the ADR origin `[0, 0, 0]`, causing the right-hand French door leaf to swing inward from the left jamb.
- Added `DOOR_PIV_PREFIX = "PIV"`, `Na__DoorHandler__IsPivotMarker?(entity)`, and Guard 3 (`pivot_marker_forced_transform_only`) in `DoorObjectHandling` (`v2.2.3`) so `ROT###` and `PIV###` direct children of every `ADR` are unconditionally exported as empty transform-only glTF nodes (with geometry and linework extraction skipped so red SketchUp debug helpers can never leak into Mesh or Linework GLBs), regardless of container tag or hidden state.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.16.6 - 10-Dec-2026
#### Force-Export Coupled `MCH__*` Roof-Vent Mechanism Nodes on `Na__Door__Closed` (Including Hidden Retracted Chain Links)

- Animated Vale roof vents (`ADR__RoofVentFixture__*` inside `08__RoofVents` on `23__ProposedBuilding__Roofs`) carry direct `MCH__ETR__*` and `MCH__MAN__*` mechanism follower groups tagged `Na__Door__Closed`. In the closed `0 deg` SketchUp pose, the 15 retracted push-chain links (`MCH__ETR__ChainLink__02` to `16`) carry `group.hidden = true` so they do not clutter the SketchUp viewport while parked inside the motor casing.
- `DoorObjectHandling` (`Na__DoorHandler__ChildExportDecision` Guard 2) previously only force-exported `Na__Door__Closed` children whose names began with `MOD` (`MOD###__ROT__*`), so `MCH__*` nodes fell through to `return [false, "entity_hidden_in_sketchup"] if entity.hidden?` (and `unless entity.layer.visible?` when `Na__Door__Closed` was toggled off), dropping all 15 retracted chain links from both the Mesh and Linework GLBs.
- Added `DOOR_MECH_PREFIX = "MCH__"` and `Na__DoorHandler__IsClosedRuntimeMechanism?(entity)`, extending Guard 2 so direct `ADR` children named `MCH__*` on tag `Na__Door__Closed` are force-exported into both Mesh and Linework GLBs alongside `MOD001`, while `ROT001`, `PIV001`, and `PIV002` on `Layer0` continue to export as clean zero-mesh glTF pivot nodes with their internal `02__DoorHelpers__RotationPivots` helper edges stripped.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.16.5 - 01-Dec-2026
#### A Definition Holding a Door Assembly Is Never Instanced (Openable Cabinet Fronts Animate in Every Copy)
Adam: "There should be a toggle that allows you to make a cabinet interactive or not. If you make it interactive, you should be able to open doors, slide doors, open drawers, etc." (01-Dec-2026, SK02 Ascott Gardens: the plant store's boiler cupboard and Bedroom 3's wardrobes).

- Element Assembly Studio Pro 2.7.20 builds a cabinet with Openable Fronts with an `ADR__CabinetFixture__<id>__<front>` assembly for every door and drawer, inside the cabinet's `Na__Cabinet__Fronts` group. The door handler already finds an ADR at any depth, so a cabinet placed once exported its doors as animatable assemblies with no change.
- An Assembly Run places every span of one panel type as an instance of ONE element definition (SK02's ARN035 holds ACB061 twice). A definition with 2+ placements went down the instancing path, whose shared mesh is extracted with no door detection, so every copy's doors and drawers were flattened into a static mesh.
- `ComponentInstancing`: `Na__Instancing__RecursiveScan` no longer registers a definition that holds an ADR at any depth (`Na__Instancing__HoldsDoorAssembly?`, memoised per definition for each export call, skipping excluded children). Each placement is then flat-traversed and its ADRs reach the door handler with their own world matrices. The recursion still goes inside, so the cabinet's repeated legs and fittings are instanced exactly as before, and a cabinet with Openable Fronts off (no ADR) is instanced as before.
- The copies' ADR nodes carry the same names: TrueVision 3D v2.190.11 and ValeVision 3D v2.99.23 tell them apart by object, and pair each mesh assembly with its linework by position.
- Verified offline (SketchUp's Ruby 3.2.2, the plugin skill's doubles): a cabinet definition holding an ADR placed twice in a run is not instanced and neither placement is skipped; a cabinet with no ADR, its legs and an ordinary repeated chair are still instanced; 7 passed. With the guard removed the suite fails 2.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.16.4 - 01-Dec-2026
#### Neutral `[1.0, 1.0, 1.0]` Base Colour Factor on Unenriched Embedded Textures (`MAT000E__` Pattern Bake Parity)
Adam: "We need to create an optional final step ... that can bake that texture and map to the roof planes at a decent enough quality, and gets exported to ValeVision / TrueVision 3D as a special bespoke texture/material asset as required." (01-Dec-2026, Telfer-Smith 64481 Rosemary roof bake).

- SketchUp automatically sets `material.color` to the average RGB of an assigned texture image, while `TextureHandling` already bakes any SketchUp material colorization into the exported PNG via `texture.write(temp_path, true)`.
- Exporting `material.color` as `pbrMetallicRoughness.baseColorFactor` alongside `baseColorTexture` caused glTF viewers (`MaxEngine` and `TrueVision 3D`) to multiply `baseColorFactor * baseColorTexture`, tinting `#FFFFFF` whitecard pixels on `MAT000E__BakedPattern__*` roof planes noticeably grey relative to untextured `Na__Material__WhiteMat` walls.
- `MaterialHandling` (`3.2.2`): when `baseColorTexture` is embedded on a non-enriched material (`!enriched`, including all `MAT000E__` exempt bespoke textures), `baseColorFactor[0..2]` is now pinned to `[1.0, 1.0, 1.0]` while preserving `baseColorFactor[3]` (the SketchUp Opacity alpha channel).

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.16.3 - 30-Nov-2026
#### SketchUp Duplicate Material Suffix Normalisation and Uncatalogued Opacity Safeguard
Adam: "Yes, fix everything and do your suggestions. Let's do everything right." (30-Nov-2026), after SK02's internal walk-in shower screens, kitchen pendant glass bulbs, and laundry appliance glass doors rendered opaque in TrueVision 3D.

- When a component from the 3D Asset Library carries an SSOT material whose SketchUp 2026 PBR flags, colour, opacity, or `MaterialUtils` attribute dictionary differ from an existing model material of the same name, SketchUp automatically appends a trailing digit (`MAT101__Glass__ClearDefault1`, `MAT101__Glass__ClearDefault2`, `MAT617__Metal__Ironmongery__SatinChrome1`, `MAT160__Generic__PlantFoliage1`).
- Those suffixed names still matched `INDEXED_MATERIAL_REGEX` (`/^MAT\d{3}__/`), so `MaterialHandling` skipped SketchUp opacity passthrough, while `MaterialLookupSystem` missed the exact SSOT lookup and skipped PBR enrichment. The result was opaque alpha `1.0`, `roughnessFactor: 1.0`, `metallicFactor: 0.0`, and no `alphaMode` or `doubleSided` baked into the GLB.
- `MaterialLookupSystem` (1.2.1): added `Na__MaterialLookup__ResolveCanonicalName`, which checks the exact name in `@material_lookup_index` first and falls back to stripping trailing digits only when that stripped base name exists in the SSOT index. `InLibrary?`, `GetConfig`, and `IsWaterMaterial?` all resolve through it.
- `MaterialHandling` (3.2.1): normalises `gltf_material["name"]` to the canonical SSOT name when a suffixed duplicate matches the SSOT, logs the normalisation, and extends the SketchUp opacity passthrough guard from `!is_indexed || (is_water && !enriched)` to `!is_indexed || !enriched` so any genuinely uncatalogued translucent `MAT###__` material (e.g. a new local SSOT entry not yet pushed to GitHub) preserves its SketchUp transparency instead of baking opaque.
- Paired with TrueVision 3D v2.190.5 (`Na__MaterialsSystem__MaterialSwap.js` 1.1.4) so previously exported GLBs already on R2 also resolve suffixed duplicates cleanly.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.16.2 - 23-Nov-2026
#### The Archive Is a Standard Zip, Read Back Before Anything Is Removed
Adam: "Apply 2.16.2" (23-Nov-2026), after SK02's first archived export (18-Nov-2026) wrote a zip that no standard tool could open.

- The writer was ported from the ValeVision Cloud Sync archiver before that archiver's own 1.0.1 fix (07-Oct-2026), and carried the same two faults:
  - each entry's local header was packed with 10 directives for 11 values, so the date went out as four bytes, the uncompressed size as two, and the extra field length not at all;
  - each entry's data was zlib-wrapped, where ZIP method 8 is raw deflate.
- The central directory was right, so SK02's 69 files were recoverable byte-exact, but Python's `zipfile` and Windows refused every entry.
- Entries are now raw deflate (`Zlib::Deflate.new(level, -Zlib::MAX_WBITS)`) under a full 30-byte header (`VvvvvvVVVvv`).
- Before any original is removed, the archive is read back: the end record, every central directory entry, every local header, and every entry inflated and checked against its size and CRC-32. A zip that fails is left in place and nothing is removed.
- `ProjectPortalMapper`: `Na__PortalMapper__WriteZipArchive` (now returns its entries), `Na__PortalMapper__ZipLocalHeader`, the new `Na__PortalMapper__VerifyZipArchive`, and the check in `Na__PortalMapper__ArchiveFolderContents`.
- Zips written by 2.16.1 and earlier stay as they are. SK02's `Scheme-01\00__Archive\SK02__TrueVision__ArchivedModels__Archived__18-Nov-2026.zip` is one; its 69 files are also in git (website 87305100).

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.16.1 - 18-Nov-2026
#### Archived Exports Fit the Windows Path Limit
Adam chose "Apply fix, re-export" (18-Nov-2026), after SK02's Scheme-01 re-export failed on the night of 17-Nov-2026.

- On an export with archive, the old files are zipped into `00__Archive`, with the stage name in the zip name. For SK02's Scheme-01 that path was 268 characters, over Windows' 260 limit. SketchUp's Ruby ignores LongPathsEnabled, so the zip was never written, the export stopped with `Errno::ENOENT`, and an empty `00__Archive` folder was left behind.
- The zip name now drops the stage name when the full path would be longer than 250 characters, which leaves room for the `__NN` suffix: `{Code}__TrueVision__ArchivedModels__Archived__{date}.zip`. The archive sits inside the phase folder it archives, so that folder's name already says the stage.
- If even the short name doesn't fit, the archive is refused with the length and nothing is removed. The archive folder is made only once the zip can be written.
- `ProjectPortalMapper`: `Na__PortalMapper__ArchiveFolderContents`, and `Na__PortalMapper__BuildArchiveFileName` (`short:`). No other file changed.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.16.0 - 17-Nov-2026
#### Water Exports in Every Mode
Adam: "Seek out TrueVision 3D, the downstream app, and the TrueVision 3D sync, which gets it into that app, and add handling for a water material." (17-Nov-2026, with the SK02 hot tub asset)

- The SSOT has a water material, `MAT150__Water__ClearDefault` (`MAT150__GenericWater`, SSOT 1.10.0), with a `WaterSurface` block and a seamless ripple normal map in `Na__DataLib__CoreTextures__`.
- A water material (a `MAT###__Water__` name, or an indexed name whose SSOT entry has `WaterSurface`) now passes the gate in every mode, `:no_materials` included, as `MAT000E__` exempt materials always have. Whitecard exports, the MCP's default and ValeVision Cloud Sync's, used to write it as "Default", and the water was lost.
- It is enriched from the SSOT in every mode. Where the SSOT this export read has no entry for it (the SSOT is read from GitHub `main` first, so a local edit is not seen until it is pushed), the SketchUp material's own opacity passes through instead, as for exempt materials.
- `extras.Na__WaterSurface` (TileSizeMm, SecondTileSizeMm, RippleStrength) goes on its glTF material, from the SSOT entry or the MAT150 defaults: TrueVision v2.188.0 reads it to draw the water, so a GLB carries its water whatever the app's copy of the SSOT says.
- MaterialHandling 3.2.0, MaterialLookupSystem 1.2.0. Cloud Sync needs no change: it exports through `Na__PublicApi__PerformExport`.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.15.0 - 10-Nov-2026
#### Library Parts Keep Their Own Linework Node and Say What They Are
Adam: "make it so anything in my SketchUp Library is known to ValeVision as one of these assets requiring culling as the authored assets already contain numbers, meta data and loads of other stuff we can use to gurantee its exported, update ValeVision Cloud Sync if required"

- A component placed from the library (`Na__ComponentLibrary` on its definition, or a library code at the front of its name; code 00, the modelling helpers, excepted) writes its edges to a linework node of its own, named `<name>_ID<persistent id>`, with `extras.Na__LibraryAsset` = Code, Type, Category, Name, Definition. A part placed once used to vanish into the category's unnamed node.
- Instanced nodes (mesh and linework) and door children carry the same extras, a renamed wrapper marked with the part it holds (`Via: Nested`). Library parts inside a door child get their own line nodes under that child, so they still swing with the leaf.
- Outermost range wins; an asset holding a LineworkModifier tag is left to flatten so the modifier's node is never lost. Modifier tags inside doors stay flat, as before.
- Cloud Sync needs no change: it exports through `Na__PublicApi__PerformExport`.
- Linework engine 1.7.0, `ComponentInstancing` and `DoorObjectHandling` touched.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.14.0 - 09-Nov-2026
#### The MCP Folder: Everything The Dialog Does, For Agents

**What Adam asked for**
- "It might be worth you building some MCP tools for TrueVision GLB Exporter, my plugin. Look in the plugins
  folder and build out an MCP folder in there with all of the MCP tools, so agents can access absolutely all of
  the tools available for pushing, handling, and checking statuses, etc." (09-Nov-2026)

**Built**
- `07__Plugin__McpOperations`, the agent seam for Adam's Na SketchUp MCP (its tools `truevision_export`,
  `truevision_export_edit` and `truevision_publish`, MCP 1.0.21), on the pattern of Element Assembly Studio's and
  the Point Cloud Viewer's seams. Entry points `Na__McpOperations.Na__GlbBuilder__McpRead / McpEdit /
  McpPublish(action, params)`; refusals raise `Na__McpOperationsError` (code, message, hint, details).
  - `__Main__`: the recording dialog, dispatch, guards, undo and job tracking.
  - `__Read__` (12 actions): status, manifest, project, site_plan, scenes, point_clouds, job, r2_inventory,
    fetch_r2, logs, python, config.
  - `__Edit__` (26): export_folder, export_project, select_files, the project link and portal root, schemes
    (set, create, duplicate, delete), site plan stores and export, Scene Sync (switch, type, detach, write),
    point clouds (switch, select, settings, order, reload, export), open_dialog, reload.
  - `__Publish__` (7): push_dry_run, push, export_and_push, write_scenes_and_push,
    export_point_clouds_and_push, purge_r2_folder, open_pipeline.
- **No second copy of any rule.** The tab actions run the dialog's own handlers (Export To Project, Push, Fetch
  and Purge R2, the point cloud and Scene Sync jobs, link, scheme and site plan store actions), handed
  `Na__McpDialog`: a stand-in that answers `execute_script`, reads the status lines, report panels and R2
  reports out of the scripts, and passes every script on to the real dialog while it is open.
- **The dialog's gates.** Every push but the dry run, and every deletion (delete_scheme, export_project with
  existing "replace", export_site_plan with stale "delete", purge_r2_folder), needs `confirm` = the linked
  project's code. Exports refuse while a group is open (the exporter reads `model.active_entities`). Anything
  that starts a job or writes into the project refuses while a job runs.
- **Jobs** run as the dialog's CloudJob; the call answers at once with the job, and `job` reports its progress
  and, when it ends, its report. Nothing waits inside a call: the bridge and the job's timer share SketchUp's
  one thread.
- Model settings written by the seam (link, target, toggles, site plan store, portal root) are one undo step
  each, "TrueVision: ...", aborted when the handler ends on an error or warning.

**Changed in existing files** (each a keyword with the old behaviour as its default)
- `Na__UserInterface__BuildModelStatus(prune: true)`: false reads the manifest without forgetting the toggles
  of files the model no longer makes, so a read never writes to the model.
- `Na__SitePlan__Write(..., on_stale: :ask)`: `:keep` or `:delete` answer "delete the older site plan files?"
  without the message box; it also returns `stale_found`.
- `Na__DynamicReloader__ReloadAllScripts(quiet: false)`: true skips the closing message box; it now returns
  `{ loaded:, errors:, error_files: }`, and a file with a syntax error is reported instead of ending the reload
  (`rescue ScriptError, StandardError`).
- `Na__TrueVision__GlbBuilder__Main__.rb` loads the folder with `load` inside a guard, so Reload Scripts
  refreshes it and a fault there never stops the plugin loading.

**Found, not fixed**
- Inside SketchUp 2026 a child process's stdout never reaches Ruby: `Open3.capture3` and a file redirect both
  came back empty with exit 0 (even `print("hello")`). So the Point Cloud tab's **Check Python** reports
  "Python cannot write WebP yet" while the same Python writes WebP fine from a shell ("Pillow ok, WebP True").
  The seam's `python` check has Python write its own answer file; the dialog's button is unchanged.

**Tested**
- Offline (`su_ruby.py run`, SketchUp 2026's Ruby 3.2.2): 50 checks of the recorder against the real
  PushStatus / PushReport scripts, parameters, guards, undo handling, dispatch faults and job tracking.
  `su_ruby.py syntax`: the four seam files and the four changed files compile; `su_lint.py`: 0 hits.
- Live on SK02 Ascott Gardens (survey model 0.4.3, SketchUp 2026, not linked to a project): every read action;
  a self-test CloudJob followed through `job` to its report; `export_folder` wrote 38 GLBs (19 mesh, 18
  linework, 1 linetype) and the log into a scratch folder in 9.8 s; `select_files` switched one file off as one
  "TrueVision: Export File Selection" step, and undo removed it without a trace; ten refusals.
- Not run: link, schemes, the site plan export into a project, scene writes, point cloud renders, pushes and the
  purge. Each would change Adam's model, his project folders or the live site.

**Files**
- New: `07__Plugin__McpOperations/Na__TrueVision__GlbBuilder__McpOperations__Main__.rb`, `__Read__.rb`,
  `__Edit__.rb`, `__Publish__.rb`.
- Changed: `...__UserInterface__.rb`, `...__SitePlanExport__.rb`, `...__DynamicReloaderPluginUtil__.rb`,
  `...__Main__.rb`, `...__Doc__ReadMe__.md` (MCP Operations section).

**Testing checklist**
- [ ] Reload Scripts (or restart SketchUp): the Ruby Console shows no "MCP Operations failed to load" line.
- [ ] Reload Scripts from the dialog still ends with its "Scripts reloaded" message box.
- [ ] Export Site Plan Data into a folder holding an older site plan GLB: the Yes / No question still shows.
- [ ] With the Na SketchUp MCP restarted (1.0.21), ask an agent for "the TrueVision status" of a linked model.
- [ ] Ask for a dry run of a project push: the job reports what would be uploaded and deleted, and nothing is.

**Status:** IMPLEMENTED - TESTED IN SKETCHUP 2026 ON SK02 (READS, A SCRATCH EXPORT, ONE TOGGLE UNDONE); PUBLISHING NOT RUN

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.13.2 - 30-Oct-2026
#### Camera-Follow Fallback Family No Longer Raises NameError

**What Adam asked for**
- Fix the latent NameError bugs that the new SketchUp plugin skill's lint (`su_lint.py`, check NA001) found in the
  Plugins repo: "Fix them here" (30-Oct-2026).

**Fixed**
- `Na__CameraFollowHandler__ResolveFamilyForEntity` (line 106) and `Na__CameraFollowHandler__BuildAssemblyNodes`
  (line 253) named the fail-safe `Na__CameraFollowHandler__DefaultFamily` with no receiver and no arguments. Ruby
  reads a bare capitalised name as a constant, so both raised NameError ("uninitialized constant
  TrueVision3D::GlbBuilderUtility::Na__CameraFollowHandler__DefaultFamily") instead of returning the default family.
  Both now call `self.Na__CameraFollowHandler__DefaultFamily`, as the module's other zero-argument calls do.
- When it bit: only with no camera-follow family configured, that is when the DataLib load failed (the log line
  "DataLib load failed, using hardcoded fallbacks") or the Components SSOT had no `Behaviours.CameraFollow` section.
  Every export walk asks `Na__CameraFollowHandler__IsCameraFollowAssembly?` about each group and component, so the
  first one raised where the hardcoded vegetation fallback should have taken over. With the DataLib loaded, nothing
  changes.

**Tested**
- `glb_camerafollow__defaultfamily.rb.test` (session scratchpad) in SketchUp 2026's Ruby 3.2.2 against the offline
  harness doubles: 6 checks, all passing. With no family configured, a group on `09__Site__Vegetation__2D` and one
  named to the SSOT pattern resolve to the default family, an ordinary group is not a camera-follow assembly, a
  configured DataLib family still resolves as before, and an assembly no family claims falls back to the default
  (line 253). The same suite against the committed file fails 4 of 6 with that NameError, so it guards the fix.
- `su_ruby.py syntax`: 30 of 30 module files compile. `su_lint.py --only NA001`: 0 errors (was 2).
- Not yet tested inside SketchUp 2027. Offline cannot prove the export itself: the suite stops before any glTF is
  built.

**Files**
- `Na__TrueVision__GlbBuilder__SpecialObject__CameraFollowObjectHandling__.rb` (the two calls given `self.`)

**Testing checklist**
- [ ] Reload Plugin Data, then export a model with vegetation billboards as usual: they export as before.
- [ ] Optional, the fallback itself: select a billboard on `09__Site__Vegetation__2D` and run in the Ruby Console
      `g = TrueVision3D::GlbBuilderUtility; f = g.instance_variable_get(:@na_camerafollow_families); s = f.dup; f.clear; p g.Na__CameraFollowHandler__ResolveFamilyForEntity(Sketchup.active_model.selection.first); f.replace(s)`.
      It prints the default family (tag `09__Site__Vegetation__2D`) instead of raising NameError.

**Status:** IMPLEMENTED - NOT YET VERIFIED IN SKETCHUP 2027

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.13.1 - 19-Oct-2026
#### Point Cloud Scenes Drag Into Order

**What Adam asked for**
- "Ensure these can be rearranged so you can click to drag to reorder, use a grab box symbol thing to show
  where to grab." The same was asked of the Point Cloud Viewer's clip scenes and point cloud scenes (viewer
  0.9.0, its DEVLOG).

**Built**
- Each row of the Point Cloud tab's scene list has a six dot grip before its tick box. Press it and the row
  lifts and follows the pointer, the others slide out of its way, the panel scrolls near its edges, and letting
  go drops it there. Esc puts everything back; a grip with the focus moves with the up and down arrow keys. The
  grips are locked while an export runs, on a read-only record, without the viewer, and hidden for one scene.
- The order is the viewer's own record: `pointcloud_reorder_scenes` calls the viewer's
  `Na__PublicApi__ReorderScenes` (scenes API 3), one undoable step, so the viewer's Scenes tab shows the same
  order. An older viewer without it gets a plain message.
- `Na__Tvgb__MakeSortable` and `Na__Tvgb__GripHtml` (end of the main UI bridge) are the shared piece. Only the
  Point Cloud list uses them: Scene Sync's rows share the row class but are not reorderable, so the grip CSS
  is scoped by its own classes and `#naTvgbPcSceneList`.
- TrueVision's own list stays alphabetical: the store manifest sorts scenes by name.

**Tested**
- `tvpc_scenario.rb`: 43 checks, all passing (38 plus section 3a: the tab reorders the viewer's record as one
  named step, lists and repaints in that order, a stale list moves nothing and says why).
- Driven in a browser with real pointer events: grips on the Point Cloud rows only, settings still lined up
  under the names, one call per drop with the full order, a status push held back mid drag, grips locked
  during an export.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.13.0 - 19-Oct-2026
#### Site Plan Data Gets Its Own Tab, Lit Like Scene Sync and Point Cloud

**What Adam asked for**
- "Put that in a tab and put the little light next to it, like with the others." The site plan setup sat in
  the middle of the Project tab, between the design phases and the project structure, and made that tab hard to
  manage. Site plans are rarely touched, so they get their own space.
- Keep the Export tab's site plan button, which only lights up when a site plan can be exported.

**Built**
- **Site Plan tab**, between Point Cloud and Project. An intro, then readiness rows (Project, Site Plan Tags,
  Exports Into, On Disk), then Existing Or Proposed (the store list, New Folder, Create Folder), then the Site
  Plan Actions card. The tab's green dot, and the intro's edge, light when the model can export its site plan
  straight into the project: linked, site plan tags in the model, and a store chosen (or the project's only one).
- **Export tab**: Export Site Plan Data stays. It is now also held back while a linked model has no store chosen
  (it used to start, scan the model, then stop with a message box), and its text names where the data will land,
  for example "Goes straight into the Proposed Site Plan (original folder) for JW02".
- **Project tab**: the Site Plan Data block is gone, and the design phase text points to the new tab. Its text
  reads without dashes now; the folder dropdown says "Existing Conditions (DesignPhase00__ExistingConditions)".
- **New Folder offers each store once.** It matched folders by name, so a project still on the original
  `SitePlan__DrawingData` folder (which is read as Proposed) was offered a second Proposed folder beside it. It
  now matches by variant, so that project is offered Existing only. With both stores present the dropdown says so.
- The "no store chosen" status line and message box send you to the Site Plan tab. The site plan export's message
  boxes read without dashes. Nothing it writes changed, so the exporter stays at 1.4.1.
- The tab bar wraps rather than clipping six tabs at the dialog's 460 px minimum width.
- No Ruby payload or data change: the tab reads the existing project status (`siteplan_*`) and model status
  (`site_plan_tag_count`, `can_export_site_plan`).

**Files**
- `05__Plugin__UserInterface/...UiLayout__.html` (tab button, the new section, the Project tab block removed),
  `...UiBridge__.js` (a Site Plan Tab region: rendering, the light, the card locks), `...Styles__.css` (tab bar wrap).
- `...UserInterface__ProjectActions__.rb`, `...SitePlanExport__.rb`, `...ProjectLink__.rb`: messages and comments only.

**Tested**
- Ruby syntax through SketchUp's own interpreter (3 files) and `node --check` on the bridge.
- The page assembled the way the plugin builds it and driven in a browser with stub pushes: the light and both
  cards at startup, with the model status only, with nothing chosen, after picking Existing, for a model with no
  site plan tags and for an unlinked model; New Folder beside the original folder; the Export tab guard; the tab
  bar at 460 px.
- Not yet tried inside SketchUp.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.12.0 - 19-Oct-2026
#### Scene Sync: SketchUp Scenes Kept in Step With TrueVision

**What Adam asked for**
- "We need a way like ValeVision that can take 3D and 2D scenes from SketchUp and sync them to TrueVision ... add a
  new tab ... called Scene Sync that deals with what scenes are synced and what aren't ... by default they should
  just all be off. Certain ones, when switched on, stay in sync and thus have generatable 3D and 2D viewports, so
  you don't have to set everything up twice."
- "SketchUp has ownership, but they should be detachable ... kept in lockstep with the TrueVision versions unless
  detached at either end or toggled off." 2D and 3D together.

**Built**
- `Na__TrueVision__GlbBuilder__SceneSync__.rb`:
  - Settings in this plugin's own model dictionary `Na__TrueVision__GlbBuilder__SceneSync` (one undoable operation
    per change): the scenes switched on, by `Page#persistent_id`, each with an id (`sus_<hex>`) TrueVision binds
    viewports to, and a type (automatic from the camera, or Plan, Elevation, Section, 3D View). Nothing is ever written
    to a SketchUp scene and no scene is ever selected.
  - Capture reads each scene's camera (in SketchUp inches and three.js metres), its active section plane
    (`Page#active_section_planes`, SketchUp 2026, top level only), the hidden tags (as the GLB categories, a category
    hidden only when every tag of it is) and the drawing it implies in TrueVision's own terms: a plan's cut height, an
    elevation's exact bearing, plane origin and distance, where the camera looks and how much it shows. Warnings when
    a plan is tilted, an elevation is not level, or a section plane is off square.
  - One manifest per project, `30__TrueVision__AppContent/SceneSync__SketchUpSceneData/
    TrueVision__SceneSyncData__Manifest__.json`. Rows are never deleted: switched off (frozen at its last sync),
    detached (frozen for good; switching the page on again starts a new synced scene), missing (the SketchUp scene
    was deleted). Another model's rows are kept as they are. Paths are measured against SketchUp's 259 characters
    first, and no -0.0 is ever written, so the same view always writes the same bytes.
  - A scene detached in TrueVision (its Layout Editor's SketchUp Scenes panel) shows as Detached in TrueVision, read
    from the project data on this computer.
- `Na__TrueVision__GlbBuilder__UserInterface__SceneSyncActions__.rb` and
  `05__Plugin__UserInterface/Na__TrueVision__GlbBuilder__SceneSync__UiBridge__.js`: the Scene Sync tab (after
  Export). Every scene with its switch, type, what it becomes in TrueVision and how it stands (Synced, Changed since
  sync, Not synced yet, Off and kept, Detached in TrueVision); Switch All Off; Detach (two clicks); Sync Scenes (quick,
  nothing renders) and Sync Scenes And Push To Cloud; the last report.
- Every Export To Project, every Export And Sync, every Push To Cloud and the point cloud tab's render-and-sync write
  the scenes first, so TrueVision never lags SketchUp. A model with no scene ever switched on adds nothing at all.
- The Project tab's structure tree shows the store as an aside, and phase discovery skips it
  (`SceneSyncFolderName` in the portal config). The Point Cloud Viewer's scenes API 2 gives each point cloud scene
  its SketchUp scene, so a synced drawing names the point cloud scene that lays on it exactly.

**Tested**
- `ss_scenario.rb`, 102 checks, running the real modules in SketchUp's own Ruby against API doubles: off by default;
  the type each camera suggests; a plan cut at 1200 mm by a section plane (a nested plane ignored); an elevation
  looking north at azimuth 180 and a section looking east at 270, checked against TrueVision's own axes; vertical
  field of view from a horizontal one; hidden tags, folders and hidden-by-default tags; changed, switched off, resumed,
  detached and deleted scenes; another model's row untouched; refusals (unlinked, missing project, a newer record, a
  path over 259 characters, JW02's real folder fits); the dialog's actions and Sync And Push (a fake push, no R2);
  the export hook; no scene ever selected. The ProjectVision build and R2 sync checks pass too (16).

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.11.1 - 19-Oct-2026
#### Point Cloud Export Fits Inside SketchUp's 259 Character Paths

**The bug: Adam's first live point cloud export (JW02) stopped at the revision manifest**
- `Errno::ENOENT ... PointCloud__ViewportData/00__Staging/20261019-140438-73f0d1/PointCloudScene__pcs_d5daef4a/
  Rev__6fcc975b40/PointCloudScene__RevisionManifest__.json.66fa6088.tmp`. The models exported and the tiles were
  rendered and converted, but the manifest could not be written, so nothing reached the store and the sync was
  skipped. The failed run tidied up after itself.
- That path is 274 characters. SketchUp is not long-path aware, so Ruby inside it cannot open a path over 259
  characters, even with Windows' long paths switched on (they are, on the studio PC). The tiles (Python, which is
  long-path aware) and the PNGs (shorter names) fitted; the manifest did not. The offline tests run Ruby inside
  python.exe, which IS long-path aware, so they could never have seen it.

**The fix**
- Staging is `00__Staging/<6 hex>/s01` (and `p01` for the PNGs): the revision folder takes its real name,
  `PointCloudScene__<id>/Rev__<key>`, only when it is moved into place. The temporary file suffix is shorter.
  JW02's longest path is now 226 characters; the worst case today, PS02 on the other computer, 253.
- Every path an export will write or read is measured first. A project whose paths would not fit is refused before
  anything renders, with how many characters to lose, and the Point Cloud tab says so on its Exports Into row and
  holds the render buttons.

**Tested**
- `tvpc_scenario.rb`, now 38 checks: every path the export used (59 of them, including the PNGs the viewer's engine
  writes) measured as it would be in JW02's folder, the short staging layout, the up-front refusal, and the tab's
  status.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.11.0 - 19-Oct-2026
#### The Point Cloud Tab: Point Cloud Scenes Rendered Into the Project for TrueVision

**What Adam asked for**
- A "Point Cloud" tab with a master **Export Point Clouds** switch, off by default: off, the main
  export routine never touches point clouds, but every setting is kept.
- The point cloud scenes listed with sync on or off per scene, plus their type and scale.
- On, a conditional "render point clouds" button on the main tab, so point clouds render alone or
  as part of the main routine.
- Rendered images (WebP, tiled when large) in a new folder in the project schema's style, one
  subfolder per scene, pushed to Cloudflare R2 with the existing system.

**Built**
- `Na__TrueVision__GlbBuilder__PointCloudExport__.rb`: settings in the model dictionary
  `Na__TrueVision__GlbBuilder__PointClouds` (enabled, deselected scene ids), each change one named
  operation.
  - Export status per scene: up to date, changed, not exported.
  - The datum benchmark search, by tag `01__Survey__DatumBenchmark`.
  - The export job, which runs in the CloudJob fiber so SketchUp stays responsive. It plans each
    selected scene through the Point Cloud Viewer's public API (scenes API 1) and skips a scene
    whose revision is already complete. It renders PNG tiles into `00__Staging`, converts them to
    WebP, then writes each revision manifest and renames the revision into
    `PointCloudScene__<id>/Rev__<key>/`. It then merges the store manifest (other models' scenes
    untouched; scenes of this model that are gone are marked retired) and clears staging.
- `Na__TrueVision__GlbBuilder__PointCloud__WebpTiles__.py`: PNG to WebP (quality 90, lossless
  alpha), each file reopened to check its size. It also makes a reduced preview with
  premultiplied alpha; a one-tile picture is its own preview.
- `Na__TrueVision__GlbBuilder__UserInterface__PointCloudActions__.rb` and
  `05__Plugin__UserInterface/Na__TrueVision__GlbBuilder__PointCloud__UiBridge__.js`: the tab.
  - Master switch, readiness rows, scene list with type, scale or width and dot size.
  - Enable All and Disable All.
  - Render, and Render and Sync.
  - The Export tab's Render Point Clouds Only card, and the report.
- The main export (`...ProjectActions__.rb`) hands over to the point cloud job after the models
  when the switch is on, then syncs; off, it is exactly what it was.
- `SURVEY_DATUM_TAG_PATTERN` keeps the datum tag out of every GLB. The Tags SSOT 2.12.0 adds the
  tag (fully excluded, red layout edge).
- The Project tab's structure tree lists the store as an aside ("not a design phase"), and phase
  discovery skips it.

**19-Oct-2026**
- The Point Cloud Viewer's lists now include the **Site Plan** scene type and the **1:2500** scale
  (with 1:1250). This tab reads both from the viewer, so they appear here with no change.

**Tested**
- `tvpc_scenario.rb`: 33 checks, end to end through a scratch project (ZZ99). They cover the
  settings record, the job, staging and rename, skip when unchanged, the store manifest merge and
  retirement, the datum, and the report.
- The ProjectVision build and sync checks: 15, offline.
- TrueVision drew the result in a real browser session (TrueVision v2.173.0).

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.10.6 - 23-Sep-2026
#### A Linked Model Finds Its Project On Whichever Computer Opens It

**The bug: "Launcher not found at: D:\11_RefLib__StudioRepository__RemoteSystem\NaWeb\na-apps\\..."**
- RB05's site plan model (`RB05_T01_M00__SitePlanModel__Proposed__0.4.0__.skp`) was linked to RB05 on the
  computer whose repo sits at `D:/11_RefLib__StudioRepository__RemoteSystem/NaWeb`. The project link
  stores `portal_root` and `project_root` as absolute paths, and the link travels inside the .skp.
- Opened on the studio PC, where the repo is `D:/WE10_--_Public-Repo_--_Live-Website`, every Project tab
  action used the other computer's paths as they were. Open Build Pipeline Window, Push, Dry Run and
  Fetch R2 looked for the ProjectVision scripts beside a portal that is not on this computer.
- Worse, Export The Proposed Site Plan Into This Project ran `mkdir_p` on the missing path and BUILT it:
  `D:\11_RefLib__StudioRepository__RemoteSystem\NaWeb\na-project-portal\26-Projects\RB05__WestFarm\30__TrueVision__AppContent\SitePlan__DrawingData__Proposed`,
  holding only that export (19:19, 23-Sep-2026). RB05's real site plan folder was not touched, so nothing
  pushed since carries that export.
- The Portal Root field hid it. It fills once, so it kept showing the WE10 path this computer resolved
  while the link used the other one. Saving it would only have half fixed it: it sets `portal_root`, which
  the pipeline and the push use, but not `project_root`, which every export uses.

**The fix**
- `Na__ProjectLink__Read` re-derives `portal_root` and `project_root` on the computer reading the link,
  from what does travel: the project year and folder name, under the portal this computer resolves.
  Nothing is written back to the model. Everything reads the link through it, so the pipeline window,
  push, dry run, Fetch R2, both exports and the Project tab all follow.
- `Na__PortalMapper__ResolvePortalRoot` prefers a portal inside a full repo clone
  (`BuildPipeline.ScriptDirRel` beside it) to a bare `{NN}-Projects` tree. The stray tree above has a year
  folder, and as the model's stored override it would otherwise still win. Re-linking RB05 here now lands
  on WE10 too.
- Nothing is created under a project that is not on this computer. Export To Project Folder, Export And
  Sync To Cloud, both site plan routes, Create Folder and Duplicate Selected refuse with a message naming
  the path (`Na__PortalMapper__MissingProjectMessage`).
- The portal config lists `D:/11_RefLib__StudioRepository__RemoteSystem/NaWeb/na-project-portal` as a
  search path, so the other computer finds its own portal without an override saved on each model.

**Proven on the real code, outside SketchUp** (runner in `D:/_ClaudeScratch/linkproof_runners/`)
- The real modules ran in SketchUp's Ruby DLL against this PC's folders, with the link set as the other
  computer stored it. Read gave the WE10 portal and project. Open Build Pipeline Window built
  `cmd.exe /c start "" "D:\WE10_...\ProjectVision__BuildScript__.bat" --Project--RB05--TV` (captured, not
  run). The push script folder holds both scripts. The Project tab status, structure tree and site plan
  folder all point at WE10.
- A linked project that is not on the computer: all five routes refused, and nothing was created.
- A project in a scratch repo clone: the site plan exported into it, the confirmation named the project,
  store and path, and the manifest carries `SitePlanData__ExporterVersion` 1.4.1.

**Files**
- `Na__TrueVision__GlbBuilder__ProjectLink__.rb`
- `Na__TrueVision__GlbBuilder__ProjectPortalMapper__.rb`
- `Na__TrueVision__GlbBuilder__UserInterface__ProjectActions__.rb`
- `Na__TrueVision__GlbBuilder__SitePlanExport__.rb` (exporter 1.4.1)
- `Na__TrueVision__GlbBuilder__ProjectPortalConfig__.json`

**NOT YET RUN IN SKETCHUP.** Reload the scripts, delete the stray
`D:\11_RefLib__StudioRepository__RemoteSystem` folder, then export the site plan again.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.10.5 - 22-Sep-2026
#### Walls, Fences And Buildings Being Taken Out

**`73__SitePlan__Buildings__Existing__Removed` - a blue, small dotted line** (Tags SSOT 2.9.0)
- Adam, 22-Sep-2026, naming it: "73__SitePlan__Buildings__Existing__Removed ... a blue, small dotted
  line showing the removed building, no fill."
- Blue (`MTE205`, `#1E88E5`), TrueVision's `dotted` at 0.5 pt, with no fill, at line Z 5 level with the
  other buildings. It sorts directly under Existing Buildings and takes SketchUp's `Dot` style.
- **SMALL is the layer's dash scale**, `SitePlan__LineDashScale: 0.5`, the lever built for the Proposed
  Alterations dashes. The dotted pattern becomes 0.2 mm dashes on a 0.8 mm repeat, and TrueVision's
  round caps draw that as 0.38 mm dots with 0.42 mm gaps. The other removal lines repeat every 1.6 mm.
  That is one number to change, and it changes this layer only.
- `73__SitePlan__Buildings__ToBeDemolished` (soft black, dashed) is untouched.

**`72__SitePlan__Boundary__WallsAndFences__Removed`** (Tags SSOT 2.9.0)
- Adam, 22-Sep-2026: "Add fences removed". Named the way he named the hard surfaces one: the fences'
  own tag plus `__Removed`. That sorts it directly under `72__SitePlan__Boundary__WallsAndFences` in
  SketchUp's tag list, and it covers walls, gates and piers too.
- It draws the same mid grey dotted line as `74__SitePlan__ExternalWorks__HardSurfaces__Removed`, so
  everything being taken out reads alike. It uses the fences' own weight and line Z (0.75 pt, Z 3),
  has no fill and takes SketchUp's `Dot` line style. A fence that stays is still soft black and solid.
- Move the fence's edges onto the new tag rather than tracing over them. Dots painted over a solid
  line read as solid.
- It is in both exclusion lists. No Ruby changed: the exporter and Create Standardised Tags From
  Index read it from the SSOT.

**Proven on the real code, outside SketchUp** (runners in `D:/_ClaudeScratch/siteplan_proof_runners/`)
- The exporter ran in SketchUp's Ruby DLL against a stand-in model and wrote the removed fence as
  2 lines at line Z 3, beside a kept fence on Walls and Fences. The ProjectVision build script took
  both.
- TrueVision's store loaded the removal layer in the Boundaries group, and its edge style resolver
  draws it `#999999` dotted 0.265 mm. The kept fence draws `#333333` solid.
- The Tag Manager's loader lists the new tag. The one-shot loader adds it with the Dot style.
- The same run covers a shed on the building removal tag beside a barn on Existing Buildings. The
  manifest carries `LineDashScale: 0.5`, and the build script and store keep it. The resolver draws
  the shed `#1E88E5` dotted `[0.2, 0.6]` mm at 0.176 mm with no fill, and the barn stays red and
  solid at 0.529 mm.

**Files**
- `../Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Tags__.json` (2.9.0)

**NOT YET RUN IN SKETCHUP.** Run Create Standardised Tags From Index, or load
`D:/_ClaudeScratch/na_siteplan_tags.rb` from the Ruby Console.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.10.4 - 22-Sep-2026
#### Still Water For A Pool, And A Dotted Line For Hard Surfaces Being Taken Out

**`74__SitePlan__ExternalWorks__StillWater` - the water wash without the ripples** (Tags SSOT 2.8.0)
- Adam, 22-Sep-2026: "Add a still water because I've got a pool to do on this project. Use the water
  texture we've already used, but just without the hatching."
- A FILL tag in `MAT802__SitePlan__WaterBlue`, the Waterbodies blue, with no hatch. It sits at fill Z 4,
  level with Waterbodies, and draws any edges it carries exactly like Waterbodies. The ripple hatch
  stays on Waterbodies for OS ponds and lakes. No new material; MAT802's description now names still
  water too (Materials SSOT 1.7.1).
- Tag only the pool's FACE. Its edges can stay on the terrace; a face tagged alone exports its fill
  (2.10.3).

**`74__SitePlan__ExternalWorks__HardSurfaces__Removed` - paths, roads and hard standing being removed** (Tags SSOT 2.8.0)
- Adam: "this is used for me to tag paths, roads, etc., that are being removed from within the site, so
  this should be a mid-grey dotted line rendered in TrueVision."
- Lines only, no fill: mid grey L60, TrueVision's `dotted` (0.4 mm dots, 1.2 mm gaps), 0.75 pt at line
  Z 2 - the weight and Z of Site Paths, which carries RB05's drives, so only the dots differ.
- `Layout__LineStyleName: "Dot"`, so the tag shows dotted in SketchUp as well. Create Standardised Tags
  From Index already applies a tag's line style; nothing in the Ruby changed.
- Both new tags are in both exclusion lists.

**Proven end to end, on the real code, outside SketchUp**
- `Na__SitePlan__Scan` and `Na__SitePlan__Write` ran unchanged in SketchUp's own Ruby 3.2 DLL. The
  stand-in model was a terrace group on Site Paths, a pool face inside it tagged Still Water, and an
  old path on the removal tag. The runners are in `D:/_ClaudeScratch/siteplan_proof_runners/`.
- Still Water wrote its fill GLB alone ("1 ring(s) from 1 face(s), faces only"), with the manifest
  naming no linework file, fill `#BAE4FD` and no hatch. The removal tag wrote 4 segments.
- The ProjectVision build script took the folder. TrueVision's store and GLB parser loaded the pool as
  one ring at its true corners. TrueVision's edge style resolver draws the removal layer `#999999`
  dotted 0.265 mm.
- `Na__Test__SitePlanComposites__` gained three guards over every site plan tag. Each tag must be in
  both exclusion lists, use a TrueVision line type, and use a line colour from the EdgeStyles palette.

**Files**
- `../Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Tags__.json` (2.8.0)
- `../Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Materials__.json` (1.7.1)

**NOT YET RUN IN SKETCHUP.** Run Create Standardised Tags From Index to add the two tags, or load
`D:/_ClaudeScratch/na_siteplan_tags.rb` from the Ruby Console.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.10.3 - 21-Sep-2026
#### Tag The Face And It Fills: Two Hard Standing Greys, And A Fill That No Longer Needs Edges Of Its Own

**A fill tag's faces export even when none of their edges are on that tag** (Site Plan Export 1.4.0)
- Adam, 21-Sep-2026: "We need a tag specifically for hard standing and paved driveways ... that I can
  use to assign two types of very light grey fill, so I can mark paths properly on the models, too,
  and paving areas."
- The natural way to wash a drive that other lines already draw is to select its FACE and give it a
  fill tag, leaving the edges where they belong. That collected rings and no segments, and
  `Na__SitePlan__Write` skipped the layer outright - no fill, no manifest record (site plan
  composites finding F6). Such a layer now writes its FILL GLB alone; its manifest record carries
  `Layer__LineworkFile: null` and `Layer__SegmentCount: 0`. A layer with neither edges nor a ring it
  can write is still skipped, and the log says which.
- The ProjectVision build script and TrueVision's site plan store (1.2.0) accept a record like that;
  both were proven against it, and against their old code, which dropped it.

**Two dedicated FILL tags, two very light greys** (Tags SSOT 2.7.0, Materials SSOT 1.7.0)
- `74__SitePlan__ExternalWorks__HardStandingAndDriveways` - drives, parking courts, yards, turning
  heads - in `MAT806__SitePlan__HardStandingGrey`, now `rgb(228, 228, 228)`: a neutral grey, the
  darker of the two, reading as tarmac.
- `74__SitePlan__ExternalWorks__PathsAndPaving` - footpaths, patios, terraces, paved areas - in the
  new `MAT807__SitePlan__PavingGrey`, `rgb(240, 238, 233)`: lighter and a touch warm, reading as
  stone beside the drive rather than as the same surface a shade paler.
- Both are fill Z 2 and draw any edges they carry exactly like Site Paths (mid grey, 0.75 pt, line
  Z 2), so a drive traced over its line merges into it. `73__SitePlan__SiteFeature__Paths` moved onto
  the paving grey; Site Access and Hard Surfaces keep the drive grey.
- Run **Create Standardised Tags From Index** to add the two tags to a model. Reloading the SSOT or
  the plugin never creates tags.

**Create Standardised Tags From Index now puts new site plan tags where Adam can see them, and makes the fill materials** (Tag Manager)
- New 71-75 tags go BESIDE the model's other site plan tags: at the top level when any of them is at
  the top level (RB05's are), otherwise in the "Site Plan" tag folder as before. New tags filed into
  a collapsed folder, in a model that keeps its site plan tags at the top level, read as never made.
- The same run creates the MAT800 site plan fill materials from the Materials SSOT (all seven), and
  sets an existing one's colour from the SSOT. Before this nothing created them at all.
- The summary says where the new site plan tags went, and that Purge Unused deletes empty tags - which
  is what removed the new grass tags from RB05 0.3.1 five minutes after they were made.
- Proven by running the real `Na__TagsManager__CreateStandardisedTags` in SketchUp's own Ruby against
  a stand-in model: top level, in the folder, and none at all.

**Files**
- `Na__TrueVision__GlbBuilder__SitePlanExport__.rb` (1.4.0)
- `Na__TrueVision__GlbBuilder__TagsManager__.rb`
- `../Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Tags__.json` (2.7.0)
- `../Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Materials__.json` (1.7.0)

**NOT YET RUN IN SKETCHUP.** Syntax-checked through SketchUp's own Ruby only.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.10.2 - 21-Sep-2026
#### The Purge That Deleted Nothing, And The Export That Kept Everything

**The purge could never pass its own safety check**
- `truevision_r2_worker.py` re-reads each object with HEAD before deleting it and refused any
  object whose Last-Modified differed from the preview listing. The listing carries milliseconds
  (`08:54:52.282`), but HEAD sends an HTTP date, whole seconds only (`08:54:52`). So every object
  "changed since preview". On 20-Sep-2026 23:32 the purge of RB05 `Scheme-01` reported
  **Deleted 0 GLBs; 131 remain; 131 errors.**
- The timestamps are now compared to the second. ETag and size still have to match exactly, so an
  object replaced after the preview is still refused.

**Stale GLBs survived every export - a v2.10.0 regression**
- v2.9.3 promised that "a stale file whose tag no longer exists cannot survive into the new set".
  v2.10.0 (Export Just The Furniture) narrowed the clearing to the files the export was about to
  write, so a partial selection could not delete the rest of the scheme. It also meant the GLB of a
  removed tag, or of a renamed file (`RB05__Storey__...` before `Storey__...`), was never cleared.
  The build listed it, the push uploaded it, and TrueVision drew it.
- `Na__ProjectActions__ReplaceableFileNames` (was `SelectedFileNames`) now clears the files this
  export writes **plus every GLB in the folder the model no longer produces at all**. A file the
  model still produces but that is toggled off is still left in place. Archiving still zips the
  whole folder first, so nothing is lost on the default path.

**The push now mirrors - ProjectVision 0.4.2**
- `CloudflareR2__ModelSync__Main__.py` deletes GLBs from R2 that no local folder holds any more,
  after every upload has succeeded. Deleting or archiving a scheme folder now takes it off R2 at the
  next push. The Delete modal, the Danger Zone text and the folder-delete messages said the
  opposite, and now say this.
- `Na__CloudSync__DescribeR2Outcome` reads the new `Stale GLB cleanup: N removed from R2, M failed.`
  line, so the report says how many stale GLBs went.

**Site plan stores were listed as design phase schemes**
- `Na__PortalMapper__ListPhaseFolders` skipped only the exact `SitePlan__DrawingData`, so
  `SitePlan__DrawingData__Existing` appeared in the scheme list and the Danger Zone picker, and
  `SuggestTargetFolder` could pick it as the export target once the real target was deleted. It
  now skips by prefix, as the build does. The structure tree shows every site plan store as a
  greyed aside instead.

**Not a bug, for the record**
- A missing target folder is created by the export (`FileUtils.mkdir_p` in
  `Na__ProjectActions__ExportToProject`). The 21-Sep 09:45 "Project Build" failure was a
  `git diff` holding the master index open - see ProjectVision 0.4.2.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.10.1 - 20-Sep-2026
#### One Danger Zone, One Modal, One Way Of Asking

**Why**
- The R2 folder purge sat mid-page in its own "Manage Cloudflare R2 Folders" panel, with a bare `<pre>`
  readout and a native `UI.inputbox` demanding the full forty-character folder name. Nothing about it
  matched the rest of the dialog. That was the incoherence.

**Everything destructive now lives in the Danger Zone**
- The R2 purge moved down beside Delete A Design Phase Folder, in the same red-bordered section, using
  the same field rows, the same tree styling for the inventory, and the same confirmation modal.
- `UI.inputbox` is gone. Both deletions now confirm through the dialog's own modal.
- Delete grew its **own folder picker**, so nothing destructive depends any more on whichever row happens
  to be highlighted in the scheme list further up the tab.

**Typing the project code, not the folder name**
- Both confirmations ask for the four-character project code. The folder is chosen from a list, named in
  the modal, and picked out in the structure tree - re-typing `DesignPhase01__ConceptDesign__Scheme-01`
  was keystrokes, not deliberation.
- The match is case-insensitive, and re-checked in Ruby before anything is deleted.

**A duplicate of my own making, removed**
- This release also deletes a second R2 query/purge implementation added earlier in the same session,
  built against `CloudflareR2__ModelSync__Main__.py --purge`. It duplicated the existing cloud manager and
  was worse: whole-project only, and blocking. The cloud manager's per-folder purge is what survives.

**Two real faults found while consolidating**
- `truevision_cloud_manager.rb` was **never required by Main.rb**. It only loaded through the hot
  reloader's `Dir.glob`, so a fresh SketchUp session ran the old blocking `Open3` path while a reloaded
  one ran the PowerShell/Fiber path. Now required last, where its deliberate overrides belong.
- The cloud inventory code is a second IIFE at the end of the bridge script and cannot see the first
  one's private helpers. The purge confirmation threw `na__tvgb__setStatus is not defined` on its first
  run. A small deliberate surface - `Na__Tvgb__Confirm`, `Na__Tvgb__SetStatus`, `Na__Tvgb__ProjectCode` -
  is now published for it rather than reaching across the boundary.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.10.0 - 19-Sep-2026
#### Export Just The Furniture

**Why**
- The manifest was a list of what would happen, not a set of choices. Re-exporting to fix one storey's
  furniture meant writing all 57 files and pushing all 57 to R2.
- Some models should never export certain groups at all, permanently, and that belonged in the model
  rather than in Adam's memory.

**New:** `Na__TrueVision__GlbBuilder__ExportSelection__.rb` (1.0.0)
- A checkbox on every file in the manifest, a checkbox on every group header, and Enable All / Disable
  All above the list. The count reads "49 of 51 selected" and turns amber when it is not all of them.
- **The store holds the DESELECTED names, never the selected ones.** That is what makes everything default
  to ON: a file the model has never seen - a new tag, a new storey, a renamed element - is absent from the
  store and therefore exports. Adding a tag can never silently produce a file that does not export.
- Saved to the model's own attribute dictionary, so the choice survives the session and travels with the
  .skp. Two models can disagree about furniture.
- Stale names are pruned on every rescan, so a renamed tag cannot leave an invisible "off" behind.

**The engine honours it, not just the list**
- `Na__ExportCore__PerformExport` reads the set once and skips the writes: flat groups, storey elements,
  and linetype linework all check the file name before the engine is called. The counts in the report are
  the real counts, and a "Toggled Off" SKIP step says how many were held back.
- A group header toggle is **tri-state**: on when the whole group is on, off when none of it is, and an
  indeterminate dash when a storey is partly selected.

**The dangerous part, and what stops it**
- Exporting into a project folder clears the old files first. With a partial selection, clearing the whole
  folder would have deleted precisely the models being left alone - the "just the furniture" case would
  have destroyed everything else in the scheme.
- Both paths now take the list of files this export will actually write. **Only those are removed.**
  Archiving still zips the entire folder, so the archive stays a complete snapshot, but it deletes only
  what is about to be replaced and says how many it left in place.
- Disabling everything is now its own note - "Every file is toggled off" - rather than being confused
  with a model that has no exportable tags.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.9.3 - 19-Sep-2026
#### The Sync That Said Yes And Meant Nothing

**The symptom**
- The report read clean end to end: project built, "RB05__WestFarm mirrored to R2", 57 files exported.
- TrueVision then 404'd on the three new linetype GLBs. The project data on the CDN listed them; the
  bucket did not have them. Nothing had been uploaded at all.

**The cause: a silent yes/no prompt, answered by EOF**
- `CloudflareR2__ModelSync__Main__.py` previews the upload and then asks on stdin:
  *"Proceed with uploading files to Cloudflare R2? (yes/no)"*.
- It has an `auto_confirm_upload` parameter for exactly this case, but **it is never wired to a CLI flag**
  and `main()` never passes it, so the prompt always runs.
- Under `Open3` stdin is closed. `input()` raises `EOFError`, the script catches it, prints
  `[CANCEL] Upload cancelled` and **`return 0`**. A success exit code for an upload that never happened.
- The orchestrator trusted that exit code. Both halves were wrong, and they agreed with each other.

**The fix, in two parts**
- **Answer the prompt.** `Open3.capture3` is now given `stdin_data: "yes\n"` for a real push. That is
  precisely what the interactive menu does, and the dialog has already confirmed with the user before
  reaching this point. The dry run is left unanswered, because it never asks.
- **Stop trusting the exit code.** `Na__CloudSync__DescribeR2Outcome` reads the script's own output:
  `Upload complete! N file(s) uploaded, M failed` reports the real count; `All files are up to date` is a
  legitimate no-op; **`[CANCEL]` is now reported as a FAILURE** however the process exited. If the output
  cannot be read at all - a GUI host can hand back empty pipes - the step says the upload is unconfirmed
  and points at the log, rather than inventing a success.

**Archiving is now a choice, and it is a zip**
- The overwrite modal offers two real actions: a green **Archive, Then Export** and a red
  **Overwrite Without Archiving**, with Cancel. Green is rightmost, so the safe path is the default.
- Archiving now compresses the previous GLBs into one dated file rather than moving loose copies:
  `{ProjectCode}__TrueVision__ArchivedModels__{Stage}__Archived__19-Sep-2026.zip`, inside the folder's
  `00__Archive`. A second archive on the same day gets a numeric suffix rather than overwriting the first.
- The zip writer is pure Ruby on the bundled zlib, ported from the ValeVision Cloud Sync GLB archiver -
  no gem, no shelling out.
- **The archive is local only.** `00__Archive` is skipped by the build, so it never becomes a model group
  and is never uploaded. The modal says so.
- If the archive cannot be written the export **stops**. A failed archive must never quietly become an
  overwrite.
- Overwriting deletes the existing GLBs before exporting, so a stale file whose tag no longer exists
  cannot survive into the new set.

**Note on the user's naming**
- The spec read `ArchivedModeld`; written as `ArchivedModels`, taking it as a slip.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.9.2 - 19-Sep-2026
#### Nothing Big Happens Without Being Asked First

**Why**
- Duplicate Selected fired the instant it was clicked and copied 54 GLB files. Adam duplicated an entire
  job by accident, and there was no way to undo it from the dialog - no delete, nothing.
- The overwrite path had a confirmation from the start. Create and Duplicate did not, which was simply
  inconsistent: they are the two actions that add model groups the next push publishes to R2.

**Every folder action now confirms, and shows the project while it asks**
- Create Folder, Duplicate Selected and the new Delete all raise a modal naming the folder, the file
  count and the destination, with the **live project structure** rendered underneath - the real tree read
  off disk, with the affected folder picked out in red and the export target in blue.
- Duplicate leads with the number it is about to copy: "Duplicate 54 Files". The accidental click that
  started this would have been a legible question instead.
- Cancel dispatches nothing. Verified, not assumed.

**New: a Danger Zone, and a way back from a mistake**
- A collapsed section on the Project tab that deletes the selected design phase folder.
- **The folder name must be typed out in full.** The accept button stays disabled until it matches
  exactly, `AcceptConfirmModal` re-checks it before acting, and `Na__ProjectActions__DeleteScheme`
  re-checks it again in Ruby - a UI bug must not be able to delete the wrong folder.
- Archiving is the default: the folder moves into `00__Archive/Deleted__{timestamp}`, which the build
  skips, so the scheme leaves TrueVision while the files stay on disk. An explicit checkbox opts into a
  permanent delete.
- Deleting the model's own target re-aims it at the latest remaining scheme rather than leaving it
  pointing at nothing.

**Said plainly, because it is not obvious**
- **Neither delete mode removes anything from Cloudflare R2.** `CloudflareR2__ModelSync__Main__.py` only
  uploads; its single deletion path is `--purge`, which is interactive and purges every GLB for a project
  code. Files already pushed stay in the bucket - orphaned, and invisible to the app once the project
  data is rebuilt. Both modals say so.

**The default target is now the latest scheme, not the busiest**
- `Na__PortalMapper__SuggestTargetFolder` picks the most recently written folder, falling back to the
  highest scheme number. Re-exporting over the latest concept is the common case, so that is what a
  freshly linked model aims at - and the overwrite confirmation stands in front of it.

**One unguarded path closed**
- The generic `RunProjectAction` refuses `create_scheme`, `duplicate_scheme` and `delete_scheme` outright.
  Each has its own confirmation function, and a future wiring mistake cannot resurrect the unguarded
  Duplicate that caused this.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.9.1 - 19-Sep-2026
#### The Dialog That Rendered But Could Not Think

**The symptom**
- The dialog opened, looked right, and did nothing. Every value read as an em dash, the manifest was
  empty, and the console said `Uncaught SyntaxError: Invalid or unexpected token`, then
  `Na__Tvgb__ShowTab is not defined` once per click.

**The cause: `gsub`'s two-argument form interprets the REPLACEMENT string**
- `html.gsub('{{UI_BRIDGE_SCRIPT}}', script)` does not insert `script` verbatim. Ruby reads backslash
  sequences in the replacement: `\\` collapses to one backslash, `\0`-`\9` and `\&` become captures,
  `` \` `` becomes the pre-match, and **`\'` becomes the entire post-match**.
- The bridge script contains `'...folder\'s 00__Archive...'`. That `\'` was replaced by everything after
  the placeholder - including the template's own `</script></html>` - dropping a literal `</script>` into
  the middle of a JavaScript string. The browser closed the script tag there, and the file died mid-token.
- 56 characters of corruption across 4 `\'` and 4 `\\` in the JS, plus the `\25B8` caret glyph in the CSS,
  where `\2` silently became capture group 2 (empty).

**The fix**
- Every asset substitution in `Na__UserInterface__GenerateDialogHtml` now uses the BLOCK form,
  `gsub('{{X}}') { value }`, whose return value is inserted verbatim with no backslash interpretation.
- The reason is written at the call site, because the two-argument form is the one that looks correct.

**Why the browser preview missed it**
- The preview harness composed the page with JavaScript `split().join()`, which is literal. It was
  faithfully testing the fixed behaviour before the fix existed. The verification now simulates Ruby's
  actual replacement semantics, extracts the inlined script from the composed page, and parses it - so
  a regression here fails on the bench rather than in SketchUp.

**Checked, not assumed**
- Every other two-argument `gsub` in the plugin was audited: all have replacement strings with no
  backslashes (`%20`, `&amp;`, `%02d` output), so none were affected.
- ValeVision Cloud Sync uses the identical two-argument pattern in its own DialogManager. Its current
  CSS and JS happen to contain no hostile sequences, so it works today - but it is one escaped
  apostrophe away from the same failure. Flagged, not changed.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.9.0 - 19-Sep-2026
#### The Model Remembers Which Project It Belongs To

**Why**
- The exporter wrote GLBs to a folder you picked, every time. Then you opened the portal folder, found the
  right scheme, pasted them in, ran the build script, typed the project code, typed 3, and waited. Six
  steps of remembering, four of which the model could have remembered for you.
- Nothing in the .skp knew it was West Farm. The project code lived in Adam's head between the model and
  the folder, and that is exactly the kind of knowledge that goes wrong at 7pm on a Friday.

**New:** `Na__TrueVision__GlbBuilder__ProjectLink__.rb` (1.0.0) - the model remembers
- A model attribute dictionary, `Na__TrueVision__GlbBuilder__ProjectLink`, holding the project code, the
  resolved portal folder, and the design phase folder this model exports into. It is saved in the .skp,
  so it survives closing SketchUp and travels with the file.
- **The link is entirely optional.** `prompt_dismissed` records that you cleared the prompt, so a model
  that is not a project export asks once and then never again. Every project feature stays greyed out
  with the reason on hover, and the folder-picker export is untouched.

**New:** `Na__TrueVision__GlbBuilder__ProjectPortalMapper__.rb` (1.0.0) - code to folder
- Finds `na-project-portal`, reads the ProjectVision master index, and turns `RB05` into a full path plus
  the project's name and brief from `ProjectAdmin__ProjectConfig__.json`. A project created since the last
  index build is still found, by scanning the year folders for `{CODE}__{Name}`.
- Lists every folder under `30__TrueVision__AppContent` with its GLB count and last-written date, applying
  the same skip rules as `ProjectVision__BuildScript__.py` - so what the dialog lists is what the build
  will publish.
- **Owns the canonical folder naming, and the aliases.** `DesignPhase00__ExistingConditions` is the name
  going forward; `DesignPhase01__ConceptDesign__ExistingBuilding` is listed as an alias and is still
  recognised as Existing Conditions, flagged in the UI as a legacy name. **Nothing on disk is renamed** -
  seven live projects use the old name and TrueVision reads it.
- Creating a scheme refuses to hand back a folder that already exists, and refuses a second Existing
  Conditions when an alias folder already covers it.

**New:** `Na__TrueVision__GlbBuilder__CloudSyncOrchestrator__.rb` (1.0.0) - the push
- Runs the **same two Python scripts** `ProjectVision__BuildPipeline__.ps1` runs for its menu option 3:
  `ProjectVision__BuildScript__.py`, then `CloudflareR2__ModelSync__Main__.py --project {FOLDER} --tv-only`.
  Those are the exact arguments the .ps1 assembles. No sync logic is reimplemented here.
- They are called directly rather than through the .bat, because the .bat launches a detached PowerShell
  with `-NoExit` and the .ps1 ends on a `Read-Host` - neither is safe to drive from a host that needs to
  know whether the work succeeded. The .bat is still one click away on the Project tab when the
  interactive menu is what you want.
- `--dry-run-only` is exposed as its own Dry Run card, so you can read what would change before it does.
- Python discovery follows ValeVision Cloud Sync's, for its reason: SketchUp's child-process PATH can
  resolve a bare `python` to the Windows Store stub, which runs and produces nothing at all.

**New:** `Na__TrueVision__GlbBuilder__ProjectPortalConfig__.json`
- Portal search paths, the master index location, the design phase catalogue with its aliases, the build
  pipeline scripts and the Python override. Hand-editable, reloaded on Reload Scripts.

**Changed:** the dialog gains a Project tab
- The linked project with its brief, the folder list with GLB counts and dates, a phase picker that names
  the next folder it would create, Duplicate Selected for a Scheme-02 that starts from Scheme-01, and the
  three R2 cards.
- Two new Export cards: **Export To Project Folder** (straight into the scheme folder, no picker) and
  **Export And Sync To Cloud** (that, then the build, then R2).
- **Overwriting a scheme is confirmed before anything is written**, naming the folder and its file count,
  and the previous GLBs are moved into that folder's `00__Archive/{timestamp}` rather than replaced. A
  confirmed overwrite stays recoverable.
- The link prompt opens once per model, over the Export tab, with Export Without A Project as the way out.

**Three bugs caught by rendering the dialog in a browser rather than reasoning about it**
- `.naTvgb__Modal { display:flex }` outranks the browser's own `[hidden]` rule, so both modals rendered on
  load. An explicit `[hidden]` rule restores it.
- `applyButtonLockState` returned early while running, which skipped the plain buttons - Unlink and
  Duplicate stayed clickable underneath a running export.
- Worse: several project actions report only through the status line, never a report. The dialog cleared
  its running lock only on a report, so creating a folder would have locked the whole UI until reopened.
  The project status push now clears it, and the router always ends on one.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.8.0 - 19-Sep-2026
#### The Exporter Puts On The House Uniform

**Why**
- ValeVision Cloud Sync already settled what a Noble Architecture sync dialog looks like: brand header,
  tabs, action cards that say what they do before you press them, and a report with OK / ERR / SKIP
  badges telling you exactly what happened. The GLB Builder predated all of it and looked like it.
- The two plugins sit next to each other in the same menu and do adjacent jobs. Looking like two
  different products was the wrong signal, and the old dialog's one real weakness was the ending: a
  modal message box that vanished, taking the result with it.
- The exporter also had no toolbar button. It lived three levels down the Extensions menu.

**New:** `05__Plugin__UserInterface/` - the dialog is no longer a heredoc
- `Na__TrueVision__GlbBuilder__UiLayout__.html`, `__Styles__.css` and `__UiBridge__.js`, inlined into the
  HtmlDialog at render time through `{{PLACEHOLDER}}` substitution - the ValeVision pattern exactly.
- 39KB of HTML, CSS and JavaScript came out of `Na__TrueVision__GlbBuilder__UserInterface__.rb`. The Ruby
  now builds data and pushes it; the assets decide how it looks.
- **Nothing model-specific is interpolated into the template.** The model status and the whole export
  manifest travel as JSON to `Na__Tvgb__ReceiveModelStatus`, so a rescan repaints the manifest without a
  `set_html` round trip - and the new Rescan Model card costs nothing to add.

**New:** `Na__TrueVision__GlbBuilder__ToolbarIconLoader__.rb` (1.0.0)
- A toolbar button carrying the Noble Architecture square logo, opening the export dialog.
- The `@na_toolbar` guard survives a `load`-based hot reload, so Reload Scripts cannot stack duplicate
  toolbars onto the session.

**New:** `Na__TrueVision__GlbBuilder__PathResolver__.rb` (1.0.0)
- Every plugin-internal path in one place, mirroring the ValeVision resolver, plus
  `Na__PathResolver__FileUriFor` which normalises a Windows path into a `file:///` URI the Chromium
  dialog host will actually resolve.

**New:** `06__Assets/` - brand assets
- The Noble Architecture horizontal logo, the square toolbar icon at 192px and 32px, and the three
  Open Sans faces (Light 300, Regular 400, SemiBold 600).
- **The header logo is pulled from `noble-architecture.com`**, with the bundled copy as an `onerror`
  fallback and a hidden image if both fail. The canonical asset wins when there is a network; the
  dialog never shows a broken-image glyph when there is not.
- **Open Sans loads local-first, web-second**, matching `Na__CoreUi__Styles__Fonts__.css` in the
  TrueVision web app - instant offline, still correct if the bundled folder ever goes missing. The
  plugin and the app it feeds now render in the same face.

**Changed:** `Na__TrueVision__GlbBuilder__UserInterface__.rb` (2.8.0)
- Rebuilt around the dialog lifecycle, a single `na_tvgb_run_action` callback, and three push helpers
  (status, report, model status). Re-opening brings the existing dialog to front instead of stacking.
- **The export no longer ends in a message box.** It runs `quiet: true` and reports into the panel:
  mesh, linework and linetype counts, the output folder and the log filename, each with a badge. A zero
  count is SKIP, not ERR - a model with no linetype tags is a normal model, not a failed export.
- The dialog stays open afterwards, so the result is still on screen while you check the folder. The
  Explorer reveal still fires on success, as it always did.
- Export GLB Files and Export Site Plan Data grey out when the model cannot supply them, with the reason
  on hover. Rescan Model stays live always.

**Changed:** `Na__TrueVision__GlbBuilder__CoreExport__.rb`
- `Na__ExportCore__PerformExport` now records a structured summary - counts, log path, output folder -
  read back through `Na__ExportCore__LastExportSummary`. Return values are unchanged, so the ValeVision
  Cloud Sync bridge and every other caller are untouched.
- The "no valid tag prefixes" message box now respects `quiet:`, like every other message box in that
  method. Programmatic callers were being interrupted by a modal they had explicitly asked to suppress.

**Changed:** `Na__TrueVision__GlbBuilder__DynamicReloaderPluginUtil__.rb`
- The reloader was looking for `...__Loader.rb`; the file on disk is `...__Loader__.rb`. Corrected, so
  Reload Scripts stops reporting a loader it could not find.

**Unchanged**
- The export engine, the geometry and material handling, the tag ranges and the site plan export. This
  release is the dialog and the toolbar; not one triangle moves differently.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.7.3 - 18-Sep-2026
#### Linetype Linework - The Dashed Line You Tagged Is the Dashed Line You Get

**Why**
- Adam draws a line in SketchUp, tags it `02__Linetype__DashedLines`, and means something by it: this is
  dashed. The same for centre lines, dotted lines, door swings, clearances, overhead extents, building
  joins and work coming out.
- Every one of those tags was excluded from the export. The meaning stopped at the SketchUp file, and the
  drawing editors downstream had no way to know a line was ever meant to be anything but solid.
- The Site Plan Export had already answered this question for site plans: one GLB per tag, a line type
  carried with it. This does the same for the model.

**New module** `Na__TrueVision__GlbBuilder__LinetypeLineworkExport__.rb` (1.0.0)
- A LINETYPE TAG is a Tags SSOT entry carrying `Glb__LineworkOnly`. There is no numeric range and there
  cannot be one: these tags sit in 01 and 02, which the model export skips, and several share a number.
  The flag picks the file, never the number - the same rule the site plan tags follow.
- The whole model is walked once. Every edge belongs to the nearest linetype tag on itself or on a group
  or component above it, **at any nesting depth**, so a door swing drawn inside a door component and a
  dashed line drawn three groups down both reach the drawing.
- Tag visibility is ignored (`LinetypeExportConfig.ExportIgnoresTagVisibility`): a model tidied for a
  render still carries its linework. Hidden entities, and hidden, soft and smooth edges, are skipped and
  counted, and the count is written to the export log against the tag it would have drawn on.
- One file per tag that holds geometry - `{prefix}{Stem}__LineworkModel__.glb` - a single non-indexed
  LINES primitive (POSITION + COLOR_0) in world metres, Y up: the model GLBs' own frame, so the lines
  land on the model. The tag, the stem, the label and the line type ride along in `asset.extras`.
- **Older tag names still work.** `Glb__LineworkLegacyTagNames` lists the names a tag used to have -
  `01__ModelFlag__BuildingJoinLines`, `02__ClearanceLines` - and geometry on one lands in the same
  file as the canonical name. The buckets are keyed by export stem, never by tag name, so two names
  for one linetype can never write the same file twice.
- Written into the MODEL export folder, beside the mesh and category linework GLBs. No manifest: the
  multi-model loader already reads `TrueVision__{Category}__LineworkModel__.glb`, so the filename is the
  whole contract and each tag arrives downstream as its own category.
- **An open group is closed first.** Inside an open drawing context SketchUp reports vertex positions in
  world space, so a walk from the model root through an open group would apply that group's transform to
  points that already carry it. The walk closes back to the root, and says so in the log.

**Changed:** `Na__TrueVision__GlbBuilder__CoreExport__.rb`
- PHASE 3 of `Na__ExportCore__PerformExport`, after the flat and storey exports. The plan lists the
  linetype files and their line types before anything is written; the completion message counts them.
- Both calls into the new module go through guarded wrappers, so a fault there can never stop a model
  export - the same guard the Site Plan Export has.
- A model whose ONLY exportable geometry is linetype linework no longer reports "no entities found".

**Changed:** `Na__TrueVision__GlbBuilder__UserInterface__.rb`
- The export dialog lists the linetype files in their own block, each with its edge count and line type,
  and names the tags in a note. Export GLB Files stays live for a linetype-only model.

**Changed:** `Na__TrueVision__GlbBuilder__TagsManager__.rb`
- The linetype tags are now CREATED. They were fully excluded and unreachable: the Tag Manager skipped
  the whole 02 range, so `02__Linetype__DashedLines` could not be made from the standard set at all.
  Range 02 is open now, but only to `Glb__LineworkOnly` entries - every other 02 tag is a helper and is
  still held back by the fully-excluded test.
- New 02 linetype tags are filed in the "Linetypes" tag folder and take their `Layout__LineStyleName`,
  so the line reads as dashed, dotted or centre in SketchUp as well as in the drawings.

**Changed:** `Na__DataLib__CoreIndex__Tags__.json` (2.3.2)
- Eight entries gain `Glb__LineworkOnly`, `Glb__ExportFileNameStem`, `Glb__LineworkLabel` and
  `Glb__LineworkLineType`: the three `02__Linetype__*` tags, `02__ClearanceLines__IndicatorLines`,
  `02__Linetype__DoorSwings`, and the `01__ModelFlag__` building joins, overhead objects and elements
  for removal.
- `LinetypeExportConfig` is new, beside `SitePlanExportConfig`. `Glb__LineworkLineType` takes the same
  TrueVision EdgeStyles aliases `SitePlan__LineType` does: solid, dashed, dashed-fine, centre,
  centre-fine, phantom, dotted.
- **What each tag does in the model GLBs is unchanged.** The fully-excluded tags are still fully
  excluded; the linework-hidden ModelFlag tags still export their mesh and still suppress their edges in
  the category linework GLB. Nothing is drawn twice.

**Downstream:** TrueVision3D v2.63.1 maps these categories to labels, colours, weights and line types,
and draws them uncut and unclipped. ValeVision3D follows once Adam has tested this pair.

**Not run in SketchUp.** There is no Ruby outside SketchUp on the studio PC. A block-balance check passes
on the new module and on the files changed, against two known-good modules. Reload Scripts, run the Tag
Manager to create the linetype tags, tag some lines, then export.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.7.2 - 14-Sep-2026
#### Site Plan Export - The Checks Are Listed Where You Read Them

**Why**
- After a site plan export the completion message said "Some layers need a look - see the summary shown before
  export, or the log".
- By then the summary had closed, and the log did not contain the checks.

**Changed:** `Na__TrueVision__GlbBuilder__SitePlanExport__.rb` (1.1.1)
- **In the log.** Every check is written to the export log as a warning line, "Check {tag}: {text}".
- **In the message.** The completion message lists the checks itself (up to eight): which layers, and why.
- **No duplicates.** The skipped-edge log lines from 2.7.1 are now part of those check lines.
- **Unchanged.** What exports is the same.

**Not run in SketchUp.** Block-balance check only. Reload Scripts, then export again.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.7.1 - 14-Sep-2026
#### Site Plan Export - Skipped Edges Are Counted, Not Silent

**Why**
- PS01's neighbouring buildings group held 416 edges in the 16:49 entity tree, and the export wrote 394 lines.
- The Site Plan Export skips hidden, soft and smooth edges, and hidden groups or components. It said nothing
  about them, so a gap in the linework could only be found by counting.

**Changed:** `Na__TrueVision__GlbBuilder__SitePlanExport__.rb` (1.1.0)
- **Counted.** Every skipped edge and hidden object counts against the site plan layer it would have drawn on.
- **Reported in three places:** the summary before export ("Check:"), a warning line in the export log, and
  the manifest's `Layer__Warnings`.
- **A tag whose edges are all skipped** is reported, not counted as unused.
- **"Nothing to export"** now says when skipped edges are the reason.
- **What exports is unchanged.** The site plan still draws what SketchUp shows.

**Not run in SketchUp.** There is no Ruby outside SketchUp on the studio PC. A block-balance check passes on
this module and on two known-good modules. Reload Scripts, re-export, and read the summary.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.7.0 - 14-Sep-2026
#### Site Plan Export - One GLB per Site Plan Tag, Fills and a Manifest

**Why**
- Adam tagged up the first site plan model (PS01_M10__SitePlanModel). The dialog's Export GLB Files was
  greyed out, correctly: that is the model export, and site plan tags never go into model GLBs.
  Nothing yet wrote the site plan data itself.

**New module** `Na__TrueVision__GlbBuilder__SitePlanExport__.rb` (1.0.0)
- Reads the site plan layers from the Tags SSOT (local file first, then the DataLib cache): every entry
  carrying `SitePlan__ExportFileNameStem`, with `SitePlanExportConfig` over its defaults.
- Walks the whole model. An edge or face belongs to the nearest site plan tag on itself or on a group or
  component above it. Tag visibility is ignored; hidden objects, soft, smooth and hidden edges, and
  fully excluded reference tags are skipped.
- Per layer: `{prefix}{Stem}__LineworkModel__.glb` (one non-indexed LINES primitive, POSITION + COLOR_0,
  world metres, Y up - the model GLBs' frame). For fill tags, `{prefix}{Stem}__FillModel__.glb`: one
  LINE_LOOP primitive per face ring, with `Na__SitePlanFace` / `Na__SitePlanRing` extras.
- `TrueVision__SitePlanData__Manifest__.json` last: prefix, source model, export time, SSOT version,
  north angle, bounds, and per layer the files, counts, bounds, style (MTE ids resolved to hex), scales
  and warnings.
- Older site plan GLBs in the folder that this export did not write are offered for deletion.
- Before writing: a summary of every layer with geometry, the unused tag count, and checks (a layer
  that is not flat, faces on a lines-only tag, a fill tag without faces, geometry far from the origin).
- File prefix: `PS01_M10__...` and `PS01__...` model names both give `PS01__`.
- Refuses to run while a group or component is open for editing.
- The export folder: pick `SitePlan__DrawingData`, or pick `30__TrueVision__AppContent` and it exports
  into (and creates) its site plan folder. Any other name asks first. The last folder is remembered.

**Wiring**
- Dialog: an **Export Site Plan Data** button, enabled when the model has site plan tags. A note counts
  them. The empty-export line says to use the site plan export, and the excluded-tags note says what it
  really counts.
- Extensions menu: Na__TrueVision3D > Export Site Plan Data (appears after a SketchUp restart).
- Main: `Na__PublicApi__ExportSitePlanData`. The module is required inside a guard, so a fault in it can
  never stop the model export loading.

**Not yet verified in SketchUp** - there is no Ruby outside SketchUp on the studio PC. Reload Scripts, then run
the export on PS01_M10.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.6.2 - 14-Sep-2026
#### Site Plan Tags (71-75) Join the SSOT - Create Them, Then Tag a Model

**Why**
- TrueVision3D is gaining Site Plan drawings - block plans at 1:500 and location plans at 1:1250 -
  drawn from 2D site plan data exported out of SketchUp, one GLB per tag. The plan lives in the public
  repo: `na-apps/30__TrueVision__CoreAppCode/TrueVision__PLAN__SitePlanDrawings__.md`.
- This version adds only the tags, so a model can be tagged up. The Site Plan Export itself comes next.

**New SSOT data**
- Tags SSOT v2.3.0 - new section `71_75__SitePlanTags__`, 18 tags. Similar layers share a number and
  differ by name (Adam, 14-Sep-2026):
  - 71 Base Map - OsMapping, Amendments, Contours
  - 72 Boundary - RedLine, BlueLine, WallsAndFences, SettingOutLines
  - 73 Buildings - Existing, ToBeDemolished, Proposed, ProposedSecondary
  - 74 External Works - HardSurfaces, ParkingAndAccess, DrainageAndServices
  - 75 Soft Landscape - Trees, HedgesAndPlanting, TreesToRemove, RootProtectionAreas
- New `SitePlan__` fields on each entry: export stem, layer label and group, draw order, whether closed
  faces export as fills, default line colour (MTE id), line type (TrueVision EdgeStyles alias), weight in
  paper mm, fill colour and opacity, and the scales the layer shows at by default.
- New top-level `SitePlanExportConfig`: folder `SitePlan__DrawingData`, manifest name, file suffixes, tag
  pattern `^\d{2}__SitePlan__`, scales [500, 1250], SketchUp tag folder "Site Plan".
- Every site plan tag is in `ExportExclusions.FullyExcludedTagNames` (the model export never writes it, at
  any depth) and `AdvancedSwapOffTagNames` (Edge Paint leaves its edges alone). No entry carries
  `Glb__ExportFileNameStem`, so the Cloud Sync stem map is unchanged.
- EdgeMaterials SSOT v2.1.0: `MTE205__LineColour__Blue` `#1E88E5` (Material Blue 600), for the blue line
  and drainage.

**Code**
- `Na__TrueVision__GlbBuilder__TagsManager__.rb`: `NA__TAGS_MANAGER__CREATE_PREFIX_RANGES` gains `(71..75)`.
  Entries carrying `SitePlan__ExportFileNameStem` are created although fully excluded, and each new one is
  filed in the "Site Plan" tag folder (SketchUp 2021 and later; older versions keep it at the top level).
- `Na__TrueVision__GlbBuilder__TagsIndex__.json` (local fallback) gains the 18 tags.
- README range table gains the 71-75 row.
- `Na__TrueVision__GlbBuilder__Main__.rb` / `CoreExport__.rb`: new `SITE_PLAN_TAG_PATTERN` (`^\d{2}__SitePlan__`).
  `Na__ExportCore__IdentifyExcludedLayers` excludes any tag matching it, as well as the names in
  `FullyExcludedTagNames`.

**Downstream**
- Top-level groups on 71-75 were already ignored by the model export (no export range). Nested site plan
  geometry is now kept out at any depth too: by pattern straight away, and by name once the SSOT is on
  GitHub (the exporter reads it GitHub-first through a 30-minute cache). The Tags Manager reads the local
  file first, so the tags can be created before a push.
- The Site Plan Export itself - one GLB per tag, fills, manifest - is not in this version. When it is built it
  must use its own exclusion set: `@excluded_layers` now removes every site plan tag.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.6.1 - 11-Sep-2026
#### Entourage Silhouettes Get Their Own Tag (61) and GLB Segment

**Why**
- Fill-only entourage silhouettes (`60_03xx__SceneEntourage__SilhouettePerson__*`, grey
  `MAT901__Entourage__Silhouette__MidGrey` fill, no linework) shared tag 60 with the Detailed
  linework entourage, so ValeVision could only switch both on or off together. Scenes and
  videos need to show one without the other.

**New SSOT data**
- Tags SSOT v2.2.2: new `61__Scene__Entourage__Silhouette` tag -> `TrueVision__SceneEntourageSilhouette`
  GLB stem, range `[61]`, storey element `SceneEntourageSilhouette`, `Glb__LineworkHidden: true`
  and listed in `ExportExclusions.LineworkHiddenTagNames`, so nothing on the tag exports linework.
  Carved out of the Scene Context range exactly as tag 60 was: `61_70__SceneContextual` narrows to
  `62_70__SceneContextual` (range `62..70`). Checked before carving: across all 150 Whitecardopedia
  `project.json` files only 63752 Kay ever exported a SceneContextual GLB, and its current model
  carries no 61-70 tag (that GLB predates the 02-Jul tag 60 carve-out).
- Components SSOT v1.4.5: `SceneEntourage2D__Billboard__` description records that silhouettes go on
  tag 61. No new family: tag 61 is not a family detection tag, so silhouettes on it fall through to
  the family's name regex and keep their per-component `ShadeFlatness`.

**Code**
- `Na__TrueVision__GlbBuilder__TagsManager__.rb`: `NA__TAGS_MANAGER__CREATE_PREFIX_RANGES` carve-out
  widens `(60..60)` -> `(60..61)`, so "Create Standard Tags" makes the new tag.
- `Na__TrueVision__GlbBuilder__Main__.rb`: hardcoded fallbacks (used only if the DataLib fails to
  load) updated in parallel: `TrueVision__SceneEntourageSilhouette => [61]`,
  `TrueVision__SceneContextual => (62..70)`, `61 => "SceneEntourageSilhouette"`, and the tag added to
  `LINEWORK_HIDDEN_DEFAULTS`.

**Downstream**
- Cloud Sync: no change. `Na__ValeVisionCloudSync__TagVisibilityCapture__.rb` flattens the local Tags
  SSOT into `{ Tag__SketchUpName => Glb__ExportFileNameStem }`, so per-scene visibility of tag 61 is
  captured as `ValeVision__SceneEntourageSilhouette` automatically.
- ValeVision3D: the toggle menu, Presentation Mode scene visibility and Video Studio layer overrides
  are all keyed by category, so the new GLB segment is toggleable with no new logic. ValeVision gets
  a display label and joins the Layout Editor context categories (ValeVision DEVLOG, 11-Sep-2026).
- The exporter reads the Tags SSOT GitHub-first: push the SSOT before syncing, or tag 61 still
  exports into SceneContextual while Cloud Sync already captures it as the new category.

# ---------------------------------------------------------
### GLB Builder Utility - MaterialHandling v3.1.1 - 21-Aug-2026
#### SketchUp Opacity Passthrough for Non-Indexed Materials

**Why**
- `MAT000E__` exempt materials exported with a hardcoded `1.0` alpha. The only
  code that ever set `alphaMode` was `EnrichGltfMaterial`, which reads an
  `Opacity` key from the materials library — and exempt materials are exempt from
  the library by definition, so glazing named e.g. `MAT000E__Glass__Balcony`
  always arrived downstream opaque no matter what the Materials tray said.
- Wanted: paint it, set the Opacity slider, export, see through it — with no new
  SSOT entry and no `MAT###__` index number spent on a one-off.

**Change**
- `Na__MaterialEngine__EnsureMaterialRegistered` — for non-indexed materials
  (`MAT000E__` exempt in every mode, plus plain materials under `:all_materials`),
  reads the SketchUp material alpha and writes `baseColorFactor[3]`,
  `alphaMode: "BLEND"` and `doubleSided: true` when it is below 1.0. Logs the
  passthrough with the resolved alpha.
- New helper `Na__MaterialEngine__ResolveSketchUpAlpha` — `Sketchup::Material#alpha`
  (0.0 - 1.0, the tray Opacity slider), falling back to the colour's 0 - 255 alpha
  channel, then to opaque. Clamped.

**Deliberately unchanged**
- Indexed `MAT###__` materials still take their alpha from `EnrichGltfMaterial`
  so the materials library stays the single source of truth for them.

**Downstream**
- ValeVision3D v2.14.6 preserves transparent `MAT000E__` materials through the
  model loader instead of collapsing them into the opaque whitecard, so exempt
  glazing reads as see-through under PureEngine as well as MaxEngine.

# ---------------------------------------------------------
### GLB Builder Utility - MaterialHandling v3.1.0 - 16-Jul-2026
#### MAT000E__ Exempt Materials Always Export (Including :no_materials)

**Why**
- ValeVision Cloud Sync Whitecard projects use `:no_materials`, which previously
  stripped every material — including `MAT000E__` one-off exception textures.
- TrueVision's exempt prefix was only honoured under `:indexed_only` / MaxModel.

**Change**
- `Na__MaterialEngine__EnsureMaterialRegistered` — `MAT000E__` passes the gate
  in every mode (`:no_materials`, `:indexed_only`, `:all_materials`); colour +
  texture embed; no DataLib PBR enrichment.
- `PrepareMaterialsForExport` — no longer early-returns in `:no_materials`;
  registers exempt materials via the same gate.
- `ResolveMaterialIndexForGroup` — removed blind `:no_materials` return so
  on-demand registration also carries exempt materials.

**Downstream**
- Whitecard Cloud Sync + PureEngine can show throwaway detail textures named
  e.g. `MAT000E__CorbelLeafFake` without converting the project to MaxModel.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.6.0 - 02-Jul-2026
#### Camera Follow Billboards - Multi-Family Support (Scene Entourage 2D)

**Why**
- The Camera Follow / 2D Billboard system (v2.5.0) was built to generalise beyond trees ("trees, people, pets" — see v2.5.0 note below) but the exporter only ever loaded ONE Components SSOT section (`SiteVegetation2D__Billboard__`, hardcoded in `Na__ExportConfig__LoadFromDataLib`). Adding a second billboard family (2D people/pet entourage) required the handler to tell multiple tag/regex/behaviour configs apart.

**New SSOT data**
- Tags SSOT v2.2.1: new `60__Scene__Entourage__2D` tag → `TrueVision__SceneEntourage2D` GLB stem, range `[60]`. Carved out of `60_70__SceneContextual`, which narrows to `61_70__SceneContextual` (range `61..70`). Named "Scene" rather than "Site" deliberately — Site__* is reserved for landscape/vegetation context (trees, planting), while people/pets are scene decoration.
- Components SSOT v1.4.2: new `SceneEntourage2D__Billboard__` section, sibling to `SiteVegetation2D__Billboard__`. Naming pattern `{NN}_{NNNN}__SceneEntourage__{Type}__{Name}__{HeightOrSize}__Var-{NN}` (e.g. `60_0100__SceneEntourage__Person__WomanWalking__1.7m-Height__Var-01`), detection regex `^\d{2}_\d{4}__SceneEntourage__`, same shared `00__OriginPoint` pivot convention. No section-level `ShadeFlatness` default set (set explicitly per component as entourage assets are authored). AO exclusion token `__SceneEntourage__` added (ProfileLines unchanged, same as vegetation).

**Exporter refactor**
- `Na__TrueVision__GlbBuilder__SpecialObject__CameraFollowObjectHandling__.rb`: replaced single-scalar detection config (`@na_camerafollow_tag_name` / `@na_camerafollow_detection_regex` / `@na_camerafollow_components_map` / `@na_camerafollow_behaviours`) with `@na_camerafollow_families` — an array of `{tag_name:, regex:, components_map:, behaviours:}`. `Configure` now appends rather than overwrites. New `Na__CameraFollowHandler__ResolveFamilyForEntity` resolves which configured family (if any) an entity belongs to (tag match first, then regex); `IsCameraFollowAssembly?`, `ResolveSemanticName`, `ResolveShadeFlatness`, and the baked `yawOnly` extras all resolve per-family instead of off shared globals.
- `Na__TrueVision__GlbBuilder__Main__.rb`: `Na__ExportConfig__LoadFromDataLib` no longer hardcodes a single section key — it walks every `Na__DataLib__CoreIndex__Components` section and configures any with `Behaviours.CameraFollow == true`. Future billboard families (vehicles, cyclists, etc.) need only a new Components SSOT section, no Ruby change.
- Hardcoded fallback `TAG_RANGES` / `STOREY_ELEMENT_TAG_MAP` (used only if the DataLib fails to load at all) updated in parallel: `TrueVision__SceneEntourage2D => [60]`, `TrueVision__SceneContextual => (61..70)`, `60 => "SceneEntourage2D"`.

**ValeVision3D downstream**
- No change required. `3dObjectInteraction__Animation__CameraFollowBillboards__.js` already detects billboards purely by baked `extras.type == 'CameraFollowBillboard'`, independent of source tag. `Na__ModelLoader__MultiModel.js` category parsing is filename-driven (generic `TrueVision__{category}` → `ValeVision__{category}` regex swap), so `TrueVision__SceneEntourage2D` GLBs load automatically.
- Added `ValeVision__SceneEntourage2D` display-name entry to `Na__UiFeature__ModelToggle__Controls.js` (cosmetic — unmapped categories already auto-label). Updated stale `60-70` range comments to `61-70` in the same file and in `Na__ModelLoader__MultiModel.js`.

**Tags Manager**
- `Na__TrueVision__GlbBuilder__TagsManager__.rb`: `NA__TAGS_MANAGER__CREATE_PREFIX_RANGES` carves out `(60..60)` from the excluded 30-70 furniture/context band, so the "Create Standard Tags" tool auto-creates `60__Scene__Entourage__2D` in the model — parity with tag 9 (`SiteVegetation2D`), which already had the same carve-out.

**Components SSOT catalog (v1.4.2)**
- Registered 7 placeholder entries under `SceneEntourage2D__Billboard__.Components` for first-round entourage assets: `60_0100` Man, `60_0200` Woman, `60_0500` Labrador (seated, 0.8m), `60_0600` Dachshund, `60_0700` Pug, `60_0900` British Shorthair cat, `60_1000` Maine Coon cat. Numbering leaves gaps within each category block (People 0100-0400, Dogs 0500-0800, Cats 0900-1200) for future variants/breeds. No `ShadeFlatness` set on any entry yet — pending real assets, resolves to the safe 0.0 (full directional shading) default until authored per component.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.5.1 - 16-Jun-2026
#### Camera Follow Billboards - Per-Component Shade Flatness

**Why**
- Directional lighting darkens a billboard plane at certain yaw angles as it rotates to face the camera. Undesirable for flat 2D planar assets (trees), but some assets may still want directional shading — hence a per-component knob.

**New SSOT data field**
- Components SSOT v1.3.0: `SiteVegetation2D__Billboard__.Behaviours.ShadeFlatness` (0.0–1.0) plus per-component override under each `Components.<name>.Behaviours`.
  - `0.0` = full directional shading (default if absent); `1.0` = fully flat (directional darkening removed, uniform albedo).
  - Spruce sample set to `0.85`.
- Exporter resolves component-override → section-default → `0.0` and bakes `shadeFlatness` into the assembly node `extras` (works in PureEngine, which does not load the DataLib at runtime).

**ValeVision3D downstream**
- `3dObjectInteraction__Animation__CameraFollowBillboards__.js` reads `extras.shadeFlatness` and patches the billboard fill material (`onBeforeCompile`, three.js r160) to `mix(lit, albedo, flatness)`. Materials are cloned per billboard so shared instances are untouched. Linework (LineMaterial) is unaffected.
- Master switch: AppConfig `3dObject__Interaction__CameraFollow__FlatShadingEnabled` (default true).

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.5.0 - 16-Jun-2026
#### Camera Follow / 2D Billboard Vegetation Export

**Why**
- Support lightweight 2D planar site vegetation (trees, people, pets) that always face the camera in ValeVision and TrueVision, matching SketchUp's billboard component behaviour.

**New special-object handler**
- `Na__TrueVision__GlbBuilder__SpecialObject__CameraFollowObjectHandling__.rb`:
  - Detects assemblies by SSOT name regex (`SiteVegetation2D__Billboard__`) and/or tag `09__Site__Vegetation__2D`.
  - Captures `00__OriginPoint` group centre as `pivotLocal` in glTF node extras; origin geometry excluded via `FullyExcludedTagNames`.
  - Preserves hierarchy (mesh + linework) with `extras.type = CameraFollowBillboard`.
- Wired at the same four injection points as ADR door assemblies (mesh top-level, TraverseEntities, linework top-level, TraverseEdges).
- Instancing scan skips camera-follow assemblies (each instance needs its own pivot).

**DataLib / export segmentation**
- Tags SSOT v2.1.0: new `09__Site__Vegetation__2D` tag → `TrueVision__SiteVegetation2D` GLB stem; range 9 removed from `07__Landscape`.
- Components SSOT v1.2.0: new `SiteVegetation2D__Billboard__` section + first tree component entry; AO exclusion token `__SiteVegetation__` added (ProfileLines unchanged).

**ValeVision3D downstream**
- `3dObjectInteraction__Animation__CameraFollowBillboards__.js` reads baked extras and rotates billboards each render frame around Y through `pivotLocal`.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.4.0 - 07-Jun-2026
#### Name-Based Profile-Line (Linework) Exclusion

**Why**
- A potted olive-tree with 2,557 instanced leaves seized the TrueVision renderer. The dominant cost was the exported edge linework being upgraded to thousands of `LineSegments2` fat-line objects at runtime. The cleanest fix is to never export the edges for foliage at all.

**New DataLib-driven name exclusion**
- New `Na__DataLib__PipelineExclusions` section added to `Na__DataLib__CoreIndex__Components__.json` (SSOT, bumped to v1.1.0) with a `Na__DataLib__PipelineExclusions__ProfileLines.Names` token list and a `MatchMode` (`contains`). Tokens match SketchUp Group names AND Component definition names, so the rule applies equally to groups and components and generalises across plants.
- `Na__TrueVision__GlbBuilder__Main__.rb`:
  - New module vars `@na_datalib_profileline_excluded` / `@na_datalib_profileline_matchmode`.
  - `Na__ExportConfig__LoadFromDataLib` now also loads `Na__Cache__LoadData(:components)` and reads the ProfileLines exclusion tokens + match mode.
  - New getters `Na__ExportConfig__ProfileLineExcludedNames` and `Na__ExportConfig__ProfileLineMatchMode`.
- `Na__TrueVision__GlbBuilder__CoreExport__.rb`:
  - New `Na__Helpers__NameMatchesAnyToken?` (contains/prefix matching) and `Na__Helpers__EntityProfileLineExcluded?` (tests entity name + component definition name).
- `Na__TrueVision__GlbBuilder__EngineCore__LineworkModelHandling__.rb`:
  - Both Group/Component branches of `Na__LineworkEngine__TraverseEdges` now `next if Na__Helpers__EntityProfileLineExcluded?(entity)` — the whole subtree's edges are skipped (covers stems, branches, leaves container). Mesh export is untouched.
- `Na__TrueVision__GlbBuilder__EngineCore__ComponentInstancing__.rb`:
  - `Na__Instancing__ProcessAllInstancedLinework` skips any instanced definition whose name matches the ProfileLines tokens, so the heavily-instanced leaf component never produces a `SharedLinework_*` resource or nodes.

**Net effect**
- The `__LineworkModel__` GLB no longer contains leaf/stem/branch edges; the plant pot and all other geometry keep their edges. A re-export is required for existing models.

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.3.0 - 25-May-2026
#### ModelFlag Tags + Buffered TXT Export Log

**New ModelFlag Tag Rules**
- Three new `01__ModelFlag__*` tags added to `Na__DataLib__CoreIndex__Tags__.json` (SSOT):
  - `01__ModelFlag__FloorLevelLines` — mesh exported normally; **edges suppressed in linework GLB** at any nesting depth. Dashed red line style.
  - `01__ModelFlag__BuildingJoinLines` — same linework-hidden rule; dash-dot red line style.
  - `01__ModelFlag__ElementsForRemoval` — **fully excluded** from both mesh and linework GLBs. Long-dash magenta line style.
- `ExportExclusions` in the Tags JSON now carries a new `LineworkHiddenTagNames` array alongside the existing `FullyExcludedTagNames` array. The Ruby loader reads both.
- Hardcoded fallback constants `LINEWORK_HIDDEN_DEFAULTS` added to `Na__TrueVision__GlbBuilder__Main__.rb` so the rule works even offline.
- `Na__Helpers__LayerLineworkHidden?` helper added to `Na__TrueVision__GlbBuilder__CoreExport__.rb`.
- `Na__ExportCore__IdentifyExcludedLayers` now populates a third bucket `@linework_hidden_layers` alongside `@excluded_layers` and `@treat_as_untagged_layers`.
- `Na__LineworkEngine__TraverseEdges` and the top-level loop in `Na__LineworkEngine__ExportLineworkToGlb` both short-circuit on `LayerLineworkHidden?` — for Groups/Components the whole subtree is skipped, for bare Edges only that edge is dropped. Mesh engines are untouched.
- The `Na__Instancing__BuildSharedLinework` path inherits the new filter automatically since it calls `Na__LineworkEngine__TraverseEdges`.
- All three tags are included in the *Create Standardised Tags From Index* button output (TagsManager eligibility filter updated). Line styles and edge colours are applied at creation time via new `Na__TagsManager__ApplyTagStyling` helper.

**New GlbBuilderConfig + Logging Block in Tags JSON**
- `GlbBuilderConfig.Logging` section added to `Na__DataLib__CoreIndex__Tags__.json`:
  - `ConsoleVerbose: false` — disables real-time per-entity `puts` to the Ruby Console by default. Major export speed improvement.
  - `TextFileEnabled: true` — always writes a complete export log as a TXT file alongside the GLB outputs.
  - `TextFileNamePattern: "GlbBuilder__ExportLog__%TIMESTAMP%.txt"` — `%TIMESTAMP%` expands to `YYYY-MM-DD_HHMMSS`.
- New `Na__TrueVision__GlbBuilder__AppConfig__.json` (local plugin folder) — layered override file. Set `ConsoleVerbose: true` here for live debug sessions without editing the shared GitHub SSOT.
- `Na__ExportConfig__OverlayLocalAppConfig` helper reads the local file at export time and overlays matching keys.

**New Logging Module**
- `Na__TrueVision__GlbBuilder__Logging__.rb` created with four functions:
  - `Na__Log__OpenSession(export_dir)` — opens timestamped TXT file, writes header.
  - `Na__Log__Puts(message)` — writes to TXT; echoes to console only when `ConsoleVerbose` is true.
  - `Na__Log__Warn(message)` — unconditional; always writes to TXT and console. Used for all WARNING/ERROR lines.
  - `Na__Log__CloseSession` — writes footer (elapsed time), closes file, returns path.
- Session opens at the start of `Na__ExportCore__PerformExport` and closes in an `ensure` block so the log is always written even on crash.
- Final messagebox includes the log filename when `TextFileEnabled` is true.

**Files Modified:**
- `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Tags__.json`
- `Na__TrueVision__GlbBuilder__AppConfig__.json` (new file)
- `Na__TrueVision__GlbBuilder__TagsIndex__.json` (fallback entries)
- `Na__TrueVision__GlbBuilder__Logging__.rb` (new module)
- `Na__TrueVision__GlbBuilder__Main__.rb`
- `Na__TrueVision__GlbBuilder__CoreExport__.rb`
- `Na__TrueVision__GlbBuilder__EngineCore__LineworkModelHandling__.rb`
- `Na__TrueVision__GlbBuilder__EngineCore__GeometryHandling__.rb`
- `Na__TrueVision__GlbBuilder__EngineCore__.rb`
- `Na__TrueVision__GlbBuilder__EngineCore__ComponentInstancing__.rb`
- `Na__TrueVision__GlbBuilder__EngineCore__MaterialHandling__.rb`
- `Na__TrueVision__GlbBuilder__EngineCore__MaterialLookupSystem__.rb`
- `Na__TrueVision__GlbBuilder__EngineCore__TextureHandling__.rb`
- `Na__TrueVision__GlbBuilder__SpecialObject__DoorObjectHandling__.rb`
- `Na__TrueVision__GlbBuilder__UserInterface__.rb`
- `Na__TrueVision__GlbBuilder__TagsManager__.rb`
# ---------------------------------------------------------

# ---------------------------------------------------------
###  
#### Interior Door Closed-State Export Hardening + Per-Child Diagnostics

- **Closed runtime MOD bypasses authoring-time hides**: `Na__DoorHandler__ChildExportable?` (now backed by `Na__DoorHandler__ChildExportDecision`) evaluates `Na__DoorHandler__IsClosedRuntimeMod?` BEFORE `entity.hidden?`, `Na__Helpers__EntityExcluded?`, and `entity.layer.visible?`. Closed door panels (and their nested handles / panel-design subgroups) on the `Na__Door__Closed` tag now export even when the author right-click-hides the panel group while previewing the open state or hides the `Na__Door__Closed` tag entirely.
- **Per-child KEEP / SKIP log line**: `Na__DoorHandler__BuildDoorAssemblyNodes` now emits one line per direct ADR child showing the child name, its SketchUp tag, and a short reason code (`closed_runtime_mod_forced_export`, `entity_hidden_in_sketchup`, `tag_in_exclusion_list`, `tag_visibility_off_at_export`, `tag_visible_default_path`, `not_group_or_component`). Makes future "missing MOD" failures self-diagnosing from the Ruby Console.
- **Version banner stamp**: `Na__DoorHandler__ExportDoorAssemblies` and `Na__DoorHandler__ExportDoorLinework` banner lines now print `[DoorHandler v2.2.2]` so a re-export can be verified without inspecting file timestamps.

**Reason for fix:** Interior door ADRs created by Element Assembly Studio Pro tag their closed panel group with `Na__Door__Closed`. Exterior / bifold / sliding doors place their MOD groups on `Layer0` (the default tag), so they never depended on the closed-state guard. Live TrueVision3D scene-graph inspection confirmed the closed MOD was missing from the GLB for every interior door, with no visible MOD child under the ADR in the Three.js tree. The v2.2.1 guard handled the tag-visibility case but still failed if the MOD group itself was hidden via right-click → Hide.

**Files Modified:**
- `Na__TrueVision__GlbBuilder__SpecialObject__DoorObjectHandling__.rb` (closed runtime check hoisted above hidden / exclusion / tag-visibility gates; per-child KEEP/SKIP logging; v2.2.2 banner)
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.2.1 - 25-May-2026
#### Duplicate Storey Container Merge + Interior Door Export Reliability

- **Duplicate storey container merge**: `Na__ExportCore__DetectStoreyContainers` now records storey containers as `StoreyName => [containers...]` instead of overwriting earlier containers with the same tag. This fixes projects that split a storey across multiple root groups, such as separate `90__Storey__GroundFloor` containers for existing and proposed content.
- **Merged per-storey child grouping**: `Na__ExportCore__OrganizeStoreyChildrenByTags` now accepts all containers for a storey and merges their child element groups before building `Storey__{Name}__{Element}` GLBs. Proposed interior doors in a second ground-floor container are therefore exported into `Storey__GroundFloor__ProposedDoors` rather than being silently dropped.
- **Transform diagnostics**: `Na__ExportCore__ResolveMergedStoreyTransform` warns if duplicate containers for the same storey do not share a matching transform. The first transform is used for the merged export, matching the expected same-origin storey-container workflow.
- **Dialog preview parity**: `Na__TrueVision__GlbBuilder__UserInterface__.rb` now mirrors the merged storey-container data shape, so the export dialog reports storey keys and total containers accurately.
- **Interior door closed-state export guard**: `Na__TrueVision__GlbBuilder__SpecialObject__DoorObjectHandling__.rb` treats `Na__Door__Closed` MOD groups as runtime geometry before global exclusion checks, preserving closed interior door panels and handles while `Na__Door__Open` remains excluded.

**Files Modified:**
- `Na__TrueVision__GlbBuilder__CoreExport__.rb` (duplicate storey container arrays, merged child grouping, transform warnings)
- `Na__TrueVision__GlbBuilder__UserInterface__.rb` (dialog preview updated for merged storey containers)
- `Na__TrueVision__GlbBuilder__SpecialObject__DoorObjectHandling__.rb` (closed runtime MOD export guard)
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.2.0 - 21-May-2026
#### Site Boundaries Tag — New Export Category + TagsManager DataLib Integration

**New Export Category: `08__Site__Boundaries`**
- Added `08__Site__Boundaries` tag to `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Tags__.json` as a new entry under `07__EnvironmentTags__`.
- `Glb__ExportRangeNumbers: [8]`, `Glb__ExportFileNameStem: "TrueVision__SiteBoundaries"`, `Storey__ElementExportName: "SiteBoundaries"`.
- Exports site boundary elements (fences, walls, party walls, boundary markers) as their own pair of `TrueVision__SiteBoundaries__MeshModel__.glb` / `TrueVision__SiteBoundaries__LineworkModel__.glb` files, enabling on/off toggling in the viewer independently of the landscape layer.

**Range Conflict Fix**
- `07__Landscape` previously claimed `Glb__ExportRangeNumbers: [7, 8, 9]`. Range 8 has been reassigned exclusively to `08__Site__Boundaries` — `07__Landscape` now uses `[7, 9]`.
- Description of `07__Landscape` updated to remove stale reference to "site boundaries".
- Hardcoded fallback `TAG_RANGES` in `Na__TrueVision__GlbBuilder__Main__.rb` updated to match: `TrueVision__LandscapeEnvironment => [7, 9]`, `TrueVision__SiteBoundaries => [8]` added.
- `STOREY_ELEMENT_TAG_MAP` fallback constant updated: `8 => "SiteBoundaries"` (was `"LandscapeEnvironment"`).

**TagsManager — DataLib SSOT Integration**
- `Na__TrueVision__GlbBuilder__TagsManager__.rb` rewritten to load tag names from the local DataLib SSOT file first (`Na__DataLib__CoreIndex__Tags__.json`) rather than from the separate `Na__TrueVision__GlbBuilder__TagsIndex__.json`.
- New `Na__TagsManager__LoadLocalDataLibFile` reads the plugins-folder copy directly so tag-creation reflects local edits immediately, without waiting for GitHub fetch or cache expiry.
- New `Na__TagsManager__BuildTagsFromDataLib` filters entries from the full Tags JSON down to the curated create-eligible subset (prefix ranges 01, 07-09, 10-29, 90-93); excludes `Glb__FullyExcluded: true` non-storey tags.
- Falls back to DataLib cache / GitHub fetch, then to local `TagsIndex__.json` if all else fails.
- `Na__TrueVision__GlbBuilder__TagsIndex__.json` updated with `08__Site__Boundaries` entry as a fallback record.
- `require_relative` for `Na__DataLib__CacheData__` added to TagsManager.

**Files Modified:**
- `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Tags__.json`
- `Na__TrueVision__GlbBuilder__Main__.rb` (TAG_RANGES, STOREY_ELEMENT_TAG_MAP fallbacks)
- `Na__TrueVision__GlbBuilder__TagsManager__.rb` (DataLib SSOT integration, new helper functions)
- `Na__TrueVision__GlbBuilder__TagsIndex__.json` (added 08__Site__Boundaries fallback entry)
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.1.2 - 17-May-2026
#### Read-Only Audit: Door Helper Marker Preservation Confirmed (No Code Change)

- **Audit context**: Phase 0.5 of the Element Assembly Studio Pro multi-folding & sliding door build-out (plan `multi-folding_&_sliding_doors_5c7ccf30`) needed to confirm that helper-layer marker groups (`ROT001__RotationPoint__DoorHingeCentre` today, planned `MVE###__MovementPoint__SlidingPanelTrack` and additional `ROT###` markers in upcoming phases) survive GLB export as named glTF nodes despite their visible edges living on the export-excluded `02__DoorHelpers__RotationPivots` tag.
- **Finding**: The existing GLB Builder door handler **already preserves these named marker nodes correctly** under the established Group-on-Layer0 / Edges-on-helper-tag pattern. **No code change required.**
- **Mechanism (read-only verification)**:
  - `Na__Helpers__EntityExcluded?(entity)` (`Na__TrueVision__GlbBuilder__CoreExport__.rb` lines 138-141) checks only `entity.layer.name` against `@excluded_layers`.
  - For a `Sketchup::Group`, `entity.layer.name` is the group instance's tag — NOT the layer of any edges nested inside it.
  - In `Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb` line 152-153, the rotation marker is created via `entities.add_group` and named, but no `.layer = ...` is ever assigned to the group itself, so it inherits `Layer0`.
  - In `Na__AssemblyStudio__InteriorDoorSystem__RotationPivotBuilder__.rb` line 326-336 (`na_apply_helper_tag`), only the individual EDGES inside the group are tagged on `:door_helpers` (which resolves to `02__DoorHelpers__RotationPivots`).
  - The door-handler child loop in `Na__TrueVision__GlbBuilder__SpecialObject__DoorObjectHandling__.rb` lines 247-251 applies three filters: `Na__Helpers__EntityExcluded?`, `child_entity.hidden?`, and `child_entity.layer.visible?`. All three pass for a group on `Layer0`, so the group is created as a glTF named node with its name and matrix preserved.
  - The recursive child traversal (`Na__GlbEngine__TraverseEntities` for mesh, `Na__LineworkEngine__TraverseEdges` for linework) DOES filter the helper edges (their layer is in `@excluded_layers`), so no helper geometry leaks into the GLB.
  - **Net result**: a named glTF pivot node with its origin/transform preserved but no mesh data inside, which is exactly what TrueVision3D's `Na__DoorAnim__` consumer reads via `rotObject.position`.
- **Implication for upcoming MVE markers (Phase 3a/3b)**: the new `MVE###__MovementPoint__SlidingPanelTrack` markers (and any additional `ROT###` markers per panel) will work without further GLB exporter changes provided the SketchUp builders follow the same pattern: create the marker via `entities.add_group` (do NOT assign a tag to the group), and tag only the visible inner edges on `:door_helpers`.
- **No files modified**. This is a read-only audit recorded for traceability.
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.1.1 - 19-Mar-2026
#### Mirrored Component Instancing Robustness Fix

- **Mirrored node transform correction**: `Na__Instancing__EmitInstanceNodes` now applies mirrored compensation (`mirror_undo`) when emitting nodes for mirrored shared meshes. This aligns node transform math with mirrored shared-mesh extraction and prevents mirrored components appearing visually flipped in ValeVision.
- **Robust mirrored classification**: Added `Na__Instancing__TransformIsMirrored?` with determinant epsilon tolerance so tiny floating-point drift around zero does not misclassify handedness.
- **Safe mirrored instancing partitioning**: Mirrored instances are now partitioned by a 3x3 linear transform signature (`Na__Instancing__BuildLinearTransformSignature` + `Na__Instancing__PartitionMirroredInstancesBySignature`). Only equivalent mirrored transforms share a mirrored mesh.
- **Automatic fallback to unique export for unsafe mirrors**: Mirrored signature groups with fewer than 2 equivalent instances are intentionally left on the normal flat traversal path (not claimed by instancing), ensuring correctness for mixed mirror-axis cases.
- **Linework and mesh parity preserved**: The same instanced grouping output is consumed by both `Na__Instancing__ProcessAllInstanced` and `Na__Instancing__ProcessAllInstancedLinework`, keeping coordinates and linework alignment consistent with mesh placement.
- **Diagnostics added**: Export log now reports mirrored fallback-to-unique counts for easier verification in production models.

**Files Modified:**
- `Na__TrueVision__GlbBuilder__EngineCore__ComponentInstancing__.rb` (mirrored transform check helper, mirrored signature partitioning, mirrored fallback-to-unique behavior, mirrored node matrix correction)
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.1.0 - 15-Mar-2026
#### Centralised DataLib Migration — Tags, Materials & Export Config

- **Tags JSON drives all export configuration**: `TAG_RANGES`, `STOREY_TAG_MAP`, `STOREY_ELEMENT_TAG_MAP`, and `STOREY_TAG_RANGE` are no longer hardcoded Ruby constants. All four are now built dynamically at startup from the centralised `Na__DataLib__CoreIndex__Tags__.json` via the DataLib three-stage pipeline (URL -> 30-minute temp cache -> local fallback). Hardcoded constants retained as fallbacks only if DataLib load fails.
- **Tags JSON v2.0.0 field naming**: All tag entry fields renamed with domain prefixes for clarity: `Tag__SketchUpName`, `Tag__Description`, `Glb__ExportRangeNumbers`, `Glb__FullyExcluded`, `Glb__ExportFileNameStem`, `Storey__IsContainer`, `Storey__ContainerExportName`, `Storey__ElementExportName`, `Layout__EdgeColourID`, `Layout__UsageNote`.
- **New `Glb__ExportFileNameStem` field**: Each tag entry now carries the GLB filename stem (e.g. `TrueVision__MainBuildingModel__ExistingWalls`) that was previously only in the hardcoded `TAG_RANGES` hash. The Ruby loader walks all entries and builds the equivalent hash at runtime.
- **Storey detection from data**: `Storey__IsContainer` and `Storey__ContainerExportName` fields on tags 90-93 replace the hardcoded `STOREY_TAG_MAP`. `Storey__ElementExportName` on building element tags replaces `STOREY_ELEMENT_TAG_MAP`.
- **ExportExclusions restructured**: `AlwaysExcludedTagNames` split into `FullyExcludedTagNames` (02__ linework tags — completely invisible in GLB) and `TreatAsUntaggedTagNames` (03__ Layout linework thickness tags — exported as Layer0, visible in 3D viewer but not segmented). `PatternExclusionRegex` also loaded from DataLib.
- **Treat-as-untagged layer handling**: New `@treat_as_untagged_layers` array in CoreExport. `Na__Helpers__LayerTreatedAsUntagged?` helper added. GeometryHandling `TraverseEntities` now treats entities on `03__LineworkStyle__` tags as Layer0 during traversal, so they inherit their parent's export group. Edge vertex colours (MTE greyscale) are preserved for downstream depth cueing.
- **Materials library migrated to DataLib**: `MaterialLookupSystem` now loads materials via `Na__DataLib__CacheData.Na__Cache__LoadData(:materials)` instead of its own bespoke `Net::HTTP` fetch from the old GitHub Pages URL. Root key updated from `Na__AppConfig__MaterialsLibrary` to `Na__DataLib__CoreIndex__Materials`. Session index cache retained; DataLib handles the fetch/cache/fallback.
- **Startup preload and status reporting**: Loader preloads `:tags` and `:materials` at SketchUp launch. `Na__DataLib__CacheData.Na__Cache__PrintStartupReport` prints a formatted status box to the Ruby Console showing the source of each data file (URL, cache, local fallback, or failed).
- **Force reload**: New `Na__ExportConfig__ForceReload` method resets `@na_datalib_loaded` flag and re-runs the loader. Callable from the Ruby Console after pushing new JSON to GitHub without restarting SketchUp.
- **Empty data fallback safety**: If DataLib returns data with old field names (0 tag ranges built), the loader sets runtime variables to `nil` so hardcoded constant fallbacks kick in correctly. Prevents empty-array truthy values from bypassing fallback logic.

**Files Modified:**
- `Na__TrueVision__GlbBuilder__Main__.rb` (require_relative DataLib, `@na_datalib_*` variables for tag ranges/storey maps, `Na__ExportConfig__LoadFromDataLib` extended with `BuildHashesFromTagEntries`, `Na__ExportConfig__ForceReload`, four new accessor methods for TagRanges/StoreyTagMap/StoreyElementTagMap/StoreyTagRange, `TREAT_AS_UNTAGGED_DEFAULTS` constant)
- `Na__TrueVision__GlbBuilder__CoreExport__.rb` (all `TAG_RANGES`/`STOREY_TAG_RANGE`/`STOREY_TAG_MAP`/`STOREY_ELEMENT_TAG_MAP` references replaced with DataLib accessor calls, `IdentifyExcludedLayers` uses DataLib exclusions, `@treat_as_untagged_layers` array, `Na__Helpers__LayerTreatedAsUntagged?` helper, `OrganizeEntitiesByTags` uses DataLib skip ranges)
- `Na__TrueVision__GlbBuilder__EngineCore__GeometryHandling__.rb` (layer resolution in `TraverseEntities` checks `Na__Helpers__LayerTreatedAsUntagged?` for faces, edges, and groups/components)
- `Na__TrueVision__GlbBuilder__EngineCore__MaterialLookupSystem__.rb` (removed `net/http`/`uri` requires, replaced `MATERIALS_LIBRARY_URL` with `MATERIALS_ROOT_KEY`, `FetchLibrary` uses `Na__DataLib__CacheData`, `BuildIndex` reads from new root key)
- `Na__TrueVision__GlbBuilderUtility__Loader__.rb` (startup preload of `:tags` and `:materials`, status report)
- `Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreIndex__Tags__.json` (v2.0.0: renamed all fields with `Tag__`/`Glb__`/`Storey__`/`Layout__` prefixes, added `Glb__ExportFileNameStem`, `Storey__IsContainer`, `Storey__ContainerExportName`, `Storey__ElementExportName`, restructured `ExportExclusions` with `FullyExcludedTagNames` + `TreatAsUntaggedTagNames`)
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 2.0.0 - 12-Mar-2026
#### Material & Texture Export Overhaul

- **Texture embedding in GLB binary**: New `Na__TrueVision__GlbBuilder__EngineCore__TextureHandling__.rb` module extracts colorized textures from SketchUp materials via `texture.write(path, true)`, packs PNG binary data into the GLB buffer, and creates the full glTF chain (image -> sampler -> texture -> baseColorTexture). Textures are cached per-material to avoid re-processing duplicates.
- **Face-only material resolution**: `Na__GlbEngine__ResolveEffectiveFaceMaterial` now returns only `face.material || face.back_material`. The `inherited_material` parameter has been removed from `TraverseEntities`, `AddFaceToBucket`, and `ResolveEffectiveFaceMaterial`. Group/component container materials are no longer inherited by child faces — unpainted faces resolve to the default whitecard material.
- **MAT000E__ "Material Exempt" prefix**: New `EXEMPT_MATERIAL_REGEX = /^MAT000E__/` in MaterialLookupSystem. In `:indexed_only` mode, materials matching the exempt prefix are included in the export alongside standard indexed materials (MAT###__). Exempt materials retain their SketchUp color and texture but do not receive PBR enrichment from the library.
- **bin_buffer propagation**: `Na__MaterialEngine__EnsureMaterialRegistered` and `Na__MaterialEngine__ResolveMaterialIndexForGroup` now accept an optional `bin_buffer` parameter for texture embedding. All callers in GeometryHandling, ComponentInstancing, and DoorObjectHandling updated to pass `bin_buffer` through.
- **Texture optimization checkbox re-enabled**: UI checkbox for "Optimize Large Textures" is now functional. When checked, textures exceeding `MAX_TEXTURE_SIZE` (1024px) are downscaled via ImageRep.
- **Export Materials checkbox defaults to checked**: UI now defaults to exporting materials with the indexed-only sub-option visible immediately.
- **Component instancing simplified**: `Na__Instancing__RecursiveScan` no longer tracks `inherited_material`. All ComponentInstances are eligible for shared-mesh instancing regardless of container material, since face-only resolution makes container materials irrelevant.
- **Texture cache lifecycle**: Texture cache folder is created at export start and cleaned up after export completes. TextureEngine state is reset at the beginning of each `PrepareMaterialsForExport` call.

**Files Created:**
- `Na__TrueVision__GlbBuilder__EngineCore__TextureHandling__.rb`

**Files Modified:**
- `Na__TrueVision__GlbBuilder__EngineCore__MaterialHandling__.rb` (texture integration, exempt prefix, bin_buffer param)
- `Na__TrueVision__GlbBuilder__EngineCore__MaterialLookupSystem__.rb` (EXEMPT_MATERIAL_REGEX, IsExemptMaterial?)
- `Na__TrueVision__GlbBuilder__EngineCore__GeometryHandling__.rb` (face-only materials, bin_buffer passthrough)
- `Na__TrueVision__GlbBuilder__EngineCore__ComponentInstancing__.rb` (removed inherited_material, bin_buffer passthrough)
- `Na__TrueVision__GlbBuilder__SpecialObject__DoorObjectHandling__.rb` (removed inherited_material, bin_buffer passthrough)
- `Na__TrueVision__GlbBuilder__UserInterface__.rb` (UI defaults, texture checkbox, downscaleTextures param)
- `Na__TrueVision__GlbBuilder__Main__.rb` (require_relative TextureHandling)
- `Na__TrueVision__GlbBuilder__CoreExport__.rb` (texture cache lifecycle re-enabled)
# ---------------------------------------------------------

# ---------------------------------------------------------
### TrueVision3D App - Door Animation v1.9.4 - 06-Mar-2026
- **Negative rotation degree support**: MOD object names now accept a leading `-` on the degree value (e.g. `MOD001__ROT__-90-Deg__DoorPanel`). This reverses the swing direction, allowing left-hand and right-hand doors to be modelled correctly without mirroring the hinge geometry.
- **No plugin changes required**: The GLB Builder already exports MOD node names verbatim; a name such as `MOD001__ROT__-90-Deg__DoorPanel` is written into the GLB unchanged and is valid in SketchUp.
- **App changes** (`3dObjectIInteraction__Animation__ClickToOpenDoors__.js`):
  - Regex updated: `/(\d+)-Deg/i` → `/(-?\d+)-Deg/i` to capture the optional minus sign.
  - Validation guard updated: `degrees > 0` → `degrees !== 0` to permit negative values while still rejecting zero.
  - Downstream animation logic (`ApplyPivotRotation`) was already sign-agnostic — a negative `angleRad` passed to `THREE.Quaternion.setFromAxisAngle` naturally rotates in the opposite direction with no further changes needed.
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.9.3 - 05-Mar-2026
- **Inherited material propagation for mesh export**: `Na__GlbEngine__TraverseEntities` and `Na__GlbEngine__AddFaceToBucket` now carry an optional inherited material so explicit face paint still wins, but unpainted faces can inherit the nearest painted parent group/component material.
- **Effective face material rule**: Added `Na__GlbEngine__ResolveEffectiveFaceMaterial(face, inherited_material)` with the resolution order `face.material || face.back_material || inherited_material`. This preserves indexed materials such as `MAT101__Glass__ClearDefault` even when geometry is nested inside painted containers.
- **Door material parity with all other mesh exports**: Door child/direct mesh extraction now passes inherited material through the same geometry traversal path, and door mesh build no longer uses a door-specific material registration branch. Door meshes now resolve material indices through the same shared `Na__MaterialEngine__ResolveMaterialIndexForGroup(..., gltf)` path as flat and instanced mesh exports.
- **Instancing correctness over deduplication for painted containers**: `Na__Instancing__RecursiveScan` now tracks inherited material during scan. Component instances carrying inherited material are left on the normal flattening path instead of being claimed by shared-mesh instancing, preventing per-instance container materials from being lost in the exported GLB.
- **Unified indexed material application path**: Flat geometry, doors, and instanced meshes now all flow through the shared MaterialEngine entry point. If an indexed material exists in the library, the same lookup/enrichment rules apply regardless of object type; door/object-specific modules remain responsible only for hierarchy, transforms, and interaction metadata.
- **Result**: Indexed materials such as `MAT101__Glass__ClearDefault` now preserve their exact material identity more reliably across nesting, door assemblies, and repeated component workflows, while keeping one consistent library-driven PBR material pipeline for all mesh models.
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.9.2 - 05-Mar-2026
- **Recursive ignore for technical 02 linework tags**: Added a global always-excluded tag list for `02__Linetype__DoorSwings` and `02__ClearanceLines`.
- **Nesting-safe exclusion behavior**: The two tags are now injected into `@excluded_layers` during exclusion scan, so existing recursive checks in mesh, linework, instancing, storey, and door handling paths automatically skip them at any depth.
- **Documentation alignment**: README now explicitly states this nesting exception to avoid ambiguity with top-level tag range segmentation.
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.9.1 - 28-Feb-2026
- **Linework alignment fix for instanced components**: `BuildSharedLinework` now mirrors `BuildSharedMesh` exactly — uses the same `local_root` transform calculation (including mirrored partition handling via `MirroredLocalTransform`) instead of hardcoding `Z_UP_TO_Y_UP_MATRIX`. This ensures instanced component linework and mesh GLBs are extracted in identical coordinate space, fixing a spatial offset where linework was shifted relative to mesh geometry.
- **Signature change**: `Na__Instancing__BuildSharedLinework` now accepts `is_mirrored` parameter (matching `BuildSharedMesh`).
- **Linework deduplication key updated**: `ProcessAllInstancedLinework` now caches by `[definition, is_mirrored]` pair instead of `definition` alone, matching the mesh orchestrator's per-partition approach.
- **Root cause**: `BuildSharedMesh` computed `local_root = is_mirrored ? MirroredLocalTransform() : Z_UP_TO_Y_UP_MATRIX` while `BuildSharedLinework` always used `Z_UP_TO_Y_UP_MATRIX`. The mismatch meant linework geometry was extracted in a different coordinate space than the mesh geometry for the same instanced definition, causing the per-instance node transform to place linework at an offset position.
# ---------------------------------------------------------

# ---------------------------------------------------------
## GLB Builder Utility v1.9.0  -  28-Feb-2026
### Component Instancing — 449 MB → 1 MB GLB Export Optimisation

**This entry documents an upstream SketchUp plugin change that directly benefits TrueVision3D load times and runtime performance. No TrueVision app code changes were required.**

**Result: >99% reduction in exported GLB file size on production architectural model.**

The GLB Builder Utility plugin (`Na__TrueVision__GlbBuilder__EngineCore__ComponentInstancing__.rb`) was extended with a full Component Instancing system. SketchUp "Components" (as distinct from "Groups") are shared-definition objects — editing one updates all. The exporter now respects this: instead of flattening every component instance into duplicated vertex data, each unique `ComponentDefinition` is written to the GLB binary buffer exactly once, and multiple glTF nodes reference it with per-instance transform matrices.

**Why TrueVision benefits automatically (zero code changes):**
- Three.js `GLTFLoader` automatically shares a single `BufferGeometry` instance in GPU memory when multiple nodes reference the same mesh index (confirmed Three.js issue #29768). No `InstancedMesh` required for the GPU memory savings.
- Material traversal in `Na__ModelLoader__MultiModel.js` operates per-node (`node.material.name`), not per-geometry, so all existing material cloning, PBR swap, and shadow setup work identically for instanced nodes.
- Walk mode collision, door animation (ADR entities excluded from instancing), storey visibility toggles — all operate by scene traversal and are unaffected by the new node structure.

**Future opportunity:** Converting shared-mesh node groups into `THREE.InstancedMesh` on load would reduce these to a single draw call per definition, delivering a further GPU render performance improvement on top of the memory savings already achieved.

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.8.0 - 28-Feb-2026
#### Component Instancing — Shared Mesh GLB Export

**Production Result: ~449 MB → ~1 MB (>99% file size reduction)**

The single most impactful optimisation added to the export pipeline. Before this change, every placed SketchUp Component was individually flattened by `TraverseEntities` — 100 identical chairs produced 100 full copies of chair vertex data in the binary buffer. After this change, chair geometry is written once; 100 glTF nodes reference that one mesh with individual world-space transforms. Three.js `GLTFLoader` automatically shares a single `BufferGeometry` in GPU memory across all nodes (confirmed Three.js issue #29768).

**New Module:** `Na__TrueVision__GlbBuilder__EngineCore__ComponentInstancing__.rb`
- `Na__Instancing__ScanForInstancedDefinitions` — public entry point; runs the recursive scan then builds `instanced_groups` and a `skip_set` of object_ids
- `Na__Instancing__RecursiveScan` — DFS walk into the full entity tree (including inside Groups at any depth); collects `ComponentInstance` entities grouped by `ComponentDefinition` object identity
- `Na__Instancing__BuildSharedMesh` — extracts definition geometry once in local Y-up space; uses existing `TraverseEntities` engine (no skip_set — full definition contents needed)
- `Na__Instancing__MirroredLocalTransform` — prepends a -1 X scale so `AddFaceToBucket` reverses winding/normals for mirrored instances
- `Na__Instancing__PackBucketsToMesh` — packs local geometry buckets into a single glTF mesh entry (no node; nodes are per-instance)
- `Na__Instancing__BuildSharedLinework` — parallel function for edge-only GLBs; extracts visible edges from definition in local Y-up space
- `Na__Instancing__EmitInstanceNodes` — creates one glTF node per instance referencing the shared mesh index with a conjugated world-space matrix (same pattern as `DoorHandler`)
- `Na__Instancing__RegisterInstancedMaterials` — ensures instanced component materials are present in `@material_map` / `gltf["materials"]` before geometry packing
- `Na__Instancing__ProcessAllInstanced` — mesh orchestrator; calls BuildSharedMesh + EmitInstanceNodes per instanced group
- `Na__Instancing__ProcessAllInstancedLinework` — linework orchestrator; deduplicates by definition so normal+mirrored partitions share one linework mesh

**Key design decisions:**
- Groups are recursed into but never instanced; only `Sketchup::ComponentInstance` entities are candidates
- ADR door assemblies excluded from instancing; they continue through `DoorHandler` for animation hierarchy
- Minimum threshold: 2+ instances in the same mirror partition to qualify (single-use components fall through unchanged)
- Mirrored instances (negative determinant transform from SketchUp "Flip Along") are partitioned into a separate shared mesh with reversed winding and negated normals, avoiding the cross-renderer winding bug with shared meshes under negative-scale transforms
- `skip_set` mechanism: instanced entity `object_id`s are passed into `TraverseEntities`/`TraverseEdges` so they are skipped during flat traversal — no geometry duplication, no structural changes to the traversal engines
- Materials on instanced definitions registered on-the-fly before geometry packing if not already in `@material_map`
- Linework early-exit guard updated to account for `instanced_groups` so linework-only-component scenes still produce a file

**Files Modified:**
- `Na__TrueVision__GlbBuilder__EngineCore__GeometryHandling__.rb`: `Na__GlbEngine__TraverseEntities` gains optional `instanced_skip_set` 6th parameter; skips instanced entities and propagates the set through recursive calls
- `Na__TrueVision__GlbBuilder__EngineCore__LineworkModelHandling__.rb`: `Na__LineworkEngine__TraverseEdges` gains optional `instanced_skip_set` 7th parameter with same propagation; `ExportLineworkToGlb` early-exit guard updated; `ProcessAllInstancedLinework` called after glTF build
- `Na__TrueVision__GlbBuilder__EngineCore__.rb`: `ExportEntitiesToGlb` Phase 1b now runs `ScanForInstancedDefinitions` (recursive); receives `skip_set` not `remaining_entities`; top-level loop iterates all entities with skip_set guard; passes skip_set into `TraverseEntities`; calls `ProcessAllInstanced` as Phase 3a
- `Na__TrueVision__GlbBuilder__Main__.rb`: added `require_relative` for new instancing module between GeometryHandling and MaterialHandling requires

**Downstream TrueVision App — zero changes required:**
- `GLTFLoader` shares `BufferGeometry` automatically; materials are cloned per-node not per-geometry
- Material swap by `node.material.name` works independently per instance
- Shadow settings, walk mode collision, door animation, storey visibility toggles — all unaffected
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.7.0 - 23-Feb-2026
- **Material Lookup System** (new module `Na__TrueVision__GlbBuilder__EngineCore__MaterialLookupSystem__.rb`): fetches `Na__AppConfig__MaterialsLibrary.json` from GitHub Pages over HTTPS; builds a flat `{ SketchUpName => config_hash }` index for O(1) material lookups; caches both raw data and index in module state for the session.
- **Indexed material detection**: `Na__MaterialLookup__IsIndexedMaterial?(name)` — regex `/^MAT\d{3}__/` check with no dependency on the library being loaded.
- **Library index queries**: `Na__MaterialLookup__InLibrary?(name)` and `Na__MaterialLookup__GetConfig(name)` for O(1) exact-key lookups against the built index.
- **glTF material enrichment**: `Na__MaterialLookup__EnrichGltfMaterial(gltf_material, config)` patches a glTF material hash in-place using `config.key?()` guards so sparse library entries (materials with only a subset of keys defined) are handled safely. Sets `metallicFactor`, `roughnessFactor`, `baseColorFactor` (with alpha from `Opacity`), `alphaMode: "BLEND"` when opacity < 1, `doubleSided` from `IsDoubleSided`, and `emissiveFactor`.
- **IsDoubleSided support**: when a library entry carries `"IsDoubleSided": true`, the enrichment sets `"doubleSided": true` on the glTF material so the exported GLB itself carries the double-sided flag — glass and mirror faces render correctly from both sides in any glTF viewer without requiring WebApp-side overrides.
- **Three material export modes**: `Na__MaterialEngine__SetExportMode(mode)` in `MaterialHandling__.rb` accepts `:no_materials`, `:all_materials`, or `:indexed_only`.
  - `:no_materials` — only the default whitecard material (index 0) is emitted; all mesh primitives reference it. Produces a sanitised whitecard GLB identical to previous behavior.
  - `:all_materials` — all unique SketchUp materials exported with their face colours; indexed materials additionally enriched with PBR values from the library.
  - `:indexed_only` — only materials matching `/^MAT\d{3}__/` and present in the library index are exported; non-indexed materials fall back to index 0 (whitecard). Avoids bloating the GLB with unnamed or custom materials.
- **UI — Export Materials toggle** (Toggle 1): unchecked by default; when unchecked, export mode is `:no_materials`. No library fetch is performed.
- **UI — Export Standard Indexed Materials Only toggle** (Toggle 2): greyed out (`opacity: 0.4`, `pointer-events: none`) when Toggle 1 is unchecked; re-enabled when Toggle 1 is checked; checked by default. Resolves to `:indexed_only` when checked, `:all_materials` when unchecked.
- **Three possible export combinations**: (1) Toggle 1 OFF → whitecard only; (2) Toggle 1 ON + Toggle 2 ON → indexed PBR materials only; (3) Toggle 1 ON + Toggle 2 OFF → all SketchUp materials exported.
- **Callback parameter**: export JS callback passes `materialExportMode` string in JSON params; Ruby callback converts to symbol and calls `Na__MaterialEngine__SetExportMode` before invoking export; parse errors fall back safely to `:no_materials`.
- **Module load order**: `Na__TrueVision__GlbBuilder__Main__.rb` now requires `MaterialLookupSystem` immediately after `MaterialHandling` so the enrichment API is available when material handling runs.
- **Sparse library authoring**: `MaterialsLibrary.json` v2.1.0 uses the `MAT001__Default` entry as the full key reference template; all other materials only define keys that differ from defaults. `EnrichGltfMaterial` `config.key?()` guards ensure missing keys are silently skipped.
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.6.1 - 15-Feb-2026
- **Staircase support in storey-based export**: Added tags 16 (ExistingStairs) and 26 (ProposedStairs) to STOREY_ELEMENT_TAG_MAP
- **TAG_RANGES expansion**: Split ExistingStairs (16) and ProposedStairs (26) as dedicated entries instead of being in "Other" ranges
- **ExistingOther range update**: Changed from (16..19) to (17..19) to exclude stairs
- **ProposedOther range update**: Changed from (26..29) to (27..29) to exclude stairs
- **Documentation update**: README now lists stairs (16__, 26__) as supported element tags within storey containers
- **Export filenames**: Staircases now export as "Storey__[StoreyName]__[Existing/Proposed]Stairs__[Mesh/Linework]Model__.glb"
- **Backward compatibility**: Non-storey models can still export stairs using flat 16__ or 26__ tags
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.6.0 - 15-Feb-2026
- **Storey-based export system**: New top-level container detection for multi-storey buildings with tags 90-93
- **Storey container detection**: `Na__ExportCore__DetectStoreyContainers` scans root entities for storey tags (90=GroundFloor, 91=FirstFloor, 92=SecondFloor, 93=ThirdFloor)
- **Per-storey per-element export**: `Na__ExportCore__OrganizeStoreyChildrenByTags` groups storey children by element tags (11-15 Existing, 21-25 Proposed)
- **Storey-prefixed GLB filenames**: Pattern `{prefix}Storey__{StoreyName}__{ElementName}{Suffix}.glb` (e.g., "Storey__GroundFloor__ProposedWalls__MeshModel__.glb")
- **Parent transform parameter**: `Na__GlbEngine__ExportEntitiesToGlb` and `Na__LineworkEngine__ExportLineworkToGlb` now accept optional `parent_transform` for world-space baking
- **World-space correctness**: Storey container transformation pre-multiplied into root transform: `Z_UP_TO_Y_UP * storey.transformation * child.transformation`
- **Element tag granularity**: Split tag 10 (Existing) into [10] + [11-15] + [16-19], and tag 20 (Proposed) into [20] + [21-25] + [26-29] for finer export control
- **TAG_RANGES expansion**: Added individual entries for Walls (11, 21), Floors (12, 22), Roofs (13, 23), Windows (14, 24), Doors (15, 25)
- **STOREY_TAG_MAP constant**: Maps storey tag numbers to storey names for filename generation
- **STOREY_ELEMENT_TAG_MAP constant**: Maps child element tags to element names within storey context
- **MAX_NESTING_DEPTH increase**: Raised from 3 to 4 to support storey container nesting level
- **Backward compatibility**: Non-storey models export identically; tag 10 and 20 single-value ranges preserve existing "MainBuildingModel__Existing" and "MainBuildingModel__Proposed" filenames
- **Dual export path**: PHASE 1 exports flat non-storey items, PHASE 2 exports storey-based element groups when storeys detected
- **UI export preview**: Dialog shows storey-grouped file list with storey headings and building icon when storey mode active
- **Storey mode badge**: Export dialog displays "Storey Mode Active" badge when storey containers detected
- **Non-storey preservation**: OrbitHelperCube, Landscape, Vegetation, SceneContextual continue to export with flat naming even when storeys exist
- **Door assembly compatibility**: ADR-prefixed door assemblies inside storey containers detected and exported correctly within storey-specific ProposedDoors GLBs
- **Downstream benefits**: Enables per-storey visibility toggling in 3D web viewer for dolls house view and interior exploration
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.5.0 - 14-Feb-2026
- **Door assembly hierarchy preservation**: New SpecialObject module for ADR-prefixed door assemblies
- **Dual export support**: Both mesh and linework models preserve door hierarchy (ADR > MOD/ROT/OuterShell structure)
- **Inline detection**: ADR entities detected during traversal and diverted from normal virtual flattening pipeline
- **Top-level and nested detection**: Supports doors at any depth in model hierarchy (root level or nested in building groups)
- **Transform conjugation**: Similarity transform `Z_UP * M_su * inv(Z_UP)` converts door local spaces to Y-up for Three.js animation
- **Y-up rotation axis**: Enables standard `(0, 1, 0)` vertical rotation in downstream door animation scripts
- **Naming convention support**: ADR (door assembly), MOD (modifier with `__ROT__` tag and `[N]-Deg` pattern), ROT (hinge pivot point)
- **Per-material mesh splitting**: Door child geometry extracted via existing TraverseEntities, creating separate meshes per material within hierarchy
- **Linework hierarchy**: LineworkEngine updated with door detection, preserves same ADR/MOD/ROT structure with LINES primitives
- **Zero overhead**: When `door_assemblies` parameter is `nil`, no detection occurs—identical performance to previous versions
- **Tag mapping update**: Tag 25 now maps to `NaModel__MainBuildingModel__ProposedDoors` for proper door GLB naming
- **Material registration**: On-the-fly material registration for door-specific materials via `@material_map` integration
- **Child visibility filtering**: Respects `hidden?` and `layer.visible?` flags for door children during export
- **Geometry reuse**: Leverages existing face/edge extraction, normal transforms, mirror correction, and vertex deduplication logic
- **API integration**: `Na__DoorHandler__ExportDoorAssemblies` and `Na__DoorHandler__ExportDoorLinework` called from EngineCore after bucket-based export
- **Documentation**: Comprehensive README for door animation system architecture and integration
- **Downstream compatibility**: Enables click-to-open door animation in ValeVision3D web viewer with synchronized mesh and linework movement
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.4.0 - 12-Feb-2026
- **Project name prefix extraction**: GLB exports now automatically prepend project identifier from SketchUp filename
- **Filename parsing**: Extracts first section before "__" delimiter (e.g., "Rowbotham__" from "Rowbotham__WhiteCardModel__0.3.0__.skp")
- **Automatic application**: Prefix applied to all exported GLB files (mesh and linework models)
- **Downstream compatibility**: Enables 3D viewer apps to identify project context from GLB filenames
- **Graceful fallback**: Unsaved files or files without prefix delimiter export normally without prefix
- **API method**: Uses `Sketchup::Model.path` and `File.basename()` for reliable filename extraction
- **UI preview**: Export dialog shows prefixed filenames before export
- **OrbitHelperCube tag**: Added "01__OrbitHelperCube" export tag for camera orbit pivot control in Web 3D Viewer App
- **Tag range update**: Tag 01 removed from SKIP_RANGES (now [0, 2, 3, 4, 5, 6]) to enable OrbitHelperCube export
- **Mesh-only export**: OrbitHelperCube exports mesh model only (no linework) since it's used as pivot point, not visual geometry
- **Camera pivot control**: OrbitHelperCube model provides centre pivot point for camera rotation in downstream 3D viewer
- **Conditional export logic**: Export loop checks for "01__OrbitHelperCube" and skips linework generation for this tag only
- **Example output**: "Rowbotham__01__OrbitHelperCube__MeshModel__.glb" (mesh only), "Rowbotham__NaModel__LandscapeEnvironment__MeshModel__.glb" + "...__LineworkModel__.glb" (both)
# ---------------------------------------------------------

# ---------------------------------------------------------
### GLB Builder Utility - Version 1.3.0 - 10-Feb-2026
- **Twin GLB output per tagged series**: Each tag range now exports two GLBs—a Mesh model and a Linework model—for downstream 3D web app flexibility
- **Mesh model** (`__MeshModel__.glb`): Face geometry only; suffix configurable via `MESH_MODEL_SUFFIX`
- **Linework model** (`__LineworkModel__.glb`): Edge geometry with visibility semantics; suffix via `LINEWORK_MODEL_SUFFIX`
- **LineworkModelHandling module**: New `Na__TrueVision__GlbBuilder__EngineCore__LineworkModelHandling__.rb` for edge-only export
- **Visibility filters**: Linework respects `hidden?`, `soft?`, `smooth?`, and `layer.visible?`; exports only visible hard edges
- **Edge color**: `COLOR_0` (VEC4) vertex attribute from `entity.material.color` (default black)
- **Same transforms**: Uses `Z_UP_TO_Y_UP_MATRIX` and virtual flattening traversal for alignment with mesh GLBs
- **MESH_MODEL_INCLUDE_EDGES constant**: Toggle in GeometryHandling (default `false`) to include edges in mesh GLBs; set to `true` if needed
- **CoreExport**: PerformExport now produces both mesh and linework files per series; success message reports mesh + linework counts
# ---------------------------------------------------------


# ---------------------------------------------------------
### GLB Builder Utility - Version 1.2.0 - 10-Feb-2026
- Complete rewrite of geometry export engine: "Virtual Flattening" architecture
- **Non-destructive export**: recursive DFS traversal with matrix accumulation replaces destructive explosion approach
- Model is never modified during export (no start_operation / abort_operation needed)
- **Mirror correction**: determinant check on accumulated 3x3 matrix detects mirrored geometry; winding order swap [A,B,C] to [A,C,B] restores CCW normals
- **Inverse-transpose normal matrix**: cofactor matrix used for correct normal transformation under non-uniform scale
- **Vertex deduplication**: Hash-based cache keyed on [pos+normal+uv] reduces file size and improves GPU efficiency
- **Binary buffer packing**: `Na__GltfHelpers__AddAccessor` implementation with proper bufferView/accessor creation, 4-byte alignment, min/max bounds
- **Layer0 inheritance**: entities on Layer0 inherit the parent container's layer context during traversal
- **Hard edge export**: non-soft, non-smooth edges exported as glTF LINES primitives (mode 1)
- **UV extraction**: UVQ perspective correction from face.mesh(7) with V-flip for glTF convention
- **Entity naming**: persistent_id-based sanitized names for web viewer debugging
- **Z-up to Y-up**: constant rotation matrix applied at traversal root (determinant +1, no false mirror detection)
- Fixes: "reference to deleted DrawingElement" crash on multi-file export
- Fixes: "Na__GltfHelpers__AddAccessor not implemented" error (BIN chunk was 0 bytes)
- Fixes: empty GLB files with no actual geometry data
# ---------------------------------------------------------


# ---------------------------------------------------------
### GLB Builder Utility - Version 1.1.0 - 10-Feb-2026
- Total rewrite of the GLB Builder Utility.
- Total refactoring of the codebase to improve readability and maintainability.
- Modularisation of the codebase to improve maintainability and separation of concerns.
- Aligned Intelligent SketchUp Tag export ranges with README-defined `##__` prefix system
- Added explicit export buckets for `MainBuildingModel__Existing` (`10__`-`19__`) and `MainBuildingModel__Proposed` (`20__`-`29__`)
- Added `Vegetation` export bucket (`50__`-`59__`) and kept `SceneContextual` at (`60__`-`70__`) to avoid overlap
- Updated parser to accept only strict two-digit prefix tags formatted as `##__...`
- Updated no-match console/help messaging to show full required tag map and naming examples
- Centralised unit conversion and configuration: added shared `INCHES_TO_METERS`, wired Core/Engine modules to use it, and updated UI/export messaging to derive ranges, filenames, and texture/exclusion descriptions from module constants
# ---------------------------------------------------------


# ---------------------------------------------------------
### GLB Builder Utility - Version 1.0.6 - 13-Jan-2025
- Added positioned texture support for SketchUp's texture positioning tool
- Dual-method UV extraction: standard for normal textures, enhanced for positioned
- Automatic detection of positioned textures (rotated, scaled, skewed, translated)
- Proper perspective correction using UVQ coordinates with Q-component handling
- Maintains backward compatibility with existing texture workflows
- Enhanced debugging output to distinguish between standard and positioned textures
# ---------------------------------------------------------


# ---------------------------------------------------------
### GLB Builder Utility - Version 1.0.5 - 13-Jan-2025
- Fixed corruption issue when running script multiple times in one session
- Added comprehensive state reset function to clear all module variables
- Eliminates texture index mismatches between exports
- Ensures clean state for each export without requiring SketchUp restart


# ---------------------------------------------------------
### GLB Builder Utility - Version 1.0.4 - 13-Jan-2025
- Complete rewrite using "apply transforms" explosion approach
- Eliminates complex transformation matrix calculations
- All nested hierarchies temporarily exploded for true global coordinates
- Faces grouped by material and layer for optimized mesh generation
- Single undo operation restores original model state
- Guarantees pixel-perfect coordinate accuracy in GLB output
- Simplified codebase with improved maintainability
# ---------------------------------------------------------

# ---------------------------------------------------------
### Version 1.0.3 - 12-Jan-2025
- Implemented smart leaf container detection for manifold validation
- Added intelligent parent/child container analysis to prevent false positives
- Only validates groups/components containing raw geometry (faces/edges)
- Skips validation on parent containers that only hold nested objects
- Added material handling documentation for downstream texture switching
- Enhanced validation feedback with clear container type identification
- Improved support for complex nested furniture and architectural models
# ---------------------------------------------------------

# ---------------------------------------------------------
### Version 1.0.2 - 12-Jul-2025
- Fixed coordinate system conversion (Z-up to Y-up)
- Fixed unit conversion (inches to meters)
- Fixed texture UV mapping and material colorization
- Added comprehensive progress tracking
# ---------------------------------------------------------

# ---------------------------------------------------------
### Version 1.0.1 - 12-Jul-2025

- Complete rewrite with proper GLB binary format
- Full material and texture support
- Correct GLTF 2.0 JSON structure

---

### Version 1.0.0 - 12-Jul-2025

- Initial implementation with core GLB export functionality
- Texture downscaling feature for optimized file sizes
- Layer filtering system for TrueVision exclusions
