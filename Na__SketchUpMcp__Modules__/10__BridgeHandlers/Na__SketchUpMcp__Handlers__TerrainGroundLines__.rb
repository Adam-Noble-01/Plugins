# =============================================================================
# NA SKETCHUP MCP - HANDLERS - TERRAIN GROUND LINES (terrain_ground_lines)
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__TerrainGroundLines__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__TerrainGroundLines
# PURPOSE    : Generate crisp, non-sticking, exterior-only wall-ground
#              intersection linework (Terrain__WallGroundIntersections__)
#              against upward-facing terrain top surfaces without modifying
#              a single vertex, edge or face of the terrain geometry.
# CREATED    : 03-Dec-2026 (1.0.54, Spink & Goodman 64260 retrospective)
#
# HOW IT WORKS:
# 1. Walks visible upward-facing faces (world_normal.z >= min_upward_nz) inside
#    terrain_id (read-only) and triangulates them into a temporary world-space
#    scratch group. The real terrain solid is NEVER passed to intersect_with.
# 2. Walks visible ground-contacting leaves under target_ids (skipping hidden
#    items, hidden tags and optional elevated trim/roof/glass name substrings).
# 3. Intersects each target leaf against the temporary top-terrain surface into
#    a scratch edge group.
# 4. Optionally clips out buried interior segments via +Z odd-even raycast
#    occlusion against closed target solids, drops vertical/tiny slivers, and
#    merges overlapping or touching collinear 3D segments.
# 5. Replaces any previous group_name under parent_id (when replace_existing is
#    true) and writes one flat, edges-only group (0 faces, 0 subgroups), painted
#    in edge_material (default MTE102__LineColour__SoftBlack__L20) with
#    casts_shadows = false.
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__TerrainGroundLines

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_DEFAULT_GROUP_NAME    = 'Terrain__WallGroundIntersections__'.freeze
        NA_DEFAULT_EDGE_MATERIAL = 'MTE102__LineColour__SoftBlack__L20'.freeze
        NA_DEFAULT_EDGE_RGB      = [51, 51, 51].freeze
        NA_MM_PER_INCH           = 25.4
        NA_INCHES_PER_MM         = 1.0 / 25.4

        # Elevated trim/hardware/roof/glass/linework name substrings skipped from
        # wall-ground intersection by default (never define exterior ground seams).
        NA_DEFAULT_EXCLUDE_NAMES = %w[
            roof chimney bargeboard soffit eaves canopy bracket kneebrace
            hopper collarear wallclip glass balustrade handrail spigot
            postcap trellis pergola window linework soilbed soilfill
            raisedslab wallgroundintersections
        ].freeze

        # Subset still allowed as solid occluders (soil beds & raised slabs hide
        # buried interior foundation/planter seams beneath or behind them).
        NA_OCCLUDER_KEEP_NAMES = %w[soilbed soilfill raisedslab].freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Handler (terrain_ground_lines)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__TerrainGroundLines__Generate(params, ctx)
            model = ctx[:model]
            unit  = ctx[:unit]
            started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

            terrain_id = Na__Params.Na__Params__Integer(params, 'terrain_id', nil, required: true, min: 1)
            target_ids = Na__Params.Na__Params__IdArray(params, 'target_ids', required: true)
            group_name = Na__Params.Na__Params__String(params, 'group_name', NA_DEFAULT_GROUP_NAME)
            if group_name.strip.empty?
                raise Na__McpError.new('invalid_params', 'group_name cannot be empty.',
                                       "Pass a name such as '#{NA_DEFAULT_GROUP_NAME}'.")
            end

            replace_existing     = Na__Params.Na__Params__Boolean(params, 'replace_existing', true)
            min_upward_nz        = Na__Params.Na__Params__Number(params, 'min_upward_nz', 0.2, min: 0.01, max: 0.99)
            clip_occluded        = Na__Params.Na__Params__Boolean(params, 'clip_occluded', true)
            probe_offset_mm      = Na__Params.Na__Params__Number(params, 'probe_offset_mm', 14.0, min: 2.0, max: 100.0)
            dedupe_tol_mm        = Na__Params.Na__Params__Number(params, 'dedupe_tol_mm', 0.8, min: 0.1, max: 20.0)
            min_edge_mm          = Na__Params.Na__Params__Number(params, 'min_edge_mm', 2.0, min: 0.5, max: 50.0)
            casts_shadows        = Na__Params.Na__Params__Boolean(params, 'casts_shadows', false)
            dry_run              = Na__Params.Na__Params__Boolean(params, 'dry_run', false)
            use_default_excludes = Na__Params.Na__Params__Boolean(params, 'use_default_excludes', true)
            tag_name             = Na__Params.Na__Params__String(params, 'tag', 'Untagged')

            min_z_mm = if Na__Params.Na__Params__Has(params, 'min_z')
                           Na__Units.Na__Units__ToInches(Na__Params.Na__Params__Number(params, 'min_z', nil, required: true), unit, 'min_z') * NA_MM_PER_INCH
                       else
                           nil
                       end

            extra_excludes = Na__Params.Na__Params__Array(params, 'exclude_names', [], max_items: 100).map { |v| v.to_s.strip.downcase }.reject(&:empty?)
            intersect_excludes = (use_default_excludes ? NA_DEFAULT_EXCLUDE_NAMES : []) + extra_excludes
            occluder_excludes  = intersect_excludes.reject { |tok| NA_OCCLUDER_KEEP_NAMES.include?(tok) }

            terrain_inst = Na__EntityResolver.Na__EntityResolver__RequireInstance(model, terrain_id, 'terrain_id')
            target_insts = target_ids.map { |tid| Na__EntityResolver.Na__EntityResolver__RequireInstance(model, tid, 'target_ids') }

            terrain_parent_path = Na__Serializer.Na__Serializer__ContainerPath(ctx, terrain_inst)
            terrain_path = terrain_parent_path + [terrain_inst]

            # Resolve output container: explicit parent_id, else terrain_id's parent when
            # terrain_id is nested (e.g. SUB__Terrain__GroundMass -> LANDSCAPE__Terrain__Primative),
            # else terrain_id itself when it is already a root container.
            resolved_parent_id = if Na__Params.Na__Params__Has(params, 'parent_id')
                                     Na__Params.Na__Params__Integer(params, 'parent_id', nil, required: true, min: 0)
                                 elsif terrain_parent_path.any?
                                     terrain_parent_path.last.persistent_id
                                 else
                                     terrain_inst.persistent_id
                                 end
            parent = Na__Coordinates.Na__Coordinates__ResolveContainer(model, resolved_parent_id, nil, ctx[:warnings])

            edge_material = na_resolve_edge_material(model, params, ctx[:warnings])
            target_layer  = Na__EntityResolver.Na__EntityResolver__ResolveTag(model, tag_name, false, ctx[:warnings])

            # Snapshot terrain face/edge counts before work so we guarantee 0 mutations on terrain_id.
            before_counts = na_count_faces_and_edges(terrain_inst)

            # 1. Extract upward-facing visible top faces from terrain_id (read-only).
            top_faces = []
            na_collect_terrain_top_faces(terrain_inst, terrain_path, min_upward_nz, min_z_mm, group_name, ctx, top_faces)
            if top_faces.empty?
                raise Na__McpError.new('invalid_params', "No visible upward-facing terrain faces (normal.z >= #{min_upward_nz}) found inside terrain_id #{terrain_id}.",
                                       'Check terrain_id points to the ground mass group, lower min_upward_nz, or check min_z.')
            end
            terrain_z_min = top_faces.map { |tf| tf[:zmin] }.min
            terrain_z_max = top_faces.map { |tf| tf[:zmax] }.max

            # 2. Collect ground-contacting leaves & occluders under target_ids.
            leaves = []
            occluders = []
            target_insts.each do |root|
                next if root == terrain_inst

                root_name = Na__EntityResolver.Na__EntityResolver__DisplayName(root)
                root_name = "Entity_#{root.persistent_id}" if root_name.empty?
                root_path = Na__Serializer.Na__Serializer__ContainerPath(ctx, root) + [root]
                na_collect_target_leaves(root, root_path, root_name, terrain_inst, group_name,
                                         terrain_z_min, terrain_z_max, intersect_excludes, occluder_excludes,
                                         clip_occluded, ctx, leaves, occluders)
            end

            raw_kept = []
            raw_total = 0
            per_target_raw = Hash.new(0)
            tmp_top_grp = nil
            scratch_grp = nil

            begin
                # 3. Build temporary world-space triangulated copy of ONLY visible top terrain faces.
                #    Added at model.entities (world space in every active context).
                tmp_top_grp = model.entities.add_group
                tmp_top_grp.name = '__NA_TMP__TerrainTopCopy__'
                top_ents = tmp_top_grp.entities
                top_faces.each do |tf|
                    tf[:tris].each do |tri|
                        begin
                            top_ents.add_face(na_pt_mm(tri[0]), na_pt_mm(tri[1]), na_pt_mm(tri[2]))
                        rescue ArgumentError, StandardError
                            # Ignore degenerate micro-sliver triangles
                        end
                    end
                end

                # 4. Intersect each target leaf against tmp_top_grp into a scratch group.
                scratch_grp = model.entities.add_group
                scratch_grp.name = '__NA_TMP__GroundLineScratch__'
                id_tr = Geom::Transformation.new

                leaves.each do |leaf|
                    scratch_grp.entities.clear!
                    leaf[:ents].intersect_with(false, leaf[:to_world], scratch_grp.entities, id_tr, false, [tmp_top_grp])
                    edges = scratch_grp.entities.grep(Sketchup::Edge)
                    next if edges.empty?

                    raw_total += edges.size
                    per_target_raw[leaf[:root_name]] += edges.size
                    na_filter_leaf_edges(edges, leaf[:root_name], top_faces, occluders,
                                         min_edge_mm, min_z_mm, clip_occluded, probe_offset_mm, raw_kept)
                end
            ensure
                scratch_grp.erase! if scratch_grp && scratch_grp.valid?
                tmp_top_grp.erase! if tmp_top_grp && tmp_top_grp.valid?
            end

            # 5. Merge overlapping/touching collinear segments and deduplicate.
            merged_segs = self.Na__Handlers__TerrainGroundLines__MergeCollinearSegments(raw_kept, 0.25, dedupe_tol_mm, min_edge_mm)

            per_target_merged = Hash.new(0)
            merged_segs.each { |seg| per_target_merged[seg[:root]] += 1 }

            after_counts = na_count_faces_and_edges(terrain_inst)
            terrain_unchanged = (before_counts == after_counts)
            unless terrain_unchanged
                raise Na__McpError.new('operation_failed', 'Safety abort: terrain face/edge counts changed during intersection.',
                                       'The router aborted the operation; report this bug with the model structure.')
            end

            elapsed = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(2)

            if dry_run
                return {
                    'dry_run' => true,
                    'group_name' => group_name,
                    'parent_id' => parent[:owner] ? parent[:owner].persistent_id : 0,
                    'edge_count' => merged_segs.length,
                    'raw_edge_count' => raw_total,
                    'kept_before_merge' => raw_kept.length,
                    'per_target_edges' => per_target_merged,
                    'per_target_raw' => per_target_raw,
                    'terrain_top_faces' => top_faces.length,
                    'leaves_intersected' => leaves.length,
                    'occluders_used' => occluders.length,
                    'terrain_unchanged' => terrain_unchanged,
                    'seconds' => elapsed,
                    'summary' => "Dry run: would generate #{merged_segs.length} exterior ground intersection edge(s) across #{leaves.length} leaf group(s) in #{elapsed} s (terrain untouched)."
                }
            end

            # 6. Remove old group_name under parent if replace_existing is true.
            replaced_old_ids = []
            if replace_existing
                parent[:entities].grep(Sketchup::Group).select { |g| g.name == group_name }.each do |old_grp|
                    replaced_old_ids << old_grp.persistent_id
                    old_grp.erase! if old_grp.valid?
                end
            end

            # 7. Emit fresh, flat, non-sticking edges-only group in parent's reported coordinates.
            wgi = parent[:entities].add_group
            Na__Coordinates.Na__Coordinates__PinGroupToIdentity(wgi)
            wgi.name  = group_name
            wgi.layer = target_layer
            wgi_ents  = wgi.entities

            emitted_by_target = Hash.new(0)
            merged_segs.each do |seg|
                p1_world = na_pt_mm(seg[:p1])
                p2_world = na_pt_mm(seg[:p2])
                p1_rep = Na__Coordinates.Na__Coordinates__WorldToReported(p1_world, parent[:to_world])
                p2_rep = Na__Coordinates.Na__Coordinates__WorldToReported(p2_world, parent[:to_world])
                next if p1_rep.distance(p2_rep) < (min_edge_mm * 0.5 * NA_INCHES_PER_MM)

                ed = wgi_ents.add_line(p1_rep, p2_rep)
                emitted_by_target[seg[:root]] += 1 if ed && ed.valid?
            end

            wgi_edges = wgi_ents.grep(Sketchup::Edge)
            wgi_edges.each do |ed|
                ed.material      = edge_material
                ed.layer         = target_layer
                ed.soft          = false
                ed.smooth        = false
                ed.hidden        = false
                ed.casts_shadows = casts_shadows
            end

            face_count = wgi_ents.grep(Sketchup::Face).length
            ctx[:warnings] << "#{group_name} unexpectedly closed #{face_count} face(s); inspect dense overlapping edges." if face_count > 0

            {
                'id' => wgi.persistent_id,
                'name' => wgi.name,
                'parent_id' => parent[:owner] ? parent[:owner].persistent_id : 0,
                'edge_count' => wgi_edges.length,
                'face_count' => face_count,
                'edge_material' => edge_material ? edge_material.name : nil,
                'tag' => Na__EntityResolver.Na__EntityResolver__TagDisplayName(target_layer),
                'casts_shadows' => casts_shadows,
                'replaced_old_ids' => replaced_old_ids,
                'raw_edge_count' => raw_total,
                'kept_before_merge' => raw_kept.length,
                'per_target_edges' => emitted_by_target,
                'terrain_top_faces' => top_faces.length,
                'leaves_intersected' => leaves.length,
                'occluders_used' => occluders.length,
                'terrain_unchanged' => terrain_unchanged,
                'dry_run' => false,
                'seconds' => elapsed,
                'summary' => "Generated #{wgi_edges.length} non-sticking ground intersection edge(s) in '#{group_name}' (id #{wgi.persistent_id}) across #{leaves.length} leaf group(s) in #{elapsed} s (removed #{replaced_old_ids.length} old group(s), terrain untouched)."
            }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Geometry Helpers (no SketchUp API; unit-tested offline)
# -----------------------------------------------------------------------------

        # 2D point-in-triangle (XY) + linear Z interpolation; returns Z (mm) or nil.
        def self.Na__Handlers__TerrainGroundLines__TriZAtXY(tri, px, py, eps = 1.0e-4)
            a, b, c = tri
            ax = a[0]; ay = a[1]; az = a[2]
            bx = b[0]; by = b[1]; bz = b[2]
            cx = c[0]; cy = c[1]; cz = c[2]
            v0x = cx - ax; v0y = cy - ay
            v1x = bx - ax; v1y = by - ay
            v2x = px - ax; v2y = py - ay
            den = v0x * v1y - v1x * v0y
            return nil if den.abs < 1.0e-9

            inv = 1.0 / den
            u = (v2x * v1y - v1x * v2y) * inv
            v = (v0x * v2y - v2x * v0y) * inv
            return nil if u < -eps || v < -eps || (u + v) > 1.0 + eps

            az + u * (cz - az) + v * (bz - az)
        end

        # Odd-even +Z raycast against closed occluder solids: true if strictly inside ANY solid.
        def self.Na__Handlers__TerrainGroundLines__PointInsideOccluders(occluders, px, py, pz)
            # Tiny deterministic XY jitter avoids exact hits on shared triangle seam edges.
            qx = px + 0.137
            qy = py + 0.193
            occluders.each do |occ|
                next if qx < occ[:xmin] - 0.5 || qx > occ[:xmax] + 0.5
                next if qy < occ[:ymin] - 0.5 || qy > occ[:ymax] + 0.5
                next if pz < occ[:zmin] - 0.5 || pz > occ[:zmax] + 0.5

                crossings = 0
                occ[:tris].each do |tri|
                    z = self.Na__Handlers__TerrainGroundLines__TriZAtXY(tri, qx, qy, 1.0e-5)
                    crossings += 1 if z && z > pz
                end
                return true if crossings.odd?
            end
            false
        end

        # Canonicalise, deduplicate and merge overlapping/touching collinear 3D segments (mm).
        def self.Na__Handlers__TerrainGroundLines__MergeCollinearSegments(raw_segs, ang_tol_deg = 0.25, dist_tol_mm = 0.8, min_len_mm = 1.5)
            cos_min = Math.cos(ang_tol_deg * Math::PI / 180.0)
            dist_sq_max = dist_tol_mm * dist_tol_mm

            normed = []
            raw_segs.each do |seg|
                p1 = seg[:p1]
                p2 = seg[:p2]
                dx = p2[0] - p1[0]
                dy = p2[1] - p1[1]
                dz = p2[2] - p1[2]
                len = Math.sqrt(dx * dx + dy * dy + dz * dz)
                next if len < min_len_mm

                ux = dx / len
                uy = dy / len
                uz = dz / len
                if ux < -1.0e-4 || (ux.abs <= 1.0e-4 && uy < -1.0e-4) || (ux.abs <= 1.0e-4 && uy.abs <= 1.0e-4 && uz < 0.0)
                    ux = -ux; uy = -uy; uz = -uz
                    p1, p2 = p2, p1
                end
                t1 = p1[0] * ux + p1[1] * uy + p1[2] * uz
                t2 = p2[0] * ux + p2[1] * uy + p2[2] * uz
                t1, t2 = t2, t1 if t1 > t2
                ox = p1[0] - t1 * ux
                oy = p1[1] - t1 * uy
                oz = p1[2] - t1 * uz
                normed << { u: [ux, uy, uz], o: [ox, oy, oz], t1: t1, t2: t2, root: seg[:root] }
            end

            buckets = []
            normed.each do |seg|
                u = seg[:u]
                o = seg[:o]
                found = nil
                buckets.each do |bucket|
                    bu = bucket[:u]
                    bo = bucket[:o]
                    dot = u[0] * bu[0] + u[1] * bu[1] + u[2] * bu[2]
                    next if dot < cos_min

                    ddx = o[0] - bo[0]
                    ddy = o[1] - bo[1]
                    ddz = o[2] - bo[2]
                    next if (ddx * ddx + ddy * ddy + ddz * ddz) > dist_sq_max

                    found = bucket
                    break
                end
                if found
                    found[:intervals] << [seg[:t1], seg[:t2], seg[:root]]
                else
                    buckets << { u: u, o: o, intervals: [[seg[:t1], seg[:t2], seg[:root]]] }
                end
            end

            merged = []
            gap_tol = [dist_tol_mm, 1.0].max
            buckets.each do |bucket|
                u = bucket[:u]
                o = bucket[:o]
                ivs = bucket[:intervals].sort_by { |iv| iv[0] }
                cur_s, cur_e, cur_r = ivs.first
                ivs[1..-1].each do |s, e, r|
                    if s <= cur_e + gap_tol
                        cur_e = e if e > cur_e
                    else
                        merged << na_interval_segment(o, u, cur_s, cur_e, cur_r)
                        cur_s = s; cur_e = e; cur_r = r
                    end
                end
                merged << na_interval_segment(o, u, cur_s, cur_e, cur_r)
            end
            merged
        end

        def self.na_interval_segment(origin, dir, t_start, t_end, root_name)
            {
                p1: [origin[0] + t_start * dir[0], origin[1] + t_start * dir[1], origin[2] + t_start * dir[2]],
                p2: [origin[0] + t_end * dir[0],   origin[1] + t_end * dir[1],   origin[2] + t_end * dir[2]],
                root: root_name
            }
        end
        private_class_method :na_interval_segment

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private SketchUp Collection & Filtering Helpers
# -----------------------------------------------------------------------------

        def self.na_pt_mm(arr)
            Geom::Point3d.new(arr[0] * NA_INCHES_PER_MM, arr[1] * NA_INCHES_PER_MM, arr[2] * NA_INCHES_PER_MM)
        end
        private_class_method :na_pt_mm

        def self.na_resolve_edge_material(model, params, warnings)
            if Na__Params.Na__Params__Has(params, 'edge_material')
                return Na__EntityResolver.Na__EntityResolver__ResolveMaterial(model, params['edge_material'], warnings)
            end

            existing = model.materials[NA_DEFAULT_EDGE_MATERIAL]
            return existing if existing

            mat = model.materials.add(NA_DEFAULT_EDGE_MATERIAL)
            mat.color = Sketchup::Color.new(*NA_DEFAULT_EDGE_RGB)
            warnings << "Created default edge material '#{NA_DEFAULT_EDGE_MATERIAL}' (#333333) because it was not in the model."
            mat
        end
        private_class_method :na_resolve_edge_material

        def self.na_count_faces_and_edges(instance)
            faces = 0
            edges = 0
            stack = [instance]
            visited_defs = {}
            while (inst = stack.pop)
                defn = inst.definition
                next unless defn
                next if visited_defs[defn]

                visited_defs[defn] = true
                defn.entities.each do |ent|
                    if ent.is_a?(Sketchup::Face)
                        faces += 1
                    elsif ent.is_a?(Sketchup::Edge)
                        edges += 1
                    elsif Na__EntityResolver.Na__EntityResolver__IsInstance(ent)
                        stack << ent
                    end
                end
            end
            [faces, edges]
        end
        private_class_method :na_count_faces_and_edges

        def self.na_face_world_tris_mm(face, to_world)
            mesh = face.mesh(0)
            tris = []
            (1..mesh.count_polygons).each do |pi|
                idxs = mesh.polygon_at(pi)
                next unless idxs && idxs.length >= 3

                p0 = to_world * mesh.point_at(idxs[0].abs)
                p1 = to_world * mesh.point_at(idxs[1].abs)
                p2 = to_world * mesh.point_at(idxs[2].abs)
                tris << [
                    [p0.x.to_f * NA_MM_PER_INCH, p0.y.to_f * NA_MM_PER_INCH, p0.z.to_f * NA_MM_PER_INCH],
                    [p1.x.to_f * NA_MM_PER_INCH, p1.y.to_f * NA_MM_PER_INCH, p1.z.to_f * NA_MM_PER_INCH],
                    [p2.x.to_f * NA_MM_PER_INCH, p2.y.to_f * NA_MM_PER_INCH, p2.z.to_f * NA_MM_PER_INCH]
                ]
            end
            tris
        end
        private_class_method :na_face_world_tris_mm

        def self.na_collect_terrain_top_faces(instance, path, min_upward_nz, min_z_mm, group_name, ctx, out)
            return if instance.hidden?
            return if instance.layer && !instance.layer.visible?

            world = Na__Serializer.Na__Serializer__ToWorld(ctx, path)
            to_world = world[:transform]
            ents = instance.definition.entities

            ents.grep(Sketchup::Face).each do |face|
                next if face.hidden?
                next if face.layer && !face.layer.visible?

                wn = Na__Serializer.Na__Serializer__WorldNormal(face.normal, world)
                next unless wn[2] >= min_upward_nz

                tris = na_face_world_tris_mm(face, to_world)
                next if tris.empty?

                pts = tris.flatten(1)
                zs = pts.map { |p| p[2] }
                z_min = zs.min
                z_max = zs.max
                next if min_z_mm && z_max < min_z_mm

                xs = pts.map { |p| p[0] }
                ys = pts.map { |p| p[1] }
                out << {
                    tris: tris,
                    xmin: xs.min, xmax: xs.max,
                    ymin: ys.min, ymax: ys.max,
                    zmin: z_min,  zmax: z_max
                }
            end

            ents.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                cname = Na__EntityResolver.Na__EntityResolver__DisplayName(child)
                next if cname == group_name || cname.downcase.include?('linework')

                na_collect_terrain_top_faces(child, path + [child], min_upward_nz, min_z_mm, group_name, ctx, out)
            end
        end
        private_class_method :na_collect_terrain_top_faces

        def self.na_collect_target_leaves(instance, path, root_name, terrain_inst, group_name,
                                          terrain_z_min, terrain_z_max, intersect_excludes, occluder_excludes,
                                          clip_occluded, ctx, leaves, occluders)
            return if instance == terrain_inst
            return if instance.hidden?
            return if instance.layer && !instance.layer.visible?

            ename = Na__EntityResolver.Na__EntityResolver__DisplayName(instance)
            return if ename == group_name

            ename_down = ename.downcase
            world = Na__Serializer.Na__Serializer__ToWorld(ctx, path)
            to_world = world[:transform]
            ents = instance.definition.entities

            faces = ents.grep(Sketchup::Face).reject { |f| f.hidden? || (f.layer && !f.layer.visible?) }
            if faces.any?
                verts = ents.grep(Sketchup::Edge).flat_map { |ed| [ed.start, ed.end] }.uniq
                if verts.any?
                    wpts = verts.map { |v| to_world * v.position }
                    xs = wpts.map { |p| p.x.to_f * NA_MM_PER_INCH }
                    ys = wpts.map { |p| p.y.to_f * NA_MM_PER_INCH }
                    zs = wpts.map { |p| p.z.to_f * NA_MM_PER_INCH }
                    zmin = zs.min
                    zmax = zs.max

                    if zmin <= terrain_z_max + 50.0 && zmax >= terrain_z_min - 50.0
                        if clip_occluded && !occluder_excludes.any? { |tok| ename_down.include?(tok) }
                            cap_tris = []
                            faces.each do |face|
                                wn = Na__Serializer.Na__Serializer__WorldNormal(face.normal, world)
                                next if wn[2].abs < 0.05

                                na_face_world_tris_mm(face, to_world).each { |t| cap_tris << t }
                            end
                            unless cap_tris.empty?
                                occluders << {
                                    name: ename, root: root_name,
                                    xmin: xs.min, xmax: xs.max,
                                    ymin: ys.min, ymax: ys.max,
                                    zmin: zmin,   zmax: zmax,
                                    tris: cap_tris
                                }
                            end
                        end

                        unless intersect_excludes.any? { |tok| ename_down.include?(tok) }
                            leaves << {
                                root_name: root_name,
                                name: ename,
                                ents: ents,
                                to_world: to_world,
                                xmin: xs.min, xmax: xs.max,
                                ymin: ys.min, ymax: ys.max,
                                zmin: zmin,   zmax: zmax
                            }
                        end
                    end
                end
            end

            ents.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_collect_target_leaves(child, path + [child], root_name, terrain_inst, group_name,
                                         terrain_z_min, terrain_z_max, intersect_excludes, occluder_excludes,
                                         clip_occluded, ctx, leaves, occluders)
            end
        end
        private_class_method :na_collect_target_leaves

        def self.na_terrain_top_z_at(top_faces, px, py)
            best_z = nil
            top_faces.each do |tf|
                next if px < tf[:xmin] - 1.0 || px > tf[:xmax] + 1.0
                next if py < tf[:ymin] - 1.0 || py > tf[:ymax] + 1.0

                tf[:tris].each do |tri|
                    z = self.Na__Handlers__TerrainGroundLines__TriZAtXY(tri, px, py, 1.0e-4)
                    best_z = z if z && (best_z.nil? || z > best_z)
                end
            end
            best_z
        end
        private_class_method :na_terrain_top_z_at

        def self.na_on_any_top_face?(top_faces, px, py, pz, tol_z = 3.5)
            top_faces.each do |tf|
                next if px < tf[:xmin] - 2.0 || px > tf[:xmax] + 2.0
                next if py < tf[:ymin] - 2.0 || py > tf[:ymax] + 2.0
                next if pz < tf[:zmin] - tol_z || pz > tf[:zmax] + tol_z

                tf[:tris].each do |tri|
                    z = self.Na__Handlers__TerrainGroundLines__TriZAtXY(tri, px, py, 1.0e-3)
                    return true if z && (z - pz).abs <= tol_z
                end
            end
            false
        end
        private_class_method :na_on_any_top_face?

        def self.na_filter_leaf_edges(edges, root_name, top_faces, occluders,
                                      min_edge_mm, min_z_mm, clip_occluded, probe_offset_mm, raw_kept)
            edges.each do |ed|
                p1_su = ed.start.position
                p2_su = ed.end.position
                p1 = [p1_su.x.to_f * NA_MM_PER_INCH, p1_su.y.to_f * NA_MM_PER_INCH, p1_su.z.to_f * NA_MM_PER_INCH]
                p2 = [p2_su.x.to_f * NA_MM_PER_INCH, p2_su.y.to_f * NA_MM_PER_INCH, p2_su.z.to_f * NA_MM_PER_INCH]
                dx = p2[0] - p1[0]
                dy = p2[1] - p1[1]
                dz = p2[2] - p1[2]
                h_len = Math.hypot(dx, dy)
                len3  = Math.sqrt(dx * dx + dy * dy + dz * dz)

                next if len3 < min_edge_mm
                next if h_len < 1.0e-3 || (dz.abs > 1.0 && h_len < 1.5)

                mz = 0.5 * (p1[2] + p2[2])
                next if min_z_mm && mz < min_z_mm

                unless clip_occluded
                    raw_kept << { p1: p1, p2: p2, root: root_name }
                    next
                end

                nx = -dy / h_len
                ny =  dx / h_len
                n_sub = [[(len3 / 40.0).ceil, 1].max, 40].min
                vis_flags = Array.new(n_sub, false)

                n_sub.times do |si|
                    tm = (si + 0.5) / n_sub.to_f
                    sx = p1[0] + tm * dx
                    sy = p1[1] + tm * dy
                    sz = p1[2] + tm * dz
                    next if min_z_mm && sz < min_z_mm
                    next unless na_on_any_top_face?(top_faces, sx, sy, sz, 3.5)

                    [1.0, -1.0].each do |sgn|
                        qx = sx + sgn * probe_offset_mm * nx
                        qy = sy + sgn * probe_offset_mm * ny
                        z_gnd = na_terrain_top_z_at(top_faces, qx, qy)
                        next unless z_gnd
                        next unless (z_gnd - sz).abs <= 40.0
                        next if self.Na__Handlers__TerrainGroundLines__PointInsideOccluders(occluders, qx, qy, z_gnd + 25.0)

                        vis_flags[si] = true
                        break
                    end
                end

                si = 0
                while si < n_sub
                    if vis_flags[si]
                        sj = si
                        sj += 1 while sj < n_sub && vis_flags[sj]
                        t_a = si.to_f / n_sub
                        t_b = sj.to_f / n_sub
                        pa = [p1[0] + t_a * dx, p1[1] + t_a * dy, p1[2] + t_a * dz]
                        pb = [p1[0] + t_b * dx, p1[1] + t_b * dy, p1[2] + t_b * dz]
                        raw_kept << { p1: pa, p2: pb, root: root_name }
                        si = sj
                    else
                        si += 1
                    end
                end
            end
        end
        private_class_method :na_filter_leaf_edges

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__TerrainGroundLines
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
