# WORKER__ImageViewerIcons__GraphicDesigner: Notes

Session `local_53f00c73-1f9a-432e-b05a-d4018047cf2c`. Piece D of the contract: four house icons.

## 1. Hand-Back · 10:42 · 11-Dec-2026

- **Done:** the four frozen names, in `<IC>\UiIcons__MenuIcons__ImageViewer\`:
  1. `Icon__ImageViewer__CaptureViewport__.svg`: four capture corners on the Fit icon's frame outline round an iso
     cube, with a short pen wave under it like a signature (the home-row Capture tile).
  2. `Icon__ImageViewer__GalleryPhotos__.svg`: the frame with hills and a sun dot (the Photos tab).
  3. `Icon__ImageViewer__GalleryCaptures__.svg`: the frame holding the cube and the same pen wave (the Captures tab).
  4. `Icon__ImageViewer__SendToNotepad__.svg`: a portrait page with three text lines, open at its top right, an
     arrow going in (the family of the Notepad's `ButtonFetchImage`).
- **Format, matching the viewer's set exactly:** 1024 artboard, `stroke="#172b3a"`, stroke 60, round caps and joins
  on every element, `fill="none"` on the root; the one dot (the sun) is `fill="#172b3a" stroke="none"`, which the
  dialog's CSS (`.naImageViewer__TileIcon svg [fill="#172b3a"]`) turns to `currentColor`, as for CountPoints. No
  ids, no styles, no `currentColor` in the files.
- **Checked:** the skill's `lint_svg.py --profile app-icon`: clean but for the stroke weight warning, which the set's
  own Markup icon gives too (60 is the viewer's bold list weight; the set outranks the table). Minimum gap between
  parts 64 to 84 (over one stroke) after two moves of the pen wave, which first touched the cube and then the frame.
  Coverage 17.7 to 26.6%. The plugin copies and the skill copies are byte-identical (`cmp`). Longest path 228
  characters.
- **Proof:** a contact sheet at 16, 20, 24 and 48 px, normal (white) and hover (`#f0f5ff`, `#2f77d5` edge), beside
  Markup, Fit, Delete and View; and the home row at 200% (Folder, View, Measure, Markup, Capture on hover), the two
  tabs (Captures on) and a Send to Notepad button. Both in the skill copy folder below.
- **Files:**
  - generator: `D:\08__Cloud__Repo__AgentSkills__Private\09-vector-graphic-artist\10__SvgFiles__Converted\01__ProductionFiles\Icon__ImageViewerCapture__.generator\gen.py`
    (writes both copies and both proofs; rerun it after any tweak);
  - skill copy and proofs: `...\10__SvgFiles__Converted\20__Outputs__New__OutputsAfter__20-Series\2026-12-11__ImageViewer__CaptureIcons\`.
- **For A:** use them as `{{ICON:Icon__ImageViewer__CaptureViewport__}}` and so on. At 16 to 18 px inside a tab or a
  `naImageViewer__Btn`, give the `svg` a width and height and `stroke: currentColor`, as the tile CSS does, or it draws
  at 1024 in navy.

## 2. Lessons (for the MANAGER to file)

1. The viewer's set is the bold list style (stroke 60), not the house 34 or the Notepad's 80: read the set before
   the skill's table, as the skill says, and expect the lint's weight warning.
2. A small accent (the pen wave) placed beside a main shape at 1024 looked clear at 48 px but touched it at 256: run
   the lint's near-touch check and look at 256 px before the contact sheet, not after.

## 3. Clip Icon · 13:27 · 11-Dec-2026

- **Done:** `Icon__ImageViewer__ClipView__.svg` in `UiIcons__MenuIcons__ImageViewer\`, for the Clip button and its
  menu item "Clip View to Captures": the Capture icon's four viewfinder corners with the classic crop mark inside
  (two crossing L shapes round a 224 square, centred). Picked from three drafts (crop mark alone; corners with a
  smaller clipped frame); this one stays in the Capture family and reads as a crop at 16 px.
- **Not wired in:** A does that. Until A's page uses it, `photo_info.rb.test` fails on this file (board post 4).
- **Checked:** lint clean but for the set's stroke-60 warning; minimum gap 131; coverage 15.0%; plugin and skill
  copies byte-identical; path 221 characters. The four earlier icons came out byte-identical when regenerated (the
  viewfinder corners are now one shared constant in the generator). The folder holds the 27 original icons and my
  five, nothing else (my 10:44 note to the MANAGER said 28 originals: a miscount).
- **Proof:** the contact sheet gains a ClipView row; the 200% mock-up gains the Photos bottom bar's Capture New and
  Clip buttons (Clip on hover). Same folder and file names as before.
