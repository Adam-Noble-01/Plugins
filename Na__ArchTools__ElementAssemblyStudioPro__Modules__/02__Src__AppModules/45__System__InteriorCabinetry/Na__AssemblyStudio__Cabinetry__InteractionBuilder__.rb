# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - INTERIOR CABINETRY SYSTEM - INTERACTION BUILDER
# =============================================================================
#
# FILE       : Na__AssemblyStudio__Cabinetry__InteractionBuilder__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__InteriorCabinetrySystem
# MODULE     : Na__InteractionBuilder
# AUTHOR     : Noble Architecture
# PURPOSE    : Makes a cabinet's doors and drawers openable in TrueVision 3D and
#              ValeVision 3D (V2.7.20). With Openable Fronts on, every door and
#              drawer is built inside its own ADR / MOD / ROT assembly, the door
#              naming contract the web apps' click-to-open engine reads, with
#              its handle (and a drawer's box) moving with it.
# CREATED    : 01-Dec-2026
#
# WHY A FIXTURE, NOT A DOOR
# - Adam, 01-Dec-2026: "interior doors will always open by default when you
#   walk up to them, unless toggled. Fixtures, however, have to be opened.
#   Otherwise, if you went into a room, all the doors would be flapping all
#   over the place." The web apps tell the two apart by the CabinetFixture
#   token in the ADR name (and by the fixtures category the cabinet exports
#   in): a fixture opens only on a press, never as the viewer walks up to it,
#   and a plan never draws it open.
# - Off by default (Na__CabinetConfig__InteractiveFronts false, and a cabinet
#   built before 2.7.20 has no value): such a cabinet builds exactly as before,
#   its fronts in Na__Cabinet__Fronts, handles in Na__Cabinet__Handles and
#   drawer boxes in Na__Cabinet__DrawerBoxes. Only a STORED true turns it on.
#
# THE ASSEMBLY OF ONE MOVING FRONT (inside Na__Cabinet__Fronts)
#   ADR__CabinetFixture__<ACB id>__<front name>       the assembly (identity transform)
#     MOD001__ROT__<signed deg>-Deg__CabinetDoor      a hinged door, or
#     MOD001__MVE__Z+<mm>-mm__CabinetDrawer           a drawer, sliding out
#       Na__Front__<front name>                       the front itself, as FrontBuilder makes it
#       Na__Handle__<front name>                      its handle (HandleBuilder, into the MOD)
#       Na__DrawerBox__NN                             a drawer's box (DrawerBoxBuilder, into the MOD)
#     ROT001__RotationPoint__CabinetDoorHingeCentre   a door's hinge: the group's ORIGIN is the pivot
#     MVE001__MovementPoint__CabinetDrawerTrack       a drawer's travel (informational, as the pocket door's)
#   Fixed fronts (a housing's filler) stay directly in Na__Cabinet__Fronts.
#   The ROT and MVE groups hold red dashed helper lines on the
#   02__DoorHelpers__RotationPivots tag, which the GLB Builder never exports:
#   the empty named group survives, and its position is the pivot.
#
# ANGLES AND AXES (the unit frame: X along the run, front facing -Y, Z up)
# - The hinge is the front face's corner on the hinge side, so the door turns
#   out into the room clear of its neighbour. Seen from above, a left-hinged
#   door turns clockwise (a negative angle) and a right-hinged one
#   anticlockwise (positive). The GLB Builder conjugates Z-up to Y-up, which
#   keeps the sense of a turn, so TrueVision turns about its local +Y by the
#   same signed angle (no InteriorDoor token: the web apps' interior door
#   inversion never applies).
# - A drawer slides out of the front: unit -Y, which the conjugation makes
#   the assembly's local +Z, hence MVE__Z+.
# - Whole degrees and whole millimetres: the web apps' parsers read integers
#   only (/(-?\d+)-Deg/ and /__MVE__([XYZ])([+\-]\d+)-mm/).
#
# COPIES
# - Every copy of a cabinet's definition carries the same ADR names. The web
#   apps (TrueVision 3D v2.190.11, ValeVision 3D v2.99.23) tell copies apart by
#   object, not by name, and the GLB Builder (2.16.5) exports each placement of
#   a definition holding an ADR as its own assembly, never as a shared mesh.
#
# NAMING CONVENTION:
# - All custom identifiers use Na__ or na_ prefix.
#
# =============================================================================

require 'sketchup.rb'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__DebugTools__'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__TagManager__'
require_relative '../02__AppData/Na__AssemblyStudio__AppData__EdgeColourManager__'
require_relative 'Na__AssemblyStudio__Cabinetry__Defaults__'
require_relative 'Na__AssemblyStudio__Cabinetry__GeometryHelpers__'
require_relative 'Na__AssemblyStudio__Cabinetry__FrontBuilder__'

module Na__AssemblyStudio
module Na__InteriorCabinetrySystem
    module Na__InteractionBuilder

# -----------------------------------------------------------------------------
# REGION | Module References and Constants
# -----------------------------------------------------------------------------

        DebugTools        = Na__AssemblyStudio::Na__AppUtils::Na__DebugTools
        TagManager        = Na__AssemblyStudio::Na__AppUtils::Na__TagManager
        EdgeColourManager = Na__AssemblyStudio::Na__AppData::Na__EdgeColourManager
        Defaults          = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__Defaults
        GeometryHelpers   = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__GeometryHelpers
        FrontBuilder      = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__FrontBuilder

        # CONSTANTS | The Three Settings (Na__CabinetConfig__ + the key)
        # ------------------------------------------------------------
        NA_KEY_ENABLED           = "InteractiveFronts".freeze
        NA_KEY_DOOR_ANGLE        = "InteractiveDoorAngle_deg".freeze
        NA_KEY_DRAWER_TRAVEL     = "InteractiveDrawerTravel_mm".freeze
        # ---------------------------------------------------------------

        # CONSTANTS | The Naming Contract the Web Apps Read
        # ------------------------------------------------------------
        NA_FIXTURE_TOKEN         = "CabinetFixture".freeze                      # <-- TrueVision / ValeVision: an ADR carrying it opens on a press only
        NA_ADR_PREFIX            = "ADR__#{NA_FIXTURE_TOKEN}__".freeze
        NA_MOD_DOOR_TAG          = "CabinetDoor".freeze
        NA_MOD_DRAWER_TAG        = "CabinetDrawer".freeze
        NA_ROT_NAME              = "ROT001__RotationPoint__CabinetDoorHingeCentre".freeze
        NA_MVE_NAME              = "MVE001__MovementPoint__CabinetDrawerTrack".freeze
        NA_MOVING_KINDS          = %w[door drawer].freeze                       # <-- Fillers stay put
        # ---------------------------------------------------------------

        # CONSTANTS | Opening and Travel
        # ------------------------------------------------------------
        NA_DOOR_ANGLE_MIN_DEG    = 30
        NA_DOOR_ANGLE_MAX_DEG    = 180
        NA_DOOR_ANGLE_DEFAULT    = 95                                           # <-- Just past square: reads open, and clears a wall beside a run's end infill
        NA_DRAWER_TRAVEL_MAX_MM  = 1000                                         # <-- The dialog slider's and the MCP catalogue's top
        NA_DRAWER_BOX_SHARE      = 0.8                                          # <-- Travel 0 (auto): 80% of the drawer box, 400 on a 500 box
        NA_DRAWER_DEPTH_SHARE    = 0.6                                          # <-- Travel 0 with no box built: 60% of the carcass depth
        NA_TRAVEL_GRID_MM        = 5.0
        # ---------------------------------------------------------------

        # CONSTANTS | The Red Helper Lines (never exported)
        # ------------------------------------------------------------
        NA_HELPER_EDGE_COLOUR    = "MTE201__LineColour__Red".freeze
        NA_HELPER_CROSS_MM       = 25.0
        NA_HELPER_ARC_RADIUS_MM  = 100.0
        NA_HELPER_ARC_SEGMENTS   = 8
        NA_HELPER_HEAD_MM        = 25.0
        NA_HELPER_TRACK_MAX_MM   = 150.0
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Settings
# -----------------------------------------------------------------------------

        # FUNCTION | Is Openable Fronts On (Only a Stored True)
        # ------------------------------------------------------------
        # @param config [Hash] a Na__CabinetConfiguration block (string keys)
        # @return [Boolean]
        def self.na_enabled?(config)
            return false unless config.is_a?(Hash)
            raw = config["#{Defaults::NA_CONFIG_KEY_PREFIX}#{NA_KEY_ENABLED}"]
            raw == true || raw == "true"
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Door Opening Angle, Whole Degrees in Range
        # ------------------------------------------------------------
        def self.na_door_angle_deg(config)
            raw = config.is_a?(Hash) ? config["#{Defaults::NA_CONFIG_KEY_PREFIX}#{NA_KEY_DOOR_ANGLE}"] : nil
            value = Float(raw) rescue nil
            value = NA_DOOR_ANGLE_DEFAULT if value.nil? || !value.finite?
            [[value.round, NA_DOOR_ANGLE_MIN_DEG].max, NA_DOOR_ANGLE_MAX_DEG].min
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Drawer Pull-Out Set by Hand (0 = Auto)
        # ------------------------------------------------------------
        def self.na_drawer_travel_setting_mm(config)
            raw = config.is_a?(Hash) ? config["#{Defaults::NA_CONFIG_KEY_PREFIX}#{NA_KEY_DRAWER_TRAVEL}"] : nil
            value = Float(raw) rescue nil
            return 0 if value.nil? || !value.finite? || value <= 0
            [value.round, NA_DRAWER_TRAVEL_MAX_MM].min
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Plan (Pure: mm and Names, No SketchUp)
# -----------------------------------------------------------------------------

        # FUNCTION | What Moves, and How, for One Resolved Layout
        # ------------------------------------------------------------
        # @param layout     [Hash] Na__LayoutResolver.na_resolve
        # @param config     [Hash] the Na__CabinetConfiguration block
        # @param cabinet_id [String] "ACB070" (names the assemblies)
        # @return [Hash, nil] nil when Openable Fronts is off or nothing moves;
        #   else { :cabinet_id, :door_angle_deg, :parts => [part], :by_front =>
        #   { front name => part }, :warnings => [String] }. A part:
        #   { :front, :kind ("door" | "drawer"), :adr_name, :mod_name,
        #     :marker_name, :hinge, :angle_deg (signed, doors), :travel_mm
        #     (drawers), :pivot_mm [x, y, z] (a door's hinge corner, a drawer's
        #     front centre), :height_mm, :box (drawer box name or nil),
        #     :handle (true when the layout fits it a handle) }
        def self.na_plan(layout, config, cabinet_id)
            return nil unless na_enabled?(config)
            fronts = Array(layout && layout[:fronts])
            moving = fronts.select { |front| NA_MOVING_KINDS.include?(front[:kind].to_s) }
            return nil if moving.empty?

            id       = cabinet_id.to_s.strip.empty? ? "ACB000" : cabinet_id.to_s.strip
            angle    = na_door_angle_deg(config)
            handles  = Array(layout[:handles]).map { |handle| handle[:front] }
            boxes    = na_drawer_box_names(layout)
            warnings = []

            parts = moving.map do |front|
                if front[:kind].to_s == "door"
                    na_door_part(front, id, angle, handles)
                else
                    na_drawer_part(front, id, config, layout, boxes, handles, warnings)
                end
            end

            {
                :cabinet_id     => id,
                :door_angle_deg => angle,
                :parts          => parts,
                :by_front       => parts.each_with_object({}) { |part, map| map[part[:front]] = part },
                :warnings       => warnings
            }
        end
        # ---------------------------------------------------------------

        # FUNCTION | The ADR Name of One Front
        # ------------------------------------------------------------
        def self.na_adr_name(cabinet_id, front_name)
            "#{NA_ADR_PREFIX}#{cabinet_id}__#{front_name}"
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Hinged Door's Part
        # ------------------------------------------------------------
        def self.na_door_part(front, cabinet_id, angle, handles)
            hinge  = front[:hinge].to_s == "Right" ? "Right" : "Left"
            signed = hinge == "Right" ? angle : -angle                          # <-- Clockwise from above on a left hinge: out into the room
            {
                :front       => front[:name],
                :kind        => "door",
                :adr_name    => na_adr_name(cabinet_id, front[:name]),
                :mod_name    => format("MOD001__ROT__%d-Deg__%s", signed, NA_MOD_DOOR_TAG),
                :marker_name => NA_ROT_NAME,
                :hinge       => hinge,
                :angle_deg   => signed,
                :travel_mm   => nil,
                :pivot_mm    => [hinge == "Right" ? front[:x1].to_f : front[:x0].to_f, front[:y0].to_f, front[:z0].to_f],
                :height_mm   => front[:z1].to_f - front[:z0].to_f,
                :width_mm    => front[:x1].to_f - front[:x0].to_f,
                :box         => nil,
                :handle      => handles.include?(front[:name])
            }
        end
        private_class_method :na_door_part
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Drawer's Part
        # ------------------------------------------------------------
        def self.na_drawer_part(front, cabinet_id, config, layout, boxes, handles, warnings)
            box    = boxes[front[:name]]
            length = box ? na_box_length_mm(layout, box) : 0.0
            travel = na_drawer_travel_setting_mm(config)
            if travel.zero?
                share  = length > 0 ? length * NA_DRAWER_BOX_SHARE : layout[:values][:depth].to_f * NA_DRAWER_DEPTH_SHARE
                travel = [(share / NA_TRAVEL_GRID_MM).round * NA_TRAVEL_GRID_MM, NA_TRAVEL_GRID_MM].max.round
            elsif length > 0 && travel > length
                warnings << "#{front[:name].gsub('__', ' ')} pulls out #{travel}mm, more than its #{length.round}mm box: the box will leave the carcass."
            end
            {
                :front       => front[:name],
                :kind        => "drawer",
                :adr_name    => na_adr_name(cabinet_id, front[:name]),
                :mod_name    => format("MOD001__MVE__Z+%d-mm__%s", travel, NA_MOD_DRAWER_TAG),
                :marker_name => NA_MVE_NAME,
                :hinge       => nil,
                :angle_deg   => nil,
                :travel_mm   => travel,
                :pivot_mm    => [(front[:x0].to_f + front[:x1].to_f) / 2.0, front[:y0].to_f, (front[:z0].to_f + front[:z1].to_f) / 2.0],
                :height_mm   => front[:z1].to_f - front[:z0].to_f,
                :width_mm    => front[:x1].to_f - front[:x0].to_f,
                :box         => box,
                :handle      => handles.include?(front[:name])
            }
        end
        private_class_method :na_drawer_part
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Which Drawer Box Sits Behind Which Drawer Front
        # ------------------------------------------------------------
        # The resolver numbers a box by its front's place among the drawer
        # fronts (DrawerBox__01 behind the first) and leaves out a box that
        # will not fit, so a name is only kept when that box was resolved.
        # @return [Hash] { front name => box name }
        def self.na_drawer_box_names(layout)
            resolved = Array(layout[:drawer_boxes]).map { |box| box[:name] }
            map = {}
            Array(layout[:fronts]).select { |front| front[:kind].to_s == "drawer" }.each_with_index do |front, index|
                name = format("DrawerBox__%02d", index + 1)
                map[front[:name]] = name if resolved.include?(name)
            end
            map
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Drawer Box's Length Front to Back (mm)
        # ------------------------------------------------------------
        def self.na_box_length_mm(layout, box_name)
            box   = Array(layout[:drawer_boxes]).find { |entry| entry[:name] == box_name }
            parts = box ? Array(box[:parts]) : []
            return 0.0 if parts.empty?
            parts.map { |part| part[:y1].to_f }.max - parts.map { |part| part[:y0].to_f }.min
        end
        private_class_method :na_box_length_mm
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Building the Fronts
# -----------------------------------------------------------------------------

        # FUNCTION | Build the Fronts Group With Every Moving Front in Its Assembly
        # ------------------------------------------------------------
        # Called by Na__GeometryEngine in place of FrontBuilder.na_build when the
        # plan is not nil. The handles and drawer boxes are built afterwards by
        # their own builders, into the MOD entities this returns.
        # @return [Hash] { :group, :handle_targets => { front name => Entities },
        #                  :box_targets => { box name => Entities },
        #                  :helpers => [Sketchup::Group], :assemblies => Integer }
        def self.na_build_fronts(layout, entities, materials, plan)
            group          = GeometryHelpers.na_add_group(entities, FrontBuilder::NA_GROUP_NAME)
            handle_targets = {}
            box_targets    = {}
            helpers        = []

            Array(layout[:fronts]).each do |front|
                part = plan[:by_front][front[:name]]
                unless part
                    FrontBuilder.na_build_one(front, group.entities, materials) # <-- A filler: fixed, as before
                    next
                end

                adr = GeometryHelpers.na_add_group(group.entities, part[:adr_name])
                mod = GeometryHelpers.na_add_group(adr.entities, part[:mod_name])
                FrontBuilder.na_build_one(front, mod.entities, materials)
                marker = part[:kind] == "door" ? na_add_hinge_marker(adr.entities, part) : na_add_track_marker(adr.entities, part)
                helpers << marker if marker

                handle_targets[part[:front]] = mod.entities
                box_targets[part[:box]]      = mod.entities if part[:box]
            end

            DebugTools.na_debug_geometry("Cabinet #{plan[:cabinet_id]}: #{plan[:parts].length} openable front(s) built for TrueVision")
            { :group => group, :handle_targets => handle_targets, :box_targets => box_targets,
              :helpers => helpers, :assemblies => plan[:parts].length }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Paint the Helper Lines Red Again (After the Board Edge Pass)
        # ------------------------------------------------------------
        # GeometryEngine paints every edge under Na__Cabinet__Fronts dark grey;
        # the hinge and track markers are then turned back to their red.
        def self.na_paint_helpers(built)
            return unless built
            Array(built[:helpers]).each do |helper|
                next unless helper && helper.valid?
                EdgeColourManager.na_apply_edge_colour_to_group(helper, NA_HELPER_EDGE_COLOUR)
            end
        rescue StandardError => e
            DebugTools.na_debug_warn("Openable fronts: helper colour skipped (#{e.message})")
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Hinge and Track Markers
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | The ROT Group: Origin on the Hinge, Red Axis Inside
        # ------------------------------------------------------------
        # The web apps read the ROT node's position as the pivot, so the
        # group's transformation carries the hinge point and every helper line
        # is drawn round its own origin: the vertical axis up the door's height,
        # a cross at each end and an arc with an arrowhead showing the swing.
        def self.na_add_hinge_marker(entities, part)
            group = GeometryHelpers.na_add_group(entities, part[:marker_name])
            x, y, z = part[:pivot_mm]
            group.transform!(Geom::Transformation.translation(Geom::Vector3d.new(GeometryHelpers.na_mm(x), GeometryHelpers.na_mm(y), GeometryHelpers.na_mm(z))))

            helper = group.entities
            height = [part[:height_mm], 1.0].max
            na_helper_line(helper, [0.0, 0.0, 0.0], [0.0, 0.0, height])
            [0.0, height].each do |level|
                na_helper_line(helper, [-NA_HELPER_CROSS_MM, 0.0, level], [NA_HELPER_CROSS_MM, 0.0, level])
                na_helper_line(helper, [0.0, -NA_HELPER_CROSS_MM, level], [0.0, NA_HELPER_CROSS_MM, level])
            end

            # The swing: from the door's closed direction round by the signed angle
            start  = part[:hinge] == "Right" ? Math::PI : 0.0
            sweep  = part[:angle_deg].to_f * Math::PI / 180.0
            radius = [NA_HELPER_ARC_RADIUS_MM, part[:width_mm].to_f * 0.5].min
            level  = height
            points = (0..NA_HELPER_ARC_SEGMENTS).map do |index|
                angle = start + sweep * index / NA_HELPER_ARC_SEGMENTS
                [radius * Math.cos(angle), radius * Math.sin(angle), level]
            end
            points.each_cons(2) { |a, b| na_helper_line(helper, a, b) }
            na_helper_arrowhead(helper, points[-2], points[-1])
            group
        rescue StandardError => e
            DebugTools.na_debug_warn("Openable fronts: hinge marker for #{part[:front]} failed (#{e.message})")
            nil
        end
        private_class_method :na_add_hinge_marker
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The MVE Group: a Red Arrow Out of the Drawer Front
        # ------------------------------------------------------------
        def self.na_add_track_marker(entities, part)
            group = GeometryHelpers.na_add_group(entities, part[:marker_name])
            x, y, z = part[:pivot_mm]
            group.transform!(Geom::Transformation.translation(Geom::Vector3d.new(GeometryHelpers.na_mm(x), GeometryHelpers.na_mm(y), GeometryHelpers.na_mm(z))))

            reach = [[part[:travel_mm].to_f, NA_HELPER_TRACK_MAX_MM].min, 10.0].max
            tail  = [0.0, 0.0, 0.0]
            tip   = [0.0, -reach, 0.0]
            na_helper_line(group.entities, tail, tip)
            na_helper_line(group.entities, [-NA_HELPER_CROSS_MM, 0.0, 0.0], [NA_HELPER_CROSS_MM, 0.0, 0.0])
            na_helper_arrowhead(group.entities, tail, tip)
            group
        rescue StandardError => e
            DebugTools.na_debug_warn("Openable fronts: track marker for #{part[:front]} failed (#{e.message})")
            nil
        end
        private_class_method :na_add_track_marker
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Helper Line on the Door Helper Tag (mm, Group-Local)
        # ------------------------------------------------------------
        def self.na_helper_line(entities, from_mm, to_mm)
            edge = entities.add_line(GeometryHelpers.na_point(*from_mm), GeometryHelpers.na_point(*to_mm))
            TagManager.na_apply_tag_to_entity(edge, :door_helpers) if edge
            edge
        end
        private_class_method :na_helper_line
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A V Arrowhead at the End of a Line (Its Own Plane)
        # ------------------------------------------------------------
        def self.na_helper_arrowhead(entities, from_mm, to_mm)
            dx = to_mm[0] - from_mm[0]
            dy = to_mm[1] - from_mm[1]
            length = Math.sqrt(dx * dx + dy * dy)
            return if length < 1e-6
            ux, uy = dx / length, dy / length
            [1.0, -1.0].each do |side|
                wing = [to_mm[0] + (-ux + side * -uy) * NA_HELPER_HEAD_MM / Math.sqrt(2.0),
                        to_mm[1] + (-uy + side *  ux) * NA_HELPER_HEAD_MM / Math.sqrt(2.0),
                        to_mm[2]]
                na_helper_line(entities, to_mm, wing)
            end
        end
        private_class_method :na_helper_arrowhead
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Reading It Back (the MCP Seam's Interaction Report)
# -----------------------------------------------------------------------------

        # FUNCTION | Every Openable Front Built Into a Cabinet Definition
        # ------------------------------------------------------------
        # @return [Array<Hash>] { :adr, :mod, :marker, :contents => [names] }
        def self.na_find_assemblies(definition)
            return [] unless definition && definition.valid?
            fronts = definition.entities.grep(Sketchup::Group).find { |group| group.name == FrontBuilder::NA_GROUP_NAME }
            return [] unless fronts
            fronts.entities.grep(Sketchup::Group).select { |group| group.name.start_with?(NA_ADR_PREFIX) }.map do |adr|
                children = adr.entities.select { |entity| entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance) }
                mod      = children.find { |child| child.name.to_s.start_with?("MOD") }
                marker   = children.find { |child| child.name.to_s.start_with?("ROT", "MVE") }
                contents = mod ? mod.entities.select { |entity| entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance) }.map { |entity| entity.name.to_s } : []
                { :adr => adr, :mod => mod, :marker => marker, :contents => contents }
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | Check What Was Built Against the Plan
        # ------------------------------------------------------------
        # @param plan  [Hash, nil] na_plan of the cabinet's stored values
        # @param built [Array<Hash>] na_find_assemblies of its definition
        # @return [Hash] { front name => [problem String] } plus :extra =>
        #   [ADR names built that the plan does not hold]
        def self.na_check(plan, built)
            found    = built.each_with_object({}) { |row, map| map[row[:adr].name] = row }
            problems = {}
            Array(plan && plan[:parts]).each do |part|
                list = []
                row  = found[part[:adr_name]]
                if row.nil?
                    list << "no #{part[:adr_name]} in the cabinet: update it (entity_studio_edit update) to build its openable fronts"
                else
                    list << "its MOD group is missing" unless row[:mod]
                    list << "its MOD is #{row[:mod].name}, the plan says #{part[:mod_name]}" if row[:mod] && row[:mod].name != part[:mod_name]
                    list << "its #{part[:marker_name]} is missing" unless row[:marker] && row[:marker].name == part[:marker_name]
                    list << "the front is not inside its MOD" unless row[:contents].include?("#{FrontBuilder::NA_PART_PREFIX}#{part[:front]}")
                    list << "its handle is not inside its MOD" if part[:handle] && !row[:contents].include?("Na__Handle__#{part[:front]}")
                    list << "its drawer box is not inside its MOD" if part[:box] && !row[:contents].include?("Na__#{part[:box]}")
                    if row[:marker] && part[:kind] == "door"
                        origin = row[:marker].transformation.origin
                        want   = GeometryHelpers.na_point(*part[:pivot_mm])
                        list << "its hinge marker is #{(origin.distance(want).to_f * 25.4).round(1)}mm off the hinge" if origin.distance(want).to_f * 25.4 > 0.5
                    end
                end
                problems[part[:front]] = list
            end
            planned = Array(plan && plan[:parts]).map { |part| part[:adr_name] }
            problems[:extra] = found.keys.reject { |name| planned.include?(name) }
            problems
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end # module Na__InteractionBuilder
end # module Na__InteriorCabinetrySystem
end # module Na__AssemblyStudio

# =============================================================================
# END OF FILE
# =============================================================================
