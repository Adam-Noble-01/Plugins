// NEW DESIGN, not in ValeVision Gallery. Plain script, no modules, works on file://.
// naFiltersInit({ toggle, panel, chips, data, onChange })
//   data = [ { key:'folder', label:'Folder', options:[ {value, label, count} ] },
//            { key:'category', label:'Category', options:[ {value, label, count, childKey:'type', children:[ {value, label, count} ]} ] } ]
function naFiltersInit(cfg) {
    var state = {};                       // key -> { value, label }; a missing key means "all"
    var openIds = {};                     // which groups and sub-groups are expanded (survives re-render)
    var CHEVRON = '<svg class="na-group__chevron" viewBox="0 0 12 12" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"><path d="M4.5 2.5 8 6l-3.5 3.5"/></svg>';

    function el(tag, cls, html) { var n = document.createElement(tag); n.className = cls || ''; if (html) n.innerHTML = html; return n; }
    function text(cls, value) { var n = el('span', cls); n.textContent = value; return n; }   // names are never injected as HTML

    function option(key, opt, parent) {
        var b = el('button', 'na-option'); b.type = 'button';
        b.dataset.key = key; b.dataset.value = opt.value;
        b.appendChild(text('', opt.label)); b.appendChild(text('na-option__count', opt.count));
        b.onclick = function () {
            var on = state[key] && state[key].value === opt.value;
            if (on) { delete state[key]; if (opt.childKey) delete state[opt.childKey]; }
            else {
                if (parent) state[parent.key] = { value: parent.value, label: parent.label };   // parent first: chip order
                state[key] = { value: opt.value, label: opt.label };
                if (opt.childKey) delete state[opt.childKey];                       // new category drops the old type
            }
            apply();
        };
        return b;
    }

    function expander(box, headButton, id) {
        if (openIds[id]) box.classList.add(box.dataset.openClass);
        headButton.setAttribute('aria-expanded', !!openIds[id]);
        headButton.onclick = function () {
            openIds[id] = box.classList.toggle(box.dataset.openClass);              // toggle the class only: CSS animates
            headButton.setAttribute('aria-expanded', openIds[id]);
        };
    }

    function build() {
        cfg.data.forEach(function (group) {
            var g = el('div', 'na-group'); g.dataset.openClass = 'na-group--open';
            var head = el('button', 'na-group__head', CHEVRON); head.type = 'button'; head.appendChild(text('', group.label));
            var body = el('div', 'na-group__body'), list = el('div'); body.appendChild(list);
            group.options.forEach(function (opt) {
                var sub = el('div', 'na-sub'); sub.dataset.openClass = 'na-sub--open';
                var row = el('div', 'na-row');
                var arrow = opt.children ? el('button', 'na-row__expand', CHEVRON) : el('span', 'na-row__spacer');
                row.appendChild(arrow); row.appendChild(option(group.key, opt)); sub.appendChild(row);
                if (opt.children) {
                    arrow.type = 'button'; arrow.setAttribute('aria-label', 'Show types in ' + opt.label);
                    var subBody = el('div', 'na-sub__body'), subList = el('div'); subBody.appendChild(subList); sub.appendChild(subBody);
                    opt.children.forEach(function (child) {
                        subList.appendChild(option(opt.childKey, child, { key: group.key, value: opt.value, label: opt.label }));
                    });
                    expander(sub, arrow, group.key + ':' + opt.value);
                }
                list.appendChild(sub);
            });
            g.appendChild(head); g.appendChild(body); expander(g, head, group.key);
            cfg.panel.appendChild(g);
        });
    }

    function apply() {
        cfg.panel.querySelectorAll('.na-option').forEach(function (b) {
            var s = state[b.dataset.key];
            b.classList.toggle('na-option--on', !!s && s.value === b.dataset.value);
        });
        cfg.chips.textContent = '';
        Object.keys(state).forEach(function (key) {
            var chip = el('button', 'na-chip'); chip.type = 'button';
            chip.appendChild(text('', state[key].label)); chip.appendChild(text('', '×'));
            chip.onclick = function () { delete state[key]; if (key === 'category') delete state.type; apply(); };
            cfg.chips.appendChild(chip);
        });
        if (Object.keys(state).length) {
            var clear = el('button', 'na-clear'); clear.type = 'button'; clear.textContent = 'Clear all';
            clear.onclick = function () { state = {}; apply(); };
            cfg.chips.appendChild(clear);
        }
        if (cfg.onChange) cfg.onChange(state);
    }

    var wrap = cfg.panel.closest('.na-filters');
    function setOpen(open) {
        wrap.classList.toggle('na-filters--open', open);
        cfg.toggle.classList.toggle('filter-panel__toggle--open', open);
        cfg.toggle.querySelector('.filter-panel__toggle-text').classList.toggle('filter-panel__toggle-text--hidden', open);
        cfg.toggle.setAttribute('aria-expanded', open);
    }
    cfg.toggle.onclick = function () { setOpen(!wrap.classList.contains('na-filters--open')); };
    document.addEventListener('keydown', function (e) { if (e.key === 'Escape') setOpen(false); });
    document.addEventListener('mousedown', function (e) {                           // same pattern as HamburgerMenu.jsx:75-91
        if (!wrap.contains(e.target) && !cfg.toggle.contains(e.target) && !cfg.chips.contains(e.target)) setOpen(false);
    });

    build(); apply();
    return { setOpen: setOpen, state: function () { return state; } };
}
