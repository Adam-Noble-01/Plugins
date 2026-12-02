# =============================================================================
# NA SKETCHUP MCP - HANDLERS - COLLISION AUDIT
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__CollisionAudit__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__CollisionAudit
# PURPOSE    : collision_audit (read-only, zero-trace): runs guarded native
#              SketchUp 3D Boolean Solid#intersect checks inside an always-
#              aborted operation across leaf solids whose world-space Edge-
#              endpoint AABBs overlap, with positive control and hard limits.
# CREATED    : 02-Dec-2026 (1.0.52)
#
# ZERO-TRACE GUARANTEE:
# All temporary flat copies and Solid#intersect operations run inside
# Na__CommandRouter__WithAbortedOperation so the model is never mutated and no
# undo step is added. Always uses Edge endpoints (never entities.grep(Vertex),
# which returns empty in SketchUp Ruby) for world-space AABB pre-filtering.
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__CollisionAudit

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_DEFAULT_MAX_LEAVES     = 150
        NA_DEFAULT_MAX_PAIRS      = 400
        NA_DEFAULT_MAX_FACES      = 10_000
        NA_DEFAULT_BUDGET_S       = 60.0
        NA_DEFAULT_MIN_VOL_MM3    = 0.05
        NA_AABB_TOUCH_TOL_MM      = -0.05
        NA_DEFAULT_MAX_DEPTH      = 16
        NA_MM_PER_INCH            = 25.4
        NA_CUBIC_MM_PER_CU_IN     = 16_387.064

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | collision_audit (Read-Only, Zero-Trace)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__CollisionAudit__Audit(params, ctx)
            model          = ctx[:model]
            skip_helpers   = Na__Params.Na__Params__Boolean(params, 'skip_helpers', true)
            include_hidden = Na__Params.Na__Params__Boolean(params, 'include_hidden', false)
            max_leaves     = Na__Params.Na__Params__Integer(params, 'max_leaves', NA_DEFAULT_MAX_LEAVES, min: 2, max: 500)
            max_pairs      = Na__Params.Na__Params__Integer(params, 'max_pairs', NA_DEFAULT_MAX_PAIRS, min: 1, max: 2000)
            max_faces      = Na__Params.Na__Params__Integer(params, 'max_faces', NA_DEFAULT_MAX_FACES, min: 100, max: 100_000)
            budget_s       = Na__Params.Na__Params__Number(params, 'budget_s', NA_DEFAULT_BUDGET_S, min: 5.0, max: 300.0)
            min_vol_mm3    = Na__Params.Na__Params__Number(params, 'min_volume_mm3', NA_DEFAULT_MIN_VOL_MM3, min: 0.0, max: 1000.0)
            run_control    = Na__Params.Na__Params__Boolean(params, 'run_control', true)
            max_depth      = Na__Params.Na__Params__Integer(params, 'max_depth', NA_DEFAULT_MAX_DEPTH, min: 0, max: 32)

            primary_roots = if Na__Params.Na__Params__Has(params, 'ids')
                                Na__Params.Na__Params__IdArray(params, 'ids').map do |id|
                                    Na__EntityResolver.Na__EntityResolver__RequireInstance(model, id, 'ids')
                                end
                            else
                                model.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                            end

            cross_roots = if Na__Params.Na__Params__Has(params, 'cross_ids')
                              Na__Params.Na__Params__IdArray(params, 'cross_ids').map do |id|
                                  Na__EntityResolver.Na__EntityResolver__RequireInstance(model, id, 'cross_ids')
                              end
                          else
                              nil
                          end

            started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
            leaves_a = []
            primary_roots.each do |inst|
                na_collect_leaves(inst, [], '', 0, max_depth, skip_helpers, include_hidden, leaves_a, max_leaves, ctx)
            end

            leaves_b = nil
            if cross_roots
                leaves_b = []
                cross_roots.each do |inst|
                    na_collect_leaves(inst, [], '', 0, max_depth, skip_helpers, include_hidden, leaves_b, max_leaves, ctx)
                end
            end

            total_leaves = leaves_b ? (leaves_a.length + leaves_b.length) : leaves_a.length
            if total_leaves > max_leaves
                raise Na__McpError.new('invalid_params',
                                       "Found #{total_leaves} leaf solid(s), exceeding max_leaves (#{max_leaves}).",
                                       'Narrow ids / cross_ids to a single assembly or raise max_leaves.')
            end

            candidate_pairs = na_build_candidate_pairs(leaves_a, leaves_b, max_pairs)
            collisions = []
            untested = []
            tested_count = 0
            control_ok = nil
            incomplete = false
            stop_reason = nil

            all_needed_leaves = candidate_pairs.flatten.uniq
            if run_control
                control_leaf = (leaves_a + (leaves_b || [])).select { |l| l[:manifold] && l[:faces] <= max_faces }
                                                            .max_by { |l| l[:faces] }
                all_needed_leaves << control_leaf if control_leaf && !all_needed_leaves.include?(control_leaf)
            else
                control_leaf = nil
            end

            unless all_needed_leaves.empty?
                Na__CommandRouter.Na__CommandRouter__WithAbortedOperation(ctx, 'MCP: Collision Audit (zero-trace)') do
                    work_root = model.entities.add_group
                    work_root.name = '__NA_COLLISION_AUDIT_TEMP__'
                    work_ents = work_root.entities

                    if run_control && control_leaf
                        control_ok = na_run_positive_control(work_ents, control_leaf, min_vol_mm3)
                    end

                    candidate_pairs.each do |leaf_a, leaf_b|
                        elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
                        if elapsed >= budget_s
                            incomplete = true
                            stop_reason = "time budget (#{budget_s.round(1)} s) reached"
                            untested << { 'a' => leaf_a[:path], 'b' => leaf_b[:path], 'reason' => 'budget_exceeded' }
                            next
                        end
                        if !leaf_a[:manifold] || !leaf_b[:manifold]
                            untested << { 'a' => leaf_a[:path], 'b' => leaf_b[:path], 'reason' => 'non_manifold_solid' }
                            next
                        end
                        if leaf_a[:faces] > max_faces || leaf_b[:faces] > max_faces
                            untested << { 'a' => leaf_a[:path], 'b' => leaf_b[:path], 'reason' => "exceeds max_faces (#{max_faces})" }
                            next
                        end

                        hit = na_intersect_pair(work_ents, leaf_a, leaf_b, min_vol_mm3)
                        tested_count += 1
                        collisions << hit if hit
                    end
                end
            end

            elapsed_s = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(2)
            self.Na__Handlers__CollisionAudit__Summarize(
                leaves_count: total_leaves,
                candidate_count: candidate_pairs.length,
                tested_count: tested_count,
                collisions: collisions,
                untested: untested,
                control_ok: control_ok,
                incomplete: incomplete,
                stop_reason: stop_reason,
                elapsed_s: elapsed_s
            )
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Helpers (tested offline in BridgeCore)
# -----------------------------------------------------------------------------

        # True when two 3D AABBs ([min_x, min_y, min_z, max_x, max_y, max_z] in mm)
        # overlap strictly beyond tol_mm (negative tol ignores touching planes).
        def self.Na__Handlers__CollisionAudit__AabbOverlap?(b1, b2, tol_mm = NA_AABB_TOUCH_TOL_MM)
            return false unless b1 && b2 && b1.length == 6 && b2.length == 6

            (b1[0] - tol_mm) < b2[3] && (b2[0] - tol_mm) < b1[3] &&
                (b1[1] - tol_mm) < b2[4] && (b2[1] - tol_mm) < b1[4] &&
                (b1[2] - tol_mm) < b2[5] && (b2[2] - tol_mm) < b1[5]
        end

        def self.Na__Handlers__CollisionAudit__Summarize(leaves_count:, candidate_count:, tested_count:, collisions:, untested:,
                                                         control_ok:, incomplete:, stop_reason:, elapsed_s:)
            clean = collisions.empty? && untested.empty? && !incomplete && (control_ok != false)
            summary = if control_ok == false
                          'CONTROL FAILED: SketchUp solid intersect positive control returned no overlap.'
                      elsif !collisions.empty?
                          worst = collisions.first(3).map { |c| "#{c['a_name']} x #{c['b_name']} (#{c['volume_mm3']} mm3)" }.join('; ')
                          format('COLLISIONS: %d overlapping pair(s) found across %d tested pair(s) (%s).', collisions.length, tested_count, worst)
                      elsif incomplete || !untested.empty?
                          format('INCOMPLETE: 0 collisions in %d tested pair(s), %d untested pair(s)%s.',
                                 tested_count, untested.length, stop_reason ? " (#{stop_reason})" : '')
                      else
                          format('Clean: 0 collisions (0.0 mm3) across %d leaf solid(s), %d overlapping pair(s) tested in %.2f s.',
                                 leaves_count, tested_count, elapsed_s)
                      end

            result = {
                'clean'             => clean,
                'leaves_found'      => leaves_count,
                'candidate_pairs'   => candidate_count,
                'pairs_tested'      => tested_count,
                'collisions_found'  => collisions.length,
                'untested_pairs'    => untested.length,
                'incomplete'        => incomplete || !untested.empty?,
                'control_passed'    => control_ok,
                'elapsed_s'         => elapsed_s,
                'collisions'        => collisions,
                'summary'           => summary
            }
            result['untested'] = untested.first(50) unless untested.empty?
            result['stop_reason'] = stop_reason if stop_reason
            result
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | SketchUp Leaf Collection & Zero-Trace Intersect
# -----------------------------------------------------------------------------

        def self.na_collect_leaves(inst, parent_path, prefix, depth, max_depth, skip_helpers, include_hidden, out, max_leaves, ctx)
            return unless inst && inst.valid?
            return if !include_hidden && !na_shown?(inst)

            defn = inst.definition
            return unless defn

            display = inst.name.to_s.empty? ? defn.name.to_s : inst.name.to_s
            tag = Na__EntityResolver.Na__EntityResolver__TagDisplayName(inst.layer)
            return if skip_helpers && Na__Handlers__GeometryEdit.Na__Handlers__GeometryEdit__IsHelperName(display, tag)

            path_text = prefix.empty? ? display : "#{prefix} > #{display}"
            inst_path = parent_path + [inst]
            faces = defn.entities.grep(Sketchup::Face)

            if !faces.empty?
                if out.length >= max_leaves
                    raise Na__McpError.new('invalid_params',
                                           "Exceeded max_leaves (#{max_leaves}) while collecting leaf solids.",
                                           'Narrow ids to a single assembly or raise max_leaves.')
                end

                world_tr = na_world_transform(inst, inst_path, ctx)
                aabb = na_edge_endpoint_aabb_mm(defn, world_tr)
                if aabb
                    out << {
                        id: inst.persistent_id,
                        name: display,
                        path: path_text,
                        defn: defn,
                        world_tr: world_tr,
                        faces: faces.length,
                        manifold: inst.respond_to?(:manifold?) ? inst.manifold? : false,
                        aabb: aabb
                    }
                end
            end

            return if depth >= max_depth

            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_collect_leaves(child, inst_path, path_text, depth + 1, max_depth, skip_helpers, include_hidden, out, max_leaves, ctx)
            end
        end
        private_class_method :na_collect_leaves

        # Always read Edge endpoints: entities.grep(Sketchup::Vertex) returns [] in SketchUp Ruby.
        def self.na_edge_endpoint_aabb_mm(defn, world_tr)
            edges = defn.entities.grep(Sketchup::Edge)
            return nil if edges.empty?

            min_x = Float::INFINITY;  min_y = Float::INFINITY;  min_z = Float::INFINITY
            max_x = -Float::INFINITY; max_y = -Float::INFINITY; max_z = -Float::INFINITY
            seen = {}
            edges.each do |edge|
                [edge.start, edge.end].each do |vtx|
                    vid = vtx.entityID
                    next if seen[vid]

                    seen[vid] = true
                    pt = vtx.position.transform(world_tr)
                    x = pt.x.to_f * NA_MM_PER_INCH
                    y = pt.y.to_f * NA_MM_PER_INCH
                    z = pt.z.to_f * NA_MM_PER_INCH
                    min_x = x if x < min_x; max_x = x if x > max_x
                    min_y = y if y < min_y; max_y = y if y > max_y
                    min_z = z if z < min_z; max_z = z if z > max_z
                end
            end
            return nil unless min_x.finite?

            [min_x, min_y, min_z, max_x, max_y, max_z]
        end
        private_class_method :na_edge_endpoint_aabb_mm

        def self.na_build_candidate_pairs(leaves_a, leaves_b, max_pairs)
            pairs = []
            if leaves_b
                a_paths = {}
                leaves_a.each { |l| a_paths[l[:path]] = true }
                leaves_a.each do |la|
                    leaves_b.each do |lb|
                        next if a_paths[lb[:path]]
                        next unless self.Na__Handlers__CollisionAudit__AabbOverlap?(la[:aabb], lb[:aabb])

                        pairs << [la, lb]
                        if pairs.length > max_pairs
                            raise Na__McpError.new('invalid_params',
                                                   "Found more than max_pairs (#{max_pairs}) overlapping AABB pairs.",
                                                   'Narrow ids / cross_ids or raise max_pairs.')
                        end
                    end
                end
            else
                count = leaves_a.length
                (0...count).each do |i|
                    la = leaves_a[i]
                    ((i + 1)...count).each do |j|
                        lb = leaves_a[j]
                        next unless self.Na__Handlers__CollisionAudit__AabbOverlap?(la[:aabb], lb[:aabb])

                        pairs << [la, lb]
                        if pairs.length > max_pairs
                            raise Na__McpError.new('invalid_params',
                                                   "Found more than max_pairs (#{max_pairs}) overlapping AABB pairs.",
                                                   'Narrow ids to a single assembly or raise max_pairs.')
                        end
                    end
                end
            end
            pairs
        end
        private_class_method :na_build_candidate_pairs

        def self.na_make_flat_copy(work_ents, leaf, offset_vec = nil)
            grp = work_ents.add_group
            tr = offset_vec ? Geom::Transformation.translation(offset_vec) * leaf[:world_tr] : leaf[:world_tr]
            inst = grp.entities.add_instance(leaf[:defn], tr)
            inst.explode
            # Erase any nested sub-instances so only this leaf's own faces remain in the copy.
            nested = grp.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
            grp.entities.erase_entities(nested) unless nested.empty?
            grp
        end
        private_class_method :na_make_flat_copy

        def self.na_run_positive_control(work_ents, leaf, min_vol_mm3)
            # Use a tiny 3-axis diagonal shift so thin-walled hollow pipes/hoppers do not
            # stay 100% coplanar on their outer wall (SketchUp Solid#intersect rejects
            # fully coplanar coaxial shells) while guaranteeing real volumetric overlap.
            dx = [leaf[:aabb][3] - leaf[:aabb][0], 1.0].max
            dy = [leaf[:aabb][4] - leaf[:aabb][1], 1.0].max
            dz = [leaf[:aabb][5] - leaf[:aabb][2], 1.0].max
            sx = [[dx * 0.02, 0.4].min, 0.1].max
            sy = [[dy * 0.02, 0.4].min, 0.1].max
            sz = [[dz * 0.02, 0.4].min, 0.1].max
            vec = Geom::Vector3d.new(sx / NA_MM_PER_INCH, sy / NA_MM_PER_INCH, sz / NA_MM_PER_INCH)
            ga = na_make_flat_copy(work_ents, leaf)
            gb = na_make_flat_copy(work_ents, leaf, vec)
            return false unless ga.manifold? && gb.manifold?

            res = ga.intersect(gb)
            ok = res && res.valid? && res.volume.to_f * NA_CUBIC_MM_PER_CU_IN > min_vol_mm3
            res.erase! if res && res.valid?
            ga.erase! if ga && ga.valid?
            gb.erase! if gb && gb.valid?
            ok
        rescue StandardError
            false
        end
        private_class_method :na_run_positive_control

        def self.na_intersect_pair(work_ents, leaf_a, leaf_b, min_vol_mm3)
            ga = na_make_flat_copy(work_ents, leaf_a)
            gb = na_make_flat_copy(work_ents, leaf_b)
            return nil unless ga.valid? && gb.valid? && ga.manifold? && gb.manifold?

            res = ga.intersect(gb)
            hit = nil
            if res && res.valid? && res.respond_to?(:volume)
                vol_mm3 = res.volume.to_f * NA_CUBIC_MM_PER_CU_IN
                if vol_mm3 > min_vol_mm3
                    ctr = res.bounds.center
                    hit = {
                        'a_id'        => leaf_a[:id],
                        'a_name'      => leaf_a[:name],
                        'a_path'      => leaf_a[:path],
                        'b_id'        => leaf_b[:id],
                        'b_name'      => leaf_b[:name],
                        'b_path'      => leaf_b[:path],
                        'volume_mm3'  => vol_mm3.round(3),
                        'centroid_mm' => [
                            (ctr.x.to_f * NA_MM_PER_INCH).round(1),
                            (ctr.y.to_f * NA_MM_PER_INCH).round(1),
                            (ctr.z.to_f * NA_MM_PER_INCH).round(1)
                        ]
                    }
                end
            end
            res.erase! if res && res.valid?
            ga.erase! if ga && ga.valid?
            gb.erase! if gb && gb.valid?
            hit
        rescue StandardError
            ga.erase! if ga && ga.valid?
            gb.erase! if gb && gb.valid?
            nil
        end
        private_class_method :na_intersect_pair

        def self.na_world_transform(inst, inst_path, ctx)
            parent_chain = Na__Serializer.Na__Serializer__ContainerPath(ctx, inst_path.first)
            full_path = parent_chain + inst_path
            Na__Coordinates.Na__Coordinates__PlacementForPath(ctx[:model], full_path)
        rescue StandardError
            inst.transformation
        end
        private_class_method :na_world_transform

        def self.na_shown?(entity)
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
        private_class_method :na_shown?

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__CollisionAudit
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
