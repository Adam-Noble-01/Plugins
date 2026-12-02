# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - INTERIOR CABINETRY SYSTEM - GEOMETRY ENGINE
# =============================================================================
#
# FILE       : Na__AssemblyStudio__Cabinetry__GeometryEngine__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__InteriorCabinetrySystem
# MODULE     : Na__GeometryEngine
# AUTHOR     : Noble Architecture
# PURPOSE    : Creates and rebuilds cabinet components: resolves the layout,
#              then calls each builder into the cabinet's own definition.
# CREATED    : 29-Oct-2026
#
# COMPONENT HIERARCHY
#   ACB001__BaseUnit__<name>          ComponentInstance, tag 27__ProposedBuilding__Fixtures
#     Na__Cabinet__Carcass            sides, base, rails / top, back, shelves, rail
#     Na__Cabinet__Fronts             doors and drawer fronts (Flat / Shaker / Recessed)
#     Na__Cabinet__DrawerBoxes        one group of five boards per drawer
#     Na__Cabinet__Plinth             full-width plinth board
#     Na__Cabinet__Legs               leg asset instances, stretched to the plinth
#     Na__Cabinet__Handles            handle asset instances
#     Na__Cabinet__Appliances         V2.7.6 housings: library appliance instances (17_1001 oven ...)
#
# OPENABLE FRONTS (V2.7.20, Na__CabinetConfig__InteractiveFronts true)
#   Every door and drawer is built inside Na__Cabinet__Fronts in its own
#   ADR__CabinetFixture__<id>__<front> > MOD001__... assembly, with its handle
#   and drawer box inside the MOD, so TrueVision 3D and ValeVision 3D can open
#   it on a press (Na__InteractionBuilder). Off, the hierarchy above is
#   exactly as it was.
#
# COORDINATES
# - Everything inside the definition is built in its own frame (the unit
#   frame of Na__LayoutResolver: back-left corner at floor level, X along
#   the run, front facing -Y). The definition is a closed context, so no
#   active-context conversion applies.
# - The insertion transform comes from the caller already in world terms
#   (InputPoint positions, the run measurement) and is passed to
#   active_entities.add_instance as it is; inside an open group SketchUp reads
#   it as world (see the Coordinate Rule), so no edit_transform is applied.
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
require_relative 'Na__AssemblyStudio__Cabinetry__LayoutResolver__'
require_relative 'Na__AssemblyStudio__Cabinetry__CarcassBuilder__'
require_relative 'Na__AssemblyStudio__Cabinetry__FrontBuilder__'
require_relative 'Na__AssemblyStudio__Cabinetry__DrawerBoxBuilder__'
require_relative 'Na__AssemblyStudio__Cabinetry__PlinthLegsBuilder__'
require_relative 'Na__AssemblyStudio__Cabinetry__HandleBuilder__'
require_relative 'Na__AssemblyStudio__Cabinetry__ApplianceBuilder__'
require_relative 'Na__AssemblyStudio__Cabinetry__InteractionBuilder__'
require_relative 'Na__AssemblyStudio__Cabinetry__DataSerializer__'

module Na__AssemblyStudio
module Na__InteriorCabinetrySystem
    module Na__GeometryEngine

# -----------------------------------------------------------------------------
# REGION | Module References
# -----------------------------------------------------------------------------

        DebugTools        = Na__AssemblyStudio::Na__AppUtils::Na__DebugTools
        TagManager        = Na__AssemblyStudio::Na__AppUtils::Na__TagManager
        Defaults          = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__Defaults
        LayoutResolver    = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__LayoutResolver
        CarcassBuilder    = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__CarcassBuilder
        FrontBuilder      = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__FrontBuilder
        DrawerBoxBuilder  = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__DrawerBoxBuilder
        PlinthLegsBuilder = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__PlinthLegsBuilder
        HandleBuilder     = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__HandleBuilder
        ApplianceBuilder  = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__ApplianceBuilder
        InteractionBuilder = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__InteractionBuilder
        DataSerializer    = Na__AssemblyStudio::Na__InteriorCabinetrySystem::Na__DataSerializer

        # V2.7.6: every board's edges are painted (the edge gate: no unpainted
        # edges) in Adam's cabinet edge colour, DarkGrey L40: SK02's cabinets
        # were painted L40 by hand after building (ACB005, 23-Nov-2026). Legs
        # and handles keep their own dark grey; library appliances are left
        # as the library made them.
        NA_BOARD_GROUPS      = %w[Na__Cabinet__Carcass Na__Cabinet__Fronts Na__Cabinet__DrawerBoxes Na__Cabinet__Plinth].freeze
        NA_BOARD_EDGE_COLOUR = "MTE103__LineColour__DarkGrey__L40".freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Create a Cabinet Component and Place One Instance
        # ------------------------------------------------------------
        # @param config     [Hash] Na__CabinetConfiguration block
        # @param cabinet_id [String] ACB id (already allocated)
        # @param transform  [Geom::Transformation] world placement of the
        #                   unit frame (back-left corner at floor level)
        # @return [Sketchup::ComponentInstance, nil]
        def self.na_create_cabinet(config, cabinet_id, transform)
            model = Sketchup.active_model
            return nil unless model

            unit_type  = LayoutResolver.na_effective(config)[:type]
            definition = model.definitions.add(Defaults.na_name_head(cabinet_id, unit_type))
            na_build_into(definition.entities, config, cabinet_id)

            instance = model.active_entities.add_instance(definition, transform)
            TagManager.na_apply_tag_to_entity(instance, :proposed_fixtures)
            DebugTools.na_debug_geometry("Created cabinet #{cabinet_id} (#{unit_type})")
            instance
        rescue StandardError => e
            DebugTools.na_debug_error("Cabinet create failed", e)
            nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | Rebuild an Existing Cabinet in Place
        # ------------------------------------------------------------
        # The instance keeps its position; only its definition is rebuilt.
        # @return [Boolean]
        def self.na_update_cabinet(instance, config)
            return false unless instance && instance.valid?
            definition = instance.definition
            cabinet_id = DataSerializer.na_get_id_from_instance(instance) || definition.name.to_s[/\AACB\d{3}/]
            definition.entities.clear!
            na_build_into(definition.entities, config, cabinet_id)
            DebugTools.na_debug_geometry("Rebuilt cabinet definition #{definition.name}")
            true
        rescue StandardError => e
            DebugTools.na_debug_error("Cabinet rebuild failed", e)
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Cabinet Live Mode Should Rebuild
        # ------------------------------------------------------------
        # The selected cabinet first, else the one last created or loaded.
        def self.na_find_live_update_target(current_instance)
            model = Sketchup.active_model
            return nil unless model
            selected = model.selection.find do |entity|
                entity.is_a?(Sketchup::ComponentInstance) && DataSerializer.na_get_id_from_instance(entity)
            end
            return selected if selected
            (current_instance && current_instance.valid?) ? current_instance : nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Build Pipeline
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Build Every Part of One Cabinet Into Entities
        # ------------------------------------------------------------
        # V2.7.20: with Openable Fronts on, the fronts group is built by
        # Na__InteractionBuilder (each door and drawer in its own ADR / MOD
        # assembly) and the drawer boxes and handles go into those MODs; the
        # cabinet id names the assemblies. Off, nothing here changes.
        # @return [Hash] the resolved layout
        def self.na_build_into(entities, config, cabinet_id = nil)
            layout    = LayoutResolver.na_resolve(config)
            materials = na_resolve_materials(config)
            plan      = InteractionBuilder.na_plan(layout, config, cabinet_id)

            CarcassBuilder.na_build(layout, entities, materials)
            built = plan ? InteractionBuilder.na_build_fronts(layout, entities, materials, plan) : nil
            FrontBuilder.na_build(layout, entities, materials) unless built
            DrawerBoxBuilder.na_build(layout, entities, materials, built && built[:box_targets])
            PlinthLegsBuilder.na_build_plinth(layout, entities, materials)
            PlinthLegsBuilder.na_build_legs(layout, entities, layout[:values][:leg_key], materials)
            HandleBuilder.na_build(layout, entities, layout[:values][:handle_key], materials, built && built[:handle_targets])
            ApplianceBuilder.na_build(layout, entities)                          # <-- V2.7.6: a housing's library appliances
            na_paint_board_edges(entities)                                       # <-- V2.7.6: the edge gate
            InteractionBuilder.na_paint_helpers(built)                           # <-- V2.7.20: the hinge and track markers back to red

            layout[:warnings].each { |warning| DebugTools.na_debug_warn("Cabinet layout: #{warning}") }
            Array(plan && plan[:warnings]).each { |warning| DebugTools.na_debug_warn("Openable fronts: #{warning}") }
            layout
        end
        private_class_method :na_build_into
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Paint the Boards' Edges (V2.7.6)
        # ------------------------------------------------------------
        def self.na_paint_board_edges(entities)
            entities.grep(Sketchup::Group).each do |group|
                next unless NA_BOARD_GROUPS.include?(group.name)
                Na__AssemblyStudio::Na__AppData::Na__EdgeColourManager.na_apply_edge_colour_to_group(group, NA_BOARD_EDGE_COLOUR)
            end
        rescue StandardError => e
            DebugTools.na_debug_warn("Cabinet edge colour skipped: #{e.message}")
        end
        private_class_method :na_paint_board_edges

        # HELPER FUNCTION | Look Up Each Part's Material Through MaterialManager
        # ------------------------------------------------------------
        # nil means the SketchUp default material (MAT001__Default resolves
        # to nil on purpose in MaterialManager).
        def self.na_resolve_materials(config)
            door    = na_material(na_config_text(config, "DoorMaterialId",    Defaults::NA_DEFAULT_DOOR_MATERIAL_ID))
            carcass = na_material(na_config_text(config, "CarcassMaterialId", Defaults::NA_DEFAULT_CARCASS_MATERIAL_ID))
            {
                :door    => door,
                :carcass => carcass,
                :plinth  => (config["#{Defaults::NA_CONFIG_KEY_PREFIX}PlinthMatchesDoors"] == false) ? carcass : door,
                :handle  => na_material(na_config_text(config, "HandleMaterialId", Defaults::NA_DEFAULT_HANDLE_MATERIAL_ID)),
                :leg     => na_material(na_config_text(config, "LegMaterialId",    Defaults::NA_DEFAULT_LEG_MATERIAL_ID)),
                :glass   => na_material(na_config_text(config, "GlassMaterialId",  Defaults::NA_DEFAULT_GLASS_MATERIAL_ID)),
                :mirror  => na_material(na_config_text(config, "MirrorMaterialId", Defaults::NA_DEFAULT_MIRROR_MATERIAL_ID)),
                :rail    => na_material(na_config_text(config, "RailMaterialId",   Defaults::NA_DEFAULT_RAIL_MATERIAL_ID))
            }
        end
        private_class_method :na_resolve_materials
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Material by Id (Nil When Unavailable)
        # ------------------------------------------------------------
        def self.na_material(material_id)
            return nil unless defined?(Na__AssemblyStudio::Na__AppData::Na__MaterialManager)
            Na__AssemblyStudio::Na__AppData::Na__MaterialManager.na_get_material_by_id(material_id)
        rescue StandardError => e
            DebugTools.na_debug_warn("Cabinet material '#{material_id}' unavailable: #{e.message}")
            nil
        end
        private_class_method :na_material
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Text Setting, or Its Fallback When Blank
        # ------------------------------------------------------------
        def self.na_config_text(config, key, fallback)
            value = config["#{Defaults::NA_CONFIG_KEY_PREFIX}#{key}"].to_s.strip
            value.empty? ? fallback : value
        end
        private_class_method :na_config_text
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end # module Na__GeometryEngine
end # module Na__InteriorCabinetrySystem
end # module Na__AssemblyStudio

# =============================================================================
# END OF FILE
# =============================================================================
