# Na SketchUp Notepad 1.0.8: Final Test Checklist for Adam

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
4. Copy Object for Agents (1.0.4): select a group, then a component inside an open group. The block lists name, type, id, tag, size and origin only, with no Agent Outliner, flag, thread or reply lines, and works without Noble 3D Tools loaded.
5. **The toolbar (1.0.6, tiles since 1.0.8):** the Notes tab's buttons read Camera, Objects, Fetch and Save, each a
   navy picture over its word, all on one row. Hover one: it turns a cool grey and the tooltip starts with its full
   name. Narrow the window to its minimum: every bar stays on one row.
6. **The toast (1.0.8):** View & Share, Bake to PDF. A card pops up in the middle: a spinning ring, "Baking the PDF",
   then the same card turns into "PDF baked" with a tick that draws itself and the PDF's file name. It leaves by
   itself after about 3 seconds; hold the pointer on it and it stays. Copy All shows "Copied". If the clipboard is
   busy the card is red, shakes, and says another app was holding the clipboard.
7. **The look (1.0.8):** no Notepad title; the tabs read Notepad, Images and View & Share, each with an icon, and only
   the open tab is taupe. On View & Share and on Images the bar is at the foot, under the view or the pictures. On
   Images, select two pictures: Copy shows a small 2; Remove Unused shows how many it would remove.

## 6. The Image Viewer Link (New in 1.0.5, With Noble 3D Tools 0.9.55)

1. Restart SketchUp first: both plugins have new Ruby files.
2. **Send to Notepad:** open the Image Viewer on a photo and press Send to Notepad (bottom bar). The Notepad opens or
   comes forward and the photo goes in at the cursor as one Image card, the same as a paste. It is in the Images tab.
3. **Snapshot to Notepad, no marks:** zoom into a corner and press Snapshot to Notepad. The picture is what you see,
   cropped to the photo, and its card is a plain Image card.
4. **Snapshot to Notepad, marked up:** add a dimension and a pen mark, then press it again. The card reads "Marked Up
   Image 03" with an amber edge, and its detail says the photo and the zoom, such as "Front at 150%". Open the card:
   the dimension and the mark are in the picture.
5. **From the Notepad, with the marks (1.0.7, needs Noble 3D Tools 0.9.56):** draw on a capture or photo in the
   viewer (a polygon, an arrow, some handwriting), then press Fetch in the Notepad. The card reads "Marked Up Image",
   and the picture is the whole image with every mark, not the view's zoom. A photo with nothing drawn on it comes
   in as a plain Image card; a capture always comes baked, with its "Viewport Capture NN" caption. Right-click in
   the note for Fetch Snapshot, which brings in the view at its zoom.
6. **Refusals on the status line:** the viewer closed, or open with no photo, then Fetch Image and Fetch Snapshot each
   say to open a photo first.
7. **Notepad closed:** close it, then press Send to Notepad in the viewer. The Notepad opens and the picture goes at
   the end of the note.
8. **A narrow viewer:** make the viewer narrow; the two buttons shorten to Snapshot and Send Photo.
9. **Save the model, reopen it:** the pictures are still there, as pasted pictures are.

## 7. SketchUp 2026

If you use 2026 on another PC, try sections 1 and 2 there too.

## 8. Not Yet Tested Inside SketchUp

- **Cards:** the cards drawn in SketchUp's own browser (their line height, icons and Open button), a real click on a
  card, the viewer over the note, and the caret after a capture.
- **Toolbar icons (1.0.6):** the icons drawn by SketchUp's own browser at your screen's scale.
- **The toast and the new look (1.0.8):** section 5 items 6 and 7. Offline the real page ran in headless Edge with the
  stubs: the card's motion, timing, hover and click, the icons restarting, the bars at the foot and the colours. The
  bake's real answer from SketchUp, and SketchUp's own browser drawing the frosted card, are not yet seen.
- **Fetch with the marks (1.0.7):** section 6 item 5. Offline, the Notepad's side passed against a stand-in viewer
  and against the real viewer's Ruby (0.9.56); the viewer's page bake was not part of these tests.
- **Image Viewer link (1.0.5):** all of section 6. Offline, the real viewer page and the real Notepad page were
  driven in headless Edge with Ruby answered by stubs; the Ruby on both sides ran on SketchUp 2026's Ruby against
  doubles.
- **Carried over from 1.0.1:** the real clipboard from SketchUp, screenshots and Explorer drops reaching the page, Edge
  started from SketchUp for the PDF, and SketchUp 2027's Ruby (offline suites ran on 2026's Ruby 3.2.2).

## 9. Provisional Defaults (Built and Recorded, Change Any)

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
8. **Image Viewer link (1.0.5):**
   1. Send to Notepad sends the photo file itself, with no marks; Snapshot to Notepad bakes the view with them.
   2. A snapshot is cropped to the photo and its marks, at the screen's size, as a PNG.
   3. "Marked up" means anything drawn over the photo: marks, dimensions, angles, counts, guides.
   4. Its caption is "Marked Up: <photo> at <zoom>%"; a snapshot with nothing drawn, or a plain Send, has none.
   5. The Notepad closed or still loading: the picture goes at the end of the note, not at the cursor.
   6. Files over 40 MB are refused.
   7. Fetch Snapshot is on the right-click menu only, to keep the toolbar short.
9. **Toolbar (1.0.6):**
   1. The words are Camera, Objects, Fetch and Save; the full names stay in the tooltips and the right-click menu.
   2. Camera and Objects use their cards' drawings; since 1.0.8 the icons are 24 px navy tiles, no filter.
10. **The toast and the look (1.0.8):**
   1. The toast is used by View & Share's two actions only; the footer keeps the full words for everything.
   2. Success is navy, failure the Notepad's red (#a33b2b), working navy.
   3. A success stays 2.8 s, a failure 7 s; a working card stays while the job runs, up to 2 minutes.
   4. Tiles and tab icons at the Image Viewer's weight (stroke 60): 24 px on the tiles, 18 px on the tabs.
   5. The Images bar moved to the foot as well, so all three tabs match; the block viewer's Save is navy.
   6. Under 470 px wide the logo is hidden so the tabs keep one row.
11. **Fetch with the marks (1.0.7):**
   1. An older viewer that cannot bake (0.9.55) still gets the photo itself, without its marks.
   2. A viewer that can bake but fails says so on the status line and sends nothing: never the picture without its
      marks in its place.
12. **1.0.1's defaults still stand:**
   1. strict British -ise;
   2. Tab inserts four spaces;
   3. text wins over a picture on the clipboard;
   4. the clipboard pauses are 700 and 500 ms;
   5. the PDF is named by date, time and model;
   6. camera lengths are to 0.1 mm.

## 10. Optional: the Real Clipboard Suite

```text
96__DevTests\Na__SketchUpNotepad__DevTests__Clipboard__Suite__.rb.test
```

31 checks on the real Windows clipboard. It overwrites your clipboard and fills clipboard history, so it runs only on
your word. Since 11-Dec-2026 it also needs NA_REAL_CLIPBOARD=1 set, and prints SKIPPED without it: an agent's sweep
over every suite ran it by mistake that day.
