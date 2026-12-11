// =============================================================================
// NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - CAPTURE FLIGHT: THE LANDING
// =============================================================================
//
// FILE       : Na__Noble3dModellingTools__ImageCarousel__CaptureFlightArrival__.js
// NAMESPACE  : window.Na__ImageViewer__CaptureFlight__*
// AUTHOR     : Adam Noble / Noble Architecture
// PURPOSE    : The page's part of the capture animation: keep the canvas veiled
//              while the card flies over from SketchUp, then land it
// CREATED    : 11-Dec-2026
//
// DESCRIPTION:
// - Adam, 11-Dec-2026: "fires it off to the window / screen etc that has the
//   image viewer open in so its clear image has been taken and passed to the
//   other window visually".
// - Ruby (CaptureFlight.rb) calls two functions:
//     Na__ImageViewer__CaptureFlight__Incoming({ flightMs, landingMs, cardW, cardH, from })
//       when the flight starts. The new capture is already on the canvas, so
//       a veil goes over the canvas with a dashed landing pad the size of the
//       card in its middle.
//     Na__ImageViewer__CaptureFlight__Land({ landingMs })
//       as the card arrives. The pad opens from the card's size to the whole
//       canvas, so the picture unfolds from where the card touched down.
//       landingMs 0 clears the veil at once (the flight was cut short).
// - THE VEIL IS ONE BOX SHADOW: the pad is a small box whose huge shadow is
//   the veil, so growing the pad opens a clean window with no clip paths.
// - NEVER STUCK: the veil clears itself a moment after the flight should
//   have landed, whatever Ruby does.
// - The page also tells Ruby where its canvas is (capture_flight_stage:
//   shares of the page, 0 to 1), on load and whenever the layout changes, so
//   the card is aimed at the canvas and not at the thumbnails.
// - Adam's Windows has animation effects off, which pages read as "reduce
//   motion": this animation is one he asked for, so it is driven from script
//   (Element.animate) and plays regardless.
// - Everything is made here (the elements and their styles): no other file
//   of the dialog needs to know this one exists.
//
// =============================================================================

(function () {
    'use strict';

    // -------------------------------------------------------------------------
    // REGION | Constants and State
    // -------------------------------------------------------------------------

    var NA_WRAP_SELECTOR = '.naImageViewer__CanvasWrap';
    var NA_STYLE_ID      = 'naImageViewer_captureFlightStyle';
    var NA_ACCENT        = 'rgb(0, 132, 255)';
    var NA_INK           = '#172b3a';
    var NA_LATE_MS       = 1500;                                             // <-- How long past the flight before the veil gives up
    var NA_REPORT_MS     = 150;

    var naState = { veil: null, pad: null, pulse: null, giveUp: null, lastStage: '', reportTimer: null };

    // endregion ---------------------------------------------------------------

    // -------------------------------------------------------------------------
    // REGION | The Veil and the Landing Pad
    // -------------------------------------------------------------------------

    function naWrap() {
        return document.querySelector(NA_WRAP_SELECTOR);
    }

    // The colour behind the canvas, so the veil looks like an empty canvas.
    function naVeilColour(element) {
        var node = element;
        while (node && node.nodeType === 1) {
            var colour = window.getComputedStyle(node).backgroundColor;
            if (colour && colour !== 'transparent' && colour !== 'rgba(0, 0, 0, 0)') { return colour; }
            node = node.parentNode;
        }
        return 'rgb(238, 240, 242)';
    }

    function naEnsureStyle() {
        if (document.getElementById(NA_STYLE_ID)) { return; }
        var style = document.createElement('style');
        style.id = NA_STYLE_ID;
        style.textContent =
            '.naImageViewer__FlightVeil{position:fixed;overflow:hidden;pointer-events:none;z-index:60;}' +
            '.naImageViewer__FlightPad{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);box-sizing:border-box;' +
            'border:2px dashed ' + NA_ACCENT + ';border-radius:4px;}';
        document.head.appendChild(style);
    }

    function naPlaceVeil() {
        var wrap = naWrap();
        if (!wrap || !naState.veil) { return null; }
        var rect = wrap.getBoundingClientRect();
        naState.veil.style.left   = rect.left + 'px';
        naState.veil.style.top    = rect.top + 'px';
        naState.veil.style.width  = rect.width + 'px';
        naState.veil.style.height = rect.height + 'px';
        return rect;
    }

    function naClear() {
        if (naState.giveUp) { window.clearTimeout(naState.giveUp); }
        if (naState.pulse) { try { naState.pulse.cancel(); } catch (e) { /* already over */ } }
        if (naState.veil && naState.veil.parentNode) { naState.veil.parentNode.removeChild(naState.veil); }
        naState.veil = naState.pad = naState.pulse = naState.giveUp = null;
    }

    // FUNCTION | The Flight Has Started: Veil the Canvas, Show the Landing Pad
    // ------------------------------------------------------------
    window.Na__ImageViewer__CaptureFlight__Incoming = function (info) {
        info = info || {};
        naClear();
        var wrap = naWrap();
        if (!wrap) { return false; }
        naEnsureStyle();

        var colour = naVeilColour(wrap);
        var veil   = document.createElement('div');
        var pad    = document.createElement('div');
        veil.className = 'naImageViewer__FlightVeil';
        pad.className  = 'naImageViewer__FlightPad';
        veil.setAttribute('aria-hidden', 'true');
        veil.appendChild(pad);
        document.body.appendChild(veil);
        naState.veil = veil;
        naState.pad  = pad;

        var rect  = naPlaceVeil();
        var cardW = Math.max(60, Math.min(Number(info.cardW) || 300, rect.width * 0.8));
        var cardH = Math.max(40, Math.min(Number(info.cardH) || 195, rect.height * 0.8));
        pad.style.width      = cardW + 'px';
        pad.style.height     = cardH + 'px';
        pad.style.background = colour;                                       // <-- Closed: the pad hides the canvas too
        pad.style.boxShadow  = '0 0 0 ' + Math.ceil(rect.width + rect.height) + 'px ' + colour;
        naState.cardW = cardW;
        naState.cardH = cardH;

        naState.pulse = pad.animate(
            [{ borderColor: NA_ACCENT, transform: 'translate(-50%,-50%) scale(1)' },
             { borderColor: 'rgba(0, 132, 255, 0.25)', transform: 'translate(-50%,-50%) scale(0.94)' }],
            { duration: 360, direction: 'alternate', iterations: Infinity, easing: 'ease-in-out' }
        );
        var wait = Math.max(0, Number(info.flightMs) || 0) + Math.max(0, Number(info.landingMs) || 0) + NA_LATE_MS;
        naState.giveUp = window.setTimeout(function () { window.Na__ImageViewer__CaptureFlight__Land({ landingMs: 200 }); }, wait);
        return true;
    };
    // ---------------------------------------------------------------

    // FUNCTION | The Card Has Arrived: Open the Pad Into the Whole Canvas
    // ------------------------------------------------------------
    window.Na__ImageViewer__CaptureFlight__Land = function (info) {
        info = info || {};
        var veil = naState.veil;
        var pad  = naState.pad;
        if (!veil || !pad) { return false; }
        if (naState.giveUp) { window.clearTimeout(naState.giveUp); naState.giveUp = null; }
        if (naState.pulse) { try { naState.pulse.cancel(); } catch (e) { /* already over */ } naState.pulse = null; }
        var ms = Math.max(0, Number(info.landingMs) || 0);
        if (ms < 1) { naClear(); return true; }

        var rect = naPlaceVeil() || veil.getBoundingClientRect();
        pad.style.background  = 'transparent';                               // <-- Open: the canvas shows through the pad
        pad.style.borderStyle = 'solid';
        pad.style.borderColor = NA_INK;
        var opening = pad.animate(
            [{ width: naState.cardW + 'px', height: naState.cardH + 'px', borderColor: NA_ACCENT, borderWidth: '3px', offset: 0 },
             { borderColor: NA_INK, borderWidth: '2px', offset: 0.35 },
             { width: (rect.width + 8) + 'px', height: (rect.height + 8) + 'px', borderColor: 'rgba(23, 43, 58, 0)', borderWidth: '1px', offset: 1 }],
            { duration: ms, easing: 'cubic-bezier(0.45, 0, 0.2, 1)', fill: 'forwards' }
        );
        var done = function () { if (naState.veil === veil) { naClear(); } };
        opening.onfinish = done;
        opening.oncancel = done;
        window.setTimeout(done, ms + 120);                                   // <-- Belt and braces: a hidden page fires no finish
        return true;
    };
    // ---------------------------------------------------------------

    // FUNCTION | Is the Veil Up? (for the Tests)
    // ------------------------------------------------------------
    window.Na__ImageViewer__CaptureFlight__Veiled = function () {
        return !!naState.veil;
    };
    // ---------------------------------------------------------------

    // endregion ---------------------------------------------------------------

    // -------------------------------------------------------------------------
    // REGION | Telling Ruby Where the Canvas Is
    // -------------------------------------------------------------------------

    function naReportStage() {
        naState.reportTimer = null;
        var wrap = naWrap();
        var bridge = window.sketchup;
        if (!wrap || !bridge || typeof bridge.capture_flight_stage !== 'function') { return; }
        var width  = window.innerWidth;
        var height = window.innerHeight;
        if (!width || !height) { return; }
        var rect = wrap.getBoundingClientRect();
        if (rect.width < 20 || rect.height < 20) { return; }
        var round = function (v) { return Math.round(v * 10000) / 10000; };
        var stage = JSON.stringify({ left: round(rect.left / width), top: round(rect.top / height),
                                     right: round(rect.right / width), bottom: round(rect.bottom / height) });
        if (stage === naState.lastStage) { return; }
        naState.lastStage = stage;
        bridge.capture_flight_stage(stage);
    }

    function naQueueReport() {
        if (naState.reportTimer) { return; }
        naState.reportTimer = window.setTimeout(naReportStage, NA_REPORT_MS);
    }

    window.Na__ImageViewer__CaptureFlight__ReportStage = naQueueReport;

    window.addEventListener('resize', function () { naQueueReport(); if (naState.veil) { naPlaceVeil(); } });
    window.addEventListener('load', naQueueReport);
    if (document.readyState !== 'loading') { naQueueReport(); } else { document.addEventListener('DOMContentLoaded', naQueueReport); }
    if (typeof window.ResizeObserver === 'function') {
        var naWatch = function () {
            var wrap = naWrap();
            if (wrap) { new window.ResizeObserver(naQueueReport).observe(wrap); }
        };
        if (document.readyState !== 'loading') { naWatch(); } else { document.addEventListener('DOMContentLoaded', naWatch); }
    }

    // endregion ---------------------------------------------------------------
})();

// =============================================================================
// END OF FILE
// =============================================================================
