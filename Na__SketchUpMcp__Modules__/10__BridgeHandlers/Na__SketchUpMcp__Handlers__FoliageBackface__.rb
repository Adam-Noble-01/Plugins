# =============================================================================
# NA SKETCHUP MCP - HANDLERS - BOTANICAL LEAF BACK-FACE AUDIT & REPAIR
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__FoliageBackface__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__FoliageBackface
# PURPOSE    : foliage_backface_audit (read-only) and foliage_backface_repair
#              (mutating, one undo step, idempotent, supports dry_run):
#              recursively scans visible furniture (28__) and interior decor
#              (29__) to arbitrary depth (catching nested plants/vases inside
#              sideboards, tables and niches), detects open-sheet botanical
#              foliage definitions missing SUB__LeafBackSheet, and builds an
#              offset reversed-winding white front-facing back-sheet child group
#              so zero red back-faces ever show on leaves or petals.
# CREATED    : 08-Dec-2026 (1.0.55)
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__FoliageBackface

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_MM_PER_INCH           = 25.4
        NA_BACK_SHEET_NAME       = 'SUB__LeafBackSheet'.freeze
        NA_DEFAULT_OFFSET_MM     = 0.8
        NA_DEFAULT_SOFTEN_DEG    = 22.5
        NA_DEFAULT_EDGE_COLOUR   = 'MTE104__LineColour__MidGrey__L60'.freeze
        NA_DEFAULT_EDGE_RGB      = [153, 153, 153].freeze
        NA_DEFAULT_MAX_DEPTH     = 32

        NA_STOREY_TAG_RE         = /\A9[0-3]__/.freeze
        NA_DEFAULT_ROOT_TAG_RE   = /\A(?:28__|29__)/.freeze
        NA_BOTANICAL_RE          = /leaf|leaves|foliage|plant|fern|palm|sprig|branch|stem|flower|petal|vase|botanical|bush|tree|19_4|MAT160/i.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Handlers (foliage_backface_audit & foliage_backface_repair)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__FoliageBackface__Audit(params, ctx)
            na_run(params, ctx, false)
        end

        def self.Na__Handlers__FoliageBackface__Repair(params, ctx)
            na_run(params, ctx, true)
        end

        def self.na_run(params, ctx, repair_mode)
            model       = ctx[:model]
            unit        = ctx[:unit]
            offset_mm   = Na__Params.Na__Params__Number(params, 'offset_mm', NA_DEFAULT_OFFSET_MM, min: 0.05, max: 20.0)
            edge_colour = Na__Params.Na__Params__String(params, 'edge_colour', NA_DEFAULT_EDGE_COLOUR)
            soften_deg  = Na__Params.Na__Params__Number(params, 'soften_deg', NA_DEFAULT_SOFTEN_DEG, min: 0.0, max: 90.0)
            dry_run     = repair_mode ? Na__Params.Na__Params__Boolean(params, 'dry_run', false) : false

            roots = na_resolve_roots(model, params, ctx)
            state = {
                seen_defs: {},
                scanned_defs: 0,
                already_repaired: [],
                flagged: []
            }

            roots.each do |entry|
                na_walk_recursive(
                    entry[:inst], entry[:parent_path], entry[:prefix], false,
                    0, NA_DEFAULT_MAX_DEPTH, ctx, state
                )
            end

            repaired_rows = []
            faces_created_total = 0
            edges_softened_total = 0

            if repair_mode && !state[:flagged].empty?
                edge_mat = dry_run ? nil : na_resolve_edge_material(model, edge_colour, ctx[:warnings])
                state[:flagged].each do |item|
                    if dry_run
                        repaired_rows << na_item_summary(item, 'would_repair', item[:open_faces].length, 0)
                        faces_created_total += item[:open_faces].length
                    else
                        created, softened = na_create_back_sheet(model, item, offset_mm, edge_mat, soften_deg, ctx)
                        faces_created_total += created
                        edges_softened_total += softened
                        repaired_rows << na_item_summary(item, created > 0 ? 'repaired' : 'skipped_empty', created, softened)
                    end
                end
            end

            flagged_rows = state[:flagged].map do |item|
                {
                    'id'              => item[:inst].persistent_id,
                    'name'            => item[:display],
                    'definition'      => item[:defn].name.to_s,
                    'path'            => item[:path_label],
                    'tag'             => item[:tag],
                    'copies'          => item[:defn].instances.length,
                    'open_face_count' => item[:open_faces].length,
                    'border_edges'    => item[:border_edges],
                    'matched_reason'  => item[:reason]
                }
            end

            clean = state[:flagged].empty?
            summary = if repair_mode && dry_run
                          "[DRY RUN] Would repair #{repaired_rows.length} botanical definition(s) (+#{faces_created_total} back-sheet face(s); 0 definitions modified; #{state[:already_repaired].length} already had #{NA_BACK_SHEET_NAME})."
                      elsif repair_mode
                          "Repaired #{repaired_rows.length} botanical definition(s) (+#{faces_created_total} back-sheet face(s), #{edges_softened_total} softened edge(s); #{state[:already_repaired].length} already had #{NA_BACK_SHEET_NAME})."
                      elsif clean
                          "Clean: 0 unrepaired botanical open-sheet definitions across #{state[:scanned_defs]} scanned definition(s) (#{state[:already_repaired].length} already have #{NA_BACK_SHEET_NAME})."
                      else
                          "FAIL: #{flagged_rows.length} botanical open-sheet definition(s) missing #{NA_BACK_SHEET_NAME} (#{state[:already_repaired].length} already repaired)."
                      end

            result = {
                'clean'                  => (repair_mode && !dry_run) ? true : clean,
                'definitions_scanned'    => state[:scanned_defs],
                'flagged_count'          => flagged_rows.length,
                'already_repaired_count' => state[:already_repaired].length,
                'already_repaired'       => state[:already_repaired],
                'flagged'                => flagged_rows,
                'offset_mm'              => offset_mm,
                'edge_colour'            => edge_colour,
                'soften_deg'             => soften_deg,
                'units'                  => unit,
                'summary'                => summary
            }
            if repair_mode
                result['dry_run'] = dry_run
                if dry_run
                    result['repaired_count'] = 0
                    result['would_repair_count'] = repaired_rows.length
                    result['faces_created'] = 0
                    result['would_create_faces'] = faces_created_total
                    result['edges_softened'] = 0
                else
                    result['repaired_count'] = repaired_rows.length
                    result['faces_created'] = faces_created_total
                    result['edges_softened'] = edges_softened_total
                end
                result['repaired'] = repaired_rows
            end
            result
        end
        private_class_method :na_run

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Vertex-Normal Offset & Reversed-Winding Maths (offline-tested)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__FoliageBackface__IsBotanicalLabel?(text)
            return false if text.nil? || text.to_s.empty?

            NA_BOTANICAL_RE.match?(text.to_s)
        end

        def self.Na__Handlers__FoliageBackface__DihedralDegrees(n1, n2)
            u1 = Na__LinearMath.Na__LinearMath__Normalize(n1)
            u2 = Na__LinearMath.Na__LinearMath__Normalize(n2)
            dot = Na__LinearMath.Na__LinearMath__Dot(u1, u2)
            dot = -1.0 if dot < -1.0
            dot = 1.0 if dot > 1.0
            Math.acos(dot) * 180.0 / Math::PI
        end

        # Pure Ruby back-sheet generator (tested offline in Tests__BridgeCore).
        # vertices_map: { vid => [x, y, z] }
        # faces_list:   [ { outer: [vid0, vid1, ...], normal: [nx, ny, nz] }, ... ]
        # offset_val:   positive offset distance (same units as vertices_map);
        #               each vertex shifts by -offset_val * unit_averaged_vertex_normal,
        #               and every face's outer loop is reversed so its FRONT face
        #               faces outward away from the original leaf back-face.
        def self.Na__Handlers__FoliageBackface__BuildBackSheetMesh(vertices_map, faces_list, offset_val)
            normal_sums = Hash.new { |h, k| h[k] = [0.0, 0.0, 0.0] }
            first_normal = {}

            faces_list.each do |face|
                un = Na__LinearMath.Na__LinearMath__Normalize(face[:normal])
                next if Na__LinearMath.Na__LinearMath__Length(un) < 1.0e-9

                face[:outer].each do |vid|
                    sum = normal_sums[vid]
                    sum[0] += un[0]
                    sum[1] += un[1]
                    sum[2] += un[2]
                    first_normal[vid] ||= un
                end
            end

            vertex_normals = {}
            offset_vertices = {}
            shift = offset_val.to_f

            vertices_map.each do |vid, pos|
                sum = normal_sums[vid]
                unit_n = Na__LinearMath.Na__LinearMath__Normalize(sum)
                if Na__LinearMath.Na__LinearMath__Length(unit_n) < 1.0e-9
                    unit_n = first_normal[vid] || [0.0, 0.0, 1.0]
                end
                vertex_normals[vid] = unit_n
                offset_vertices[vid] = [
                    pos[0].to_f - shift * unit_n[0],
                    pos[1].to_f - shift * unit_n[1],
                    pos[2].to_f - shift * unit_n[2]
                ]
            end

            reversed_faces = faces_list.map do |face|
                rev_ids = face[:outer].reverse
                rev_pts = rev_ids.map { |vid| offset_vertices[vid] }
                un = Na__LinearMath.Na__LinearMath__Normalize(face[:normal])
                {
                    vertex_ids: rev_ids,
                    points: rev_pts,
                    expected_normal: [-un[0], -un[1], -un[2]]
                }
            end

            {
                vertex_normals: vertex_normals,
                offset_vertices: offset_vertices,
                reversed_faces: reversed_faces
            }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | SketchUp Traversal & Back-Sheet Creation
# -----------------------------------------------------------------------------

        def self.na_resolve_roots(model, params, ctx)
            if Na__Params.Na__Params__Has(params, 'ids')
                raw = Na__Params.Na__Params__Array(params, 'ids', nil, required: true, min_items: 1, max_items: 500)
                return raw.map do |token|
                    inst = if token.is_a?(Integer) || (token.is_a?(Float) && token == token.floor)
                               Na__EntityResolver.Na__EntityResolver__RequireInstance(model, token.to_i, 'ids')
                           elsif token.is_a?(String) && !token.strip.empty?
                               na_find_by_name(model, token.strip)
                           else
                               raise Na__McpError.new('invalid_params', "Invalid entry #{token.inspect} in 'ids'.",
                                                      'Pass persistent ids (integers) or entity names (strings).')
                           end
                    parent_path = Na__Serializer.Na__Serializer__ContainerPath(ctx, inst)
                    { inst: inst, parent_path: parent_path, prefix: '' }
                end.uniq { |entry| entry[:inst].persistent_id }
            end

            # Default: all visible roots on 28__ProposedBuilding__Furniture & 29__ProposedBuilding__InteriorDecor
            # (both at model root and direct/nested children inside 90..93 storey containers).
            roots = []
            model.entities.each do |entity|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(entity)
                next unless na_entity_shown?(entity)

                tag = na_tag_name(entity, model)
                if NA_DEFAULT_ROOT_TAG_RE.match?(tag)
                    roots << { inst: entity, parent_path: [], prefix: '' }
                elsif NA_STOREY_TAG_RE.match?(tag)
                    storey_name = na_display_name(entity)
                    entity.definition.entities.each do |child|
                        next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)
                        next unless na_entity_shown?(child)

                        ctag = na_tag_name(child, model)
                        if NA_DEFAULT_ROOT_TAG_RE.match?(ctag)
                            roots << { inst: child, parent_path: [entity], prefix: storey_name }
                        end
                    end
                end
            end
            roots
        end
        private_class_method :na_resolve_roots

        def self.na_find_by_name(model, target_name)
            needle = target_name.downcase
            queue = model.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
            visited = 0
            while !queue.empty? && visited < 50_000
                cur = queue.shift
                visited += 1
                next unless cur && cur.valid? && cur.definition
                return cur if cur.name.to_s.downcase == needle || (cur.is_a?(Sketchup::ComponentInstance) && cur.definition.name.to_s.downcase == needle)

                cur.definition.entities.each do |child|
                    queue << child if Na__EntityResolver.Na__EntityResolver__IsInstance(child)
                end
            end
            raise Na__McpError.new('not_found', "No group or component named '#{target_name}'.",
                                   'Check entity_query or outliner_tree for exact names or persistent ids.')
        end
        private_class_method :na_find_by_name

        def self.na_walk_recursive(inst, parent_path, prefix, ancestor_botanical, depth, max_depth, ctx, state)
            return unless inst && inst.valid?
            return unless na_entity_shown?(inst)

            defn = inst.definition
            return unless defn

            display = na_display_name(inst)
            return if display == NA_BACK_SHEET_NAME

            path_label = prefix.empty? ? display : "#{prefix} > #{display}"
            tag = na_tag_name(inst, ctx[:model])
            inst_path = parent_path + [inst]

            own_botanical = self.Na__Handlers__FoliageBackface__IsBotanicalLabel?(display) ||
                            self.Na__Handlers__FoliageBackface__IsBotanicalLabel?(defn.name.to_s) ||
                            self.Na__Handlers__FoliageBackface__IsBotanicalLabel?(tag)
            is_botanical = ancestor_botanical || own_botanical

            unless state[:seen_defs][defn]
                state[:seen_defs][defn] = true
                state[:scanned_defs] += 1

                has_back_sheet = defn.entities.grep(Sketchup::Group).any? { |g| g.name == NA_BACK_SHEET_NAME }
                if has_back_sheet
                    state[:already_repaired] << {
                        'id'         => inst.persistent_id,
                        'name'       => display,
                        'definition' => defn.name.to_s,
                        'path'       => path_label
                    }
                else
                    faces = defn.entities.grep(Sketchup::Face).select { |f| na_entity_shown?(f) }
                    unless faces.empty?
                        mat_botanical = faces.any? do |f|
                            (f.material && self.Na__Handlers__FoliageBackface__IsBotanicalLabel?(f.material.name)) ||
                                (f.back_material && self.Na__Handlers__FoliageBackface__IsBotanicalLabel?(f.back_material.name))
                        end
                        if is_botanical || mat_botanical
                            open_faces, border_edges = na_open_sheet_faces(faces)
                            unless open_faces.empty?
                                reason = if mat_botanical
                                             'botanical face material + open-sheet faces'
                                         elsif own_botanical
                                             'botanical container/definition name + open-sheet faces'
                                         else
                                             'nested inside botanical parent + open-sheet faces'
                                         end
                                state[:flagged] << {
                                    inst: inst,
                                    defn: defn,
                                    inst_path: inst_path,
                                    display: display,
                                    path_label: path_label,
                                    tag: tag,
                                    open_faces: open_faces,
                                    border_edges: border_edges,
                                    reason: reason
                                }
                            end
                        end
                    end
                end
            end

            return if depth >= max_depth

            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_walk_recursive(child, inst_path, path_label, is_botanical, depth + 1, max_depth, ctx, state)
            end
        end
        private_class_method :na_walk_recursive

        # Partition visible faces into connected face shells and keep only open-sheet
        # shells (those with at least one border edge where edge.faces.length == 1).
        # Watertight solid vases/pots in the same definition are left untouched.
        def self.na_open_sheet_faces(faces)
            face_set = {}
            faces.each { |f| face_set[f] = true }

            visited = {}
            open_faces = []
            total_border_edges = 0

            faces.each do |seed|
                next if visited[seed]

                comp = []
                queue = [seed]
                visited[seed] = true
                comp_edges = {}

                while (cur = queue.shift)
                    comp << cur
                    cur.edges.each do |ed|
                        comp_edges[ed] = true
                        ed.faces.each do |nbr|
                            next unless face_set[nbr] && !visited[nbr]

                            visited[nbr] = true
                            queue << nbr
                        end
                    end
                end

                border_cnt = comp_edges.keys.count { |ed| ed.faces.length == 1 }
                if border_cnt > 0
                    open_faces.concat(comp)
                    total_border_edges += border_cnt
                end
            end

            [open_faces, total_border_edges]
        end
        private_class_method :na_open_sheet_faces

        def self.na_create_back_sheet(model, item, offset_mm, edge_mat, soften_deg, ctx)
            defn = item[:defn]
            open_faces = item[:open_faces]
            return [0, 0] if open_faces.empty?

            # Account for instance world scale so world offset matches offset_mm accurately.
            world = Na__Serializer.Na__Serializer__ToWorld(ctx, item[:inst_path])
            parts = Na__Coordinates.Na__Coordinates__Decompose(world[:transform])
            avg_scale = parts[:scale].map(&:abs).sum / 3.0
            avg_scale = 1.0 if avg_scale < 1.0e-6
            offset_in = (offset_mm.to_f / NA_MM_PER_INCH) / avg_scale

            # Gather vertices and faces in defn's reported space.
            vertices_map = {}
            coord_to_vid = {}
            faces_list = []

            open_faces.each do |face|
                vids = face.outer_loop.vertices.map do |vtx|
                    vid = vtx.entityID
                    unless vertices_map.key?(vid)
                        p = vtx.position
                        arr = [p.x.to_f, p.y.to_f, p.z.to_f]
                        vertices_map[vid] = arr
                        coord_to_vid[na_quant_key(arr)] = vid
                    end
                    vid
                end
                next if vids.length < 3

                fn = face.normal
                faces_list << { face: face, outer: vids, normal: [fn.x.to_f, fn.y.to_f, fn.z.to_f] }
            end
            return [0, 0] if faces_list.empty?

            built = self.Na__Handlers__FoliageBackface__BuildBackSheetMesh(vertices_map, faces_list, offset_in)
            offset_verts = built[:offset_vertices]

            back_grp = defn.entities.add_group
            Na__Coordinates.Na__Coordinates__PinGroupToIdentity(back_grp)
            back_grp.name = NA_BACK_SHEET_NAME
            back_grp.layer = model.layers[0]
            back_ents = back_grp.entities

            created_faces = 0
            faces_list.each_with_index do |frec, idx|
                orig_face = frec[:face]
                orig_norm = Geom::Vector3d.new(*frec[:normal])
                rev_data = built[:reversed_faces][idx]
                has_holes = orig_face.loops.length > 1

                added = []
                if !has_holes
                    pts3d = rev_data[:points].map { |pt| Geom::Point3d.new(*pt) }
                    begin
                        nf = back_ents.add_face(pts3d)
                        added << nf if nf && nf.valid?
                    rescue ArgumentError, StandardError
                        # Non-planar curved quad/polygon after vertex-normal offset -> triangulate cleanly below.
                    end
                end

                if added.empty?
                    mesh = orig_face.mesh(0)
                    (1..mesh.count_polygons).each do |pi|
                        idxs = mesh.polygon_at(pi)
                        next unless idxs && idxs.length >= 3

                        tri_pts = [idxs[2].abs, idxs[1].abs, idxs[0].abs].map do |mi|
                            mp = mesh.point_at(mi)
                            m_arr = [mp.x.to_f, mp.y.to_f, mp.z.to_f]
                            vid = coord_to_vid[na_quant_key(m_arr)]
                            if vid && offset_verts[vid]
                                Geom::Point3d.new(*offset_verts[vid])
                            else
                                fn = frec[:normal]
                                Geom::Point3d.new(m_arr[0] - offset_in * fn[0], m_arr[1] - offset_in * fn[1], m_arr[2] - offset_in * fn[2])
                            end
                        end
                        begin
                            nf = back_ents.add_face(tri_pts)
                            added << nf if nf && nf.valid?
                        rescue ArgumentError, StandardError
                            # Ignore degenerate micro-sliver triangles
                        end
                    end
                end

                added.each do |nf|
                    next unless nf && nf.valid?

                    nf.material = nil
                    nf.back_material = nil
                    # Defeat SketchUp's z == 0 ground-plane auto-flip so FRONT always faces outward.
                    nf.reverse! if nf.normal.dot(orig_norm) > 0.0
                    created_faces += 1
                end
            end

            if created_faces.zero?
                back_grp.erase! if back_grp.valid?
                ctx[:warnings] << "Could not generate back-sheet faces inside '#{item[:display]}' (all faces degenerate)."
                return [0, 0]
            end

            edges_softened = 0
            back_ents.grep(Sketchup::Edge).each do |ed|
                ed.material = edge_mat if edge_mat
                ed.layer = model.layers[0]
                next unless ed.faces.length == 2

                f0_n = ed.faces[0].normal
                f1_n = ed.faces[1].normal
                deg = self.Na__Handlers__FoliageBackface__DihedralDegrees(
                    [f0_n.x.to_f, f0_n.y.to_f, f0_n.z.to_f],
                    [f1_n.x.to_f, f1_n.y.to_f, f1_n.z.to_f]
                )
                if deg <= soften_deg
                    ed.soft = true
                    ed.smooth = true
                    edges_softened += 1
                end
            end

            [created_faces, edges_softened]
        end
        private_class_method :na_create_back_sheet

        def self.na_resolve_edge_material(model, edge_colour, warnings)
            name = edge_colour.to_s.strip
            existing = model.materials[name]
            return existing if existing

            if name == NA_DEFAULT_EDGE_COLOUR
                mat = model.materials.add(NA_DEFAULT_EDGE_COLOUR)
                mat.color = Sketchup::Color.new(*NA_DEFAULT_EDGE_RGB)
                warnings << "Created default foliage edge material '#{NA_DEFAULT_EDGE_COLOUR}' (#999999)."
                return mat
            end

            Na__EntityResolver.Na__EntityResolver__ResolveMaterial(model, name, warnings)
        end
        private_class_method :na_resolve_edge_material

        def self.na_quant_key(arr)
            [(arr[0] * 10_000.0).round, (arr[1] * 10_000.0).round, (arr[2] * 10_000.0).round]
        end
        private_class_method :na_quant_key

        def self.na_item_summary(item, status, faces_created, edges_softened)
            {
                'id'             => item[:inst].persistent_id,
                'name'           => item[:display],
                'definition'     => item[:defn].name.to_s,
                'path'           => item[:path_label],
                'status'         => status,
                'faces_created'  => faces_created,
                'edges_softened' => edges_softened
            }
        end
        private_class_method :na_item_summary

        def self.na_display_name(inst)
            name = Na__EntityResolver.Na__EntityResolver__DisplayName(inst)
            name.empty? ? "Group_#{inst.persistent_id}" : name
        end
        private_class_method :na_display_name

        def self.na_tag_name(entity, model)
            return 'Untagged' unless entity.respond_to?(:layer) && entity.layer
            return 'Untagged' if entity.layer == model.layers[0]

            entity.layer.name.to_s
        end
        private_class_method :na_tag_name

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

    end # module Na__Handlers__FoliageBackface
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
