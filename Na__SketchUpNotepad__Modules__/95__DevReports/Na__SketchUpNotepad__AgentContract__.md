# Na SketchUp Notepad 1.0.1: The Team Contract

Written by `MANAGER__PluginUpgrade__SketchUpNotepad` on 10-Dec-2026. This file is the ONE authority for the shared
facts of the upgrade: names, folders, owners and the interfaces between the pieces. If you need a change here, ask the
MANAGER; never edit this file yourself.

## 1. The Goal (Adam's words, 10-Dec-2026)

"Massively upgrade the notepad adding robust image support, the aim is to help me document and save images to the note
pad and share with agents upgrading my current humble plaintext pad to support markdown / syntax and rendering, and
quick copying and pasting into the notepad of camera coordinates and or object ids etc for agents to rapidly gain world
context." "Ensure all files are named in my style. Ensure all folders setup are in my style."

## 2. The Datum Block

| Fact | Value |
|---|---|
| Plugins folder (live, a git repo on `main`) | `%APPDATA%\SketchUp\SketchUp 2027\SketchUp\Plugins` (resolve it, never hardcode the user name) |
| Today's plugin | One file, `Plugins\Na__SketchUpNotepad__ModelPersistent__Main__.rb`, module `NotepadPlugin`, version 1.0.0 |
| New version | **1.0.1** (Adam's rule: every bump +0.0.1; never 1.1.0) |
| Ruby namespace | `Na__SketchUpNotepad` (top); systems below it, listed in section 4 |
| JS namespace | `window.Na__Notepad` (one global); each system hangs off it, listed in section 4 |
| Ruby callback names | `Na__Notepad__<System>__<Action>`, such as `Na__Notepad__Images__Store` |
| Text model | The note is ONE Markdown string (plain text is valid Markdown), saved where 1.0.0 saved it: model dictionary `na_notebook_dictionary`, key `notes`. Old models must open unchanged |
| Image token in the text | `![optional caption](nbimg:IMG_xxxxxxxx)`: `IMG_` plus 8 lower-case hex, id first (Adam's id-first rule) |
| Image numbering for sharing | `Image-01`, `Image-02` ... by order of first appearance in the text, assigned at render or copy time, never stored |
| Dialog title, preferences key, menu text | Keep 1.0.0's: `Noble Architecture | Notepad`, `com.noble-architecture.notepad`, `Plugins > Na__SketchUpNotepad` (his shortcut binds to the menu item) |
| Supported SketchUp | 2027 (Ruby 3.4) and 2026 (Ruby 3.2): no `it`, check every API with the skill's `su_api.py` |
| Page loading | `UI::HtmlDialog#set_file` on the HTML file below. Classic `<script src>` files only: ES modules and Web Workers do not load from `file://` |
| Writing | British English, no em dashes, sections numbered from 1, Front/Back/Left/Right never compass words |

## 3. Folders and Files (Adam's house layout)

```text
Plugins\
    Na__SketchUpNotepad__Loader__.rb                                   CORE (replaces the 1.0.0 root file)
    Na__SketchUpNotepad__Modules__\
        Na__SketchUpNotepad__DEVLOG__.md                               CORE (one entry for 1.0.1, every WORKER's paragraph in it)
        Na__SketchUpNotepad__UiLayout__.html                           CORE (links EVERY file in this tree, by the names below)
        00__Archive\                                                   CORE (the 1.0.0 root file moved here, renamed .RedundantScript)
        02__Src__AppModules\
            01__AppCore\
                Na__SketchUpNotepad__AppCore__Main__.rb                CORE (requires every system file below that exists)
                Na__SketchUpNotepad__AppCore__DialogManager__.rb       CORE
                Na__SketchUpNotepad__AppCore__ModelNotes__.rb          CORE
            02__AppData\
                Na__SketchUpNotepad__AppData__Constants__.rb           CORE (version, every path in section 3, dictionary names)
            03__AppUtils\
                Na__SketchUpNotepad__AppUtils__Clipboard__.rb          IMAGES
                Na__SketchUpNotepad__AppUtils__ClipboardRunner__.ps1   IMAGES
                Na__SketchUpNotepad__AppUtils__JsonHouseStyle__.rb     CAPTURE (the ONE house-style JSON writer; SPELL uses it)
            10__Core__Editor\
                Na__SketchUpNotepad__Editor__Main__.js                 CORE
                Na__SketchUpNotepad__Editor__TextRules__.js            CORE (the ALL CAPS rule lives here, once)
                Na__SketchUpNotepad__Editor__Tabs__.js                 CORE
                Na__SketchUpNotepad__Editor__Bridge__.js               CORE
            20__System__SpellCheck\
                Na__SketchUpNotepad__SpellCheck__Main__.rb             SPELL
                Na__SketchUpNotepad__SpellCheck__Engine__.js           SPELL
                Na__SketchUpNotepad__SpellCheck__ContextMenu__.js      SPELL
            30__System__ImageStore\
                Na__SketchUpNotepad__ImageStore__Main__.rb             IMAGES
                Na__SketchUpNotepad__ImageStore__Encoder__.rb          IMAGES (the notebook image encoder)
                Na__SketchUpNotepad__ImageStore__Paste__.js            IMAGES
                Na__SketchUpNotepad__ImageStore__ImagesTab__.js        IMAGES
            40__System__MarkdownRender\
                Na__SketchUpNotepad__MarkdownRender__Main__.js         MARKDOWN
            50__System__ViewAndShare\
                Na__SketchUpNotepad__ViewAndShare__Main__.rb           SHARE
                Na__SketchUpNotepad__ViewAndShare__ShareTab__.js       SHARE
            60__System__AgentCapture\
                Na__SketchUpNotepad__AgentCapture__Main__.rb           CAPTURE
                Na__SketchUpNotepad__AgentCapture__Buttons__.js        CAPTURE
            80__System__LibraryAsset\                                  (1.0.3: cards contract, section 4.5)
                Na__SketchUpNotepad__LibraryAsset__Main__.rb           LIBRARY ASSET
                Na__SketchUpNotepad__LibraryAsset__Main__.js           LIBRARY ASSET
        03__Style__AppStylesheets\
            Na__SketchUpNotepad__Style__Main__.css                     CORE
            Na__SketchUpNotepad__Style__SpellCheck__.css               SPELL
            Na__SketchUpNotepad__Style__ImagesTab__.css                IMAGES
            Na__SketchUpNotepad__Style__RenderedDocument__.css         MARKDOWN (scoped to .Na__Notepad__Rendered; tab 3 AND the PDF use it)
            Na__SketchUpNotepad__Style__ShareTab__.css                 SHARE
            Na__SketchUpNotepad__Style__AgentCapture__.css             CAPTURE
        04__Lib__ThirdParty__VersionLocked\
            01__Vendor__<SpellEngine>__v<x.y.z>\                       SPELL
            02__Vendor__<BritishDictionary>__v<x.y.z>\                 SPELL
            03__Vendor__<MarkdownLib>__v<x.y.z>\                       MARKDOWN
        05__Data__Dictionaries\                                        SPELL (shipped word lists, such as architectural terms)
        90__UserData__UserFiles\
            01__AppCache__NotepadImages\                               IMAGES (gitignored; purged after 30 days)
            02__AppCache__BakedPdfs\                                   SHARE (gitignored; purged after 30 days)
            03__UserData__CustomDictionary\
                Na__SketchUpNotepad__UserData__CustomDictionary__.json SPELL (tracked by git, so his words travel to his other PCs)
        95__DevReports\                                                MANAGER and VALIDATOR (this contract, the error console)
        96__DevTests\                                                  CORE owns the stub bridge; each system owns its own stub and test files
```

- **Vendored libraries** follow Adam's rule (18-Nov-2026): one folder per library, `0N__Vendor__<Lib>__v<x.y.z>`, a
  `Na__VersionLock__README__.md` in each (source URL, version, licence, SHA-256 of every file, the date fetched), a
  version at least two weeks old, hash-checked against npm and a second source. Never a CDN link at run time.
- **Root `.gitignore`** of the Plugins repo: CORE adds the two `AppCache` lines, nobody else edits it.
- **New file names** follow `Na__SketchUpNotepad__<Area>__<Name>__.<ext>`. Anything not listed above: name it in the
  same pattern, inside your own folder, and list it in your hand-back.

## 4. Owners and Interfaces

| Code | Session | Owns |
|---|---|---|
| CORE | `WORKER__CoreShellAndEditor__PluginDeveloper` | Loader, AppCore, AppData, the HTML, the editor, tabs, bridge, main CSS, DEVLOG, `.gitignore`, the stub bridge; Adam's item 1 (bold ALL CAPS) and every UI tweak |
| SPELL | `WORKER__SpellCheckAndContextMenu__PluginDeveloper` | British spellcheck, vendored engine and dictionary, user dictionary JSON, the app's own right-click menu |
| IMAGES | `WORKER__ImageStore__PluginDeveloper` | Paste, cache, 30-day purge, encoder and model serialisation, the Images tab, image clipboard (Ruby) |
| SHARE | `WORKER__ViewAndShare__PluginDeveloper` | The View & Share tab, Copy All, Bake to PDF |
| MARKDOWN | `WORKER__MarkdownRender__PluginDeveloper` | Markdown rendering (vendored), the rendered-document CSS, the image-number helpers |
| CAPTURE | `WORKER__AgentCapture__PluginDeveloper` | Capture Camera, Copy Object for Agents |

### 4.1 The JS interfaces (each owner builds its own; everyone else only calls them)

```text
CORE      Na__Notepad.Editor.getText() / setText(text)
          Na__Notepad.Editor.insertAtCaret(text, { block: true })   at the LAST caret, kept when focus leaves the editor;
                                                                    block puts it on its own lines; native undo kept
          Na__Notepad.Editor.replaceRange(start, end, text)         native undo kept (spell corrections)
          Na__Notepad.Editor.getLastCaret() -> { start, end }
          Na__Notepad.Editor.wordAt(offset) -> { word, start, end } | null
          Na__Notepad.Editor.offsetFromPoint(clientX, clientY) -> offset | null
          Na__Notepad.Editor.registerDecorator(name, fn(text) -> [{ start, end, className }])
          Na__Notepad.Editor.refreshDecorations()
          Na__Notepad.Editor.onChange(fn(text))
          Na__Notepad.Editor.element                                the editing element (paste and contextmenu listeners attach here)
          Na__Notepad.TextRules.isCapsLine(line)                    THE BOLD RULE (MANAGER ruling 10-Dec-2026): IdeaSpace's
                                                                    own, per LINE: every letter on the line a capital, at
                                                                    least two letters; weight 650 in the heading colour
          Na__Notepad.TextRules.CAPS_WORD (RegExp, global) / isCapsWord(word)   for SPELL to skip caps words
          Na__Notepad.Boot.onReady(fn)                              every system starts here (fires once the Editor exists);
                                                                    then the page calls sketchup.Na__Notepad__Core__Ready and
                                                                    Ruby runs on_dialog_ready on each system
          Na__Notepad.Tabs.show(name) / onShow(name, fn)            names: 'notes', 'images', 'share'
          Na__Notepad.Bridge.call(callbackName, payloadObject)      JSON-stringifies to sketchup[callbackName]
          Na__Notepad.Status.show(message, { kind: 'info'|'error' })
          DOM: #Na__Notepad__Panel__Notes, #Na__Notepad__Panel__Images, #Na__Notepad__Panel__Share,
               #Na__Notepad__Toolbar__Notes (CAPTURE's buttons go in here; Save Notes stays)
SPELL     Na__Notepad.Spell.check(word) / suggest(word) / addToUserDictionary(word)
          Na__Notepad.ContextMenu.register(sectionName, order, fn(ctx) -> [{ label, action, enabled }])
              ctx = { offset, word, wordStart, wordEnd, selection: { start, end }, event }
IMAGES    Na__Notepad.Images.resolveUrl(id) -> 'file:///...png' | null       synchronous, from the manifest
          Na__Notepad.Images.list() -> [{ id, width, height, bytes, created, format }]
          Na__Notepad.Images.onManifest(fn(list))
MARKDOWN  Na__Notepad.Markdown.render(text, { resolveImage: fn(id) -> url }) -> safe HTML string
              (images captioned Image-01..; ALL CAPS words bold, using TextRules; raw HTML in the note is escaped)
          Na__Notepad.Markdown.extractImages(text) -> { text, images: [{ n, label, id, alt }] }
              (text has every image token replaced by {{Image-01}}, {{Image-02}} ...)
SHARE     Na__Notepad.Share (its own tab only)
CAPTURE   Na__Notepad.Capture (its own buttons, plus two context-menu items through ContextMenu.register)
LIBRARY ASSET (1.0.3)  Na__Notepad.LibraryAsset.receive(result), reveal(card), refOf(card), jsonOf(source)
```

Ruby to JS calls go to `window.Na__Notepad.<System>.<method>(json)`; payloads are JSON, escaped once with `to_json`.

### 4.2 The Ruby interfaces

```text
CORE      Na__SketchUpNotepad::Na__AppData        constants: VERSION, every folder path above, dictionary names
          Na__SketchUpNotepad::Na__DialogManager  creates the dialog, then calls Mod.register_callbacks(dialog)
                                                  and, after the page is ready, Mod.on_dialog_ready(dialog), for every
                                                  system module that responds to them; re-sends on model change
SPELL     Na__SketchUpNotepad::Na__SpellCheck     register_callbacks, on_dialog_ready
IMAGES    Na__SketchUpNotepad::Na__ImageStore     register_callbacks, on_dialog_ready, ensure_cached(id) -> absolute
                                                  path (rebuilt from the model data when the cache file is gone),
                                                  manifest -> array of hashes
          Na__SketchUpNotepad::Na__ImageEncoder   encode(path) -> record hash / decode(record, out_path)
          Na__SketchUpNotepad::Na__Clipboard      set_text(str), set_image_file(path),
                                                  run_sequence(steps, delay_ms) (non-blocking; steps are
                                                  { kind: :image, path: } and { kind: :text, text: })
SHARE     Na__SketchUpNotepad::Na__ViewAndShare   register_callbacks
CAPTURE   Na__SketchUpNotepad::Na__AgentCapture   register_callbacks
LIBRARY ASSET (1.0.3)  Na__SketchUpNotepad::Na__LibraryAsset   register_callbacks, on_dialog_ready,
                       Na__LibraryAsset__Insert(record) -> { ok:, message: } (the Component Editor's Send to Notepad)
```

## 5. Rules for Every Session

1. **Own only your files.** Never edit another owner's file. Need a change in one? SendMessage the MANAGER with the
   exact change; the MANAGER passes it to the owner.
2. **Live Plugins repo:** other sessions have uncommitted work there (Profile Path Tracer). Touch nothing outside
   `Na__SketchUpNotepad__*`, except CORE's one `.gitignore` edit. No commits, no pushes, no branches, no worktrees.
3. **SketchUp:** never launch, drive, reload or `ruby_eval` it without Adam's own word. Adam does the final test.
4. **Prove it offline:** `su_ruby.py syntax` and `su_lint.py` on every `.rb`, `node --check` on every `.js`, JSON
   parses, the skill's doubles for Ruby logic, and the page opened in headless Edge (or the browser pane) with CORE's
   stub bridge for anything visual. Prove a test bites with a deliberate fault.
5. **Rhythm:** SendMessage the MANAGER a two- or three-line status at each milestone and carry on; end your turn only
   for a real decision. Put your lessons and your DEVLOG paragraph in your hand-back note: you write no lessons files.
6. **Questions:** anything that is Adam's call goes to the MANAGER once, with your recommended default; build the
   default meanwhile and mark it provisional.
