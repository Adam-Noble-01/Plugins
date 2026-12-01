# =============================================================================
# NA NOBLE3D MODELLING TOOLS - PATTERN TEXTURE BAKER - ENGINE
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__PatternTextureBaker__Engine__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__PatternTextureBaker__Engine
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Shared core engine for inspecting, baking (rasterising),
#              unbaking (vectorising), and rebaking 3D vector surface patterns
#              onto coplanar SketchUp host faces using MAT000E__ exempt bespoke
#              textures compatible with GLB Builder, ValeVision 3D, and
#              TrueVision 3D.
# CREATED    : 01-Dec-2026
#
# ARCHITECTURE:
# - Shared public seam called identically by the Noble 3D Tools HtmlDialog,
#   quick commands, Face Pattern Generator shortcut, and Na SketchUp MCP
#   (`pattern_texture_bake`).
# - Painting happens directly on existing planar host `Sketchup::Face`s via
#   `face.position_material` (4-point corner UV lock), adding zero extra
#   geometry, preserving 100% manifold solid status, and eliminating z-fighting.
# - Vector groups (nested instances, loose edges, tags, transforms, MTE edge
#   materials) are compressed into `Na__PatternBake__NPB####` dictionaries on
#   their enclosing container so Unbake and Rebake are 100% reversible.
#
# =============================================================================

require 'fileutils'
require 'tmpdir'
require 'time'

module Na__Noble3dModellingTools
    module Na__PatternTextureBaker__Engine

# -----------------------------------------------------------------------------
# REGION | Constants and Defaults
# -----------------------------------------------------------------------------

        NA_BAKE_OPERATION_NAME   = 'Pattern Texture Baker - Bake to Texture'.freeze
        NA_UNBAKE_OPERATION_NAME = 'Pattern Texture Baker - Unbake to Vectors'.freeze
        NA_REBAKE_OPERATION_NAME = 'Pattern Texture Baker - Rebake Texture'.freeze

        NA_HELPER_NAME_REGEX  = /\A(00__OriginPoint|01__ClearanceLines|02__ClearanceLines|Na__BoundingBox|ROT\d+|MOD\d+__|Na__DoorPanel|Na__ProfileTrace__(EditPath|Helpers))/i.freeze
        NA_HELPER_TAG_REGEX   = /\A(05__OrbitHelper|90__(Dimensions|Text)|93__|02__ProfilePathTracer_Helpers)/i.freeze
        NA_OFFSET_BAND_REGEX  = /(HipAndApexTiles|OffsetBand|Offset\s*Band|MarginBand)/i.freeze
        NA_PATTERN_NAME_REGEX = /(Na\s*Face\s*Pattern|RoofTiles|HipAndApexTiles|OffsetBand|Offset\s*Band|MarginBand|Slate|Rosemary|Brickwork|Stonework|Patio|Floor\s*Tiling|Pattern)/i.freeze

        DEFAULT_OPTIONS = {
            mm_per_px:                5.0,
            max_texture_px:           2048,
            line_width_px:            1.6,
            contrast:                 1.2,
            background_hex:           '#FFFFFF',
            coplanar_tol_mm:          10.0,
            keep_offset_bands_vector: false
        }.freeze

        INCH_TO_MM = 25.4
        MM_TO_INCH = 1.0 / 25.4

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Options Normaliser
# -----------------------------------------------------------------------------

        # FUNCTION | Merge and Clamp User/MCP Options Against Safe Defaults
        # ------------------------------------------------------------
        def self.Na__Engine__NormalizeOptions(raw_options = {})
            opts = {}
            (raw_options || {}).each { |k, v| opts[k.to_sym] = v }

            {
                mm_per_px:                (opts.key?(:mm_per_px) ? opts[:mm_per_px] : DEFAULT_OPTIONS[:mm_per_px]).to_f.clamp(0.5, 50.0),
                max_texture_px:           (opts.key?(:max_texture_px) ? opts[:max_texture_px] : DEFAULT_OPTIONS[:max_texture_px]).to_i.clamp(128, 8192),
                line_width_px:            (opts.key?(:line_width_px) ? opts[:line_width_px] : DEFAULT_OPTIONS[:line_width_px]).to_f.clamp(0.5, 16.0),
                contrast:                 (opts.key?(:contrast) ? opts[:contrast] : DEFAULT_OPTIONS[:contrast]).to_f.clamp(0.2, 4.0),
                background_hex:           na_normalize_hex(opts[:background_hex] || DEFAULT_OPTIONS[:background_hex]),
                coplanar_tol_mm:          (opts.key?(:coplanar_tol_mm) ? opts[:coplanar_tol_mm] : DEFAULT_OPTIONS[:coplanar_tol_mm]).to_f.clamp(0.5, 100.0),
                keep_offset_bands_vector: na_bool(opts, :keep_offset_bands_vector, DEFAULT_OPTIONS[:keep_offset_bands_vector]),
                export_png_dir:           opts[:export_png_dir] ? opts[:export_png_dir].to_s : nil
            }
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API - Inspect (Read-Only)
# -----------------------------------------------------------------------------

        # FUNCTION | Inspect Live Vector Candidates and Stored Bake Records
        # ------------------------------------------------------------
        def self.Na__Engine__Inspect(model:, targets: nil, options: {})
            return na_error('No active model available.') unless model

            norm_opts   = Na__Engine__NormalizeOptions(options)
            target_list = na_resolve_initial_targets(model, targets)
            plan        = na_build_bake_plan(model, target_list, norm_opts)
            records     = na_collect_relevant_bake_records(model, target_list)

            candidate_scopes = plan[:scopes].map do |scope|
                {
                    container_id:            na_entity_pid(scope[:container]),
                    container_name:          na_entity_label(scope[:container]),
                    pattern_group_count:     scope[:leaf_groups].length,
                    offset_band_group_count: scope[:skipped_band_groups].length,
                    matched_face_count:      scope[:face_jobs].length,
                    matched_segment_count:   scope[:face_jobs].sum { |fj| fj[:segments].length },
                    unmatched_segment_count: scope[:unmatched_segment_count],
                    instance_count:          scope[:total_instances],
                    faces:                   scope[:face_jobs].map do |fj|
                        {
                            face_id:         na_entity_pid(fj[:face]),
                            mass_group_name: na_entity_label(fj[:mass_container]),
                            span_u_mm:       fj[:bounds][:span_u_mm].round(1),
                            span_v_mm:       fj[:bounds][:span_v_mm].round(1),
                            width_px:        fj[:bounds][:width_px],
                            height_px:       fj[:bounds][:height_px],
                            eff_mm_per_px:   fj[:bounds][:eff_mm_per_px].round(2),
                            segment_count:   fj[:segments].length
                        }
                    end
                }
            end

            record_summaries = records.map { |rec| na_format_record_summary(rec) }

            {
                success:                  true,
                scope_mode:               plan[:scope_mode],
                options:                  norm_opts.reject { |k, _| k == :export_png_dir },
                candidate_scope_count:    candidate_scopes.length,
                candidate_face_count:     candidate_scopes.sum { |s| s[:matched_face_count] },
                candidate_pattern_groups: candidate_scopes.sum { |s| s[:pattern_group_count] },
                candidate_segment_count:  candidate_scopes.sum { |s| s[:matched_segment_count] },
                candidate_scopes:         candidate_scopes,
                baked_record_count:       record_summaries.length,
                baked_records:            record_summaries,
                message:                  na_inspect_summary_message(candidate_scopes, record_summaries)
            }
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API - Bake (Vectors -> MAT000E__ Texture + Archive)
# -----------------------------------------------------------------------------

        # FUNCTION | Bake Vector Surface Patterns Onto Coplanar Host Faces
        # ------------------------------------------------------------
        def self.Na__Engine__Bake(model:, targets: nil, options: {}, dry_run: false, open_operation: true, reuse_bake_id: nil)
            return na_error('No active model available.') unless model

            norm_opts   = Na__Engine__NormalizeOptions(options)
            target_list = na_resolve_initial_targets(model, targets)
            plan        = na_build_bake_plan(model, target_list, norm_opts)

            usable_scopes = plan[:scopes].select { |s| !s[:face_jobs].empty? && !s[:archivable_groups].empty? }
            if usable_scopes.empty?
                if !plan[:scopes].empty? && plan[:scopes].any? { |s| !s[:leaf_groups].empty? }
                    return na_error(
                        'Found faceless vector pattern group(s), but none matched a coplanar solid face within ' \
                        "#{norm_opts[:coplanar_tol_mm]} mm (or selected face subset shared multi-slope groups)."
                    )
                end
                return na_error('No unbaked vector surface pattern groups were found in the target scope.')
            end

            active_guard = na_check_active_path_safety(model, usable_scopes.map { |s| s[:container] })
            return active_guard unless active_guard[:success]

            if dry_run
                return na_build_bake_result_summary(usable_scopes, [], norm_opts, dry_run: true)
            end

            created_records = []
            na_with_optional_operation(model, NA_BAKE_OPERATION_NAME, open_operation) do
                usable_scopes.each_with_index do |scope, scope_idx|
                    bake_id = (scope_idx.zero? && reuse_bake_id) ? reuse_bake_id.to_s : Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__NextBakeId(model)
                    created_records << na_execute_scope_bake(model, scope, bake_id, norm_opts)
                end
            end

            na_build_bake_result_summary(usable_scopes, created_records, norm_opts, dry_run: false)
        rescue => error
            na_error("Pattern bake failed: #{error.class}: #{error.message}")
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API - Unbake (MAT000E__ Texture -> Restored 3D Vectors)
# -----------------------------------------------------------------------------

        # FUNCTION | Restore Archived 3D Vector Patterns and Original Face Materials
        # ------------------------------------------------------------
        def self.Na__Engine__Unbake(model:, targets: nil, bake_ids: nil, dry_run: false, open_operation: true)
            return na_error('No active model available.') unless model

            records = na_resolve_records_for_unbake(model, targets, bake_ids, include_payload: !dry_run)
            if records.empty?
                return na_error('No baked pattern records (NPB####) were found for the given selection or bake_ids.')
            end

            active_guard = na_check_active_path_safety(model, records.map { |r| r[:container] })
            return active_guard unless active_guard[:success]

            if dry_run
                return {
                    success:                true,
                    dry_run:                true,
                    unbaked_record_count:   records.length,
                    restored_face_count:    records.sum { |r| r[:baked_face_count].to_i },
                    restored_group_count:   records.sum { |r| r[:archived_group_count].to_i },
                    restored_edge_count:    records.sum { |r| r[:archived_edge_count].to_i },
                    restored_instance_count:records.sum { |r| r[:archived_instance_count].to_i },
                    bake_ids:               records.map { |r| r[:bake_id] },
                    message:                "Dry run: ready to unbake #{records.length} record(s) (#{records.map { |r| r[:bake_id] }.join(', ')})."
                }
            end

            restored_details = []
            na_with_optional_operation(model, NA_UNBAKE_OPERATION_NAME, open_operation) do
                records.each do |rec|
                    restored_details << na_execute_record_unbake(model, rec)
                end
            end

            total_faces  = restored_details.sum { |d| d[:restored_faces] }
            total_groups = restored_details.sum { |d| d[:restored_groups] }
            total_edges  = restored_details.sum { |d| d[:restored_edges] }
            total_insts  = restored_details.sum { |d| d[:restored_instances] }
            ids_list     = restored_details.map { |d| d[:bake_id] }

            {
                success:                 true,
                dry_run:                 false,
                unbaked_record_count:    restored_details.length,
                restored_face_count:     total_faces,
                restored_group_count:    total_groups,
                restored_edge_count:     total_edges,
                restored_instance_count: total_insts,
                bake_ids:                ids_list,
                records:                 restored_details,
                message:                 "Unbaked #{ids_list.join(', ')}: restored #{total_groups} vector group(s) " \
                                         "(#{total_edges} edges, #{total_insts} instances) and reset #{total_faces} face(s)."
            }
        rescue => error
            na_error("Pattern unbake failed: #{error.class}: #{error.message}")
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API - Rebake (Atomic Unbake + Bake With Updated Settings)
# -----------------------------------------------------------------------------

        # FUNCTION | Rebake Existing NPB#### Record(s) With New Raster Parameters
        # ------------------------------------------------------------
        def self.Na__Engine__Rebake(model:, targets: nil, bake_ids: nil, options: {}, dry_run: false, open_operation: true)
            return na_error('No active model available.') unless model

            records = na_resolve_records_for_unbake(model, targets, bake_ids, include_payload: !dry_run)
            if records.empty?
                return na_error('No baked pattern records (NPB####) were found to rebake.')
            end

            active_guard = na_check_active_path_safety(model, records.map { |r| r[:container] })
            return active_guard unless active_guard[:success]

            if dry_run
                merged_preview = Na__Engine__NormalizeOptions((records.first[:settings] || {}).merge(options || {}))
                return {
                    success:              true,
                    dry_run:              true,
                    rebake_record_count:  records.length,
                    bake_ids:             records.map { |r| r[:bake_id] },
                    options:              merged_preview.reject { |k, _| k == :export_png_dir },
                    message:              "Dry run: ready to rebake #{records.length} record(s) (#{records.map { |r| r[:bake_id] }.join(', ')})."
                }
            end

            rebaked_records = []
            na_with_optional_operation(model, NA_REBAKE_OPERATION_NAME, open_operation) do
                records.each do |rec|
                    prev_settings = {}
                    (rec[:settings] || {}).each { |k, v| prev_settings[k.to_sym] = v }
                    (options || {}).each { |k, v| prev_settings[k.to_sym] = v }
                    merged_opts = Na__Engine__NormalizeOptions(prev_settings)

                    container = rec[:container]
                    old_id    = rec[:bake_id]

                    na_execute_record_unbake(model, rec)
                    re_res = Na__Engine__Bake(
                        model:          model,
                        targets:        [container],
                        options:        merged_opts,
                        dry_run:        false,
                        open_operation: false,
                        reuse_bake_id:  old_id
                    )
                    unless re_res[:success]
                        raise RuntimeError, "Rebake failed on #{old_id}: #{re_res[:message]}"
                    end

                    rebaked_records.concat(re_res[:records] || [])
                end
            end

            total_faces = rebaked_records.sum { |r| r[:baked_face_count].to_i }
            ids_list    = rebaked_records.map { |r| r[:bake_id] }

            {
                success:             true,
                dry_run:             false,
                rebake_record_count: rebaked_records.length,
                baked_face_count:    total_faces,
                bake_ids:            ids_list,
                records:             rebaked_records,
                message:             "Rebaked #{ids_list.join(', ')} across #{total_faces} face(s) in one undo step."
            }
        rescue => error
            na_error("Pattern rebake failed: #{error.class}: #{error.message}")
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Scope Discovery and Coplanar Face Matching
# -----------------------------------------------------------------------------

        def self.na_resolve_initial_targets(model, explicit_targets)
            return Array(explicit_targets).compact if !explicit_targets.nil? && !Array(explicit_targets).empty?

            if model.respond_to?(:selection) && model.selection && !model.selection.empty?
                return model.selection.to_a
            end

            if model.respond_to?(:active_path) && model.active_path && !model.active_path.empty?
                return [model.active_path.last]
            end

            [model]
        end
        private_class_method :na_resolve_initial_targets

        def self.na_build_bake_plan(model, target_list, norm_opts)
            explicit_faces     = target_list.select { |e| na_is_face?(e) }
            explicit_instances = target_list.select { |e| na_is_container_instance?(e) }
            whole_model        = target_list.include?(model) || (explicit_faces.empty? && explicit_instances.empty?)

            parent_map = na_build_instance_parent_map(model)

            # Collect candidate pattern leaf groups
            leaf_entries       = []
            skipped_band_items = []
            seen_leaf_ids      = {}

            if !explicit_faces.empty? && explicit_instances.empty?
                # User selected specific face(s): inspect enclosing container and one level above for sibling pattern groups
                search_roots = explicit_faces.map { |f| na_find_face_search_root(model, f, parent_map) }.compact.uniq
                search_roots.each do |root_ent|
                    base_chain = root_ent == model ? [] : (na_ancestor_chain_for(root_ent, parent_map) + [root_ent])
                    na_collect_pattern_leaves(root_ent, base_chain, norm_opts, leaf_entries, skipped_band_items, seen_leaf_ids)
                end
                scope_mode = 'selected_faces'
            elsif !explicit_instances.empty? && !whole_model
                explicit_instances.each do |inst|
                    if na_is_pattern_leaf_group?(inst)
                        if norm_opts[:keep_offset_bands_vector] && na_is_offset_band_group?(inst)
                            skipped_band_items << { group: inst, ancestor_chain: na_ancestor_chain_for(inst, parent_map) }
                        elsif !seen_leaf_ids[inst.object_id]
                            seen_leaf_ids[inst.object_id] = true
                            leaf_entries << { group: inst, ancestor_chain: na_ancestor_chain_for(inst, parent_map) }
                        end
                    else
                        base_chain = na_ancestor_chain_for(inst, parent_map) + [inst]
                        na_collect_pattern_leaves(inst, base_chain, norm_opts, leaf_entries, skipped_band_items, seen_leaf_ids)
                    end
                end
                scope_mode = 'selected_containers'
            else
                na_collect_pattern_leaves(model, [], norm_opts, leaf_entries, skipped_band_items, seen_leaf_ids)
                scope_mode = 'model'
            end

            # Group leaves by nearest enclosing container that also holds solid host faces
            grouped_by_scope = {}
            leaf_entries.each do |entry|
                scope_container = na_resolve_scope_container(model, entry[:group], entry[:ancestor_chain])
                bucket = (grouped_by_scope[scope_container.object_id] ||= {
                    container:           scope_container,
                    leaf_entries:        [],
                    skipped_band_groups: []
                })
                bucket[:leaf_entries] << entry
            end

            skipped_band_items.each do |entry|
                scope_container = na_resolve_scope_container(model, entry[:group], entry[:ancestor_chain])
                if grouped_by_scope.key?(scope_container.object_id)
                    grouped_by_scope[scope_container.object_id][:skipped_band_groups] << entry[:group]
                end
            end

            allowed_face_ids = explicit_faces.empty? ? nil : explicit_faces.each_with_object({}) { |f, h| h[f.object_id] = true }

            scopes = grouped_by_scope.values.map do |bucket|
                na_evaluate_scope_bucket(model, bucket, parent_map, norm_opts, allowed_face_ids)
            end

            {
                scope_mode: scope_mode,
                scopes:     scopes
            }
        end
        private_class_method :na_build_bake_plan

        def self.na_evaluate_scope_bucket(model, bucket, parent_map, norm_opts, allowed_face_ids)
            container      = bucket[:container]
            t_scope_world  = na_world_transform_of(container, parent_map)
            host_faces     = na_collect_host_faces_in_scope(container, t_scope_world, allowed_face_ids)
            tol_mm         = norm_opts[:coplanar_tol_mm]

            face_segments_map   = {}
            archivable_entries  = []
            unmatched_total     = 0
            total_instances     = 0

            bucket[:leaf_entries].each do |entry|
                leaf_grp       = entry[:group]
                rel_chain      = na_relative_chain_under_scope(container, entry[:ancestor_chain])
                t_leaf_in_scope = na_chain_transform_in_scope(rel_chain, leaf_grp)
                t_leaf_world   = t_scope_world * t_leaf_in_scope

                extracted = na_extract_world_segments_from_leaf(leaf_grp, t_leaf_world)
                total_instances += extracted[:instance_count]

                matched_for_leaf   = []
                unmatched_for_leaf = 0

                extracted[:segments].each do |seg|
                    best_face = na_match_segment_to_best_face(seg, host_faces, tol_mm)
                    if best_face
                        matched_for_leaf << [best_face, seg]
                    else
                        unmatched_for_leaf += 1
                    end
                end

                total_segs = extracted[:segments].length
                partial_direct_edges =
                    if extracted[:instance_count].zero? && !matched_for_leaf.empty? && matched_for_leaf.all? { |_, s| !s[:direct_edge].nil? }
                        matched_for_leaf.map { |_, s| s[:direct_edge] }
                    end

                # Consume the whole leaf group when >= 90% of its segments match; for a shared multi-slope
                # loose-edge group (such as SUB__LineworkDetailing__Top__HipAndApexTiles when baking a single
                # selected face), archive and erase only the matched loose edges.
                if total_segs > 0 && (matched_for_leaf.length.to_f / total_segs.to_f) >= 0.90
                    archivable_entries << {
                        group:          leaf_grp,
                        relative_chain: rel_chain,
                        partial_edges:  nil
                    }
                    matched_for_leaf.each do |face_info, seg|
                        (face_segments_map[face_info[:face].object_id] ||= {
                            face_info: face_info,
                            segments:  []
                        })[:segments] << seg
                    end
                    unmatched_total += unmatched_for_leaf
                elsif partial_direct_edges
                    archivable_entries << {
                        group:          leaf_grp,
                        relative_chain: rel_chain,
                        partial_edges:  partial_direct_edges
                    }
                    matched_for_leaf.each do |face_info, seg|
                        (face_segments_map[face_info[:face].object_id] ||= {
                            face_info: face_info,
                            segments:  []
                        })[:segments] << seg
                    end
                    unmatched_total += unmatched_for_leaf
                else
                    unmatched_total += total_segs
                end
            end

            face_jobs = face_segments_map.values.map do |item|
                f_info = item[:face_info]
                uv_segs, bounds = na_project_segments_to_face_uv(f_info, item[:segments], norm_opts)
                {
                    face:            f_info[:face],
                    mass_container:  f_info[:mass_container],
                    mass_rel_chain:  f_info[:mass_rel_chain],
                    t_mass_world:    f_info[:t_mass_world],
                    basis:           f_info[:basis],
                    segments:        uv_segs,
                    bounds:          bounds
                }
            end

            face_jobs.sort_by! { |fj| [na_entity_label(fj[:mass_container]), na_entity_pid(fj[:face])] }

            {
                container:               container,
                t_scope_world:           t_scope_world,
                leaf_groups:             bucket[:leaf_entries].map { |e| e[:group] },
                archivable_groups:       archivable_entries,
                skipped_band_groups:     bucket[:skipped_band_groups].uniq,
                face_jobs:               face_jobs,
                unmatched_segment_count: unmatched_total,
                total_instances:         total_instances
            }
        end
        private_class_method :na_evaluate_scope_bucket

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Execute Bake & Unbake Operations
# -----------------------------------------------------------------------------

        def self.na_execute_scope_bake(model, scope, bake_id, norm_opts)
            container = scope[:container]

            # 1. Serialise full vector group hierarchy + shared tile definitions before touching geometry
            archive_data = na_build_archive_payload(scope, bake_id)

            # 2. Render PNGs, create MAT000E__ materials, and corner-lock UVs on each matched host face
            temp_dir = norm_opts[:export_png_dir] || na_temp_bake_dir
            FileUtils.mkdir_p(temp_dir)

            created_mat_names = []
            face_records_json = []

            scope[:face_jobs].each_with_index do |fj, idx|
                face_num = idx + 1
                mat_name = format('MAT000E__BakedPattern__%s__F%02d', bake_id, face_num)
                png_path = File.join(temp_dir, "#{mat_name}.png")

                begin
                    Na__PatternTextureBaker__RasterEngine.Na__RasterEngine__WritePngFile(
                        path:     png_path,
                        segments: fj[:segments],
                        bounds:   fj[:bounds],
                        options:  {
                            background_rgb: norm_opts[:background_hex],
                            line_width_px:  norm_opts[:line_width_px],
                            contrast:       norm_opts[:contrast]
                        }
                    )

                    face            = fj[:face]
                    orig_front_name = face.material ? face.material.name.to_s : ''
                    orig_back_name  = face.back_material ? face.back_material.name.to_s : ''

                    mat = na_create_or_replace_baked_material(
                        model,
                        mat_name,
                        png_path,
                        fj[:bounds][:span_u_mm],
                        fj[:bounds][:span_v_mm]
                    )
                    created_mat_names << mat.name.to_s

                    corner_uvs = na_build_local_corner_uv_pairs(fj)
                    face.material = mat
                    face.position_material(mat, corner_uvs, true)

                    Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__StampBakedFace(
                        face:                face,
                        bake_id:             bake_id,
                        face_index:          face_num,
                        baked_material_name: mat.name.to_s,
                        orig_front_name:     orig_front_name,
                        orig_back_name:      orig_back_name
                    )

                    face_records_json << {
                        'face_index'          => face_num,
                        'face_pid'            => na_entity_pid(face),
                        'mass_rel_names'      => fj[:mass_rel_chain].map { |g| na_entity_label(g) },
                        'baked_material_name' => mat.name.to_s,
                        'orig_front_material' => orig_front_name,
                        'orig_back_material'  => orig_back_name,
                        'normal_scope'        => na_vec_in_scope(fj[:basis][:n_w], scope[:t_scope_world]),
                        'centroid_scope_in'   => na_pt_in_scope(fj[:basis][:centroid_w], scope[:t_scope_world]),
                        'width_px'            => fj[:bounds][:width_px],
                        'height_px'           => fj[:bounds][:height_px]
                    }
                ensure
                    FileUtils.rm_f(png_path) unless norm_opts[:export_png_dir]
                end
            end

            archive_data[:payload]['faces'] = face_records_json

            # 3. Write compressed archive dictionary onto the scope container
            stored_settings = norm_opts.reject { |k, _| k == :export_png_dir }
            write_info = Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__WriteBakeRecord(
                container: container,
                bake_id:   bake_id,
                metadata:  {
                    created_at:              Time.now.utc.iso8601,
                    container_label:         na_entity_label(container),
                    baked_face_count:        face_records_json.length,
                    archived_group_count:    archive_data[:archived_group_count],
                    archived_edge_count:     archive_data[:archived_edge_count],
                    archived_instance_count: archive_data[:archived_instance_count],
                    settings:                stored_settings,
                    material_names:          created_mat_names
                },
                payload:   archive_data[:payload]
            )

            # 4. Erase baked pattern leaf groups, prune empty faceless wrapper groups, and clean unused tile definitions
            na_erase_baked_groups_and_wrappers(model, scope, archive_data[:definition_names])

            {
                bake_id:                 bake_id,
                container_id:            na_entity_pid(container),
                container_name:          na_entity_label(container),
                baked_face_count:        face_records_json.length,
                archived_group_count:    archive_data[:archived_group_count],
                archived_edge_count:     archive_data[:archived_edge_count],
                archived_instance_count: archive_data[:archived_instance_count],
                material_names:          created_mat_names,
                chunk_count:             write_info[:chunk_count],
                compressed_chars:        write_info[:compressed_chars],
                textures:                face_records_json.map do |fr|
                    {
                        material:  fr['baked_material_name'],
                        width_px:  fr['width_px'],
                        height_px: fr['height_px']
                    }
                end
            }
        end
        private_class_method :na_execute_scope_bake

        def self.na_execute_record_unbake(model, record)
            container = record[:container]
            bake_id   = record[:bake_id]
            payload   = record[:payload] || {}

            materials_table = Array(payload['materials_table'])
            defs_map        = payload['definitions'] || {}
            groups_list     = Array(payload['groups'])
            faces_list      = Array(payload['faces'])

            # 1. Ensure MTE materials and archived tile/slate ComponentDefinitions exist in model
            resolved_mats = materials_table.map { |m_name| na_resolve_or_create_edge_material(model, m_name) }
            rebuilt_defs  = {}
            defs_map.each do |def_name, def_spec|
                rebuilt_defs[def_name] = na_ensure_archived_definition(model, def_name, def_spec, resolved_mats)
            end

            # 2. Rebuild wrapper containers and pattern leaf groups with exact transforms, tags, instances, and edges
            restored_groups    = 0
            restored_edges     = 0
            restored_instances = 0

            root_ents = na_entities_of(container)
            groups_list.each do |g_spec|
                parent_ents = na_ensure_wrapper_chain(model, root_ents, Array(g_spec['wrapper_chain']), resolved_mats)
                existing_leaf =
                    if g_spec['merge_into_existing'] && !g_spec['name'].to_s.empty?
                        parent_ents.grep(Sketchup::Group).find do |eg|
                            (!eg.respond_to?(:valid?) || eg.valid?) && eg.name.to_s == g_spec['name'].to_s
                        end
                    end

                if existing_leaf
                    leaf_grp = existing_leaf
                else
                    leaf_grp = parent_ents.add_group
                    leaf_grp.name = g_spec['name'].to_s unless g_spec['name'].to_s.empty?
                    na_apply_tag_by_name(model, leaf_grp, g_spec['tag'])
                    mat_idx = g_spec['mat_idx'].to_i
                    leaf_grp.material = resolved_mats[mat_idx] if mat_idx > 0 && resolved_mats[mat_idx]
                end

                g_ents = leaf_grp.entities

                Array(g_spec['instances']).each do |inst_row|
                    def_name, flat_m, inst_tag, inst_mat_idx, inst_name = inst_row
                    defn = rebuilt_defs[def_name] || model.definitions[def_name]
                    next unless defn

                    tr   = Geom::Transformation.new(flat_m.map(&:to_f))
                    inst = g_ents.add_instance(defn, tr)
                    inst.name = inst_name.to_s unless inst_name.to_s.empty?
                    na_apply_tag_by_name(model, inst, inst_tag)
                    im_idx = inst_mat_idx.to_i
                    inst.material = resolved_mats[im_idx] if im_idx > 0 && resolved_mats[im_idx]
                    restored_instances += 1
                    restored_edges     += defn.entities.grep(Sketchup::Edge).length
                end

                Array(g_spec['edges']).each do |edge_row|
                    x0, y0, z0, x1, y1, z1, e_mat_idx, flags = edge_row
                    p0 = Geom::Point3d.new(x0.to_f, y0.to_f, z0.to_f)
                    p1 = Geom::Point3d.new(x1.to_f, y1.to_f, z1.to_f)
                    next if p0.distance(p1) < 1e-6

                    edge = g_ents.add_line(p0, p1)
                    next unless edge

                    em = e_mat_idx.to_i
                    edge.material = resolved_mats[em] if em > 0 && resolved_mats[em]
                    flag_bits = flags.to_i
                    edge.soft   = true if (flag_bits & 1) != 0
                    edge.smooth = true if (flag_bits & 2) != 0
                    edge.hidden = true if (flag_bits & 4) != 0
                    restored_edges += 1
                end

                if !existing_leaf && g_spec['matrix'].is_a?(Array) && g_spec['matrix'].length == 16
                    leaf_grp.transformation = Geom::Transformation.new(g_spec['matrix'].map(&:to_f))
                end

                restored_groups += 1
            end

            # 3. Restore original front/back materials on baked host faces and clear FaceInfo stamps
            restored_faces = na_restore_baked_faces(model, container, bake_id, faces_list)

            # 4. Delete container archive dictionary and remove unused MAT000E__BakedPattern__<bake_id>__* materials
            Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__DeleteBakeRecord(container, bake_id)
            na_remove_unused_baked_materials(model, bake_id, Array(record[:material_names]))

            {
                bake_id:            bake_id,
                container_id:       na_entity_pid(container),
                container_name:     na_entity_label(container),
                restored_faces:     restored_faces,
                restored_groups:    restored_groups,
                restored_edges:     restored_edges,
                restored_instances: restored_instances
            }
        end
        private_class_method :na_execute_record_unbake

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Archive Payload Construction & Face Restoration Helpers
# -----------------------------------------------------------------------------

        def self.na_build_archive_payload(scope, _bake_id)
            materials_table = ['']
            mat_index_of    = { '' => 0 }

            intern_mat = lambda do |mat_obj|
                name = mat_obj && mat_obj.respond_to?(:name) ? mat_obj.name.to_s : mat_obj.to_s
                mat_index_of[name] ||= begin
                    idx = materials_table.length
                    materials_table << name
                    idx
                end
            end

            defs_payload    = {}
            def_names_seen  = []
            groups_payload  = []
            total_edges     = 0
            total_instances = 0

            scope[:archivable_groups].each do |entry|
                leaf_grp  = entry[:group]
                rel_chain = entry[:relative_chain]

                wrapper_specs = rel_chain.map do |w_grp|
                    {
                        'name'    => na_entity_label(w_grp),
                        'tag'     => na_tag_name_of(w_grp),
                        'mat_idx' => intern_mat.call(w_grp.respond_to?(:material) ? w_grp.material : nil),
                        'matrix'  => w_grp.transformation.to_a.map { |v| v.to_f.round(7) }
                    }
                end

                instances_rows = []
                edges_rows     = []
                g_ents         = na_entities_of(leaf_grp)

                if entry[:partial_edges]
                    entry[:partial_edges].each do |ent|
                        next unless ent && (!ent.respond_to?(:valid?) || ent.valid?)

                        p0 = ent.start.position
                        p1 = ent.end.position
                        flags  = 0
                        flags |= 1 if ent.respond_to?(:soft?) && ent.soft?
                        flags |= 2 if ent.respond_to?(:smooth?) && ent.smooth?
                        flags |= 4 if ent.respond_to?(:hidden?) && ent.hidden?
                        edges_rows << [
                            p0.x.to_f.round(6), p0.y.to_f.round(6), p0.z.to_f.round(6),
                            p1.x.to_f.round(6), p1.y.to_f.round(6), p1.z.to_f.round(6),
                            intern_mat.call(ent.material),
                            flags
                        ]
                    end
                else
                    # Flatten any nested faceless sub-groups inside the leaf group while keeping component instances compact
                    na_serialize_leaf_contents(
                        g_ents,
                        Geom::Transformation.new,
                        intern_mat,
                        defs_payload,
                        def_names_seen,
                        instances_rows,
                        edges_rows
                    )
                end

                def_edge_counts = {}
                instances_rows.each do |row|
                    d_name = row[0]
                    def_edge_counts[d_name] ||= (defs_payload[d_name] ? defs_payload[d_name]['edges'].length : 0)
                    total_edges += def_edge_counts[d_name]
                end
                total_edges     += edges_rows.length
                total_instances += instances_rows.length

                groups_payload << {
                    'name'                => na_entity_label(leaf_grp),
                    'tag'                 => na_tag_name_of(leaf_grp),
                    'mat_idx'             => intern_mat.call(leaf_grp.respond_to?(:material) ? leaf_grp.material : nil),
                    'matrix'              => leaf_grp.transformation.to_a.map { |v| v.to_f.round(7) },
                    'wrapper_chain'       => wrapper_specs,
                    'merge_into_existing' => !entry[:partial_edges].nil?,
                    'instances'           => instances_rows,
                    'edges'               => edges_rows
                }
            end

            {
                archived_group_count:    groups_payload.length,
                archived_edge_count:     total_edges,
                archived_instance_count: total_instances,
                definition_names:        def_names_seen,
                payload:                 {
                    'materials_table' => materials_table,
                    'definitions'     => defs_payload,
                    'groups'          => groups_payload,
                    'faces'           => []
                }
            }
        end
        private_class_method :na_build_archive_payload

        def self.na_serialize_leaf_contents(entities, local_tr, intern_mat, defs_payload, def_names_seen, instances_rows, edges_rows)
            entities.each do |ent|
                if ent.is_a?(Sketchup::Edge)
                    p0 = local_tr * ent.start.position
                    p1 = local_tr * ent.end.position
                    flags  = 0
                    flags |= 1 if ent.respond_to?(:soft?) && ent.soft?
                    flags |= 2 if ent.respond_to?(:smooth?) && ent.smooth?
                    flags |= 4 if ent.respond_to?(:hidden?) && ent.hidden?
                    edges_rows << [
                        p0.x.to_f.round(6), p0.y.to_f.round(6), p0.z.to_f.round(6),
                        p1.x.to_f.round(6), p1.y.to_f.round(6), p1.z.to_f.round(6),
                        intern_mat.call(ent.material),
                        flags
                    ]
                elsif ent.is_a?(Sketchup::ComponentInstance)
                    defn     = ent.definition
                    def_name = defn.name.to_s
                    unless defs_payload.key?(def_name)
                        def_names_seen << def_name
                        def_edges = []
                        na_collect_definition_edges(defn.entities, Geom::Transformation.new, intern_mat, def_edges)
                        defs_payload[def_name] = {
                            'edges' => def_edges
                        }
                    end
                    comb_tr = local_tr * ent.transformation
                    instances_rows << [
                        def_name,
                        comb_tr.to_a.map { |v| v.to_f.round(7) },
                        na_tag_name_of(ent),
                        intern_mat.call(ent.material),
                        ent.name.to_s
                    ]
                elsif ent.is_a?(Sketchup::Group)
                    na_serialize_leaf_contents(
                        ent.entities,
                        local_tr * ent.transformation,
                        intern_mat,
                        defs_payload,
                        def_names_seen,
                        instances_rows,
                        edges_rows
                    )
                end
            end
        end
        private_class_method :na_serialize_leaf_contents

        def self.na_collect_definition_edges(entities, tr, intern_mat, out_edges)
            entities.each do |ent|
                if ent.is_a?(Sketchup::Edge)
                    p0 = tr * ent.start.position
                    p1 = tr * ent.end.position
                    out_edges << [
                        p0.x.to_f.round(6), p0.y.to_f.round(6), p0.z.to_f.round(6),
                        p1.x.to_f.round(6), p1.y.to_f.round(6), p1.z.to_f.round(6),
                        intern_mat.call(ent.material)
                    ]
                elsif ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                    sub_ents = ent.is_a?(Sketchup::Group) ? ent.entities : ent.definition.entities
                    na_collect_definition_edges(sub_ents, tr * ent.transformation, intern_mat, out_edges)
                end
            end
        end
        private_class_method :na_collect_definition_edges

        def self.na_erase_baked_groups_and_wrappers(model, scope, def_names)
            wrappers_to_check = []
            scope[:archivable_groups].each do |entry|
                grp = entry[:group]
                wrappers_to_check.concat(entry[:relative_chain].reverse)
                if entry[:partial_edges]
                    entry[:partial_edges].each { |ed| ed.erase! if ed && (!ed.respond_to?(:valid?) || ed.valid?) }
                    if grp && (!grp.respond_to?(:valid?) || grp.valid?) && na_entities_of(grp).length.zero?
                        grp.erase!
                    end
                else
                    grp.erase! if grp && (!grp.respond_to?(:valid?) || grp.valid?)
                end
            end

            # Prune wrapper groups (deepest first) ONLY when completely empty
            wrappers_to_check.uniq.each do |w_grp|
                next unless w_grp && (!w_grp.respond_to?(:valid?) || w_grp.valid?)

                if na_entities_of(w_grp).length.zero?
                    w_grp.erase!
                end
            end

            # Remove unused faceless pattern definitions created for this pattern
            if model.respond_to?(:definitions) && model.definitions.respond_to?(:remove)
                def_names.uniq.each do |d_name|
                    defn = model.definitions[d_name]
                    next unless defn

                    used = defn.respond_to?(:count_used_instances) ? defn.count_used_instances : defn.instances.length
                    model.definitions.remove(defn) if used.zero?
                end
            end
        end
        private_class_method :na_erase_baked_groups_and_wrappers

        def self.na_ensure_archived_definition(model, def_name, def_spec, resolved_mats)
            existing = model.definitions[def_name]
            return existing if existing && existing.entities.length > 0

            defn = existing || model.definitions.add(def_name)
            ents = defn.entities
            Array(def_spec['edges']).each do |row|
                x0, y0, z0, x1, y1, z1, m_idx = row
                p0 = Geom::Point3d.new(x0.to_f, y0.to_f, z0.to_f)
                p1 = Geom::Point3d.new(x1.to_f, y1.to_f, z1.to_f)
                next if p0.distance(p1) < 1e-6

                edge = ents.add_line(p0, p1)
                if edge && m_idx.to_i > 0 && resolved_mats[m_idx.to_i]
                    edge.material = resolved_mats[m_idx.to_i]
                end
            end
            defn
        end
        private_class_method :na_ensure_archived_definition

        def self.na_ensure_wrapper_chain(model, root_ents, wrapper_specs, resolved_mats)
            curr_ents = root_ents
            wrapper_specs.each do |w_spec|
                w_name   = w_spec['name'].to_s
                existing = curr_ents.grep(Sketchup::Group).find do |g|
                    (!g.respond_to?(:valid?) || g.valid?) && g.name.to_s == w_name
                end

                if existing
                    curr_ents = existing.entities
                else
                    new_w = curr_ents.add_group
                    new_w.name = w_name unless w_name.empty?
                    na_apply_tag_by_name(model, new_w, w_spec['tag'])
                    m_idx = w_spec['mat_idx'].to_i
                    new_w.material = resolved_mats[m_idx] if m_idx > 0 && resolved_mats[m_idx]
                    if w_spec['matrix'].is_a?(Array) && w_spec['matrix'].length == 16
                        new_w.transformation = Geom::Transformation.new(w_spec['matrix'].map(&:to_f))
                    end
                    curr_ents = new_w.entities
                end
            end
            curr_ents
        end
        private_class_method :na_ensure_wrapper_chain

        def self.na_restore_baked_faces(model, container, bake_id, faces_list)
            # Build lookup of stamped faces inside container first (Tier 1)
            stamped_by_idx = {}
            all_scope_faces = []
            na_walk_faces_in_scope(container, Geom::Transformation.new) do |face, t_in_scope|
                all_scope_faces << [face, t_in_scope]
                info = Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__ReadBakedFaceInfo(face)
                if info && info[:bake_id] == bake_id
                    stamped_by_idx[info[:face_index]] = face
                end
            end

            restored = 0
            faces_list.each do |f_spec|
                f_idx = f_spec['face_index'].to_i
                face  = stamped_by_idx[f_idx]

                # Tier 2: persistent_id lookup
                if face.nil? && f_spec['face_pid'].to_i > 0 && model.respond_to?(:find_entity_by_persistent_id)
                    cand = model.find_entity_by_persistent_id(f_spec['face_pid'].to_i)
                    face = cand if na_is_face?(cand)
                end

                # Tier 3: geometric normal + centroid match in container space
                if face.nil? && f_spec['normal_scope'].is_a?(Array) && f_spec['centroid_scope_in'].is_a?(Array)
                    target_n = Geom::Vector3d.new(*f_spec['normal_scope'].map(&:to_f))
                    target_c = Geom::Point3d.new(*f_spec['centroid_scope_in'].map(&:to_f))
                    best_pair = all_scope_faces.min_by do |cand_f, t_sc|
                        cand_n = na_transformed_face_normal(cand_f, t_sc)
                        cand_c = na_face_centroid_world(cand_f, t_sc)
                        (cand_n % target_n) >= 0.995 ? cand_c.distance(target_c) : 1e9
                    end
                    if best_pair
                        cand_f, t_sc = best_pair
                        if na_face_centroid_world(cand_f, t_sc).distance(target_c) <= 1.0 # <= 25.4 mm
                            face = cand_f
                        end
                    end
                end

                next unless face && (!face.respond_to?(:valid?) || face.valid?)

                orig_front = f_spec['orig_front_material'].to_s
                orig_back  = f_spec['orig_back_material'].to_s

                face.material      = orig_front.empty? ? nil : model.materials[orig_front]
                face.back_material = orig_back.empty?  ? nil : model.materials[orig_back]
                Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__ClearBakedFaceInfo(face)
                restored += 1
            end

            restored
        end
        private_class_method :na_restore_baked_faces

        def self.na_remove_unused_baked_materials(model, bake_id, recorded_names)
            return unless model.respond_to?(:materials) && model.materials.respond_to?(:remove)

            prefix     = "MAT000E__BakedPattern__#{bake_id}__"
            candidates = recorded_names.dup
            model.materials.each do |m|
                candidates << m.name.to_s if m.name.to_s.start_with?(prefix)
            end

            candidates.uniq.each do |m_name|
                mat = model.materials[m_name]
                next unless mat
                next if na_material_in_use?(model, mat)

                model.materials.remove(mat)
            end
        end
        private_class_method :na_remove_unused_baked_materials

        def self.na_material_in_use?(model, mat)
            if model.respond_to?(:entities) && model.entities
                return true if na_entities_use_material?(model.entities, mat)
            end
            if model.respond_to?(:definitions) && model.definitions
                model.definitions.each do |defn|
                    next if defn.respond_to?(:image?) && defn.image?
                    return true if na_entities_use_material?(defn.entities, mat)
                end
            end
            false
        end
        private_class_method :na_material_in_use?

        def self.na_entities_use_material?(entities, mat)
            entities.each do |e|
                return true if e.respond_to?(:material) && e.material == mat
                return true if e.respond_to?(:back_material) && e.back_material == mat
            end
            false
        end
        private_class_method :na_entities_use_material?

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Geometry, UV Projection, and Material Helpers
# -----------------------------------------------------------------------------

        def self.na_create_or_replace_baked_material(model, mat_name, png_path, span_u_mm, span_v_mm)
            mat = model.materials[mat_name] || model.materials.add(mat_name)
            mat.color   = Sketchup::Color.new(255, 255, 255)
            mat.texture = png_path
            if mat.texture && mat.texture.respond_to?(:size=)
                mat.texture.size = [span_u_mm * MM_TO_INCH, span_v_mm * MM_TO_INCH]
            end
            mat
        end
        private_class_method :na_create_or_replace_baked_material

        def self.na_build_local_corner_uv_pairs(face_job)
            basis   = face_job[:basis]
            bounds  = face_job[:bounds]
            inv_tr  = face_job[:t_mass_world].inverse
            ref_w   = basis[:origin_w]
            u_w     = basis[:u_w]
            v_w     = basis[:v_w]

            u0_in = bounds[:u0_mm] * MM_TO_INCH
            u1_in = bounds[:u1_mm] * MM_TO_INCH
            v0_in = bounds[:v0_mm] * MM_TO_INCH
            v1_in = bounds[:v1_mm] * MM_TO_INCH

            w_bl = na_offset_2d(ref_w, u_w, u0_in, v_w, v0_in)
            w_br = na_offset_2d(ref_w, u_w, u1_in, v_w, v0_in)
            w_tr = na_offset_2d(ref_w, u_w, u1_in, v_w, v1_in)
            w_tl = na_offset_2d(ref_w, u_w, u0_in, v_w, v1_in)

            [
                inv_tr * w_bl, Geom::Point3d.new(0.0, 0.0, 0.0),
                inv_tr * w_br, Geom::Point3d.new(1.0, 0.0, 0.0),
                inv_tr * w_tr, Geom::Point3d.new(1.0, 1.0, 0.0),
                inv_tr * w_tl, Geom::Point3d.new(0.0, 1.0, 0.0)
            ]
        end
        private_class_method :na_build_local_corner_uv_pairs

        def self.na_offset_2d(origin, u_vec, u_dist, v_vec, v_dist)
            Geom::Point3d.new(
                origin.x + (u_vec.x * u_dist) + (v_vec.x * v_dist),
                origin.y + (u_vec.y * u_dist) + (v_vec.y * v_dist),
                origin.z + (u_vec.z * u_dist) + (v_vec.z * v_dist)
            )
        end
        private_class_method :na_offset_2d

        def self.na_project_segments_to_face_uv(face_info, world_segments, norm_opts)
            basis      = face_info[:basis]
            outer_ring = face_info[:outer_ring_uv_mm]

            min_u, max_u = outer_ring.map(&:first).minmax
            min_v, max_v = outer_ring.map(&:last).minmax

            raw_span_u    = [max_u - min_u, 10.0].max
            raw_span_v    = [max_v - min_v, 10.0].max
            max_px        = norm_opts[:max_texture_px].to_f
            req_mm_per_px = norm_opts[:mm_per_px].to_f

            eff_mm_per_px = [req_mm_per_px, raw_span_u / (max_px - 4.0), raw_span_v / (max_px - 4.0)].max
            pad_mm        = 2.0 * eff_mm_per_px

            u0_mm     = min_u - pad_mm
            u1_mm     = max_u + pad_mm
            v0_mm     = min_v - pad_mm
            v1_mm     = max_v + pad_mm
            span_u_mm = u1_mm - u0_mm
            span_v_mm = v1_mm - v0_mm

            width_px  = [[(span_u_mm / eff_mm_per_px).ceil, 16].max, norm_opts[:max_texture_px]].min
            height_px = [[(span_v_mm / eff_mm_per_px).ceil, 16].max, norm_opts[:max_texture_px]].min

            ref_w = basis[:origin_w]
            u_w   = basis[:u_w]
            v_w   = basis[:v_w]

            uv_segs = world_segments.map do |seg|
                d0 = seg[:p0] - ref_w
                d1 = seg[:p1] - ref_w
                {
                    u0:  (d0 % u_w) * INCH_TO_MM,
                    v0:  (d0 % v_w) * INCH_TO_MM,
                    u1:  (d1 % u_w) * INCH_TO_MM,
                    v1:  (d1 % v_w) * INCH_TO_MM,
                    rgb: seg[:rgb]
                }
            end

            bounds = {
                u0_mm:         u0_mm,
                u1_mm:         u1_mm,
                v0_mm:         v0_mm,
                v1_mm:         v1_mm,
                span_u_mm:     span_u_mm,
                span_v_mm:     span_v_mm,
                eff_mm_per_px: eff_mm_per_px,
                width_px:      width_px,
                height_px:     height_px
            }

            [uv_segs, bounds]
        end
        private_class_method :na_project_segments_to_face_uv

        def self.na_collect_host_faces_in_scope(scope_container, t_scope_world, allowed_face_ids)
            faces = []
            na_walk_host_faces_rec(scope_container, scope_container, [], t_scope_world, allowed_face_ids, faces)
            faces
        end
        private_class_method :na_collect_host_faces_in_scope

        def self.na_walk_host_faces_rec(scope_root, curr_container, rel_chain, t_curr_world, allowed_face_ids, out_faces)
            na_entities_of(curr_container).each do |ent|
                if na_is_face?(ent)
                    next if ent.respond_to?(:hidden?) && ent.hidden?
                    next if allowed_face_ids && !allowed_face_ids[ent.object_id]

                    info = na_build_host_face_info(ent, curr_container, rel_chain, t_curr_world)
                    out_faces << info if info
                elsif na_is_container_instance?(ent)
                    next if na_skip_helper_container?(ent)
                    next unless na_has_any_faces?(ent)

                    na_walk_host_faces_rec(
                        scope_root,
                        ent,
                        rel_chain + [ent],
                        t_curr_world * ent.transformation,
                        allowed_face_ids,
                        out_faces
                    )
                end
            end
        end
        private_class_method :na_walk_host_faces_rec

        def self.na_build_host_face_info(face, mass_container, rel_chain, t_mass_world)
            verts_w = face.outer_loop.vertices.map { |v| t_mass_world * v.position }
            return nil if verts_w.length < 3

            n_w = na_transformed_face_normal(face, t_mass_world)
            return nil if n_w.length < 1e-6

            z_axis = Geom::Vector3d.new(0.0, 0.0, 1.0)
            u_w =
                if (n_w % z_axis).abs > 0.999
                    Geom::Vector3d.new(1.0, 0.0, 0.0)
                else
                    cross = z_axis * n_w
                    cross.normalize
                end
            v_w = (n_w * u_w).normalize

            origin_w   = verts_w.first
            centroid_w = na_average_points(verts_w)

            outer_uv = verts_w.map do |pt|
                dv = pt - origin_w
                [(dv % u_w) * INCH_TO_MM, (dv % v_w) * INCH_TO_MM]
            end

            holes_uv = face.loops.reject(&:outer?).map do |lp|
                lp.vertices.map do |vx|
                    pt = t_mass_world * vx.position
                    dv = pt - origin_w
                    [(dv % u_w) * INCH_TO_MM, (dv % v_w) * INCH_TO_MM]
                end
            end

            min_u, max_u = outer_uv.map(&:first).minmax
            min_v, max_v = outer_uv.map(&:last).minmax
            min_wx, max_wx = verts_w.map(&:x).minmax
            min_wy, max_wy = verts_w.map(&:y).minmax
            min_wz, max_wz = verts_w.map(&:z).minmax

            {
                face:             face,
                mass_container:   mass_container,
                mass_rel_chain:   rel_chain,
                t_mass_world:     t_mass_world,
                basis:            {
                    origin_w:   origin_w,
                    centroid_w: centroid_w,
                    u_w:        u_w,
                    v_w:        v_w,
                    n_w:        n_w
                },
                outer_ring_uv_mm: outer_uv,
                hole_rings_uv_mm: holes_uv,
                bbox_uv_mm:       [min_u - 2.0, max_u + 2.0, min_v - 2.0, max_v + 2.0],
                aabb_w:           [min_wx, max_wx, min_wy, max_wy, min_wz, max_wz]
            }
        end
        private_class_method :na_build_host_face_info

        def self.na_match_segment_to_best_face(seg, host_faces, tol_mm)
            mid_w   = seg[:mid]
            mx      = mid_w.x
            my      = mid_w.y
            mz      = mid_w.z
            tol_in  = (tol_mm + 3.0) * MM_TO_INCH
            dir_w   = seg[:dir]
            seg_len = seg[:len_mm]

            best_face = nil
            best_dist = Float::INFINITY

            host_faces.each do |f_info|
                ab = f_info[:aabb_w]
                if ab
                    next if mx < (ab[0] - tol_in) || mx > (ab[1] + tol_in)
                    next if my < (ab[2] - tol_in) || my > (ab[3] + tol_in)
                    next if mz < (ab[4] - tol_in) || mz > (ab[5] + tol_in)
                end

                basis = f_info[:basis]
                n_w   = basis[:n_w]

                # Segment must lie parallel to face plane (within ~3.5 degrees)
                if seg_len > 0.5 && (dir_w % n_w).abs > 0.06
                    next
                end

                rel      = mid_w - basis[:origin_w]
                dist_mm  = (rel % n_w) * INCH_TO_MM
                abs_dist = dist_mm.abs

                # Allow up to 2.5 mm behind plane (numerical tolerance) and up to tol_mm lifted in front
                next if dist_mm < -2.5 || dist_mm > tol_mm
                next if abs_dist >= best_dist

                u_mm = (rel % basis[:u_w]) * INCH_TO_MM
                v_mm = (rel % basis[:v_w]) * INCH_TO_MM
                bb   = f_info[:bbox_uv_mm]
                next if u_mm < bb[0] || u_mm > bb[1] || v_mm < bb[2] || v_mm > bb[3]

                next unless na_point_in_face_2d?(u_mm, v_mm, f_info[:outer_ring_uv_mm], f_info[:hole_rings_uv_mm])

                best_dist = abs_dist
                best_face = f_info
            end

            best_face
        end
        private_class_method :na_match_segment_to_best_face

        def self.na_point_in_face_2d?(u, v, outer_ring, hole_rings)
            inside_outer = na_point_in_ring_2d?(u, v, outer_ring) || na_point_near_ring_edge_2d?(u, v, outer_ring, 2.0)
            return false unless inside_outer

            hole_rings.each do |h_ring|
                if na_point_in_ring_2d?(u, v, h_ring) && !na_point_near_ring_edge_2d?(u, v, h_ring, 1.5)
                    return false
                end
            end
            true
        end
        private_class_method :na_point_in_face_2d?

        def self.na_point_in_ring_2d?(u, v, ring)
            inside = false
            j      = ring.length - 1
            ring.each_with_index do |pt_i, i|
                xi, yi = pt_i
                xj, yj = ring[j]
                if ((yi > v) != (yj > v)) && (u < ((xj - xi) * (v - yi) / ((yj - yi) + 1e-12)) + xi)
                    inside = !inside
                end
                j = i
            end
            inside
        end
        private_class_method :na_point_in_ring_2d?

        def self.na_point_near_ring_edge_2d?(u, v, ring, tol_mm)
            tol_sq = tol_mm * tol_mm
            count  = ring.length
            count.times do |i|
                x0, y0 = ring[i]
                x1, y1 = ring[(i + 1) % count]
                dx     = x1 - x0
                dy     = y1 - y0
                len_sq = (dx * dx) + (dy * dy)
                t      = len_sq > 1e-9 ? (((u - x0) * dx) + ((v - y0) * dy)) / len_sq : 0.0
                t      = 0.0 if t < 0.0
                t      = 1.0 if t > 1.0
                du     = u - (x0 + (t * dx))
                dv     = v - (y0 + (t * dy))
                return true if ((du * du) + (dv * dv)) <= tol_sq
            end
            false
        end
        private_class_method :na_point_near_ring_edge_2d?

        def self.na_extract_world_segments_from_leaf(leaf_grp, t_leaf_world)
            segments       = []
            instance_count = 0
            def_cache      = {}
            inh_mat        = leaf_grp.respond_to?(:material) ? leaf_grp.material : nil
            root_leaf_ents = na_entities_of(leaf_grp)

            walk = lambda do |entities, tr, parent_mat|
                entities.each do |ent|
                    if ent.is_a?(Sketchup::Edge)
                        next if ent.respond_to?(:hidden?) && ent.hidden?

                        p0 = tr * ent.start.position
                        p1 = tr * ent.end.position
                        dv = p1 - p0
                        len_in = dv.length
                        next if len_in < 1e-5

                        eff_mat = ent.material || parent_mat
                        rgb     = Na__PatternTextureBaker__RasterEngine.Na__RasterEngine__ResolveMaterialRgb(eff_mat)
                        segments << {
                            p0:          p0,
                            p1:          p1,
                            mid:         Geom::Point3d.new((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5, (p0.z + p1.z) * 0.5),
                            dir:         Geom::Vector3d.new(dv.x / len_in, dv.y / len_in, dv.z / len_in),
                            len_mm:      len_in * INCH_TO_MM,
                            rgb:         rgb,
                            direct_edge: entities == root_leaf_ents ? ent : nil
                        }
                    elsif ent.is_a?(Sketchup::ComponentInstance)
                        next if ent.respond_to?(:hidden?) && ent.hidden?

                        instance_count += 1
                        defn       = ent.definition
                        cached_def = (def_cache[defn.object_id] ||= na_preextract_definition_local_edges(defn))
                        comb_tr    = tr * ent.transformation
                        inst_mat   = ent.material || parent_mat

                        cached_def.each do |local_seg|
                            p0 = comb_tr * local_seg[:p0]
                            p1 = comb_tr * local_seg[:p1]
                            dv = p1 - p0
                            len_in = dv.length
                            next if len_in < 1e-5

                            rgb = local_seg[:rgb] || Na__PatternTextureBaker__RasterEngine.Na__RasterEngine__ResolveMaterialRgb(inst_mat)
                            segments << {
                                p0:     p0,
                                p1:     p1,
                                mid:    Geom::Point3d.new((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5, (p0.z + p1.z) * 0.5),
                                dir:    Geom::Vector3d.new(dv.x / len_in, dv.y / len_in, dv.z / len_in),
                                len_mm: len_in * INCH_TO_MM,
                                rgb:    rgb
                            }
                        end
                    elsif ent.is_a?(Sketchup::Group)
                        next if ent.respond_to?(:hidden?) && ent.hidden?

                        walk.call(ent.entities, tr * ent.transformation, ent.material || parent_mat)
                    end
                end
            end

            walk.call(na_entities_of(leaf_grp), t_leaf_world, inh_mat)
            { segments: segments, instance_count: instance_count }
        end
        private_class_method :na_extract_world_segments_from_leaf

        def self.na_preextract_definition_local_edges(defn)
            out = []
            defn.entities.each do |ent|
                next unless ent.is_a?(Sketchup::Edge)
                next if ent.respond_to?(:hidden?) && ent.hidden?

                rgb = ent.material ? Na__PatternTextureBaker__RasterEngine.Na__RasterEngine__ResolveMaterialRgb(ent.material) : nil
                out << {
                    p0:  ent.start.position,
                    p1:  ent.end.position,
                    rgb: rgb
                }
            end
            out
        end
        private_class_method :na_preextract_definition_local_edges

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Hierarchy & Entity Classification Helpers
# -----------------------------------------------------------------------------

        def self.na_collect_pattern_leaves(container, ancestor_chain, norm_opts, leaf_entries, skipped_band_items, seen_leaf_ids, face_cache = {})
            na_entities_of(container).each do |ent|
                next unless na_is_container_instance?(ent)
                next if na_skip_helper_container?(ent)

                if na_is_pattern_leaf_group?(ent, ancestor_chain: ancestor_chain, explicit: false, face_cache: face_cache)
                    if norm_opts[:keep_offset_bands_vector] && na_is_offset_band_group?(ent)
                        skipped_band_items << { group: ent, ancestor_chain: ancestor_chain }
                    elsif !seen_leaf_ids[ent.object_id]
                        seen_leaf_ids[ent.object_id] = true
                        leaf_entries << { group: ent, ancestor_chain: ancestor_chain }
                    end
                else
                    na_collect_pattern_leaves(ent, ancestor_chain + [ent], norm_opts, leaf_entries, skipped_band_items, seen_leaf_ids, face_cache)
                end
            end
        end
        private_class_method :na_collect_pattern_leaves

        # During container/model scans (explicit: false), require either a surface-pattern group/wrapper name
        # or faceless pattern component instances so architectural door panel lines, clock dials, and wall joins
        # are never mistaken for surface patterns. Direct group selections (explicit: true) accept any faceless group.
        def self.na_is_pattern_leaf_group?(inst, ancestor_chain: [], explicit: true, face_cache: {})
            return false unless inst.is_a?(Sketchup::Group)
            return false if na_skip_helper_container?(inst)
            return false if na_has_any_faces?(inst, face_cache)

            ents         = inst.entities
            direct_edges = ents.grep(Sketchup::Edge).any?
            direct_insts = ents.grep(Sketchup::ComponentInstance).any? { |ci| !na_has_any_faces?(ci, face_cache) && na_has_any_edges?(ci) }
            return false unless direct_edges || direct_insts
            return true  if explicit
            return true  if direct_insts

            return true if na_entity_label(inst) =~ NA_PATTERN_NAME_REGEX
            return true if ancestor_chain.any? { |anc| na_entity_label(anc) =~ NA_PATTERN_NAME_REGEX }

            false
        end
        private_class_method :na_is_pattern_leaf_group?

        def self.na_is_offset_band_group?(inst)
            label = na_entity_label(inst)
            label =~ NA_OFFSET_BAND_REGEX ? true : false
        end
        private_class_method :na_is_offset_band_group?

        def self.na_skip_helper_container?(inst)
            return true if inst.respond_to?(:locked?) && inst.locked?
            return true if inst.respond_to?(:hidden?) && inst.hidden?

            label = na_entity_label(inst)
            return true if label =~ NA_HELPER_NAME_REGEX

            t_name = na_tag_name_of(inst)
            return true if !t_name.empty? && t_name =~ NA_HELPER_TAG_REGEX

            false
        end
        private_class_method :na_skip_helper_container?

        def self.na_has_any_faces?(container, face_cache = {})
            cache_key = container.respond_to?(:definition) && container.definition ? container.definition.object_id : container.object_id
            return face_cache[cache_key] if face_cache.key?(cache_key)

            found = false
            na_entities_of(container).each do |ent|
                if na_is_face?(ent)
                    found = true
                    break
                elsif na_is_container_instance?(ent) && !na_skip_helper_container?(ent)
                    if na_has_any_faces?(ent, face_cache)
                        found = true
                        break
                    end
                end
            end
            face_cache[cache_key] = found
            found
        end
        private_class_method :na_has_any_faces?

        def self.na_has_any_edges?(container)
            na_entities_of(container).each do |ent|
                return true if ent.is_a?(Sketchup::Edge)
                if na_is_container_instance?(ent)
                    return true if na_has_any_edges?(ent)
                end
            end
            false
        end
        private_class_method :na_has_any_edges?

        def self.na_resolve_scope_container(model, _leaf_grp, ancestor_chain)
            ancestor_chain.reverse_each do |anc|
                return anc if na_has_any_faces?(anc)
            end
            model
        end
        private_class_method :na_resolve_scope_container

        def self.na_find_face_search_root(model, face, parent_map)
            owner = na_find_direct_owner_of_face(model, face)
            return model if owner.nil? || owner == model

            chain = na_ancestor_chain_for(owner, parent_map)
            chain.empty? ? model : chain.last
        end
        private_class_method :na_find_face_search_root

        def self.na_find_direct_owner_of_face(model, face)
            return model if model.entities.include?(face)

            if model.respond_to?(:definitions) && model.definitions
                model.definitions.each do |defn|
                    next if defn.respond_to?(:image?) && defn.image?
                    if defn.entities.include?(face)
                        return defn.instances.first if defn.instances.any?
                    end
                end
            end
            model
        end
        private_class_method :na_find_direct_owner_of_face

        def self.na_build_instance_parent_map(model)
            map  = {}
            walk = lambda do |owner, ents|
                ents.each do |ent|
                    next unless na_is_container_instance?(ent)

                    map[ent.object_id] ||= owner
                    # Only walk unambiguous single-instance containers (Groups or unique components) for parent map
                    if ent.is_a?(Sketchup::Group) || (ent.respond_to?(:definition) && ent.definition.instances.length == 1)
                        walk.call(ent, na_entities_of(ent))
                    end
                end
            end
            walk.call(model, model.entities) if model.respond_to?(:entities) && model.entities
            map
        end
        private_class_method :na_build_instance_parent_map

        def self.na_ancestor_chain_for(inst, parent_map)
            chain = []
            curr  = parent_map[inst.object_id]
            guard = 0
            while curr && na_is_container_instance?(curr) && guard < 64
                chain.unshift(curr)
                curr  = parent_map[curr.object_id]
                guard += 1
            end
            chain
        end
        private_class_method :na_ancestor_chain_for

        def self.na_relative_chain_under_scope(scope_container, ancestor_chain)
            return ancestor_chain.dup unless na_is_container_instance?(scope_container)

            idx = ancestor_chain.index { |a| a.object_id == scope_container.object_id }
            idx ? ancestor_chain[(idx + 1)..-1] : []
        end
        private_class_method :na_relative_chain_under_scope

        def self.na_chain_transform_in_scope(rel_chain, leaf_grp)
            tr = Geom::Transformation.new
            rel_chain.each { |c| tr *= c.transformation }
            tr * leaf_grp.transformation
        end
        private_class_method :na_chain_transform_in_scope

        def self.na_world_transform_of(container, parent_map)
            return Geom::Transformation.new unless na_is_container_instance?(container)

            chain = na_ancestor_chain_for(container, parent_map) + [container]
            tr    = Geom::Transformation.new
            chain.each { |c| tr *= c.transformation }
            tr
        end
        private_class_method :na_world_transform_of

        def self.na_walk_faces_in_scope(container, curr_tr, &block)
            na_entities_of(container).each do |ent|
                if na_is_face?(ent)
                    yield(ent, curr_tr)
                elsif na_is_container_instance?(ent) && !na_skip_helper_container?(ent)
                    na_walk_faces_in_scope(ent, curr_tr * ent.transformation, &block)
                end
            end
        end
        private_class_method :na_walk_faces_in_scope

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Record Resolution, Safety Guards, and Formatting
# -----------------------------------------------------------------------------

        def self.na_collect_relevant_bake_records(model, target_list)
            all_records = Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__ListModelBakeRecords(model, include_payload: false)
            return all_records if target_list.include?(model) || target_list.empty?

            matched_ids = {}
            target_list.each do |ent|
                if na_is_face?(ent)
                    f_info = Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__ReadBakedFaceInfo(ent)
                    matched_ids[f_info[:bake_id]] = true if f_info
                elsif na_is_container_instance?(ent)
                    na_collect_bake_ids_under_entity(ent, matched_ids)
                end
            end

            return all_records if matched_ids.empty?

            all_records.select { |r| matched_ids[r[:bake_id]] }
        end
        private_class_method :na_collect_relevant_bake_records

        def self.na_resolve_records_for_unbake(model, targets, explicit_bake_ids, include_payload:)
            all_records = Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__ListModelBakeRecords(model, include_payload: include_payload)
            return [] if all_records.empty?

            if explicit_bake_ids && !Array(explicit_bake_ids).empty?
                wanted = Array(explicit_bake_ids).map(&:to_s)
                return all_records.select { |r| wanted.include?(r[:bake_id]) }
            end

            target_list = na_resolve_initial_targets(model, targets)
            return all_records if target_list.include?(model)

            matched_ids = {}
            target_list.each do |ent|
                if na_is_face?(ent)
                    f_info = Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__ReadBakedFaceInfo(ent)
                    matched_ids[f_info[:bake_id]] = true if f_info
                elsif na_is_container_instance?(ent)
                    na_collect_bake_ids_under_entity(ent, matched_ids)
                end
            end

            all_records.select { |r| matched_ids[r[:bake_id]] }
        end
        private_class_method :na_resolve_records_for_unbake

        def self.na_collect_bake_ids_under_entity(ent, matched_ids)
            Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__ReadContainerRecords(ent, include_payload: false).each do |r|
                matched_ids[r[:bake_id]] = true
            end

            na_entities_of(ent).each do |child|
                if na_is_face?(child)
                    f_info = Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__ReadBakedFaceInfo(child)
                    matched_ids[f_info[:bake_id]] = true if f_info
                elsif na_is_container_instance?(child)
                    na_collect_bake_ids_under_entity(child, matched_ids)
                end
            end
        end
        private_class_method :na_collect_bake_ids_under_entity

        def self.na_check_active_path_safety(model, scope_containers)
            return { success: true } unless model.respond_to?(:active_path)

            active_path = model.active_path
            return { success: true } if active_path.nil? || active_path.empty?

            open_leaf   = active_path.last
            parent_map  = na_build_instance_parent_map(model)

            scope_containers.each do |sc|
                if sc == model
                    return na_error('Close the currently open group/component before modifying model-level pattern records.')
                end
                next if sc.object_id == open_leaf.object_id

                anc = na_ancestor_chain_for(sc, parent_map)
                unless anc.any? { |a| a.object_id == open_leaf.object_id }
                    return na_error(
                        "Close the currently open editing context before baking or unbaking '#{na_entity_label(sc)}'."
                    )
                end
            end

            { success: true }
        end
        private_class_method :na_check_active_path_safety

        def self.na_with_optional_operation(model, op_name, open_operation)
            return yield unless open_operation && model.respond_to?(:start_operation)

            model.start_operation(op_name, true)
            begin
                res = yield
                model.commit_operation
                res
            rescue Exception
                model.abort_operation
                raise
            end
        end
        private_class_method :na_with_optional_operation

        def self.na_resolve_or_create_edge_material(model, mat_name)
            name = mat_name.to_s.strip
            return nil if name.empty? || name == 'Default'

            existing = model.materials[name]
            return existing if existing

            rgb = Na__PatternTextureBaker__RasterEngine.Na__RasterEngine__ResolveMaterialRgb(name)
            mat = model.materials.add(name)
            mat.color = Sketchup::Color.new(rgb[0], rgb[1], rgb[2])
            mat
        end
        private_class_method :na_resolve_or_create_edge_material

        def self.na_apply_tag_by_name(model, entity, tag_name)
            name = tag_name.to_s.strip
            return if name.empty? || name == 'Layer0' || name == 'Untagged'
            return unless model.respond_to?(:layers) && entity.respond_to?(:layer=)

            layer = model.layers[name] || model.layers.add(name)
            entity.layer = layer if layer
        end
        private_class_method :na_apply_tag_by_name

        def self.na_build_bake_result_summary(usable_scopes, created_records, norm_opts, dry_run:)
            if dry_run
                face_count  = usable_scopes.sum { |s| s[:face_jobs].length }
                group_count = usable_scopes.sum { |s| s[:archivable_groups].length }
                seg_count   = usable_scopes.sum { |s| s[:face_jobs].sum { |fj| fj[:segments].length } }
                inst_count  = usable_scopes.sum { |s| s[:total_instances] }
                return {
                    success:                 true,
                    dry_run:                 true,
                    scope_count:             usable_scopes.length,
                    baked_face_count:        face_count,
                    archived_group_count:    group_count,
                    archived_segment_count:  seg_count,
                    archived_instance_count: inst_count,
                    options:                 norm_opts.reject { |k, _| k == :export_png_dir },
                    message:                 "Dry run: ready to bake #{group_count} vector group(s) (#{seg_count} segments) onto #{face_count} face(s)."
                }
            end

            face_count  = created_records.sum { |r| r[:baked_face_count] }
            group_count = created_records.sum { |r| r[:archived_group_count] }
            edge_count  = created_records.sum { |r| r[:archived_edge_count] }
            inst_count  = created_records.sum { |r| r[:archived_instance_count] }
            ids_list    = created_records.map { |r| r[:bake_id] }

            {
                success:                 true,
                dry_run:                 false,
                bake_ids:                ids_list,
                baked_face_count:        face_count,
                archived_group_count:    group_count,
                archived_edge_count:     edge_count,
                archived_instance_count: inst_count,
                material_names:          created_records.flat_map { |r| r[:material_names] },
                options:                 norm_opts.reject { |k, _| k == :export_png_dir },
                records:                 created_records,
                message:                 "Baked #{group_count} vector group(s) (#{edge_count} edges, #{inst_count} instances) " \
                                         "onto #{face_count} face(s) as #{ids_list.join(', ')}."
            }
        end
        private_class_method :na_build_bake_result_summary

        def self.na_format_record_summary(rec)
            {
                bake_id:                 rec[:bake_id],
                container_id:            rec[:container_id],
                container_name:          rec[:container_name],
                created_at:              rec[:created_at],
                baked_face_count:        rec[:baked_face_count],
                archived_group_count:    rec[:archived_group_count],
                archived_edge_count:     rec[:archived_edge_count],
                archived_instance_count: rec[:archived_instance_count],
                material_names:          rec[:material_names],
                settings:                rec[:settings]
            }
        end
        private_class_method :na_format_record_summary

        def self.na_inspect_summary_message(candidate_scopes, record_summaries)
            cand_faces = candidate_scopes.sum { |s| s[:matched_face_count] }
            cand_segs  = candidate_scopes.sum { |s| s[:matched_segment_count] }
            rec_count  = record_summaries.length

            if cand_faces > 0 && rec_count > 0
                "Ready to bake #{cand_faces} face(s) (#{cand_segs} vector segments); #{rec_count} baked record(s) stored."
            elsif cand_faces > 0
                "Ready to bake #{cand_faces} face(s) (#{cand_segs} vector segments)."
            elsif rec_count > 0
                "#{rec_count} baked pattern record(s) ready to unbake or rebake."
            else
                'Select a patterned container/face to bake, or select a baked container/face to unbake.'
            end
        end
        private_class_method :na_inspect_summary_message

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Low-Level Math and Entity Predicates
# -----------------------------------------------------------------------------

        def self.na_is_face?(ent)
            defined?(Sketchup::Face) && ent.is_a?(Sketchup::Face) && (!ent.respond_to?(:valid?) || ent.valid?)
        end
        private_class_method :na_is_face?

        def self.na_is_container_instance?(ent)
            return false unless ent && (!ent.respond_to?(:valid?) || ent.valid?)

            (defined?(Sketchup::Group) && ent.is_a?(Sketchup::Group)) ||
                (defined?(Sketchup::ComponentInstance) && ent.is_a?(Sketchup::ComponentInstance))
        end
        private_class_method :na_is_container_instance?

        def self.na_entities_of(container)
            return container.entities if container.respond_to?(:entities)
            return container.definition.entities if container.respond_to?(:definition) && container.definition

            []
        end
        private_class_method :na_entities_of

        def self.na_entity_pid(ent)
            ent && ent.respond_to?(:persistent_id) ? ent.persistent_id.to_i : 0
        end
        private_class_method :na_entity_pid

        def self.na_entity_label(ent)
            return 'Model Root' if defined?(Sketchup::Model) && ent.is_a?(Sketchup::Model)
            if ent.respond_to?(:name) && !ent.name.to_s.empty?
                return ent.name.to_s
            end
            if ent.respond_to?(:definition) && ent.definition && !ent.definition.name.to_s.empty?
                return ent.definition.name.to_s
            end

            ent.class.name.split('::').last
        end
        private_class_method :na_entity_label

        def self.na_tag_name_of(ent)
            return '' unless ent && ent.respond_to?(:layer) && ent.layer

            ent.layer.name.to_s
        end
        private_class_method :na_tag_name_of

        def self.na_transformed_face_normal(face, tr)
            loops = face.outer_loop.vertices
            p0    = tr * loops[0].position
            p1    = tr * loops[1].position
            n_try = nil
            (2...loops.length).each do |idx|
                p2 = tr * loops[idx].position
                cross = (p1 - p0) * (p2 - p0)
                if cross.length > 1e-8
                    n_try = cross.normalize
                    break
                end
            end

            local_tip = face.outer_loop.vertices[0].position + face.normal
            dir_hint  = (tr * local_tip) - p0
            return dir_hint.normalize if n_try.nil? && dir_hint.length > 1e-8
            return Geom::Vector3d.new(0, 0, 1) if n_try.nil?

            (n_try % dir_hint) < 0.0 ? n_try.reverse : n_try
        end
        private_class_method :na_transformed_face_normal

        def self.na_face_centroid_world(face, tr)
            pts = face.outer_loop.vertices.map { |v| tr * v.position }
            na_average_points(pts)
        end
        private_class_method :na_face_centroid_world

        def self.na_average_points(pts)
            n = [pts.length, 1].max.to_f
            Geom::Point3d.new(
                pts.sum(&:x) / n,
                pts.sum(&:y) / n,
                pts.sum(&:z) / n
            )
        end
        private_class_method :na_average_points

        def self.na_vec_in_scope(vec_w, t_scope_world)
            inv = t_scope_world.inverse
            v   = (inv * Geom::Point3d.new(vec_w.x, vec_w.y, vec_w.z)) - (inv * Geom::Point3d.new(0, 0, 0))
            v.length > 1e-8 ? v.normalize.to_a.map { |c| c.to_f.round(6) } : [0.0, 0.0, 1.0]
        end
        private_class_method :na_vec_in_scope

        def self.na_pt_in_scope(pt_w, t_scope_world)
            p = t_scope_world.inverse * pt_w
            [p.x.to_f.round(6), p.y.to_f.round(6), p.z.to_f.round(6)]
        end
        private_class_method :na_pt_in_scope

        def self.na_temp_bake_dir
            if defined?(Na__PathResolver) && Na__PathResolver.respond_to?(:Na__Noble3dModellingTools__ModulesRoot)
                return File.join(Na__PathResolver.Na__Noble3dModellingTools__ModulesRoot, '90__AppCache__TempFilesCache', 'PatternBake')
            end

            File.join(Dir.tmpdir, 'Na__PatternBake')
        end
        private_class_method :na_temp_bake_dir

        def self.na_normalize_hex(val)
            rgb = Na__PatternTextureBaker__RasterEngine.Na__RasterEngine__ParseRgb(val)
            format('#%02X%02X%02X', rgb[0], rgb[1], rgb[2])
        end
        private_class_method :na_normalize_hex

        def self.na_bool(hash, key, default_val)
            return default_val unless hash.key?(key)

            val = hash[key]
            return false if val == false || val.to_s.strip.downcase == 'false'
            return true  if val == true  || val.to_s.strip.downcase == 'true'

            default_val
        end
        private_class_method :na_bool

        def self.na_error(message_text)
            {
                success: false,
                message: message_text.to_s
            }
        end
        private_class_method :na_error

# endregion -------------------------------------------------------------------

    end # module Na__PatternTextureBaker__Engine
end # module Na__Noble3dModellingTools

# =============================================================================
# END OF FILE
# =============================================================================
