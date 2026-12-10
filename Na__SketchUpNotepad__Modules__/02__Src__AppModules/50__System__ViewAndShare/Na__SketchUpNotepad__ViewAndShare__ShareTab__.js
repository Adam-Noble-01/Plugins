// =============================================================================
// NA SKETCHUP NOTEPAD - VIEW AND SHARE TAB
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__ViewAndShare__ShareTab__.js
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : The third tab, "View & Share": the note rendered read-only with
//              its images and formatting, plus Copy All and Bake to PDF.
//
// DESCRIPTION:
// - Fills #Na__Notepad__Panel__Share (CORE builds the empty panel).
// - Renders with Na__Notepad.Markdown.render, images resolved through
//   Na__Notepad.Images.resolveUrl. For the PDF, an image the manifest has no
//   cache file for is sent as file:///Na__NotepadImage/<id>, a sentinel that
//   passes MARKDOWN's URL check; Ruby swaps it for a rebuilt cache file.
// - Links are MARKDOWN's: its capture listener sends them to the system browser.
// - Copy All sends the text with {{Image-01}} placeholders and the ordered
//   image ids to Ruby, which puts each image on the clipboard in turn and the
//   text last (Windows clipboard history then holds them all, in order).
// - Bake to PDF sends the rendered body to Ruby, which prints it with Edge.
// - Every collaborator is looked up when it is used, never at load, so the
//   script order in the page does not matter.
//
// =============================================================================

(function () {
    'use strict';

    const Na__NS    = window.Na__Notepad = window.Na__Notepad || {};
    const Na__Share = Na__NS.Share       = Na__NS.Share       || {};

    // -------------------------------------------------------------------------
    // REGION | Constants
    // -------------------------------------------------------------------------

    const Na__Share__IDS = Object.freeze({
        Panel      : 'Na__Notepad__Panel__Share',                                   // <-- CORE's empty panel
        Bar        : 'Na__Notepad__Share__Bar',
        CopyAll    : 'Na__Notepad__Share__CopyAll',
        BakePdf    : 'Na__Notepad__Share__BakePdf',
        Status     : 'Na__Notepad__Share__Status',
        View       : 'Na__Notepad__Share__View'
    });

    const Na__Share__CALLBACKS = Object.freeze({
        CopyAll    : 'Na__Notepad__Share__CopyAll',                                 // <-- Ruby: images one by one, text last
        BakePdf    : 'Na__Notepad__Share__BakePdf'                                  // <-- Ruby: Edge prints the PDF
    });

    const Na__Share__IMAGE_SENTINEL     = 'file:///Na__NotepadImage/';            // <-- Ruby rewrites these for the PDF
    const Na__Share__RENDER_DEBOUNCE_MS = 300;                                      // <-- Typing never re-renders per key
    const Na__Share__BUSY_TIMEOUT_MS    = 120000;                                   // <-- Unlocks the buttons if Ruby never answers
    const Na__Share__INIT_RETRIES       = 20;                                       // <-- 20 x 100 ms for CORE's panel and tabs

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | State
    // -------------------------------------------------------------------------

    const Na__State = {
        Built        : false,
        Hooked       : false,
        Dirty        : true,                                                        // <-- The note changed since the last render
        RenderTimer  : null,
        Busy         : { copyAll: false, pdf: false },
        BusyTimers   : { copyAll: null,  pdf: null }
    };

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Helpers
    // -------------------------------------------------------------------------

    // FUNCTION | Escape HTML (the fallback when MARKDOWN is not loaded)
    // ------------------------------------------------------------
    function Na__EscapeHtml(text) {
        return String(text == null ? '' : text)
            .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
    }
    // ---------------------------------------------------------------

    // FUNCTION | Note Text, From CORE's Editor
    // ------------------------------------------------------------
    function Na__GetNoteText() {
        const editor = Na__NS.Editor;
        if (editor && typeof editor.getText === 'function') return String(editor.getText() || '');
        return '';
    }
    // ---------------------------------------------------------------

    // FUNCTION | Resolve an Image Id to a URL (null when not cached)
    // ------------------------------------------------------------
    function Na__ResolveImage(id) {
        const images = Na__NS.Images;
        if (!images || typeof images.resolveUrl !== 'function') return null;
        try { return images.resolveUrl(id) || null; } catch (e) { return null; }
    }
    // ---------------------------------------------------------------

    // FUNCTION | Resolve for the PDF: the Sentinel When Not Cached
    // ------------------------------------------------------------
    function Na__ResolveImageForBake(id) {
        return Na__ResolveImage(id) || (Na__Share__IMAGE_SENTINEL + id);            // <-- Ruby rebuilds these from the model
    }
    // ---------------------------------------------------------------

    // FUNCTION | Render the Note to Safe HTML
    // ------------------------------------------------------------
    function Na__RenderHtml(text, resolver) {
        const markdown = Na__NS.Markdown;
        if (markdown && typeof markdown.render === 'function') {
            try {
                return markdown.render(text, { resolveImage: resolver || Na__ResolveImage });
            } catch (e) {
                Na__ShowStatus('Rendering failed: ' + e.message, 'error');
            }
        }
        return '<pre class="Na__Notepad__Share__Plain">' + Na__EscapeHtml(text) + '</pre>';
    }
    // ---------------------------------------------------------------

    // FUNCTION | Text With {{Image-NN}} Placeholders, and the Ordered Images
    // ------------------------------------------------------------
    function Na__ExtractImages(text) {
        const markdown = Na__NS.Markdown;
        if (markdown && typeof markdown.extractImages === 'function') {
            const result = markdown.extractImages(text) || {};
            return { text: String(result.text || ''), images: Array.isArray(result.images) ? result.images : [] };
        }
        return { text: text, images: [] };                                         // <-- Without MARKDOWN: the text alone
    }
    // ---------------------------------------------------------------

    // FUNCTION | Is the Share Panel Showing
    // ------------------------------------------------------------
    function Na__IsPanelVisible() {
        const panel = document.getElementById(Na__Share__IDS.Panel);
        return !!(panel && !panel.hidden && panel.offsetParent !== null);
    }
    // ---------------------------------------------------------------

    // FUNCTION | Show a Status, in the Tab and Through CORE
    // ------------------------------------------------------------
    function Na__ShowStatus(message, kind) {
        const el = document.getElementById(Na__Share__IDS.Status);
        if (el) {
            el.textContent = message || '';
            el.title       = message || '';
            el.className   = 'Na__Notepad__Share__Status' + (kind === 'error' ? ' Na__Notepad__Share__Status--Error' : '');
        }
        const status = Na__NS.Status;
        if (status && typeof status.show === 'function' && message) {
            try { status.show(message, { kind: kind === 'error' ? 'error' : 'info' }); } catch (e) { /* status line only */ }
        }
    }
    // ---------------------------------------------------------------

    // FUNCTION | Send to Ruby, Reporting Whether It Arrived
    // ------------------------------------------------------------
    function Na__SendToRuby(callbackName, payload) {
        const bridge = Na__NS.Bridge;
        if (bridge && typeof bridge.call === 'function') {
            bridge.call(callbackName, payload);
            return true;
        }
        if (window.sketchup && typeof window.sketchup[callbackName] === 'function') {
            window.sketchup[callbackName](JSON.stringify(payload));                  // <-- Same shape as CORE's Bridge
            return true;
        }
        return false;
    }
    // ---------------------------------------------------------------

    // FUNCTION | Lock or Free One Action's Button
    // ------------------------------------------------------------
    function Na__SetBusy(action, busy) {
        Na__State.Busy[action] = !!busy;
        const buttonId = action === 'pdf' ? Na__Share__IDS.BakePdf : Na__Share__IDS.CopyAll;
        const button   = document.getElementById(buttonId);
        if (button) button.disabled = !!busy;
        if (Na__State.BusyTimers[action]) { clearTimeout(Na__State.BusyTimers[action]); Na__State.BusyTimers[action] = null; }
        if (busy) {
            Na__State.BusyTimers[action] = setTimeout(function () {                // <-- Never leaves a button locked
                Na__State.BusyTimers[action] = null;
                if (Na__State.Busy[action]) {
                    Na__SetBusy(action, false);
                    Na__ShowStatus('No answer from SketchUp. Try again, or reload the plugin.', 'error');
                }
            }, Na__Share__BUSY_TIMEOUT_MS);
        }
    }
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Building the Tab
    // -------------------------------------------------------------------------

    // FUNCTION | Build the Bar and the Rendered View Inside CORE's Panel
    // ------------------------------------------------------------
    function Na__BuildPanel() {
        if (Na__State.Built) return true;
        const panel = document.getElementById(Na__Share__IDS.Panel);
        if (!panel) return false;

        panel.classList.add('Na__Notepad__Share__Panel');
        panel.innerHTML =
            '<div class="Na__Notepad__Share__Bar" id="' + Na__Share__IDS.Bar + '">' +
                '<button type="button" class="na-notepad__button Na__Notepad__Share__Button" id="' + Na__Share__IDS.CopyAll + '"' +
                    ' title="Copies each image to the clipboard in order, then the text with {{Image-01}} markers (paste them from Win+V)">Copy All</button>' +
                '<button type="button" class="na-notepad__button Na__Notepad__Share__Button" id="' + Na__Share__IDS.BakePdf + '"' +
                    ' title="Bakes the note and its images into one PDF and copies its path">Bake to PDF</button>' +
                '<div class="Na__Notepad__Share__Status" id="' + Na__Share__IDS.Status + '"></div>' +
            '</div>' +
            '<div class="Na__Notepad__Share__View Na__Notepad__Rendered" id="' + Na__Share__IDS.View + '"></div>';

        document.getElementById(Na__Share__IDS.CopyAll).addEventListener('click', Na__Share.copyAll);
        document.getElementById(Na__Share__IDS.BakePdf).addEventListener('click', Na__Share.bakePdf);
        Na__State.Built = true;
        return true;
    }
    // ---------------------------------------------------------------

    // FUNCTION | Hook CORE's Tabs and Editor (once)
    // ------------------------------------------------------------
    function Na__HookCore() {
        if (Na__State.Hooked) return true;
        const tabs   = Na__NS.Tabs;
        const editor = Na__NS.Editor;
        if (!tabs || typeof tabs.onShow !== 'function') return false;

        tabs.onShow('share', function () { Na__Share.render(); });
        if (editor && typeof editor.onChange === 'function') {
            editor.onChange(function () {
                Na__State.Dirty = true;
                if (!Na__IsPanelVisible()) return;                                  // <-- Rendered on the next show instead
                if (Na__State.RenderTimer) clearTimeout(Na__State.RenderTimer);
                Na__State.RenderTimer = setTimeout(Na__Share.render, Na__Share__RENDER_DEBOUNCE_MS);
            });
        }
        const images = Na__NS.Images;
        if (images && typeof images.onManifest === 'function') {
            images.onManifest(function () {                                         // <-- New cache files: re-resolve the images
                Na__State.Dirty = true;
                if (Na__IsPanelVisible()) Na__Share.render();
            });
        }
        Na__State.Hooked = true;
        return true;
    }
    // ---------------------------------------------------------------

    // FUNCTION | Start: Wait Briefly for CORE's Panel and Tabs
    // ------------------------------------------------------------
    function Na__Init(attempt) {
        const built  = Na__BuildPanel();
        const hooked = Na__HookCore();
        if ((built && hooked) || attempt >= Na__Share__INIT_RETRIES) {
            if (!built)  console.warn('[Na__Notepad.Share] No #' + Na__Share__IDS.Panel + ' in the page');
            if (!hooked) console.warn('[Na__Notepad.Share] Na__Notepad.Tabs.onShow not found: rendering on demand only');
            if (built && Na__IsPanelVisible()) Na__Share.render();
            return;
        }
        setTimeout(function () { Na__Init(attempt + 1); }, 100);
    }
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Public Actions
    // -------------------------------------------------------------------------

    // FUNCTION | Render the Note Into the View
    // ------------------------------------------------------------
    Na__Share.render = function () {
        if (Na__State.RenderTimer) { clearTimeout(Na__State.RenderTimer); Na__State.RenderTimer = null; }
        if (!Na__BuildPanel()) return;
        const view = document.getElementById(Na__Share__IDS.View);
        const text = Na__GetNoteText();
        view.innerHTML = text.trim()
            ? Na__RenderHtml(text)
            : '<p class="Na__Notepad__Share__Empty">The note is empty. Write in the Notes tab and it shows here, formatted.</p>';
        Na__State.Dirty = false;
    };
    // ---------------------------------------------------------------

    // FUNCTION | Copy All: Images One by One, Then the Text
    // ------------------------------------------------------------
    Na__Share.copyAll = function () {
        if (Na__State.Busy.copyAll) return;
        const text = Na__GetNoteText();
        if (!text.trim()) { Na__ShowStatus('Nothing to copy: the note is empty.', 'error'); return; }

        const extracted = Na__ExtractImages(text);
        const payload   = {
            text   : extracted.text,
            images : extracted.images.map(function (img) {
                return { n: img.n, label: img.label, id: img.id };
            })
        };
        Na__SetBusy('copyAll', true);
        Na__ShowStatus('Copying ' + payload.images.length + ' image(s) then the text...', 'info');
        if (!Na__SendToRuby(Na__Share__CALLBACKS.CopyAll, payload)) {
            Na__SetBusy('copyAll', false);
            Na__ShowStatus('Copy All needs the new plugin code: reload the plugin or restart SketchUp.', 'error');
        }
    };
    // ---------------------------------------------------------------

    // FUNCTION | Bake to PDF
    // ------------------------------------------------------------
    Na__Share.bakePdf = function () {
        if (Na__State.Busy.pdf) return;
        const text = Na__GetNoteText();
        if (!text.trim()) { Na__ShowStatus('Nothing to bake: the note is empty.', 'error'); return; }

        const extracted = Na__ExtractImages(text);
        const payload   = {
            bodyHtml : Na__RenderHtml(text, Na__ResolveImageForBake),
            imageIds : extracted.images.map(function (img) { return img.id; })
        };
        Na__SetBusy('pdf', true);
        Na__ShowStatus('Baking the PDF...', 'info');
        if (!Na__SendToRuby(Na__Share__CALLBACKS.BakePdf, payload)) {
            Na__SetBusy('pdf', false);
            Na__ShowStatus('Bake to PDF needs the new plugin code: reload the plugin or restart SketchUp.', 'error');
        }
    };
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Ruby to JS
    // -------------------------------------------------------------------------

    // FUNCTION | A Status From Ruby: { action, message, kind, busy, path }
    // ------------------------------------------------------------
    Na__Share.onStatus = function (data) {
        const info = (typeof data === 'string') ? JSON.parse(data) : (data || {});
        if (info.action === 'copyAll' || info.action === 'pdf') {
            Na__SetBusy(info.action, !!info.busy);
        }
        Na__ShowStatus(info.message || '', info.kind === 'error' ? 'error' : 'info');
    };
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', function () { Na__Init(0); });
    } else {
        Na__Init(0);
    }

})();
