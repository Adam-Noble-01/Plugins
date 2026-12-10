# Na SketchUp Notepad 1.0.2: The Editor Cards Contract

Kept by the MANAGER. Every session in this job reads it first. The 1.0.1 contract
(`Na__SketchUpNotepad__AgentContract__.md`) still holds wherever this one is silent.

## 1. The Goal (Adam's words, 10-Dec-2026)

On a screenshot of the Notes tab full of camera JSON and image tokens: "The camera stats takje up dtoo much space in the
editor and the image shorthand is uggly". "in the editor add 2 new SVG Graphics (sspawn a sub agent with the graphic
designer skill to make them) and embed interactive [Graphic] Image/Camera no ref | Action button (in a slim consitent
sized card. If the user clicks it it then opens up a codeblock editor you can view / edit / save". "AIM: Create a more
concise and easy to see at a glance refenreceing nesting complexity where needed, the other two trabs remain as it i
like this its just the editor needs to be optimnised otherwise it feels like 10% my test 90% json".

## 2. Rulings (MANAGER defaults, 10-Dec-2026; Adam may overturn any)

1. **The editor only.** The stored note, the model dictionary, the Images tab, View & Share, Copy All and the PDF stay
   exactly as they are. A note saved by 1.0.2 is byte-for-byte what 1.0.1 would save.
2. **Three card kinds:** Image, Camera and Objects (1.0.3 adds a fourth, Asset: section 4.5). Copy Object for Agents pastes the same kind of long block, so it
   folds too, or the aim fails. Adam asked for two graphics; the third icon is a default he may drop.
3. **What folds (whole lines only):**
   1. Image: a line holding only `![caption](nbimg:IMG_xxxxxxxx)`, spaces around allowed. A token inside a sentence
      stays text with its tint.
   2. Camera: a line starting `#### Camera Capture:` through the closing fence of the first fenced block after it,
      blank lines between allowed.
   3. Objects: a line starting `#### Objects for Agents:` through the closing fence of its block. The fence may be
      longer than three backticks (CAPTURE's `na_fence_for`).
   4. Asset (1.0.3): a line starting `#### Library Asset:` through the closing fence of its block (section 4.5).
   5. An unclosed fence, or a heading whose next non-blank line is not a fence, does not fold.
4. **A card is one slim line:** `[icon] Kind NN · ref · detail ............ [Open]`. Every card is the same height (one
   editor line) and the full text width.
   1. Image: `Image 01 · IMG_ced6a80d · caption`. The number is the Images tab's own numbering, by first appearance in
      the full note. A picture not in the store shows `missing`.
   2. Camera: `Camera 01 · PM02__FrontRightWide__ · 10-Dec-2026 12:15`, from the heading; with no scene,
      `Camera 02 · Live view · <time>`.
   3. Objects: `Objects 01 · 3 objects · <time>`, from the heading.
   4. Numbers count per kind, in order of appearance.
5. **Clicking anywhere on a card, or its Open button, opens the Block Viewer.** A card never takes a typed character.
6. **Keyboard:** to the caret a card is one character.
   1. The arrows step over it.
   2. Backspace after it, or Delete before it, removes the whole block, and Ctrl+Z brings it back.
   3. A selection covering a card shows the card as selected.
   4. Every card stays alone on its line: typing on a card's line goes onto a new line.
7. **Copy and Cut out of the note give the full text** (the JSON and the tokens), never a placeholder. Pasting a capture
   block or a token line folds it at once.
8. **After Capture Camera, Copy Object or a picture paste,** the caret waits at the start of the line below the new card
   (1.0.1 could leave it on the closing fence's line, so the next paste landed inside the block).
9. **The Block Viewer** is a panel over the note area; the tab bar stays visible. Its header shows the card's icon and
   words.
   1. Camera and Objects: a monospace editor of the block's FULL source exactly as stored (the heading and the fence).
      Tab indents four spaces. A `json` fence gets a check line ("JSON reads correctly" or "JSON error at line n"). It
      warns but never blocks Save.
   2. Image: the picture (`Images.resolveUrl`), its number, id and size, a caption field, Copy picture
      (`Images.copy`) and Show in Images tab.
   3. Buttons: Save (Ctrl+Enter), Cancel (Esc; asks first if anything changed), Copy (the block's source; for an
      image, the picture) and Remove from note (asks first; for an image it removes the token only, never the stored
      picture).
   4. No Ctrl+S anywhere: in SketchUp it saves Adam's model.
   5. A model switch closes the viewer. Unsaved edits are dropped, with a status line saying so.
10. **Saving in the viewer** replaces the block's source in the note as one undoable edit. If the new source no longer
    folds, it shows as plain text.
11. **Version 1.0.2** (+0.0.1). CORE writes the single DEVLOG entry, folding in the VIEWER's and DESIGN's paragraphs.

## 3. Files and Owners

| Code | Session | Owns |
|---|---|---|
| CORE | `WORKER__CoreShellAndEditor__PluginDeveloper` | `10__Core__Editor` (Main, TextRules, a new `Na__SketchUpNotepad__Editor__Cards__.js`), `Style__Main__.css`, a new `03__Style__AppStylesheets\Na__SketchUpNotepad__Style__EditorCards__.css`, the HTML (EVERY new script and link tag, the VIEWER's too), `Constants__.rb` (`VERSION = '1.0.2'`), the DEVLOG, the stub bridge. For this job only: the lines in SPELL, IMAGES, SHARE and CAPTURE files that read the textarea directly or place the caret after an insert |
| VIEWER | `WORKER__BlockViewer__PluginDeveloper` | A new `02__Src__AppModules\70__System__BlockViewer\Na__SketchUpNotepad__BlockViewer__Main__.js`, a new `03__Style__AppStylesheets\Na__SketchUpNotepad__Style__BlockViewer__.css` |
| DESIGN | `WORKER__NotepadCardIcons__GraphicDesigner` | A new folder `01__AppAssets__SketchUpNotepad\` holding `Na__SketchUpNotepad__Icon__CardImage__.svg`, `Na__SketchUpNotepad__Icon__CardCamera__.svg` and `Na__SketchUpNotepad__Icon__CardObjects__.svg`; the vector skill's own 20-Series copies and proofs |
| VALIDATOR | `VALIDATOR__NotepadUpgrade__QualityControl` | The gate script and the error console in `95__DevReports` |
| MANAGER | Adam's session | This contract, the final test checklist, the ledger, the skills |

Tests go in `96__DevTests`, named like the 1.0.1 ones:
- CORE: `Na__SketchUpNotepad__DevTests__EditorCards__.js` (node) and `Na__SketchUpNotepad__DevTests__EditorCards__Page__.py` (headless Edge).
- VIEWER: `Na__SketchUpNotepad__DevTests__BlockViewer__.js` and `Na__SketchUpNotepad__DevTests__BlockViewer__Page__.py`,
  with `Na__SketchUpNotepad__DevTests__BlockViewer__Harness__.html` until CORE's page carries its tags.
- Stubs, if needed: `Na__SketchUpNotepad__DevTests__Stubs__BlockViewer__.js`.

## 4. Interfaces

### 4.1 CORE: the Editor (meanings for 1.0.2)

```text
Na__Notepad.Editor.getText()            ALWAYS the full note, exactly what is saved: never placeholder characters
every offset in the Editor API          a FULL-text offset: getLastCaret, replaceRange, insertAtCaret,
                                        offsetFromPoint, wordAt; CORE maps them to the textarea
Na__Notepad.Editor.getSelection()       NEW: { start, end } in full-text offsets, live while the note has focus
decorators                              still called with the text the backdrop shows, and return ranges in that
                                        text; card lines are never decorated
```

- Nobody outside CORE reads `Editor.element.value`, `.selectionStart` or `.selectionEnd` for the note's content. CORE
  moves every such read to the API.
- One exception: SPELL's decorator works wholly in the text it is given, and its typing grace may keep reading the
  textarea's own caret.
- The danger this guards against: `Images.removeUnused` and the Images tab's "in use" scan read `getText()`. If they
  ever saw placeholder text, they would delete pictures that are in use. A test must prove a folded token still counts
  as in use.

### 4.2 CORE: the Cards

```text
Na__Notepad.Cards.list()                -> [{ id, kind: 'image'|'camera'|'objects'|'asset', number, ref, detail, source,
                                              imageId, caption }]   (imageId and caption for images only; 'asset' 1.0.3)
Na__Notepad.Cards.setClickAction(kind, { run: fn(card) -> boolean, title: fn(card) -> string } | null)
                                        1.0.3: a system claims the click on one kind's card body; the Open
                                        button always opens the viewer; null gives the click back
Na__Notepad.Cards.open(id)              opens the Block Viewer on that card
Na__Notepad.Cards.updateSource(id, text) -> boolean   one undoable edit; refolds or unfolds as the new text says
Na__Notepad.Cards.remove(id)            -> boolean   one undoable edit
Na__Notepad.Cards.iconSrc(kind)         -> '01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__CardCamera__.svg'
Na__Notepad.Cards.onChange(fn(list))
```

### 4.3 VIEWER: the Block Viewer

```text
Na__Notepad.BlockViewer.open(card, { onSave: fn(text) -> boolean, onRemove: fn() -> boolean })
                                        card as Cards.list() gives it; for an image, onSave gets the new token line,
                                        such as ![new caption](nbimg:IMG_ced6a80d)
Na__Notepad.BlockViewer.close({ discard: true })      CORE calls this on a model switch
Na__Notepad.BlockViewer.isOpen()        -> boolean
```

- Copy uses the app's existing text copy route, the one the right-click menu's Copy uses. Tests stub it.

### 4.4 DESIGN: the Icons

- Use the vector skill's App Icon house style: a 1024 viewBox, a literal `#172b3a` and round caps.
- Each icon is shown at 16 px in a card and 20 px in the viewer's header. Choose the stroke from a real-size mock-up;
  the bold weight will likely be needed at 16 px.
- Pages load them with `<img>`, by the relative paths in 4.2.

### 4.5 LIBRARY ASSET: Component Library Parts in the Note (1.0.3, 10-Dec-2026)

Adam: "create an api and right click handling to pass a component from my component library to the notebook ... if
its clicked it opens the asset browser to that item so there is two way interactivability". Built without sessions.

````text
Ruby  Na__SketchUpNotepad::Na__LibraryAsset.Na__LibraryAsset__Insert(record) -> { ok:, message: }
          record: { 'SketchUp__LibraryAsset__Record' => {...}, ... }, built by the Component Editor
          (Na__ComponentEditorTools::Na__AssetLink.Na__AssetLink__Record). Open and ready: at the last caret.
          Opening or still loading: queued, then at the END of the note once the page has its notes (60 s at most)
      Na__LibraryAsset__BlockText(record) -> "#### Library Asset: <code> · <name>\n\n```json\n<house JSON>\n```"
      callback Na__Notepad__Asset__Reveal({ path, relative_path, code, file_name, definition })
          -> Na__ComponentEditorTools::Na__AssetLink.Na__AssetLink__Reveal (behind defined?); the answer goes on
          the status line
JS    Na__Notepad.LibraryAsset.receive({ ok, kind: 'asset', text, place: 'caret'|'end', message })
      Na__Notepad.LibraryAsset.reveal(card) -> boolean   what the card's JSON names; JSON spoilt by hand: its code
      Cards.setClickAction('asset', ...)                  a click on the body reveals; Open opens the viewer
````

- The card reads `Asset 01 · 11_2401 · CutStone Column ...`, with the Gallery's tile icon; the Block Viewer adds
  "Show in component library".
- The record's keys, for agents, are in the 3D modelling skill's asset library note, section 6b.
- Tests: `96__DevTests\...LibraryAsset__Suite__.rb.test`, `...LibraryAsset__Page__.py`, the asset samples in
  `...EditorCards__.js`; the whole round trip with the real AssetLink is the Component Editor's
  `tests\asset_link_unit.rb.test`.

## 5. Rules for Every Session

1. Own only your files. Need a change in another's? Send the MANAGER the exact change.
2. **Live Plugins repo:** other sessions have uncommitted work there. Touch nothing outside `Na__SketchUpNotepad__*`.
   No commits, pushes, branches or worktrees.
3. Never launch, drive, reload or `ruby_eval` SketchUp. Adam does the final test.
4. **No real clipboard in any test, ever.** Use synthetic `ClipboardEvent`s with their own `DataTransfer`, or SPELL's
   clipboard stand-in loaded before the page. The real clipboard suite runs only on Adam's word.
5. Prove it offline:
   1. `node --check` and `su_ruby.py syntax` / `su_lint.py`;
   2. node tests for pure logic;
   3. the page in headless Edge (Playwright, `channel="msedge"`, `?devtest=1`) for anything visual, with a deliberate
      fault to prove each test bites.
6. **Rhythm:** a two- or three-line status to the MANAGER at each milestone. Put your lessons and your DEVLOG paragraph
   in your hand-back. You write no lessons files.
7. Questions that are Adam's call go to the MANAGER once, with your recommended default. Build the default meanwhile.
8. Writing: British English, no em dashes, numbering from 1, Front/Back/Left/Right.
