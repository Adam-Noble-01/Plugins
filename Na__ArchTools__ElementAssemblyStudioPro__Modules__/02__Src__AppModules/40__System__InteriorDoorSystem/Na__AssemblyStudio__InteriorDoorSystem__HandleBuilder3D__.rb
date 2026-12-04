# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - INTERIOR DOOR SYSTEM - 3D HANDLE BUILDER
# =============================================================================
#
# FILE       : Na__AssemblyStudio__InteriorDoorSystem__HandleBuilder3D__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__InteriorDoorSystem
# MODULE     : Na__HandleBuilder3D
# AUTHOR     : Noble Architecture
# PURPOSE    : Loads a unified handle asset JSON (2D + 3D + metadata) and
#              instantiates the 3D mesh on both faces of the door panel.
# CREATED    : 01-May-2026
#
# DESCRIPTION:
# - Reads the 3D handle mesh from the Na__Asset__Mesh3D block of a
#   unified handle asset JSON loaded via Na__AssetLibrary.
# - Builds a SketchUp ComponentDefinition for the handle once per asset
#   key per session (cached in @na_handle_def_cache) and reuses it for
#   both the interior and exterior instances.
# - The asset is authored lying on its back (Z+ = front face) so this
#   module applies a three-step lay-back rotation (Z axis -90 deg, then
#   X axis -90 deg, then another X axis -90 deg, all around the
#   00__OriginPoint reference) to stand the handle up with the lever
#   pointing out of the door panel's interior face.
# - Reads RH/LH offsets and ScaleX from the asset metadata's
#   Na__PanelPlacement__RightHand / Na__PanelPlacement__LeftHand blocks
#   so a single asset works for either hand of door.
# - Handle instances are added to the entities collection passed in
#   (typically the door's MOD movable group) and tagged :door_handle.
#
# NAMING CONVENTION:
# - All custom identifiers use Na__ or na_ prefix.
#
# =============================================================================

require 'sketchup.rb'
require 'json'
require 'set'
require 'digest'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__DebugTools__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__GeometryHelpers__'
require_relative 'Na__AssemblyStudio__InteriorDoorSystem__AssetLibrary__'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__TagManager__'
require_relative '../02__AppData/Na__AssemblyStudio__AppData__EdgeColourManager__'

module Na__AssemblyStudio
module Na__InteriorDoorSystem
    module Na__HandleBuilder3D

# -----------------------------------------------------------------------------
# REGION | Module References
# -----------------------------------------------------------------------------

        DebugTools      = Na__AssemblyStudio::Na__AppUtils::Na__DebugTools
        GeometryHelpers = Na__AssemblyStudio::Na__InteriorDoorSystem::Na__GeometryHelpers
        AssetLibrary    = Na__AssemblyStudio::Na__InteriorDoorSystem::Na__AssetLibrary
        TagManager      = Na__AssemblyStudio::Na__AppUtils::Na__TagManager
        EdgeColourManager = Na__AssemblyStudio::Na__AppData::Na__EdgeColourManager

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module Variables (Cache)
# -----------------------------------------------------------------------------

        @na_handle_def_cache = {}                                              # <-- "AssetKey|MaterialName" -> Sketchup::ComponentDefinition
        NA_HANDLE_DEF_SIGNATURE_DICT = "Na__InteriorDoor__HandleBuilder3D".freeze
        NA_HANDLE_DEF_SIGNATURE_KEY  = "Na__MeshSignature".freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Build Both Interior and Exterior Handle Instances
        # ------------------------------------------------------------
        # @param config [Hash] Door configuration block
        # @param entities [Sketchup::Entities] Target entities (e.g. MOD group)
        # @param material [Sketchup::Material, nil] Optional handle material
        # @param leaf [Hash, nil] Optional leaf descriptor
        #   (GeometryHelpers.na_compute_leaves). When supplied the handle is
        #   placed on that leaf's latch (meeting) edge; when nil it falls
        #   back to the single-door full-width latch edge.
        # @return [Hash] { :interior => ComponentInstance, :exterior => ComponentInstance }
        def self.na_build_handles(config, entities, material = nil, leaf = nil)
            if GeometryHelpers.na_pocket_door?(config)
                pull_style = (config["Na__DoorConfig__PocketPullStyle"] || "FlushRecessed").to_s
                return { :interior => nil, :exterior => nil } if pull_style.downcase == "none"
                if pull_style.downcase != "assethandle"
                    return na_build_pocket_flush_pulls(config, entities, material, leaf)
                end
            end

            asset_key = na_resolve_handle_asset_key(config)
            asset     = AssetLibrary.na_load_handle_asset(asset_key)

            unless asset
                DebugTools.na_debug_warn("Handle asset '#{asset_key}' could not be loaded - skipping handles")
                return { :interior => nil, :exterior => nil }
            end

            validation = na_validate_handle_asset_for_3d(asset_key, asset)
            unless validation[:valid]
                DebugTools.na_debug_warn("Handle asset '#{asset_key}' failed 3D contract validation - skipping handles")
                return { :interior => nil, :exterior => nil }
            end

            handle_def = na_get_or_build_handle_definition(asset_key, validation[:mesh_block], material)
            return { :interior => nil, :exterior => nil } unless handle_def

            interior_inst = na_place_handle_instance(entities, handle_def, asset, config, :interior, material, leaf)
            exterior_inst = na_place_handle_instance(entities, handle_def, asset, config, :exterior, material, leaf)
            na_apply_standard_dark_grey_edge_colour(interior_inst || exterior_inst)
            na_apply_asset_edge_colours(handle_def, validation[:mesh_block])

            { :interior => interior_inst, :exterior => exterior_inst }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Clear the In-Memory Definition Cache (Developer Reload)
        # ------------------------------------------------------------
        def self.na_clear_definition_cache
            @na_handle_def_cache = {}
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Internal Helpers - Procedural Pocket Door Flush Pulls (Manifold Solids)
# -----------------------------------------------------------------------------

        # CONSTANTS | Pocket Door Flush Face Pull & Leading-Edge Finger Pull (mm)
        # ------------------------------------------------------------
        NA_POCKET_PULL_FACE_WIDTH_MM   = 38.0                                  # <-- Face escutcheon width (X)
        NA_POCKET_PULL_FACE_HEIGHT_MM  = 120.0                                 # <-- Face escutcheon height (Z)
        NA_POCKET_PULL_FACE_BEZEL_MM   = 7.0                                   # <-- Outer rim border around finger recess
        NA_POCKET_PULL_FACE_PROUD_MM   = 2.5                                   # <-- Max projection off leaf face (clears 5mm pocket slot)
        NA_POCKET_PULL_FACE_RECESS_MM  = 1.5                                   # <-- Finger recess depth inside escutcheon
        NA_POCKET_PULL_INSET_X_MM      = 60.0                                  # <-- Centre inset from leading strike edge of leaf

        NA_POCKET_EDGE_PULL_WIDTH_MM   = 16.0                                  # <-- Edge finger pull width (Y, centred on leaf thickness)
        NA_POCKET_EDGE_PULL_HEIGHT_MM  = 90.0                                  # <-- Edge finger pull height (Z)
        NA_POCKET_EDGE_PULL_BEZEL_MM   = 3.5                                   # <-- Edge pull outer rim border
        NA_POCKET_EDGE_PULL_PROUD_MM   = 1.5                                   # <-- Sits inside 2mm strike gap (0.5mm clear of strike jamb)
        NA_POCKET_EDGE_PULL_RECESS_MM  = 0.8                                   # <-- Edge finger slot depth
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Build Flush Recessed Face Pulls + Leading-Edge Pull
        # ------------------------------------------------------------
        # Builds three watertight 14-face manifold solids (front face, back
        # face, and leading vertical edge) sitting strictly flush on the leaf
        # surfaces with zero overlap against the panel solid or lining jambs.
        # Paints every face front and back so TrueVision GLB export resolves
        # the chosen metal finish directly, and paints edges MTE103 dark grey.
        def self.na_build_pocket_flush_pulls(config, entities, material, leaf)
            opening_w_mm   = config["Na__DoorConfig__OpeningWidth_mm"].to_f
            opening_h_mm   = config["Na__DoorConfig__OpeningHeight_mm"].to_f
            lining_t_mm    = config["Na__DoorConfig__LiningThickness_mm"].to_f
            panel_t_mm     = config["Na__DoorConfig__PanelThickness_mm"].to_f
            floor_clear_mm = config["Na__DoorConfig__PanelFloorClearance_mm"].to_f
            handle_h_mm    = config["Na__DoorConfig__HandleHeight_mm"].to_f
            handle_h_mm    = 900.0 if handle_h_mm <= 0.0

            leaf_w_mm      = leaf ? leaf[:leaf_w_mm].to_f : (opening_w_mm - 2.0 * lining_t_mm)
            origin_x_mm    = leaf ? leaf[:origin_x_mm].to_f : lining_t_mm
            slide_dir      = (leaf && leaf[:slide_direction]) ? leaf[:slide_direction].to_s.downcase : GeometryHelpers.na_pocket_slide_direction(config)
            panel_h_mm     = (opening_h_mm - lining_t_mm) - floor_clear_mm
            return { :interior => nil, :exterior => nil } if leaf_w_mm <= 0.0 || panel_h_mm <= 0.0

            # Clamp pull height cleanly inside panel vertical bounds
            min_z_mm       = floor_clear_mm + (NA_POCKET_PULL_FACE_HEIGHT_MM / 2.0) + 10.0
            max_z_mm       = floor_clear_mm + panel_h_mm - (NA_POCKET_PULL_FACE_HEIGHT_MM / 2.0) - 10.0
            pull_z_mm      = [[handle_h_mm, min_z_mm].max, max_z_mm].min

            # Leading (strike) edge is opposite the pocket slide direction
            if slide_dir == "left"
                lead_x_mm    = origin_x_mm + leaf_w_mm
                pull_x_mm    = lead_x_mm - NA_POCKET_PULL_INSET_X_MM
                edge_normal  = [1.0, 0.0, 0.0]
            else
                lead_x_mm    = origin_x_mm
                pull_x_mm    = lead_x_mm + NA_POCKET_PULL_INSET_X_MM
                edge_normal  = [-1.0, 0.0, 0.0]
            end

            slot           = GeometryHelpers.na_pocket_slot_geometry_mm(config)
            panel_y0_mm    = slot[:panel_y0_mm]
            panel_y1_mm    = slot[:panel_y1_mm]
            panel_yc_mm    = (panel_y0_mm + panel_y1_mm) / 2.0
            face_proud_mm  = [NA_POCKET_PULL_FACE_PROUD_MM, [slot[:slot_clearance_mm] - 1.0, 1.5].max].min
            face_recess_mm = [NA_POCKET_PULL_FACE_RECESS_MM, face_proud_mm * 0.6].min

            front_pull = na_create_recessed_pull_solid(
                entities,
                "Na__DoorHandle__Front",
                [pull_x_mm, panel_y0_mm, pull_z_mm],
                [1.0, 0.0, 0.0], [0.0, 0.0, 1.0], [0.0, -1.0, 0.0],
                NA_POCKET_PULL_FACE_WIDTH_MM, NA_POCKET_PULL_FACE_HEIGHT_MM,
                NA_POCKET_PULL_FACE_BEZEL_MM, face_proud_mm, face_recess_mm,
                material
            )
            back_pull = na_create_recessed_pull_solid(
                entities,
                "Na__DoorHandle__Back",
                [pull_x_mm, panel_y1_mm, pull_z_mm],
                [1.0, 0.0, 0.0], [0.0, 0.0, 1.0], [0.0, 1.0, 0.0],
                NA_POCKET_PULL_FACE_WIDTH_MM, NA_POCKET_PULL_FACE_HEIGHT_MM,
                NA_POCKET_PULL_FACE_BEZEL_MM, face_proud_mm, face_recess_mm,
                material
            )

            edge_w_mm = [NA_POCKET_EDGE_PULL_WIDTH_MM, [panel_t_mm - 10.0, 8.0].max].min
            edge_pull = na_create_recessed_pull_solid(
                entities,
                "Na__DoorHandle__EdgePull",
                [lead_x_mm, panel_yc_mm, pull_z_mm],
                [0.0, 1.0, 0.0], [0.0, 0.0, 1.0], edge_normal,
                edge_w_mm, NA_POCKET_EDGE_PULL_HEIGHT_MM,
                NA_POCKET_EDGE_PULL_BEZEL_MM, NA_POCKET_EDGE_PULL_PROUD_MM, NA_POCKET_EDGE_PULL_RECESS_MM,
                material
            )

            { :interior => back_pull, :exterior => front_pull, :edge => edge_pull }
        end
        private_class_method :na_build_pocket_flush_pulls
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Build a Single 14-Face Watertight Recessed Pull Solid
        # ------------------------------------------------------------
        # Constructs an exact closed B-rep (16 vertices, 28 edges, 14 faces,
        # every edge shared by exactly 2 faces) in an orthonormal right-handed
        # frame (u_vec, v_vec, n_vec) anchored flush at origin_mm. The 4
        # coplanar bezel mitre edges are softened + hidden so the outer rim
        # reads cleanly without diagonal facet creases.
        def self.na_create_recessed_pull_solid(entities, group_name, origin_mm, u_vec, v_vec, n_vec,
                                               width_mm, height_mm, bezel_mm, proud_mm, recess_mm, material)
            return nil if width_mm <= (2.0 * bezel_mm + 1.0) || height_mm <= (2.0 * bezel_mm + 1.0)
            return nil if proud_mm <= 0.5 || recess_mm <= 0.1 || recess_mm >= proud_mm

            # Enforce right-handed (u x v) . n > 0 so face windings are strictly outward
            cross_n = (u_vec[1] * v_vec[2] - u_vec[2] * v_vec[1]) * n_vec[0] +
                      (u_vec[2] * v_vec[0] - u_vec[0] * v_vec[2]) * n_vec[1] +
                      (u_vec[0] * v_vec[1] - u_vec[1] * v_vec[0]) * n_vec[2]
            u_use   = cross_n < 0.0 ? [-u_vec[0], -u_vec[1], -u_vec[2]] : u_vec

            pt = lambda do |u, v, n|
                x_mm = origin_mm[0] + u * u_use[0] + v * v_vec[0] + n * n_vec[0]
                y_mm = origin_mm[1] + u * u_use[1] + v * v_vec[1] + n * n_vec[1]
                z_mm = origin_mm[2] + u * u_use[2] + v * v_vec[2] + n * n_vec[2]
                Geom::Point3d.new(
                    GeometryHelpers.na_mm_to_inch(x_mm),
                    GeometryHelpers.na_mm_to_inch(y_mm),
                    GeometryHelpers.na_mm_to_inch(z_mm)
                )
            end

            hw = width_mm / 2.0
            hh = height_mm / 2.0
            iw = hw - bezel_mm
            ih = hh - bezel_mm
            d  = proud_mm
            r  = proud_mm - recess_mm

            b0 = pt.call(-hw, -hh, 0.0); b1 = pt.call( hw, -hh, 0.0)
            b2 = pt.call( hw,  hh, 0.0); b3 = pt.call(-hw,  hh, 0.0)
            f0 = pt.call(-hw, -hh, d);   f1 = pt.call( hw, -hh, d)
            f2 = pt.call( hw,  hh, d);   f3 = pt.call(-hw,  hh, d)
            i0 = pt.call(-iw, -ih, d);   i1 = pt.call( iw, -ih, d)
            i2 = pt.call( iw,  ih, d);   i3 = pt.call(-iw,  ih, d)
            w0 = pt.call(-iw, -ih, r);   w1 = pt.call( iw, -ih, r)
            w2 = pt.call( iw,  ih, r);   w3 = pt.call(-iw,  ih, r)

            group      = entities.add_group
            group.name = group_name
            gents      = group.entities

            loops = [
                [b0, b3, b2, b1],                                              # <-- Back face (-n)
                [b0, b1, f1, f0], [b1, b2, f2, f1],                            # <-- Outer rim sides
                [b2, b3, f3, f2], [b3, b0, f0, f3],
                [f0, f1, i1, i0], [f1, f2, i2, i1],                            # <-- Front bezel rim (+n)
                [f2, f3, i3, i2], [f3, f0, i0, i3],
                [i0, i1, w1, w0], [i1, i2, w2, w1],                            # <-- Recess inner walls
                [i2, i3, w3, w2], [i3, i0, w0, w3],
                [w0, w1, w2, w3]                                               # <-- Recess well floor (+n)
            ]

            faces = loops.map { |verts| gents.add_face(verts) }.compact
            if material
                faces.each do |face|                                           # <-- V2.7.21: faces only, the group stays nil
                    next unless face.valid?
                    face.material      = material
                    face.back_material = material
                end
            end

            # Soften the 4 coplanar bezel corner mitre edges so the rim reads cleanly
            mitre_keys = [
                na_edge_position_key(f0, i0),
                na_edge_position_key(f1, i1),
                na_edge_position_key(f2, i2),
                na_edge_position_key(f3, i3)
            ]
            gents.grep(Sketchup::Edge).each do |edge|
                next unless edge.valid?
                if mitre_keys.include?(na_edge_position_key(edge.start.position, edge.end.position))
                    edge.soft   = true
                    edge.smooth = true
                    edge.hidden = true
                end
            end

            TagManager.na_apply_tag_to_entity(group, :door_handle)
            EdgeColourManager.na_apply_edge_colour_to_group(group, EdgeColourManager::NA_DEFAULT_DARK_GREY_KEY)
            group
        end
        private_class_method :na_create_recessed_pull_solid
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Internal Helpers - Definition Builder
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Resolve Handle Asset Key with Safe Default
        # ------------------------------------------------------------
        def self.na_resolve_handle_asset_key(config)
            candidate = config && config["Na__DoorConfig__HandleAssetKey"]
            key = candidate.to_s.strip
            return key unless key.empty?

            if AssetLibrary.const_defined?(:NA_DEFAULT_HANDLE_KEY)
                AssetLibrary::NA_DEFAULT_HANDLE_KEY.to_s
            else
                "Na__InteriorDoor__Handle__Default"
            end
        end
        private_class_method :na_resolve_handle_asset_key
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Validate Handle Asset Mesh Contract
        # ------------------------------------------------------------
        # Performs strict contract checks so malformed JSON fails loudly
        # before any SketchUp geometry mutation begins.
        def self.na_validate_handle_asset_for_3d(asset_key, asset)
            unless asset.is_a?(Hash)
                DebugTools.na_debug_warn("Handle asset '#{asset_key}' is not a JSON object")
                return { :valid => false, :mesh_block => nil }
            end

            mesh_block = asset["Na__Asset__Mesh3D"]
            unless mesh_block.is_a?(Hash)
                DebugTools.na_debug_warn("Handle asset '#{asset_key}' missing Hash block 'Na__Asset__Mesh3D'")
                return { :valid => false, :mesh_block => nil }
            end

            vertices = mesh_block["Na__Geometry__Vertices"]
            faces    = mesh_block["Na__Geometry__Faces"]
            unless vertices.is_a?(Array) && !vertices.empty?
                DebugTools.na_debug_warn("Handle asset '#{asset_key}' has no valid 'Na__Geometry__Vertices' array")
                return { :valid => false, :mesh_block => nil }
            end
            unless faces.is_a?(Array) && !faces.empty?
                DebugTools.na_debug_warn("Handle asset '#{asset_key}' has no valid 'Na__Geometry__Faces' array")
                return { :valid => false, :mesh_block => nil }
            end

            valid, reason = na_validate_vertex_records(vertices)
            unless valid
                DebugTools.na_debug_warn("Handle asset '#{asset_key}' vertex contract error: #{reason}")
                return { :valid => false, :mesh_block => nil }
            end

            valid, reason = na_validate_face_records(faces)
            unless valid
                DebugTools.na_debug_warn("Handle asset '#{asset_key}' face contract error: #{reason}")
                return { :valid => false, :mesh_block => nil }
            end

            valid, reason = na_validate_face_vertex_references(vertices, faces)
            unless valid
                DebugTools.na_debug_warn("Handle asset '#{asset_key}' face->vertex reference error: #{reason}")
                return { :valid => false, :mesh_block => nil }
            end

            { :valid => true, :mesh_block => mesh_block }
        end
        private_class_method :na_validate_handle_asset_for_3d
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Validate Vertex Records
        # ------------------------------------------------------------
        def self.na_validate_vertex_records(vertices)
            vertices.each_with_index do |record, index|
                return [false, "record #{index} is not an object"] unless record.is_a?(Hash)
                return [false, "record #{index} missing VertexId"] if record["VertexId"].to_s.strip.empty?

                %w[PosX_mm PosY_mm PosZ_mm].each do |field_name|
                    return [false, "record #{index} missing #{field_name}"] unless record.key?(field_name)
                    return [false, "record #{index} invalid #{field_name} value"] unless na_numeric_value?(record[field_name])
                end
            end
            [true, nil]
        end
        private_class_method :na_validate_vertex_records
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Validate Face Records
        # ------------------------------------------------------------
        def self.na_validate_face_records(faces)
            faces.each_with_index do |record, index|
                return [false, "record #{index} is not an object"] unless record.is_a?(Hash)
                loop_ids = record["OuterLoop_VertexIds"]
                return [false, "record #{index} missing OuterLoop_VertexIds"] unless loop_ids.is_a?(Array)
                return [false, "record #{index} needs at least 3 OuterLoop_VertexIds"] if loop_ids.length < 3
                return [false, "record #{index} has blank vertex id"] if loop_ids.any? { |value| value.to_s.strip.empty? }
            end
            [true, nil]
        end
        private_class_method :na_validate_face_records
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Validate Face Vertex ID References
        # ------------------------------------------------------------
        def self.na_validate_face_vertex_references(vertices, faces)
            vertex_ids = vertices.map { |record| record["VertexId"].to_s }.to_set
            faces.each_with_index do |record, index|
                loop_ids = record["OuterLoop_VertexIds"] || []
                loop_ids.each do |vertex_id|
                    return [false, "record #{index} references unknown VertexId '#{vertex_id}'"] unless vertex_ids.include?(vertex_id.to_s)
                end
            end
            [true, nil]
        end
        private_class_method :na_validate_face_vertex_references
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Numeric Coercion Guard
        # ------------------------------------------------------------
        def self.na_numeric_value?(value)
            Float(value)
            true
        rescue StandardError
            false
        end
        private_class_method :na_numeric_value?
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Get or Build the Handle ComponentDefinition
        # ------------------------------------------------------------
        # Returns a cached definition if one was built earlier in the
        # session. Otherwise builds a fresh definition from the asset's
        # Na__Asset__Mesh3D block and caches it.
        #
        # V2.7.21: one shared definition per (asset, finish), with the finish
        # painted on the FACES (front and back), never on the instance. The
        # GLB Builder reads face materials only (Adam, 04-Dec-2026: "FACES,
        # ALWAYS FACES NEVER INSTANCE"); the cabinet handles did the same in
        # 2.7.18. A nil material keeps the plain name and plain faces.
        def self.na_get_or_build_handle_definition(asset_key, mesh_block, material = nil)
            mat_name       = (material && material.respond_to?(:name)) ? material.name.to_s : ""
            cache_key      = "#{asset_key}|#{mat_name}"
            mesh_signature = na_build_mesh_signature(mesh_block, mat_name)
            cached = @na_handle_def_cache[cache_key]
            if cached && cached.valid?
                if na_definition_has_mesh_faces?(cached) && na_definition_matches_mesh_signature?(cached, mesh_signature)
                    return cached
                end
                DebugTools.na_debug_warn("Handle definition cache for '#{cache_key}' is stale or empty - rebuilding from JSON mesh")
                @na_handle_def_cache.delete(cache_key)
            end

            model       = Sketchup.active_model
            return nil unless model

            def_name    = mat_name.empty? ? "Na__InteriorDoor__Handle__#{asset_key}" : "Na__InteriorDoor__Handle__#{asset_key}__#{mat_name}"
            existing    = model.definitions[def_name]
            if existing && existing.valid? &&
               na_definition_has_mesh_faces?(existing) &&
               na_definition_matches_mesh_signature?(existing, mesh_signature)
                @na_handle_def_cache[cache_key] = existing
                return existing
            end

            definition = if existing && existing.valid?
                             existing
                         else
                             model.definitions.add(def_name)
                         end
            definition.entities.clear!

            built_faces = na_build_mesh_into_definition(definition, mesh_block)
            if built_faces <= 0
                DebugTools.na_debug_warn("Handle definition '#{def_name}' built zero faces - skipping handle instances")
                return nil
            end

            applied_edges = na_apply_edge_flags_to_definition(definition, mesh_block)
            na_paint_definition_faces(definition, material)

            na_write_definition_mesh_signature(definition, mesh_signature)
            @na_handle_def_cache[cache_key] = definition
            DebugTools.na_debug_geometry("Built handle definition '#{def_name}' with #{built_faces} faces, applied edge flags to #{applied_edges} edges")
            definition
        end
        private_class_method :na_get_or_build_handle_definition
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Paint Every Face of a Handle Definition (V2.7.21)
        # ------------------------------------------------------------
        # Front and back, so the finish survives a reversed face and the GLB
        # Builder (face materials only) exports it. Nil leaves faces Default.
        def self.na_paint_definition_faces(definition, material)
            return 0 unless material && definition && definition.valid?
            painted = 0
            definition.entities.grep(Sketchup::Face).each do |face|
                face.material      = material
                face.back_material = material
                painted += 1
            end
            painted
        end
        private_class_method :na_paint_definition_faces
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Populate a ComponentDefinition from Mesh3D Data
        # ------------------------------------------------------------
        # Adds vertices and faces from the asset's Mesh3D block as faces
        # in the definition. Skips faces with fewer than three vertices.
        def self.na_build_mesh_into_definition(definition, mesh_block)
            vertices = mesh_block["Na__Geometry__Vertices"] || []
            faces    = mesh_block["Na__Geometry__Faces"]    || []

            return 0 if vertices.empty? || faces.empty?

            point_table = na_build_vertex_point_table(vertices)
            entities    = definition.entities
            return 0 if point_table.empty?
            built_count = 0

            faces.each do |frec|
                outer_ids = frec["OuterLoop_VertexIds"] || []
                next if outer_ids.length < 3

                pts       = outer_ids.map { |vid| point_table[vid] }.compact
                next if pts.length < 3

                face = entities.add_face(pts)
                next unless face && face.valid?
                built_count += 1

            end
            built_count
        end
        private_class_method :na_build_mesh_into_definition
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Apply IsSoft / IsSmooth / IsHidden / CastsShadows to Edges
        # ------------------------------------------------------------
        # The JSON mesh carries per-edge flags sourced from the original
        # Sketchup::Edge objects at export time (see
        # Na__AssemblyStudio__DevTools__JsonExporter3D__.rb :: na_edges_from_real_edges).
        # We reapply those flags to the newly-built handle definition so
        # softened / smoothed edges disappear in the SketchUp viewport
        # (the downstream GLB builder also respects them).
        #
        # Matching strategy: position-pair key (unordered) built from the
        # JSON-declared world positions. JSON can have multiple vertex
        # records at one physical position (per-vertex-normal dedupe)
        # but SketchUp auto-merges them, so several JSON edge records
        # may map to the same SketchUp::Edge - we OR the soft/smooth/
        # hidden flags so any JSON record indicating soft/smooth wins.
        #
        # @param definition [Sketchup::ComponentDefinition]
        # @param mesh_block [Hash] Na__Asset__Mesh3D block
        # @return [Integer] Number of SketchUp edges that received flags
        def self.na_apply_edge_flags_to_definition(definition, mesh_block)
            edge_records = mesh_block["Na__Geometry__Edges"] || []
            return 0 if edge_records.empty?

            vertices = mesh_block["Na__Geometry__Vertices"] || []
            point_table = na_build_vertex_point_table(vertices)
            return 0 if point_table.empty?

            flag_by_key = {}
            edge_records.each do |record|
                next unless record.is_a?(Hash)
                start_pt = point_table[record["StartVertex"]]
                end_pt   = point_table[record["EndVertex"]]
                next unless start_pt && end_pt

                key = na_edge_position_key(start_pt, end_pt)
                bucket = flag_by_key[key] || { :soft => false, :smooth => false, :hidden => false, :casts_shadows => true }
                bucket[:soft]   = true if record["IsSoft"]
                bucket[:smooth] = true if record["IsSmooth"]
                bucket[:hidden] = true if record["IsHidden"]
                bucket[:casts_shadows] = false if record.key?("CastsShadows") && !record["CastsShadows"]
                flag_by_key[key] = bucket
            end

            applied = 0
            definition.entities.grep(Sketchup::Edge).each do |edge|
                next unless edge && edge.valid?
                key = na_edge_position_key(edge.start.position, edge.end.position)
                flags = flag_by_key[key]
                next unless flags

                edge.soft   = flags[:soft]
                edge.smooth = flags[:smooth]
                edge.hidden = flags[:hidden] if flags[:hidden]
                if edge.respond_to?(:casts_shadows=)
                    edge.casts_shadows = flags[:casts_shadows]
                end
                applied += 1
            end
            applied
        end
        private_class_method :na_apply_edge_flags_to_definition
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Stable Edge Position Key (Unordered Endpoints)
        # ------------------------------------------------------------
        # Rounds to 6 decimal places so that micro-jitter from vertex
        # transformations cannot separate a matching pair.
        def self.na_edge_position_key(pt_a, pt_b)
            key_a = na_point_key(pt_a)
            key_b = na_point_key(pt_b)
            [key_a, key_b].sort.join("||")
        end
        private_class_method :na_edge_position_key
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Stable Point Key Rounded to 6 Decimal Places
        # ------------------------------------------------------------
        def self.na_point_key(pt)
            "%.6f|%.6f|%.6f" % [pt.x.to_f, pt.y.to_f, pt.z.to_f]
        end
        private_class_method :na_point_key
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Build VertexId -> Geom::Point3d Table (mm -> inches)
        # ------------------------------------------------------------
        def self.na_build_vertex_point_table(vertex_records)
            table = {}
            vertex_records.each do |vrec|
                next unless vrec.is_a?(Hash)
                vid = vrec["VertexId"]
                x   = vrec["PosX_mm"]
                y   = vrec["PosY_mm"]
                z   = vrec["PosZ_mm"]
                next unless vid && x && y && z

                table[vid] = Geom::Point3d.new(
                    GeometryHelpers.na_mm_to_inch(x),
                    GeometryHelpers.na_mm_to_inch(y),
                    GeometryHelpers.na_mm_to_inch(z)
                )
            end
            table
        end
        private_class_method :na_build_vertex_point_table
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Detect Whether a Definition Already Has Faces
        # ------------------------------------------------------------
        def self.na_definition_has_mesh_faces?(definition)
            return false unless definition && definition.valid?
            !definition.entities.grep(Sketchup::Face).empty?
        end
        private_class_method :na_definition_has_mesh_faces?
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Build Stable Mesh Signature for Definition Reuse
        # ------------------------------------------------------------
        # Signature prefix "v4|" (V2.7.21) marks the face-painted generation:
        # one definition per (asset, finish) with the finish on its faces.
        # The finish name is part of the signature, so a v3 definition (plain
        # faces, finish on the instance) is rebuilt once when next used.
        def self.na_build_mesh_signature(mesh_block, material_name = "")
            Digest::SHA256.hexdigest("v4|#{material_name}|#{JSON.generate(mesh_block || {})}")
        rescue StandardError
            nil
        end
        private_class_method :na_build_mesh_signature
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Compare Definition Signature to Mesh Signature
        # ------------------------------------------------------------
        def self.na_definition_matches_mesh_signature?(definition, mesh_signature)
            return false if mesh_signature.to_s.empty?
            stored = definition.get_attribute(NA_HANDLE_DEF_SIGNATURE_DICT, NA_HANDLE_DEF_SIGNATURE_KEY, "").to_s
            return false if stored.empty?
            stored == mesh_signature.to_s
        rescue StandardError
            false
        end
        private_class_method :na_definition_matches_mesh_signature?
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Persist Mesh Signature onto ComponentDefinition
        # ------------------------------------------------------------
        def self.na_write_definition_mesh_signature(definition, mesh_signature)
            return if mesh_signature.to_s.empty?
            definition.set_attribute(NA_HANDLE_DEF_SIGNATURE_DICT, NA_HANDLE_DEF_SIGNATURE_KEY, mesh_signature.to_s)
        rescue StandardError => e
            DebugTools.na_debug_warn("Failed to write handle mesh signature: #{e.message}")
        end
        private_class_method :na_write_definition_mesh_signature
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Internal Helpers - Instance Placement
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Place a Single Handle Instance on the Door
        # ------------------------------------------------------------
        # @param entities [Sketchup::Entities] Where to add the instance
        # @param definition [Sketchup::ComponentDefinition]
        # @param asset [Hash] Parsed handle asset JSON
        # @param config [Hash] Door configuration
        # @param face [Symbol] :interior or :exterior
        # @param material [Sketchup::Material, nil]
        # @param leaf [Hash, nil] Optional leaf descriptor
        # @return [Sketchup::ComponentInstance, nil]
        def self.na_place_handle_instance(entities, definition, asset, config, face, material, leaf = nil)
            transform = na_compute_handle_transform(asset, config, face, leaf)
            instance  = entities.add_instance(definition, transform)
            return nil unless instance && instance.valid?

            instance.name = (face == :interior) ? "Na__DoorHandle__Interior" : "Na__DoorHandle__Exterior"
            TagManager.na_apply_tag_to_entity(instance, :door_handle)
            instance.material = nil                                            # <-- V2.7.21: the finish is on the definition's faces, never the container

            DebugTools.na_debug_geometry("Placed #{face} handle instance")
            instance
        end
        private_class_method :na_place_handle_instance
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Apply Standard Dark-Grey Edge Colour to Handle Mesh
        # ------------------------------------------------------------
        # Final generation step for handles. Reuses the same DataLib-backed
        # EdgeColourManager path used by the panel design subsystem so all
        # handle edges are always rendered with the canonical dark grey MTE.
        #
        # @param handle_instance [Sketchup::ComponentInstance, nil]
        # @return [Integer] Number of edges painted
        def self.na_apply_standard_dark_grey_edge_colour(handle_instance)
            return 0 unless handle_instance && handle_instance.valid?

            edge_colour_id = EdgeColourManager::NA_DEFAULT_DARK_GREY_KEY
            EdgeColourManager.na_apply_edge_colour_to_group(handle_instance, edge_colour_id)
        rescue StandardError => e
            DebugTools.na_debug_error("Failed to apply standard dark-grey edge colour to handle", e)
            0
        end
        private_class_method :na_apply_standard_dark_grey_edge_colour
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Repaint Edges the Asset Gives Their Own Line Colour
        # ------------------------------------------------------------
        # Runs after the standard dark grey. An edge record may name an MTE
        # in EdgeColourId (the lever handle's 2D keyhole is drawn in light
        # mid grey). Records without one keep the dark grey, so assets that
        # never name a colour (the Scroll, the interior default) are untouched.
        #
        # @param definition [Sketchup::ComponentDefinition]
        # @param mesh_block [Hash] Na__Asset__Mesh3D block
        # @return [Integer] Number of edges repainted
        def self.na_apply_asset_edge_colours(definition, mesh_block)
            return 0 unless definition && definition.valid?

            coloured = (mesh_block["Na__Geometry__Edges"] || []).select { |record| record.is_a?(Hash) && !record["EdgeColourId"].to_s.empty? }
            return 0 if coloured.empty?

            point_table = na_build_vertex_point_table(mesh_block["Na__Geometry__Vertices"] || [])
            colour_by_key = {}
            coloured.each do |record|
                start_pt = point_table[record["StartVertex"]]
                end_pt   = point_table[record["EndVertex"]]
                colour_by_key[na_edge_position_key(start_pt, end_pt)] = record["EdgeColourId"].to_s if start_pt && end_pt
            end

            repainted = 0
            definition.entities.grep(Sketchup::Edge).each do |edge|
                colour_id = colour_by_key[na_edge_position_key(edge.start.position, edge.end.position)]
                next unless colour_id
                material = EdgeColourManager.na_get_edge_material_by_id(colour_id)
                next unless material
                edge.material = material
                repainted += 1
            end
            repainted
        rescue StandardError => e
            DebugTools.na_debug_error("Failed to apply handle asset edge colours", e)
            0
        end
        private_class_method :na_apply_asset_edge_colours
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Compute the Insertion Transform for a Handle
        # ------------------------------------------------------------
        # Combines four transformations:
        #   1. Handle lay-back rotation (Z -90, X -90, X -90 around
        #      ORIGIN / 00__OriginPoint) - see na_compute_handle_lay_back_rotation
        #   2. Optional X mirror for left-hand handing (ScaleX = -1)
        #   3. Translation to the panel face (interior or exterior side)
        #   4. Translation along X to the hinge offset and along Z to handle height
        def self.na_compute_handle_transform(asset, config, face, leaf = nil)
            metadata             = asset["Na__Asset__Metadata"] || {}
            handle_height_mm     = config["Na__DoorConfig__HandleHeight_mm"].to_f
            handle_height_mm     = metadata["Na__PanelPlacement__DefaultHeight_mm"].to_f if handle_height_mm <= 0
            handle_height_mm     = 900 if handle_height_mm <= 0                          # <-- Final fallback

            opening_w_mm         = config["Na__DoorConfig__OpeningWidth_mm"].to_f
            lining_t_mm          = config["Na__DoorConfig__LiningThickness_mm"].to_f
            panel_t_mm           = config["Na__DoorConfig__PanelThickness_mm"].to_f
            swing_side           = (leaf && leaf[:swing_side]) ?
                                       leaf[:swing_side].to_s.downcase :
                                       (config["Na__DoorConfig__SwingSide"] || "Left").downcase

            placement_block      = (swing_side == "left") ? "Na__PanelPlacement__LeftHand" : "Na__PanelPlacement__RightHand"
            placement            = metadata[placement_block] || {}
            offset_x_mm          = placement["Na__PanelPlacement__OffsetX_mm"].to_f
            offset_y_mm          = placement["Na__PanelPlacement__OffsetY_mm"].to_f
            scale_x              = placement["Na__PanelPlacement__ScaleX"]
            scale_x              = (swing_side == "left") ? -1.0 : 1.0 if scale_x.nil?

            # Leaf width + hinge X: per-leaf for double doors (handle lands on
            # the meeting/centre edge), full inner opening for single doors.
            leaf_w_mm            = leaf ? leaf[:leaf_w_mm].to_f : (opening_w_mm - 2 * lining_t_mm)
            hinge_x_mm           = leaf ? leaf[:hinge_x_mm].to_f :
                                       ((swing_side == "left") ? lining_t_mm : (opening_w_mm - lining_t_mm))

            # Absolute X (mm) wins when an exterior adapter supplies it — used so
            # double-door handles sit a true inset from the meeting stile edge.
            absolute_x_mm        = config["Na__DoorConfig__HandleAbsoluteX_mm"]
            latch_inset_mm       = config["Na__DoorConfig__HandleInsetFromLatch_mm"]
            handle_x_mm          = if absolute_x_mm && !absolute_x_mm.to_s.strip.empty?
                                       absolute_x_mm.to_f
                                   elsif latch_inset_mm && latch_inset_mm.to_f > 0
                                       inset = latch_inset_mm.to_f
                                       (swing_side == "left") ?
                                           (hinge_x_mm + leaf_w_mm - inset) :
                                           (hinge_x_mm - leaf_w_mm + inset)
                                   else
                                       (swing_side == "left") ?
                                           (hinge_x_mm + leaf_w_mm + offset_x_mm) :
                                           (hinge_x_mm - leaf_w_mm + offset_x_mm * scale_x)
                                   end

            panel_centre_y_mm    = GeometryHelpers.na_panel_centre_y_mm(config)        # <-- Swing-direction-aware panel centre
            handle_y_mm          = if face == :interior
                                       panel_centre_y_mm + (panel_t_mm / 2.0) + offset_y_mm
                                   else
                                       panel_centre_y_mm - (panel_t_mm / 2.0) - offset_y_mm
                                   end

            mm = ->(v) { GeometryHelpers.na_mm_to_inch(v) }

            base_origin   = Geom::Point3d.new(mm.call(handle_x_mm), mm.call(handle_y_mm), mm.call(handle_height_mm))

            t_origin      = Geom::Transformation.new(base_origin)
            t_lay_back    = na_compute_handle_lay_back_rotation                                  # <-- Handle lay-back correction (X -90)
            t_face_flip   = na_compute_handle_face_flip(face)                                    # <-- Mirror across panel XZ plane for exterior face
            t_handing     = (scale_x < 0) ? Geom::Transformation.scaling(ORIGIN, -1, 1, 1) : Geom::Transformation.new
            t_correction  = na_compute_handle_asset_correction(metadata)                        # <-- Optional per-asset orientation correction (local space)

            t_origin * t_face_flip * t_handing * t_lay_back * t_correction
        end
        private_class_method :na_compute_handle_transform
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Compose Face Flip for Interior / Exterior Handle
        # ------------------------------------------------------------
        # After lay-back the handle sits with its "out-of-face" axis
        # along local +Y and the lever along local -X. Placing the
        # exterior copy needs the handle mirrored across the panel's
        # own XZ plane so the lever's "out-of-face" direction flips
        # while the lever stays on the same (latch) side of the panel.
        #
        # A pure Y-axis mirror (scaling 1, -1, 1 around ORIGIN) is the
        # only transformation that achieves this cleanly; no rotation
        # of the laid-back handle produces a "Y-only" flip. The mirror
        # has determinant = -1, which inverts face normals inside the
        # instance; finish is applied at instance level in
        # na_place_handle_instance, so the mirrored copy remains visually
        # consistent with the interior copy.
        #
        # Interior handle receives an identity transformation so the
        # authored orientation survives to the interior face.
        #
        # @param face [Symbol] :interior or :exterior
        # @return [Geom::Transformation]
        def self.na_compute_handle_face_flip(face)
            return Geom::Transformation.new unless face == :exterior
            Geom::Transformation.scaling(ORIGIN, 1, -1, 1)
        end
        private_class_method :na_compute_handle_face_flip
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Compose Handle Lay-Back Rotation (X -90)
        # ------------------------------------------------------------
        # The unified handle assets are authored lying on their back so
        # that the exporter's 00__OriginPoint sits at the handle spindle
        # with Z+ pointing up so a correction is required to orientate the handle
        # Rotation around model X axis -90Deg fixes this.
        def self.na_compute_handle_lay_back_rotation
            rotateHandleX = Geom::Transformation.rotation(ORIGIN, X_AXIS, -90.degrees)
          end
        private_class_method :na_compute_handle_lay_back_rotation
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Optional Per-Asset Orientation Correction
        # ------------------------------------------------------------
        # Some handle assets are authored in a pose that differs from the
        # default "lying on back, spindle +Z" convention (e.g. the exterior
        # Scroll handle is flipped in Z). Such assets may declare a correction
        # rotation in degrees about the local X / Y / Z axes; it is applied in
        # the asset's own local space (before the standard lay-back) so the
        # handle stands the right way up. Absent fields default to 0, leaving
        # existing assets (e.g. the interior default handle) untouched.
        #
        # @param metadata [Hash] Na__Asset__Metadata block
        # @return [Geom::Transformation]
        def self.na_compute_handle_asset_correction(metadata)
            metadata ||= {}
            rot_x = metadata["Na__PanelPlacement__CorrectionRotX_deg"].to_f
            rot_y = metadata["Na__PanelPlacement__CorrectionRotY_deg"].to_f
            rot_z = metadata["Na__PanelPlacement__CorrectionRotZ_deg"].to_f
            transform = Geom::Transformation.new
            transform = Geom::Transformation.rotation(ORIGIN, X_AXIS, rot_x.degrees) * transform unless rot_x.zero?
            transform = Geom::Transformation.rotation(ORIGIN, Y_AXIS, rot_y.degrees) * transform unless rot_y.zero?
            transform = Geom::Transformation.rotation(ORIGIN, Z_AXIS, rot_z.degrees) * transform unless rot_z.zero?
            transform
        end
        private_class_method :na_compute_handle_asset_correction
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end # module Na__HandleBuilder3D
end # module Na__InteriorDoorSystem
end # module Na__AssemblyStudio

# =============================================================================
# END OF FILE
# =============================================================================
