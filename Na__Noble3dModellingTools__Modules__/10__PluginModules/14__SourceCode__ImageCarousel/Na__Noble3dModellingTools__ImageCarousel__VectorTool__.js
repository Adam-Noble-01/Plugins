// =============================================================================
// NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - VECTOR TOOL (POLYGONS)
//
// FILE       : Na__Noble3dModellingTools__ImageCarousel__VectorTool__.js
// PURPOSE    : Draw filled, see-through polygons over a photo or a viewport
//              capture, to highlight an area quickly. Adam, 11-Dec-2026: "so i
//              can quickly draw filled transparent polygons again for highting
//              things quickly so make the presets 25% opaciity fill primary
//              color polygon + fills for speed, no snapping sysems required".
// CREATED    : 11-Dec-2026
//
// DESIGN     : Self-contained feature file, like the Markup and Count tools. It
//              talks to the viewer through window.Na__ImageViewer__Core (overlay,
//              shared undo history, active-tool hand-off), to the Markup pill
//              through window.Na__ImageViewer__Markup.registerTool (its button
//              sits in the pill's slot, its presets in the pill's flyout), and
//              to Ruby through the SketchUp bridge:
//                vector_save(json)  -> Ruby checks and holds an image's polygons,
//                                      then writes them to the model dictionary
//                vector_load(json)  -> asks for the model's polygons of a list
//                                      of images
//                Na__ImageViewer__OnVectorLoaded(map) <- the model's polygons
//                Na__ImageViewer__VectorOnSaved(result) <- the write has landed
//              A polygon is { k:'pg', c:'#rrggbb', a:fill opacity, w:edge width
//              in image px, p:[x,y,...] }. In memory the corners are in the
//              viewer's image space (origin at the image's centre); in the model
//              they are in image pixels from the top-left, beside the image's
//              size, so a copy of the image at another size (same shape) takes
//              them scaled. Polygons are never edited in place: a recolour or a
//              delete swaps the list, so the shared history keeps plain copies.
//              A viewport capture is an image like any other (contract 4.1):
//              nothing here knows the difference.
//
// IDEASPACE  : The drawing follows TrueVision's Shape Tool as IdeaSpace uses it
//              (51__System__LayoutEditor ... Na__LayoutEditor__ShapeTool__.js):
//              a click per corner with a rubber band to the cursor; the polygon
//              closes when the point about to be placed lands within 10 screen
//              px of the first corner (CloseRadiusPx), or on Enter or a
//              double-click; Backspace takes the last corner off; Esc abandons;
//              the whole polygon is one undo step; edges always show. No
//              snapping (Adam's words above). Fill opacity steps are IdeaSpace's
//              transparency steps read as opacity (ItemStyleMenus config).
//
// INTERACTION: G (in the Markup pill) or the polygon button picks the tool.
//              Click the corners; close as above. With nothing being drawn a
//              click inside a polygon selects it: Delete or Backspace deletes
//              it, a swatch or an opacity recolours it, Esc lets it go. A click
//              outside every polygon, or inside the one already selected,
//              starts a new polygon. Right-drag pans and the wheel zooms
//              without leaving the tool. Ctrl+Z and Ctrl+Y step through the
//              shared history; while a polygon is being drawn Ctrl+Z takes its
//              last corner off.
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

    var NA_TOOL_NAME     = 'vector';
    var NA_TOOL_ID       = 'polygon';     // its id in the Markup pill
    var NA_KIND          = 'pg';
    var NA_CLOSE_PX      = 10;            // TrueVision's CloseRadiusPx: a click this near the first corner closes
    var NA_EDGE_PX       = 2;             // the edge's width on screen when the polygon is drawn
    var NA_HIT_EDGE_PX   = 6;             // a click this near an edge selects its polygon
    var NA_DUP_PX        = 3;             // a double-click's second corner lands on its first: one corner
    var NA_HANDLE_PX     = 4;             // half the size of a selected polygon's corner marks
    var NA_MIN_CORNERS   = 3;
    var NA_MAX_CORNERS   = 2000;
    var NA_MAX_POLYGONS  = 2000;          // per image
    var NA_ASPECT_TOL    = 0.01;          // how far an image's shape may differ from the one drawn on
    var NA_PRECISION     = 100;           // corners are kept to 0.01 of an image pixel
    var NA_TOAST_MS      = 2400;

    // The presets: IdeaSpace's own colours (C's notes, section 2.4; board post 3).
    var NA_PRESETS = [
        { c: '#e15c3e', n: 'Red-orange' },    // the pen's and the Board's red-orange (IdeaSpace's and B's name) (Ids__Freehand__Config__.json)
        { c: '#ffee00', n: 'Yellow' },    // the highlighter's yellow survey band
        { c: '#2f6fd0', n: 'Blue'   },    // the pen's and the Board's blue
        { c: '#2f9e44', n: 'Green'  }     // the pen's and the Board's green
    ];
    var NA_OPACITIES    = [ 0.10, 0.25, 0.50, 0.75 ];   // IdeaSpace's transparency steps 90/75/50/25 %, as opacity
    var NA_DEFAULT_FILL = 0.25;                         // Adam: "25% opaciity fill"

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | State
    // -------------------------------------------------------------------------

    var na_canvas = null, na_wrap = null, na_button = null, na_toast = null;
    var na_active      = false;
    var na_registered  = false;  // the Markup pill knows this tool (registerTool)
    var na_colour      = NA_PRESETS[0].c;   // remembered for this session only (C's notes, M2)
    var na_opacity     = NA_DEFAULT_FILL;
    var na_draft       = null;   // { p:[x,y,...], c, a, w } while a polygon is being drawn
    var na_cursor      = null;   // the pointer on the image (image space), for the rubber band
    var na_press       = null;   // a right- or middle-drag pan
    var na_selected    = -1;     // the selected polygon's index on this image, -1 for none
    var na_drawQueued  = false;
    var na_toastTimer  = null;

    var na_polysByKey    = {};   // key -> [polygon]
    var na_sizeByKey     = {};   // key -> { w, h } the image size the polygons are in
    var na_storedByKey   = {};   // key -> the model's entry, until the image's size is known
    var na_mismatchByKey = {};   // key -> { w, h } of an image of another shape
    var na_sentByKey     = {};   // key -> the JSON last handed to Ruby
    var na_askedPaths    = {};   // path -> true once the model was asked for its polygons
    var na_lastSave      = null;

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Small Helpers
    // -------------------------------------------------------------------------

    function Na__ImageViewerVector__Key() {
        return na_core.getImageKey();
    }

    function Na__ImageViewerVector__List(key) {
        if (!na_polysByKey[key]) na_polysByKey[key] = [];
        return na_polysByKey[key];
    }

    function Na__ImageViewerVector__Round(v) {
        return Math.round(v * NA_PRECISION) / NA_PRECISION;
    }

    function Na__ImageViewerVector__CanvasPoint(e) {
        var rect  = na_canvas.getBoundingClientRect();
        var ratio = na_core.getRatio();
        return { x: (e.clientX - rect.left) * ratio, y: (e.clientY - rect.top) * ratio };
    }

    // The pointer on the image, in image space; inside says whether it is over
    // the image itself; clamp holds a point outside to the image's edge.
    function Na__ImageViewerVector__ImagePoint(e, clamp) {
        var p    = Na__ImageViewerVector__CanvasPoint(e);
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

    // Screen px to image px at the current zoom.
    function Na__ImageViewerVector__ToImagePx(screenPx) {
        return screenPx * na_core.getRatio() / na_core.getZoom();
    }

    function Na__ImageViewerVector__ScheduleDraw() {
        if (na_drawQueued) return;
        na_drawQueued = true;
        window.requestAnimationFrame(function() {
            na_drawQueued = false;
            na_core.requestDraw();
        });
    }

    function Na__ImageViewerVector__Toast(text, isError) {
        if (!na_toast) return;
        na_toast.textContent = text;
        na_toast.classList.toggle('naImageViewer__MarkupToast--error', !!isError);
        na_toast.classList.add('naImageViewer__MarkupToast--visible');
        if (na_toastTimer) clearTimeout(na_toastTimer);
        na_toastTimer = setTimeout(function() {
            na_toastTimer = null;
            na_toast.classList.remove('naImageViewer__MarkupToast--visible');
        }, NA_TOAST_MS);
    }

    // Does an image have polygons, shown or still in the model? (Board post 8:
    // polygons count as marks for the thumbnail dot and the Markup button.)
    function Na__ImageViewerVector__HasMarks(key) {
        if (!key) return false;
        if (na_polysByKey[key]) return na_polysByKey[key].length > 0;
        var stored = na_storedByKey[key];
        return !!(stored && Array.isArray(stored.polygons) && stored.polygons.length);
    }

    // Ask the Markup pill to redraw the marked dots (guarded until it has syncMarkers).
    function Na__ImageViewerVector__SyncMarkers() {
        var markup = window.Na__ImageViewer__Markup;
        if (!markup || typeof markup.syncMarkers !== 'function') return;
        try { markup.syncMarkers(); }
        catch (e) { /* the dots must never break the tool */ }
    }

    function Na__ImageViewerVector__Esc(text) {
        return String(text).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Per-Image State And History
    // -------------------------------------------------------------------------
    // The undo history lives in the viewer Core and is shared with the other
    // tools. A snapshot is a copy of the polygon list: polygons are never edited
    // in place, so the polygons themselves can be shared between snapshots.

    function Na__ImageViewerVector__Snapshot(key) {
        return (na_polysByKey[key] || []).slice();
    }

    function Na__ImageViewerVector__Restore(key, snap) {
        if (snap) na_polysByKey[key] = snap.slice();
        else      delete na_polysByKey[key];
    }

    function Na__ImageViewerVector__OnHistoryChanged(reason) {
        if (reason !== 'undo' && reason !== 'redo') return;
        na_draft    = null;
        na_selected = -1;
        Na__ImageViewerVector__Changed(Na__ImageViewerVector__Key());
    }

    // A capture was deleted (contract 4.5): its polygons go from memory too.
    function Na__ImageViewerVector__Forget(key) {
        if (!key) return;
        delete na_polysByKey[key];
        delete na_sizeByKey[key];
        delete na_storedByKey[key];
        delete na_mismatchByKey[key];
        delete na_sentByKey[key];
        delete na_askedPaths[key];
        if (key === Na__ImageViewerVector__Key()) { na_draft = null; na_selected = -1; }
        Na__ImageViewerVector__SyncMarkers();
        na_core.requestDraw();
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Saving To The Model And Reading It Back
    // -------------------------------------------------------------------------

    // One image's polygons as they are kept in the model: image pixels, origin
    // at the top-left, to 0.01 px, beside the image's size.
    function Na__ImageViewerVector__Serialise(key) {
        var size = na_sizeByKey[key];
        if (!key || !size) return null;
        var halfW = size.w / 2, halfH = size.h / 2;
        return {
            path     : key,
            w        : size.w,
            h        : size.h,
            polygons : (na_polysByKey[key] || []).map(function(g) {
                var p = new Array(g.p.length);
                for (var i = 0; i < g.p.length; i += 2) {
                    p[i]     = Na__ImageViewerVector__Round(g.p[i] + halfW);
                    p[i + 1] = Na__ImageViewerVector__Round(g.p[i + 1] + halfH);
                }
                return { k: NA_KIND, c: g.c, a: g.a, w: Math.max(0.01, Na__ImageViewerVector__Round(g.w)), p: p };
            })
        };
    }

    // Hand an image's polygons to Ruby, unless the model already has exactly these.
    function Na__ImageViewerVector__Send(key) {
        var entry = Na__ImageViewerVector__Serialise(key);
        if (!entry) return;
        var text = JSON.stringify(entry);
        if (na_sentByKey[key] === text) return;
        na_sentByKey[key] = text;
        if (window.sketchup && typeof window.sketchup.vector_save === 'function') {
            window.sketchup.vector_save(text);
        }
    }

    function Na__ImageViewerVector__Changed(key) {
        if (key) Na__ImageViewerVector__Send(key);
        Na__ImageViewerVector__SyncMarkers();
        Na__ImageViewerVector__RefreshButton();
        na_core.requestDraw();
    }

    // Ask the model for the polygons of the images it has not been asked about.
    function Na__ImageViewerVector__AskModel() {
        if (!(window.sketchup && typeof window.sketchup.vector_load === 'function')) return;
        var images = typeof na_core.getImages === 'function' ? na_core.getImages() : [];
        var fresh  = images.filter(function(path) { return path && !na_askedPaths[path]; });
        if (!fresh.length) return;
        fresh.forEach(function(path) { na_askedPaths[path] = true; });
        window.sketchup.vector_load(JSON.stringify(fresh));
    }

    // Turn the model's entry for an image into polygons, now the image's own size
    // is known: the same size as they are, another size of the same shape scaled,
    // any other shape left alone in the model.
    function Na__ImageViewerVector__Materialise(key) {
        var entry = na_storedByKey[key];
        var size  = na_core.getImageSize();
        if (!key || !entry || na_polysByKey[key] || !size || !size.w || !size.h) return;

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
        var polys = [];
        (entry.polygons || []).forEach(function(raw) {
            if (!raw || raw.k !== NA_KIND || !Array.isArray(raw.p) || raw.p.length < NA_MIN_CORNERS * 2 || raw.p.length % 2) return;
            var p = new Array(raw.p.length);
            for (var i = 0; i < raw.p.length; i++) {
                var v = Number(raw.p[i]);
                if (!isFinite(v)) return;
                p[i] = v * scale - (i % 2 ? halfH : halfW);
            }
            var a = Number(raw.a);
            polys.push({
                k : NA_KIND,
                c : /^#[0-9a-f]{6}$/i.test(String(raw.c)) ? String(raw.c).toLowerCase() : NA_PRESETS[0].c,
                a : isFinite(a) && a > 0 && a <= 1 ? a : NA_DEFAULT_FILL,
                w : Math.max(0.01, Number(raw.w) * scale) || 1,
                p : p
            });
        });
        na_polysByKey[key] = polys;
        na_sentByKey[key]  = JSON.stringify(Na__ImageViewerVector__Serialise(key));
    }

    // Ruby's answer to vector_load: { path => { w, h, polygons } }.
    function Na__ImageViewerVector__OnLoaded(map) {
        if (!map || typeof map !== 'object') return;
        Object.keys(map).forEach(function(path) {
            var entry = map[path];
            if (!entry || !Array.isArray(entry.polygons)) return;
            if (na_polysByKey[path]) return;            // this session's polygons are newer than the model's
            na_storedByKey[path] = entry;
            delete na_mismatchByKey[path];
        });
        Na__ImageViewerVector__Materialise(Na__ImageViewerVector__Key());
        Na__ImageViewerVector__SyncMarkers();
        Na__ImageViewerVector__RefreshButton();
        na_core.requestDraw();
    }

    // Ruby's answer to a write.
    function Na__ImageViewerVector__OnSaved(result) {
        na_lastSave = result || null;
        if (!result || result.ok) return;
        if (result.path) delete na_sentByKey[result.path];
        Na__ImageViewerVector__Toast('Polygons not saved: ' + (result.error || 'unknown error'), true);
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Geometry
    // -------------------------------------------------------------------------

    // Even-odd: is (x, y) inside the polygon p = [x, y, ...]?
    function Na__ImageViewerVector__Inside(p, x, y) {
        var inside = false, n = p.length;
        for (var i = 0, j = n - 2; i < n; j = i, i += 2) {
            var xi = p[i], yi = p[i + 1], xj = p[j], yj = p[j + 1];
            if ((yi > y) !== (yj > y) && x < (xj - xi) * (y - yi) / (yj - yi) + xi) inside = !inside;
        }
        return inside;
    }

    function Na__ImageViewerVector__DistSqToSeg(px, py, ax, ay, bx, by) {
        var dx = bx - ax, dy = by - ay;
        var len = dx * dx + dy * dy;
        var t = len ? Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / len)) : 0;
        var x = ax + t * dx - px, y = ay + t * dy - py;
        return x * x + y * y;
    }

    function Na__ImageViewerVector__NearEdge(p, x, y, r) {
        var n = p.length, rr = r * r;
        for (var i = 0, j = n - 2; i < n; j = i, i += 2) {
            if (Na__ImageViewerVector__DistSqToSeg(x, y, p[j], p[j + 1], p[i], p[i + 1]) <= rr) return true;
        }
        return false;
    }

    // The topmost polygon at an image point, or -1.
    function Na__ImageViewerVector__HitTest(key, x, y) {
        var list = na_polysByKey[key] || [];
        var r = Na__ImageViewerVector__ToImagePx(NA_HIT_EDGE_PX);
        for (var i = list.length - 1; i >= 0; i--) {
            if (Na__ImageViewerVector__Inside(list[i].p, x, y) || Na__ImageViewerVector__NearEdge(list[i].p, x, y, r)) return i;
        }
        return -1;
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Overlay Rendering
    // -------------------------------------------------------------------------

    function Na__ImageViewerVector__ViewMatrix() {
        var o  = na_core.imgToScreen({ x: 0, y: 0 });
        var ex = na_core.imgToScreen({ x: 1, y: 0 });
        var ey = na_core.imgToScreen({ x: 0, y: 1 });
        return { a: ex.x - o.x, b: ex.y - o.y, c: ey.x - o.x, d: ey.y - o.y, e: o.x, f: o.y };
    }

    // One polygon in image space: the fill at its opacity, then a solid edge in
    // the same colour, so a polygon always shows (TrueVision's rule).
    function Na__ImageViewerVector__DrawPolygon(ctx, g, open) {
        var p = g.p, n = p.length;
        if (n < 4) return;
        ctx.beginPath();
        ctx.moveTo(p[0], p[1]);
        for (var i = 2; i < n; i += 2) ctx.lineTo(p[i], p[i + 1]);
        if (!open) ctx.closePath();
        if (n >= 6) {
            ctx.globalAlpha = g.a;
            ctx.fillStyle   = g.c;
            ctx.fill();
        }
        ctx.globalAlpha = 1;
        ctx.lineWidth   = g.w;
        ctx.strokeStyle = g.c;
        ctx.stroke();
    }

    function Na__ImageViewerVector__Render(ctx) {
        if (!ctx) return;
        var key = Na__ImageViewerVector__Key();
        if (!key) return;
        var list = na_polysByKey[key] || [];
        var exporting = typeof na_core.isExporting === 'function' && na_core.isExporting();
        if (!list.length && !(na_draft && !exporting)) return;

        var m = Na__ImageViewerVector__ViewMatrix();
        ctx.save();
        ctx.transform(m.a, m.b, m.c, m.d, m.e, m.f);
        ctx.lineCap  = 'round';
        ctx.lineJoin = 'round';
        for (var i = 0; i < list.length; i++) Na__ImageViewerVector__DrawPolygon(ctx, list[i], false);

        if (!exporting) {
            if (na_draft) {
                var band = { c: na_draft.c, a: na_draft.a, w: na_draft.w, p: na_draft.p.slice() };
                if (na_cursor) band.p.push(na_cursor.x, na_cursor.y);
                Na__ImageViewerVector__DrawPolygon(ctx, band, band.p.length < 6);
                Na__ImageViewerVector__DrawCorners(ctx, na_draft.p, na_draft.c, true);
            }
            if (na_selected >= 0 && list[na_selected]) Na__ImageViewerVector__DrawSelection(ctx, list[na_selected]);
        }
        ctx.restore();
    }

    // The corners of a polygon as small squares; the first one ringed while it
    // can close the polygon.
    function Na__ImageViewerVector__DrawCorners(ctx, p, colour, ringFirst) {
        var h = Na__ImageViewerVector__ToImagePx(NA_HANDLE_PX);
        ctx.lineWidth = Na__ImageViewerVector__ToImagePx(1);
        for (var i = 0; i < p.length; i += 2) {
            ctx.fillStyle   = '#ffffff';
            ctx.strokeStyle = colour;
            ctx.fillRect(p[i] - h, p[i + 1] - h, h * 2, h * 2);
            ctx.strokeRect(p[i] - h, p[i + 1] - h, h * 2, h * 2);
        }
        if (ringFirst && p.length >= NA_MIN_CORNERS * 2) {
            ctx.beginPath();
            ctx.arc(p[0], p[1], Na__ImageViewerVector__ToImagePx(NA_CLOSE_PX), 0, Math.PI * 2);
            ctx.strokeStyle = colour;
            ctx.stroke();
        }
    }

    function Na__ImageViewerVector__DrawSelection(ctx, g) {
        ctx.save();
        ctx.beginPath();
        ctx.moveTo(g.p[0], g.p[1]);
        for (var i = 2; i < g.p.length; i += 2) ctx.lineTo(g.p[i], g.p[i + 1]);
        ctx.closePath();
        var dash = Na__ImageViewerVector__ToImagePx(5);
        ctx.setLineDash([dash, dash]);
        ctx.lineWidth   = Na__ImageViewerVector__ToImagePx(1.5);
        ctx.strokeStyle = '#172b3a';
        ctx.stroke();
        ctx.setLineDash([]);
        Na__ImageViewerVector__DrawCorners(ctx, g.p, '#172b3a', false);
        ctx.restore();
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Drawing And Editing
    // -------------------------------------------------------------------------

    function Na__ImageViewerVector__Begin(img) {
        var key  = Na__ImageViewerVector__Key();
        var size = na_core.getImageSize();
        na_sizeByKey[key] = { w: size.w, h: size.h };
        na_selected = -1;
        na_draft = { c: na_colour, a: na_opacity, w: Na__ImageViewerVector__ToImagePx(NA_EDGE_PX), p: [img.x, img.y] };
    }

    // Would this point land on the first corner? (TrueVision's test: the point
    // about to be placed, with 3 corners or more.)
    function Na__ImageViewerVector__NearFirst(img) {
        if (!na_draft || na_draft.p.length < NA_MIN_CORNERS * 2) return false;
        var r = Na__ImageViewerVector__ToImagePx(NA_CLOSE_PX);
        return Math.hypot(img.x - na_draft.p[0], img.y - na_draft.p[1]) <= r;
    }

    function Na__ImageViewerVector__AddCorner(img) {
        if (!na_draft) return;
        if (Na__ImageViewerVector__NearFirst(img)) { Na__ImageViewerVector__Finish(); return; }
        if (na_draft.p.length / 2 >= NA_MAX_CORNERS) { Na__ImageViewerVector__Finish(); return; }
        na_draft.p.push(img.x, img.y);
    }

    // Drop corners that sit on the one before (a double-click lands twice).
    function Na__ImageViewerVector__DropRepeats(p) {
        var r = Na__ImageViewerVector__ToImagePx(NA_DUP_PX), out = [p[0], p[1]];
        for (var i = 2; i < p.length; i += 2) {
            var n = out.length;
            if (Math.hypot(p[i] - out[n - 2], p[i + 1] - out[n - 1]) > r) out.push(p[i], p[i + 1]);
        }
        return out;
    }

    // Close the polygon being drawn: one undo step. Fewer than 3 corners is not a
    // polygon, and is let go.
    function Na__ImageViewerVector__Finish() {
        var d = na_draft;
        na_draft = null;
        if (!d) return;
        var key = Na__ImageViewerVector__Key();
        var p = Na__ImageViewerVector__DropRepeats(d.p);
        if (p.length < NA_MIN_CORNERS * 2) {
            Na__ImageViewerVector__Toast('A polygon needs three corners or more.');
            na_core.requestDraw();
            return;
        }
        var list = Na__ImageViewerVector__List(key);
        if (list.length >= NA_MAX_POLYGONS) {
            Na__ImageViewerVector__Toast('This image already has all the polygons it can hold.', true);
            na_core.requestDraw();
            return;
        }
        na_core.pushHistory();
        na_polysByKey[key] = list.concat([{ k: NA_KIND, c: d.c, a: d.a, w: d.w, p: p }]);
        na_selected = -1;
        Na__ImageViewerVector__Changed(key);
    }

    function Na__ImageViewerVector__Cancel() {
        na_draft = null;
        na_core.requestDraw();
    }

    // Backspace or Ctrl+Z while drawing: the last corner comes off; the first one
    // takes the polygon with it.
    function Na__ImageViewerVector__UndoCorner() {
        if (!na_draft) return;
        na_draft.p.length -= 2;
        if (!na_draft.p.length) na_draft = null;
        na_core.requestDraw();
    }

    function Na__ImageViewerVector__DeleteSelected() {
        var key  = Na__ImageViewerVector__Key();
        var list = na_polysByKey[key] || [];
        if (na_selected < 0 || !list[na_selected]) return false;
        na_core.pushHistory();
        na_polysByKey[key] = list.slice(0, na_selected).concat(list.slice(na_selected + 1));
        na_selected = -1;
        Na__ImageViewerVector__Changed(key);
        return true;
    }

    // A swatch or an opacity on a selected polygon swaps it for a recoloured copy.
    function Na__ImageViewerVector__RestyleSelected(colour, opacity) {
        var key  = Na__ImageViewerVector__Key();
        var list = na_polysByKey[key] || [];
        var g    = na_selected >= 0 ? list[na_selected] : null;
        if (!g) return false;
        var c = colour || g.c, a = opacity || g.a;
        if (c === g.c && a === g.a) return true;
        na_core.pushHistory();
        var copy = list.slice();
        copy[na_selected] = { k: NA_KIND, c: c, a: a, w: g.w, p: g.p };
        na_polysByKey[key] = copy;
        Na__ImageViewerVector__Changed(key);
        return true;
    }

    function Na__ImageViewerVector__ClearAll() {
        var key  = Na__ImageViewerVector__Key();
        var list = na_polysByKey[key];
        if (!list || !list.length) return;
        na_core.pushHistory();
        na_polysByKey[key] = [];
        na_selected = -1;
        Na__ImageViewerVector__Changed(key);
        Na__ImageViewerVector__Toast('Polygons cleared from this image');
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Tool State
    // -------------------------------------------------------------------------

    function Na__ImageViewerVector__Reset() {
        na_active   = false;
        na_draft    = null;
        na_cursor   = null;
        na_press    = null;
        na_selected = -1;
    }

    // Another tool took the canvas.
    function Na__ImageViewerVector__Release() {
        Na__ImageViewerVector__Reset();
        Na__ImageViewerVector__UpdateCursor();
        Na__ImageViewerVector__RefreshButton();
        na_core.requestDraw();
    }

    function Na__ImageViewerVector__SetActive(on) {
        if (on === na_active) return;
        if (on) {
            na_active = true;
            // In the Markup pill the pill holds the canvas claim for its tools
            // (contract 4.2): another tool taking the canvas reaches us as deactivate.
            if (!na_registered) na_core.claimTool(NA_TOOL_NAME, Na__ImageViewerVector__Release);
            if (!Na__ImageViewerVector__Key()) Na__ImageViewerVector__Toast('Choose a folder of photos first.');
        } else {
            Na__ImageViewerVector__Reset();
            if (!na_registered) na_core.releaseTool(NA_TOOL_NAME);
        }
        Na__ImageViewerVector__UpdateCursor();
        Na__ImageViewerVector__RefreshButton();
        na_core.requestDraw();
    }

    function Na__ImageViewerVector__UpdateCursor() {
        if (!na_canvas) return;
        if (na_active) na_canvas.style.cursor = na_press ? 'grabbing' : 'crosshair';
        else if (na_canvas.style.cursor === 'crosshair' && !na_core.getToolOwner()) na_canvas.style.cursor = '';
    }

    function Na__ImageViewerVector__RefreshButton() {
        if (!na_button) return;
        na_button.classList.toggle('naImageViewer__MarkupTool--active', na_active);
        na_button.setAttribute('aria-pressed', na_active ? 'true' : 'false');
        na_button.style.setProperty('--naVector-colour', na_colour);
        na_button.style.setProperty('--naVector-fill', String(na_opacity));
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Presets In The Markup Flyout
    // -------------------------------------------------------------------------
    // The Markup pill calls flyout(el) when the polygon button is clicked again.
    // Buttons carry data-vec-act, so the pill's own flyout handler leaves them be.

    function Na__ImageViewerVector__BuildFlyout(el) {
        if (!el) return;
        var key  = Na__ImageViewerVector__Key();
        var list = na_polysByKey[key] || [];
        var sel  = na_selected >= 0 ? list[na_selected] : null;
        var curC = sel ? sel.c : na_colour, curA = sel ? sel.a : na_opacity;
        var html = '<div class="naImageViewer__MarkupFlyTitle">' + (sel ? 'Polygon (selected)' : 'Polygon') + '</div>';

        html += '<div class="naImageViewer__MarkupRow naImageViewer__VectorRow" role="group" aria-label="Colour">';
        NA_PRESETS.forEach(function(p) {
            var on = p.c === curC;
            html += '<button type="button" class="naImageViewer__MarkupSwatch naImageViewer__VectorSwatch' + (on ? ' naImageViewer__MarkupSwatch--on' : '') + '"'
                  + ' data-vec-act="colour" data-value="' + p.c + '" style="--swatch:' + p.c + '"'
                  + ' title="' + Na__ImageViewerVector__Esc(p.n) + '" aria-label="' + Na__ImageViewerVector__Esc(p.n) + '" aria-pressed="' + (on ? 'true' : 'false') + '"></button>';
        });
        html += '</div>';

        html += '<div class="naImageViewer__MarkupSegmented naImageViewer__VectorRow" role="group" aria-label="Fill opacity">';
        NA_OPACITIES.forEach(function(a) {
            var on = Math.abs(a - curA) < 1e-6;
            var pct = Math.round(a * 100) + '%';
            html += '<button type="button" class="naImageViewer__MarkupSeg' + (on ? ' naImageViewer__MarkupSeg--on' : '') + '"'
                  + ' data-vec-act="opacity" data-value="' + a + '" title="Fill ' + pct + ' solid" aria-pressed="' + (on ? 'true' : 'false') + '">' + pct + '</button>';
        });
        html += '</div>';

        if (sel) html += '<button type="button" class="naImageViewer__MarkupLink" data-vec-act="delete">Delete this polygon</button>';
        html += '<button type="button" class="naImageViewer__MarkupLink" data-vec-act="clear"' + (list.length ? '' : ' disabled') + '>Clear all polygons on this image</button>';
        el.innerHTML = html;

        if (!el.__naVectorWired) {
            el.__naVectorWired = true;
            el.addEventListener('click', function(e) {
                var btn = e.target && e.target.closest ? e.target.closest('[data-vec-act]') : null;
                if (!btn || btn.disabled) return;
                Na__ImageViewerVector__OnFlyoutAct(btn.getAttribute('data-vec-act'), btn.getAttribute('data-value'));
                if (el.querySelector('[data-vec-act]')) Na__ImageViewerVector__BuildFlyout(el);
            });
        }
    }

    function Na__ImageViewerVector__OnFlyoutAct(act, value) {
        if (act === 'colour') {
            na_colour = value;
            Na__ImageViewerVector__RestyleSelected(value, null);
        } else if (act === 'opacity') {
            na_opacity = Number(value) || NA_DEFAULT_FILL;
            Na__ImageViewerVector__RestyleSelected(null, na_opacity);
        } else if (act === 'delete') {
            Na__ImageViewerVector__DeleteSelected();
        } else if (act === 'clear') {
            Na__ImageViewerVector__ClearAll();
        }
        if (na_draft) { na_draft.c = na_colour; na_draft.a = na_opacity; }
        Na__ImageViewerVector__RefreshButton();
        na_core.requestDraw();
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Canvas Interaction
    // -------------------------------------------------------------------------

    // Capture phase on the canvas wrapper, ahead of the viewer's own pan.
    function Na__ImageViewerVector__OnMouseDown(e) {
        if (!na_active || e.target !== na_canvas) return;
        e.stopPropagation();
        e.preventDefault();
        var key = Na__ImageViewerVector__Key();
        if (!key) { Na__ImageViewerVector__Toast('Choose a folder of photos first.'); return; }
        if (e.button !== 0) {                              // right or middle: pan
            na_press = { lastX: e.clientX, lastY: e.clientY };
            Na__ImageViewerVector__UpdateCursor();
            return;
        }
        var img = Na__ImageViewerVector__ImagePoint(e, true);
        na_cursor = { x: img.x, y: img.y };
        if (na_draft) {
            Na__ImageViewerVector__AddCorner(img);
        } else {
            var raw = Na__ImageViewerVector__ImagePoint(e, false);
            var hit = Na__ImageViewerVector__HitTest(key, raw.x, raw.y);
            if (hit >= 0 && hit !== na_selected) {
                na_selected = hit;                         // a click on a polygon selects it
            } else if (raw.inside) {
                Na__ImageViewerVector__Begin(img);         // outside every polygon, or in the selected one: a new polygon
            } else {
                na_selected = -1;
            }
            Na__ImageViewerVector__RefreshButton();
        }
        na_core.requestDraw();
    }

    function Na__ImageViewerVector__OnDoubleClick(e) {
        if (!na_active || e.target !== na_canvas || !na_draft) return;
        e.stopPropagation();
        e.preventDefault();
        Na__ImageViewerVector__Finish();
    }

    function Na__ImageViewerVector__OnMouseMove(e) {
        if (!na_active || !na_canvas) return;
        if (na_press) {
            var ratio = na_core.getRatio();
            na_core.panBy((e.clientX - na_press.lastX) * ratio, (e.clientY - na_press.lastY) * ratio);
            na_press.lastX = e.clientX;
            na_press.lastY = e.clientY;
            return;
        }
        if (!na_draft) return;
        var img = Na__ImageViewerVector__ImagePoint(e, true);
        na_cursor = { x: img.x, y: img.y };
        Na__ImageViewerVector__ScheduleDraw();
    }

    function Na__ImageViewerVector__OnMouseUp() {
        if (!na_active || !na_press) return;
        na_press = null;
        Na__ImageViewerVector__UpdateCursor();
    }

    // Keys while the tool is active. Returns true when the key was ours. In the
    // pill, the pill chooses tools by letter (G is ours) and hands Esc to the
    // escape hook below; Enter, Backspace, Delete and Ctrl+Z come here.
    function Na__ImageViewerVector__OnKey(e) {
        if (!na_active) return false;
        var tag = e.target && e.target.tagName;
        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return false;
        var k = e.key;
        if ((e.ctrlKey || e.metaKey) && !e.altKey && (k === 'z' || k === 'Z') && !e.shiftKey && na_draft) {
            Na__ImageViewerVector__UndoCorner();           // while drawing, Ctrl+Z takes the last corner off
            return true;
        }
        if (e.ctrlKey || e.metaKey || e.altKey) return false;
        if (k === 'Enter') {
            if (!na_draft) return false;
            Na__ImageViewerVector__Finish();
            return true;
        }
        if (k === 'Backspace' || k === 'Delete') {
            if (na_draft) { if (k === 'Backspace') Na__ImageViewerVector__UndoCorner(); return true; }
            return Na__ImageViewerVector__DeleteSelected();
        }
        if (k === 'Escape') {
            if (na_draft)          { Na__ImageViewerVector__Cancel(); return true; }
            if (na_selected >= 0)  { na_selected = -1; Na__ImageViewerVector__RefreshButton(); na_core.requestDraw(); return true; }
            return false;                                   // nothing in hand: the pill (or the viewer) steps back
        }
        return false;
    }

    // Esc in the pill: true when it let go of the polygon in hand or the
    // selection; false lets the pill step back (its options, then the pill).
    function Na__ImageViewerVector__Escape() {
        if (!na_active) return false;
        if (na_draft)         { Na__ImageViewerVector__Cancel(); return true; }
        if (na_selected >= 0) { na_selected = -1; Na__ImageViewerVector__RefreshButton(); na_core.requestDraw(); return true; }
        return false;
    }

    function Na__ImageViewerVector__OnKeyCapture(e) {
        if (!na_active) return;
        if (na_registered && e.key === 'Escape') return;    // the pill calls the escape hook
        var handled = Na__ImageViewerVector__OnKey(e);
        if (!handled && !na_registered && e.key === 'Escape' && !e.ctrlKey && !e.metaKey && !e.altKey) {
            Na__ImageViewerVector__SetActive(false);        // on its own, Esc with nothing in hand puts the tool down
            handled = true;
        }
        if (!handled) return;
        e.preventDefault();
        e.stopPropagation();
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | The Button In The Markup Pill
    // -------------------------------------------------------------------------

    function Na__ImageViewerVector__MakeButton() {
        var slot = document.getElementById('naImageViewer_markupSlotVector');
        if (!slot) return null;
        var btn = document.createElement('button');
        btn.type = 'button';
        btn.id   = 'naImageViewer_markupPolygon';
        btn.className = 'naImageViewer__MarkupTool naImageViewer__VectorTool';
        btn.title = 'Polygon (G): click the corners, then the first corner, Enter or a double-click to close. Click again for colours and fill.';
        btn.setAttribute('aria-label', 'Polygon');
        btn.setAttribute('aria-pressed', 'false');
        btn.innerHTML =
            '<svg class="naImageViewer__MarkupSvg naImageViewer__VectorSvg" viewBox="0 0 24 24" aria-hidden="true">' +
              '<path class="naImageViewer__VectorFill" d="M4 9.5L11 3.5l9 4-1.5 11.5-12 2z"/>' +
              '<path class="naImageViewer__VectorEdge" d="M4 9.5L11 3.5l9 4-1.5 11.5-12 2z"/>' +
            '</svg>';
        slot.appendChild(btn);
        return btn;
    }

    function Na__ImageViewerVector__Register() {
        var markup = window.Na__ImageViewer__Markup;
        if (na_registered || !na_button || !markup || typeof markup.registerTool !== 'function') return false;
        na_registered = true;                               // before registerTool: the pill may activate at once
        var ok = markup.registerTool({
            id         : NA_TOOL_ID,
            button     : na_button,
            activate   : function() { Na__ImageViewerVector__SetActive(true); },
            deactivate : function() { Na__ImageViewerVector__SetActive(false); },
            flyout     : Na__ImageViewerVector__BuildFlyout,
            escape     : Na__ImageViewerVector__Escape,
            hasMarks   : Na__ImageViewerVector__HasMarks,
            key        : 'g',
            slot       : 'naImageViewer_markupSlotVector'   // no owner: the pill holds the canvas claim for us
        });
        if (ok === false) na_registered = false;
        return na_registered;
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Initialisation
    // -------------------------------------------------------------------------

    function Na__ImageViewerVector__Init() {
        na_canvas = na_core.getCanvas();
        na_wrap   = na_canvas ? na_canvas.parentElement : null;
        na_toast  = document.getElementById('naImageViewer_markupToast');
        if (!na_canvas || !na_wrap) return;

        na_core.registerOverlay(Na__ImageViewerVector__Render);
        na_core.registerHistory(NA_TOOL_NAME, {
            snapshot : Na__ImageViewerVector__Snapshot,
            restore  : Na__ImageViewerVector__Restore
        });
        na_core.onHistoryChanged(Na__ImageViewerVector__OnHistoryChanged);
        if (typeof na_core.onImageForgotten === 'function') na_core.onImageForgotten(Na__ImageViewerVector__Forget);
        na_core.onImageChanged(function() {
            na_draft    = null;
            na_press    = null;
            na_cursor   = null;
            na_selected = -1;
            var key  = Na__ImageViewerVector__Key();
            var size = na_core.getImageSize();
            if (key && size && size.w) na_sizeByKey[key] = na_sizeByKey[key] || { w: size.w, h: size.h };
            Na__ImageViewerVector__AskModel();
            Na__ImageViewerVector__Materialise(key);
            Na__ImageViewerVector__RefreshButton();
            na_core.requestDraw();
        });

        na_wrap.addEventListener('mousedown', Na__ImageViewerVector__OnMouseDown, true);
        na_wrap.addEventListener('dblclick', Na__ImageViewerVector__OnDoubleClick, true);
        window.addEventListener('mousemove', Na__ImageViewerVector__OnMouseMove);
        window.addEventListener('mouseup', Na__ImageViewerVector__OnMouseUp);
        window.addEventListener('keydown', Na__ImageViewerVector__OnKeyCapture, true);
        na_canvas.addEventListener('contextmenu', function(e) { if (na_active) e.preventDefault(); });

        na_button = Na__ImageViewerVector__MakeButton();
        if (na_button && !Na__ImageViewerVector__Register()) {
            // No pill API yet: the button works the tool on its own.
            na_button.addEventListener('click', function() { Na__ImageViewerVector__SetActive(!na_active); });
        }
        Na__ImageViewerVector__RefreshButton();
    }

    window.Na__ImageViewer__OnVectorLoaded = Na__ImageViewerVector__OnLoaded;
    window.Na__ImageViewer__VectorOnSaved  = Na__ImageViewerVector__OnSaved;

    // The tool's state for the browser tests, and the hook that works it before
    // the Markup pill can (and for the tests).
    window.Na__ImageViewer__Vector = {
        inspect: function() {
            var key = Na__ImageViewerVector__Key();
            return {
                active     : na_active,
                registered : na_registered,
                colour     : na_colour,
                opacity    : na_opacity,
                selected   : na_selected,
                draft      : na_draft ? { n: na_draft.p.length / 2, c: na_draft.c, a: na_draft.a, p: na_draft.p.slice() } : null,
                polygons   : (na_polysByKey[key] || []).map(function(g) { return { k: g.k, c: g.c, a: g.a, w: g.w, n: g.p.length / 2, p: g.p.slice() }; }),
                stored     : Object.keys(na_storedByKey),
                mismatch   : na_mismatchByKey[key] || null,
                asked      : Object.keys(na_askedPaths),
                lastSave   : na_lastSave,
                button     : !!na_button
            };
        },
        serialise : function(key) { return Na__ImageViewerVector__Serialise(key || Na__ImageViewerVector__Key()); },
        hasMarks  : Na__ImageViewerVector__HasMarks,
        held      : function(key) { return { polygons: (na_polysByKey[key] || []).length, stored: !!na_storedByKey[key], size: !!na_sizeByKey[key] }; },
        // In the pill, through the pill (it opens on the polygon tool, or closes);
        // on its own, straight.
        setActive : function(on) {
            var markup = window.Na__ImageViewer__Markup;
            if (na_registered && markup) {
                if (on) markup.open(NA_TOOL_ID);
                else if (na_active) markup.close();
                return;
            }
            Na__ImageViewerVector__SetActive(!!on);
        },
        flyout    : Na__ImageViewerVector__BuildFlyout,
        register  : Na__ImageViewerVector__Register
    };

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', Na__ImageViewerVector__Init);
    } else {
        Na__ImageViewerVector__Init();
    }

    // endregion ---------------------------------------------------------------

    // =============================================================================
    // END OF FILE
    // =============================================================================

})();
