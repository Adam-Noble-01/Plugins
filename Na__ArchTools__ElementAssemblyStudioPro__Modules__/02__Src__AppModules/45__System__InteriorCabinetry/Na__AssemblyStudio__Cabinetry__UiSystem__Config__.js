// =============================================================================
// ELEMENT ASSEMBLY STUDIO PRO - INTERIOR CABINETRY SYSTEM - UI CONTROL DESCRIPTORS
// =============================================================================
//
// FILE       : Na__AssemblyStudio__Cabinetry__UiSystem__Config__.js
// AUTHOR     : Noble Architecture
// PURPOSE    : Control descriptors for the Interior Cabinetry tab: what every
//              control is, its range and its UK default. Drawn by the shared
//              Na__Ui__Controls engine; placed into sections by the
//              Cabinetry LayoutMap.
// CREATED    : 29-Oct-2026
//
// UK STANDARD SIZES (the defaults below)
// - Base units  : 720 carcass on 150 adjustable legs, 560 deep plus the door.
//                 Worktop on top: 150 + 720 + 40 = 910 finished height.
// - Wall units  : 575 / 720 / 900 high, 300 deep, fitted with the underside
//                 1400 above the floor so their tops line up with tall units.
// - Tall units  : 1820 / 1970 / 2150 high on the same 150 legs, 560 deep.
//                 A 1970 tall unit on 150 legs tops out at 2120, level with a
//                 720 wall unit hung at 1400.
// - Widths      : 150 to 1000 (tall to 1200). Over 600 wide takes a pair of
//                 doors. Doors are the unit width less a 3mm gap (597, 497).
// - Drawers     : drawerline = one 140 drawer over the door; a 3 drawer pack
//                 is 140 / 285 / 285 (graduated).
// - Boards      : 20mm by default (Adam's working scale). Carcass Board
//                 Thickness in Carcass > Advanced sets 18mm for true sizes.
//
// DESCRIPTOR IDS
// - Every id is a runtime config key under Na__CabinetConfiguration, read by
//   the Ruby system (Na__AssemblyStudio__Cabinetry__Defaults__.rb holds the
//   same defaults; the CabinetLayout spec checks the two agree).
// - Height, depth and shelves are kept per unit type (Base / Wall / Tower), so
//   switching type never loses a value and each slider keeps its own range.
//
// NAMING CONVENTION:
// - All custom identifiers use Na_ / na_ prefix.
//
// =============================================================================


// -----------------------------------------------------------------------------
// REGION | Unit Type (driven by the product strip, hidden from the sections)
// -----------------------------------------------------------------------------

window.NA_CABINET_PRODUCT_CONFIG = [
    {
        id          : 'Na__CabinetConfig__UnitType',
        label       : 'Unit Type',
        type        : 'multiway_toggle',
        default     : 'Base',
        options     : [
            { value: 'Base',  label: 'Base'  },
            { value: 'Wall',  label: 'Wall'  },
            { value: 'Tower', label: 'Tower' }
        ]
    }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Size
// -----------------------------------------------------------------------------

window.NA_CABINET_SIZE_CONFIG = [
    {
        id          : 'Na__CabinetConfig__Width_mm',
        label       : 'Width',
        type        : 'slider',
        min         : 150,
        max         : 1200,
        step        : 50,                                                     // <-- Drags through the UK widths; type any size for a filler
        default     : 600,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BaseHeight_mm',
        label       : 'Carcass Height',
        type        : 'slider',
        min         : 300,
        max         : 1000,
        step        : 5,
        default     : 720,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__WallHeight_mm',
        label       : 'Carcass Height',
        type        : 'slider',
        min         : 250,
        max         : 1200,
        step        : 5,
        default     : 720,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__TowerHeight_mm',
        label       : 'Carcass Height',
        type        : 'slider',
        min         : 1200,
        max         : 2700,
        step        : 5,
        default     : 1970,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BaseDepth_mm',
        label       : 'Carcass Depth',
        type        : 'slider',
        min         : 250,
        max         : 700,
        step        : 5,
        default     : 560,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__WallDepth_mm',
        label       : 'Carcass Depth',
        type        : 'slider',
        min         : 150,
        max         : 450,
        step        : 5,
        default     : 300,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__TowerDepth_mm',
        label       : 'Carcass Depth',
        type        : 'slider',
        min         : 150,                                                  // <-- V2.7.4: down to 150 for open display shelving (SK02's 200-deep TV wall); was 250
        max         : 700,
        step        : 5,
        default     : 560,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__WallMountHeight_mm',
        label       : 'Underside Above Floor',
        type        : 'slider',
        min         : 900,
        max         : 2400,
        step        : 5,
        default     : 1400,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BenchBays',
        label       : 'Bays',
        type        : 'slider',
        min         : 1,
        max         : 6,
        step        : 1,
        default     : 3,                                                     // <-- V2.7.12: the open Bench's frame (Boot Room)
        unit        : ''
    },
    {
        id          : 'Na__CabinetConfig__BenchLegSize_mm',
        label       : 'Leg Size (Square)',
        type        : 'slider',
        min         : 30,
        max         : 100,
        step        : 1,
        default     : 45,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BenchTopThickness_mm',
        label       : 'Seat Top Thickness',
        type        : 'slider',
        min         : 18,
        max         : 60,
        step        : 1,
        default     : 30,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BenchTopOverhang_mm',
        label       : 'Seat Top Past the Front Legs',
        type        : 'slider',
        min         : 0,
        max         : 60,
        step        : 1,
        default     : 10,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BenchTopEndOverhang_mm',
        label       : 'Seat Top Past the End Legs',
        type        : 'slider',
        min         : 0,
        max         : 100,
        step        : 1,
        default     : 10,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BenchApronHeight_mm',
        label       : 'Apron Rail Under the Seat',
        type        : 'slider',
        min         : 0,
        max         : 150,
        step        : 5,
        default     : 50,                                                     // <-- 0 = no aprons
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BenchShelfHeight_mm',
        label       : 'Shoe Shelf Top Above Floor',
        type        : 'slider',
        min         : 0,
        max         : 300,
        step        : 5,
        default     : 120,                                                     // <-- 0 = no shoe shelf
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BenchShelfThickness_mm',
        label       : 'Shoe Shelf Thickness',
        type        : 'slider',
        min         : 15,
        max         : 40,
        step        : 1,
        default     : 20,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BenchShelfRailHeight_mm',
        label       : 'Shoe Shelf Rail Height',
        type        : 'slider',
        min         : 0,
        max         : 100,
        step        : 5,
        default     : 40,                                                     // <-- 0 = no rails under the shelf
        unit        : 'mm'
    }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Doors & Drawers
// -----------------------------------------------------------------------------

window.NA_CABINET_FRONTS_CONFIG = [
    {
        id          : 'Na__CabinetConfig__DoorStyle',
        label       : 'Door Style',
        type        : 'multiway_toggle',
        default     : 'Shaker',
        options     : [
            { value: 'Flat',       label: 'Flat'            },
            { value: 'Shaker',     label: 'Shaker'          },
            { value: 'Recessed',   label: 'Recessed Handle' },
            { value: 'Handleless', label: 'Handleless'      }                 // <-- V2.7.8: a finger groove in the door's back, a gap under the worktop (SK02)
        ]
    },
    {
        id          : 'Na__CabinetConfig__DoorPanelInfill',                      // <-- V2.7.15: solid, clear glass (hollow frame), or mirror inside Shaker / front face
        label       : 'Door Panel',
        type        : 'multiway_toggle',
        default     : 'Solid',
        options     : [
            { value: 'Solid',  label: 'Solid'  },
            { value: 'Glass',  label: 'Glass'  },
            { value: 'Mirror', label: 'Mirror' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__BaseFrontLayout',
        label       : 'Fronts',
        type        : 'multiway_toggle',
        default     : 'Doors',
        options     : [
            { value: 'Doors',       label: 'Doors'         },
            { value: 'DrawerDoors', label: 'Drawer + Door' },
            { value: 'Drawers',     label: 'Drawers'       },
            { value: 'BelfastSink', label: 'Belfast Sink'  },                 // <-- V2.7.11: open top recess + solid bearer shelf + lowered twin doors
            { value: 'Open',        label: 'Open'          },
            { value: 'Bench',       label: 'Bench'         }                  // <-- V2.7.12: an open frame bench (the Bench chip sets it)
        ]
    },
    {
        id          : 'Na__CabinetConfig__WallFrontLayout',
        label       : 'Fronts',
        type        : 'multiway_toggle',
        default     : 'Doors',
        options     : [
            { value: 'Doors', label: 'Doors' },
            { value: 'Open',  label: 'Open'  }
        ]
    },
    {
        id          : 'Na__CabinetConfig__TowerFrontLayout',
        label       : 'Fronts',
        type        : 'multiway_toggle',
        default     : 'SplitDoors',
        options     : [
            { value: 'Doors',      label: 'Full Height' },
            { value: 'SplitDoors', label: 'Split Doors' },
            { value: 'Sections',   label: 'Sections'    },                    // <-- V2.7.15: up to 4 stacked vertical sections (doors, drawers, open, glass, mirror)
            { value: 'Housing',    label: 'Appliances'  },                    // <-- V2.7.6: door below, library oven / warming drawer, door above
            { value: 'Open',       label: 'Open'        }
        ]
    },
    {
        id          : 'Na__CabinetConfig__DrawerCount',
        label       : 'Drawers',
        type        : 'slider',
        min         : 1,
        max         : 6,
        step        : 1,
        default     : 3,
        unit        : ''
    },
    {
        id          : 'Na__CabinetConfig__HingeSide',
        label       : 'Door Hinged On',
        type        : 'binary_toggle',
        default     : 'Left',
        options     : [
            { value: 'Left',  label: 'Left'  },
            { value: 'Right', label: 'Right' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__DoorCount',
        label       : 'Doors Across',
        type        : 'multiway_toggle',
        default     : 'Auto',
        options     : [
            { value: 'Auto', label: 'Auto'  },
            { value: '1',    label: 'One'   },
            { value: '2',    label: 'Pair'  },
            { value: '3',    label: 'Three' }                                 // <-- V2.7.15: 3-door dressing room robes
        ]
    },
    {
        id          : 'Na__CabinetConfig__DrawerLayout',
        label       : 'Drawer Heights',
        type        : 'binary_toggle',
        default     : 'Graduated',
        options     : [
            { value: 'Graduated', label: 'Graduated' },
            { value: 'Equal',     label: 'Equal'     }
        ]
    },
    {
        id          : 'Na__CabinetConfig__TopDrawerHeight_mm',
        label       : 'Top Drawer Front Height',
        type        : 'slider',
        min         : 80,
        max         : 300,
        step        : 5,
        default     : 140,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__SplitUpperHeight_mm',
        label       : 'Upper Door Section Height',
        type        : 'slider',
        min         : 300,
        max         : 1500,
        step        : 5,
        default     : 720,                                                    // <-- Upper door matches a 720 wall unit door
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BelfastSinkHeight_mm',              // <-- V2.7.11: open top recess for a Belfast sink
        label       : 'Belfast Sink Height',
        type        : 'slider',
        min         : 150,
        max         : 350,
        step        : 5,
        default     : 250,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BelfastBearerThickness_mm',         // <-- V2.7.11: solid bearer shelf directly under the Belfast sink
        label       : 'Belfast Bearer Shelf Thickness',
        type        : 'slider',
        min         : 20,
        max         : 60,
        step        : 5,
        default     : 40,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HousingApertureBase_mm',                // <-- V2.7.6 Appliances fronts
        label       : 'Appliances Start Above Floor',
        type        : 'slider',
        min         : 0,
        max         : 3000,
        step        : 5,
        default     : 870,                                                    // <-- 150 plinth + a 720 door: the lower door matches a base unit
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HousingBelowFront',                     // <-- V2.7.8: what fills the front under the appliances
        label       : 'Front Below the Appliances',
        type        : 'select',
        default     : 'Door',
        options     : [
            { value: 'Door',   label: 'Door (a cupboard)' },
            { value: 'Filler', label: 'Filler Panel (fixed)' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__HousingLowerAppliance',
        label       : 'Appliance 1 (Bottom)',                                     // <-- V2.7.8: was Lower Appliance; the key is unchanged
        type        : 'select',
        default     : '17_1002',
        options     : [                                                       // <-- Library codes (Na__CoreLib__3dAssets, 17_1000__Kitchen)
            { value: '17_1002', label: 'Warming Drawer (17_1002, 595 x 140)' },
            { value: '17_1001', label: 'Standard Oven (17_1001, 595 x 595)' },
            { value: '17_1003', label: 'Oven With Warming Drawer (17_1003, 740)' },
            { value: 'None',    label: 'None' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__HousingLowerAperture_mm',
        label       : 'Aperture 1 Height',
        type        : 'slider',
        min         : 50,
        max         : 1500,
        step        : 1,
        default     : 145,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HousingUpperAppliance',
        label       : 'Appliance 2',                                              // <-- V2.7.8: was Upper Appliance; the key is unchanged
        type        : 'select',
        default     : '17_1001',
        options     : [
            { value: '17_1001', label: 'Standard Oven (17_1001, 595 x 595)' },
            { value: '17_1002', label: 'Warming Drawer (17_1002, 595 x 140)' },
            { value: '17_1003', label: 'Oven With Warming Drawer (17_1003, 740)' },
            { value: 'None',    label: 'None' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__HousingUpperAperture_mm',
        label       : 'Aperture 2 Height',
        type        : 'slider',
        min         : 50,
        max         : 1500,
        step        : 1,
        default     : 600,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HousingThirdAppliance',                 // <-- V2.7.8: slots 3 and 4 up the stack
        label       : 'Appliance 3',
        type        : 'select',
        default     : 'None',
        options     : [
            { value: 'None',    label: 'None' },
            { value: '17_1001', label: 'Standard Oven (17_1001, 595 x 595)' },
            { value: '17_1002', label: 'Warming Drawer (17_1002, 595 x 140)' },
            { value: '17_1003', label: 'Oven With Warming Drawer (17_1003, 740)' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__HousingThirdAperture_mm',
        label       : 'Aperture 3 Height',
        type        : 'slider',
        min         : 50,
        max         : 1500,
        step        : 1,
        default     : 600,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HousingFourthAppliance',
        label       : 'Appliance 4 (Top)',
        type        : 'select',
        default     : 'None',
        options     : [
            { value: 'None',    label: 'None' },
            { value: '17_1001', label: 'Standard Oven (17_1001, 595 x 595)' },
            { value: '17_1002', label: 'Warming Drawer (17_1002, 595 x 140)' },
            { value: '17_1003', label: 'Oven With Warming Drawer (17_1003, 740)' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__HousingFourthAperture_mm',
        label       : 'Aperture 4 Height',
        type        : 'slider',
        min         : 50,
        max         : 1500,
        step        : 1,
        default     : 600,
        unit        : 'mm'
    },
    // V2.7.15: Multi-Section Vertical Tower Stack (bottom Section 1 to top Section 4)
    {
        id          : 'Na__CabinetConfig__Section1Front',
        label       : 'Section 1 (Bottom)',
        type        : 'select',
        default     : 'Drawers',
        options     : [
            { value: 'Drawers',     label: 'Drawers'      },
            { value: 'Open',        label: 'Open'         },
            { value: 'Doors',       label: 'Doors (Default Panel)' },
            { value: 'SolidDoors',  label: 'Solid Doors'  },
            { value: 'GlassDoors',  label: 'Glass Doors'  },
            { value: 'MirrorDoors', label: 'Mirror Doors' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__Section1Height_mm',
        label       : 'Section 1 Height (0 = Auto)',
        type        : 'slider',
        min         : 0,
        max         : 2400,
        step        : 5,
        default     : 720,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__Section1Interior',
        label       : 'Section 1 Inside',
        type        : 'select',
        default     : 'Shelves',
        options     : [
            { value: 'Shelves',       label: 'Shelves'        },
            { value: 'Hanging',       label: 'Hanging Rail'   },
            { value: 'DoubleHanging', label: 'Double Hanging' },
            { value: 'Empty',         label: 'Empty'          }
        ]
    },
    {
        id          : 'Na__CabinetConfig__Section1Count',
        label       : 'Section 1 Drawers / Shelves',
        type        : 'slider',
        min         : 0,
        max         : 10,
        step        : 1,
        default     : 3,
        unit        : ''
    },
    {
        id          : 'Na__CabinetConfig__Section2Front',
        label       : 'Section 2',
        type        : 'select',
        default     : 'Open',
        options     : [
            { value: 'None',        label: 'None'         },
            { value: 'Open',        label: 'Open'         },
            { value: 'Doors',       label: 'Doors (Default Panel)' },
            { value: 'SolidDoors',  label: 'Solid Doors'  },
            { value: 'GlassDoors',  label: 'Glass Doors'  },
            { value: 'MirrorDoors', label: 'Mirror Doors' },
            { value: 'Drawers',     label: 'Drawers'      }
        ]
    },
    {
        id          : 'Na__CabinetConfig__Section2Height_mm',
        label       : 'Section 2 Height (0 = Auto)',
        type        : 'slider',
        min         : 0,
        max         : 2400,
        step        : 5,
        default     : 0,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__Section2Interior',
        label       : 'Section 2 Inside',
        type        : 'select',
        default     : 'Shelves',
        options     : [
            { value: 'Shelves',       label: 'Shelves'        },
            { value: 'Hanging',       label: 'Hanging Rail'   },
            { value: 'DoubleHanging', label: 'Double Hanging' },
            { value: 'Empty',         label: 'Empty'          }
        ]
    },
    {
        id          : 'Na__CabinetConfig__Section2Count',
        label       : 'Section 2 Drawers / Shelves',
        type        : 'slider',
        min         : 0,
        max         : 10,
        step        : 1,
        default     : 3,
        unit        : ''
    },
    {
        id          : 'Na__CabinetConfig__Section3Front',
        label       : 'Section 3',
        type        : 'select',
        default     : 'None',
        options     : [
            { value: 'None',        label: 'None'         },
            { value: 'Open',        label: 'Open'         },
            { value: 'Doors',       label: 'Doors (Default Panel)' },
            { value: 'SolidDoors',  label: 'Solid Doors'  },
            { value: 'GlassDoors',  label: 'Glass Doors'  },
            { value: 'MirrorDoors', label: 'Mirror Doors' },
            { value: 'Drawers',     label: 'Drawers'      }
        ]
    },
    {
        id          : 'Na__CabinetConfig__Section3Height_mm',
        label       : 'Section 3 Height (0 = Auto)',
        type        : 'slider',
        min         : 0,
        max         : 2400,
        step        : 5,
        default     : 0,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__Section3Interior',
        label       : 'Section 3 Inside',
        type        : 'select',
        default     : 'Shelves',
        options     : [
            { value: 'Shelves',       label: 'Shelves'        },
            { value: 'Hanging',       label: 'Hanging Rail'   },
            { value: 'DoubleHanging', label: 'Double Hanging' },
            { value: 'Empty',         label: 'Empty'          }
        ]
    },
    {
        id          : 'Na__CabinetConfig__Section3Count',
        label       : 'Section 3 Drawers / Shelves',
        type        : 'slider',
        min         : 0,
        max         : 10,
        step        : 1,
        default     : 1,
        unit        : ''
    },
    {
        id          : 'Na__CabinetConfig__Section4Front',
        label       : 'Section 4 (Top)',
        type        : 'select',
        default     : 'None',
        options     : [
            { value: 'None',        label: 'None'         },
            { value: 'Open',        label: 'Open'         },
            { value: 'Doors',       label: 'Doors (Default Panel)' },
            { value: 'SolidDoors',  label: 'Solid Doors'  },
            { value: 'GlassDoors',  label: 'Glass Doors'  },
            { value: 'MirrorDoors', label: 'Mirror Doors' },
            { value: 'Drawers',     label: 'Drawers'      }
        ]
    },
    {
        id          : 'Na__CabinetConfig__Section4Height_mm',
        label       : 'Section 4 Height (0 = Auto)',
        type        : 'slider',
        min         : 0,
        max         : 2400,
        step        : 5,
        default     : 0,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__Section4Interior',
        label       : 'Section 4 Inside',
        type        : 'select',
        default     : 'Shelves',
        options     : [
            { value: 'Shelves',       label: 'Shelves'        },
            { value: 'Hanging',       label: 'Hanging Rail'   },
            { value: 'DoubleHanging', label: 'Double Hanging' },
            { value: 'Empty',         label: 'Empty'          }
        ]
    },
    {
        id          : 'Na__CabinetConfig__Section4Count',
        label       : 'Section 4 Drawers / Shelves',
        type        : 'slider',
        min         : 0,
        max         : 10,
        step        : 1,
        default     : 1,
        unit        : ''
    },
    {
        id          : 'Na__CabinetConfig__ShakerFrameWidth_mm',
        label       : 'Shaker Frame Width',
        type        : 'slider',
        min         : 30,
        max         : 150,
        step        : 1,
        default     : 70,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__ShakerMidRail',                        // <-- V2.7.12 / V2.7.15: 1..3 horizontal rails / glazing bars across each Shaker door
        label       : 'Shaker Mid Rails / Bars',
        type        : 'multiway_toggle',
        default     : 'None',
        options     : [
            { value: 'None',  label: 'None'  },
            { value: 'One',   label: '1 Bar' },
            { value: 'Two',   label: '2 Bars' },
            { value: 'Three', label: '3 Bars' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__ShakerMidRailHeight_mm',
        label       : 'Mid Rail Centre Above Floor',
        type        : 'slider',
        min         : 0,
        max         : 2400,
        step        : 5,
        default     : 0,                                                     // <-- 0 = the middle of each door
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__ShakerMidRailWidth_mm',                // <-- V2.7.15: glazing bar height (0 matches outer rail width, e.g. 25 for EB03)
        label       : 'Mid Rail / Bar Width (0 = Match Frame)',
        type        : 'slider',
        min         : 0,
        max         : 120,
        step        : 1,
        default     : 0,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__GrooveOffset_mm',
        label       : 'Handle Groove From Edge',
        type        : 'slider',
        min         : 0,
        max         : 80,
        step        : 1,
        default     : 22,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__DoorThickness_mm',
        label       : 'Door Thickness',
        type        : 'slider',
        min         : 15,
        max         : 30,
        step        : 1,
        default     : 20,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__DoorGap_mm',
        label       : 'Gap Between Fronts',
        type        : 'slider',
        min         : 0,
        max         : 10,
        step        : 0.5,
        default     : 3,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__ShakerPanelRecess_mm',
        label       : 'Shaker Panel Recess',
        type        : 'slider',
        min         : 2,
        max         : 15,
        step        : 0.5,
        default     : 6,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__GrooveWidth_mm',
        label       : 'Handle Groove Width',
        type        : 'slider',
        min         : 10,
        max         : 40,
        step        : 1,
        default     : 18,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__GrooveDepth_mm',
        label       : 'Handle Groove Depth',
        type        : 'slider',
        min         : 5,
        max         : 25,
        step        : 0.5,
        default     : 12,
        unit        : 'mm'
    },
    // V2.7.8 Handleless (Adam's approved detail, SK02, 23-Nov-2026): a groove
    // routed in the door's back along its grip edge, with a fillet; the grip
    // edge a gap clear of the worktop; a wall unit's doors run below its base
    // over a downstand; a housing's door below an appliance stops a band under it.
    {
        id          : 'Na__CabinetConfig__HandleGap_mm',
        label       : 'Finger Gap Above Each Front',
        type        : 'slider',
        min         : 5,
        max         : 60,
        step        : 1,
        default     : 20,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HandleGrooveHeight_mm',
        label       : 'Finger Groove Height',
        type        : 'slider',
        min         : 0,
        max         : 60,
        step        : 1,
        default     : 20,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HandleGrooveDepth_mm',
        label       : 'Finger Groove Depth',
        type        : 'slider',
        min         : 0,
        max         : 25,
        step        : 0.5,
        default     : 10,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HandleGrooveFillet_mm',
        label       : 'Finger Groove Fillet',
        type        : 'slider',
        min         : 0,
        max         : 15,
        step        : 0.5,
        default     : 5,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HandleWallOverhang_mm',
        label       : 'Wall Doors Below the Carcass',
        type        : 'slider',
        min         : 0,
        max         : 60,
        step        : 1,
        default     : 20,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HandleWallDownstand',
        label       : 'Downstand Behind the Doors',
        type        : 'toggle',
        default     : true
    },
    {
        id          : 'Na__CabinetConfig__HandleWallRailDepth_mm',
        label       : 'Downstand Rail Depth',
        type        : 'slider',
        min         : 10,
        max         : 200,
        step        : 1,
        default     : 32,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HandleBand_mm',
        label       : 'Finger Band Under the Appliance',
        type        : 'slider',
        min         : 5,
        max         : 80,
        step        : 1,
        default     : 25,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HandleBandDownstand',
        label       : 'Downstand Behind the Band',
        type        : 'toggle',
        default     : true
    },
    {
        id          : 'Na__CabinetConfig__HandleBandDownstandHeight_mm',
        label       : 'Band Downstand Height',
        type        : 'slider',
        min         : 10,
        max         : 300,
        step        : 5,
        default     : 50,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__FrontStandoff_mm',                       // <-- V2.7.8: every style; 0 = the fronts on the carcass front, as before
        label       : 'Gap Behind the Fronts',
        type        : 'slider',
        min         : 0,
        max         : 10,
        step        : 0.5,
        default     : 0,
        unit        : 'mm'
    }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Interior
// -----------------------------------------------------------------------------

window.NA_CABINET_INTERIOR_CONFIG = [
    {
        id          : 'Na__CabinetConfig__BaseShelfCount',
        label       : 'Shelves',
        type        : 'slider',
        min         : 0,
        max         : 4,
        step        : 1,
        default     : 1,
        unit        : ''
    },
    {
        id          : 'Na__CabinetConfig__WallShelfCount',
        label       : 'Shelves',
        type        : 'slider',
        min         : 0,
        max         : 6,
        step        : 1,
        default     : 2,
        unit        : ''
    },
    {
        id          : 'Na__CabinetConfig__TowerInterior',
        label       : 'Inside',
        type        : 'multiway_toggle',
        default     : 'Shelves',
        options     : [
            { value: 'Shelves',       label: 'Shelves'        },
            { value: 'Hanging',       label: 'Hanging Rail'   },
            { value: 'DoubleHanging', label: 'Double Hanging' }              // <-- V2.7.15: two vertical hanging rail tiers
        ]
    },
    {
        id          : 'Na__CabinetConfig__TowerShelfCount',
        label       : 'Shelves',
        type        : 'slider',
        min         : 0,
        max         : 10,
        step        : 1,
        default     : 4,
        unit        : ''
    },
    {
        id          : 'Na__CabinetConfig__ShelfMaterialType',                    // <-- V2.7.15: timber/carcass shelves or SSOT clear glass shelves
        label       : 'Shelf Material',
        type        : 'binary_toggle',
        default     : 'Carcass',
        options     : [
            { value: 'Carcass', label: 'Carcass' },
            { value: 'Glass',   label: 'Glass'   }
        ]
    },
    {
        id          : 'Na__CabinetConfig__GlassShelfThickness_mm',               // <-- V2.7.15: NP03 / MockupCabinets 10mm glass shelves
        label       : 'Glass Shelf Thickness',
        type        : 'slider',
        min         : 6,
        max         : 20,
        step        : 1,
        default     : 10,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__MirrorBack',                           // <-- V2.7.15: mirror backing in open zones or full interior
        label       : 'Mirror Back',
        type        : 'multiway_toggle',
        default     : 'None',
        options     : [
            { value: 'None',      label: 'None'       },
            { value: 'OpenZones', label: 'Open Zones' },
            { value: 'Full',      label: 'Full'       }
        ]
    },
    {
        id          : 'Na__CabinetConfig__MirrorBackThickness_mm',
        label       : 'Mirror Back Thickness',
        type        : 'slider',
        min         : 4,
        max         : 20,
        step        : 1,
        default     : 10,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HatShelfDrop_mm',
        label       : 'Top Shelf Below Carcass Top (0 = None)',
        type        : 'slider',
        min         : 0,
        max         : 600,
        step        : 5,
        default     : 300,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__ShelfSetback_mm',
        label       : 'Shelf Set Back From Front',
        type        : 'slider',
        min         : 0,
        max         : 100,
        step        : 1,
        default     : 20,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__RailDropBelowShelf_mm',
        label       : 'Hanging Rail Below Top Shelf',
        type        : 'slider',
        min         : 30,
        max         : 150,
        step        : 1,
        default     : 60,
        unit        : 'mm'
    }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Carcass
// -----------------------------------------------------------------------------

window.NA_CABINET_CARCASS_CONFIG = [
    {
        id          : 'Na__CabinetConfig__BaseTopConstruction',
        label       : 'Top of Carcass',
        type        : 'binary_toggle',
        default     : 'Rails',
        options     : [
            { value: 'Rails',    label: 'Two Rails' },
            { value: 'TopPanel', label: 'Top Panel' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__TopRailDepth_mm',
        label       : 'Top Rail Depth',
        type        : 'slider',
        min         : 50,
        max         : 200,
        step        : 5,
        default     : 100,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BackPanelThickness_mm',
        label       : 'Back Panel Thickness',
        type        : 'slider',
        min         : 3,
        max         : 25,
        step        : 1,
        default     : 9,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BoardThickness_mm',
        label       : 'Carcass Board Thickness',
        type        : 'slider',
        min         : 12,
        max         : 30,
        step        : 1,
        default     : 20,                                                     // <-- 18 for true UK sizes; 20 reads better at house scale
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__BackPanelInset_mm',
        label       : 'Back Panel Set In (Scribe)',
        type        : 'slider',
        min         : 0,
        max         : 60,
        step        : 1,
        default     : 20,                                                     // <-- The scribe: sides stand 20 proud of the back, to be scribed to the wall
        unit        : 'mm'
    }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Plinth & Legs
// -----------------------------------------------------------------------------

window.NA_CABINET_PLINTH_CONFIG = [
    {
        id          : 'Na__CabinetConfig__PlinthHeight_mm',
        label       : 'Plinth Height',
        type        : 'slider',
        min         : 0,
        max         : 250,
        step        : 5,
        default     : 150,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__PlinthEnabled',
        label       : 'Include Plinth',
        type        : 'toggle',
        default     : true
    },
    {
        id          : 'Na__CabinetConfig__PlinthSetback_mm',
        label       : 'Plinth Set Back From Carcass Front',
        type        : 'slider',
        min         : 0,
        max         : 150,
        step        : 1,
        default     : 40,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__LegsEnabled',
        label       : 'Include Legs',
        type        : 'toggle',
        default     : true
    },
    {
        id          : 'Na__CabinetConfig__LegAssetKey',
        label       : 'Leg',
        type        : 'select',
        default     : 'Na__Cabinetry__Leg__Type-01__AdjustablePlinthLeg__h150mm',
        options     : [                                                       // <-- Replaced from the asset library by the Ruby bridge
            { value: 'Na__Cabinetry__Leg__Type-01__AdjustablePlinthLeg__h150mm', label: 'Adjustable Plinth Leg (150mm)' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__PlinthThickness_mm',
        label       : 'Plinth Thickness',
        type        : 'slider',
        min         : 6,
        max         : 30,
        step        : 1,
        default     : 20,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__PlinthMatchesDoors',
        label       : 'Plinth in the Door Finish',
        type        : 'toggle',
        default     : true
    },
    {
        id          : 'Na__CabinetConfig__LegSideInset_mm',
        label       : 'Legs In From Sides',
        type        : 'slider',
        min         : 20,
        max         : 150,
        step        : 1,
        default     : 50,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__LegBackInset_mm',
        label       : 'Back Legs In From Back',
        type        : 'slider',
        min         : 20,
        max         : 150,
        step        : 1,
        default     : 65,                                                     // <-- 60 plate under the base panel, which stops at the back panel 29 in
        unit        : 'mm'
    }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Hardware
// -----------------------------------------------------------------------------

window.NA_CABINET_HARDWARE_CONFIG = [
    {
        id          : 'Na__CabinetConfig__HandleAssetKey',
        label       : 'Handle',
        type        : 'select',
        default     : 'Na__Cabinetry__Handle__Type-01__BarHandle__cc128mm',
        options     : [                                                       // <-- Replaced from the asset library by the Ruby bridge
            { value: 'Na__Cabinetry__Handle__Type-01__BarHandle__cc128mm',  label: 'Bar Handle (128mm centres)'  },
            { value: 'Na__Cabinetry__Handle__Type-02__DHandle__cc160mm',    label: 'D Handle (160mm centres)'    },
            { value: 'Na__Cabinetry__Handle__Type-03__Knob__d30mm',         label: 'Round Knob (30mm)'           },
            { value: 'Na__Cabinetry__Handle__Type-04__ShakerPull__cc160mm', label: 'Shaker Pull (160mm centres)' },
            { value: 'Na__Cabinetry__Handle__Type-05__ShakerPull__cc128mm', label: 'Shaker Pull (128mm centres)' },
            { value: 'Na__Cabinetry__Handle__Type-06__LongDPull__cc320mm',  label: 'Long D Pull (320mm centres)' },   // <-- V2.7.12
            { value: 'None',                                                label: 'No Handles'                  }
        ]
    },
    {
        id              : 'Na__CabinetConfig__HandleMaterialId',
        label           : 'Handle Finish',
        type            : 'material_cards',
        default         : 'MAT615__Metal__Ironmongery__Chrome',
        materialsSource : 'NA_HANDLE_FINISH_SWATCHES'                         // <-- Live metal swatches from the materials JSON via Ruby push
    },
    {
        id          : 'Na__CabinetConfig__HandleOrientation',
        label       : 'Handle Direction',
        type        : 'multiway_toggle',
        default     : 'Auto',
        options     : [
            { value: 'Auto',       label: 'Auto'       },
            { value: 'Vertical',   label: 'Vertical'   },
            { value: 'Horizontal', label: 'Horizontal' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__HandleVerticalAlign',               // <-- V2.7.11: Auto | Top | Centre | Bottom vertical door handle placement
        label       : 'Handle Vertical Position',
        type        : 'multiway_toggle',
        default     : 'Auto',
        options     : [
            { value: 'Auto',   label: 'Auto'   },
            { value: 'Top',    label: 'Top'    },
            { value: 'Centre', label: 'Centre' },
            { value: 'Bottom', label: 'Bottom' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__HandleEdgeInset_mm',
        label       : 'Handle In From Door Edge',
        type        : 'slider',
        min         : 15,
        max         : 150,
        step        : 1,
        default     : 40,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HandleEndInset_mm',
        label       : 'Handle From Top / Bottom of Door',
        type        : 'slider',
        min         : 20,
        max         : 450,
        step        : 1,
        default     : 60,
        unit        : 'mm'
    },
    {
        id          : 'Na__CabinetConfig__HandleCentreHeight_mm',              // <-- V2.7.12: e.g. on the mid rail line of tall doors
        label       : 'Door Handle Centre Above Floor',
        type        : 'slider',
        min         : 0,
        max         : 2400,
        step        : 5,
        default     : 0,                                                       // <-- 0 = by Handle Vertical Position
        unit        : 'mm'
    }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Finish
// -----------------------------------------------------------------------------
// The plinth takes the door finish unless Plinth in the Door Finish is off;
// the legs are always the dark plastic finish set in the Ruby defaults.

window.NA_CABINET_FINISH_CONFIG = [
    {
        id              : 'Na__CabinetConfig__DoorMaterialId',
        label           : 'Doors & Drawer Fronts',
        type            : 'material_cards',
        default         : 'MAT001__Default',
        materialsSource : 'NA_FRAME_FINISH_SWATCHES'                          // <-- Live wood / paint swatches from the materials JSON via Ruby push
    },
    {
        id              : 'Na__CabinetConfig__CarcassMaterialId',
        label           : 'Carcass',
        type            : 'material_cards',
        default         : 'MAT001__Default',
        materialsSource : 'NA_FRAME_FINISH_SWATCHES'
    },
    {
        id          : 'Na__CabinetConfig__GlassMaterialId',                      // <-- V2.7.15: SSOT glass material for glazed doors and glass shelves
        label       : 'Glass Finish',
        type        : 'select',
        default     : 'MAT101__GenericGlass',
        options     : [
            { value: 'MAT101__GenericGlass',        label: 'Clear Glass (MAT101)'     },
            { value: 'MAT704__Glass__ObscureGlass', label: 'Obscure Glass (MAT704)'   },
            { value: 'MAT705__Glass__BlackenedGlass', label: 'Blackened Glass (MAT705)' }
        ]
    },
    {
        id          : 'Na__CabinetConfig__MirrorMaterialId',                     // <-- V2.7.15: SSOT mirror material for mirrored doors and mirror backs
        label       : 'Mirror Finish',
        type        : 'select',
        default     : 'MAT140__GenericMirror',
        options     : [
            { value: 'MAT140__GenericMirror', label: 'Clear Mirror (MAT140)' }
        ]
    },
    {
        id              : 'Na__CabinetConfig__RailMaterialId',                   // <-- V2.7.18: wardrobe hanging rail finish (defaults to non-reflective Satin Chrome matching shower fixtures)
        label           : 'Hanging Rail Finish',
        type            : 'material_cards',
        default         : 'MAT617__Metal__Ironmongery__SatinChrome',
        materialsSource : 'NA_HANDLE_FINISH_SWATCHES'
    }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Output
// -----------------------------------------------------------------------------

window.NA_CABINET_OUTPUT_CONFIG = [
    {
        id          : 'Na__CabinetConfig__DrawerBoxesEnabled',
        label       : 'Build Drawer Boxes',
        type        : 'toggle',
        default     : true
    },
    {
        id          : 'Na__CabinetConfig__InteractiveFronts',                     // <-- V2.7.20: each door and drawer in its own ADR / MOD assembly (TrueVision, ValeVision)
        label       : 'Openable in TrueVision',
        type        : 'toggle',
        default     : false
    },
    {
        id          : 'Na__CabinetConfig__InteractiveDoorAngle_deg',              // <-- V2.7.20: how far a door swings open
        label       : 'Door Opens To',
        type        : 'slider',
        min         : 30,
        max         : 180,
        step        : 5,
        default     : 95,
        unit        : '°'
    },
    {
        id          : 'Na__CabinetConfig__InteractiveDrawerTravel_mm',            // <-- V2.7.20: how far a drawer pulls out; 0 = 80% of its box
        label       : 'Drawer Pulls Out',
        type        : 'slider',
        min         : 0,
        max         : 1000,
        step        : 5,
        default     : 0,
        unit        : 'mm'
    }
];

// endregion -------------------------------------------------------------------


// -----------------------------------------------------------------------------
// REGION | Per-Product Starting Values
// -----------------------------------------------------------------------------
// The descriptor defaults above are the Base, Wall and Tall unit starting
// points. The Drawers and Wardrobe chips start from these instead. A chip only
// moves a value that still holds the other product's starting value, so a
// size typed in by hand is never lost by switching chips (see the LayoutMap).

window.NA_CABINET_PRODUCT_DEFAULTS = {
    drawers  : {
        'Na__CabinetConfig__BaseFrontLayout'   : 'Drawers'
    },
    bench    : {                                                               // <-- V2.7.12: a boot room bench, 450 to a cushion's top
        'Na__CabinetConfig__BaseFrontLayout'   : 'Bench',
        'Na__CabinetConfig__Width_mm'          : 1500,
        'Na__CabinetConfig__BaseHeight_mm'     : 420,
        'Na__CabinetConfig__BaseDepth_mm'      : 400,
        'Na__CabinetConfig__PlinthEnabled'     : false,
        'Na__CabinetConfig__LegsEnabled'       : false
    },
    wardrobe : {
        'Na__CabinetConfig__TowerHeight_mm'    : 2150,
        'Na__CabinetConfig__TowerDepth_mm'     : 600,
        'Na__CabinetConfig__TowerFrontLayout'  : 'Doors',
        'Na__CabinetConfig__TowerInterior'     : 'Hanging'
    }
};

// endregion -------------------------------------------------------------------


// =============================================================================
// END OF FILE
// =============================================================================
