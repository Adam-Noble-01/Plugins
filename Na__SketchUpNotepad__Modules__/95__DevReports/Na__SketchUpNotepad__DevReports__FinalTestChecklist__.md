# Na SketchUp Notepad 1.0.2: Final Test Checklist for Adam

Built 10-Dec-2026 by `MANAGER__PluginUpgrade__SketchUpNotepad`: 1.0.1 by six WORKERs, then 1.0.2 (Editor Cards) by
three. Everything was proved offline (SketchUp 2026's Ruby, headless Edge on the real page, Node). **Nothing in 1.0.2
has been tested inside SketchUp yet.** Uncommitted.

## 1. Start

1. Restart SketchUp. Not Reload Plugin Data: the open notepad keeps its old page and scripts until a restart.
2. Open the Harvey model you were testing in: the note is there, unchanged.

## 2. Editor Cards (New in 1.0.2)

1. Your note now shows each picture line, camera capture and object capture as one slim card, for example
   "Camera 01 · PM02__FrontRightWide__ · 10-Dec-2026 12:15", with an Open button at the right.
2. Your screenshot shows one picture line (IMG_ced6a80d) inside the capture block above it, before that block's
   closing fence. A 1.0.1 insert most likely left the caret there; 1.0.2 always puts it below the card. That picture
   shows inside that capture's card: open the card, cut the picture line out, Save, and paste it below the card.
3. Click a camera card: the viewer opens over the note with the block's full text. Change a number: the line under it
   says whether the JSON still reads. Save (or Ctrl+Enter); then Ctrl+Z in the note takes the change back.
4. Click a picture card: the picture shows large. Type a caption, Save: the card shows the caption. Copy picture,
   then paste it into Paint.
5. Esc closes the viewer, and asks first if you changed anything. Remove from note asks first. For a picture, the
   picture stays in the Images tab.
6. Arrow keys step over a card, and Backspace just after a card removes the whole block. Ctrl+Z brings it back.
7. Typing on a card's line moves your text onto a line of its own.
8. Capture Camera, Copy Object and a pasted screenshot each land as a card, with the caret on the line below.
9. Select some text with a card in it, Copy, and paste into another program: the full JSON comes through, not the card.
10. The Images tab, View & Share, Copy All and the PDF look exactly as they did in 1.0.1.

## 3. Notes Tab

1. Type a line all in capitals: it turns bold.
2. Type, pause a second, do some modelling, press Ctrl+Z: it undoes the modelling, and Edit shows no
   "Save Notebook Notes" steps.
3. Two models open in tabs: type in each, switch back and forth; each keeps its own note.
4. Close the notepad straight after typing and reopen it: the text is there.

## 4. Spellcheck and the Right-Click Menu

1. Type: colour, aluminium, organisation, realise, recieve. Only recieve is underlined.
2. Right-click recieve: the suggestions come first (receive), then Add to My Dictionary and Ignore.
3. Copy a line of text from another program, right-click in the note, Paste.
4. Shift + right-click still gives the browser's own menu.

## 5. Pictures, View and Share, Agent Capture

1. Paste a screenshot, a picture from a web page and a picture file copied in Explorer.
2. Images tab: select two and Copy: both are in Win+V.
3. View & Share: Copy All, then Bake to PDF and open the PDF from the path on the clipboard.
4. Copy Object needs Noble 3D Tools loaded.

## 6. SketchUp 2026

If you use 2026 on another PC, try sections 1 and 2 there too.

## 7. Not Yet Tested Inside SketchUp

- **Cards:** the cards drawn in SketchUp's own browser (their line height, icons and Open button), a real click on a
  card, the viewer over the note, and the caret after a capture.
- **Carried over from 1.0.1:** the real clipboard from SketchUp, screenshots and Explorer drops reaching the page, Edge
  started from SketchUp for the PDF, and SketchUp 2027's Ruby (offline suites ran on 2026's Ruby 3.2.2).

## 8. Provisional Defaults (Built and Recorded, Change Any)

1. **Three card kinds:** you asked for Image and Camera; Objects (Copy Object for Agents) folds too, with a third icon,
   or its long text stays.
2. **Icons:** stroke 80 rather than the house 34, chosen at 16 px beside the bold card text.
3. **Picture lines in code blocks:** a picture line inside an ordinary code block stays code, never a card, matching
   View & Share.
4. **Deleting next to a card:** Backspace at the start of the line below a card, or Delete at the end of the line
   above, first selects the card; a second press removes it.
5. **Folding as you type:** a capture typed out by hand folds when its closing fence is typed, as a second undo step;
   pastes and inserts fold in the same step.
6. **Viewer keys:** Ctrl+Enter saves; Ctrl+S does nothing anywhere (in SketchUp it saves the model).
7. **Captions:** ] and [ become ) and (, a backslash becomes /, and the length is capped at 200 characters, so the
   picture tag always reads.
8. **1.0.1's defaults still stand:**
   1. strict British -ise;
   2. Tab inserts four spaces;
   3. text wins over a picture on the clipboard;
   4. the clipboard pauses are 700 and 500 ms;
   5. the PDF is named by date, time and model;
   6. camera lengths are to 0.1 mm.

## 9. Optional: the Real Clipboard Suite

```text
96__DevTests\Na__SketchUpNotepad__DevTests__Clipboard__Suite__.rb.test
```

31 checks on the real Windows clipboard. It overwrites your clipboard and fills clipboard history, so it runs only on
your word.
