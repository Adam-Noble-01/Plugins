// =============================================================================
// NA COMPONENT EDITOR TOOLS - TAB | GALLERY
// =============================================================================
//
// FILE       : Na__ComponentEditorTools__Tab__Gallery__.js
// PURPOSE    : Gallery tab core: the library's records, the 2D rule, search
//              and filters, the browse grid of thumbnail cards and its context
//              menu. Clicking a card triggers the Ruby placement tool.
//              The landing page and the nested filters panel live in their own
//              files (Gallery__Landing__, Gallery__FilterPanel__) and draw from
//              the models this file builds.
// CREATED    : 2026
// UPDATED    : 10-Dec-2026 (0.6.12) landing page, nested filters, 2D hidden
//
// Adam, 10-Dec-2026: "by default always filter out the 2D Assets unless
// untoggled", and "as the library has grown its becoming hard to drill down
// to what you need as the dropdowns are so slow and painful".
//
// The 2D switch is never saved: every time the dialog opens, 2D is hidden.
//
// =============================================================================

(function () {
    'use strict';

// -----------------------------------------------------------------------------
// REGION | Constants
// -----------------------------------------------------------------------------

    // The 2D rule, by whole name segments, so "FloorShaker2Drawer" and
    // "2DrwStandard" stay 3D. Proved on the 771-entry library cache on
    // 10-Dec-2026: 231 are 2D (Na__CoreLib__2dAssets 208, the 2D site
    // vegetation 3, the 2D entourage people 20).
    var NA_2D_DIR_SET       = /(^|__)2dAssets$/i;           // Na__CoreLib__2dAssets
    var NA_2D_DIR_SUFFIX    = /__2D$/i;                     // 09__Site__Vegetation__2D
    var NA_2D_FILE_PART     = /^(Plan|Elevation|Section)?2D$/i;
    var NA_2D_TYPE_WORD     = /\b2D\b/i;                    // "Site Vegetation 2D"

    var NA_NO_TYPE          = '__none__';
    var NA_UNCLASSIFIED     = '__unclassified__';
    var NA_ROOT_DIR         = '(root)';

    // Adam's order for the landing page and the category filters; the rest of
    // the taxonomy follows in its own order, then anything only the data has.
    var NA_LEAD_CATEGORIES  = ['Building', 'Fixtures', 'Furniture', 'Vale Garden Houses'];
    var NA_SECTION_TITLES   = {
        'Building'          : 'Building Parts',
        'Fixtures'          : 'Fixtures by Room',
        'Furniture'         : 'Furniture by Room'
    };

    var NA_CARDS_PER_FRAME  = 120;
    var NA_SEARCH_DELAY_MS  = 120;
    var NA_REVEAL_HOLD_MS   = 2500;    // a re-render this soon after a reveal (the tab's own library fetch) shows it again
    var NA_REVEAL_GLOW_MS   = 2600;
    var NA_REVEAL_KEYS      = ['path', 'relative_path', 'code', 'file_name', 'definition'];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Module State
// -----------------------------------------------------------------------------

    var Na__ComponentEditorTools__GalleryTab = {};
    var na_events_bound     = false;
    var na_loaded           = false;
    var na_records          = [];    // one per entry: { entry, is2d, dir, category, type, hay }
    var na_taxonomy         = { categories: [] };
    var na_render_token     = '0';
    var na_render_pass      = 0;
    var na_search_timer     = null;
    var na_landing_animate  = true;
    var na_reveal           = null;    // { ref, applied, path, until }: an asset a Notepad card asked for (0.6.13)
    var na_reveal_el        = null;    // its card, built in the batch now being drawn

    var na_state = {
        view                : 'landing',   // 'landing' or 'browse'
        search              : '',
        folder              : '',          // a relative_dir prefix
        category            : '',          // a category name, or NA_UNCLASSIFIED
        type                : '',          // a type name, or NA_NO_TYPE; always with a category
        show2d              : false        // session only, never saved
    };

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | DOM Helpers
// -----------------------------------------------------------------------------

    function na_el(id) {
        return document.getElementById(id);
    }

    function na_text(tag, class_name, text) {
        var node = document.createElement(tag);
        if (class_name) node.className = class_name;
        node.textContent = text == null ? '' : String(text);
        return node;
    }

    // FUNCTION | An Icon Holder, Painted at Once When the Icons Are Here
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

    function na_plural(count, word) {
        return count + ' ' + word + (count === 1 ? '' : 's');
    }

    function na_compare_text(a, b) {
        return String(a).toLowerCase().localeCompare(String(b).toLowerCase());
    }

    function na_scroll_top() {
        var main = document.querySelector('.naComponentEditor__Main');
        if (main) main.scrollTop = 0;
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Records and the 2D Rule
// -----------------------------------------------------------------------------

    // FUNCTION | Is This Entry a 2D Asset?
    function na_is_2d(entry) {
        var dir_parts = String(entry.relative_dir || '').split('/');
        for (var i = 0; i < dir_parts.length; i++) {
            if (NA_2D_DIR_SET.test(dir_parts[i]) || NA_2D_DIR_SUFFIX.test(dir_parts[i])) return true;
        }
        var file_parts = String(entry.file_name || '').replace(/\.skp$/i, '').split('__');
        for (var j = 0; j < file_parts.length; j++) {
            if (NA_2D_FILE_PART.test(file_parts[j])) return true;
        }
        return NA_2D_TYPE_WORD.test(String(entry.type || ''));
    }

    // FUNCTION | One Record per Entry, With Everything Filtering Needs Worked Out Once
    function na_build_records(entries) {
        return (entries || []).map(function (entry) {
            var category = String(entry.category || '').trim();
            var type     = String(entry.type || '').trim();
            return {
                entry    : entry,
                is2d     : na_is_2d(entry),
                dir      : String(entry.relative_dir || '') || NA_ROOT_DIR,
                category : category || NA_UNCLASSIFIED,
                type     : type || NA_NO_TYPE,
                hay      : [entry.code, entry.gallery_name, entry.def_name, entry.file_name,
                            entry.description, category, type].join(' ').toLowerCase()
            };
        });
    }

    function na_search_words() {
        return na_state.search.toLowerCase().split(/\s+/).filter(Boolean);
    }

    function na_has_filters() {
        return !!(na_state.folder || na_state.category || na_state.type);
    }

    // FUNCTION | Does a Record Pass the Current Search and Filters?
    // skip leaves one filter out, for the counts beside each filter option
    // (a count says what picking that option would show): { folder, category, twoD }.
    function na_matches(record, words, skip) {
        skip = skip || {};
        if (!skip.twoD && !na_state.show2d && record.is2d) return false;
        for (var i = 0; i < words.length; i++) {
            if (record.hay.indexOf(words[i]) === -1) return false;
        }
        if (!skip.folder && na_state.folder &&
            record.dir !== na_state.folder && record.dir.indexOf(na_state.folder + '/') !== 0) return false;
        if (!skip.category) {
            if (na_state.category && record.category !== na_state.category) return false;
            if (na_state.type && record.type !== na_state.type) return false;
        }
        return true;
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Names: Categories, Types and Folders
// -----------------------------------------------------------------------------

    function na_types_for(category_name) {
        var categories = (na_taxonomy && na_taxonomy.categories) || [];
        for (var i = 0; i < categories.length; i++) {
            if (categories[i].name === category_name) return categories[i].types || [];
        }
        return [];
    }

    function na_category_title(name) {
        if (name === NA_UNCLASSIFIED) return 'Unclassified';
        return NA_SECTION_TITLES[name] || name;
    }

    function na_type_label(type, category) {
        if (type !== NA_NO_TYPE) return type;
        return category === NA_UNCLASSIFIED ? 'Not yet classified' : 'Other';
    }

    function na_aliases() {
        if (typeof window.Na__ComponentEditorTools__CurrentFolderAliases !== 'function') return {};
        return window.Na__ComponentEditorTools__CurrentFolderAliases() || {};
    }

    // FUNCTION | A Folder Name Made Readable
    // "17_4200__ShowerWalkIns" gives code "17_4200" and "Shower Walk Ins";
    // "Na__CoreLib__2dAssets" gives "2d Assets". An alias from Settings wins.
    function na_folder_words(raw, aliases) {
        var alias = aliases && aliases[raw];
        if (alias && alias['alias']) return { code: '', label: alias['alias'] };
        if (raw === NA_ROOT_DIR) return { code: '', label: 'Library root' };

        var code = '';
        var rest = String(raw);
        var lead = /^(\d+(?:_+\d+)*)__/.exec(rest);
        if (lead) {
            code = lead[1].replace(/_+/g, '_');
            rest = rest.slice(lead[0].length);
        }
        var words = rest.split('__').filter(function (part) {
            return part && !/^(Na|Va|Ut)$/.test(part) && part !== 'CoreLib';
        }).map(function (part) {
            return part.replace(/([a-z])([A-Z])/g, '$1 $2').replace(/\b([23])d\b/g, '$1D');
        });
        return { code: code, label: words.join(' ') || String(raw) };
    }

    function na_folder_order(raw, aliases) {
        var alias = aliases && aliases[raw];
        return (alias && alias['order'] != null) ? alias['order'] : 9999;
    }

    function na_folder_path_label(path) {
        var parts = String(path || '').split('/');
        var words = na_folder_words(parts[parts.length - 1], na_aliases());
        return (words.code ? words.code + ' ' : '') + words.label;
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Models for the Landing Page and the Filters Panel
// -----------------------------------------------------------------------------

    // FUNCTION | Categories and Their Types, in Landing Order, From the Data
    // Only what the library holds is listed: Adam's lead four, the rest of the
    // taxonomy in its order, then any category or type the data has and the
    // taxonomy does not (A to Z), then "Other" (no type) and Unclassified.
    function na_catalogue() {
        var present = {};
        na_records.forEach(function (record) {
            (present[record.category] = present[record.category] || {})[record.type] = true;
        });

        var order = [];
        function add(name) { if (order.indexOf(name) === -1) order.push(name); }
        NA_LEAD_CATEGORIES.forEach(add);
        ((na_taxonomy && na_taxonomy.categories) || []).forEach(function (c) { add(c.name); });
        Object.keys(present).filter(function (name) {
            return name !== NA_UNCLASSIFIED && order.indexOf(name) === -1;
        }).sort(na_compare_text).forEach(add);
        add(NA_UNCLASSIFIED);

        return order.filter(function (name) { return present[name]; }).map(function (name) {
            var here  = present[name];
            var types = [];
            na_types_for(name).forEach(function (t) { if (here[t] && types.indexOf(t) === -1) types.push(t); });
            Object.keys(here).filter(function (t) {
                return t !== NA_NO_TYPE && types.indexOf(t) === -1;
            }).sort(na_compare_text).forEach(function (t) { types.push(t); });
            if (here[NA_NO_TYPE]) types.push(NA_NO_TYPE);

            return {
                key   : name,
                title : na_category_title(name),
                types : types.map(function (t) { return { key: t, label: na_type_label(t, name) }; })
            };
        });
    }

    // FUNCTION | What the Landing Page Shows: Counts Under the 2D Switch Only
    function na_landing_model() {
        var shown  = {};
        var hidden = {};
        var total  = 0;
        var total2 = 0;

        na_records.forEach(function (record) {
            var is_hidden = record.is2d && !na_state.show2d;
            var bucket    = is_hidden ? hidden : shown;
            var pair      = record.category + '|' + record.type;
            bucket[pair]            = (bucket[pair] || 0) + 1;
            bucket[record.category] = (bucket[record.category] || 0) + 1;
            if (is_hidden) { total2++; } else { total++; }
        });

        return {
            loaded   : na_loaded,
            total    : total,
            hidden2d : total2,
            show2d   : na_state.show2d,
            keys     : { no_type: NA_NO_TYPE, unclassified: NA_UNCLASSIFIED },
            sections : na_catalogue().map(function (c) {
                return {
                    key     : c.key,
                    title   : c.title,
                    count   : shown[c.key] || 0,
                    count2d : hidden[c.key] || 0,
                    cards   : c.types.map(function (t) {
                        var pair = c.key + '|' + t.key;
                        return {
                            category : c.key,
                            type     : t.key,
                            label    : t.label,
                            count    : shown[pair] || 0,
                            count2d  : hidden[pair] || 0
                        };
                    })
                };
            })
        };
    }

    // FUNCTION | The Library's Folders as a Tree: Set, Section, Series
    function na_folder_tree() {
        var aliases = na_aliases();
        var root    = { children: {} };

        na_records.forEach(function (record) {
            var node = root;
            var path = '';
            record.dir.split('/').forEach(function (part) {
                path = path ? path + '/' + part : part;
                if (!node.children[part]) node.children[part] = { name: part, value: path, children: {} };
                node = node.children[part];
            });
        });

        function as_list(node, depth) {
            var list = Object.keys(node.children).map(function (k) { return node.children[k]; });
            list.sort(function (a, b) {
                if (depth === 0) {
                    var oa = na_folder_order(a.name, aliases);
                    var ob = na_folder_order(b.name, aliases);
                    if (oa !== ob) return oa - ob;
                    return na_compare_text(na_folder_words(a.name, aliases).label, na_folder_words(b.name, aliases).label);
                }
                return na_compare_text(a.name, b.name);
            });
            return list.map(function (n) {
                var words = na_folder_words(n.name, aliases);
                return {
                    value    : n.value,
                    label    : words.label,
                    code     : words.code,
                    title    : n.value,
                    children : as_list(n, depth + 1)
                };
            });
        }
        return as_list(root, 0);
    }

    function na_filter_model() {
        return {
            groups: [
                {
                    key     : 'category',
                    title   : 'Categories',
                    icon    : 'Category',
                    options : na_catalogue().map(function (c) {
                        return {
                            value    : c.key,
                            label    : c.title,
                            title    : c.key === NA_UNCLASSIFIED ? 'No category set' : c.key,
                            children : c.types.map(function (t) {
                                return { key: 'type', value: t.key, label: t.label, title: t.label };
                            })
                        };
                    })
                },
                {
                    key     : 'folder',
                    title   : 'Library folders',
                    icon    : 'Folder',
                    options : na_folder_tree()
                }
            ]
        };
    }

    // FUNCTION | The Counts Beside Every Filter Option
    function na_filter_counts(words) {
        var folder   = {};
        var category = {};

        na_records.forEach(function (record) {
            if (na_matches(record, words, { folder: true })) {
                var path = '';
                record.dir.split('/').forEach(function (part) {
                    path = path ? path + '/' + part : part;
                    folder[path] = (folder[path] || 0) + 1;
                });
            }
            if (na_matches(record, words, { category: true })) {
                var pair = record.category + '|' + record.type;
                category[record.category] = (category[record.category] || 0) + 1;
                category[pair]            = (category[pair] || 0) + 1;
            }
        });
        return { folder: folder, category: category };
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Clipboard & Toast Helpers
// -----------------------------------------------------------------------------

    function na_extract_dir_from_path(file_path) {
        return String(file_path || '').replace(/[\\\/][^\\\/]+$/, '');
    }

    function na_copy_text_via_dom(text) {
        var ta = document.createElement('textarea');
        ta.value = String(text || '');
        ta.style.position = 'fixed';
        ta.style.left     = '-9999px';
        ta.style.top      = '0';
        ta.setAttribute('readonly', 'readonly');
        document.body.appendChild(ta);
        ta.select();
        try { document.execCommand('copy'); } catch (e) { /* noop */ }
        document.body.removeChild(ta);
    }

    function na_show_copy_toast(message) {
        if (typeof window.Na__ComponentEditorTools__ReceiveStatus === 'function') {
            window.Na__ComponentEditorTools__ReceiveStatus({ message: message || 'File path copied to clipboard', variant: 'success' });
            setTimeout(function () {
                window.Na__ComponentEditorTools__ReceiveStatus({ message: '', variant: 'info' });
            }, 3000);
        }
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Context Menu
// -----------------------------------------------------------------------------

    var na_context_menu_el = null;

    function na_get_context_menu() {
        if (na_context_menu_el) return na_context_menu_el;

        na_context_menu_el = document.createElement('div');
        na_context_menu_el.id = 'na-gallery-context-menu';
        na_context_menu_el.className = 'naComponentEditor__ContextMenu';
        document.body.appendChild(na_context_menu_el);
        return na_context_menu_el;
    }

    function na_build_context_menu_item(icon_name, label, title, on_click) {
        var item = document.createElement('div');
        item.className = 'naComponentEditor__ContextMenuItem';
        item.appendChild(na_icon(icon_name));
        item.appendChild(na_text('span', 'naCET__MenuLabel', label));
        if (title) item.title = title;
        item.addEventListener('click', function (e) {
            e.stopPropagation();
            on_click();
            na_hide_context_menu();
        });
        return item;
    }

    function na_show_context_menu(event, entry) {
        var menu = na_get_context_menu();
        menu.textContent = '';

        menu.appendChild(na_build_context_menu_item(
            'InsertAtAxis', 'Insert At Axis',
            'Place component origin at the current model axes origin',
            function () {
                if (entry.path && typeof window.Na__ComponentEditorTools__InsertAtAxis === 'function') {
                    window.Na__ComponentEditorTools__InsertAtAxis(entry.path);
                }
            }
        ));

        menu.appendChild(na_build_context_menu_item(
            'InsertAtCursor', 'Insert At Cursor',
            'Load component and place it interactively with the cursor (same as clicking the card)',
            function () {
                if (entry.path && typeof window.Na__ComponentEditorTools__InsertLibraryComponent === 'function') {
                    window.Na__ComponentEditorTools__InsertLibraryComponent(entry.path);
                }
            }
        ));

        menu.appendChild(na_build_context_menu_item(
            'SendToNotepad', 'Send to Notepad',
            'Put this component in the SketchUp Notepad as a card: click the card there to come back here; agents read where to find and place it',
            function () {
                if (entry.path && typeof window.Na__ComponentEditorTools__SendToNotepad === 'function') {
                    window.Na__ComponentEditorTools__SendToNotepad(entry.path, na_is_2d(entry));
                }
            }
        ));

        menu.appendChild(na_build_context_menu_item(
            'CopyFilePath', 'Copy File Path',
            'Copy the full file path to clipboard',
            function () {
                if (!entry.path) return;
                na_copy_text_via_dom(entry.path.replace(/\//g, '\\'));
                if (typeof window.Na__ComponentEditorTools__CopyComponentPath === 'function') {
                    window.Na__ComponentEditorTools__CopyComponentPath(entry.path);
                }
                na_show_copy_toast('File path copied to clipboard');
            }
        ));

        menu.appendChild(na_build_context_menu_item(
            'CopyDirectoryPath', 'Copy Directory Path',
            'Copy the containing folder path to clipboard',
            function () {
                if (!entry.path) return;
                var dir_path = na_extract_dir_from_path(entry.path);
                na_copy_text_via_dom(dir_path.replace(/\//g, '\\'));
                if (typeof window.Na__ComponentEditorTools__CopyDirectoryPath === 'function') {
                    window.Na__ComponentEditorTools__CopyDirectoryPath(dir_path);
                }
                na_show_copy_toast('Directory path copied to clipboard');
            }
        ));

        menu.appendChild(na_build_context_menu_item(
            'OpenFile', 'Open File',
            'Open the component file in a new SketchUp instance',
            function () {
                if (entry.path && typeof window.Na__ComponentEditorTools__OpenComponentFile === 'function') {
                    window.Na__ComponentEditorTools__OpenComponentFile(entry.path);
                }
            }
        ));

        var vw = document.documentElement.clientWidth;
        var vh = document.documentElement.clientHeight;
        var menu_w = 220;
        var menu_h = Math.max(210, menu.offsetHeight || 0, menu.children.length * 42);   // six items since 0.6.13
        var left = Math.min(event.clientX, vw - menu_w - 4);
        var top  = Math.min(event.clientY, vh - menu_h - 4);

        menu.style.left    = left + 'px';
        menu.style.top     = top  + 'px';
        menu.style.display = 'block';
    }

    function na_hide_context_menu() {
        var menu = na_get_context_menu();
        menu.style.display = 'none';
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Views: Landing and Browse
// -----------------------------------------------------------------------------

    function na_landing_module() {
        return window.Na__ComponentEditorTools__GalleryLanding || null;
    }

    function na_filter_panel() {
        return window.Na__ComponentEditorTools__GalleryFilterPanel || null;
    }

    // FUNCTION | Show the Landing Page or the Browse Grid
    function na_show_view(view) {
        if (view === 'landing' && !na_landing_module()) view = 'browse';
        var changed = na_state.view !== view;
        na_state.view = view;

        var landing = na_el('na-gallery-landing');
        var browse  = na_el('na-gallery-browse');
        if (landing) landing.hidden = (view !== 'landing');
        if (browse)  browse.hidden  = (view !== 'browse');

        var home = na_el('na-gallery-btn-home');
        if (home) home.classList.toggle('naCET__ToolBtn--current', view === 'landing');

        if (changed) {
            if (view === 'landing') na_landing_animate = true;
            na_scroll_top();
        }
        na_render_current();
    }

    function na_render_current() {
        if (na_state.view === 'landing') {
            na_render_landing();
        } else {
            na_render_browse();
        }
        na_update_filter_badge();
    }

    function na_render_landing() {
        var host    = na_el('na-gallery-landing');
        var landing = na_landing_module();
        if (!host || !landing) return;

        landing.Na__ComponentEditorTools__Render(host, na_landing_model(), {
            open    : na_open_browse,
            show2d  : function () { na_set_show2d(true); }
        }, { animate: na_landing_animate && na_loaded });
        if (na_loaded) na_landing_animate = false;
    }

    // FUNCTION | Open the Grid on a Card's Filters (Empty Filters: the Whole Library)
    function na_open_browse(filters) {
        filters = filters || {};
        na_state.folder   = filters.folder   || '';
        na_state.category = filters.category || '';
        na_state.type     = filters.type     || '';
        na_show_view('browse');
    }

    // FUNCTION | Gallery Home: Clear the Search and the Filters, Show the Landing Page
    function na_go_home() {
        na_cancel_reveal();
        na_state.search   = '';
        na_state.folder   = '';
        na_state.category = '';
        na_state.type     = '';
        var input = na_el('na-gallery-search');
        if (input) input.value = '';
        na_sync_search_clear();
        var panel = na_filter_panel();
        if (panel) panel.Na__ComponentEditorTools__SetOpen(false);
        na_show_view('landing');
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Browse: Header, Chips and Grid
// -----------------------------------------------------------------------------

    function na_render_browse() {
        var words    = na_search_words();
        var list     = [];
        var hidden2d = 0;

        na_records.forEach(function (record) {
            if (na_matches(record, words)) {
                list.push(record);
            } else if (record.is2d && !na_state.show2d && na_matches(record, words, { twoD: true })) {
                hidden2d++;
            }
        });

        na_render_header(list.length, hidden2d);
        na_render_grid(list, hidden2d);
        na_update_filter_panel(words);
        na_update_filter_badge();
    }

    function na_browse_title() {
        var parts = [];
        if (na_state.category) parts.push(na_category_title(na_state.category));
        if (na_state.type)     parts.push(na_type_label(na_state.type, na_state.category));
        if (na_state.folder)   parts.push(na_folder_path_label(na_state.folder));
        if (!parts.length)     parts.push('All Components');
        return parts.join(' › ');
    }

    function na_render_header(shown, hidden2d) {
        var title = na_el('na-gallery-browse-title');
        if (title) title.textContent = na_browse_title();

        var count = na_el('na-gallery-browse-count');
        if (count) {
            var search = na_state.search.trim();
            count.textContent = na_loaded
                ? na_plural(shown, 'component') + (search ? ' matching “' + search + '”' : '')
                : 'Loading the library…';
        }

        var show_2d = na_el('na-gallery-btn-show-2d');
        if (show_2d) {
            show_2d.hidden = !(hidden2d > 0 && !na_state.show2d);
            show_2d.textContent = 'Show ' + na_plural(hidden2d, 'hidden 2D asset');
        }

        na_render_chips();
    }

    function na_chip(icon_name, label, title, on_remove) {
        var chip = document.createElement('button');
        chip.type = 'button';
        chip.className = 'naCET__Chip';
        chip.title = title;
        chip.setAttribute('aria-label', 'Remove filter: ' + label);
        chip.appendChild(na_icon(icon_name, 'naCET__ChipKind'));
        chip.appendChild(na_text('span', 'naCET__ChipText', label));
        chip.appendChild(na_icon('Close', 'naCET__ChipX'));
        chip.appendChild(na_text('span', 'naCET__BtnLabel naCET__BtnLabel--fallback', '×'));
        chip.addEventListener('click', function () {
            on_remove();
            na_after_filter_change();
        });
        return chip;
    }

    function na_render_chips() {
        var host = na_el('na-gallery-active-chips');
        if (!host) return;
        host.textContent = '';

        if (na_state.category) {
            host.appendChild(na_chip('Category', na_category_title(na_state.category), 'Remove the category filter', function () {
                na_state.category = '';
                na_state.type     = '';
            }));
        }
        if (na_state.type) {
            host.appendChild(na_chip('Type', na_type_label(na_state.type, na_state.category), 'Remove the type filter', function () {
                na_state.type = '';
            }));
        }
        if (na_state.folder) {
            host.appendChild(na_chip('Folder', na_folder_path_label(na_state.folder), na_state.folder, function () {
                na_state.folder = '';
            }));
        }
        if (na_has_filters()) host.appendChild(na_clear_all_button('naCET__ChipClear'));
    }

    function na_clear_all_button(class_name) {
        var clear = document.createElement('button');
        clear.type = 'button';
        clear.className = class_name;
        clear.title = 'Clear every filter';
        clear.appendChild(na_icon('ClearFilters'));
        clear.appendChild(na_text('span', 'naCET__BtnLabel', 'Clear all'));
        clear.addEventListener('click', na_clear_filters);
        return clear;
    }

    function na_clear_filters() {
        na_state.folder   = '';
        na_state.category = '';
        na_state.type     = '';
        na_after_filter_change();
    }

    function na_update_filter_badge() {
        var badge = na_el('na-gallery-filter-count');
        if (!badge) return;
        var count = (na_state.folder ? 1 : 0) + (na_state.category ? 1 : 0) + (na_state.type ? 1 : 0);
        badge.hidden = !count;
        badge.textContent = count ? String(count) : '';
    }

    // FUNCTION | Draw the Cards a Frame at a Time, So a Big Library Never Freezes the Dialog
    function na_render_grid(list, hidden2d) {
        var grid = na_el('na-gallery-grid');
        if (!grid) return;

        var pass = ++na_render_pass;
        grid.textContent = '';

        if (!list.length) {
            if (na_loaded) grid.appendChild(na_build_empty(hidden2d));
            return;
        }

        var index     = 0;
        var reveal_at = na_reveal_index(list);   // the first batch reaches an asked-for card, so it is never a frame away
        function next_batch() {
            if (pass !== na_render_pass) return;
            var frag = document.createDocumentFragment();
            var stop = Math.min(Math.max(index + NA_CARDS_PER_FRAME, reveal_at + 1), list.length);
            for (; index < stop; index++) frag.appendChild(na_build_card(list[index]));
            grid.appendChild(frag);
            if (na_reveal_el) {
                var revealed = na_reveal_el;
                na_reveal_el = null;
                na_show_revealed(revealed);
            }
            if (index < list.length) window.requestAnimationFrame(next_batch);
        }
        next_batch();
    }

    function na_build_empty(hidden2d) {
        var box = document.createElement('div');
        box.className = 'naComponentEditor__GalleryEmpty naCET__GalleryEmpty';
        box.appendChild(na_text('p', 'naComponentEditor__MutedText', 'No components match the current search and filters.'));

        var actions = document.createElement('div');
        actions.className = 'naCET__EmptyActions';

        if (hidden2d > 0 && !na_state.show2d) {
            var show = document.createElement('button');
            show.type = 'button';
            show.className = 'naComponentEditor__Button naComponentEditor__Button--primary naCET__HasIcon';
            show.appendChild(na_icon('Toggle2D'));
            show.appendChild(na_text('span', 'naCET__BtnLabel', 'Show ' + na_plural(hidden2d, '2D asset')));
            show.addEventListener('click', function () { na_set_show2d(true); });
            actions.appendChild(show);
        }
        if (na_has_filters() || na_state.search.trim()) {
            var clear = document.createElement('button');
            clear.type = 'button';
            clear.className = 'naComponentEditor__Button naCET__HasIcon';
            clear.appendChild(na_icon('ClearFilters'));
            clear.appendChild(na_text('span', 'naCET__BtnLabel', 'Clear search and filters'));
            clear.addEventListener('click', function () {
                na_state.search = '';
                var input = na_el('na-gallery-search');
                if (input) input.value = '';
                na_sync_search_clear();
                na_clear_filters();
            });
            actions.appendChild(clear);
        }
        if (actions.children.length) box.appendChild(actions);
        return box;
    }

    function na_build_card(record) {
        var entry = record.entry;
        var card = document.createElement('div');
        card.className = 'naComponentEditor__GalleryCard';
        card.title = 'Click to place: ' + (entry.def_name || entry.file_name || '');
        card.setAttribute('data-na-path', entry.path || '');
        if (na_is_revealed(record)) na_reveal_el = card;

        var thumb_wrap = document.createElement('div');
        thumb_wrap.className = 'naComponentEditor__GalleryThumbWrap';

        var img = document.createElement('img');
        img.className = 'naComponentEditor__GalleryThumb';
        img.alt       = entry.def_name || '';
        img.loading   = 'lazy';
        img.decoding  = 'async';

        if (entry.thumbnail_uri) {
            img.onerror = function () {
                img.style.display = 'none';
                thumb_wrap.classList.add('naComponentEditor__GalleryThumbWrap--noImage');
            };
            img.src = entry.thumbnail_uri + '?v=' + na_render_token;
        } else {
            img.style.display = 'none';
            thumb_wrap.classList.add('naComponentEditor__GalleryThumbWrap--noImage');
        }

        thumb_wrap.appendChild(img);

        if (entry.truevision_valid === 'true') {
            var tv_badge = document.createElement('span');
            tv_badge.className = 'naComponentEditor__TvValidBadge';
            tv_badge.title = 'TrueVision Validated';
            tv_badge.appendChild(na_icon('TrueVisionValid'));
            tv_badge.appendChild(na_text('span', 'naCET__BtnLabel naCET__BtnLabel--fallback', '✓'));
            thumb_wrap.appendChild(tv_badge);
        }

        if (record.is2d) {
            var flat_badge = na_text('span', 'naCET__Card2dBadge', '2D');
            flat_badge.title = '2D asset';
            thumb_wrap.appendChild(flat_badge);
        }

        var info = document.createElement('div');
        info.className = 'naComponentEditor__GalleryCardInfo';

        var display_name = (entry.gallery_name && entry.gallery_name.trim())
            ? entry.gallery_name.trim()
            : (entry.def_name || entry.file_name || '');

        var code_prefix = entry.code ? entry.code.trim().replace(/_+$/, '') : '';

        var name_el = document.createElement('div');
        name_el.className = 'naComponentEditor__GalleryCardName';
        name_el.textContent = display_name;
        name_el.title = entry.def_name || '';

        var meta_el = document.createElement('div');
        meta_el.className = 'naComponentEditor__GalleryCardMeta';
        if (entry.category) meta_el.appendChild(na_card_chip(entry.category, 'Category: '));
        if (entry.type)     meta_el.appendChild(na_card_chip(entry.type, 'Type: '));
        if (code_prefix) {
            var code_badge = document.createElement('span');
            code_badge.className = 'naComponentEditor__GalleryCardCode';
            code_badge.textContent = code_prefix;
            meta_el.appendChild(code_badge);
        }

        info.appendChild(name_el);
        if (meta_el.children.length) info.appendChild(meta_el);

        card.appendChild(thumb_wrap);
        card.appendChild(info);

        card.addEventListener('click', function () {
            if (entry.path && typeof window.Na__ComponentEditorTools__InsertLibraryComponent === 'function') {
                window.Na__ComponentEditorTools__InsertLibraryComponent(entry.path);
            }
        });

        card.addEventListener('contextmenu', function (event) {
            event.preventDefault();
            na_show_context_menu(event, entry);
        });

        return card;
    }

    function na_card_chip(name, title_prefix) {
        var chip = document.createElement('span');
        chip.className = 'naComponentEditor__GalleryCardChip';
        chip.textContent = name;
        chip.title = title_prefix + name;
        if (typeof window.Na__ComponentEditorTools__ApplyChipColor === 'function') {
            window.Na__ComponentEditorTools__ApplyChipColor(chip, name);
        }
        return chip;
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Reveal: Show the Asset a Notepad Card Names (0.6.13)
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Comparable Text: Slashes and Case for Paths, Trailing Underscores for Codes
    function na_ref_text(key, value) {
        var text = String(value == null ? '' : value).trim();
        if (key === 'path' || key === 'relative_path') text = text.replace(/\\/g, '/');
        if (key === 'code') text = text.replace(/_+$/, '');
        return text.toLowerCase();
    }

    function na_entry_ref(entry, key) {
        if (key === 'definition') return entry.def_name;
        if (key === 'code')       return entry.code || entry.code_stored || entry.code_derived;
        return entry[key];
    }

    // FUNCTION | The Record a Reference Names: Path, Path in the Library, Code, File Name, Definition
    // A path is exact; another PC's drive letter falls through to the path
    // inside the library, and a moved file to its code.
    function na_find_record(ref) {
        ref = ref || {};
        for (var k = 0; k < NA_REVEAL_KEYS.length; k++) {
            var key  = NA_REVEAL_KEYS[k];
            var want = na_ref_text(key, ref[key]);
            if (!want) continue;
            for (var i = 0; i < na_records.length; i++) {
                if (na_ref_text(key, na_entry_ref(na_records[i].entry, key)) === want) return na_records[i];
            }
        }
        return null;
    }

    // HELPER FUNCTION | What to Search For When Nothing Matches: the Code, Else the File's Name
    function na_reveal_query(ref) {
        ref = ref || {};
        var code = String(ref.code || '').trim().replace(/_+$/, '');
        if (code) return code;
        var file = String(ref.file_name || ref.path || ref.relative_path || '').replace(/\\/g, '/').split('/').pop();
        return file.replace(/\.skp$/i, '').replace(/_+$/, '') || String(ref.definition || '').trim();
    }

    function na_say(message, variant) {
        if (typeof window.Na__ComponentEditorTools__ReceiveStatus === 'function') {
            window.Na__ComponentEditorTools__ReceiveStatus({ message: message, variant: variant || 'info' });
        }
    }

    function na_record_label(record) {
        var entry = record.entry;
        var code  = String(entry.code || '').trim().replace(/_+$/, '');
        var name  = (entry.gallery_name && entry.gallery_name.trim()) || entry.def_name || entry.file_name || '';
        return code && name.indexOf(code) !== 0 ? code + ' ' + name : (name || code);
    }

    // FUNCTION | Apply a Waiting Reveal Once the Library Is Here
    // The grid opens on the asset's own category and type (its neighbours
    // round it), with the search and folder cleared and 2D shown if it is 2D.
    function na_apply_reveal() {
        var reveal = na_reveal;
        if (!reveal || reveal.applied || !na_loaded) return false;
        reveal.applied = true;

        var record = na_find_record(reveal.ref);
        na_state.folder = '';
        if (record) {
            na_state.search   = '';
            na_state.category = record.category;
            na_state.type     = record.type;
            if (record.is2d && !na_state.show2d) {
                na_state.show2d = true;
                na_sync_2d_switch();
            }
            reveal.path = record.entry.path;
            na_say(na_record_label(record) + ': shown from the Notepad.', 'info');
        } else {
            na_reveal         = null;
            na_state.category = '';
            na_state.type     = '';
            na_state.search   = na_reveal_query(reveal.ref);
            na_say('Not in the library the Gallery read last, so the Gallery searches for "' + na_state.search + '".', 'warning');
        }

        var input = na_el('na-gallery-search');
        if (input) input.value = na_state.search;
        na_sync_search_clear();
        na_show_view('browse');
        return true;
    }

    function na_reveal_armed() {
        return !!(na_reveal && na_reveal.path && (!na_reveal.until || Date.now() <= na_reveal.until));
    }

    function na_is_revealed(record) {
        return na_reveal_armed() && record.entry.path === na_reveal.path;
    }

    function na_reveal_index(list) {
        if (!na_reveal_armed()) return -1;
        for (var i = 0; i < list.length; i++) {
            if (list[i].entry.path === na_reveal.path) return i;
        }
        return -1;
    }

    // FUNCTION | Bring the Card Into View and Ring It
    function na_show_revealed(card) {
        if (!na_reveal) return;
        if (!na_reveal.until) na_reveal.until = Date.now() + NA_REVEAL_HOLD_MS;
        card.classList.add('naCET__GalleryCard--revealed');
        try {
            card.scrollIntoView({ block: 'center', inline: 'nearest' });
        } catch (error) {
            card.scrollIntoView();
        }
        window.setTimeout(function () {
            card.classList.remove('naCET__GalleryCard--revealed');
        }, NA_REVEAL_GLOW_MS);
    }

    // Adam moved on (a filter, the search, home, the 2D switch): stop following.
    function na_cancel_reveal() {
        na_reveal    = null;
        na_reveal_el = null;
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Filters, Search and the 2D Switch
// -----------------------------------------------------------------------------

    function na_rebuild_filter_panel() {
        var panel = na_filter_panel();
        var card  = na_el('na-gallery-filter-card');
        if (!panel || !card) return;
        panel.Na__ComponentEditorTools__Build(card, na_filter_model(), { pick: na_pick_filter });
    }

    function na_update_filter_panel(words) {
        var panel = na_filter_panel();
        if (!panel) return;
        panel.Na__ComponentEditorTools__Update(na_filter_counts(words), {
            folder   : na_state.folder,
            category : na_state.category,
            type     : na_state.type
        });
    }

    // FUNCTION | A Filter Option Was Clicked: Pick It, or Clear It When It Was Already On
    function na_pick_filter(key, value, parent_value) {
        if (key === 'folder') {
            na_state.folder = (na_state.folder === value) ? '' : value;
        } else if (key === 'category') {
            na_state.category = (na_state.category === value && !na_state.type) ? '' : value;
            na_state.type     = '';
        } else if (key === 'type') {
            if (na_state.category === parent_value && na_state.type === value) {
                na_state.type = '';
            } else {
                na_state.category = parent_value;
                na_state.type     = value;
            }
        }
        na_after_filter_change();
    }

    function na_after_filter_change() {
        na_cancel_reveal();
        if (na_state.view !== 'browse') {
            na_show_view('browse');
            return;
        }
        na_scroll_top();
        na_render_browse();
    }

    function na_sync_search_clear() {
        var clear = na_el('na-gallery-search-clear');
        var input = na_el('na-gallery-search');
        if (clear) clear.hidden = !(input && input.value);
    }

    function na_on_search_input() {
        na_cancel_reveal();
        var input = na_el('na-gallery-search');
        na_state.search = input ? input.value : '';
        na_sync_search_clear();

        if (na_search_timer) clearTimeout(na_search_timer);
        na_search_timer = setTimeout(function () {
            na_search_timer = null;
            if (na_state.view === 'landing') {
                if (na_state.search.trim()) na_show_view('browse');
                return;
            }
            na_render_browse();
        }, NA_SEARCH_DELAY_MS);
    }

    function na_clear_search() {
        var input = na_el('na-gallery-search');
        if (input) input.value = '';
        na_on_search_input();
    }

    // FUNCTION | The 2D Switch: Off Every Time the Dialog Opens (Adam, 10-Dec-2026)
    function na_set_show2d(on) {
        na_cancel_reveal();
        na_state.show2d = !!on;
        na_sync_2d_switch();
        na_render_current();
    }

    function na_sync_2d_switch() {
        var button = na_el('na-gallery-btn-2d');
        if (!button) return;
        button.setAttribute('aria-checked', na_state.show2d ? 'true' : 'false');
        button.classList.toggle('naCET__Switch2D--on', na_state.show2d);
        button.title = na_state.show2d
            ? '2D assets are showing: click to hide them'
            : '2D assets are hidden: click to show them';
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Event Binding
// -----------------------------------------------------------------------------

    function na_bind_events_once() {
        if (na_events_bound) return;
        na_events_bound = true;

        document.addEventListener('click', na_hide_context_menu);
        document.addEventListener('keydown', function (event) {
            if (event.key === 'Escape' || event.key === 'Esc') na_hide_context_menu();
        });

        var home = na_el('na-gallery-btn-home');
        if (home) home.addEventListener('click', na_go_home);

        var search_input = na_el('na-gallery-search');
        if (search_input) {
            search_input.addEventListener('input', na_on_search_input);
            search_input.addEventListener('keydown', function (event) {
                if ((event.key === 'Escape' || event.key === 'Esc') && search_input.value) {
                    event.stopPropagation();
                    na_clear_search();
                }
            });
        }

        var search_clear = na_el('na-gallery-search-clear');
        if (search_clear) {
            search_clear.addEventListener('click', function () {
                na_clear_search();
                if (search_input) search_input.focus();
            });
        }

        var switch_2d = na_el('na-gallery-btn-2d');
        if (switch_2d) {
            switch_2d.addEventListener('click', function () { na_set_show2d(!na_state.show2d); });
        }

        var show_2d = na_el('na-gallery-btn-show-2d');
        if (show_2d) {
            show_2d.addEventListener('click', function () { na_set_show2d(true); });
        }

        var panel  = na_filter_panel();
        var toggle = na_el('na-gallery-btn-filters');
        var wrap   = na_el('na-gallery-filter-panel');
        if (panel && toggle && wrap) {
            panel.Na__ComponentEditorTools__Init({
                toggle      : toggle,
                wrap        : wrap,
                keep_open   : [
                    document.querySelector('.naComponentEditor__GalleryFilters'),
                    document.querySelector('.naCET__BrowseHeader')
                ],
                before_open : function () {
                    if (na_state.view !== 'browse') na_show_view('browse');
                }
            });
        }

        na_sync_2d_switch();
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Public API
// -----------------------------------------------------------------------------

    Na__ComponentEditorTools__GalleryTab.Na__ComponentEditorTools__RenderGallery = function (gallery_payload) {
        na_bind_events_once();
        if (!gallery_payload) return;

        na_loaded       = true;
        na_render_token = String(Date.now());
        na_records      = na_build_records(gallery_payload.entries || []);

        na_rebuild_filter_panel();
        if (na_reveal && !na_reveal.applied) {
            na_apply_reveal();                  // draws the grid itself, on the asset
        } else {
            na_render_current();
        }
    };

    // FUNCTION | Show One Asset (0.6.13): Called Through the Bridge When a Notepad Card Is Clicked
    // @param {{path, relative_path, code, file_name, definition}} ref
    // Waits for the library when it has not arrived yet.
    Na__ComponentEditorTools__GalleryTab.Na__ComponentEditorTools__RevealAsset = function (ref) {
        na_bind_events_once();
        na_reveal    = { ref: ref || {}, applied: false, path: '', until: 0 };
        na_reveal_el = null;
        if (na_loaded) na_apply_reveal();
    };

    // FUNCTION | The 2D Rule's One Home, for the Index Tab's Send to Notepad (0.6.13)
    Na__ComponentEditorTools__GalleryTab.Na__ComponentEditorTools__Is2d = function (entry) {
        return !!entry && na_is_2d(entry);
    };

    Na__ComponentEditorTools__GalleryTab.Na__ComponentEditorTools__SetTaxonomy = function (taxonomy) {
        na_taxonomy = taxonomy || { categories: [] };
        if (!na_loaded) return;
        na_rebuild_filter_panel();
        na_render_current();
    };

    Na__ComponentEditorTools__GalleryTab.Na__ComponentEditorTools__OnTabActivate = function () {
        if (typeof window.Na__ComponentEditorTools__GetGallery === 'function') {
            window.Na__ComponentEditorTools__GetGallery();
        }
    };

    // Folder aliases changed in Settings: relabel the folder filters and the title.
    Na__ComponentEditorTools__GalleryTab.Na__ComponentEditorTools__RefreshFolderFilter = function () {
        if (!na_records.length) return;
        na_rebuild_filter_panel();
        if (na_state.view === 'browse') na_render_browse();
    };

    window.Na__ComponentEditorTools__GalleryTab = Na__ComponentEditorTools__GalleryTab;

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Init
// -----------------------------------------------------------------------------

    document.addEventListener('DOMContentLoaded', function () {
        na_bind_events_once();
        na_show_view(na_state.view);
    });

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
