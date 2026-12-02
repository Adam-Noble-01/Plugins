# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - INTERIOR DOOR SYSTEM - POCKET MOVEMENT HELPER
# =============================================================================
#
# FILE       : Na__AssemblyStudio__InteriorDoorSystem__MovementHelper__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__InteriorDoorSystem
# MODULE     : Na__MovementHelper
# AUTHOR     : Noble Architecture
# PURPOSE    : Build the MVE movement-track helper marker group for interior
#              pocket doors (`MVE001__MovementPoint__PocketPanelTrack`),
#              mirroring ExtSlide::Na__MovementPivotBuilder so authors can see
#              the exact linear slide path in SketchUp while TrueVision3D
#              animates the matching `MOD001__MVE__X<signed>-mm__PocketPanel`.
# CREATED    : 01-Dec-2026
#
# DESCRIPTION:
# - Emits a single SketchUp::Group positioned at `origin_point` (closed-state
#   leaf top centre) and named via Na__DoorNamingContract.na_format_mve_marker.
# - Helper geometry drawn in marker-local coordinates:
#     * Linear track line from (0, 0, 0) to (signed_distance_mm, 0, 0).
#     * 50x50 mm XY crosshairs at both origin and destination.
#     * Directional V-arrowhead at destination pointing into the wall pocket.
# - Every edge is tagged `:door_helpers` (`02__DoorHelpers__RotationPivots`,
#   red dashed, excluded from GLB export via `02__` skipRanges) and painted
#   `MTE201__LineColour__Red` via Na__EdgeColourManager.
#
# NAMING CONVENTION:
# - All custom identifiers use Na__ or na_ prefix.
#
# =============================================================================

require 'sketchup.rb'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__DebugTools__'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__TagManager__'
require_relative '../02__AppData/Na__AssemblyStudio__AppData__EdgeColourManager__'
require_relative '../04__GeometryHelpers/Na__AssemblyStudio__DoorNamingContract__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__GeometryHelpers__'

module Na__AssemblyStudio
module Na__InteriorDoorSystem
    module Na__MovementHelper

# -----------------------------------------------------------------------------
# REGION | Module References
# -----------------------------------------------------------------------------

        DebugTools         = Na__AssemblyStudio::Na__AppUtils::Na__DebugTools
        TagManager         = Na__AssemblyStudio::Na__AppUtils::Na__TagManager
        EdgeColourManager  = Na__AssemblyStudio::Na__AppData::Na__EdgeColourManager
        DoorNamingContract = Na__AssemblyStudio::Na__GeometryHelpers::Na__DoorNamingContract
        GeometryHelpers    = Na__AssemblyStudio::Na__InteriorDoorSystem::Na__GeometryHelpers

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module Constants
# -----------------------------------------------------------------------------

        NA_CROSSHAIR_HALF_LENGTH_MM = 25                                        # <-- Half-extent of the 50x50 mm '+'
        NA_ARROW_HEAD_LENGTH_MM     = 25                                        # <-- Length of each arrowhead 'V' edge
        NA_HELPER_EDGE_COLOUR_ID    = DoorNamingContract::NA_HELPER_EDGE_COLOUR_ID

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Build an MVE Movement Track Marker for a Pocket Door Leaf
        # ------------------------------------------------------------
        # @param parent_entities    [Sketchup::Entities] Definition entities
        # @param origin_point       [Geom::Point3d]      Closed-state leaf top (inches)
        # @param mve_index          [Integer]            1-based MVE marker index
        # @param axis               [String]             "X" (local slide axis)
        # @param signed_distance_mm [Integer]            Signed translation magnitude in mm
        # @return [Sketchup::Group, nil]
        def self.na_build_movement_marker(parent_entities, origin_point, mve_index, axis, signed_distance_mm)
            return nil unless parent_entities
            return nil unless origin_point.is_a?(Geom::Point3d)
            return nil if axis.nil? || signed_distance_mm.to_i == 0

            mve_group      = parent_entities.add_group
            mve_group.name = DoorNamingContract.na_format_mve_marker(
                mve_index.to_i,
                DoorNamingContract::NA_MVE_SUFFIX_POCKET
            )
            mve_group.transform!(Geom::Transformation.new(origin_point))

            entities = mve_group.entities
            na_draw_track_line(entities, axis, signed_distance_mm)
            na_draw_crosshair_at_local(entities, 0.0, 0.0, 0.0)
            endpoint_mm = na_resolve_endpoint_mm(axis, signed_distance_mm)
            na_draw_crosshair_at_local(entities, endpoint_mm[0], endpoint_mm[1], endpoint_mm[2])
            na_draw_arrowhead_at_destination(entities, endpoint_mm)

            na_paint_helper_edges_red(mve_group)

            DebugTools.na_debug_geometry(
                "Built pocket MVE marker #{mve_group.name} (axis=#{axis}, d=#{signed_distance_mm.to_i}mm)"
            )
            mve_group
        rescue StandardError => e
            DebugTools.na_debug_error("Na__MovementHelper.na_build_movement_marker failed", e)
            nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Internal Helpers - Geometry
# -----------------------------------------------------------------------------

        def self.na_resolve_endpoint_mm(axis, signed_distance_mm)
            case axis.to_s.upcase
            when "X" then [signed_distance_mm.to_f, 0.0, 0.0]
            when "Y" then [0.0, signed_distance_mm.to_f, 0.0]
            else          [signed_distance_mm.to_f, 0.0, 0.0]
            end
        end
        private_class_method :na_resolve_endpoint_mm

        def self.na_draw_track_line(entities, axis, signed_distance_mm)
            endpoint_mm = na_resolve_endpoint_mm(axis, signed_distance_mm)
            p0   = na_local_point_in(0.0, 0.0, 0.0)
            p1   = na_local_point_in(endpoint_mm[0], endpoint_mm[1], endpoint_mm[2])
            edge = entities.add_line(p0, p1)
            na_apply_helper_tag(edge)
        end
        private_class_method :na_draw_track_line

        def self.na_draw_crosshair_at_local(entities, x_mm, y_mm, z_mm)
            half   = NA_CROSSHAIR_HALF_LENGTH_MM
            x_edge = entities.add_line(
                na_local_point_in(x_mm - half, y_mm,        z_mm),
                na_local_point_in(x_mm + half, y_mm,        z_mm)
            )
            na_apply_helper_tag(x_edge)
            y_edge = entities.add_line(
                na_local_point_in(x_mm,        y_mm - half, z_mm),
                na_local_point_in(x_mm,        y_mm + half, z_mm)
            )
            na_apply_helper_tag(y_edge)
        end
        private_class_method :na_draw_crosshair_at_local

        def self.na_draw_arrowhead_at_destination(entities, endpoint_mm)
            return if endpoint_mm[0] == 0.0 && endpoint_mm[1] == 0.0

            head_mm = NA_ARROW_HEAD_LENGTH_MM
            sign_x  = endpoint_mm[0].zero? ? 0.0 : (endpoint_mm[0] <=> 0).to_f
            sign_y  = endpoint_mm[1].zero? ? 0.0 : (endpoint_mm[1] <=> 0).to_f

            if sign_x.abs > 0.0
                wing_a = na_local_point_in(endpoint_mm[0] - sign_x * head_mm, +head_mm, endpoint_mm[2])
                wing_b = na_local_point_in(endpoint_mm[0] - sign_x * head_mm, -head_mm, endpoint_mm[2])
            else
                wing_a = na_local_point_in(+head_mm, endpoint_mm[1] - sign_y * head_mm, endpoint_mm[2])
                wing_b = na_local_point_in(-head_mm, endpoint_mm[1] - sign_y * head_mm, endpoint_mm[2])
            end

            tip    = na_local_point_in(endpoint_mm[0], endpoint_mm[1], endpoint_mm[2])
            edge_a = entities.add_line(tip, wing_a)
            edge_b = entities.add_line(tip, wing_b)
            na_apply_helper_tag(edge_a)
            na_apply_helper_tag(edge_b)
        end
        private_class_method :na_draw_arrowhead_at_destination

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Internal Helpers - Math + Tagging
# -----------------------------------------------------------------------------

        def self.na_local_point_in(x_mm, y_mm, z_mm)
            Geom::Point3d.new(
                GeometryHelpers.na_mm_to_inch(x_mm),
                GeometryHelpers.na_mm_to_inch(y_mm),
                GeometryHelpers.na_mm_to_inch(z_mm)
            )
        end
        private_class_method :na_local_point_in

        def self.na_apply_helper_tag(edge)
            return unless edge && edge.respond_to?(:layer=)
            TagManager.na_apply_tag_to_entity(edge, :door_helpers)
        end
        private_class_method :na_apply_helper_tag

        def self.na_paint_helper_edges_red(mve_group)
            return unless mve_group && mve_group.respond_to?(:valid?) && mve_group.valid?
            EdgeColourManager.na_apply_edge_colour_to_group(mve_group, NA_HELPER_EDGE_COLOUR_ID)
        end
        private_class_method :na_paint_helper_edges_red

# endregion -------------------------------------------------------------------

    end # module Na__MovementHelper
end # module Na__InteriorDoorSystem
end # module Na__AssemblyStudio

# =============================================================================
# END OF FILE
# =============================================================================
