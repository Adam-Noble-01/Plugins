# Na__ProfileTools__ProfilePathTracer - DEVLOG
# =======================================================================================
## Version History

# =======================================================================================

## Profile Path Tracer - v1.6.19 - 09-Dec-2026 - Model Right-Click: The Heading Opens Apply Profile, Reverse Profile

### Asked For
Adam: "the right click menu has a bug. 1. The Profile path tracer button does nothing, it should open the UI
with the profile selected in the apply profile tab. 2. Add a Reverse Profile button to flip the profile
(basically does what this button in the UI does) but flips the profile handing along the path as currently
its a huge pain to flip the profile in the model space."

### Summary
| Item | What it does now |
|---|---|
| **Profile Path Tracer** (the heading) | Was an empty block, so a click did nothing. Now binds the selected trace(s) and opens the dialog on **Apply Profile**, the trace's profile selected and its rotation, mirrors, insert point and offsets in the controls, ready for Regenerate Trace, Swap Profile or Edit Path. Nothing is armed. Works with the dialog open or closed |
| **Reverse Profile** (new, under Swap Profile) | Flips the profile to the other side of its path, in place, as one undo step "Reverse Profile". Takes a multi-selection like Swap ("Reverse Profile on 3 Traces"). Twice gives back the trace it started as |

### Decisions worth knowing
- **Reverse Profile is a mirror toggle, not the dialog's ReverseDirection.** The dialog's Reverse (TASK-02: roll
  180 deg, then scale the group -1 on Z) is baked into the assembly's own transformation at build time, so doing
  it to a standing trace would move it (the swap engine's "WHAT IS DELIBERATELY NOT SWAPPABLE"). A 180 deg roll
  plus a mirror through the path IS a mirror of the profile across the path's own vertical plane, so Reverse
  Profile toggles the world mirror about the profile's datum, which sits on the path: `flipYWorld` at rotation
  steps 0 and 2, `flipXWorld` at 1 and 3 (the frame puts local X across the path, and a quarter turn puts local Y
  there instead). The trace rebuilds in place with no transformation touched. On a level path the result is the
  dialog's Reverse exactly; on a sloped or 3D path it is still the true handing flip, where a Z mirror would turn
  the slope over. The stored ReverseDirection flag is left alone, so a bound trace's Reverse button stays as it was.
- **A trace with its Edit Path line still open is skipped** (the rebuild would sweep the line and finish the edit
  as a side effect). The message says to finish or discard it first; the others in a multi-selection still reverse.
- **A dialog bound to a reversed trace re-reads it** (`Na__ProfilePathTracer__ReceiveTracesChanged` then
  `na_profilepathtracer_refresh_bind`), or its next Regenerate Trace would put the old mirrors back. The model is
  the truth: placement edits not yet applied in the panel are replaced, and the status says so.
- An open trace is stepped out of BEFORE the operation starts (changing the active path inside one splits it).
  Nothing rebuilt: the operation is aborted, so no empty step is left on the undo stack.

### How it works
- `ContextMenuHandlers`: the heading item calls `Na__DialogManager.Na__Dialog__OpenBoundFromSelection`; new
  `AddReverseProfileItem` calls `Na__SwapEngine.Na__SwapEngine__ReverseHanding` and then
  `Na__Dialog__NotifyTracesChanged`.
- `DialogManager`: Swap and the heading share `Na__Dialog__DeliverSelectionBind(js_function, label)`; the
  pending bind for a closed dialog now remembers which receiver it is for. New callback
  `na_profilepathtracer_refresh_bind` (bound ids in, `BuildBindPayloadForIds` out).
- `SwapEngine`: `Na__SwapEngine__ReverseHanding`, `HandingToggleKey`, `ReverseOneTrace` (through `SwapOneTrace`
  with `wrap_in_operation: false`, its rebuild and roll back included), `BuildReverseResult`.
- `SwapController.js`: `Na__Swap__OnBindReceived` (adopt, not armed, select the profile, route to Apply
  Profile), `Na__Swap__OnTracesChanged`, `Na__Swap__OnBindRefreshed`.

### Verified Offline
- `su_ruby.py syntax` (Ruby 3.2.2) on the three Ruby files, `su_lint.py` 0 errors 0 warnings, `node --check` on
  the controller; every file keeps CRLF; `su_api.py check` on the operation and menu calls.
- An offline suite against the harness doubles, running the plugin's own MirrorProfile, path frame and
  TransformProfilePoints with the swap engine's toggle pick: an asymmetric L profile on a level path, a level
  diagonal and a 40 deg rake, legacy and WYSIWYG frames, Reverse on and off, all four rotation steps, with and
  without centre and world flips already set. The toggled trace is the exact mirror of the original across the
  path's vertical plane, and toggling twice is the original: 288 checks pass. With the pick forced to
  `flipYWorld` at every step, 72 fail (rotation steps 1 and 3), so the suite catches a wrong pick.
- **Not yet tested inside SketchUp.**

## Profile Path Tracer - v1.6.18 - 13-Nov-2026 - Gallery Right-Click Menu: Apply, Trace, Edit Information, Edit Geometry

### Asked For
Adam: "Add Right Click on the gallery, custom right click menu. Apply Profile To Selection (Opens Apply
profile tab but auto selects the option and fetches users currently selection etc) / Create Profile
Interactive (Opens the apply tab and starts the interactive profile trace tool) / --- / Edit Profile
Information (Opens Profile in the edit profile tab) / Edit Profile Geometry (Opens Profile Editor Draw 2D
View). AIM: Make it easier using the gallery to create, maintain, edit SPECIFIC profiles, its a intuitive
pathway for some people having a context menu from the gallery like this."

### Summary
Right-click any card in the Gallery (both Gallery and Index views) for a menu headed with the profile's
name. Each item opens a tab with THAT profile already chosen and the job started.

| Item | What it does |
|---|---|
| **Apply Profile To Selection** | Apply Profile, Library source, **Use current selection**, then Generate: Ruby reads the model selection and starts the Selection preview (Commit / Cancel). Nothing selected, or a bad run: the status bar says why, as Generate always has |
| **Create Profile Interactive** | Apply Profile, Library source, **Interactive path picking**, then Generate: the trace tool starts in the viewport. If an Interactive trace is already running it keeps its clicked waypoints and simply takes the new profile |
| **Edit Profile Information** | Edit Profile, showing this profile (names, short name, keywords, description, datum, file) |
| **Edit Profile Geometry** | Draw Profile, this profile open in the 2D editor (the usual "unsaved changes" guard first) |

A right-click does not select: the card gets a dashed outline while the menu is open, and the store
only changes when an item runs, so dismissing the menu changes nothing. Arrow keys, Home and End move
through the items, Enter runs one, Escape, Tab, a click elsewhere, a scroll, a resize or leaving the
dialog closes it. The menu flips to the cursor's other side near the right and bottom edges.

### Decisions worth knowing
- **While a swap is armed** (the Gallery is waiting for a replacement pick) there is no menu: every card
  then means "swap to this". The status bar says so; Cancel the swap and the menu is back.
- **A trace bound to Apply Profile** (after a swap) is unbound by the two Apply items before they start:
  they ask for a NEW trace, and a bound panel edits the placed one. The model is not touched. The items'
  tooltips say so when it applies.
- **Edit Profile Geometry unbinds the Draw editor** if it was bound to a trace: it edits the LIBRARY
  profile, and with Live on by default (v1.6.17) the bound trace would otherwise be rebuilt with it on the
  first change. The unbind waits for the unsaved-changes guard, so a cancelled open leaves the binding.
  The editor's own Open list keeps its binding exactly as before.
- **A Selection preview is always restarted** by Apply Profile To Selection, because the restart is what
  re-reads the model selection (it may have changed in the Outliner). Only a running Interactive trace is
  kept, because restarting it would lose its waypoints.
- **A trace mid-rebuild** greys the two Apply items with the reason in the tooltip.

### Also fixed
- **One Gallery click ran once per search keystroke.** `Na__Gallery__AttachCardEvents` added another
  click listener to the same grid on every search keystroke and every renamed card, so a click after
  typing "gut" selected (or, armed, swapped) the profile several times over. Listeners are now bound once
  per grid element (`data-na-card-events`); a full redraw makes a new grid and binds it once.

### How it works
- **New file** `30__System__GalleryMode/Na__ProfileTools__Gallery__UiSystem__ContextMenu__.js`
  (`window.Na__ProfileTools__Gallery__ContextMenu`: `Open`, `Close`, `IsOpen`, `Run`). It builds, places
  and closes the menu and owns no journey: each item calls the tab that does the work.
- **Apply Profile** exports `na_start_from_gallery(profileKey, pathMode)`: unbind if bound or armed,
  Library source, select the profile, route to the tab, set the path mode, press Generate (its own checks
  for offsets and the scene source still run).
- **Draw Profile**: `na_open_profile(profileKey, { unbind: true })`; `OpenLibraryProfile(key, shouldUnbind)`.
  `na_open_profile` also refuses cleanly if the editor failed to build, instead of throwing.
- **Edit Profile** needed nothing: it shows the store's selected profile.
- Gallery: the right-click is delegated from the grid; the menu closes on every full redraw and on
  unmount. Styles in the Gallery stylesheet (Card Right-Click Menu region); icons are 16 px inline line
  icons in `currentColor`.

### Verified Offline
- `node --check` on all five changed or new scripts; every file keeps CRLF.
- The real dialog page, served from the live modules folder with a `window.sketchup` stub answering like
  Ruby and a bootstrap built from the 38 library profiles, driven with real mouse clicks and keys in a
  browser: the menu at the cursor and flipped inside the window at the bottom-right corner; arrows,
  Escape, an outside click and a grid scroll; Apply Profile To Selection with nothing selected (refused,
  Apply tab on Selection with the right profile) and with a selection (preview started); Create Profile
  Interactive replacing a Selection preview; a second Create Profile Interactive while the trace runs (no
  restart, the new key pushed to the running tool); Edit Profile Information; Edit Profile Geometry, plain and
  with the editor bound (unbound), and the Draw tab's own Open list (binding kept); armed swap (no menu,
  status, no swap sent); bound trace (unbound, then a new build, no swap sent). No page errors.
- The listener fix: after typing in the search, one card click selects once; with the guard disabled
  the same click selected twice, so the check catches the old bug.

### What Offline Cannot Prove
- The menu inside SketchUp's own HtmlDialog (CEF): `contextmenu` suppression, focus and look.
- Real Ruby answers: the Selection preview and the Interactive tool starting from these items, and the
  tool swaps when one replaces another.

### Files
- NEW `02__Src__AppModules/30__System__GalleryMode/Na__ProfileTools__Gallery__UiSystem__ContextMenu__.js`
- `02__Src__AppModules/30__System__GalleryMode/Na__ProfileTools__Gallery__UiSystem__MainUiLogic__.js`
- `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__MainUiLogic__.js`
- `02__Src__AppModules/34__System__DrawProfileMode/Na__ProfileTools__DrawProfile__UiSystem__MainUiLogic__.js`
- `03__Style__AppStylesheets/Na__ProfileTools__UiFeature__Styles__Gallery__.css`
- `Na__ProfileTools__UiLayout__.html` (script tag and load-order note)

### Checklist for Adam
- [ ] Reload Plugin Files (Settings; it reopens the dialog), or close and reopen the dialog. No Ruby
      changed, so no restart is needed.
- [ ] Right-click a Gallery card: the menu opens at the cursor, headed with the profile's name, and the
      card has a dashed outline. Escape closes it and nothing is selected.
- [ ] Select a run of edges, right-click a card, **Apply Profile To Selection**: Apply Profile opens on
      that profile and Use current selection, and the preview shows on the edges. Commit builds it.
- [ ] With nothing selected, the same item: Apply Profile opens and the status bar says why it stopped.
- [ ] **Create Profile Interactive**: the trace tool starts with that profile; click the path out.
      Mid-trace, right-click another card and Create Profile Interactive again: the trace keeps its
      clicks and takes the new profile.
- [ ] **Edit Profile Information**: Edit Profile shows that profile.
- [ ] **Edit Profile Geometry**: Draw Profile opens that profile; with unsaved changes it asks first.
- [ ] Swap Profile with a trace selected, then right-click a card: no menu, and the status bar explains.
- [ ] Right-click a card near the bottom-right of the dialog: the whole menu stays on screen.

**Status: IMPLEMENTED - NOT YET VERIFIED IN SKETCHUP 2027**

## Profile Path Tracer - v1.6.17 - 11-Nov-2026 - The MCP Seam, Live by Default, Edge Colours Without the Dialog

### Summary
Agents now drive the tracer through the Na SketchUp MCP (1.0.24): three tools, `profile_tracer`
(read), `profile_tracer_edit` (traces in the model) and `profile_tracer_library` (the profile files),
backed by a new folder, `60__System__McpOperations`. Adam's rule (11-Nov-2026): every standard profile
(entablatures, wall cappings, cornices, covings, skirtings, window boards) is made with the tracer,
from the closest library profile, and a new profile goes into the library only when he asks.
**Draw Profile now binds a trace in Live mode by default.**

### What changes in use
| Before | Now |
|---|---|
| Binding a trace in Draw Profile left Live off | Live is on as soon as a trace is bound (From Model, Edit Profile, a restored draft). Nothing is pushed on binding; the first change you make rebuilds the trace. `defaults.drawProfileLiveDefault: false` in the config switches it back |
| A Reload Plugin Files dropped the edge colour registry back to "pending" until the dialog opened again; a sweep in between fell back to raw `Na__ProfileEdge__<hex>` materials | The registry survives a reload, and `Na__EdgeColours__EnsureLoaded` loads it from the local DataLib cache (no download, under 1 ms) before any sweep the dialog did not start |
| Every engine opened its own undo operation | Each takes `wrap_in_operation:` (default true, the dialog's behaviour). The MCP passes false and owns one step for the whole call, or a batch's |

### How it works
- **The seam** (`60__System__McpOperations`): `Main` (entry points, action lists replaced on every
  load, the refusal type `Na__McpOperationsError`), `Profiles` (library reads, profile sources,
  reshaping), `Traces` (reads, paths, every model edit), `Library` (the files). It reuses the
  plugin's own engines and writers throughout and opens no operation itself.
- **Engine keywords**, each defaulting to what the dialog does:
  - `Na__Geometry__BuildProfileAlongPath(target_entities:, parent_transformation:, wrap_in_operation:)`,
    returning the new group as `'group'`. A failed build inside a caller's operation erases its
    half-built group instead of aborting (`Na__Geometry__UndoFailedBuild`).
  - `Na__Geometry__ApplyReverseFlip(parent_group, points, base_transformation)`: the flip on top of a
    closed container's pin.
  - `Na__RegenEngine__RegenerateTrace(group, wrap_in_operation:)` and `ExecuteRebuild`; with false, an
    open trace is refused rather than stepped out of (changing the active path would split the
    caller's operation).
  - `Na__SwapEngine__SwapOneTrace(..., wrap_in_operation:, parent_group:)` and
    `RestorePreviousPlacement(..., wrap_in_operation:)`.
  - `Na__TraceBridge__ApplyLocalToOne(..., wrap_in_operation:, parent_group:)`, and
    `Na__TraceBridge__RevertLocalOne`, split out of Revert to Library so both revert the same way.
- **The Coordinate Rule.** A trace built into a CLOSED container is pinned with that container's
  reported-to-world, inverted, so its parent space is still world space as built, exactly what the
  dialog makes with that container open. Reverse puts the flip on top of the pin. Reading back,
  world = the trace's world transform x the stored point (where Edit Path draws its red line).
- **Reshaping a profile** (`profile_edit`): scale, size, stretch (points beyond a cut move by a
  distance: a capping made deeper or taller without distorting its mouldings), flip and datum
  (Edit Profile's own writers). Arcs a scale or stretch distorts lose their stored radius.

### Validation
- Offline: every changed file compiles; the MCP's BridgeCore suite loads this seam and checks its
  action lists, edge chaining, stretch and scale (136 of 136); `ValidateApiUsage` checks the four
  seam files against the SketchUp API index (no invented API).
- Live, Brown 60795 (pid 549572): a 14-step zero-trace trial of every edit action; every library
  action on a throwaway profile, removed after; then the real parapet capping, identical to Adam's
  REFERENCE CAPPING HERE trace (NPT0005) 10 m lower: same bounds, 0.8989339 m3, 159 faces, 369 edges,
  71 L20 + 298 L40.

### Checklist for Adam
- [ ] Reload Plugin Files (Settings), or restart SketchUp.
- [ ] Select a trace, Draw Profile > From Model: Live shows on; drag a point and the trace rebuilds.
- [ ] Reload Plugin Files, then without opening the dialog ask an agent for a trace: its edges carry
      the MTE edge materials, not `Na__ProfileEdge__...`.

## Profile Path Tracer - v1.6.16 - 13-Oct-2026 - The Path Is Data: No Helper Linework, No Helper Tag

### Summary
A trace no longer carries its path as red helper linework. There is no Helpers group, no
`02__ProfilePathTracer_Helpers` tag, and nothing to hide in scenes: a trace is its swept solid
and nothing else. **The path is stored on the trace itself (`PathRuns`), and only Edit Path draws
it, as a red line inside the trace, while it is being edited.** Edit it with any SketchUp tool and
click outside the trace: it rebuilds along the line, the line becomes the stored path, and the
line is erased. Left unchanged, the line is simply erased and nothing is rebuilt.

### What changes in use
| Before | Now |
|---|---|
| Every trace held a red short-dash Helpers line on its own tag, shown in every scene | Only the solid. No tag is created |
| Edit Path opened the Helpers group | Edit Path draws a red line from the stored path, opens it and selects every edge |
| Dynamic Regeneration on/off per trace; Enable All, Disable All, Detach All Observers; names ending ` [DynRegen]` | Gone. A trace always follows its path, so there is nothing to switch |
| Right-click: Open Path for Editing, Disable/Enable Dynamic Regeneration, Regenerate Now | Right-click: **Edit Path**, **Regenerate Now**. While a red line is open (or waiting after an undo): **Finish Path Edit**, **Discard Path Edit** |
| Settings: Dynamic Regeneration | Settings: **Path Editing** (Edit Path, **Remove Helper Linework**, and a count of traces still carrying the old linework) |

### How it works
- **The data.** `PathRuns` on `Na__ProfilePathTracer__Info`: every run the trace sweeps, in
  traversal order, in parent space (inches), a loop's closing edge implied. The build writes it,
  and so does every rebuild, inside the same operation as the geometry, so undo and redo keep the
  path and the solid together. `PathPoints` still follows the primary run for older readers.
  JSON keeps a Float to its last bit, so a path read back and written again is unchanged.
- **Drawing the line** (`Na__EditPathNavigator`). A trace the user is standing in is stepped out
  of first. One operation then makes `Na__ProfileTrace__EditPath` inside the trace, adds the
  stored points as edges, paints them red, and stamps a baseline fingerprint. The red is MTE201,
  made by value (229, 57, 53) when the edge colour library is not loaded. The group is untagged.
  `active_path=` then opens it, outside the operation, and SketchUp joins its own transparent
  steps to the one that drew the line.
- **Finishing it** (`Na__RegenSweep`). When the user leaves the trace (`onActivePathChanged`),
  the line's edges are fingerprinted in parent space and compared with the baseline:

  | The line | Result |
  |---|---|
  | unchanged | erased; no rebuild, and no undo step of its own (it joins the step that drew it) |
  | changed | `Na__RegenEngine__RegenerateTrace` sweeps it (several runs if it now holds several), stores it as `PathRuns` and erases it, in one undo step with the last edit |
  | erased | the empty group goes; the trace keeps its path |
  | will not sweep | the line stays, the status bar says why, Edit Path reopens it, Ctrl+Z steps back. The same failing line is not retried until it changes |
  | still being edited (in the line, or in the trace around it) | waits |

- **Undo.** A sweep whose window held an undo or a redo, or a model just opened, only looks. A
  change made then would wipe the redo stack. And an undo can bring back a line whose rebuild it
  has just taken away; finishing it at once would redo the edit just undone. The line waits, and
  the next change the user makes finishes it, joined to that change.
- **Any rebuild takes a waiting line along**: Regenerate Now, Finish Path Edit, a swap, Draw
  Profile's Update This Trace and Live all sweep the red line if there is one, and erase it.

### The Coordinate Rule
The stored path is in the trace's own space. The line is drawn with the trace **closed**: its new
group's entities are local and it starts at the identity, so the stored points go in exactly as
they are. It is read back the same way, only after the user has left the trace. There is no
`edit_transform`, no `inverse` and no conversion in or out. Opening and closing a path without an
edit gives back the same bytes, however many times it is done. (Measured: ten round trips in each
test context, byte-identical.)

### The Reverse flip is where it was
A reversed trace is mirrored about the top of its bounds. Those bounds used to include the
Helpers linework, whose only contribution is the drawn run's points. The flip now takes the
solid's bounds plus those points (`Na__Geometry__ApplyReverseFlip`), which is the same box, so a
reversed trace lands exactly where v1.6.15 put it. The red line shows through the flip, where the
old Helpers line used to show.

### Traces built before v1.6.16
They still work. A legacy trace's path is read from its Helpers linework (or, if that group was
deleted, from `PathPoints`). Its first rebuild or Edit Path stores the path as `PathRuns` and
erases the Helpers group. It also deletes the `HelpersFingerprint` and `DynamicRegenEnabled` keys
and drops ` [DynRegen]` from the name. Edit Path does this in the same step as it draws the red
line, so the path never shows twice. Two cases are handled explicitly:
- **Helpers edited by hand but never rebuilt** (the fingerprint differs): Edit Path marks the
  line `ForceRebuild`, so the solid follows the linework even if the line is left alone.
- **Helpers double-clicked into and edited** (the old way): leaving the trace rebuilds it along
  them and retires them. A trace whose regeneration had been switched off is left alone.

**Settings > Remove Helper Linework** does a whole model at once. Every legacy trace is moved onto
stored data; the solid is not touched unless the linework had been edited, in which case it is
rebuilt along it first. Then the `02__ProfilePathTracer_Helpers` tag is removed, unless something
else in the model is still on it or it is the current tag. One undo step.

### Also fixed
- **A failed rebuild aborted the step before it.** The rebuild is a transparent operation, and
  aborting one aborts the operation it joins: the user's last edit, or a swap's dictionary write.
  The rebuild now sweeps the new solid first and erases the old one only once the new one stands.
  A rebuild that sweeps nothing erases its empty group and commits.
- **A copy sharing its definition was rebuilt in the shared definition**, so both copies changed
  while only one carried the new settings. The rebuild (and Edit Path) now make the trace unique
  first.
- **A loop rebuilt on the other side of its path.** An anticlockwise loop handed straight to the
  builder (the UI always winds loops clockwise first) flipped to the other side on its first
  rebuild. The rebuild re-read the Helpers edges and re-normalised their winding. The stored path
  is now swept as built.

### Verified offline (SketchUp's bundled Ruby 3.2.2, Coordinate Rule doubles)
- **Parity with v1.6.15:** 18 traces, built by the v1.6.15 snapshot and by this code, at the
  root, three groups deep (moved, rotated, tilted) and in a 2 / 1.5 / 0.5 scaled group. Six cases
  each: L run; reversed; offsets +150 / -100; rolled; clockwise loop; reversed loop. Every
  section vertex agrees within 0.001 mm and the assembly placement is identical, before and after
  a rebuild with the context closed. v1.6.15 creates the helper tag; this code does not.
- **`edit_path.rb.test`, 69/69**, in all three contexts:
  - the build: only the solid, no tag, the path stored as drawn, no retired keys;
  - Edit Path: the line on the path in the world, open, every edge selected, red, untagged, one
    undo step;
  - unchanged, ten times over: no rebuild, the same solid, byte-identical path;
  - a moved corner plus an extension: the solid matches a fresh trace on that path;
  - an undo window never finishes, the next change does; stepping into the trace waits;
  - an erased line; a failed rebuild (kept, reported, not retried, reopened, then applied);
  - Finish and Discard; a second stroke becoming a second run;
  - loops (closing edge drawn, stays a loop); Reverse; the context menu items;
  - swap and Regenerate Now along the stored path;
  - **the trace, and separately a group round it, moved and turned after building**;
  - legacy: Regenerate Now, Edit Path, hand-edited never rebuilt, hand-edited and left,
    switched off;
  - Remove Helper Linework, with the tag removed or kept; strays watched by a passive sweep;
    locked and two-trace selections refused; the PathPoints fallback; a rebuild that sweeps
    nothing (committed, not aborted; the old solid untouched).
- **Mutations, each caught:**

  | Mutation | Scenarios failing |
  |---|---|
  | double conversion when the line is drawn (pushed through the trace's placement) | 7 |
  | finishing during an undo or redo window | 4 |
  | rebuilding even when the line is unchanged | 15 |
  | reading the line while the trace around it is still open | 3 |
  | aborting the transparent rebuild when nothing sweeps | 1 |

  The double conversion first slipped through: a freshly built trace is pinned to the world
  identity, so a wrong push through its placement does nothing. The scenarios that move the
  trace, and a group round it, after building were added for it.
- **The dialog, headless** (`settings_smoke.ui.js`, 12 checks): Settings shows Path Editing with
  its two buttons and the stats line, and no Dynamic Regeneration control or callback is left.
  Remove Helper Linework asks first, then calls Ruby. The Apply tab's Edit Path button carries
  the new tooltip and calls Ruby. No page errors.
- The earlier suites still pass on this code, whose traces now have no Helpers: origin helper
  9/9, Draw Profile 14/14, Edge Paint 9/9. 43/43 Ruby files compile; `node --check` on the five
  touched JS files.

### To verify in SketchUp
Reload Plugin Data, then **close and reopen** the dialog (Settings and the Apply tab changed).
A SketchUp restart is not needed: the old Helpers observers are detached on reload. The red shows
with edges coloured **By material** (as the old line did); in an *All same* style it shows in the
style's edge colour.

1. Trace a new profile at the root. The Outliner shows only `Na__ProfileTrace__SweptSolid`
   inside it. No `02__ProfilePathTracer_Helpers` tag appears and no red line shows.
2. Right-click it > **Edit Path**: a red line appears on the path, every edge selected. Move a
   corner and draw an extra segment off one end, then click outside the trace. It rebuilds along
   the edit and the line disappears.
3. **Edit Path** again and click outside without touching it: the line goes and nothing rebuilds
   (no Regenerate step in Edit > Undo).
4. **Undo**: after step 2, Ctrl+Z once. Please report what SketchUp does here: does it reopen
   the red line's group, or leave the line showing beside the old solid? Either way, the next
   thing you do (or Edit Path) should finish the line. Ctrl+Y should redo the edit.
5. While a line is open, right-click it: **Finish Path Edit** applies it at once; **Discard Path
   Edit** drops it and the trace keeps its old path.
6. Steps 2 and 3 three groups deep (moved and rotated), and in a non-uniformly scaled group.
7. Step 2 on a **Reverse** trace: the line shows where the old helper line used to.
8. An old model: Settings > **Remove Helper Linework**. Every trace stays exactly where it is,
   the helper lines and the tag go, and one Ctrl+Z brings them back. On another old model, just
   right-click > Edit Path on one trace: its Helpers line is replaced by the red line.

### Files touched
| File | Change |
|---|---|
| `Na__ProfileTools__AppData__DataSerializer__.rb` | `PathRuns` stamp / read / write; Edit Path group marker; `RetireLegacyHelpers`; schema notes; Dynamic Regeneration switch retired |
| `Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | No Helpers group or tag; `PathRuns` stamped; the Reverse flip takes the solid plus the path points |
| `Na__ProfileTools__RegenerationEngine__Main__.rb` | Rebuilds along the Edit Path line, else `PathRuns`, else (legacy) the Helpers, else `PathPoints`; sweeps before erasing; never aborts; makes a shared copy unique; retires legacy Helpers |
| `Na__ProfileTools__AppCore__RegenSweep__.rb` | Rewritten: finishes Edit Path on leaving the trace; passive sweeps for undo, redo and model open; legacy Helpers check; copy repair kept |
| `Na__ProfileTools__AppCore__EditPathNavigator__.rb` | Rewritten: draws the red line from the stored path, opens it; Finish and Discard |
| `Na__ProfileTools__AppCore__LegacyHelperLinework__.rb` (new) | Settings stats; Remove Helper Linework; tag removal |
| `Na__ProfileTools__AppCore__HelpersEntitiesObserver__.rb` | **Deleted** (nothing left to observe) |
| `Na__ProfileTools__AppCore__ContextMenuHandlers__.rb` | Edit Path / Regenerate Now, or Finish / Discard; the toggle removed |
| `Na__ProfileTools__AppCore__Observers__.rb` | No observer per trace; old ones detached on reload |
| `Na__ProfileTools__AppCore__DialogManager__.rb`, `..._Main__.rb` | Path stats and Remove Helper Linework callbacks replace the Dynamic Regeneration ones; requires |
| `Na__ProfileTools__ProfileSwapEngine__Main__.rb`, `Na__ProfileTools__DrawProfile__TraceBridge__.rb` | Rebuild along the stored path (`CheckPathReady`, `RegenerateTrace`) |
| Settings `UiLogic` / `Bridge` `.js`, Apply tab `Controls` / `MainUiLogic` `.js`, Edit Profile `MainUiLogic` `.js` | Path Editing section; Edit Path tooltip; wording |

# =======================================================================================

## Profile Path Tracer - v1.6.15 - 08-Oct-2026 - Edge Paint: Every Swept Line Takes Its Own Colour

### Summary
The edge colours a profile carries did not land on the right lines of the trace, so rails and mitre
lines had to be repainted by hand. **Every edge the sweep makes is now traced back to where it came
from: a line along the path takes its profile VERTEX's colour; a line on an end cap or a mitre takes
its profile EDGE's colour.** A new **Edge Paint** tab in Draw Profile shows and sets both from the
SSOT palette, and they save with the profile, in the library or on one trace.

### What was wrong
`Na__Geometry__ApplyUnifiedEdgeStates` gave each swept edge the style of the profile edge closest
to it in **length**, and skipped the caps. A 3 m rail took the colour of whichever profile edge
happened to be longest; a mitre line took the colour of whichever profile edge matched its
length. 13 of the 33 library profiles carry more than one colour, and on those the result was near
random. Capture was right all along: Create Profile stores each edge's colour faithfully.

### The fix: colour by origin
`Na__Geometry__ApplySweepEdgeColours` (shared by first build and every rebuild):
- `Na__Geometry__BuildTransformedProfileFace` now also returns where it put each profile vertex.
- From there the walk follows each vertex's rail along the path, one segment at a time, onto the
  next segment at every mitre, and round to the seam on a closed loop
  (`Na__Geometry__TraceSweptEdges`).
- A **rail** takes its vertex's colour. An edge joining two neighbouring vertices' stations (the
  caps, every mitre, the closed-loop seam) takes that **profile edge's** colour.
- A vertex with no colour of its own follows its two edges, **the darker where they differ**, so a
  corner of a black outline sweeps black.
- Positions are compared only with positions read in the same context: no transformations at all,
  per the Coordinate Rule.
- Softening is unchanged: the 20 deg rule, and swept curve rails stay soft.
- An edge the walk cannot place takes the profile's most used colour. The old length-matched
  styling remains only as the fallback for a sweep whose cap cannot be found.
- A datum vertex standing on the path sweeps along the path line. The walk takes the swept edge
  over the temporary path edge lying with it; it takes the path edge only if Follow Me merged the
  two into one.

### Data (old readers ignore the new keys)
| Where | Keys | Meaning |
|---|---|---|
| Mesh3D edge | `EdgeMaterialName`, `EdgeColourId`, `EdgeColourHex` (as before) | Its lines on the caps and every mitre. `EdgeColourId: Default` = SketchUp's own colour, no material |
| Profile2D vertex | `SweepEdgeMaterialName`, `SweepEdgeColourId`, `SweepEdgeColourHex` (new) | The line it sweeps along the path. Absent = follows its edges |

### Edge Paint tab (Draw Profile)
- The palette is the SSOT's `Na__DataLib__CoreIndex__EdgeMaterials`: 17 swatches, Greyscale then
  Accent Colour, through `Na__EdgeColourManager` (URL first, else the cached copy). Refresh colours
  fetches again. Two specials: SketchUp default, and Unpainted.
- Opening the tab takes the blue away. Edges show in their colours, a painted vertex as a dot, an
  unpainted vertex as a ring in the colour it will follow. An unpainted edge carries a fine white
  dash: it saves as the profile's usual colour. "Show colours on every tab" keeps them on.
- **Paint tool (B)**, as SketchUp's Paint Bucket: click an edge or a vertex; Shift paints everything
  of that colour; Ctrl paints the whole outline; Alt picks a colour up; clicking into a selection
  paints all of it. Buttons: Paint selection, All edges, All vertices, Vertices follow edges. A
  legend lists the colours in use.
- Colours survive every edit. A split, trim or extend keeps the edge's colour, and so do copy,
  mirror and move (a vertex's colour goes with its location). A fillet or chamfer takes the colour
  of the edges it joins; an offset takes each source edge's; Rebuild Arcs keeps its lines' colour.
  Undo and redo include paint.
- Saved by Save (new or over), Update This Trace and Live. Every profile reopens in its colours.
  From Model on a face brings its edge materials in.

### Also fixed
`Na__Exporter__LoadEdgeMaterialLookup` called `Na__EdgeColours__FlatLookup`, which did not exist.
The NoMethodError was swallowed and an empty table cached, so Create Profile's fallback for an edge
material that is not an MTE name never found its SSOT entry. Added; it returns nil until the
registry has loaded, so the data-library fallback still runs.

### Verified offline
- `edge_paint.rb.test`, under SketchUp's bundled Ruby 3.2.2. It drives the real
  EdgeColourManager (fed the SSOT JSON through a stub cache), writer, library parser, Interactive
  engine, sweep and RegenerationEngine. Follow Me is a double that mitres as SketchUp does and tags
  every edge with the cap vertex or vertices it came from; that tag is the ground truth.
  Scenarios:
  - the writer's fields;
  - an open path with two mitres (one 90 deg, one sharper);
  - unpainted vertices following the darker edge;
  - a closed loop;
  - `Default` making no material;
  - a profile painted in 12 different colours, built inside an open group moved and rotated three
    deep and inside a 2 / 1.5 / 0.5 scaled group, regenerated with the group closed, then Update
    This Trace with the colours swapped;
  - Belton (two colours, 111 rails and 148 section edges).

  **9/9.** With the old styling forced back on, 6 of the 7 sweep scenarios fail.
- `paint.test.js`, 25 checks: paint through every edit; the export lines up with the loop either way
  round; export, then a writer-shaped record, then import is lossless; all 33 library profiles
  reopen with every straight edge in its recorded colour; the vertex rule.
- `smoke4.ui.js`, 22 headless checks on the real dialog, including canvas pixel colours: the blue
  outline becomes the painted colours. Also Shift / Ctrl / Alt, undo, the legend, the save payload,
  Belton opening in its two colours, and the narrow dialog.
- The v1.6.14 suites below, and v1.6.13's `origin_helper.rb.test`, still pass; 43/43 Ruby files
  compile.

### To verify in SketchUp
Reload Plugin Data, then **close and reopen** the Profile Path Tracer dialog (a new script file).
Existing traces take the new colours the next time they rebuild (Regenerate Trace, an edited path,
or Update This Trace).

1. Trace Belton (or any profile with two colours) along an L-shaped path and inspect the rails and
   both mitres: every line in the colour its profile edge or vertex has, nothing to repaint.
2. Same in a group moved and rotated three deep, and in a scaled group.
3. Draw Profile > open that profile > Edge Paint. The palette shows 17 SSOT colours. Paint one
   vertex red, Update This Trace: exactly one line along the path turns red.
4. Paint one edge blue: that edge's line turns blue on both end caps and at each mitre.
5. Turn Live on, paint, and watch the trace follow; Ctrl+Z steps the paint back.
6. Save the painted profile as a new library profile, trace it fresh, and check it matches.

### Files touched
| File | Change |
|---|---|
| `Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | Colour by origin (`ApplySweepEdgeColours`, `TraceSweptEdges`, vertex and edge styles); the face builder returns its placement |
| `Na__ProfileTools__AppData__EdgeColourManager__.rb` | `Na__EdgeColours__Palette`, `Na__EdgeColours__FlatLookup` |
| `Na__ProfileTools__DrawProfile__ProfileWriter__.rb` | `edgePaint` / `vertexPaint` / `paintHex` written to Mesh3D edges and Profile2D vertices |
| `Na__ProfileTools__DrawProfile__TraceBridge__.rb` | From Model on a face reads its edge materials |
| `Na__ProfileTools__DrawProfile__DialogHandlers__.rb` | `na_profilepathtracer_draw_edge_palette` |
| `Na__ProfileTools__DrawProfile__Tools__Paint__.js` (new) | Paint model, legend, the Paint tool |
| Document, Loop, Ops, Editor, Viewport, Config, Bridge, MainUiLogic `.js`; DrawProfile `.css`; UiLayout `.html`; PluginReloader | Paint storage and survival, export and import, the paint view, the Edge Paint tab |

# =======================================================================================

## Profile Path Tracer - v1.6.14 - 08-Oct-2026 - Draw Profile Tab, This Trace Only, and Live

### Summary
A new **Draw Profile** tab: a 2D workspace for drawing profiles or editing existing ones, without
SketchUp geometry. Its tools and drawing feel come from the TrueVision Layout Editor. A drawing
saves straight into the profile library, and goes onto a placed trace either through the library
or **on that trace only**, by hand or **live**.

### What it does
- **Open**: New; a library profile; or From Model. A selected Profile Trace opens its own profile
  and binds the trace. A face opens its outline, with SketchUp arcs as arcs. Edges open as
  segments.
- **Edit Profile** on the Apply tab, beside Edit Path, opens the selected trace here.
- **Tools**: Select (window and crossing, grips, vertex mode, move by values), Line, Rectangle, Arc
  (2-point, centre, 3-point), Circle, Move and Copy (with SketchUp's 3x and /3 arrays), Rotate,
  Mirror, Scale, Offset, Trim and Extend (with a fence), Corner, Fillet, Chamfer, Split, Dimension,
  Measure, Set Datum.
- **Drawing aids**: a grid (1 mm by default, configurable); object snaps (end, mid, intersection,
  centre, quadrant, perpendicular, nearest) with TV's tracking; Ortho (F8 or Ctrl+L; Shift does
  the opposite); arrow-key axis locks; a Measurements box for every tool.
- **Curves** keep their segment count (`Ns`). They are saved as `Na__Geometry__Curves` and welded
  into SketchUp curves when swept, so Follow Me softens them.
- **Profile Check**: one closed outline, with each problem named, its fix given, and a click to find
  it.
- **Save** as a new library profile, or over the opened one (a `.bak` is written).
- **This trace only**. Update This Trace puts the drawing on the bound trace as its own local
  profile (dictionary keys `ProfileSource`, `LocalProfile`, `LocalProfileName`); the library and
  every other trace are left alone. **Live** sends every change after 200 ms: one update in
  flight, one queued, an unchanged drawing skipped, paused while the outline is broken. Revert to
  Library goes back. Swapping the trace to a library profile clears its local one; Regenerate
  keeps it.
- The drawing is kept as a draft in the dialog and restored when it reopens.

### Fixed along the way
While a corner was dragged (and in vertex-mode Move, and Move with copy) the snapper read the
previous frame's preview. It caught the dragged corner's own position about 2 mm behind the
cursor, so corners stopped short. A drag now snaps to the drawing as it was before the drag began,
leaving out whatever the drag moves or stretches ("the shape being moved is excluded", as in
TrueVision). The Line tool still snaps to the segments it has just placed.

### Verified offline
- Node: geometry 40, loop and document 123 (all 33 library profiles round-trip; 96 arcs
  recognised), Measurements box 22, ops 33.
- Headless Chrome on the real dialog HTML with a fake SketchUp: 28 + 26 + 23 checks. Drawing; the
  modify tools by mouse and keyboard; the save payloads; binding a trace; Update This Trace; Live's
  debounce, queue and pause; Revert; the drag self-snap regressions.
- `draw_profile.rb.test`, under SketchUp's Ruby 3.2.2 on the Coordinate Rule doubles, 14 scenarios:
  - SaveNew and SaveOverwrite;
  - the weld runs;
  - a local update leaves the library file and the other traces alone, and a failed rebuild puts
    the old profile back;
  - a swap clears the local profile, Regenerate keeps it, and Revert returns to the library;
  - Save to Library moves the trace onto the new profile;
  - From Model on a face, and Update This Trace, inside a group moved and rotated three deep and
    inside a scaled group, with the group open and closed. The trace lands exactly where a library
    trace of the same outline does.

### To verify in SketchUp
Reload Plugin Data, then close and reopen the dialog.

1. Select a trace; Apply tab > Edit Profile. Its profile opens and the trace is bound.
2. Change the outline; Update This Trace. Only that trace changes; another trace on the same
   profile does not.
3. Turn Live on and drag a vertex. The trace follows about a fifth of a second after each change.
4. Revert to Library; Save to Library as a new profile; and both again inside a group moved and
   rotated three deep.

### Files touched
| File | Change |
|---|---|
| `34__System__DrawProfileMode/` (new) | The tab: Config, Geometry, Document, Loop, Snap, Viewport, Vcb, Ops, Editor, Tools (Draw, Modify), Bridge, MainUiLogic `.js`; ProfileWriter, TraceBridge, DialogHandlers `.rb` |
| `Na__ProfileTools__UiFeature__Styles__DrawProfile__.css` (new) | Its styles |
| DialogManager, Main, PluginReloader, TabRouter, UiLayout `.html`, Index and TabStrip `.css` | Wiring |
| Apply tab Controls, Events and MainUiLogic `.js` | The Edit Profile button |
| `Na__ProfileTools__CreateNewProfile__Exporter__.rb` | `Na__Geometry__Curves` in the geometry blocks |
| `Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | Curve welding before Follow Me |
| `Na__ProfileTools__AppData__DataSerializer__.rb` | Local profile keys and reader |
| `Na__ProfileTools__RegenerationEngine__Main__.rb`, `Na__ProfileTools__ProfileSwapEngine__Main__.rb` | A local profile is swept first; a swap clears it and Regenerate keeps it |

# =======================================================================================

## Profile Path Tracer - v1.6.13 - 01-Oct-2026 - Origin Helper Lands on the Click Inside Groups

### Summary
Create Profile, Save Profile and Edit Profile > Replace Geometry each drop the red `00__OriginPoint`
helper where the origin was clicked. Inside a group open for editing that was moved, rotated or
scaled, the helper landed metres from the click. **The exported profile was never affected**: the
export measures from the clicked point itself, not from the helper. At the model root nothing
changes. This is the case v1.6.12 left open under "Not changed".

### What was wrong
The click is an InputPoint position: world, at any depth. `Na__Exporter__CreateOriginHelperAtPoint`
added a group to the active entities and drew its six arms around that point. A new group is
closed, so its entities are local, and it starts at the open group's placement, so the arms were
carried through that placement. It is the same fault v1.6.12 fixed in the trace build.

### The fix
The helper is pinned to the world axes as soon as it is created
(`Na__GeometryBuilders.Na__Geometry__PinGroupToWorld`, the call the trace build uses), so the world
arms go in unchanged. At the root the pin sets the identity the group already had.

### What reads the origin helper
Nothing in Profile Path Tracer reads the helper back. Three other plugins look for a group named
(or tagged) `00__OriginPoint`:

| Reader | What it reads | Effect of the pin |
|---|---|---|
| PPT export: `Na__Exporter__CollectGeometry`, and `ValidateSelection`'s dialog preview | The clicked world point and the selected face's vertices (open context: world) | None. It never reads the helper: Profile2D / Mesh3D are identical before and after |
| PPT Replace Geometry: `Na__GeometryReplacer__Replace` | The same as the export | None |
| Assembly Studio `JsonExporter2D` | `group.bounds.center` | Now the click (it read the displaced helper) |
| Assembly Studio `JsonExporter3D`, Component Editor Tools export | `definition.bounds.center` through the chained instance transformations | Now the click, whether read from inside the open groups or from the root |
| TrueVision GLB camera-follow (`CapturePivotLocal`) | `transformation.origin`, the group's own origin | Never the click, before or after: the helper's arms sit on the click, its group origin does not. Only reached for a helper inside a camera-follow assembly |

### Found, not changed
The export also recurses into a selected group or component, but reads its contents without the
instance's transformation. Their positions are therefore in the group's own coordinates while the
click is world. The documented selection, a face, is unaffected. Select the group holding the face
instead, and the profile comes out right only while that group sits on the world axes. Otherwise it
is off by the group's whole placement: 6.2 m in the offline test, at the root as well as inside
groups. A component made with its axes at a corner is usually off from the start. Left for its own
change.

### Verified offline
`origin_helper.rb.test`, on the Coordinate Rule doubles from v1.6.12, drives the real Exporter,
GeometryReplacer, MetaWriter, profile parser and Interactive engine under SketchUp's bundled Ruby
3.2.2. Contexts: the model root; three deep (moved and rotated, the two inner levels tilted); a
2 / 1.5 / 0.5 scaled group. The profile is an asymmetric L, drawn upright in a vertical plane
turned 25 deg off X. It is clicked on a corner and 40 / 25 mm off it, then re-captured by Replace
Geometry from the opposite corner. Checked:
- the helper's arms centre on the click, 120mm along world X, Y and Z;
- the `bounds`-style readers above give the click, from inside and from the root;
- the dialog preview and the saved Profile2D / Mesh3D are measured from the click;
- re-applied by the Interactive engine in the same context, every section vertex sits its exported
  distance from the run head, and a clicked corner rides the run.

**Before the fix every helper inside a group was 6-10 m off, and the readers read it there. The
export and the re-apply already passed, which is what shows the pin cannot move a profile. After:
9/9.** The v1.6.12 (17/17) and v1.6.11 (63 checks) suites still pass, and all 40 Ruby files
compile.

### To verify in SketchUp
Reload Plugin Data is enough: nothing was deleted. Test model: a box in a group moved **and**
rotated, a second inside it, a third inside that; plus one group scaled non-uniformly. Always
select the profile **face**, not a group holding it (see "Found, not changed").

1. At the root: Create Profile on a face, click a corner, Save. The helper's arms meet on the
   corner, as before.
2. Three deep: open the innermost group, select an upright profile face, Create Profile, click a
   corner, Save. The helper's arms meet on that corner.
3. Three deep again, but click off the face (say a box corner), and Save.
4. In the scaled group, as 2. The helper sits on the click, and its arms measure 120mm.
5. From inside the three-deep group, Edit Profile > Replace Geometry on one of those profiles,
   clicking a different corner. The new helper sits on the new click.
6. Apply each saved profile along a line, at the root and three deep. The clicked corner (for 3,
   the clicked point) rides the line, and the profile measures what was drawn.

### Files touched
| File | Change |
|---|---|
| `Na__ProfileTools__CreateNewProfile__Exporter__.rb` | The origin helper is pinned through `Na__Geometry__PinGroupToWorld`; header note |

# =======================================================================================

## Profile Path Tracer - v1.6.12 - 01-Oct-2026 - Traces Built Inside Groups Land on Their Preview

### Summary
Built inside a group open for editing, a trace landed somewhere else. Right at the model root;
inside a moved, rotated or scaled group it came out displaced, turned and the wrong size, metres
from the preview, which draws in world space. Both path modes, Reverse on or off, open runs and
loops. This predates v1.6.11; the Selection preview only made it visible.

A second, older fault from the same rule: **Regenerate Now** or a profile swap run from *inside*
the trace (Edit Path) rebuilt the solid displaced by however far the trace had moved since it was
built.

### What was wrong
SketchUp's API team: *"In the active drawing context and all its parent coordinate systems all
coordinates are global. In all other coordinate systems they are local."*

1. **The build put world points into a group that was not at the world.** Every point the build is
   handed is world: a selected edge's vertex (selected edges sit in the open context, which reports
   world) or an InputPoint (always world). `Na__Geometry__BuildProfileAlongPath` added the assembly
   to the active entities and fed those points into its Helpers and SweptSolid sub-groups. But a new
   group is itself closed, so its entities are local, and it starts at the open group's placement.
   The whole trace went through that placement. At the root the placement is the identity, which is
   why it always worked there.
2. **A manual rebuild from inside the trace mixed spaces.** A rebuild reads the Helpers edges through
   the Helpers transformation and sweeps into a fresh sub-group: parent space in, parent space out.
   With the trace open, both read as world, and the rebuild could erase the SweptSolid group the
   user was standing in. The Dynamic Regeneration sweep has always waited for the user to step out;
   Regenerate Now and Swap did not. (At the root, Reverse's mirror is its own inverse and cancelled
   the error, which is why it never showed.)

### The fix
- **`Na__Geometry__PinGroupToWorld`.** The assembly's transformation is set to the identity right
  after it is created. Inside an open group that reads as world, so the assembly's axes sit on the
  world's and world points go in unchanged. Parent space is then world space *as built*: the stamped
  `StartPoint` / `PathPoints`, the Helpers, the solid and the RegenSweep fingerprint all share it,
  and the regeneration engine (parent space, parent Z up) reproduces the build exactly however the
  enclosing groups move later. At the root it changes nothing.
- **`Na__Geometry__ApplyReverseFlip`.** Reverse takes its bounds from the assembly's definition
  (parent space, so world after the pin) and sets the flip as the transformation, the same way as
  the pin. The old `transform!` with the instance bounds leaned on how both behave for an instance
  inside an open group, which was never measured. At the root the two are identical.
- **`Na__RegenEngine__LeaveAssemblyContext`.** A manual rebuild (Regenerate Now, Swap Profile,
  Regenerate Trace) run from inside the trace first steps out to the context the trace sits in,
  exactly as clicking outside it does, then rebuilds. It does nothing when the trace is not open.

### What depends on the build's coordinate space
| Dependent | Status |
|---|---|
| `StartPoint` / `PathPoints` (DataSerializer) | Parent space, now world as built; the schema header says so. No schema bump: older stamps are parent space too |
| `Na__RegenEngine__BuildPathFromHelpers` | Maps the Helpers edges through `helpers_group.transformation` into parent space: right whenever the trace is closed, which every rebuild now guarantees |
| Reverse flip | Taken in world, the same flip `Na__Geometry__BuildPreviewGeometry` applies to the ghost |
| `Na__EditPathNavigator` | Builds an absolute path (context, trace, Helpers); unchanged |
| RegenSweep fingerprint | Parent space, only computed with the trace closed. Moving the groups around a trace never reads as an edit |

**Traces built inside a group before v1.6.12 stay where they were built.** Their Helpers, stamps
and solid agree with each other, so every rebuild leaves them in place, and nothing records where
they were meant to go. Move them into place by hand, or rebuild them.

**Not changed:** Create Profile's origin helper (`Na__Exporter__CreateOriginHelperAtPoint`) adds an
InputPoint into an unpinned new group in the same way. What reads that helper back has to be
checked before it is pinned, so it is left for its own change.

### Verified offline
A fake SketchUp model that follows the rule (open contexts report world, closed ones local, a new
group starts at the open group's placement), driving the real build, Selection preview,
Interactive engine, regeneration, sweep and Edit Path code under SketchUp's bundled Ruby 3.2.2. It
uses the asymmetric VG103 cornice profile with a 90 deg roll. Contexts: the model root; a group
moved and rotated with two more inside it, tilted off the horizontal (three deep); and a
non-uniformly scaled group (2 / 1.5 / 0.5) inside the first.

Every combination of Selection and Interactive with Reverse off and on, plus closed loops, was
checked for:
- the Helpers, the swept section and the rail land on the preview;
- the stamps are in parent space;
- a rebuild reproduces the build, and the sweep leaves an unchanged trace alone;
- Edit Path, drag a vertex, then Regenerate Now from inside, and Edit Path, drag, click outside,
  both follow the edit;
- moving the outer group after the build keeps every rebuild in step;
- a pre-v1.6.12 trace is left where it is.

**Before the fix every build inside the groups landed 2-7 m from its preview, and Regenerate Now
from inside a moved trace landed 1.5-3.7 m off. After: 17/17.** The v1.6.11 suite (63 checks)
still passes, and all 40 Ruby files compile.

### To verify in SketchUp
Reload Plugin Data is enough: nothing was deleted. Test model: a box in a group moved **and**
rotated, a second inside it, a third inside that; plus one group scaled non-uniformly.

1. At the root, one Selection and one Interactive trace: unchanged.
2. Three deep, Selection mode: Generate, Commit. The solid lands on the preview and the Helpers on
   the selected edges. Again with Reverse (TAB).
3. Three deep, Interactive, Reverse off and on, plus a closed loop: each lands on its ghost.
4. In the scaled group: a 150mm profile measures 150mm with the Tape Measure.
5. Open Path for Editing, move a Helpers endpoint, click outside: the solid follows.
6. Open Path for Editing, move an endpoint, right-click an edge, Regenerate Now: you are back in the
   trace's group, and the solid follows.
7. Close everything, move and rotate the outer group, then repeat 6 on a Reverse trace, and Swap
   Profile on it: the trace stays with its group.

### Files touched
| File | Change |
|---|---|
| `Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | `Na__Geometry__PinGroupToWorld` and `Na__Geometry__ApplyReverseFlip` (new region); the build pins the assembly and flips through them; header note |
| `Na__ProfileTools__RegenerationEngine__Main__.rb` | `Na__RegenEngine__LeaveAssemblyContext`, called before a rebuild reads anything; header note |
| `Na__ProfileTools__AppCore__RegenSweep__.rb` | Fingerprint comment: parent space, closed-trace invariant |
| `Na__ProfileTools__AppData__DataSerializer__.rb` | Schema header: `StartPoint` / `PathPoints` are parent space |

# =======================================================================================

## Profile Path Tracer - v1.6.11 - 30-Sep-2026 - Start / End Offsets + Selection Mode Preview

### Summary
Two requests, one theme: see it before you build it.

1. **Start / End offsets.** Two boxes on one row of the Apply Profile tab run the profile past
   the ends of an open path — a gutter overshooting the verge — or, negative, trim it back.
   They reach the Interactive ghost, the Selection preview, the build, every Dynamic
   Regeneration and Regenerate Trace on a bound trace.
2. **Selection mode previews before it builds.** Generate Profile with edges selected used
   to build on the spot, and the handing (which side of the line the profile lands on) could
   only be judged afterwards — a wrong one meant undo, reselect, rerun. Generate now opens a
   live preview in the viewport, drawn the way the Interactive ghost is drawn. The profile,
   Reverse, rotation, mirrors, insert point and offsets all change it in place; **Commit
   Profile** (or Enter) builds it, **Cancel** (or Esc) leaves nothing behind.

### Offsets — what they act on

The offsets move the ends of the **sweep**, never the path. The Helpers linework keeps the run
exactly as drawn or selected, so Edit Path still edits the true eaves line and each
regeneration re-applies the same overshoot to wherever the ends now are.

| Value | Effect |
|---|---|
| `+150` | end extended 150mm along its own end segment (sloped runs extend along the slope) |
| `-150` | end trimmed 150mm, measured along the path — a trim longer than the end segment carries on round the corner |
| trims that would leave nothing | refused, with the lengths named |
| past ±50,000mm | refused: "offsets are millimetres, e.g. 150" (nearly always metres typed as mm) |
| closed loop | no ends, so ignored — and stamped as 0, so opening the loop later in Edit Path cannot suddenly sprout an overshoot |

Typed input follows the forgiving-input rule: a bare number is mm, `0.15m` / `15cm` / `6in`
work, `1,500` is 1500, anything else is refused with the fix named, never clamped.

**Which end is Start.** Interactive: your first click, *whatever* traversal the v1.6.7
canonical-direction rule picks. That rule reverses positive runs, so the offsets are typed in
draw order and swapped onto the traversal (`Na__Engine__TraversalPathOffsets`) — without
this the overshoot would jump ends as the cursor crossed from a +X to a -X run. Selection: a
selected run has no draw order, so the preview tags its two ends **Start** and **End** in the
viewport, and the ⇄ button between the boxes swaps the values in one click.

**Stored per trace.** `StartOffset` / `EndOffset` in traversal order (the end nearest
`StartPoint` is Start, which is how the regen orients its chains), plus `OffsetEndsSwapped`
when the typed Start is the traversal end. The flag is stamped on every open run, offsets or
not, so offsets first typed onto a bound trace later still land on the typed ends. No schema
bump: absent keys read as 0 / 0 / false, which is exactly how every earlier trace was swept.
Traces built before v1.6.11 carry no flag, so on an old Interactive trace Start may come out at
the other end — ⇄ fixes it.

**Regeneration applies them at free ends only.** When the Helpers linework holds several runs,
an end that meets another run (or a loop vertex) is a junction; overshooting it would bury one
moulding inside its neighbour.

### Selection preview — `Na__SelectionPreviewTool`

- Captures the selected run at Generate; later selection changes cannot move it.
- Cage and start section from `Na__Geometry__BuildPreviewGeometry`, the same call (same frame,
  offsets and reverse flip) the build uses, and Commit builds from the captured run — WYSIWYG
  by construction.
- Viewport: Enter / double-click commit, TAB reverse, SHIFT+TAB rotate, Esc cancel, and a
  right-click menu with the same four. A single click only takes focus back from the dialog,
  so clicking into the model to press TAB can never build by accident.
- Dialog: a green **Previewing Selection** strip names the run (segments, open/closed,
  length); Generate becomes **Commit Profile** + **Cancel Preview**; Swap Profile, Edit Path
  and Regenerate Trace stand down until the preview is committed or cancelled; Enter / Esc in
  the dialog commit / cancel; switching Path Mode to Interactive cancels the preview.
- A failed commit (a trim longer than the run, say) keeps the preview up, so the cause is fixed
  in place rather than by starting over. An undo while previewing closes it.

### Change the profile mid-preview

The Active Profile box is now a list (library mode — Scene Pick keeps the read-only box). It
routes through the ProfileStore exactly like a Gallery card, so either one changes the profile
of a running preview, the Interactive ghost included.

### Live settings for both tools — `Na__LiveToolRegistry` + `Na__LiveToolPlacementMixin`

Only Reverse used to reach a running tool; everything else was read once at Generate and then
frozen, so changing the profile mid-trace changed the dialog and not the ghost. Every placement
control now pushes the dialog's whole placement to whichever preview tool is running
(`na_profilepathtracer_update_live_placement`). The profile is re-resolved only when it
changed, because a library lookup re-reads every profile file from disk. SHIFT+TAB in the
viewport now pushes the rotation back to the dialog, or the next push would roll it back.

### Verified offline

`RubyVM::InstructionSequence.compile_file` over all 40 Ruby files under SketchUp's bundled Ruby
3.2.2, and 63 behaviour checks against Geom doubles, including the real half-round gutter
profile: preview cage extents with offsets, the Reverse handedness flip, trims round a corner,
refusals, draw-order-vs-traversal for +X and -X Interactive runs, free-end detection at
junctions and on loops, swap-engine typed/stored conversion, the dictionary round trip, and the
dialog -> live-tool dispatch including a mid-preview profile change. `node --check` on every
touched JS file.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | Path offsets region (`NormalisePathOffsets`, `ApplyPathOffsets`, `OffsetPathHead`, `PolylineLength`, `MapAnchorOntoSweep`); preview and build sweep the offset run, Helpers keep the drawn run; offsets stamped |
| `Na__ProfileTools__AppData__DataSerializer__.rb` | `StartOffset` / `EndOffset` / `OffsetEndsSwapped` stamp, read and placement update |
| `Na__ProfileTools__ApplyProfile__PlacementEngine__.rb` | `input_reversed` from the canonical rule, `Na__Engine__TraversalPathOffsets`, offsets plumbed through every generate path |
| `Na__ProfileTools__ApplyProfile__LiveToolSupport__.rb` | **New** — live tool registry + placement mixin |
| `Na__ProfileTools__ApplyProfile__SelectionPreviewTool__.rb` | **New** — the Selection preview tool |
| `Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | Offsets on the ghost and the build (overshoot dashes, status), live tool API, rotation push to the dialog |
| `Na__ProfileTools__ApplyProfile__3dPreviewGraphics__.rb` | `DrawPathExtensions` (amber overshoot dashes), `DrawPathEndLabels` (Start / End tags) |
| `Na__ProfileTools__RegenerationEngine__Main__.rb` | Stored offsets re-applied per run at free ends |
| `Na__ProfileTools__ProfileSwapEngine__Main__.rb` | Offsets in the bind placement and Regenerate Trace, typed <-> stored per trace |
| `Na__ProfileTools__ApplyProfile__HeadlessRunner__.rb` | `startOffsetMm` / `endOffsetMm` accepted |
| `Na__ProfileTools__AppCore__DialogManager__.rb` | Selection mode arms the preview; live placement, commit and cancel callbacks; rotation push |
| `Na__ProfileTools__AppCore__Main__.rb` | Requires the two new files |
| `..._ApplyProfile__UiSystem__MainUiLogic__.js` | Offset parsing and state, live placement push, commit / cancel, dialog hotkeys, focus kept across redraws |
| `..._ApplyProfile__UiSystem__Events__.js` | Profile list, offset boxes, swap, commit / cancel wiring |
| `..._CreateNewProfile__UiSystem__Controls__.js` | Profile list, offsets row, preview strip, Commit / Cancel buttons |
| `..._CreateNewProfile__UiSystem__Bridge__.js` | `UpdateLivePlacement`, `CommitLiveTool`, `CancelLiveTool` |
| `Na__ProfileTools__AppCore__SwapController__.js` | Offsets carried in the bound placement |
| `..._CoreUi__Styles__Index__.css`, `..._Styles__EditProfile__.css` | Offsets row, preview strip, profile list |

# =======================================================================================

## Profile Path Tracer - v1.6.10 - 03-Sep-2026 - Forgiving Loop Closure + "Close Loop" Cue

### Summary
Closing a loop demanded landing the final click inside a fixed **5mm** world radius of the
start — at building scale and working zoom, one pixel IS several millimetres, so a fraction
under refused to close and a fraction over kinked the loop past the start. The catch radius now
scales with zoom and with the drawn path's size, and an explicit **Close Loop** cue appears
whenever the cursor is inside it.

### The catch radius — `Na__PathSelectionTool__LoopCloseTolerance`

The largest of three terms, capped by a fourth:

| Term | Value | Covers |
|---|---|---|
| zoom | 16px of model distance at the start (`pixels_to_model`) | same on-screen size at any zoom |
| size | 1% of the waypoints' bounding diagonal | building-scale loops stay catchable zoomed in |
| floor | the old 5mm | never less forgiving than before |
| cap | 10% of the diagonal | a far-out zoom cannot swallow a small loop's last waypoint |

Worked numbers for the reported loop (11.5m x 6m, diagonal ~13m): ~230mm catch zoomed to fit,
~130mm zoomed into the corner. A 300mm loop viewed from far out caps at ~42mm.

The catch is a **ball around the start**, tested against the resolved (lock-constrained)
point — so overshoot closes exactly like undershoot instead of inverting the closing edge. The
v1.6.8 contract is untouched: the raw-mouse screen check still never runs while a lock is
armed, so hovering the start vertex to reference a length still cannot teleport-close; only the
constrained point genuinely entering the catch does. The v1.6.9 square-snap stands down inside
the same dynamic radius, so the two catches share one boundary and cannot fight over the
cursor.

### The cue

While the cursor is inside the catch: a green target ring and dot on the start vertex, a bold
**Close Loop** label beside it, and the native cursor tooltip says the same — so the user knows
the next click closes rather than adds a waypoint, before committing it.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | Dynamic `LoopCloseTolerance` + `WaypointsDiagonal`, ball-catch in `ResolveLoopClosureSnap`, armed-state flag, tooltip, draw-hook cue, square-snap stand-down shares the radius |
| `Na__ProfileTools__ApplyProfile__3dPreviewGraphics__.rb` | `Na__Preview__DrawCloseLoopCue` ring + label renderer |

# =======================================================================================

## Profile Path Tracer - v1.6.9 - 03-Sep-2026 - Square-to-Start Snap While Axis-Locked

### Summary
Completes the v1.6.8 change. Stopping the closure snap from hijacking the axis lock left a
gap: running the locked segment past the start vertex gave no catch at the point square to it,
so stopping exactly level with the start — the move that makes the closing edge perpendicular —
was freehand. The lock now offers that inference itself.

### The rule

While an arrow-key lock is armed and at least two waypoints exist, the tool computes the
perpendicular foot of the **start vertex** on the locked line (through the last waypoint, along
the lock direction). When the constrained cursor passes within 12px of that foot, it snaps to
it — a point that is on the locked line by construction, so the lock is honoured, not
overridden. A dotted magenta tie (SketchUp's own perpendicular-inference colour) is drawn from
the snapped cursor back to the start vertex, so the catch reads as an inference rather than a
jump. The snap applies to both the live preview and the committing click.

Two deliberate refusals: a foot landing on the anchor itself (zero-length catch) is ignored,
and a foot within closure range of the start means the lock line runs through the start — where
the v1.6.8 world-tolerance closure already owns the catch — so the square snap stands down
rather than fighting it.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | `ResolveLockedSquareSnap` + wiring into mouse-move and click, snap-state field, draw-hook hint, 12px tolerance constant |
| `Na__ProfileTools__ApplyProfile__3dPreviewGraphics__.rb` | `Na__Preview__DrawSquareSnapTie` dotted magenta tie renderer |

# =======================================================================================

## Profile Path Tracer - v1.6.8 - 03-Sep-2026 - Loop-Closure Snap Yields to the Axis Lock

### Summary
The standard SketchUp close-a-loop move — arrow-key lock the closing edge's direction, then
hover the start vertex to reference its position for the final length — folded the preview shut
early: the cursor teleported onto the start point and the ghost showed a shortcut closure
instead of the constrained segment still being drawn.

### Mechanism

The arrow-key lock is a real SketchUp inference lock (`view.lock_inference` with two
InputPoints), so every pick is already constrained to the locked line — hovering a distant
vertex projects it onto that line natively, which is exactly the referencing move the user was
making. But `Na__PathSelectionTool__ResolveLoopClosureSnap` then ran its screen-space
convenience check against the **raw mouse position**, and in this move the mouse is parked
directly on the start vertex — distance zero, snap fires, cursor yanked off the locked line
onto the start, preview closes.

The snap and the lock were answering different questions and the snap won. The lock is an
explicit statement of direction; a convenience snap must never override an explicit constraint.

### The rule now

While an arrow-key lock is armed, the screen-space closure check is skipped. Closing a locked
loop still works through the world check, which tests the **constrained point** rather than the
mouse: run the locked segment into the start (or click the projected start reference — the
projection lands exactly on it when the lock line passes through) and the loop closes as
before, give or take the same 5mm slack. Unlocked behaviour is untouched — the 14px screen
snap remains the easy way to close freehand.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | `ResolveLoopClosureSnap` returns the constrained point untouched while `Na__AxisLock__Active?`; world-tolerance closure retained |

# =======================================================================================

## Profile Path Tracer - v1.6.7 - 03-Sep-2026 - Canonical Open-Run Direction (camera removed)

### Summary
v1.6.5 and v1.6.6 both tried to disambiguate open interactive runs against the camera, and both
failed in real use. This version removes the camera from the decision entirely and adopts the
rule field-tested by the user: an open run whose net direction is **positive** along its
dominant model axis is reversed; a **negative** one is kept. Every open run therefore builds
with one deterministic traversal per axis, whichever way it was dragged and wherever the camera
happens to be.

### Why both camera attempts failed — the tie was the common case

A probe snapped to the camera's dominant axis carries no information about a run drawn
perpendicular to it: the dot product is zero, the alignment rule reads it as a tie, and the run
is left exactly as drawn. Drawing an X-axis run while viewing down the Y axis is not an edge
case — it is the normal way to look at the thing you are drawing. So:

| Version | Probe | What actually happened |
|---|---|---|
| v1.6.5 | toward viewer | reversed runs that were already correct (parallel case), ignored the rest |
| v1.6.6 | away from viewer | fixed the parallel case, still ignored every perpendicular run |

Field result after a full SketchUp restart on v1.6.6, viewing along Y: `+X` drag mirrored,
`-X` drag correct, Y drags fine, `+X`-then-corner mirrored. Exactly the perpendicular hole.

### The rule now (user-specified, field-tested)

`Na__Engine__AlignOpenRunToCanonicalDirection`, replacing `Na__Engine__AlignOpenRunToDatum`:

1. Take the run's **net** direction (last point minus first — negates cleanly under reversal,
   so the rule converges in one step; a first-segment test does not).
2. Take the dominant horizontal component (|x| >= |y| picks x, matching the old axis-snap
   tie-break).
3. Positive → reverse the point list. Negative → keep. No horizontal component (pure vertical
   or degenerate) → keep as drawn.

Consequences, all verified in harness: `+X` and `-X` drags build the same solid; likewise
`+Y`/`-Y`; corners inherit the net sign; 45° runs resolve via the x-wins tie; the rule is
idempotent and draw-order invariant. Reversal changes traversal order only — the swept solid
occupies identical space.

One deliberate asymmetry to know about: the user verified negative-along-axis as correct for
X (`-X` right, `+X` wrong) and specified the same polarity for Y. If a Y drag ever reads
backwards in practice, the fix is the single `dominant_component < 0` comparison — flip it for
the Y branch only.

### What was deleted

The entire datum-reference plumbing: capture at start-click, clears on activate/undo, the
threading through preview and build calls, `SnapToHorizontalAxis`, and the
`NA_DATUM_PROBE_MIN_LENGTH` constant. The pre-click crosshair face now uses a fixed `-X` probe
— the canonical X frame — so it no longer flips as you orbit, and from the first click onward
the live ghost runs through the same alignment as the real build, making everything after the
start point WYSIWYG by construction.

### Note from the report that prompted this

One of the failing screenshots had **Reverse armed** (status bar `REVERSED`, button lit).
Reverse still inverts the section on top of the canonical rule — that is its job — so tests of
the default orientation need it off.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__ApplyProfile__PlacementEngine__.rb` | Canonical rule replaces the datum rule; `datum_reference` parameter removed |
| `Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | All camera/datum plumbing removed; crosshair probe fixed at `-X` |

# =======================================================================================

## Profile Path Tracer - v1.6.6 - 03-Sep-2026 - The Sign Error Under All Of It

### Summary
One inverted comment, propagated into the datum probe, explains every interactive-mode
handedness report: the misaligned crosshair face, straight X-axis runs coming out mirrored,
Y-axis runs being fine, and corners being fine. Fixed at source rather than patched per case.

### The ground truth nobody had checked

`Na__Geometry__BuildPathFrameFromTangent` carried this since v1.3.0:

> The dialog's 2D preview renders -PosY to the right

It renders the opposite. `Na__ProfileTools__Viewport__SvgGenerator__.js` emits
`point[0] + ',' + (-point[1])` — `PosY` becomes SVG **x unnegated**, and only `PosZ` is
negated for SVG's downward y. So **+PosY draws on the RIGHT**.

Everything downstream was reasoned from the wrong half of that sentence, including my own
analysis in v1.6.4 and v1.6.5.

Recomputed from the renderer instead of the prose: with `x_axis = T × Z`, +PosY lands to the
right of travel, so the placed section reads exactly as the dialog draws it when the run travels
**away** from the camera — which is how anyone draws into a model.

### What that broke

`Na__PathSelectionTool__DatumProbeTangent` used `camera.direction.reverse` — a probe pointing
back **at** the viewer — on the strength of that comment. Two consequences, both reported:

1. **The crosshair face was the mirror of the run about to be drawn.** You draw into the model;
   the probe pointed out of it. That is the "the initial 2D preview is misaligned" report.
2. **v1.6.5's open-run alignment inherited the reversed reference** and used it to reverse
   straight runs that were already correct.

### Why X failed and Y did not

`Na__PathSelectionTool__SnapToHorizontalAxis` breaks its tie with `x_component.abs >= y_component.abs`,
so in a 45° iso view — the normal working view — the probe always snaps to ±X, never ±Y. That
made the run direction decide which branch it hit:

| Run | vs probe axis | v1.6.5 rule | Result |
|---|---|---|---|
| Straight, along X | parallel | fired, reversed it | **mirrored** |
| Straight, along Y | perpendicular, dot = 0 | tie, kept as drawn | correct |
| Corner | net not parallel | kept as drawn | correct |

So it was never about X versus Y. It was about which runs were parallel enough to the probe for
a reversed reference to act on them.

### The fix

`DatumProbeTangent` now snaps `camera.direction` — into the screen, away from the viewer. One
line. The crosshair face reads true to the dialog, and it now predicts the direction people
actually draw, so the alignment rule keeps those runs as drawn and only reverses one drawn back
toward the camera.

### Verified against all three reported cases

Modelled with the corrected renderer convention, at the iso camera in the screenshots:

| Case | Before | After |
|---|---|---|
| Single segment along X, drawn away (image 01) | mirrored | **true to dialog** |
| Single segment along Y, drawn away (image 03) | true to dialog | true to dialog, untouched |
| Corner run (image 02) | true to dialog | true to dialog, untouched |
| Crosshair face itself | mirrored, predicts a run drawn toward you | true to dialog, predicts a run drawn away |

The two cases that already worked are provably unchanged, and no axis-specific special case was
added to get there.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | Probe snaps `camera.direction`, not its reverse |
| `Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | Handedness comment corrected against the renderer |
| `Na__ProfileTools__ApplyProfile__PlacementEngine__.rb` | Alignment-rule comment corrected |

# =======================================================================================

## Profile Path Tracer - v1.6.5 - 03-Sep-2026 - Open Runs Lock to the Crosshair Preview

### Summary
v1.6.4 fixed closed loops. Open runs stayed wrong: the crosshair showed the section the right
way round, and the moment you drew, the sweep came out mirrored. An open run now keeps the
handedness the crosshair showed, whichever direction you draw it.

### Correction to v1.6.4

That entry claimed Reverse could not undo a path-direction mirror because it was "a Z flip, a
different axis". **That is wrong**, and the claim has been corrected in place. Measured: the
`rotation + 2` roll flips both `PosY` and `PosZ`, then the world-Z mirror in
`Na__Geometry__BuildReverseFlipTransform` restores the vertical, so on a horizontal run Reverse
is exactly the left-right mirror. Reverse was always the manual escape hatch — the defect was
needing it every time, not lacking it.

### Why open runs were mirrored

`Na__PathSelectionTool__DatumProbeTangent` orients the crosshair section against a probe
pointing **back at the camera**, because that is the one direction from which a swept section
reads true to the dialog. But nobody draws toward themselves — you look at the model and draw
into it. Measured against a standard iso view:

| Run drawn | Frame x-axis turns | Section reads |
|---|---|---|
| Away from viewer | 135° from the crosshair | mirrored |
| West | 180° | mirrored |
| Toward viewer | 45° | matches |
| East | 0° | matches |

So the crosshair was not occasionally misleading, it was misleading in essentially every case a
user would actually draw. That is the "correct 2D preview, then it flips on extrude" report.

### Why Selection mode still looked right

It is not more correct on open runs. Traced through both: Selection starts at the lowest
`persistent_id` endpoint, which is the end drawn first; Interactive starts at the first waypoint
clicked. For a path drawn start-to-end those are the same order, so both modes build identical
geometry and **neither normalises an open path**. Selection feels reliable because it is mostly
used on closed loops, and loops have been winding-normalised all along.

### The rule now

The probe tangent is captured **once, when the start point is clicked** — the frame the user was
looking at when they committed the start. If the run's direction opposes it, the point list is
reversed. Reversing an open run leaves the geometry identical and flips the frame's x-axis, so
the section lands on the side the crosshair promised.

Captured at start-click rather than read live, so orbiting mid-draw cannot change the answer
half way through a run. Applied in `Na__Engine__BuildPathDataFromInteractivePoints`, which the
live ghost and the build both call, so the cage you rubber-band is the solid you get.

### Net direction, not first segment

The first version of this tested the first drawn segment and was wrong — caught in
verification, not in review. Reversing a multi-segment run makes a **different** segment the
first one, so the test could reverse a run and still not satisfy itself: an L drawn north-west
then north-east reverses into one heading south-west, no better aligned than before.

Net direction (last point minus first) simply negates under reversal, so the rule converges in
one step and gives the same answer whichever way the run was drawn. For a straight run the two
tests are identical, which is the case this was reported against.

### Verified

| Case | Before | After |
|---|---|---|
| Straight run drawn away from viewer | mirrored | matches crosshair, run reversed |
| Straight run drawn toward viewer | matches | matches, untouched |
| Straight run east / west | matches / mirrored | both match |
| Rule idempotent (applying twice changes nothing) | — | yes |
| Same answer whichever way the run was drawn | — | yes, except an exact tie |

A run drawn square to the probe scores exactly zero — a run heading due north cannot match a
crosshair drawn for an east-facing run, because the section must stay perpendicular to the run.
That tie is left as drawn rather than reversed on a rounding error, which is the pre-existing
behaviour and the only case where draw order still decides.

Guards checked: no captured reference, fewer than two points, and a zero-length net all pass the
run through untouched. Closed loops are unaffected — they take the v1.6.4 winding branch and
never reach this one.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__ApplyProfile__PlacementEngine__.rb` | `Na__Engine__AlignOpenRunToDatum`, its call in the open-path branch, `datum_reference` threaded through `Na__Engine__GenerateFromInteractivePath` |
| `Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | Captures the probe tangent at start-click, clears it on activate and on undo back to the start, passes it to the live preview and the finish build |

# =======================================================================================

## Profile Path Tracer - v1.6.4 - 03-Sep-2026 - Interactive Closed-Loop Winding Parity

### Summary
A closed loop drawn in **Interactive** mode came out mirrored against the identical loop built
in **Selection** mode. Selection was right. The cause was not a stray flip applied to one mode
— it was a normalisation the other two path producers do and Interactive did not.

### First question asked: had something already been flipped?

No. Checked before changing anything, because an extra flip and a missing normalisation look
the same from the outside and are fixed in opposite directions:

| Suspect | Finding |
|---|---|
| `reverse_direction` (TAB / Reverse button) | Identical in preview and build — `rotation + 2` then a Z mirror about the assembly bounds. Shared by both modes, applied once. |
| WYSIWYG sweep frame | `Na__Geometry__BuildPathFrameFromTangent`, one implementation, both modes. |
| `legacy_frame` right-handed fallback | Driven by dictionary `SchemaVersion` at regen/swap only. Never mode-dependent. |
| Transforms inside `Na__PathSelectionTool` | None. Its only `.reverse` calls are camera-vector helpers for the pre-click crosshair, which never reach the build. |

Both modes converge on the same `Na__Geometry__BuildProfileAlongPath` with the same arguments.
The **only** thing that differed was the order of the path points handed to it.

### The actual cause

The sweep frame is `x_axis = tangent × Z`, so which side of the path the section lands on is
decided entirely by the direction the points run. Traverse a loop the other way and the profile
mirrors about the vertical — same shape, back to front.

Reverse *does* undo it — measured, not assumed: the `rotation + 2` roll flips both `PosY` and
`PosZ`, and the world-Z mirror in `Na__Geometry__BuildReverseFlipTransform` puts the vertical
back, so the net effect on a horizontal run is exactly the left-right mirror. But having to
press Reverse on every anticlockwise loop is the defect, not the remedy — it is the same
"always need to hit Reverse" complaint v1.3.0 set out to end, surviving in the one path
producer v1.3.0 did not touch.

Three producers feed the builder. Two normalise a closed loop to one winding first:

| Producer | Feeds | Normalises closed-loop winding |
|---|---|---|
| `Na__Path__OrderEdges` | Selection mode | yes |
| `Na__Path__WalkChainFrom` | Dynamic Regeneration | yes |
| `Na__Engine__BuildPathDataFromInteractivePoints` | **Interactive mode** | **no** |

Interactive was the only path producer in the codebase skipping
`Na__Path__NormaliseClosedLoopWinding`.

### Measured, not assumed

The frame maths, `Na__Path__DominantPlaneAxis`, `Na__Path__SignedAreaInPlane` and
`Na__Path__NormaliseClosedLoopWinding` were ported and run against the real
`Vale__Entablature__Classical__h465mm` section (centroid `PosY -83.4`, `PosZ 311.3`) on a
4000 x 3000 rectangular loop in plan:

| Loop drawn | Selection | Interactive before | Interactive after |
|---|---|---|---|
| Anticlockwise from above | section OUTSIDE | section **INSIDE** | section OUTSIDE |
| Clockwise from above | section OUTSIDE | section OUTSIDE | section OUTSIDE |

So the defect is closed-loop only and draw-direction dependent: an anticlockwise trace inverted,
a clockwise trace was already correct. It reads as "always wrong" to anyone who habitually
traces one way round. Open paths were never affected — the normaliser is gated on closed loops
in the other two producers too, and for an open run the draw direction *is* the intent.

### The corroborating symptom

Because Dynamic Regeneration normalises the winding the Interactive build never had, an
anticlockwise interactive loop was also **flipping on its first regeneration** — built one way,
rebuilt the other the moment the path linework was edited. Same root cause, and it is why the
fix belongs in the producer rather than at the build site.

Existing traces built this way still carry the un-normalised winding, so they will still correct
themselves the first time they regenerate. That was already true before this change; new builds
are now consistent from the start.

### The fix

`Na__Engine__NormaliseInteractiveLoopWinding` calls the **same shared normaliser** the other two
producers use — not a mode-specific flip, so all three agree by construction rather than by
three transforms happening to cancel.

It sits inside `Na__Engine__BuildPathDataFromInteractivePoints`, which the live ghost preview
and the final build both call, so the WYSIWYG contract holds: the cage you see as the loop
closes is the solid you get.

Reversing moves the user's first click to the far end of the list, and that point becomes the
frame origin, the follow-me seam and the `StartPoint` the regen anchor is measured from — so the
list is rotated back to the anchor afterwards, exactly as `Na__Path__RotateLoopToAnchor` does
for a regenerated chain. Verified as a no-op when the winding was already correct, point-set
preserving, seam-preserving, and inert on 2-point and zero-area inputs.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__ApplyProfile__PlacementEngine__.rb` | `Na__Engine__NormaliseInteractiveLoopWinding` + its call in `Na__Engine__BuildPathDataFromInteractivePoints` |

# =======================================================================================

## Profile Path Tracer - v1.6.3 - 03-Sep-2026 - Edit Path Button on Apply Profile

### Summary
An **✎ Edit Path** button in the Apply Profile action row, between Swap Profile and the
primary build buttons. It opens the selected trace's Helpers linework with the path edges
pre-selected — the nested edges Dynamic Regeneration actually reads.

### No new behaviour, a third door onto existing behaviour

`Na__EditPathNavigator.Na__EditPath__OpenForCurrentSelection` already existed, along with its
`na_profilepathtracer_open_path_editor` dialog callback. Two things already reached it: the
right-click **Open Path for Editing** item, and a button in Settings under Dynamic
Regeneration. Neither is where you are when you are working on a trace, and the right-click
route needs you to find a clickable spot on the assembly first — which is the same problem the
navigator exists to solve, one level up.

So this adds a button and a bridge call. **No Ruby changed.** The navigator still resolves the
trace, drills `model.active_path` into the Helpers sub-group, pre-selects the edges, and closing
the group fires the RegenSweep that rebuilds the solid.

### Why it is not gated on the bound trace

The action row's other secondary buttons key off `isBound`, but the navigator works off the
**model selection**, which is a different thing — you can have a bound trace and a selection
somewhere else entirely. The dialog cannot see the model selection, so any enable/disable rule
written on this side would be a guess. The button is therefore always present, and Ruby returns
a specific message for each way it can fail: no trace selected, no Helpers sub-group, locked or
invalid context, or SketchUp older than 2020. It is disabled only while a swap or rebuild is in
flight, where changing the active path mid-operation would be genuinely unsafe.

### Verified

Against the real `Na__ProfileTools__UiLayout__.html` with the real module load order and a
stubbed `window.sketchup`: the button renders in the action row in bound, unbound and busy
states (disabled only when busy); clicking it fires exactly `na_profilepathtracer_open_path_editor`
and sets the status line; and with the bridge function removed it degrades to
"Open path bridge is not available." rather than throwing.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__CreateNewProfile__UiSystem__Controls__.js` | The button, after Swap Profile |
| `Na__ProfileTools__CreateNewProfile__UiSystem__Bridge__.js` | `Na__ProfilePathTracer__Bridge__OpenPathEditor` |
| `Na__ProfileTools__ApplyProfile__UiSystem__Events__.js` | Click wiring |
| `Na__ProfileTools__ApplyProfile__UiSystem__MainUiLogic__.js` | `Na__Events__OnOpenPathEditor` handler |

# =======================================================================================

## Profile Path Tracer - v1.6.2 - 03-Sep-2026 - Gallery/Index Split + Normalised Index Thumbnails

### Summary
Follow-up to v1.6.1, from using it. Showing every keyword on every card made the picture wall
worse, not better — the chips were the tallest thing on a card and the thumbnail, the thing
actually being browsed, was pushed up into a corner. So the two jobs are now two views instead
of one compromise.

1. **Gallery is thumbnail and title only.** Keywords are Index's job now.
2. **Four sizes became two modes.** Medium and Large are gone, and the cycling button is now a
   `Gallery | Index` segmented switch with both options on screen and the active one lit.
3. **Index thumbnails are normalised and 20% larger.** They were every size and mostly tiny.

This supersedes v1.6.1's "Small / Medium / Large / Index" cycle and its "every keyword renders
on the card" behaviour. Everything else from that entry — fixed card widths, `min-content`
rows, no truncation, the Short Name Alias — stands unchanged.

### Why the index rows were all different heights

`.na-gallery-card__svg` is `width: 100%; height: 100%`, and in an index row the thumb box had no
definite height. A percentage height against an auto-height container does not resolve, so the
SVG fell back to sizing itself from its own viewBox ratio — and profile viewBoxes are anything
from 132x72 to 65x148. A tall narrow door moulding therefore drew itself several times taller
than a squat gutter, and dragged its whole row with it.

Measured across the 29 library profiles at 900x800: rows came in **18 distinct heights from 30px
to 241px**. Giving the SVG a definite `height: 53px` in index mode collapses that to **a single
66px row for every profile** — every thumbnail now scale-to-fits the same square box.

The box is on the SVG rather than on the thumb so the thumb still stretches to the row: a fixed
thumb height would have left the divider rule short whenever a two-line name made the row
taller than the thumbnail.

The thumb went 54px → 65px wide, which is the +20% that fixes "tiny".

### Why Gallery hides the chips in CSS rather than omitting them

The card markup is identical in both views and the stylesheet decides what each one shows. That
is what keeps the mode switch a single `classList` swap on the grid — the same cheap toggle the
old size button had. Building the chips conditionally would have forced a full re-render on
every switch, rebuilding all 29 SVG thumbnails to change nothing.

### Why a segmented switch rather than a cycling button

The old button showed the mode you would get by pressing it, never the one you were looking at.
With four modes that had to be decoded; with two it is just wrong half the time. Both labels are
now rendered, the active one is filled accent with `cursor: default`, and `aria-pressed` tracks
the state.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__UiFeature__Styles__Gallery__.css` | `--cards` / `--index` modes replace the four sizes, mode-switch styles, chips hidden in Gallery, index thumb 65px with a 53px SVG box |
| `Na__ProfileTools__Gallery__UiSystem__MainUiLogic__.js` | `NA_MODE_CLASSES` / `NA_MODE_LABELS`, segmented switch markup, click handler with active-state sync |
| `Na__ProfileTools__Gallery__UiSystem__CardRenderer__.js` | Comment only — records the one-card-two-views contract |

# =======================================================================================

## Profile Path Tracer - v1.6.1 - 03-Sep-2026 - Gallery Grid Rebuild + Short Name Alias

### Summary
The Gallery was unusable as a browsing surface: card widths changed with the dialog width,
names were ellipsed, keywords past the fourth were silently dropped, and every card carried a
`Profile2D` line that said the same thing on all of them. Three changes, one goal — a card you
can read.

1. **The card is fixed, the column count is what responds.** Each size mode has one card width
   at every dialog width. Widening adds columns, narrowing removes them; the card itself never
   reflows. Small / Medium / Large / Index cycle on the toolbar button, and the two middle
   sizes are new.
2. **Nothing on a card is clipped any more.** Names wrap instead of ellipsing, every keyword
   chip renders, and the row grows to fit. The asset-type line is gone.
3. **Short Name Alias.** A new optional metadata field, second on both the Edit Profile and
   Create Profile forms, that titles the card. Blank falls back to the full name.

### The layout bug behind the truncation

The grid is a scroll pane with a definite height (`flex: 1` inside the panel body) and its rows
were the default `grid-auto-rows: auto`. In that combination the browser divides the panel
height between however many rows exist rather than sizing each row to its content — measured at
a 900x800 dialog, a 705px grid gave four rows of exactly 160px regardless of what the cards
needed — and `overflow: hidden` on the card (there to round the corners) then cut off whatever
did not fit. Every card in the grid was clipped.

`align-content: start` does not prevent this, and the old card was not tall enough to make it
obvious: a one-line ellipsed name plus at most four chips usually fitted inside the accidental
row height. Wrapping the name and rendering every keyword would have made it glaring.

`grid-auto-rows: min-content` is the fix. Rows size to their tallest card, the grid scrolls,
and no card is clipped. Verified against the real stylesheet and the real DOM structure with
the library's own profile records, at panel widths from 200px to 900px across all four size
modes: card width constant, column count varying, zero clipped cards, zero clipped text
elements, no horizontal overflow.

### Why fixed-width tracks rather than `1fr`

`repeat(auto-fill, minmax(110px, 1fr))` stretched cards to soak up leftover space, so a profile
looked different at every dialog width and text reflowed on every resize. The tracks are now
`repeat(auto-fill, minmax(0, var(--na-card-w)))`.

The `minmax(0, …)` is the narrow-dialog guard, not decoration: with a bare track width, a panel
narrower than one card overflows sideways. As a maximum, the single remaining column collapses
to the panel instead. Below the card width the grid is the one place a card is allowed to be
narrower than its nominal size, and it is that or a horizontal scrollbar.

### Name wrapping needs break hints

A library name is one unbroken `__`-joined token, so the browser has no legal wrap point in it
and `overflow-wrap: anywhere` alone breaks mid-segment at whatever column runs out. The card
renderer inserts `<wbr>` after each underscore run — on already-escaped text, since the markup
it adds is the point — so the name stacks by segment. `overflow-wrap` stays as the backstop for
a segment that is itself wider than the card.

### Short Name Alias — schema

| Location | Key |
|---|---|
| `Na__Asset__Metadata` | `Na__Asset__ShortName` |
| `meta` | `Meta_ProfileShortName` |
| Published record | `shortName` |
| Create Profile bridge | `Meta_ProfileShortName` |
| Edit Profile save payload | `shortName` |

Absent on every profile authored before this version, and it stays absent rather than being
defaulted: an empty alias is what makes a reader fall back to the full name, so seeding it
would make that fallback unreachable. `Na__Store__ProfileLabel` owns the alias-or-full-name
rule so no tab re-derives it.

Blank and missing are deliberately different at the writer. A missing `shortName` key means
"this caller does not manage the field, leave the file alone"; an empty string means "the user
cleared the box, drop the alias". Collapsing the two would let any partial write wipe an alias
the user had set — the name field cannot express this, which is why it keeps its old
"blank means keep what is on disk" rule and the alias does not.

### Where the alias shows

The Gallery card title, and the Gallery search, which matches the alias as well as the name and
keywords — typing what is on the card has to find the card. An aliased card also gains a hover
tooltip carrying the full name, because it is the only card hiding anything; un-aliased cards
lost the tooltip they used to have, which restated the title while covering the chips beneath
it. Apply Profile and the swap banner still name profiles in full, and are untouched.

### Consequences worth knowing

- An un-aliased profile now produces a **tall** card: the full name wraps over several lines and
  every keyword is chipped. That is the no-truncation rule doing what it says, and setting an
  alias is what collapses it back to one line.
- Keyword chips are bottom-aligned, so cards in a row line up along the chip band and a long
  name grows the whole row rather than ragging the layout.
- Re-capture geometry and Flip Profile carry the alias on their writes like every other
  metadata field, so neither discards a typed-but-unsaved alias.

### Files touched

| File | Change |
|---|---|
| `Na__ProfileTools__UiFeature__Styles__Gallery__.css` | Fixed-width tracks, `grid-auto-rows: min-content`, sm/md/lg sizes, no-clip text rules, wrapping tooltip |
| `Na__ProfileTools__Gallery__UiSystem__CardRenderer__.js` | Alias title, `<wbr>` hints, all keywords, category line removed, alias-only tooltip, alias search |
| `Na__ProfileTools__Gallery__UiSystem__MainUiLogic__.js` | Four-way size cycle |
| `Na__ProfileTools__AppCore__ProfileStore__.js` | `Na__Store__ProfileShortName`, `Na__Store__ProfileLabel`, alias in `ApplyMetaPatch` |
| `Na__ProfileTools__ApplyProfile__ProfileLibrary__.rb` | Parses the alias onto the published record |
| `Na__ProfileTools__EditProfile__MetaWriter__.rb` | Writes the alias; nil-vs-blank contract |
| `Na__ProfileTools__EditProfile__GeometryReplacer__.rb` | Carries the alias through re-capture |
| `Na__ProfileTools__EditProfile__UiSystem__MainUiLogic__.js` | Alias field, read / patch / save wiring |
| `Na__ProfileTools__CreateNewProfile__Exporter__.rb` | Alias in the exported schema |
| `Na__ProfileTools__CreateNewProfile__UiSystem__MainUiLogic__.js` | Alias field on the create form |
| `Na__ProfileTools__UiFeature__Styles__EditProfile__.css` | `.na-edit-form__hint` shares the existing hint rule |

# =======================================================================================

## Profile Path Tracer - v1.6.0 - 31-Aug-2026 - Editable Insertion Point + On-Disk File Rename

### Summary
Two Edit Profile tab additions, both aimed at the same annoyance: a profile captured in a
hurry is stuck with whatever origin and whatever filename it was born with.

1. **Insertion point is now editable and saved.** The same pick-a-vertex control the Apply
   Profile tab has, but pointed at the library file rather than at one placement. Pick a
   vertex, press **Save Changes**, and that point becomes the profile's own 0,0 — for the
   Gallery, for every future placement, and for anything that reads the file. The Apply tab's
   per-placement override is untouched and still works exactly as before; this just fixes the
   profiles whose stored datum was wrong from the start, so it stops needing correcting on
   every single use.

2. **The data file can be renamed from inside the dialog.** A **Data File** field with a
   **Rename File** button, so a `TEMP__` or `Z-RENAME__` placeholder can be given its real
   library name without leaving SketchUp, and without the delete-and-re-export dance that was
   the only alternative.

### Why the insertion point is a translation, not a new field

The datum could have been stored as an offset the consumers apply at read time. It is not —
picking a vertex **subtracts that point from every stored coordinate**, exactly as the 2D
preview already does when it shows a custom datum.

That choice is what keeps the change small. Nothing gains a schema field, so the Gallery
thumbnails, the Apply preview, the placement engine and Dynamic Regeneration all pick the new
origin up with no code changes at all — they were already drawing whatever the file said. The
profile's shape and size never change; only its position relative to 0,0 does.

The equivalence that matters — *what you previewed is what got written* — is checked directly
rather than by eye: rendering the original with a pending offset and rendering the rewritten
file with no offset produce the same picture for every pickable vertex of every profile in
the library (max divergence 1.8e-14 mm, i.e. float dust).

### Coordinate map

The two geometry blocks store the same section on different axis names, so a datum move has
to touch both or they drift apart:

| Block | Field | Moved by |
|---|---|---|
| `Na__Asset__Profile2D` | `PosY_mm` / `PosZ_mm` | offset Y / offset Z |
| `Na__Asset__Mesh3D` | `PosX_mm` / `PosY_mm` | offset Y / offset Z |
| `Na__Asset__Mesh3D` | `PosZ_mm` | untouched — the section is flat |
| `Na__Asset__Mesh3D` `BoundingBox` | `MinX`/`MaxX`, `MinY`/`MaxY` | offset Y, offset Z |

Edges are stored as vertex-id **pairs** and faces as id loops, so neither needs touching — a
translation changes no connectivity, no winding and no length, and length is what edge styling
is matched on. Coordinates are rounded to 6 dp on the way out, the precision the exporter
writes: without it, subtracting a vertex from itself lands on `1.42e-14` rather than `0.0` and
the datum marker sits a hair off the vertex that was just clicked.

### Op order is load-bearing

A save can carry a datum move **and** a mirror at once, because Flip Profile now carries any
pending pick rather than silently discarding it. The datum moves **first**: the mirror is
taken about Y = 0, which *is* the datum, so moving it first mirrors about the point the user
chose. The other order would mirror about the old origin and then translate by an offset
measured before the mirror — landing the shape somewhere neither op asked for.

### What this does to geometry already in the model

Nothing immediately, and something later — which is why the panel says so, in orange, at the
moment a pick is pending rather than buried in a tooltip:

- Placed runs are baked geometry. They do not move.
- Runs with **Dynamic Regeneration** on **will** move to match the next time they rebuild,
  because `Na__RegenEngine` re-reads the library file by key.
- A run carrying its own `OriginOffset` had that datum measured in the *old* coordinate space,
  so it no longer names the same point and wants re-picking — the same caveat Flip Profile has
  always carried.

This is inherent to editing a library asset in place, not a defect of this feature. It is
stated plainly instead of being smoothed over.

### Rename: what it is and what it deliberately is not

Lifted from the Component Editor Tools' on-disk rename for `.skp` library files — same
sanitise, same collision guard, same "return the new path" contract.
*(@delegate: `Na__ComponentEditorTools__LibraryManager__Editor__.rb`)*

The profile **code** (`Na__Asset__Code`) is untouched. That is what placed traces store in
their dictionary and what Dynamic Regeneration resolves against, so **renaming the file cannot
orphan geometry already in a model** — the one thing that would have made this feature not
worth having. The panel says so under the field.

Guards, in order: the shared `Na__EditProfile__LibraryPaths` traversal check; a re-parse
confirming the file still holds the profile the dialog is showing (a mismatch means dialog and
disk have diverged and the request is stale); `File.basename` on the input, so a pasted path or
a typed `..\` lands in the library folder and nowhere else; the exporter's own character class,
so a renamed file is indistinguishable from a freshly captured one; and a collision refusal, so
a rename can never overwrite another profile. A pure re-casing of the same file is allowed
through, since Windows reports that as a collision with itself.

The sibling `.bak` travels with its profile. A rollback point left under the old name points at
a file that no longer exists, which is exactly the wrong thing to find when you go looking for
one — and if a `.bak` already exists under the new name it is left alone and reported, rather
than a recovery artefact being destroyed to tidy up a stale name.

Rename is **not** in the danger zone, and takes no confirmation gate: it changes what a file is
called, never what it contains, and it is undone by renaming back. Unlike re-capture and
delete, there is nothing to lose to a mis-click.

### Files

| File | Change |
|---|---|
| `32__System__EditProfileMode/…__DatumWriter__.rb` | **new** — the translation, and the payload reader |
| `32__System__EditProfileMode/…__FileRenamer__.rb` | **new** — sanitise, guard, rename, patch `meta.fileName` |
| `32__System__EditProfileMode/…__MetaWriter__.rb` | carries `originOffset`; datum-then-mirror order; combined status message |
| `32__System__EditProfileMode/…__UiSystem__MainUiLogic__.js` | insert-point bar, vertex picking, Data File row |
| `32__System__EditProfileMode/…__UiSystem__Bridge__.js` | rename dispatch + receive |
| `01__AppCore/…__DialogManager__.rb` | `na_profilepathtracer_rename_profile_file` callback |
| `01__AppCore/…__Main__.rb` | requires the two new modules |
| `03__Style__AppStylesheets/…__EditProfile__.css` | rename row, datum bar, pending-change warning |

Rename returns no bootstrap, unlike delete: the profile key is unchanged, so patching the one
record keeps the user in the profile they were mid-edit on instead of resetting the Gallery
selection to the library default.

# =======================================================================================

## Profile Path Tracer - v1.5.0 - 30-Aug-2026 - Profile Hot Swap (retarget a placed trace)

### Summary
A placed Profile Trace can now have its **profile swapped without being rebuilt by hand**.
Right-click any trace (or any part of one) and pick *Swap Profile...*, or use the new
**Swap Profile** button in the Gallery toolbar or the Apply Profile actions row. The dialog
binds the trace, routes to the Gallery, and the next card you click rebuilds that trace
along its existing helper path with the new profile. You land back on Apply Profile with the
trace still bound, so the insert point, rotation and mirrors can be corrected and applied
with a new **Regenerate Trace** button — the "swap the gutter, then nudge its datum" loop
in two clicks instead of delete-and-retrace.

Multi-select is supported for the swap: select several assemblies, pick once, all of them
rebuild.

### Why this was thin — the hard part was already built

Dynamic Regeneration (v1.2.0) had already made the Helpers linework the authoritative path
and given `Na__RegenEngine` the job of rebuilding the swept solid from whatever `ProfileKey`
the parent dictionary carries. A hot swap is therefore *"rewrite one dictionary value, then
regenerate"* — no new geometry code, and every existing guarantee comes along for free:
legacy path frames, multi-run chains, seam cleanup, shell orientation, fingerprint stamping
and observer re-attach.

The new `Na__SwapEngine` is a coordination layer, not a geometry engine.

### What carries over, and what deliberately does not

| Stored value | On swap | Why |
|---|---|---|
| `RotationStep`, `ToggleStates` | **kept** | Path-relative — a 90° roll and a Y-mirror still mean the same thing on a different section |
| `OriginOffset` (insert point) | **reset** | The datum was picked in the OLD profile's PosY/PosZ millimetre space. Carrying it to a different shape would silently misplace the run. Matches what the Apply tab already does when the active profile changes |
| `StartPoint`, `PathPoints`, Helpers linework | **untouched** | The path is the whole point of the swap |
| `ReverseDirection` | **not swappable** | Reverse is baked into the assembly's own transformation at build time (a Z mirror about the plane through `bounds.max.z`). Re-applying it later would mirror about a *different* plane and jump the assembly's position. The Reverse button is disabled — not hidden — while a trace is bound, with the reason in its tooltip |
| `SchemaVersion` | **never rewritten** | It is what tells `Na__RegenEngine` whether an assembly was swept with the legacy right-handed frame. Bumping it would mirror geometry already standing in a model (the v1.3.0 hazard) |

### Failure handling

The dictionary patch and the rebuild are separate model operations — the rebuild opens its
own *transparent* one, so both land as a single undo step. That leaves a window in which the
stored key could outrun the geometry, so:

- the incoming key is validated against the library **before** any assembly is touched;
- a trace whose Helpers group is missing or empty is rejected by a pre-flight check;
- a rebuild that still fails **rolls the dictionary and the group name back**, and the trace
  is reported as skipped rather than left claiming a profile it does not have.

On a multi-trace swap each assembly is handled independently: one bad trace is reported by
id and reason, the rest still swap. Freshly copied assemblies that still share a
`ProfileTraceId` (until the RegenSweep re-stamps them) would collapse to a single target,
so the bind says how many were left out instead of silently applying to one of them.

### The journey, and why it spans two tabs

`Na__ProfileTools__SwapController` owns it, because it belongs to neither tab:

1. **Bind** — Ruby reports every distinct trace the model selection touches (a descendant
   such as the SweptSolid or a face inside it resolves up to its parent, so precise
   selection is not required).
2. **Armed** — the Gallery shows a pick banner naming the bound trace and the grid takes an
   armed style. A card click now means *swap to this*, not *select this*.
3. **Bound** — the swap runs, and Apply Profile is routed to with the trace still bound.

State is addressed by `ProfileTraceId`, never by object reference, and Ruby re-resolves every
id from the model at swap time — so clicking around, changing the selection or undoing
between arming and picking cannot leave a stale binding pointing at the wrong assembly.

Bound state deliberately survives step 3: the insert point is the setting most often worth
correcting straight after seeing the new profile in place, and re-picking the trace in the
model to do it would be busywork.

### Regeneration is manual, never automatic

Moving the insert point, changing rotation or flipping a mirror while bound marks the panel
dirty ("Unapplied changes — click Regenerate Trace") and changes **nothing in the model**.
Each rebuild is a full follow-me sweep and its own undo entry, so firing one on every stray
vertex click would be both slow and destructive to the undo stack.

### Fixed along the way

**Advanced Configuration no longer snaps shut.** The controls panel is re-rendered on every
state change, and the `<details>` disclosure holding the rotation pills and mirror toggles
was collapsing under the very control the user had just clicked inside it. Its open state now
lives in UI state and is restored on every render.

**Tab modules no longer stack duplicate event subscriptions.** Gallery and Apply Profile both
subscribed to the `Na_AppContext` bus on *every* mount, so handlers accumulated one set per
tab visit. Both now guard with a one-shot flag.

### Known limitation

Undoing a swap restores the geometry, the dictionary and the fingerprint correctly (all one
operation), but the dialog's bound-trace strip is not notified and will still name the
post-swap profile until the trace is re-armed with the Swap Profile button.

### Files Touched

| Path | Change |
|---|---|
| `31__System__ApplyProfileMode/Na__ProfileTools__ProfileSwapEngine__Main__.rb` | **NEW.** `Na__SwapEngine` — selection resolution, dialog bind payload, validated swap execution with per-trace rollback, generated-name maintenance |
| `01__AppCore/Na__ProfileTools__AppCore__SwapController__.js` | **NEW.** `Na__ProfileTools__SwapController` — bind / armed / bound state machine, tab routing, dirty marking, Ruby receive handlers |
| `03__Style__AppStylesheets/Na__ProfileTools__UiFeature__Styles__ProfileSwap__.css` | **NEW.** Gallery pick banner + armed grid state, Apply Profile bound-trace strip |
| `02__AppData/Na__ProfileTools__AppData__DataSerializer__.rb` | Added `Na__DataSerializer__UpdateParentPlacement` — patches only the placement keys a swap may touch, never `SchemaVersion` / `StartPoint` / `ProfileTraceId` / `DynamicRegenEnabled` |
| `01__AppCore/Na__ProfileTools__AppCore__ContextMenuHandlers__.rb` | Multi-selection resolution; new *Swap Profile...* item (the only multi-select item — the per-assembly items stay single-selection); removed the now-unused single-parent resolver |
| `01__AppCore/Na__ProfileTools__AppCore__DialogManager__.rb` | `Na__Dialog__ArmProfileSwapFromSelection` (context-menu entry point, opens the dialog when closed and parks the payload for the bootstrap handshake), `Na__Dialog__Visible?`, `bind_swap_target` + `apply_profile_swap` callbacks |
| `01__AppCore/Na__ProfileTools__AppCore__Main__.rb` | Requires the swap engine |
| `01__AppCore/Na__ProfileTools__AppCore__PluginReloader__.rb` | SwapController added to the JS asset manifest |
| `30__System__GalleryMode/Na__ProfileTools__Gallery__UiSystem__MainUiLogic__.js` | Swap toolbar button, pick banner, armed grid class, card-click interception, subscription guard |
| `31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__MainUiLogic__.js` | Bound-trace state mirror, placement adoption on mount and on result, dirty marking, swap / regenerate / unbind handlers, advanced-config open state, subscription guard |
| `31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__Events__.js` | Wiring for the bound-trace controls and the advanced-config disclosure |
| `33__System__CreateProfileMode/Na__ProfileTools__CreateNewProfile__UiSystem__Controls__.js` | Bound-trace strip, armed notice, Swap Profile + Regenerate Trace buttons, Reverse disabled while bound |
| `35__System__SettingsMode/Na__ProfileTools__AppUtils__SettingsTab__UiLogic__.js` | Dynamic Regeneration description mentions Swap Profile |
| `03__Style__AppStylesheets/Na__ProfileTools__CoreUi__Styles__Index__.css` | Imports the new stylesheet |
| `Na__ProfileTools__UiLayout__.html` | Loads SwapController after ProfileStore, before the tab modules |

# =======================================================================================

## Profile Path Tracer - v1.4.0 - 28-Aug-2026 - VCB Typed Lengths (+/- arithmetic)

### Summary
The interactive path tool now takes **typed lengths through the SketchUp measurements
box**, native-Line-tool style, closing the "you can only get accurate lengths by tracing
existing geometry" gap. While tracking a direction, `2500` places the waypoint at exactly
2500; `+100` / `-100` place it at the live tracked length ± 100 (drag to the wall corner's
inference, type `+100`, get the 10.1 m gutter run). With the cursor still resting on a
point just placed, typed values act on the **last committed segment** instead — `+100`
pushes it 100 further along its own direction (click the corner first, then overshoot),
and a bare number re-lengths it, fixing a sloppy click after the fact. Repeated typing
keeps revising until the mouse makes a deliberate move. Enter on an empty box, right-click
and double-click still finish the path exactly as before.

### VCB pitfalls this had to be built around (researched, not guessed)

The routing and parsing rules were confirmed against working implementations already in
the Plugins folder — MultipleOffsetTool (same author), TIG's ExtrudeTools, Fredo's
bezierspline — before any code was written:

1. **Enter routing.** With typed text pending, SketchUp delivers `onUserText` and never
   `onReturn`; with an empty box it delivers `onReturn`. The tool previously acted on the
   raw `VK_RETURN` inside `onKeyDown`, which would have finished the path before the typed
   length ever arrived. That handler is deleted — `onReturn` alone finishes on bare Enter.
2. **Backspace collision.** Backspace is the tool's waypoint-undo, but mid-entry it is the
   user fixing a typo. `onKeyDown` sees every key (Fredo's whole shortcut system relies on
   it), so digit/operator keys arm a typing-mode flag and Backspace/Delete pass through to
   the VCB while it is set. The flag clears on Enter, click, ESC and tool resume — the
   same lifetime SketchUp gives the pending text itself.
3. **Parsing.** `String#to_l`, never `to_f` — model units, `mm`/`m`/feet-inch suffixes and
   the locale decimal separator all behave exactly as in native tools. Parse failure beeps
   with a hint instead of raising.
4. **SketchUp wipes the VCB after `onUserText`.** The refreshed value is re-pushed from a
   0.1 s `UI.start_timer` (the rearm trick lifted from MultipleOffsetTool).
5. **Stale cursor after a typed placement.** The mouse is still wherever it was left —
   usually *behind* the new waypoint. Three guards: the preview drops the rubber-band tail
   while revise mode is armed; finishing ignores the stale cursor point (no phantom
   backward segment on Enter); and a screen-pixel test (not a zoom-fragile world distance)
   decides whether the cursor defines a genuine new direction before typed input switches
   back from revise-last-segment to place-along-direction.

### Live measurements display

`SB_VCB_LABEL` reads "Length"; the value tracks the live segment length on every mouse
move, falling back to the last committed segment when idle — so the base a relative `+100`
adds to is always the number sitting in the box. This is what lets "the VCB knows the wall
is 10 m" work: snap the cursor to the far corner, read 10000, type `+100`, get 10100.

**Trade-off:** the VCB previously set the crosshair size (rarely used); typed lengths now
own the box. Crosshair stays at its 300 mm default.

### Files Touched

| Path | Change |
|---|---|
| `31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | VCB typed-length engine: entry-key shadow tracking, Enter re-routing, `to_l` parsing with +/- arithmetic, live-direction vs revise-last-segment dispatch, revise mode with pixel-move disarm, live VCB value display + rearm timer, stale-cursor guards in preview and finish |

# =======================================================================================

## Profile Path Tracer - v1.3.0 - 28-Aug-2026 - WYSIWYG Path Frame (mirrored-build root cause fix)

### Summary
Every profile this plugin has ever swept was built as the **mirror image of what the 2D
dialog shows** — the long-standing "profiles always feel back to front, I always end up
hitting Reverse" experience. Building the pre-drag datum face (v1.2.1) exposed it: the
crosshair face matched the dialog perfectly, then the drag ghost and the committed solid
came out flipped. The sweep frame is now built with the opposite handedness so that the
**captured face, the 2D dialog, the crosshair datum face, the drag ghost and the built
solid all present the profile identically**. Legacy assemblies regenerate with the old
frame, keyed off the dictionary schema version, so nothing standing in a model mirrors
itself on its next rebuild.

### Root cause — a handedness mismatch across three conventions

| Stage | Convention | Effect |
|---|---|---|
| **Exporter capture** | `axis_y = normal × axis_z` | Looking at the captured face from its front, PosY+ runs to your **left** |
| **2D dialog (SVG)** | unconditional `flipY` display op | Draws `-PosY` to the right = shows the face **exactly as you saw it at capture**. The dialog was always right |
| **Sweep frame (old)** | `x_axis = Z × tangent` | PosY+ lands to the **left of travel** → viewed from the front cap (the natural inspection view, looking back against the sweep) the section reads **mirrored** vs the dialog |

The old frame reproduced the dialog only when viewed from *behind* the start cap, looking
through the solid along the sweep — a viewpoint nobody uses. Reverse (180° roll + Z-flip
≈ a left-right mirror about the path) happened to cancel the error, which is why it became
a reflex.

### The fix

`Na__Geometry__BuildPathFrameFromTangent` now builds `x_axis = tangent × Z` (PosY+ to the
**right** of travel). Viewed from the front cap, the placed section now reads exactly as
the dialog draws it. The frame is deliberately left-handed (det −1) — a true mirror of the
old placement; `BuildTransformedProfileFace` already normal-corrects the cap face, follow-me
is orientation-agnostic, and edge styling matches by edge length, so nothing downstream
cared.

**Rotation sign follows the frame.** The dialog renders rotation steps clockwise;
under the mirrored frame a positive roll about the tangent would read anticlockwise from
the front-cap view, so `TransformProfilePoints` negates the angle for mirrored frames.
The new `Na__Geometry__FrameMirrored?` (sign of the frame's determinant) drives both this
and the closed-loop cap frame in `BuildSweepRailPlan`, so the rotation sense and cap
handedness can never drift from whichever frame a caller built — no flags threaded
through the sweep internals.

**Datum probe back to toward-viewer.** Under the WYSIWYG frame, a probe pointing at the
viewer is what presents the crosshair face true-to-dialog (v1.2.1's away-from-viewer sign
was compensating for the old mirrored frame).

**"Are faces checking out" — post-sweep shell orientation self-check.** Follow-me chooses
the swept shell's facing by its own heuristics, and sweeping the mirrored cap section left
the whole solid inside out (back faces showing). `Na__Geometry__EnsureShellFacesOutward`
now runs inside `SweepProfileIntoGroup` after the seam cleanup: it computes the shell's
signed volume (divergence theorem — `p0 · (e1 × e2)` summed over every mesh triangle of
every face) and, when the total is negative, reverses every face in the run. Deterministic,
no per-face raycasting, and because it lives in the shared sweep helper it covers first
generation, every regeneration, and each run of a multi-run rebuild individually. Legacy
regens pass through it too — a no-op on a healthy shell.

### Legacy assemblies — dictionary schema 1.2.0

New builds stamp `SchemaVersion 1.2.0`. The RegenerationEngine reads the stored version:
anything older (or unparseable) rebuilds through `legacy_frame: true`, which reproduces
the original right-handed frame and rotation sign — so editing the path of a pre-existing
trace regenerates it exactly as it stands, mirrored compensations and all. Regeneration
never re-stamps the parent payload, so a legacy trace stays legacy for life; only newly
generated assemblies get the WYSIWYG frame.

**Practical upshot:** existing traces are untouched and keep regenerating as-built. Newly
placed profiles now come out matching the dialog — profiles that used to need Reverse no
longer will (and vice versa for any workflow that relied on the old flip).

### Files Touched

| Path | Change |
|---|---|
| `04__GeometryHelpers/Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | WYSIWYG frame (+ legacy branch), `FrameMirrored?`, determinant-driven rotation sign, cap frame inherits handedness, `EnsureShellFacesOutward` signed-volume orientation check |
| `02__AppData/Na__ProfileTools__AppData__DataSerializer__.rb` | `NA_SCHEMA_VERSION` 1.1.0 → 1.2.0, compat notes |
| `31__System__ApplyProfileMode/Na__ProfileTools__RegenerationEngine__Main__.rb` | `LegacyFrameSchema?`, `legacy_frame` threaded through the rebuild |
| `31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | Datum probe reverted to toward-viewer (true-to-dialog under the new frame) |

# =======================================================================================

## Profile Path Tracer - v1.2.1 - 28-Aug-2026 - Datum Face Preview + Live Reverse + TAB Hotkey

### Summary
Pressing **Generate Profile** used to drop a bare crosshair into the model. The profile
itself did not appear until a start point had been clicked *and* the cursor moved, so the
first time you could see which way the section was facing was after you had already
committed the start of the path — and hitting **Reverse** at that point did nothing,
because the flag was only read once, at Generate. The only fix was ESC and start again.

Three changes close that loop:

1. **The cross-section now appears on the crosshair immediately**, before the first click.
2. **Reverse is live.** The button reaches the running tool, so the preview flips in place
   at any point during a trace — before the first click or halfway through the path.
3. **TAB is now Reverse.** Rotation moves to **SHIFT+TAB**.

---

### 1. Datum face preview

Before a start point exists there is no path, and without a path there is no tangent to
build the section's frame from — which is why nothing was drawn. The tool now synthesises
a one-segment probe path through the cursor and feeds it to the *same*
`Na__Geometry__BuildPreviewGeometry` the live sweep uses, so the face, the rotation and
the reverse flip are all derived exactly as the real build derives them. Only the profile
outline is drawn from it; the probe's sweep cage is discarded, because drawing it would
imply a path direction the user has not chosen yet.

**Probe direction: snapped to the crosshair, pointing back at the viewer.** The path
direction is genuinely unknown at this moment, so the probe takes the model axis
(±red / ±green) closest to pointing out of the screen — the face always lies along a
crosshair arm instead of rotating freely with the camera, and snaps to the neighbouring
axis when an orbit crosses a 45° boundary. Under the WYSIWYG frame (v1.3.0) this presents
the section exactly as the dialog's 2D preview draws it. Reverse lands it on the other
side of the crosshair along the same arm, exactly as the build will. Falls back to
screen-up in plan views, where every vertical face is edge-on anyway.

**The flip bounds still agree with the build.** `BuildReverseFlipTransform` mirrors about
the top of the assembly bounding box; the probe path is horizontal and passes through the
datum, so its Z range matches the real assembly's for any flat path.

**The face does not blink out on the first click.** The old code drew nothing while
`@na_cache_path` was empty, which included the moment between clicking the start point and
moving the mouse. The datum face now covers that gap too, anchored on the last waypoint.

`Na__Preview__DrawProfileFace` is solid and explicitly closed, unlike the dashed
`DrawProfileGhost` that rides the cursor mid-sweep — an authored outer loop does not
repeat its first vertex, so `GL_LINE_STRIP` would otherwise leave the section visibly open.

---

### 2. Live Reverse

SketchUp exposes no way to fetch the active tool object back from the model, so
`Na__PathSelectionTool` holds a class-level reference to the instance that is running
(`unless defined?` guarded, so a hot reload mid-draw cannot orphan it). The dialog's
Reverse button now calls `na_profilepathtracer_set_reverse_direction` on every toggle,
not just at Generate; the callback finds the live tool, flips it, rebuilds the preview and
invalidates the view directly — necessary because the dialog holds focus at that moment
and no mouse move is coming to trigger a redraw.

With no interactive tool running the callback is a no-op: the dialog's own state is the
only thing that needed updating, and Generate reads it as before.

---

### 3. TAB reverses, SHIFT+TAB rotates

TAB was rotation. Reverse is the correction actually needed mid-trace, so it takes the
bare key and rotation moves to SHIFT+TAB (still reachable from the rotation pills in
Advanced Configuration). Shift is tracked via `CONSTRAIN_MODIFIER_KEY` held-state;
both held flags are cleared on `resume` so a key released while the tool was suspended
cannot leave SHIFT stuck on.

**TAB works in the dialog too.** Clicking Reverse moves focus to the dialog, so a viewport-
only hotkey would die on the first click. The dialog arms its own TAB handler — but only
while a trace is live (Ruby pushes tool activate/deactivate), and never over a text field,
so TAB keeps its normal focus-traversal job the rest of the time.

**State stays in sync both ways.** TAB in the viewport pushes back to the dialog so the
button repaints; the dialog's toggle pushes to the tool. Neither echoes the other back.

---

### Known limitation

The side of the line the section finally lands on depends on the path's travel direction
(`x_axis = Z × tangent`), and that is unknown before the first click. The datum face shows
shape, roll and reverse state exactly, locked to the crosshair axes — but once the first
segment is drawn the real tangent takes over, and a path traced in a different direction
presents the section from its corresponding side. Reverse stays live throughout, so the
correction is one TAB away either way.

Rotation changed with SHIFT+TAB is not pushed back to the dialog's rotation pills — same
as the previous TAB-rotate behaviour.

---

### Files Touched

| Path | Change |
|---|---|
| `31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | Datum face cache + camera-derived probe tangent, live-tool class registry, public `SetReverseDirection`, TAB/SHIFT+TAB split, held-key reset on resume, status text + extents |
| `31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__3dPreviewGraphics__.rb` | `Na__Preview__DrawProfileFace` + `ClosedLoopPoints` |
| `01__AppCore/Na__ProfileTools__AppCore__DialogManager__.rb` | `na_profilepathtracer_set_reverse_direction` callback; `HandleReverseDirectionChange`, `PushReverseDirectionState`, `PushInteractiveToolState` |
| `31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__MainUiLogic__.js` | `Na__Ui__SetReverseDirection` funnel, `isInteractiveToolActive` state, TAB hotkey listener, two Ruby->JS receive handlers |
| `33__System__CreateProfileMode/Na__ProfileTools__CreateNewProfile__UiSystem__Bridge__.js` | `Bridge__SetReverseDirection` |
| `33__System__CreateProfileMode/Na__ProfileTools__CreateNewProfile__UiSystem__Controls__.js` | Reverse button tooltip names the TAB hotkey |

# =======================================================================================

## Profile Path Tracer - v1.2.0 - 26-Aug-2026 - Dynamic Regeneration Rearchitecture (Fingerprint Sweep) + Open Path for Editing

### Summary
Dynamic Regeneration has been rebuilt around **state comparison instead of event
chasing**, after a dozen rounds of observer fixes kept failing the same way: extending
or moving a helper edge never rebuilt the solid, while "Regenerate Now" always worked.
Online research against the SketchUp API tracker, the official 2016 observer
changes document, and forum answers from SketchUp staff confirmed the observer layer
itself was the unfixable part — details below. The new system stores a SHA1
**fingerprint of the helper linework** on each assembly and re-compares it at cheap,
reliable trigger points; any mismatch, however caused, rebuilds the solid. A new
**Open Path for Editing** action (right-click menu + Settings button) drills straight
into the hard-to-click Helpers linework with the edges pre-selected, and closing the
group afterwards is itself the rebuild trigger — the same finish-to-rebuild loop
Profile Builder's Edit Path tool uses.

### Root Causes Found (research-confirmed)

1. **`EntitiesObserver#onElementModified` never fires for moved/stretched edges.**
   The Move tool changes *vertex positions*, not edge properties, and observers hook
   the property layer (confirmed by SketchUp staff `tt_su` on the official forums).
   The old system's primary trigger simply does not exist for the most common edit.
   Drawing/erasing edges (onElementAdded/Removed) does fire — which is why the
   feature *sometimes* appeared to work.
2. **Redo delivers no entity-modified events at all** — only
   `ModelObserver#onTransactionRedo` fires (documented API inconsistency).
3. **Copies silently orphan observers.** A copied trace shares its definition; the
   first UI edit auto-makes-unique, swapping in a fresh definition + fresh Entities
   collection. The observer stays attached to the *old* collection, permanently deaf.
   Copies also clone the `ProfileTraceId`, cross-wiring `FindParentByIdInModel`.
4. **The stored ON flag and the live observer were never reconciled.** Observers only
   attached on dialog open; undo/redo, copies, model switches and reloads all caused
   drift — hence the Settings readout "6 enabled / 4 active" and a context menu that
   said "currently ON" while nothing was attached.
5. **Hot reload wiped runtime state.** `load` re-ran `@na_registry = {}` (orphaning
   attached observers), re-ran `@na_app_observer = nil` (leaking the AppObserver),
   and re-ran `UI.add_context_menu_handler` (stacking duplicate menu sections —
   the API has no remove counterpart).

### New Architecture

| Piece | Role |
|---|---|
| `Na__RegenSweep` *(new)* | Debounced fingerprint sweep. Full sweep walks stamped assemblies, re-attaches missing observers, repairs duplicate ProfileTraceIds (make_unique + restamp), adopts baselines for legacy traces, and rebuilds any assembly whose linework hash changed. Light sweep covers registry-known assemblies only. Failure memo prevents a failing linework state from re-running until it changes again. |
| `Na__ModelObserver` *(new)* | `onActivePathChanged` (the moment a group edit closes — full sweep), `onTransactionUndo`/`Redo` (full), `onTransactionCommit` (light, catches deep edits by tools like Fredo that never open the group). Callbacks only schedule the timer — never touch the model (the documented crash vector). |
| `Na__EditPathNavigator` *(new)* | `Model#active_path=` (SU2020+) drills into the Helpers group from the parent (or any child) selection, pre-selecting the path edges. Exit = rebuild. |
| Fingerprint storage | `HelpersFingerprint` key in the parent dictionary, written **inside** the same operation as the geometry (build + every regen), so undo/redo reverts hash and geometry together and can never produce a phantom rebuild. Hash includes the Helpers group's own transformation, so scaling/moving the Helpers instance now regenerates too (the engine also bakes that transform into the rebuilt path). |
| `Na__HelpersEntitiesObserver` | Demoted to an accelerator: add/remove events (the reliable ones) just poke the sweep. Registry entries record the helpers *definition* pid so make-unique swaps are detected and re-attached. All module state is `unless defined?` guarded for hot reload. |
| Self-healing | Sweep triggers, Settings stats readout, right-click menu build, every rebuild, and plugin reload all reconcile observer attachment — the ON flag and reality can no longer drift apart (Detach All Observers now also suspends the sweep; Enable All re-arms it). Observers auto-install at SketchUp startup, no longer only on first dialog open. |

### Files Touched

| Path | Change |
|---|---|
| `01__AppCore/Na__ProfileTools__AppCore__RegenSweep__.rb` | **New** — fingerprint sweep engine |
| `01__AppCore/Na__ProfileTools__AppCore__EditPathNavigator__.rb` | **New** — Open Path for Editing |
| `01__AppCore/Na__ProfileTools__AppCore__HelpersEntitiesObserver__.rb` | Rewritten — accelerator role, reload-safe registry, definition-pid staleness detection |
| `01__AppCore/Na__ProfileTools__AppCore__Observers__.rb` | ModelObserver added, reload-safe ivars, startup auto-install |
| `01__AppCore/Na__ProfileTools__AppCore__ContextMenuHandlers__.rb` | Register-once guard, "Open Path for Editing" item, child-selection resolve, reconcile-on-build |
| `01__AppCore/Na__ProfileTools__AppCore__DialogManager__.rb` | Open-path callback, reconcile-before-stats, reload reinstalls observers, kill-switch suspends sweep |
| `01__AppCore/Na__ProfileTools__AppCore__Main__.rb` | Requires for the two new modules |
| `02__AppData/Na__ProfileTools__AppData__DataSerializer__.rb` | Fingerprint read/write, `ReadTraceId`, `RestampTraceId`, `ResolveTraceParentForEntity` |
| `04__GeometryHelpers/Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | Baseline fingerprint stamped inside the build operation |
| `31__System__ApplyProfileMode/Na__ProfileTools__RegenerationEngine__Main__.rb` | Helpers transform baked into rebuilt path, fingerprint stamped in-operation, observer re-attach after rebuild |
| `35__System__SettingsMode/...SettingsTab__UiLogic__.js` / `...Bridge__.js` | Open Path button, updated Dynamic Regeneration copy |

### Research Sources
- SketchUp forum "Edge Change Observer" — staff confirmation onElementModified does not fire for edge moves
- SketchUp forum "Redo observer does not send on modified/on change events"
- Official "Observers & Operations SketchUp 2016 Changes and Best Practices" + SketchUp/sketchup-safe-observer-events
- Ruby API docs: ModelObserver (event queuing, onActivePathChanged), Model#active_path= (SU2020), Group#make_unique
- Profile Builder (mind.sight.studios) Edit Path Tool — rebuild-on-finish workflow

# =======================================================================================

## Profile Path Tracer - v1.1.7 - 15-Aug-2026 - Re-select Profile Geometry + Delete Profile

### Summary
Creating a profile was a one-shot capture: whatever face was selected and wherever the
origin was clicked became the library asset permanently. Miss the origin by a few
millimetres and the only remedy was to export a second profile and delete the first by
hand, losing the code, keywords and description with it. The Edit Profile tab now has a
**Rebuild & Remove** zone with two actions — re-capture the geometry in place, and delete
the profile outright — each behind its own confirmation gate.

---

### 1. Re-select Profile Geometry

Re-runs the Create Profile capture against the **existing** library file. New face, new
origin point, same asset identity.

| Kept | Replaced |
|---|---|
| `Na__Asset__Code`, name, description, keywords | `Na__Asset__Profile2D` |
| Notes, supplier fields, placement offsets, finishes | `Na__Asset__Mesh3D` |
| Any hand-added keys inside the geometry blocks | Edge colours, soft/smooth/hidden flags |

**Flow.** Confirm in the dialog → Ruby validates the live selection through the exporter's
own rules → origin picker arms → user clicks the new datum in the model → `.bak` written →
file overwritten → record re-parsed and pushed to the store. A `00__OriginPoint` helper is
dropped at the picked point, matching Create.

**Blocks are shallow-merged, not assigned.** The exporter writes every key the schema needs,
but a library file may carry hand-added keys inside those blocks and a re-capture is not a
licence to drop them.

**Selection is re-validated at the pick, not trusted from the arming call.** The user has
been back in the model since then and may have changed what is selected.

**Not in scope:** runs already placed in the model are not rebuilt. Their geometry was baked
at generate time; only Dynamic Regeneration touches those.

---

### 2. Delete Profile

Permanently removes the data file from `04__Data__ProfileLibrary`. Ruby re-parses the target
and checks its key matches the request before unlinking — a file that no longer parses, or
that holds a different profile, means the dialog and disk have diverged and the request is
stale. On success the whole bootstrap is re-sent ahead of the delete result, so the Gallery
and every key lookup rebuild from what is now on disk, and the Edit tab returns to Gallery.

Any sibling `.bak` left by an earlier save is reported in the status message rather than
silently left behind — the confirmation says the delete is permanent, so an unmentioned
recovery file on disk would be a surprise in either direction.

---

### 3. Confirmation gates

Both actions sit one stray click from Save, so neither fires on its first click. The button
opens an inline card naming exactly what is about to happen; only the second,
differently-placed click reaches Ruby. Nothing is sent, no model tool is armed and no file
is touched until that confirmation is given.

- Cancel sits first and the destructive button last, so the pointer never lands on the
  irreversible action by carrying momentum from the trigger.
- The delete card prints the full file path, wrapped rather than truncated.
- Switching to a different profile mid-gate closes the gate — a confirmation describing one
  file while the panel shows another is worse than no confirmation.
- `naButtonDanger` (red) and `naButtonWarn` (amber) are the only buttons of those colours in
  the app, so neither can be mistaken for a routine control.

---

### 4. Shared path guard

Three operations can now damage a library file — metadata overwrite, geometry re-capture and
delete — so the traversal check moved into one module all three call. It also gained a
`File::SEPARATOR` on the prefix comparison (a sibling folder such as
`04__Data__ProfileLibrary__Archive` previously passed) and now requires `File.file?` rather
than `File.exist?`.

### Files Touched

| Path | Change |
|---|---|
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__LibraryPaths__.rb` | **NEW** — single path guard shared by MetaWriter, GeometryReplacer and ProfileDeleter |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__GeometryReplacer__.rb` | **NEW** — re-capture geometry into an existing file; `.bak`, block merge, meta fold-in, re-parse |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__ProfileDeleter__.rb` | **NEW** — path-guarded, identity-checked permanent delete |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__MetaWriter__.rb` | `Na__MetaWriter__ValidateSourcePath` now delegates to LibraryPaths; local `NA_PROFILE_DATA_DIR` removed |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__UiSystem__MainUiLogic__.js` | Danger zone, both confirmation gates, waiting state, two result receivers; form reads hoisted to `Na__Edit__ReadFormFields` with record fallbacks |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__UiSystem__Bridge__.js` | Added `ReplaceGeometry` + `DeleteProfile` sends and their receive handlers |
| `02__Src__AppModules/33__System__CreateProfileMode/Na__ProfileTools__CreateNewProfile__Exporter__.rb` | Extracted `Na__Exporter__BuildGeometryBlocks` from `BuildJsonPayload` so create and re-capture share one geometry-block shape |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__DialogManager__.rb` | Two callbacks, replace-geometry handlers, `:replace_geometry` picker mode, pending-state |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__Main__.rb` | `require_relative` for the three new Edit Profile modules |
| `03__Style__AppStylesheets/Na__ProfileTools__CoreUi__Styles__Index__.css` | Added `.naButtonDanger`, `.naButtonWarn`, shared `[disabled]` rule |
| `03__Style__AppStylesheets/Na__ProfileTools__UiFeature__Styles__EditProfile__.css` | Danger zone panel + inline confirmation card styles |

### Architecture: Re-capture Flow
```
Edit tab trigger click        -> confirmation gate opens (nothing sent)
Confirm click                 -> Bridge__ReplaceGeometry -> HandleReplaceGeometryRequest
HandleReplaceGeometryRequest  -> path guard + selection validate -> arm OriginPointPickerTool
Model click                   -> FinalizePendingReplaceGeometry -> GeometryReplacer__Replace
GeometryReplacer__Replace     -> CollectGeometry -> BuildGeometryBlocks -> merge -> .bak -> write
                              -> ParseDataFile -> ReceiveReplaceGeometryResult
ReceiveReplaceGeometryResult  -> Store.UpdateRecord -> na_selected_changed -> panel + card redraw
ESC in model                  -> CancelPendingReplaceGeometry -> file untouched
```

# =======================================================================================

## Profile Path Tracer - v1.1.6 - 14-Aug-2026 - Dynamic Regen Fix, Insert Point Picker, Switch Controls

### Summary
Four changes: repaired the Dynamic Regeneration system (it had never fired), made the
interactive viewport preview honour Reverse, added a pickable insertion point to the 2D
preview with a constant-size datum marker, and replaced the two binary dropdowns with
segmented switches on one row.

---

### 1. Dynamic Regeneration — root cause and repair

**Root cause.** `Na__HelpersEntitiesObserver` called five of its own methods as bare
identifiers:

```ruby
def onElementModified(_entities, _element)
    Na__HelpersEntitiesObserver__Schedule    # <-- parsed as a CONSTANT, not a call
end
```

These method names start with a capital letter, so Ruby parses a receiver-less, paren-less
reference as a **constant lookup** and raises `NameError: uninitialized constant`. Every
edit to the Helpers linework raised inside the observer callback and was discarded. The
regeneration engine itself was never reached — which is why the feature looked entirely
dead rather than buggy. Fixed by adding explicit `self.` receivers, matching the
convention used everywhere else in the codebase.

**Secondary fixes found while verifying the path end to end:**

| Issue | Fix |
|---|---|
| Regen fired while the user still had the Helpers group open, so rebuilding the sibling SweptSolid silently failed | Observer now checks `model.active_path` and re-arms a 350 ms timer until the group edit is closed |
| Closed loops rebuilt with a duplicate closing point, producing a zero-length rail segment | `Na__RegenEngine__SanitizeOrderedPoints` merges coincident points and drops the repeated first/last |
| Reversed profiles regenerated un-reversed | `ReverseDirection` now persisted; regen re-applies the 180° profile roll. The flip itself lives on the parent group's own transformation, so the Helpers keep un-flipped local coordinates and must **not** be flipped again |
| Every failure returned a silent `false` | `Na__RegenEngine__ReportFailure` writes the reason to the status bar and the console |
| Parent lookup was a full model scan over Groups only | Walks up via `group.parent.instances` first; the ID scan now also recurses through ComponentInstance definitions |
| `[DynRegen]` rename ran outside any operation | Wrapped in its own transparent operation |

**Dictionary schema 1.0.0 -> 1.1.0.** Added `ReverseDirection`, `OriginOffset` and
`PathPoints` (JSON blob, following the Entity Assembly Studio Pro serializer pattern) so a
trace carries everything needed to rebuild itself. Older 1.0.0 assemblies still read back —
the new keys default to false / nil / [].

---

### 1b. Newly drawn Helpers segments now extend the moulding

Regeneration worked, but only for edits to the *existing* path. Drawing new linework into
the group did nothing, because `Na__Path__BuildSegments` demands exactly one unbranched
chain — correct for a user selection, wrong for a proxy you are meant to keep drawing into:

| What the user draws | Old result |
|---|---|
| A second, separate run | `Selection contains disconnected edge sets.` — rebuild refused |
| A spur off an existing run (T-junction) | `Branching path detected.` — rebuild refused |
| An extension at the **start** end | Swept backwards — the start vertex was chosen by `min_by(&:persistent_id)`, so a new lower/higher id at the far end flipped traversal direction |

Added `Na__Path__BuildChains`, which decomposes an arbitrary edge set into maximal
non-branching chains plus any pure closed loops. Every chain is swept, so all three cases
above now extend the moulding.

**Structure.** One chain sweeps directly into `Na__ProfileTrace__SweptSolid`, exactly as
before — no change for existing models. Multiple chains get one `Na__ProfileTrace__Run__NN`
sub-group each, so a run's closure-seam cleanup cannot erase a neighbouring run's faces.
Failed runs erase their own empty shell rather than accumulating hollow groups.

**Direction stability.** Chains are oriented and ordered against the assembly's stored
`StartPoint`. Open runs flip so their start is the end nearest that anchor; closed runs are
*rotated* to begin at the nearest vertex, which pins the follow-me seam — a loop has no
natural start, so without this the seam moved whenever the edge set changed.

**Isolation.** Each run sweeps inside its own rescue, so one bad chain is skipped and
reported rather than aborting the operation and discarding the runs that already succeeded.

**Edge styling.** Newly drawn helper edges get the helpers material applied. Only edges that
actually differ are painted — writing to an already-correct edge still fires
`onElementModified`, and a callback delivered after the commit would schedule another
rebuild, giving a loop that never settles.

**Also tightened:** the edit-context probe matched *any* trace assembly in `active_path`, so
opening one assembly set every attached observer polling. Now scoped to the observer's own
Helpers group and its owning assembly.

**Latent fix:** `Na__Path__FindNearestVertex` called `#distance` on entries that may be
`Sketchup::Vertex`, which has no such method. Unreachable today, but it would have fired the
moment anyone passed a start point into `Na__Path__OrderEdges`. Now normalises via
`#position` first.

---

### 2. Interactive preview now reflects Reverse

`Na__PathSelectionTool__RebuildPreviewCache` built its ghost and sweep cage without ever
passing `reverse_direction`, so the viewport showed the un-reversed profile while Generate
produced the reversed one.

The flip is now a shared helper, `Na__Geometry__BuildReverseFlipTransform(bounds)` — a Z
scale of -1 about the bbox centre followed by a lift of the full Z extent — called by both
the real build and the new `Na__Geometry__BuildPreviewGeometry`. The preview rebuilds the
same bounding box the build uses (sweep cage + path linework), so the two cannot drift.
The status bar also shows `| REVERSED` while the tool is live.

**Also fixed: mirror/build parity.** `Na__Geometry__TransformVertexMap` applied mirror
toggles *after* the path frame transform, i.e. reflecting about the world axes, while every
other code path mirrors in local 2D profile space *before* the transform. With any mirror
toggle on, the swept face did not match the preview, and the world mirrors displaced the
face relative to the path. Reordered to local-first, matching the documented contract in
`MirrorProfile__.rb`.

---

### 3. Insert point picker + consistent datum marker

**Datum marker.** Was a dashed cross plus dot sized in profile units, so it shrank to a
speck on large profiles. Now always a diagonal **X**, sized as a fixed fraction of the
rendered viewBox span (margin included), giving identical on-screen size for a 20 mm bead
and a 500 mm cornice. It is also drawn at the *active* insertion point rather than assumed
to sit at (0,0), so it tracks centre mirrors. Suppressed on gallery thumbnails.

**Picker.** "Set Insert Point" reveals a handle on every profile vertex; clicking one
re-datums the profile to that vertex. Mainly for scene-picked profiles, where the authored
origin is unforgiving — on a skirting you can now just click the other corner.

The offset is stored as `{ y, z }` in the profile's authored `PosY_mm` / `PosZ_mm` space,
so it survives rotation and mirroring, and is threaded through generate payload -> dialog ->
placement engine -> geometry builder -> model dictionary. It resets when the active profile
changes, since a datum picked on one profile is meaningless on another.

The 2D transform chain was refactored into an ordered op list with the mirror axes frozen
up front, so the outline and the lone datum point run through the identical transform.
Verified byte-identical to the previous chain across all 56 combinations of mirror flags x
rotation x reverse.

---

### 3b. Flip Profile — normalise library handing in place

Profiles are authored from whatever face happened to be selected, so the library has mixed
handing and the Gallery gives no reliable clue which way a profile will sweep. **Flip
Profile** in the Edit Profile tab mirrors the asset left-right about its own datum and
writes it straight back to the library JSON, so the whole library can be walked through and
normalised to one handing — and a future mis-handed export can be corrected without
re-exporting the asset.

**What gets mirrored** (`Na__EditProfile__GeometryWriter`):

| Block | Field | Action |
|---|---|---|
| `Na__Asset__Profile2D` | Vertices `PosY_mm` | negated (Y is the profile's horizontal axis) |
| | Faces `OuterLoopVertices` | reversed, keeping winding matched to the normal |
| `Na__Asset__Mesh3D` | Vertices `PosX_mm`, `Normal_X` | negated (X is the profile-width surrogate) |
| | Faces `OuterLoop_VertexIds` / `InnerLoops` | reversed |
| | Faces `Normal[0]` | negated |
| | `BoundingBox` MinX / MaxX | swapped and negated |

Edges in both blocks are **left alone** — they are stored as vertex-id pairs, not an ordered
walk, so they stay valid. Edge styling is matched by *length*
(`Na__Geometry__FindClosestStyleReference`) and a mirror preserves length, so edge colours
and soft/smooth/hidden flags survive untouched.

**Verified across the whole library:** all 24 profiles mirror cleanly and flipping twice
restores the original file exactly; edge lengths and signed loop area (including sign) are
unchanged.

**Atomicity.** The flip rides on the existing metadata save, so it cannot discard text edits
typed but not yet saved — one read, one patch, one backup, one write. Three failure modes
were closed while building it:

- Mesh3D sub-blocks now mirror **independently**. An early return on a missing vertex array
  would have left faces and the bounding box un-mirrored while Profile2D had already
  flipped — a half-mirrored file written over the only backup. The library validator does
  permit a Mesh3D block with edges but no vertices, so that shape was reachable.
- The `.bak` is now written **last**, immediately before the overwrite. Previously a bail-out
  path burned the user's rollback point without changing the file.
- `Na__EditProfile__Bridge__Save` now returns whether the call actually reached Ruby. The
  shared `na_is_saving` guard gates both buttons, so a dispatch that silently went nowhere
  left Save *and* Flip disabled for the rest of the session.

**Known consequence.** A per-run `OriginOffset` is stored in the profile's own `PosY_mm`
space, so flipping a profile invalidates the custom insert point on runs already placed from
it — the datum lands on the mirror image and the run shifts by `2 x y_mm`. Called out in the
button tooltip; re-pick the insert point on affected runs.

---

### 4. Profile Source / Path Mode switches

Both controls are binary, so a dropdown hid half the information behind a click. Replaced
with two segmented switches sharing one row: both options always visible, the live one
filled in. Recovers a full row of vertical space.

---

### Files Touched

| Path | Change |
|---|---|
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__HelpersEntitiesObserver__.rb` | **Root-cause fix** — `self.` receivers on 5 calls; edit-context deferral via `model.active_path`; documented the capital-letter parsing trap |
| `02__Src__AppModules/02__AppData/Na__ProfileTools__AppData__DataSerializer__.rb` | Schema 1.1.0: `ReverseDirection`, `OriginOffset`, `PathPoints`; `WritePathPoints`; `ContainingInstance` walk-up; component-aware traversal |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__RegenerationEngine__Main__.rb` | Point sanitisation, reverse-aware rotation, origin offset, path refresh, visible failure reporting; **multi-run sweeping** with per-run isolation, `Run__NN` sub-groups, failed-shell cleanup and helper-edge restyling |
| `02__Src__AppModules/04__GeometryHelpers/Na__ProfileTools__GeometryHelpers__PathAnalysis__.rb` | **NEW** `Na__Path__BuildChains` / `WalkChainFrom` / `OrientChain` / `RotateLoopToAnchor` / `SortChainsByAnchor`; `FindNearestVertex` normalises Vertex vs Point3d |
| `02__Src__AppModules/04__GeometryHelpers/Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | `BuildReverseFlipTransform`, `BuildPreviewGeometry`, `ApplyOriginOffset`; mirror-order parity fix; richer dictionary stamping; rename wrapped in an operation |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | Uses the combined preview builder; carries `origin_offset`; REVERSED status flag |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__PlacementEngine__.rb` | `origin_offset:` pass-through; `BuildFromSelection` now forwards rotation / reverse / offset |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__HeadlessRunner__.rb` | Headless honours `rotationStep`, `reverseDirection`, `originOffset` |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__DialogManager__.rb` | `Na__Dialog__NormalizedOriginOffset`; offset threaded to both generate paths |
| `02__Src__AppModules/05__Viewport__2dPreviewEngine/Na__ProfileTools__Viewport__SvgGenerator__.js` | Op-list transform pipeline; `originOffset` + `showVertexHandles`; constant-scale X datum; returns `sourcePoints`; removed 4 superseded helpers |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__MainUiLogic__.js` | `originOffset` / `isInsertPointPickActive` state, 3 new handlers, payload field, reset-on-profile-change |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__Events__.js` | Switch wiring; insert-point buttons; delegated vertex clicks on the preview SVG |
| `02__Src__AppModules/33__System__CreateProfileMode/Na__ProfileTools__CreateNewProfile__UiSystem__Controls__.js` | `BuildSwitchHtml` / `BuildSwitchOptions`; switch row replaces both selects; insert-point bar; removed dead `BuildOptionsHtml` |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__GeometryWriter__.rb` | **NEW** — in-place horizontal mirror of a library profile's stored geometry |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__MetaWriter__.rb` | `flipHorizontal` folded into the same atomic write; `.bak` moved to just before the overwrite; normalised doubled-CR line endings |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__UiSystem__MainUiLogic__.js` | Flip Profile button; shared dispatch helper that releases the busy guard when the bridge is unreachable |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__UiSystem__Bridge__.js` | `Bridge__Save` returns whether the call reached Ruby |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__Main__.rb` | Requires GeometryWriter ahead of MetaWriter |
| `03__Style__AppStylesheets/Na__ProfileTools__CoreUi__Styles__Index__.css` | Segmented switch styles; `.naProfileOriginCross`; `.naProfileVertexHandle`; insert-point bar; `.naButton--pickActive` |

### Known Pre-existing Issue (not addressed here)
`Na__ProfileTools__CreateNewProfile__Exporter__.rb` calls
`Na__EdgeColourManager.Na__EdgeColours__FlatLookup`, which does not exist — the guard above
it tests a different method name, so the `NoMethodError` is swallowed by a bare rescue and
edge colour IDs are never resolved for non-`MTE` material names on export.

# =======================================================================================

## Profile Path Tracer - v1.1.5 - 09-Jun-2026 - Added Reverse Profile Direction Toggle

### Summary
Added a "Reverse Direction" toggle button to the Apply Profile tab. When active, the
generated profile is swept with a +180° rotation offset then the resulting group is
Z-axis flipped and translated back to the original path line, effectively reversing the
winding direction of the profile without requiring knowledge of edge winding order.
The SVG 2D preview mirrors left-right to give immediate visual feedback.

### How It Works
1. User presses **⇄ Reverse** button (left of Generate).
2. JS sets `reverseDirection: true` in `Na__UiState` and rebuilds the generate payload.
3. Ruby receives `reverseDirection` in `generate_config`.
4. `UnifiedOverrides__` computes `effective_rotation_step = (rotation_step + 2) % 4` before the sweep.
5. After the sweep group is created, `Geom::Transformation.scaling(bounds.center, 1, 1, -1)` flips it on the world Z axis.
6. A follow-up `Geom::Transformation.translation([0, 0, z_extent])` corrects the vertical offset so the profile sits back on the original path line.
7. SVG preview applies a double `FlipAcrossYAtX(0)` (left-right mirror) to reflect the reversed orientation.

### Button UX
- Inactive: `⇄ Reverse` — `naButtonSecondary` style (white).
- Active: `⇄ Reversed` — `naButton--reverseActive` style (desaturated red `#a84444`).

### Files Touched

| Path | Change |
|---|---|
| `02__Src__AppModules/33__System__CreateProfileMode/Na__ProfileTools__CreateNewProfile__UiSystem__Controls__.js` | Added Reverse button left of Generate; active text + red tint class |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__Events__.js` | Wired `#naBtnReverseDirection` click to `Na__Events__OnReverseDirectionToggle` |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__MainUiLogic__.js` | Added `reverseDirection` state, toggle handler, payload field, preview re-render on toggle, `reverseDirection` passed to SVG generator |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__DialogManager__.rb` | Extracted `reverseDirection` from config; passed to both selection-mode and interactive-mode paths |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__PathSelectionTool__.rb` | Added `reverse_direction` to `initialize`; threaded through to `Na__Engine__GenerateFromInteractivePath` |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__PlacementEngine__.rb` | Added `reverse_direction:` keyword to `Na__Engine__GenerateFromInteractivePath` and `Na__Engine__GenerateFromPathData` |
| `02__Src__AppModules/04__GeometryHelpers/Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | Added `reverse_direction:` to `Na__Geometry__BuildProfileAlongPath`; applied `effective_rotation_step`, Z-scale flip, and Z-translate correction |
| `02__Src__AppModules/05__Viewport__2dPreviewEngine/Na__ProfileTools__Viewport__SvgGenerator__.js` | Reads `reverseDirection` option; applies left-right flip (`FlipAcrossYAtX` twice = X mirror) when active |
| `03__Style__AppStylesheets/Na__ProfileTools__CoreUi__Styles__Index__.css` | Added `.naButton--reverseActive` desaturated red style |

# =======================================================================================

## Profile Path Tracer - v1.1.4 - 09-Jun-2026 - Added Gallery View, Edit Profile Tab & Folder Renumber

### Summary
Major UX refactor: added a live Gallery tab with SVG-thumbnail cards and keyword-prioritised
search, a new Edit Profile tab for in-place metadata editing, a shared ProfileStore as the
single source of truth for selected profile state, and a full system-module folder renumber
to match the new tab order.

### Folder Renumber Migration
| Old Path | New Path |
|---|---|
| `02__Src__AppModules/10__System__CreateNewProfile/` | `02__Src__AppModules/33__System__CreateProfileMode/` |
| `02__Src__AppModules/20__System__ApplyProfileAlongPath/` | `02__Src__AppModules/31__System__ApplyProfileMode/` |
| `02__Src__AppModules/03__AppUtils/Na__...SettingsTab__*.js` | `02__Src__AppModules/35__System__SettingsMode/` |
| (new) | `02__Src__AppModules/30__System__GalleryMode/` (existing, now live) |
| (new) | `02__Src__AppModules/32__System__EditProfileMode/` |

All `require_relative` paths in `Main__.rb`, `NA_JS_SUBFOLDER_FILES` in `PluginReloader__.rb`,
and `<script src>` paths in `UiLayout__.html` updated accordingly.

### New and Changed Files

| Path | Change |
|---|---|
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__ProfileStore__.js` | **NEW** — Shared profile map + selected-key store; dispatches `na_profiles_changed`, `na_selected_changed`, `na_profile_meta_updated` via Na_AppContext |
| `02__Src__AppModules/30__System__GalleryMode/Na__ProfileTools__Gallery__UiSystem__CardRenderer__.js` | **NEW** — SVG-thumb card builder + keyword-prioritised filter/sort |
| `02__Src__AppModules/30__System__GalleryMode/Na__ProfileTools__Gallery__UiSystem__MainUiLogic__.js` | **NEW** — Gallery tab: card grid, search bar, thumbnail-size cycle, card-click selection |
| `02__Src__AppModules/30__System__GalleryMode/Na__ProfileTools__Gallery__UiSystem__Placeholder__.js` | **DELETED** — replaced by MainUiLogic |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__UiSystem__MainUiLogic__.js` | **NEW** — Edit Profile tab: live metadata form, SVG preview, store subscription |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__UiSystem__Bridge__.js` | **NEW** — JS→Ruby save bridge + ReceiveUpdateProfileMetaResult receive handler |
| `02__Src__AppModules/32__System__EditProfileMode/Na__ProfileTools__EditProfile__MetaWriter__.rb` | **NEW** — Ruby: path-guard validation, .bak backup, JSON patch, file write, re-parse via ProfileLibrary |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__DialogManager__.rb` | Added `na_profilepathtracer_update_profile_meta` callback delegating to MetaWriter |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__Main__.rb` | Updated require_relative paths (31, 33) + added require for MetaWriter (32) |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__PluginReloader__.rb` | Updated NA_JS_SUBFOLDER_FILES to all new paths + new modules |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__TabRouter__.js` | Added `edit-profile` to NA_TAB_TO_GLOBAL; default tab changed to `gallery` |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__MainUiLogic__.js` | Populate ProfileStore from ReceiveBootstrap; subscribe to store events; added active-profile indicator helper |
| `02__Src__AppModules/31__System__ApplyProfileMode/Na__ProfileTools__ApplyProfile__UiSystem__Events__.js` | Removed naProfileSelect dropdown event wiring |
| `02__Src__AppModules/33__System__CreateProfileMode/Na__ProfileTools__CreateNewProfile__UiSystem__Controls__.js` | Removed naProfileSelect form row; replaced with read-only active-profile indicator driven by ProfileStore |
| `Na__ProfileTools__UiLayout__.html` | Tab order: Gallery (default), Apply Profile, Edit Profile, Create Profile, Settings; added Edit Profile panel; updated all script src paths |
| `03__Style__AppStylesheets/Na__ProfileTools__UiFeature__Styles__Gallery__.css` | **NEW** — Gallery toolbar, card grid (sm/md/lg), cards, chips, empty state |
| `03__Style__AppStylesheets/Na__ProfileTools__UiFeature__Styles__EditProfile__.css` | **NEW** — Edit Profile form, geo-summary bar, active-profile indicator, empty state |
| `03__Style__AppStylesheets/Na__ProfileTools__CoreUi__Styles__Index__.css` | Added @import for Gallery and EditProfile stylesheets |

### Architecture: Shared Selection Flow
```
Ruby BuildBootstrapPayload → ReceiveBootstrap → ProfileStore.SetProfiles
ProfileStore → na_profiles_changed → Gallery renders cards
Gallery card click → ProfileStore.SetSelected → na_selected_changed
na_selected_changed → EditProfile tab reloads | Apply tab indicator refreshes
EditProfile form input → ProfileStore.ApplyMetaPatch → na_profile_meta_updated
EditProfile Save → Bridge → Ruby MetaWriter (.bak + overwrite) → UpdateRecord → na_selected_changed
```

# =======================================================================================

## Session — 09-Jun-2026 | Gallery Polish Fixes

### Changes

| Path | Change |
|---|---|
| `03__Style__AppStylesheets/Na__ProfileTools__CoreUi__Styles__Index__.css` | Added `vector-effect: non-scaling-stroke` to `.naProfileLine`, `.naAxisLine`, `.naProfileOriginLine`, `.naProfileOriginPoint` — ensures consistent stroke weight across all card sizes regardless of viewBox scale |
| `02__Src__AppModules/05__Viewport__2dPreviewEngine/Na__ProfileTools__Viewport__SvgGenerator__.js` | Added `thumbnailMode` option to `Na__Svg__GenerateProfile`: uses `includeOrigin: false` + 10% proportional margin so gallery cards show a tight, centred fit regardless of how far the profile geometry sits from its origin point. Also added `margin` override to `Na__Svg__Bounds` |
| `02__Src__AppModules/30__System__GalleryMode/Na__ProfileTools__Gallery__UiSystem__CardRenderer__.js` | Pass `thumbnailMode: true` to `Na__Svg__GenerateProfile`; switched hover tooltip from `title=""` to `data-tooltip=""` for fast CSS-only reveal |
| `03__Style__AppStylesheets/Na__ProfileTools__UiFeature__Styles__Gallery__.css` | Tooltip redesigned as bottom-of-card overlay (position absolute, bottom 0) so it is never clipped by the grid's `overflow-y: auto` container; 100 ms delay, 80 ms fade |
| `02__Src__AppModules/30__System__GalleryMode/Na__ProfileTools__Gallery__UiSystem__MainUiLogic__.js` | Gallery card click navigates to **Apply Profile** tab (was incorrectly set to Edit Profile) |

# =======================================================================================

# =======================================================================================
## Profile Path Tracer - v1.1.3 - 05-Jun-2026

### Fix (critical): Closed-loop sweep shrank the profile cross-section

#### Symptom

Applying any library profile along a **closed loop** (e.g. `Interactive path picking`
around a roof perimeter) produced a sweep with the **wrong cross-section size**: a
`PRF1301...w120` half-round gutter came out **~85 mm** wide instead of `120 mm`.
Straight / open-path runs were always correct. The error was **profile-agnostic** and
applied to every profile, which made the profile library effectively unusable for loops.

#### Root cause (confirmed by math)

`Sketchup::Face#followme` sweeps the start cap face **as-is** — it does not re-orient the
cap perpendicular to the path. The closed-loop start cap was being built perpendicular to
the **corner bisector** at the start vertex, while the sweep actually travelled along the
**first edge** `V0 -> V1`. An oblique cap produces an oblique prism whose true
(perpendicular) cross-section is foreshortened by `cos(theta)`, where `theta` is the angle
between the bisector and the first edge.

At a right-angle loop corner `theta = 45 deg`, so `120 mm x cos(45) = 84.85 ~ 85 mm`,
matching the report exactly. Open paths used the outgoing edge tangent for the cap (already
perpendicular to the sweep), which is why they stayed correct.

The oblique cap came from `Na__Geometry__BuildStartFrameTangent`, which returned a
**bisector** tangent for closed loops; that frame became the cap normal in
`Na__Geometry__BuildTransformedProfileFace`. Because both the initial build and the
dynamic-regeneration path share `Na__Geometry__SweepProfileIntoGroup`, **regeneration
shrank too**.

#### Fix

Two coordinated changes inside the shared sweep so both initial build and regen are fixed:

1. **Cap perpendicular to the first edge.** `Na__Geometry__BuildStartFrameTangent` now
   always returns the outgoing (first-edge) tangent. This also corrects the preview ghost
   polyline (`Na__Geometry__BuildPreviewProfilePolyline`), which used the same frame.

2. **Midpoint-start closed-loop sweep.** A new `Na__Geometry__BuildSweepRailPlan` computes
   the follow-me rail. For closed loops it starts and ends at the **midpoint `M` of the
   first segment** (`M -> V1 -> ... -> Vn -> V0 -> M`) and builds the cap at `M`
   perpendicular to `(V1 - V0)`. Starting mid-segment is the standard robust technique:
   the start and end caps are coplanar, so they merge and the closure corner miters
   cleanly. Open paths keep the corner list as the rail and cap at the first vertex.

3. **Seam removal follows the cap plane.** `Na__Geometry__RemoveClosureSeamFaces` now takes
   a `closure_plane` hash `{ origin: M, normal: (V1 - V0), ordered_points: [...] }` from the
   rail plan (origin `M`, not `ordered_points[0]`), so the now-coplanar internal seam face
   is reliably detected and erased. It returns `0` (no-op) for open paths.

The `ordered_points` corner list is still used unchanged for the Helpers polylines and the
attribute-dictionary stamping, so regeneration stays idempotent; the midpoint exists only
on the temporary follow-me rail, which is erased afterward by
`Na__Geometry__ErasePathRailEdges`.

#### Removed (DRY)

`Na__Geometry__IncomingTangentAtIndex` and `Na__Geometry__BisectorTangent` became dead code
once the bisector branch was dropped, and were deleted.

#### Files touched (modified)

| Path | Change |
|---|---|
| `02__Src__AppModules/04__GeometryHelpers/Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | `BuildStartFrameTangent` -> first-edge tangent only; new `BuildSweepRailPlan` (midpoint start + cap frame + closure plane); `SweepProfileIntoGroup` uses the rail plan; `RemoveClosureSeamFaces` takes `closure_plane`; removed `IncomingTangentAtIndex` / `BisectorTangent`; header note |

#### Behaviour notes / scope

- Open-path behaviour is unchanged (was already correct).
- On **sloped open** runs the gutter stays full-width but tilts to be perpendicular to the
  run; making it sit upright on a slope is a separate enhancement, not this fix.
- Geometry-only change: no data-schema, profile-library, or UI changes.

#### Verification

Confirmed in SketchUp: closed loops (flat and sloped) produce a full `120 mm` cross-section
with clean mitered corners and no internal seam face; open/straight runs remain `120 mm`;
moving a Helpers edge regenerates at the correct size; verified across multiple profiles.

# =======================================================================================
## Profile Path Tracer - v1.1.2 - 12-May-2026

### Feature: Helper path tag, rail cleanup, and dynamic regeneration

#### Summary

Apply Profile generation now builds a **three-level assembly**: a parent group
`Na__ProfileTrace__<profileKey>`, a **Helpers** child containing the canonical path
polylines (tag `02__ProfilePathTracer_Helpers`, line style from DataLib `Tag__LineStyle__Config`,
edge paint from `Tag__EdgeMaterial__Config` via `Na__TagApplier`), and a **SweptSolid**
child for the Follow Me result. Attribute dictionaries stamp each trace for later
recognition (`Na__ProfilePathTracer__Info` on the parent, `Na__ProfilePathTracer__HelpersInfo`
on Helpers) with sequential IDs `NPT0001`, `NPT0002`, etc. (Outliner names may still
duplicate; identity is dictionary + `persistent_id`, not display name.)

After a successful sweep, **loose rail edges inside SweptSolid are erased**
(`Na__Geometry__ErasePathRailEdges`) so only the Helpers copy remains — no doubled
guideline fighting the mesh.

**Dynamic regeneration**: a `Sketchup::EntitiesObserver` on the Helpers group's
`entities` debounces edits (~150 ms) and calls `Na__RegenEngine__RegenerateFromHelpers`,
which rebuilds only the SweptSolid sub-group from the current helper edge chain.
`DynamicRegenEnabled` defaults to **true**; on first build, the code auto-attaches the
observer and appends ` [DynRegen]` to the parent group name. Context menu on a single
selected stamped parent: Enable/Disable Dynamic Regeneration, Regenerate Now. Settings tab:
Enable All / Disable All / Detach All Observers plus live stats (`na_profilepathtracer_dynregen_*`
callbacks). Observers are re-attached on model switch via existing `Na__Observers` AppObserver
walker; uninstall clears `Na__ObserverRegistry`.

Shared sweep logic lives in `Na__Geometry__SweepProfileIntoGroup` (used by initial build and
regen). Exporter tag lookup delegates to `Na__TagApplier` for DRY.

#### Files touched (new)

| Path | Role |
|---|---|
| `02__Src__AppModules/03__AppUtils/Na__ProfileTools__AppUtils__TagApplier__.rb` | DataLib-driven tag/layer + MTE edge paint |
| `02__Src__AppModules/02__AppData/Na__ProfileTools__AppData__DataSerializer__.rb` | Stamp/read profile-trace dictionaries, NPT IDs |
| `02__Src__AppModules/20__System__ApplyProfileAlongPath/Na__ProfileTools__RegenerationEngine__Main__.rb` | `Na__RegenEngine__RegenerateFromHelpers` |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__HelpersEntitiesObserver__.rb` | `Na__HelpersEntitiesObserver` + `Na__ObserverRegistry` |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__ContextMenuHandlers__.rb` | Right-click Enable/Disable / Regenerate Now |

#### Files touched (modified)

| Path | Change |
|---|---|
| `02__Src__AppModules/04__GeometryHelpers/Na__ProfileTools__GeometryHelpers__UnifiedOverrides__.rb` | Parent/Helpers/SweptSolid build, `SweepProfileIntoGroup`, stamp, auto dyn-regen attach, erase path rails |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__Main__.rb` | Requires: TagApplier, DataSerializer, RegenEngine, HelpersEntitiesObserver, ContextMenuHandlers |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__Observers__.rb` | Attach stamped helpers on install/model change; detach all on uninstall |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__DialogManager__.rb` | DynRegen stats / enable-all / disable-all / detach-all callbacks |
| `02__Src__AppModules/10__System__CreateNewProfile/Na__ProfileTools__CreateNewProfile__Exporter__.rb` | `@delegate` tag lookup → `Na__TagApplier` |
| `02__Src__AppModules/03__AppUtils/Na__ProfileTools__AppUtils__SettingsTab__UiLogic__.js` | Dynamic Regeneration section + stats row |
| `02__Src__AppModules/03__AppUtils/Na__ProfileTools__AppUtils__SettingsTab__Bridge__.js` | JS bridge for dyn-regen actions |

#### Note for older models

Traces created before this version may have `DynamicRegenEnabled` false in the dictionary
and no observer; use context menu **Enable Dynamic Regeneration** or Settings **Enable All**.

# =======================================================================================
## Profile Path Tracer - v1.1.1 - 12-May-2026

### Feature: Dedicated "Create Profile" Tab + UI Restructure

#### Summary

Introduced a dedicated **Create Profile** tab, separating profile creation from the
Apply Profile workflow. All profile-creation forms, validation actions, and save logic
are now consolidated in one place, making the UI significantly more intuitive.

Also added the missing `Na__EdgeColours__CanonicalIdForMaterial` method to the
`Na__EdgeColourManager` module, which was called by the Exporter but never implemented,
causing profile saves to fail with `undefined method`.

---

#### UI Changes

**New tab order:** Apply Profile | **Create Profile** | Gallery | Settings

The "Create Profile" tab runs a two-state workflow:

1. **Instruction state** — explains the three steps; shows a **Validate Selection** button.
   Clicking this calls `Bridge__ValidateForExport` which triggers Ruby-side geometry
   inspection. On success, the tab automatically transitions to the form state.
2. **Form state** — shows the Geometry Summary (face/edge/vertex count + SVG preview),
   then the Profile Details form (Name, Description, Keywords, Profile ID, Timestamp,
   Units). **Save Profile Data File** submits to Ruby. **Start Over** resets back to the
   instruction state.

The Apply Profile tab is now focused exclusively on generating extruded profiles —
the "Create New Profile" button and the hidden slide-in panel have been removed from it.

---

#### Ruby Fix: Missing `Na__EdgeColours__CanonicalIdForMaterial`

##### Problem

Saving a profile failed with:

```
Save failed: undefined method `Na__EdgeColours__CanonicalIdForMaterial'
for Na__ProfileTools__ProfilePathTracer::Na__EdgeColourManager:Module
```

`Na__Exporter__BuildMeshEdgeRecord` (line 443 of `Na__ProfileTools__CreateNewProfile__Exporter__.rb`)
called `Na__EdgeColourManager.Na__EdgeColours__CanonicalIdForMaterial` but this method
was never defined in the module.

##### Fix

Added `Na__EdgeColours__CanonicalIdForMaterial(material_name, _edge = nil)` to the
`Na__EdgeColourManager` module. It delegates to the existing `Na__EdgeColours__GetEntryByName`
and returns the entry's `MteKey` if the material name resolves to a Noble Architecture
standard edge material, otherwise `nil`.

```ruby
def self.Na__EdgeColours__CanonicalIdForMaterial(material_name, _edge = nil)
    return nil if material_name.to_s.strip.empty?
    entry = self.Na__EdgeColours__GetEntryByName(material_name.to_s)
    return nil unless entry
    mte_key = entry['MteKey'].to_s
    mte_key.empty? ? nil : mte_key
end
```

---

#### Files Touched

| Path | Change |
|---|---|
| `Na__ProfileTools__UiLayout__.html` | Added "Create Profile" tab button and panel; added script tag for new MainUiLogic |
| `02__Src__AppModules/01__AppCore/Na__ProfileTools__AppCore__TabRouter__.js` | Added `'create-profile'` → `Na__ProfileTools__CreateNewProfile__Tab` to lookup table |
| `02__Src__AppModules/10__System__CreateNewProfile/Na__ProfileTools__CreateNewProfile__UiSystem__MainUiLogic__.js` | **NEW** — Owns full Create Profile tab lifecycle and `ReceiveExportValidation` / `ReceiveSaveProfileResult` callbacks |
| `02__Src__AppModules/10__System__CreateNewProfile/Na__ProfileTools__CreateNewProfile__UiSystem__Controls__.js` | Removed "Create New Profile" button + hidden `naCreateProfilePanel` div from Apply Profile tab body |
| `02__Src__AppModules/20__System__ApplyProfileAlongPath/Na__ProfileTools__ApplyProfile__UiSystem__Events__.js` | Removed `btnCreateProfile` event wiring |
| `02__Src__AppModules/20__System__ApplyProfileAlongPath/Na__ProfileTools__ApplyProfile__UiSystem__MainUiLogic__.js` | Removed `ShowCreateProfilePanel`, `HideCreateProfilePanel`, `BuildUnifiedPreviewRecordFromPoints`, `OnCreateProfile` handler, `ReceiveExportValidation`, `ReceiveSaveProfileResult` — all moved to new module |
| `02__Src__AppModules/02__AppData/Na__ProfileTools__AppData__EdgeColourManager__.rb` | Added missing `Na__EdgeColours__CanonicalIdForMaterial` method |

# =======================================================================================
## Profile Path Tracer - v1.1.0 - 12-May-2026

### Fix: Scene Pick Profile Extraction — Broken Edge Colour Resolution

#### Problem

Selecting a Group/Component face via the **Scene Pick** workflow (`Profile Source → Scene Pick
(Group/Component Face)` → **Pick Scene Profile** button) always failed with:

```
Scene profile extraction failed: undefined method `Na__Exporter__ResolveEdgeColourHex'
for Na__ProfileTools__ProfilePathTracer::Na__ProfileExporter:Module
```

`Na__SceneProfileRegistry__ExtractUnifiedGeometry` was manually building mesh edge records
inline and calling `Na__ProfileExporter.Na__Exporter__ResolveEdgeColourHex` — a method that
was never defined anywhere on `Na__ProfileExporter`.

#### Root Cause

The inline edge-record block was duplicating logic that already lives in
`Na__Exporter__BuildMeshEdgeRecord` and referenced a non-existent method name (missing
`Fallback` suffix, or stale from a prior API rename). Because the exception was rescued in
`Na__SceneProfileRegistry__SetFromEntity`, every scene pick silently returned the error
string rather than the extracted profile.

#### Fix

Replaced the 15-line inline block in `Na__SceneProfileRegistry__ExtractUnifiedGeometry`
(lines 264–278) with a single delegation call to the canonical exporter helper:

```ruby
# Before (broken)
material_name = edge.material ? edge.material.display_name.to_s : ''
colour_id = Na__ProfileExporter.Na__Exporter__ResolveEdgeColourId(material_name)
colour_hex = Na__ProfileExporter.Na__Exporter__ResolveEdgeColourHex(edge, colour_id)
mesh_edges << {
    'EdgeId' => edge_id,
    ...
    'EdgeColourHex' => colour_hex
}

# After (fixed — DRY delegation)
mesh_edges << Na__ProfileExporter.Na__Exporter__BuildMeshEdgeRecord(edge, edge_id, start_vertex_id, end_vertex_id)
```

`Na__Exporter__BuildMeshEdgeRecord` applies the full colour resolution chain used by the
library export path:
1. `Na__EdgeColourManager.Na__EdgeColours__CanonicalIdForMaterial` when `Na__EdgeColourManager`
   is available (correct colour ID + hex from the centralised edge-colour library).
2. `Na__Exporter__ResolveEdgeColourHexFallback` + edge material colour when the manager is
   absent.
3. `NA_DEFAULT_EDGE_HEX` (`#666666`) as a final safe fallback.

Scene-picked profiles now carry edge colours, soft/smooth flags, and hidden/shadow state
that are byte-for-byte identical to profiles produced via the full Create Profile editor,
satisfying the single-source-of-truth requirement.

#### Files Touched

| Path | Change |
|---|---|
| `02__Src__AppModules/20__System__ApplyProfileAlongPath/Na__ProfileTools__ApplyProfile__SceneProfileRegistry__.rb` | Replaced broken inline mesh-edge block with `Na__Exporter__BuildMeshEdgeRecord` delegation |

# ===============================================================================

# END OF DEVLOG
