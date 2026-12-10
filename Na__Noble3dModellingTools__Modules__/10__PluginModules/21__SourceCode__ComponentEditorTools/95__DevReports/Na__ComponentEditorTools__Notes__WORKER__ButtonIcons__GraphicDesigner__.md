# Notes: WORKER__ButtonIcons__GraphicDesigner

## M4, 12:40, 10-Dec-2026: icon folder shortened (260-character path limit)

1. **Done:** `MOD\UiIcons__DialogIcons__ComponentEditorTools` renamed with `mv` to `MOD\UiIcons__DialogIcons` (file names
   unchanged); `gen.py` now writes there. Older notes below still name the old folder.
2. **Checked:** md5 of all 48 before the move equals the rerun's output (byte-identical); the old path does not exist
   after the rerun; 48 files; the 20-Series copy still `diff -r` identical; longest icon path now 232 characters (was 254).
3. **Next:** fixes only.

## M3, 12:32, 10-Dec-2026: icons wired into the script-made buttons (board P3)

1. **Done:** the MANAGER's map, in four files I own for this job only:
   - `Tab__Index__.js`: Edit/Close (icon follows the state), Insert (InsertAtCursor), Open (OpenFile), Copy Path
     (CopyFilePath), Advanced, both saves (SaveFile), Add Field (Add), the field cross (Delete, icon-only, fallback the
     cross, title and aria-label "Remove this field"), Show / Hide Attributes (Attributes).
   - `Tab__Settings__.js`: the three crosses (Delete, icon-only; title and aria-label "Remove block for <name>",
     "Remove alias for <folder>", "Remove type <type>"), Save (SaveFile), Remove Category (Delete), Add Type (Add).
   - `GeometryClipboard__.js`: Copied and Failed and the restore change only the words (SetButtonLabel), icon kept.
   - `UiBridge__.js`: the monitor button gets MonitorSelection or MonitorSelectionOff with its existing labels.
   Each file has a local guard helper (`na_set_btn`, or `na_btn_words` / `na_btn_say`): it calls the UiIcons helper
   when it exists, else the old textContent line.
2. **Checked:** `node --check` on all four: OK. Grep for `textContent` or `innerHTML` writes on buttons: one left, the
   UiBridge monitor fallback branch (intended). No class lines changed. Not checked in a page boot (the MANAGER's drive).
3. **Next:** fixes only.

## M1 + M2, 12:11, 10-Dec-2026: all 48 icons released

1. **Done:** all 48 `Icon__ComponentEditor__<Id>__.svg` (contract section 3) in
   `MOD\UiIcons__DialogIcons__ComponentEditorTools\`, frozen root (1024, stroke 80, `#172b3a`, round caps and joins).
   20-Series copy: `D:\08__Cloud__Repo__AgentSkills__Private\09-vector-graphic-artist\10__SvgFiles__Converted\20__Outputs__New__OutputsAfter__20-Series\2026-12-10__ComponentEditorTools__DialogIcons\`.
   Generator (the one source; rerun to rebuild both copies and the sheet):
   `D:\08__Cloud__Repo__AgentSkills__Private\09-vector-graphic-artist\10__SvgFiles__Converted\01__ProductionFiles\Icon__ComponentEditor__.generator\gen.py`.
2. **Checked:** both folders 48 files, `diff -r` identical; `lint_svg.py` clean (no warnings after per-element caps);
   my own frozen-format check (allowed elements only, no id/class/style, ink `#172b3a` or `none`, no prolog or
   comments): 0 fails; looked at every icon at 112 px and a 16 px nearest-neighbour zoom. Contact sheet (16, 20 px navy
   on white, 16, 20 px white on `#2f77d5`, 64 px): `MOD\95__DevReports\Na__ComponentEditorTools__DevReports__ButtonIcons__ContactSheet__.png`.
3. **Next:** M3, fixes from the VALIDATOR or the MANAGER.

**Decisions and reuse:**
- Reused AgentOutliner glyphs verbatim: `ReloadLibrary` (Refresh), `Settings`, `Tags` (Tag), `Edit`, `CollapseAll`,
  `Advanced` (Configure sliders, so `Filters` is the funnel and the two never look alike).
- Children repeat `stroke-linecap`/`stroke-linejoin` (as the AgentOutliner files do): the lint asks for it; the root is
  exactly the contract's.
- Solid dots (`fill="#172b3a" stroke="none"`): `Index` bullets, `Overview` i-dot, `Thumbnail` sun, `Advanced` knobs,
  eye pupils, `GeneratePreview` pupil, `Materials` paint dots.
- **Deviation:** `ReloadPlugin` is a plug only; a plug inside circular arrows did not read at 16 px. Default kept; say if
  you want arrows added.
- `MonitorSelectionOff` drops the pointer and strikes the eye; `MonitorSelection` is the eye with a small pointer.
- `UpdateComponent` is the Refresh ring with a box inside (so it differs from `ReloadLibrary`).
