// =============================================================================
// NA COMPONENT EDITOR TOOLS - GALLERY | LANDING PAGE
// =============================================================================
//
// FILE       : Na__ComponentEditorTools__Gallery__Landing__.js
// PURPOSE    : The gallery's front page: one card for the whole library, then
//              a section per category in Adam's order (Building Parts, Fixtures
//              by Room, Furniture by Room, Vale Garden Houses, then the rest),
//              with a card per type and its count. A card opens the grid on
//              that type; the grid keeps 2D hidden unless the 2D switch is on.
// CREATED    : 10-Dec-2026 (0.6.12)
//
// Adam, 10-Dec-2026: "Create a new landing page ... first card = All then do
// building parts, then fixtures by rooms then furniture by rooms, then vale
// stuff etc, searching / all reverts to the current gallery page (but with 2d
// pre filtered unless toggled off)".
//
// Card pictures: UiIcons__GalleryCards/Card__<Category>__<Type>__.svg, shown
// as images by a relative path from 05__UserInterface. The names are short on
// purpose: the dialog's browser cannot open a path of 260 characters or more. A type with no picture of its own
// borrows the nearest one (NA_ART_ALIASES, then any card for the same type),
// else Generic; a picture missing on disk falls back to Generic too.
//
// =============================================================================

(function () {
    'use strict';

// -----------------------------------------------------------------------------
// REGION | Constants
// -----------------------------------------------------------------------------

    var NA_ART_FOLDER   = '../UiIcons__GalleryCards/';
    var NA_ART_PREFIX   = 'Card__';
    var NA_ART_GENERIC  = 'Generic';

    // The pictures drawn for 0.6.12 (agent contract, section 4).
    var NA_ART_IDS = [
        'All', 'Generic', 'Unclassified',
        'Building__Window', 'Building__Door', 'Building__Wall', 'Building__Floor', 'Building__Roof',
        'Building__Rooflight', 'Building__Staircase', 'Building__Column', 'Building__Beam',
        'Building__Ironmongery', 'Building__Structural',
        'Fixtures__KitchenFixtures', 'Fixtures__BathroomFixtures', 'Fixtures__Heating',
        'Fixtures__Electrical', 'Fixtures__Lighting',
        'Furniture__Lounge', 'Furniture__DiningRoom', 'Furniture__Bedroom', 'Furniture__Kitchen',
        'Furniture__Office', 'Furniture__OutdoorLounge', 'Furniture__OutdoorDining',
        'Furniture__Storage', 'Furniture__HomeBar',
        'ValeGardenHouses__Columns', 'ValeGardenHouses__Ironmongery', 'ValeGardenHouses__RainwaterGoods',
        'ValeGardenHouses__Finial', 'ValeGardenHouses__Cresting', 'ValeGardenHouses__Moulding',
        'InteriorFurnishings__SoftFurnishings', 'InteriorFurnishings__Rugs',
        'InteriorFurnishings__CurtainsAndBlinds', 'InteriorFurnishings__Artwork',
        'InteriorFurnishings__DecorAccessories', 'InteriorFurnishings__IndoorPlants',
        'Environment__Tree', 'Environment__Shrub', 'Environment__Hedge', 'Environment__Planting',
        'Environment__SiteVegetation2D', 'Environment__Landscape', 'Environment__Paving',
        'Environment__SiteBoundary', 'Environment__Vehicle', 'Environment__People',
        'Environment__Vegetation', 'Environment__SceneContext',
        'TextAndNotes__ModelNotes'
    ];

    // Types the library files under another name or another category.
    var NA_ART_ALIASES = {
        'Furniture__HomeOffice'           : 'Furniture__Office',
        'InteriorDecor__BathroomFixtures' : 'Fixtures__BathroomFixtures'
    };

    var NA_ANIMATE_STEP_MS  = 14;
    var NA_ANIMATE_MAX_STEP = 28;

    var NA_ART_SET = {};
    NA_ART_IDS.forEach(function (id) { NA_ART_SET[id] = true; });

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Helpers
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

    function na_plural(count, word) {
        return count + ' ' + word + (count === 1 ? '' : 's');
    }

    // FUNCTION | "Curtains & Blinds" -> "CurtainsAndBlinds", "Site Vegetation 2D" -> "SiteVegetation2D"
    function na_pascal(text) {
        return String(text || '').replace(/&/g, ' And ').split(/[^A-Za-z0-9]+/).filter(Boolean)
            .map(function (word) { return word.charAt(0).toUpperCase() + word.slice(1); }).join('');
    }

    // FUNCTION | The Picture for a Category and Type
    function na_art_id(category, type, keys) {
        if (category === keys.unclassified) return 'Unclassified';
        if (!type || type === keys.no_type) return NA_ART_GENERIC;

        var id = na_pascal(category) + '__' + na_pascal(type);
        if (NA_ART_SET[id])     return id;
        if (NA_ART_ALIASES[id]) return NA_ART_ALIASES[id];

        var suffix = '__' + na_pascal(type);
        for (var i = 0; i < NA_ART_IDS.length; i++) {
            if (NA_ART_IDS[i].slice(-suffix.length) === suffix) return NA_ART_IDS[i];
        }
        return NA_ART_GENERIC;
    }

    function na_art_url(art_id) {
        return NA_ART_FOLDER + NA_ART_PREFIX + art_id + '__.svg';
    }

    // FUNCTION | A Card Picture, Falling Back to Generic, Then to a Plain Tile
    function na_art(art_id, extra_class) {
        var box = document.createElement('span');
        box.className = 'naCET__LandArt' + (extra_class ? ' ' + extra_class : '');

        var img = document.createElement('img');
        img.className = 'naCET__LandArtImg';
        img.alt       = '';
        img.decoding  = 'async';
        img.draggable = false;
        img.addEventListener('error', function () {
            if (art_id !== NA_ART_GENERIC && img.getAttribute('data-na-fallback') !== NA_ART_GENERIC) {
                img.setAttribute('data-na-fallback', NA_ART_GENERIC);
                img.src = na_art_url(NA_ART_GENERIC);
                return;
            }
            img.style.display = 'none';
            box.classList.add('naCET__LandArt--none');
        });
        img.src = na_art_url(art_id);

        box.appendChild(img);
        return box;
    }

    function na_stagger(node, index, animate) {
        if (!animate) return;
        node.classList.add('naCET__Rise');
        node.style.animationDelay = (Math.min(index, NA_ANIMATE_MAX_STEP) * NA_ANIMATE_STEP_MS) + 'ms';
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Builders
// -----------------------------------------------------------------------------

    // FUNCTION | The First Card: the Whole Library
    function na_build_hero(model, handlers) {
        var hero = document.createElement('button');
        hero.type = 'button';
        hero.className = 'naCET__LandHero';
        hero.title = 'Browse every component' + (model.hidden2d && !model.show2d ? ' (2D assets stay hidden until the 2D switch is on)' : '');

        hero.appendChild(na_art('All', 'naCET__LandArt--hero'));

        var text = document.createElement('span');
        text.className = 'naCET__LandHeroText';
        text.appendChild(na_text('span', 'naCET__LandHeroTitle', 'All Components'));
        text.appendChild(na_text('span', 'naCET__LandHeroCount', na_plural(model.total, 'component')));
        if (model.hidden2d && !model.show2d) {
            text.appendChild(na_text('span', 'naCET__LandHeroNote', model.hidden2d + ' 2D assets hidden'));
        }
        hero.appendChild(text);

        var go = document.createElement('span');
        go.className = 'naCET__LandHeroGo';
        go.appendChild(na_text('span', '', 'Browse all'));
        go.appendChild(na_icon('ChevronRight'));
        hero.appendChild(go);

        hero.addEventListener('click', function () { handlers.open({}); });
        return hero;
    }

    // FUNCTION | One Type Card
    function na_build_card(card, model, handlers) {
        var only2d = !card.count && card.count2d > 0;

        var button = document.createElement('button');
        button.type = 'button';
        button.className = 'naCET__LandCard' + (only2d ? ' naCET__LandCard--only2d' : '');

        var tip = card.label + ': ' + na_plural(card.count, 'component');
        if (card.count2d && !model.show2d) tip += ', and ' + card.count2d + ' in 2D (hidden)';
        button.title = tip;

        button.appendChild(na_art(na_art_id(card.category, card.type, model.keys)));
        button.appendChild(na_text('span', 'naCET__LandName', card.label));
        button.appendChild(na_text('span', 'naCET__LandCount', only2d ? card.count2d + ' in 2D' : String(card.count)));

        button.addEventListener('click', function () {
            handlers.open({ category: card.category, type: card.type });
        });
        return button;
    }

    // FUNCTION | One Category Section: Its Heading (Opens the Whole Category) and Its Cards
    function na_build_section(section, model, handlers, counter, animate) {
        var block = document.createElement('section');
        block.className = 'naCET__LandSection';

        var head = document.createElement('div');
        head.className = 'naCET__LandSectionHead';
        head.appendChild(na_text('h3', 'naCET__LandSectionTitle', section.title));
        head.appendChild(na_text('span', 'naCET__LandSectionCount',
            section.count || !section.count2d ? na_plural(section.count, 'component') : section.count2d + ' in 2D'));

        var see_all = document.createElement('button');
        see_all.type = 'button';
        see_all.className = 'naCET__LandSeeAll';
        see_all.title = 'Browse everything in ' + section.title;
        see_all.appendChild(na_text('span', '', 'See all'));
        see_all.appendChild(na_icon('ChevronRight'));
        see_all.addEventListener('click', function () { handlers.open({ category: section.key }); });
        head.appendChild(see_all);
        block.appendChild(head);

        var grid = document.createElement('div');
        grid.className = 'naCET__LandGrid';
        section.cards.forEach(function (card) {
            var node = na_build_card(card, model, handlers);
            na_stagger(node, counter.index++, animate);
            grid.appendChild(node);
        });
        block.appendChild(grid);
        return block;
    }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Public API
// -----------------------------------------------------------------------------

    var Na__ComponentEditorTools__GalleryLanding = {};

    // FUNCTION | Draw the Landing Page Into Its Host
    // model    : from the gallery core (na_landing_model): { loaded, total, hidden2d,
    //            show2d, keys, sections: [ { key, title, count, count2d, cards } ] }
    // handlers : { open(filters), show2d() }
    // options  : { animate } rises the cards in, on arrival only
    Na__ComponentEditorTools__GalleryLanding.Na__ComponentEditorTools__Render = function (host, model, handlers, options) {
        if (!host || !model) return;
        handlers = handlers || {};
        var animate = !!(options && options.animate);

        var frag = document.createDocumentFragment();

        if (!model.loaded) {
            frag.appendChild(na_text('p', 'naComponentEditor__MutedText naCET__LandMessage', 'Loading the library…'));
            host.textContent = '';
            host.appendChild(frag);
            return;
        }

        if (!model.total && !model.hidden2d) {
            frag.appendChild(na_text('p', 'naComponentEditor__MutedText naCET__LandMessage',
                'No components found. Check the library folder in Settings, then Reload Library.'));
            host.textContent = '';
            host.appendChild(frag);
            return;
        }

        var hero = na_build_hero(model, handlers);
        na_stagger(hero, 0, animate);
        frag.appendChild(hero);

        var counter = { index: 1 };
        (model.sections || []).forEach(function (section) {
            if (!section.cards || !section.cards.length) return;
            frag.appendChild(na_build_section(section, model, handlers, counter, animate));
        });

        host.textContent = '';
        host.appendChild(frag);
    };

    window.Na__ComponentEditorTools__GalleryLanding = Na__ComponentEditorTools__GalleryLanding;

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
