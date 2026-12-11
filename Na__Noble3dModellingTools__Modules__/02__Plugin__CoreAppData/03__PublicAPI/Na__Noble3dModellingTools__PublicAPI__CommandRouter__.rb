# =============================================================================
# NA NOBLE3D MODELLING TOOLS - PUBLIC API COMMAND ROUTER
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__PublicAPI__CommandRouter__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__CommandRouter
# PURPOSE    : Route JSON command IDs to module entrypoints
# CREATED    : 2026
#
# CONFIG-FIRST DESIGN NOTE:
# This router maps registry handler keys to module entrypoints only. Tool tabs,
# grouping, labels, command IDs, ordering, and hotkey visibility belong in the
# JSON registry so the UI can evolve without hardcoded Ruby layout.
#
# =============================================================================

module Na__Noble3dModellingTools
    module Na__CommandRouter

# -----------------------------------------------------------------------------
# REGION | Command Execution
# -----------------------------------------------------------------------------

        def self.Na__Noble3dModellingTools__RunCommand(command_id)
            command_entry = Na__ConfigLoader.Na__Noble3dModellingTools__CommandById(command_id)
            return na_result(false, "Unknown command: #{command_id}") unless command_entry

            handler_key = command_entry.fetch('handler_key', '')
            return na_result(false, "Missing handler key for command: #{command_id}") if handler_key.empty?

            handler_proc = na_handler_proc_for_key(handler_key)
            return na_result(false, "No handler registered for key: #{handler_key}") unless handler_proc

            result = handler_proc.call
            na_normalize_result(result, command_entry.fetch('menu_text', command_id))
        rescue => error
            na_result(false, "#{error.class}: #{error.message}")
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Handler Registry
# -----------------------------------------------------------------------------

        def self.na_handler_proc_for_key(handler_key)
            case handler_key
            when 'open_main_dialog'
                proc do
                    Na__DialogManager.Na__Noble3dModellingTools__ShowDialog
                    na_result(true, 'Dialog opened.')
                end

            when 'select_quad_face_rings_shortest'
                proc { Na__SelectQuadFaceRings.Na__SelectQuadFaceRings__Run(:shortest_opposite_edges) }

            when 'select_quad_face_rings_longest'
                proc { Na__SelectQuadFaceRings.Na__SelectQuadFaceRings__Run(:longest_opposite_edges) }

            when 'select_quad_face_rings_largest'
                proc { Na__SelectQuadFaceRings.Na__SelectQuadFaceRings__Run(:largest_face_count) }

            when 'select_similar_filter'
                proc { Na__SelectSimilarFilter.Na__SelectSimilarFilter__Run }

            when 'lattice_maker_prompt'
                proc { Na__LatticeMaker.Na__LatticeMaker__RunWithPrompt }

            when 'lattice_maker_last'
                proc { Na__LatticeMaker.Na__LatticeMaker__RunWithLastValues }

            when 'auto_group_utility'
                proc { Na__AutoGroupUtility.Na__AutoGroupUtility__Run }

            when 'auto_group_face_islands'
                proc { Na__AutoGroupFaceIslands.Na__AutoGroupFaceIslands__Run }

            when 'create_bounding_box'
                proc { Na__CreateBoundingBox.Na__CreateBoundingBox__Run }

            when 'group_component_converter'
                proc { Na__GroupComponentConverter.Na__GroupComponentConverter__Run }

            when 'vegetation_sketcher'
                proc { Na__VegetationSketcher.Na__VegetationSketcher__Run }

            when 'insert_component_in_place'
                proc { Na__InsertComponentInPlace.Na__InsertComponentInPlace__Run }

            when 'selected_hierarchy_tag_reporter'
                proc { Na__SelectedHierarchyTagReporter.Na__SelectedHierarchyTagReporter__Run }

            when 'load_modelling_utility_materials'
                proc { Na__MaterialUtils.Na__MaterialUtils__LoadModelingUtilityMaterials }

            when 'load_truevision_materials_palette'
                proc { Na__MaterialUtils.Na__MaterialUtils__LoadTrueVisionMaterialsPalette }

            when 'load_all_noble_architecture_materials'
                proc { Na__MaterialUtils.Na__MaterialUtils__LoadAllNobleArchitectureMaterials }

            when 'load_all_tags'
                proc { Na__TagUtils.Na__TagUtils__LoadAllTags }

            when 'load_modeling_helper_tags'
                proc { Na__TagUtils.Na__TagUtils__LoadModelingHelperTags }

            when 'load_line_thickness_tags'
                proc { Na__TagUtils.Na__TagUtils__LoadLineThicknessTags }

            when 'load_truevision_minimal_tags'
                proc { Na__TagUtils.Na__TagUtils__LoadTrueVisionMinimalTags }

            when 'load_truevision_all_tags'
                proc { Na__TagUtils.Na__TagUtils__LoadTrueVisionAllTags }

            when 'check_web_status'
                proc { Na__WebStatus.Na__WebStatus__CheckDataLibWebStatus }

            when 'reload_plugin_data'
                proc { Na__ReloadManager.Na__Noble3dModellingTools__ReloadPluginData }

            when 'cull_edges_below_threshold'
                proc { Na__CullEdgesBelowThreshold.Na__CullEdgesBelowThreshold__Run }

            when 'ortho_mirror_tool'
                proc { Na__OrthoMirrorTool.Na__OrthoMirrorTool__Run }

            when 'multiple_offset_tool'
                proc { Na__MultipleOffsetTool.Na__MultipleOffsetTool__Run }

            when 'image_carousel'
                proc { Na__ImageCarousel.Na__ImageCarousel__Run }

            when 'image_viewer_capture_new_markup'                                          # <-- The key Adam binds: a new viewport capture to mark up (0.9.57)
                proc { Na__ImageCarousel.Na__ImageCarousel__CaptureNewMarkup }

            when 'flatten_3d_to_group'
                proc { Na__Flatten3dTo2d.Na__Flatten3dTo2d__RunToGroup }

            when 'flatten_3d_to_silhouette'
                proc { Na__Flatten3dTo2d.Na__Flatten3dTo2d__RunToSilhouette }

            when 'pdf_vector_importer'
                proc { Na__PdfVectorImporter.Na__PdfVectorImporter__Run }

            when 'png_to_linework'
                proc { Na__PngToLinework.Na__PngToLinework__Run }

            when 'face_pattern_generator'
                proc { Na__FacePatternGenerator.Na__FacePatternGenerator__Run }

            when 'open_component_editor'
                proc { Na__ComponentEditorTools.Na__ComponentEditorTools__OpenDialog }

            when 'open_agent_outliner'
                proc { ::Na__AgentOutliner.Na__AgentOutliner__OpenDialog }

            when 'toggle_agent_outliner'                                                    # <-- The key Adam binds: open, or close when open
                proc { ::Na__AgentOutliner.Na__AgentOutliner__ToggleDialog }

            when 'copy_for_agent'                                                           # <-- Right-click menu item and the key Adam binds (0.1.19)
                proc { ::Na__AgentOutliner.Na__AgentOutliner__CopyForAgent }

            when 'untag_specific_in_selection'
                proc { Na__UntagSpecificInSelection.Na__UntagSpecificInSelection__Run }

            when 'material_swap_in_selection'
                proc { Na__MaterialSwapInSelection.Na__MaterialSwapInSelection__Run }

            when 'dimension_utils_tag_dimensions'
                proc { Na__DimensionUtils.Na__DimensionUtils__RunTagDimensions }

            when 'dimension_utils_delete_dimensions'
                proc { Na__DimensionUtils.Na__DimensionUtils__RunDeleteDimensions }

            when 'dimension_utils_tag_text_entities'
                proc { Na__DimensionUtils.Na__DimensionUtils__RunTagTextEntities }

            when 'dimension_utils_delete_text_entities'
                proc { Na__DimensionUtils.Na__DimensionUtils__RunDeleteTextEntities }

            when 'hide_nested_edges'
                proc { Na__NestedEdgeStateTools.Na__NestedEdgeStateTools__RunHideNestedEdges }

            when 'unhide_nested_edges'
                proc { Na__NestedEdgeStateTools.Na__NestedEdgeStateTools__RunUnhideNestedEdges }

            when 'unsmooth_nested_edges'
                proc { Na__NestedEdgeStateTools.Na__NestedEdgeStateTools__RunUnsmoothNestedEdges }

            when 'unsoften_nested_edges'
                proc { Na__NestedEdgeStateTools.Na__NestedEdgeStateTools__RunUnsoftenNestedEdges }

            when 'scene_image_exporter'
                proc { Na__SceneImageExporter.Na__SceneImageExporter__Run }

            when 'scene_data_transfer'
                proc { Na__SceneDataTransfer.Na__SceneDataTransfer__Run }

            when 'scene_data_transfer_capture'
                proc { Na__SceneDataTransfer.Na__SceneDataTransfer__CaptureActiveModel }

            when 'paint_deep_nested_faces'
                proc { Na__PaintDeepNestedFaces.Na__PaintDeepNestedFaces__Run }

            when 'paint_deep_nested_faces_repeat'
                proc { Na__PaintDeepNestedFaces.Na__PaintDeepNestedFaces__RunWithSavedSettings }

            when 'mega_explode'
                proc { Na__MegaExplode.Na__MegaExplode__Run }

            when 'orient_faces_toward_camera'
                proc { Na__OrientFacesTowardCamera.Na__OrientFacesTowardCamera__Run }

            when 'to_scale_ortho_texture_maker'
                proc { Na__ToScaleOrthoTextureMaker.Na__ToScaleOrthoTextureMaker__Run }

            when 'textured_plane_to_image'
                proc { Na__TexturedPlaneToImage.Na__TexturedPlaneToImage__Run }

            when 'pattern_texture_baker'
                proc { Na__PatternTextureBaker.Na__PatternTextureBaker__Run }

            when 'pattern_texture_bake_selected'
                proc { Na__PatternTextureBaker.Na__PatternTextureBaker__RunBakeSelected }

            when 'pattern_texture_unbake_selected'
                proc { Na__PatternTextureBaker.Na__PatternTextureBaker__RunUnbakeSelected }

            else
                nil
            end
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Result Helpers
# -----------------------------------------------------------------------------

        def self.na_normalize_result(result, default_message)
            return result if result.is_a?(Hash) && result.key?(:success) && result.key?(:message)
            return na_result(result, default_message) if result == true || result == false
            return na_result(true, default_message) if !result.nil?

            na_result(false, "#{default_message} failed.")
        end

        def self.na_result(success_flag, message_text)
            {
                success: !!success_flag,
                message: message_text.to_s
            }
        end

# endregion -------------------------------------------------------------------

    end # module Na__CommandRouter
end # module Na__Noble3dModellingTools

# =============================================================================
# END OF FILE
# =============================================================================
