// =============================================================================
// NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - MARKUP TOOL
//
// FILE       : Na__Noble3dModellingTools__ImageCarousel__MarkupTool__.js
// PURPOSE    : Mark up a photo with a pen, a highlighter in a choice of colours
//              and an eraser, from a floating toolbar over the photo. The marks
//              sit on the photo itself, so they pan, zoom and rotate with it,
//              and they are kept in the SketchUp model, one entry per photo, so
//              they are there again the next time the model is opened.
//
// DESIGN     : Self-contained feature file, like the Measurement overlay and the
//              Count tool. It talks to the viewer through
//              window.Na__ImageViewer__Core (drawing, shared undo history,
//              active-tool hand-off) and to Ruby through the SketchUp bridge:
//                markup_save(json)  -> Ruby checks and holds a photo's marks,
//                                      then writes them to the model dictionary
//                Na__ImageViewer__OnMarkupLoaded(map)  <- the model's marks for
//                                      the photos in the chosen folder
//                Na__ImageViewer__MarkupOnSaved(result) <- the write has landed
//              A stroke is { k:'pen'|'hl', c:'#rrggbb', w:image px, p:[x,y,...] };
//              an annotation is { k:'an', ... } (region Annotations).
//              In memory the points are in the viewer's image space (origin at
//              the photo's centre). In the model they are in photo pixels (origin
//              at the top-left) with the photo's size beside them, so a stroke
//              lands on the same detail whatever the viewer is doing, and a copy
//              of the photo at another size (same shape) takes the marks scaled.
//              Strokes are never edited in place: the shared undo history keeps
//              plain copies of the list, and the eraser swaps strokes for new ones.
//
// INTERACTION: The Markup button, or M from anywhere in the viewer, opens the
//              toolbar (M on the pen): pen (P), highlighter (H), annotation (A),
//              eraser (E). Drag on the photo to mark; Shift held draws the pen or
//              the highlighter straight from where it started; with the
//              annotation, click the point and then where the note goes. Click the
//              chosen tool again, or the circles button, for its options. The eraser
//              takes whole marks (Stroke: they fade as it passes and go when it is
//              let go) or rubs out part of one (Part). Right-drag pans
//              and the wheel zooms without leaving the tool; Ctrl+Z and Ctrl+Y
//              step through the marks with everything else; Esc closes the
//              options, then the tool. Marks stay on the photo under every other
//              tool.
// =============================================================================

(function() {
    'use strict';

    // -------------------------------------------------------------------------
    // REGION | Guard - require the viewer Core API
    // -------------------------------------------------------------------------

    var na_core = window.Na__ImageViewer__Core;
    if (!na_core) { return; }
    if (typeof na_core.registerHistory !== 'function' || typeof na_core.claimTool !== 'function') { return; }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Constants
    // -------------------------------------------------------------------------

    var NA_TOOL_NAME    = 'markup';
    var NA_PX_PER_MM    = 4;        // the photo hand: IdeaSpace's board millimetres as screen px at the zoom a mark is made
    var NA_HL_ALPHA     = 0.55;     // IdeaSpace's highlighter: 0.55 ...
    var NA_HL_BLEND     = 'multiply';   // ... multiplied over the photo, so it tints and never paints over
    var NA_MIN_STEP_PX  = 0.75;     // screen px the pointer travels before the next point is kept (IdeaSpace MinStepPx)
    var NA_SIMPLIFY_PX  = 0.6;      // screen px a finished stroke may stray from its smoothed path (IdeaSpace SimplifyPx)
    var NA_SMOOTH_PASSES = 2;       // passes of a three-point moving average, the ends kept (IdeaSpace Passes)
    var NA_ERASE_STEP   = 0.5;      // the eraser samples the pointer's path every half radius
    var NA_MAX_POINTS   = 20000;    // points in one stroke
    var NA_MAX_STROKES  = 5000;     // strokes on one photo
    var NA_ASPECT_TOL   = 0.01;     // how far a photo's shape may differ from the one marked
    var NA_TOAST_MS     = 2400;
    var NA_PRECISION    = 100;      // marks are kept to 0.01 of a photo pixel

    // IdeaSpace's palette (Ids__Freehand__Config__.json), shared with the Polygon
    // tool by name and hex (contract 4.4). White is the viewer's own, for dark photos.
    var NA_INK_ROW = [
        { c: '#172b3a', n: 'Navy'       }, { c: '#e15c3e', n: 'Red-orange' }, { c: '#1e1e1e', n: 'Ink'    },
        { c: '#2f6fd0', n: 'Blue'       }, { c: '#2f9e44', n: 'Green'      }, { c: '#7048e8', n: 'Purple' },
        { c: '#8a5a3c', n: 'Sepia'      }, { c: '#868e96', n: 'Grey'       }
    ];
    var NA_SOFT_ROW = [
        { c: '#5f7a92', n: 'Slate'      }, { c: '#f0907a', n: 'Coral'      }, { c: '#6b6b6b', n: 'Graphite' },
        { c: '#7fa7e8', n: 'Cornflower' }, { c: '#7fc28e', n: 'Sage'       }, { c: '#ae9cf0', n: 'Lavender' },
        { c: '#c9a27e', n: 'Sand'       }, { c: '#b9bfc5', n: 'Silver'     }, { c: '#ffffff', n: 'White'    }
    ];
    var NA_HL_MAIN = [
        { c: '#86fa16', n: 'Green highlighter'  }, { c: '#ffee00', n: 'Yellow highlighter' }, { c: '#6ffff6', n: 'Blue highlighter'   },
        { c: '#b38fff', n: 'Purple highlighter' }, { c: '#ff99f8', n: 'Pink highlighter'   }, { c: '#ffa53d', n: 'Orange highlighter' },
        { c: '#ff6b6b', n: 'Red highlighter'    }, { c: '#4da6ff', n: 'Sky highlighter'    }
    ];
    var NA_HL_PASTEL = [
        { c: '#b8ed8c', n: 'Pale green highlighter'  }, { c: '#fff17e', n: 'Pale yellow highlighter' }, { c: '#9be4ed', n: 'Pale blue highlighter'   },
        { c: '#cab4f2', n: 'Pale purple highlighter' }, { c: '#f6bfef', n: 'Pale pink highlighter'   }, { c: '#ffce9b', n: 'Peach highlighter'       },
        { c: '#f6b6b6', n: 'Coral highlighter'       }, { c: '#b4d2f6', n: 'Powder blue highlighter' }
    ];
    // IdeaSpace's standard weights (Ids__StandardSizes__Config__.json) and highlighter sizes, in mm
    var NA_PEN_WEIGHTS = [ { mm: 0.35, n: 'Fine' }, { mm: 0.5, n: 'Thin' }, { mm: 0.7, n: 'Medium' }, { mm: 1, n: 'Thick' }, { mm: 2, n: 'Heavy' } ];
    var NA_HL_SIZES    = [ { mm: 3, n: 'XS' }, { mm: 4.5, n: 'S' }, { mm: 6, n: 'M' }, { mm: 9, n: 'L' }, { mm: 12, n: 'XL' } ];
    var NA_PEN_TYPES   = [
        { t: 'digital',   n: 'Digital',   tip: 'Digital: a smooth line' },
        { t: 'technical', n: 'Technical', tip: 'Technical: one even width, straight runs, sharp corners' },
        { t: 'sketchy',   n: 'Sketchy',   tip: 'Sketchy: a loose hand, with overshoots and searching lines' }
    ];
    var NA_DEFAULT_MM  = { pen: 0.7, hl: 6 };   // a stroke saved before the weights were kept is read at these
    var NA_FADE        = 0.25;      // IdeaSpace's eraser: a mark it touches fades to this until it is let go

    // IdeaSpace's leader (Na__LayoutEditor__LeaderGeometry__.js, the Layout
    // Editor's Leader__Config, Ids__LeaderLine__Config__.json). Its paper mm
    // are scaled by the photo hand: the viewer's Body text is 4 mm where
    // IdeaSpace's leader text is 2.5 mm, so every leader distance is x1.6.
    var NA_AN_HAND = 4 / 2.5;
    var NA_AN = {
        stubMm      : 3 * NA_AN_HAND,     // StubMm: the level run at each end ...
        stubMax     : 0.25,               // ... at most this much of the run (StubMaxFraction)
        tension     : 0.5,                // CurveTension: an even S
        gapMm       : 1 * NA_AN_HAND,     // TextGapMm: clear between the line's end and the words
        minMm       : 2 * NA_AN_HAND,     // MinLengthMm: a press let go nearer than this is a click
        dashMm      : 0.8 * NA_AN_HAND,   // DashMm, at least; a heavier line gets longer dashes
        stepMm      : 0.4 * NA_AN_HAND,   // CURVE_STEP_MM ...
        curveMin    : 12,                 // ... CURVE_MIN ...
        curveMax    : 72,                 // ... CURVE_MAX
        cap         : 0.72,               // CAP_HEIGHT
        descent     : 0.25,               // DESCENT
        lineSpacing : 1.3,                // LineSpacing
        weight      : 600,                // FontWeight
        font        : "'Open Sans', 'Segoe UI', Helvetica, Arial, sans-serif",
        hitPx       : 6                   // screen px a press may miss a note or its point by
    };
    var NA_AN_TEXT    = [ { mm: 3, n: 'Caption' }, { mm: 4, n: 'Body' }, { mm: 6, n: 'Subheading' }, { mm: 8, n: 'Heading' } ];
    var NA_AN_ENDS    = [ { e: 'circle', n: 'Circle' }, { e: 'dot', n: 'Dot' }, { e: 'open-arrow', n: 'Open' }, { e: 'closed-arrow', n: 'Closed' }, { e: 'none', n: 'None' } ];
    var NA_AN_END_MM  = [ { mm: 2, n: 'S' }, { mm: 2.5, n: 'M' }, { mm: 4, n: 'L' }, { mm: 6, n: 'XL' } ];   // IdeaSpace's 1.2, 1.6, 2.4, 3.6 mm x1.6, rounded
    var NA_AN_LINES   = [ { ls: 'solid', n: 'Solid' }, { ls: 'dashed', n: 'Dashed' }, { ls: 'dotted', n: 'Dotted' } ];
    var NA_AN_TYPES   = [
        { t: 'digital',   n: 'Digital',   tip: 'Digital: the curved leader' },
        { t: 'technical', n: 'Technical', tip: 'Technical: straight runs and sharp corners' }
    ];
    var NA_AN_BOX         = '#f2f4f5';    // IdeaSpace's box colour
    var NA_AN_BOX_OPACITY = [ { v: 0.25, n: '25%' }, { v: 0.5, n: '50%' }, { v: 0.75, n: '75%' }, { v: 1, n: '100%' } ];
    var NA_AN_BOX_EXTEND  = [ { v: -0.5, n: 'Tight' }, { v: 0, n: 'Fit' }, { v: 1, n: '+1' }, { v: 2, n: '+2' }, { v: 4, n: '+4' } ];   // IdeaSpace's mm, x NA_AN_HAND
    var NA_AN_DEFAULT     = { colour: '#e15c3e', mm: 0.5, fs: 4, end: 'circle', endMm: 2.5, line: 'dashed' };

    var NA_TOOLS = {
        pen    : { label: 'Pen' },
        hl     : { label: 'Highlighter' },
        annotation : { label: 'Annotation' },
        eraser : {
            label   : 'Eraser',
            sizes   : [ { s: 8, n: 'Small' }, { s: 14, n: 'Medium' }, { s: 24, n: 'Large' } ]
        }
    };

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Feature State
    // -------------------------------------------------------------------------

    var na_active      = false;
    var na_tool        = 'hl';                                       // the picture's toolbar opens on the highlighter
    var na_pen         = { colour: '#172b3a', mm: 0.7, type: 'digital' };   // mm: the weight; NA_PX_PER_MM screen px a mm when marking
    var na_hl          = { colour: '#ffee00', mm: 6 };
    var na_eraser      = { mode: 'stroke', size: 14 };               // size: the eraser's radius, screen px
    var na_an          = {                                           // the annotation: Red-orange, Thin, dashed, a Circle at M, Body text
        colour: NA_AN_DEFAULT.colour, mm: NA_AN_DEFAULT.mm, fs: NA_AN_DEFAULT.fs, type: 'digital',
        end: NA_AN_DEFAULT.end, endMm: NA_AN_DEFAULT.endMm, line: NA_AN_DEFAULT.line,
        box: false, boxOpacity: 1, boxExtend: 0
    };

    var na_marksByKey    = {};    // image key -> [ stroke ], image space (origin at the photo's centre)
    var na_sizeByKey     = {};    // image key -> { w, h }: the photo's pixel size
    var na_storedByKey   = {};    // image key -> the model's entry, until the photo is shown and it becomes strokes
    var na_mismatchByKey = {};    // image key -> { w, h } of marks in the model that do not fit this photo
    var na_sentByKey     = {};    // image key -> the text last sent to (or read back from) the model

    var na_live        = null;    // the stroke being drawn
    var na_scratch     = null;    // the canvas a highlighter stroke is drawn on before it is laid on the photo
    var na_erase       = null;    // { last, pushed, changed, doomed } while the eraser is down
    var na_note        = null;    // a note being placed: { key, tip, at, down, phase: 'drag' | 'aim', draft }
    var na_move        = null;    // a note or its point being dragged: { key, index, what, from, orig, moved }
    var na_edit        = null;    // a note's words being typed: { key, index (-1: new), rec, orig }
    var na_editor      = null;    // the text box they are typed in
    var na_hoverNote   = false;   // the pointer is on a note or its point (the Annotation tool's move cursor)
    var na_measure     = null;    // a context for measuring words
    var na_baseline    = null;    // where a line box puts the baseline, a fraction of the font size
    var na_noteCache   = typeof WeakMap === 'function' ? new WeakMap() : null;   // note -> its layout
    var na_press       = null;    // a right or middle press that pans
    var na_cursor      = null;    // pointer in canvas px while over the photo
    var na_drawQueued  = false;
    var na_flyoutOpen  = false;
    var na_barDrag     = null;    // { dx, dy } while the toolbar is dragged by its grip
    var na_barMoved    = false;
    var na_toastTimer  = null;
    var na_lastSave    = null;    // the last answer Ruby sent for a write

    var na_registered  = {};      // id -> a tool another feature file put in the pill (registerTool)
    var na_inited      = false;   // Init has run: a tool registered from now on is wired at once

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | DOM Handles
    // -------------------------------------------------------------------------

    var na_canvas     = null;
    var na_wrap       = null;
    var na_btnTool    = null;
    var na_bar        = null;
    var na_pill       = null;
    var na_grip       = null;
    var na_btnOptions = null;
    var na_btnDone    = null;
    var na_flyout     = null;
    var na_toast      = null;
    var na_toolBtns   = {};

    function Na__ImageViewerMarkup__El(id) {
        return document.getElementById(id);
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Small Helpers
    // -------------------------------------------------------------------------

    function Na__ImageViewerMarkup__Key() {
        return na_core.getImageKey();
    }

    function Na__ImageViewerMarkup__Round(v) {
        return Math.round(v * NA_PRECISION) / NA_PRECISION;
    }

    function Na__ImageViewerMarkup__Esc(text) {
        return String(text).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
    }

    // The pen or highlighter settings, whichever tool is chosen.
    function Na__ImageViewerMarkup__Ink() {
        if (na_tool === 'annotation') return na_an;
        return na_tool === 'pen' ? na_pen : na_hl;
    }

    // The chosen pen's or highlighter's width on screen, px.
    function Na__ImageViewerMarkup__InkPx() {
        return Na__ImageViewerMarkup__Ink().mm * NA_PX_PER_MM;
    }

    function Na__ImageViewerMarkup__List(key) {
        if (!na_marksByKey[key]) na_marksByKey[key] = [];
        return na_marksByKey[key];
    }

    function Na__ImageViewerMarkup__HasMarks(key) {
        if (!key) return false;
        var list = na_marksByKey[key];
        if (list) return list.length > 0;
        var stored = na_storedByKey[key];
        return !!(stored && stored.strokes && stored.strokes.length && !na_mismatchByKey[key]);
    }

    // The pointer in canvas pixels, as the other tools take it.
    function Na__ImageViewerMarkup__CanvasPoint(e) {
        var rect  = na_canvas.getBoundingClientRect();
        var ratio = na_core.getRatio();
        return { x: (e.clientX - rect.left) * ratio, y: (e.clientY - rect.top) * ratio };
    }

    // The pointer on the photo, in image space. inside says whether it is over the
    // photo itself; clamp holds a point that is not inside to the photo's edge.
    function Na__ImageViewerMarkup__ImagePoint(e, clamp) {
        var p    = Na__ImageViewerMarkup__CanvasPoint(e);
        var img  = na_core.screenToImg(p.x, p.y);
        var size = na_core.getImageSize();
        var hw   = size.w / 2, hh = size.h / 2;
        var inside = Math.abs(img.x) <= hw && Math.abs(img.y) <= hh;
        if (clamp) {
            img.x = Math.max(-hw, Math.min(hw, img.x));
            img.y = Math.max(-hh, Math.min(hh, img.y));
        }
        return { x: img.x, y: img.y, inside: inside };
    }

    // Screen px to photo px at the current zoom: marks keep the size they were
    // made at on the screen, and scale with the photo from then on.
    function Na__ImageViewerMarkup__ToImagePx(screenPx) {
        return screenPx * na_core.getRatio() / na_core.getZoom();
    }

    function Na__ImageViewerMarkup__ScheduleDraw() {
        if (na_drawQueued) return;
        na_drawQueued = true;
        window.requestAnimationFrame(function() {
            na_drawQueued = false;
            na_core.requestDraw();
        });
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Per-Image State And History
    // -------------------------------------------------------------------------
    // The undo history lives in the viewer Core and is shared with the other
    // tools. A snapshot is a copy of the stroke list: strokes are never edited
    // in place, so the strokes themselves can be shared between snapshots.

    function Na__ImageViewerMarkup__Snapshot(key) {
        return (na_marksByKey[key] || []).slice();
    }

    function Na__ImageViewerMarkup__Restore(key, snap) {
        if (snap) na_marksByKey[key] = snap.slice();
        else      delete na_marksByKey[key];
    }

    function Na__ImageViewerMarkup__OnHistoryChanged(reason) {
        if (reason !== 'undo' && reason !== 'redo') return;
        na_live  = null;
        na_erase = null;
        na_note  = null;
        na_move  = null;
        if (na_edit) Na__ImageViewerMarkup__AbandonEdit();
        Na__ImageViewerMarkup__Changed(Na__ImageViewerMarkup__Key());
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Saving To The Model And Reading It Back
    // -------------------------------------------------------------------------

    // One photo's marks as they are kept in the model: photo pixels, origin at the
    // photo's top-left, to 0.01 px, beside the photo's size.
    function Na__ImageViewerMarkup__Serialise(key) {
        var size = na_sizeByKey[key];
        if (!key || !size) return null;
        var halfW = size.w / 2, halfH = size.h / 2;
        var list  = na_marksByKey[key] || [];
        return {
            path    : key,
            w       : size.w,
            h       : size.h,
            strokes : list.map(function(s) {
                var p = new Array(s.p.length);
                for (var i = 0; i < s.p.length; i += 2) {
                    p[i]     = Na__ImageViewerMarkup__Round(s.p[i] + halfW);
                    p[i + 1] = Na__ImageViewerMarkup__Round(s.p[i + 1] + halfH);
                }
                if (s.k === 'an') return Na__ImageViewerMarkup__NoteOut(s, p);
                var out = { k: s.k, c: s.c, w: Math.max(0.01, Na__ImageViewerMarkup__Round(s.w)), p: p };
                if (s.m > 0) out.m = Na__ImageViewerMarkup__Round(s.m);
                if (s.t === 'technical' || s.t === 'sketchy') out.t = s.t;
                return out;
            })
        };
    }

    // Hand a photo's marks to Ruby, unless the model already has exactly these.
    function Na__ImageViewerMarkup__Send(key) {
        var entry = Na__ImageViewerMarkup__Serialise(key);
        if (!entry) return;
        var text = JSON.stringify(entry);
        if (na_sentByKey[key] === text) return;
        na_sentByKey[key] = text;
        if (window.sketchup && typeof window.sketchup.markup_save === 'function') {
            window.sketchup.markup_save(text);
        }
    }

    // The marks of a photo changed: save them, and bring the buttons up to date.
    function Na__ImageViewerMarkup__Changed(key) {
        if (key) Na__ImageViewerMarkup__Send(key);
        Na__ImageViewerMarkup__SyncMarkers();
        Na__ImageViewerMarkup__RefreshBar();
        na_core.requestDraw();
    }

    // Turn the model's entry for a photo into strokes, now the photo's own size is
    // known. The same size takes the marks as they are; another size of the same
    // shape takes them scaled; any other shape is left alone, in the model.
    function Na__ImageViewerMarkup__Materialise(key) {
        var entry = na_storedByKey[key];
        var size  = na_core.getImageSize();
        if (!key || !entry || na_marksByKey[key] || !size || !size.w || !size.h) return;

        var sw = Number(entry.w), sh = Number(entry.h);
        if (!(sw > 0) || !(sh > 0)) { delete na_storedByKey[key]; return; }

        var scale;
        if (sw === size.w && sh === size.h) {
            scale = 1;
        } else if (Math.abs(sw / sh - size.w / size.h) <= NA_ASPECT_TOL * (sw / sh)) {
            scale = size.w / sw;
        } else {
            na_mismatchByKey[key] = { w: sw, h: sh };
            return;
        }

        delete na_mismatchByKey[key];
        delete na_storedByKey[key];
        na_sizeByKey[key] = { w: size.w, h: size.h };
        var halfW = size.w / 2, halfH = size.h / 2;
        var strokes = [];
        (entry.strokes || []).forEach(function(raw) {
            if (raw && raw.k === 'an') {
                var note = Na__ImageViewerMarkup__NoteIn(raw, scale, halfW, halfH);
                if (note) strokes.push(note);
                return;
            }
            if (!raw || (raw.k !== 'pen' && raw.k !== 'hl') || !Array.isArray(raw.p) || raw.p.length < 2 || raw.p.length % 2) return;
            var p = new Array(raw.p.length);
            for (var i = 0; i < raw.p.length; i++) {
                var v = Number(raw.p[i]);
                if (!isFinite(v)) return;
                p[i] = v * scale - (i % 2 ? halfH : halfW);
            }
            var stroke = { k: raw.k, c: String(raw.c || '#e23b2e'), w: Math.max(0.01, Number(raw.w) * scale) || 1, p: p };
            var mm = Number(raw.m);
            if (mm > 0 && isFinite(mm)) stroke.m = mm;
            if (raw.k === 'pen' && (raw.t === 'technical' || raw.t === 'sketchy')) stroke.t = raw.t;
            strokes.push(stroke);
        });
        na_marksByKey[key] = strokes;
        na_sentByKey[key]  = JSON.stringify(Na__ImageViewerMarkup__Serialise(key));
    }

    // Ruby's answer to a folder choice: the model's marks for the photos in it.
    function Na__ImageViewerMarkup__OnLoaded(map) {
        if (!map || typeof map !== 'object') return;
        Object.keys(map).forEach(function(path) {
            var entry = map[path];
            if (!entry || !Array.isArray(entry.strokes)) return;
            if (na_marksByKey[path]) return;            // this session's marks are newer than the model's
            na_storedByKey[path] = entry;
            delete na_mismatchByKey[path];
        });
        Na__ImageViewerMarkup__Materialise(Na__ImageViewerMarkup__Key());
        Na__ImageViewerMarkup__SyncMarkers();
        Na__ImageViewerMarkup__RefreshBar();
        na_core.requestDraw();
    }

    // Ruby's answer to a write.
    function Na__ImageViewerMarkup__OnSaved(result) {
        na_lastSave = result || null;
        if (!result) return;
        if (result.ok) {
            var wrote = (result.saved || []).some(function(item) { return item && item.written; });
            if (wrote) Na__ImageViewerMarkup__Toast('Markup saved in the model');
        } else {
            if (result.path) delete na_sentByKey[result.path];
            Na__ImageViewerMarkup__Toast('Markup not saved: ' + (result.error || 'unknown error'), true);
        }
    }

    // A picture is gone for good (a capture deleted, contract 4.5): everything
    // held for it goes, and nothing more is sent for it. Its marks here and the
    // model's entry read for it go too, so an undone delete brings the model's
    // marks back (OnLoaded leaves a picture that still has marks here alone).
    function Na__ImageViewerMarkup__OnForgotten(key) {
        if (!key) return;
        var showing = key === Na__ImageViewerMarkup__Key();
        if (na_edit && na_edit.key === key) { na_edit = null; Na__ImageViewerMarkup__HideEditor(); }
        if (na_note && na_note.key === key) na_note = null;
        if (na_move && na_move.key === key) na_move = null;
        if (showing) { na_live = null; na_erase = null; }
        delete na_marksByKey[key];
        delete na_storedByKey[key];
        delete na_sizeByKey[key];
        delete na_mismatchByKey[key];
        delete na_sentByKey[key];
        Na__ImageViewerMarkup__SyncMarkers();
        Na__ImageViewerMarkup__RefreshBar();
        na_core.requestDraw();
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Stroke Geometry
    // -------------------------------------------------------------------------

    // Douglas-Peucker on a flat [x, y, ...] list: a finished stroke keeps the
    // points that carry its shape, and no more.
    function Na__ImageViewerMarkup__Simplify(p, eps) {
        var n = p.length / 2;
        if (n <= 2 || !(eps > 0)) return p;
        var keep = new Uint8Array(n);
        keep[0] = 1; keep[n - 1] = 1;
        var stack = [0, n - 1];
        var e2 = eps * eps;
        while (stack.length) {
            var last = stack.pop(), first = stack.pop();
            var ax = p[2 * first], ay = p[2 * first + 1], bx = p[2 * last], by = p[2 * last + 1];
            var dx = bx - ax, dy = by - ay, len2 = dx * dx + dy * dy;
            var far = -1, farIndex = -1;
            for (var i = first + 1; i < last; i++) {
                var px = p[2 * i], py = p[2 * i + 1], d2;
                if (len2 === 0) {
                    d2 = (px - ax) * (px - ax) + (py - ay) * (py - ay);
                } else {
                    var t = ((px - ax) * dx + (py - ay) * dy) / len2;
                    t = Math.max(0, Math.min(1, t));
                    var qx = ax + t * dx - px, qy = ay + t * dy - py;
                    d2 = qx * qx + qy * qy;
                }
                if (d2 > far) { far = d2; farIndex = i; }
            }
            if (far > e2) {
                keep[farIndex] = 1;
                stack.push(first, farIndex, farIndex, last);
            }
        }
        var out = [];
        for (var k = 0; k < n; k++) if (keep[k]) out.push(p[2 * k], p[2 * k + 1]);
        return out;
    }

    function Na__ImageViewerMarkup__DistSqToSeg(px, py, ax, ay, bx, by) {
        var dx = bx - ax, dy = by - ay, len2 = dx * dx + dy * dy;
        var t = len2 > 0 ? ((px - ax) * dx + (py - ay) * dy) / len2 : 0;
        t = Math.max(0, Math.min(1, t));
        var ex = px - (ax + t * dx), ey = py - (ay + t * dy);
        return ex * ex + ey * ey;
    }

    // A stroke's box, with its pen's reach, kept on the stroke once it is
    // finished (it never changes then). The stroke being drawn is measured
    // afresh each time: it is still growing.
    function Na__ImageViewerMarkup__Bounds(s) {
        if (s.bb && s !== na_live) return s.bb;
        var x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
        for (var i = 0; i < s.p.length; i += 2) {
            if (s.p[i] < x0) x0 = s.p[i];
            if (s.p[i] > x1) x1 = s.p[i];
            if (s.p[i + 1] < y0) y0 = s.p[i + 1];
            if (s.p[i + 1] > y1) y1 = s.p[i + 1];
        }
        var pad = s.w / 2;
        var bb = { x0: x0 - pad, y0: y0 - pad, x1: x1 + pad, y1: y1 + pad };
        if (s !== na_live) s.bb = bb;
        return bb;
    }

    function Na__ImageViewerMarkup__NearBounds(s, c, r) {
        var bb = Na__ImageViewerMarkup__Bounds(s);
        return !(c.x < bb.x0 - r || c.x > bb.x1 + r || c.y < bb.y0 - r || c.y > bb.y1 + r);
    }

    // Does the eraser disc (centre c, radius r, photo px) touch the stroke's ink?
    function Na__ImageViewerMarkup__StrokeHit(s, c, r) {
        if (!Na__ImageViewerMarkup__NearBounds(s, c, r)) return false;
        var reach = s.w / 2 + r, reach2 = reach * reach, p = s.p, n = p.length;
        if (n === 2) {
            var dx = p[0] - c.x, dy = p[1] - c.y;
            return dx * dx + dy * dy <= reach2;
        }
        for (var i = 0; i < n - 2; i += 2) {
            if (Na__ImageViewerMarkup__DistSqToSeg(c.x, c.y, p[i], p[i + 1], p[i + 2], p[i + 3]) <= reach2) return true;
        }
        return false;
    }

    // The stroke with the eraser disc taken out of its ink: null when the disc
    // misses it, else the pieces left (none when it took the lot). The cut is at
    // the disc's radius plus the pen's own, so the round end of each piece stops
    // at the disc's edge.
    function Na__ImageViewerMarkup__ClipByDisc(s, c, r) {
        if (!Na__ImageViewerMarkup__NearBounds(s, c, r)) return null;
        var R = s.w / 2 + r, R2 = R * R, p = s.p, n = p.length;
        if (n === 2) {
            var qx = p[0] - c.x, qy = p[1] - c.y;
            return qx * qx + qy * qy <= R2 ? [] : null;
        }
        var runs = [], cur = null, touched = false;
        for (var i = 0; i < n - 2; i += 2) {
            var ax = p[i], ay = p[i + 1], bx = p[i + 2], by = p[i + 3];
            var dx = bx - ax, dy = by - ay;
            var fx = ax - c.x, fy = ay - c.y;
            var A = dx * dx + dy * dy, B = 2 * (fx * dx + fy * dy), C = fx * fx + fy * fy - R2;
            var t0 = 1, t1 = 0;                      // t0 >= t1: the segment misses the disc
            if (A > 0) {
                var disc = B * B - 4 * A * C;
                if (disc > 0) {
                    var root = Math.sqrt(disc);
                    t0 = Math.max(0, (-B - root) / (2 * A));
                    t1 = Math.min(1, (-B + root) / (2 * A));
                }
            } else if (C <= 0) {
                t0 = 0; t1 = 1;
            }
            if (t0 >= t1) {
                if (!cur) cur = [ax, ay];
                cur.push(bx, by);
                continue;
            }
            touched = true;
            if (t0 > 0) {
                if (!cur) cur = [ax, ay];
                cur.push(ax + dx * t0, ay + dy * t0);
            }
            if (cur) { runs.push(cur); cur = null; }
            if (t1 < 1) cur = [ax + dx * t1, ay + dy * t1, bx, by];
        }
        if (cur) runs.push(cur);
        if (!touched) return null;
        return runs.map(function(pts) { return Na__ImageViewerMarkup__Piece(s, pts); });
    }

    // A new stroke with another stroke's pen and new points.
    function Na__ImageViewerMarkup__Piece(s, pts) {
        var q = { k: s.k, c: s.c, w: s.w, p: pts };
        if (s.m > 0) q.m = s.m;
        if (s.t) q.t = s.t;
        return q;
    }

    // Three-point moving average on a flat [x, y, ...] list, the ends kept
    // (IdeaSpace Ids__InkStroke__Average).
    function Na__ImageViewerMarkup__Average(p, passes) {
        var cur = p.slice();
        for (var pass = 0; pass < passes; pass++) {
            var n = cur.length / 2;
            if (n < 3) break;
            var next = [cur[0], cur[1]];
            for (var i = 1; i < n - 1; i++) {
                next.push((cur[2 * i - 2] + cur[2 * i] + cur[2 * i + 2]) / 3, (cur[2 * i - 1] + cur[2 * i + 1] + cur[2 * i + 3]) / 3);
            }
            next.push(cur[cur.length - 2], cur[cur.length - 1]);
            cur = next;
        }
        return cur;
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Stroke Looks (Ported From IdeaSpace)
    // -------------------------------------------------------------------------
    // IdeaSpace's three pen types and its chisel highlighter
    // (38__System__FreehandAndHighlighter: Ids__Freehand__Looks__,
    // __LooksPen__ and __LooksKit__, 25-Nov-2026), drawn with canvas paths
    // instead of SVG. Every look is drawn from the stroke's points and never
    // changes them. The looks work in IdeaSpace's millimetres: a stroke's
    // weight m (mm) and width w (photo px) give its scale z = w / m, so the
    // recipes' numbers are used as they are. Divergences from IdeaSpace: no
    // pressure outline (the dialog's mouse gives none), round ends of the
    // Sketchy ribbons drawn as short polylines, and the seed hashed from the
    // points in photo px to 0.01, relative to the first point.
    // A look is built once per stroke (strokes are never changed in place).

    var NA_RECIPES = {
        Highlight : {
            RetractShare: 0.16, OverlapShare: 0.12, LaneMm: 0.4, LanesMin: 8, LanesMax: 24,
            JitterShare: 0.05, ClusterShare: 0.6, StreakChance: 0.15, StreakShare: [0.08, 0.24],
            NotchChance: 0.1, NotchShare: [0.04, 0.12], PartShare: [0.005, 0.03], SliverChance: 0.3,
            SliverShare: [0.06, 0.16], SlantDeg: [2, 9], CornerShare: 0.05, StepShare: 0.125,
            StepMinMm: 0.25, DabShare: 0.7, MiterLimit: 2.2
        },
        Technical : { CornerDeg: 48, CornerWindow: [1.5, 5], StraightMm: 0.6, StraightShare: 0.025 },
        Sketchy   : {
            BoardHand: 2.4, WobbleMm: 0.2, DriftMm: 0.53, TremorMm: 0.025, OvershootMm: 2.46,
            OvershootMinMm: 3, OvershootShare: 0.1, FlickShare: 0.06, UndershootChance: 0.13,
            PressureVar: 0.39, BreakChance: 0.22, BreakMinMm: 9, OverdrawChance: 0.31, OverdrawMinMm: 5,
            TaperInMm: 0.86, TaperOutMm: 1.73, DwellChance: 0.2, DwellGrow: 0.8, FlickChance: 0.27,
            SpacingShare: 0.5, SpacingMm: [0.25, 0.8], CornerDeg: 50, CornerWindowHand: 1.2,
            CornerWindow: [1.5, 6], PressureFloor: 0.15
        }
    };
    var NA_CAP_STEPS = 8;           // a Sketchy ribbon's round end, as this many straight pieces
    var na_lookCache = typeof WeakMap === 'function' ? new WeakMap() : null;

    // FNV-1a over the points to 0.01 photo px, relative to the first point: the
    // same stroke draws the same everywhere, after a reload too.
    function Na__ImageViewerMarkup__LookSeed(p) {
        var hash = 0x811c9dc5, x0 = p[0], y0 = p[1];
        for (var i = 0; i < p.length; i++) {
            var value = Math.round((p[i] - (i % 2 ? y0 : x0)) * 100) | 0;
            hash = Math.imul(hash ^ (value & 0xffff), 0x01000193) >>> 0;
            hash = Math.imul(hash ^ ((value >>> 16) & 0xffff), 0x01000193) >>> 0;
        }
        return (hash >>> 0) || 1;
    }

    function Na__ImageViewerMarkup__LookRng(seed) {
        var state = (seed >>> 0) || 1;
        var next = function() {
            state = (state + 0x6D2B79F5) >>> 0;
            var t = state;
            t  = Math.imul(t ^ (t >>> 15), t | 1);
            t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
        };
        return {
            Next     : next,
            Range    : function(a, b) { return a + (b - a) * next(); },
            IntRange : function(a, b) { return a + Math.floor(next() * (b - a + 1)); },
            Spread   : function(m) { return (next() * 2 - 1) * m; },
            Chance   : function(q) { return next() < q; }
        };
    }

    function Na__ImageViewerMarkup__HashUnit(i, seed) {
        var h = (Math.imul(i | 0, 374761393) + Math.imul(seed | 0, 668265263)) | 0;
        h  = Math.imul(h ^ (h >>> 13), 1274126177);
        h ^= h >>> 16;
        return (h >>> 0) / 4294967296;
    }

    // Smooth 1D value noise: a drift along a stroke, never a sine.
    function Na__ImageViewerMarkup__Noise1(x, seed) {
        var i = Math.floor(x), f = x - i, u = f * f * (3 - 2 * f);
        var a = Na__ImageViewerMarkup__HashUnit(i, seed), b = Na__ImageViewerMarkup__HashUnit(i + 1, seed);
        return a + (b - a) * u;
    }

    function Na__ImageViewerMarkup__Clamp(v, lo, hi) { return Math.min(hi, Math.max(lo, v)); }

    function Na__ImageViewerMarkup__SmoothStep(e0, e1, x) {
        var t = Na__ImageViewerMarkup__Clamp((x - e0) / (e1 - e0), 0, 1);
        return t * t * (3 - 2 * t);
    }

    // Flat photo px to {x, y, p} in mm (z photo px a mm), repeats taken out.
    function Na__ImageViewerMarkup__ToMm(p, z) {
        var out = [];
        for (var i = 0; i + 1 < p.length; i += 2) out.push({ x: p[i] / z, y: p[i + 1] / z, p: 0.5 });
        return Na__ImageViewerMarkup__Clean(out);
    }

    function Na__ImageViewerMarkup__Clean(points) {
        var out = [];
        points.forEach(function(q) {
            var last = out[out.length - 1];
            if (!last || Math.hypot(q.x - last.x, q.y - last.y) > 1e-6) out.push({ x: q.x, y: q.y, p: q.p === undefined ? 0.5 : q.p });
        });
        return out;
    }

    function Na__ImageViewerMarkup__Length(points) {
        var total = 0;
        for (var i = 1; i < points.length; i++) total += Math.hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y);
        return total;
    }

    // The part of a polyline between two distances along it.
    function Na__ImageViewerMarkup__Between(points, from, to) {
        var out = [], walked = 0;
        var lerp = function(a, b, t) { return { x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t, p: a.p + (b.p - a.p) * t }; };
        for (var i = 0; i < points.length - 1; i++) {
            var a = points[i], b = points[i + 1];
            var length = Math.hypot(b.x - a.x, b.y - a.y);
            var start = walked, end = walked + length;
            walked = end;
            if (length <= 0 || end < from) continue;
            if (!out.length) out.push(lerp(a, b, Na__ImageViewerMarkup__Clamp((from - start) / length, 0, 1)));
            if (end <= to) { out.push({ x: b.x, y: b.y, p: b.p }); continue; }
            out.push(lerp(a, b, Na__ImageViewerMarkup__Clamp((to - start) / length, 0, 1)));
            break;
        }
        return Na__ImageViewerMarkup__Clean(out);
    }

    // An end's point and its outward direction, read over reach back from it.
    function Na__ImageViewerMarkup__EndFrame(points, atStart, reach) {
        var n = points.length;
        var end = atStart ? points[0] : points[n - 1];
        var inner = atStart ? points[Math.min(1, n - 1)] : points[Math.max(0, n - 2)];
        var walked = 0;
        for (var k = 1; k < n; k++) {
            var here = atStart ? points[k] : points[n - 1 - k];
            var prev = atStart ? points[k - 1] : points[n - k];
            walked += Math.hypot(here.x - prev.x, here.y - prev.y);
            inner = here;
            if (walked >= reach) break;
        }
        var tx = end.x - inner.x, ty = end.y - inner.y, len = Math.hypot(tx, ty);
        return len > 1e-9 ? { x: end.x, y: end.y, tx: tx / len, ty: ty / len } : { x: end.x, y: end.y, tx: atStart ? -1 : 1, ty: 0 };
    }

    // A smooth curve through the points that never loops (centripetal Catmull-Rom).
    function Na__ImageViewerMarkup__Centripetal(points, step) {
        var n = points.length;
        if (n < 3) return points.map(function(q) { return { x: q.x, y: q.y, p: q.p }; });
        var knot = function(a, b) { return Math.max(1e-6, Math.sqrt(Math.hypot(b.x - a.x, b.y - a.y))); };
        var mix = function(a, b, ta, tb, t) {
            var span = tb - ta, u = span > 1e-9 ? (t - ta) / span : 0;
            return { x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u };
        };
        var out = [{ x: points[0].x, y: points[0].y, p: points[0].p }];
        for (var i = 0; i < n - 1; i++) {
            var p1 = points[i], p2 = points[i + 1];
            var p0 = i > 0 ? points[i - 1] : { x: 2 * p1.x - p2.x, y: 2 * p1.y - p2.y };
            var p3 = i + 2 < n ? points[i + 2] : { x: 2 * p2.x - p1.x, y: 2 * p2.y - p1.y };
            var t0 = 0, t1 = t0 + knot(p0, p1), t2 = t1 + knot(p1, p2), t3 = t2 + knot(p2, p3);
            var steps = Math.max(1, Math.ceil(Math.hypot(p2.x - p1.x, p2.y - p1.y) / step));
            for (var k = 1; k <= steps; k++) {
                var t = t1 + (t2 - t1) * (k / steps);
                var a1 = mix(p0, p1, t0, t1, t), a2 = mix(p1, p2, t1, t2, t), a3 = mix(p2, p3, t2, t3, t);
                var b1 = mix(a1, a2, t0, t2, t), b2 = mix(a2, a3, t1, t3, t);
                var c = mix(b1, b2, t1, t2, t);
                out.push({ x: c.x, y: c.y, p: p1.p + (p2.p - p1.p) * (k / steps) });
            }
        }
        return out;
    }

    // A polyline resampled at a fixed spacing: { X, Y, P, S, Length }.
    function Na__ImageViewerMarkup__Resample(points, spacing) {
        var X = [points[0].x], Y = [points[0].y], P = [points[0].p], S = [0];
        var carried = 0, total = 0;
        for (var i = 0; i < points.length - 1; i++) {
            var a = points[i], b = points[i + 1];
            var length = Math.hypot(b.x - a.x, b.y - a.y);
            if (length < 1e-9) continue;
            var at = spacing - carried;
            while (at <= length) {
                var t = at / length;
                X.push(a.x + (b.x - a.x) * t); Y.push(a.y + (b.y - a.y) * t); P.push(a.p + (b.p - a.p) * t); S.push(total + at);
                at += spacing;
            }
            carried = length - (at - spacing);
            total  += length;
        }
        var last = points[points.length - 1];
        if (Math.hypot(last.x - X[X.length - 1], last.y - Y[Y.length - 1]) > spacing * 0.25) { X.push(last.x); Y.push(last.y); P.push(last.p); S.push(total); }
        else if (X.length > 1) { X[X.length - 1] = last.x; Y[Y.length - 1] = last.y; S[S.length - 1] = total; }
        return { X: X, Y: Y, P: P, S: S, Length: total };
    }

    // A variable-width ribbon with round ends, added to path as one filled outline.
    function Na__ImageViewerMarkup__Ribbon(path, X, Y, H) {
        var n = X.length, L = [], R = [], T = [];
        for (var i = 0; i < n; i++) {
            var i0 = Math.max(0, i - 1), i1 = Math.min(n - 1, i + 1);
            var tx = X[i1] - X[i0], ty = Y[i1] - Y[i0], len = Math.hypot(tx, ty) || 1;
            var nx = -ty / len, ny = tx / len;
            L.push([X[i] + nx * H[i], Y[i] + ny * H[i]]);
            R.push([X[i] - nx * H[i], Y[i] - ny * H[i]]);
            T.push([tx / len, ty / len, nx, ny]);
        }
        var cap = function(i, forward) {             // half a circle round the end, through the way out
            for (var k = 1; k < NA_CAP_STEPS; k++) {
                var a = Math.PI * k / NA_CAP_STEPS, t = T[i], s = forward ? 1 : -1;
                var cx = s * (t[2] * Math.cos(a) + t[0] * Math.sin(a)), cy = s * (t[3] * Math.cos(a) + t[1] * Math.sin(a));
                path.lineTo(X[i] + cx * H[i], Y[i] + cy * H[i]);
            }
        };
        path.moveTo(L[0][0], L[0][1]);
        for (var j = 1; j < n; j++) path.lineTo(L[j][0], L[j][1]);
        cap(n - 1, true);
        for (var m = n - 1; m >= 0; m--) path.lineTo(R[m][0], R[m][1]);
        cap(0, false);
        path.closePath();
    }

    function Na__ImageViewerMarkup__Dot(x, y, r, colour) {
        var path = new Path2D();
        path.moveTo(x + r, y);
        path.arc(x, y, r, 0, Math.PI * 2);
        return [{ path: path, fill: colour }];
    }

    // DIGITAL: Catmull-Rom as cubic Beziers, round ends (Ids__InkPen__Digital).
    function Na__ImageViewerMarkup__LookDigital(points, m, colour) {
        var n = points.length;
        if (n < 2) return Na__ImageViewerMarkup__Dot(points[0].x, points[0].y, m / 2, colour);
        var path = new Path2D();
        path.moveTo(points[0].x, points[0].y);
        if (n < 3) {
            path.lineTo(points[n - 1].x, points[n - 1].y);
        } else {
            for (var i = 0; i < n - 1; i++) {
                var p0 = points[Math.max(i - 1, 0)], p1 = points[i], p2 = points[i + 1], p3 = points[Math.min(i + 2, n - 1)];
                path.bezierCurveTo(p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6, p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6, p2.x, p2.y);
            }
        }
        return [{ path: path, stroke: colour, width: m, cap: 'round', join: 'round' }];
    }

    // Where a line turns sharply: the sharpest turn within a window, read
    // between windowMm before and after each point (Ids__InkPen__Corners).
    function Na__ImageViewerMarkup__Corners(points, windowMm, cornerDeg) {
        var n = points.length, S = [0];
        for (var i = 1; i < n; i++) S.push(S[i - 1] + Math.hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y));
        var at = function(s) {
            var target = Na__ImageViewerMarkup__Clamp(s, 0, S[n - 1]);
            var lo = 1, hi = n - 1;
            while (lo < hi) { var mid = (lo + hi) >> 1; if (S[mid] < target) lo = mid + 1; else hi = mid; }
            var k = lo, span = S[k] - S[k - 1] || 1;
            var t = Na__ImageViewerMarkup__Clamp((target - S[k - 1]) / span, 0, 1);
            return { x: points[k - 1].x + (points[k].x - points[k - 1].x) * t, y: points[k - 1].y + (points[k].y - points[k - 1].y) * t };
        };
        var turn = new Array(n).fill(0);
        for (var j = 1; j < n - 1; j++) {
            var a = at(S[j] - windowMm), b = points[j], c = at(S[j] + windowMm);
            var ux = b.x - a.x, uy = b.y - a.y, vx = c.x - b.x, vy = c.y - b.y;
            var lu = Math.hypot(ux, uy), lv = Math.hypot(vx, vy);
            if (lu > 1e-6 && lv > 1e-6) turn[j] = Math.acos(Na__ImageViewerMarkup__Clamp((ux * vx + uy * vy) / (lu * lv), -1, 1)) * 180 / Math.PI;
        }
        var corners = [0];
        for (var q = 1; q < n - 1; q++) {
            if (turn[q] < cornerDeg) continue;
            var sharpest = true;
            for (var r = q - 1; r >= 1 && S[q] - S[r] < windowMm; r--) if (turn[r] > turn[q]) { sharpest = false; break; }
            for (var u = q + 1; u < n - 1 && S[u] - S[q] < windowMm; u++) if (turn[u] >= turn[q]) { sharpest = false; break; }
            if (sharpest) corners.push(q);
        }
        corners.push(n - 1);
        return corners;
    }

    function Na__ImageViewerMarkup__Stray(run) {
        var a = run[0], b = run[run.length - 1];
        var dx = b.x - a.x, dy = b.y - a.y, len = Math.hypot(dx, dy), worst = 0;
        for (var i = 1; i < run.length - 1; i++) {
            var q = run[i];
            var d = len < 1e-9 ? Math.hypot(q.x - a.x, q.y - a.y) : Math.abs(dy * q.x - dx * q.y + b.x * a.y - b.y * a.x) / len;
            worst = Math.max(worst, d);
        }
        return { Stray: worst, Chord: len };
    }

    // TECHNICAL: one even width, near-straight runs dead straight, corners sharp
    // (Ids__InkPen__Technical).
    function Na__ImageViewerMarkup__LookTechnical(points, m, colour, recipe) {
        if (points.length < 2) return Na__ImageViewerMarkup__Dot(points[0].x, points[0].y, m / 2, colour);
        var windowMm = Na__ImageViewerMarkup__Clamp(m * 4, recipe.CornerWindow[0], recipe.CornerWindow[1]);
        var corners  = Na__ImageViewerMarkup__Corners(points, windowMm, recipe.CornerDeg);
        var path = new Path2D();
        path.moveTo(points[0].x, points[0].y);
        for (var c = 0; c < corners.length - 1; c++) {
            var run = points.slice(corners[c], corners[c + 1] + 1);
            var st = Na__ImageViewerMarkup__Stray(run), last = run[run.length - 1];
            if (run.length === 2 || st.Stray <= Math.max(recipe.StraightMm, recipe.StraightShare * st.Chord)) { path.lineTo(last.x, last.y); continue; }
            for (var i = 0; i < run.length - 1; i++) {
                var p0 = run[Math.max(i - 1, 0)], p1 = run[i], p2 = run[i + 1], p3 = run[Math.min(i + 2, run.length - 1)];
                path.bezierCurveTo(p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6, p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6, p2.x, p2.y);
            }
        }
        return [{ path: path, stroke: colour, width: m, cap: 'round', join: 'round' }];
    }

    // SKETCHY helpers (Ids__InkPen__Hand, __Ends, __Flick, __RunCurve, __EndRuns, __Runs)
    function Na__ImageViewerMarkup__Hand(m, recipe) {
        return recipe.BoardHand * (0.75 + 0.25 * Math.min(3, m / 0.7));
    }

    function Na__ImageViewerMarkup__Ends(line, startMm, endMm) {
        var points = line, total = Na__ImageViewerMarkup__Length(points);
        var cut0 = startMm < 0 ? Math.min(-startMm, total * 0.3) : 0;
        var cut1 = endMm < 0 ? Math.min(-endMm, total * 0.3) : 0;
        if (cut0 || cut1) points = Na__ImageViewerMarkup__Between(points, cut0, total - cut1);
        if (points.length < 2) return line;
        var frame;
        if (startMm > 0) {
            frame = Na__ImageViewerMarkup__EndFrame(points, true, 1.5);
            points = [{ x: frame.x + frame.tx * startMm, y: frame.y + frame.ty * startMm, p: points[0].p }].concat(points);
        }
        if (endMm > 0) {
            frame = Na__ImageViewerMarkup__EndFrame(points, false, 1.5);
            points = points.concat([{ x: frame.x + frame.tx * endMm, y: frame.y + frame.ty * endMm, p: points[points.length - 1].p }]);
        }
        return points;
    }

    function Na__ImageViewerMarkup__Flick(line, rng, hand, capMm) {
        var frame = Na__ImageViewerMarkup__EndFrame(line, false, 1.5);
        var hook  = rng.Range(18, 40) * Math.PI / 180 * (rng.Chance(0.5) ? 1 : -1);
        var step  = Math.min(rng.Range(0.5, 1.3) * hand, capMm) / 4;
        var p = line[line.length - 1].p, out = line.slice(), x = frame.x, y = frame.y;
        for (var j = 1; j <= 4; j++) {
            var turn = hook * (j / 4) * (j / 4);
            x += (frame.tx * Math.cos(turn) - frame.ty * Math.sin(turn)) * step;
            y += (frame.tx * Math.sin(turn) + frame.ty * Math.cos(turn)) * step;
            out.push({ x: x, y: y, p: p });
        }
        return out;
    }

    function Na__ImageViewerMarkup__RunCurve(points, windowMm, cornerDeg) {
        if (points.length < 3) return points.slice();
        var corners = Na__ImageViewerMarkup__Corners(points, windowMm, cornerDeg), out = [];
        for (var c = 0; c < corners.length - 1; c++) {
            var run = points.slice(corners[c], corners[c + 1] + 1);
            var curve = run.length >= 3 ? Na__ImageViewerMarkup__Centripetal(run, 0.5) : run;
            for (var k = 0; k < curve.length; k++) if (c === 0 || k > 0) out.push(curve[k]);
        }
        return Na__ImageViewerMarkup__Clean(out);
    }

    function Na__ImageViewerMarkup__EndRuns(points, windowMm, cornerDeg) {
        var corners = Na__ImageViewerMarkup__Corners(points, windowMm, cornerDeg);
        var length = function(from, to) { return Na__ImageViewerMarkup__Length(points.slice(from, to + 1)); };
        return [length(corners[0], corners[1]), length(corners[corners.length - 2], corners[corners.length - 1])];
    }

    function Na__ImageViewerMarkup__Runs(res, windowMm, cornerDeg) {
        var points = res.X.map(function(x, i) { return { x: x, y: res.Y[i] }; });
        var corners = Na__ImageViewerMarkup__Corners(points, windowMm, cornerDeg), runs = [];
        for (var c = 0; c < corners.length - 1; c++) runs.push([res.S[corners[c]], res.S[corners[c + 1]]]);
        return runs;
    }

    // SKETCHY: the stroke as a loose hand would make it (Ids__InkPen__Sketchy:
    // PainterlyNPR's stroke synthesis at Drawing Discipline 0.8).
    function Na__ImageViewerMarkup__LookSketchy(points, m, colour, seed, recipe) {
        var rng  = Na__ImageViewerMarkup__LookRng(seed);
        var hand = Na__ImageViewerMarkup__Hand(m, recipe);
        var first = points.length > 1 ? Na__ImageViewerMarkup__Length(points) : 0;
        if (first < 0.3 * hand) return Na__ImageViewerMarkup__Dot(points[0].x, points[0].y, m * (0.55 + 0.15 * rng.Next()), colour);

        var windowMm = Na__ImageViewerMarkup__Clamp(recipe.CornerWindowHand * hand, recipe.CornerWindow[0], recipe.CornerWindow[1]);
        var line = Na__ImageViewerMarkup__RunCurve(points, windowMm, recipe.CornerDeg);
        if (first >= recipe.OvershootMinMm * hand) {
            var ends = Na__ImageViewerMarkup__EndRuns(line, windowMm, recipe.CornerDeg);
            var end = function(runMm) {
                return rng.Chance(recipe.UndershootChance)
                    ? -Math.min(recipe.OvershootShare * runMm, (0.1 + rng.Range(0.15, 0.5) * Math.max(recipe.OvershootMm, 0.6)) * hand)
                    : Math.min(recipe.OvershootShare * runMm, rng.Range(0.2, 1.0) * recipe.OvershootMm * hand);
            };
            line = Na__ImageViewerMarkup__Ends(line, end(ends[0]), end(ends[1]));
            if (rng.Chance(recipe.FlickChance)) line = Na__ImageViewerMarkup__Flick(line, rng, hand, recipe.FlickShare * ends[1]);
        }
        var landed = rng.Chance(recipe.DwellChance);
        var res = Na__ImageViewerMarkup__Resample(line, Na__ImageViewerMarkup__Clamp(m * recipe.SpacingShare, recipe.SpacingMm[0], recipe.SpacingMm[1]));
        var L = res.Length, n = res.X.length;
        if (n < 2) return [];

        var runs = Na__ImageViewerMarkup__Runs(res, windowMm, recipe.CornerDeg);
        var bows = runs.map(function(r) { return { A: r[0], B: r[1], Sign: rng.Chance(0.5) ? 1 : -1, Amp: recipe.DriftMm * hand * Math.min(1, (r[1] - r[0]) / (40 * hand)) }; });

        var segments = [[0, L]];
        var longest  = runs.reduce(function(best, r) { return r[1] - r[0] > best[1] - best[0] ? r : best; }, runs[0]);
        if (longest[1] - longest[0] > recipe.BreakMinMm * hand && rng.Chance(recipe.BreakChance)) {
            var at = longest[0] + rng.Range(0.3, 0.7) * (longest[1] - longest[0]), gap = rng.Range(0.5, 1.6) * hand;
            segments = [[0, at - gap / 2], [at + gap / 2, L]];
        }

        var passes = [{ Offset: 0, Seed: seed, Alpha: 1, Width: 1, From: 0, To: L, Dwell: landed }];
        var tries  = runs.filter(function(r) { return r[1] - r[0] > recipe.OverdrawMinMm * hand; });
        if (tries.length) {
            var expect = Math.min(3, recipe.OverdrawChance);
            var count  = Math.floor(expect) + (rng.Next() < expect - Math.floor(expect) ? 1 : 0);
            var total  = tries.reduce(function(sum, r) { return sum + (r[1] - r[0]); }, 0);
            for (var j = 0; j < count; j++) {
                var pick = rng.Next() * total, run = tries[0];
                for (var q = 0; q < tries.length; q++) { pick -= tries[q][1] - tries[q][0]; if (pick <= 0) { run = tries[q]; break; } }
                var span = run[1] - run[0];
                passes.push({ Offset: (rng.Chance(0.5) ? 1 : -1) * rng.Range(0.12, 0.42) * (1 + 0.45 * j) * hand, Seed: (seed ^ (0x5BD1E995 + Math.imul(j + 1, 0x9E3779B9))) >>> 0,
                              Alpha: 0.6 / (1 + 0.35 * j), Width: 0.85, From: run[0] + rng.Range(0, 0.3) * span, To: run[1] - rng.Range(0, 0.3) * span, Dwell: false });
            }
        }

        var NX = new Float64Array(n), NY = new Float64Array(n);
        for (var i = 0; i < n; i++) {
            var i0 = Math.max(0, i - 1), i1 = Math.min(n - 1, i + 1);
            var tx = res.X[i1] - res.X[i0], ty = res.Y[i1] - res.Y[i0], len = Math.hypot(tx, ty) || 1;
            NX[i] = -ty / len; NY[i] = tx / len;
        }
        var taperIn = recipe.TaperInMm * hand, taperOut = recipe.TaperOutMm * hand;
        var grow = recipe.DwellGrow * Na__ImageViewerMarkup__Clamp(0.7 / m, 0.3, 1.2);
        var out = [];
        passes.forEach(function(pass) {
            var prng = Na__ImageViewerMarkup__LookRng(pass.Seed);
            var lambda = prng.Range(5, 11) * hand;
            var seedA = prng.IntRange(1, 1e6), seedB = prng.IntRange(1, 1e6), seedC = prng.IntRange(1, 1e6), seedD = prng.IntRange(1, 1e6);
            var pieces = pass.Offset === 0 ? segments : [[pass.From, pass.To]];
            var path = new Path2D(), drew = false;
            pieces.forEach(function(piece) {
                var s0 = Math.max(piece[0], pass.From), s1 = Math.min(piece[1], pass.To);
                if (s1 - s0 < 0.3 * hand) return;
                var dwell = pass.Dwell && s0 === 0;
                var X = [], Y = [], H = [], r = 0;
                for (var k = 0; k < n; k++) {
                    var S = res.S[k];
                    if (S < s0 || S > s1) continue;
                    while (r < bows.length - 1 && S > bows[r].B) r++;
                    var bow = bows[r];
                    var u = bow.B > bow.A ? Na__ImageViewerMarkup__Clamp((S - bow.A) / (bow.B - bow.A), 0, 1) : 0;
                    var side = pass.Offset === 0 ? 0 : pass.Offset * (0.55 + 0.45 * (Na__ImageViewerMarkup__Noise1(S / lambda + 7.7, seedD) * 2 - 1));
                    var off = recipe.WobbleMm * hand * (Na__ImageViewerMarkup__Noise1(S / lambda, seedA) - 0.5) * 2
                            + bow.Amp * bow.Sign * 4 * u * (1 - u)
                            + recipe.TremorMm * hand * (Na__ImageViewerMarkup__Noise1(S / (0.7 * hand), seedB) - 0.5) * 2
                            + side;
                    var from  = S - s0;
                    var blob  = dwell ? Math.exp(-Math.pow((from - 0.1 * hand) / (0.16 * hand), 2)) : 0;
                    var tin   = dwell ? 1 : Na__ImageViewerMarkup__SmoothStep(0, Math.max(taperIn, 0.01), from);
                    var tout  = Na__ImageViewerMarkup__SmoothStep(0, Math.max(taperOut, 0.01), s1 - S);
                    var shape = (0.4 + 0.6 * tin) * (0.25 + 0.75 * tout);
                    var press = shape * (1 - recipe.PressureVar * Na__ImageViewerMarkup__Noise1(S / (6 * hand) + 3.1, seedC));
                    X.push(res.X[k] + NX[k] * off);
                    Y.push(res.Y[k] + NY[k] * off);
                    H.push(0.5 * m * pass.Width * (0.5 + 0.5 * press) * (1 + grow * blob));
                }
                if (X.length >= 2) { Na__ImageViewerMarkup__Ribbon(path, X, Y, H); drew = true; }
            });
            if (drew) out.push({ path: path, fill: colour, alpha: pass.Alpha });
        });
        return out;
    }

    // One end's comb of bristles, as a filled outline, in the end's own frame
    // (Ids__InkLooks__FrayData).
    function Na__ImageViewerMarkup__Fray(frame, width, retract, rng, recipe) {
        var half  = width / 2;
        var lanes = Na__ImageViewerMarkup__Clamp(Math.round(width / recipe.LaneMm), recipe.LanesMin, recipe.LanesMax);
        var lane  = width / lanes;
        var slant = Math.tan(rng.Range(recipe.SlantDeg[0], recipe.SlantDeg[1]) * Math.PI / 180) * (rng.Chance(0.5) ? 1 : -1);
        var root  = -retract - width * recipe.OverlapShare;
        var floor = root + width * 0.08;
        var clump = rng.IntRange(1, 1e6);
        var path  = new Path2D();
        var pt = function(u, v, first) {
            var x = frame.x + u * frame.tx - v * frame.ty, y = frame.y + u * frame.ty + v * frame.tx;
            if (first) path.moveTo(x, y); else path.lineTo(x, y);
        };
        var tips = [];
        for (var k = 0; k < lanes; k++) {
            var v = -half + (k + 0.5) * lane;
            var shared = (Na__ImageViewerMarkup__Noise1(k * 0.45, clump) * 2 - 1) * recipe.ClusterShare;
            var own = rng.Spread(1 - recipe.ClusterShare);
            var u = slant * v + (shared + own) * recipe.JitterShare * width;
            if (rng.Chance(recipe.StreakChance)) u += rng.Range(recipe.StreakShare[0], recipe.StreakShare[1]) * width;
            else if (rng.Chance(recipe.NotchChance)) u -= rng.Range(recipe.NotchShare[0], recipe.NotchShare[1]) * width;
            if (k === 0 || k === lanes - 1) u -= recipe.CornerShare * width;
            tips.push(Math.max(floor + lane, u));
        }
        var parting = function(k) {
            var depth = rng.Chance(recipe.SliverChance) ? recipe.SliverShare : recipe.PartShare;
            return Math.max(floor, Math.min(tips[k], tips[k + 1]) - rng.Range(depth[0], depth[1]) * width);
        };
        var edge = lane * 0.9;
        pt(root, -half, true);
        pt(Math.max(floor, tips[0] - edge), -half);
        for (var j = 0; j < lanes; j++) {
            pt(tips[j], -half + (j + 0.5) * lane + rng.Spread(lane * 0.2));
            if (j < lanes - 1) pt(parting(j), -half + (j + 1) * lane);
        }
        pt(Math.max(floor, tips[lanes - 1] - edge), half);
        pt(root, half);
        path.closePath();
        return path;
    }

    // THE HIGHLIGHTER: a flat band with straight edges, its ends frayed into
    // bristles cut a little off square, corners mitred (Ids__InkLooks__Highlight).
    function Na__ImageViewerMarkup__LookHighlight(points, width, colour, seed, recipe) {
        var rng = Na__ImageViewerMarkup__LookRng(seed);
        var total = points.length > 1 ? Na__ImageViewerMarkup__Length(points) : 0;
        var dab = width * recipe.DabShare;
        if (total < dab * 0.5) {                                             // a click or a tiny stroke: one dab of the chisel
            var a = points[0], b = points[points.length - 1];
            var cx = (a.x + b.x) / 2, cy = (a.y + b.y) / 2, along = Math.hypot(b.x - a.x, b.y - a.y);
            var dx = along > 1e-6 ? (b.x - a.x) / along : 1, dy = along > 1e-6 ? (b.y - a.y) / along : 0;
            points = [{ x: cx - dx * dab / 2, y: cy - dy * dab / 2, p: 0.5 }, { x: cx + dx * dab / 2, y: cy + dy * dab / 2, p: 0.5 }];
        }
        var step = Math.max(recipe.StepMinMm, width * recipe.StepShare);
        var line = points.length >= 3 ? Na__ImageViewerMarkup__Clean(Na__ImageViewerMarkup__Centripetal(points, step)) : points;
        total = Na__ImageViewerMarkup__Length(line);
        var retract = Math.min(width * recipe.RetractShare, Math.max(0, (total - width * 0.2) / 2));
        var body = retract > 0 ? Na__ImageViewerMarkup__Between(line, retract, total - retract) : line;
        var parts = [];
        if (body.length >= 2 && Na__ImageViewerMarkup__Length(body) > 1e-3) {
            var path = new Path2D();
            path.moveTo(body[0].x, body[0].y);
            for (var i = 1; i < body.length; i++) path.lineTo(body[i].x, body[i].y);
            parts.push({ path: path, stroke: colour, width: width, cap: 'butt', join: 'miter', miter: recipe.MiterLimit });
        }
        var reach = Math.max(width * 0.6, retract * 2);
        [true, false].forEach(function(atStart) {
            parts.push({ path: Na__ImageViewerMarkup__Fray(Na__ImageViewerMarkup__EndFrame(line, atStart, reach), width, retract, rng, recipe), fill: colour });
        });
        return parts;
    }

    // A stroke's look: { z, parts }, built once. A look that fails falls back
    // to Digital, so a mark is never lost.
    function Na__ImageViewerMarkup__Look(s) {
        var look = na_lookCache ? na_lookCache.get(s) : null;
        if (look) return look;
        var m = s.m > 0 ? s.m : (NA_DEFAULT_MM[s.k] || 0.7);
        var z = s.w / m;
        var points = Na__ImageViewerMarkup__ToMm(s.p, z);
        var seed = s.seed || Na__ImageViewerMarkup__LookSeed(s.p);        // <-- Only the options' sample carries a seed of its own
        var parts = null;
        try {
            if (!points.length) parts = [];
            else if (s.k === 'hl')            parts = Na__ImageViewerMarkup__LookHighlight(points, m, s.c, seed, NA_RECIPES.Highlight);
            else if (s.t === 'technical')     parts = Na__ImageViewerMarkup__LookTechnical(points, m, s.c, NA_RECIPES.Technical);
            else if (s.t === 'sketchy')       parts = Na__ImageViewerMarkup__LookSketchy(points, m, s.c, seed, NA_RECIPES.Sketchy);
        } catch (e) {
            parts = null;
        }
        if (!parts) parts = points.length ? Na__ImageViewerMarkup__LookDigital(points, m, s.c) : [];
        look = { z: z, parts: parts };
        if (na_lookCache) na_lookCache.set(s, look);
        return look;
    }

    // The stroke being drawn: its raw line only, as IdeaSpace previews it
    // (nothing heavy runs per move). The highlighter's has flat ends.
    function Na__ImageViewerMarkup__LiveLook(s) {
        var p = s.p, path = new Path2D();
        if (p.length === 2) {
            if (s.k === 'hl') { path.moveTo(p[0] - s.w * 0.35, p[1]); path.lineTo(p[0] + s.w * 0.35, p[1]); }
            else return { z: 1, parts: Na__ImageViewerMarkup__Dot(p[0], p[1], s.w / 2, s.c) };
        } else {
            path.moveTo(p[0], p[1]);
            for (var i = 2; i < p.length; i += 2) path.lineTo(p[i], p[i + 1]);
        }
        return { z: 1, parts: [{ path: path, stroke: s.c, width: s.w, cap: s.k === 'hl' ? 'butt' : 'round', join: 'round' }] };
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Annotations (IdeaSpace's Leader)
    // -------------------------------------------------------------------------
    // An annotation is { k:'an', c, w, m, p:[tipX, tipY, atX, atY], tx, fs, e,
    // es, ls, t?, bx?, bo?, be? }: the point it marks and where its line lands
    // on the note, in image space; w the line's width in photo px and m its
    // weight in mm, so a mm is w / m photo px at any zoom; fs the text size,
    // es the end's size and be the box's extend in mm. Its layout follows
    // Na__LayoutEditor__LeaderGeometry__.js (Head, Path, Hit), in photo px.
    // Notes are never edited in place: a change is a new record.

    // A new note from the annotation's settings, at the zoom it is made.
    function Na__ImageViewerMarkup__NewNote(tip, at, text) {
        var z = Na__ImageViewerMarkup__ToImagePx(NA_PX_PER_MM);
        return Na__ImageViewerMarkup__StyledNote(tip, at, text, z);
    }

    function Na__ImageViewerMarkup__StyledNote(tip, at, text, z) {
        var a = { k: 'an', c: na_an.colour, w: na_an.mm * z, m: na_an.mm, p: [tip.x, tip.y, at.x, at.y],
                  tx: text || '', fs: na_an.fs, e: na_an.end, es: na_an.endMm, ls: na_an.line };
        if (na_an.type === 'technical') a.t = 'technical';
        if (na_an.box) {
            a.bx = NA_AN_BOX;
            a.bo = na_an.boxOpacity;
            if (na_an.boxExtend) a.be = na_an.boxExtend * NA_AN_HAND;
        }
        return a;
    }

    // A note's scale: photo px a mm.
    function Na__ImageViewerMarkup__NoteZ(a) {
        return a.w / (a.m > 0 ? a.m : NA_AN_DEFAULT.mm);
    }

    // A copy of a note with some fields changed (undefined removes one).
    function Na__ImageViewerMarkup__NoteWith(a, changes) {
        var b = {};
        Object.keys(a).forEach(function(k) { b[k] = a[k]; });
        b.p = a.p.slice();
        Object.keys(changes).forEach(function(k) {
            if (changes[k] === undefined) delete b[k];
            else b[k] = changes[k];
        });
        return b;
    }

    // The width of a line of text at a size, px, measured once at 100 px.
    function Na__ImageViewerMarkup__TextWidth(text, px) {
        if (!text) return 0;
        if (!na_measure) na_measure = document.createElement('canvas').getContext('2d');
        na_measure.font = NA_AN.weight + ' 100px ' + NA_AN.font;
        return na_measure.measureText(text).width * px / 100;
    }

    // Where a line box of the given line height puts the baseline, as a
    // fraction of the font size (for the text box the words are typed in).
    function Na__ImageViewerMarkup__BaselineInBox() {
        if (na_baseline !== null) return na_baseline;
        if (!na_measure) na_measure = document.createElement('canvas').getContext('2d');
        na_measure.font = NA_AN.weight + ' 100px ' + NA_AN.font;
        var mt = na_measure.measureText('Hg');
        var ascent  = (mt.fontBoundingBoxAscent  || 92) / 100;
        var descent = (mt.fontBoundingBoxDescent || 22) / 100;
        na_baseline = (NA_AN.lineSpacing - ascent - descent) / 2 + ascent;
        return na_baseline;
    }

    // HEAD AND LINE | The note reads away from the point: to its right the
    // words are left-justified, to its left right-justified. The line lands
    // level with the middle of the first line's capitals, and runs a level
    // stub, an S with level ends, and a level stub (Technical: the stubs and a
    // straight run), stopping at the end's edge.
    function Na__ImageViewerMarkup__NoteLayout(a) {
        var kept = na_noteCache ? na_noteCache.get(a) : null;
        if (kept) return kept;

        var z    = Na__ImageViewerMarkup__NoteZ(a);
        var tip  = { x: a.p[0], y: a.p[1] }, at = { x: a.p[2], y: a.p[3] };
        var side = (at.x - tip.x) < -1e-6 ? -1 : 1;
        var font = (a.fs > 0 ? a.fs : NA_AN_DEFAULT.fs) * z;
        var cap  = font * NA_AN.cap, lineH = font * NA_AN.lineSpacing;
        var lines = String(a.tx || '').split('\n');
        var width = 0;
        lines.forEach(function(line) { width = Math.max(width, Na__ImageViewerMarkup__TextWidth(line, font)); });
        var hasText = lines.some(function(line) { return line.trim() !== ''; });
        var block = cap + (lines.length - 1) * lineH + font * NA_AN.descent;
        var first = at.y + cap / 2;
        var edgeX = at.x + side * NA_AN.gapMm * z;
        var left  = side > 0 ? edgeX : edgeX - width, top = first - cap;
        var pad   = (Number(a.be) || 0) * z;
        var boxW  = Math.max(0.4 * z, width + 2 * pad), boxH = Math.max(0.4 * z, block + 2 * pad);

        var endPx = (a.es > 0 ? a.es : NA_AN_DEFAULT.endMm) * z;
        var endR  = a.e === 'none' ? 0 : (a.e === 'open-arrow' || a.e === 'closed-arrow') ? endPx : endPx / 2;

        var layout = {
            z: z, side: side, tip: tip, at: at, font: font, lineH: lineH, align: side > 0 ? 'left' : 'right',
            lines: lines.map(function(text, i) { return { text: text, x: edgeX, y: first + i * lineH }; }),
            text: { x: left, y: top, w: width, h: block },
            box: { x: left + (width - boxW) / 2, y: top + (block - boxH) / 2, w: boxW, h: boxH },
            hasText: hasText, endPx: endPx, endR: endR,
            path: Na__ImageViewerMarkup__NotePath(a, tip, at, side, endR, z)
        };
        if (na_noteCache) na_noteCache.set(a, layout);
        return layout;
    }

    // The leader line as a flat [x, y, ...] list (Na__LeLeadGeo__Path).
    function Na__ImageViewerMarkup__NotePath(a, tip, at, side, endR, z) {
        var p0 = { x: tip.x + side * endR, y: tip.y }, p3 = at;
        var run  = Math.max(0, side * (p3.x - p0.x));
        var stub = Math.min(NA_AN.stubMm * z, run * NA_AN.stubMax);
        var A = { x: p0.x + side * stub, y: p0.y }, B = { x: p3.x - side * stub, y: p3.y };
        var reach = Math.abs(B.x - A.x) * NA_AN.tension;
        var c1 = { x: A.x + side * reach, y: A.y }, c2 = { x: B.x - side * reach, y: B.y };
        var pts = [];
        function add(x, y) {
            var n = pts.length;
            if (n && Math.abs(pts[n - 2] - x) < 1e-6 && Math.abs(pts[n - 1] - y) < 1e-6) return;
            pts.push(x, y);
        }
        if (a.t === 'technical') {
            add(p0.x, p0.y); add(A.x, A.y); add(B.x, B.y); add(p3.x, p3.y);
            return pts;
        }
        var chord   = Math.hypot(B.x - A.x, B.y - A.y);
        var polygon = Math.hypot(c1.x - A.x, c1.y - A.y) + Math.hypot(c2.x - c1.x, c2.y - c1.y) + Math.hypot(B.x - c2.x, B.y - c2.y);
        var n = Na__ImageViewerMarkup__Clamp(Math.ceil(((chord + polygon) / 2) / (NA_AN.stepMm * z)), NA_AN.curveMin, NA_AN.curveMax);
        add(p0.x, p0.y);
        for (var i = 0; i <= n; i++) {
            var t = i / n, u = 1 - t;
            var w0 = u * u * u, w1 = 3 * u * u * t, w2 = 3 * u * t * t, w3 = t * t * t;
            add(w0 * A.x + w1 * c1.x + w2 * c2.x + w3 * B.x, w0 * A.y + w1 * c1.y + w2 * c2.y + w3 * B.y);
        }
        add(p3.x, p3.y);
        return pts;
    }

    // A note, on a context already in the photo's frame: the box behind, the
    // line, the end, then the words (Na__LeLeadGeo__Push).
    function Na__ImageViewerMarkup__DrawNote(ctx, a) {
        var L = Na__ImageViewerMarkup__NoteLayout(a);
        var base = ctx.globalAlpha;
        ctx.save();
        if (a.bx && L.hasText) {
            ctx.globalAlpha = base * (a.bo > 0 ? a.bo : 1);
            ctx.fillStyle   = a.bx;
            ctx.fillRect(L.box.x, L.box.y, L.box.w, L.box.h);
            ctx.globalAlpha = base;
        }
        if (L.path.length >= 4) {
            ctx.beginPath();
            ctx.moveTo(L.path[0], L.path[1]);
            for (var i = 2; i < L.path.length; i += 2) ctx.lineTo(L.path[i], L.path[i + 1]);
            ctx.lineWidth   = a.w;
            ctx.strokeStyle = a.c;
            ctx.lineJoin    = 'round';
            if (a.ls === 'dashed') {
                var dash = Math.max(NA_AN.dashMm, (a.m || NA_AN_DEFAULT.mm) * 3) * L.z;
                ctx.setLineDash([dash, dash]);
                ctx.lineCap = 'butt';
            } else if (a.ls === 'dotted') {
                ctx.setLineDash([0, a.w * 2.4]);
                ctx.lineCap = 'round';
            } else {
                ctx.lineCap = 'round';
            }
            ctx.stroke();
            ctx.setLineDash([]);
        }
        Na__ImageViewerMarkup__DrawNoteEnd(ctx, a, L);
        if (L.hasText) {
            ctx.fillStyle    = a.c;
            ctx.font         = NA_AN.weight + ' ' + L.font + 'px ' + NA_AN.font;
            ctx.textAlign    = L.align;
            ctx.textBaseline = 'alphabetic';
            L.lines.forEach(function(line) { if (line.text) ctx.fillText(line.text, line.x, line.y); });
        }
        ctx.restore();
    }

    // The mark at the point: a ring, a dot, an open or a closed arrow, or none.
    // An arrow points at the point and opens back towards the note.
    function Na__ImageViewerMarkup__DrawNoteEnd(ctx, a, L) {
        var size = L.endPx, tip = L.tip;
        if (a.e === 'none' || !(size > 0)) return;
        ctx.fillStyle   = a.c;
        ctx.strokeStyle = a.c;
        ctx.lineWidth   = a.w;
        ctx.setLineDash([]);
        ctx.beginPath();
        if (a.e === 'circle' || a.e === 'dot') {
            ctx.arc(tip.x, tip.y, size / 2, 0, Math.PI * 2);
            if (a.e === 'dot') ctx.fill();
            else               ctx.stroke();
            return;
        }
        var way = L.side < 0 ? -1 : 1, spread = size * 0.42;
        ctx.moveTo(tip.x + way * size, tip.y - spread);
        ctx.lineTo(tip.x, tip.y);
        ctx.lineTo(tip.x + way * size, tip.y + spread);
        if (a.e === 'closed-arrow') {
            ctx.closePath();
            ctx.fill();
        } else {
            ctx.lineCap  = 'round';
            ctx.lineJoin = 'round';
            ctx.stroke();
        }
    }

    // Which part of a note a point touches, tol photo px: 'tip', 'head',
    // 'line' or null. The point first (the smallest target, on what the note
    // marks), then the words, then the line with a wider reach
    // (Na__LeLeadGeo__Hit).
    function Na__ImageViewerMarkup__NoteHit(a, pt, tol) {
        var L = Na__ImageViewerMarkup__NoteLayout(a);
        if (Math.hypot(pt.x - L.tip.x, pt.y - L.tip.y) <= L.endR + tol) return 'tip';
        if (L.hasText) {
            var b = L.box;
            if (pt.x >= b.x - tol && pt.x <= b.x + b.w + tol && pt.y >= b.y - tol && pt.y <= b.y + b.h + tol) return 'head';
        }
        var reach = tol * 1.5 + a.w / 2, reach2 = reach * reach, p = L.path;
        for (var i = 0; i + 3 < p.length; i += 2) {
            if (Na__ImageViewerMarkup__DistSqToSeg(pt.x, pt.y, p[i], p[i + 1], p[i + 2], p[i + 3]) <= reach2) return 'line';
        }
        return null;
    }

    // The topmost note a press lands on: { index, what }, or null.
    function Na__ImageViewerMarkup__NoteAt(img) {
        var list = na_marksByKey[Na__ImageViewerMarkup__Key()] || [];
        var tol  = Na__ImageViewerMarkup__ToImagePx(NA_AN.hitPx);
        for (var i = list.length - 1; i >= 0; i--) {
            if (list[i].k !== 'an') continue;
            var what = Na__ImageViewerMarkup__NoteHit(list[i], img, tol);
            if (what) return { index: i, what: what };
        }
        return null;
    }

    // One note as it is kept in the model (p already in photo px).
    function Na__ImageViewerMarkup__NoteOut(a, p) {
        var R = Na__ImageViewerMarkup__Round;
        var out = { k: 'an', c: a.c, w: Math.max(0.01, R(a.w)), m: R(a.m), p: p, tx: String(a.tx || ''),
                    fs: R(a.fs), e: a.e, es: R(a.es), ls: a.ls };
        if (a.t === 'technical') out.t = 'technical';
        if (a.bx) {
            out.bx = a.bx;
            out.bo = R(a.bo > 0 ? a.bo : 1);
            if (a.be) out.be = R(a.be);
        }
        return out;
    }

    // One note from the model: null when it cannot be drawn (no words, no
    // weight, no text size, or not two points); an end, a line or a box that
    // is not one takes the default.
    function Na__ImageViewerMarkup__NoteIn(raw, scale, halfW, halfH) {
        if (!Array.isArray(raw.p) || raw.p.length !== 4 || typeof raw.tx !== 'string' || !raw.tx.trim()) return null;
        var m = Number(raw.m), fs = Number(raw.fs), w = Number(raw.w);
        if (!(m > 0) || !(fs > 0) || !(w > 0) || !isFinite(m) || !isFinite(fs) || !isFinite(w)) return null;
        var p = [];
        for (var i = 0; i < 4; i++) {
            var v = Number(raw.p[i]);
            if (!isFinite(v)) return null;
            p.push(v * scale - (i % 2 ? halfH : halfW));
        }
        var es = Number(raw.es);
        var a = {
            k: 'an', c: /^#[0-9a-f]{6}$/i.test(raw.c) ? String(raw.c).toLowerCase() : NA_AN_DEFAULT.colour,
            w: w * scale, m: m, p: p, tx: raw.tx, fs: fs,
            e:  NA_AN_ENDS.some(function(x) { return x.e === raw.e; }) ? raw.e : NA_AN_DEFAULT.end,
            es: es > 0 && isFinite(es) ? es : NA_AN_DEFAULT.endMm,
            ls: NA_AN_LINES.some(function(x) { return x.ls === raw.ls; }) ? raw.ls : NA_AN_DEFAULT.line
        };
        if (raw.t === 'technical') a.t = 'technical';
        if (/^#[0-9a-f]{6}$/i.test(raw.bx)) {
            a.bx = String(raw.bx).toLowerCase();
            var bo = Number(raw.bo), be = Number(raw.be);
            a.bo = bo > 0 && bo <= 1 ? bo : 1;
            if (be && isFinite(be)) a.be = be;
        }
        return a;
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Overlay Rendering
    // -------------------------------------------------------------------------

    // The viewer's image-to-canvas transform as the six numbers of a canvas
    // transform, read off the Core so the viewer's maths stays single-sourced.
    function Na__ImageViewerMarkup__ViewMatrix() {
        var o  = na_core.imgToScreen({ x: 0, y: 0 });
        var ex = na_core.imgToScreen({ x: 1, y: 0 });
        var ey = na_core.imgToScreen({ x: 0, y: 1 });
        return { a: ex.x - o.x, b: ex.y - o.y, c: ey.x - o.x, d: ey.y - o.y, e: o.x, f: o.y };
    }

    // A look's parts, on a context already in the photo's frame.
    function Na__ImageViewerMarkup__DrawLook(ctx, look) {
        var base = ctx.globalAlpha;
        ctx.save();
        ctx.scale(look.z, look.z);
        for (var i = 0; i < look.parts.length; i++) {
            var part = look.parts[i];
            if (part.stroke) {
                ctx.lineWidth   = part.width;
                ctx.strokeStyle = part.stroke;
                ctx.lineCap     = part.cap  || 'round';
                ctx.lineJoin    = part.join || 'round';
                if (part.miter) ctx.miterLimit = part.miter;
                ctx.stroke(part.path);
            } else {
                ctx.globalAlpha = base * (part.alpha === undefined ? 1 : part.alpha);   // <-- Within a faded mark's own alpha
                ctx.fillStyle   = part.fill;
                ctx.fill(part.path);
                ctx.globalAlpha = base;
            }
        }
        ctx.restore();
    }

    // One pen stroke, in image space (the canvas is already in the photo's frame).
    function Na__ImageViewerMarkup__DrawStroke(ctx, s, live) {
        if (!s.p || s.p.length < 2) return;
        Na__ImageViewerMarkup__DrawLook(ctx, live ? Na__ImageViewerMarkup__LiveLook(s) : Na__ImageViewerMarkup__Look(s));
    }

    // The scratch canvas a highlighter stroke is drawn on before it is laid on
    // the photo: the stroke is one solid shape there, so where it crosses
    // itself it does not double up (IdeaSpace's group opacity).
    function Na__ImageViewerMarkup__Scratch(w, h) {
        if (!na_scratch) na_scratch = document.createElement('canvas');
        if (na_scratch.width !== w || na_scratch.height !== h) { na_scratch.width = w; na_scratch.height = h; }
        return na_scratch.getContext('2d');
    }

    // The highlighter strokes, under the ink: each one 0.55 opaque, multiplied
    // over the photo, so it tints what is under it and never covers it.
    // The snapshot (renderView) draws the overlays on a clear layer that is laid
    // on the photo afterwards, where a multiply would have nothing to multiply:
    // there each band is blended with the photo here and laid on already
    // blended. The full-size export draws the photo first, so it needs nothing.
    function Na__ImageViewerMarkup__DrawHighlights(ctx, strokes, m) {
        if (!strokes.length) return;
        var cw = ctx.canvas.width, ch = ctx.canvas.height;
        var base = ctx.getTransform();
        var full = base.multiply(new DOMMatrix([m.a, m.b, m.c, m.d, m.e, m.f]));
        var exporting = typeof na_core.isExporting === 'function' && na_core.isExporting();
        if (exporting && !Na__ImageViewerMarkup__PhotoBeneath(ctx)) {
            var photo = (typeof na_core.getExportImage === 'function' && na_core.getExportImage())   // <-- The export's own clean copy, when the Core offers it
                     || (typeof na_core.getImage === 'function' && na_core.getImage());
            if (photo && Na__ImageViewerMarkup__DrawHighlightsBlended(ctx, strokes, full, photo)) return;
        }
        var sctx = Na__ImageViewerMarkup__Scratch(cw, ch);
        strokes.forEach(function(item) {
            var s = item.s, bb = Na__ImageViewerMarkup__Bounds(s);
            var pad = s.w * 0.4;                                                // the frayed ends and a dab reach past the stroke's own box
            var x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
            [[bb.x0 - pad, bb.y0 - pad], [bb.x1 + pad, bb.y0 - pad], [bb.x0 - pad, bb.y1 + pad], [bb.x1 + pad, bb.y1 + pad]].forEach(function(c) {
                var q = full.transformPoint(new DOMPoint(c[0], c[1]));
                x0 = Math.min(x0, q.x); y0 = Math.min(y0, q.y); x1 = Math.max(x1, q.x); y1 = Math.max(y1, q.y);
            });
            x0 = Math.max(0, Math.floor(x0) - 2); y0 = Math.max(0, Math.floor(y0) - 2);
            x1 = Math.min(cw, Math.ceil(x1) + 2);  y1 = Math.min(ch, Math.ceil(y1) + 2);
            if (x1 <= x0 || y1 <= y0) return;
            sctx.setTransform(1, 0, 0, 1, 0, 0);
            sctx.clearRect(x0, y0, x1 - x0, y1 - y0);
            sctx.setTransform(full);
            Na__ImageViewerMarkup__DrawLook(sctx, item.live ? Na__ImageViewerMarkup__LiveLook(s) : Na__ImageViewerMarkup__Look(s));
            ctx.save();
            ctx.setTransform(1, 0, 0, 1, 0, 0);
            ctx.globalAlpha              = NA_HL_ALPHA * (item.fade === undefined ? 1 : item.fade);
            ctx.globalCompositeOperation = NA_HL_BLEND;
            ctx.drawImage(na_scratch, x0, y0, x1 - x0, y1 - y0, x0, y0, x1 - x0, y1 - y0);
            ctx.restore();
        });
    }

    // Is the photo already on the export's canvas (opaque at both corners, or
    // unreadable because the photo itself was drawn there)?
    function Na__ImageViewerMarkup__PhotoBeneath(ctx) {
        try {
            var a = ctx.getImageData(0, 0, 1, 1).data, b = ctx.getImageData(ctx.canvas.width - 1, ctx.canvas.height - 1, 1, 1).data;
            return a[3] === 255 && b[3] === 255;
        } catch (e) {
            return true;
        }
    }

    // A snapshot's highlighters: on a second scratch canvas, the photo and the
    // marks laid so far, the band multiplied over them at 0.55, then only the
    // band's own shape kept and laid on the snapshot's layer. That layer goes
    // onto the photo as it is, so the picture matches the screen. A photo that
    // would taint the layer (a file the page may not read back) is never laid
    // on it: false, and the bands are drawn as on screen instead, so the
    // snapshot can still be saved.
    function Na__ImageViewerMarkup__DrawHighlightsBlended(ctx, strokes, full, photo) {
        var cw = ctx.canvas.width, ch = ctx.canvas.height;
        var size = na_core.getImageSize();
        var blend = document.createElement('canvas');                   // <-- New each time: a tainted canvas stays tainted
        blend.width = cw; blend.height = ch;
        var bctx = blend.getContext('2d');
        try {
            bctx.setTransform(full);
            bctx.drawImage(photo, -size.w / 2, -size.h / 2, size.w, size.h);
            bctx.getImageData(0, 0, 1, 1);
        } catch (e) {
            return false;
        }
        var band = Na__ImageViewerMarkup__Scratch(cw, ch);
        strokes.forEach(function(item) {
            var s = item.s;
            band.setTransform(1, 0, 0, 1, 0, 0);
            band.clearRect(0, 0, cw, ch);
            band.setTransform(full);
            Na__ImageViewerMarkup__DrawLook(band, item.live ? Na__ImageViewerMarkup__LiveLook(s) : Na__ImageViewerMarkup__Look(s));
            bctx.save();
            bctx.setTransform(1, 0, 0, 1, 0, 0);
            bctx.globalCompositeOperation = 'source-over';
            bctx.globalAlpha = 1;
            bctx.clearRect(0, 0, cw, ch);
            bctx.setTransform(full);
            bctx.drawImage(photo, -size.w / 2, -size.h / 2, size.w, size.h);
            bctx.setTransform(1, 0, 0, 1, 0, 0);
            bctx.drawImage(ctx.canvas, 0, 0);
            bctx.globalAlpha = NA_HL_ALPHA * (item.fade === undefined ? 1 : item.fade);
            bctx.globalCompositeOperation = NA_HL_BLEND;
            bctx.drawImage(na_scratch, 0, 0);
            bctx.globalAlpha = 1;
            bctx.globalCompositeOperation = 'destination-in';
            bctx.drawImage(na_scratch, 0, 0);
            bctx.restore();
            ctx.save();
            ctx.setTransform(1, 0, 0, 1, 0, 0);
            ctx.drawImage(blend, 0, 0);
            ctx.restore();
        });
        return true;
    }

    function Na__ImageViewerMarkup__Render(ctx) {
        if (!ctx) return;
        var key = Na__ImageViewerMarkup__Key();
        if (!key) return;

        var list    = na_marksByKey[key] || [];
        var editing = na_edit && na_edit.key === key ? na_edit : null;
        var placing = na_note && na_note.key === key ? Na__ImageViewerMarkup__PlacingNote() : null;
        var doomed  = na_erase ? na_erase.doomed : null;
        if (list.length || na_live || editing || placing) {
            var m = Na__ImageViewerMarkup__ViewMatrix();
            var highlights = [], pens = [], notes = [];                        // <-- Bands under the ink, notes over everything
            list.forEach(function(s, i) {
                if (editing && i === editing.index) return;                    // <-- Drawn from the words being typed
                var item = { s: s, fade: doomed && doomed.indexOf(s) >= 0 ? NA_FADE : 1 };
                (s.k === 'hl' ? highlights : s.k === 'an' ? notes : pens).push(item);
            });
            if (na_live) (na_live.k === 'hl' ? highlights : pens).push({ s: na_live, live: true, fade: 1 });
            if (editing) notes.push({ s: editing.rec, fade: 1 });
            if (placing) notes.push({ s: placing, fade: 1 });
            Na__ImageViewerMarkup__DrawHighlights(ctx, highlights, m);
            if (pens.length || notes.length) {
                ctx.save();
                ctx.transform(m.a, m.b, m.c, m.d, m.e, m.f);
                pens.forEach(function(item) { ctx.globalAlpha = item.fade; Na__ImageViewerMarkup__DrawStroke(ctx, item.s, item.live); });
                notes.forEach(function(item) { ctx.globalAlpha = item.fade; Na__ImageViewerMarkup__DrawNote(ctx, item.s); });
                ctx.restore();
            }
        }
        var exporting = typeof na_core.isExporting === 'function' && na_core.isExporting();
        if (editing && !exporting) Na__ImageViewerMarkup__PlaceEditor();          // <-- The words' box follows a pan, a zoom or a turn
        if (na_active && na_cursor && !na_press && !exporting && !na_registered[na_tool] && na_tool !== 'annotation') Na__ImageViewerMarkup__DrawBrush(ctx);
    }

    // A ring at the pointer the size of the mark it would make (the eraser's disc).
    function Na__ImageViewerMarkup__DrawBrush(ctx) {
        var ratio  = na_core.getRatio();
        var eraser = na_tool === 'eraser';
        var radius = Math.max(2 * ratio, (eraser ? na_eraser.size : Na__ImageViewerMarkup__InkPx() / 2) * ratio);
        ctx.save();
        if (!eraser) {
            ctx.globalAlpha = 0.35;
            ctx.fillStyle   = Na__ImageViewerMarkup__Ink().colour;
            ctx.beginPath();
            ctx.arc(na_cursor.x, na_cursor.y, radius, 0, Math.PI * 2);
            ctx.fill();
            ctx.globalAlpha = 1;
        }
        [['rgba(255, 255, 255, 0.92)', 3], ['#1b1f24', 1.2]].forEach(function(pen) {
            ctx.beginPath();
            ctx.arc(na_cursor.x, na_cursor.y, radius, 0, Math.PI * 2);
            ctx.strokeStyle = pen[0];
            ctx.lineWidth   = pen[1] * ratio;
            ctx.stroke();
        });
        ctx.restore();
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Marking
    // -------------------------------------------------------------------------

    // A stroke keeps its pen: the colour, the width in photo px (the screen
    // width at the zoom it was made), the weight in mm its look is drawn at, and
    // a pen's type.
    var NA_STRAIGHT_KINDS = { pen: 1, hl: 1 };     // <-- The marks Shift draws straight

    function Na__ImageViewerMarkup__BeginStroke(img) {
        var ink = Na__ImageViewerMarkup__Ink();
        var key = Na__ImageViewerMarkup__Key();
        var size = na_core.getImageSize();
        na_sizeByKey[key] = { w: size.w, h: size.h };
        na_live = { k: na_tool, c: ink.colour, w: Na__ImageViewerMarkup__ToImagePx(Na__ImageViewerMarkup__InkPx()), m: ink.mm, p: [img.x, img.y] };
        if (na_tool === 'pen' && ink.type !== 'digital') na_live.t = ink.type;
    }

    // Keep the point when the pointer has moved far enough from the last kept
    // one. The pen or the highlighter with Shift held draws straight from where
    // it started (Adam, 11-Dec-2026: "holding shift plus drawing should create
    // straight lines"); it is still one stroke, saved with its two points.
    function Na__ImageViewerMarkup__ExtendStroke(img, straight) {
        if (!na_live) return false;
        var p = na_live.p, n = p.length;
        if (NA_STRAIGHT_KINDS[na_live.k] && straight) {
            na_live.straight = true;
            na_live.p = [p[0], p[1], img.x, img.y];
            return true;
        }
        if (na_live.straight) {                          // Shift let go: carry on freehand from the line's end
            na_live.straight = false;
            na_live.p = p.slice(0, 2).concat(n > 2 ? p.slice(2, 4) : []);
            p = na_live.p; n = p.length;
        }
        if (n / 2 >= NA_MAX_POINTS) return false;
        var step = Na__ImageViewerMarkup__ToImagePx(NA_MIN_STEP_PX);
        var dx = img.x - p[n - 2], dy = img.y - p[n - 1];
        if (dx * dx + dy * dy < step * step) return false;
        p.push(img.x, img.y);
        return true;
    }

    // IdeaSpace's finish: two passes of a three-point average, then
    // Douglas-Peucker within 0.6 screen px, every point to 0.01 photo px (so
    // the look's seed reads the same after a reload). A straight stroke keeps
    // its two points.
    function Na__ImageViewerMarkup__FinishStroke(img, straight) {
        var s = na_live;
        na_live = null;
        if (!s) return;
        var key = Na__ImageViewerMarkup__Key();

        if (NA_STRAIGHT_KINDS[s.k] && straight && img) {
            s.p = [s.p[0], s.p[1], img.x, img.y];
            s.straight = true;
        } else if (img && !s.straight && s.p.length / 2 < NA_MAX_POINTS) {
            var n = s.p.length;
            if (s.p[n - 2] !== img.x || s.p[n - 1] !== img.y) s.p.push(img.x, img.y);
        }
        if (!s.straight) {
            s.p = Na__ImageViewerMarkup__Average(s.p, NA_SMOOTH_PASSES);
            s.p = Na__ImageViewerMarkup__Simplify(s.p, Na__ImageViewerMarkup__ToImagePx(NA_SIMPLIFY_PX));
        }
        delete s.straight;
        delete s.bb;
        s.p = s.p.map(Na__ImageViewerMarkup__Round);
        if (s.p.length === 4 && s.p[0] === s.p[2] && s.p[1] === s.p[3]) s.p = s.p.slice(0, 2);   // a click is a dot
        s.w = Math.max(0.01, Na__ImageViewerMarkup__Round(s.w));

        var list = Na__ImageViewerMarkup__List(key);
        if (list.length >= NA_MAX_STROKES) {
            Na__ImageViewerMarkup__Toast('This photo already has all the markup it can hold.', true);
            na_core.requestDraw();
            return;
        }
        na_core.pushHistory();
        list.push(s);
        Na__ImageViewerMarkup__Changed(key);
    }

    function Na__ImageViewerMarkup__CancelStroke() {
        na_live = null;
        na_core.requestDraw();
    }

    // The first change in an eraser drag takes the undo snapshot, so a drag that
    // touches nothing leaves nothing to undo.
    function Na__ImageViewerMarkup__BeginErase() {
        if (!na_erase || na_erase.pushed) return;
        na_core.pushHistory();
        na_erase.pushed = true;
    }

    // Take the eraser's disc at one point of the photo out of the marks. In
    // Stroke mode a mark it touches fades and goes when the eraser is let go
    // (IdeaSpace's eraser); in Part mode the disc is cut out at once. A note is
    // taken whole in either: a touch on its point, its line or its words.
    function Na__ImageViewerMarkup__EraseAt(img) {
        var list = na_marksByKey[Na__ImageViewerMarkup__Key()];
        if (!list || !list.length) return false;
        var r = Na__ImageViewerMarkup__ToImagePx(na_eraser.size);
        var changed = false, faded = false;
        var doomed = na_erase ? na_erase.doomed : null;
        for (var i = list.length - 1; i >= 0; i--) {
            var s = list[i], note = s.k === 'an';
            if (na_eraser.mode === 'part' && !note) {
                var pieces = Na__ImageViewerMarkup__ClipByDisc(s, img, r);
                if (!pieces) continue;
                Na__ImageViewerMarkup__BeginErase();
                list.splice.apply(list, [i, 1].concat(pieces));
                changed = true;
                continue;
            }
            var hit = note ? !!Na__ImageViewerMarkup__NoteHit(s, img, r) : Na__ImageViewerMarkup__StrokeHit(s, img, r);
            if (!hit) continue;
            if (na_eraser.mode === 'part') {                                   // <-- A note goes whole
                Na__ImageViewerMarkup__BeginErase();
                list.splice(i, 1);
                changed = true;
            } else if (doomed && doomed.indexOf(s) < 0) {
                doomed.push(s);
                faded = true;
            }
        }
        if (changed && na_erase) na_erase.changed = true;
        return changed || faded;
    }

    // The eraser's path between two pointer positions, sampled so a fast drag
    // cannot jump over a mark.
    function Na__ImageViewerMarkup__EraseAlong(from, to) {
        var r  = Na__ImageViewerMarkup__ToImagePx(na_eraser.size);
        var dx = to.x - from.x, dy = to.y - from.y;
        var steps = Math.max(1, Math.ceil(Math.sqrt(dx * dx + dy * dy) / (r * NA_ERASE_STEP)));
        for (var k = 1; k <= steps; k++) {
            Na__ImageViewerMarkup__EraseAt({ x: from.x + dx * k / steps, y: from.y + dy * k / steps });
        }
    }

    // Esc while erasing: the faded marks stay (what Part has already cut is kept).
    function Na__ImageViewerMarkup__CancelErase() {
        if (na_erase) na_erase.doomed = [];
        Na__ImageViewerMarkup__FinishErase();
    }

    // Let go: every mark that faded goes, in one undo step.
    function Na__ImageViewerMarkup__FinishErase() {
        var erase = na_erase;
        na_erase = null;
        var key  = Na__ImageViewerMarkup__Key();
        var list = key ? na_marksByKey[key] : null;
        if (erase && erase.doomed.length && list) {
            if (!erase.pushed) na_core.pushHistory();
            na_marksByKey[key] = list.filter(function(s) { return erase.doomed.indexOf(s) < 0; });
            erase.changed = true;
        }
        if (erase && erase.changed) Na__ImageViewerMarkup__Changed(key);
        else                        na_core.requestDraw();
    }

    function Na__ImageViewerMarkup__ClearAll() {
        var key  = Na__ImageViewerMarkup__Key();
        var list = key ? na_marksByKey[key] : null;
        if (!list || !list.length) return;
        na_core.pushHistory();
        na_marksByKey[key] = [];
        Na__ImageViewerMarkup__Changed(key);
        Na__ImageViewerMarkup__Toast('Markup cleared from this photo');
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Annotating (IdeaSpace's Leader Tool)
    // -------------------------------------------------------------------------
    // Two clicks or one drag: the point, then where the note goes, the line
    // following the pointer as it will land. The words open at once: Enter is
    // a new line, Ctrl+Enter or a click away finishes, Esc leaves no trace, and
    // a note left empty is not made. Double-click a note to change its words
    // (emptied, it goes); drag a note to move it, or its point to move that.
    // Each is one undo step.

    // A press with the Annotation tool.
    function Na__ImageViewerMarkup__NoteDown(img, e) {
        var key = Na__ImageViewerMarkup__Key();
        if (na_edit) { Na__ImageViewerMarkup__CommitEdit(); return; }        // <-- A click away finishes the words, and does nothing more
        if (na_note && na_note.phase === 'aim') {                              // <-- The second click: the note goes here
            var at = Na__ImageViewerMarkup__ClampToPhoto(img);
            na_note.at = { x: at.x, y: at.y };
            Na__ImageViewerMarkup__StartWords();
            return;
        }
        var hit = Na__ImageViewerMarkup__NoteAt(img);
        if (hit && hit.what !== 'line') {
            na_move = { key: key, index: hit.index, what: hit.what, from: { x: img.x, y: img.y }, orig: na_marksByKey[key][hit.index], moved: false };
            Na__ImageViewerMarkup__UpdateCursor();
            return;
        }
        if (!img.inside) return;                                               // <-- A note marks a point on the photo
        var size = na_core.getImageSize();
        na_sizeByKey[key] = { w: size.w, h: size.h };
        na_note = { key: key, tip: { x: img.x, y: img.y }, at: { x: img.x, y: img.y }, down: Na__ImageViewerMarkup__CanvasPoint(e), phase: 'drag' };
    }

    // A point held to the photo's edge.
    function Na__ImageViewerMarkup__ClampToPhoto(img) {
        var size = na_core.getImageSize(), hw = size.w / 2, hh = size.h / 2;
        return { x: Math.max(-hw, Math.min(hw, img.x)), y: Math.max(-hh, Math.min(hh, img.y)) };
    }

    // Let go: a drag places the note; a click waits for the second click.
    function Na__ImageViewerMarkup__NoteUp(e) {
        if (na_move) { Na__ImageViewerMarkup__FinishMove(); return; }
        if (!na_note || na_note.phase !== 'drag') return;
        var p = Na__ImageViewerMarkup__CanvasPoint(e);
        var min = NA_AN.minMm * NA_PX_PER_MM * na_core.getRatio();
        if (Math.hypot(p.x - na_note.down.x, p.y - na_note.down.y) < min) {
            na_note.phase = 'aim';
            na_core.requestDraw();
            return;
        }
        var at = Na__ImageViewerMarkup__ImagePoint(e, true);
        na_note.at = { x: at.x, y: at.y };
        Na__ImageViewerMarkup__StartWords();
    }

    // The note being placed, as it will land (no words yet).
    function Na__ImageViewerMarkup__PlacingNote() {
        if (!na_note) return null;
        if (!na_note.draft || na_note.draft.p[2] !== na_note.at.x || na_note.draft.p[3] !== na_note.at.y) {
            na_note.draft = Na__ImageViewerMarkup__NewNote(na_note.tip, na_note.at, '');
        }
        return na_note.draft;
    }

    function Na__ImageViewerMarkup__CancelNote() {
        na_note = null;
        na_core.requestDraw();
    }

    function Na__ImageViewerMarkup__StartWords() {
        var n = na_note;
        na_note = null;
        if (!n) return;
        Na__ImageViewerMarkup__OpenEditor(n.key, -1, Na__ImageViewerMarkup__NewNote(n.tip, n.at, ''));
    }

    // A drag on a note or its point. A press is not a move until it travels
    // 2 screen px, so a click (or a double-click) changes nothing.
    function Na__ImageViewerMarkup__MoveNote(pt) {
        var mv = na_move, list = na_marksByKey[mv.key];
        if (!list || mv.key !== Na__ImageViewerMarkup__Key()) return;
        var dx = pt.x - mv.from.x, dy = pt.y - mv.from.y;
        if (!mv.moved && Math.hypot(dx, dy) < Na__ImageViewerMarkup__ToImagePx(2)) return;
        mv.moved = true;
        var o = mv.orig.p, p;
        if (mv.what === 'tip') {
            var tip = Na__ImageViewerMarkup__ClampToPhoto({ x: o[0] + dx, y: o[1] + dy });
            p = [tip.x, tip.y, o[2], o[3]];
        } else {
            var at = Na__ImageViewerMarkup__ClampToPhoto({ x: o[2] + dx, y: o[3] + dy });
            p = [o[0], o[1], at.x, at.y];
        }
        list[mv.index] = Na__ImageViewerMarkup__NoteWith(mv.orig, { p: p });   // <-- The end not dragged keeps its exact place
    }

    // One undo step: the note as it was goes back for the snapshot, then the
    // moved one takes its place.
    function Na__ImageViewerMarkup__FinishMove() {
        var mv = na_move;
        na_move = null;
        Na__ImageViewerMarkup__UpdateCursor();
        var list = mv ? na_marksByKey[mv.key] : null;
        if (!mv || !mv.moved || !list || mv.key !== Na__ImageViewerMarkup__Key()) { na_core.requestDraw(); return; }
        var moved = list[mv.index];
        list[mv.index] = mv.orig;
        na_core.pushHistory();
        list[mv.index] = moved;
        Na__ImageViewerMarkup__Changed(mv.key);
    }

    function Na__ImageViewerMarkup__CancelMove() {
        var mv = na_move;
        na_move = null;
        if (mv && mv.moved && na_marksByKey[mv.key]) na_marksByKey[mv.key][mv.index] = mv.orig;
        Na__ImageViewerMarkup__UpdateCursor();
        na_core.requestDraw();
    }

    // THE WORDS | A text box over the note, in the photo's own frame, its own
    // text clear and its caret in the note's colour: the canvas draws the
    // words as they will be, and the box only takes the typing.
    function Na__ImageViewerMarkup__OpenEditor(key, index, rec) {
        na_edit = { key: key, index: index, rec: rec, orig: index >= 0 ? rec : null };
        if (index >= 0) {                                                      // <-- The options show the note's own, and change it (IdeaSpace's panel)
            Na__ImageViewerMarkup__TakeNoteSettings(rec);
            Na__ImageViewerMarkup__RefreshBar();
        }
        if (!na_editor) Na__ImageViewerMarkup__MakeEditor();
        na_editor.value = rec.tx || '';
        na_editor.style.display = 'block';
        Na__ImageViewerMarkup__PlaceEditor();
        na_editor.focus();
        na_editor.setSelectionRange(na_editor.value.length, na_editor.value.length);
        na_core.requestDraw();
    }

    function Na__ImageViewerMarkup__TakeNoteSettings(a) {
        na_an.colour     = a.c;
        na_an.mm         = a.m;
        na_an.fs         = a.fs;
        na_an.type       = a.t === 'technical' ? 'technical' : 'digital';
        na_an.end        = a.e;
        na_an.endMm      = a.es;
        na_an.line       = a.ls;
        na_an.box        = !!a.bx;
        na_an.boxOpacity = a.bx ? a.bo : na_an.boxOpacity;
        na_an.boxExtend  = a.bx ? Math.round((a.be || 0) / NA_AN_HAND * 100) / 100 : na_an.boxExtend;
    }

    function Na__ImageViewerMarkup__MakeEditor() {
        na_editor = document.createElement('textarea');
        na_editor.id        = 'naImageViewer_markupNoteText';
        na_editor.className = 'naImageViewer__MarkupNoteEditor';
        na_editor.setAttribute('aria-label', 'Annotation text: Enter for a new line, Ctrl+Enter to finish, Esc to leave it');
        na_editor.setAttribute('spellcheck', 'false');
        na_editor.setAttribute('wrap', 'off');
        na_editor.addEventListener('input', function() {
            if (!na_edit) return;
            na_edit.rec = Na__ImageViewerMarkup__NoteWith(na_edit.rec, { tx: na_editor.value });
            Na__ImageViewerMarkup__PlaceEditor();
            na_core.requestDraw();
        });
        na_editor.addEventListener('keydown', function(e) {
            e.stopPropagation();                                               // <-- Every key is the words' own
            if (e.key === 'Escape') {
                e.preventDefault();
                Na__ImageViewerMarkup__AbandonEdit();
            } else if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) {
                e.preventDefault();
                Na__ImageViewerMarkup__CommitEdit();
            }
        });
        ['keyup', 'keypress', 'mousedown', 'dblclick', 'wheel'].forEach(function(type) {
            na_editor.addEventListener(type, function(e) { e.stopPropagation(); });
        });
        na_editor.addEventListener('blur', function() {
            if (na_edit && document.hasFocus()) Na__ImageViewerMarkup__CommitEdit();   // <-- A click away finishes; SketchUp taking the focus does not
        });
        na_wrap.appendChild(na_editor);
    }

    // The text box over the words: in photo px, mapped onto the screen by the
    // view's own transform, its first baseline on the note's.
    function Na__ImageViewerMarkup__PlaceEditor() {
        if (!na_edit || !na_editor) return;
        var L = Na__ImageViewerMarkup__NoteLayout(na_edit.rec);
        var m = Na__ImageViewerMarkup__ViewMatrix(), r = na_core.getRatio();
        var cr = na_canvas.getBoundingClientRect(), wr = na_wrap.getBoundingClientRect();
        var ox = cr.left - wr.left + na_wrap.scrollLeft, oy = cr.top - wr.top + na_wrap.scrollTop;
        var lines = Math.max(1, String(na_editor.value).split('\n').length);
        var width = Math.max(L.text.w, L.font * 0.6) + L.font * 0.8;         // <-- Room for the caret and the next letter
        var left  = L.side > 0 ? L.text.x : L.text.x + L.text.w - width;
        var top   = L.lines[0].y - Na__ImageViewerMarkup__BaselineInBox() * L.font;
        var x = m.a * left + m.c * top + m.e, y = m.b * left + m.d * top + m.f;
        var s = na_editor.style;
        s.font        = NA_AN.weight + ' ' + L.font + 'px ' + NA_AN.font;
        s.lineHeight  = String(NA_AN.lineSpacing);
        s.width       = width + 'px';
        s.height      = (lines * L.lineH + L.font * 0.2) + 'px';
        s.textAlign   = L.align;
        s.caretColor  = na_edit.rec.c;
        s.transform   = 'matrix(' + [m.a / r, m.b / r, m.c / r, m.d / r, ox + x / r, oy + y / r].join(',') + ')';
    }

    function Na__ImageViewerMarkup__HideEditor() {
        if (!na_editor) return;
        na_editor.style.display = 'none';
        if (document.activeElement === na_editor) na_editor.blur();
    }

    // The words are done: a new note is made (one undo step) unless it is
    // empty; a changed note takes its new words, or goes when emptied.
    function Na__ImageViewerMarkup__CommitEdit() {
        var ed = na_edit;
        if (!ed) return;
        na_edit = null;
        Na__ImageViewerMarkup__HideEditor();
        var text  = String(ed.rec.tx || '').replace(/\s+$/, '');
        var empty = text.trim() === '';
        var list  = Na__ImageViewerMarkup__List(ed.key);
        var here  = ed.key === Na__ImageViewerMarkup__Key();                  // <-- The undo history is the photo on screen's
        if (ed.index < 0) {
            if (empty) { na_core.requestDraw(); return; }
            if (list.length >= NA_MAX_STROKES) {
                Na__ImageViewerMarkup__Toast('This photo already has all the markup it can hold.', true);
                na_core.requestDraw();
                return;
            }
            if (here) na_core.pushHistory();
            list.push(Na__ImageViewerMarkup__NoteWith(ed.rec, { tx: text }));
            Na__ImageViewerMarkup__Changed(ed.key);
            return;
        }
        if (list[ed.index] !== ed.orig) { na_core.requestDraw(); return; }     // <-- The marks changed under it (an undo): leave them
        var done = Na__ImageViewerMarkup__NoteWith(ed.rec, { tx: text });
        if (!empty && JSON.stringify(done) === JSON.stringify(ed.orig)) { na_core.requestDraw(); return; }
        if (here) na_core.pushHistory();
        if (empty) list.splice(ed.index, 1);
        else       list[ed.index] = done;
        Na__ImageViewerMarkup__Changed(ed.key);
    }

    function Na__ImageViewerMarkup__AbandonEdit() {
        na_edit = null;
        Na__ImageViewerMarkup__HideEditor();
        na_core.requestDraw();
    }

    // Double-click a note with the Annotation tool: its words open.
    function Na__ImageViewerMarkup__OnDoubleClick(e) {
        if (!na_active || na_tool !== 'annotation' || na_edit || e.target !== na_canvas) return;
        var hit = Na__ImageViewerMarkup__NoteAt(Na__ImageViewerMarkup__ImagePoint(e, false));
        if (!hit || hit.what !== 'head') return;
        e.preventDefault();
        e.stopPropagation();
        if (na_note) na_note = null;
        var key = Na__ImageViewerMarkup__Key();
        Na__ImageViewerMarkup__OpenEditor(key, hit.index, na_marksByKey[key][hit.index]);
    }

    // Leave the Annotation tool's work in hand: the words are kept, a note
    // half placed or moved is let go.
    function Na__ImageViewerMarkup__SettleNotes() {
        if (na_edit) Na__ImageViewerMarkup__CommitEdit();
        if (na_move) Na__ImageViewerMarkup__CancelMove();
        na_note = null;
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Tool State
    // -------------------------------------------------------------------------

    // Stop marking: let go of anything half done. The marks stay.
    function Na__ImageViewerMarkup__Reset() {
        Na__ImageViewerMarkup__SettleNotes();
        na_active      = false;
        na_live        = null;
        na_erase       = null;
        na_press       = null;
        na_cursor      = null;
        na_flyoutOpen  = false;
        na_barDrag     = null;
        Na__ImageViewerMarkup__HideToast();
    }

    // Another tool took the canvas. A tool in the pill that claims it by its own
    // name (registerTool's owner) keeps the pill open on that tool; any other
    // viewer tool closes the pill, and the pill's tool is let go first.
    function Na__ImageViewerMarkup__Release() {
        var owner = typeof na_core.getToolOwner === 'function' ? na_core.getToolOwner() : null;
        var id    = Na__ImageViewerMarkup__RegisteredByOwner(owner);
        if (id && na_active) {
            if (na_tool !== id) {
                Na__ImageViewerMarkup__LetGoRegistered();
                na_tool = id;
            }
            Na__ImageViewerMarkup__SettleNotes();
            na_live = null; na_erase = null; na_press = null; na_cursor = null;
            Na__ImageViewerMarkup__RefreshBar();
            na_core.requestDraw();
            return;
        }
        Na__ImageViewerMarkup__LetGoRegistered();
        Na__ImageViewerMarkup__Reset();
        Na__ImageViewerMarkup__UpdateCursor();
        Na__ImageViewerMarkup__RefreshBar();
        na_core.requestDraw();
    }

    function Na__ImageViewerMarkup__SetActive(on) {
        if (on) {
            var was = na_active;
            na_active = true;
            na_core.claimTool(NA_TOOL_NAME, Na__ImageViewerMarkup__Release);
            if (!was) Na__ImageViewerMarkup__CallRegistered(na_tool, 'activate');
            if (!Na__ImageViewerMarkup__Key()) Na__ImageViewerMarkup__Toast('Choose a folder of photos first.');
        } else {
            Na__ImageViewerMarkup__LetGoRegistered();
            Na__ImageViewerMarkup__Reset();
            na_core.releaseTool(NA_TOOL_NAME);
        }
        Na__ImageViewerMarkup__UpdateCursor();
        Na__ImageViewerMarkup__RefreshBar();
        Na__ImageViewerMarkup__ClampBar();
        na_core.requestDraw();
    }

    function Na__ImageViewerMarkup__SetTool(tool) {
        if (!NA_TOOLS[tool] && !na_registered[tool]) return;
        if (tool === na_tool && na_registered[tool] && na_active) { na_flyoutOpen = false; Na__ImageViewerMarkup__RefreshBar(); return; }
        Na__ImageViewerMarkup__LetGoRegistered();
        Na__ImageViewerMarkup__SettleNotes();
        na_tool       = tool;
        na_flyoutOpen = false;
        na_hoverNote  = false;
        na_live       = null;
        na_erase      = null;
        na_press      = null;
        if (na_active) {
            na_core.claimTool(NA_TOOL_NAME, Na__ImageViewerMarkup__Release);   // <-- Back from a pill tool that claimed by its own name
            Na__ImageViewerMarkup__CallRegistered(tool, 'activate');
        }
        Na__ImageViewerMarkup__UpdateCursor();
        Na__ImageViewerMarkup__RefreshBar();
        na_core.requestDraw();
    }

    function Na__ImageViewerMarkup__UpdateCursor() {
        if (!na_canvas || na_registered[na_tool]) return;                    // <-- A pill tool keeps its own cursor
        var cursor = '';
        if (na_active) cursor = na_press ? 'grabbing' : (na_move || (na_tool === 'annotation' && na_hoverNote)) ? 'move' : 'crosshair';
        if (na_canvas.style.cursor !== cursor) na_canvas.style.cursor = cursor;
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Tools Other Files Put In The Pill (contract 4.2)
    // -------------------------------------------------------------------------
    // window.Na__ImageViewer__Markup.registerTool({
    //     id         : 'vector',         the tool's name in the pill
    //     button     : element,          its button: moved into the slot when it is not in the pill
    //     activate   : function() {},    chosen while the pill is open, or the pill opened on it
    //     deactivate : function() {},    another pill tool chosen, the pill closed, or another viewer
    //                                    tool took the canvas; may come when already let go
    //     flyout     : function(el) {},  optional: fill the pill's options panel with its options
    //                                    (its own attributes, never data-act)
    //     key        : 'g',              optional: chooses it while the pill is open
    //     escape     : function() {},    optional: Esc while chosen; return true when it used the key
    //     hasMarks   : function(key) {}, optional: true when it has marks on that image; the
    //                                    image's dot and the Markup button show them (call
    //                                    Na__ImageViewer__Markup.syncMarkers() when they change)
    //     owner      : 'vector'          optional: the name it would claimTool by (default id)
    // });
    // The pill holds the canvas claim for every tool in it, so a pill tool need
    // not claim: another viewer tool taking the canvas reaches it as deactivate.
    // While it is chosen every press on the photo is its own: the pill takes
    // none, draws no brush and leaves the cursor alone. The middle button still
    // pans through the Core.

    var NA_RESERVED = { pen: 1, hl: 1, eraser: 1, annotation: 1 };

    function Na__ImageViewerMarkup__CallRegistered(id, what, arg) {
        var def = na_registered[id];
        if (!def || typeof def[what] !== 'function') return undefined;
        try { return def[what](arg); }
        catch (e) { return undefined; }                                      // <-- A pill tool's fault never breaks the pill
    }

    function Na__ImageViewerMarkup__LetGoRegistered() {
        if (na_registered[na_tool]) Na__ImageViewerMarkup__CallRegistered(na_tool, 'deactivate');
    }

    function Na__ImageViewerMarkup__RegisteredByOwner(owner) {
        if (!owner) return null;
        var ids = Object.keys(na_registered);
        for (var i = 0; i < ids.length; i++) {
            if ((na_registered[ids[i]].owner || ids[i]) === owner) return ids[i];
        }
        return null;
    }

    function Na__ImageViewerMarkup__WireRegistered(def) {
        var btn = def.button;
        if (!btn) return;
        if (!(na_pill && na_pill.contains(btn))) {
            var slot = Na__ImageViewerMarkup__El(def.slot || 'naImageViewer_markupSlotVector');
            if (slot) slot.appendChild(btn);
        }
        if (btn.classList) btn.classList.add('naImageViewer__MarkupTool');
        if (!btn.getAttribute('type')) btn.setAttribute('type', 'button');
        btn.setAttribute('aria-pressed', 'false');
        na_toolBtns[def.id] = btn;
        btn.addEventListener('click', function() { Na__ImageViewerMarkup__OnToolClick(def.id); });
    }

    function Na__ImageViewerMarkup__RegisterTool(def) {
        if (!def || typeof def.id !== 'string' || !/^[a-z][a-z0-9_-]*$/i.test(def.id)) return false;
        if (NA_RESERVED[def.id] || na_registered[def.id]) return false;
        if (typeof def.activate !== 'function' || typeof def.deactivate !== 'function') return false;
        var entry = {
            id: def.id, button: def.button || null, activate: def.activate, deactivate: def.deactivate,
            flyout: typeof def.flyout === 'function' ? def.flyout : null,
            escape: typeof def.escape === 'function' ? def.escape : null,
            key: typeof def.key === 'string' && /^[a-z]$/i.test(def.key) && !/^[aehmpt]$/i.test(def.key) ? def.key.toLowerCase() : '',   // <-- P, H, A, E and M are the pill's own; T is the Perspective tool's
            owner: typeof def.owner === 'string' && def.owner ? def.owner : def.id,
            slot: typeof def.slot === 'string' ? def.slot : '',
            hasMarks: typeof def.hasMarks === 'function' ? def.hasMarks : null   // <-- Its marks light the photo's dot and the Markup button too (board Post 8)
        };
        na_registered[def.id] = entry;
        if (na_inited) {
            Na__ImageViewerMarkup__WireRegistered(entry);
            Na__ImageViewerMarkup__RefreshBar();
        }
        return true;
    }

    function Na__ImageViewerMarkup__Open(tool) {
        if (tool && (NA_TOOLS[tool] || na_registered[tool]) && tool !== na_tool) {
            if (na_active) Na__ImageViewerMarkup__SetTool(tool);
            else           na_tool = tool;
        }
        if (!na_active) Na__ImageViewerMarkup__SetActive(true);
        return na_active;
    }

    function Na__ImageViewerMarkup__Close() {
        if (na_active) Na__ImageViewerMarkup__SetActive(false);
        return !na_active;
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Toolbar And Options
    // -------------------------------------------------------------------------

    function Na__ImageViewerMarkup__RefreshBar() {
        if (na_btnTool) {
            na_btnTool.classList.toggle('naImageViewer__Btn--active', na_active);
            na_btnTool.classList.toggle('naImageViewer__Btn--hasMarkup', Na__ImageViewerMarkup__HasMarks(Na__ImageViewerMarkup__Key()));
        }
        if (!na_bar) return;
        na_bar.classList.toggle('naImageViewer__MarkupBar--open', na_active);
        if (!na_active) return;

        na_bar.style.setProperty('--naMarkup-pen', na_pen.colour);
        na_bar.style.setProperty('--naMarkup-hl', na_hl.colour);
        na_bar.style.setProperty('--naMarkup-an', na_an.colour);
        Object.keys(na_toolBtns).forEach(function(tool) {
            var on = tool === na_tool;
            na_toolBtns[tool].classList.toggle('naImageViewer__MarkupTool--active', on);
            na_toolBtns[tool].setAttribute('aria-pressed', on ? 'true' : 'false');
        });
        if (na_btnOptions) {
            na_btnOptions.classList.toggle('naImageViewer__MarkupTool--open', na_flyoutOpen);
            na_btnOptions.setAttribute('aria-expanded', na_flyoutOpen ? 'true' : 'false');
        }
        if (na_flyout) {
            na_flyout.classList.toggle('naImageViewer__MarkupFlyout--open', na_flyoutOpen);
            if (na_flyoutOpen) Na__ImageViewerMarkup__BuildFlyout();
        }
    }

    // The options for the chosen tool: its colours and sizes, and for the eraser
    // what it takes and a way to clear the photo.
    function Na__ImageViewerMarkup__BuildFlyout() {
        if (na_registered[na_tool]) {
            na_flyout.innerHTML = '';
            Na__ImageViewerMarkup__CallRegistered(na_tool, 'flyout', na_flyout);
            return;
        }
        var def  = NA_TOOLS[na_tool];
        var html = '';

        if (na_tool === 'eraser') {
            html += '<div class="naImageViewer__MarkupFlyTitle">' + def.label + '</div>';
            html += Na__ImageViewerMarkup__Segmented('mode', 'What the eraser takes', na_eraser.mode,
                [['stroke', 'Stroke', 'Takes a whole mark at a touch'], ['part', 'Part', 'Rubs out only the part you pass over']]);
            html += '<div class="naImageViewer__MarkupRow" role="group" aria-label="Size">';
            def.sizes.forEach(function(size) {
                html += Na__ImageViewerMarkup__SizeButton(size.s, size.n, size.s === na_eraser.size, Math.min(20, size.s * 0.9 + 2), false);
            });
            html += '</div>';
            var has = Na__ImageViewerMarkup__HasMarks(Na__ImageViewerMarkup__Key());
            html += '<button type="button" class="naImageViewer__MarkupLink" data-act="clear"' + (has ? '' : ' disabled') + '>Clear all markup on this photo</button>';
            na_flyout.innerHTML = html;
            return;
        }

        if (na_tool === 'annotation') {
            na_flyout.innerHTML = Na__ImageViewerMarkup__NoteFlyout();
            Na__ImageViewerMarkup__DrawNoteSample(Na__ImageViewerMarkup__El('naImageViewer_markupSample'));
            return;
        }

        var pen  = na_tool === 'pen';
        var ink  = Na__ImageViewerMarkup__Ink();
        html += '<div class="naImageViewer__MarkupFlyTitle" title="Hold Shift for a straight line">' + def.label + '</div>';
        html += '<canvas class="naImageViewer__MarkupSample" id="naImageViewer_markupSample" aria-hidden="true"></canvas>';
        if (pen) {
            html += Na__ImageViewerMarkup__Segmented('type', 'Pen type', ink.type, NA_PEN_TYPES.map(function(type) { return [type.t, type.n, type.tip]; }));
        }
        html += Na__ImageViewerMarkup__SwatchRows(pen ? [['Ink', NA_INK_ROW], ['Soft', NA_SOFT_ROW]] : [['Highlighter', NA_HL_MAIN], ['Pastel highlighter', NA_HL_PASTEL]], ink.colour);
        html += Na__ImageViewerMarkup__WeightRow(pen ? NA_PEN_WEIGHTS : NA_HL_SIZES, ink.mm, !pen, pen ? 'Weight' : 'Size');
        na_flyout.innerHTML = html;
        Na__ImageViewerMarkup__DrawSample(Na__ImageViewerMarkup__El('naImageViewer_markupSample'));
    }

    // Rows of colour swatches: [[name, colours], ...].
    function Na__ImageViewerMarkup__SwatchRows(rows, current) {
        var html = '';
        rows.forEach(function(row) {
            html += '<div class="naImageViewer__MarkupRow naImageViewer__MarkupRow--swatches" role="group" aria-label="' + row[0] + ' colours">';
            row[1].forEach(function(colour) {
                var on = colour.c === current;
                html += '<button type="button" class="naImageViewer__MarkupSwatch' + (on ? ' naImageViewer__MarkupSwatch--on' : '') + '"'
                      + ' data-act="colour" data-value="' + colour.c + '" style="--swatch:' + colour.c + '"'
                      + ' title="' + colour.n + '" aria-label="' + colour.n + '" aria-pressed="' + (on ? 'true' : 'false') + '"></button>';
            });
            html += '</div>';
        });
        return html;
    }

    // The pen's weights (dots) or the highlighter's sizes (chisels).
    function Na__ImageViewerMarkup__WeightRow(sizes, current, chisel, label) {
        var html = '<div class="naImageViewer__MarkupRow" role="group" aria-label="' + label + '">';
        sizes.forEach(function(size) {
            var px  = size.mm * NA_PX_PER_MM;
            var dot = chisel ? Math.min(20, px * 0.3 + 5) : Math.round(px * 1.1 + 2.5);   // <-- The pen's weights drawn a little bolder, so five steps can be told apart
            html += Na__ImageViewerMarkup__SizeButton(size.mm, size.n + ' (' + size.mm + ' mm)', size.mm === current, dot, chisel);
        });
        return html + '</div>';
    }

    // The Annotation's options: IdeaSpace's leader panel (Ids__LeaderLine__Config__.json).
    function Na__ImageViewerMarkup__NoteFlyout() {
        var a = na_an, L = Na__ImageViewerMarkup__RowLabel, S = Na__ImageViewerMarkup__Segmented;
        var html = '<div class="naImageViewer__MarkupFlyTitle" title="Click the point, then where the note goes, or drag from one to the other. Double-click a note to change its words; drag a note, or its point, to move it.">Annotation</div>';
        html += '<canvas class="naImageViewer__MarkupSample" id="naImageViewer_markupSample" aria-hidden="true"></canvas>';
        html += S('antype', 'Leader type', a.type, NA_AN_TYPES.map(function(x) { return [x.t, x.n, x.tip]; }));
        html += Na__ImageViewerMarkup__SwatchRows([['Ink', NA_INK_ROW], ['Soft', NA_SOFT_ROW]], a.colour);
        html += L('Text') + '<div class="naImageViewer__MarkupRow" role="group" aria-label="Text size">';
        NA_AN_TEXT.forEach(function(size) {
            var on = size.mm === a.fs;
            html += '<button type="button" class="naImageViewer__MarkupSize' + (on ? ' naImageViewer__MarkupSize--on' : '') + '" data-act="fs" data-value="' + size.mm + '"'
                  + ' title="' + size.n + ' (' + size.mm + ' mm)" aria-label="' + size.n + '" aria-pressed="' + (on ? 'true' : 'false') + '">'
                  + '<span class="naImageViewer__MarkupAa" style="font-size:' + (8 + size.mm * 1.6) + 'px">Aa</span></button>';
        });
        html += '</div>';
        html += L('Line') + Na__ImageViewerMarkup__WeightRow(NA_PEN_WEIGHTS, a.mm, false, 'Line weight');
        html += S('line', 'Line style', a.line, NA_AN_LINES.map(function(x) { return [x.ls, x.n, x.n + ' line']; }));
        html += L('End') + S('end', 'End', a.end, NA_AN_ENDS.map(function(x) { return [x.e, x.n, x.n === 'None' ? 'No end: the line runs to the point' : x.n + ' at the point']; }), true);
        html += S('endsize', 'End size', String(a.endMm), NA_AN_END_MM.map(function(x) { return [String(x.mm), x.n, x.n + ' end (' + x.mm + ' mm)']; }), true);
        html += L('Text box') + S('box', 'Text box', a.box ? 'on' : 'off', [['off', 'None', 'The words straight on the photo'], ['on', 'Box', 'The words on a pale box']]);
        if (a.box) {
            html += S('boxop', 'Box opacity', String(a.boxOpacity), NA_AN_BOX_OPACITY.map(function(x) { return [String(x.v), x.n, 'The box ' + x.n + ' opaque']; }), true);
            html += S('boxext', 'Box size', String(a.boxExtend), NA_AN_BOX_EXTEND.map(function(x) { return [String(x.v), x.n, x.n === 'Fit' ? 'The box fits the words' : 'The box ' + x.n + ' mm round the words']; }), true);
        }
        return html;
    }

    function Na__ImageViewerMarkup__RowLabel(text) {
        return '<div class="naImageViewer__MarkupRowLabel">' + text + '</div>';
    }

    // A sample note with the chosen settings.
    function Na__ImageViewerMarkup__DrawNoteSample(canvas) {
        if (!canvas || !canvas.getContext) return;
        var cssW = 200, cssH = 44, dpr = window.devicePixelRatio || 1;
        canvas.width  = Math.round(cssW * dpr);
        canvas.height = Math.round(cssH * dpr);
        var ctx = canvas.getContext('2d');
        ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
        ctx.fillStyle = '#ffffff';
        ctx.fillRect(0, 0, cssW, cssH);
        var z = Math.min(2.2, 26 / (na_an.fs * (1 + NA_AN.descent)));          // <-- The words fit the sample at every size
        Na__ImageViewerMarkup__DrawNote(ctx, Na__ImageViewerMarkup__StyledNote({ x: 24, y: 33 }, { x: 80, y: 15 }, 'Note', z));
    }

    function Na__ImageViewerMarkup__Segmented(act, label, current, options, tight) {
        var html = '<div class="naImageViewer__MarkupSegmented' + (tight ? ' naImageViewer__MarkupSegmented--tight' : '') + '" role="group" aria-label="' + label + '">';
        options.forEach(function(option) {
            var on = current === option[0];
            html += '<button type="button" class="naImageViewer__MarkupSeg' + (on ? ' naImageViewer__MarkupSeg--on' : '') + '"'
                  + ' data-act="' + act + '" data-value="' + option[0] + '" title="' + option[2] + '" aria-pressed="' + (on ? 'true' : 'false') + '">' + option[1] + '</button>';
        });
        return html + '</div>';
    }

    function Na__ImageViewerMarkup__SizeButton(value, name, on, dot, chisel) {
        return '<button type="button" class="naImageViewer__MarkupSize' + (on ? ' naImageViewer__MarkupSize--on' : '') + '"'
             + ' data-act="size" data-value="' + value + '" title="' + name + '" aria-label="' + name + '" aria-pressed="' + (on ? 'true' : 'false') + '">'
             + '<span class="naImageViewer__MarkupDot' + (chisel ? ' naImageViewer__MarkupDot--chisel' : '') + '" style="width:' + dot + 'px;height:' + dot + 'px"></span></button>';
    }

    // IdeaSpace's sample line: two straight edges, two sharp corners, then a
    // curve, so the three pen types each show what they do, on IdeaSpace's own
    // type tile (27.4 by 11.1 mm, margin 2.6 mm, Sketchy seed 17:
    // Ids__InkPanel__TYPE_SHAPE and __TILE). The highlighter's is one level band.
    var NA_SAMPLE_SHAPE = [[0, 0.78], [0.16, 0.5], [0.32, 0.22], [0.43, 0.5], [0.54, 0.8], [0.66, 0.56], [0.8, 0.37], [1, 0.3]];
    var NA_SAMPLE_TILE  = { wMm: 74 / 2.7, hMm: 30 / 2.7, marginMm: 2.6, seed: 17 };

    // The chosen pen or highlighter, drawn with its own look.
    function Na__ImageViewerMarkup__DrawSample(canvas) {
        if (!canvas || !canvas.getContext) return;
        var cssW = 200, cssH = 44, dpr = window.devicePixelRatio || 1;
        canvas.width  = Math.round(cssW * dpr);
        canvas.height = Math.round(cssH * dpr);
        var ctx = canvas.getContext('2d');
        var pen = na_tool === 'pen', ink = Na__ImageViewerMarkup__Ink();
        var z   = pen ? NA_PX_PER_MM : Math.min(NA_PX_PER_MM, (cssH - 8) / ink.mm);
        var s   = { k: na_tool, c: ink.colour, w: ink.mm * z, m: ink.mm, p: [], seed: NA_SAMPLE_TILE.seed };
        if (pen && ink.type !== 'digital') s.t = ink.type;
        if (pen) {
            var tile = NA_SAMPLE_TILE, left = (cssW - tile.wMm * z) / 2, top = (cssH - tile.hMm * z) / 2;
            var across = tile.wMm - 2 * tile.marginMm, down = tile.hMm - 2 * tile.marginMm * 0.6;
            NA_SAMPLE_SHAPE.forEach(function(q) {
                s.p.push(left + (tile.marginMm + q[0] * across) * z, top + (tile.marginMm * 0.6 + q[1] * down) * z);
            });
        } else {
            s.p.push(s.w * 0.5 + 6, cssH / 2, cssW - s.w * 0.5 - 6, cssH / 2);
        }
        ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
        ctx.fillStyle = '#ffffff';
        ctx.fillRect(0, 0, cssW, cssH);
        if (pen) {
            Na__ImageViewerMarkup__DrawLook(ctx, Na__ImageViewerMarkup__Look(s));
            return;
        }
        var scratch = document.createElement('canvas');
        scratch.width = canvas.width; scratch.height = canvas.height;
        var sctx = scratch.getContext('2d');
        sctx.setTransform(dpr, 0, 0, dpr, 0, 0);
        Na__ImageViewerMarkup__DrawLook(sctx, Na__ImageViewerMarkup__Look(s));
        ctx.setTransform(1, 0, 0, 1, 0, 0);
        ctx.globalAlpha = NA_HL_ALPHA;
        ctx.globalCompositeOperation = NA_HL_BLEND;
        ctx.drawImage(scratch, 0, 0);
    }

    function Na__ImageViewerMarkup__OnFlyoutClick(e) {
        var btn = e.target && e.target.closest ? e.target.closest('[data-act]') : null;
        if (!btn || btn.disabled || na_registered[na_tool]) return;          // <-- A pill tool's options answer their own clicks
        var act = btn.getAttribute('data-act'), value = btn.getAttribute('data-value');
        if (act === 'colour' && na_tool !== 'eraser') {
            Na__ImageViewerMarkup__Ink().colour = value;
        } else if (act === 'size') {
            if (na_tool === 'eraser') na_eraser.size = Number(value);
            else                      Na__ImageViewerMarkup__Ink().mm = Number(value);
        } else if (act === 'type' && na_tool === 'pen') {
            na_pen.type = NA_PEN_TYPES.some(function(type) { return type.t === value; }) ? value : 'digital';
        } else if (act === 'mode') {
            na_eraser.mode = value === 'part' ? 'part' : 'stroke';
        } else if (act === 'clear') {
            Na__ImageViewerMarkup__ClearAll();
        } else if (na_tool === 'annotation') {
            Na__ImageViewerMarkup__SetNoteOption(act, value);
        }
        if (na_tool === 'annotation' && na_edit) {                            // <-- The words being typed take the change too
            na_edit.rec = Na__ImageViewerMarkup__Restyled(na_edit.rec);
            Na__ImageViewerMarkup__PlaceEditor();
        }
        Na__ImageViewerMarkup__RefreshBar();
        na_core.requestDraw();
    }

    function Na__ImageViewerMarkup__SetNoteOption(act, value) {
        function known(list, field) { return list.some(function(x) { return String(x[field]) === value; }); }
        if (act === 'antype')                                   na_an.type = value === 'technical' ? 'technical' : 'digital';
        else if (act === 'fs' && known(NA_AN_TEXT, 'mm'))       na_an.fs = Number(value);
        else if (act === 'line' && known(NA_AN_LINES, 'ls'))    na_an.line = value;
        else if (act === 'end' && known(NA_AN_ENDS, 'e'))       na_an.end = value;
        else if (act === 'endsize' && known(NA_AN_END_MM, 'mm')) na_an.endMm = Number(value);
        else if (act === 'box')                                 na_an.box = value === 'on';
        else if (act === 'boxop' && known(NA_AN_BOX_OPACITY, 'v')) na_an.boxOpacity = Number(value);
        else if (act === 'boxext' && known(NA_AN_BOX_EXTEND, 'v')) na_an.boxExtend = Number(value);
    }

    // A note in the annotation's settings, at its own scale and place.
    function Na__ImageViewerMarkup__Restyled(a) {
        return Na__ImageViewerMarkup__StyledNote({ x: a.p[0], y: a.p[1] }, { x: a.p[2], y: a.p[3] }, a.tx, Na__ImageViewerMarkup__NoteZ(a));
    }

    function Na__ImageViewerMarkup__ToggleFlyout() {
        if (na_registered[na_tool] && !na_registered[na_tool].flyout) return;   // <-- A pill tool with no options
        na_flyoutOpen = !na_flyoutOpen;
        Na__ImageViewerMarkup__RefreshBar();
    }

    function Na__ImageViewerMarkup__CloseFlyout() {
        if (!na_flyoutOpen) return;
        na_flyoutOpen = false;
        Na__ImageViewerMarkup__RefreshBar();
    }

    // A tool's button: the first press chooses it, the next one opens its options.
    function Na__ImageViewerMarkup__OnToolClick(tool) {
        if (tool === na_tool) Na__ImageViewerMarkup__ToggleFlyout();
        else                  Na__ImageViewerMarkup__SetTool(tool);
    }

    // Keep the toolbar's own state on the photo's thumbnail and the Markup button:
    // a dot on every photo that has marks.
    // An image has marks when the pill's own tools or any tool in the pill
    // (its hasMarks) put some on it: one dot for all of them (board Post 8).
    function Na__ImageViewerMarkup__AnyMarks(key) {
        if (!key) return false;
        if (Na__ImageViewerMarkup__HasMarks(key)) return true;
        var ids = Object.keys(na_registered);
        for (var i = 0; i < ids.length; i++) {
            if (Na__ImageViewerMarkup__CallRegistered(ids[i], 'hasMarks', key) === true) return true;
        }
        return false;
    }

    function Na__ImageViewerMarkup__SyncMarkers() {
        var thumbs = document.querySelectorAll('.naImageViewer__Thumb');
        var images = typeof na_core.getImages === 'function' ? na_core.getImages() : [];
        for (var i = 0; i < thumbs.length; i++) {
            thumbs[i].classList.toggle('naImageViewer__Thumb--marked', !!images[i] && Na__ImageViewerMarkup__AnyMarks(images[i]));
        }
        if (na_btnTool) na_btnTool.classList.toggle('naImageViewer__Btn--hasMarkup', Na__ImageViewerMarkup__AnyMarks(Na__ImageViewerMarkup__Key()));
    }

    // A quiet line under the toolbar: saved, not saved, nothing to mark yet.
    function Na__ImageViewerMarkup__Toast(text, isError) {
        if (!na_toast) return;
        na_toast.textContent = text;
        na_toast.classList.toggle('naImageViewer__MarkupToast--error', !!isError);
        na_toast.classList.add('naImageViewer__MarkupToast--visible');
        if (na_toastTimer) window.clearTimeout(na_toastTimer);
        na_toastTimer = window.setTimeout(Na__ImageViewerMarkup__HideToast, NA_TOAST_MS);
    }

    function Na__ImageViewerMarkup__HideToast() {
        if (na_toastTimer) { window.clearTimeout(na_toastTimer); na_toastTimer = null; }
        if (na_toast) na_toast.classList.remove('naImageViewer__MarkupToast--visible');
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Moving The Toolbar
    // -------------------------------------------------------------------------

    function Na__ImageViewerMarkup__PlaceBar(left, top) {
        var wrap = na_wrap.getBoundingClientRect();
        var pill = na_pill.getBoundingClientRect();
        var bar  = na_bar.getBoundingClientRect();
        left = Math.max(4, Math.min(wrap.width - bar.width - 4, left));
        top  = Math.max(4, Math.min(wrap.height - pill.height - 4, top));
        na_bar.style.left      = left + 'px';
        na_bar.style.top       = top + 'px';
        na_bar.style.transform = 'none';
        na_barMoved = true;
    }

    function Na__ImageViewerMarkup__OnGripDown(e) {
        if (e.button !== 0 || !na_bar || !na_wrap) return;
        e.preventDefault();
        e.stopPropagation();
        Na__ImageViewerMarkup__CloseFlyout();
        var bar = na_bar.getBoundingClientRect();
        na_barDrag = { dx: e.clientX - bar.left, dy: e.clientY - bar.top };
    }

    function Na__ImageViewerMarkup__OnBarDrag(e) {
        if (!na_barDrag) return;
        var wrap = na_wrap.getBoundingClientRect();
        Na__ImageViewerMarkup__PlaceBar(e.clientX - wrap.left - na_barDrag.dx, e.clientY - wrap.top - na_barDrag.dy);
    }

    // A moved toolbar stays inside the photo's pane when the window is resized.
    function Na__ImageViewerMarkup__ClampBar() {
        if (!na_barMoved || !na_bar || !na_wrap || !na_active) return;
        var wrap = na_wrap.getBoundingClientRect(), bar = na_bar.getBoundingClientRect();
        Na__ImageViewerMarkup__PlaceBar(bar.left - wrap.left, bar.top - wrap.top);
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Canvas Interaction
    // -------------------------------------------------------------------------

    // Capture phase on the canvas wrapper, ahead of the viewer's own pan: while
    // the tool is active every press on the photo is ours.
    function Na__ImageViewerMarkup__OnMouseDown(e) {
        if (!na_active || e.target !== na_canvas) return;
        if (na_registered[na_tool]) { Na__ImageViewerMarkup__CloseFlyout(); return; }   // <-- Every press is the pill tool's own
        e.stopPropagation();
        e.preventDefault();
        Na__ImageViewerMarkup__CloseFlyout();
        if (!Na__ImageViewerMarkup__Key()) {
            Na__ImageViewerMarkup__Toast('Choose a folder of photos first.');
            return;
        }
        if (e.button !== 0) {                              // right or middle: pan
            na_press = { lastX: e.clientX, lastY: e.clientY };
            Na__ImageViewerMarkup__UpdateCursor();
            return;
        }
        var img = Na__ImageViewerMarkup__ImagePoint(e, false);
        na_cursor = Na__ImageViewerMarkup__CanvasPoint(e);
        if (na_tool === 'annotation') {
            Na__ImageViewerMarkup__NoteDown(img, e);
            na_core.requestDraw();
            return;
        }
        if (!img.inside) return;                           // a mark starts on the photo itself
        if (na_tool === 'eraser') {
            na_erase = { last: { x: img.x, y: img.y }, pushed: false, changed: false, doomed: [] };
            Na__ImageViewerMarkup__EraseAt(img);
        } else {
            Na__ImageViewerMarkup__BeginStroke(img);
        }
        na_core.requestDraw();
    }

    function Na__ImageViewerMarkup__OnMouseMove(e) {
        if (na_barDrag) { Na__ImageViewerMarkup__OnBarDrag(e); return; }
        if (!na_active || !na_canvas) return;
        var over = e.target === na_canvas;

        if (na_press) {
            var ratio = na_core.getRatio();
            na_core.panBy((e.clientX - na_press.lastX) * ratio, (e.clientY - na_press.lastY) * ratio);
            na_press.lastX = e.clientX;
            na_press.lastY = e.clientY;
            return;
        }

        if (na_move || na_note) {
            var pt = Na__ImageViewerMarkup__ImagePoint(e, true);
            if (na_move) {
                if (!(e.buttons & 1)) { Na__ImageViewerMarkup__NoteUp(e); return; }
                Na__ImageViewerMarkup__MoveNote(pt);
            } else {
                if (na_note.phase === 'drag' && !(e.buttons & 1)) { Na__ImageViewerMarkup__NoteUp(e); return; }
                na_note.at = { x: pt.x, y: pt.y };                            // <-- The note follows the pointer, dragged or aimed
            }
            na_cursor = over ? Na__ImageViewerMarkup__CanvasPoint(e) : null;
            Na__ImageViewerMarkup__ScheduleDraw();
            return;
        }
        if (na_tool === 'annotation') {
            var hit   = over && !na_edit ? Na__ImageViewerMarkup__NoteAt(Na__ImageViewerMarkup__ImagePoint(e, false)) : null;
            var hover = !!hit && hit.what !== 'line';
            if (hover !== na_hoverNote) { na_hoverNote = hover; Na__ImageViewerMarkup__UpdateCursor(); }
        }

        if (na_live || na_erase) {
            if (!(e.buttons & 1)) {                        // the button came up outside the window
                Na__ImageViewerMarkup__FinishGesture(e);
                return;
            }
            var img = Na__ImageViewerMarkup__ImagePoint(e, true);
            if (na_live) {
                Na__ImageViewerMarkup__ExtendStroke(img, e.shiftKey);
            } else {
                Na__ImageViewerMarkup__EraseAlong(na_erase.last, img);
                na_erase.last = { x: img.x, y: img.y };
            }
        }
        na_cursor = over ? Na__ImageViewerMarkup__CanvasPoint(e) : null;
        Na__ImageViewerMarkup__ScheduleDraw();
    }

    function Na__ImageViewerMarkup__FinishGesture(e) {
        var img = Na__ImageViewerMarkup__ImagePoint(e, true);
        if (na_live)       Na__ImageViewerMarkup__FinishStroke(img, e.shiftKey);
        else if (na_erase) Na__ImageViewerMarkup__FinishErase();
    }

    function Na__ImageViewerMarkup__OnMouseUp(e) {
        if (na_barDrag) { na_barDrag = null; return; }
        if (!na_active) return;
        if (na_press) {
            na_press = null;
            Na__ImageViewerMarkup__UpdateCursor();
            return;
        }
        if (na_note || na_move) { Na__ImageViewerMarkup__NoteUp(e); return; }
        if (na_live || na_erase) Na__ImageViewerMarkup__FinishGesture(e);
    }

    function Na__ImageViewerMarkup__OnMouseLeave() {
        if (!na_active || na_live || na_erase) return;
        na_cursor = null;
        na_core.requestDraw();
    }

    // Capture phase, ahead of the viewer: P, H, A and E choose the tool, Esc
    // steps back (the mark in hand, the options, then the tool). Ctrl+Z and Ctrl+Y
    // are left to the Core's shared history. T is the Perspective tool's (Adam,
    // 11-Dec-2026: "Annotation should be A Key"); M is OnKeyM's.
    function Na__ImageViewerMarkup__OnKeyCapture(e) {
        if (!na_active) return;
        var tag = e.target && e.target.tagName;
        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
        if (e.ctrlKey || e.metaKey || e.altKey) return;
        var k = e.key ? e.key.toLowerCase() : '';
        var handled = true;
        var pillTool = Na__ImageViewerMarkup__RegisteredByKey(k);
        if      (pillTool)  Na__ImageViewerMarkup__SetTool(pillTool);
        else if (k === 'p') Na__ImageViewerMarkup__SetTool('pen');
        else if (k === 'h') Na__ImageViewerMarkup__SetTool('hl');
        else if (k === 'e') Na__ImageViewerMarkup__SetTool('eraser');
        else if (k === 'a') Na__ImageViewerMarkup__SetTool('annotation');
        else if (e.key === 'Escape') Na__ImageViewerMarkup__Escape();
        else handled = false;
        if (!handled) return;
        e.preventDefault();
        e.stopPropagation();
    }

    // M opens the markup on the pen from anywhere in the viewer (Adam,
    // 11-Dec-2026: "m should open markup mode and the pen"): open, it chooses the
    // pen; closed, the pill's claim lets go of any other tool, as its own release
    // does. Bubble phase, so a tool that took the key first wins: the Measure
    // tool's typed "1.25m" stops it there. Never while typing in a field, nor
    // with Ctrl, Alt or Meta held.
    function Na__ImageViewerMarkup__OnKeyM(e) {
        if (e.defaultPrevented || e.ctrlKey || e.metaKey || e.altKey) return;
        if (!e.key || e.key.toLowerCase() !== 'm') return;
        var t = e.target, tag = t && t.tagName;
        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || (t && t.isContentEditable)) return;
        if (na_edit) return;
        e.preventDefault();
        Na__ImageViewerMarkup__Open('pen');
    }

    function Na__ImageViewerMarkup__RegisteredByKey(k) {
        if (!k || k.length !== 1) return null;
        var ids = Object.keys(na_registered);
        for (var i = 0; i < ids.length; i++) if (na_registered[ids[i]].key === k) return ids[i];
        return null;
    }

    function Na__ImageViewerMarkup__Escape() {
        if (na_registered[na_tool] && !na_flyoutOpen && Na__ImageViewerMarkup__CallRegistered(na_tool, 'escape') === true) return;
        if (na_edit)          Na__ImageViewerMarkup__AbandonEdit();
        else if (na_note)     Na__ImageViewerMarkup__CancelNote();
        else if (na_move)     Na__ImageViewerMarkup__CancelMove();
        else if (na_erase)    Na__ImageViewerMarkup__CancelErase();
        else if (na_live)     Na__ImageViewerMarkup__CancelStroke();
        else if (na_flyoutOpen) Na__ImageViewerMarkup__CloseFlyout();
        else                  Na__ImageViewerMarkup__SetActive(false);
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Initialisation
    // -------------------------------------------------------------------------

    function Na__ImageViewerMarkup__Init() {
        na_canvas     = na_core.getCanvas();
        na_wrap       = na_canvas ? na_canvas.parentElement : null;
        na_btnTool    = Na__ImageViewerMarkup__El('naImageViewer_btnMarkup');
        na_bar        = Na__ImageViewerMarkup__El('naImageViewer_markupBar');
        na_pill       = Na__ImageViewerMarkup__El('naImageViewer_markupPill');
        na_grip       = Na__ImageViewerMarkup__El('naImageViewer_markupGrip');
        na_btnOptions = Na__ImageViewerMarkup__El('naImageViewer_markupOptions');
        na_btnDone    = Na__ImageViewerMarkup__El('naImageViewer_markupDone');
        na_flyout     = Na__ImageViewerMarkup__El('naImageViewer_markupFlyout');
        na_toast      = Na__ImageViewerMarkup__El('naImageViewer_markupToast');
        na_toolBtns   = {
            pen    : Na__ImageViewerMarkup__El('naImageViewer_markupPen'),
            hl     : Na__ImageViewerMarkup__El('naImageViewer_markupHl'),
            annotation : Na__ImageViewerMarkup__El('naImageViewer_markupAnnotation'),
            eraser : Na__ImageViewerMarkup__El('naImageViewer_markupEraser')
        };
        if (!na_canvas || !na_wrap) return;
        na_inited = true;
        Object.keys(na_registered).forEach(function(id) { Na__ImageViewerMarkup__WireRegistered(na_registered[id]); });

        na_core.registerOverlay(Na__ImageViewerMarkup__Render);
        na_core.registerHistory(NA_TOOL_NAME, {
            snapshot : Na__ImageViewerMarkup__Snapshot,
            restore  : Na__ImageViewerMarkup__Restore
        });
        na_core.onHistoryChanged(Na__ImageViewerMarkup__OnHistoryChanged);
        if (typeof na_core.onImageForgotten === 'function') na_core.onImageForgotten(Na__ImageViewerMarkup__OnForgotten);
        na_core.onImageChanged(function() {
            if (na_edit) Na__ImageViewerMarkup__CommitEdit();                   // <-- Words kept on the photo they were typed on
            na_note   = null;
            na_move   = null;
            na_live   = null;
            na_erase  = null;
            na_press  = null;
            na_cursor = null;
            var key  = Na__ImageViewerMarkup__Key();
            var size = na_core.getImageSize();
            if (key && size && size.w) na_sizeByKey[key] = { w: size.w, h: size.h };
            Na__ImageViewerMarkup__Materialise(key);
            Na__ImageViewerMarkup__SyncMarkers();
            Na__ImageViewerMarkup__RefreshBar();
            Na__ImageViewerMarkup__UpdateCursor();
            na_core.requestDraw();
        });

        na_wrap.addEventListener('mousedown', Na__ImageViewerMarkup__OnMouseDown, true);
        na_wrap.addEventListener('dblclick', Na__ImageViewerMarkup__OnDoubleClick, true);
        window.addEventListener('mousemove', Na__ImageViewerMarkup__OnMouseMove);
        window.addEventListener('mouseup', Na__ImageViewerMarkup__OnMouseUp);
        window.addEventListener('keydown', Na__ImageViewerMarkup__OnKeyCapture, true);
        window.addEventListener('keydown', Na__ImageViewerMarkup__OnKeyM);
        window.addEventListener('resize', Na__ImageViewerMarkup__ClampBar);
        na_canvas.addEventListener('mouseleave', Na__ImageViewerMarkup__OnMouseLeave);
        na_canvas.addEventListener('contextmenu', function(e) { if (na_active) e.preventDefault(); });
        document.addEventListener('mousedown', function(e) {
            if (na_flyoutOpen && na_bar && !na_bar.contains(e.target)) Na__ImageViewerMarkup__CloseFlyout();
        }, true);

        if (na_btnTool)    na_btnTool.addEventListener('click', function() { Na__ImageViewerMarkup__SetActive(!na_active); });
        if (na_btnDone)    na_btnDone.addEventListener('click', function() { Na__ImageViewerMarkup__SetActive(false); });
        if (na_btnOptions) na_btnOptions.addEventListener('click', Na__ImageViewerMarkup__ToggleFlyout);
        if (na_grip)       na_grip.addEventListener('mousedown', Na__ImageViewerMarkup__OnGripDown);
        if (na_flyout)     na_flyout.addEventListener('click', Na__ImageViewerMarkup__OnFlyoutClick);
        if (na_flyout)     na_flyout.addEventListener('mousedown', function(e) { if (na_edit) e.preventDefault(); });   // <-- The words keep the caret while an option changes them
        Object.keys(na_toolBtns).forEach(function(tool) {
            if (na_toolBtns[tool]) na_toolBtns[tool].addEventListener('click', function() { Na__ImageViewerMarkup__OnToolClick(tool); });
        });
        // Clicking a toolbar button must not take the keys away from the photo.
        if (na_bar) na_bar.addEventListener('mousedown', function(e) { if (e.target.closest && e.target.closest('button')) e.preventDefault(); });

        Na__ImageViewerMarkup__RefreshBar();
    }

    window.Na__ImageViewer__OnMarkupLoaded = Na__ImageViewerMarkup__OnLoaded;
    window.Na__ImageViewer__MarkupOnSaved  = Na__ImageViewerMarkup__OnSaved;

    // The markup API: the state for the browser tests (inspect, serialise), and
    // the pill for other feature files (registerTool, open, close: contract 4.2).
    window.Na__ImageViewer__Markup = {
        registerTool : Na__ImageViewerMarkup__RegisterTool,
        open         : Na__ImageViewerMarkup__Open,
        close        : Na__ImageViewerMarkup__Close,
        refresh      : function() { Na__ImageViewerMarkup__RefreshBar(); },
        syncMarkers  : function() { Na__ImageViewerMarkup__SyncMarkers(); },
        inspect: function() {
            var key = Na__ImageViewerMarkup__Key();
            return {
                active   : na_active,
                tool     : na_tool,
                registeredTool : na_registered[na_tool] ? na_tool : null,
                registered     : Object.keys(na_registered),
                keys           : Object.keys(na_registered).reduce(function(o, id) { o[id] = na_registered[id].key; return o; }, {}),
                flyout   : na_flyoutOpen,
                pen      : { colour: na_pen.colour, mm: na_pen.mm, type: na_pen.type, size: na_pen.mm * NA_PX_PER_MM },
                hl       : { colour: na_hl.colour, mm: na_hl.mm, size: na_hl.mm * NA_PX_PER_MM },
                annotation : {
                    colour: na_an.colour, mm: na_an.mm, fs: na_an.fs, type: na_an.type, end: na_an.end, endMm: na_an.endMm,
                    line: na_an.line, box: na_an.box, boxOpacity: na_an.boxOpacity, boxExtend: na_an.boxExtend
                },
                notes    : (na_marksByKey[key] || []).filter(function(s) { return s.k === 'an'; }).map(function(a) {
                    var L = Na__ImageViewerMarkup__NoteLayout(a);
                    return {
                        tx: a.tx, c: a.c, w: a.w, m: a.m, fs: a.fs, e: a.e, es: a.es, ls: a.ls, t: a.t || null,
                        bx: a.bx || null, bo: a.bo || null, be: a.be || null, p: a.p.slice(), side: L.side, z: L.z,
                        head: { x: L.box.x + L.box.w / 2, y: L.box.y + L.box.h / 2 }, box: { x: L.box.x, y: L.box.y, w: L.box.w, h: L.box.h },
                        path: L.path.length / 2, font: L.font
                    };
                }),
                placing  : na_note ? na_note.phase : null,
                editing  : na_edit ? { index: na_edit.index, text: na_editor ? na_editor.value : '', focused: document.activeElement === na_editor } : null,
                moving   : na_move ? na_move.what : null,
                fading   : na_erase && na_erase.doomed ? na_erase.doomed.length : 0,
                eraser   : { mode: na_eraser.mode, size: na_eraser.size },
                live     : !!na_live,
                strokes  : (na_marksByKey[key] || []).map(function(s) { return { k: s.k, c: s.c, w: s.w, m: s.m || null, t: s.t || null, n: s.p.length / 2, p: s.p.slice() }; }),
                looks    : (na_marksByKey[key] || []).map(function(s) {
                    if (s.k === 'an') return { z: Na__ImageViewerMarkup__NoteZ(s), parts: [] };
                    var look = Na__ImageViewerMarkup__Look(s);
                    return { z: look.z, parts: look.parts.map(function(part) { return part.stroke ? 'stroke:' + part.cap : 'fill:' + (part.alpha === undefined ? 1 : part.alpha); }) };
                }),
                stored   : Object.keys(na_storedByKey),
                mismatch : na_mismatchByKey[key] || null,
                marked   : Na__ImageViewerMarkup__HasMarks(key),
                lastSave : na_lastSave,
                toast    : na_toast && na_toast.classList.contains('naImageViewer__MarkupToast--visible') ? na_toast.textContent : '',
                bar      : na_bar ? { open: na_bar.classList.contains('naImageViewer__MarkupBar--open'), moved: na_barMoved } : null
            };
        },
        serialise: function(key) {
            return Na__ImageViewerMarkup__Serialise(key || Na__ImageViewerMarkup__Key());
        }
    };

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', Na__ImageViewerMarkup__Init);
    } else {
        Na__ImageViewerMarkup__Init();
    }

    // endregion ---------------------------------------------------------------

    // =============================================================================
    // END OF FILE
    // =============================================================================

})();
