// =============================================================================
// NA COMPONENT EDITOR TOOLS - GALLERY | FILTER PANEL
// =============================================================================
//
// FILE       : Na__ComponentEditorTools__Gallery__FilterPanel__.js
// PURPOSE    : The gallery's nested filters: a Filters button in the toolbar
//              opens a section below it holding the categories (with their
//              types) and the library folders (set, section, series) as nested
//              one-click lists, each option with a live count.
// CREATED    : 10-Dec-2026 (0.6.12)
//
// Adam, 10-Dec-2026: "nest those in a filters section (See ValeVision Gallery)
// copy that filtering nested menu and its animations".
//
// Ported from the ValeVision Gallery's filter panel (research note:
// 95__DevReports/Na__ComponentEditorTools__Research__ValeVisionGalleryFilters__.md):
// - its toggle as it is: the label folds away and the button greys while
//   the panel is open (0.3 s ease width, 0.2 s fade);
// - its drawer motion: 0.3 s ease open with a 0.25 s fade, here opening
//   downwards (grid rows 0fr to 1fr, so no guessed max-height);
// - its hamburger menu's outside click, plus Escape, to close.
// The nested lists, the counts and the chips are new: ValeVision's drawer
// holds plain dropdowns, the very thing Adam wanted gone.
//
// Built once per library load; after that only classes and counts change,
// so no animation restarts mid-motion (research note, section 6.1 item 7).
//
// =============================================================================

(function () {
    'use strict';

// -----------------------------------------------------------------------------
// REGION | Module State
// -----------------------------------------------------------------------------

    var na_opts        = null;    // { toggle, wrap, keep_open, before_open }
    var na_handlers    = {};      // { pick(key, value, parent_value) }
    var na_options     = [];      // { key, value, parent, button, count_el, node, expander }
    var na_open_nodes  = {};      // expanded lists by id, kept across rebuilds
    var na_is_open     = false;
    var na_last_model  = '';
    var na_last_state  = { folder: '', category: '', type: '' };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | DOM Helpers
// -----------------------------------------------------------------------------

    function na_text(tag, class_name, text) {
        var node = document.createElement(tag);
        if (class_name) node.className = class_name;
        node.textContent = text == null ? '' : String(text);
        return node;
    }

    function na_icon(name, extra_class) {
        if (typeof window.Na__ComponentEditorTools__IconHolder === 'function') {
            return window.Na__ComponentEditorTools__IconHolder(name, extra_class);
        }
        var span = document.createElement('span');
        span.className = 'naCET__Icon' + (extra_class ? ' ' + extra_class : '');
        span.setAttribute('data-na-icon', name);
        span.setAttribute('aria-hidden', 'true');
        return span;
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Nested Lists
// -----------------------------------------------------------------------------

    // FUNCTION | Open or Close One Nested List (CSS Animates the Class Change)
    function na_set_node_open(option, open) {
        if (!option.expander) return;
        option.node.classList.toggle('naCET__FilterNode--open', open);
        option.expander.setAttribute('aria-expanded', open ? 'true' : 'false');
        na_open_nodes[option.key + ':' + option.value] = open;
    }

    // FUNCTION | One Option: an Expander (or a Spacer), the Option Button, Its Children
    function na_build_node(group_key, item, parent_value) {
        var key          = item.key || group_key;
        var has_children = !!(item.children && item.children.length);

        var node = document.createElement('div');
        node.className = 'naCET__FilterNode';

        var row = document.createElement('div');
        row.className = 'naCET__FilterRow';

        var option = { key: key, value: item.value, parent: parent_value || '', node: node, expander: null };

        if (has_children) {
            var expander = document.createElement('button');
            expander.type = 'button';
            expander.className = 'naCET__FilterExpand';
            expander.title = 'Show what is inside ' + item.label;
            expander.setAttribute('aria-label', 'Show what is inside ' + item.label);
            expander.appendChild(na_icon('ChevronRight'));
            expander.appendChild(na_text('span', 'naCET__BtnLabel naCET__BtnLabel--fallback', '›'));
            expander.addEventListener('click', function () {
                na_set_node_open(option, !node.classList.contains('naCET__FilterNode--open'));
            });
            row.appendChild(expander);
            option.expander = expander;
        } else {
            row.appendChild(na_text('span', 'naCET__FilterSpacer', ''));
        }

        var button = document.createElement('button');
        button.type = 'button';
        button.className = 'naCET__FilterOption';
        button.title = item.title || item.label;
        if (item.code) button.appendChild(na_text('span', 'naCET__FilterCode', item.code));
        button.appendChild(na_text('span', 'naCET__FilterName', item.label));
        var count_el = na_text('span', 'naCET__FilterCount', '');
        button.appendChild(count_el);
        button.addEventListener('click', function () {
            if (na_handlers.pick) na_handlers.pick(key, item.value, parent_value || '');
        });
        row.appendChild(button);
        node.appendChild(row);

        option.button   = button;
        option.count_el = count_el;
        na_options.push(option);

        if (has_children) {
            var children = document.createElement('div');
            children.className = 'naCET__FilterChildren';
            var inner = document.createElement('div');
            inner.className = 'naCET__FilterChildrenInner';
            item.children.forEach(function (child) {
                inner.appendChild(na_build_node(group_key, child, item.value));
            });
            children.appendChild(inner);
            node.appendChild(children);
            na_set_node_open(option, !!na_open_nodes[key + ':' + item.value]);
        }
        return node;
    }

    // FUNCTION | Open the Lists Holding the Current Choice, So It Can Be Seen
    function na_reveal_selection() {
        var state = na_last_state;
        na_options.forEach(function (option) {
            if (!option.expander) return;
            var holds = false;
            if (option.key === 'folder')   holds = state.folder.indexOf(option.value + '/') === 0;
            if (option.key === 'category') holds = state.category === option.value && !!state.type;
            if (holds) na_set_node_open(option, true);
        });
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Open and Close
// -----------------------------------------------------------------------------

    function na_set_open(open) {
        open = !!open;
        if (!na_opts || open === na_is_open) return;

        if (open && na_opts.before_open) {
            na_opts.before_open();
            void na_opts.wrap.offsetHeight;   // lay out the closed panel first, so the opening animates
        }

        na_is_open = open;
        na_opts.wrap.classList.toggle('naCET__Filters--open', open);
        na_opts.wrap.setAttribute('aria-hidden', open ? 'false' : 'true');
        na_opts.toggle.classList.toggle('naCET__FiltersToggle--open', open);
        na_opts.toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
        na_opts.toggle.title = open ? 'Close the filters' : 'Open the filters';
        if (open) na_reveal_selection();
    }

    function na_inside(target, elements) {
        for (var i = 0; i < elements.length; i++) {
            if (elements[i] && elements[i].contains(target)) return true;
        }
        return false;
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Public API
// -----------------------------------------------------------------------------

    var Na__ComponentEditorTools__GalleryFilterPanel = {};

    // FUNCTION | Bind the Toggle, Escape and the Outside Click (Once)
    Na__ComponentEditorTools__GalleryFilterPanel.Na__ComponentEditorTools__Init = function (options) {
        if (na_opts || !options || !options.toggle || !options.wrap) return;
        na_opts = options;

        options.toggle.addEventListener('click', function () { na_set_open(!na_is_open); });

        document.addEventListener('keydown', function (event) {
            if (na_is_open && (event.key === 'Escape' || event.key === 'Esc')) na_set_open(false);
        });

        document.addEventListener('mousedown', function (event) {
            if (!na_is_open) return;
            var keep = [options.wrap, options.toggle].concat(options.keep_open || []);
            if (!na_inside(event.target, keep)) na_set_open(false);
        });
    };

    // FUNCTION | Build the Lists From the Gallery's Model (Skipped When Nothing Changed)
    // model: { groups: [ { key, title, icon, options: [ { value, label, code, title,
    //          key (children only, e.g. 'type'), children: [...] } ] } ] }
    Na__ComponentEditorTools__GalleryFilterPanel.Na__ComponentEditorTools__Build = function (card, model, handlers) {
        if (!card || !model) return;
        na_handlers = handlers || {};

        var signature = JSON.stringify(model);
        if (signature === na_last_model && card.firstChild) return;
        na_last_model = signature;

        na_options = [];
        card.textContent = '';

        (model.groups || []).forEach(function (group) {
            var column = document.createElement('div');
            column.className = 'naCET__FilterCol';

            var head = document.createElement('div');
            head.className = 'naCET__FilterColHead';
            head.appendChild(na_icon(group.icon));
            head.appendChild(na_text('span', '', group.title));
            column.appendChild(head);

            var list = document.createElement('div');
            list.className = 'naCET__FilterList';
            if (!group.options || !group.options.length) {
                list.appendChild(na_text('p', 'naCET__FilterNone', 'Nothing here yet.'));
            }
            (group.options || []).forEach(function (item) {
                list.appendChild(na_build_node(group.key, item, ''));
            });
            column.appendChild(list);
            card.appendChild(column);
        });

        Na__ComponentEditorTools__GalleryFilterPanel.Na__ComponentEditorTools__Update(null, na_last_state);
    };

    // FUNCTION | Refresh the Counts and Which Options Are On
    // counts: { folder: { path: n }, category: { name: n, 'name|type': n } }
    Na__ComponentEditorTools__GalleryFilterPanel.Na__ComponentEditorTools__Update = function (counts, state) {
        state = state || {};
        na_last_state = {
            folder   : state.folder   || '',
            category : state.category || '',
            type     : state.type     || ''
        };

        na_options.forEach(function (option) {
            var on     = false;
            var within = false;
            var count  = null;

            if (option.key === 'folder') {
                on     = na_last_state.folder === option.value;
                within = !on && na_last_state.folder.indexOf(option.value + '/') === 0;
                if (counts) count = counts.folder[option.value] || 0;
            } else if (option.key === 'category') {
                on     = na_last_state.category === option.value && !na_last_state.type;
                within = na_last_state.category === option.value && !!na_last_state.type;
                if (counts) count = counts.category[option.value] || 0;
            } else {
                on = na_last_state.category === option.parent && na_last_state.type === option.value;
                if (counts) count = counts.category[option.parent + '|' + option.value] || 0;
            }

            if (count !== null) {
                option.count_el.textContent = String(count);
                option.button.classList.toggle('naCET__FilterOption--empty', count === 0 && !on);
            }
            option.button.classList.toggle('naCET__FilterOption--on', on);
            option.button.classList.toggle('naCET__FilterOption--within', within);
            option.button.setAttribute('aria-pressed', on ? 'true' : 'false');
        });
    };

    Na__ComponentEditorTools__GalleryFilterPanel.Na__ComponentEditorTools__SetOpen = na_set_open;

    Na__ComponentEditorTools__GalleryFilterPanel.Na__ComponentEditorTools__IsOpen = function () {
        return na_is_open;
    };

    window.Na__ComponentEditorTools__GalleryFilterPanel = Na__ComponentEditorTools__GalleryFilterPanel;

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
