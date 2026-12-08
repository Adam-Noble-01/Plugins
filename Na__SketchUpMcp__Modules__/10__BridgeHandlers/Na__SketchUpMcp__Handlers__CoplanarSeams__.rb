# =============================================================================
# NA SKETCHUP MCP - HANDLERS - COPLANAR SEAM AUDIT & HIDE
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__CoplanarSeams__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__CoplanarSeams
# PURPOSE    : coplanar_seam_audit (read-only) and coplanar_seam_hide (mutating,
#              one undo step, supports dry_run): detects and hides visible
#              coplanar abutment seam edges between separate abutting solids
#              (e.g. vertical wall-to-parapet, horizontal cornice-to-deck)
#              strictly via edge.hidden = true so manifold solids stay intact.
# CREATED    : 08-Dec-2026 (1.0.55)
#
# SAFETY CONTRACT:
# - NEVER erases edges (only sets edge.hidden = true), preserving 100% manifold
#   solid integrity on every wall, fascia, cornice and parapet.
# - Shared ComponentDefinitions (instances.length > 1) are skipped and warned
#   unless make_unique: true is passed; when make_unique: true, each affected
#   instance is made unique first so sibling copies stay untouched.
# - All world coordinates and outward normals flow through Na__Serializer and
#   Na__Coordinates so open contexts, nested transforms and mirrored groups
#   evaluate identically.
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__CoplanarSeams

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_MM_PER_INCH               = 25.4
        NA_ORIENTATIONS              = %w[vertical horizontal sloped].freeze
        NA_DEFAULT_ORIENTATIONS      = %w[vertical horizontal].freeze
        NA_DEFAULT_PLANE_TOL_MM      = 1.0
        NA_DEFAULT_NORMAL_TOL_DEG    = 1.0
        NA_DEFAULT_MIN_OVERLAP_MM    = 5.0
        NA_DEFAULT_MAX_EDGES         = 500
        NA_DEFAULT_MAX_DEPTH         = 24
        NA_HORIZONTAL_NZ_MIN         = 0.9848  # within ~10 deg of +/-Z
        NA_VERTICAL_NZ_MAX           = 0.1736  # within ~10 deg of horizontal plane

        NA_DEFAULT_EXCLUDE_TAGS = [
            '00__', '01__', '02__', '05__', '06__',
            '24__', '25__', '14__', '15__', '28__', '29__',
            '85__', '100__'
        ].freeze

        NA_DEFAULT_EXCLUDE_NAMES = [
            'AWN', 'ADR', 'MopRoll', 'StandingSeam', 'Batten'
        ].freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Handlers (coplanar_seam_audit & coplanar_seam_hide)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__CoplanarSeams__Audit(params, ctx)
            na_run(params, ctx, false)
        end

        def self.Na__Handlers__CoplanarSeams__Hide(params, ctx)
            na_run(params, ctx, true)
        end

        def self.na_run(params, ctx, hide_mode)
            model                 = ctx[:model]
            unit                  = ctx[:unit]
            orientations          = na_parse_orientations(params)
            plane_tol_mm          = Na__Params.Na__Params__Number(params, 'plane_tol_mm', NA_DEFAULT_PLANE_TOL_MM, min: 0.01, max: 50.0)
            normal_tol_deg        = Na__Params.Na__Params__Number(params, 'normal_tol_deg', NA_DEFAULT_NORMAL_TOL_DEG, min: 0.01, max: 15.0)
            min_overlap_mm        = Na__Params.Na__Params__Number(params, 'min_overlap_mm', NA_DEFAULT_MIN_OVERLAP_MM, min: 0.1, max: 5000.0)
            require_same_material = Na__Params.Na__Params__Boolean(params, 'require_same_material', true)
            require_same_tag      = Na__Params.Na__Params__Boolean(params, 'require_same_tag', false)
            exclude_tag_patterns  = na_string_list(params, 'exclude_tag_patterns', NA_DEFAULT_EXCLUDE_TAGS)
            exclude_name_patterns = na_string_list(params, 'exclude_name_patterns', NA_DEFAULT_EXCLUDE_NAMES)
            max_edges             = Na__Params.Na__Params__Integer(params, 'max_edges', NA_DEFAULT_MAX_EDGES, min: 1, max: 10_000)
            make_unique           = hide_mode ? Na__Params.Na__Params__Boolean(params, 'make_unique', false) : false
            dry_run               = hide_mode ? Na__Params.Na__Params__Boolean(params, 'dry_run', false) : false

            roots = na_resolve_roots(model, params)
            containers = []
            edge_records = []
            roots.each do |inst|
                parent_path = Na__Serializer.Na__Serializer__ContainerPath(ctx, inst)
                na_collect_containers(
                    inst, parent_path, '', nil, nil, 0, NA_DEFAULT_MAX_DEPTH,
                    orientations, normal_tol_deg, exclude_tag_patterns, exclude_name_patterns,
                    ctx, containers, edge_records
                )
            end

            match_result = self.Na__Handlers__CoplanarSeams__MatchEdges(
                edge_records,
                plane_tol_mm: plane_tol_mm,
                normal_tol_deg: normal_tol_deg,
                min_overlap_mm: min_overlap_mm,
                require_same_material: require_same_material,
                require_same_tag: require_same_tag,
                max_edges: max_edges
            )

            matched_entries = match_result[:matched_edges]
            seam_groups = match_result[:seams].map do |group|
                sample_mm = group[:sample_world_mm]
                sample_pt = Geom::Point3d.new(sample_mm[0] / NA_MM_PER_INCH, sample_mm[1] / NA_MM_PER_INCH, sample_mm[2] / NA_MM_PER_INCH)
                {
                    'container_a'      => group[:container_a],
                    'container_b'      => group[:container_b],
                    'orientation'      => group[:orientation],
                    'normal'           => group[:normal].map { |v| v.round(4) + 0.0 },
                    'material_a'       => group[:material_a],
                    'material_b'       => group[:material_b],
                    'edge_count'       => group[:edge_count],
                    'max_overlap_mm'   => group[:max_overlap_mm].round(1),
                    'sample_world'     => Na__Units.Na__Units__PointOut(sample_pt, unit),
                    'sample_world_mm'  => sample_mm.map { |v| v.round(1) }
                }
            end

            hidden_count = 0
            would_hide_count = 0
            skipped_shared_defs = []

            if hide_mode
                hidden_count, would_hide_count, skipped_shared_defs = na_hide_matched_edges(matched_entries, make_unique, dry_run, ctx)
            else
                skipped_shared_defs = na_detect_shared_defs(matched_entries)
            end

            summary = na_build_summary(hide_mode, dry_run, seam_groups.length, matched_entries.length,
                                       hidden_count, would_hide_count, skipped_shared_defs.length, containers.length)

            result = {
                'seam_count'          => seam_groups.length,
                'seam_edge_count'     => matched_entries.length,
                'hidden_count'        => hidden_count,
                'skipped_shared_defs' => skipped_shared_defs,
                'containers_scanned'  => containers.length,
                'orientations'        => orientations,
                'truncated'           => match_result[:truncated],
                'units'               => unit,
                'seams'               => seam_groups,
                'summary'             => summary
            }
            if hide_mode
                result['dry_run'] = dry_run
                result['would_hide_count'] = would_hide_count if dry_run
            end
            result
        end
        private_class_method :na_run

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Plane & Segment Overlap Maths (tested offline in BridgeCore)
# -----------------------------------------------------------------------------

        # Classify a unit world normal into 'horizontal', 'vertical', or 'sloped'.
        def self.Na__Handlers__CoplanarSeams__ClassifyOrientation(normal)
            nz = normal[2].to_f.abs
            return 'horizontal' if nz >= NA_HORIZONTAL_NZ_MIN
            return 'vertical'   if nz <= NA_VERTICAL_NZ_MAX

            'sloped'
        end

        # True when tag matches an exclusion pattern. Patterns ending in '__' match
        # prefixes or '__<pat>' tokens so '00__' never falsely excludes '100__'.
        def self.Na__Handlers__CoplanarSeams__TagExcluded?(tag_name, patterns)
            return false if tag_name.nil? || tag_name.to_s.empty? || patterns.nil? || patterns.empty?

            down = tag_name.to_s.downcase
            patterns.any? do |pat|
                p_down = pat.to_s.downcase
                next false if p_down.empty?

                if p_down.end_with?('__')
                    down.start_with?(p_down) || down.include?("__#{p_down}")
                else
                    down.include?(p_down)
                end
            end
        end

        def self.Na__Handlers__CoplanarSeams__NameExcluded?(name, patterns)
            return false if name.nil? || name.to_s.empty? || patterns.nil? || patterns.empty?

            down = name.to_s.downcase
            patterns.any? do |pat|
                p_down = pat.to_s.downcase
                !p_down.empty? && down.include?(p_down)
            end
        end

        # Pure 3D collinear segment overlap check in mm.
        # Returns { overlap_mm:, midpoint_mm: } if segments A=(a1,a2) and B=(b1,b2)
        # are parallel within normal_tol_deg, lie within plane_tol_mm along the
        # overlapping sub-segment, and overlap by >= min_overlap_mm; else nil.
        def self.Na__Handlers__CoplanarSeams__SegmentOverlapMm(a1, a2, b1, b2, plane_tol_mm, normal_tol_deg, min_overlap_mm = 0.0)
            da = Na__LinearMath.Na__LinearMath__Subtract(a2, a1)
            db = Na__LinearMath.Na__LinearMath__Subtract(b2, b1)
            la = Na__LinearMath.Na__LinearMath__Length(da)
            lb = Na__LinearMath.Na__LinearMath__Length(db)
            return nil if la < 1.0e-4 || lb < 1.0e-4

            ua = Na__LinearMath.Na__LinearMath__Scale(da, 1.0 / la)
            ub = Na__LinearMath.Na__LinearMath__Scale(db, 1.0 / lb)
            cos_min = Math.cos(normal_tol_deg.to_f * Math::PI / 180.0)
            return nil if Na__LinearMath.Na__LinearMath__Dot(ua, ub).abs < cos_min

            tb1 = Na__LinearMath.Na__LinearMath__Dot(Na__LinearMath.Na__LinearMath__Subtract(b1, a1), ua)
            tb2 = Na__LinearMath.Na__LinearMath__Dot(Na__LinearMath.Na__LinearMath__Subtract(b2, a1), ua)
            b_min, b_max = tb1 <= tb2 ? [tb1, tb2] : [tb2, tb1]

            ov_start = b_min > 0.0 ? b_min : 0.0
            ov_end   = b_max < la  ? b_max : la
            overlap  = ov_end - ov_start
            return nil if overlap < min_overlap_mm.to_f - 1.0e-6 || overlap <= 1.0e-4

            pa_start = Na__LinearMath.Na__LinearMath__Add(a1, Na__LinearMath.Na__LinearMath__Scale(ua, ov_start))
            pa_end   = Na__LinearMath.Na__LinearMath__Add(a1, Na__LinearMath.Na__LinearMath__Scale(ua, ov_end))

            d_start = na_point_to_segment_dist(pa_start, b1, ub, lb)
            return nil if d_start > plane_tol_mm.to_f

            d_end = na_point_to_segment_dist(pa_end, b1, ub, lb)
            return nil if d_end > plane_tol_mm.to_f

            t_mid = (ov_start + ov_end) * 0.5
            mid = Na__LinearMath.Na__LinearMath__Add(a1, Na__LinearMath.Na__LinearMath__Scale(ua, t_mid))
            { overlap_mm: overlap, midpoint_mm: mid }
        end

        def self.na_point_to_segment_dist(pt, seg_start, seg_unit, seg_len)
            rel = Na__LinearMath.Na__LinearMath__Subtract(pt, seg_start)
            proj = Na__LinearMath.Na__LinearMath__Dot(rel, seg_unit)
            clamped = proj < 0.0 ? 0.0 : (proj > seg_len ? seg_len : proj)
            closest = Na__LinearMath.Na__LinearMath__Add(seg_start, Na__LinearMath.Na__LinearMath__Scale(seg_unit, clamped))
            Na__LinearMath.Na__LinearMath__Length(Na__LinearMath.Na__LinearMath__Subtract(pt, closest))
        end
        private_class_method :na_point_to_segment_dist

        # Pure coplanar seam matcher over plain edge records (unit-tested offline).
        # Each edge_record hash contains:
        #   :edge_key, :container_key, :container_info, :orientation, :normal ([nx,ny,nz]),
        #   :plane_d_mm, :p1_mm, :p2_mm, :material, :tag, and optional live :edge, :inst, :defn.
        def self.Na__Handlers__CoplanarSeams__MatchEdges(edge_records,
                                                         plane_tol_mm: NA_DEFAULT_PLANE_TOL_MM,
                                                         normal_tol_deg: NA_DEFAULT_NORMAL_TOL_DEG,
                                                         min_overlap_mm: NA_DEFAULT_MIN_OVERLAP_MM,
                                                         require_same_material: true,
                                                         require_same_tag: false,
                                                         max_edges: NA_DEFAULT_MAX_EDGES)
            cos_min = Math.cos(normal_tol_deg.to_f * Math::PI / 180.0)
            tol = plane_tol_mm.to_f

            by_container = {}
            edge_records.each do |rec|
                ck = rec[:container_key]
                entry = (by_container[ck] ||= { key: ck, edges: [], xmin: Float::INFINITY, ymin: Float::INFINITY, zmin: Float::INFINITY,
                                                xmax: -Float::INFINITY, ymax: -Float::INFINITY, zmax: -Float::INFINITY })
                entry[:edges] << rec
                [rec[:p1_mm], rec[:p2_mm]].each do |pt|
                    entry[:xmin] = pt[0] if pt[0] < entry[:xmin]; entry[:xmax] = pt[0] if pt[0] > entry[:xmax]
                    entry[:ymin] = pt[1] if pt[1] < entry[:ymin]; entry[:ymax] = pt[1] if pt[1] > entry[:ymax]
                    entry[:zmin] = pt[2] if pt[2] < entry[:zmin]; entry[:zmax] = pt[2] if pt[2] > entry[:zmax]
                end
            end

            containers = by_container.values
            matched_by_key = {}
            seam_groups = {}
            truncated = false

            n_c = containers.length
            (0...n_c).each do |i|
                break if truncated

                ca = containers[i]
                ((i + 1)...n_c).each do |j|
                    break if truncated

                    cb = containers[j]
                    next if ca[:xmax] + tol < cb[:xmin] || cb[:xmax] + tol < ca[:xmin]
                    next if ca[:ymax] + tol < cb[:ymin] || cb[:ymax] + tol < ca[:ymin]
                    next if ca[:zmax] + tol < cb[:zmin] || cb[:zmax] + tol < ca[:zmin]

                    ca[:edges].each do |ea|
                        break if truncated

                        ea_x0, ea_x1 = ea[:p1_mm][0] <= ea[:p2_mm][0] ? [ea[:p1_mm][0], ea[:p2_mm][0]] : [ea[:p2_mm][0], ea[:p1_mm][0]]
                        ea_y0, ea_y1 = ea[:p1_mm][1] <= ea[:p2_mm][1] ? [ea[:p1_mm][1], ea[:p2_mm][1]] : [ea[:p2_mm][1], ea[:p1_mm][1]]
                        ea_z0, ea_z1 = ea[:p1_mm][2] <= ea[:p2_mm][2] ? [ea[:p1_mm][2], ea[:p2_mm][2]] : [ea[:p2_mm][2], ea[:p1_mm][2]]

                        cb[:edges].each do |eb|
                            next unless ea[:orientation] == eb[:orientation]
                            next if require_same_material && ea[:material].to_s != eb[:material].to_s
                            next if require_same_tag && ea[:tag].to_s != eb[:tag].to_s

                            # Same outward normal direction (rejects opposite back-to-back or tilted planes).
                            ndot = Na__LinearMath.Na__LinearMath__Dot(ea[:normal], eb[:normal])
                            next if ndot < cos_min

                            eb_x0, eb_x1 = eb[:p1_mm][0] <= eb[:p2_mm][0] ? [eb[:p1_mm][0], eb[:p2_mm][0]] : [eb[:p2_mm][0], eb[:p1_mm][0]]
                            next if ea_x1 + tol < eb_x0 || eb_x1 + tol < ea_x0

                            eb_y0, eb_y1 = eb[:p1_mm][1] <= eb[:p2_mm][1] ? [eb[:p1_mm][1], eb[:p2_mm][1]] : [eb[:p2_mm][1], eb[:p1_mm][1]]
                            next if ea_y1 + tol < eb_y0 || eb_y1 + tol < ea_y0

                            eb_z0, eb_z1 = eb[:p1_mm][2] <= eb[:p2_mm][2] ? [eb[:p1_mm][2], eb[:p2_mm][2]] : [eb[:p2_mm][2], eb[:p1_mm][2]]
                            next if ea_z1 + tol < eb_z0 || eb_z1 + tol < ea_z0

                            ov = self.Na__Handlers__CoplanarSeams__SegmentOverlapMm(
                                ea[:p1_mm], ea[:p2_mm], eb[:p1_mm], eb[:p2_mm],
                                tol, normal_tol_deg, min_overlap_mm
                            )
                            next unless ov

                            # Confirm overlap midpoint lies on BOTH face planes within plane_tol_mm.
                            mid = ov[:midpoint_mm]
                            dist_a = (Na__LinearMath.Na__LinearMath__Dot(mid, ea[:normal]) - ea[:plane_d_mm]).abs
                            dist_b = (Na__LinearMath.Na__LinearMath__Dot(mid, eb[:normal]) - eb[:plane_d_mm]).abs
                            next if dist_a > tol || dist_b > tol

                            # Record both edges up to max_edges.
                            [ea, eb].each do |rec|
                                next if matched_by_key.key?(rec[:edge_key])

                                if matched_by_key.length >= max_edges
                                    truncated = true
                                    break
                                end
                                matched_by_key[rec[:edge_key]] = rec
                            end

                            pair_key = [ea[:container_key], eb[:container_key]].sort.join('||') + "::#{ea[:orientation]}"
                            grp = seam_groups[pair_key]
                            if grp.nil?
                                seam_groups[pair_key] = {
                                    container_a: ea[:container_info],
                                    container_b: eb[:container_info],
                                    orientation: ea[:orientation],
                                    normal: ea[:normal],
                                    material_a: ea[:material],
                                    material_b: eb[:material],
                                    edge_keys: { ea[:edge_key] => true, eb[:edge_key] => true },
                                    max_overlap_mm: ov[:overlap_mm],
                                    sample_world_mm: mid
                                }
                            else
                                grp[:edge_keys][ea[:edge_key]] = true
                                grp[:edge_keys][eb[:edge_key]] = true
                                if ov[:overlap_mm] > grp[:max_overlap_mm]
                                    grp[:max_overlap_mm] = ov[:overlap_mm]
                                    grp[:sample_world_mm] = mid
                                end
                            end

                            break if truncated
                        end
                    end
                end
            end

            seams_out = seam_groups.values.map do |grp|
                {
                    container_a: grp[:container_a],
                    container_b: grp[:container_b],
                    orientation: grp[:orientation],
                    normal: grp[:normal],
                    material_a: grp[:material_a],
                    material_b: grp[:material_b],
                    edge_count: grp[:edge_keys].length,
                    max_overlap_mm: grp[:max_overlap_mm],
                    sample_world_mm: grp[:sample_world_mm]
                }
            end

            {
                matched_edges: matched_by_key.values,
                seams: seams_out,
                truncated: truncated
            }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | SketchUp Traversal & Edge Hiding Helpers
# -----------------------------------------------------------------------------

        def self.na_parse_orientations(params)
            raw = Na__Params.Na__Params__Array(params, 'orientations', NA_DEFAULT_ORIENTATIONS, min_items: 1, max_items: 3)
            raw.map(&:to_s).uniq.each do |orient|
                next if NA_ORIENTATIONS.include?(orient)

                raise Na__McpError.new('invalid_params', "Unknown orientation '#{orient}'.",
                                       "Allowed orientations: #{NA_ORIENTATIONS.join(', ')}.")
            end
        end
        private_class_method :na_parse_orientations

        def self.na_string_list(params, key, default_list)
            arr = Na__Params.Na__Params__Array(params, key, default_list, max_items: 100)
            arr.map { |item| item.to_s.strip }.reject(&:empty?)
        end
        private_class_method :na_string_list

        def self.na_resolve_roots(model, params)
            unless Na__Params.Na__Params__Has(params, 'ids')
                return model.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) && na_entity_shown?(e) }
            end

            raw = Na__Params.Na__Params__Array(params, 'ids', nil, required: true, min_items: 1, max_items: 500)
            raw.map do |token|
                if token.is_a?(Integer) || (token.is_a?(Float) && token == token.floor)
                    Na__EntityResolver.Na__EntityResolver__RequireInstance(model, token.to_i, 'ids')
                elsif token.is_a?(String) && !token.strip.empty?
                    na_find_instance_by_name(model, token.strip)
                else
                    raise Na__McpError.new('invalid_params', "Invalid entry #{token.inspect} in 'ids'.",
                                           'Pass persistent ids (integers) or group/component names (strings).')
                end
            end.uniq
        end
        private_class_method :na_resolve_roots

        def self.na_find_instance_by_name(model, target_name)
            needle = target_name.downcase
            roots = model.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
            exact = roots.find { |inst| na_name_matches?(inst, needle) }
            return exact if exact

            # Fall back to breadth-first search through nested instances.
            queue = roots.dup
            visited = 0
            while !queue.empty? && visited < 50_000
                cur = queue.shift
                visited += 1
                next unless cur && cur.valid? && cur.definition

                cur.definition.entities.each do |child|
                    next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)
                    return child if na_name_matches?(child, needle)

                    queue << child
                end
            end

            raise Na__McpError.new('not_found', "No group or component named '#{target_name}'.",
                                   'Check entity_query or outliner_tree for exact names or persistent ids.')
        end
        private_class_method :na_find_instance_by_name

        def self.na_name_matches?(inst, needle_down)
            return true if inst.name.to_s.downcase == needle_down
            return true if inst.is_a?(Sketchup::ComponentInstance) && inst.definition.name.to_s.downcase == needle_down

            false
        end
        private_class_method :na_name_matches?

        def self.na_collect_containers(inst, parent_path, prefix, inherited_mat, inherited_tag,
                                       depth, max_depth, orientations, normal_tol_deg,
                                       exclude_tags, exclude_names, ctx, containers, edge_records)
            return unless inst && inst.valid?
            return unless na_entity_shown?(inst)

            defn = inst.definition
            return unless defn

            display = Na__EntityResolver.Na__EntityResolver__DisplayName(inst)
            display = "Group_#{inst.persistent_id}" if display.empty?
            raw_tag = inst.layer ? inst.layer.name.to_s : 'Untagged'
            tag_disp = Na__EntityResolver.Na__EntityResolver__TagDisplayName(inst.layer) || 'Untagged'
            effective_tag = (inst.layer && inst.layer != ctx[:model].layers[0]) ? tag_disp : (inherited_tag || 'Untagged')
            effective_mat = inst.material ? inst.material.name.to_s : inherited_mat

            return if self.Na__Handlers__CoplanarSeams__TagExcluded?(raw_tag, exclude_tags)
            return if self.Na__Handlers__CoplanarSeams__TagExcluded?(tag_disp, exclude_tags)
            return if self.Na__Handlers__CoplanarSeams__NameExcluded?(display, exclude_names)
            return if self.Na__Handlers__CoplanarSeams__NameExcluded?(defn.name.to_s, exclude_names)

            inst_path = parent_path + [inst]
            path_label = prefix.empty? ? display : "#{prefix} > #{display}"
            faces = defn.entities.grep(Sketchup::Face).select { |f| na_entity_shown?(f) }

            unless faces.empty?
                world = Na__Serializer.Na__Serializer__ToWorld(ctx, inst_path)
                to_world = world[:transform]
                container_key = inst_path.map(&:persistent_id).join('/')
                container_info = {
                    'id'   => inst.persistent_id,
                    'name' => display,
                    'path' => path_label,
                    'tag'  => effective_tag
                }
                containers << container_info

                cos_coplanar = Math.cos(normal_tol_deg.to_f * Math::PI / 180.0)
                face_normals = {}
                faces.each do |face|
                    face_normals[face] = Na__Serializer.Na__Serializer__WorldNormal(face.normal, world)
                end

                # Track unique (edge, orientation, normal-bucket) so we don't duplicate the same edge.
                seen_local = {}
                faces.each do |face|
                    wn = face_normals[face]
                    orient = self.Na__Handlers__CoplanarSeams__ClassifyOrientation(wn)
                    next unless orientations.include?(orient)

                    verts = face.outer_loop.vertices
                    next if verts.empty?

                    v0_w = to_world * verts.first.position
                    v0_mm = [v0_w.x.to_f * NA_MM_PER_INCH, v0_w.y.to_f * NA_MM_PER_INCH, v0_w.z.to_f * NA_MM_PER_INCH]
                    plane_d_mm = Na__LinearMath.Na__LinearMath__Dot(wn, v0_mm)
                    face_mat = face.material ? face.material.name.to_s : (effective_mat || 'DEFAULT')

                    face.edges.each do |edge|
                        next if edge.hidden? || edge.soft?
                        next unless na_entity_shown?(edge)
                        next unless na_boundary_edge_for_face?(edge, face, wn, face_normals, world, cos_coplanar)

                        dedupe_key = "#{edge.entityID}:#{orient}:#{face_mat}"
                        next if seen_local[dedupe_key]

                        seen_local[dedupe_key] = true
                        p1_w = to_world * edge.start.position
                        p2_w = to_world * edge.end.position
                        p1_mm = [p1_w.x.to_f * NA_MM_PER_INCH, p1_w.y.to_f * NA_MM_PER_INCH, p1_w.z.to_f * NA_MM_PER_INCH]
                        p2_mm = [p2_w.x.to_f * NA_MM_PER_INCH, p2_w.y.to_f * NA_MM_PER_INCH, p2_w.z.to_f * NA_MM_PER_INCH]
                        next if Na__LinearMath.Na__LinearMath__Length(Na__LinearMath.Na__LinearMath__Subtract(p2_mm, p1_mm)) < 0.1

                        edge_records << {
                            edge_key: "#{container_key}:#{edge.entityID}",
                            container_key: container_key,
                            container_info: container_info,
                            orientation: orient,
                            normal: wn,
                            plane_d_mm: plane_d_mm,
                            p1_mm: p1_mm,
                            p2_mm: p2_mm,
                            material: face_mat,
                            tag: effective_tag,
                            edge: edge,
                            inst: inst,
                            defn: defn
                        }
                    end
                end
            end

            return if depth >= max_depth

            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_collect_containers(
                    child, inst_path, path_label, effective_mat, effective_tag,
                    depth + 1, max_depth, orientations, normal_tol_deg,
                    exclude_tags, exclude_names, ctx, containers, edge_records
                )
            end
        end
        private_class_method :na_collect_containers

        # True when edge is a border (1 face) or a boundary where an adjacent face
        # bends out of the face's plane (dihedral angle > normal_tol_deg).
        def self.na_boundary_edge_for_face?(edge, face, face_wn, face_normals, world, cos_coplanar)
            adj = edge.faces
            return true if adj.length <= 1

            adj.any? do |other|
                next false if other == face

                other_wn = face_normals[other] || Na__Serializer.Na__Serializer__WorldNormal(other.normal, world)
                Na__LinearMath.Na__LinearMath__Dot(face_wn, other_wn) < cos_coplanar
            end
        end
        private_class_method :na_boundary_edge_for_face?

        def self.na_detect_shared_defs(matched_entries)
            shared = {}
            matched_entries.each do |rec|
                defn = rec[:defn]
                next unless defn && defn.instances.length > 1

                entry = (shared[defn] ||= {
                    'definition'     => defn.name.to_s,
                    'instance_count' => defn.instances.length,
                    'instance_id'    => rec[:inst].persistent_id,
                    'name'           => rec[:container_info]['name'],
                    'edge_count'     => 0
                })
                entry['edge_count'] += 1
            end
            shared.values
        end
        private_class_method :na_detect_shared_defs

        def self.na_hide_matched_edges(matched_entries, make_unique, dry_run, ctx)
            by_inst = {}
            matched_entries.each do |rec|
                inst = rec[:inst]
                next unless inst && inst.valid?

                (by_inst[inst] ||= []) << rec
            end

            hidden_count = 0
            would_hide_count = 0
            skipped_shared = []

            by_inst.each do |inst, recs|
                defn = inst.definition
                next unless defn

                is_shared = defn.instances.length > 1
                if is_shared && !make_unique
                    skipped_shared << {
                        'definition'     => defn.name.to_s,
                        'instance_count' => defn.instances.length,
                        'instance_id'    => inst.persistent_id,
                        'name'           => recs.first[:container_info]['name'],
                        'edge_count'     => recs.length
                    }
                    next
                end

                if dry_run
                    would_hide_count += recs.count { |r| r[:edge] && r[:edge].valid? && !r[:edge].hidden? }
                    next
                end

                if is_shared && make_unique
                    # Record local vertex keys BEFORE make_unique clones the definition.
                    target_keys = {}
                    recs.each do |r|
                        next unless r[:edge] && r[:edge].valid?

                        target_keys[na_local_edge_key(r[:edge])] = true
                    end
                    inst.make_unique
                    inst.definition.entities.grep(Sketchup::Edge).each do |ed|
                        next if ed.hidden?
                        next unless target_keys[na_local_edge_key(ed)]

                        ed.hidden = true
                        hidden_count += 1
                    end
                else
                    recs.each do |r|
                        ed = r[:edge]
                        next unless ed && ed.valid? && !ed.hidden?

                        ed.hidden = true
                        hidden_count += 1
                    end
                end
            end

            unless skipped_shared.empty?
                names = skipped_shared.first(5).map { |s| "#{s['definition']} (#{s['instance_count']} copies)" }.join(', ')
                ctx[:warnings] << "Skipped #{skipped_shared.length} shared ComponentDefinition(s) (#{names}); pass make_unique: true to split and hide those seams safely."
            end

            [hidden_count, would_hide_count, skipped_shared]
        end
        private_class_method :na_hide_matched_edges

        def self.na_local_edge_key(edge)
            p1 = edge.start.position.to_a.map { |v| (v.to_f * 10_000.0).round }
            p2 = edge.end.position.to_a.map { |v| (v.to_f * 10_000.0).round }
            (p1 <=> p2) <= 0 ? [p1, p2] : [p2, p1]
        end
        private_class_method :na_local_edge_key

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

        def self.na_build_summary(hide_mode, dry_run, seam_count, edge_count, hidden_count, would_hide_count, skipped_count, containers_scanned)
            if hide_mode && dry_run
                extra = skipped_count > 0 ? "; would skip #{skipped_count} shared definition(s)" : ''
                "[DRY RUN] Would hide #{would_hide_count} coplanar seam edge(s) across #{seam_count} seam pair(s) (0 edges modified, #{containers_scanned} containers scanned#{extra})."
            elsif hide_mode
                extra = skipped_count > 0 ? "; skipped #{skipped_count} shared definition(s)" : ''
                "Hid #{hidden_count} coplanar seam edge(s) across #{seam_count} seam pair(s) (#{containers_scanned} containers scanned#{extra})."
            elsif seam_count.zero?
                "Clean: 0 visible coplanar seams across #{containers_scanned} scanned container(s)."
            else
                "Found #{seam_count} coplanar seam pair(s) (#{edge_count} visible edge(s)) across #{containers_scanned} container(s)."
            end
        end
        private_class_method :na_build_summary

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__CoplanarSeams
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
