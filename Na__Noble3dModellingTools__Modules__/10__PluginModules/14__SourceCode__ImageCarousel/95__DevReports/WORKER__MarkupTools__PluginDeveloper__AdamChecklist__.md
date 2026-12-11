# Markup Tools: Checklist for Adam in SketchUp

Written by WORKER__MarkupTools__PluginDeveloper, 11-Dec-2026. **Not yet tested inside SketchUp.** Every step below
has passed in the offline tests, with stand-ins for SketchUp, the Notepad and the browser. None of them has run in a
real SketchUp yet.

Before you start: restart SketchUp 2027, or use Reload Plugin Data, then open the Image Viewer with a photo folder
chosen. Keep the Ruby Console open: it should stay free of errors throughout.

## 1. The Toolbar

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

## 2. The Pen

1. It starts in Navy, at Medium, as in IdeaSpace. Its options offer Digital, Technical and Sketchy, five weights from
   Fine to Heavy, and two rows of IdeaSpace's colours, with a sample drawn in the chosen look.
2. Draw a quick zigzag in each type. Digital is smooth, Technical has straight runs and sharp corners, and Sketchy
   wobbles like a pencil. The line is solid, never see-through.
3. A sharp corner drawn quickly comes out slightly eased, as it does in IdeaSpace.
4. Hold Shift while drawing, in each of the three types: the line runs dead straight from where you started to the
   pointer. Press Shift part way through and it snaps straight; let go and it carries on freehand from the line's
   end. It is one mark, one Ctrl and Z, and it shows in Save Image and the Notepad pictures.

## 3. The Highlighter

1. It starts in Yellow at M. It draws a flat chisel band with frayed ends, and you can see it while you draw.
2. It sits under the pen: draw the pen across it and the pen keeps its own colour.
3. It tints the photo, so the bricks show through, and where it crosses itself it is no darker.
4. Hold Shift to draw it dead straight from where you started.

## 4. Annotations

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

## 5. The Eraser

1. Press E. In Stroke mode, drag over marks: each one you touch fades as you pass, and goes when you let go. One
   Ctrl and Z brings them all back.
2. Press Esc while still dragging: the faded marks stay.
3. It takes a note whole: touch its point, its line or its words.
4. In Part mode it rubs out just the part it passes over a pen or highlighter line, and takes a note whole.

## 6. Saving With the Model

1. Mark up two photos with every tool, save the model, close it and open it again. Every mark is back, notes
   included, with all their settings.
2. Marks made before today still show, the old pen drawn as Digital.
3. Ctrl and Z and Ctrl and Y in the viewer step through the marks; the model keeps one Image Viewer Markup step for
   each save.

## 7. On Viewport Captures

1. Take a capture and mark it up with every tool, as on a photo.
2. Duplicate the capture from its right-click menu: the copy has every mark.
3. Delete the capture, then Edit and Undo in SketchUp: it comes back with its marks.

## 8. Pictures Out

1. Save Image: the full-size picture shows every mark, notes included, with the highlighter tinting the photo as on
   screen.
2. Snapshot to Notepad and Send to Notepad: the same, and the highlighter is not lighter than on screen.

## 9. Worth a Close Look

1. The words of a note use Open Sans when it is installed, or Segoe UI. Say if you would rather another font.
2. At a very high zoom the text box's caret may sit a little off the words: say if it bothers you.
3. Annotation sizes follow the screen when they are made, like every mark: a note made zoomed out looks larger when
   you zoom in.
