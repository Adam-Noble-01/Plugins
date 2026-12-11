# Image Viewer 0.9.56: VALIDATOR Error Console

Written only by `VALIDATOR__ImageViewerMarkup__QualityControl`. Newest first. FAIL stands until its owner fixes it or Adam waives it; UNVERIFIABLE counts as FAIL.

| Time | Check | Owner | Result | Evidence |
|---|---|---|---|---|
| 14:49 | FINAL V7 version entry CLOSED | MANAGER | PASS | Exactly one 0.9.56 heading in the plugin DEVLOG (line 42), between 0.9.57 and 0.9.55; its suite and fault counts match this sweep. No open FAIL; V2 Ruby 3.4 syntax stays UNVERIFIABLE for Adam |
| 14:49 | FINAL V1-V3 | all | PASS | No baseline file removed, 40 new files well named, longest path 228; 16/16 Ruby files compile on 3.2.2, lint 0 errors 0 warnings, every changed JS and JSON parses; page boots in Edge with no placeholder left and no error |
| 14:49 | FINAL V4/V5 suites | all | PASS | 35 suites on a private copy: 2,291 passed, 0 failed; Notepad ImageLink 78/0; clipboard stubbed in every page, no test reaches the native Windows path; the module's 120 files unchanged from sweep start (14:14) to 14:48 |
| 14:49 | FINAL planted faults | A,B,C | PASS | 243 of 243 caught: vector 38, markup 64, capture with menu and Clip 141 |
| 14:49 | FINAL V6 ownership | all | PASS | NA-JOB blocks in place. The Notepad hashes differ from baseline through the Notepad's own releases 1.0.6 to 1.0.8; no file there names a WORKER of this job |
| 14:49 | FINAL V7 interfaces | A,B,C | PASS | Markup slot and registerTool, capture key helper, Forget and Copy in all four stores, onImageForgotten, keys A (Annotation), M (Markup), G (Polygon), T left to Perspective |
| 14:49 | FINAL V7 version entry | MANAGER | FAIL | 14:48: the plugin DEVLOG has headings 0.9.57 and 0.9.55 but none for 0.9.56, the entry contract section 2 gives the MANAGER |
| 14:49 | FINAL V2 Ruby 3.4 syntax | Adam to rule | UNVERIFIABLE | SketchUp 2027's Ruby DLL does not boot outside SketchUp; stands until Adam waives it |
| 13:31 | V4/V5 A M6 | A | PASS | Clip: new tests screened (page clipboard stubbed, no native Windows path), 35 suites on a snapshot: all pass except photo_info 76/1, the new ClipView icon (arrived 13:27) not yet wired, due in M7. capture_new_markup 35/0, capture_flight.rb 129/0, clip.ui 29/0, capture_store 145/0; gate: names, boot, lint, JS and JSON clean. The only gate FAILs are the standing Ruby 3.4 UNVERIFIABLE and the Notepad hashes, changed by the Notepad's own team |
| 12:36 | V5 clipboard FAIL of 12:18 CLOSED | A | PASS | 12:36: the shared harness puts a clipboard stub first in every assembled page and open() stops without it; card_menu.ui 57/57 checks the stub and that Copy Path landed in its record; perspective.ui (own browser, uses assemble) 31/31 |
| 12:20 | V4 B M4 + A M5 | B, A | PASS | 12:20 copy with the clipboard stubbed in my copy of the harness: 31 suites all green (card_menu 55, capture_new 86, markup_annotation 93, markup 122, capture_store.rb 107, capture_dialog.rb 94, markup_persistence.rb 132, vector_persistence.rb 75, toolbar 208). CaptureFlight tests left out: not released. The card_menu V5 FAIL above still stands |
| 12:17 | V5 A M5 card_menu test | A | FAIL | tests/card_menu.ui.test.js line 142 chooses Copy Path, which runs a real document.execCommand('copy') (UiBridge line 640) that the test does not stub: it could overwrite Adam's clipboard (contract 6.4). Not run by me in the live form; A and the MANAGER told |
| 12:05 | V4/V5 B M3 | B | PASS | 12:05 copy: markup_annotation 92/92 (new, read first: page only), markup 122, markup_looks 42, markup_registry 31, markup_persistence.rb 131, toolbar 208, notepad_link 30, vector 69, vector_bake 50. A's M5 not judged: its note has no status yet and A is already adding CaptureFlight files |
| 11:32 | V4 A M4 + C post-10 fix | A, C | PASS | 11:32 copy: capture_gallery 59, capture_store.rb 86, capture_dialog.rb 48, tool_state_persistence.rb 50 (old line 105 NameError fixed), vector 69, vector_bake 50, vector_persistence.rb 64, toolbar 208, notepad_link 30, tool_state_persist 20, all green. Markup suites not run: B is mid-M3 |
| 11:23 | V4 markup.ui FAIL of 10:57 CLOSED | B | PASS | 11:22 copy: markup.ui 122/122, markup_registry 31/31, markup_persistence.rb 99/99, capture_store.rb 86/86. The baseline 'the pen is solid' check keeps its colour limits and now samples a straight run, not the eased corner |
| 11:23 | V4/V5 B M2 | B | PASS | markup_looks 39/39 (new, read first: page only). All 28 suites green |
| 11:23 | V4/V5 A M3 | A | PASS | capture_gallery 57/57, capture_dialog.rb 48/48 (new; read first: temp cache, a double for the Notepad's ImageLink), toolbar 208, notepad_link 30; real capture cache folder still not created |
| 11:23 | V1/V2/V3/V6 gate | all | PASS | 11:23 live: 22 new files well named, longest path 228, 10 Ruby files compile on 3.2.2, no new lint hit, page boots with no errors or placeholders, Notepad 128 files unchanged, no other module changed (Ruby 3.4 syntax stays UNVERIFIABLE as at 10:57) |
| 11:02 | V4/V5/V6/V7 C M3 hand-back | C | PASS | 11:02 copy: vector 69/69, vector_bake 35/35, vector_persistence.rb 58/58, markup_registry 28/28 (that half of the 10:57 FAIL is fixed), notepad_link 30, toolbar 208, capture_gallery 28. Test read first: no clipboard or user files. Shared files: C's edits are inside its NA-JOB blocks |
| 11:02 | V4 markup.ui (still open from 10:57) | B | FAIL | 11:02 copy: markup.ui 115/121 and markup_persistence.rb 89/91 while B is mid-M2; re-check at B's hand-back. capture_store's 2 key checks still wait for B's line |
| 11:01 | V4/V5 A M2 | A | PASS | 10:58 snapshot in a plugin-shaped temp copy: capture_store.rb 75 passed, 2 failed (both wait for B's key line in MarkupPersistence: re-check at B's M2, still open), capture_gallery 28/28. Test read first: cache redirected to a temp folder; the real 90__AppCache capture folder was not created. 12 Ruby files compile on 3.2.2; only lint error is the pre-existing one (ToolStatePersistence line 105). All other suites at baseline or above except markup/registry (B mid-edit, not judged) |
| 10:56 | V4 C M2 regression | C (cause), B (owns the tests) | FAIL | 10:53 snapshot: markup.ui 108/113 and markup_registry 27/28. With VectorTool__.js emptied: 112/113 and 28/28. Failing: 'compact pill' (263 wide), button list now has naImageViewer_markupPolygon, 'test spot is plain sky' reads [253,254,255] (looks like the wider pill covering it, not proven) and 'highlighter tints' after it; registry 'pill tool claiming by its own name': C's owner 'vector' is the same name as the test's dummy tool id 'vector' |
| 10:56 | V2 Ruby 3.4 syntax | team (tool limit) | UNVERIFIABLE | SketchUp 2027's Ruby DLL does not boot embedded: su_ruby.py --sketchup 2027 exits 1, and my own ruby_init boot dies the same way. All 8 files compile under 2026's Ruby 3.2.2; lint has no new hit (including no Ruby 3.4-only 'it') |
| 10:56 | V4/V5/V7 C M2 own work | C | PASS | vector.ui 69/69, vector_persistence.rb 56/56 (read first: FakeModel and tests/out only); node --check, JSON, lint clean; page boots in Edge with no errors; VectorPersistence Forget, key g, onImageForgotten wired; NA-JOB blocks marked in DialogManager, Loader, Styles, UiLayout, harness |
| 10:56 | V4/V5 A M1 | A | PASS | 10:53 snapshot (A already into M2): capture_gallery 26/26, toolbar 208, thumbs_fold 15, perspective 31, notepad_link 30, photo_info 72/72 (D's icons now all used). Dimension and ToolState Forget methods present. All other suites at or above baseline counts, none failing beyond the markup ones above |
| 10:56 | V1/V3/V6 gate | all | PASS | Live 10:56: names good (the .json is house-named), longest path 228, page boots with no placeholder left, Notepad 128 files unchanged, no other module changed |
| 10:49 | V4/V5/V7 B M1 | B | PASS | On a 10:48 snapshot with C's unfinished VectorTool__.js emptied: markup_registry 28/28, markup 112/113 (known only); toolbar 208/208, notepad_link 30/30 with it in. node --check clean. Slot at UiLayout line 146 as contract 4.2; registerTool, open, close, inspect exported. Test read first: page only, no clipboard or user files. Note, not yet a FAIL (C not handed back): with C's tool in the page markup is 108/113 (pill order and width, test spot reads white [253,254,255], highlighter tint) and markup_registry 26/28 (order, registry list); to be green at C's hand-back |
| 10:42 | V1/V2/V5 D hand-back | D | PASS | 4 icons: names as contract, XML parses, 1024 viewBox, no ids or scripts, longest path 228, byte-identical to the skill copy. No suite of D's own. photo_info.rb.test needs them wired by A (checked at A's hand-back) |
| 10:42 | V1-V3, V6 gate trial | all | PASS | ValidatorGate: names, lint (no new hit), page boots in headless Edge with no errors, no placeholder left, Notepad 128 files unchanged (taken mid-edit, re-run at each hand-back) |
| 10:41 | V0 Notepad | team | PASS | SHA-256 of 128 files in Na__SketchUpNotepad__Modules__ (not 90__UserData__UserFiles) recorded 10:38, re-checked 10:41 unchanged; list in the appendix |
| 10:41 | V0 baseline | all | PASS | 20 suites on a snapshot of the module taken 10:38: 1,109 passed, 1 failed (the known markup 'the pen is solid' [58,71,84]) |

## V0 Baseline Counts (snapshot 10:38, run 10:40 to 10:41, Chrome headless, playwright-core 1.63.0 from Python's driver)

| Suite | Passed | Failed |
|---|---|---|
| count_tool.test | 28 | 0 |
| count_tool.ui.test | 121 | 0 |
| dimension_persistence.rb.test | 38 | 0 |
| dimensioned_save.rb.test | 19 | 0 |
| markup.ui.test | 112 | 1 |
| markup_persistence.rb.test | 88 | 0 |
| measure_edit.ui.test | 55 | 0 |
| measure_options.ui.test | 51 | 0 |
| measure_persist.ui.test | 21 | 0 |
| notepad_link.ui.test | 30 | 0 |
| perspective.ui.test | 31 | 0 |
| perspective_guides.test | 15 | 0 |
| perspective_guides.ui.test | 37 | 0 |
| perspective_solver.test | 79 | 0 |
| photo_info.rb.test | 65 | 0 |
| protractor.ui.test | 32 | 0 |
| thumbs_fold.ui.test | 15 | 0 |
| tool_state_persist.ui.test | 20 | 0 |
| tool_state_persistence.rb.test | 44 | 0 |
| toolbar.ui.test | 208 | 0 |

## Appendix: Notepad SHA-256 at Baseline

```
4f67d10530d8422a1243c5400942a8c089e1fa4963cb67a2a74ec090ada82369 *./00__Archive/Na__SketchUpNotepad__ModelPersistent__Main__.RedundantScript
990f4cefb29ef735ab965eb93c401cf928a75d4c587071ea89386d9094402ebb *./01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__ButtonFetchImage__.svg
c74d633ac9b71d1fcbd1a470cdbabf4133764b523c99ada24beb3f4506eb9fc5 *./01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__ButtonSave__.svg
f771d542901d64a488f6f6cc4f8775ce8c91f930e00f207281253da382e98402 *./01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardAsset__.svg
c2853a7cee598d852dd3e933d50a6fd51aa4af6970a0a1eb72f48158353ee6cf *./01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardCamera__.svg
467d7fb274afbf4c875346d50c39625799e7ef7e7d6b9483761c8ae96af80121 *./01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardImage__.svg
8b5b720069e0f172cf24cfcce69dcc14fa955d2d622579d1e1bb0b71fb442ce6 *./01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardObjects__.svg
046ef32b99e8b67696e7a1e937196cb90a2baa1024a840affa18150f597b8c01 *./02__Src__AppModules/01__AppCore/Na__SketchUpNotepad__AppCore__DialogManager__.rb
7f11d8c9f481fdf68fa03178bd90d577dfbe5146ceaee6d08bddfc10a4b421f8 *./02__Src__AppModules/01__AppCore/Na__SketchUpNotepad__AppCore__Main__.rb
2fa27827e5163129bafac22e346e7a8f7d7d31c34b7891a98bf3bf3a74606fee *./02__Src__AppModules/01__AppCore/Na__SketchUpNotepad__AppCore__ModelNotes__.rb
34016b0ceb35b8ef500d41831db4e167ce71084b4498cb8beb8d5586045e1cfb *./02__Src__AppModules/02__AppData/Na__SketchUpNotepad__AppData__Constants__.rb
4feb2df86d24734f7e8cba38e124ad6e209ca6883d0dbaabb8a4b9563aa71425 *./02__Src__AppModules/03__AppUtils/Na__SketchUpNotepad__AppUtils__ClipboardRunner__.ps1
21309cfcfcb9db5278200830d5af6f5a1606546d639de86fa745d53e9db76fe9 *./02__Src__AppModules/03__AppUtils/Na__SketchUpNotepad__AppUtils__Clipboard__.rb
592314239e29ee55951538b2c5b8a24e497282312e036b9b941e6729e5e129b9 *./02__Src__AppModules/03__AppUtils/Na__SketchUpNotepad__AppUtils__JsonHouseStyle__.rb
15bf177c44b4750eb6024eb824a67b4761942acad1bbe4e1439f8eac9e56590b *./02__Src__AppModules/10__Core__Editor/Na__SketchUpNotepad__Editor__Bridge__.js
f2ca33f00078c340ba7ea13a41c43c7e83cd4204f9d435680a6b524a3bc91fa9 *./02__Src__AppModules/10__Core__Editor/Na__SketchUpNotepad__Editor__Cards__.js
76ccf2976382ce3bf51fad7c04a7255c3344e65ff4f7c917b86b68108db8e2ac *./02__Src__AppModules/10__Core__Editor/Na__SketchUpNotepad__Editor__Main__.js
e7ed89a87e5c40efc9830ce4995613ee2397abedc7f4d14738900953c45af841 *./02__Src__AppModules/10__Core__Editor/Na__SketchUpNotepad__Editor__Tabs__.js
27edcef251b09f21ffeb33dcf771aa291eb8a663a3ae45a309d0549c33cd8930 *./02__Src__AppModules/10__Core__Editor/Na__SketchUpNotepad__Editor__TextRules__.js
2040ed85279dfdaa29e846427cd50210084c8eff58a2c2536aded81da109c359 *./02__Src__AppModules/20__System__SpellCheck/Na__SketchUpNotepad__SpellCheck__ContextMenu__.js
67b795e5f36815d024d385a81b59bb06b4c08acfe3a3e6a9f192a9e61ea7ec3d *./02__Src__AppModules/20__System__SpellCheck/Na__SketchUpNotepad__SpellCheck__Engine__.js
bbefe6e0cb5631f1e3078f380feb0847d4a03b059b0185d7d81d335d7504ed63 *./02__Src__AppModules/20__System__SpellCheck/Na__SketchUpNotepad__SpellCheck__Main__.rb
d5586d6f6b9888524cec9e0cefba3f9be8b5d9a82724e09cd7e69989252b2b57 *./02__Src__AppModules/30__System__ImageStore/Na__SketchUpNotepad__ImageStore__Config__.json
1cb31d4a6bf6c8fadefaec69ea21692d75691e7ac32f8bd36c03d683a6b8d87f *./02__Src__AppModules/30__System__ImageStore/Na__SketchUpNotepad__ImageStore__Encoder__.rb
2f44fec0b2549409c889c9937906a83e8b1b58965dc74680dce53ec0aad35f06 *./02__Src__AppModules/30__System__ImageStore/Na__SketchUpNotepad__ImageStore__ImagesTab__.js
899c59b16257018fc933d64cc87090bafd7526165c78b3193d394b3416f295d9 *./02__Src__AppModules/30__System__ImageStore/Na__SketchUpNotepad__ImageStore__Main__.rb
6f46b5bedf7d94ad17b17c7bc906948987d6ec99dc081afb7492f444bf2b1260 *./02__Src__AppModules/30__System__ImageStore/Na__SketchUpNotepad__ImageStore__Paste__.js
7d2c4e97fdf582a231a934734e3cd8b3999f620bb530a3e800a9b64205109f77 *./02__Src__AppModules/40__System__MarkdownRender/Na__SketchUpNotepad__MarkdownRender__Main__.js
f9d0664c443616ceec7a3b25b1a57cf70c124612c15e6a2bf2069590c53df172 *./02__Src__AppModules/50__System__ViewAndShare/Na__SketchUpNotepad__ViewAndShare__Main__.rb
9a122a3f8b2c3bc25471665191fbab006b1fd76e71c6a933d05ad44f14173d9f *./02__Src__AppModules/50__System__ViewAndShare/Na__SketchUpNotepad__ViewAndShare__ShareTab__.js
4d3ec828c3a5543451498a313a3fb07573192636dd440fa3a1f8eb72db4accc6 *./02__Src__AppModules/60__System__AgentCapture/Na__SketchUpNotepad__AgentCapture__Buttons__.js
8ff1676f21d639971045d8c6d786fb3bacd4af0114e2dcb69ed602c8575d72f3 *./02__Src__AppModules/60__System__AgentCapture/Na__SketchUpNotepad__AgentCapture__Main__.rb
67c6537b91da774975501d41892b97443d7e1ce644f4784b7701b10acd4f1a74 *./02__Src__AppModules/70__System__BlockViewer/Na__SketchUpNotepad__BlockViewer__Main__.js
2aace94bf86b4fe09cc66949171fd6d8cb492559ec0406b3b999a66e3f720730 *./02__Src__AppModules/80__System__LibraryAsset/Na__SketchUpNotepad__LibraryAsset__Main__.js
b5d24b0b951a8135a160d0caeec6dfb78c5d2de10fe6fcc614ea3ea32a6b6b09 *./02__Src__AppModules/80__System__LibraryAsset/Na__SketchUpNotepad__LibraryAsset__Main__.rb
97cbb016ec73f36c0425cdee3accee876307946c77b7b9e3f74532c91ca8ded1 *./02__Src__AppModules/90__System__ImageLink/Na__SketchUpNotepad__ImageLink__Main__.js
99cd74cdd9ba3ca41f4859d195f0b0fa921f7f0eaa0ee5b6eaf6cf3b97b62e99 *./02__Src__AppModules/90__System__ImageLink/Na__SketchUpNotepad__ImageLink__Main__.rb
446f4755f8294047453592a27f9ef600dd75a1460fe623b9a7bf6d9b62378b5c *./03__Style__AppStylesheets/Na__SketchUpNotepad__Style__AgentCapture__.css
a85f855b7db1fd872b827d5bba3feb4fc6ca92ab88f7ab8f28a4e3f962ce6177 *./03__Style__AppStylesheets/Na__SketchUpNotepad__Style__BlockViewer__.css
053875581d9f848106a0752e39b9fcfa6c87a151906c3d2350fb208173ef6f46 *./03__Style__AppStylesheets/Na__SketchUpNotepad__Style__EditorCards__.css
749e6c7f0663ee30ef4e276514d323680f1a38a63f5f222a0cd333aab6bfa728 *./03__Style__AppStylesheets/Na__SketchUpNotepad__Style__ImagesTab__.css
d937f6b48896f70082c8ff87936fa63d6acf6e3a17881f3ca8ed71a323615cc9 *./03__Style__AppStylesheets/Na__SketchUpNotepad__Style__Main__.css
708aee5c5db868b554ea9987c3b12000b337164e5ad22f70244832f59c809e66 *./03__Style__AppStylesheets/Na__SketchUpNotepad__Style__RenderedDocument__.css
03f8c153ada9333b1e235e92b724c8f628287c0bfd98e762103398953d6c4a15 *./03__Style__AppStylesheets/Na__SketchUpNotepad__Style__ShareTab__.css
74e6d8d6235791f098a9e085e65e0791602d341842e2b05677c0e6fa1bc16bd0 *./03__Style__AppStylesheets/Na__SketchUpNotepad__Style__SpellCheck__.css
c7cc929b57080f4b9d0c6cf57669f0463fc5b39906344dfc8d3bc43426b30eac *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/is-buffer/LICENSE
46944eb7e983a4de439ec7ae80901fe1ff9a00eb66f8ff220c4eeba5d93e685f *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/is-buffer/README.md
ac6e4f458a75a01d177462b89912166e53c6adeb55d7ddbc25991c11501722fb *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/is-buffer/index.js
79325587cb7a4e56a8bb43343b6cc98ebed94f36f79ec9f10baad9deef52bfda *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/is-buffer/package.json
2f82e786cd5d73e8250356003f63ff0ef201b61e88d9ccf6f4cd58d2daa40c6e *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/changelog.md
e4b36d59aadb188b5237a8eb73dc014a8ab041bee906d792382b728d0b6601e5 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/add.js
396edb94b30636874c9bff5f0f554b2227bdcdff6b4e45a0e1e6676c36a618fc *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/correct.js
038b7227bb8c47543d377206e156e5cc69968dda5c528b1ad0d0b2018ddc02aa *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/dictionary.js
635a2a22f330137a60aa0c3c9be7016f3264f6067b15e757e8c6ca204907e34d *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/index.js
71b692e11e1aa64236fbfec8a7254b5241477869ae4e5ff3ae71c9f8888f8d08 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/personal.js
8ad01564aea88bf0fd1ffa9683b4892fbc4fb508038a98a6f0161d2a7f273fac *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/remove.js
17d770cda8ae7249d5f24f8d57f1ca85708dcd4f6e63edaff110486a801f2a71 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/spell.js
5fb302aea501bad7dfdebd40bb7ec365edd0c7ee0729e604d74c356f0afdaf8f *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/suggest.js
5fddb153a9d0a9e4129459f6a30e35d02c6b1302f892a1f5b142087eed3992f2 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/add.js
270c6046bef8aef3387b3e6a16182e7ee28d5a57db5eac5a945d63b5f9687232 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/affix.js
6b34fead3f3b49c8366a1dd81e97e143aab43ce4799fa1d012439970c6f5c707 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/apply.js
7e34755959a9d48144c90db5684c8a517d333829ec434f43bd734fcf6aab27ef *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/casing.js
34fd43a5901faeb6496601fff96664fff6031b3161d780d8cecfd94c7872445d *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/dictionary.js
3ed34856438898ee28e2d40fd2b87b3a559cf1e962b10ceda771fd4600d52f8f *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/exact.js
a199d9a409f533c9fcffaa6e6b057cefd61fe18df849c9aa9c3103da605f77c8 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/flag.js
bc5cd8513bd8a92ef74053439a9eded541387e8311ef96a1b99561a283b6302d *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/form.js
2780fb0a8a6a10185484ba82bd9c177e9bdcbabbb9d45d52be32d9d5e4f1c787 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/normalize.js
553ee7d2fdfd34f57d61d01575757f07e0daceb3265521bc26517f22e132aa84 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/util/rule-codes.js
8846974179567339af1d0e007395875c070d7f38205c95cc11ab00f94f902906 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/lib/word-characters.js
ca4662cb5d1b738fbe5350c0d5485ba11773b4b7208974082ae6e129a52d631d *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/license
5f4c5cf282bf0bd3ce44ed4f54683eb59f548879accdfca09a800bc46e573e0c *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/package.json
f14c6a250a33f53220272a7414adf8a25135f5d17d253bd65ffd8d4317a4a9ee *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/01__Upstream__SourceAsFetched/nspell/readme.md
b063d31cc533b970fe14a3bcf4d792bf673ec533e0b36842cf0d6e2f2ffa30e1 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/Na__VersionLock__BuildIife__.js
4d2fad891c61a28114d17a855f6a4648153c3efeab32ff980645bcef74f4d3ca *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/Na__VersionLock__README__.md
50788ea5298ff664fc2fde7e10041b4191f7b26677e8e4db671c69f3e8191146 *./04__Lib__ThirdParty__VersionLocked/01__Vendor__Nspell__v2.1.5/nspell-2.1.5.iife.js
73dd453d54eaecec96ea89cca810c66a5d9b13cf209ab26ecd350af0cd9f84c7 *./04__Lib__ThirdParty__VersionLocked/02__Vendor__EnGbPinto__v2026.09.01/LICENSE
e76582f7677c8c21a227ef3acd45c9d72571081b5fce7d2955d31af3e960d339 *./04__Lib__ThirdParty__VersionLocked/02__Vendor__EnGbPinto__v2026.09.01/Na__VersionLock__README__.md
9d3eab80d3fa3d7001156222f8859b7c64bfb7a5c9af20787a0e6f1a0f84edd8 *./04__Lib__ThirdParty__VersionLocked/02__Vendor__EnGbPinto__v2026.09.01/README_en_GB_ZA_US_CA_AU.txt
829971e01e107e10e8f6279d641ba5ca3aa755395621f0dac01624c018d72751 *./04__Lib__ThirdParty__VersionLocked/02__Vendor__EnGbPinto__v2026.09.01/en_GB.aff
36907fe10b62fe23b36942f2bff193f2a2eee1a76221b79396dac26f5a0f0b05 *./04__Lib__ThirdParty__VersionLocked/02__Vendor__EnGbPinto__v2026.09.01/en_GB.dic
0c53ce21c882888b327384298bc4339144de85e0bf502f69538cdabc363fc8ea *./04__Lib__ThirdParty__VersionLocked/02__Vendor__EnGbPinto__v2026.09.01/en_GB.wrapped.js
4a55a8c8fec6a4bf3cb63f644b7a51c75780eb1be4c393363a4306e1824adcf6 *./04__Lib__ThirdParty__VersionLocked/03__Vendor__Marked__v18.3.0/Na__VersionLock__README__.md
8e3a3f82f59a60958f56ca08f445647c32a4733dc7ca6c2c46f6eb898471ab9c *./04__Lib__ThirdParty__VersionLocked/03__Vendor__Marked__v18.3.0/marked.LICENSE.md
f8c7f128939415995e2219e8a84bec42fab27f5980d22e361339e6901da5eadf *./04__Lib__ThirdParty__VersionLocked/03__Vendor__Marked__v18.3.0/marked.umd.js
488400eaccc27778c7990f89423c2a2d25579942efefb8fc0b2f2cb97b13b9f4 *./05__Data__Dictionaries/Na__SketchUpNotepad__Dictionary__ArchitecturalTerms__.json
dc733334f6abdf87cdcc111b082a55cbaf1fbe8a6cd3f74c64ecad040cd399a1 *./95__DevReports/Na__SketchUpNotepad__AgentContract__.md
2937c63bfc3ce6fbe810750b6f8b21f42ef66675a9505001fa73e08871d0d8de *./95__DevReports/Na__SketchUpNotepad__AgentContract__EditorCards__.md
f81b081fb2c1f2d77f59a2ab77d625a863324fedca2ef3db0c64e86c96e33cef *./95__DevReports/Na__SketchUpNotepad__DevReports__FinalTestChecklist__.md
411f7b18f78965f01763fbdeb9619bc03e31d52f73822fbad5a63d53f993f8ab *./95__DevReports/Na__SketchUpNotepad__DevReports__ValidatorGate__.py
5576a49312a53d6ffd5a5eadcb1976bd790110764493698a7ce52ca3d632fcc0 *./95__DevReports/Na__SketchUpNotepad__DevReports__ValidatorScreenshot__.png
466ac5c46d1fcf8eddc291ba402fdb9b3e8c6e29ecdc2eb21c41ff1bf3870a16 *./95__DevReports/Na__SketchUpNotepad__ErrorConsole__.md
fa29630a5d8399e2dd4f50d41223894937b8690fec2b9f9424c1fc6b05fda442 *./96__DevTests/Na__SketchUpNotepad__DevTests__AgentCapture__Harness__.html
026c613b3c227e033fc157b11ac45dd64292340cdffd13511a1d081d8c1700cc *./96__DevTests/Na__SketchUpNotepad__DevTests__AgentCapture__RealPage__.html
2843a7e37fa7d10416a8eedbeb01ad8dd656f499972d52fae2bdb2893f66a304 *./96__DevTests/Na__SketchUpNotepad__DevTests__AgentCapture__Suite__.rb.test
21611edbb85480e8883344a9abe3ad970e91c453ab02cd28f7aa51a38c91ea5a *./96__DevTests/Na__SketchUpNotepad__DevTests__BlockViewer__.js
ad5492a4ecfe0adac67fa01c7abe5d7ec66364049d2edb179b2535940ecdd74d *./96__DevTests/Na__SketchUpNotepad__DevTests__BlockViewer__Harness__.html
5fc900a9edfdd7b51b42eb7bf128d915526fb731008caecd71b28cc3ed0cd128 *./96__DevTests/Na__SketchUpNotepad__DevTests__BlockViewer__Page__.py
e20f403d6f0eaedafb44bf5135b320f82db637f4473ae2b7b2bf0f60422b3d88 *./96__DevTests/Na__SketchUpNotepad__DevTests__Clipboard__Offline__.rb.test
f81272ab53d8face17ffce45c1a7adfba1a30ca06c9363c87c4d7e8b15772c55 *./96__DevTests/Na__SketchUpNotepad__DevTests__Clipboard__Suite__.rb.test
b47726806b198d9b68fab75efcf3fa09d60841a897f1572ee13bffa10c01f786 *./96__DevTests/Na__SketchUpNotepad__DevTests__Core__.js
ee086cb0771acf455bc45b993f39b761a55579678ceab71610e0f47172fc6a63 *./96__DevTests/Na__SketchUpNotepad__DevTests__Core__Suite__.rb.test
8c4852b8ef1771a02dabf3023abfa1ec06d278e511193bc1f4872e3d805f3ea8 *./96__DevTests/Na__SketchUpNotepad__DevTests__EditorCards__.js
4207df6216732843f3cca49cdc17c0221cc17fe531a062d432981d2be8fae58f *./96__DevTests/Na__SketchUpNotepad__DevTests__EditorCards__Page__.py
e1e552d3d1dd7fcb45b79fea76304b0f5f9bd7e6ef123e302b4dbcd6f0de65d1 *./96__DevTests/Na__SketchUpNotepad__DevTests__ImageLink__Page__.py
ef87c836c9d82c2e24817b962256536483b3aafb06230519c8fd342c003d09dc *./96__DevTests/Na__SketchUpNotepad__DevTests__ImageLink__Suite__.rb.test
bf786d938e2bc464504bcc040721c4df2bc80a3b528da7b36dd8d24f930428ea *./96__DevTests/Na__SketchUpNotepad__DevTests__ImageStore__Page__.py
3cb63e2a93c68a5d8aadaf26ba8a2a9f7b867aa8f123de5da35641cefea4b014 *./96__DevTests/Na__SketchUpNotepad__DevTests__ImageStore__Suite__.rb.test
c2769552d6b51c1d55ed1c3d519370de8dbedc29eace29edd24743090df8e242 *./96__DevTests/Na__SketchUpNotepad__DevTests__LibraryAsset__Page__.py
b92a878ef0f2298f0817866104977f89e68e1fa73e10002954fa80ad1a3a5897 *./96__DevTests/Na__SketchUpNotepad__DevTests__LibraryAsset__Suite__.rb.test
87a534dec5cc6a0a407c79f874c733a6e5006c6345e9d05e2c9278014f8d75d1 *./96__DevTests/Na__SketchUpNotepad__DevTests__MarkdownRender__.js
2961f8a1cf4b503c4be5065b04985167502f8d50e2282260fc78169a71b5bb60 *./96__DevTests/Na__SketchUpNotepad__DevTests__MarkdownRender__Sample__.html
f4a6df1684243177b1b8d3fcb6e1fe4112fd3bc7729c982f0ecebb62e17e39fb *./96__DevTests/Na__SketchUpNotepad__DevTests__SelfTest__Core__.js
6e24c7b6593483875a37f6bfc1cbcdbaf2c1bd3684dd5ee571f408f089a5370a *./96__DevTests/Na__SketchUpNotepad__DevTests__SpellCheck__.js
83b48aa88baf7be3546061d51f8ab3549f4bdc254a3604f9ad6f421e7ca77ad4 *./96__DevTests/Na__SketchUpNotepad__DevTests__SpellCheck__Benchmark__.js
a897a397c7bd95926c73752a6b9b48f6afa1e60ebc72c2c4582e65a5275c9150 *./96__DevTests/Na__SketchUpNotepad__DevTests__SpellCheck__Page__.py
b05bdd606733f435dd960e01fd19bea083a8d7394dcafc4f5273589fdf02d2e1 *./96__DevTests/Na__SketchUpNotepad__DevTests__SpellCheck__Suite__.rb.test
60bea55afffc397738ff2e3eddbfc1e54db8ad5d2313fa0d7257a8c5004c128d *./96__DevTests/Na__SketchUpNotepad__DevTests__StubBridge__.js
661580625fc825ddf9abee7adf84a049b7ebb4a8192c1e1bfd54cda8580e0a7a *./96__DevTests/Na__SketchUpNotepad__DevTests__Stubs__AgentCapture__.js
0f70ae88c4969031e30ee447272415c91c2828775c6e3aad700b260eee03f5b1 *./96__DevTests/Na__SketchUpNotepad__DevTests__Stubs__ImageLink__.js
bf19511fd3a867582252ee5845094e646b0bc3b48349ba74fb17869c0f5cb173 *./96__DevTests/Na__SketchUpNotepad__DevTests__Stubs__ImageStore__.js
29d8600abda3e2d8919935a8805b9ff49f07e6e692b280b307119e3f34ac79b0 *./96__DevTests/Na__SketchUpNotepad__DevTests__Stubs__LibraryAsset__.js
e43fff67b57b0ef4157b652443a65161e955264b166be12b4ae63f90d33b99c4 *./96__DevTests/Na__SketchUpNotepad__DevTests__Stubs__SpellCheck__.js
689954a229e1c052799b5142429aeb6b29b3d203f626dda0e7b0fb304ed074ef *./96__DevTests/Na__SketchUpNotepad__DevTests__Stubs__ViewAndShare__.js
6bf9ddf959ec14296525226441ba4cb11e4b5eb67d98cb5a94237002f753aee8 *./96__DevTests/Na__SketchUpNotepad__DevTests__ViewAndShare__Harness__.html
2aaaf909addad895904b0b19ab09f9137f833a831d5a6b4acf988a45a04c34c1 *./96__DevTests/Na__SketchUpNotepad__DevTests__ViewAndShare__Suite__.rb.test
53177f6ab4cc1e840b44118f648f37a6daa52d1b7726af8ca32ca6d17ea8cfc8 *./96__DevTests/__pycache__/Na__SketchUpNotepad__DevTests__EditorCards__Page__.cpython-312.pyc
d8f355031d31b6bddca0493e1f54d2323f72a65713990ff4aa92fc717f766f4b *./Na__SketchUpNotepad__DEVLOG__.md
d7d537f61267517aba214ef72fc1c64bb051171c8065a735efeee48bb2309158 *./Na__SketchUpNotepad__UiLayout__.html
```
