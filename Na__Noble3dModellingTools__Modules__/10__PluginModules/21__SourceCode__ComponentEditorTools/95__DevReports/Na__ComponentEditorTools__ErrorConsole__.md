# Na Component Editor Tools: Gallery Upgrade, Error Console

Written by `VALIDATOR__GalleryUpgrade__QualityControl` only. Newest first. Only Adam waives a FAIL; UNVERIFIABLE counts as FAIL.

Run: `python 95__DevReports\Na__ComponentEditorTools__DevReports__ValidatorGate__.py` (V1 to V4), or with `v1`, `v2`, `v3`, `v4`, `v5`, `v6`. `--final` makes a missing icon or card a FAIL.

## Log

- 10-Dec 12:46 | V1 to V6 | **FINAL run on the finished code** (MANAGER: no more plugin code) | V1 to V5 PASS, V6 one FAIL | The only open FAIL is standards_unit.rb.test ("32 real material recipes loaded"), which predates the job. It stands until fixed or Adam waives it. Not run: advanced_integration (needs live SketchUp). Nothing was tried inside SketchUp.
- 10-Dec 12:42 | V2 (`--final`), V3 | LandingCards re-release after rename | PASS | 53 cards, 101 copies identical, longest path 235.
- 10-Dec 12:41 | V5 | page after the folder rename (board P4) | PASS, **12:34 path-length FAIL CLOSED** | every landing picture loads, no card falls back, no failed file loads, no JavaScript errors; header and Settings buttons now carry icons.
- 10-Dec 12:41 | V1 to V4 (`--final`), path length | all | PASS | 48 icons, 53 cards, 101 copies, 34 literal icon ids all have files, longest path 235.
- 10-Dec 12:41 | V6 | all suites | PASS except the pre-existing standards_unit | no change from the baseline.
- 10-Dec 12:40 | V1, V2, V3, path length | moved folders UiIcons__DialogIcons and UiIcons__GalleryCards | PASS | 48 icons, 53 cards, 101 copies identical, longest of 120 loaded paths is 235. The 12:34 FAIL closes only when V5 passes: the code still points at the old folders.
- 10-Dec 12:35 | V2 `--final`, V3 | LandingCards M3, all 53 cards | drawings and copies PASS; path length **FAIL (still open)** | 20 card paths over 259 characters.
- 10-Dec 12:34 | V5 | page release | **FAIL (open)** | 20 of 53 card files have a path of 260 to 274 characters, over Windows' 259: they never load. 18 landing cards show the Generic picture; 17 different files fail. Owner: MANAGER (names and folder), LandingCards told. Longest: InteriorFurnishings__CurtainsAndBlinds (274).
- 10-Dec 12:34 | V5 | page release, everything else | PASS | 40 checks: 540 shown and 231 2D hidden, 771 with 2D on, Bathroom Fixtures 142 / 212, every card and folder count, filters open and close, search, Home, People, placing, context menu, all tabs, icons inline, no JavaScript errors. Screenshots in C:\t\cegate.
- 10-Dec 12:32 | V6 | after page release | PASS except the pre-existing standards_unit | same counts as the baseline.
- 10-Dec 12:32 | V4 | page release | PASS | 14 JS, 29 Ruby compile, lint clean on DialogManager and PathResolver, all 13 literal icon ids have files.
- 10-Dec 12:32 | V1, V2, V3 (`--final`) | full sets | PASS | 48 icons, 53 cards, 101 of 101 copies identical.
- 10-Dec 12:26 | V2, V3 | LandingCards M2 release (33 cards in all) | PASS | 33 of 33 delivered cards pass; copies identical.
- 10-Dec 12:26 | V2, V3 | 3 redrawn cards (OutdoorLounge, Storage, Cresting) | PASS | still in format and identical to their copies.
- 10-Dec 12:24 | V2 | 20 more cards on disk (5 Fixtures, 9 Furniture, 6 Vale) | PASS | 33 of 53 cards now pass; 20 not yet delivered.
- 10-Dec 12:24 | V3 | icons and cards | PASS | 81 of 81 byte-identical to their 20-Series copy.
- 10-Dec 12:14 | V2 | LandingCards M1, 13 cards (All, Generic, 11 Building) | PASS | all 13 parse, 1024 viewBox, nothing forbidden, under 8 KB.
- 10-Dec 12:14 | V3 | LandingCards M1 and the icons | PASS | 61 of 61 byte-identical to their 20-Series copy.
- 10-Dec 12:11 | V1 | ButtonIcons release, 48 icons (`--final`) | PASS | 48 files, all contract ids, frozen format.
- 10-Dec 12:11 | V3 | ButtonIcons release | PASS | 48 of 48 byte-identical in 2026-12-10__ComponentEditorTools__DialogIcons.
- 10-Dec 12:11 | V2 | cards | WAIT | none delivered yet. The contract says 54 card ids but section 4 lists 53; the gate checks the 53.
- 10-Dec 12:11 | V3 | 48 icons | PASS (early look, not yet released) | 48 of 48 byte-identical to their 20-Series copy.
- 10-Dec 12:11 | V1 | 48 icons | PASS (early look, not yet released) | all 48 contract ids present and in the frozen format.
- 10-Dec 12:11 | V6 | BASELINE standards_unit.rb.test | FAIL, PRE-EXISTING | "32 real material recipes loaded": the shared materials file changed before this job (the module DEVLOG already records it).
- 10-Dec 12:11 | V6 | BASELINE standards_ui.test.js | PASS | 16 assertions, run in headless Edge because jsdom is not installed on this PC.
- 10-Dec 12:11 | V6 | BASELINE syntax, advanced_unit, placement_unit, mcp_operations_unit, detail_library_unit, placement_bridge | PASS | 29 files; 31; 95/95; 102/102; 34/34; 7/7.
- 10-Dec 12:11 | V6 | advanced_integration.rb.test | NOT RUN | needs a live SketchUp process, which this job forbids; it did not run offline before the job either.
- 10-Dec 12:10 | V4 | BASELINE su_lint.py, code before the job (commit 63b03a3c) | PASS | 29 Ruby files, 0 errors, 0 warnings.
- 10-Dec 12:10 | V4 | node --check (11 JS), su_ruby syntax (29 .rb), su_lint on DialogManager and PathResolver | PASS | the MANAGER had already started editing those two .rb files.
