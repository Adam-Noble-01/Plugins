// =============================================================================
// NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - THE CARD MENU
//
// FILE       : Na__Noble3dModellingTools__ImageCarousel__CardMenu__.js
// PURPOSE    : A right-click menu on the left bar's cards (Duplicate, Copy
//              Image, Rename, Send to Notepad, Save As, Delete), in place of
//              the browser's own menu
// CREATED    : 11-Dec-2026
//
// DESCRIPTION:
// - Adam, 11-Dec-2026, on a screenshot of the browser's own menu over a
//   capture card: "Remove this context menu and replace with duplicate, copy,
//   delete etc options" (contract 4.8).
// - THE BROWSER'S MENU goes everywhere in the viewer, except in text fields
//   (inputs, text areas, editable text such as the annotation words), which
//   keep Cut, Copy and Paste. Ctrl+Shift+right-click still shows it, so
//   DevTools stays reachable.
// - A CAPTURE CARD: Duplicate, Copy Image, Rename, Send to Notepad, Save As,
//   Delete. A PHOTO CARD: Copy Image, Send to Notepad, Reveal, Copy Path (no
//   Duplicate or Delete: photos are Adam's files).
// - Send to Notepad, Delete, Reveal and Copy Path press the bottom bar's own
//   buttons once the card's picture is on show, so they do exactly what those
//   do. Copy Image and Save As bake the picture with every mark (CaptureGallery
//   bake). Duplicate writes what is held first (persistNow), then Ruby's
//   capture_duplicate; Rename is Ruby's capture_rename (SketchUp's own box).
// - An item this SketchUp cannot do (no Notepad, so no clipboard runner) is
//   greyed, with the reason as its tooltip ('abilities' in Ruby's list).
// - LOOK AND BEHAVIOUR follow the Component Editor gallery's card menu
//   (na_show_context_menu): a fixed panel at the pointer, kept inside the
//   window, closed by a click elsewhere or Esc.
// =============================================================================

(function() {
    'use strict';

    // -------------------------------------------------------------------------
    // REGION | Module State
    // -------------------------------------------------------------------------

    var NA_WAIT_MS   = 15000;                     // <-- How long a card's picture may take to open
    var NA_POLL_MS   = 40;
    var NA_MARGIN    = 4;                         // <-- Kept this far inside the window
    var NA_TOAST_MS  = 2600;
    var NA_NEED_SU   = 'Needs the SketchUp dialog.';
    var na_menu      = null;
    var na_toast     = null;
    var na_toastTimer = null;
    var na_card      = null;                      // <-- The card the open menu is for
    var na_target    = null;                      // <-- { path, kind }
    var na_log       = [];                        // <-- For the tests: [action, path] run

    function Na__CardMenu__Core()    { return window.Na__ImageViewer__Core || null; }
    function Na__CardMenu__Gallery() { return window.Na__ImageViewer__CaptureGallery || null; }
    function Na__CardMenu__Has(fn)   { return !!window.sketchup && typeof window.sketchup[fn] === 'function'; }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | What the Menu Offers
    // -------------------------------------------------------------------------

    // FUNCTION | What This SketchUp Can Do (Ruby's List Says; Unknown Counts as Yes)
    function Na__CardMenu__Abilities() {
        var gallery = Na__CardMenu__Gallery();
        var listed  = gallery && typeof gallery.inspect === 'function' ? gallery.inspect().lastListed : null;
        var a       = listed && listed.abilities ? listed.abilities : {};
        return { clipboard: a.clipboard !== false, notepad: a.notepad !== false };
    }

    // FUNCTION | The Items for a Card: { id, label, tip, off (the reason, when greyed), danger, sep }
    function Na__CardMenu__Items(kind) {
        var can     = Na__CardMenu__Abilities();
        var noClip  = 'Copy Image needs the SketchUp Notepad (its clipboard runner), which is not loaded.';
        var noNote  = 'Send to Notepad needs the SketchUp Notepad, which is not loaded.';
        var copy    = { id: 'copy', label: 'Copy Image', tip: 'Copy the picture with every mark, ready to paste with Ctrl+V',
                        off: !Na__CardMenu__Has('image_baked_part') ? NA_NEED_SU : (can.clipboard ? '' : noClip) };
        if (kind === 'capture') {
            return [
                { id: 'duplicate', label: 'Duplicate', tip: 'A new numbered capture with the same picture and every mark (one undo step in SketchUp)',
                  off: Na__CardMenu__Has('capture_duplicate') ? '' : NA_NEED_SU },
                copy,
                { id: 'rename', label: 'Rename', tip: 'A new name for this capture, kept in the model (one undo step)',
                  off: Na__CardMenu__Has('capture_rename') ? '' : NA_NEED_SU },
                { id: 'send', label: 'Send to Notepad', tip: 'This capture with every mark, full size, into the SketchUp Notepad at its cursor',
                  off: !Na__CardMenu__Has('notepad_snapshot_part') ? NA_NEED_SU : (can.notepad ? '' : noNote) },
                { id: 'saveas', label: 'Save As', tip: 'Save the capture with every mark as a PNG where you choose',
                  off: Na__CardMenu__Has('image_baked_part') ? '' : NA_NEED_SU },
                { sep: true },
                { id: 'delete', label: 'Delete', danger: true, tip: 'Delete this capture and its marks from the model (Edit > Undo brings it back)',
                  off: Na__CardMenu__Has('capture_delete') ? '' : NA_NEED_SU }
            ];
        }
        return [
            copy,
            { id: 'send', label: 'Send to Notepad', tip: 'This photo into the SketchUp Notepad at its cursor; with marks, the marked-up picture',
              off: !Na__CardMenu__Has('send_to_notepad') ? NA_NEED_SU : (can.notepad ? '' : noNote) },
            { id: 'clip', label: 'Clip View to Captures', tip: 'The part of this photo on screen, at the photo\'s own pixels with its marks, as a new capture opened with the Markup pen',
              off: Na__CardMenu__Has('capture_clip_part') ? '' : NA_NEED_SU, icon: 'naImageViewer_btnClip' },   // <-- Its icon is the Clip button's own
            { sep: true },
            { id: 'reveal',   label: 'Reveal',    tip: 'Show the photo in File Explorer', off: Na__CardMenu__Has('open_in_os') ? '' : NA_NEED_SU },
            { id: 'copypath', label: 'Copy Path', tip: 'Copy the photo\'s file path', off: '' }
        ];
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | The Menu: Show, Hide
    // -------------------------------------------------------------------------

    function Na__CardMenu__El() {
        if (na_menu && document.body.contains(na_menu)) return na_menu;
        na_menu = document.createElement('div');
        na_menu.id        = 'naImageViewer_cardMenu';
        na_menu.className = 'naImageViewer__CardMenu';
        na_menu.setAttribute('role', 'menu');
        na_menu.addEventListener('mousedown', function(e) { e.stopPropagation(); });   // <-- A press inside is not a press elsewhere
        document.body.appendChild(na_menu);
        return na_menu;
    }

    function Na__CardMenu__IsOpen() { return !!na_menu && na_menu.style.display === 'block'; }

    // FUNCTION | Open the Menu for a Card at the Pointer, Kept Inside the Window
    function Na__CardMenu__Show(card, x, y) {
        var core = Na__CardMenu__Core();
        if (!core || !card) return false;
        var path = card.getAttribute('data-path') || '';
        if (!path) return false;
        Na__CardMenu__Hide();
        var kind = core.getGallery() === 'captures' ? 'capture' : 'photo';
        var menu = Na__CardMenu__El();
        menu.innerHTML = '';
        na_target = { path: path, kind: kind };
        na_card   = card;
        var items = Na__CardMenu__Items(kind);
        var iconed = items.some(function(i) { return !!i.icon; });             // <-- With any icon, every row keeps an icon column, so the words line up
        items.forEach(function(item) {
            if (item.sep) {
                var sep = document.createElement('div');
                sep.className = 'naImageViewer__CardMenuSep';
                sep.setAttribute('role', 'separator');
                menu.appendChild(sep);
                return;
            }
            var row = document.createElement('div');
            row.className = 'naImageViewer__CardMenuItem' + (item.danger ? ' naImageViewer__CardMenuItem--danger' : '') +
                            (item.off ? ' naImageViewer__CardMenuItem--disabled' : '');
            row.setAttribute('role', 'menuitem');
            row.setAttribute('data-action', item.id);
            row.setAttribute('aria-disabled', item.off ? 'true' : 'false');
            row.title       = item.off || item.tip;
            row.textContent = item.label;
            if (iconed) {
                var slot = document.createElement('span');
                slot.className = 'naImageViewer__CardMenuIcon';
                slot.setAttribute('aria-hidden', 'true');                          // <-- The words say it: the icon is only a picture
                var src = item.icon ? document.getElementById(item.icon) : null;
                var svg = src ? src.querySelector('.naImageViewer__BtnIcon svg') : null;
                if (!svg && src && src.na_labelHtml) {                          // <-- The button says Clipping or Failed just now: its own words are kept aside
                    var kept = document.createElement('div');
                    kept.innerHTML = src.na_labelHtml;
                    svg = kept.querySelector('.naImageViewer__BtnIcon svg');
                }
                if (svg) slot.appendChild(svg.cloneNode(true));
                row.insertBefore(slot, row.firstChild);
            }
            row.addEventListener('click', function(e) {
                e.stopPropagation();
                if (item.off) return;                                       // <-- Greyed: its tooltip says why
                Na__CardMenu__Hide();
                Na__CardMenu__Run(item.id, path, kind);
            });
            menu.appendChild(row);
        });
        card.classList.add('naImageViewer__Thumb--menu');
        menu.style.left    = '0px';
        menu.style.top     = '0px';
        menu.style.display = 'block';
        var w = menu.offsetWidth, h = menu.offsetHeight;
        menu.style.left = Math.max(NA_MARGIN, Math.min(x, window.innerWidth  - w - NA_MARGIN)) + 'px';
        menu.style.top  = Math.max(NA_MARGIN, Math.min(y, window.innerHeight - h - NA_MARGIN)) + 'px';
        return true;
    }

    function Na__CardMenu__Hide() {
        if (na_menu) na_menu.style.display = 'none';
        if (na_card) na_card.classList.remove('naImageViewer__Thumb--menu');
        na_card = null;
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | The Actions
    // -------------------------------------------------------------------------

    // FUNCTION | A Short Line at the Foot of the Viewer
    function Na__CardMenu__Toast(text, isError) {
        if (!text) return;
        if (!na_toast || !document.body.contains(na_toast)) {
            na_toast = document.createElement('div');
            na_toast.id        = 'naImageViewer_cardMenuToast';
            na_toast.className = 'naImageViewer__CardMenuToast';
            na_toast.setAttribute('role', 'status');
            na_toast.setAttribute('aria-live', 'polite');
            document.body.appendChild(na_toast);
        }
        na_toast.textContent = String(text);
        na_toast.classList.toggle('naImageViewer__CardMenuToast--error', !!isError);
        na_toast.classList.add('naImageViewer__CardMenuToast--visible');
        clearTimeout(na_toastTimer);
        na_toastTimer = setTimeout(function() { na_toast.classList.remove('naImageViewer__CardMenuToast--visible'); }, isError ? NA_TOAST_MS * 2 : NA_TOAST_MS);
    }

    function Na__CardMenu__FindCard(path) {
        var cards = document.querySelectorAll('.naImageViewer__Thumb[data-path]');
        for (var i = 0; i < cards.length; i++) if (cards[i].getAttribute('data-path') === path) return cards[i];
        return null;
    }

    // FUNCTION | Run a Step Once the Card's Picture Is on Show (Loaded, When It Must Be)
    function Na__CardMenu__WhenShown(path, loaded, fn) {
        var core = Na__CardMenu__Core();
        if (!core) return;
        if (core.getImageKey() !== path) {
            var card = Na__CardMenu__FindCard(path);
            if (!card) { Na__CardMenu__Toast('That picture is no longer in the list.', true); return; }
            card.click();                                                    // <-- Opens it as a click on the card does
        }
        var start = Date.now();
        (function poll() {
            var c = Na__CardMenu__Core();
            if (!c || c.getImageKey() !== path) { Na__CardMenu__Toast('Another picture opened first: nothing done.', true); return; }
            if (!loaded || c.getImageSize().w > 0) { fn(); return; }
            if (Date.now() - start > NA_WAIT_MS) { Na__CardMenu__Toast('The picture did not open in time.', true); return; }
            setTimeout(poll, NA_POLL_MS);
        })();
    }

    function Na__CardMenu__Press(id) {
        var btn = document.getElementById(id);
        if (btn && !btn.disabled) btn.click();
        else Na__CardMenu__Toast('That button is not available here.', true);
    }

    // FUNCTION | One Item's Work
    function Na__CardMenu__Run(id, path, kind) {
        var core = Na__CardMenu__Core();
        if (!core || !path) return false;
        na_log.push([id, path]);
        switch (id) {
            case 'duplicate':
                try { core.persistNow(); } catch (_e) { /* the copy goes ahead with what the model holds */ }
                window.sketchup.capture_duplicate(path);
                return true;
            case 'rename':
                window.sketchup.capture_rename(path);
                return true;
            case 'copy':
            case 'saveas':
                Na__CardMenu__WhenShown(path, true, function() {
                    var gallery = Na__CardMenu__Gallery();
                    if (gallery && typeof gallery.bake === 'function') gallery.bake(id === 'copy' ? 'clipboard' : 'saveas', null);
                });
                return true;
            case 'send':
                Na__CardMenu__WhenShown(path, true, function() {                   // <-- Loaded: a photo with marks goes baked (contract 4.9)
                    Na__CardMenu__Press(kind === 'capture' ? 'naImageViewer_btnSendCapture' : 'naImageViewer_btnSendNotepad');
                });
                return true;
            case 'clip':                                                       // <-- Contract 4.10: the photo as it is on screen
                Na__CardMenu__WhenShown(path, true, function() {
                    var gallery = Na__CardMenu__Gallery();
                    if (gallery && typeof gallery.clip === 'function') gallery.clip();
                });
                return true;
            case 'delete':   Na__CardMenu__WhenShown(path, false, function() { Na__CardMenu__Press('naImageViewer_btnDeleteCapture'); }); return true;
            case 'reveal':   Na__CardMenu__WhenShown(path, false, function() { Na__CardMenu__Press('naImageViewer_btnReveal'); });        return true;
            case 'copypath': Na__CardMenu__WhenShown(path, false, function() { Na__CardMenu__Press('naImageViewer_btnCopy'); });          return true;
        }
        return false;
    }

    // Ruby's answers: { ok, message, cancelled, pending }
    function Na__CardMenu__OnAnswer(result) {
        if (!result || result.pending) return;
        if (result.cancelled) return;                                        // <-- Adam closed the box: nothing to say
        Na__CardMenu__Toast(result.message || (result.ok ? 'Done.' : 'That did not work.'), !result.ok);
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Wiring: the Browser's Menu Goes, Except in Text Fields
    // -------------------------------------------------------------------------

    // FUNCTION | Text Fields Keep the Browser's Cut, Copy and Paste
    function Na__CardMenu__IsEditable(el) {
        var node = el && el.nodeType === 1 ? el : (el ? el.parentElement : null);
        if (!node) return false;
        if (node.isContentEditable) return true;
        return !!(node.closest && node.closest('input, textarea, select, [contenteditable]:not([contenteditable="false"])'));
    }

    document.addEventListener('contextmenu', function(e) {
        if (e.ctrlKey && e.shiftKey) { Na__CardMenu__Hide(); return; }      // <-- The browser's own, for DevTools
        if (Na__CardMenu__IsEditable(e.target)) { Na__CardMenu__Hide(); return; }
        e.preventDefault();
        var card = e.target && e.target.closest ? e.target.closest('.naImageViewer__Thumb[data-path]') : null;
        if (card) Na__CardMenu__Show(card, e.clientX, e.clientY);
        else if (!(na_menu && na_menu.contains(e.target))) Na__CardMenu__Hide();
    });

    document.addEventListener('mousedown', function(e) {
        if (Na__CardMenu__IsOpen() && !(na_menu && na_menu.contains(e.target))) Na__CardMenu__Hide();
    }, true);

    window.addEventListener('keydown', function(e) {
        if (!Na__CardMenu__IsOpen() || e.key !== 'Escape') return;
        e.preventDefault();
        e.stopPropagation();                                                 // <-- Esc closes the menu only, not the tool under it
        Na__CardMenu__Hide();
    }, true);

    window.addEventListener('blur',   Na__CardMenu__Hide);
    window.addEventListener('resize', Na__CardMenu__Hide);
    document.addEventListener('scroll', function() { if (Na__CardMenu__IsOpen()) Na__CardMenu__Hide(); }, true);

    window.Na__ImageViewer__OnImageBaked       = Na__CardMenu__OnAnswer;
    window.Na__ImageViewer__OnCaptureDuplicated = Na__CardMenu__OnAnswer;
    window.Na__ImageViewer__OnCaptureRenamed    = Na__CardMenu__OnAnswer;

    window.Na__ImageViewer__CardMenu = {
        show    : function(path, x, y) { return Na__CardMenu__Show(Na__CardMenu__FindCard(path), x || 40, y || 40); },
        hide    : Na__CardMenu__Hide,
        run     : Na__CardMenu__Run,
        items   : Na__CardMenu__Items,
        toast   : Na__CardMenu__Toast,
        inspect : function() {
            var rows = na_menu ? na_menu.querySelectorAll('.naImageViewer__CardMenuItem') : [];
            return {
                open   : Na__CardMenu__IsOpen(),
                target : na_target,
                items  : Array.prototype.map.call(rows, function(r) {
                    return { id: r.getAttribute('data-action'), label: r.textContent.trim(), off: r.getAttribute('aria-disabled') === 'true', tip: r.title };   // <-- trim: an icon's SVG brings its own white space
                }),
                toast  : na_toast && na_toast.classList.contains('naImageViewer__CardMenuToast--visible') ? na_toast.textContent : '',
                log    : na_log.slice()
            };
        }
    };

    // endregion ---------------------------------------------------------------
})();
