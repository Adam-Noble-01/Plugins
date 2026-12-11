// =============================================================================
// NA SKETCHUP NOTEPAD - IMAGE LINK - MAIN
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__ImageLink__Main__.js
// NAMESPACE  : window.Na__Notepad.ImageLink
// MODULE     : ImageLink (picture files from other plugins, and Fetch Image)
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : Take a picture file Ruby sends in pieces and put it in the
//              note through the paste pipeline; the Fetch Image button
// CREATED    : 11-Dec-2026 (Notepad 1.0.5)
//
// DESCRIPTION:
// - Adam, 11-Dec-2026: the Image Viewer's picture into the note from either
//   window, "treat it the same way as a pasted image so cache it etc".
// - RECEIVE: Ruby calls receivePart({ requestId, index, count, data, name,
//   place, source }) once per piece of base64. With every piece in, the bytes
//   become a File and go to Na__Notepad.Images.addFiles: the paste and drop
//   route, so the picture is readied, kept and its token goes in as a paste.
//   place 'caret': at the last caret. place 'end' (the window has just opened):
//   at the end of the note. The Notes tab comes to the front.
// - FETCH IMAGE: a button after Copy Object for Agents, and an item in the
//   app's right-click menu, ask Ruby (Na__Notepad__ImageLink__Fetch) for the
//   picture the Image Viewer shows, with its marks when it has any (1.0.7);
//   it comes back through receivePart.
// - FETCH SNAPSHOT (right-click): asks Ruby (Na__Notepad__ImageLink__FetchSnapshot)
//   for the viewer's view baked with its zoom and marks. A part's caption
//   ("Marked Up: <photo> at <zoom>%" when marked) goes to addFiles, so it is
//   kept with the picture and in its token; the card then reads "Marked Up
//   Image NN".
//
// WINDOW GLOBALS : Na__Notepad.ImageLink { receivePart, fetch, fetchSnapshot, mimeOf, init }
//
// =============================================================================

(function () {
    'use strict';

    const NS   = window.Na__Notepad = window.Na__Notepad || {};
    const Link = NS.ImageLink       = NS.ImageLink       || {};

// -----------------------------------------------------------------------------
// REGION | Constants and State
// -----------------------------------------------------------------------------

    const Na__Link__CONFIG = Object.freeze({
        Toolbar      : 'Na__Notepad__Toolbar__Notes',
        Group        : 'Na__Notepad__Capture__Buttons',                              // <-- CAPTURE's group: the button sits after its two
        ButtonId     : 'Na__Notepad__ImageLink__FetchButton',
        ButtonClass  : 'na-notepad__button na-notepad__button--tile Na__Notepad__Capture__Button',   // <-- CORE's tile (1.0.8)
        Label        : 'Fetch Image',                                                // <-- The menu item and the screen reader's name
        Short        : 'Fetch',                                                      // <-- The button's word (1.0.6)
        Icon         : '01__AppAssets__SketchUpNotepad/Na__SketchUpNotepad__Icon__ButtonFetchImage__.svg',
        Tip          : 'Put the picture the Image Viewer shows in the note, with its marks if it has any, at the cursor',
        Callback     : 'Na__Notepad__ImageLink__Fetch',
        SnapCallback : 'Na__Notepad__ImageLink__FetchSnapshot',
        SnapLabel    : 'Fetch Snapshot (the Image Viewer\'s view, with its marks)',
        SnapTip      : 'Put what the Image Viewer shows now (zoom, dimensions, marks) in the note, at the cursor',
        NotesTab     : 'notes',
        MenuSection  : 'imagelink',
        MenuOrder    : 31,                                                           // <-- Just after CAPTURE's items (30)
        InitRetries  : 30,
        StaleMs      : 120000                                                        // <-- Pieces of a send that never finished are dropped
    });

    const Na__Link__MIME = Object.freeze({
        png : 'image/png', jpg : 'image/jpeg', jpeg : 'image/jpeg', jfif : 'image/jpeg',
        webp : 'image/webp', gif : 'image/gif', bmp : 'image/bmp'
    });

    const Na__Link__State = {
        Parts     : new Map(),                                                       // <-- requestId -> { pieces[], got, at }
        Built     : false,
        MenuAdded : false
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Helpers
// -----------------------------------------------------------------------------

    function Na__Link__Say(text, kind) {
        const status = NS.Status;
        if (status && typeof status.show === 'function') status.show(String(text || ''), { kind : kind === 'error' ? 'error' : 'info' });
        else if (window.console) console.log('[ImageLink] ' + text);
    }

    // FUNCTION | The MIME Type a File Name Says (Pure)
    function Na__Link__MimeOf(name) {
        const match = /\.([a-z0-9]+)$/i.exec(String(name || ''));
        return match ? (Na__Link__MIME[match[1].toLowerCase()] || '') : '';
    }

    function Na__Link__Bytes(base64) {
        const binary = atob(String(base64 || ''));
        const bytes  = new Uint8Array(binary.length);
        for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
        return bytes;
    }

    function Na__Link__DropStale(now) {
        Na__Link__State.Parts.forEach(function (entry, id) {
            if (now - entry.at > Na__Link__CONFIG.StaleMs) Na__Link__State.Parts.delete(id);
        });
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Receive: Pieces In, Then the Paste Route
// -----------------------------------------------------------------------------

    // FUNCTION | One Piece of a Picture From Ruby
    // ------------------------------------------------------------
    // @return {Promise|boolean} the addFiles promise once complete, else true
    // ------------------------------------------------------------
    function Na__Link__ReceivePart(part) {
        const bridge = NS.Bridge;
        const p      = (bridge && typeof bridge.parse === 'function') ? bridge.parse(part) : (part || {});
        const id     = String(p.requestId || '');
        const count  = Math.max(1, Number(p.count) || 1);
        const index  = Number(p.index) || 0;
        if (!id || index < 0 || index >= count) return false;

        const now = Date.now();
        Na__Link__DropStale(now);
        let entry = Na__Link__State.Parts.get(id);
        if (!entry) {
            entry = { pieces : new Array(count), got : 0, at : now };
            Na__Link__State.Parts.set(id, entry);
        }
        if (entry.pieces[index] === undefined) { entry.pieces[index] = String(p.data || ''); entry.got += 1; }
        if (entry.got < count) return true;

        Na__Link__State.Parts.delete(id);
        return Na__Link__Add(entry.pieces.join(''), String(p.name || 'Picture.png'), p.place === 'end' ? 'end' : 'caret', String(p.source || ''), String(p.caption || ''));
    }
    // ------------------------------------------------------------

    // FUNCTION | A Whole Picture: Notes Tab, Where It Goes, addFiles
    // ------------------------------------------------------------
    async function Na__Link__Add(base64, name, place, source, caption) {
        const images = NS.Images;
        const editor = NS.Editor;
        if (!images || typeof images.addFiles !== 'function' || !editor) {
            Na__Link__Say('The picture from ' + (source || 'another window') + ' could not go in: the Notepad is not ready.', 'error');
            return { ok : false, ids : [], message : 'not ready' };
        }
        const tabs = NS.Tabs;
        if (tabs && typeof tabs.current === 'function' && typeof tabs.show === 'function' && tabs.current() !== Na__Link__CONFIG.NotesTab) {
            tabs.show(Na__Link__CONFIG.NotesTab);
        }
        let file;
        try {
            file = new File([Na__Link__Bytes(base64)], name, { type : Na__Link__MimeOf(name) });
        } catch (error) {
            Na__Link__Say(name + ' could not be read: ' + (error && error.message ? error.message : error), 'error');
            return { ok : false, ids : [], message : 'unreadable' };
        }
        let range = null;                                                            // <-- null: addFiles uses the last caret, as a paste
        if (place === 'end' && typeof editor.getText === 'function') {
            const length = editor.getText().length;
            range = { start : length, end : length };
        }
        return images.addFiles([file], range, { caption : caption || '' });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Fetch Image: Button and Menu Item
// -----------------------------------------------------------------------------

    function Na__Link__Ask(callback, what) {
        const bridge = NS.Bridge;
        try {
            if (bridge && typeof bridge.call === 'function') bridge.call(callback, {});
            else if (window.sketchup && typeof window.sketchup[callback] === 'function') window.sketchup[callback]('{}');
            else throw new Error('no bridge');
        } catch (error) {
            Na__Link__Say(what + ' could not reach SketchUp: ' + (error && error.message ? error.message : error), 'error');
            return false;
        }
        return true;
    }

    function Na__Link__Fetch()         { return Na__Link__Ask(Na__Link__CONFIG.Callback, 'Fetch Image'); }
    function Na__Link__FetchSnapshot() { return Na__Link__Ask(Na__Link__CONFIG.SnapCallback, 'Fetch Snapshot'); }

    function Na__Link__BuildButton() {
        if (Na__Link__State.Built) return true;
        const host = document.getElementById(Na__Link__CONFIG.Group) || document.getElementById(Na__Link__CONFIG.Toolbar);
        if (!host) return false;
        const button = document.createElement('button');
        button.type        = 'button';
        button.id          = Na__Link__CONFIG.ButtonId;
        button.className   = Na__Link__CONFIG.ButtonClass;
        button.title       = Na__Link__CONFIG.Label + '. ' + Na__Link__CONFIG.Tip;   // <-- The tooltip keeps the full name
        button.setAttribute('aria-label', Na__Link__CONFIG.Label);
        const icon = document.createElement('img');
        icon.className = 'na-notepad__button-icon';
        icon.src       = Na__Link__CONFIG.Icon;
        icon.alt       = '';
        const label = document.createElement('span');
        label.className   = 'na-notepad__button-label';
        label.textContent = Na__Link__CONFIG.Short;
        button.appendChild(icon);
        button.appendChild(label);
        button.addEventListener('mousedown', function (event) { event.preventDefault(); });   // <-- Keep the editor's caret
        button.addEventListener('click', Na__Link__Fetch);
        host.appendChild(button);
        Na__Link__State.Built = true;
        return true;
    }

    function Na__Link__AddMenuItem() {
        if (Na__Link__State.MenuAdded) return true;
        const menu = NS.ContextMenu;
        if (!menu || typeof menu.register !== 'function') return false;
        menu.register(Na__Link__CONFIG.MenuSection, Na__Link__CONFIG.MenuOrder, function (ctx) {
            if (!ctx || ctx.where !== 'editor') return [];                          // <-- Only in the editor, as CAPTURE's items
            return [
                { label : Na__Link__CONFIG.Label + ' (from the Image Viewer)', action : Na__Link__Fetch,         hint : Na__Link__CONFIG.Tip },
                { label : Na__Link__CONFIG.SnapLabel,                         action : Na__Link__FetchSnapshot, hint : Na__Link__CONFIG.SnapTip }
            ];
        });
        Na__Link__State.MenuAdded = true;
        return true;
    }

    function Na__Link__Init() {
        Na__Link__BuildButton();
        Na__Link__AddMenuItem();
        return Na__Link__State.Built;
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Public API and Start
// -----------------------------------------------------------------------------

    Link.receivePart = Na__Link__ReceivePart;
    Link.fetch         = Na__Link__Fetch;
    Link.fetchSnapshot = Na__Link__FetchSnapshot;
    Link.mimeOf      = Na__Link__MimeOf;
    Link.init        = Na__Link__Init;

    function Na__Link__Start() {
        const boot = NS.Boot;
        if (boot && typeof boot.onReady === 'function') {                           // <-- After CAPTURE's onReady (its script loads first), so the button follows its two
            boot.onReady(Na__Link__Init);
            return;
        }
        let tries = 0;
        (function Na__Retry() {
            Na__Link__Init();
            if ((!Na__Link__State.Built || !Na__Link__State.MenuAdded) && ++tries < Na__Link__CONFIG.InitRetries) setTimeout(Na__Retry, 100);
        })();
    }

    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', Na__Link__Start);
    else Na__Link__Start();

// endregion -------------------------------------------------------------------

})();
