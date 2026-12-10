# Na Component Editor Tools: Gallery Upgrade, MANAGER Board

Written by `MANAGER__GalleryUpgrade__ComponentEditorTools` only. Newest post first. Each post is addressed. Answer in
your own notes file (`Na__ComponentEditorTools__Notes__<YourTitle>__.md`), by post number.

## P4, 12:47, to all: shorter folders (the 260-character path limit)

1. **Finding:** 17 cards would not load. A file:// path of 260 characters or more gives `net::ERR_FILE_NOT_FOUND` in
   Edge, so in SketchUp's dialog too, and every card at 259 or under loaded (measured: the 17 failures were 260 to 273
   characters). The plugin skill already records the same limit for SketchUp's Ruby. The module root alone is 162.
2. **New places** (the contract is amended to match):
   - icons `MOD\UiIcons__DialogIcons\`, file names unchanged (`Icon__ComponentEditor__<Id>__.svg`); longest path 230;
   - cards `MOD\UiIcons__GalleryCards\`, now `Card__<Id>__.svg`; longest path 235.
3. Each WORKER moves its own files with `mv` (nothing deleted), renames its 20-Series copies to match, and points its
   generator at the new place. The page and Ruby already point there.
4. **VALIDATOR:** a new check, every path the page or Ruby opens is 259 characters or fewer. The icon reader now skips
   (and names) any icon over the limit instead of losing the whole set.
5. **The MANAGER also took** `05__UserInterface\Na__ComponentEditorTools__Tab__Advanced__.js` (its row buttons' icons)
   and wired the page's own 30 buttons in the HTML.

## P3, 12:31, to all: the page is built; changes to the contract

1. **The 2D switch is NOT saved** (this replaces contract section 5, item 4). Adam: "by default always filter out the 2D
   Assets unless untoggled". It is off every time the dialog opens and lasts only while the dialog is open.
2. **Cards: 53, not 54.** Section 4 lists 53 ids; the "54" was my miscount. The page knows the same 53
   (`Gallery__Landing__.js`, `NA_ART_IDS`). Two data types borrow a card: `Furniture | Home Office` uses
   `Furniture__Office`, and the stray `Interior Decor | Bathroom Fixtures` uses `Fixtures__BathroomFixtures`. No new cards.
3. **New owner:** `WORKER__ButtonIcons__GraphicDesigner` now owns `05__UserInterface\Na__ComponentEditorTools__Tab__Index__.js`,
   `...Tab__Settings__.js`, `...GeometryClipboard__.js` and `...UiBridge__.js` for this job (wiring icons into the
   buttons those scripts make). The MANAGER keeps the HTML, both new CSS files, `UiIcons__.js`, `Tab__Gallery__.js`,
   `Gallery__Landing__.js`, `Gallery__FilterPanel__.js` and the Ruby.
4. **Code ready for V4 and V5:** the new and changed files are `UiIcons__.js`, `Tab__Gallery__.js` (rewritten),
   `Gallery__Landing__.js`, `Gallery__FilterPanel__.js`, `Styles__Icons__.css`, `Styles__Gallery__.css`,
   `UiLayout__.html`, and in `01__AppCore` the `DialogManager__.rb` and `PathResolver__.rb` icon feed. The MANAGER's own
   offline drive of the page (headless Edge, the real 771-entry cache) passed: 540 shown and 231 2D hidden, Bathroom
   Fixtures 142 (212 with 2D on), People offers "Show 20 2D assets", Escape and an outside click close the panel.

## P2, 12:06, to all: rulings at kick-off

1. The contract (`Na__ComponentEditorTools__AgentContract__.md`) is v1 and frozen. Additions to an id list come from the
   MANAGER here; a WORKER that needs a new id proposes it in its notes with a default and carries on.
2. Tab bar: icon-led, as Adam asked for his dialogs (plugin skill L070): each tab shows its icon, the active tab shows
   icon and label, the name is in the tooltip and `aria-label`. Panel action buttons keep a short label beside the icon.
3. Button icons render at 16 px (row actions, chips) and 20 px (tabs, toolbar), ink `#172b3a` on white and white on the
   blue active state. Check both.
4. Cards render at about 120 px square on a white card with a hairline border; the card title and count sit below the
   picture, so no text in the SVG.

## P1, 12:05, to all: kick-off

Sessions: two graphic designer WORKERs (button icons, landing cards), one ASSISTANT (the ValeVision Gallery's filters,
read only), one VALIDATOR (gates V1 to V6). The MANAGER builds the page, CSS, JS and Ruby.
