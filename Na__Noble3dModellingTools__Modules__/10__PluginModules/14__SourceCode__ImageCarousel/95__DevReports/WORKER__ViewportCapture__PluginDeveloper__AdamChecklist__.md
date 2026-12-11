# Viewport Capture: Checklist for Adam in SketchUp

Written by WORKER__ViewportCapture__PluginDeveloper, 11-Dec-2026. **Not yet tested inside SketchUp.** Every step below
has passed in the offline tests, with stand-ins for SketchUp, the Notepad and the browser. None of them has run in a
real SketchUp yet.

Before you start: restart SketchUp 2027, or use Reload Plugin Data, then open the Image Viewer with a photo folder
chosen. Keep the Ruby Console open: it should stay free of errors throughout.

## 1. Taking a Capture

1. The Capture tile sits on the home row, straight after Markup.
2. Press it. The tile reads Capturing for a moment. The capture then opens in the Captures gallery, with Markup on
   and the pen chosen.
3. The capture is the view as you see it, sharp, at the screen's own size, no larger than 4,096 pixels on its long
   side.
4. Press the tile again: Viewport Capture 02 appears, and the numbers never repeat, even after a delete.

## 2. Marking Up and Switching

1. Draw on the capture with the pen, the highlighter, an annotation and a polygon.
2. Switch to Photos and back to Captures: every mark is still there.
3. The Folder tile only lights up when there are no photos. An empty Captures gallery does not light it.
4. In Captures, Save Image and the photo's Send are hidden. The capture's Send and Delete show, and Snapshot, Reveal
   and Copy Path still work.

## 3. Sending to the Notepad

1. With marks on it, press Send. A Marked Up Image card arrives in the Notepad at its cursor, captioned "Marked Up:
   Viewport Capture 01". It shows the whole capture at full size with every mark, the polygons and the highlighter
   included.
2. The capture stays in the viewer, still editable.
3. A capture with nothing drawn on it arrives as a plain card captioned "Viewport Capture 02".
4. Snapshot to Notepad on a capture: the highlighter looks as it does on screen, not lighter.

## 4. Deleting and Undoing

1. Press Delete. SketchUp asks to confirm. Answer No: the capture stays.
2. Press Delete and answer Yes: the capture goes, and the next one shows.
3. Edit then Undo in SketchUp: the capture comes back, marks and all. Redo takes it away again.
4. The undo list shows one step for each capture taken and each delete.

## 5. Saving, Reopening and the Cache

1. Save the model, close it, and open it again. The captures and their marks are all back, because the model holds
   the pictures themselves.
2. With SketchUp closed, delete this folder, then open the model again. The captures are rebuilt from the model.

```text
Na__Noble3dModellingTools__Modules__\90__AppCache__TempFilesCache\01__AppCache__ViewportCaptures
```

3. The model file grows by about a third more than each capture's picture size.
4. Cache files not used for 30 days are cleared, at most once a day.

## 6. Other Models and Reloading

1. With the viewer open, use File New: the Captures gallery empties. Open the first model again: its captures come
   back.
2. Use Reload Plugin Data with the viewer open, then reopen the viewer. Take a capture and undo it: the gallery still
   follows.

## 7. The Right-Click Menu (Added 0.9.56, M5)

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

## 8. Into the Notepad With the Marks (Added 0.9.56, M5)

1. Draw on a photo, then press the photo's Send. A Marked Up card arrives, captioned "Marked Up: <file name>", with
   the whole photo and every mark.
2. A photo with nothing drawn on it arrives as the file itself, as before.
3. In the Notepad, Fetch Image with a marked capture or photo on show: it arrives with its marks.
4. Fetch Image with the viewer closed: the Notepad says "Open the Image Viewer on a picture first, then Fetch Image."

## 9. Clip (Added 0.9.56, M6)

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

## 10. Photos Unchanged

1. A photo folder works as it did before: Save Image, Snapshot, measuring and markup.
