# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - INTERIOR DOOR SYSTEM - GEOMETRY ENGINE
# =============================================================================
#
# FILE       : Na__AssemblyStudio__InteriorDoorSystem__GeometryEngine__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__InteriorDoorSystem
# MODULE     : Na__GeometryEngine
# AUTHOR     : Noble Architecture
# PURPOSE    : Orchestrates door creation and update workflows.
# CREATED    : 01-May-2026
#
# DESCRIPTION:
# - High-level orchestration mirroring Na__AssemblyStudio::Na__WindowSystem::Na__GeometryEngine.
# - Public surface:
#     * na_create_door(config, door_id, insertion_frame)
#     * na_update_door(instance, config)
#     * na_find_live_update_target(current_instance)
# - Build pipeline:
#     1. Generate / accept ADR door ID.
#     2. Create ComponentDefinition "<DoorID>__InteriorDoor__".
#     3. Build static parts at definition root: lining (+ optional fuse),
#        front/back architraves, and the single 2D swing arc (shared by
#        the closed and open ADR copies, never duplicated/rotated).
#     4. Compose the closed-state ADR / MOD / ROT assembly inside the
#        definition (panel + handles only).
#     5. Optionally duplicate + rotate to produce the open-state ADR copy.
#     6. Add a single ComponentInstance at the model root; resolve the
#        insertion transform via Na__InsertionFrame which honours the
#        measurement frame > origin-only (model.axes) > active axes
#        priority chain so the door is rotated onto the wall direction.
#     7. Caller runs the DataSerializer save afterwards.
#
# NAMING CONVENTION:
# - All custom identifiers use Na__ or na_ prefix.
#
# =============================================================================

require 'sketchup.rb'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__DebugTools__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__GeometryHelpers__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__GeometryBuilders__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__ArchitraveBuilder__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__FuseLiningParts__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__DoorAssemblyComposer__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__DataSerializer__'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__TagManager__'
require_relative '../02__AppData/Na__AssemblyStudio__AppData__EdgeColourManager__'

module Na__AssemblyStudio
module Na__InteriorDoorSystem
    module Na__GeometryEngine

# -----------------------------------------------------------------------------
# REGION | Module References
# -----------------------------------------------------------------------------

        DebugTools          = Na__AssemblyStudio::Na__AppUtils::Na__DebugTools
        GeometryHelpers     = Na__AssemblyStudio::Na__InteriorDoorSystem::Na__GeometryHelpers
        GeometryBuilders    = Na__AssemblyStudio::Na__InteriorDoorSystem::Na__GeometryBuilders
        ArchitraveBuilder   = Na__AssemblyStudio::Na__InteriorDoorSystem::Na__ArchitraveBuilder
        HandleBuilder3D     = Na__AssemblyStudio::Na__InteriorDoorSystem::Na__HandleBuilder3D
        FuseLiningParts     = Na__AssemblyStudio::Na__InteriorDoorSystem::Na__FuseLiningParts
        DoorAssemblyComposer= Na__AssemblyStudio::Na__InteriorDoorSystem::Na__DoorAssemblyComposer
        DataSerializer      = Na__AssemblyStudio::Na__InteriorDoorSystem::Na__DataSerializer
        TagManager          = Na__AssemblyStudio::Na__AppUtils::Na__TagManager
        EdgeColourManager   = Na__AssemblyStudio::Na__AppData::Na__EdgeColourManager
        InsertionFrame      = Na__AssemblyStudio::Na__GeometryHelpers::Na__InsertionFrame              # <-- Wall-aware insertion transform helper

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API - Create
# -----------------------------------------------------------------------------

        # FUNCTION | Create the Interior Door Geometry
        # ------------------------------------------------------------
        # @param config [Hash] Na__DoorConfiguration block
        # @param door_id [String, nil] Optional pre-generated ADR ID
        # @param insertion_frame [Hash, Geom::Point3d, nil] Measurement frame
        #     (origin + xaxis/yaxis/zaxis), bare origin Point3d, or nil.
        # @return [Sketchup::ComponentInstance, nil] The created instance, or nil on failure
        def self.na_create_door(config, door_id = nil, insertion_frame = nil)
            DebugTools.na_debug_method("GeometryEngine.na_create_door")
            model    = Sketchup.active_model
            return nil unless model

            door_id ||= DataSerializer.na_generate_next_door_id

            begin
                materials             = na_resolve_materials(config)
                definition_name       = "#{door_id}__InteriorDoor__"
                door_def              = model.definitions.add(definition_name)
                door_entities         = door_def.entities

                lining_result         = GeometryBuilders.na_build_lining(config, door_entities, materials[:lining])

                if config["Na__DoorConfig__FuseLining"] != false
                    FuseLiningParts.na_fuse_lining_parts(lining_result[:container])
                end

                ArchitraveBuilder.na_build_architraves(config, door_entities, materials[:architrave])

                unless config["Na__DoorConfig__ShowSwingArc"] == false
                    GeometryBuilders.na_build_swing(config, door_entities)
                end

                closed_assembly       = DoorAssemblyComposer.na_compose_closed_assembly(
                    config, door_entities, materials[:panel], materials[:handle]
                )

                if config["Na__DoorConfig__CreateOpenStateCopy"] != false
                    DoorAssemblyComposer.na_compose_open_state_copy(config, closed_assembly, door_entities)
                end

                na_apply_standard_edge_colours(door_entities, config)

                tag_proposed_doors     = TagManager.na_get_or_create_tag(:proposed_doors)
                instance_transform     = na_resolve_insertion_transform(insertion_frame)
                instance               = model.active_entities.add_instance(door_def, instance_transform)
                instance.name          = definition_name
                instance.layer         = tag_proposed_doors if tag_proposed_doors

                DebugTools.na_debug_geometry("Created door definition: #{definition_name}")
                instance
            rescue => e
                DebugTools.na_debug_error("Error creating door geometry", e)
                nil
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API - Update
# -----------------------------------------------------------------------------

        # FUNCTION | Update an Existing Door's Geometry
        # ------------------------------------------------------------
        # Clears the door's component definition entities and rebuilds
        # them from the supplied configuration. The instance position
        # in the model is preserved.
        #
        # @param instance [Sketchup::ComponentInstance] Existing door instance
        # @param config [Hash] Updated Na__DoorConfiguration block
        # @return [Boolean] True on success
        def self.na_update_door(instance, config)
            DebugTools.na_debug_method("GeometryEngine.na_update_door")
            return false unless instance && instance.valid?

            definition = instance.definition
            return false unless definition

            begin
                definition.entities.clear!

                materials             = na_resolve_materials(config)
                lining_result         = GeometryBuilders.na_build_lining(config, definition.entities, materials[:lining])

                if config["Na__DoorConfig__FuseLining"] != false
                    FuseLiningParts.na_fuse_lining_parts(lining_result[:container])
                end

                ArchitraveBuilder.na_build_architraves(config, definition.entities, materials[:architrave])

                unless config["Na__DoorConfig__ShowSwingArc"] == false
                    GeometryBuilders.na_build_swing(config, definition.entities)
                end

                closed_assembly       = DoorAssemblyComposer.na_compose_closed_assembly(
                    config, definition.entities, materials[:panel], materials[:handle]
                )

                if config["Na__DoorConfig__CreateOpenStateCopy"] != false
                    DoorAssemblyComposer.na_compose_open_state_copy(config, closed_assembly, definition.entities)
                end

                na_apply_standard_edge_colours(definition.entities, config)

                DebugTools.na_debug_geometry("Updated door definition: #{definition.name}")
                true
            rescue => e
                DebugTools.na_debug_error("Error updating door geometry", e)
                false
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | Find a Suitable Live-Update Target Component Instance
        # ------------------------------------------------------------
        # Mirrors the window-side helper. Prefers the currently selected
        # door instance if one exists, then the @last instance the user
        # interacted with (passed in by the caller). Returns nil if
        # nothing suitable can be found.
        #
        # @param current_instance [Sketchup::ComponentInstance, nil]
        # @return [Sketchup::ComponentInstance, nil]
        def self.na_find_live_update_target(current_instance)
            model = Sketchup.active_model
            return nil unless model

            selected = model.selection.find do |entity|
                entity.is_a?(Sketchup::ComponentInstance) && DataSerializer.na_get_door_id_from_instance(entity)
            end
            return selected if selected

            return current_instance if current_instance && current_instance.valid?

            nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Internal Helpers - Material Resolution
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Resolve Materials for Each Door Part
        # ------------------------------------------------------------
        # Looks up Sketchup::Material instances via the existing
        # Na__AssemblyStudio::Na__AppData::Na__MaterialManager (which already
        # talks to the shared Na__DataLib materials library). Returns
        # nil for any material that fails to resolve - the builders
        # treat nil as "use SketchUp default".
        def self.na_resolve_materials(config)
            material_module = na_material_manager
            {
                :lining     => na_lookup_material(material_module, config["Na__DoorConfig__LiningMaterialId"]),
                :panel      => na_lookup_material(material_module, config["Na__DoorConfig__PanelMaterialId"]),
                :architrave => na_lookup_material(material_module, config["Na__DoorConfig__ArchitraveMaterialId"]),
                :handle     => na_lookup_material(material_module, config["Na__DoorConfig__HandleMaterialId"])
            }
        end
        private_class_method :na_resolve_materials
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Look Up Na__AssemblyStudio::Na__AppData::Na__MaterialManager
        # ------------------------------------------------------------
        # Returns nil if the parent module hasn't been loaded (the door
        # tool then runs without per-part materials). This keeps the
        # door tool decoupled from the window tool's load order.
        def self.na_material_manager
            return nil unless defined?(Na__AssemblyStudio::Na__AppData::Na__MaterialManager)
            Na__AssemblyStudio::Na__AppData::Na__MaterialManager
        end
        private_class_method :na_material_manager
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Look Up a Single Material by ID
        # ------------------------------------------------------------
        def self.na_lookup_material(material_module, material_id)
            return nil unless material_module && material_id
            material_module.na_get_material_by_id(material_id)
        rescue => e
            DebugTools.na_debug_warn("Material lookup failed for '#{material_id}': #{e.message}")
            nil
        end
        private_class_method :na_lookup_material
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Paint All Door Solid and Swing Edges From SSOT
        # ------------------------------------------------------------
        # Paints lining, architraves, and door panel solids (plus procedural
        # pocket flush pulls) DarkGrey L40 (matching panel design linework
        # and V2.7.6 cabinetry solids). Hinged 2D swing arcs use MidGrey L60;
        # pocket 2D cavity/slide plan symbols use DarkGrey L40 (MTE103) so
        # every built interior door passes with zero unpainted edges. ROT and
        # MVE helper markers keep their red MTE201 colour untouched.
        def self.na_apply_standard_edge_colours(door_entities, config = nil)
            return unless door_entities

            dark_grey = EdgeColourManager::NA_DEFAULT_DARK_GREY_KEY
            mid_grey  = "MTE104__LineColour__MidGrey__L60"
            is_pocket = config && GeometryHelpers.na_pocket_door?(config)

            door_entities.grep(Sketchup::Group).each do |group|
                next unless group.valid?
                name = group.name.to_s
                if name == "Na__Lining__Container" || name.start_with?("Na__Architrave__")
                    EdgeColourManager.na_apply_edge_colour_to_group(group, dark_grey)
                elsif name == "Na__DoorSwing__2D"
                    EdgeColourManager.na_apply_edge_colour_to_group(group, is_pocket ? dark_grey : mid_grey)
                elsif name.start_with?("MOD")
                    group.entities.grep(Sketchup::Group).each do |part|
                        next unless part.valid?
                        part_name = part.name.to_s
                        if part_name == "Na__DoorPanel__Solid" || part_name.start_with?("Na__DoorHandle__")
                            EdgeColourManager.na_apply_edge_colour_to_group(part, dark_grey)
                        end
                    end
                end
            end
        rescue StandardError => e
            DebugTools.na_debug_warn("Edge colour application on interior door skipped: #{e.message}")
        end
        private_class_method :na_apply_standard_edge_colours
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Internal Helpers - Insertion Transform
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Resolve the Insertion Transformation for a New Door
        # ------------------------------------------------------------
        # Priority order (delegates to InsertionFrame helper):
        #   1. Measurement frame Hash (origin + xaxis/yaxis/zaxis) - the
        #      door is rotated onto the measured wall direction.
        #   2. Bare Point3d - orientation falls back to the model's
        #      active drawing axes so a user-rotated axis is honoured.
        #   3. Nil - returns the active drawing axes transformation
        #      (placement tool fallback).
        #
        # @param insertion_frame [Hash, Geom::Point3d, nil]
        # @return [Geom::Transformation]
        def self.na_resolve_insertion_transform(insertion_frame)
            InsertionFrame.na_resolve_insertion_transform(insertion_frame)
        end
        private_class_method :na_resolve_insertion_transform
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end # module Na__GeometryEngine
end # module Na__InteriorDoorSystem
end # module Na__AssemblyStudio

# =============================================================================
# END OF FILE
# =============================================================================
