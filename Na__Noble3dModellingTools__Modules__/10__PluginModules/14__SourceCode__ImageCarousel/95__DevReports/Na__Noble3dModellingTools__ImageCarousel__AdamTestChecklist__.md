# Image Viewer 0.9.56: Your Test List in SketchUp

Merged by MANAGER__PluginUpgrade__Noble3dImageViewer, 11-Dec-2026, from the three WORKERs' checklists, which stay
beside this file with their own notes. **Not yet tested inside SketchUp** beyond your own live use during the build:
every step has passed the offline tests, with stand-ins for SketchUp, the Notepad and the browser.

Before you start: restart SketchUp 2027, or use Reload Plugin Data, then open the Image Viewer with a photo folder
chosen. Keep the Ruby Console open: it should stay free of errors throughout. Part 1 has the captures, the menu and
Clip; Part 2 the pens, highlighter, annotation and keys; Part 3 the polygons. The Capture New button, its shortcut
and the capture animation are 0.9.57, tested in the other session's list.

## Part 1. Captures, the Right-Click Menu and Clip

### 1. Taking a Capture

1. The Capture tile sits on the home row, straight after Markup.
2. Press it. The tile reads Capturing for a moment. The capture then opens in the Captures gallery, with Markup on
   and the pen chosen.
3. The capture is the view as you see it, sharp, at the screen's own size, no larger than 4,096 pixels on its long
   side.
4. Press the tile again: Viewport Capture 02 appears, and the numbers never repeat, even after a delete.

### 2. Marking Up and Switching

1. Draw on the capture with the pen, the highlighter, an annotation and a polygon.
2. Switch to Photos and back to Captures: every mark is still there.
3. The Folder tile only lights up when there are no photos. An empty Captures gallery does not light it.
4. In Captures, Save Image and the photo's Send are hidden. The capture's Send and Delete show, and Snapshot, Reveal
   and Copy Path still work.

### 3. Sending to the Notepad

1. With marks on it, press Send. A Marked Up Image card arrives in the Notepad at its cursor, captioned "Marked Up:
   Viewport Capture 01". It shows the whole capture at full size with every mark, the polygons and the highlighter
   included.
2. The capture stays in the viewer, still editable.
3. A capture with nothing drawn on it arrives as a plain card captioned "Viewport Capture 02".
4. Snapshot to Notepad on a capture: the highlighter looks as it does on screen, not lighter.

### 4. Deleting and Undoing

1. Press Delete. SketchUp asks to confirm. Answer No: the capture stays.
2. Press Delete and answer Yes: the capture goes, and the next one shows.
3. Edit then Undo in SketchUp: the capture comes back, marks and all. Redo takes it away again.
4. The undo list shows one step for each capture taken and each delete.

### 5. Saving, Reopening and the Cache

1. Save the model, close it, and open it again. The captures and their marks are all back, because the model holds
   the pictures themselves.
2. With SketchUp closed, delete this folder, then open the model again. The captures are rebuilt from the model.

```text
Na__Noble3dModellingTools__Modules__\90__AppCache__TempFilesCache\01__AppCache__ViewportCaptures
```

3. The model file grows by about a third more than each capture's picture size.
4. Cache files not used for 30 days are cleared, at most once a day.

### 6. Other Models and Reloading

1. With the viewer open, use File New: the Captures gallery empties. Open the first model again: its captures come
   back.
2. Use Reload Plugin Data with the viewer open, then reopen the viewer. Take a capture and undo it: the gallery still
   follows.

### 7. The Right-Click Menu (Added 0.9.56, M5)

1. Right-click anywhere in the viewer except the cards: the browser's own menu no longer appears.
2. Right-click in a text box, such as an annotation's words or the count box: Cut, Copy and Paste are still there.
3. Hold Ctrl and Shift and right-click: the browser's own menu shows, so DevTools stays reachable.
4. Right-click a capture card: Duplicate, Copy Image, Rename, Send to Notepad, Save As, and Delete below a line.
   Esc or a click elsewhere closes it.
5. Duplicate: the next numbered capture appears and opens, with every mark. One Edit then Undo takes it away.
6. Rename: SketchUp asks for a name. The card shows it, and one Edit then Undo puts the old name back.
7. Copy Image, then paste into Word or Paint with Ctrl+V: the whole capture with every mark arrives.
8. Save As: a Save box opens in your Pictures folder, then where you last saved. The PNG has every mark.
9. Send to Notepad and Delete do exactly what the buttons at the bottom do.
10. Right-click a photo card: Copy Image, Send to Notepad, Reveal and Copy Path. There is no Duplicate or Delete.
11. Without the Notepad loaded, Copy Image and Send to Notepad are greyed, and their tooltips say why.

### 8. Into the Notepad With the Marks (Added 0.9.56, M5)

1. Draw on a photo, then press the photo's Send. A Marked Up card arrives, captioned "Marked Up: <file name>", with
   the whole photo and every mark.
2. A photo with nothing drawn on it arrives as the file itself, as before.
3. In the Notepad, Fetch Image with a marked capture or photo on show: it arrives with its marks.
4. Fetch Image with the viewer closed: the Notepad says "Open the Image Viewer on a picture first, then Fetch Image."

### 9. Clip (Added 0.9.56, M6)

1. On a photo, zoom in on part of it. Clip sits on the bottom bar just after Capture New, in Photos only, with its
   crop-frame icon. Make the window narrow: the bar never scrolls sideways. The words shorten, the buttons close
   up a little, and in the narrowest window the two icons go, keeping their words.
2. Press Clip. It reads Clipping for a moment, then the left bar switches to Captures, the clip is selected and
   Markup opens with the pen. Its card reads "Clip 03: <photo name>", numbered with the captures.
3. The clip is exactly what you saw, at the photo's own sharpness: zoomed out of 100 percent it has more pixels than
   the screen showed. The photo's marks and polygons are in it, and a turned photo stays turned.
4. One Edit then Undo takes the clip away. The photo itself is untouched.
5. Right-click a photo card: Clip View to Captures, with the same icon, does the same for that photo, as it opens.
6. A very large photo clipped whole comes in at most 4,096 pixels on its long side.

### 10. Photos Unchanged

1. A photo folder works as it did before: Save Image, Snapshot, measuring and markup.

## Part 2. The Markup Tools

### 1. The Toolbar

1. Press Markup. The toolbar floats at the top of the photo: Pen, Highlighter, Annotation, the Polygon, Eraser, the
   options button and Done. It can be dragged by its grip.
2. The keys P, H, A and E choose the pen, the highlighter, the annotation and the eraser. Esc steps back: the mark
   in hand first, then the options, then the toolbar closes. T no longer chooses the annotation: it stays the
   Perspective tool's.
3. Click the chosen tool again for its options. The pen and highlighter icons show their chosen colours, and the
   annotation's ring shows its colour.
4. Press M from anywhere in the viewer: the toolbar opens on the pen. With another tool on, such as Count or a
   Dimension, M closes it first. With the toolbar open, M chooses the pen.
5. M does nothing while you type: in a note's words, a text box, or a typed length such as 1.2m for a selected
   dimension. Nor with Ctrl, Alt or the Windows key held.

### 2. The Pen

1. It starts in Navy, at Medium, as in IdeaSpace. Its options offer Digital, Technical and Sketchy, five weights from
   Fine to Heavy, and two rows of IdeaSpace's colours, with a sample drawn in the chosen look.
2. Draw a quick zigzag in each type. Digital is smooth, Technical has straight runs and sharp corners, and Sketchy
   wobbles like a pencil. The line is solid, never see-through.
3. A sharp corner drawn quickly comes out slightly eased, as it does in IdeaSpace.
4. Hold Shift while drawing, in each of the three types: the line runs dead straight from where you started to the
   pointer. Press Shift part way through and it snaps straight; let go and it carries on freehand from the line's
   end. It is one mark, one Ctrl and Z, and it shows in Save Image and the Notepad pictures.

### 3. The Highlighter

1. It starts in Yellow at M. It draws a flat chisel band with frayed ends, and you can see it while you draw.
2. It sits under the pen: draw the pen across it and the pen keeps its own colour.
3. It tints the photo, so the bricks show through, and where it crosses itself it is no darker.
4. Hold Shift to draw it dead straight from where you started.

### 4. Annotations

1. Press A. Click the point you want to mark, then click where the note should go, or drag from one to the other.
   The line follows the pointer, and the text box opens straight away.
2. Type the words. Enter starts a new line, and Ctrl and Enter, or a click on the photo, finishes. The words show in
   the note as you type, and the caret sits on them.
3. Esc while typing leaves nothing behind. A note left without words is not made.
4. The default is Red-orange, Thin, dashed, with a ring at the point and Body text. Its options offer Digital or
   Technical, both colour rows, four text sizes, the five line weights, solid, dashed or dotted, five ends at four
   sizes, and a pale box behind the words at four opacities and five sizes.
5. A note to the right of its point reads from the left; move it to the left of its point and it reads from the
   right, as in IdeaSpace.
6. Double-click a note's words to change them. Its own settings show in the options, and choosing one changes that
   note. Delete all the words and finish: the note goes.
7. Drag a note's words to move the note, or drag its point to move the point. Esc while dragging puts it back.
8. Each new note, change and move is one Ctrl and Z.
9. While typing, letters such as P, H, A, M and E are just letters, and right-click gives Cut, Copy and Paste.
10. Switch to SketchUp while typing, then come back: the words are still open.

### 5. The Eraser

1. Press E. In Stroke mode, drag over marks: each one you touch fades as you pass, and goes when you let go. One
   Ctrl and Z brings them all back.
2. Press Esc while still dragging: the faded marks stay.
3. It takes a note whole: touch its point, its line or its words.
4. In Part mode it rubs out just the part it passes over a pen or highlighter line, and takes a note whole.

### 6. Saving With the Model

1. Mark up two photos with every tool, save the model, close it and open it again. Every mark is back, notes
   included, with all their settings.
2. Marks made before today still show, the old pen drawn as Digital.
3. Ctrl and Z and Ctrl and Y in the viewer step through the marks; the model keeps one Image Viewer Markup step for
   each save.

### 7. On Viewport Captures

1. Take a capture and mark it up with every tool, as on a photo.
2. Duplicate the capture from its right-click menu: the copy has every mark.
3. Delete the capture, then Edit and Undo in SketchUp: it comes back with its marks.

### 8. Pictures Out

1. Save Image: the full-size picture shows every mark, notes included, with the highlighter tinting the photo as on
   screen.
2. Snapshot to Notepad and Send to Notepad: the same, and the highlighter is not lighter than on screen.

### 9. Worth a Close Look

1. The words of a note use Open Sans when it is installed, or Segoe UI. Say if you would rather another font.
2. At a very high zoom the text box's caret may sit a little off the words: say if it bothers you.
3. Annotation sizes follow the screen when they are made, like every mark: a note made zoomed out looks larger when
   you zoom in.

## Part 3. Polygons

1. Open the Image Viewer, choose a photo folder, press Markup, then the polygon button (or G).
2. Click the corners of an area; close it by clicking the first corner, pressing Enter or double-clicking. It fills in
   Red-orange at 25% with a solid edge.
3. Backspace takes the last corner off while drawing; Esc drops the polygon being drawn.
4. Press the polygon button again: pick Yellow, Blue or Green, and 10, 25, 50 or 75% fill.
5. Click a polygon to select it: change its colour or fill from the same options, or press Delete. Ctrl+Z and
   Ctrl+Y undo and redo each step.
6. Polygons appear in Save Image, Snapshot to Notepad and a capture's Send to Notepad.
7. Close and reopen the viewer, then the model: the polygons come back with the photo.
8. Capture the viewport, draw a polygon on the capture, then delete the capture: its polygons go, and one Ctrl+Z in
   SketchUp brings both back.
