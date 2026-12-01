# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - INTERIOR CABINETRY SYSTEM - LAYOUT RESOLVER (RUBY)
# =============================================================================
#
# FILE       : Na__AssemblyStudio__Cabinetry__LayoutResolver__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__InteriorCabinetrySystem
# MODULE     : Na__LayoutResolver
# AUTHOR     : Noble Architecture
# PURPOSE    : Turns one cabinet configuration into the position and size of
#              every part, in millimetres. Pure maths: no SketchUp API, so it
#              runs (and is tested) outside SketchUp.
# CREATED    : 29-Oct-2026
#
# ONE SET OF RULES, TWO LANGUAGES
# - This is the Ruby twin of
#   Na__AssemblyStudio__Cabinetry__Viewport__LayoutResolver__.js, which the
#   dialog previews draw from. The geometry builders build from this one.
#   The CabinetLayout parity check runs both over the same configurations and
#   compares every number, so a rule changed in one must change in the other.
#
# UNIT FRAME (millimetres)
# - Origin : BACK-LEFT corner of the carcass, at FLOOR level, on the wall line.
# - X      : along the run (left to right seen from the front)
# - Y      : depth; the carcass fills -depth..0 and the fronts sit in front of
#            it, so the unit faces -Y like SketchUp's Front view.
# - Z      : up from the floor (a wall unit is built at its mounting height).
#
# NAMING CONVENTION:
# - All custom identifiers use Na__ or na_ prefix.
#
# =============================================================================

require_relative 'Na__AssemblyStudio__Cabinetry__Defaults__'

module Na__AssemblyStudio
module Na__InteriorCabinetrySystem
    module Na__LayoutResolver

# -----------------------------------------------------------------------------
# REGION | Module References
# -----------------------------------------------------------------------------

        Defaults = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__Defaults

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Construction Allowances (not user settings - mirror the JS)
# -----------------------------------------------------------------------------

        NA_AUTO_PAIR_OVER_MM          = 600.0   # <-- UK single doors stop at 600; wider units take a pair
        NA_MIN_DOOR_WIDTH_MM          = 100.0
        NA_MIN_FRONT_HEIGHT_MM        = 60.0
        NA_SHAKER_MIN_PANEL_MM        = 30.0
        NA_SHAKER_MIN_FRAME_MM        = 15.0
        NA_GROOVE_MIN_LAND_MM         = 20.0
        NA_GROOVE_MIN_BACK_MM         = 3.0
        NA_SHELF_MIN_GAP_MM           = 40.0
        NA_SHELF_GRID_MM              = 5.0     # <-- V2.7.12: every adjustable shelf's top on Adam's 5 mm grid
        NA_RUNNER_CLEARANCE_MM        = 13.0    # <-- Side-mount runner space each side (UK 12.5)
        NA_DRAWER_SIDE_MM             = 15.0
        NA_DRAWER_BASE_MM             = 6.0
        NA_DRAWER_BELOW_FRONT_TOP_MM  = 30.0
        NA_DRAWER_ABOVE_FRONT_BASE_MM = 15.0
        NA_DRAWER_CARCASS_CLEAR_MM    = 5.0
        NA_DRAWER_LENGTH_STEP_MM      = 50.0    # <-- 500 long in a 560 carcass
        NA_DRAWER_REAR_CLEAR_MM       = 10.0
        NA_DRAWER_MIN_WIDTH_MM        = 100.0
        NA_DRAWER_HANDLE_DROP_MM      = 70.0
        NA_TALL_HANDLE_HEIGHT_MM      = 1050.0  # <-- Handle centre above the floor on a full height tall door
        NA_TALL_HANDLE_HALF_MM        = 100.0
        NA_LEG_MIN_HEIGHT_MM          = 80.0
        NA_LEG_BEHIND_PLINTH_MM       = 35.0
        NA_LEG_BEHIND_BACK_MM         = 35.0
        NA_LEG_MIN_ROW_GAP_MM         = 40.0
        NA_MIDDLE_LEGS_OVER_MM        = 900.0   # <-- 1000 units get a middle pair of legs
        NA_PLINTH_MIN_HEIGHT_MM       = 20.0
        NA_RAIL_DIAMETER_MM           = 25.0
        NA_APPLIANCE_SLOT_MM          = 600.0   # <-- V2.7.6: library appliances are modelled for a 600 slot (595 fascia, 560 body)
        NA_NO_APPLIANCE               = "None".freeze
        NA_BENCH_MIN_BAY_MM           = 150.0   # <-- V2.7.12: the narrowest clear bay between two bench legs
        NA_BENCH_MIN_LEG_HEIGHT_MM    = 100.0
        NA_BENCH_SHELF_CLEAR_MM       = 60.0    # <-- At least this between the shoe shelf and the aprons above it
        NA_SHAKER_MID_MIN_PANEL_MM    = 60.0    # <-- V2.7.12: each panel either side of a mid rail
        NA_SHAKER_MID_MIN_BAR_MM      = 8.0     # <-- V2.7.15: narrowest horizontal glazing bar / muntin
        NA_DOUBLE_HANGING_MIN_MM      = 900.0   # <-- V2.7.15: minimum clear height for double hanging rails
        NA_MIRROR_MIN_CLEAR_MM        = 40.0    # <-- V2.7.15: clear depth required in front of a mirror back
        NA_SECTION_FRONT_OPTIONS      = %w[None Open Doors SolidDoors GlassDoors MirrorDoors Drawers].freeze
        NA_SECTION1_FRONT_OPTIONS     = %w[Open Doors SolidDoors GlassDoors MirrorDoors Drawers].freeze
        NA_SECTION_INTERIOR_OPTIONS   = %w[Shelves Hanging DoubleHanging Empty].freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Config Readers
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Read a Number, Falling Back to the Default, Clamped
        # ------------------------------------------------------------
        def self.na_number(cfg, key, min, max)
            value = na_to_float(cfg["#{Defaults::NA_CONFIG_KEY_PREFIX}#{key}"])
            value = na_to_float(Defaults.na_default_of(key)) if value.nil?
            value = min.to_f if value.nil?
            [[value, min.to_f].max, max.to_f].min
        end
        private_class_method :na_number
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Float From Anything, Nil When Unreadable or Blank
        # ------------------------------------------------------------
        def self.na_to_float(raw)
            return nil if raw.nil? || raw == true || raw == false
            return nil if raw.is_a?(String) && raw.strip.empty?
            value = Float(raw)
            value.finite? ? value : nil
        rescue ArgumentError, TypeError
            nil
        end
        private_class_method :na_to_float
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Read One of a Set of Strings, Falling Back to the Default
        # ------------------------------------------------------------
        def self.na_choice(cfg, key, allowed)
            raw = cfg["#{Defaults::NA_CONFIG_KEY_PREFIX}#{key}"]
            return raw.to_s if !raw.nil? && allowed.include?(raw.to_s)
            fallback = Defaults.na_default_of(key).to_s
            allowed.include?(fallback) ? fallback : allowed.first
        end
        private_class_method :na_choice
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Read a Boolean (Anything But false Is On), With Default
        # ------------------------------------------------------------
        def self.na_flag(cfg, key)
            raw = cfg["#{Defaults::NA_CONFIG_KEY_PREFIX}#{key}"]
            return Defaults.na_default_of(key) != false if raw.nil?
            raw != false && raw != "false"
        end
        private_class_method :na_flag
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Read a Free Text Value, With Default
        # ------------------------------------------------------------
        def self.na_text(cfg, key)
            raw = cfg["#{Defaults::NA_CONFIG_KEY_PREFIX}#{key}"]
            return Defaults.na_default_of(key).to_s if raw.nil? || raw.to_s.strip.empty?
            raw.to_s.strip
        end
        private_class_method :na_text
        # ---------------------------------------------------------------

        # FUNCTION | Resolve Every Value the Layout Uses, Defaulted and Clamped
        # ------------------------------------------------------------
        # @param cfg [Hash] A Na__CabinetConfiguration block (string keys)
        # @return [Hash] Plain values in mm (symbol keys), plus the options
        def self.na_effective(cfg)
            cfg     = {} unless cfg.is_a?(Hash)
            type    = na_choice(cfg, "UnitType", ["Base", "Wall", "Tower"])
            is_base = (type == "Base")
            is_wall = (type == "Wall")

            height = is_wall ? na_number(cfg, "WallHeight_mm", 100, 3500) :
                     (is_base ? na_number(cfg, "BaseHeight_mm", 100, 3500) : na_number(cfg, "TowerHeight_mm", 100, 3500))
            depth  = is_wall ? na_number(cfg, "WallDepth_mm", 100, 1200) :
                     (is_base ? na_number(cfg, "BaseDepth_mm", 100, 1200) : na_number(cfg, "TowerDepth_mm", 100, 1200))
            layout = is_wall ? na_choice(cfg, "WallFrontLayout", ["Doors", "Open"]) :
                     (is_base ? na_choice(cfg, "BaseFrontLayout", ["Doors", "DrawerDoors", "Drawers", "BelfastSink", "Open", "Bench"]) :
                                na_choice(cfg, "TowerFrontLayout", ["Doors", "SplitDoors", "Sections", "Housing", "Open"]))
            shelves = is_wall ? na_number(cfg, "WallShelfCount", 0, 20) :
                      (is_base ? na_number(cfg, "BaseShelfCount", 0, 20) : na_number(cfg, "TowerShelfCount", 0, 20))
            # V2.7.5: a floor unit with neither a plinth nor legs stands on the
            # floor. Before, it stood on PlinthHeight_mm whatever the two
            # switches said (SK02 R23, 18-Nov-2026: an open tall unit with both
            # off built at z 150 to 2600, 150 into the slab above). On legs
            # alone it keeps its height: the legs stand in that space.
            raised  = na_flag(cfg, "PlinthEnabled") || na_flag(cfg, "LegsEnabled")
            # V2.7.12: a Bench stands on its own legs on the floor, whatever the
            # plinth and legs switches say.
            raised  = false if is_base && layout == "Bench"

            {
                :type             => type,
                :width            => na_number(cfg, "Width_mm", 50, 3000),
                :height           => height,
                :depth            => depth,
                :z_base           => is_wall ? na_number(cfg, "WallMountHeight_mm", 0, 4000) : (raised ? na_number(cfg, "PlinthHeight_mm", 0, 400) : 0.0),
                :board            => na_number(cfg, "BoardThickness_mm", 6, 50),
                :back             => na_number(cfg, "BackPanelThickness_mm", 0, 40),
                :back_inset       => [na_number(cfg, "BackPanelInset_mm", 0, 200), depth / 2.0].min,
                :top_construction => is_base ? na_choice(cfg, "BaseTopConstruction", ["Rails", "TopPanel"]) : "TopPanel",
                :rail_depth       => na_number(cfg, "TopRailDepth_mm", 20, 400),
                :layout           => layout,
                :style            => na_choice(cfg, "DoorStyle", ["Flat", "Shaker", "Recessed", "Handleless"]),
                :door_infill      => na_choice(cfg, "DoorPanelInfill", ["Solid", "Glass", "Mirror"]),
                :door_count       => na_choice(cfg, "DoorCount", ["Auto", "1", "2", "3"]),
                :hinge            => na_choice(cfg, "HingeSide", ["Left", "Right"]),
                :drawer_count     => na_number(cfg, "DrawerCount", 1, 8).round,
                :drawer_layout    => na_choice(cfg, "DrawerLayout", ["Graduated", "Equal"]),
                :top_drawer       => na_number(cfg, "TopDrawerHeight_mm", 40, 600),
                :split_upper      => na_number(cfg, "SplitUpperHeight_mm", 100, 3000),
                :belfast_sink_h   => na_number(cfg, "BelfastSinkHeight_mm", 150, 350),
                :belfast_bearer_t => na_number(cfg, "BelfastBearerThickness_mm", 20, 60),
                :front_thickness  => na_number(cfg, "DoorThickness_mm", 6, 50),
                :gap              => na_number(cfg, "DoorGap_mm", 0, 20),
                :shaker_frame     => na_number(cfg, "ShakerFrameWidth_mm", 10, 300),
                :shaker_recess    => na_number(cfg, "ShakerPanelRecess_mm", 1, 30),
                :groove_width     => na_number(cfg, "GrooveWidth_mm", 4, 80),
                :groove_depth     => na_number(cfg, "GrooveDepth_mm", 2, 40),
                :groove_offset    => na_number(cfg, "GrooveOffset_mm", 0, 200),
                :shelves          => shelves.round,
                :tower_interior   => (type == "Tower") ? na_choice(cfg, "TowerInterior", ["Shelves", "Hanging", "DoubleHanging"]) : "Shelves",
                :shelf_material   => na_choice(cfg, "ShelfMaterialType", ["Carcass", "Glass"]),
                :glass_shelf_t    => na_number(cfg, "GlassShelfThickness_mm", 6, 20),
                :mirror_back      => na_choice(cfg, "MirrorBack", ["None", "OpenZones", "Full"]),
                :mirror_back_t    => na_number(cfg, "MirrorBackThickness_mm", 4, 25),
                :hat_shelf_drop   => na_number(cfg, "HatShelfDrop_mm", 0, 1500),
                :rail_drop        => na_number(cfg, "RailDropBelowShelf_mm", 0, 500),
                :shelf_setback    => na_number(cfg, "ShelfSetback_mm", 0, 300),
                :plinth_enabled   => na_flag(cfg, "PlinthEnabled"),
                :plinth_by_run    => [true, "true"].include?(cfg["#{Defaults::NA_CONFIG_KEY_PREFIX}PlinthByRun"]),   # <-- V2.7.6: a run's one kickboard stands in for this unit's own board (only true turns it on)
                :housing_base     => na_number(cfg, "HousingApertureBase_mm", 0, 3000),
                :housing_lower    => na_text(cfg, "HousingLowerAppliance"),
                :housing_lower_ap => na_number(cfg, "HousingLowerAperture_mm", 50, 1500),
                :housing_upper    => na_text(cfg, "HousingUpperAppliance"),
                :housing_upper_ap => na_number(cfg, "HousingUpperAperture_mm", 50, 1500),
                :housing_third    => na_text(cfg, "HousingThirdAppliance"),             # <-- V2.7.8: slots 3 and 4 up the stack
                :housing_third_ap => na_number(cfg, "HousingThirdAperture_mm", 50, 1500),
                :housing_fourth   => na_text(cfg, "HousingFourthAppliance"),
                :housing_fourth_ap=> na_number(cfg, "HousingFourthAperture_mm", 50, 1500),
                :housing_below    => na_choice(cfg, "HousingBelowFront", ["Door", "Filler"]),
                :plinth_setback   => na_number(cfg, "PlinthSetback_mm", 0, 400),
                :plinth_thickness => na_number(cfg, "PlinthThickness_mm", 3, 60),
                :legs_enabled     => na_flag(cfg, "LegsEnabled"),
                :leg_side_inset   => na_number(cfg, "LegSideInset_mm", 0, 500),
                :leg_back_inset   => na_number(cfg, "LegBackInset_mm", 0, 500),
                :leg_key          => na_text(cfg, "LegAssetKey"),
                :handle_key       => na_text(cfg, "HandleAssetKey"),
                :handle_direction => na_choice(cfg, "HandleOrientation", ["Auto", "Vertical", "Horizontal"]),
                :handle_vertical_align => na_choice(cfg, "HandleVerticalAlign", ["Auto", "Top", "Centre", "Bottom"]),
                :handle_edge_inset=> na_number(cfg, "HandleEdgeInset_mm", 0, 500),
                :handle_end_inset => na_number(cfg, "HandleEndInset_mm", 0, 1000),
                :handle_centre_h  => na_number(cfg, "HandleCentreHeight_mm", 0, 3000),   # <-- V2.7.12: a door handle's centre above the floor, 0 = the rule
                :drawer_boxes     => na_flag(cfg, "DrawerBoxesEnabled"),
                # V2.7.8: fronts off the carcass front, and the Handleless style
                :front_standoff   => na_number(cfg, "FrontStandoff_mm", 0, 10),
                :handle_gap       => na_number(cfg, "HandleGap_mm", 5, 80),
                :hl_groove_h      => na_number(cfg, "HandleGrooveHeight_mm", 0, 80),
                :hl_groove_d      => na_number(cfg, "HandleGrooveDepth_mm", 0, 40),
                :hl_groove_r      => na_number(cfg, "HandleGrooveFillet_mm", 0, 20),
                :wall_overhang    => na_number(cfg, "HandleWallOverhang_mm", 0, 80),
                :wall_downstand   => na_flag(cfg, "HandleWallDownstand"),
                :wall_rail_depth  => na_number(cfg, "HandleWallRailDepth_mm", 10, 200),
                :band             => na_number(cfg, "HandleBand_mm", 5, 80),
                :band_downstand   => na_flag(cfg, "HandleBandDownstand"),
                :band_downstand_h => na_number(cfg, "HandleBandDownstandHeight_mm", 10, 300),
                # V2.7.12 / V2.7.15: the Shaker mid rails / glazing bars, multi-section tower stack, and the open Bench
                :shaker_mid_rail  => na_choice(cfg, "ShakerMidRail", ["None", "One", "Two", "Three"]),
                :shaker_mid_h     => na_number(cfg, "ShakerMidRailHeight_mm", 0, 3000),
                :shaker_mid_w     => na_number(cfg, "ShakerMidRailWidth_mm", 0, 150),
                :sections         => [1, 2, 3, 4].map do |idx|
                    {
                        :index    => idx,
                        :front    => na_choice(cfg, "Section#{idx}Front", idx == 1 ? NA_SECTION1_FRONT_OPTIONS : NA_SECTION_FRONT_OPTIONS),
                        :height   => na_number(cfg, "Section#{idx}Height_mm", 0, 3000),
                        :interior => na_choice(cfg, "Section#{idx}Interior", NA_SECTION_INTERIOR_OPTIONS),
                        :count    => na_number(cfg, "Section#{idx}Count", 0, 10).round
                    }
                end,
                :bench_bays       => na_number(cfg, "BenchBays", 1, 12).round,
                :bench_leg        => na_number(cfg, "BenchLegSize_mm", 20, 150),
                :bench_top_t      => na_number(cfg, "BenchTopThickness_mm", 10, 100),
                :bench_overhang   => na_number(cfg, "BenchTopOverhang_mm", 0, 200),
                :bench_end_over   => na_number(cfg, "BenchTopEndOverhang_mm", 0, 300),
                :bench_apron_h    => na_number(cfg, "BenchApronHeight_mm", 0, 300),
                :bench_shelf_h    => na_number(cfg, "BenchShelfHeight_mm", 0, 1000),
                :bench_shelf_t    => na_number(cfg, "BenchShelfThickness_mm", 10, 60),
                :bench_rail_h     => na_number(cfg, "BenchShelfRailHeight_mm", 0, 200)
            }
        end

        # FUNCTION | Is the Door Style Handleless (V2.7.8)
        # ------------------------------------------------------------
        def self.na_handleless?(v)
            v[:style] == "Handleless"
        end
        # ---------------------------------------------------------------

        # FUNCTION | Does This Unit Have Any Fronts (Doors, Drawers or Fillers) (V2.7.15)
        # ------------------------------------------------------------
        # Used by Assembly Run Studio (worktop, cornice, end panels) so an
        # all-open Multi-Section unit aligns to its carcass while one with
        # doors or drawers aligns to its front plane.
        def self.na_has_fronts?(v)
            return false if v[:layout] == "Open" || (v[:type] == "Base" && v[:layout] == "Bench")
            if v[:type] == "Tower" && v[:layout] == "Sections"
                return Array(v[:sections]).any? { |sec| sec[:front] != "None" && sec[:front] != "Open" }
            end
            true
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Small Builders
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | One Board as an Axis-Aligned Box (mm)
        # ------------------------------------------------------------
        def self.na_box(name, role, x0, x1, y0, y1, z0, z1, material = nil)
            box = { :name => name, :role => role, :x0 => x0, :x1 => x1, :y0 => y0, :y1 => y1, :z0 => z0, :z1 => z1 }
            box[:material] = material if material
            box
        end
        private_class_method :na_box
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Does a Box Have Real Volume
        # ------------------------------------------------------------
        def self.na_box_ok?(box)
            (box[:x1] - box[:x0]) > 0.01 && (box[:y1] - box[:y0]) > 0.01 && (box[:z1] - box[:z0]) > 0.01
        end
        private_class_method :na_box_ok?
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Spread n Shelves Evenly Through a Height Range
        # ------------------------------------------------------------
        # Bottom face of each shelf, lowest first. Drops shelves until each
        # opening is at least NA_SHELF_MIN_GAP_MM tall.
        def self.na_shelf_levels(z_bottom, z_top, count, thickness)
            n = [count, 0].max
            n -= 1 while n > 0 && ((z_top - z_bottom) - n * thickness) / (n + 1) < NA_SHELF_MIN_GAP_MM
            gap = ((z_top - z_bottom) - n * thickness) / (n + 1)
            # V2.7.12: each top to the nearest 5 (an even spread left a 2480
            # larder's shelves at 592.4, 1084.8 ...: the SK02 Doggy Room
            # VALIDATOR's grid FAIL, 29-Nov-2026). A move of at most 2.5, kept
            # only while the shelf stays inside its space.
            (1..n).map do |k|
                z = z_bottom + k * gap + (k - 1) * thickness
                snapped = ((z + thickness) / NA_SHELF_GRID_MM).round * NA_SHELF_GRID_MM - thickness
                (snapped > z_bottom && snapped + thickness < z_top) ? snapped : z
            end
        end
        private_class_method :na_shelf_levels
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Two-Digit Part Number
        # ------------------------------------------------------------
        def self.na_pad(index)
            format("%02d", index)
        end
        private_class_method :na_pad
        # ---------------------------------------------------------------

        # FUNCTION | Is the Chosen Handle a Knob (Placed by Its Centre)
        # ------------------------------------------------------------
        def self.na_knob?(handle_key)
            !!(handle_key.to_s =~ /__Knob__/i)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Carcass
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Bearer Underside and Sink Bearing Deck for BelfastSink (V2.7.11)
        # ------------------------------------------------------------
        def self.na_belfast_levels(v)
            z0 = v[:z_base]
            z1 = v[:z_base] + v[:height]
            t  = v[:board]
            min_sink_z = z0 + t + v[:belfast_bearer_t] + NA_MIN_FRONT_HEIGHT_MM
            sink_z     = [[z1 - v[:belfast_sink_h], min_sink_z].max, z1 - 1.0].min
            bearer_z0  = [sink_z - v[:belfast_bearer_t], z0 + t].max
            [bearer_z0, sink_z]
        end
        private_class_method :na_belfast_levels
        # ---------------------------------------------------------------

        # SUB FUNCTION | Sides, Base, Top (Rails or Panel) and Back
        # ------------------------------------------------------------
        # The back panel is set in 20 from the sides' back edges: the scribe,
        # planed to an uneven wall, with a void behind the back for pipes and
        # the wall unit hanging rail. The base, top and shelves stop at it.
        def self.na_build_carcass(v, layout)
            t   = v[:board]
            w   = v[:width]
            d   = v[:depth]
            z0  = v[:z_base]
            z1  = v[:z_base] + v[:height]
            ybp = layout[:y_back_panel_front]
            parts = layout[:parts]

            # V2.7.11: a BelfastSink base unit stops its sides and back at the
            # sink bearing deck, carries a solid full-depth bearer shelf directly
            # beneath the sink, and leaves the top recess completely open.
            if v[:type] == "Base" && v[:layout] == "BelfastSink"
                bearer_z0, sink_z = na_belfast_levels(v)
                parts << na_box("SidePanel__Left",  "side",       0.0,   t, -d, 0.0, z0, sink_z)
                parts << na_box("SidePanel__Right", "side",       w - t, w, -d, 0.0, z0, sink_z)
                parts << na_box("BasePanel",        "base",       t, w - t, -d, ybp, z0, z0 + t)
                parts << na_box("BelfastBearer",    "fixedShelf", t, w - t, -d, ybp, bearer_z0, sink_z)
                if v[:back] > 0
                    parts << na_box("BackPanel", "back", t, w - t, -(v[:back_inset] + v[:back]), -v[:back_inset], z0, sink_z)
                end
                return
            end

            # V2.7.8: a Handleless wall unit's doors run below its base; its sides
            # come down with them and a rail fills behind the doors' foot, so the
            # unit cannot be seen into and the doors are backed (Adam's
            # approved D1b, SK02, 23-Nov-2026: "there is nothing backing the
            # door at the bottom, so add these").
            drop = na_wall_downstand(v)
            parts << na_box("SidePanel__Left",  "side", 0.0,   t, -d, 0.0, z0 - drop, z1)
            parts << na_box("SidePanel__Right", "side", w - t, w, -d, 0.0, z0 - drop, z1)
            parts << na_box("BasePanel",        "base", t, w - t, -d, ybp, z0, z0 + t)
            if drop > 0
                parts << na_box("Downstand__Front", "downstand", t, w - t, -d, -d + [v[:wall_rail_depth], ybp + d].min, z0 - drop, z0)
            end

            rails_fit = (ybp + d) >= (2 * v[:rail_depth] + 10)
            if v[:top_construction] == "Rails" && rails_fit
                parts << na_box("TopRail__Front", "rail", t, w - t, -d, -d + v[:rail_depth], z1 - t, z1)
                parts << na_box("TopRail__Rear",  "rail", t, w - t, ybp - v[:rail_depth], ybp, z1 - t, z1)
            else
                layout[:warnings] << "The carcass is too shallow for two top rails, so it has a top panel." if v[:top_construction] == "Rails"
                parts << na_box("TopPanel", "top", t, w - t, -d, ybp, z1 - t, z1)
            end

            if v[:back] > 0
                parts << na_box("BackPanel", "back", t, w - t, -(v[:back_inset] + v[:back]), -v[:back_inset], z0, z1)
            end
        end
        private_class_method :na_build_carcass
        # ---------------------------------------------------------------

        # HELPER FUNCTION | How Far a Wall Unit's Sides Come Down Below Its Base (V2.7.8)
        # ------------------------------------------------------------
        # The doors' overhang, on a Handleless wall unit with doors and its
        # downstand on; else 0.
        def self.na_wall_downstand(v)
            return 0.0 unless v[:type] == "Wall" && na_handleless?(v) && v[:layout] != "Open" && v[:wall_downstand]
            v[:wall_overhang]
        end
        private_class_method :na_wall_downstand
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Fronts
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | How Many Doors Across
        # ------------------------------------------------------------
        def self.na_doors_across(v, layout)
            auto_pair = (v[:width] > NA_AUTO_PAIR_OVER_MM) || (v[:layout] == "BelfastSink" && v[:width] >= 500.0)
            count = (v[:door_count] == "Auto") ? (auto_pair ? 2 : 1) : v[:door_count].to_i
            if count == 3 && (v[:width] / 3.0 - v[:gap]) < NA_MIN_DOOR_WIDTH_MM
                if (v[:width] / 2.0 - v[:gap]) >= NA_MIN_DOOR_WIDTH_MM
                    layout[:warnings] << "Too narrow for three doors, so it has two."
                    count = 2
                else
                    layout[:warnings] << "Too narrow for three doors, so it has one."
                    count = 1
                end
            elsif count == 2 && (v[:width] / 2.0 - v[:gap]) < NA_MIN_DOOR_WIDTH_MM
                layout[:warnings] << "Too narrow for a pair of doors, so it has one."
                count = 1
            end
            count
        end
        private_class_method :na_doors_across
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Front Heights for a Drawer Pack Within Any Vertical Span (Top Drawer First)
        # ------------------------------------------------------------
        def self.na_drawer_heights_in_span(v, layout, span_h, count, hl)
            n     = [count, 1].max
            # V2.7.8 Handleless: the grip gap above every front and a half gap
            # under the lowest; otherwise half a gap top and bottom, a gap between.
            total = hl ? span_h - n * v[:handle_gap] - v[:gap] / 2.0 : span_h - n * v[:gap]
            return [total] if n == 1
            if v[:drawer_layout] == "Graduated"
                top  = [v[:top_drawer], total - (n - 1) * NA_MIN_FRONT_HEIGHT_MM].min
                rest = (total - top) / (n - 1)
                return [top] + Array.new(n - 1, rest) if rest >= top
                layout[:warnings] << "The lower drawers would be shallower than the top one, so all #{n} are equal."
            end
            Array.new(n, total / n)
        end
        private_class_method :na_drawer_heights_in_span
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Front Heights for a Full-Carcass Drawer Pack (Top Drawer First)
        # ------------------------------------------------------------
        def self.na_drawer_heights(v, layout)
            na_drawer_heights_in_span(v, layout, v[:height], v[:drawer_count], na_handleless?(v))
        end
        private_class_method :na_drawer_heights
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Which Edge a Recessed Handle Groove Runs Along
        # ------------------------------------------------------------
        def self.na_groove_edge(v, kind, row, hinge)
            return "top"    if kind == "drawer"
            return "bottom" if v[:type] == "Wall"
            if v[:type] == "Tower"
                return "bottom" if row == "upper"
                return "top"    if row == "lower"
                return hinge == "Right" ? "left" : "right"
            end
            "top"
        end
        private_class_method :na_groove_edge
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Shaker Frame for One Front (Nil When Too Small)
        # ------------------------------------------------------------
        def self.na_shaker_frame(v, w, h)
            stile = [v[:shaker_frame], (w - NA_SHAKER_MIN_PANEL_MM) / 2.0].min
            rail  = [v[:shaker_frame], (h - NA_SHAKER_MIN_PANEL_MM) / 2.0].min
            return nil if stile < NA_SHAKER_MIN_FRAME_MM || rail < NA_SHAKER_MIN_FRAME_MM
            { :stile => stile, :rail => rail, :recess => [v[:shaker_recess], v[:front_thickness] - 4].min }
        end
        private_class_method :na_shaker_frame
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Shaker Mid Rails / Glazing Bars for One Door (V2.7.12 / V2.7.15)
        # ------------------------------------------------------------
        # Supports 1, 2 or 3 horizontal rails across between the stiles:
        # - One   : centred at ShakerMidRailHeight_mm above the floor (or door middle at 0).
        # - Two   : 2 equal bars dividing the inner panel into 3 equal panes (EB03 glazed doors).
        # - Three : 3 equal bars dividing the inner panel into 4 equal panes.
        # ShakerMidRailWidth_mm overrides the bar height (0 matches the outer rail width).
        def self.na_shaker_mid_rails(v, layout, front)
            n = { "One" => 1, "Two" => 2, "Three" => 3 }[v[:shaker_mid_rail]] || 0
            return [] if n == 0

            r     = front[:shaker][:rail]
            bar_w = (v[:shaker_mid_w] > 0) ? [v[:shaker_mid_w], NA_SHAKER_MID_MIN_BAR_MM].max : r
            p_lo  = front[:z0] + r
            p_hi  = front[:z1] - r
            label = front[:name].gsub("__", " ")

            if n == 1
                lo = p_lo + NA_SHAKER_MID_MIN_PANEL_MM + bar_w / 2.0
                hi = p_hi - NA_SHAKER_MID_MIN_PANEL_MM - bar_w / 2.0
                if hi < lo
                    layout[:warnings] << "#{label} is too short for a mid rail."
                    return []
                end
                zc = (v[:shaker_mid_h] > 0) ? v[:shaker_mid_h] : (front[:z0] + front[:z1]) / 2.0
                if zc < lo || zc > hi
                    layout[:warnings] << "#{label} has no mid rail: #{zc.round} is outside its panels."
                    return []
                end
                return [{ :z0 => zc - bar_w / 2.0, :z1 => zc + bar_w / 2.0 }]
            end

            pane_h = ((p_hi - p_lo) - n * bar_w) / (n + 1.0)
            if pane_h < NA_SHAKER_MID_MIN_PANEL_MM
                layout[:warnings] << "#{label} is too short for #{n} mid rails."
                return []
            end
            (1..n).map do |k|
                z0 = p_lo + k * pane_h + (k - 1) * bar_w
                { :z0 => z0, :z1 => z0 + bar_w }
            end
        end
        private_class_method :na_shaker_mid_rails
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Handle Groove for One Front (Nil When It Will Not Fit)
        # ------------------------------------------------------------
        def self.na_groove(v, edge, w, h)
            span  = (edge == "left" || edge == "right") ? w : h
            depth = [v[:groove_depth], v[:front_thickness] - NA_GROOVE_MIN_BACK_MM].min
            width = [v[:groove_width], 2 * depth].min
            return nil if depth <= 0 || span < v[:groove_offset] + width + NA_GROOVE_MIN_LAND_MM
            { :edge => edge, :offset => v[:groove_offset], :width => width, :depth => depth }
        end
        private_class_method :na_groove
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Which Edge a Handleless Front Is Gripped By (V2.7.8)
        # ------------------------------------------------------------
        # The bottom of a wall unit's doors (they hang below its base); the
        # top of everything else: base doors and drawers under the worktop,
        # a tall unit's doors from the gap above each.
        def self.na_handleless_edge(v)
            v[:type] == "Wall" ? "bottom" : "top"
        end
        private_class_method :na_handleless_edge
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Groove in a Handleless Front's Back (Nil When None Fits) (V2.7.8)
        # ------------------------------------------------------------
        # Routed in the BACK of the front along its grip edge: `height` from
        # that edge, `depth` into the front, a `fillet` in its inside corner
        # (Adam's approved D1, SK02, 23-Nov-2026: a 20 x 10 groove with "a
        # slight fillet"). It leaves at least NA_GROOVE_MIN_BACK_MM of front
        # and NA_GROOVE_MIN_LAND_MM below it.
        def self.na_back_groove(v, edge, h)
            depth  = [v[:hl_groove_d], v[:front_thickness] - NA_GROOVE_MIN_BACK_MM].min
            height = [v[:hl_groove_h], h - NA_GROOVE_MIN_LAND_MM].min
            return nil if depth < 1.0 || height < 1.0
            { :edge => edge, :height => height, :depth => depth, :fillet => [v[:hl_groove_r], depth, height].min }
        end
        private_class_method :na_back_groove
        # ---------------------------------------------------------------

        # SUB FUNCTION | Describe One Front and Its Handle
        # ------------------------------------------------------------
        def self.na_add_front(v, layout, name, kind, row, hinge, x0, x1, z0, z1, infill = nil, section_bounds = nil)
            w = x1 - x0
            h = z1 - z0
            return if w < 1 || h < 1
            layout[:warnings] << "#{name.gsub('__', ' ')} is only #{h.round}mm tall." if h < NA_MIN_FRONT_HEIGHT_MM

            back  = v[:depth] + v[:front_standoff]                               # <-- V2.7.8: a hinge gap behind every front (0 before)
            front = {
                :name   => name,
                :kind   => kind,
                :row    => row,
                :hinge  => hinge,
                :x0     => x0, :x1 => x1,
                :y0     => -(back + v[:front_thickness]), :y1 => -back,
                :z0     => z0, :z1 => z1,
                :style  => v[:style],
                :infill => (kind == "door") ? (infill || v[:door_infill]) : "Solid",
                :shaker => nil,
                :groove => nil,
                :back_groove => nil
            }
            if section_bounds
                front[:section_z0] = section_bounds[0]
                front[:section_z1] = section_bounds[1]
            end
            front[:shaker] = na_shaker_frame(v, w, h) if v[:style] == "Shaker"
            if front[:shaker] && kind == "door" && v[:shaker_mid_rail] != "None" # <-- V2.7.12 / V2.7.15
                mids = na_shaker_mid_rails(v, layout, front)
                unless mids.empty?
                    front[:shaker][:mids] = mids
                    front[:shaker][:mid]  = mids.first if mids.length == 1
                end
            end
            front[:groove] = na_groove(v, na_groove_edge(v, kind, row, hinge), w, h) if v[:style] == "Recessed"
            layout[:warnings] << "#{name.gsub('__', ' ')} is too small for a handle groove." if v[:style] == "Recessed" && front[:groove].nil?
            if na_handleless?(v) && v[:hl_groove_h] > 0 && v[:hl_groove_d] > 0
                front[:back_groove] = na_back_groove(v, na_handleless_edge(v), h)
                layout[:warnings] << "#{name.gsub('__', ' ')} is too small for its finger groove." if front[:back_groove].nil?
            end
            layout[:fronts] << front

            na_add_handle(v, layout, front) unless v[:style] == "Recessed" || na_handleless?(v)
        end
        private_class_method :na_add_front
        # ---------------------------------------------------------------

        # SUB FUNCTION | Anchor the Handle on One Front
        # ------------------------------------------------------------
        def self.na_add_handle(v, layout, front)
            key = v[:handle_key]
            return if key.empty? || key == Defaults::NA_NO_HANDLE_KEY
            knob     = na_knob?(key)
            vertical = (v[:handle_direction] == "Auto") ? (front[:kind] == "door") : (v[:handle_direction] == "Vertical")
            handle   = { :front => front[:name], :orientation => vertical ? "vertical" : "horizontal",
                         :x => 0.0, :z => 0.0, :anchor => "centre", :y => front[:y0] }

            if front[:kind] == "drawer"
                handle[:x] = (front[:x0] + front[:x1]) / 2.0
                handle[:z] = vertical ? (front[:z0] + front[:z1]) / 2.0 : na_drawer_handle_z(v, front)
                layout[:handles] << handle
                return
            end

            open_right = front[:hinge] != "Right"
            near_top   = (v[:type] == "Base") || front[:row] == "lower"
            near_base  = (v[:type] == "Wall") || front[:row] == "upper"
            align      = v[:handle_vertical_align]
            align      = near_top ? "Top" : (near_base ? "Bottom" : "Tall") if align == "Auto"

            if vertical || knob
                handle[:x] = open_right ? front[:x1] - v[:handle_edge_inset] : front[:x0] + v[:handle_edge_inset]
                case align
                when "Top"
                    handle[:z]      = [[front[:z1] - v[:handle_end_inset], front[:z0]].max, front[:z1]].min
                    handle[:anchor] = knob ? "centre" : "top"
                when "Bottom"
                    handle[:z]      = [[front[:z0] + v[:handle_end_inset], front[:z0]].max, front[:z1]].min
                    handle[:anchor] = knob ? "centre" : "bottom"
                when "Centre"
                    handle[:z]      = (front[:z0] + front[:z1]) / 2.0
                    handle[:anchor] = "centre"
                else
                    low  = front[:z0] + v[:handle_end_inset] + NA_TALL_HANDLE_HALF_MM
                    high = front[:z1] - v[:handle_end_inset] - NA_TALL_HANDLE_HALF_MM
                    handle[:z] = (low > high) ? (front[:z0] + front[:z1]) / 2.0 : [high, [low, NA_TALL_HANDLE_HEIGHT_MM].max].min
                end
            else
                handle[:x]      = open_right ? front[:x1] - v[:handle_edge_inset] : front[:x0] + v[:handle_edge_inset]
                handle[:anchor] = open_right ? "right" : "left"
                handle[:z]      = case align
                                  when "Bottom"
                                      [[front[:z0] + v[:handle_end_inset], front[:z0]].max, front[:z1]].min
                                  when "Top"
                                      [[front[:z1] - v[:handle_end_inset], front[:z0]].max, front[:z1]].min
                                  when "Centre"
                                      (front[:z0] + front[:z1]) / 2.0
                                  else
                                      [front[:z1] - v[:handle_end_inset], [front[:z0] + v[:handle_end_inset], NA_TALL_HANDLE_HEIGHT_MM].max].min
                                  end
            end
            # V2.7.12: a door handle set by its centre's height above the floor
            # (0 keeps the rule above): Ref 03's long pulls sit on the mid rail
            # line of a row of tall doors. A height off the door is ignored.
            hc = v[:handle_centre_h]
            if hc > 0
                if hc > front[:z0] && hc < front[:z1]
                    handle[:z]      = hc
                    handle[:anchor] = "centre" if vertical || knob
                else
                    layout[:warnings] << "#{front[:name].gsub('__', ' ')}: a handle at #{hc.round} is off the door, so it keeps its own height."
                end
            end
            layout[:handles] << handle
        end
        private_class_method :na_add_handle
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Height of a Horizontal Drawer Handle
        # ------------------------------------------------------------
        # A shaker front with its full frame carries the handle on its top rail,
        # clear of the panel joint. A slim front (rails cut down to fit) and the
        # other styles centre it, at most 70 below the top on a deep front.
        def self.na_drawer_handle_z(v, front)
            shaker = front[:shaker]
            return front[:z1] - shaker[:rail] / 2.0 if shaker && shaker[:rail] >= v[:shaker_frame] - 1e-6
            front[:z1] - [(front[:z1] - front[:z0]) / 2.0, NA_DRAWER_HANDLE_DROP_MM].min
        end
        private_class_method :na_drawer_handle_z
        # ---------------------------------------------------------------

        # SUB FUNCTION | One Row of Doors Across the Unit
        # ------------------------------------------------------------
        def self.na_add_door_row(v, layout, row, count, z0, z1, infill = nil, row_label = nil)
            w     = v[:width]
            g     = v[:gap]
            label = row_label.nil? ? ((row == "upper") ? "__Upper" : ((row == "lower") ? "__Lower" : "")) : row_label
            count.times do |j|
                if count == 1
                    hinge = v[:hinge]
                    side  = ""
                elsif count == 2
                    hinge = j.zero? ? "Left" : "Right"
                    side  = j.zero? ? "__Left" : "__Right"
                else
                    hinge = j.zero? ? "Left" : ((j == count - 1) ? "Right" : v[:hinge])
                    side  = j.zero? ? "__Left" : ((j == count - 1) ? "__Right" : "__Centre")
                end
                na_add_front(v, layout, "Door#{label}#{side}", "door", row, hinge,
                             j * w / count + g / 2.0, (j + 1) * w / count - g / 2.0, z0, z1, infill)
            end
        end
        private_class_method :na_add_door_row
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Is a Library Appliance Code Chosen (Not None or Blank)
        # ------------------------------------------------------------
        def self.na_appliance?(code)
            text = code.to_s.strip
            !text.empty? && text.casecmp(NA_NO_APPLIANCE) != 0
        end
        private_class_method :na_appliance?
        # ---------------------------------------------------------------

        # SUB FUNCTION | An Appliance Housing's Stack of Apertures (V2.7.6)
        # ------------------------------------------------------------
        # A tall unit with Housing fronts: a door below, the appliances'
        # apertures (the lower one first, from HousingApertureBase_mm above
        # the floor), a door above. Each aperture holds one library appliance
        # placed in the unit frame at (x offset, carcass front, aperture
        # bottom): the library items are modelled for a 600 slot, so a wider
        # unit centres them. A slot whose code is None takes no aperture.
        # @return [Hash] { :base, :top, :apertures => [{ :slot, :code, :z0, :z1 }] }
        def self.na_housing_stack(v, layout)
            z_low  = v[:z_base]
            z_top  = v[:z_base] + v[:height]
            base   = v[:housing_base]
            slots  = [["Lower", v[:housing_lower], v[:housing_lower_ap]], ["Upper", v[:housing_upper], v[:housing_upper_ap]],
                      ["Third", v[:housing_third], v[:housing_third_ap]], ["Fourth", v[:housing_fourth], v[:housing_fourth_ap]]]   # <-- V2.7.8: four slots, bottom to top
            chosen = slots.select { |slot| na_appliance?(slot[1]) }

            if base < z_low
                layout[:warnings] << "The appliances start #{(z_low - base).round}mm below the carcass, so they start on its base."
                base = z_low
            end
            cursor    = base
            apertures = chosen.map do |slot, code, height|
                aperture = { :slot => slot, :code => code.to_s.strip, :z0 => cursor, :z1 => cursor + height }
                cursor  += height
                aperture
            end
            if cursor > z_top + 0.01
                layout[:warnings] << "The appliances reach #{cursor.round}mm, #{(cursor - z_top).round}mm above the unit's top: raise the unit or lower the aperture base."
            end
            if v[:width] < NA_APPLIANCE_SLOT_MM - 0.01 && !apertures.empty?
                layout[:warnings] << "The unit is #{v[:width].round}mm wide: the library appliances need a 600 slot."
            end
            { :base => base, :top => cursor, :apertures => apertures }
        end
        private_class_method :na_housing_stack
        # ---------------------------------------------------------------

        # SUB FUNCTION | A Fixed Filler Panel in the Door Plane (V2.7.8)
        # ------------------------------------------------------------
        # A housing's front under its appliances when they start high (SK02,
        # Adam 23-Nov-2026: a filler, the warming drawer, two ovens, a door):
        # one panel across the unit in the door finish, with no handle and no
        # grip groove. On a Shaker unit it has the shaker frame, so the fronts
        # read alike.
        def self.na_add_filler(v, layout, name, x0, x1, z0, z1)
            w = x1 - x0
            h = z1 - z0
            return if w < 1 || h < 1
            back   = v[:depth] + v[:front_standoff]
            shaker = v[:style] == "Shaker"
            layout[:fronts] << { :name => name, :kind => "filler", :row => "lower", :hinge => nil,
                                 :x0 => x0, :x1 => x1, :y0 => -(back + v[:front_thickness]), :y1 => -back,
                                 :z0 => z0, :z1 => z1, :style => shaker ? "Shaker" : "Flat", :infill => "Solid",
                                 :shaker => shaker ? na_shaker_frame(v, w, h) : nil, :groove => nil, :back_groove => nil }
        end
        private_class_method :na_add_filler
        # ---------------------------------------------------------------

        # HELPER FUNCTION | How Far a Housing's Band Downstand Hangs Below the Lowest Aperture (V2.7.8)
        # ------------------------------------------------------------
        # Handleless, the downstand on, an appliance in the stack and room for
        # it above the carcass base; else 0.
        def self.na_band_downstand(v, stack)
            return 0.0 unless na_handleless?(v) && v[:band_downstand] && !stack[:apertures].empty?
            return 0.0 unless stack[:base] - v[:band_downstand_h] > v[:z_base] + v[:board]
            v[:band_downstand_h]
        end
        private_class_method :na_band_downstand
        # ---------------------------------------------------------------

        # SUB FUNCTION | Fronts and Appliances of an Appliance Housing (V2.7.6)
        # ------------------------------------------------------------
        def self.na_build_housing_fronts(v, layout)
            g     = v[:gap]
            z_low = v[:z_base]
            z_top = v[:z_base] + v[:height]
            stack = na_housing_stack(v, layout)
            count = na_doors_across(v, layout)
            x_off = (v[:width] - NA_APPLIANCE_SLOT_MM) / 2.0
            hl    = na_handleless?(v)

            # V2.7.8 Handleless (Adam's approved D2, SK02, 23-Nov-2026): the door
            # below stops the band under the lowest appliance, gripped at its top;
            # the door above is gripped at its top, the grip gap under the
            # carcass top. A downstand hung under the appliance's shelf backs
            # the door below and fills the band.
            lower_top = hl && !stack[:apertures].empty? ? stack[:base] - v[:band] : stack[:base] - g / 2.0
            upper_top = hl ? z_top - v[:handle_gap] : z_top - g / 2.0
            if lower_top - (z_low + g / 2.0) >= NA_MIN_FRONT_HEIGHT_MM
                if v[:housing_below] == "Filler"                                 # <-- V2.7.8: a fixed panel, not a door (SK02's stack from 560)
                    na_add_filler(v, layout, "Filler__Lower", g / 2.0, v[:width] - g / 2.0, z_low + g / 2.0, lower_top)
                else
                    na_add_door_row(v, layout, "lower", count, z_low + g / 2.0, lower_top)
                end
            end
            if upper_top - (stack[:top] + g / 2.0) >= NA_MIN_FRONT_HEIGHT_MM
                na_add_door_row(v, layout, "upper", count, stack[:top] + g / 2.0, upper_top)
            end
            drop = na_band_downstand(v, stack)
            if drop > 0
                t = v[:board]
                layout[:parts] << na_box("Downstand__Band", "downstand", t, v[:width] - t, -v[:depth], -v[:depth] + t, stack[:base] - drop, stack[:base])
            end
            layout[:housing]    = stack
            layout[:appliances] = stack[:apertures].map do |aperture|
                aperture.merge(:name => "Appliance__#{aperture[:slot]}", :x0 => x_off, :y => -(v[:depth] + v[:front_standoff]))
            end
        end
        private_class_method :na_build_housing_fronts
        # ---------------------------------------------------------------

        # SUB FUNCTION | Resolve Multi-Section Vertical Stack for a Tower Unit (V2.7.15)
        # ------------------------------------------------------------
        # Stacks up to four vertical sections from bottom (Section 1) to top
        # (Section 4). Any active section with height 0 shares the remaining
        # carcass height evenly; explicit heights that do not sum to the carcass
        # height are scaled proportionally with a warning.
        def self.na_resolve_sections(v, layout)
            active = Array(v[:sections]).select { |sec| sec[:front] != "None" }
            return [] if active.empty?

            t     = v[:board]
            h_tot = v[:height]
            z_low = v[:z_base]
            z_top = z_low + h_tot
            z_in0 = z_low + t
            z_in1 = z_top - t

            fixed_sum = active.select { |sec| sec[:height] > 0 }.inject(0.0) { |sum, sec| sum + sec[:height] }
            auto_list = active.select { |sec| sec[:height] <= 0 }

            alloc = if auto_list.empty?
                        if fixed_sum <= 0.01
                            Array.new(active.length, h_tot / active.length.to_f)
                        elsif (fixed_sum - h_tot).abs > 0.5
                            layout[:warnings] << "Section heights sum to #{fixed_sum.round}mm but carcass height is #{h_tot.round}mm, so they are scaled to fit."
                            active.map { |sec| sec[:height] * h_tot / fixed_sum }
                        else
                            active.map { |sec| sec[:height] }
                        end
                    else
                        remaining = h_tot - fixed_sum
                        if remaining < auto_list.length * NA_MIN_FRONT_HEIGHT_MM
                            layout[:warnings] << "Fixed section heights (#{fixed_sum.round}mm) leave too little room in #{h_tot.round}mm carcass, so sections are scaled to fit."
                            weights = active.map { |sec| sec[:height] > 0 ? sec[:height] : NA_MIN_FRONT_HEIGHT_MM }
                            w_sum   = weights.inject(0.0) { |sum, val| sum + val }
                            weights.map { |val| val * h_tot / w_sum }
                        else
                            share = remaining / auto_list.length.to_f
                            active.map { |sec| sec[:height] > 0 ? sec[:height] : share }
                        end
                    end

            cursor = z_low
            count  = active.length
            active.each_with_index.map do |sec, idx|
                z0   = cursor
                z1   = (idx == count - 1) ? z_top : cursor + alloc[idx]
                cursor = z1
                in0  = idx.zero? ? z_in0 : z0 + t / 2.0
                in1  = (idx == count - 1) ? z_in1 : z1 - t / 2.0
                {
                    :index    => sec[:index],
                    :front    => sec[:front],
                    :interior => sec[:interior],
                    :count    => sec[:count],
                    :z0       => z0,
                    :z1       => z1,
                    :inner_z0 => in0,
                    :inner_z1 => in1
                }
            end
        end
        private_class_method :na_resolve_sections
        # ---------------------------------------------------------------

        # SUB FUNCTION | Fronts of a Multi-Section Tower Unit (V2.7.15)
        # ------------------------------------------------------------
        def self.na_build_section_fronts(v, layout)
            sections = na_resolve_sections(v, layout)
            layout[:sections] = sections
            return if sections.empty?

            g       = v[:gap]
            w       = v[:width]
            hl      = na_handleless?(v)
            between = hl ? v[:handle_gap] : g
            z_mid   = v[:z_base] + v[:height] / 2.0
            n_sec   = sections.length
            d_count = nil

            sections.each_with_index do |sec, idx|
                front_type = sec[:front]
                next if front_type == "Open"

                if front_type == "Drawers"
                    span_h  = sec[:z1] - sec[:z0]
                    heights = na_drawer_heights_in_span(v, layout, span_h, sec[:count], hl)
                    cursor  = hl ? sec[:z1] - v[:handle_gap] : sec[:z1] - g / 2.0
                    bounds  = [sec[:inner_z0], sec[:inner_z1]]
                    heights.each_with_index do |dh, k|
                        na_add_front(v, layout, "DrawerFront__Sec#{sec[:index]}__#{na_pad(k + 1)}", "drawer", "drawer", nil,
                                     g / 2.0, w - g / 2.0, cursor - dh, cursor, "Solid", bounds)
                        cursor -= dh + between
                    end
                else
                    d_count ||= na_doors_across(v, layout)
                    row = if n_sec == 1
                              "full"
                          elsif idx.zero?
                              "lower"
                          elsif idx == n_sec - 1
                              (sec[:z0] < z_mid) ? "full" : "upper"
                          else
                              (sec[:z1] <= z_mid) ? "lower" : "full"
                          end
                    infill = case front_type
                             when "SolidDoors"  then "Solid"
                             when "GlassDoors"  then "Glass"
                             when "MirrorDoors" then "Mirror"
                             else nil
                             end
                    z0 = sec[:z0] + g / 2.0
                    z1 = hl ? sec[:z1] - v[:handle_gap] : sec[:z1] - g / 2.0
                    na_add_door_row(v, layout, row, d_count, z0, z1, infill, "__Sec#{sec[:index]}")
                end
            end
        end
        private_class_method :na_build_section_fronts
        # ---------------------------------------------------------------

        # SUB FUNCTION | Every Front for the Chosen Layout
        # ------------------------------------------------------------
        def self.na_build_fronts(v, layout)
            g     = v[:gap]
            z_low = v[:z_base]
            z_top = v[:z_base] + v[:height]
            w     = v[:width]
            hl    = na_handleless?(v)
            # V2.7.8 Handleless: a front's grip edge stands the grip gap clear of
            # the carcass edge (or the front above); a wall unit's doors run the
            # overhang below its base. Every other edge keeps the half gap.
            top_edge = hl && v[:type] != "Wall" ? z_top - v[:handle_gap] : z_top - g / 2.0
            low_edge = hl && v[:type] == "Wall" ? z_low - v[:wall_overhang] : z_low + g / 2.0
            between  = hl ? v[:handle_gap] : g                                  # <-- From one front's bottom to the next front's top

            case v[:layout]
            when "Open"
                nil
            when "Housing"
                na_build_housing_fronts(v, layout)
            when "Sections"
                na_build_section_fronts(v, layout)
            when "Doors"
                na_add_door_row(v, layout, "full", na_doors_across(v, layout), low_edge, top_edge)
            when "SplitDoors"
                split = [v[:split_upper], v[:height] - 100].min
                count = na_doors_across(v, layout)
                na_add_door_row(v, layout, "upper", count, z_top - split + g / 2.0, top_edge)
                na_add_door_row(v, layout, "lower", count, z_low + g / 2.0, hl ? z_top - split - v[:handle_gap] : z_top - split - g / 2.0)
            when "DrawerDoors"
                drawer = [v[:top_drawer], v[:height] - 2 * g - 100].min
                na_add_front(v, layout, "DrawerFront__01", "drawer", "top", nil, g / 2.0, w - g / 2.0, top_edge - drawer, top_edge)
                na_add_door_row(v, layout, "lower", na_doors_across(v, layout), z_low + g / 2.0, top_edge - drawer - between)
            when "BelfastSink"
                bearer_z0, _sink_z = na_belfast_levels(v)
                door_top = hl ? bearer_z0 - v[:handle_gap] : bearer_z0 - g / 2.0
                na_add_door_row(v, layout, "lower", na_doors_across(v, layout), z_low + g / 2.0, door_top)
            else
                cursor = top_edge
                na_drawer_heights(v, layout).each_with_index do |height, index|
                    na_add_front(v, layout, "DrawerFront__#{na_pad(index + 1)}", "drawer", "drawer", nil, g / 2.0, w - g / 2.0, cursor - height, cursor)
                    cursor -= height + between
                end
            end
        end
        private_class_method :na_build_fronts
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Interior
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Mirror Back Inside One Clear Interior Zone (V2.7.15)
        # ------------------------------------------------------------
        # Places a mirror back flush against the back panel front face inside a
        # clear zone [z0, z1] (between base/fixed-shelf and fixed-shelf/top).
        # Returns the effective back Y for shelves and rails in this zone.
        def self.na_add_mirror_back(v, layout, name, z0, z1)
            ybp = layout[:y_back_panel_front]
            return ybp if (z1 - z0) < 20.0
            mt = v[:mirror_back_t]
            if (ybp - mt + v[:depth]) < NA_MIRROR_MIN_CLEAR_MM
                layout[:warnings] << "Carcass is too shallow for a #{mt.round}mm mirror back, so it is left out."
                return ybp
            end
            t = v[:board]
            layout[:parts] << na_box(name, "mirrorBack", t, v[:width] - t, ybp - mt, ybp, z0, z1, "mirror")
            ybp - mt
        end
        private_class_method :na_add_mirror_back
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Hanging Rail(s) and Optional Hat Shelf in One Zone (V2.7.15)
        # ------------------------------------------------------------
        # Supports single Hanging and DoubleHanging (two vertical tiers, as on
        # EB03 dressing room wardrobes). Sets HatShelf when HatShelfDrop_mm > 0.
        def self.na_add_hanging_in_zone(v, layout, z0, z1, y_zone_back, mode, suffix = "")
            t            = v[:board]
            w            = v[:width]
            d            = v[:depth]
            zone_depth   = y_zone_back + d
            y_front_zone = -d + [v[:shelf_setback], [0.0, zone_depth - 50.0].max].min
            y_rail       = (-d + y_zone_back) / 2.0
            hat_name     = suffix.empty? ? "HatShelf" : "HatShelf#{suffix}"
            rail_name    = suffix.empty? ? "HangingRail" : "HangingRail#{suffix}"
            zone_h       = z1 - z0

            if mode == "DoubleHanging"
                if zone_h < NA_DOUBLE_HANGING_MIN_MM
                    who = suffix.empty? ? "The unit" : "Section #{suffix.gsub('__Sec', '')}"
                    layout[:warnings] << "#{who} is too short for double hanging rails, so it has one."
                    return na_add_hanging_in_zone(v, layout, z0, z1, y_zone_back, "Hanging", suffix)
                end
                upper_top = z1
                if v[:hat_shelf_drop] > 0 && (z1 - v[:hat_shelf_drop] - t) > (z0 + NA_DOUBLE_HANGING_MIN_MM * 0.7)
                    raw_top = z1 - v[:hat_shelf_drop]
                    snapped = (raw_top / NA_SHELF_GRID_MM).round * NA_SHELF_GRID_MM
                    top     = (snapped < z1 && (snapped - t) > (z0 + NA_DOUBLE_HANGING_MIN_MM * 0.7)) ? snapped : raw_top
                    layout[:parts] << na_box(hat_name, "hatShelf", t, w - t, y_front_zone, y_zone_back, top - t, top)
                    upper_top = top - t
                end
                hang_h       = upper_top - z0
                rail_upper_z = upper_top - v[:rail_drop] - NA_RAIL_DIAMETER_MM / 2.0
                mid_z        = z0 + hang_h / 2.0
                rail_lower_z = mid_z - v[:rail_drop] - NA_RAIL_DIAMETER_MM / 2.0
                if rail_upper_z - NA_RAIL_DIAMETER_MM / 2.0 > mid_z
                    layout[:rails] << { :name => "#{rail_name}__Upper", :x0 => t, :x1 => w - t, :y => y_rail,
                                        :z => rail_upper_z, :diameter => NA_RAIL_DIAMETER_MM }
                end
                if rail_lower_z - NA_RAIL_DIAMETER_MM / 2.0 > z0
                    layout[:rails] << { :name => "#{rail_name}__Lower", :x0 => t, :x1 => w - t, :y => y_rail,
                                        :z => rail_lower_z, :diameter => NA_RAIL_DIAMETER_MM }
                end
                return
            end

            if v[:hat_shelf_drop] > 0
                raw_top = z1 - v[:hat_shelf_drop]
                snapped = (raw_top / NA_SHELF_GRID_MM).round * NA_SHELF_GRID_MM
                top     = (snapped < z1 && snapped - t > z0 + 100.0) ? snapped : raw_top
                if top - t > z0 + 100.0
                    layout[:parts] << na_box(hat_name, "hatShelf", t, w - t, y_front_zone, y_zone_back, top - t, top)
                    rail_z = top - t - v[:rail_drop] - NA_RAIL_DIAMETER_MM / 2.0
                    if rail_z - NA_RAIL_DIAMETER_MM / 2.0 > z0
                        layout[:rails] << { :name => rail_name, :x0 => t, :x1 => w - t, :y => y_rail,
                                            :z => rail_z, :diameter => NA_RAIL_DIAMETER_MM }
                    end
                elsif suffix.empty?
                    layout[:warnings] << "The unit is too short for a wardrobe top shelf and rail."
                else
                    rail_z = z1 - v[:rail_drop] - NA_RAIL_DIAMETER_MM / 2.0
                    if rail_z - NA_RAIL_DIAMETER_MM / 2.0 > z0
                        layout[:rails] << { :name => rail_name, :x0 => t, :x1 => w - t, :y => y_rail,
                                            :z => rail_z, :diameter => NA_RAIL_DIAMETER_MM }
                    end
                end
            else
                rail_z = z1 - v[:rail_drop] - NA_RAIL_DIAMETER_MM / 2.0
                if rail_z - NA_RAIL_DIAMETER_MM / 2.0 > z0
                    layout[:rails] << { :name => rail_name, :x0 => t, :x1 => w - t, :y => y_rail,
                                        :z => rail_z, :diameter => NA_RAIL_DIAMETER_MM }
                elsif suffix.empty?
                    layout[:warnings] << "The unit is too short for a wardrobe top shelf and rail."
                end
            end
        end
        private_class_method :na_add_hanging_in_zone
        # ---------------------------------------------------------------

        # SUB FUNCTION | Shelves (Adjustable, Glass, Mirror Backs, Fixed Split Shelves, Hanging)
        # ------------------------------------------------------------
        def self.na_build_shelves(v, layout)
            t         = v[:board]
            w         = v[:width]
            d         = v[:depth]
            ybp       = layout[:y_back_panel_front]
            z_in0     = v[:z_base] + t
            z_in1     = v[:z_base] + v[:height] - t
            parts     = layout[:parts]
            glass_sh  = (v[:shelf_material] == "Glass")
            shelf_t   = glass_sh ? v[:glass_shelf_t] : t
            shelf_mat = glass_sh ? "glass" : nil

            y_front_for = lambda do |y_back|
                -d + [v[:shelf_setback], [0.0, (y_back + d) - 50.0].max].min
            end
            fixed_shelf = lambda do |name, role, z, front|
                parts << na_box(name, role, t, w - t, front, ybp, z, z + t)
            end
            spread_in = lambda do |z_bottom, z_top, count, first, y_back|
                levels = na_shelf_levels(z_bottom, z_top, count, shelf_t)
                yf     = y_front_for.call(y_back)
                levels.each_with_index do |z, index|
                    parts << na_box("Shelf__#{na_pad(first + index)}", "shelf", t, w - t, yf, y_back, z, z + shelf_t, shelf_mat)
                end
                levels.length
            end

            return if v[:layout] == "Drawers"

            # V2.7.15: Multi-Section Tower (each section has its own interior,
            # fixed dividing shelves between adjacent sections, and optional
            # mirror backs in open or all non-drawer sections).
            if v[:type] == "Tower" && v[:layout] == "Sections"
                sections   = layout[:sections]
                next_shelf = 1
                sections.each_with_index do |sec, idx|
                    if idx < sections.length - 1
                        fz0 = sec[:z1] - t / 2.0
                        fixed_shelf.call("FixedShelf__#{na_pad(idx + 1)}", "fixedShelf", fz0, -d) if fz0 > z_in0 && fz0 + t < z_in1
                    end
                    next if sec[:front] == "Drawers"

                    sz0 = [sec[:inner_z0], z_in0].max
                    sz1 = [sec[:inner_z1], z_in1].min
                    next if sz1 <= sz0

                    want_mirror = (v[:mirror_back] == "Full") || (v[:mirror_back] == "OpenZones" && sec[:front] == "Open")
                    y_back      = want_mirror ? na_add_mirror_back(v, layout, "MirrorBack__Sec#{sec[:index]}", sz0, sz1) : ybp

                    case sec[:interior]
                    when "Empty"
                        nil
                    when "Hanging", "DoubleHanging"
                        na_add_hanging_in_zone(v, layout, sz0, sz1, y_back, sec[:interior], "__Sec#{sec[:index]}")
                    else
                        next_shelf += spread_in.call(sz0, sz1, sec[:count], next_shelf, y_back)
                    end
                end
                layout[:rail] = layout[:rails].first
                return
            end

            zones        = [[z_in0, z_in1]]
            filler_below = false                                                 # <-- V2.7.8: a housing's filler drops the lower cupboard's share
            if v[:layout] == "DrawerDoors"
                drawer = layout[:fronts].find { |front| front[:kind] == "drawer" }
                zones  = [[z_in0, drawer ? drawer[:z0] - v[:gap] / 2.0 - t : z_in1]]
            end
            if v[:type] == "Base" && v[:layout] == "BelfastSink"
                bearer_z0, _sink_z = na_belfast_levels(v)
                zones = [[z_in0, bearer_z0]]
            end
            if v[:type] == "Tower" && v[:layout] == "SplitDoors"
                split = v[:z_base] + v[:height] - [v[:split_upper], v[:height] - 100].min
                fixed_shelf.call("FixedShelf", "fixedShelf", split - t / 2.0, -d)
                zones = [[z_in0, split - t / 2.0], [split + t / 2.0, z_in1]]
            end
            # V2.7.6: an appliance housing has a fixed shelf under each
            # aperture (the appliance's body stands on it, its fascia covers
            # the edge) and one over the stack; the two cupboards share the
            # shelves as Split Doors does.
            if v[:type] == "Tower" && v[:layout] == "Housing" && layout[:housing]
                stack = layout[:housing]
                if stack[:apertures].empty?
                    zones = [[z_in0, stack[:base] - t / 2.0], [stack[:base] + t / 2.0, z_in1]]
                    fixed_shelf.call("FixedShelf", "fixedShelf", stack[:base] - t / 2.0, -d) if stack[:base] - t / 2.0 > z_in0 && stack[:base] + t / 2.0 < z_in1
                else
                    stack[:apertures].each do |aperture|
                        next unless aperture[:z0] > z_in0 - 0.01 && aperture[:z0] + t < z_in1 + 0.01
                        fixed_shelf.call("ApplianceShelf__#{aperture[:slot]}", "fixedShelf", aperture[:z0], -d)
                    end
                    fixed_shelf.call("ApplianceShelf__Top", "fixedShelf", stack[:top] - t, -d) if stack[:top] - t > z_in0 && stack[:top] < z_in1 + 0.01
                    zones = [[z_in0, stack[:base] - na_band_downstand(v, stack)], [stack[:top], z_in1]]   # <-- V2.7.8: shelves stay under the band downstand
                    filler_below = v[:housing_below] == "Filler"                         # <-- V2.7.8: behind a filler is no cupboard
                end
            end

            zone_backs = zones.each_with_index.map do |(z_lo, z_hi), zi|
                if filler_below && zi.zero?
                    ybp
                elsif (v[:mirror_back] == "Full") || (v[:mirror_back] == "OpenZones" && v[:layout] == "Open")
                    m_name = zones.length == 1 ? "MirrorBack" : "MirrorBack__#{na_pad(zi + 1)}"
                    na_add_mirror_back(v, layout, m_name, z_lo, z_hi)
                else
                    ybp
                end
            end

            if v[:type] == "Tower" && (v[:tower_interior] == "Hanging" || v[:tower_interior] == "DoubleHanging")
                hang_idx = (filler_below && zones.length > 1) ? 1 : 0
                na_add_hanging_in_zone(v, layout, zones[hang_idx][0], zones[hang_idx][1], zone_backs[hang_idx], v[:tower_interior], "")
                layout[:rail] = layout[:rails].first
                return
            end

            if zones.length == 1
                spread_in.call(zones[0][0], zones[0][1], v[:shelves], 1, zone_backs[0])
                return
            end
            lower = zones[0][1] - zones[0][0]
            upper = zones[1][1] - zones[1][0]
            n_up  = (v[:shelves] * upper / [1.0, lower + upper].max).round
            done  = filler_below ? 0 : spread_in.call(zones[0][0], zones[0][1], v[:shelves] - n_up, 1, zone_backs[0])   # <-- V2.7.8: the top cupboard keeps its usual share
            spread_in.call(zones[1][0], zones[1][1], n_up, 1 + done, zone_backs[1])
        end
        private_class_method :na_build_shelves
        # ---------------------------------------------------------------

        # SUB FUNCTION | A Drawer Box Behind Every Drawer Front
        # ------------------------------------------------------------
        def self.na_build_drawer_boxes(v, layout)
            return unless v[:drawer_boxes] && (v[:type] == "Base" || v[:type] == "Tower")
            t      = v[:board]
            s      = NA_DRAWER_SIDE_MM
            z_in0  = v[:z_base] + t
            z_in1  = v[:z_base] + v[:height] - t
            bx0    = t + NA_RUNNER_CLEARANCE_MM
            bx1    = v[:width] - t - NA_RUNNER_CLEARANCE_MM
            inside = layout[:y_back_panel_front] + v[:depth]
            length = ((inside - NA_DRAWER_REAR_CLEAR_MM) / NA_DRAWER_LENGTH_STEP_MM).floor * NA_DRAWER_LENGTH_STEP_MM
            return if bx1 - bx0 < NA_DRAWER_MIN_WIDTH_MM || length < NA_DRAWER_LENGTH_STEP_MM

            y0 = -v[:depth]
            y1 = y0 + length
            layout[:fronts].select { |front| front[:kind] == "drawer" }.each_with_index do |front, index|
                lim0 = front[:section_z0] || z_in0
                lim1 = front[:section_z1] || z_in1
                z0   = [front[:z0] + NA_DRAWER_ABOVE_FRONT_BASE_MM, lim0 + NA_DRAWER_CARCASS_CLEAR_MM].max
                top  = [front[:z1] - NA_DRAWER_BELOW_FRONT_TOP_MM, lim1 - NA_DRAWER_CARCASS_CLEAR_MM].min
                next if top - z0 < NA_MIN_FRONT_HEIGHT_MM
                base = "DrawerBox__#{na_pad(index + 1)}"
                layout[:drawer_boxes] << {
                    :name  => base,
                    :parts => [
                        na_box("#{base}__Side__Left",  "drawerSide",  bx0, bx0 + s, y0, y1, z0, top),
                        na_box("#{base}__Side__Right", "drawerSide",  bx1 - s, bx1, y0, y1, z0, top),
                        na_box("#{base}__Front",       "drawerFront", bx0 + s, bx1 - s, y0, y0 + s, z0, top),
                        na_box("#{base}__Back",        "drawerBack",  bx0 + s, bx1 - s, y1 - s, y1, z0, top),
                        na_box("#{base}__Base",        "drawerBase",  bx0 + s, bx1 - s, y0 + s, y1 - s, z0, z0 + NA_DRAWER_BASE_MM)
                    ]
                }
            end
        end
        private_class_method :na_build_drawer_boxes
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Plinth and Legs
# -----------------------------------------------------------------------------

        # SUB FUNCTION | Plinth Board and Leg Points (Floor Standing Units Only)
        # ------------------------------------------------------------
        def self.na_build_plinth_and_legs(v, layout)
            return if v[:type] == "Wall" || v[:z_base] <= 0
            w = v[:width]
            d = v[:depth]

            setback    = [0.0, [v[:plinth_setback], d / 2.0 - v[:plinth_thickness]].min].max
            has_plinth = v[:plinth_enabled] && v[:z_base] >= NA_PLINTH_MIN_HEIGHT_MM
            # V2.7.6: in a run with JoinPlinths the run builds ONE kickboard
            # along the units; the unit keeps its raise and its legs, and the
            # legs stand behind where its own board would have been.
            plinth_line = has_plinth
            has_plinth  = false if v[:plinth_by_run]
            if has_plinth
                layout[:plinth] = na_box("Plinth", "plinth", 0.0, w, -d + setback, -d + setback + v[:plinth_thickness], 0.0, v[:z_base])
            end

            return unless v[:legs_enabled]
            if v[:z_base] < NA_LEG_MIN_HEIGHT_MM
                layout[:warnings] << "Legs need a plinth height of at least #{NA_LEG_MIN_HEIGHT_MM.round}mm."
                return
            end

            xs = (w < 2 * v[:leg_side_inset] + NA_LEG_MIN_ROW_GAP_MM) ? [w / 2.0] : [v[:leg_side_inset], w - v[:leg_side_inset]]
            xs = [xs[0], w / 2.0, xs[1]] if xs.length == 2 && w > NA_MIDDLE_LEGS_OVER_MM

            y_front = plinth_line ? (-d + setback + v[:plinth_thickness] + NA_LEG_BEHIND_PLINTH_MM) : (-d + v[:leg_back_inset])
            y_back  = -[v[:leg_back_inset], v[:back_inset] + v[:back] + NA_LEG_BEHIND_BACK_MM].max
            ys      = (y_back - y_front >= NA_LEG_MIN_ROW_GAP_MM) ? [y_front, y_back] : [(y_front + y_back) / 2.0]

            layout[:leg_height] = v[:z_base]
            ys.each { |y| xs.each { |x| layout[:legs] << { :x => x, :y => y } } }
        end
        private_class_method :na_build_plinth_and_legs
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Bench (V2.7.12)
# -----------------------------------------------------------------------------
# An open boot room bench, built as one element however many bays it has:
# square legs front and back at each end and at every bay line, one solid
# seat top over the whole length, apron rails under the top, and a lower
# shoe shelf between the front and back legs on rails of its own. No carcass,
# back, fronts, plinth or leg asset; every part is a board in the carcass
# finish. Adam, SK02 Doggy Room, 29-Nov-2026 (Ref 03 "02 Olive lockers"): "We
# are creating the cabinet shown using the Entity Studio Pro plugin. If it's
# not possible with its current tooling to create that design, then update
# the plugin itself and its MCP tools to make it possible to create that
# unit."
#
# Frame: the width is the top's length and the depth its depth. The back
# legs stand on the wall line (y = 0), the front legs BenchTopOverhang_mm
# behind the top's front edge, the end legs BenchTopEndOverhang_mm in from
# its ends. The carcass height (BaseHeight_mm) is the top of the seat.

        # HELPER FUNCTION | The Left Edge of Each Leg Line, Left to Right
        # ------------------------------------------------------------
        # Fewer bays when a bay would be narrower than NA_BENCH_MIN_BAY_MM.
        def self.na_bench_leg_xs(v, layout, ends, leg)
            span = v[:width] - 2 * ends
            bays = [v[:bench_bays], 1].max
            bays -= 1 while bays > 1 && (span - (bays + 1) * leg) / bays < NA_BENCH_MIN_BAY_MM
            layout[:warnings] << "The bench is too short for #{v[:bench_bays]} bays, so it has #{bays}." if bays < v[:bench_bays]
            pitch = (span - leg) / bays
            (0..bays).map { |k| ends + k * pitch }
        end
        private_class_method :na_bench_leg_xs
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Where a Cross Rail Sits on a Leg Line
        # ------------------------------------------------------------
        # Flush with the outside of the end legs; on the others as near the
        # middle as whole 5s allow, so a 25 rail on a 50 leg stays on Adam's
        # 5 mm grid (15 in, not 12.5).
        def self.na_bench_rail_x(x, leg, board, index, count)
            return x if index.zero?
            return x + leg - board if index == count - 1
            x + [[((leg - board) / 2.0 / 5.0).round * 5.0, 0.0].max, leg - board].min
        end
        private_class_method :na_bench_rail_x
        # ---------------------------------------------------------------

        # SUB FUNCTION | Legs, Top, Aprons, Shoe Shelf and Its Rails
        # ------------------------------------------------------------
        def self.na_build_bench(v, layout)
            w     = v[:width]
            d     = v[:depth]
            h     = v[:height]
            b     = v[:board]
            parts = layout[:parts]
            top   = [v[:bench_top_t], h - NA_BENCH_MIN_LEG_HEIGHT_MM].min
            leg   = [v[:bench_leg], d / 2.0].min
            front = [v[:bench_overhang], [d - 2 * leg, 0.0].max].min
            ends  = [v[:bench_end_over], [(w - 2 * leg - NA_BENCH_MIN_BAY_MM) / 2.0, 0.0].max].min
            layout[:warnings] << "The bench is too low for its top, so the top is #{top.round}mm." if top < v[:bench_top_t]

            z_under = h - top                                                  # <-- Underside of the top: the legs' top
            parts << na_box("Bench__Top", "benchTop", 0.0, w, -d, 0.0, z_under, h)
            if w - 2 * ends < 2 * leg + NA_BENCH_MIN_BAY_MM || z_under < NA_BENCH_MIN_LEG_HEIGHT_MM
                layout[:warnings] << "The bench is too small for legs, so it is a top only."
                return
            end

            y_f0 = -d + front                                                  # <-- Front legs' front face
            y_f1 = y_f0 + leg                                                  # <-- Front legs' back face
            y_b0 = -leg                                                        # <-- Back legs' front face
            xs   = na_bench_leg_xs(v, layout, ends, leg)
            xs.each_with_index do |x, k|
                parts << na_box("Bench__Leg__Front__#{na_pad(k + 1)}", "benchLeg", x, x + leg, y_f0, y_f1, 0.0, z_under)
                parts << na_box("Bench__Leg__Back__#{na_pad(k + 1)}",  "benchLeg", x, x + leg, y_b0, 0.0,  0.0, z_under)
            end

            apron = [v[:bench_apron_h], z_under - NA_BENCH_MIN_LEG_HEIGHT_MM].min
            z_low = z_under                                                    # <-- Underside of whatever is under the top
            if apron > 0
                z_low = z_under - apron
                xs.each_cons(2).each_with_index do |(xa, xb), k|
                    parts << na_box("Bench__Apron__Front__#{na_pad(k + 1)}", "benchRail", xa + leg, xb, y_f0, y_f0 + b, z_low, z_under)
                    parts << na_box("Bench__Apron__Back__#{na_pad(k + 1)}",  "benchRail", xa + leg, xb, -b, 0.0, z_low, z_under)
                end
                xs.each_with_index do |x, k|
                    rx = na_bench_rail_x(x, leg, b, k, xs.length)
                    parts << na_box("Bench__Apron__Side__#{na_pad(k + 1)}", "benchRail", rx, rx + b, y_f1, y_b0, z_low, z_under)
                end
            end

            shelf_z = v[:bench_shelf_h]
            return if shelf_z <= 0
            thick = v[:bench_shelf_t]
            if shelf_z > z_low - NA_BENCH_SHELF_CLEAR_MM || shelf_z < thick || y_b0 - y_f1 < NA_SHELF_MIN_GAP_MM
                layout[:warnings] << "The shoe shelf does not fit under the seat, so it is left out."
                return
            end
            parts << na_box("Bench__Shelf", "benchShelf", xs.first, xs.last + leg, y_f1, y_b0, shelf_z - thick, shelf_z)

            rail = [v[:bench_rail_h], shelf_z - thick].min
            return if rail <= 0
            z_r1 = shelf_z - thick
            z_r0 = z_r1 - rail
            xs.each_cons(2).each_with_index do |(xa, xb), k|
                parts << na_box("Bench__ShelfRail__Front__#{na_pad(k + 1)}", "benchRail", xa + leg, xb, y_f1, y_f1 + b, z_r0, z_r1)
                parts << na_box("Bench__ShelfRail__Back__#{na_pad(k + 1)}",  "benchRail", xa + leg, xb, y_b0 - b, y_b0, z_r0, z_r1)
            end
            xs.each_with_index do |x, k|
                rx = na_bench_rail_x(x, leg, b, k, xs.length)
                parts << na_box("Bench__ShelfRail__Side__#{na_pad(k + 1)}", "benchRail", rx, rx + b, y_f1 + b, y_b0 - b, z_r0, z_r1)
            end
        end
        private_class_method :na_build_bench
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Resolve a Configuration Into Its Parts
        # ------------------------------------------------------------
        # @param cfg [Hash] Na__CabinetConfiguration block (string keys)
        # @return [Hash] { :values, :parts, :fronts, :handles, :drawer_boxes,
        #                  :rail, :plinth, :legs, :leg_height, :bounds, :warnings,
        #                  :appliances, :housing }
        #   V2.7.6: :appliances lists a housing's library appliances
        #   ({ :name, :slot, :code, :x0, :y, :z0, :z1 }: the item's origin is
        #   (x0, y, z0) in the unit frame); :housing is its stack or nil.
        def self.na_resolve(cfg)
            v = na_effective(cfg)
            layout = {
                :values             => v,
                :y_back_panel_front => -(v[:back_inset] + v[:back]),
                :parts              => [],
                :fronts             => [],
                :handles            => [],
                :drawer_boxes       => [],
                :appliances         => [],
                :housing            => nil,
                :sections           => [],
                :rail               => nil,
                :rails              => [],
                :plinth             => nil,
                :legs               => [],
                :leg_height         => 0.0,
                :warnings           => []
            }

            if v[:type] == "Base" && v[:layout] == "Bench"                     # <-- V2.7.12: an open frame, nothing else
                na_build_bench(v, layout)
            else
                na_build_carcass(v, layout)
                na_build_fronts(v, layout)
                na_build_shelves(v, layout)
                na_build_drawer_boxes(v, layout)
                na_build_plinth_and_legs(v, layout)
            end
            layout[:parts] = layout[:parts].select { |box| na_box_ok?(box) }

            low = ([v[:z_base]] + layout[:fronts].map { |front| front[:z0] } + layout[:parts].map { |part| part[:z0] }).min   # <-- V2.7.8: a wall unit's doors and downstand run below its base
            layout[:bounds] = {
                :x0 => 0.0,
                :x1 => v[:width],
                :y0 => -(v[:depth] + (layout[:fronts].empty? ? 0.0 : v[:front_standoff] + v[:front_thickness])),
                :y1 => 0.0,
                :z0 => (v[:type] == "Wall") ? low : 0.0,
                :z1 => v[:z_base] + v[:height]
            }
            layout
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end # module Na__LayoutResolver
end # module Na__InteriorCabinetrySystem
end # module Na__AssemblyStudio

# =============================================================================
# END OF FILE
# =============================================================================
