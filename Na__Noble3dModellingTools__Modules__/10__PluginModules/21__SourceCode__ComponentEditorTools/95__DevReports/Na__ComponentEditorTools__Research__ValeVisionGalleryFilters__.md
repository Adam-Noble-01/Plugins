# Research: The ValeVision Gallery's Filters UI

`ASSISTANT__ValeVisionGalleryFilters__Researcher`, 10-Dec-2026. For the MANAGER to port into the plugin dialog.

**Read this first.** The ValeVision filters panel is a funnel button and a drawer of **native select dropdowns** that
slides open sideways. It has **no nested groups, no accordion, no chevrons, no chips, no counts, no clear all, no
Escape and no outside click** (searched the whole gallery; CONFIRMED). What is "nested" is only that the dropdowns sit
inside one filters section. Copying it exactly would leave Adam with the same slow dropdowns, so section 6.2 gives a NEW
nested design in the gallery's colours and timings. It is my proposal, not a copy.

Short names: `PG` = `02__Src__AppModules\10__Feature__ProjectGallery\Na__Feature__ProjectGallery__`,
`CSS` = `03__Style__AppStylesheets\Na__CoreUi__Styles__App__.css`,
`VARS` = `03__Style__AppStylesheets\Na__CoreUi__Styles__Variables__.css`.
All under `D:\10_CoreLib__ValeCodebase\WebApps\Vale__VirtualServer\Vale__ValeVisionGallery`.

Scratch files, in `Research__Scratch\`:

```text
VvGallery__Filters__Excerpt__.css            verbatim CSS and variables, with source line numbers
VvGallery__Filters__Excerpt__.js             verbatim JSX and JS, with source line numbers
Na__Icon__FilterFunnel__.svg                 the funnel icon
VvGallery__Filters__NewNestedProposal__.css  NEW design (section 6.2)
VvGallery__Filters__NewNestedProposal__.js   NEW design, plain script
VvGallery__Filters__Demo__.html              both, side by side, on dummy data (open with #open)
VvGallery__Filters__Screenshot__.png         headless Edge, both open
```

## 1. What the User Sees

1. **Closed.** One toolbar row: menu, mode tabs, search box (takes all spare width), My Projects button (some users),
   then a button with a 14 px funnel and "Project Filters". The drawer is zero wide and invisible.
   CONFIRMED `PGMain.jsx:224-256`, `PGFilterPanel.jsx:64-82`, `CSS:339-343`, `CSS:494-507`.
2. **Hover.** The CSS asks for a navy border (`CSS:457-459`), but **no border ever shows**: `--Vale_BorderMedium` is not
   defined anywhere, so `border: 2px solid var(--Vale_BorderMedium)` is void. CONFIRMED (computed `none 0px` on both the
   button and the selects in the demo). The same variable is used on the search box and selects.
3. **Opening (click).** Three things at once: the button turns grey (`#e8e8e8`, `CSS:472-475`); its label shrinks to
   zero width and fades (width 0.3 s, fade 0.2 s, `CSS:477-492`), leaving a funnel-only button; the drawer widens from
   0 to a 720 px cap (0.3 s) while fading in (0.25 s) and gaining 14.4 px left padding (`CSS:503-514`). The search box
   is `flex: 1`, so it shrinks smoothly as the drawer takes room. CONFIRMED.
4. **Open.** Three dropdowns in a row, no visible labels (`CSS:404-406`): All Artists, All Designers, sort order
   ("Date - Newest First"). The real width is about 643 px. CONFIRMED `PGFilterControls.jsx:52-95`,
   `PGSortControls.jsx:36-58`.
5. **Nested groups.** None. CONFIRMED.
6. **A choice made.** The grid re-filters at once, with no apply button and no animation. The only sign is the dropdown's
   own text. CONFIRMED `PGMain.jsx:147-160`, `208-213`.
7. **Chips, counts, clear all.** None. The only "clear" is the × in the search box, shown while it has text
   (`PGSearchBox.jsx:55-64`). Switching gallery tab resets search, artist and designer (`PGMain.jsx:165-171`). CONFIRMED.
8. **Closing.** Only by clicking the funnel again; the animation runs in reverse. Choices stay applied, with nothing on
   the closed button to say so. CONFIRMED `PGFilterPanel.jsx:55-57` (no other `setIsOpen`).
9. **1300 px and narrower.** The open drawer drops to its own full-width row and the dropdowns wrap. Height snaps
   (`max-height: 0` to `none` cannot animate). CONFIRMED `CSS:2009-2049`; the snap is INFERRED.

## 2. The Markup

`PGFilterPanel.jsx:62-101`, verbatim (comments trimmed):

```jsx
<div className="filter-panel">
    <button
        className={`filter-panel__toggle${isOpen ? ' filter-panel__toggle--open' : ''}`}
        onClick={handleToggle}
        aria-expanded={isOpen}
        aria-label={isOpen ? 'Close project filters' : 'Open project filters'}
        type="button"
    >
        <img src={ValeVisionGallery__FilterPanel__FUNNEL_ICON_SRC} alt="" className="filter-panel__toggle-icon"
             aria-hidden="true" width="14" height="14" />
        <span className={`filter-panel__toggle-text${isOpen ? ' filter-panel__toggle-text--hidden' : ''}`}>
            Project Filters
        </span>
    </button>
    <div className={`filter-panel__drawer${isOpen ? ' filter-panel__drawer--open' : ''}`} aria-hidden={!isOpen}>
        <FilterControls ... />
        <SortControls ... />
    </div>
</div>
```

Each dropdown (`PGFilterControls.jsx:54-73`):

```jsx
<div className="project-gallery__sort-control">
    <label htmlFor="filter-artist-select" className="project-gallery__sort-label">Artist:</label>
    <select id="filter-artist-select" className="project-gallery__sort-select" value={filterArtist}
            onChange={handleArtistChange} aria-label="Filter projects by concept artist">
        <option value="all">All Artists</option>
        {artistOptions.map(artist => (<option key={artist} value={artist}>{artist}</option>))}
    </select>
</div>
```

## 3. The CSS

Panel rules, `CSS:433-514`, verbatim values (trailing comments removed; the commented original is in the excerpt file):

```css
.filter-panel { display: flex; align-items: center; flex: 0 0 auto; }
.filter-panel__toggle {
    display: flex; align-items: center; gap: 6px;
    padding: var(--Vale_Spacing_Small) var(--Vale_Spacing_Medium);
    font-size: var(--Vale_FontSize_Standard); font-family: var(--Vale_FontFamily);
    font-weight: var(--Vale_FontWeight_Regular); color: var(--Vale_TextPrimary);
    background: var(--Vale_BackgroundWhite);
    border: var(--Vale_BorderWidth) solid var(--Vale_BorderMedium);
    border-radius: var(--Vale_BorderRadius); cursor: pointer;
    transition: all var(--Vale_Transition_Fast); white-space: nowrap; line-height: 1;
}
.filter-panel__toggle:hover { border-color: var(--Vale_PrimaryBrand); }
.filter-panel__toggle:focus { outline: none; border-color: var(--Vale_PrimaryBrand); box-shadow: 0 0 0 3px rgba(23, 43, 58, 0.1); }
.filter-panel__toggle-icon  { display: block; flex-shrink: 0; }
.filter-panel__toggle--open { border-color: var(--Vale_PrimaryBrand); background: var(--Vale_HoverBackground); }
.filter-panel__toggle-text {
    display: inline-block; max-width: 100px; opacity: 1; overflow: hidden;
    transition: max-width var(--Vale_Transition_Standard), opacity 0.2s ease, margin-left var(--Vale_Transition_Standard);
    margin-left: 2px;
}
.filter-panel__toggle-text--hidden { max-width: 0; opacity: 0; margin-left: 0; }
.filter-panel__drawer {
    display: flex; align-items: center; gap: var(--Vale_Spacing_Medium);
    padding-left: 0; max-width: 0; opacity: 0; overflow: hidden; pointer-events: none;
    transition: max-width var(--Vale_Transition_Standard), opacity 0.25s ease, padding-left var(--Vale_Transition_Standard);
    box-sizing: content-box;
}
.filter-panel__drawer--open { max-width: 720px; opacity: 1; padding-left: var(--Vale_Spacing_Medium); pointer-events: auto; }
```

Dropdowns, `CSS:398-429`:

```css
.project-gallery__sort-control { display: flex; align-items: center; flex: 0 0 auto; }
.project-gallery__sort-label   { display: none; }
.project-gallery__sort-select {
    padding: var(--Vale_Spacing_Small) var(--Vale_Spacing_Medium);
    font-size: var(--Vale_FontSize_Standard); font-family: var(--Vale_FontFamily); color: var(--Vale_TextPrimary);
    background: var(--Vale_BackgroundWhite); border: var(--Vale_BorderWidth) solid var(--Vale_BorderMedium);
    border-radius: var(--Vale_BorderRadius); cursor: pointer; transition: all var(--Vale_Transition_Fast); min-width: 200px;
}
.project-gallery__sort-select:hover { border-color: var(--Vale_PrimaryBrand); }
.project-gallery__sort-select:focus { outline: none; border-color: var(--Vale_PrimaryBrand); box-shadow: 0 0 0 3px rgba(23, 43, 58, 0.1); }
```

Narrow reflow, `CSS:2009-2049`:

```css
@media (max-width: 1300px) {
    .project-gallery__controls-left { flex-wrap: wrap; }
    .filter-panel { display: contents; }
    .filter-panel__toggle { order: 5; }
    .filter-panel__drawer { order: 6; flex-wrap: wrap; row-gap: var(--Vale_Spacing_Small); max-height: 0; align-self: center; }
    .filter-panel__drawer--open { flex-basis: 100%; max-width: 100%; width: 100%; max-height: none; padding-left: 0; }
    .filter-panel__drawer .project-gallery__sort-control { flex: 1 1 220px; min-width: 0; margin-left: 0; }
    .filter-panel__drawer .project-gallery__sort-select  { width: 100%; min-width: 0; }
}
```

Variables read (`VARS:31-76`). `--Vale_UIScale` is `0.9`:

| Variable | Value | Computed |
|---|---|---|
| `--Vale_PrimaryBrand`, `--Vale_TextPrimary` | `#172b3a` | |
| `--Vale_BackgroundWhite` | `#ffffff` | |
| `--Vale_BackgroundLight` (page) | `#f5f5f5` | |
| `--Vale_HoverBackground` | `#e8e8e8` | |
| `--Vale_BorderLight` | `#cccccc` | |
| `--Vale_BorderMedium` | **not defined** | border does not render |
| `--Vale_BorderWidth` | `2px` | |
| `--Vale_BorderRadius` | `calc(8px * 0.9)` | 7.2 px |
| `--Vale_Spacing_Small` / `Medium` | `calc(8px / 16px * 0.9)` | 7.2 / 14.4 px |
| `--Vale_FontSize_Standard` | `calc(14px * 0.9)` | 12.6 px |
| `--Vale_FontWeight_Regular` | `400` | |
| `--Vale_FontFamily` | `'Open Sans', sans-serif` | |
| `--Vale_Transition_Fast` / `Standard` | `0.15s ease` / `0.3s ease` | |

Global reset the panel relies on (`CSS:27-31`): `* { box-sizing: border-box; margin: 0; padding: 0; }`.

### 3.1 Animations, All of Them

| What | Property | Duration and easing | Where |
|---|---|---|---|
| Button hover, focus, open colour | `all` | 0.15 s ease | `CSS:452` |
| Label collapse | `max-width` 100 px to 0, `margin-left` 2 px to 0 | 0.3 s ease | `CSS:482-484` |
| Label fade | `opacity` | 0.2 s ease | `CSS:483` |
| Drawer width | `max-width` 0 to 720 px, `padding-left` 0 to 14.4 px | 0.3 s ease | `CSS:503-505` |
| Drawer fade | `opacity` | 0.25 s ease | `CSS:504` |
| Dropdown hover, focus | `all` | 0.15 s ease | `CSS:417` |

No `@keyframes` and no staggering belong to the filters. INFERRED: because the content is about 643 px and the cap is
720 px, the visible opening finishes a little before 0.3 s, and closing starts after a very short pause.

## 4. The JS

State and open/close (`PGFilterPanel.jsx:49-57`):

```js
const [isOpen, setIsOpen] = React.useState(false);                 // closed on every mount; not saved
const handleToggle = () => { setIsOpen(prev => !prev); };
```

Filter state lives in the parent, not the panel (`PGMain.jsx:76-80`): `sortBy='date-newest'`, `searchTerm=''`,
`filterArtist='all'`, `filterDesigner='all'`. Apply is a plain chain on every render (`PGMain.jsx:208-213`):
mode, then My Projects, then artist, then designer, then sort, then search. Each filter is
`value === 'all' ? list : list.filter(...)` (`PGMain.jsx:54-67`).

Search (`05__AppUtils\Na__AppUtils__SearchFilter.js:38-54`): lower-case, trimmed substring against name, display name
and code; no debounce on filtering.

Async: only the option lists, loaded once from the master config (`PGMain.jsx:116-123`).

Outside click and Escape: **not in the filter panel**. The one pattern in the gallery toolbar is the hamburger menu
(`PGHamburgerMenu.jsx:75-91`): a `mousedown` listener on `document`, added while open, closing if the target is outside.

## 5. Icons and Fonts

- Funnel: `04__Assets__AppGraphics\Na__Icon__FilterFunnel__.svg`, 14 x 14, one stroked path, `#172b3a`, width 1.2,
  round caps and joins: `d="M1.5 2.5h11l-4 5v3.5l-3-1.5V7.5z"`. Copied to the scratch folder. For the plugin, use the
  WORKER's `Filters` icon instead.
- Search clear: a text `×` at 24 px, not an icon (`PGSearchBox.jsx:62`).
- Dropdown arrows: the browser's own.
- Font: Open Sans, with `sans-serif` fallback. The plugin dialog uses `"Segoe UI", Arial, sans-serif`; keep that.

## 6. Port Guide

### 6.1 Dependencies and Traps

1. React only toggles class names. In plain script, toggle `filter-panel__drawer--open`, `filter-panel__toggle--open`
   and `filter-panel__toggle-text--hidden`, and set `aria-expanded` (the demo does it in eight lines).
2. No network, no library, no ES module needed. Everything is CSS transitions.
3. Define the border colour yourself (`#cccccc`), or the controls have no edge on the plugin's white toolbar.
4. Scope the variables (or hard-code the computed values above) so they do not collide with the plugin's CSS. Do not
   copy the global `*` reset into the dialog.
5. The closed drawer's selects can still be reached with Tab (`aria-hidden` only). Use `visibility: hidden` or `inert`.
6. The drawer is `overflow: hidden`, so any custom popover inside it would be clipped. Native selects are not.
7. Do not rebuild the panel's HTML on each filter change, or the transitions restart. Change classes only.

### 6.2 NEW Design: Nested Panel (not in ValeVision)

My default for Adam's "nest those in a filters section ... nested menu and its animations":

1. **Toggle:** the ValeVision button exactly (label collapses, grey when open).
2. **Panel below the toolbar,** opening with `grid-template-rows: 0fr` to `1fr` over 0.3 s ease plus a 0.25 s fade, so
   it has the gallery's motion with no guessed `max-height`.
3. **Groups:** Folder, Category. Each has a header with a chevron that turns 90 degrees. Under Category, each category
   has its own chevron revealing its Types, so Type needs no group of its own.
4. **Options** are one-click buttons with a count on the right; selected is white on navy (the gallery's "a filter is
   on" look, `CSS:548-552`). Click again to clear. A new category drops the old type.
5. **Chips** sit outside the panel so they stay visible when it is closed, each with ×, then Clear all.
6. **Escape** and **outside click** close it (the hamburger pattern).

```html
<button class="filter-panel__toggle" id="na-toggle" type="button">
    <span data-na-icon="Filters"></span><span class="filter-panel__toggle-text">Filters</span>
</button>
<div class="na-chips" id="na-chips"></div>
<div class="na-filters"><div class="na-filters__inner"><div class="na-filters__card" id="na-panel"></div></div></div>
```

```js
naFiltersInit({ toggle, panel, chips, data, onChange: function (state) { /* re-filter the grid */ } });
// state = { folder:{value,label}, category:{value,label}, type:{value,label} }; a missing key means "all"
```

The full CSS and JS are the two `NewNestedProposal` files; the data shape is at the top of the JS. They run in the demo
(headless Edge, Category and Fixtures expanded, chips showing). NOT tested: inside SketchUp's HtmlDialog, the close
animation by eye, Escape and outside click, and long lists (the card scrolls at 60 vh). The chevron is inline SVG in
the JS; swap it for the `ChevronRight` icon. Add the 2D toggle beside the funnel, not inside the panel, so its state is
always visible.
