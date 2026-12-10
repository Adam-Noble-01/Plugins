// =============================================================================
// NA SKETCHUP NOTEPAD - CORE EDITOR - TABS
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__Editor__Tabs__.js
// NAMESPACE  : window.Na__Notepad.Tabs
// MODULE     : Tabs
// AUTHOR     : Noble Architecture
// PURPOSE    : The three tabs, Notes, Images and View & Share: one panel
//              shown at a time, and a hook so a system can draw its panel
//              only when it is shown
// CREATED    : 10-Dec-2026
//
// DESCRIPTION:
// - Tab buttons carry data-na-tab="notes|images|share"; panels are
//   #Na__Notepad__Panel__Notes, __Images and __Share (contract 4.1).
// - onShow(name, fn) runs fn each time that tab comes to the front, so the
//   Images and View & Share tabs repaint from the latest note, never a stale one.
// - The notepad always opens on Notes: the note is what Adam opens it for.
//
// WINDOW GLOBALS : Na__Notepad.Tabs.show(name), .onShow(name, fn), .current()
//
// =============================================================================

(function () {
    'use strict';

    window.Na__Notepad = window.Na__Notepad || {};

// -----------------------------------------------------------------------------
// REGION | Constants and State
// -----------------------------------------------------------------------------

    const Na__Tabs__NAMES       = ['notes', 'images', 'share'];
    const Na__Tabs__PANEL_IDS   = {
        notes  : 'Na__Notepad__Panel__Notes',
        images : 'Na__Notepad__Panel__Images',
        share  : 'Na__Notepad__Panel__Share'
    };

    const Na__Tabs__State = {
        Current   : 'notes',
        Listeners : { notes : [], images : [], share : [] }
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Showing a Tab
// -----------------------------------------------------------------------------

    // FUNCTION | Bring One Tab to the Front
    // ------------------------------------------------------------
    // @param {string} name  'notes', 'images' or 'share'
    // ------------------------------------------------------------
    function Na__Tabs__Show(name) {
        if (Na__Tabs__NAMES.indexOf(name) === -1) return;
        Na__Tabs__State.Current = name;
        Na__Tabs__NAMES.forEach(function (tab) {
            const panel  = document.getElementById(Na__Tabs__PANEL_IDS[tab]);
            const button = document.querySelector('[data-na-tab="' + tab + '"]');
            if (panel) panel.hidden = tab !== name;
            if (button) {
                button.classList.toggle('na-notepad__tab--active', tab === name);
                button.setAttribute('aria-selected', tab === name ? 'true' : 'false');
            }
        });
        Na__Tabs__State.Listeners[name].forEach(function (fn) {
            try { fn(name); }
            catch (error) { console.error('[Na Notepad] A tab failed to draw:', error); }
        });
    }
    // ------------------------------------------------------------


    // FUNCTION | Run a Function Each Time a Tab Is Shown
    // ------------------------------------------------------------
    function Na__Tabs__OnShow(name, fn) {
        if (!Na__Tabs__State.Listeners[name] || typeof fn !== 'function') return;
        Na__Tabs__State.Listeners[name].push(fn);
    }
    // ------------------------------------------------------------


    // FUNCTION | Wire the Tab Buttons (Called Once at Start)
    // ------------------------------------------------------------
    function Na__Tabs__Init() {
        document.querySelectorAll('[data-na-tab]').forEach(function (button) {
            button.addEventListener('click', function () { Na__Tabs__Show(button.getAttribute('data-na-tab')); });
        });
        Na__Tabs__Show('notes');                                                     // <-- Always open on the note itself
    }
    // ------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module Exports
// -----------------------------------------------------------------------------

    window.Na__Notepad.Tabs = {
        NAMES   : Na__Tabs__NAMES.slice(),
        show    : Na__Tabs__Show,
        onShow  : Na__Tabs__OnShow,
        init    : Na__Tabs__Init,
        current : function () { return Na__Tabs__State.Current; }
    };

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
