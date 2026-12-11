// =============================================================================
// NA SKETCHUP NOTEPAD - AGENT CAPTURE - BUTTONS
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__AgentCapture__Buttons__.js
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : The Capture Camera and Copy Object for Agents buttons on the
//              Notes toolbar (shown as Camera and Objects with the cards'
//              icons, 1.0.6), and the same two actions in the app's own
//              right-click menu
//
// DESCRIPTION:
// - Adam, 10-Dec-2026: the camera "and or scene name and details as an agent
//   readable codeblock", and the selected objects' SketchUp data (1.0.4), both
//   pasted "to the last cursor location in the notepad".
// - A click asks Ruby (Na__Notepad__Capture__Camera / __Object); Ruby answers
//   through Na__Notepad.Capture.onResult({ ok, kind, text, message }) and the
//   text goes in at the editor's LAST caret as its own block
//   (Editor.insertAtCaret(text, { block: true })).
// - The buttons go in #Na__Notepad__Toolbar__Notes before everything CORE put
//   there, so Save Notes stays on the right. A mousedown on them never takes
//   the focus from the editor.
// - Every collaborator (Editor, Bridge, Status, ContextMenu) is looked up when
//   it is used, never at load, so the script order in the page does not matter.
//
// =============================================================================

(function () {
    'use strict';

    const Na__NS      = window.Na__Notepad = window.Na__Notepad || {};
    const Na__Capture = Na__NS.Capture     = Na__NS.Capture     || {};

    // -------------------------------------------------------------------------
    // REGION | Constants
    // -------------------------------------------------------------------------

    const Na__Capture__IDS = Object.freeze({
        Toolbar    : 'Na__Notepad__Toolbar__Notes',                                 // <-- CORE's toolbar
        Group      : 'Na__Notepad__Capture__Buttons',
        Camera     : 'Na__Notepad__Capture__CameraButton',
        Object     : 'Na__Notepad__Capture__ObjectButton'
    });

    // Label: the menu item and the screen reader's name. Short: the button's one word (Adam, 11-Dec-2026: the long
    // labels were "super awkward"). Icon: the card each one puts in the note, drawn at the tiles' weight (1.0.8).
    const Na__Capture__ACTIONS = Object.freeze({
        camera : { Callback : 'Na__Notepad__Capture__Camera', Label : 'Capture Camera',         Short : 'Camera',  Icon : 'Na__SketchUpNotepad__Icon__ButtonCamera__.svg',  Tip : 'Put the camera and scene, as an agent-readable block, at the cursor' },
        object : { Callback : 'Na__Notepad__Capture__Object', Label : 'Copy Object for Agents', Short : 'Objects', Icon : 'Na__SketchUpNotepad__Icon__ButtonObjects__.svg', Tip : 'Put the selected objects\' ids, tags, sizes and origins at the cursor' }
    });
    const Na__Capture__ICON_FOLDER    = '01__AppAssets__SketchUpNotepad/';          // <-- From the page, as the cards' icons

    const Na__Capture__BUTTON_CLASS   = 'na-notepad__button na-notepad__button--tile Na__Notepad__Capture__Button';  // <-- CORE's tile (1.0.8), as Save's
    const Na__Capture__MENU_SECTION   = 'capture';
    const Na__Capture__MENU_ORDER     = 30;                                         // <-- SPELL's order: spelling 10, editing 20, CAPTURE 30, IMAGES 40
    const Na__Capture__BUSY_TIMEOUT_MS = 15000;                                     // <-- Unlocks a button if Ruby never answers
    const Na__Capture__INIT_RETRIES   = 30;                                         // <-- 30 x 100 ms for CORE's toolbar

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | State
    // -------------------------------------------------------------------------

    const Na__State = {
        Built       : false,
        MenuAdded   : false,
        Busy        : { camera : null, object : null }                              // <-- Timeout handle while waiting on Ruby
    };

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Public API
    // -------------------------------------------------------------------------

    // FUNCTION | Ask Ruby for a Capture ('camera' or 'object')
    // ------------------------------------------------------------
    Na__Capture.request = function (kind) {
        const action = Na__Capture__ACTIONS[kind];
        if (!action) return false;
        if (Na__State.Busy[kind]) return false;                                     // <-- One request at a time per kind

        Na__SetBusy(kind, true);
        try {
            Na__Call(action.Callback, { kind: kind });
        } catch (error) {
            Na__SetBusy(kind, false);
            Na__Tell(action.Label + ' could not reach SketchUp: ' + error.message, 'error');
            return false;
        }
        return true;
    };
    // ---------------------------------------------------------------

    // FUNCTION | Ruby's Answer: Insert at the Last Caret
    // ------------------------------------------------------------
    Na__Capture.onResult = function (result) {
        const answer = (typeof result === 'string') ? JSON.parse(result) : (result || {});
        if (answer.kind) Na__SetBusy(answer.kind, false);
        else { Na__SetBusy('camera', false); Na__SetBusy('object', false); }

        if (!answer.ok || !answer.text) {
            Na__Tell(answer.message || 'Nothing to insert.', 'error');
            return false;
        }

        const editor = Na__NS.Editor;
        if (!editor || typeof editor.insertAtCaret !== 'function') {
            Na__Tell('The editor is not ready: nothing was inserted.', 'error');
            return false;
        }
        editor.insertAtCaret(answer.text, { block: true });
        Na__Tell(answer.message || 'Inserted.', 'info');
        return true;
    };
    // ---------------------------------------------------------------

    // FUNCTION | Build the Buttons and Menu Items (safe to call again)
    // ------------------------------------------------------------
    Na__Capture.init = function () {
        Na__BuildButtons();
        Na__AddMenuItems();
        return Na__State.Built;
    };
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Buttons and Menu
    // -------------------------------------------------------------------------

    // FUNCTION | Two Buttons at the Left of the Notes Toolbar
    // ------------------------------------------------------------
    function Na__BuildButtons() {
        if (Na__State.Built) return true;
        const toolbar = document.getElementById(Na__Capture__IDS.Toolbar);
        if (!toolbar) return false;

        const group = document.createElement('div');
        group.id        = Na__Capture__IDS.Group;
        group.className = 'Na__Notepad__Capture__Buttons';
        group.appendChild(Na__MakeButton('camera', Na__Capture__IDS.Camera));
        group.appendChild(Na__MakeButton('object', Na__Capture__IDS.Object));
        toolbar.insertBefore(group, toolbar.firstChild);                            // <-- Before Save Notes in the DOM too; its order 99 keeps it right
        Na__State.Built = true;
        return true;
    }
    // ---------------------------------------------------------------

    function Na__MakeButton(kind, id) {
        const action = Na__Capture__ACTIONS[kind];
        const button = document.createElement('button');
        button.type        = 'button';
        button.id          = id;
        button.className   = Na__Capture__BUTTON_CLASS;
        button.title       = action.Label + '. ' + action.Tip;                  // <-- The tooltip keeps the full name
        button.setAttribute('aria-label', action.Label);
        const icon = document.createElement('img');
        icon.className = 'na-notepad__button-icon';
        icon.src       = Na__Capture__ICON_FOLDER + action.Icon;
        icon.alt       = '';
        const label = document.createElement('span');
        label.className   = 'na-notepad__button-label';
        label.textContent = action.Short;
        button.appendChild(icon);
        button.appendChild(label);
        button.addEventListener('mousedown', function (event) { event.preventDefault(); });   // <-- Keep the editor's caret and focus
        button.addEventListener('click', function () { Na__Capture.request(kind); });
        return button;
    }

    // FUNCTION | The Same Two Actions in the App's Right-Click Menu
    // ------------------------------------------------------------
    function Na__AddMenuItems() {
        if (Na__State.MenuAdded) return true;
        const menu = Na__NS.ContextMenu;
        if (!menu || typeof menu.register !== 'function') return false;

        menu.register(Na__Capture__MENU_SECTION, Na__Capture__MENU_ORDER, function (ctx) {
            if (!ctx || ctx.where !== 'editor') return [];                          // <-- Only in the editor: the insert goes into the note
            return ['camera', 'object'].map(function (kind) {
                return {
                    label   : Na__Capture__ACTIONS[kind].Label,
                    action  : function () { Na__Capture.request(kind); },
                    enabled : !Na__State.Busy[kind],
                    hint    : Na__Capture__ACTIONS[kind].Tip
                };
            });
        });
        Na__State.MenuAdded = true;
        return true;
    }
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Helpers
    // -------------------------------------------------------------------------

    function Na__SetBusy(kind, busy) {
        if (!(kind in Na__State.Busy)) return;
        if (Na__State.Busy[kind]) clearTimeout(Na__State.Busy[kind]);
        Na__State.Busy[kind] = busy ? setTimeout(function () {
            Na__State.Busy[kind] = null;
            Na__SetButtonEnabled(kind, true);
            Na__Tell(Na__Capture__ACTIONS[kind].Label + ': SketchUp did not answer.', 'error');
        }, Na__Capture__BUSY_TIMEOUT_MS) : null;
        Na__SetButtonEnabled(kind, !busy);
    }

    function Na__SetButtonEnabled(kind, enabled) {
        const button = document.getElementById(kind === 'camera' ? Na__Capture__IDS.Camera : Na__Capture__IDS.Object);
        if (button) button.disabled = !enabled;
    }

    // Through CORE's Bridge when there, else straight to SketchUp (same shape).
    function Na__Call(callbackName, payload) {
        const bridge = Na__NS.Bridge;
        if (bridge && typeof bridge.call === 'function') return bridge.call(callbackName, payload);
        if (!window.sketchup || typeof window.sketchup[callbackName] !== 'function') throw new Error('no bridge for ' + callbackName);
        return window.sketchup[callbackName](JSON.stringify(payload));
    }

    function Na__Tell(message, kind) {
        const status = Na__NS.Status;
        if (status && typeof status.show === 'function') status.show(message, { kind: kind || 'info' });
        else if (window.console) console.log('[Capture] ' + message);
    }

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Start (CORE's Boot when there, else retry for the toolbar)
    // -------------------------------------------------------------------------

    function Na__Start() {
        const boot = Na__NS.Boot;
        if (boot && typeof boot.onReady === 'function') {
            boot.onReady(Na__Capture.init);
            return;
        }
        let tries = 0;
        (function Na__Retry() {
            Na__Capture.init();
            if ((!Na__State.Built || !Na__State.MenuAdded) && ++tries < Na__Capture__INIT_RETRIES) setTimeout(Na__Retry, 100);
        })();
    }

    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', Na__Start);
    else Na__Start();

    // endregion ---------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
