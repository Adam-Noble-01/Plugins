// =============================================================================
// NA SKETCHUP NOTEPAD - CORE EDITOR - BRIDGE, STATUS AND BOOT
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__Editor__Bridge__.js
// NAMESPACE  : window.Na__Notepad.Bridge, .Status, .Boot
// MODULE     : Bridge
// AUTHOR     : Noble Architecture
// PURPOSE    : The page's one road to Ruby (Bridge), its one status line
//              (Status), and the start-up that loads every system's files
//              in order and starts them once the editor exists (Boot)
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - BRIDGE: Na__Notepad.Bridge.call(name, payload) JSON-stringifies the payload
//   and calls window.sketchup[name]. The callbacks can bind a moment after the
//   page loads (note 15), so a missing callback is retried 8 times at 100 ms
//   before the status line names the fix (close the notepad, Reload, reopen).
//   It returns a Promise of true (sent) or false (never reached Ruby).
// - STATUS: one quiet line in the footer; info clears itself, errors stay longer.
// - BOOT: CORE's own scripts are static tags in the HTML. Every system's CSS
//   and JS is listed in the HTML's manifest (window.Na__Notepad__Manifest) and
//   loaded here IN ORDER; a missing file is skipped quietly and recorded in
//   Boot.failed, so a system not built yet never breaks the page. Then each
//   Boot.onReady(fn) runs, then sketchup.Na__Notepad__Core__Ready tells Ruby
//   the page is ready, and Ruby answers with the notes and each system's
//   on_dialog_ready (contract 4.2).
// - DEV TESTS: open the HTML with ?devtest=1 in headless Edge or the browser
//   pane. Boot then loads 96__DevTests\...StubBridge__.js and each system's own
//   ...Stubs__<System>__.js first, which stand in for SketchUp.
// - NO fetch / XHR of file:// URLs: Chromium refuses them from a file:// page.
//   Data a system needs from disk comes wrapped in a .js file or through Ruby.
//
// RUBY CALLBACKS : Na__Notepad__Core__Ready (payload { version })
// WINDOW GLOBALS : Na__Notepad.Bridge, Na__Notepad.Status, Na__Notepad.Boot
//
// =============================================================================

(function () {
    'use strict';

    window.Na__Notepad = window.Na__Notepad || {};

// -----------------------------------------------------------------------------
// REGION | Constants and State
// -----------------------------------------------------------------------------

    const Na__Bridge__RETRY_COUNT    = 8;                                           // <-- Note 15: callbacks may bind after DOMContentLoaded
    const Na__Bridge__RETRY_MS       = 100;
    const Na__Status__INFO_MS        = 6000;                                        // <-- An info line clears itself
    const Na__Status__ERROR_MS       = 15000;                                       // <-- An error stays long enough to read
    const Na__Boot__READY_CALLBACK   = 'Na__Notepad__Core__Ready';

    const Na__Boot__State = {
        Started    : false,
        Ready      : false,
        Subscribers: [],
        Loaded     : [],
        Failed     : []
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Status Line
// -----------------------------------------------------------------------------

    let Na__Status__Timer = null;

    // FUNCTION | Show One Status Message in the Footer
    // ------------------------------------------------------------
    // @param {string} message
    // @param {{kind: 'info'|'error', sticky: boolean}} options
    // ------------------------------------------------------------
    function Na__Status__Show(message, options) {
        const o    = options || {};
        const kind = o.kind === 'error' ? 'error' : 'info';
        const line = document.getElementById('Na__Notepad__Status__Message');
        if (kind === 'error') console.warn('[Na Notepad] ' + message);
        if (!line) return;
        line.textContent = String(message == null ? '' : message);
        line.setAttribute('data-na-kind', kind);
        line.title       = line.textContent;                                        // <-- A long path is cut by the footer: the hover shows it whole
        if (Na__Status__Timer) clearTimeout(Na__Status__Timer);
        Na__Status__Timer = null;
        if (!o.sticky) {
            Na__Status__Timer = setTimeout(function () {
                line.textContent = '';
                line.removeAttribute('data-na-kind');
                line.title = '';
            }, kind === 'error' ? Na__Status__ERROR_MS : Na__Status__INFO_MS);
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Clear the Status Line
    // ------------------------------------------------------------
    function Na__Status__Clear() {
        Na__Status__Show('', { sticky : true });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Bridge to Ruby
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Is the Ruby Callback Bound?
    // ------------------------------------------------------------
    function Na__Bridge__Has(name) {
        return typeof window.sketchup === 'object' && window.sketchup !== null && typeof window.sketchup[name] === 'function';
    }
    // ------------------------------------------------------------


    // FUNCTION | Call a Ruby Callback With a JSON Payload
    // ------------------------------------------------------------
    // @param  {string} name     A Ruby callback, Na__Notepad__<System>__<Action>
    // @param  {Object} payload  Any JSON-able value (undefined sends {})
    // @return {Promise<boolean>} true when it reached Ruby
    // ------------------------------------------------------------
    function Na__Bridge__Call(name, payload) {
        const json = JSON.stringify(payload === undefined ? {} : payload);
        return new Promise(function (resolve) {
            let tries = 0;
            (function attempt() {
                if (Na__Bridge__Has(name)) {
                    try {
                        window.sketchup[name](json);
                        resolve(true);
                    } catch (error) {
                        Na__Status__Show('Could not reach SketchUp (' + name + '): ' + error.message, { kind : 'error' });
                        resolve(false);
                    }
                    return;
                }
                tries += 1;
                if (tries > Na__Bridge__RETRY_COUNT) {
                    Na__Status__Show('SketchUp does not know ' + name + ' yet: close the notepad, Reload Plugin Data, then reopen it.', { kind : 'error' });
                    resolve(false);
                    return;
                }
                setTimeout(attempt, Na__Bridge__RETRY_MS);
            })();
        });
    }
    // ------------------------------------------------------------


    // FUNCTION | Call a Ruby Callback Now, or Not at All (Page Closing)
    // ------------------------------------------------------------
    // Used while the page unloads, when a retry timer would never run.
    // ------------------------------------------------------------
    function Na__Bridge__CallNow(name, payload) {
        if (!Na__Bridge__Has(name)) return false;
        try {
            window.sketchup[name](JSON.stringify(payload === undefined ? {} : payload));
            return true;
        } catch (error) {
            return false;
        }
    }
    // ------------------------------------------------------------


    // FUNCTION | Read a Payload Ruby Sent (Object, or JSON Text)
    // ------------------------------------------------------------
    function Na__Bridge__Parse(value) {
        if (typeof value !== 'string') return value == null ? {} : value;
        try { return JSON.parse(value); } catch (error) { return {}; }
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Boot: Load Every System's Files, Then Start Them
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | The Modules Root as a URL (the HTML Lives There)
    // ------------------------------------------------------------
    function Na__Boot__RootUrl() {
        const href = String(window.location.href).split('#')[0].split('?')[0];
        return href.slice(0, href.lastIndexOf('/') + 1);
    }
    // ------------------------------------------------------------


    // FUNCTION | A File Below the Modules Root as a URL
    // ------------------------------------------------------------
    // @param {string} relativePath  Such as '04__Lib__ThirdParty__VersionLocked/03__Vendor__Marked__v18.3.0/marked.umd.js'
    // ------------------------------------------------------------
    function Na__Boot__AssetUrl(relativePath) {
        return Na__Boot__RootUrl() + String(relativePath).replace(/\\/g, '/').split('/').map(encodeURIComponent).join('/');
    }
    // ------------------------------------------------------------


    // FUNCTION | Load One Script; Never Rejects
    // ------------------------------------------------------------
    // @return {Promise<boolean>} true when it loaded, false when missing or broken
    // ------------------------------------------------------------
    function Na__Boot__LoadScript(relativePath) {
        return new Promise(function (resolve) {
            const tag   = document.createElement('script');
            tag.src     = Na__Boot__AssetUrl(relativePath);
            tag.async   = false;
            tag.onload  = function () { Na__Boot__State.Loaded.push(relativePath); resolve(true); };
            tag.onerror = function () { Na__Boot__State.Failed.push(relativePath); tag.remove(); resolve(false); };
            document.head.appendChild(tag);
        });
    }
    // ------------------------------------------------------------


    // FUNCTION | Load One Stylesheet; Never Rejects
    // ------------------------------------------------------------
    function Na__Boot__LoadStyle(relativePath) {
        return new Promise(function (resolve) {
            const tag   = document.createElement('link');
            tag.rel     = 'stylesheet';
            tag.href    = Na__Boot__AssetUrl(relativePath);
            tag.onload  = function () { Na__Boot__State.Loaded.push(relativePath); resolve(true); };
            tag.onerror = function () { Na__Boot__State.Failed.push(relativePath); tag.remove(); resolve(false); };
            document.head.appendChild(tag);
        });
    }
    // ------------------------------------------------------------


    // FUNCTION | Run a Function Once Every System's Files Have Loaded
    // ------------------------------------------------------------
    // A system calls this at the top of its own file. If the page is already
    // ready (a file loaded late), the function runs at once.
    // ------------------------------------------------------------
    function Na__Boot__OnReady(fn) {
        if (typeof fn !== 'function') return;
        if (Na__Boot__State.Ready) { Na__Boot__RunOne(fn); return; }
        Na__Boot__State.Subscribers.push(fn);
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Run One Start Function, Never Letting It Stop the Rest
    // ------------------------------------------------------------
    function Na__Boot__RunOne(fn) {
        try { fn(); }
        catch (error) {
            console.error('[Na Notepad] A system failed to start:', error);
            Na__Status__Show('A notepad feature failed to start: ' + error.message, { kind : 'error' });
        }
    }
    // ------------------------------------------------------------


    // HELPER FUNCTION | Load a List in Order, Styles First
    // ------------------------------------------------------------
    async function Na__Boot__LoadList(styles, scripts) {
        await Promise.all((styles || []).map(Na__Boot__LoadStyle));                    // <-- Order does not matter for scoped sheets
        for (const path of (scripts || [])) await Na__Boot__LoadScript(path);          // <-- Order matters: vendors before their systems
    }
    // ------------------------------------------------------------


    // FUNCTION | Start the Page (Called Once by the HTML)
    // ------------------------------------------------------------
    // @param {function} startCore  Builds the editor and tabs before any system loads
    // ------------------------------------------------------------
    async function Na__Boot__Start(startCore) {
        if (Na__Boot__State.Started) return;
        Na__Boot__State.Started = true;
        const manifest = window.Na__Notepad__Manifest || {};
        const devTest  = /[?&]devtest=1\b/.test(String(window.location.search));
        if (devTest) await Na__Boot__LoadList([], manifest.DevTestScripts);            // <-- The stub bridge stands in for SketchUp
        Na__Boot__RunOne(startCore);
        await Na__Boot__LoadList(manifest.SystemStyles, manifest.SystemScripts);
        Na__Boot__State.Ready = true;
        Na__Boot__State.Subscribers.splice(0).forEach(Na__Boot__RunOne);
        document.documentElement.setAttribute('data-na-boot', 'ready');                 // <-- Headless checks wait for this
        Na__Bridge__Call(Na__Boot__READY_CALLBACK, { version : manifest.Version || '' });
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    window.Na__Notepad.Bridge = {
        call    : Na__Bridge__Call,
        callNow : Na__Bridge__CallNow,
        has     : Na__Bridge__Has,
        parse   : Na__Bridge__Parse
    };

    window.Na__Notepad.Status = {
        show  : Na__Status__Show,
        clear : Na__Status__Clear
    };

    window.Na__Notepad.Boot = {
        onReady    : Na__Boot__OnReady,
        start      : Na__Boot__Start,
        loadScript : Na__Boot__LoadScript,
        loadStyle  : Na__Boot__LoadStyle,
        assetUrl   : Na__Boot__AssetUrl,
        get isReady() { return Na__Boot__State.Ready; },
        get loaded()  { return Na__Boot__State.Loaded.slice(); },
        get failed()  { return Na__Boot__State.Failed.slice(); }
    };

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
