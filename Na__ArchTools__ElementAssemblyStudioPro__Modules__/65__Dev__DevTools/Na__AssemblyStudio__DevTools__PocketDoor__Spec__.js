/* =============================================================================
   ELEMENT ASSEMBLY STUDIO PRO - INTERIOR POCKET DOOR SPEC
   =============================================================================

   FILE       : Na__AssemblyStudio__DevTools__PocketDoor__Spec__.js
   AUTHOR     : Noble Architecture
   PURPOSE    : Regression suite for V2.7.19 - Interior Pocket Door option:
                config descriptors & Ruby defaults parity, LayoutMap product
                chip & conditional visibility, 2D Plan SVG preview (concealed
                wall pocket cavity, split pocket jambs, centred leaf, recessed
                flush pulls, open-state outline & directional slide arrow),
                2D Elevation SVG preview, Parameter Catalogue parity, and
                TrueVision MVE sliding naming contract.
   CREATED    : 01-Dec-2026

   HOW TO RUN (from anywhere, needs only Node - no install, no dependencies):

       node "65__Dev__DevTools/Na__AssemblyStudio__DevTools__PocketDoor__Spec__.js"

   Exits 0 when everything passes, 1 otherwise.

   ============================================================================= */

'use strict';

const fs   = require('fs');
const path = require('path');


// -----------------------------------------------------------------------------
// REGION | Harness
// -----------------------------------------------------------------------------

const NA_ROOT    = path.resolve(__dirname, '..');
const NA_MODULES = path.join(NA_ROOT, '02__Src__AppModules');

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

// HELPER FUNCTION | Assert Two Numbers Agree Within a Tolerance
// ------------------------------------------------------------
function na_close(label, actual, expected, tolerance) {
    na_expect(label + ' (' + actual + ')', Math.abs(Number(actual) - Number(expected)) <= (tolerance || 0.01), true);
}
// ---------------------------------------------------------------

// HELPER FUNCTION | Print a Suite Heading
// ------------------------------------------------------------
function na_suite(title) {
    console.log('\n' + title);
}
// ---------------------------------------------------------------

// HELPER FUNCTION | Read One Shipped Source File
// ------------------------------------------------------------
function na_read(relativePath) {
    return fs.readFileSync(path.join(NA_MODULES, relativePath), 'utf8');
}
// ---------------------------------------------------------------

// HELPER FUNCTION | Recording SVG Node
// ------------------------------------------------------------
function na_make_node(tag) {
    const node = {
        tag: tag, attrs: {}, children: [], textContent: '',
        setAttribute: (name, value) => { node.attrs[name] = value; },
        appendChild : (child) => { node.children.push(child); return child; },
        removeChild : (child) => {
            const index = node.children.indexOf(child);
            if (index >= 0) node.children.splice(index, 1);
            return child;
        }
    };
    Object.defineProperty(node, 'firstChild', { get: () => (node.children.length ? node.children[0] : null) });
    return node;
}
// ---------------------------------------------------------------

// HELPER FUNCTION | Flatten a Rendered SVG Node Tree
// ------------------------------------------------------------
function na_flatten(node, collected) {
    collected = collected || [];
    node.children.forEach((child) => {
        collected.push(child);
        na_flatten(child, collected);
    });
    return collected;
}
// ---------------------------------------------------------------

// HELPER FUNCTION | Filter Nodes by data-na-role Attribute
// ------------------------------------------------------------
function na_by_role(nodes, role) {
    return nodes.filter((n) => n.attrs && n.attrs['data-na-role'] === role);
}
// ---------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Stubs and Shipped Modules
// -----------------------------------------------------------------------------

const NA_LAYOUTS = {};
let na_last_control_applied = null;

global.window   = global;
global.document = {
    createElementNS  : (ns, tag) => na_make_node(tag),
    createElement    : () => ({ appendChild: () => {} }),
    getElementById   : () => null,
    querySelector    : () => null,
    querySelectorAll : () => [],
    addEventListener : () => {},
    readyState       : 'loading'
};

window.Na__Ui__SectionLayout = {
    na_register : (tabName, spec) => { NA_LAYOUTS[tabName] = spec; }
};
window.Na_DoorUI = {
    na_apply_control_value : (id, value) => { na_last_control_applied = { id, value }; }
};

require(path.join(NA_MODULES, '05__Viewport__2dPreviewEngine', 'Na__AssemblyStudio__Viewport__SvgHelpers__.js'));
require(path.join(NA_MODULES, '40__System__InteriorDoorSystem', 'Na__AssemblyStudio__InteriorDoorSystem__UiSystem__Config__.js'));
require(path.join(NA_MODULES, '40__System__InteriorDoorSystem', 'Na__AssemblyStudio__InteriorDoorSystem__UiSystem__LayoutMap__.js'));
require(path.join(NA_MODULES, '40__System__InteriorDoorSystem', 'Na__AssemblyStudio__InteriorDoorSystem__Viewport__PlanGenerator__.js'));
require(path.join(NA_MODULES, '40__System__InteriorDoorSystem', 'Na__AssemblyStudio__InteriorDoorSystem__Viewport__ElevationGenerator__.js'));

// HELPER FUNCTION | Build a Baseline Interior Door Config
// ------------------------------------------------------------
function na_door_config(overrides) {
    return Object.assign({
        Na__DoorConfig__DoorType                : 'Pocket',
        Na__DoorConfig__OpeningWidth_mm         : 850,
        Na__DoorConfig__OpeningHeight_mm        : 2100,
        Na__DoorConfig__WallDepth_mm            : 105,
        Na__DoorConfig__LiningThickness_mm      : 35,
        Na__DoorConfig__PanelThickness_mm       : 40,
        Na__DoorConfig__SwingSide               : 'Right',
        Na__DoorConfig__SwingDirection          : 'Outward',
        Na__DoorConfig__PocketSlideDirection    : 'Left',
        Na__DoorConfig__PocketOpenProjection_mm : 60,
        Na__DoorConfig__PocketPullStyle         : 'FlushRecessed',
        Na__DoorConfig__HandleHeight_mm         : 900,
        Na__DoorConfig__ShowSwingArc            : true,
        Na__DoorConfig__ArchitraveEnabled       : true,
        Na__DoorConfig__ArchitraveOffset_mm     : 5
    }, overrides || {});
}
// ---------------------------------------------------------------

// HELPER FUNCTION | Render Plan View and Return Flattened Nodes
// ------------------------------------------------------------
function na_render_plan(config) {
    const svg = na_make_node('svg');
    window.Na_DoorPlanGenerator.na_render(svg, config);
    return na_flatten(svg);
}
// ---------------------------------------------------------------

// HELPER FUNCTION | Render Elevation View and Return Flattened Nodes
// ------------------------------------------------------------
function na_render_elevation(config) {
    const svg = na_make_node('svg');
    window.Na_DoorElevationGenerator.na_render(svg, config);
    return na_flatten(svg);
}
// ---------------------------------------------------------------

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Suite 1 - Config Descriptors & Ruby Defaults Parity
// -----------------------------------------------------------------------------

na_suite('Config descriptors and Ruby defaults parity');

const allDoorDescriptors = [].concat(
    window.NA_DOOR_OPENING_CONFIG    || [],
    window.NA_DOOR_PANEL_TAB_CONFIG  || [],
    window.NA_DOOR_ARCHITRAVE_CONFIG || [],
    window.NA_DOOR_HANDLE_CONFIG     || [],
    window.NA_DOOR_OPTIONS_CONFIG    || []
);

function na_find_desc(id) {
    return allDoorDescriptors.find((d) => d && d.id === id) || null;
}

const doorTypeDesc  = na_find_desc('Na__DoorConfig__DoorType');
const slideDirDesc  = na_find_desc('Na__DoorConfig__PocketSlideDirection');
const openProjDesc  = na_find_desc('Na__DoorConfig__PocketOpenProjection_mm');
const pullStyleDesc = na_find_desc('Na__DoorConfig__PocketPullStyle');

na_expect('DoorType descriptor exists', !!doorTypeDesc, true);
na_expect('DoorType default remains Single for backwards compatibility', doorTypeDesc && doorTypeDesc.default, 'Single');
na_expect('DoorType options include Single, Double, Pocket',
    (doorTypeDesc && doorTypeDesc.options || []).map((o) => o.value),
    ['Single', 'Double', 'Pocket']);

na_expect('PocketSlideDirection descriptor exists', !!slideDirDesc, true);
na_expect('PocketSlideDirection default is Left', slideDirDesc && slideDirDesc.default, 'Left');
na_expect('PocketSlideDirection options are Left and Right',
    (slideDirDesc && slideDirDesc.options || []).map((o) => o.value),
    ['Left', 'Right']);

na_expect('PocketOpenProjection_mm descriptor exists', !!openProjDesc, true);
na_expect('PocketOpenProjection_mm default is 60', openProjDesc && openProjDesc.default, 60);
na_expect('PocketOpenProjection_mm bounds are 0..150', [openProjDesc && openProjDesc.min, openProjDesc && openProjDesc.max], [0, 150]);

na_expect('PocketPullStyle descriptor exists', !!pullStyleDesc, true);
na_expect('PocketPullStyle default is FlushRecessed', pullStyleDesc && pullStyleDesc.default, 'FlushRecessed');
na_expect('PocketPullStyle options are FlushRecessed, AssetHandle, None',
    (pullStyleDesc && pullStyleDesc.options || []).map((o) => o.value),
    ['FlushRecessed', 'AssetHandle', 'None']);

const initRb = na_read('40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__Init__.rb');
na_expect('Ruby Init__.rb defines PocketSlideDirection default Left',  initRb.includes('"Na__DoorConfig__PocketSlideDirection"') && initRb.includes('=> "Left"'), true);
na_expect('Ruby Init__.rb defines PocketOpenProjection_mm default 60', initRb.includes('"Na__DoorConfig__PocketOpenProjection_mm"') && initRb.includes('=> 60'), true);
na_expect('Ruby Init__.rb defines PocketPullStyle default FlushRecessed', initRb.includes('"Na__DoorConfig__PocketPullStyle"') && initRb.includes('=> "FlushRecessed"'), true);

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Suite 2 - LayoutMap Product Chip & Conditional Visibility
// -----------------------------------------------------------------------------

na_suite('LayoutMap product chip and conditional visibility');

const doorLayout = NA_LAYOUTS['doors'];
na_expect('Interior doors layout registered', !!doorLayout, true);
na_expect('Three interior door product chips registered',
    doorLayout.products.map((p) => p.key),
    ['single', 'double', 'pocket']);

na_expect('activeProduct maps Single -> single', doorLayout.activeProduct({ Na__DoorConfig__DoorType: 'Single' }), 'single');
na_expect('activeProduct maps Double -> double', doorLayout.activeProduct({ Na__DoorConfig__DoorType: 'Double' }), 'double');
na_expect('activeProduct maps Pocket -> pocket', doorLayout.activeProduct({ Na__DoorConfig__DoorType: 'Pocket' }), 'pocket');

na_last_control_applied = null;
doorLayout.selectProduct('pocket');
na_expect('selectProduct(pocket) applies Na__DoorConfig__DoorType = Pocket',
    na_last_control_applied,
    { id: 'Na__DoorConfig__DoorType', value: 'Pocket' });

const leafSection     = doorLayout.sections.find((s) => s.key === 'leaf');
const hardwareSection = doorLayout.sections.find((s) => s.key === 'hardware');

function na_find_slot(section, id) {
    return section.items.find((item) => item && item.id === id) || null;
}

na_expect('SwingSide scoped to single & double only',        na_find_slot(leafSection, 'Na__DoorConfig__SwingSide').products, ['single', 'double']);
na_expect('SwingDirection scoped to single & double only',   na_find_slot(leafSection, 'Na__DoorConfig__SwingDirection').products, ['single', 'double']);
na_expect('PocketSlideDirection scoped to pocket only',      na_find_slot(leafSection, 'Na__DoorConfig__PocketSlideDirection').products, ['pocket']);
na_expect('PocketOpenProjection_mm scoped to pocket only',   na_find_slot(leafSection, 'Na__DoorConfig__PocketOpenProjection_mm').products, ['pocket']);
na_expect('PocketPullStyle scoped to pocket only',           na_find_slot(hardwareSection, 'Na__DoorConfig__PocketPullStyle').products, ['pocket']);

const handleAssetSlot  = na_find_slot(hardwareSection, 'Na__DoorConfig__HandleAssetKey');
const handleHeightSlot = na_find_slot(hardwareSection, 'Na__DoorConfig__HandleHeight_mm');
na_expect('HandleAssetKey shown for Single hinged door',          handleAssetSlot.showIf(na_door_config({ Na__DoorConfig__DoorType: 'Single' }), 'single'), true);
na_expect('HandleAssetKey hidden for Pocket + FlushRecessed',     handleAssetSlot.showIf(na_door_config({ Na__DoorConfig__PocketPullStyle: 'FlushRecessed' }), 'pocket'), false);
na_expect('HandleAssetKey shown for Pocket + AssetHandle',        handleAssetSlot.showIf(na_door_config({ Na__DoorConfig__PocketPullStyle: 'AssetHandle' }), 'pocket'), true);
na_expect('HandleAssetKey hidden for Pocket + None',              handleAssetSlot.showIf(na_door_config({ Na__DoorConfig__PocketPullStyle: 'None' }), 'pocket'), false);
na_expect('HandleHeight_mm shown for Pocket + FlushRecessed',     handleHeightSlot.showIf(na_door_config({ Na__DoorConfig__PocketPullStyle: 'FlushRecessed' }), 'pocket'), true);
na_expect('HandleHeight_mm hidden for Pocket + None',             handleHeightSlot.showIf(na_door_config({ Na__DoorConfig__PocketPullStyle: 'None' }), 'pocket'), false);

na_expect('Leaf summary shows pocket slide direction and proud projection',
    leafSection.summary(na_door_config({ Na__DoorConfig__PocketSlideDirection: 'Right' }), 'pocket').includes('Slide Right') &&
    leafSection.summary(na_door_config({ Na__DoorConfig__PocketSlideDirection: 'Right' }), 'pocket').includes('60 mm proud'),
    true);
na_expect('Hardware summary shows Flush recessed pull for pocket door',
    hardwareSection.summary(na_door_config({ Na__DoorConfig__PocketPullStyle: 'FlushRecessed' }), 'pocket').includes('Flush recessed pull'),
    true);

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Suite 3 - Plan SVG Preview (Pocket Left, Right & Hinged Guard)
// -----------------------------------------------------------------------------

na_suite('Plan SVG preview: pocket cavity, split jambs, centred panel and slide arrow');

const planLeftCfg   = na_door_config({ Na__DoorConfig__PocketSlideDirection: 'Left', Na__DoorConfig__SwingDirection: 'Outward' });
const planLeftNodes = na_render_plan(planLeftCfg);
const fitLeft       = window.Na_DoorPlanGenerator.na_fit_to_content(planLeftCfg);

na_expect('Pocket Left draws concealed wall pocket cavity',     na_by_role(planLeftNodes, 'pocket-cavity').length, 1);
na_expect('Pocket Left draws 1 full strike jamb',               na_by_role(planLeftNodes, 'pocket-strike-jamb').length, 1);
na_expect('Pocket Left draws top + bottom split pocket jambs',  na_by_role(planLeftNodes, 'pocket-split-jamb-top').length + na_by_role(planLeftNodes, 'pocket-split-jamb-bottom').length, 2);
na_expect('Pocket Left draws twin flush pulls + 1 edge pull',   [na_by_role(planLeftNodes, 'pocket-flush-pull').length, na_by_role(planLeftNodes, 'pocket-edge-pull').length], [2, 1]);
na_expect('Pocket Left draws dashed open panel outline',        na_by_role(planLeftNodes, 'pocket-open-panel').length, 1);
na_expect('Pocket Left draws directional slide arrow',          na_by_role(planLeftNodes, 'pocket-slide-arrow').length, 1);

const leftCavity = na_by_role(planLeftNodes, 'pocket-cavity')[0];
const leftStrike = na_by_role(planLeftNodes, 'pocket-strike-jamb')[0];
const leftSplit  = na_by_role(planLeftNodes, 'pocket-split-jamb-top')[0];
const leftOpen   = na_by_role(planLeftNodes, 'pocket-open-panel')[0];
const leftArrow  = na_by_role(planLeftNodes, 'pocket-slide-arrow')[0];

na_expect('Pocket Left: cavity sits LEFT of split jamb',        Number(leftCavity.attrs.x) < Number(leftSplit.attrs.x), true);
na_expect('Pocket Left: strike jamb sits RIGHT of split jamb',  Number(leftStrike.attrs.x) > Number(leftSplit.attrs.x), true);
na_expect('Pocket Left: arrow points LEFT (x2 < x1)',           Number(leftArrow.attrs.x2) < Number(leftArrow.attrs.x1), true);
na_close('Pocket Left: open panel centred in wall depth (ignores Outward)',
    Number(leftOpen.attrs.y),
    200 + (105 - 40) / 2,
    0.01);
na_expect('Pocket Left: fit viewBox widens to frame wall pocket', fitLeft.width > (850 + 600), true);

const planRightCfg   = na_door_config({ Na__DoorConfig__PocketSlideDirection: 'Right' });
const planRightNodes = na_render_plan(planRightCfg);
const rightCavity    = na_by_role(planRightNodes, 'pocket-cavity')[0];
const rightStrike    = na_by_role(planRightNodes, 'pocket-strike-jamb')[0];
const rightSplit     = na_by_role(planRightNodes, 'pocket-split-jamb-top')[0];
const rightArrow     = na_by_role(planRightNodes, 'pocket-slide-arrow')[0];

na_expect('Pocket Right: cavity sits RIGHT of strike jamb',     Number(rightCavity.attrs.x) > Number(rightStrike.attrs.x), true);
na_expect('Pocket Right: split jamb sits RIGHT of strike jamb', Number(rightSplit.attrs.x) > Number(rightStrike.attrs.x), true);
na_expect('Pocket Right: arrow points RIGHT (x2 > x1)',         Number(rightArrow.attrs.x2) > Number(rightArrow.attrs.x1), true);

const planHiddenNodes = na_render_plan(na_door_config({ Na__DoorConfig__ShowSwingArc: false, Na__DoorConfig__PocketPullStyle: 'None' }));
na_expect('Pocket ShowSwingArc=false hides open panel & arrow', na_by_role(planHiddenNodes, 'pocket-open-panel').length + na_by_role(planHiddenNodes, 'pocket-slide-arrow').length, 0);
na_expect('Pocket PullStyle=None omits flush & edge pulls',     na_by_role(planHiddenNodes, 'pocket-flush-pull').length + na_by_role(planHiddenNodes, 'pocket-edge-pull').length, 0);

const hingedPlanNodes = na_render_plan(na_door_config({ Na__DoorConfig__DoorType: 'Single' }));
na_expect('Single hinged door emits zero pocket plan roles',
    na_by_role(hingedPlanNodes, 'pocket-cavity').length + na_by_role(hingedPlanNodes, 'pocket-slide-arrow').length,
    0);

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Suite 4 - Elevation SVG Preview
// -----------------------------------------------------------------------------

na_suite('Elevation SVG preview: flush pull handing and directional slide arrow');

const elevLeftNodes  = na_render_elevation(na_door_config({ Na__DoorConfig__PocketSlideDirection: 'Left' }));
const elevRightNodes = na_render_elevation(na_door_config({ Na__DoorConfig__PocketSlideDirection: 'Right' }));
const elevNoneNodes  = na_render_elevation(na_door_config({ Na__DoorConfig__PocketPullStyle: 'None' }));
const elevSingle     = na_render_elevation(na_door_config({ Na__DoorConfig__DoorType: 'Single' }));

const elevLeftPull   = na_by_role(elevLeftNodes, 'pocket-flush-pull')[0];
const elevRightPull  = na_by_role(elevRightNodes, 'pocket-flush-pull')[0];
const elevLeftArrow  = na_by_role(elevLeftNodes, 'pocket-slide-arrow')[0];
const elevRightArrow = na_by_role(elevRightNodes, 'pocket-slide-arrow')[0];

na_expect('Elevation Pocket Left renders outer pull + inner recess',
    [na_by_role(elevLeftNodes, 'pocket-flush-pull').length, na_by_role(elevLeftNodes, 'pocket-flush-pull-recess').length],
    [1, 1]);
na_expect('Elevation Pocket Left: pull sits on RIGHT (leading) edge',
    Number(elevLeftPull.attrs.x) > Number(elevRightPull.attrs.x),
    true);
na_expect('Elevation Pocket Left: arrow points LEFT (x2 < x1)',   Number(elevLeftArrow.attrs.x2) < Number(elevLeftArrow.attrs.x1), true);
na_expect('Elevation Pocket Right: arrow points RIGHT (x2 > x1)', Number(elevRightArrow.attrs.x2) > Number(elevRightArrow.attrs.x1), true);
na_expect('Elevation Pocket PullStyle=None hides flush pull',     na_by_role(elevNoneNodes, 'pocket-flush-pull').length, 0);
na_expect('Elevation Pocket PullStyle=None retains slide arrow',  na_by_role(elevNoneNodes, 'pocket-slide-arrow').length, 1);
na_expect('Elevation Single hinged door emits zero pocket roles',
    na_by_role(elevSingle, 'pocket-flush-pull').length + na_by_role(elevSingle, 'pocket-slide-arrow').length,
    0);

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Suite 5 - Parameter Catalogue & Ruby Contract Parity
// -----------------------------------------------------------------------------

na_suite('Parameter catalogue and Ruby TrueVision MVE contract');

const catalogue = JSON.parse(na_read('02__AppData/Na__AssemblyStudio__ParameterCatalogue__.json'));
const byId      = catalogue.systems.interior_door.controls;

na_expect('Catalogue DoorType includes Pocket option',
    (byId['Na__DoorConfig__DoorType'].options || []).map((o) => o.value),
    ['Single', 'Double', 'Pocket']);
na_expect('Catalogue registers PocketSlideDirection for pocket product',
    byId['Na__DoorConfig__PocketSlideDirection'].products,
    ['pocket']);
na_expect('Catalogue registers PocketOpenProjection_mm for pocket product',
    byId['Na__DoorConfig__PocketOpenProjection_mm'].products,
    ['pocket']);
na_expect('Catalogue registers PocketPullStyle for pocket product',
    byId['Na__DoorConfig__PocketPullStyle'].products,
    ['pocket']);

const contractRb = na_read('04__GeometryHelpers/Na__AssemblyStudio__DoorNamingContract__.rb');
const composerRb = na_read('40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__.rb');
const helperRb   = na_read('40__System__InteriorDoorSystem/Na__AssemblyStudio__InteriorDoorSystem__MovementHelper__.rb');

na_expect('DoorNamingContract defines NA_MVE_SUFFIX_POCKET',        contractRb.includes('NA_MVE_SUFFIX_POCKET'), true);
na_expect('DoorNamingContract defines NA_PANEL_TAG_POCKET',         contractRb.includes('NA_PANEL_TAG_POCKET'), true);
na_expect('DoorAssemblyComposer formats pocket MOD via MVE_ONLY',   composerRb.includes('na_format_mod_mve_only'), true);
na_expect('MovementHelper emits MVE movement point track marker',   helperRb.includes('na_build_movement_marker'), true);

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Summary
// -----------------------------------------------------------------------------

console.log('\n' + na_pass + ' passed, ' + na_fail + ' failed');
process.exit(na_fail === 0 ? 0 : 1);

// endregion -------------------------------------------------------------------
