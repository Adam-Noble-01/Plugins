/* =============================================================================
   ELEMENT ASSEMBLY STUDIO PRO - CABINET LAYOUT SPEC
   =============================================================================

   FILE       : Na__AssemblyStudio__DevTools__CabinetLayout__Spec__.js
   AUTHOR     : Noble Architecture
   PURPOSE    : Guards the Interior Cabinetry layout resolver (the JS twin of
                Na__AssemblyStudio__Cabinetry__LayoutResolver__.rb, which builds
                the same numbers in SketchUp): UK standard sizes for every unit,
                drawer and handle rules, boards that never overlap, the dialog
                defaults against the Ruby defaults, and closed asset meshes.
   CREATED    : 29-Oct-2026

   HOW TO RUN (from anywhere, needs only Node - no install, no dependencies):

       node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__CabinetLayout__Spec__.js"

   Exits 0 when everything passes, 1 otherwise.

   WHY THIS EXISTS:
   A cabinet that is a few millimetres out still looks right in the preview,
   and a door 3mm too tall clashes with the worktop only on site. These
   checks pin the UK numbers (Howdens / Wren practice: 720 carcass on 150
   legs, 560 deep, backs set in 20 for the scribe, 140 drawerline, 13mm
   runner clearance, wall units hung at 1400 so their tops meet a 1970 tall
   unit at 2120) so a change to the resolver that moves one fails here first.

   ============================================================================= */

'use strict';

const fs   = require('fs');
const path = require('path');


// -----------------------------------------------------------------------------
// REGION | Harness
// -----------------------------------------------------------------------------

const NA_ROOT    = path.resolve(__dirname, '..');
const NA_MODULES = path.join(NA_ROOT, '02__Src__AppModules');
const NA_SYSTEM  = '45__System__InteriorCabinetry';
const NA_ASSETS  = path.join(NA_ROOT, '04__Data__AssetLibrary');
const K          = 'Na__CabinetConfig__';

let na_pass = 0;
let na_fail = 0;

// HELPER FUNCTION | Assert Deep Equality and Record the Outcome
// ------------------------------------------------------------
function na_expect(label, actual, expected) {
    if (JSON.stringify(actual) === JSON.stringify(expected)) {
        na_pass += 1;
        return;
    }
    na_fail += 1;
    console.log('  FAIL  ' + label + '\n        got  ' + JSON.stringify(actual) +
                '\n        want ' + JSON.stringify(expected));
}
// ---------------------------------------------------------------

// HELPER FUNCTION | Assert a Number Within a Tolerance
// ------------------------------------------------------------
function na_near(label, actual, expected, tolerance) {
    const ok = typeof actual === 'number' && Math.abs(actual - expected) <= (tolerance || 1e-6);
    na_expect(label, ok ? expected : actual, expected);
}
// ---------------------------------------------------------------

function na_suite(title) { console.log('\n' + title); }

function na_read(relativePath) { return fs.readFileSync(path.join(NA_MODULES, relativePath), 'utf8'); }

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Shipped Modules
// -----------------------------------------------------------------------------

global.window = global;
[NA_SYSTEM + '/Na__AssemblyStudio__Cabinetry__UiSystem__Config__.js',
 NA_SYSTEM + '/Na__AssemblyStudio__Cabinetry__Viewport__LayoutResolver__.js'].forEach((relativePath) => {
    // eslint-disable-next-line no-eval
    (0, eval)('(function(){' + na_read(relativePath) + '\n})()');
});
const R = window.Na__Cabinetry__LayoutResolver;

const NA_ARRAYS = ['NA_CABINET_PRODUCT_CONFIG', 'NA_CABINET_SIZE_CONFIG', 'NA_CABINET_FRONTS_CONFIG',
                   'NA_CABINET_INTERIOR_CONFIG', 'NA_CABINET_CARCASS_CONFIG', 'NA_CABINET_PLINTH_CONFIG',
                   'NA_CABINET_HARDWARE_CONFIG', 'NA_CABINET_FINISH_CONFIG', 'NA_CABINET_OUTPUT_CONFIG'];

// HELPER FUNCTION | The Dialog's Defaults, a Product's Overrides, Then the Test's
// ------------------------------------------------------------
function na_cfg(product, overrides) {
    const cfg = {};
    NA_ARRAYS.forEach(name => (window[name] || []).forEach(d => { if (d && d.id) cfg[d.id] = d.default; }));
    Object.assign(cfg, (window.NA_CABINET_PRODUCT_DEFAULTS || {})[product] || {});
    const types = { wall: 'Wall', tall: 'Tower', wardrobe: 'Tower' };
    if (types[product]) cfg[K + 'UnitType'] = types[product];
    Object.keys(overrides || {}).forEach(key => { cfg[K + key] = overrides[key]; });
    return cfg;
}
// ---------------------------------------------------------------

const na_part  = (L, name) => L.parts.find(part => part.name === name);
const na_front = (L, name) => L.fronts.find(front => front.name === name);
const na_role  = (L, role) => L.parts.filter(part => part.role === role);

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | UK Standard Units
// -----------------------------------------------------------------------------

na_suite('Base unit, 600 (the default)');
{
    const L = R.na_resolve(na_cfg('base'));
    const v = L.values;
    na_expect('Carcass 600 x 720 x 560 on a 150 plinth', [v.width, v.height, v.depth, v.zBase], [600, 720, 560, 150]);
    na_expect('20mm board by default, 9mm back', [v.board, v.back], [20, 9]);
    na_expect('Sides run full height and depth', [na_part(L, 'SidePanel__Left').z0, na_part(L, 'SidePanel__Left').z1, na_part(L, 'SidePanel__Left').y0], [150, 870, -560]);
    na_expect('Two top rails, 100 deep', na_role(L, 'rail').map(p => [p.name, p.y1 - p.y0]), [['TopRail__Front', 100], ['TopRail__Rear', 100]]);
    na_expect('One shelf', na_role(L, 'shelf').length, 1);
    const door = na_front(L, 'Door');
    na_expect('One door, 597 x 717, 20 thick, hinged left', [door.x1 - door.x0, door.z1 - door.z0, door.y1 - door.y0, door.hinge], [597, 717, 20, 'Left']);
    na_expect('Door clears the carcass top by half a gap', 870 - door.z1, 1.5);
    const handle = L.handles[0];
    na_expect('Handle vertical on the opening edge, 40 in, 60 down', [handle.orientation, 598.5 - handle.x, door.z1 - handle.z, handle.anchor], ['vertical', 40, 60, 'top']);
    na_expect('Four legs, 150 high', [L.legs.length, L.legHeight], [4, 150]);
    na_expect('Plinth set back 40 from the carcass front', L.plinth.y0 + v.depth, 40);
    na_expect('Front legs 35 behind the plinth', L.legs.filter(leg => leg.y < -200).map(leg => Math.round(leg.y - L.plinth.y1)), [35, 35]);
}

na_suite('Drawer pack (pan drawers)');
{
    const L = R.na_resolve(na_cfg('drawers'));
    const heights = L.fronts.map(front => Math.round((front.z1 - front.z0) * 10) / 10);
    na_expect('Three fronts, 140 drawerline over two 285.5 pans', heights, [140, 285.5, 285.5]);
    na_expect('3mm between fronts', [L.fronts[0].z0 - L.fronts[1].z1, L.fronts[1].z0 - L.fronts[2].z1], [3, 3]);
    na_expect('Slim front: handle centred on it', L.handles[0].z, (L.fronts[0].z0 + L.fronts[0].z1) / 2);
    na_expect('Pan fronts: handle centred on the 70 top rail', L.handles.slice(1).map((h, i) => L.fronts[i + 1].z1 - h.z), [35, 35]);
    na_expect('Handles horizontal and centred across', L.handles.map(h => [h.orientation, h.x]), [['horizontal', 300], ['horizontal', 300], ['horizontal', 300]]);
    na_expect('A drawer box behind each front', L.drawerBoxes.length, 3);
    L.drawerBoxes.forEach((box, i) => {
        const left  = box.parts.find(p => p.name.endsWith('Side__Left'));
        const right = box.parts.find(p => p.name.endsWith('Side__Right'));
        na_expect('Box ' + (i + 1) + ': 13mm runner clearance each side', [left.x0 - 20, 580 - right.x1], [13, 13]);
        na_expect('Box ' + (i + 1) + ': 500 long, clear of the back', [left.y1 - left.y0, left.y1 <= L.yBackPanelFront - 10], [500, true]);
        na_expect('Box ' + (i + 1) + ': 30 under its front top', L.fronts[i].z1 - left.z1, 30);
    });
}

na_suite('Wall unit');
{
    const L = R.na_resolve(na_cfg('wall'));
    const v = L.values;
    na_expect('720 x 300, hung at 1400, top at 2120', [v.height, v.depth, v.zBase, v.zBase + v.height], [720, 300, 1400, 2120]);
    na_expect('No legs, no plinth', [L.legs.length, L.plinth], [0, null]);
    na_expect('Top panel, two shelves', [na_role(L, 'top').length, na_role(L, 'shelf').length], [1, 2]);
    na_expect('Handle near the bottom of the door', [L.handles[0].anchor, L.handles[0].z - L.fronts[0].z0], ['bottom', 60]);
}

na_suite('Tall larder and wardrobe');
{
    const tall = R.na_resolve(na_cfg('tall'));
    const wall = R.na_resolve(na_cfg('wall'));
    na_expect('Tall top meets the wall unit top (1970 + 150 = 2120)', tall.values.zBase + tall.values.height, wall.values.zBase + wall.values.height);
    na_expect('Split doors, upper over lower', tall.fronts.map(f => f.name), ['Door__Upper', 'Door__Lower']);
    na_expect('Fixed shelf at the split', na_role(tall, 'fixedShelf').length, 1);
    na_expect('Handles meet at the split', tall.handles.map(h => h.anchor), ['bottom', 'top']);

    // V2.7.5: with neither a plinth nor legs a floor unit stands on the floor (SK02 R23 stood 150 up)
    const bare    = R.na_resolve(na_cfg('tall', { PlinthEnabled: false, LegsEnabled: false, TowerFrontLayout: 'Open', TowerDepth_mm: 200 }));
    const onLegs  = R.na_resolve(na_cfg('tall', { PlinthEnabled: false, LegsEnabled: true }));
    const plinthd = R.na_resolve(na_cfg('tall', { PlinthEnabled: true, LegsEnabled: false }));
    na_expect('Plinth and legs off: on the floor, no plinth, no legs', [bare.values.zBase, !!bare.plinth, (bare.legs || []).length], [0, false, 0]);
    na_expect('Legs only, or a plinth only: 150 up', [onLegs.values.zBase, plinthd.values.zBase], [150, 150]);

    const robe = R.na_resolve(na_cfg('wardrobe'));
    na_expect('Wardrobe 2150 x 600 on 150', [robe.values.height, robe.values.depth, robe.values.zBase], [2150, 600, 150]);
    na_expect('Hat shelf and hanging rail', [na_role(robe, 'hatShelf').length, !!robe.rail], [1, true]);
    na_expect('Rail centred in the depth', robe.rail.y, -(robe.values.depth - robe.values.back - robe.values.backInset) / 2 - robe.values.back - robe.values.backInset);
    na_expect('One full height door, handle at 1050', [robe.fronts.length, robe.handles[0].z], [1, 1050]);
}

na_suite('Appliance housing (V2.7.6: door, warming drawer, oven, door)');
{
    const H = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Housing', DoorStyle: 'Flat', HandleAssetKey: 'None' }));
    const r = n => Math.round(n * 10) / 10;
    na_expect('Doors below and above the stack', H.fronts.map(f => [f.name, r(f.z0), r(f.z1)]), [['Door__Lower', 151.5, 868.5], ['Door__Upper', 1616.5, 2118.5]]);
    na_expect('Warming drawer 870-1015 under the oven 1015-1615', H.appliances.map(a => [a.name, a.code, a.z0, a.z1, a.x0, a.y]),
              [['Appliance__Lower', '17_1002', 870, 1015, 0, -560], ['Appliance__Upper', '17_1001', 1015, 1615, 0, -560]]);
    na_expect('A shelf under each aperture and one over the stack', na_role(H, 'fixedShelf').map(p => [p.name, p.z0, p.z1]),
              [['ApplianceShelf__Lower', 870, 890], ['ApplianceShelf__Upper', 1015, 1035], ['ApplianceShelf__Top', 1595, 1615]]);
    na_expect('No handles on handleless doors', H.handles.length, 0);
    na_expect('No warnings', H.warnings, []);
    const ovenOnly = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Housing', HousingLowerAppliance: 'None', HousingApertureBase_mm: 900 }));
    na_expect('Lower slot None: the oven alone from 900', ovenOnly.appliances.map(a => [a.slot, a.z0, a.z1]), [['Upper', 900, 1500]]);
    const wide = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Housing', Width_mm: 700 }));
    na_expect('A 700 unit centres the 600 slot', wide.appliances.map(a => a.x0), [50, 50]);
    const tooTall = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Housing', HousingApertureBase_mm: 1700 }));
    na_expect('A stack above the top warns and drops the upper door', [tooTall.warnings.length, tooTall.fronts.map(f => f.name)], [1, ['Door__Lower']]);
    const byRun = R.na_resolve(na_cfg('tall', { PlinthByRun: true }));
    const own   = R.na_resolve(na_cfg('tall'));
    na_expect('PlinthByRun: no board of its own, still 150 up, legs where they were',
              [byRun.plinth, byRun.values.zBase, JSON.stringify(byRun.legs) === JSON.stringify(own.legs)], [null, 150, true]);
}

na_suite('Handleless (V2.7.8: Adam\'s approved detail, SK02, 23-Nov-2026)');
{
    const r  = n => Math.round(n * 10) / 10;
    const G  = { edge: 'top', height: 20, depth: 10, fillet: 5 };
    const base = R.na_resolve(na_cfg('base', { DoorStyle: 'Handleless' }));
    const door = na_front(base, 'Door');
    na_expect('Base: the door top 20 under the carcass top (870), its foot half a gap up', [r(door.z0), r(door.z1)], [151.5, 850]);
    na_expect('Base: a 20 x 10 groove in the back of its top, R5 fillet', door.backGroove, G);
    na_expect('Base: no handles, no warnings', [base.handles.length, base.warnings], [0, []]);

    const drawers = R.na_resolve(na_cfg('drawers', { DoorStyle: 'Handleless' }));
    na_expect('Drawers: a 20 gap above every front, 140 top drawer, two pans share the rest',
              drawers.fronts.map(f => [r(f.z0), r(f.z1)]), [[710, 850], [430.8, 690], [151.5, 410.8]]);
    na_expect('Drawers: every front grooved at its top', drawers.fronts.map(f => f.backGroove && f.backGroove.edge), ['top', 'top', 'top']);

    const drawerDoor = R.na_resolve(na_cfg('base', { DoorStyle: 'Handleless', BaseFrontLayout: 'DrawerDoors' }));
    na_expect('Drawer + door: the door 20 under the drawer', drawerDoor.fronts.map(f => [f.name, r(f.z0), r(f.z1)]),
              [['DrawerFront__01', 710, 850], ['Door__Lower', 151.5, 690]]);

    const wall = R.na_resolve(na_cfg('wall', { DoorStyle: 'Handleless' }));
    const wd   = na_front(wall, 'Door');
    na_expect('Wall: the door runs 20 below the base (1400), half a gap under the top', [r(wd.z0), r(wd.z1)], [1380, 2118.5]);
    na_expect('Wall: grooved at its foot', wd.backGroove, Object.assign({}, G, { edge: 'bottom' }));
    na_expect('Wall: sides carried down to the door\'s foot', na_role(wall, 'side').map(p => p.z0), [1380, 1380]);
    const rail = na_part(wall, 'Downstand__Front');
    na_expect('Wall: a rail 32 deep x 20 high behind the door\'s foot', rail && [rail.x0, rail.x1, rail.y0, rail.y1, rail.z0, rail.z1], [20, 580, -300, -268, 1380, 1400]);
    na_expect('Wall: the bounds reach the door\'s foot', wall.bounds.z0, 1380);
    const bare = R.na_resolve(na_cfg('wall', { DoorStyle: 'Handleless', HandleWallDownstand: false }));
    na_expect('Wall, downstand off: sides at the base, no rail, the door still 20 below', [na_role(bare, 'side').map(p => p.z0), na_role(bare, 'downstand').length, r(na_front(bare, 'Door').z0)], [[1400, 1400], 0, 1380]);

    const H = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Housing', DoorStyle: 'Handleless' }));
    na_expect('Housing: the door below stops 25 under the warming drawer (870); the door above 20 under the top (2120)',
              H.fronts.map(f => [f.name, r(f.z0), r(f.z1)]), [['Door__Lower', 151.5, 845], ['Door__Upper', 1616.5, 2100]]);
    const band = na_part(H, 'Downstand__Band');
    na_expect('Housing: a 20 board hung 50 under the appliance\'s shelf, on the carcass front', band && [band.x0, band.x1, band.y0, band.y1, band.z0, band.z1], [20, 580, -560, -540, 820, 870]);
    const lowerShelves = na_role(H, 'shelf').filter(p => p.z0 < 870);
    na_expect('Housing: the lower cupboard keeps a shelf, under the downstand', [lowerShelves.length > 0, lowerShelves.every(p => p.z1 <= 820 + 1e-6)], [true, true]);

    const gap = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Housing', DoorStyle: 'Handleless', FrontStandoff_mm: 2 }));
    na_expect('A 2 gap behind the fronts: doors 562 to 582 off the wall line, the appliances with them',
              [na_front(gap, 'Door__Lower').y1, na_front(gap, 'Door__Lower').y0, gap.appliances.map(a => a.y), gap.bounds.y0], [-562, -582, [-562, -562], -582]);
    const old = R.na_resolve(na_cfg('base'));
    na_expect('Shaker as before: no groove, no gap behind, the door to 868.5', [na_front(old, 'Door').backGroove, na_front(old, 'Door').y1, r(na_front(old, 'Door').z1)], [null, -560, 868.5]);
}

na_suite('Appliance stack (V2.7.8: four slots, a filler below; SK02\'s tall housing, 23-Nov-2026)');
{
    const r   = n => Math.round(n * 10) / 10;
    const SK  = { TowerFrontLayout: 'Housing', DoorStyle: 'Handleless', PlinthHeight_mm: 120, TowerHeight_mm: 2085,
                  HousingApertureBase_mm: 560, HousingBelowFront: 'Filler',
                  HousingLowerAppliance: '17_1002', HousingLowerAperture_mm: 145,
                  HousingUpperAppliance: '17_1001', HousingUpperAperture_mm: 600,
                  HousingThirdAppliance: '17_1001', HousingThirdAperture_mm: 600 };
    const S = R.na_resolve(na_cfg('tall', SK));
    na_expect('SK02: warming drawer 560-705, oven 705-1305, oven 1305-1905', S.appliances.map(a => [a.name, a.code, a.z0, a.z1]),
              [['Appliance__Lower', '17_1002', 560, 705], ['Appliance__Upper', '17_1001', 705, 1305], ['Appliance__Third', '17_1001', 1305, 1905]]);
    na_expect('SK02: a filler from the plinth to the band under the warming drawer, a door above to 20 under the top (2205)',
              S.fronts.map(f => [f.name, f.kind, r(f.x0), r(f.x1), r(f.z0), r(f.z1)]),
              [['Filler__Lower', 'filler', 1.5, 598.5, 121.5, 535], ['Door__Upper', 'door', 1.5, 598.5, 1906.5, 2185]]);
    const filler = na_front(S, 'Filler__Lower');
    na_expect('SK02: the filler is flat, with no groove and no handle', [filler.style, filler.shaker, filler.backGroove, filler.groove, S.handles.length], ['Flat', null, null, null, 0]);
    na_expect('SK02: a shelf under each aperture and one over the stack', na_role(S, 'fixedShelf').map(p => [p.name, p.z0, p.z1]),
              [['ApplianceShelf__Lower', 560, 580], ['ApplianceShelf__Upper', 705, 725], ['ApplianceShelf__Third', 1305, 1325], ['ApplianceShelf__Top', 1885, 1905]]);
    const band = na_part(S, 'Downstand__Band');
    na_expect('SK02: the band downstand still backs the gap under the warming drawer', band && [band.z0, band.z1], [510, 560]);
    const withDoor = R.na_resolve(na_cfg('tall', Object.assign({}, SK, { HousingBelowFront: 'Door' })));
    na_expect('SK02: no cupboard shelves behind the filler; the top cupboard keeps the shelves it has with a door below',
              [na_role(S, 'shelf').every(p => p.z0 >= 1905), na_role(S, 'shelf').map(p => p.z0), na_role(S, 'shelf').length > 0],
              [true, na_role(withDoor, 'shelf').filter(p => p.z0 >= 1905).map(p => p.z0), true]);
    na_expect('SK02: no warnings', S.warnings, []);

    const shaker = R.na_resolve(na_cfg('tall', Object.assign({}, SK, { DoorStyle: 'Shaker' })));
    const sf = na_front(shaker, 'Filler__Lower');
    na_expect('Shaker: the filler takes the shaker frame, to half a gap under the stack; only the door has a handle',
              [!!sf.shaker, sf.style, r(sf.z1), shaker.handles.map(h => h.front)], [true, 'Shaker', 558.5, ['Door__Upper']]);

    const gaps = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Housing', HousingLowerAppliance: 'None', HousingThirdAppliance: 'None',
                                               HousingFourthAppliance: '17_1002', HousingFourthAperture_mm: 145, HousingApertureBase_mm: 900 }));
    na_expect('A None slot takes no aperture: oven (2) then warming drawer (4) from 900', gaps.appliances.map(a => [a.slot, a.z0, a.z1]),
              [['Upper', 900, 1500], ['Fourth', 1500, 1645]]);
    const door = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Housing' }));
    na_expect('Defaults as before: a door below, two appliances', [door.fronts.map(f => f.name), door.appliances.length], [['Door__Lower', 'Door__Upper'], 2]);

    // SetOut v4's oven tower in the 715 niche (MANAGER, 21:58, 23-Nov-2026): kick 120, filler to 315,
    // band 25 with its downstand, warming drawer 340-485, ovens 485-1085 and 1085-1685, a door above.
    const V4 = R.na_resolve(na_cfg('tall', Object.assign({}, SK, { HousingApertureBase_mm: 340 })));
    na_expect('SetOut v4: warming drawer 340-485, ovens 485-1085 and 1085-1685', V4.appliances.map(a => [a.code, a.z0, a.z1]),
              [['17_1002', 340, 485], ['17_1001', 485, 1085], ['17_1001', 1085, 1685]]);
    na_expect('SetOut v4: filler 121.5-315, door 1686.5-2185 (the 20 grip gap under the 2205 top)', V4.fronts.map(f => [f.name, r(f.z0), r(f.z1)]),
              [['Filler__Lower', 121.5, 315], ['Door__Upper', 1686.5, 2185]]);
    const v4band = na_part(V4, 'Downstand__Band');
    na_expect('SetOut v4: the band downstand 290-340, no warnings', [v4band && [v4band.z0, v4band.z1], V4.warnings], [[290, 340], []]);
}

na_suite('Belfast sink base unit and handle alignment (V2.7.11)');
{
    const r = n => Math.round(n * 10) / 10;
    const B = R.na_resolve(na_cfg('base', {
        BaseFrontLayout: 'BelfastSink',
        HandleAssetKey: 'Na__Cabinetry__Handle__Type-05__ShakerPull__cc128mm',
        HandleVerticalAlign: 'Centre',
        HandleEdgeInset_mm: 35,
        BaseShelfCount: 0
    }));
    na_expect('BelfastSink: open top recess above Z=620 (no top rails/panel)', [na_role(B, 'rail').length, na_role(B, 'top').length], [0, 0]);
    na_expect('BelfastSink: sides and back stop at Z=620', [na_part(B, 'SidePanel__Left').z1, na_part(B, 'SidePanel__Right').z1, na_part(B, 'BackPanel').z1], [620, 620, 620]);
    const bearer = na_part(B, 'BelfastBearer');
    na_expect('BelfastSink: 40mm solid bearer shelf at Z=580..620 full carcass depth', bearer && [bearer.x0, bearer.x1, bearer.y0, bearer.y1, bearer.z0, bearer.z1], [20, 580, -560, -29, 580, 620]);
    na_expect('BelfastSink: auto twin lowered Shaker doors at Z=151.5..578.5', B.fronts.map(f => [f.name, r(f.x0), r(f.x1), r(f.z0), r(f.z1)]),
              [['Door__Lower__Left', 1.5, 298.5, 151.5, 578.5], ['Door__Lower__Right', 301.5, 598.5, 151.5, 578.5]]);
    na_expect('BelfastSink: twin handles centred vertically at Z=365 (290..440 for 150mm pull) and 35mm on stiles',
              B.handles.map(h => [h.anchor, r(h.x), r(h.z)]), [['centre', 263.5, 365], ['centre', 336.5, 365]]);
    na_expect('BelfastSink: bounds top stays 870 so run worktop sits flush', [B.bounds.z0, B.bounds.z1, B.warnings], [0, 870, []]);

    const BShelf = R.na_resolve(na_cfg('base', { BaseFrontLayout: 'BelfastSink', BaseShelfCount: 1 }));
    na_expect('BelfastSink with 1 shelf: shelf sits cleanly below bearer (170..580)',
              [na_role(BShelf, 'shelf').length, na_role(BShelf, 'shelf').every(s => s.z0 >= 170 && s.z1 <= 580)], [1, true]);

    const midBase = R.na_resolve(na_cfg('base', { Width_mm: 500, HandleVerticalAlign: 'Centre', HandleEdgeInset_mm: 35 }));
    na_expect('Base door with HandleVerticalAlign=Centre: Z=510 (420..600 for 180mm pull)',
              [midBase.handles[0].anchor, r(midBase.handles[0].x), r(midBase.handles[0].z)], ['centre', 463.5, 510]);
    const lowWall = R.na_resolve(na_cfg('wall', { WallHeight_mm: 800, WallMountHeight_mm: 1410, HandleVerticalAlign: 'Bottom', HandleEndInset_mm: 120, HandleEdgeInset_mm: 35 }));
    na_expect('Wall door with HandleVerticalAlign=Bottom and end inset 120',
              [lowWall.handles[0].anchor, r(lowWall.handles[0].z)], ['bottom', 1531.5]);
}

na_suite('Bench (V2.7.12: SK02 Doggy Room, Ref 03 "02 Olive lockers", 29-Nov-2026)');
{
    const r = n => Math.round(n * 1000) / 1000;
    const B = R.na_resolve(na_cfg('bench'));
    na_expect('Bench: 1500 x 420 x 400 on the floor; no fronts, handles, plinth or legs',
              [B.values.width, B.values.height, B.values.depth, B.values.zBase, B.fronts.length, B.handles.length, B.plinth, B.legs.length],
              [1500, 420, 400, 0, 0, 0, null, 0]);
    const top = na_part(B, 'Bench__Top');
    na_expect('Bench: one top over the whole length, 30 thick', top && [top.x0, top.x1, top.y0, top.y1, top.z0, top.z1], [0, 1500, -400, 0, 390, 420]);
    const legs = na_role(B, 'benchLeg');
    na_expect('Bench: 3 bays, so 4 leg lines front and back (8 legs)', legs.length, 8);
    na_expect('Bench: leg lines 10 in from the ends, evenly spaced',
              legs.filter(l => l.name.indexOf('Front') !== -1).map(l => r(l.x0)), [10, 488.333, 966.667, 1445]);
    const f1 = na_part(B, 'Bench__Leg__Front__01'), b1 = na_part(B, 'Bench__Leg__Back__01');
    na_expect('Bench: front legs 10 behind the top\'s edge, back legs on the wall line, 45 square, up to the top',
              [f1.y0, f1.y1, b1.y0, b1.y1, f1.z0, f1.z1], [-390, -345, -45, 0, 0, 390]);
    const shelf = na_part(B, 'Bench__Shelf');
    na_expect('Bench: shoe shelf top at 120, between the leg rows, end legs to end legs',
              shelf && [shelf.x0, shelf.x1, shelf.y0, shelf.y1, shelf.z0, shelf.z1], [10, 1490, -345, -45, 100, 120]);
    na_expect('Bench: aprons 50 under the top (3 front, 3 back, 4 side)',
              [B.parts.filter(p => p.name.indexOf('__Apron__') !== -1).length, na_part(B, 'Bench__Apron__Front__01').z0], [10, 340]);
    na_expect('Bench: shelf rails 40 under the shelf (3 front, 3 back, 4 side)',
              [B.parts.filter(p => p.name.indexOf('__ShelfRail__') !== -1).length, na_part(B, 'Bench__ShelfRail__Side__02').z0], [10, 60]);
    na_expect('Bench: end cross rails flush with the outside, the middle ones centred to the nearest 5',
              [na_part(B, 'Bench__Apron__Side__01').x0, r(na_part(B, 'Bench__Apron__Side__02').x0), na_part(B, 'Bench__Apron__Side__04').x1], [10, 503.333, 1490]);
    const setout = R.na_resolve(na_cfg('bench', { Width_mm: 1460, BaseHeight_mm: 410, BaseDepth_mm: 420, BenchLegSize_mm: 50, BenchTopOverhang_mm: 0,
                                                  BenchTopEndOverhang_mm: 0, BenchShelfHeight_mm: 125, BenchShelfThickness_mm: 25, BoardThickness_mm: 25 }));
    const onGrid = setout.parts.every(p => ['x0', 'x1', 'y0', 'y1', 'z0', 'z1'].every(k => Math.abs(p[k] / 5 - Math.round(p[k] / 5)) < 1e-9));
    na_expect('SK02 SetOut v1 bench (1460 x 410 x 420, 50 legs, 25 rails): every corner on the 5 mm grid, 30 parts', [onGrid, setout.parts.length], [true, 30]);
    na_expect('Bench: every part a bench board, no warnings',
              [B.parts.every(p => ['benchTop', 'benchLeg', 'benchRail', 'benchShelf'].indexOf(p.role) !== -1), B.warnings], [true, []]);
    na_expect('Bench: bounds are the top', [B.bounds.x0, B.bounds.x1, B.bounds.y0, B.bounds.y1, B.bounds.z0, B.bounds.z1], [0, 1500, -400, 0, 0, 420]);

    const problems = [];
    [[600, 1], [1500, 3], [2300, 3], [2600, 4], [3000, 6], [900, 6], [1200, 2]].forEach(size => {
        [[45, 30], [70, 40], [30, 18]].forEach(build => {
            const L = R.na_resolve(na_cfg('bench', { Width_mm: size[0], BenchBays: size[1], BenchLegSize_mm: build[0], BenchTopThickness_mm: build[1] }));
            for (let i = 0; i < L.parts.length; i++) {
                for (let j = i + 1; j < L.parts.length; j++) {
                    if (na_overlap(L.parts[i], L.parts[j])) problems.push(size.join('/') + ': ' + L.parts[i].name + ' overlaps ' + L.parts[j].name);
                }
                const p = L.parts[i];
                if (p.x0 < -1e-6 || p.x1 > size[0] + 1e-6 || p.y0 < -L.values.depth - 1e-6 || p.y1 > 1e-6 || p.z0 < -1e-6 || p.z1 > L.values.height + 1e-6)
                    problems.push(size.join('/') + ': ' + p.name + ' outside the bench');
            }
        });
    });
    na_expect('Bench: no boards overlap or leave the bench (21 sizes, bays and builds)', problems.slice(0, 8), []);

    const short = R.na_resolve(na_cfg('bench', { Width_mm: 900, BenchBays: 6 }));
    na_expect('Bench: 900 is too short for 6 bays, so it has 4, with a warning',
              [na_role(short, 'benchLeg').length, short.warnings], [10, ['The bench is too short for 6 bays, so it has 4.']]);
    const bare = R.na_resolve(na_cfg('bench', { BenchShelfHeight_mm: 0, BenchApronHeight_mm: 0 }));
    na_expect('Bench: no shelf and no aprons leaves the top and 8 legs', bare.parts.length, 9);
    const high = R.na_resolve(na_cfg('bench', { BenchShelfHeight_mm: 300 }));
    na_expect('Bench: a shelf within 60 of the aprons is left out, with a warning',
              [!!na_part(high, 'Bench__Shelf'), high.warnings], [false, ['The shoe shelf does not fit under the seat, so it is left out.']]);
    const raised = R.na_resolve(na_cfg('bench', { PlinthEnabled: true, LegsEnabled: true }));
    na_expect('Bench: the plinth and legs switches never raise it', [raised.values.zBase, raised.plinth, raised.legs.length], [0, null, 0]);
    const doggy = R.na_resolve(na_cfg('bench', { Width_mm: 2300, BenchBays: 3 }));
    na_expect('Bench: a 2300 bench of 3 bays has its leg lines 10 in, 745 apart (700 clear)',
              na_role(doggy, 'benchLeg').filter(l => l.name.indexOf('Front') !== -1).map(l => r(l.x0)), [10, 755, 1500, 2245]);
}

na_suite('Shelves on the 5 mm grid (V2.7.12: SK02 Doggy Room VALIDATOR, 29-Nov-2026)');
{
    const onFive = z => Math.abs(z / 5 - Math.round(z / 5)) < 1e-9;
    const d1 = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Doors', Width_mm: 400, DoorCount: '1', TowerHeight_mm: 2480, TowerDepth_mm: 580,
                                            BoardThickness_mm: 18, PlinthHeight_mm: 100, LegsEnabled: false, TowerShelfCount: 4 }));
    na_expect('SK02 D1 larder (2480, 18 board, 4 shelves): every shelf top on the grid', na_role(d1, 'shelf').map(p => p.z1), [610, 1105, 1595, 2090]);
    const problems = [];
    ['base', 'wall', 'tall', 'wardrobe'].forEach(product => [0, 1, 2, 3, 4, 6].forEach(count => [18, 20].forEach(board => {
        const key = product === 'wall' ? 'WallShelfCount' : (product === 'base' ? 'BaseShelfCount' : 'TowerShelfCount');
        const L = R.na_resolve(na_cfg(product, { [key]: count, BoardThickness_mm: board }));
        na_role(L, 'shelf').forEach(p => { if (!onFive(p.z1)) problems.push(product + '/' + count + '/' + board + ': ' + p.name + ' top ' + p.z1); });
    })));
    na_expect('Every adjustable shelf top on the grid (4 products, 6 counts, 2 boards)', problems.slice(0, 6), []);
}

na_suite('Shaker mid rail (V2.7.12)');
{
    const tall = extra => R.na_resolve(na_cfg('tall', Object.assign({ TowerFrontLayout: 'Doors', Width_mm: 900, DoorCount: '2' }, extra || {})));
    const off = tall();
    na_expect('Default None: no mid rail on any door', off.fronts.map(f => !!(f.shaker && f.shaker.mid)), [false, false]);
    const mid = tall({ ShakerMidRail: 'One' });
    na_expect('One: each door gets a 70 rail centred on its middle (1135)', mid.fronts.map(f => [f.shaker.mid.z0, f.shaker.mid.z1]), [[1100, 1170], [1100, 1170]]);
    const set = tall({ ShakerMidRail: 'One', ShakerMidRailHeight_mm: 1000 });
    na_expect('ShakerMidRailHeight_mm 1000: the rail centred 1000 above the floor', set.fronts.map(f => [f.shaker.mid.z0, f.shaker.mid.z1]), [[965, 1035], [965, 1035]]);
    const low = tall({ ShakerMidRail: 'One', ShakerMidRailHeight_mm: 300 });
    na_expect('A height outside the panels leaves one panel, with a warning',
              [low.fronts.map(f => !!f.shaker.mid), low.warnings.length], [[false, false], 2]);
    const flat = tall({ ShakerMidRail: 'One', DoorStyle: 'Flat' });
    na_expect('Flat doors take no mid rail', flat.fronts.map(f => f.shaker), [null, null]);
    const drawers = R.na_resolve(na_cfg('drawers', { ShakerMidRail: 'One' }));
    na_expect('Drawer fronts take no mid rail', drawers.fronts.some(f => f.shaker && f.shaker.mid), false);
    const wall = R.na_resolve(na_cfg('wall', { WallHeight_mm: 250, ShakerMidRail: 'One' }));
    na_expect('A wall door too short for two panels keeps one, with a warning', [wall.fronts.some(f => f.shaker && f.shaker.mid), wall.warnings.length > 0], [false, true]);
    const pulls = tall({ ShakerMidRail: 'One', ShakerMidRailHeight_mm: 1265, HandleOrientation: 'Vertical', HandleCentreHeight_mm: 1265,
                         HandleAssetKey: 'Na__Cabinetry__Handle__Type-06__LongDPull__cc320mm' });
    na_expect('HandleCentreHeight_mm 1265: both pulls centred on the mid rail line',
              pulls.handles.map(h => [h.orientation, h.anchor, h.z]), [['vertical', 'centre', 1265], ['vertical', 'centre', 1265]]);
    const offDoor = tall({ HandleCentreHeight_mm: 2400 });
    na_expect('A handle height off the door keeps the rule, with a warning',
              [offDoor.handles.map(h => h.z), offDoor.warnings.length], [off.handles.map(h => h.z), 2]);
    na_expect('The mid rail never changes the parts, handles or bounds',
              [JSON.stringify(mid.parts) === JSON.stringify(off.parts), JSON.stringify(mid.handles) === JSON.stringify(off.handles), JSON.stringify(mid.bounds) === JSON.stringify(off.bounds)],
              [true, true, true]);
}

na_suite('Dressing room upgrades: Glass/Mirror doors, multi-bars, 3 doors, glass shelves, mirror back, Sections & DoubleHanging (V2.7.15)');
{
    const r = n => Math.round(n * 10) / 10;
    const onFive = z => Math.abs(z / 5 - Math.round(z / 5)) < 1e-9;

    // 1. DoorPanelInfill + 2/3 glazing bars + custom bar width (EB03 glazed doors)
    const glazed = R.na_resolve(na_cfg('wardrobe', {
        Width_mm: 1000, TowerHeight_mm: 1970, DoorStyle: 'Shaker', DoorPanelInfill: 'Glass',
        ShakerFrameWidth_mm: 75, ShakerMidRail: 'Two', ShakerMidRailWidth_mm: 25
    }));
    na_expect('Glazed Shaker doors: both doors have infill Glass and 2 glazing bars (25mm wide)',
              glazed.fronts.map(f => [f.infill, f.shaker.mids.length, r(f.shaker.mids[0].z1 - f.shaker.mids[0].z0), f.shaker.mid]),
              [['Glass', 2, 25, undefined], ['Glass', 2, 25, undefined]]);
    const f0 = glazed.fronts[0];
    const p1 = f0.shaker.mids[0].z0 - (f0.z0 + f0.shaker.rail);
    const p2 = f0.shaker.mids[1].z0 - f0.shaker.mids[0].z1;
    const p3 = (f0.z1 - f0.shaker.rail) - f0.shaker.mids[1].z1;
    na_expect('Glazed 2-bar Shaker: 3 equal panes', [r(p1), r(p2), r(p3)], [r(p1), r(p1), r(p1)]);

    const threeBars = R.na_resolve(na_cfg('wardrobe', { ShakerMidRail: 'Three', ShakerMidRailWidth_mm: 20, DoorPanelInfill: 'Mirror' }));
    na_expect('Mirrored 3-bar Shaker: infill Mirror and 3 bars of 20mm',
              [threeBars.fronts[0].infill, threeBars.fronts[0].shaker.mids.length, r(threeBars.fronts[0].shaker.mids[0].z1 - threeBars.fronts[0].shaker.mids[0].z0)],
              ['Mirror', 3, 20]);

    const shortTwo = R.na_resolve(na_cfg('wall', { WallHeight_mm: 300, ShakerMidRail: 'Two' }));
    na_expect('Too short for 2 bars: warns and skips bars', [shortTwo.fronts[0].shaker.mids, shortTwo.warnings.length > 0], [undefined, true]);

    // 2. Three doors across
    const triple = R.na_resolve(na_cfg('wardrobe', { Width_mm: 1350, DoorCount: '3', HingeSide: 'Left' }));
    na_expect('3 doors across: Left, Centre, Right with equal widths and outward/centre hinges',
              triple.fronts.map(f => [f.name, r(f.x1 - f.x0), f.hinge]),
              [['Door__Left', 447, 'Left'], ['Door__Centre', 447, 'Left'], ['Door__Right', 447, 'Right']]);
    const narrowTriple = R.na_resolve(na_cfg('base', { Width_mm: 280, DoorCount: '3' }));
    na_expect('280mm too narrow for 3 doors: falls back to 2 with warning',
              [narrowTriple.fronts.length, narrowTriple.warnings], [2, ['Too narrow for three doors, so it has two.']]);

    // 3. Glass shelving + Mirror back (NP03 loft & MockupCabinets)
    const loftGlass = R.na_resolve(na_cfg('tall', {
        Width_mm: 930, TowerHeight_mm: 2000, TowerDepth_mm: 350, PlinthHeight_mm: 100,
        TowerFrontLayout: 'Open', TowerShelfCount: 4,
        ShelfMaterialType: 'Glass', GlassShelfThickness_mm: 10,
        MirrorBack: 'OpenZones', MirrorBackThickness_mm: 10
    }));
    const mb = na_part(loftGlass, 'MirrorBack');
    const gShelves = na_role(loftGlass, 'shelf');
    na_expect('Open glass shelving: MirrorBack 10mm thick flush against back panel, material mirror',
              mb && [mb.role, mb.material, mb.y1 - mb.y0, mb.y1 === loftGlass.yBackPanelFront], ['mirrorBack', 'mirror', 10, true]);
    na_expect('Open glass shelving: 4 glass shelves, 10mm thick, stopping flush at mirror front, all on 5mm grid',
              [gShelves.length, gShelves.every(s => s.material === 'glass' && Math.abs((s.z1 - s.z0) - 10) < 1e-6),
               gShelves.every(s => Math.abs(s.y1 - mb.y0) < 1e-6), gShelves.every(s => onFive(s.z1) && onFive(s.z0))],
              [4, true, true, true]);
    const closedOpenZones = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'Doors', MirrorBack: 'OpenZones' }));
    const closedFull      = R.na_resolve(na_cfg('tall', { TowerFrontLayout: 'SplitDoors', MirrorBack: 'Full' }));
    na_expect('MirrorBack OpenZones skips closed doors; Full adds one mirror per SplitDoors zone',
              [na_role(closedOpenZones, 'mirrorBack').length, na_role(closedFull, 'mirrorBack').length], [0, 2]);

    // 4. MockupCabinets Right Unit (Sections: 3 drawers at bottom 720mm + open glass shelving with mirror back above)
    const mockupRight = R.na_resolve(na_cfg('tall', {
        Width_mm: 930, TowerHeight_mm: 2000, TowerDepth_mm: 350, PlinthHeight_mm: 100,
        TowerFrontLayout: 'Sections', DrawerLayout: 'Equal',
        Section1Front: 'Drawers', Section1Height_mm: 720, Section1Count: 3,
        Section2Front: 'Open', Section2Height_mm: 0, Section2Interior: 'Shelves', Section2Count: 3,
        Section3Front: 'None', Section4Front: 'None',
        ShelfMaterialType: 'Glass', GlassShelfThickness_mm: 10,
        MirrorBack: 'OpenZones', MirrorBackThickness_mm: 10
    }));
    na_expect('MockupCabinets right: 3 equal drawer fronts (237mm each) + 3 drawer boxes + 1 fixed shelf',
              [mockupRight.fronts.map(f => r(f.z1 - f.z0)), mockupRight.drawerBoxes.length, na_role(mockupRight, 'fixedShelf').length],
              [[237, 237, 237], 3, 1]);
    na_expect('MockupCabinets right: mirror back only in Open Sec2, 3 glass shelves in Sec2, zero warnings',
              [na_role(mockupRight, 'mirrorBack').map(p => p.name), na_role(mockupRight, 'shelf').length,
               na_role(mockupRight, 'shelf').every(s => s.material === 'glass' && s.z0 > na_part(mockupRight, 'FixedShelf__01').z1),
               mockupRight.warnings],
              [['MirrorBack__Sec2'], 3, true, []]);

    // 5. MockupCabinets Left Unit (Sections: 2 rows of 3 Shaker doors of different heights)
    const mockupLeft = R.na_resolve(na_cfg('wardrobe', {
        Width_mm: 1310, TowerHeight_mm: 2000, TowerDepth_mm: 600, PlinthHeight_mm: 100,
        TowerFrontLayout: 'Sections', DoorCount: '3', DoorStyle: 'Shaker',
        Section1Front: 'SolidDoors', Section1Height_mm: 705, Section1Interior: 'Shelves', Section1Count: 1,
        Section2Front: 'SolidDoors', Section2Height_mm: 0, Section2Interior: 'Hanging',
        Section3Front: 'None', Section4Front: 'None'
    }));
    na_expect('MockupCabinets left: 6 Shaker doors (3 lower 702mm, 3 upper 1292mm), 1 fixed shelf, 1 rail',
              [mockupLeft.fronts.length, r(mockupLeft.fronts[0].z1 - mockupLeft.fronts[0].z0),
               r(mockupLeft.fronts[3].z1 - mockupLeft.fronts[3].z0), na_role(mockupLeft, 'fixedShelf').length, mockupLeft.rails.length],
              [6, 702, 1292, 1, 1]);

    // 6. EB03 Glazed Wardrobe (2 drawers + 3-pane glazed Shaker doors + double hanging)
    const eb03 = R.na_resolve(na_cfg('wardrobe', {
        Width_mm: 1000, TowerHeight_mm: 2100, TowerDepth_mm: 600, PlinthHeight_mm: 100,
        TowerFrontLayout: 'Sections', DoorStyle: 'Shaker', DrawerLayout: 'Equal',
        ShakerMidRail: 'Two', ShakerMidRailWidth_mm: 25, HatShelfDrop_mm: 0,
        Section1Front: 'Drawers', Section1Height_mm: 500, Section1Count: 2,
        Section2Front: 'GlassDoors', Section2Height_mm: 0, Section2Interior: 'DoubleHanging',
        Section3Front: 'None', Section4Front: 'None'
    }));
    const ebDoors = eb03.fronts.filter(f => f.kind === 'door');
    na_expect('EB03 glazed robe: 2 drawers + 2 glazed 2-bar Shaker doors + 2 hanging rails (Upper & Lower)',
              [eb03.fronts.filter(f => f.kind === 'drawer').length, ebDoors.map(f => [f.infill, f.shaker.mids.length]),
               eb03.rails.map(rl => rl.name), eb03.rails[0].z > eb03.rails[1].z, eb03.warnings],
              [2, [['Glass', 2], ['Glass', 2]], ['HangingRail__Sec2__Upper', 'HangingRail__Sec2__Lower'], true, []]);

    // 6b. V2.7.17: Tall upper section door starting below carcass midpoint gets ergonomic tall handle (1050mm),
    // while genuine overhead top cupboard (starting above midpoint) keeps bottom-aligned handle, and HatShelf snaps to 5mm grid.
    const ebHandles = eb03.handles.filter(h => h.front.indexOf('Door__Sec2') === 0);
    na_expect('V2.7.17 EB03 tall Sec2 doors (z0=600 < zMid=1150): Auto handles at 1050mm, not knee height',
              ebHandles.map(h => [h.z, h.anchor]), [[1050, 'centre'], [1050, 'centre']]);

    const hat18 = R.na_resolve(na_cfg('wardrobe', {
        Width_mm: 1210, TowerHeight_mm: 2150, TowerDepth_mm: 580, PlinthHeight_mm: 100, BoardThickness_mm: 18,
        TowerFrontLayout: 'Sections', DoorStyle: 'Shaker', DrawerLayout: 'Equal',
        ShakerMidRail: 'Two', ShakerMidRailWidth_mm: 25, HatShelfDrop_mm: 250,
        Section1Front: 'Drawers', Section1Height_mm: 350, Section1Count: 2,
        Section2Front: 'GlassDoors', Section2Height_mm: 0, Section2Interior: 'Hanging',
        Section3Front: 'None', Section4Front: 'None'
    }));
    const hs18 = na_part(hat18, 'HatShelf__Sec2');
    na_expect('V2.7.17 HatShelf on 18mm board snaps top to 5mm grid (1980mm)', [hs18 && hs18.z1, hs18 && onFive(hs18.z1)], [1980, true]);

    // 7. Reference Render Panel C (3-section tower: shoe shelves + open hanging + upper cupboard doors)
    const panelC = R.na_resolve(na_cfg('wardrobe', {
        Width_mm: 1000, TowerHeight_mm: 2200, TowerDepth_mm: 580, PlinthHeight_mm: 100,
        TowerFrontLayout: 'Sections', HatShelfDrop_mm: 0,
        Section1Front: 'Open', Section1Height_mm: 400, Section1Interior: 'Shelves', Section1Count: 2,
        Section2Front: 'Open', Section2Height_mm: 0, Section2Interior: 'Hanging',
        Section3Front: 'SolidDoors', Section3Height_mm: 450, Section3Interior: 'Shelves', Section3Count: 1,
        Section4Front: 'None'
    }));
    na_expect('Panel C 3-section tower: 2 fixed shelves, 3 adjustable shelves, 1 hanging rail, 2 upper doors',
              [na_role(panelC, 'fixedShelf').length, na_role(panelC, 'shelf').length, panelC.rails.length, panelC.fronts.length, panelC.warnings],
              [2, 3, 1, 2, []]);
    na_expect('V2.7.17 Panel C overhead Sec3 doors (z0=1850 >= zMid=1200): Auto handles stay bottom-aligned',
              panelC.handles.map(h => h.anchor), ['bottom', 'bottom']);

    // 8. Zero collisions across all V2.7.15 dressing room configurations
    const v15Cases = [glazed, threeBars, triple, loftGlass, closedFull, mockupRight, mockupLeft, eb03, panelC];
    const v15Problems = [];
    v15Cases.forEach((L, idx) => {
        for (let i = 0; i < L.parts.length; i++) {
            for (let j = i + 1; j < L.parts.length; j++) {
                if (na_overlap(L.parts[i], L.parts[j])) v15Problems.push('case ' + idx + ': ' + L.parts[i].name + ' overlaps ' + L.parts[j].name);
            }
        }
        L.drawerBoxes.forEach(box => box.parts.forEach(part => L.parts.forEach(board => {
            if (na_overlap(part, board)) v15Problems.push('case ' + idx + ': ' + part.name + ' hits ' + board.name);
        })));
    });
    na_expect('V2.7.15 dressing room configs: zero board, mirror back, glass shelf or drawer box overlaps', v15Problems, []);
}

na_suite('Widths');
{
    const w400  = R.na_resolve(na_cfg('base', { Width_mm: 400 }));
    const w1000 = R.na_resolve(na_cfg('base', { Width_mm: 1000 }));
    na_expect('400: one door', w400.fronts.length, 1);
    na_expect('1000: a pair, hinged outward', w1000.fronts.map(f => f.hinge), ['Left', 'Right']);
    na_expect('1000: middle legs (six)', w1000.legs.length, 6);
    na_expect('1000: handles on the meeting edges', w1000.handles.map(h => Math.round(h.x)), [Math.round(w1000.fronts[0].x1 - 40), Math.round(w1000.fronts[1].x0 + 40)]);
    const pair600 = R.na_resolve(na_cfg('base', { DoorCount: '2' }));
    na_expect('600 asked for a pair gets one', pair600.fronts.length, 2);
}

na_suite('Board thickness (the accuracy setting)');
{
    const b20 = R.na_resolve(na_cfg('base'));
    const b18 = R.na_resolve(na_cfg('base', { BoardThickness_mm: 18 }));
    const inside = L => na_part(L, 'SidePanel__Right').x0 - na_part(L, 'SidePanel__Left').x1;
    na_expect('20mm leaves 560 inside', inside(b20), 560);
    na_expect('18mm leaves 564 inside', inside(b18), 564);
    na_expect('The outside never changes', [b18.values.width, b18.bounds.x1], [600, 600]);
}

na_suite('Scribe (every back panel set in 20)');
{
    ['base', 'drawers', 'wall', 'tall', 'wardrobe'].forEach(product => {
        const L      = R.na_resolve(na_cfg(product));
        const back   = na_part(L, 'BackPanel');
        const behind = L.parts.filter(p => p.role !== 'side' && p.role !== 'back' && p.y1 > back.y0 + 1e-6).map(p => p.name);
        na_expect(product + ': 9mm back, 20 in from the sides\' back edges', [back.y0, back.y1], [-29, -20]);
        na_expect(product + ': sides run to the wall line', na_role(L, 'side').map(p => p.y1), [0, 0]);
        na_expect(product + ': only the sides reach behind the back panel', behind, []);
        na_expect(product + ': bounds still reach the wall line', L.bounds.y1, 0);
    });
    const base = R.na_resolve(na_cfg('base'));
    const rear = base.legs.filter(leg => leg.y > -200);
    na_expect('Base panel 531 deep (560 less the scribe and back)', na_part(base, 'BasePanel').y1 - na_part(base, 'BasePanel').y0, 531);
    na_expect('Rear legs 65 in, their 60 plate under the base panel', [rear.map(leg => leg.y), rear.every(leg => leg.y + 30 <= base.yBackPanelFront)], [[-65, -65], true]);
    const flush = R.na_resolve(na_cfg('base', { BackPanelInset_mm: 0 }));
    na_expect('Scribe 0: back flush with the sides, base to the back', [na_part(flush, 'BackPanel').y1, na_part(flush, 'BasePanel').y1], [0, -9]);
}

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Invariants Across Every Product, Style and Width
// -----------------------------------------------------------------------------

// HELPER FUNCTION | Do Two Boxes Share Any Volume
// ------------------------------------------------------------
function na_overlap(a, b) {
    const eps = 1e-6;
    return a.x0 < b.x1 - eps && b.x0 < a.x1 - eps && a.y0 < b.y1 - eps && b.y0 < a.y1 - eps && a.z0 < b.z1 - eps && b.z0 < a.z1 - eps;
}
// ---------------------------------------------------------------

na_suite('Invariants');
{
    const problems = [];
    let cases = 0;
    ['base', 'drawers', 'belfast', 'wall', 'tall', 'wardrobe', 'housing'].forEach(product => {
        ['Flat', 'Shaker', 'Recessed', 'Handleless'].forEach(style => {
            [150, 300, 450, 600, 800, 1000, 1200].forEach(width => {
                const extra = (product === 'housing') ? { TowerFrontLayout: 'Housing' } : ((product === 'belfast') ? { BaseFrontLayout: 'BelfastSink' } : {});
                const baseProduct = (product === 'housing') ? 'tall' : ((product === 'belfast') ? 'base' : product);
                const L = R.na_resolve(na_cfg(baseProduct, Object.assign({ DoorStyle: style, Width_mm: width }, extra)));
                const tag = product + '/' + style + '/' + width;
                cases += 1;
                for (let i = 0; i < L.parts.length; i++) {
                    for (let j = i + 1; j < L.parts.length; j++) {
                        if (na_overlap(L.parts[i], L.parts[j])) problems.push(tag + ': ' + L.parts[i].name + ' overlaps ' + L.parts[j].name);
                    }
                }
                L.fronts.forEach(front => {
                    if (front.x0 < 0 || front.x1 > width) problems.push(tag + ': ' + front.name + ' outside the width');
                    if (front.y1 !== -L.values.depth) problems.push(tag + ': ' + front.name + ' not on the carcass front');
                });
                L.handles.forEach(handle => {
                    const front = na_front(L, handle.front);
                    if (!front || handle.y !== front.y0) problems.push(tag + ': handle off its front');
                    else if (handle.x < front.x0 || handle.x > front.x1 || handle.z < front.z0 || handle.z > front.z1) problems.push(tag + ': handle anchor outside ' + front.name);
                });
                if (style === 'Recessed' && L.handles.length) problems.push(tag + ': handles on recessed fronts');
                if (style === 'Handleless' && L.handles.length) problems.push(tag + ': handles on handleless fronts');
                if (style === 'Handleless' && L.fronts.some(front => front.z1 > L.values.zBase + L.values.height - L.values.handleGap + 1e-6 && L.values.type !== 'Wall'))
                    problems.push(tag + ': a handleless front inside its grip gap');
                L.drawerBoxes.forEach(box => box.parts.forEach(part => L.parts.forEach(board => {
                    if (na_overlap(part, board)) problems.push(tag + ': ' + part.name + ' hits ' + board.name);
                })));
            });
        });
    });
    console.log('  ' + cases + ' configurations');
    na_expect('No overlapping boards, fronts on the carcass, handles on their fronts', problems.slice(0, 8), []);
}

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Dialog Defaults Against the Ruby Defaults
// -----------------------------------------------------------------------------

na_suite('Defaults parity (UiSystem Config vs Defaults.rb)');
{
    const ruby      = na_read(NA_SYSTEM + '/Na__AssemblyStudio__Cabinetry__Defaults__.rb');
    const constants = {};
    ruby.replace(/^\s*(NA_[A-Z_]+)\s*=\s*"([^"]*)"/gm, (_, name, value) => { constants[name] = value; return ''; });
    const block = ruby.slice(ruby.indexOf('NA_DEFAULT_CABINET_CONFIGURATION = {'), ruby.indexOf('}.freeze', ruby.indexOf('NA_DEFAULT_CABINET_CONFIGURATION = {')));
    const rubyDefaults = {};
    block.replace(/"(Na__CabinetConfig__\w+)"\s*=>\s*([^,#\n]+)/g, (_, key, raw) => {
        const text = raw.trim();
        rubyDefaults[key] = /^".*"$/.test(text) ? text.slice(1, -1)
                          : (text === 'true' || text === 'false') ? text === 'true'
                          : /^-?\d+(\.\d+)?$/.test(text) ? Number(text)
                          : constants[text];
        return '';
    });
    const js = na_cfg('base');
    const mismatched = Object.keys(js).filter(key => JSON.stringify(js[key]) !== JSON.stringify(rubyDefaults[key]));
    const rubyOnly   = Object.keys(rubyDefaults).filter(key => !(key in js));
    na_expect('Every dialog default equals the Ruby default', mismatched.map(key => key + ' js=' + js[key] + ' rb=' + rubyDefaults[key]), []);
    na_expect('Ruby-only keys are the hidden ones', rubyOnly, [K + 'PlinthByRun', K + 'LegMaterialId']);
}

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Asset Library
// -----------------------------------------------------------------------------

// HELPER FUNCTION | Closed, Outward, Planar Check of One Asset Mesh
// ------------------------------------------------------------
function na_mesh_report(mesh) {
    const pos = {};
    (mesh.Na__Geometry__Vertices || []).forEach(v => { pos[v.VertexId] = [Number(v.PosX_mm), Number(v.PosY_mm), Number(v.PosZ_mm)]; });
    const directed = {};
    let volume = 0;
    let nonPlanar = 0;
    (mesh.Na__Geometry__Faces || []).forEach(face => {
        const ids = face.OuterLoop_VertexIds || [];
        ids.forEach((a, i) => { const key = a + '>' + ids[(i + 1) % ids.length]; directed[key] = (directed[key] || 0) + 1; });
        const p = ids.map(id => pos[id]);
        let n = [0, 0, 0];
        p.forEach((a, i) => { const b = p[(i + 1) % p.length]; n = [n[0] + (a[1] - b[1]) * (a[2] + b[2]), n[1] + (a[2] - b[2]) * (a[0] + b[0]), n[2] + (a[0] - b[0]) * (a[1] + b[1])]; });
        const len = Math.hypot(n[0], n[1], n[2]) || 1;
        const d = (n[0] * p[0][0] + n[1] * p[0][1] + n[2] * p[0][2]) / len;
        if (p.some(q => Math.abs((n[0] * q[0] + n[1] * q[1] + n[2] * q[2]) / len - d) > 0.01)) nonPlanar += 1;
        for (let i = 1; i < p.length - 1; i++) {
            const a = p[0], b = p[i], c = p[i + 1];
            volume += (a[0] * (b[1] * c[2] - b[2] * c[1]) - a[1] * (b[0] * c[2] - b[2] * c[0]) + a[2] * (b[0] * c[1] - b[1] * c[0])) / 6;
        }
    });
    const open = Object.keys(directed).filter(key => { const [a, b] = key.split('>'); return directed[key] !== 1 || directed[b + '>' + a] !== 1; }).length;
    return { open, nonPlanar, volume };
}
// ---------------------------------------------------------------

na_suite('Asset library (legs and handles)');
{
    const index   = JSON.parse(fs.readFileSync(path.join(NA_ASSETS, 'Na__AssemblyStudio__AssetIndex__.json'), 'utf8'));
    const buckets = (index.Na__AssemblyStudio__AssetIndex || {}).buckets || {};
    ['Cabinetry__Legs__', 'Cabinetry__Handles__'].forEach(folder => {
        const files = fs.readdirSync(path.join(NA_ASSETS, folder)).filter(name => name.endsWith('.json'));
        na_expect(folder + ' is a bucket in the asset index', !!buckets[folder], true);
        na_expect(folder + ' has assets', files.length > 0, true);
        files.forEach(file => {
            const asset = JSON.parse(fs.readFileSync(path.join(NA_ASSETS, folder, file), 'utf8'));
            const meta  = asset.Na__Asset__Metadata || {};
            const r     = na_mesh_report(asset.Na__Asset__Mesh3D || {});
            na_expect(file + ': closed, planar, faces out', [r.open, r.nonPlanar, r.volume > 0], [0, 0, true]);
            na_expect(file + ': has a plan and an elevation', [!!asset.Na__Asset__Plan2D, !!asset.Na__Asset__Elevation2D], [true, true]);
            const needs = folder === 'Cabinetry__Legs__'
                ? ['Na__CabinetPlacement__NominalHeight_mm', 'Na__CabinetPlacement__StretchZoneMin_mm', 'Na__CabinetPlacement__StretchZoneMax_mm']
                : ['Na__CabinetPlacement__Kind', 'Na__CabinetPlacement__Length_mm', 'Na__CabinetPlacement__Projection_mm'];
            na_expect(file + ': placement data', needs.filter(key => !(key in meta)), []);
        });
    });
}

// endregion -------------------------------------------------------------------


console.log('\n' + na_pass + ' passed, ' + na_fail + ' failed');
process.exit(na_fail === 0 ? 0 : 1);

/* =============================================================================
   END OF FILE
   ============================================================================= */
