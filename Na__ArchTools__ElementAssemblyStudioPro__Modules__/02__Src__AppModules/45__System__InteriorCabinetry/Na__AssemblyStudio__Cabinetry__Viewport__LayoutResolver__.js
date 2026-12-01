// =============================================================================
// ELEMENT ASSEMBLY STUDIO PRO - INTERIOR CABINETRY SYSTEM - LAYOUT RESOLVER (JS)
// =============================================================================
//
// FILE       : Na__AssemblyStudio__Cabinetry__Viewport__LayoutResolver__.js
// NAMESPACE  : window.Na__Cabinetry__LayoutResolver
// AUTHOR     : Noble Architecture
// PURPOSE    : Turns one cabinet configuration into the position and size of
//              every part, in millimetres: carcass panels, top rails, back,
//              shelves, the fronts and their style, drawer boxes, the plinth,
//              the leg points and the handle anchors. Pure maths, no DOM.
// CREATED    : 29-Oct-2026
//
// ONE SET OF RULES, TWO LANGUAGES
// - The elevation and section previews draw from this file.
// - Na__AssemblyStudio__Cabinetry__LayoutResolver__.rb applies the same rules
//   in Ruby and the geometry builders build from its result. The CabinetLayout
//   spec runs both over the same configurations and fails on any difference,
//   so a rule changed here must be changed there too.
//
// UNIT FRAME (millimetres)
// - Origin : the BACK-LEFT corner of the carcass, at FLOOR level, on the wall
//            line. Every unit type shares the floor datum, so a wall unit is
//            built 1400 up inside its own frame and runs line up by type.
// - X      : along the run, 0 to the width (left to right seen from the front)
// - Y      : depth. The carcass fills -depth..0, the fronts sit in front of
//            it (more negative), so the unit faces -Y like SketchUp's Front view.
// - Z      : up from the floor.
//
// HANDLE ANCHORS
// - A handle is placed by the point one of its ends (or its centre) must sit
//   on, so the layout does not depend on the length of the chosen handle:
//     anchor 'top' / 'bottom' / 'left' / 'right' = that end of the bar
//     anchor 'centre'                             = the handle's centre
//   The builders and the preview offset by half the handle's own length.
//
// NAMING CONVENTION:
// - All custom identifiers use Na_ / na_ prefix.
//
// =============================================================================

(function () {
    'use strict';

// -----------------------------------------------------------------------------
// REGION | Construction Allowances (not user settings)
// -----------------------------------------------------------------------------

    const NA_KEY_PREFIX                 = 'Na__CabinetConfig__';
    const NA_AUTO_PAIR_OVER_MM          = 600;    // <-- UK single doors stop at 600; wider units take a pair
    const NA_MIN_DOOR_WIDTH_MM          = 100;
    const NA_MIN_FRONT_HEIGHT_MM        = 60;
    const NA_SHAKER_MIN_PANEL_MM        = 30;    // <-- Smallest centre panel worth recessing
    const NA_SHAKER_MIN_FRAME_MM        = 15;    // <-- Below this the front is left flat
    const NA_GROOVE_MIN_LAND_MM         = 20;    // <-- Solid front needed beyond the groove
    const NA_GROOVE_MIN_BACK_MM         = 3;     // <-- Front left behind the deepest point of the groove
    const NA_SHELF_MIN_GAP_MM           = 40;
    const NA_SHELF_GRID_MM              = 5;       // <-- V2.7.12 (as the Ruby twin)
    const NA_RUNNER_CLEARANCE_MM        = 13;    // <-- Side-mount runner space each side of a drawer box (UK 12.5)
    const NA_DRAWER_SIDE_MM             = 15;
    const NA_DRAWER_BASE_MM             = 6;
    const NA_DRAWER_BELOW_FRONT_TOP_MM  = 30;    // <-- Box top sits this far below its front's top
    const NA_DRAWER_ABOVE_FRONT_BASE_MM = 15;    // <-- Box bottom sits this far above its front's bottom
    const NA_DRAWER_CARCASS_CLEAR_MM    = 5;     // <-- Box kept clear of the base panel and the top
    const NA_DRAWER_LENGTH_STEP_MM      = 50;    // <-- Drawer boxes come in 50s (500 in a 560 carcass)
    const NA_DRAWER_REAR_CLEAR_MM       = 10;
    const NA_DRAWER_MIN_WIDTH_MM        = 100;
    const NA_DRAWER_HANDLE_DROP_MM      = 70;    // <-- Drawer handle centre at most this far below the front top
    const NA_TALL_HANDLE_HEIGHT_MM      = 1050;  // <-- Handle centre above the floor on a full height tall door
    const NA_TALL_HANDLE_HALF_MM        = 100;   // <-- Clearance kept for the bar when that centre is clamped
    const NA_LEG_MIN_HEIGHT_MM          = 80;    // <-- No legs below this plinth height
    const NA_LEG_BEHIND_PLINTH_MM       = 35;    // <-- Front leg centre behind the plinth's back face
    const NA_LEG_BEHIND_BACK_MM         = 35;    // <-- Back leg centre in front of a set-in back panel
    const NA_LEG_MIN_ROW_GAP_MM         = 40;
    const NA_MIDDLE_LEGS_OVER_MM        = 900;   // <-- 1000 units get a middle pair of legs
    const NA_PLINTH_MIN_HEIGHT_MM       = 20;
    const NA_RAIL_DIAMETER_MM           = 25;
    const NA_APPLIANCE_SLOT_MM          = 600;   // <-- V2.7.6: library appliances are modelled for a 600 slot
    const NA_NO_APPLIANCE               = 'None';
    const NA_BENCH_MIN_BAY_MM           = 150;     // <-- V2.7.12 (as the Ruby twin)
    const NA_BENCH_MIN_LEG_HEIGHT_MM    = 100;
    const NA_BENCH_SHELF_CLEAR_MM       = 60;
    const NA_SHAKER_MID_MIN_PANEL_MM    = 60;
    const NA_SHAKER_MID_MIN_BAR_MM      = 8;     // <-- V2.7.15: narrowest horizontal glazing bar / muntin
    const NA_DOUBLE_HANGING_MIN_MM      = 900;   // <-- V2.7.15: minimum clear height for double hanging rails
    const NA_MIRROR_MIN_CLEAR_MM        = 40;    // <-- V2.7.15: clear depth required in front of a mirror back
    const NA_SECTION_FRONT_OPTIONS      = ['None', 'Open', 'Doors', 'SolidDoors', 'GlassDoors', 'MirrorDoors', 'Drawers'];
    const NA_SECTION1_FRONT_OPTIONS     = ['Open', 'Doors', 'SolidDoors', 'GlassDoors', 'MirrorDoors', 'Drawers'];
    const NA_SECTION_INTERIOR_OPTIONS   = ['Shelves', 'Hanging', 'DoubleHanging', 'Empty'];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Config Readers
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Every Descriptor Array of the Cabinetry Tab
    // ------------------------------------------------------------
    function na_descriptor_arrays() {
        const root = (typeof window !== 'undefined') ? window : {};
        return [
            root.NA_CABINET_PRODUCT_CONFIG, root.NA_CABINET_SIZE_CONFIG, root.NA_CABINET_FRONTS_CONFIG,
            root.NA_CABINET_INTERIOR_CONFIG, root.NA_CABINET_CARCASS_CONFIG, root.NA_CABINET_PLINTH_CONFIG,
            root.NA_CABINET_HARDWARE_CONFIG, root.NA_CABINET_FINISH_CONFIG, root.NA_CABINET_OUTPUT_CONFIG
        ].filter(Array.isArray);
    }
    // ---------------------------------------------------------------

    let na_defaults_cache = null;

    // HELPER FUNCTION | The Descriptor Default of One Key
    // ------------------------------------------------------------
    function na_default_of(key) {
        if (!na_defaults_cache) {
            na_defaults_cache = {};
            na_descriptor_arrays().forEach(list => list.forEach(descriptor => {
                if (descriptor && descriptor.id) na_defaults_cache[descriptor.id] = descriptor.default;
            }));
        }
        return na_defaults_cache[NA_KEY_PREFIX + key];
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Read a Number, Falling Back to the Default, Clamped
    // ------------------------------------------------------------
    function na_number(cfg, key, min, max) {
        const raw   = cfg[NA_KEY_PREFIX + key];
        let   value = Number((raw === undefined || raw === null || raw === '') ? na_default_of(key) : raw);
        if (!isFinite(value)) value = Number(na_default_of(key));
        if (!isFinite(value)) value = min;
        return Math.min(max, Math.max(min, value));
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Read One of a Set of Strings, Falling Back to the Default
    // ------------------------------------------------------------
    function na_choice(cfg, key, allowed) {
        const raw = cfg[NA_KEY_PREFIX + key];
        if (allowed.indexOf(String(raw)) !== -1) return String(raw);
        const fallback = String(na_default_of(key));
        return allowed.indexOf(fallback) !== -1 ? fallback : allowed[0];
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Read a Boolean (Anything But false Is On), With Default
    // ------------------------------------------------------------
    function na_flag(cfg, key) {
        const raw = cfg[NA_KEY_PREFIX + key];
        if (raw === undefined || raw === null) return na_default_of(key) !== false;
        return raw !== false && raw !== 'false';
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Read a Free Text Value, With Default
    // ------------------------------------------------------------
    function na_text(cfg, key) {
        const raw = cfg[NA_KEY_PREFIX + key];
        if (raw === undefined || raw === null || String(raw).trim() === '') return String(na_default_of(key) || '');
        return String(raw).trim();
    }
    // ---------------------------------------------------------------

    // FUNCTION | Resolve Every Value the Layout Uses, Defaulted and Clamped
    // ------------------------------------------------------------
    // @param  {Object} cfg - A Na__CabinetConfiguration block (UI or saved)
    // @return {Object}       Plain values in mm, plus the chosen options
    function na_effective(cfg) {
        cfg = cfg || {};
        const type   = na_choice(cfg, 'UnitType', ['Base', 'Wall', 'Tower']);
        const isBase = type === 'Base';
        const isWall = type === 'Wall';

        const height = isWall ? na_number(cfg, 'WallHeight_mm', 100, 3500)
                     : (isBase ? na_number(cfg, 'BaseHeight_mm', 100, 3500) : na_number(cfg, 'TowerHeight_mm', 100, 3500));
        const depth  = isWall ? na_number(cfg, 'WallDepth_mm', 100, 1200)
                     : (isBase ? na_number(cfg, 'BaseDepth_mm', 100, 1200) : na_number(cfg, 'TowerDepth_mm', 100, 1200));
        const board  = na_number(cfg, 'BoardThickness_mm', 6, 50);
        const layout = isWall ? na_choice(cfg, 'WallFrontLayout', ['Doors', 'Open'])
                     : (isBase ? na_choice(cfg, 'BaseFrontLayout', ['Doors', 'DrawerDoors', 'Drawers', 'BelfastSink', 'Open', 'Bench'])
                               : na_choice(cfg, 'TowerFrontLayout', ['Doors', 'SplitDoors', 'Sections', 'Housing', 'Open']));
        // V2.7.5 (as the Ruby twin): a floor unit with neither a plinth nor legs
        // stands on the floor; on legs alone it keeps its height.
        // V2.7.12 (as the Ruby twin): a Bench stands on its own legs on the floor.
        const raised = (isBase && layout === 'Bench') ? false : (na_flag(cfg, 'PlinthEnabled') || na_flag(cfg, 'LegsEnabled'));

        return {
            type            : type,
            width           : na_number(cfg, 'Width_mm', 50, 3000),
            height          : height,
            depth           : depth,
            zBase           : isWall ? na_number(cfg, 'WallMountHeight_mm', 0, 4000) : (raised ? na_number(cfg, 'PlinthHeight_mm', 0, 400) : 0),
            board           : board,
            back            : na_number(cfg, 'BackPanelThickness_mm', 0, 40),
            backInset       : Math.min(na_number(cfg, 'BackPanelInset_mm', 0, 200), depth / 2),
            topConstruction : isBase ? na_choice(cfg, 'BaseTopConstruction', ['Rails', 'TopPanel']) : 'TopPanel',
            railDepth       : na_number(cfg, 'TopRailDepth_mm', 20, 400),
            layout          : layout,
            style           : na_choice(cfg, 'DoorStyle', ['Flat', 'Shaker', 'Recessed', 'Handleless']),
            doorInfill      : na_choice(cfg, 'DoorPanelInfill', ['Solid', 'Glass', 'Mirror']),
            doorCount       : na_choice(cfg, 'DoorCount', ['Auto', '1', '2', '3']),
            hinge           : na_choice(cfg, 'HingeSide', ['Left', 'Right']),
            drawerCount     : Math.round(na_number(cfg, 'DrawerCount', 1, 8)),
            drawerLayout    : na_choice(cfg, 'DrawerLayout', ['Graduated', 'Equal']),
            topDrawer       : na_number(cfg, 'TopDrawerHeight_mm', 40, 600),
            splitUpper      : na_number(cfg, 'SplitUpperHeight_mm', 100, 3000),
            belfastSinkH    : na_number(cfg, 'BelfastSinkHeight_mm', 150, 350),
            belfastBearerT  : na_number(cfg, 'BelfastBearerThickness_mm', 20, 60),
            frontThickness  : na_number(cfg, 'DoorThickness_mm', 6, 50),
            gap             : na_number(cfg, 'DoorGap_mm', 0, 20),
            shakerFrame     : na_number(cfg, 'ShakerFrameWidth_mm', 10, 300),
            shakerRecess    : na_number(cfg, 'ShakerPanelRecess_mm', 1, 30),
            grooveWidth     : na_number(cfg, 'GrooveWidth_mm', 4, 80),
            grooveDepth     : na_number(cfg, 'GrooveDepth_mm', 2, 40),
            grooveOffset    : na_number(cfg, 'GrooveOffset_mm', 0, 200),
            shelves         : Math.round(isWall ? na_number(cfg, 'WallShelfCount', 0, 20)
                                       : (isBase ? na_number(cfg, 'BaseShelfCount', 0, 20) : na_number(cfg, 'TowerShelfCount', 0, 20))),
            towerInterior   : (type === 'Tower') ? na_choice(cfg, 'TowerInterior', ['Shelves', 'Hanging', 'DoubleHanging']) : 'Shelves',
            shelfMaterial   : na_choice(cfg, 'ShelfMaterialType', ['Carcass', 'Glass']),
            glassShelfT     : na_number(cfg, 'GlassShelfThickness_mm', 6, 20),
            mirrorBack      : na_choice(cfg, 'MirrorBack', ['None', 'OpenZones', 'Full']),
            mirrorBackT     : na_number(cfg, 'MirrorBackThickness_mm', 4, 25),
            hatShelfDrop    : na_number(cfg, 'HatShelfDrop_mm', 0, 1500),
            railDrop        : na_number(cfg, 'RailDropBelowShelf_mm', 0, 500),
            shelfSetback    : na_number(cfg, 'ShelfSetback_mm', 0, 300),
            plinthEnabled   : na_flag(cfg, 'PlinthEnabled'),
            plinthByRun     : cfg[NA_KEY_PREFIX + 'PlinthByRun'] === true || cfg[NA_KEY_PREFIX + 'PlinthByRun'] === 'true',   // <-- V2.7.6 (as the Ruby twin)
            housingBase     : na_number(cfg, 'HousingApertureBase_mm', 0, 3000),
            housingLower    : na_text(cfg, 'HousingLowerAppliance'),
            housingLowerAp  : na_number(cfg, 'HousingLowerAperture_mm', 50, 1500),
            housingUpper    : na_text(cfg, 'HousingUpperAppliance'),
            housingUpperAp  : na_number(cfg, 'HousingUpperAperture_mm', 50, 1500),
            housingThird    : na_text(cfg, 'HousingThirdAppliance'),             // <-- V2.7.8: slots 3 and 4 up the stack (as the Ruby twin)
            housingThirdAp  : na_number(cfg, 'HousingThirdAperture_mm', 50, 1500),
            housingFourth   : na_text(cfg, 'HousingFourthAppliance'),
            housingFourthAp : na_number(cfg, 'HousingFourthAperture_mm', 50, 1500),
            housingBelow    : na_choice(cfg, 'HousingBelowFront', ['Door', 'Filler']),
            plinthSetback   : na_number(cfg, 'PlinthSetback_mm', 0, 400),
            plinthThickness : na_number(cfg, 'PlinthThickness_mm', 3, 60),
            legsEnabled     : na_flag(cfg, 'LegsEnabled'),
            legSideInset    : na_number(cfg, 'LegSideInset_mm', 0, 500),
            legBackInset    : na_number(cfg, 'LegBackInset_mm', 0, 500),
            legKey          : na_text(cfg, 'LegAssetKey'),
            handleKey       : na_text(cfg, 'HandleAssetKey'),
            handleDirection : na_choice(cfg, 'HandleOrientation', ['Auto', 'Vertical', 'Horizontal']),
            handleVerticalAlign : na_choice(cfg, 'HandleVerticalAlign', ['Auto', 'Top', 'Centre', 'Bottom']),
            handleEdgeInset : na_number(cfg, 'HandleEdgeInset_mm', 0, 500),
            handleEndInset  : na_number(cfg, 'HandleEndInset_mm', 0, 1000),
            handleCentreH   : na_number(cfg, 'HandleCentreHeight_mm', 0, 3000),   // <-- V2.7.12 (as the Ruby twin)
            drawerBoxes     : na_flag(cfg, 'DrawerBoxesEnabled'),
            // V2.7.8 (as the Ruby twin): fronts off the carcass front, and the Handleless style
            frontStandoff   : na_number(cfg, 'FrontStandoff_mm', 0, 10),
            handleGap       : na_number(cfg, 'HandleGap_mm', 5, 80),
            hlGrooveH       : na_number(cfg, 'HandleGrooveHeight_mm', 0, 80),
            hlGrooveD       : na_number(cfg, 'HandleGrooveDepth_mm', 0, 40),
            hlGrooveR       : na_number(cfg, 'HandleGrooveFillet_mm', 0, 20),
            wallOverhang    : na_number(cfg, 'HandleWallOverhang_mm', 0, 80),
            wallDownstand   : na_flag(cfg, 'HandleWallDownstand'),
            wallRailDepth   : na_number(cfg, 'HandleWallRailDepth_mm', 10, 200),
            band            : na_number(cfg, 'HandleBand_mm', 5, 80),
            bandDownstand   : na_flag(cfg, 'HandleBandDownstand'),
            bandDownstandH  : na_number(cfg, 'HandleBandDownstandHeight_mm', 10, 300),
            // V2.7.12 / V2.7.15 (as the Ruby twin): Shaker mid rails, multi-section tower stack, and Bench
            shakerMidRail   : na_choice(cfg, 'ShakerMidRail', ['None', 'One', 'Two', 'Three']),
            shakerMidH      : na_number(cfg, 'ShakerMidRailHeight_mm', 0, 3000),
            shakerMidW      : na_number(cfg, 'ShakerMidRailWidth_mm', 0, 150),
            sections        : [1, 2, 3, 4].map(function (idx) {
                return {
                    index   : idx,
                    front   : na_choice(cfg, 'Section' + idx + 'Front', idx === 1 ? NA_SECTION1_FRONT_OPTIONS : NA_SECTION_FRONT_OPTIONS),
                    height  : na_number(cfg, 'Section' + idx + 'Height_mm', 0, 3000),
                    interior: na_choice(cfg, 'Section' + idx + 'Interior', NA_SECTION_INTERIOR_OPTIONS),
                    count   : Math.round(na_number(cfg, 'Section' + idx + 'Count', 0, 10))
                };
            }),
            benchBays       : Math.round(na_number(cfg, 'BenchBays', 1, 12)),
            benchLeg        : na_number(cfg, 'BenchLegSize_mm', 20, 150),
            benchTopT       : na_number(cfg, 'BenchTopThickness_mm', 10, 100),
            benchOverhang   : na_number(cfg, 'BenchTopOverhang_mm', 0, 200),
            benchEndOver    : na_number(cfg, 'BenchTopEndOverhang_mm', 0, 300),
            benchApronH     : na_number(cfg, 'BenchApronHeight_mm', 0, 300),
            benchShelfH     : na_number(cfg, 'BenchShelfHeight_mm', 0, 1000),
            benchShelfT     : na_number(cfg, 'BenchShelfThickness_mm', 10, 60),
            benchRailH      : na_number(cfg, 'BenchShelfRailHeight_mm', 0, 200)
        };
    }
    // ---------------------------------------------------------------

    // FUNCTION | Is the Door Style Handleless (V2.7.8)
    // ------------------------------------------------------------
    function na_is_handleless(v) { return v.style === 'Handleless'; }
    // ---------------------------------------------------------------

    // FUNCTION | Does This Unit Have Any Fronts (V2.7.15, as the Ruby twin)
    // ------------------------------------------------------------
    function na_has_fronts(v) {
        if (v.layout === 'Open' || (v.type === 'Base' && v.layout === 'Bench')) return false;
        if (v.type === 'Tower' && v.layout === 'Sections') {
            return (v.sections || []).some(function (sec) { return sec.front !== 'None' && sec.front !== 'Open'; });
        }
        return true;
    }
    // ---------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Small Builders
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | One Board as an Axis-Aligned Box (mm)
    // ------------------------------------------------------------
    function na_box(name, role, x0, x1, y0, y1, z0, z1, material) {
        const box = { name: name, role: role, x0: x0, x1: x1, y0: y0, y1: y1, z0: z0, z1: z1 };
        if (material) box.material = material;
        return box;
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Does a Box Have Real Volume
    // ------------------------------------------------------------
    function na_box_ok(box) {
        return (box.x1 - box.x0) > 0.01 && (box.y1 - box.y0) > 0.01 && (box.z1 - box.z0) > 0.01;
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Spread n Shelves Evenly Through a Height Range
    // ------------------------------------------------------------
    // Returns the bottom face of each shelf, lowest first. Drops shelves
    // until each opening is at least NA_SHELF_MIN_GAP_MM tall.
    function na_shelf_levels(zBottom, zTop, count, thickness) {
        let n = Math.max(0, count);
        while (n > 0 && ((zTop - zBottom) - n * thickness) / (n + 1) < NA_SHELF_MIN_GAP_MM) n -= 1;
        const gap    = ((zTop - zBottom) - n * thickness) / (n + 1);
        const levels = [];
        for (let k = 1; k <= n; k += 1) {
            // V2.7.12 (as the Ruby twin): each top to the nearest 5, kept only inside the space.
            const z       = zBottom + k * gap + (k - 1) * thickness;
            const snapped = Math.round((z + thickness) / NA_SHELF_GRID_MM) * NA_SHELF_GRID_MM - thickness;
            levels.push((snapped > zBottom && snapped + thickness < zTop) ? snapped : z);
        }
        return levels;
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Two-Digit Part Number
    // ------------------------------------------------------------
    function na_pad(index) {
        return (index < 10 ? '0' : '') + index;
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Is the Chosen Handle a Knob (Placed by Its Centre)
    // ------------------------------------------------------------
    function na_is_knob(handleKey) {
        return /__Knob__/i.test(String(handleKey || ''));
    }
    // ---------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Carcass
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Bearer Underside and Sink Bearing Deck for BelfastSink (V2.7.11)
    // ------------------------------------------------------------
    function na_belfast_levels(v) {
        const z0 = v.zBase;
        const z1 = v.zBase + v.height;
        const t  = v.board;
        const minSinkZ = z0 + t + v.belfastBearerT + NA_MIN_FRONT_HEIGHT_MM;
        const sinkZ    = Math.min(Math.max(z1 - v.belfastSinkH, minSinkZ), z1 - 1);
        const bearerZ0 = Math.max(sinkZ - v.belfastBearerT, z0 + t);
        return [bearerZ0, sinkZ];
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | Sides, Base, Top (Rails or Panel) and Back
    // ------------------------------------------------------------
    // The sides run full height and full depth; everything else sits between
    // them. The back panel is full height between the sides, set in 20 from
    // their back edges: the scribe, the strip of side a fitter planes to an
    // uneven wall, which leaves a void behind the back for pipes and the wall
    // unit hanging rail. The base, top and shelves stop at the back panel.
    function na_build_carcass(v, L) {
        const t    = v.board;
        const W    = v.width;
        const D    = v.depth;
        const z0   = v.zBase;
        const z1   = v.zBase + v.height;
        const yBp  = L.yBackPanelFront;

        // V2.7.11 (as the Ruby twin): a BelfastSink base unit stops its sides
        // and back at the sink bearing deck, carries a solid full-depth bearer
        // shelf beneath the sink, and leaves the top recess completely open.
        if (v.type === 'Base' && v.layout === 'BelfastSink') {
            const levels   = na_belfast_levels(v);
            const bearerZ0 = levels[0];
            const sinkZ    = levels[1];
            L.parts.push(na_box('SidePanel__Left',  'side',       0,     t, -D, 0,   z0, sinkZ));
            L.parts.push(na_box('SidePanel__Right', 'side',       W - t, W, -D, 0,   z0, sinkZ));
            L.parts.push(na_box('BasePanel',        'base',       t, W - t, -D, yBp, z0, z0 + t));
            L.parts.push(na_box('BelfastBearer',    'fixedShelf', t, W - t, -D, yBp, bearerZ0, sinkZ));
            if (v.back > 0) {
                L.parts.push(na_box('BackPanel', 'back', t, W - t, -(v.backInset + v.back), -v.backInset, z0, sinkZ));
            }
            return;
        }

        // V2.7.8 (as the Ruby twin): a Handleless wall unit's sides come down
        // with its doors and a rail fills behind their foot.
        const drop = na_wall_downstand(v);
        L.parts.push(na_box('SidePanel__Left',  'side', 0,     t, -D, 0, z0 - drop, z1));
        L.parts.push(na_box('SidePanel__Right', 'side', W - t, W, -D, 0, z0 - drop, z1));
        L.parts.push(na_box('BasePanel',        'base', t, W - t, -D, yBp, z0, z0 + t));
        if (drop > 0) {
            L.parts.push(na_box('Downstand__Front', 'downstand', t, W - t, -D, -D + Math.min(v.wallRailDepth, yBp + D), z0 - drop, z0));
        }

        const railsFit = (yBp + D) >= (2 * v.railDepth + 10);
        if (v.topConstruction === 'Rails' && railsFit) {
            L.parts.push(na_box('TopRail__Front', 'rail', t, W - t, -D, -D + v.railDepth, z1 - t, z1));
            L.parts.push(na_box('TopRail__Rear',  'rail', t, W - t, yBp - v.railDepth, yBp, z1 - t, z1));
        } else {
            if (v.topConstruction === 'Rails') L.warnings.push('The carcass is too shallow for two top rails, so it has a top panel.');
            L.parts.push(na_box('TopPanel', 'top', t, W - t, -D, yBp, z1 - t, z1));
        }

        if (v.back > 0) {
            L.parts.push(na_box('BackPanel', 'back', t, W - t, -(v.backInset + v.back), -v.backInset, z0, z1));
        }
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | How Far a Wall Unit's Sides Come Down Below Its Base (V2.7.8)
    // ------------------------------------------------------------
    function na_wall_downstand(v) {
        if (!(v.type === 'Wall' && na_is_handleless(v) && v.layout !== 'Open' && v.wallDownstand)) return 0;
        return v.wallOverhang;
    }
    // ---------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Fronts
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | How Many Doors Across
    // ------------------------------------------------------------
    function na_doors_across(v, L) {
        const autoPair = (v.width > NA_AUTO_PAIR_OVER_MM) || (v.layout === 'BelfastSink' && v.width >= 500);
        let count = (v.doorCount === 'Auto') ? (autoPair ? 2 : 1) : Number(v.doorCount);
        if (count === 3 && (v.width / 3 - v.gap) < NA_MIN_DOOR_WIDTH_MM) {
            if ((v.width / 2 - v.gap) >= NA_MIN_DOOR_WIDTH_MM) {
                L.warnings.push('Too narrow for three doors, so it has two.');
                count = 2;
            } else {
                L.warnings.push('Too narrow for three doors, so it has one.');
                count = 1;
            }
        } else if (count === 2 && (v.width / 2 - v.gap) < NA_MIN_DOOR_WIDTH_MM) {
            L.warnings.push('Too narrow for a pair of doors, so it has one.');
            count = 1;
        }
        return count;
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Front Heights for a Drawer Pack Within Any Vertical Span (Top Drawer First)
    // ------------------------------------------------------------
    function na_drawer_heights_in_span(v, L, spanH, count, hl) {
        const n     = Math.max(count, 1);
        // V2.7.8 Handleless (as the Ruby twin): the grip gap above every front
        // and a half gap under the lowest.
        const total = hl ? spanH - n * v.handleGap - v.gap / 2 : spanH - n * v.gap;
        if (n === 1) return [total];
        if (v.drawerLayout === 'Graduated') {
            const top  = Math.min(v.topDrawer, total - (n - 1) * NA_MIN_FRONT_HEIGHT_MM);
            const rest = (total - top) / (n - 1);
            if (rest >= top) {
                const heights = [top];
                for (let k = 1; k < n; k += 1) heights.push(rest);
                return heights;
            }
            L.warnings.push('The lower drawers would be shallower than the top one, so all ' + n + ' are equal.');
        }
        const heights = [];
        for (let k = 0; k < n; k += 1) heights.push(total / n);
        return heights;
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Front Heights for a Full-Carcass Drawer Pack (Top Drawer First)
    // ------------------------------------------------------------
    function na_drawer_heights(v, L) {
        return na_drawer_heights_in_span(v, L, v.height, v.drawerCount, na_is_handleless(v));
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Which Edge a Recessed Handle Groove Runs Along
    // ------------------------------------------------------------
    // Base fronts and lower tall doors open from the top, wall doors and
    // upper tall doors from the bottom; a full height tall door takes a
    // vertical groove up its opening edge.
    function na_groove_edge(v, kind, row, hinge) {
        if (kind === 'drawer') return 'top';
        if (v.type === 'Wall') return 'bottom';
        if (v.type === 'Tower') {
            if (row === 'upper') return 'bottom';
            if (row === 'lower') return 'top';
            return hinge === 'Right' ? 'left' : 'right';
        }
        return 'top';
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Shaker Frame for One Front (Null When Too Small)
    // ------------------------------------------------------------
    function na_shaker_frame(v, w, h) {
        const stile = Math.min(v.shakerFrame, (w - NA_SHAKER_MIN_PANEL_MM) / 2);
        const rail  = Math.min(v.shakerFrame, (h - NA_SHAKER_MIN_PANEL_MM) / 2);
        if (stile < NA_SHAKER_MIN_FRAME_MM || rail < NA_SHAKER_MIN_FRAME_MM) return null;
        return { stile: stile, rail: rail, recess: Math.min(v.shakerRecess, v.frontThickness - 4) };
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Shaker Mid Rails / Glazing Bars for One Door (V2.7.12 / V2.7.15)
    // ------------------------------------------------------------
    // As the Ruby twin: supports 1, 2 or 3 horizontal bars across between the
    // stiles, with optional ShakerMidRailWidth_mm bar height override.
    function na_shaker_mid_rails(v, L, front) {
        const countMap = { One: 1, Two: 2, Three: 3 };
        const n = countMap[v.shakerMidRail] || 0;
        if (n === 0) return [];

        const r     = front.shaker.rail;
        const barW  = (v.shakerMidW > 0) ? Math.max(v.shakerMidW, NA_SHAKER_MID_MIN_BAR_MM) : r;
        const pLo   = front.z0 + r;
        const pHi   = front.z1 - r;
        const label = front.name.replace(/__/g, ' ');

        if (n === 1) {
            const lo = pLo + NA_SHAKER_MID_MIN_PANEL_MM + barW / 2;
            const hi = pHi - NA_SHAKER_MID_MIN_PANEL_MM - barW / 2;
            if (hi < lo) {
                L.warnings.push(label + ' is too short for a mid rail.');
                return [];
            }
            const zc = (v.shakerMidH > 0) ? v.shakerMidH : (front.z0 + front.z1) / 2;
            if (zc < lo || zc > hi) {
                L.warnings.push(label + ' has no mid rail: ' + Math.round(zc) + ' is outside its panels.');
                return [];
            }
            return [{ z0: zc - barW / 2, z1: zc + barW / 2 }];
        }

        const paneH = ((pHi - pLo) - n * barW) / (n + 1);
        if (paneH < NA_SHAKER_MID_MIN_PANEL_MM) {
            L.warnings.push(label + ' is too short for ' + n + ' mid rails.');
            return [];
        }
        const mids = [];
        for (let k = 1; k <= n; k += 1) {
            const z0 = pLo + k * paneH + (k - 1) * barW;
            mids.push({ z0: z0, z1: z0 + barW });
        }
        return mids;
    }
    // ---------------------------------------------------------------

    function na_groove(v, edge, w, h) {
        const span     = (edge === 'left' || edge === 'right') ? w : h;
        const depth    = Math.min(v.grooveDepth, v.frontThickness - NA_GROOVE_MIN_BACK_MM);
        const width    = Math.min(v.grooveWidth, 2 * depth);                   // <-- Round bottom: half the width fits in the depth
        if (depth <= 0 || span < v.grooveOffset + width + NA_GROOVE_MIN_LAND_MM) return null;
        return { edge: edge, offset: v.grooveOffset, width: width, depth: depth };
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Which Edge a Handleless Front Is Gripped By (V2.7.8, as the Ruby twin)
    // ------------------------------------------------------------
    function na_handleless_edge(v) { return v.type === 'Wall' ? 'bottom' : 'top'; }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | The Groove in a Handleless Front's Back (Null When None Fits) (V2.7.8)
    // ------------------------------------------------------------
    function na_back_groove(v, edge, h) {
        const depth  = Math.min(v.hlGrooveD, v.frontThickness - NA_GROOVE_MIN_BACK_MM);
        const height = Math.min(v.hlGrooveH, h - NA_GROOVE_MIN_LAND_MM);
        if (depth < 1 || height < 1) return null;
        return { edge: edge, height: height, depth: depth, fillet: Math.min(v.hlGrooveR, depth, height) };
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | Describe One Front and Its Handle
    // ------------------------------------------------------------
    function na_add_front(v, L, name, kind, row, hinge, x0, x1, z0, z1, infill, sectionBounds) {
        const w = x1 - x0;
        const h = z1 - z0;
        if (w < 1 || h < 1) return;
        if (h < NA_MIN_FRONT_HEIGHT_MM) L.warnings.push(name.replace(/__/g, ' ') + ' is only ' + Math.round(h) + 'mm tall.');

        const back  = v.depth + v.frontStandoff;                              // <-- V2.7.8: a hinge gap behind every front (0 before)
        const front = {
            name  : name,
            kind  : kind,
            row   : row,
            hinge : hinge,
            x0    : x0, x1: x1,
            y0    : -(back + v.frontThickness), y1: -back,
            z0    : z0, z1: z1,
            style : v.style,
            infill: (kind === 'door') ? (infill || v.doorInfill) : 'Solid',
            shaker: null,
            groove: null,
            backGroove: null
        };
        if (sectionBounds) {
            front.sectionZ0 = sectionBounds[0];
            front.sectionZ1 = sectionBounds[1];
        }
        if (v.style === 'Shaker')   front.shaker = na_shaker_frame(v, w, h);
        if (front.shaker && kind === 'door' && v.shakerMidRail !== 'None') {   // <-- V2.7.12 / V2.7.15 (as the Ruby twin)
            const mids = na_shaker_mid_rails(v, L, front);
            if (mids.length) {
                front.shaker.mids = mids;
                if (mids.length === 1) front.shaker.mid = mids[0];
            }
        }
        if (v.style === 'Recessed') front.groove = na_groove(v, na_groove_edge(v, kind, row, hinge), w, h);
        if (v.style === 'Recessed' && !front.groove) L.warnings.push(name.replace(/__/g, ' ') + ' is too small for a handle groove.');
        if (na_is_handleless(v) && v.hlGrooveH > 0 && v.hlGrooveD > 0) {
            front.backGroove = na_back_groove(v, na_handleless_edge(v), h);
            if (!front.backGroove) L.warnings.push(name.replace(/__/g, ' ') + ' is too small for its finger groove.');
        }
        L.fronts.push(front);

        if (v.style !== 'Recessed' && !na_is_handleless(v)) na_add_handle(v, L, front);
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | Anchor the Handle on One Front
    // ------------------------------------------------------------
    // Doors: the handle sits on the opening edge, near the top on base doors
    // and lower tall doors, near the bottom on wall doors and upper tall
    // doors, and at about 1050 above the floor on a full height tall door.
    // Drawers: centred across, on the top rail of a full shaker frame,
    // otherwise its centre at most 70 below the front's top.
    function na_add_handle(v, L, front) {
        if (!v.handleKey || v.handleKey === 'None') return;
        const knob     = na_is_knob(v.handleKey);
        const vertical = (v.handleDirection === 'Auto') ? (front.kind === 'door') : (v.handleDirection === 'Vertical');
        const handle   = { front: front.name, orientation: vertical ? 'vertical' : 'horizontal', x: 0, z: 0, anchor: 'centre', y: front.y0 };

        if (front.kind === 'drawer') {
            handle.x = (front.x0 + front.x1) / 2;
            handle.z = vertical ? (front.z0 + front.z1) / 2 : na_drawer_handle_z(v, front);
            L.handles.push(handle);
            return;
        }

        const openRight = front.hinge !== 'Right';                             // <-- Hinged left opens on the right edge
        const nearTop   = (v.type === 'Base') || front.row === 'lower';
        const nearBase  = (v.type === 'Wall') || front.row === 'upper';
        let   align     = v.handleVerticalAlign;
        if (align === 'Auto') align = nearTop ? 'Top' : (nearBase ? 'Bottom' : 'Tall');

        if (vertical || knob) {
            handle.x = openRight ? front.x1 - v.handleEdgeInset : front.x0 + v.handleEdgeInset;
            if (align === 'Top') {
                handle.z      = Math.min(front.z1, Math.max(front.z0, front.z1 - v.handleEndInset));
                handle.anchor = knob ? 'centre' : 'top';
            } else if (align === 'Bottom') {
                handle.z      = Math.min(front.z1, Math.max(front.z0, front.z0 + v.handleEndInset));
                handle.anchor = knob ? 'centre' : 'bottom';
            } else if (align === 'Centre') {
                handle.z      = (front.z0 + front.z1) / 2;
                handle.anchor = 'centre';
            } else {
                const low  = front.z0 + v.handleEndInset + NA_TALL_HANDLE_HALF_MM;
                const high = front.z1 - v.handleEndInset - NA_TALL_HANDLE_HALF_MM;
                handle.z   = (low > high) ? (front.z0 + front.z1) / 2 : Math.min(high, Math.max(low, NA_TALL_HANDLE_HEIGHT_MM));
            }
        } else {
            handle.x      = openRight ? front.x1 - v.handleEdgeInset : front.x0 + v.handleEdgeInset;
            handle.anchor = openRight ? 'right' : 'left';
            if (align === 'Bottom') {
                handle.z = Math.min(front.z1, Math.max(front.z0, front.z0 + v.handleEndInset));
            } else if (align === 'Top') {
                handle.z = Math.min(front.z1, Math.max(front.z0, front.z1 - v.handleEndInset));
            } else if (align === 'Centre') {
                handle.z = (front.z0 + front.z1) / 2;
            } else {
                handle.z = Math.min(front.z1 - v.handleEndInset, Math.max(front.z0 + v.handleEndInset, NA_TALL_HANDLE_HEIGHT_MM));
            }
        }
        // V2.7.12 (as the Ruby twin): a door handle set by its centre's height above the floor.
        const hc = v.handleCentreH;
        if (hc > 0) {
            if (hc > front.z0 && hc < front.z1) {
                handle.z = hc;
                if (vertical || knob) handle.anchor = 'centre';
            } else {
                L.warnings.push(front.name.replace(/__/g, ' ') + ': a handle at ' + Math.round(hc) + ' is off the door, so it keeps its own height.');
            }
        }
        L.handles.push(handle);
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Height of a Horizontal Drawer Handle
    // ------------------------------------------------------------
    // A shaker front with its full frame carries the handle on its top rail,
    // clear of the panel joint. A slim front (rails cut down to fit) and the
    // other styles centre it, at most 70 below the top on a deep front.
    function na_drawer_handle_z(v, front) {
        if (front.shaker && front.shaker.rail >= v.shakerFrame - 1e-6) return front.z1 - front.shaker.rail / 2;
        return front.z1 - Math.min((front.z1 - front.z0) / 2, NA_DRAWER_HANDLE_DROP_MM);
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | One Row of Doors Across the Unit
    // ------------------------------------------------------------
    function na_add_door_row(v, L, row, count, z0, z1, infill, rowLabel) {
        const W     = v.width;
        const g     = v.gap;
        const label = (rowLabel === undefined || rowLabel === null)
            ? ((row === 'upper') ? '__Upper' : ((row === 'lower') ? '__Lower' : ''))
            : rowLabel;
        for (let j = 0; j < count; j += 1) {
            let hinge, side;
            if (count === 1) {
                hinge = v.hinge;
                side  = '';
            } else if (count === 2) {
                hinge = (j === 0) ? 'Left' : 'Right';
                side  = (j === 0) ? '__Left' : '__Right';
            } else {
                hinge = (j === 0) ? 'Left' : ((j === count - 1) ? 'Right' : v.hinge);
                side  = (j === 0) ? '__Left' : ((j === count - 1) ? '__Right' : '__Centre');
            }
            na_add_front(v, L, 'Door' + label + side, 'door', row, hinge,
                         j * W / count + g / 2, (j + 1) * W / count - g / 2, z0, z1, infill);
        }
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Is a Library Appliance Code Chosen (Not None or Blank)
    // ------------------------------------------------------------
    function na_is_appliance(code) {
        const text = String(code === undefined || code === null ? '' : code).trim();
        return text !== '' && text.toLowerCase() !== NA_NO_APPLIANCE.toLowerCase();
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | An Appliance Housing's Stack of Apertures (V2.7.6, as the Ruby twin)
    // ------------------------------------------------------------
    // @return {Object} { base, top, apertures: [{ slot, code, z0, z1 }] }
    function na_housing_stack(v, L) {
        const zLow  = v.zBase;
        const zTop  = v.zBase + v.height;
        let   base  = v.housingBase;
        const slots = [['Lower', v.housingLower, v.housingLowerAp], ['Upper', v.housingUpper, v.housingUpperAp],
                       ['Third', v.housingThird, v.housingThirdAp], ['Fourth', v.housingFourth, v.housingFourthAp]];   // <-- V2.7.8: four slots, bottom to top
        if (base < zLow) {
            L.warnings.push('The appliances start ' + Math.round(zLow - base) + 'mm below the carcass, so they start on its base.');
            base = zLow;
        }
        let cursor = base;
        const apertures = slots.filter(slot => na_is_appliance(slot[1])).map(slot => {
            const aperture = { slot: slot[0], code: String(slot[1]).trim(), z0: cursor, z1: cursor + slot[2] };
            cursor += slot[2];
            return aperture;
        });
        if (cursor > zTop + 0.01) {
            L.warnings.push('The appliances reach ' + Math.round(cursor) + 'mm, ' + Math.round(cursor - zTop) + "mm above the unit's top: raise the unit or lower the aperture base.");
        }
        if (v.width < NA_APPLIANCE_SLOT_MM - 0.01 && apertures.length) {
            L.warnings.push('The unit is ' + Math.round(v.width) + 'mm wide: the library appliances need a 600 slot.');
        }
        return { base: base, top: cursor, apertures: apertures };
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | A Fixed Filler Panel in the Door Plane (V2.7.8, as the Ruby twin)
    // ------------------------------------------------------------
    // One panel across the unit under a housing's appliances, in the door
    // finish, with no handle and no grip groove; shaker framed on a Shaker
    // unit.
    function na_add_filler(v, L, name, x0, x1, z0, z1) {
        const w = x1 - x0;
        const h = z1 - z0;
        if (w < 1 || h < 1) return;
        const back   = v.depth + v.frontStandoff;
        const shaker = v.style === 'Shaker';
        L.fronts.push({
            name: name, kind: 'filler', row: 'lower', hinge: null,
            x0: x0, x1: x1, y0: -(back + v.frontThickness), y1: -back, z0: z0, z1: z1,
            style: shaker ? 'Shaker' : 'Flat', infill: 'Solid', shaker: shaker ? na_shaker_frame(v, w, h) : null, groove: null, backGroove: null
        });
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | How Far a Housing's Band Downstand Hangs Below the Lowest Aperture (V2.7.8)
    // ------------------------------------------------------------
    function na_band_downstand(v, stack) {
        if (!(na_is_handleless(v) && v.bandDownstand && stack.apertures.length)) return 0;
        if (!(stack.base - v.bandDownstandH > v.zBase + v.board)) return 0;
        return v.bandDownstandH;
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | Fronts and Appliances of an Appliance Housing (V2.7.6)
    // ------------------------------------------------------------
    function na_build_housing_fronts(v, L) {
        const g     = v.gap;
        const zLow  = v.zBase;
        const zTop  = v.zBase + v.height;
        const stack = na_housing_stack(v, L);
        const count = na_doors_across(v, L);
        const xOff  = (v.width - NA_APPLIANCE_SLOT_MM) / 2;
        const hl    = na_is_handleless(v);

        // V2.7.8 Handleless (as the Ruby twin): the door below stops the band
        // under the lowest appliance; the door above leaves the grip gap under
        // the carcass top; a downstand under the appliance's shelf backs the
        // door below.
        const lowerTop = (hl && stack.apertures.length) ? stack.base - v.band : stack.base - g / 2;
        const upperTop = hl ? zTop - v.handleGap : zTop - g / 2;
        if (lowerTop - (zLow + g / 2) >= NA_MIN_FRONT_HEIGHT_MM) {
            if (v.housingBelow === 'Filler') na_add_filler(v, L, 'Filler__Lower', g / 2, v.width - g / 2, zLow + g / 2, lowerTop);   // <-- V2.7.8
            else na_add_door_row(v, L, 'lower', count, zLow + g / 2, lowerTop);
        }
        if (upperTop - (stack.top + g / 2) >= NA_MIN_FRONT_HEIGHT_MM) {
            na_add_door_row(v, L, 'upper', count, stack.top + g / 2, upperTop);
        }
        const drop = na_band_downstand(v, stack);
        if (drop > 0) {
            const t = v.board;
            L.parts.push(na_box('Downstand__Band', 'downstand', t, v.width - t, -v.depth, -v.depth + t, stack.base - drop, stack.base));
        }
        L.housing    = stack;
        L.appliances = stack.apertures.map(aperture => Object.assign({}, aperture, {
            name: 'Appliance__' + aperture.slot, x0: xOff, y: -(v.depth + v.frontStandoff)
        }));
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | Resolve Multi-Section Vertical Stack for a Tower Unit (V2.7.15)
    // ------------------------------------------------------------
    function na_resolve_sections(v, L) {
        const active = (v.sections || []).filter(sec => sec.front !== 'None');
        if (!active.length) return [];

        const t     = v.board;
        const hTot  = v.height;
        const zLow  = v.zBase;
        const zTop  = zLow + hTot;
        const zIn0  = zLow + t;
        const zIn1  = zTop - t;

        let fixedSum = 0;
        let autoCount = 0;
        active.forEach(sec => {
            if (sec.height > 0) fixedSum += sec.height;
            else autoCount += 1;
        });

        let alloc;
        if (autoCount === 0) {
            if (fixedSum <= 0.01) {
                alloc = active.map(() => hTot / active.length);
            } else if (Math.abs(fixedSum - hTot) > 0.5) {
                L.warnings.push('Section heights sum to ' + Math.round(fixedSum) + 'mm but carcass height is ' + Math.round(hTot) + 'mm, so they are scaled to fit.');
                alloc = active.map(sec => sec.height * hTot / fixedSum);
            } else {
                alloc = active.map(sec => sec.height);
            }
        } else {
            const remaining = hTot - fixedSum;
            if (remaining < autoCount * NA_MIN_FRONT_HEIGHT_MM) {
                L.warnings.push('Fixed section heights (' + Math.round(fixedSum) + 'mm) leave too little room in ' + Math.round(hTot) + 'mm carcass, so sections are scaled to fit.');
                const weights = active.map(sec => (sec.height > 0) ? sec.height : NA_MIN_FRONT_HEIGHT_MM);
                const wSum    = weights.reduce((a, b) => a + b, 0);
                alloc = weights.map(val => val * hTot / wSum);
            } else {
                const share = remaining / autoCount;
                alloc = active.map(sec => (sec.height > 0) ? sec.height : share);
            }
        }

        let cursor = zLow;
        const count = active.length;
        return active.map((sec, idx) => {
            const z0  = cursor;
            const z1  = (idx === count - 1) ? zTop : cursor + alloc[idx];
            cursor    = z1;
            const in0 = (idx === 0) ? zIn0 : z0 + t / 2;
            const in1 = (idx === count - 1) ? zIn1 : z1 - t / 2;
            return {
                index   : sec.index,
                front   : sec.front,
                interior: sec.interior,
                count   : sec.count,
                z0      : z0,
                z1      : z1,
                innerZ0 : in0,
                innerZ1 : in1
            };
        });
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | Fronts of a Multi-Section Tower Unit (V2.7.15)
    // ------------------------------------------------------------
    function na_build_section_fronts(v, L) {
        const sections = na_resolve_sections(v, L);
        L.sections = sections;
        if (!sections.length) return;

        const g       = v.gap;
        const W       = v.width;
        const hl      = na_is_handleless(v);
        const between = hl ? v.handleGap : g;
        const zMid    = v.zBase + v.height / 2;
        const nSec    = sections.length;
        let   dCount  = null;

        sections.forEach((sec, idx) => {
            const frontType = sec.front;
            if (frontType === 'Open') return;

            if (frontType === 'Drawers') {
                const spanH   = sec.z1 - sec.z0;
                const heights = na_drawer_heights_in_span(v, L, spanH, sec.count, hl);
                let   cursor  = hl ? sec.z1 - v.handleGap : sec.z1 - g / 2;
                const bounds  = [sec.innerZ0, sec.innerZ1];
                heights.forEach((dh, k) => {
                    na_add_front(v, L, 'DrawerFront__Sec' + sec.index + '__' + na_pad(k + 1), 'drawer', 'drawer', null,
                                 g / 2, W - g / 2, cursor - dh, cursor, 'Solid', bounds);
                    cursor -= dh + between;
                });
            } else {
                if (dCount === null) dCount = na_doors_across(v, L);
                let row;
                if (nSec === 1) row = 'full';
                else if (idx === 0) row = 'lower';
                else if (idx === nSec - 1) row = (sec.z0 < zMid) ? 'full' : 'upper';
                else row = (sec.z1 <= zMid) ? 'lower' : 'full';

                let infill = null;
                if (frontType === 'SolidDoors') infill = 'Solid';
                else if (frontType === 'GlassDoors') infill = 'Glass';
                else if (frontType === 'MirrorDoors') infill = 'Mirror';

                const z0 = sec.z0 + g / 2;
                const z1 = hl ? sec.z1 - v.handleGap : sec.z1 - g / 2;
                na_add_door_row(v, L, row, dCount, z0, z1, infill, '__Sec' + sec.index);
            }
        });
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | Every Front for the Chosen Layout
    // ------------------------------------------------------------
    function na_build_fronts(v, L) {
        const g    = v.gap;
        const zLow = v.zBase;
        const zTop = v.zBase + v.height;
        const W    = v.width;
        const hl   = na_is_handleless(v);
        // V2.7.8 Handleless (as the Ruby twin): a front's grip edge stands the
        // grip gap clear of the carcass edge (or the front above); a wall
        // unit's doors run the overhang below its base.
        const topEdge = (hl && v.type !== 'Wall') ? zTop - v.handleGap : zTop - g / 2;
        const lowEdge = (hl && v.type === 'Wall') ? zLow - v.wallOverhang : zLow + g / 2;
        const between = hl ? v.handleGap : g;

        if (v.layout === 'Open') return;

        if (v.layout === 'Housing') {
            na_build_housing_fronts(v, L);
            return;
        }

        if (v.layout === 'Sections') {
            na_build_section_fronts(v, L);
            return;
        }

        if (v.layout === 'Doors') {
            na_add_door_row(v, L, 'full', na_doors_across(v, L), lowEdge, topEdge);
            return;
        }

        if (v.layout === 'SplitDoors') {
            const split = Math.min(v.splitUpper, v.height - 100);
            const count = na_doors_across(v, L);
            na_add_door_row(v, L, 'upper', count, zTop - split + g / 2, topEdge);
            na_add_door_row(v, L, 'lower', count, zLow + g / 2, hl ? zTop - split - v.handleGap : zTop - split - g / 2);
            return;
        }

        if (v.layout === 'DrawerDoors') {
            const drawer = Math.min(v.topDrawer, v.height - 2 * g - 100);
            na_add_front(v, L, 'DrawerFront__01', 'drawer', 'top', null, g / 2, W - g / 2, topEdge - drawer, topEdge);
            na_add_door_row(v, L, 'lower', na_doors_across(v, L), zLow + g / 2, topEdge - drawer - between);
            return;
        }

        if (v.layout === 'BelfastSink') {
            const bearerZ0 = na_belfast_levels(v)[0];
            const doorTop  = hl ? bearerZ0 - v.handleGap : bearerZ0 - g / 2;
            na_add_door_row(v, L, 'lower', na_doors_across(v, L), zLow + g / 2, doorTop);
            return;
        }

        let cursor = topEdge;
        na_drawer_heights(v, L).forEach((height, index) => {
            na_add_front(v, L, 'DrawerFront__' + na_pad(index + 1), 'drawer', 'drawer', null, g / 2, W - g / 2, cursor - height, cursor);
            cursor -= height + between;
        });
    }
    // ---------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Interior
// -----------------------------------------------------------------------------

    // HELPER FUNCTION | Mirror Back Inside One Clear Interior Zone (V2.7.15)
    // ------------------------------------------------------------
    function na_add_mirror_back(v, L, name, z0, z1) {
        const yBp = L.yBackPanelFront;
        if ((z1 - z0) < 20) return yBp;
        const mt = v.mirrorBackT;
        if ((yBp - mt + v.depth) < NA_MIRROR_MIN_CLEAR_MM) {
            L.warnings.push('Carcass is too shallow for a ' + Math.round(mt) + 'mm mirror back, so it is left out.');
            return yBp;
        }
        const t = v.board;
        L.parts.push(na_box(name, 'mirrorBack', t, v.width - t, yBp - mt, yBp, z0, z1, 'mirror'));
        return yBp - mt;
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Hanging Rail(s) and Optional Hat Shelf in One Zone (V2.7.15)
    // ------------------------------------------------------------
    function na_add_hanging_in_zone(v, L, z0, z1, yZoneBack, mode, suffix) {
        const suf        = suffix || '';
        const t          = v.board;
        const W          = v.width;
        const D          = v.depth;
        const zoneDepth  = yZoneBack + D;
        const yFrontZone = -D + Math.min(v.shelfSetback, Math.max(0, zoneDepth - 50));
        const yRail      = (-D + yZoneBack) / 2;
        const hatName    = suf ? 'HatShelf' + suf : 'HatShelf';
        const railName   = suf ? 'HangingRail' + suf : 'HangingRail';
        const zoneH      = z1 - z0;

        if (mode === 'DoubleHanging') {
            if (zoneH < NA_DOUBLE_HANGING_MIN_MM) {
                const who = suf ? 'Section ' + suf.replace('__Sec', '') : 'The unit';
                L.warnings.push(who + ' is too short for double hanging rails, so it has one.');
                na_add_hanging_in_zone(v, L, z0, z1, yZoneBack, 'Hanging', suf);
                return;
            }
            let upperTop = z1;
            if (v.hatShelfDrop > 0 && (z1 - v.hatShelfDrop - t) > (z0 + NA_DOUBLE_HANGING_MIN_MM * 0.7)) {
                const rawTop  = z1 - v.hatShelfDrop;
                const snapped = Math.round(rawTop / NA_SHELF_GRID_MM) * NA_SHELF_GRID_MM;
                const top     = (snapped < z1 && (snapped - t) > (z0 + NA_DOUBLE_HANGING_MIN_MM * 0.7)) ? snapped : rawTop;
                L.parts.push(na_box(hatName, 'hatShelf', t, W - t, yFrontZone, yZoneBack, top - t, top));
                upperTop = top - t;
            }
            const hangH      = upperTop - z0;
            const railUpperZ = upperTop - v.railDrop - NA_RAIL_DIAMETER_MM / 2;
            const midZ       = z0 + hangH / 2;
            const railLowerZ = midZ - v.railDrop - NA_RAIL_DIAMETER_MM / 2;
            if (railUpperZ - NA_RAIL_DIAMETER_MM / 2 > midZ) {
                L.rails.push({ name: railName + '__Upper', x0: t, x1: W - t, y: yRail, z: railUpperZ, diameter: NA_RAIL_DIAMETER_MM });
            }
            if (railLowerZ - NA_RAIL_DIAMETER_MM / 2 > z0) {
                L.rails.push({ name: railName + '__Lower', x0: t, x1: W - t, y: yRail, z: railLowerZ, diameter: NA_RAIL_DIAMETER_MM });
            }
            return;
        }

        if (v.hatShelfDrop > 0) {
            const rawTop  = z1 - v.hatShelfDrop;
            const snapped = Math.round(rawTop / NA_SHELF_GRID_MM) * NA_SHELF_GRID_MM;
            const top     = (snapped < z1 && snapped - t > z0 + 100) ? snapped : rawTop;
            if (top - t > z0 + 100) {
                L.parts.push(na_box(hatName, 'hatShelf', t, W - t, yFrontZone, yZoneBack, top - t, top));
                const railZ = top - t - v.railDrop - NA_RAIL_DIAMETER_MM / 2;
                if (railZ - NA_RAIL_DIAMETER_MM / 2 > z0) {
                    L.rails.push({ name: railName, x0: t, x1: W - t, y: yRail, z: railZ, diameter: NA_RAIL_DIAMETER_MM });
                }
            } else if (!suf) {
                L.warnings.push('The unit is too short for a wardrobe top shelf and rail.');
            } else {
                const railZ = z1 - v.railDrop - NA_RAIL_DIAMETER_MM / 2;
                if (railZ - NA_RAIL_DIAMETER_MM / 2 > z0) {
                    L.rails.push({ name: railName, x0: t, x1: W - t, y: yRail, z: railZ, diameter: NA_RAIL_DIAMETER_MM });
                }
            }
        } else {
            const railZ = z1 - v.railDrop - NA_RAIL_DIAMETER_MM / 2;
            if (railZ - NA_RAIL_DIAMETER_MM / 2 > z0) {
                L.rails.push({ name: railName, x0: t, x1: W - t, y: yRail, z: railZ, diameter: NA_RAIL_DIAMETER_MM });
            } else if (!suf) {
                L.warnings.push('The unit is too short for a wardrobe top shelf and rail.');
            }
        }
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | Shelves (Adjustable, Glass, Mirror Backs, Fixed Split Shelves, Hanging)
    // ------------------------------------------------------------
    function na_build_shelves(v, L) {
        const t        = v.board;
        const W        = v.width;
        const D        = v.depth;
        const yBp      = L.yBackPanelFront;
        const zIn0     = v.zBase + t;
        const zIn1     = v.zBase + v.height - t;
        const glassSh  = (v.shelfMaterial === 'Glass');
        const shelfT   = glassSh ? v.glassShelfT : t;
        const shelfMat = glassSh ? 'glass' : null;

        const yFrontFor  = yBack => -D + Math.min(v.shelfSetback, Math.max(0, (yBack + D) - 50));
        const fixedShelf = (name, role, z, front) => L.parts.push(na_box(name, role, t, W - t, front, yBp, z, z + t));
        const spreadIn   = (zBottom, zTop, count, first, yBack) => {
            const levels = na_shelf_levels(zBottom, zTop, count, shelfT);
            const yf     = yFrontFor(yBack);
            levels.forEach((z, index) => {
                L.parts.push(na_box('Shelf__' + na_pad(first + index), 'shelf', t, W - t, yf, yBack, z, z + shelfT, shelfMat));
            });
            return levels.length;
        };

        if (v.layout === 'Drawers') return;

        // V2.7.15 (as the Ruby twin): Multi-Section Tower
        if (v.type === 'Tower' && v.layout === 'Sections') {
            const sections = L.sections || [];
            let nextShelf = 1;
            sections.forEach((sec, idx) => {
                if (idx < sections.length - 1) {
                    const fz0 = sec.z1 - t / 2;
                    if (fz0 > zIn0 && fz0 + t < zIn1) fixedShelf('FixedShelf__' + na_pad(idx + 1), 'fixedShelf', fz0, -D);
                }
                if (sec.front === 'Drawers') return;

                const sz0 = Math.max(sec.innerZ0, zIn0);
                const sz1 = Math.min(sec.innerZ1, zIn1);
                if (sz1 <= sz0) return;

                const wantMirror = (v.mirrorBack === 'Full') || (v.mirrorBack === 'OpenZones' && sec.front === 'Open');
                const yBack      = wantMirror ? na_add_mirror_back(v, L, 'MirrorBack__Sec' + sec.index, sz0, sz1) : yBp;

                if (sec.interior === 'Empty') {
                    // no shelves or rails
                } else if (sec.interior === 'Hanging' || sec.interior === 'DoubleHanging') {
                    na_add_hanging_in_zone(v, L, sz0, sz1, yBack, sec.interior, '__Sec' + sec.index);
                } else {
                    nextShelf += spreadIn(sz0, sz1, sec.count, nextShelf, yBack);
                }
            });
            L.rail = L.rails.length ? L.rails[0] : null;
            return;
        }

        let zones = [[zIn0, zIn1]];
        let fillerBelow = false;                                               // <-- V2.7.8: a housing's filler drops the lower cupboard's share
        if (v.layout === 'DrawerDoors') {
            const drawer = L.fronts.filter(front => front.kind === 'drawer')[0];
            zones = [[zIn0, drawer ? drawer.z0 - v.gap / 2 - t : zIn1]];
        }
        if (v.type === 'Base' && v.layout === 'BelfastSink') {
            zones = [[zIn0, na_belfast_levels(v)[0]]];
        }
        if (v.type === 'Tower' && v.layout === 'SplitDoors') {
            const split = v.zBase + v.height - Math.min(v.splitUpper, v.height - 100);
            fixedShelf('FixedShelf', 'fixedShelf', split - t / 2, -D);
            zones = [[zIn0, split - t / 2], [split + t / 2, zIn1]];
        }
        // V2.7.6 (as the Ruby twin): a fixed shelf under each aperture and one
        // over the stack; the two cupboards share the shelves.
        if (v.type === 'Tower' && v.layout === 'Housing' && L.housing) {
            const stack = L.housing;
            if (!stack.apertures.length) {
                zones = [[zIn0, stack.base - t / 2], [stack.base + t / 2, zIn1]];
                if (stack.base - t / 2 > zIn0 && stack.base + t / 2 < zIn1) fixedShelf('FixedShelf', 'fixedShelf', stack.base - t / 2, -D);
            } else {
                stack.apertures.forEach(aperture => {
                    if (!(aperture.z0 > zIn0 - 0.01 && aperture.z0 + t < zIn1 + 0.01)) return;
                    fixedShelf('ApplianceShelf__' + aperture.slot, 'fixedShelf', aperture.z0, -D);
                });
                if (stack.top - t > zIn0 && stack.top < zIn1 + 0.01) fixedShelf('ApplianceShelf__Top', 'fixedShelf', stack.top - t, -D);
                zones = [[zIn0, stack.base - na_band_downstand(v, stack)], [stack.top, zIn1]];   // <-- V2.7.8: shelves stay under the band downstand
                fillerBelow = v.housingBelow === 'Filler';                                         // <-- V2.7.8: behind a filler is no cupboard
            }
        }

        const zoneBacks = zones.map((zone, zi) => {
            if (fillerBelow && zi === 0) return yBp;
            if ((v.mirrorBack === 'Full') || (v.mirrorBack === 'OpenZones' && v.layout === 'Open')) {
                const mName = (zones.length === 1) ? 'MirrorBack' : 'MirrorBack__' + na_pad(zi + 1);
                return na_add_mirror_back(v, L, mName, zone[0], zone[1]);
            }
            return yBp;
        });

        if (v.type === 'Tower' && (v.towerInterior === 'Hanging' || v.towerInterior === 'DoubleHanging')) {
            const hangIdx = (fillerBelow && zones.length > 1) ? 1 : 0;
            na_add_hanging_in_zone(v, L, zones[hangIdx][0], zones[hangIdx][1], zoneBacks[hangIdx], v.towerInterior, '');
            L.rail = L.rails.length ? L.rails[0] : null;
            return;
        }

        if (zones.length === 1) {
            spreadIn(zones[0][0], zones[0][1], v.shelves, 1, zoneBacks[0]);
            return;
        }
        const lower = zones[0][1] - zones[0][0];
        const upper = zones[1][1] - zones[1][0];
        const nUp   = Math.round(v.shelves * upper / Math.max(1, lower + upper));
        const done  = fillerBelow ? 0 : spreadIn(zones[0][0], zones[0][1], v.shelves - nUp, 1, zoneBacks[0]);   // <-- V2.7.8: the top cupboard keeps its usual share
        spreadIn(zones[1][0], zones[1][1], nUp, 1 + done, zoneBacks[1]);
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | A Drawer Box Behind Every Drawer Front
    // ------------------------------------------------------------
    // Side-mount runners: 13 clear each side. The box is a 50mm multiple long
    // (500 in a 560 carcass), 15mm sides, front and back, on a 6mm base.
    function na_build_drawer_boxes(v, L) {
        if (!v.drawerBoxes || (v.type !== 'Base' && v.type !== 'Tower')) return;
        const t      = v.board;
        const s      = NA_DRAWER_SIDE_MM;
        const zIn0   = v.zBase + t;
        const zIn1   = v.zBase + v.height - t;
        const bx0    = t + NA_RUNNER_CLEARANCE_MM;
        const bx1    = v.width - t - NA_RUNNER_CLEARANCE_MM;
        const inside = L.yBackPanelFront + v.depth;
        const length = Math.floor((inside - NA_DRAWER_REAR_CLEAR_MM) / NA_DRAWER_LENGTH_STEP_MM) * NA_DRAWER_LENGTH_STEP_MM;
        if (bx1 - bx0 < NA_DRAWER_MIN_WIDTH_MM || length < NA_DRAWER_LENGTH_STEP_MM) return;

        const y0 = -v.depth;
        const y1 = y0 + length;
        L.fronts.filter(front => front.kind === 'drawer').forEach((front, index) => {
            const lim0 = (front.sectionZ0 !== undefined) ? front.sectionZ0 : zIn0;
            const lim1 = (front.sectionZ1 !== undefined) ? front.sectionZ1 : zIn1;
            const z0   = Math.max(front.z0 + NA_DRAWER_ABOVE_FRONT_BASE_MM, lim0 + NA_DRAWER_CARCASS_CLEAR_MM);
            const top  = Math.min(front.z1 - NA_DRAWER_BELOW_FRONT_TOP_MM, lim1 - NA_DRAWER_CARCASS_CLEAR_MM);
            if (top - z0 < NA_MIN_FRONT_HEIGHT_MM) return;
            const base  = 'DrawerBox__' + na_pad(index + 1);
            L.drawerBoxes.push({
                name : base,
                parts: [
                    na_box(base + '__Side__Left',  'drawerSide',  bx0, bx0 + s, y0, y1, z0, top),
                    na_box(base + '__Side__Right', 'drawerSide',  bx1 - s, bx1, y0, y1, z0, top),
                    na_box(base + '__Front',       'drawerFront', bx0 + s, bx1 - s, y0, y0 + s, z0, top),
                    na_box(base + '__Back',        'drawerBack',  bx0 + s, bx1 - s, y1 - s, y1, z0, top),
                    na_box(base + '__Base',        'drawerBase',  bx0 + s, bx1 - s, y0 + s, y1 - s, z0, z0 + NA_DRAWER_BASE_MM)
                ]
            });
        });
    }
    // ---------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Plinth and Legs
// -----------------------------------------------------------------------------

    // SUB FUNCTION | Plinth Board and Leg Points (Floor Standing Units Only)
    // ------------------------------------------------------------
    // The plinth runs the full width so a run of units reads as one. The
    // front legs stand just behind the plinth (the plinth clips to them), the
    // back legs in from the back; units over 900 wide get a middle pair.
    function na_build_plinth_and_legs(v, L) {
        if (v.type === 'Wall' || v.zBase <= 0) return;
        const W = v.width;
        const D = v.depth;

        const setback  = Math.max(0, Math.min(v.plinthSetback, D / 2 - v.plinthThickness));
        const plinthLine = v.plinthEnabled && v.zBase >= NA_PLINTH_MIN_HEIGHT_MM;
        const hasPlinth  = plinthLine && !v.plinthByRun;                      // <-- V2.7.6: the run's one kickboard stands in for it
        if (hasPlinth) {
            L.plinth = na_box('Plinth', 'plinth', 0, W, -D + setback, -D + setback + v.plinthThickness, 0, v.zBase);
        }

        if (!v.legsEnabled) return;
        if (v.zBase < NA_LEG_MIN_HEIGHT_MM) {
            L.warnings.push('Legs need a plinth height of at least ' + NA_LEG_MIN_HEIGHT_MM + 'mm.');
            return;
        }

        let xs = (W < 2 * v.legSideInset + NA_LEG_MIN_ROW_GAP_MM) ? [W / 2] : [v.legSideInset, W - v.legSideInset];
        if (xs.length === 2 && W > NA_MIDDLE_LEGS_OVER_MM) xs = [xs[0], W / 2, xs[1]];

        const yFront = plinthLine ? (-D + setback + v.plinthThickness + NA_LEG_BEHIND_PLINTH_MM) : (-D + v.legBackInset);
        const yBack  = -Math.max(v.legBackInset, v.backInset + v.back + NA_LEG_BEHIND_BACK_MM);
        const ys     = (yBack - yFront >= NA_LEG_MIN_ROW_GAP_MM) ? [yFront, yBack] : [(yFront + yBack) / 2];

        L.legHeight = v.zBase;
        ys.forEach(y => xs.forEach(x => L.legs.push({ x: x, y: y })));
    }
    // ---------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Public API
// -----------------------------------------------------------------------------

    // FUNCTION | Resolve a Configuration Into Its Parts
    // ------------------------------------------------------------
    // @param  {Object} cfg - Na__CabinetConfiguration block
    // @return {Object}       { values, parts, fronts, handles, drawerBoxes,
    //                          rail, plinth, legs, legHeight, bounds, warnings }
    // -------------------------------------------------------------------------
    // REGION | Bench (V2.7.12, as the Ruby twin)
    // -------------------------------------------------------------------------
    // One element: legs front and back at each end and every bay line, one
    // seat top, aprons under it, a shoe shelf between the leg rows on rails.

    // HELPER FUNCTION | The Left Edge of Each Leg Line, Left to Right
    // ------------------------------------------------------------
    function na_bench_leg_xs(v, L, ends, leg) {
        const span = v.width - 2 * ends;
        let bays = Math.max(v.benchBays, 1);
        while (bays > 1 && (span - (bays + 1) * leg) / bays < NA_BENCH_MIN_BAY_MM) bays -= 1;
        if (bays < v.benchBays) L.warnings.push('The bench is too short for ' + v.benchBays + ' bays, so it has ' + bays + '.');
        const pitch = (span - leg) / bays;
        const xs = [];
        for (let k = 0; k <= bays; k += 1) xs.push(ends + k * pitch);
        return xs;
    }
    // ---------------------------------------------------------------

    // HELPER FUNCTION | Where a Cross Rail Sits on a Leg Line
    // ------------------------------------------------------------
    function na_bench_rail_x(x, leg, board, index, count) {
        if (index === 0) return x;
        if (index === count - 1) return x + leg - board;
        return x + Math.min(Math.max(Math.round((leg - board) / 2 / 5) * 5, 0), leg - board);   // <-- On the 5 mm grid (as the Ruby twin)
    }
    // ---------------------------------------------------------------

    // SUB FUNCTION | Legs, Top, Aprons, Shoe Shelf and Its Rails
    // ------------------------------------------------------------
    function na_build_bench(v, L) {
        const w = v.width, d = v.depth, h = v.height, b = v.board;
        const parts = L.parts;
        const top   = Math.min(v.benchTopT, h - NA_BENCH_MIN_LEG_HEIGHT_MM);
        const leg   = Math.min(v.benchLeg, d / 2);
        const front = Math.min(v.benchOverhang, Math.max(d - 2 * leg, 0));
        const ends  = Math.min(v.benchEndOver, Math.max((w - 2 * leg - NA_BENCH_MIN_BAY_MM) / 2, 0));
        if (top < v.benchTopT) L.warnings.push('The bench is too low for its top, so the top is ' + Math.round(top) + 'mm.');

        const zUnder = h - top;
        parts.push(na_box('Bench__Top', 'benchTop', 0, w, -d, 0, zUnder, h));
        if (w - 2 * ends < 2 * leg + NA_BENCH_MIN_BAY_MM || zUnder < NA_BENCH_MIN_LEG_HEIGHT_MM) {
            L.warnings.push('The bench is too small for legs, so it is a top only.');
            return;
        }

        const yF0 = -d + front, yF1 = yF0 + leg, yB0 = -leg;
        const xs  = na_bench_leg_xs(v, L, ends, leg);
        xs.forEach(function (x, k) {
            parts.push(na_box('Bench__Leg__Front__' + na_pad(k + 1), 'benchLeg', x, x + leg, yF0, yF1, 0, zUnder));
            parts.push(na_box('Bench__Leg__Back__' + na_pad(k + 1),  'benchLeg', x, x + leg, yB0, 0,   0, zUnder));
        });

        const apron = Math.min(v.benchApronH, zUnder - NA_BENCH_MIN_LEG_HEIGHT_MM);
        let zLow = zUnder;
        if (apron > 0) {
            zLow = zUnder - apron;
            for (let k = 0; k < xs.length - 1; k += 1) {
                parts.push(na_box('Bench__Apron__Front__' + na_pad(k + 1), 'benchRail', xs[k] + leg, xs[k + 1], yF0, yF0 + b, zLow, zUnder));
                parts.push(na_box('Bench__Apron__Back__' + na_pad(k + 1),  'benchRail', xs[k] + leg, xs[k + 1], -b, 0, zLow, zUnder));
            }
            xs.forEach(function (x, k) {
                const rx = na_bench_rail_x(x, leg, b, k, xs.length);
                parts.push(na_box('Bench__Apron__Side__' + na_pad(k + 1), 'benchRail', rx, rx + b, yF1, yB0, zLow, zUnder));
            });
        }

        const shelfZ = v.benchShelfH;
        if (shelfZ <= 0) return;
        const thick = v.benchShelfT;
        if (shelfZ > zLow - NA_BENCH_SHELF_CLEAR_MM || shelfZ < thick || yB0 - yF1 < NA_SHELF_MIN_GAP_MM) {
            L.warnings.push('The shoe shelf does not fit under the seat, so it is left out.');
            return;
        }
        parts.push(na_box('Bench__Shelf', 'benchShelf', xs[0], xs[xs.length - 1] + leg, yF1, yB0, shelfZ - thick, shelfZ));

        const rail = Math.min(v.benchRailH, shelfZ - thick);
        if (rail <= 0) return;
        const zR1 = shelfZ - thick, zR0 = zR1 - rail;
        for (let k = 0; k < xs.length - 1; k += 1) {
            parts.push(na_box('Bench__ShelfRail__Front__' + na_pad(k + 1), 'benchRail', xs[k] + leg, xs[k + 1], yF1, yF1 + b, zR0, zR1));
            parts.push(na_box('Bench__ShelfRail__Back__' + na_pad(k + 1),  'benchRail', xs[k] + leg, xs[k + 1], yB0 - b, yB0, zR0, zR1));
        }
        xs.forEach(function (x, k) {
            const rx = na_bench_rail_x(x, leg, b, k, xs.length);
            parts.push(na_box('Bench__ShelfRail__Side__' + na_pad(k + 1), 'benchRail', rx, rx + b, yF1 + b, yB0 - b, zR0, zR1));
        });
    }
    // ---------------------------------------------------------------

    function na_resolve(cfg) {
        const v = na_effective(cfg);
        const L = {
            values         : v,
            yBackPanelFront: -(v.backInset + v.back),
            parts          : [],
            fronts         : [],
            handles        : [],
            drawerBoxes    : [],
            appliances     : [],                                               // <-- V2.7.6: a housing's library appliances
            housing        : null,
            sections       : [],                                               // <-- V2.7.15: multi-section tower stack
            rail           : null,
            rails          : [],                                               // <-- V2.7.15: all hanging rails (single or double)
            plinth         : null,
            legs           : [],
            legHeight      : 0,
            warnings       : []
        };

        if (v.type === 'Base' && v.layout === 'Bench') {                       // <-- V2.7.12 (as the Ruby twin)
            na_build_bench(v, L);
        } else {
            na_build_carcass(v, L);
            na_build_fronts(v, L);
            na_build_shelves(v, L);
            na_build_drawer_boxes(v, L);
            na_build_plinth_and_legs(v, L);
        }
        L.parts = L.parts.filter(na_box_ok);

        // V2.7.8 (as the Ruby twin): a wall unit's doors and downstand run below its base.
        const low = Math.min.apply(null, [v.zBase].concat(L.fronts.map(front => front.z0), L.parts.map(part => part.z0)));
        L.bounds = {
            x0: 0,
            x1: v.width,
            y0: -(v.depth + (L.fronts.length ? v.frontStandoff + v.frontThickness : 0)),
            y1: 0,
            z0: (v.type === 'Wall') ? low : 0,
            z1: v.zBase + v.height
        };
        return L;
    }
    // ---------------------------------------------------------------

    // FUNCTION | Stretch a Leg Asset Height Value to a Plinth Height (mm)
    // ------------------------------------------------------------
    // Mirrors Na__AssetMeshBuilder.na_stretch_z: above the stretch zone moves
    // by the difference, inside it scales; shorter than the zone allows, the
    // zone closes and the rest scales to fit.
    // @param {Number} z      - height in the asset (mm)
    // @param {Object} leg    - { nominal, zoneMin, zoneMax } (asset metadata)
    // @param {Number} height - wanted leg height (mm)
    function na_stretch_leg_z(z, leg, height) {
        const nominal = Number(leg && leg.nominal) || 0;
        const lo      = Number(leg && leg.zoneMin) || 0;
        const hi      = Number(leg && leg.zoneMax) || 0;
        if (nominal <= 0 || hi <= lo) return z;
        const zone    = hi - lo;
        const delta   = height - nominal;
        const newZone = zone + delta;
        if (newZone <= 0) {
            const closed = z <= lo ? z : (z >= hi ? z - zone : lo);
            return closed * (height / (nominal - zone));
        }
        if (z <= lo) return z;
        if (z >= hi) return z + delta;
        return lo + (z - lo) * (newZone / zone);
    }
    // ---------------------------------------------------------------

    window.Na__Cabinetry__LayoutResolver = {
        na_resolve       : na_resolve,
        na_effective     : na_effective,
        na_has_fronts    : na_has_fronts,
        na_is_knob       : na_is_knob,
        na_stretch_leg_z : na_stretch_leg_z
    };

// endregion -------------------------------------------------------------------

})();

// =============================================================================
// END OF FILE
// =============================================================================
