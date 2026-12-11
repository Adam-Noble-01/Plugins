// =============================================================================
// NA SKETCHUP NOTEPAD - TOAST
// =============================================================================
//
// FILE       : Na__SketchUpNotepad__Toast__Main__.js
// MODULE     : Toast (Na__Notepad.Toast)
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : A card in the middle of the Notepad that says a job is running,
//              then that it worked or failed, with an animated house icon
// CREATED    : 11-Dec-2026 (Notepad 1.0.8)
//
// DESCRIPTION:
// - Adam, 11-Dec-2026, on the View & Share bar's long status line: "The
//   confirmation sucks ... create a new toast that pops up reporing the success
//   or failure in the middle of the notepad and the element should animate in
//   and out attractrively and feel modern".
// - show({ key, kind, title, detail, file }): kind 'working' | 'success' |
//   'failure'. One card at a time. The same key changes the card in place (a
//   working card becomes its result: the icon swaps, the text slides up, the
//   card gives a small bump, or a shake for a failure); a new key replaces it.
// - The icons are the vector skill's animated SVGs (ToastWorking loops,
//   ToastSuccess and ToastFailure play once). They are <img> files, so each
//   show gives the src a new ?play= number: a fresh picture, so its animation
//   starts again (the same URL would share one finished animation).
// - Success leaves after 2.8 s, a failure after 7 s; the pointer over the card
//   holds it, a click sends it away. A working card stays until its result
//   (2 minutes at most, then it goes quietly).
// - No prefers-reduced-motion override: Adam's Windows reports "reduce" and he
//   asked for the motion (vector skill, animated-svg.md).
//
// =============================================================================

(function () {
    'use strict';

    const Na__NS    = window.Na__Notepad = window.Na__Notepad || {};
    const Na__Toast = Na__NS.Toast       = Na__NS.Toast       || {};

    // -------------------------------------------------------------------------
    // REGION | Constants
    // -------------------------------------------------------------------------

    const Na__Toast__CONFIG = Object.freeze({
        IconFolder  : '01__AppAssets__SketchUpNotepad/',
        Icons       : Object.freeze({
            working : 'Na__SketchUpNotepad__Icon__ToastWorking__.svg',
            success : 'Na__SketchUpNotepad__Icon__ToastSuccess__.svg',
            failure : 'Na__SketchUpNotepad__Icon__ToastFailure__.svg'
        }),
        StayMs      : Object.freeze({ working: 120000, success: 2800, failure: 7000 }),
        LeaveMs     : 320,                                                         // <-- The CSS leave animation, plus a margin below
        LayerId     : 'Na__Notepad__Toast__Layer'
    });

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | State
    // -------------------------------------------------------------------------

    const Na__State = {
        Card      : null,                                                          // <-- The card on screen, or null
        Key       : '',
        Kind      : '',
        Timer     : null,
        StayUntil : 0,
        Remaining : 0,
        Held      : false,
        Play      : 0                                                              // <-- Counts every icon shown: the ?play= number
    };

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Helpers
    // -------------------------------------------------------------------------

    // FUNCTION | An Icon's URL, New Every Time So Its Animation Starts Again
    // ------------------------------------------------------------
    function Na__IconUrl(kind) {
        const file = Na__Toast__CONFIG.IconFolder + Na__Toast__CONFIG.Icons[kind];
        const boot = Na__NS.Boot;
        const url  = (boot && typeof boot.assetUrl === 'function') ? boot.assetUrl(file) : file;
        Na__State.Play += 1;
        return url + '?play=' + Na__State.Play;
    }
    // ---------------------------------------------------------------

    // FUNCTION | The Layer That Centres the Card Over the Whole Notepad
    // ------------------------------------------------------------
    function Na__Layer() {
        let layer = document.getElementById(Na__Toast__CONFIG.LayerId);
        if (!layer) {
            layer           = document.createElement('div');
            layer.id        = Na__Toast__CONFIG.LayerId;
            layer.className = 'na-toast-layer';
            document.body.appendChild(layer);
        }
        return layer;
    }
    // ---------------------------------------------------------------

    // FUNCTION | Restart a CSS Animation Class on an Element
    // ------------------------------------------------------------
    function Na__Replay(el, className) {
        el.classList.remove(className);
        void el.offsetWidth;                                                       // <-- A reflow, so the same class plays again
        el.classList.add(className);
    }
    // ---------------------------------------------------------------

    // FUNCTION | Put an Icon in the Slot; the Old One Shrinks Away
    // ------------------------------------------------------------
    function Na__SetIcon(card, kind) {
        const slot = card.querySelector('.na-toast__icon-slot');
        slot.querySelectorAll('.na-toast__icon:not(.na-toast__icon--out)').forEach(function (old) {
            old.classList.add('na-toast__icon--out');
            setTimeout(function () { old.remove(); }, 260);
        });
        const img     = document.createElement('img');
        img.className = 'na-toast__icon';
        img.alt       = '';
        img.src       = Na__IconUrl(kind);
        img.setAttribute('data-kind', kind);
        slot.appendChild(img);
    }
    // ---------------------------------------------------------------

    // FUNCTION | Fill the Card's Words
    // ------------------------------------------------------------
    function Na__SetText(card, options) {
        card.querySelector('.na-toast__title').textContent  = String(options.title || '');
        const detail = card.querySelector('.na-toast__detail');
        detail.textContent = String(options.detail || '');
        detail.hidden      = !options.detail;
        const file   = card.querySelector('.na-toast__file');
        file.textContent = String(options.file || '');
        file.title       = String(options.file || '');
        file.hidden      = !options.file;
    }
    // ---------------------------------------------------------------

    // FUNCTION | Start, Hold or Resume the Card's Stay
    // ------------------------------------------------------------
    function Na__Stay(ms) {
        if (Na__State.Timer) { clearTimeout(Na__State.Timer); Na__State.Timer = null; }
        Na__State.Remaining = ms;
        if (Na__State.Held) return;                                                // <-- The pointer is on it: resume on leave
        Na__State.StayUntil = Date.now() + ms;
        Na__State.Timer     = setTimeout(function () { Na__Toast.hide(); }, ms);
    }

    function Na__Hold() {
        Na__State.Held = true;
        if (!Na__State.Timer) return;
        clearTimeout(Na__State.Timer);
        Na__State.Timer     = null;
        Na__State.Remaining = Math.max(600, Na__State.StayUntil - Date.now());
    }

    function Na__Release() {
        Na__State.Held = false;
        if (Na__State.Card && !Na__State.Timer) Na__Stay(Math.max(1200, Na__State.Remaining));
    }
    // ---------------------------------------------------------------

    // FUNCTION | Build a New Card
    // ------------------------------------------------------------
    function Na__BuildCard() {
        const card = document.createElement('div');
        card.className = 'na-toast';
        card.innerHTML =
            '<div class="na-toast__icon-slot"></div>' +
            '<div class="na-toast__words">' +
                '<div class="na-toast__title"></div>' +
                '<div class="na-toast__detail"></div>' +
                '<div class="na-toast__file"></div>' +
            '</div>' +
            '<div class="na-toast__timer"></div>';
        card.addEventListener('mouseenter', Na__Hold);
        card.addEventListener('mouseleave', Na__Release);
        card.addEventListener('click', function () {
            if (Na__State.Card === card && Na__State.Kind !== 'working') Na__Toast.hide();
        });
        return card;
    }
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------


    // -------------------------------------------------------------------------
    // REGION | Public API
    // -------------------------------------------------------------------------

    // FUNCTION | Show a Card, or Change the One Showing for the Same Job
    // ------------------------------------------------------------
    // @param options {Object} { key, kind, title, detail, file }
    // @return {HTMLElement} the card
    // ------------------------------------------------------------
    Na__Toast.show = function (options) {
        options    = options || {};
        const kind = Na__Toast__CONFIG.Icons[options.kind] ? options.kind : 'success';
        const key  = String(options.key || kind);
        let card   = Na__State.Card;
        const same = !!card && Na__State.Key === key;

        if (!same) {
            if (card) Na__Toast.hide();                                            // <-- Another job: the old card leaves as the new one comes
            card = Na__BuildCard();
            Na__Layer().appendChild(card);
            Na__State.Card = card;
            Na__State.Held = false;
        } else if (Na__State.Kind !== kind || options.title !== card.querySelector('.na-toast__title').textContent) {
            Na__Replay(card.querySelector('.na-toast__words'), 'na-toast__words--swap');
            if (kind !== 'working') Na__Replay(card, kind === 'failure' ? 'na-toast--shake' : 'na-toast--bump');
        }

        if (!same || Na__State.Kind !== kind) Na__SetIcon(card, kind);
        Na__SetText(card, options);
        card.classList.remove('na-toast--working', 'na-toast--success', 'na-toast--failure');
        card.classList.add('na-toast--' + kind);
        card.setAttribute('role', kind === 'failure' ? 'alert' : 'status');
        card.setAttribute('aria-live', kind === 'failure' ? 'assertive' : 'polite');
        card.setAttribute('data-key', key);

        const ms = Na__Toast__CONFIG.StayMs[kind];
        card.style.setProperty('--na-toast-ms', ms + 'ms');
        if (kind === 'working') card.classList.remove('na-toast--timing');
        else Na__Replay(card, 'na-toast--timing');                                 // <-- The thin bar along the foot counts the stay down

        Na__State.Key  = key;
        Na__State.Kind = kind;
        Na__Stay(ms);
        return card;
    };
    // ---------------------------------------------------------------

    // FUNCTION | Send the Card Away (Only Its Own Job's, When a Key Is Given)
    // ------------------------------------------------------------
    Na__Toast.hide = function (key) {
        const card = Na__State.Card;
        if (!card || (key && key !== Na__State.Key)) return false;
        if (Na__State.Timer) { clearTimeout(Na__State.Timer); Na__State.Timer = null; }
        Na__State.Card = null;
        Na__State.Key  = '';
        Na__State.Kind = '';
        Na__State.Held = false;
        card.classList.add('na-toast--leaving');
        let gone = false;
        const remove = function () { if (!gone) { gone = true; card.remove(); } };
        card.addEventListener('animationend', function (event) {
            if (event.target === card && event.animationName === 'na-toast-out') remove();
        });
        setTimeout(remove, Na__Toast__CONFIG.LeaveMs + 200);                       // <-- A hidden window may never end the animation
        return true;
    };
    // ---------------------------------------------------------------

    // FUNCTION | What Is Showing (for tests and other modules)
    // ------------------------------------------------------------
    Na__Toast.current = function () {
        const card = Na__State.Card;
        if (!card) return null;
        return {
            key    : Na__State.Key,
            kind   : Na__State.Kind,
            title  : card.querySelector('.na-toast__title').textContent,
            detail : card.querySelector('.na-toast__detail').textContent,
            file   : card.querySelector('.na-toast__file').textContent
        };
    };
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
