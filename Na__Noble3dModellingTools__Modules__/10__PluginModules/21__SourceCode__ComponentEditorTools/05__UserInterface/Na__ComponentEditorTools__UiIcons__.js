// =============================================================================
// NA COMPONENT EDITOR TOOLS - UI ICONS
// =============================================================================
//
// FILE       : Na__ComponentEditorTools__UiIcons__.js
// PURPOSE    : Puts the house line icons inline wherever a data-na-icon holder
//              sits, so CSS colours them: the files' ink #172b3a takes the text
//              colour around it (navy on white, white on the blue active state).
// CREATED    : 10-Dec-2026 (0.6.12)
//
// Adam, 10-Dec-2026: "upgrade all buttons with svg". The SVGs live in
// UiIcons__DialogIcons (Icon__ComponentEditor__<Id>__.svg);
// Ruby sends them as text once the page asks (a set_file page cannot read a
// file's markup itself). Parsed as SVG and imported, never set as innerHTML.
// A missing icon leaves its holder empty: the button keeps its label, its
// tooltip and its aria-label, so nothing is lost while icons are still drawn.
//
// =============================================================================

(function () {
    'use strict';

// -----------------------------------------------------------------------------
// REGION | Module State
// -----------------------------------------------------------------------------

    var na_icon_text   = {};
    var na_icon_parsed = {};

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Parse and Paint
// -----------------------------------------------------------------------------

    // FUNCTION | One Icon as a Fresh SVG Node, or null When It Is Not on Disk Yet
    function na_icon_node(name) {
        if (!name || !na_icon_text[name]) return null;
        if (!na_icon_parsed[name]) {
            try {
                var doc = new DOMParser().parseFromString(na_icon_text[name], 'image/svg+xml');
                var svg = doc.documentElement;
                if (!svg || svg.nodeName.toLowerCase() !== 'svg' || doc.getElementsByTagName('parsererror').length) return null;
                svg.removeAttribute('width');
                svg.removeAttribute('height');
                svg.setAttribute('aria-hidden', 'true');
                svg.setAttribute('focusable', 'false');
                na_icon_parsed[name] = svg;
            } catch (error) {
                return null;
            }
        }
        return document.importNode(na_icon_parsed[name], true);
    }

    // FUNCTION | Fill Every [data-na-icon] Holder Inside an Element
    // A holder already painted with the same icon is left alone, so calling
    // this after every render costs almost nothing.
    function na_paint_icons(root) {
        root = root || document;
        if (!root.querySelectorAll) return;

        var holders = Array.prototype.slice.call(root.querySelectorAll('[data-na-icon]'));
        if (root.getAttribute && root.getAttribute('data-na-icon')) holders.unshift(root);

        holders.forEach(function (holder) {
            var name = holder.getAttribute('data-na-icon');
            if (holder.getAttribute('data-na-icon-painted') === name) return;

            var svg = na_icon_node(name);
            if (!svg) return;

            while (holder.firstChild) holder.removeChild(holder.firstChild);
            holder.appendChild(svg);
            holder.setAttribute('data-na-icon-painted', name);
        });
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Builders Shared by Every Tab
// -----------------------------------------------------------------------------

    // FUNCTION | An Icon Holder Span, Painted at Once if the Icon Is Here
    function na_icon_holder(name, extra_class) {
        var span = document.createElement('span');
        span.className = 'naCET__Icon' + (extra_class ? ' ' + extra_class : '');
        span.setAttribute('data-na-icon', name);
        span.setAttribute('aria-hidden', 'true');
        na_paint_icons(span);
        return span;
    }

    // FUNCTION | Give a Button an Icon and a Label
    // label    : the words shown beside the icon ('' for an icon-only button)
    // fallback : what an icon-only button shows until its icon exists (a cross
    //            for a remove button); hidden by CSS once the icon is painted
    function na_set_button_content(button, icon_name, label, fallback) {
        if (!button) return button;
        while (button.firstChild) button.removeChild(button.firstChild);

        button.appendChild(na_icon_holder(icon_name));

        var label_span = document.createElement('span');
        if (label) {
            label_span.className = 'naCET__BtnLabel';
            label_span.textContent = label;
        } else {
            label_span.className = 'naCET__BtnLabel naCET__BtnLabel--fallback';
            label_span.textContent = fallback || '';
        }
        button.appendChild(label_span);
        button.classList.add('naCET__HasIcon');
        if (!label) button.classList.add('naCET__IconOnly');
        return button;
    }

    // FUNCTION | Change Only a Button's Words, Keeping Its Icon
    function na_set_button_label(button, label) {
        if (!button) return;
        var label_span = button.querySelector('.naCET__BtnLabel');
        if (label_span) {
            label_span.textContent = label;
        } else {
            button.textContent = label;
        }
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Public API
// -----------------------------------------------------------------------------

    window.Na__ComponentEditorTools__ReceiveIcons = function (icons) {
        na_icon_text   = (icons && typeof icons === 'object') ? icons : {};
        na_icon_parsed = {};
        na_paint_icons(document);
    };

    window.Na__ComponentEditorTools__PaintIcons       = na_paint_icons;
    window.Na__ComponentEditorTools__IconHolder       = na_icon_holder;
    window.Na__ComponentEditorTools__SetButtonContent = na_set_button_content;
    window.Na__ComponentEditorTools__SetButtonLabel   = na_set_button_label;
    window.Na__ComponentEditorTools__HasIcon          = function (name) { return !!na_icon_text[name]; };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Init: Ask Ruby for the Icons Once the Page Has Loaded
// -----------------------------------------------------------------------------

    function na_request_icons() {
        if (window.sketchup && typeof window.sketchup.na_componenteditortools_get_icons === 'function') {
            window.sketchup.na_componenteditortools_get_icons();
        }
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', na_request_icons);
    } else {
        na_request_icons();
    }

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
