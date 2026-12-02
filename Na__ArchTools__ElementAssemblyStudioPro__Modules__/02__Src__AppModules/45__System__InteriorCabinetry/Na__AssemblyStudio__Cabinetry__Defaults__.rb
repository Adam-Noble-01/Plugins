# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - INTERIOR CABINETRY SYSTEM - DEFAULTS
# =============================================================================
#
# FILE       : Na__AssemblyStudio__Cabinetry__Defaults__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__InteriorCabinetrySystem
# MODULE     : Na__Defaults
# AUTHOR     : Noble Architecture
# PURPOSE    : Every constant the cabinetry system shares: ACB ids, dictionary
#              keys, component naming, default materials, asset keys and the
#              default configuration (UK standard units).
# CREATED    : 29-Oct-2026
#
# DESCRIPTION:
# - NA_DEFAULT_CABINET_CONFIG mirrors the descriptor defaults in
#   Na__AssemblyStudio__Cabinetry__UiSystem__Config__.js. The CabinetLayout
#   spec reads both files and fails when they disagree.
# - UK standard sizes: base 720 on 150 legs x 560 deep, wall 720 x 300 deep
#   hung 1400 above the floor, tall 1970 on 150 legs x 560 deep, 600 wide.
#   Boards are 20mm (Adam's working scale); 18mm is one setting away.
#
# NAMING CONVENTION:
# - All custom identifiers use Na__ or na_ prefix.
#
# =============================================================================

module Na__AssemblyStudio
module Na__InteriorCabinetrySystem
    module Na__Defaults

# -----------------------------------------------------------------------------
# REGION | ACB Cabinet Id System
# -----------------------------------------------------------------------------

        NA_CABINET_ID_PREFIX        = "ACB".freeze                               # <-- Assembly CaBinet (AWN windows, ADR doors)
        NA_CABINET_ID_REGEX_SOURCE  = '^ACB\d{3}$'.freeze
        NA_CABINET_ID_FORMAT        = "ACB%03d".freeze

        # Component name head: <ID>__<TypeTag>__ (fixed, machine read). The
        # optional user tail follows it (Na__ComponentNameSuffix).
        NA_TYPE_TAGS = {
            "Base"  => "BaseUnit",
            "Wall"  => "WallUnit",
            "Tower" => "TowerUnit"
        }.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Dictionary Keys
# -----------------------------------------------------------------------------

        NA_INFO_DICT                = "Na__CabinetConfiguratorInfo".freeze       # <-- On the ComponentInstance
        NA_KEY_CABINET_ID           = "CabinetID".freeze
        NA_DEF_DICT_PREFIX          = "Na__CabinetConfigurator_".freeze          # <-- On the ComponentDefinition, + id
        NA_KEY_METADATA             = "Na__CabinetMetadata".freeze
        NA_KEY_COMPONENTS           = "Na__CabinetComponents".freeze
        NA_KEY_CONFIGURATION        = "Na__CabinetConfiguration".freeze
        NA_CONFIG_KEY_PREFIX        = "Na__CabinetConfig__".freeze

        # SerializerBase contract (AppConfig attributeDictionaries
        # .interiorCabinetrySystem holds the same values). The definition
        # name suffix is empty: the type tag is written per unit by the
        # DataSerializer, so the head is <ID>__ for the fallback lookup.
        NA_SERIALIZER_CONFIG = {
            :instance_dict_name     => NA_INFO_DICT,
            :instance_id_attribute  => NA_KEY_CABINET_ID,
            :definition_dict_prefix => NA_DEF_DICT_PREFIX,
            :metadata_key           => NA_KEY_METADATA,
            :components_key         => NA_KEY_COMPONENTS,
            :configuration_key      => NA_KEY_CONFIGURATION,
            :id_regex               => NA_CABINET_ID_REGEX_SOURCE,
            :id_format              => NA_CABINET_ID_FORMAT,
            :definition_name_suffix => "__"
        }.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Materials and Assets
# -----------------------------------------------------------------------------

        NA_DEFAULT_DOOR_MATERIAL_ID    = "MAT001__Default".freeze
        NA_DEFAULT_CARCASS_MATERIAL_ID = "MAT001__Default".freeze
        NA_DEFAULT_GLASS_MATERIAL_ID   = "MAT101__GenericGlass".freeze                   # <-- V2.7.15: SSOT clear glass for glazed doors & glass shelves
        NA_DEFAULT_MIRROR_MATERIAL_ID  = "MAT140__GenericMirror".freeze                  # <-- V2.7.15: SSOT mirror for mirrored Shaker doors & mirror backs
        NA_DEFAULT_HANDLE_MATERIAL_ID  = "MAT615__Metal__Ironmongery__Chrome".freeze
        NA_DEFAULT_RAIL_MATERIAL_ID    = "MAT617__Metal__Ironmongery__SatinChrome".freeze # <-- V2.7.18: wardrobe hanging rails default to non-reflective Satin Chrome (matches shower fixtures in TrueVision)
        NA_DEFAULT_LEG_MATERIAL_ID     = "MAT304__Paint__FarrowAndBall__DownPipe".freeze  # <-- Dark charcoal, standing in for black plastic legs

        NA_DEFAULT_LEG_ASSET_KEY       = "Na__Cabinetry__Leg__Type-01__AdjustablePlinthLeg__h150mm".freeze
        NA_DEFAULT_HANDLE_ASSET_KEY    = "Na__Cabinetry__Handle__Type-01__BarHandle__cc128mm".freeze
        NA_NO_HANDLE_KEY               = "None".freeze

        # V2.7.6: an appliance housing's library appliances, by code in
        # Adam's component library (Na__CoreLib__3dAssets, 17_1000__Kitchen).
        # "None" leaves a slot out of the stack.
        NA_DEFAULT_HOUSING_UPPER_APPLIANCE = "17_1001".freeze                    # <-- StandardOven, 595 x 595 fascia, 560 body
        NA_DEFAULT_HOUSING_LOWER_APPLIANCE = "17_1002".freeze                    # <-- StandardOven WarmingDrawer, 595 x 140 fascia
        NA_NO_APPLIANCE_KEY                = "None".freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Default Cabinet Configuration (UK Standard)
# -----------------------------------------------------------------------------

        NA_DEFAULT_CABINET_CONFIGURATION = {
            "Na__CabinetConfig__UnitType"               => "Base",
            "Na__CabinetConfig__Width_mm"               => 600,
            "Na__CabinetConfig__BaseHeight_mm"          => 720,
            "Na__CabinetConfig__WallHeight_mm"          => 720,
            "Na__CabinetConfig__TowerHeight_mm"         => 1970,
            "Na__CabinetConfig__BaseDepth_mm"           => 560,
            "Na__CabinetConfig__WallDepth_mm"           => 300,
            "Na__CabinetConfig__TowerDepth_mm"          => 560,
            "Na__CabinetConfig__WallMountHeight_mm"     => 1400,
            "Na__CabinetConfig__DoorStyle"              => "Shaker",
            "Na__CabinetConfig__DoorPanelInfill"        => "Solid",          # <-- V2.7.15: Solid | Glass (framed glazed) | Mirror (mirrored within Shaker)
            "Na__CabinetConfig__BaseFrontLayout"        => "Doors",
            "Na__CabinetConfig__WallFrontLayout"        => "Doors",
            "Na__CabinetConfig__TowerFrontLayout"       => "SplitDoors",
            "Na__CabinetConfig__Section1Front"          => "Drawers",        # <-- V2.7.15: Multi-Section tower stack (bottom to top, 4 sections)
            "Na__CabinetConfig__Section1Height_mm"      => 720,
            "Na__CabinetConfig__Section1Interior"       => "Shelves",
            "Na__CabinetConfig__Section1Count"          => 3,
            "Na__CabinetConfig__Section2Front"          => "Open",
            "Na__CabinetConfig__Section2Height_mm"      => 0,                # <-- 0 = auto-fill remaining height
            "Na__CabinetConfig__Section2Interior"       => "Shelves",
            "Na__CabinetConfig__Section2Count"          => 3,
            "Na__CabinetConfig__Section3Front"          => "None",
            "Na__CabinetConfig__Section3Height_mm"      => 0,
            "Na__CabinetConfig__Section3Interior"       => "Shelves",
            "Na__CabinetConfig__Section3Count"          => 1,
            "Na__CabinetConfig__Section4Front"          => "None",
            "Na__CabinetConfig__Section4Height_mm"      => 0,
            "Na__CabinetConfig__Section4Interior"       => "Shelves",
            "Na__CabinetConfig__Section4Count"          => 1,
            "Na__CabinetConfig__DrawerCount"            => 3,
            "Na__CabinetConfig__HingeSide"              => "Left",
            "Na__CabinetConfig__DoorCount"              => "Auto",
            "Na__CabinetConfig__DrawerLayout"           => "Graduated",
            "Na__CabinetConfig__TopDrawerHeight_mm"     => 140,
            "Na__CabinetConfig__SplitUpperHeight_mm"    => 720,
            "Na__CabinetConfig__BelfastSinkHeight_mm"       => 250,              # <-- V2.7.11: open recess height at top of a BelfastSink base unit
            "Na__CabinetConfig__BelfastBearerThickness_mm"  => 40,               # <-- V2.7.11: solid bearer shelf thickness supporting the Belfast sink
            "Na__CabinetConfig__ShakerFrameWidth_mm"    => 70,
            "Na__CabinetConfig__ShakerMidRail"          => "None",           # <-- V2.7.12 / V2.7.15: None | One | Two | Three horizontal rails / glazing bars
            "Na__CabinetConfig__ShakerMidRailHeight_mm" => 0,                # <-- Its centre above the floor (for One); 0 = evenly centred
            "Na__CabinetConfig__ShakerMidRailWidth_mm"  => 0,                # <-- V2.7.15: 0 = match ShakerFrameWidth_mm; > 0 = slim glazing bar width (e.g. 15)
            "Na__CabinetConfig__GrooveOffset_mm"        => 22,
            "Na__CabinetConfig__DoorThickness_mm"       => 20,
            "Na__CabinetConfig__DoorGap_mm"             => 3,
            "Na__CabinetConfig__ShakerPanelRecess_mm"   => 6,
            "Na__CabinetConfig__GrooveWidth_mm"         => 18,
            "Na__CabinetConfig__GrooveDepth_mm"         => 12,
            "Na__CabinetConfig__BaseShelfCount"         => 1,
            "Na__CabinetConfig__WallShelfCount"         => 2,
            "Na__CabinetConfig__TowerInterior"          => "Shelves",
            "Na__CabinetConfig__TowerShelfCount"        => 4,
            "Na__CabinetConfig__ShelfMaterialType"      => "Carcass",        # <-- V2.7.15: Carcass (wood) | Glass (SSOT glass shelving)
            "Na__CabinetConfig__GlassShelfThickness_mm" => 10,               # <-- V2.7.15: glass shelf thickness in mm (10 mm matches MockupCabinets & NP03)
            "Na__CabinetConfig__MirrorBack"             => "None",           # <-- V2.7.15: None | OpenZones | Full mirror back panel inside alcoves
            "Na__CabinetConfig__MirrorBackThickness_mm" => 10,               # <-- V2.7.15: mirror back panel thickness in mm (10 mm on 5 mm grid)
            "Na__CabinetConfig__HatShelfDrop_mm"        => 300,
            "Na__CabinetConfig__ShelfSetback_mm"        => 20,
            "Na__CabinetConfig__RailDropBelowShelf_mm"  => 60,
            "Na__CabinetConfig__BaseTopConstruction"    => "Rails",
            "Na__CabinetConfig__TopRailDepth_mm"        => 100,
            "Na__CabinetConfig__BackPanelThickness_mm"  => 9,
            "Na__CabinetConfig__BoardThickness_mm"      => 20,
            "Na__CabinetConfig__BackPanelInset_mm"      => 20,   # <-- The scribe: sides stand 20 proud of the back panel
            "Na__CabinetConfig__PlinthHeight_mm"        => 150,
            "Na__CabinetConfig__BenchBays"              => 3,                # <-- V2.7.12: the open Bench's frame
            "Na__CabinetConfig__BenchLegSize_mm"        => 45,
            "Na__CabinetConfig__BenchTopThickness_mm"   => 30,
            "Na__CabinetConfig__BenchTopOverhang_mm"    => 10,
            "Na__CabinetConfig__BenchTopEndOverhang_mm" => 10,
            "Na__CabinetConfig__BenchApronHeight_mm"    => 50,
            "Na__CabinetConfig__BenchShelfHeight_mm"    => 120,
            "Na__CabinetConfig__BenchShelfThickness_mm" => 20,
            "Na__CabinetConfig__BenchShelfRailHeight_mm" => 40,
            "Na__CabinetConfig__PlinthEnabled"          => true,
            "Na__CabinetConfig__PlinthSetback_mm"       => 40,
            "Na__CabinetConfig__LegsEnabled"            => true,
            "Na__CabinetConfig__LegAssetKey"            => NA_DEFAULT_LEG_ASSET_KEY,
            "Na__CabinetConfig__PlinthThickness_mm"     => 20,
            "Na__CabinetConfig__PlinthMatchesDoors"     => true,
            "Na__CabinetConfig__LegSideInset_mm"        => 50,
            "Na__CabinetConfig__LegBackInset_mm"        => 65,
            "Na__CabinetConfig__HandleAssetKey"         => NA_DEFAULT_HANDLE_ASSET_KEY,
            "Na__CabinetConfig__HandleMaterialId"       => NA_DEFAULT_HANDLE_MATERIAL_ID,
            "Na__CabinetConfig__HandleOrientation"      => "Auto",
            "Na__CabinetConfig__HandleVerticalAlign"    => "Auto",               # <-- V2.7.11: Auto | Top | Centre | Bottom vertical door handle placement
            "Na__CabinetConfig__HandleEdgeInset_mm"     => 40,
            "Na__CabinetConfig__HandleEndInset_mm"      => 60,
            "Na__CabinetConfig__HandleCentreHeight_mm"  => 0,                # <-- V2.7.12: a door handle's centre above the floor; 0 = by the vertical position
            "Na__CabinetConfig__DoorMaterialId"         => NA_DEFAULT_DOOR_MATERIAL_ID,
            "Na__CabinetConfig__CarcassMaterialId"      => NA_DEFAULT_CARCASS_MATERIAL_ID,
            "Na__CabinetConfig__GlassMaterialId"        => NA_DEFAULT_GLASS_MATERIAL_ID,     # <-- V2.7.15: SSOT glass material (MAT101__GenericGlass)
            "Na__CabinetConfig__MirrorMaterialId"       => NA_DEFAULT_MIRROR_MATERIAL_ID,    # <-- V2.7.15: SSOT mirror material (MAT140__GenericMirror)
            "Na__CabinetConfig__RailMaterialId"         => NA_DEFAULT_RAIL_MATERIAL_ID,      # <-- V2.7.18: SSOT Satin Chrome hanging rail material (MAT617__Metal__Ironmongery__SatinChrome)
            "Na__CabinetConfig__DrawerBoxesEnabled"     => true,
            "Na__CabinetConfig__InteractiveFronts"      => false,                # <-- V2.7.20: doors and drawers openable in TrueVision / ValeVision (on a press, never by proximity)
            "Na__CabinetConfig__InteractiveDoorAngle_deg"  => 95,                # <-- V2.7.20: how far a door swings open (30 to 180 degrees)
            "Na__CabinetConfig__InteractiveDrawerTravel_mm" => 0,                # <-- V2.7.20: how far a drawer pulls out; 0 = 80% of its box (60% of the depth with no box)
            "Na__CabinetConfig__HousingApertureBase_mm"  => 870,                 # <-- V2.7.6 Housing fronts: floor to the lowest aperture (150 plinth + a 720 door)
            "Na__CabinetConfig__HousingLowerAppliance"   => NA_DEFAULT_HOUSING_LOWER_APPLIANCE,
            "Na__CabinetConfig__HousingLowerAperture_mm" => 145,
            "Na__CabinetConfig__HousingUpperAppliance"   => NA_DEFAULT_HOUSING_UPPER_APPLIANCE,
            "Na__CabinetConfig__HousingUpperAperture_mm" => 600,
            "Na__CabinetConfig__HousingThirdAppliance"   => "None",               # <-- V2.7.8: a third and a fourth slot up the stack (SK02: a warming drawer and two ovens)
            "Na__CabinetConfig__HousingThirdAperture_mm" => 600,
            "Na__CabinetConfig__HousingFourthAppliance"  => "None",
            "Na__CabinetConfig__HousingFourthAperture_mm"=> 600,
            "Na__CabinetConfig__HousingBelowFront"       => "Door",               # <-- V2.7.8: Door, or a fixed Filler panel under the stack
            "Na__CabinetConfig__FrontStandoff_mm"            => 0,                 # <-- V2.7.8: every front's back off the carcass front (a hinge gap); 0, as every unit built before
            "Na__CabinetConfig__HandleGap_mm"                => 20,                # <-- V2.7.8 Handleless (Adam's approved detail, SK02, 23-Nov-2026): the gap above each grip edge
            "Na__CabinetConfig__HandleGrooveHeight_mm"       => 20,                # <-- The groove routed in the door's back at its grip edge (0: none)
            "Na__CabinetConfig__HandleGrooveDepth_mm"        => 10,
            "Na__CabinetConfig__HandleGrooveFillet_mm"       => 5,                 # <-- Adam: "add a slight fillet. It wouldn't have a square edge on this back of the door"
            "Na__CabinetConfig__HandleWallOverhang_mm"       => 20,                # <-- A wall unit's doors run this far below the carcass base
            "Na__CabinetConfig__HandleWallDownstand"         => true,              # <-- Its sides carried down by the overhang, with a rail behind the doors' foot
            "Na__CabinetConfig__HandleWallRailDepth_mm"      => 32,
            "Na__CabinetConfig__HandleBand_mm"               => 25,                # <-- A housing's door below an appliance stops this far under it
            "Na__CabinetConfig__HandleBandDownstand"         => true,              # <-- A board hung under that appliance's shelf, behind the door below
            "Na__CabinetConfig__HandleBandDownstandHeight_mm"=> 50,
            "Na__CabinetConfig__PlinthByRun"            => false,                # <-- V2.7.6: set by a run with JoinPlinths (its one kickboard); not shown in the dialog
            "Na__CabinetConfig__LegMaterialId"          => NA_DEFAULT_LEG_MATERIAL_ID   # <-- Not shown in the dialog
        }.freeze

        NA_DEFAULT_CABINET_CONFIG = {
            NA_KEY_METADATA => [
                {
                    "Na__Cabinet__UniqueId"     => nil,
                    "Na__Cabinet__Name"         => "New Cabinet",
                    "Na__Cabinet__Description"  => "",
                    "Na__Cabinet__Notes"        => "Created with Element Assembly Studio Pro",
                    "Na__Cabinet__CreatedDate"  => nil,
                    "Na__Cabinet__LastModified" => nil
                }
            ],
            NA_KEY_COMPONENTS    => [],
            NA_KEY_CONFIGURATION => NA_DEFAULT_CABINET_CONFIGURATION
        }.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | A Deep Copy of the Default Root Configuration
        # ------------------------------------------------------------
        def self.na_default_config
            Marshal.load(Marshal.dump(NA_DEFAULT_CABINET_CONFIG))
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Default of One Configuration Key (Short or Full Name)
        # ------------------------------------------------------------
        # @param key [String] "Width_mm" or "Na__CabinetConfig__Width_mm"
        def self.na_default_of(key)
            full = key.to_s.start_with?(NA_CONFIG_KEY_PREFIX) ? key.to_s : "#{NA_CONFIG_KEY_PREFIX}#{key}"
            NA_DEFAULT_CABINET_CONFIGURATION[full]
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Name Head for a Unit Type: "ACB001__BaseUnit__"
        # ------------------------------------------------------------
        def self.na_name_head(cabinet_id, unit_type)
            tag = NA_TYPE_TAGS[unit_type.to_s] || NA_TYPE_TAGS["Base"]
            "#{cabinet_id}__#{tag}__"
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end # module Na__Defaults
end # module Na__InteriorCabinetrySystem
end # module Na__AssemblyStudio

# =============================================================================
# END OF FILE
# =============================================================================
