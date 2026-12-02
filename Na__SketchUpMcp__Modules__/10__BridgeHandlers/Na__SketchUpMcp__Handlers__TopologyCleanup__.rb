# =============================================================================
# NA SKETCHUP MCP - HANDLERS - TOPOLOGY AUDIT & GEOMETRY CLEANUP
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__TopologyCleanup__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__TopologyCleanup
# PURPOSE    : topology_audit (read-only) and geometry_cleanup (one undo step) -
#              detect and clean coplanar hard split edges on flat architectural
#              faces (Cooper 62712, 27-Nov-2026) and enforce the 22.5-degree
#              curved-surface smoothing rule (Cowell 58110, 27-Nov-2026),
#              returning faces, edges, coplanar_hard_edges,
#              unsmoothed_curved_edges, manifold and determinant readback.
# CREATED    : 01-Dec-2026 (1.0.49)
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__TopologyCleanup

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_DEFAULT_SMOOTH_DEG    = 22.5
        NA_DEFAULT_UNDER_SEG_DEG = 35.0
        NA_DEFAULT_COPLANAR_DEG  = 0.5
        NA_SELF_INT_MAX_FACES    = 10_000
        NA_COPLANAR_DIST_INCHES  = 0.001   # ~0.0254 mm SketchUp coplanar tolerance
        NA_DEFAULT_MAX_DEPTH     = 16
        NA_DEFAULT_LIMIT         = 200
        NA_MAX_LIMIT             = 1000
        NA_MAX_OFFENDER_EDGES    = 25
        NA_CUBIC_MM_PER_CU_IN    = 16_387.064

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | topology_audit (Read-Only)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__TopologyCleanup__Audit(params, ctx)
            model            = ctx[:model]
            smooth_angle_deg = Na__Params.Na__Params__Number(params, 'smooth_angle_deg', NA_DEFAULT_SMOOTH_DEG, min: 0.0, max: 90.0)
            under_seg_deg    = Na__Params.Na__Params__Number(params, 'under_segmented_max_deg', NA_DEFAULT_UNDER_SEG_DEG, min: 0.0, max: 90.0)
            coplanar_tol_deg = Na__Params.Na__Params__Number(params, 'coplanar_tol_deg', NA_DEFAULT_COPLANAR_DEG, min: 0.0, max: 5.0)
            check_self_int   = Na__Params.Na__Params__Boolean(params, 'check_self_intersection', false)
            recursive        = Na__Params.Na__Params__Boolean(params, 'recursive', true)
            skip_helpers     = Na__Params.Na__Params__Boolean(params, 'skip_helpers', true)
            include_hidden   = Na__Params.Na__Params__Boolean(params, 'include_hidden', false)
            preserve_mats    = Na__Params.Na__Params__Boolean(params, 'preserve_materials', true)
            only_issues      = Na__Params.Na__Params__Boolean(params, 'only_issues', false)
            max_depth        = Na__Params.Na__Params__Integer(params, 'max_depth', NA_DEFAULT_MAX_DEPTH, min: 0, max: 32)
            limit            = Na__Params.Na__Params__Integer(params, 'limit', NA_DEFAULT_LIMIT, min: 1, max: NA_MAX_LIMIT)

            targets = if Na__Params.Na__Params__Has(params, 'ids')
                          ids = Na__Params.Na__Params__IdArray(params, 'ids')
                          ids.map { |id| Na__EntityResolver.Na__EntityResolver__RequireInstance(model, id, 'ids') }
                      else
                          model.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                      end

            rows = []
            seen_defs = {}
            defns_by_row = {}
            targets.each do |inst|
                na_audit_walk(
                    inst, [], '', 0, max_depth, recursive, skip_helpers, include_hidden,
                    smooth_angle_deg, coplanar_tol_deg, preserve_mats, seen_defs, rows, ctx,
                    under_seg_deg: under_seg_deg, defns_by_row: defns_by_row
                )
            end

            if check_self_int && !rows.empty?
                na_probe_self_intersections(model, rows, defns_by_row, ctx)
            end

            result = self.Na__Handlers__TopologyCleanup__SummarizeRows(rows, only_issues: only_issues, limit: limit)
            result['smooth_angle_deg'] = smooth_angle_deg.round(2)
            result['under_segmented_max_deg'] = under_seg_deg.round(2)
            result['coplanar_tol_deg'] = coplanar_tol_deg.round(2)
            result['check_self_intersection'] = check_self_int
            result['scope'] = Na__Params.Na__Params__Has(params, 'ids') ? "#{targets.length} target(s)" : 'entire model'
            result
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | geometry_cleanup (Mutating, One Undo Step)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__TopologyCleanup__Cleanup(params, ctx)
            model            = ctx[:model]
            ids              = Na__Params.Na__Params__IdArray(params, 'ids')
            targets          = ids.map { |id| Na__EntityResolver.Na__EntityResolver__RequireInstance(model, id, 'ids') }
            erase_coplanar   = Na__Params.Na__Params__Boolean(params, 'erase_coplanar', true)
            smooth_curved    = Na__Params.Na__Params__Boolean(params, 'smooth_curved', true)
            erase_stray      = Na__Params.Na__Params__Boolean(params, 'erase_stray_edges', false)
            smooth_angle_deg = Na__Params.Na__Params__Number(params, 'smooth_angle_deg', NA_DEFAULT_SMOOTH_DEG, min: 0.0, max: 90.0)
            coplanar_tol_deg = Na__Params.Na__Params__Number(params, 'coplanar_tol_deg', NA_DEFAULT_COPLANAR_DEG, min: 0.0, max: 5.0)
            preserve_mats    = Na__Params.Na__Params__Boolean(params, 'preserve_materials', true)
            recursive        = Na__Params.Na__Params__Boolean(params, 'recursive', true)
            make_unique      = Na__Params.Na__Params__Boolean(params, 'make_unique', false)
            skip_helpers     = Na__Params.Na__Params__Boolean(params, 'skip_helpers', true)
            dry_run          = Na__Params.Na__Params__Boolean(params, 'dry_run', false)

            if make_unique && !dry_run
                targets = targets.map { |inst| na_make_unique_tree(inst, recursive, skip_helpers) }
            end

            before_rows = []
            before_seen = {}
            targets.each do |inst|
                na_audit_walk(
                    inst, [], '', 0, NA_DEFAULT_MAX_DEPTH, recursive, skip_helpers, true,
                    smooth_angle_deg, coplanar_tol_deg, preserve_mats, before_seen, before_rows, ctx
                )
            end
            before_summary = self.Na__Handlers__TopologyCleanup__SummarizeRows(before_rows, only_issues: false, limit: NA_DEFAULT_LIMIT)

            defs_to_clean = []
            seen_clean = {}
            targets.each do |inst|
                na_collect_definitions(inst, recursive, skip_helpers, seen_clean, defs_to_clean)
            end

            erased_coplanar = 0
            smoothed_curved = 0
            erased_stray    = 0

            unless dry_run
                na_warn_shared(defs_to_clean, ctx)
                defs_to_clean.each do |defn|
                    # Pass 1: erase coplanar split seams between flat faces first (changes face/edge topology).
                    if erase_coplanar
                        coplanar_edges = defn.entities.grep(Sketchup::Edge).select do |edge|
                            edge.valid? && na_coplanar_hard_edge?(edge, coplanar_tol_deg, preserve_mats)
                        end
                        unless coplanar_edges.empty?
                            erased_coplanar += coplanar_edges.length
                            defn.entities.erase_entities(coplanar_edges)
                        end
                    end

                    # Pass 2: erase stray 0-face edges only when explicitly requested.
                    if erase_stray
                        stray_edges = defn.entities.grep(Sketchup::Edge).select { |edge| edge.valid? && edge.faces.empty? }
                        unless stray_edges.empty?
                            erased_stray += stray_edges.length
                            defn.entities.erase_entities(stray_edges)
                        end
                    end

                    # Pass 3: soften + smooth curved interior edges meeting at <= smooth_angle_deg.
                    if smooth_curved
                        defn.entities.grep(Sketchup::Edge).each do |edge|
                            next unless edge.valid?
                            next unless na_unsmoothed_curved_edge?(edge, coplanar_tol_deg, smooth_angle_deg)

                            edge.soft = true
                            edge.smooth = true
                            smoothed_curved += 1
                        end
                    end
                end
            else
                erased_coplanar = erase_coplanar ? before_summary['coplanar_hard_edges'] : 0
                smoothed_curved = smooth_curved ? before_summary['unsmoothed_curved_edges'] : 0
                erased_stray    = erase_stray ? before_summary['stray_edges'] : 0
            end

            after_rows = []
            after_seen = {}
            targets.each do |inst|
                na_audit_walk(
                    inst, [], '', 0, NA_DEFAULT_MAX_DEPTH, recursive, skip_helpers, true,
                    smooth_angle_deg, coplanar_tol_deg, preserve_mats, after_seen, after_rows, ctx
                )
            end
            after_summary = self.Na__Handlers__TopologyCleanup__SummarizeRows(after_rows, only_issues: false, limit: NA_DEFAULT_LIMIT)

            first_row = after_rows.first
            summary = if dry_run
                          format('Dry run: would erase %d coplanar edge(s), smooth %d curved edge(s), erase %d stray edge(s) across %d definition(s).',
                                 erased_coplanar, smoothed_curved, erased_stray, defs_to_clean.length)
                      else
                          format('Cleaned %d definition(s): erased %d coplanar edge(s), smoothed %d curved edge(s), erased %d stray edge(s); ' \
                                 'now %d faces, %d edges, %d coplanar hard, %d unsmoothed curved.',
                                 defs_to_clean.length, erased_coplanar, smoothed_curved, erased_stray,
                                 after_summary['total_faces'], after_summary['total_edges'],
                                 after_summary['coplanar_hard_edges'], after_summary['unsmoothed_curved_edges'])
                      end

            {
                'dry_run'                 => dry_run,
                'definitions_cleaned'     => defs_to_clean.length,
                'erased_coplanar_edges'   => erased_coplanar,
                'smoothed_curved_edges'   => smoothed_curved,
                'erased_stray_edges'      => erased_stray,
                'faces'                   => after_summary['total_faces'],
                'edges'                   => after_summary['total_edges'],
                'coplanar_hard_edges'     => after_summary['coplanar_hard_edges'],
                'unsmoothed_curved_edges' => after_summary['unsmoothed_curved_edges'],
                'manifold'                => first_row ? first_row['manifold'] : nil,
                'det'                     => first_row ? first_row['det'] : nil,
                'clean'                   => after_summary['clean'],
                'before' => {
                    'faces'                   => before_summary['total_faces'],
                    'edges'                   => before_summary['total_edges'],
                    'coplanar_hard_edges'     => before_summary['coplanar_hard_edges'],
                    'unsmoothed_curved_edges' => before_summary['unsmoothed_curved_edges'],
                    'stray_edges'             => before_summary['stray_edges']
                },
                'after' => {
                    'faces'                   => after_summary['total_faces'],
                    'edges'                   => after_summary['total_edges'],
                    'coplanar_hard_edges'     => after_summary['coplanar_hard_edges'],
                    'unsmoothed_curved_edges' => after_summary['unsmoothed_curved_edges'],
                    'stray_edges'             => after_summary['stray_edges']
                },
                'groups'  => after_summary['groups'],
                'summary' => summary
            }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Classification & Summary Helpers (tested offline in BridgeCore)
# -----------------------------------------------------------------------------

        # Classify dihedral angle (degrees) between two adjacent faces on a hard edge.
        def self.Na__Handlers__TopologyCleanup__ClassifyDihedral(angle_deg, smooth_angle_deg = NA_DEFAULT_SMOOTH_DEG, coplanar_tol_deg = NA_DEFAULT_COPLANAR_DEG)
            ang = angle_deg.to_f.abs
            return 'coplanar' if ang <= coplanar_tol_deg.to_f
            return 'unsmoothed_curve' if ang <= smooth_angle_deg.to_f

            'sharp'
        end

        # 3x3 determinant of a 16-element SketchUp Transformation#to_a column-major array.
        def self.Na__Handlers__TopologyCleanup__Determinant(t_arr)
            return 1.0 unless t_arr.is_a?(Array) && t_arr.length >= 16

            a = t_arr[0].to_f;  b = t_arr[4].to_f;  c = t_arr[8].to_f
            d = t_arr[1].to_f;  e = t_arr[5].to_f;  f = t_arr[9].to_f
            g = t_arr[2].to_f;  h = t_arr[6].to_f;  i = t_arr[10].to_f
            det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
            det.round(4)
        end

        def self.Na__Handlers__TopologyCleanup__SummarizeRows(rows, only_issues: false, limit: NA_DEFAULT_LIMIT)
            total_faces        = 0
            total_edges        = 0
            coplanar_hard      = 0
            unsmoothed_curved  = 0
            under_seg_edges    = 0
            self_int_edges     = 0
            self_int_solids    = 0
            open_edges         = 0
            non_manifold_edges = 0
            stray_edges        = 0
            non_manifold_cnt   = 0
            mirrored_cnt       = 0
            issue_rows         = []

            rows.each do |row|
                total_faces        += row['faces'].to_i
                total_edges        += row['edges'].to_i
                coplanar_hard      += row['coplanar_hard_edges'].to_i
                unsmoothed_curved  += row['unsmoothed_curved_edges'].to_i
                under_seg_edges    += row['under_segmented_edges'].to_i
                si                  = row['self_intersection_edges'].to_i
                self_int_edges     += si
                self_int_solids    += 1 if si > 0
                open_edges         += row['open_edges'].to_i
                non_manifold_edges += row['non_manifold_edges'].to_i
                stray_edges        += row['stray_edges'].to_i
                non_manifold_cnt   += 1 if row['faces'].to_i > 0 && row['manifold'] == false
                mirrored_cnt       += 1 if row['det'].is_a?(Numeric) && row['det'] < 0.0

                has_issue = row['coplanar_hard_edges'].to_i > 0 || row['unsmoothed_curved_edges'].to_i > 0 || si > 0
                issue_rows << row if has_issue
            end

            shown = only_issues ? issue_rows : rows
            truncated = shown.length > limit
            clean = coplanar_hard.zero? && unsmoothed_curved.zero? && self_int_solids.zero?

            summary = if clean
                          note = under_seg_edges > 0 ? " (#{under_seg_edges} advisory edge(s) in 22.5-35 deg band)" : ''
                          format('Clean: %d faces, %d edges across %d group(s), 0 coplanar hard edges, 0 unsmoothed curved edges%s.',
                                 total_faces, total_edges, rows.length, note)
                      else
                          offenders = issue_rows.first(5).map do |r|
                              si_txt = r['self_intersection_edges'].to_i > 0 ? ", #{r['self_intersection_edges']} self-int" : ''
                              "#{r['name']}: #{r['coplanar_hard_edges']} coplanar, #{r['unsmoothed_curved_edges']} unsmoothed#{si_txt}"
                          end.join('; ')
                          format('ISSUES: %d coplanar hard edge(s), %d unsmoothed curved edge(s), %d self-intersecting solid(s) across %d of %d group(s) (%s).',
                                 coplanar_hard, unsmoothed_curved, self_int_solids, issue_rows.length, rows.length, offenders)
                      end

            {
                'clean'                   => clean,
                'total_faces'             => total_faces,
                'total_edges'             => total_edges,
                'coplanar_hard_edges'     => coplanar_hard,
                'unsmoothed_curved_edges' => unsmoothed_curved,
                'under_segmented_edges'   => under_seg_edges,
                'self_intersecting_solids' => self_int_solids,
                'self_intersection_edges' => self_int_edges,
                'open_edges'              => open_edges,
                'non_manifold_edges'      => non_manifold_edges,
                'stray_edges'             => stray_edges,
                'non_manifold_solids'     => non_manifold_cnt,
                'mirrored_instances'      => mirrored_cnt,
                'groups_audited'          => rows.length,
                'groups_with_issues'      => issue_rows.length,
                'groups'                  => shown.first(limit),
                'truncated'               => truncated,
                'summary'                 => summary
            }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | SketchUp Traversal & Edge Predicates
# -----------------------------------------------------------------------------

        def self.na_audit_walk(inst, parent_path, prefix, depth, max_depth, recursive, skip_helpers, include_hidden,
                               smooth_angle_deg, coplanar_tol_deg, preserve_mats, seen_defs, rows, ctx,
                               under_seg_deg: NA_DEFAULT_UNDER_SEG_DEG, defns_by_row: nil)
            return unless inst && inst.valid?
            return if !include_hidden && !na_entity_shown?(inst)

            defn = inst.definition
            return unless defn

            display = inst.name.to_s.empty? ? defn.name.to_s : inst.name.to_s
            tag     = Na__EntityResolver.Na__EntityResolver__TagDisplayName(inst.layer)
            return if skip_helpers && Na__Handlers__GeometryEdit.Na__Handlers__GeometryEdit__IsHelperName(display, tag)

            path_text = prefix.empty? ? display : "#{prefix} > #{display}"
            inst_path = parent_path + [inst]

            unless seen_defs[defn]
                seen_defs[defn] = true
                faces = defn.entities.grep(Sketchup::Face)
                edges = defn.entities.grep(Sketchup::Edge)
                coplanar_cnt   = 0
                unsmoothed_cnt = 0
                under_seg_cnt  = 0
                open_cnt       = 0
                non_man_cnt    = 0
                stray_cnt      = 0

                edges.each do |edge|
                    next if !include_hidden && edge.hidden?

                    fc = edge.faces.length
                    if fc == 0
                        stray_cnt += 1
                    elsif fc == 1
                        open_cnt += 1
                    elsif fc > 2
                        non_man_cnt += 1
                    elsif !edge.soft? && !edge.smooth?
                        if na_coplanar_hard_edge?(edge, coplanar_tol_deg, preserve_mats)
                            coplanar_cnt += 1
                        elsif na_unsmoothed_curved_edge?(edge, coplanar_tol_deg, smooth_angle_deg)
                            unsmoothed_cnt += 1
                        elsif under_seg_deg > smooth_angle_deg && na_unsmoothed_curved_edge?(edge, smooth_angle_deg, under_seg_deg)
                            under_seg_cnt += 1
                        end
                    end
                end

                if !faces.empty? || !edges.empty?
                    world_tr = na_world_transform(inst, inst_path, ctx)
                    det = self.Na__Handlers__TopologyCleanup__Determinant(world_tr.to_a)
                    is_manifold = inst.respond_to?(:manifold?) ? inst.manifold? : false
                    vol_mm3 = nil
                    if is_manifold && inst.respond_to?(:volume)
                        raw_vol = inst.volume.to_f
                        vol_mm3 = (raw_vol * NA_CUBIC_MM_PER_CU_IN).round(1) if raw_vol > 0.0
                    end

                    row = {
                        'id'                      => inst.persistent_id,
                        'name'                    => display,
                        'definition'              => defn.name.to_s,
                        'path'                    => path_text,
                        'tag'                     => tag,
                        'copies'                  => defn.count_instances,
                        'faces'                   => faces.length,
                        'edges'                   => edges.length,
                        'coplanar_hard_edges'     => coplanar_cnt,
                        'unsmoothed_curved_edges' => unsmoothed_cnt,
                        'under_segmented_edges'   => under_seg_cnt,
                        'open_edges'              => open_cnt,
                        'non_manifold_edges'      => non_man_cnt,
                        'stray_edges'             => stray_cnt,
                        'manifold'                => is_manifold,
                        'det'                     => det,
                        'volume_mm3'              => vol_mm3
                    }
                    rows << row
                    defns_by_row[row.object_id] = defn if defns_by_row
                end
            end

            return unless recursive
            return if depth >= max_depth

            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_audit_walk(
                    child, inst_path, path_text, depth + 1, max_depth, recursive, skip_helpers, include_hidden,
                    smooth_angle_deg, coplanar_tol_deg, preserve_mats, seen_defs, rows, ctx,
                    under_seg_deg: under_seg_deg, defns_by_row: defns_by_row
                )
            end
        end
        private_class_method :na_audit_walk

        # Zero-trace self-intersection probe for hollow cast shells (1.0.52): clones
        # each manifold definition inside an always-aborted op and checks whether
        # intersect_with creates new crease edges (e.g. inner cavity poking out).
        def self.na_probe_self_intersections(model, rows, defns_by_row, ctx)
            candidates = rows.select do |r|
                defn = defns_by_row[r.object_id]
                defn && r['faces'].to_i > 0 && r['faces'].to_i <= NA_SELF_INT_MAX_FACES
            end
            return if candidates.empty?

            Na__CommandRouter.Na__CommandRouter__WithAbortedOperation(ctx, 'MCP: Topology Self-Intersection Probe') do
                work = model.entities.add_group
                candidates.each do |row|
                    defn = defns_by_row[row.object_id]
                    grp = work.entities.add_group
                    inst = grp.entities.add_instance(defn, Na__Coordinates.Na__Coordinates__Identity)
                    inst.explode
                    nested = grp.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                    grp.entities.erase_entities(nested) unless nested.empty?
                    before_e = grp.entities.grep(Sketchup::Edge).length
                    id_tr = Na__Coordinates.Na__Coordinates__Identity
                    grp.entities.intersect_with(false, id_tr, grp.entities, id_tr, true, grp.entities.to_a)
                    after_e = grp.entities.grep(Sketchup::Edge).length
                    added = [after_e - before_e, 0].max
                    row['self_intersection_edges'] = added
                    grp.erase! if grp.valid?
                rescue StandardError
                    row['self_intersection_edges'] = nil
                end
            end
        end
        private_class_method :na_probe_self_intersections

        def self.na_world_transform(inst, inst_path, ctx)
            parent_chain = Na__Serializer.Na__Serializer__ContainerPath(ctx, inst_path.first)
            full_path = parent_chain + inst_path
            Na__Coordinates.Na__Coordinates__PlacementForPath(ctx[:model], full_path)
        rescue StandardError
            inst.transformation
        end
        private_class_method :na_world_transform

        def self.na_coplanar_hard_edge?(edge, coplanar_tol_deg, preserve_mats)
            return false if edge.soft? || edge.smooth? || edge.hidden?

            neighbours = edge.faces
            return false unless neighbours.length == 2

            f0, f1 = neighbours
            if preserve_mats
                return false unless f0.material == f1.material && f0.back_material == f1.back_material
                return false unless f0.layer == f1.layer
            end

            ang_deg = f0.normal.angle_between(f1.normal) * (180.0 / Math::PI)
            return false unless ang_deg <= coplanar_tol_deg

            plane = f0.plane
            f1.vertices.all? { |v| v.position.distance_to_plane(plane).abs <= NA_COPLANAR_DIST_INCHES }
        end
        private_class_method :na_coplanar_hard_edge?

        def self.na_unsmoothed_curved_edge?(edge, coplanar_tol_deg, smooth_angle_deg)
            return false if edge.soft? || edge.smooth? || edge.hidden?

            neighbours = edge.faces
            return false unless neighbours.length == 2

            ang_deg = neighbours[0].normal.angle_between(neighbours[1].normal) * (180.0 / Math::PI)
            ang_deg > coplanar_tol_deg && ang_deg <= smooth_angle_deg
        end
        private_class_method :na_unsmoothed_curved_edge?

        def self.na_collect_definitions(inst, recursive, skip_helpers, seen, out)
            return unless inst && inst.valid?

            defn = inst.definition
            return unless defn

            display = inst.name.to_s.empty? ? defn.name.to_s : inst.name.to_s
            tag = Na__EntityResolver.Na__EntityResolver__TagDisplayName(inst.layer)
            return if skip_helpers && Na__Handlers__GeometryEdit.Na__Handlers__GeometryEdit__IsHelperName(display, tag)

            unless seen[defn]
                seen[defn] = true
                out << defn
            end
            return unless recursive

            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_collect_definitions(child, true, skip_helpers, seen, out)
            end
        end
        private_class_method :na_collect_definitions

        def self.na_make_unique_tree(inst, recursive, skip_helpers)
            inst.make_unique if inst.definition.count_instances > 1
            return inst unless recursive

            inst.definition.entities.to_a.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                display = child.name.to_s.empty? ? child.definition.name.to_s : child.name.to_s
                tag = Na__EntityResolver.Na__EntityResolver__TagDisplayName(child.layer)
                next if skip_helpers && Na__Handlers__GeometryEdit.Na__Handlers__GeometryEdit__IsHelperName(display, tag)

                na_make_unique_tree(child, true, skip_helpers)
            end
            inst
        end
        private_class_method :na_make_unique_tree

        def self.na_warn_shared(definitions, ctx)
            shared = definitions.select { |defn| defn.count_instances > 1 }
            return if shared.empty?

            copies = shared.sum(&:count_instances)
            ctx[:warnings] << "Cleaned #{shared.length} shared definition(s) used #{copies} times in total; every copy updated. " \
                              'Pass make_unique: true to isolate only the targeted instances.'
        end
        private_class_method :na_warn_shared

        def self.na_entity_shown?(entity)
            return false if entity.hidden?

            layer = entity.layer
            return true unless layer
            return false unless layer.visible?

            folder = layer.respond_to?(:folder) ? layer.folder : nil
            while folder
                return false unless folder.visible?

                folder = folder.respond_to?(:folder) ? folder.folder : nil
            end
            true
        end
        private_class_method :na_entity_shown?

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__TopologyCleanup
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
