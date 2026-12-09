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
#              sideboards, tables and niches).
#              - Passes TrueVision-ready marked plant assets (truevision_valid
#                == true) and any botanical leaf/petal definition whose open-
#                sheet faces already carry SSOT double-sided foliage/petal
#                materials (MAT160__Generic__PlantFoliage /
#                MAT165__Generic__FlowerPetals) on BOTH front and back faces,
#                without adding redundant SUB__LeafBackSheet geometry or
#                disturbing their foliage face materials.
#              - Flags broken white (nil-material) SUB__LeafBackSheet groups
#                hiding green foliage undersides and repairs them by removing
#                the white back-sheet and ensuring both front & back faces of
#                every leaf carry the canonical SSOT foliage/petal material.
#              - Flags open-sheet botanical leaves missing SSOT foliage/petal
#                material on their front or back face and paints both sides
#                with the matching SSOT material (defaulting to
#                MAT160__Generic__PlantFoliage).
# CREATED    : 08-Dec-2026 (1.0.55)
# UPDATED    : 09-Dec-2026 (1.0.56) - Preserve TrueVision-ready plant foliage
#              materials; paint both leaf sides with SSOT foliage material
#              instead of covering undersides with white (nil) SUB__LeafBackSheet.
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

        NA_SSOT_FOLIAGE_MAT_NAME = 'MAT160__Generic__PlantFoliage'.freeze
        NA_SSOT_FOLIAGE_RGB      = [140, 150, 125].freeze
        NA_SSOT_PETAL_MAT_NAME   = 'MAT165__Generic__FlowerPetals'.freeze
        NA_SSOT_PETAL_RGB        = [245, 243, 238].freeze
        NA_SSOT_BOTANICAL_MAT_RE = /\A(?:MAT160__Generic__PlantFoliage|MAT165__Generic__FlowerPetals)(?:#\d+)?\z/i.freeze
        NA_SSOT_PETAL_MAT_RE     = /\AMAT165__Generic__FlowerPetals(?:#\d+)?\z/i.freeze

        NA_STOREY_TAG_RE         = /\A9[0-3]__/.freeze
        NA_DEFAULT_ROOT_TAG_RE   = /\A(?:28__|29__)/.freeze
        NA_BOTANICAL_RE          = /leaf|leaves|foliage|plant|fern|palm|sprig|branch|stem|flower|petal|vase|botanical|bush|tree|19_4|MAT160|MAT165/i.freeze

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
                truevision_ready_passed: [],
                flagged: []
            }

            roots.each do |entry|
                na_walk_recursive(
                    entry[:inst], entry[:parent_path], entry[:prefix], false, false,
                    0, NA_DEFAULT_MAX_DEPTH, ctx, state
                )
            end

            repaired_rows = []
            faces_updated_total = 0
            back_sheets_removed_total = 0

            if repair_mode && !state[:flagged].empty?
                default_foliage_mat = dry_run ? nil : na_resolve_ssot_foliage_material(model, ctx[:warnings])
                state[:flagged].each do |item|
                    if dry_run
                        repaired_rows << na_item_summary(item, 'would_repair', item[:open_faces].length, 0)
                        faces_updated_total += item[:open_faces].length
                    else
                        updated, removed_sheets = na_repair_botanical_definition(model, item, default_foliage_mat)
                        faces_updated_total += updated
                        back_sheets_removed_total += removed_sheets
                        repaired_rows << na_item_summary(item, updated > 0 || removed_sheets > 0 ? 'repaired' : 'skipped_empty', updated, removed_sheets)
                    end
                end
            end

            flagged_rows = state[:flagged].map do |item|
                {
                    'id'               => item[:inst].persistent_id,
                    'name'             => item[:display],
                    'definition'       => item[:defn].name.to_s,
                    'path'             => item[:path_label],
                    'tag'              => item[:tag],
                    'copies'           => item[:defn].instances.length,
                    'truevision_valid' => item[:truevision_ready],
                    'open_face_count'  => item[:open_faces].length,
                    'border_edges'     => item[:border_edges],
                    'issue'            => item[:issue],
                    'matched_reason'   => item[:reason]
                }
            end

            clean = state[:flagged].empty?
            passed_tv_cnt = state[:truevision_ready_passed].length
            summary = if repair_mode && dry_run
                          "[DRY RUN] Would repair #{repaired_rows.length} botanical definition(s) (#{faces_updated_total} leaf/petal face(s); 0 definitions modified; #{passed_tv_cnt} SSOT/TrueVision-ready passed)."
                      elsif repair_mode
                          "Repaired #{repaired_rows.length} botanical definition(s) (#{faces_updated_total} leaf/petal face(s) painted front+back with SSOT foliage material, #{back_sheets_removed_total} broken white #{NA_BACK_SHEET_NAME} group(s) removed; #{passed_tv_cnt} already valid)."
                      elsif clean
                          "Clean: 0 botanical foliage back-face issues across #{state[:scanned_defs]} scanned definition(s) (#{passed_tv_cnt} SSOT/TrueVision-ready leaf definition(s) passed, #{state[:already_repaired].length} valid back-sheet(s))."
                      else
                          "FAIL: #{flagged_rows.length} botanical definition(s) with missing SSOT foliage face/back-face material or white #{NA_BACK_SHEET_NAME} (#{passed_tv_cnt} SSOT/TrueVision-ready passed)."
                      end

            result = {
                'clean'                         => (repair_mode && !dry_run) ? true : clean,
                'definitions_scanned'           => state[:scanned_defs],
                'flagged_count'                 => flagged_rows.length,
                'truevision_ready_passed_count' => passed_tv_cnt,
                'truevision_ready_passed'       => state[:truevision_ready_passed],
                'already_repaired_count'        => state[:already_repaired].length,
                'already_repaired'              => state[:already_repaired],
                'flagged'                       => flagged_rows,
                'offset_mm'                     => offset_mm,
                'edge_colour'                   => edge_colour,
                'soften_deg'                    => soften_deg,
                'units'                         => unit,
                'summary'                       => summary
            }
            if repair_mode
                result['dry_run'] = dry_run
                if dry_run
                    result['repaired_count'] = 0
                    result['would_repair_count'] = repaired_rows.length
                    result['faces_updated'] = 0
                    result['would_update_faces'] = faces_updated_total
                    result['back_sheets_removed'] = 0
                else
                    result['repaired_count'] = repaired_rows.length
                    result['faces_updated'] = faces_updated_total
                    result['back_sheets_removed'] = back_sheets_removed_total
                end
                result['repaired'] = repaired_rows
            end
            result
        end
        private_class_method :na_run

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Classification & Vertex-Normal Offset Maths (offline-tested)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__FoliageBackface__IsBotanicalLabel?(text)
            return false if text.nil? || text.to_s.empty?

            NA_BOTANICAL_RE.match?(text.to_s)
        end

        def self.Na__Handlers__FoliageBackface__IsSsotBotanicalMaterialName?(mat_name)
            return false if mat_name.nil? || mat_name.to_s.empty?

            NA_SSOT_BOTANICAL_MAT_RE.match?(mat_name.to_s.strip)
        end

        def self.Na__Handlers__FoliageBackface__IsTrueVisionValidValue?(val)
            return true if val == true
            return false if val.nil? || val == false

            val.to_s.strip.downcase == 'true'
        end

        def self.Na__Handlers__FoliageBackface__DihedralDegrees(n1, n2)
            u1 = Na__LinearMath.Na__LinearMath__Normalize(n1)
            u2 = Na__LinearMath.Na__LinearMath__Normalize(n2)
            dot = Na__LinearMath.Na__LinearMath__Dot(u1, u2)
            dot = -1.0 if dot < -1.0
            dot = 1.0 if dot > 1.0
            Math.acos(dot) * 180.0 / Math::PI
        end

        # Pure Ruby back-sheet generator (kept & tested offline in Tests__BridgeCore).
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
# REGION | SketchUp Traversal & SSOT Foliage Material Repair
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

        def self.na_defn_truevision_ready?(defn)
            return false unless defn && defn.respond_to?(:get_attribute)

            val = defn.get_attribute('Na__ComponentLibrary', 'truevision_valid')
            self.Na__Handlers__FoliageBackface__IsTrueVisionValidValue?(val)
        end
        private_class_method :na_defn_truevision_ready?

        def self.na_face_has_ssot_foliage_both_sides?(face)
            fm = face.material ? face.material.name : nil
            bm = face.back_material ? face.back_material.name : nil
            self.Na__Handlers__FoliageBackface__IsSsotBotanicalMaterialName?(fm) &&
                self.Na__Handlers__FoliageBackface__IsSsotBotanicalMaterialName?(bm)
        end
        private_class_method :na_face_has_ssot_foliage_both_sides?

        def self.na_walk_recursive(inst, parent_path, prefix, ancestor_botanical, ancestor_tv_ready, depth, max_depth, ctx, state)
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
            is_tv_ready = ancestor_tv_ready || na_defn_truevision_ready?(defn)

            unless state[:seen_defs][defn]
                state[:seen_defs][defn] = true
                state[:scanned_defs] += 1

                back_sheets = defn.entities.grep(Sketchup::Group).select { |g| g.name == NA_BACK_SHEET_NAME }
                faces = defn.entities.grep(Sketchup::Face).select { |f| na_entity_shown?(f) }

                unless faces.empty?
                    mat_botanical = faces.any? do |f|
                        (f.material && self.Na__Handlers__FoliageBackface__IsBotanicalLabel?(f.material.name)) ||
                            (f.back_material && self.Na__Handlers__FoliageBackface__IsBotanicalLabel?(f.back_material.name))
                    end
                    if is_botanical || mat_botanical
                        open_faces, border_edges = na_open_sheet_faces(faces)
                        unless open_faces.empty?
                            all_ssot_both = open_faces.all? { |f| na_face_has_ssot_foliage_both_sides?(f) }
                            broken_white_back_sheets = back_sheets.select do |bs|
                                bs_faces = bs.definition.entities.grep(Sketchup::Face)
                                bs_faces.any? { |bf| !na_face_has_ssot_foliage_both_sides?(bf) }
                            end

                            if !broken_white_back_sheets.empty?
                                # Broken white/unpainted SUB__LeafBackSheet hiding leaf undersides!
                                state[:flagged] << {
                                    inst: inst,
                                    defn: defn,
                                    inst_path: inst_path,
                                    display: display,
                                    path_label: path_label,
                                    tag: tag,
                                    truevision_ready: is_tv_ready,
                                    open_faces: open_faces,
                                    border_edges: border_edges,
                                    broken_back_sheets: broken_white_back_sheets,
                                    issue: 'white_back_sheet_hiding_foliage',
                                    reason: "#{NA_BACK_SHEET_NAME} has unpainted/non-SSOT faces hiding foliage undersides"
                                }
                            elsif all_ssot_both
                                # Valid double-sided SSOT MAT160/MAT165 front & back (TrueVision-ready or canonical SSOT).
                                # Let pass cleanly without touching foliage face materials or adding geometry!
                                state[:truevision_ready_passed] << {
                                    'id'               => inst.persistent_id,
                                    'name'             => display,
                                    'definition'       => defn.name.to_s,
                                    'path'             => path_label,
                                    'truevision_valid' => is_tv_ready,
                                    'open_face_count'  => open_faces.length
                                }
                                unless back_sheets.empty?
                                    state[:already_repaired] << {
                                        'id'         => inst.persistent_id,
                                        'name'       => display,
                                        'definition' => defn.name.to_s,
                                        'path'       => path_label
                                    }
                                end
                            else
                                # Missing SSOT foliage/petal material on front or back face of open-sheet leaves!
                                any_ssot_front = open_faces.any? do |f|
                                    f.material && self.Na__Handlers__FoliageBackface__IsSsotBotanicalMaterialName?(f.material.name)
                                end
                                issue_code = any_ssot_front ? 'missing_foliage_back_material' : 'unpainted_foliage_open_sheet'
                                reason = if any_ssot_front
                                             'open-sheet foliage faces missing SSOT foliage/petal back_material'
                                         else
                                             'open-sheet botanical faces missing SSOT MAT160/MAT165 foliage material'
                                         end
                                state[:flagged] << {
                                    inst: inst,
                                    defn: defn,
                                    inst_path: inst_path,
                                    display: display,
                                    path_label: path_label,
                                    tag: tag,
                                    truevision_ready: is_tv_ready,
                                    open_faces: open_faces,
                                    border_edges: border_edges,
                                    broken_back_sheets: back_sheets,
                                    issue: issue_code,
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

                na_walk_recursive(child, inst_path, path_label, is_botanical, is_tv_ready, depth + 1, max_depth, ctx, state)
            end
        end
        private_class_method :na_walk_recursive

        # Partition visible faces into connected face shells and keep only open-sheet
        # shells (those with at least one border edge where edge.faces.length == 1).
        # Watertight solid vases/pots/stems in the same definition are left untouched.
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

        # Repair a flagged botanical definition:
        # 1. Remove any broken white/non-SSOT SUB__LeafBackSheet groups hiding leaf undersides.
        # 2. Ensure every open-sheet leaf/petal face has its SSOT foliage/petal material on
        #    BOTH front (face.material) and back (face.back_material) so SketchUp renders zero
        #    red back-faces and ValeVision 3D / TrueVision 3D renders IsDoubleSided SSOT foliage
        #    cleanly on both sides without redundant back-sheet geometry.
        def self.na_repair_botanical_definition(model, item, default_foliage_mat)
            defn = item[:defn]
            open_faces = item[:open_faces]
            broken_sheets = item[:broken_back_sheets] || []

            removed_sheets = 0
            broken_sheets.each do |bs|
                next unless bs && bs.valid?

                bs.erase!
                removed_sheets += 1
            end

            # Determine dominant SSOT foliage/petal material already on this definition's leaves (if any).
            existing_ssot_mat = nil
            open_faces.each do |f|
                next unless f && f.valid?

                if f.material && self.Na__Handlers__FoliageBackface__IsSsotBotanicalMaterialName?(f.material.name)
                    existing_ssot_mat = f.material
                    break
                elsif f.back_material && self.Na__Handlers__FoliageBackface__IsSsotBotanicalMaterialName?(f.back_material.name)
                    existing_ssot_mat = f.back_material
                    break
                end
            end

            fallback_mat = existing_ssot_mat || default_foliage_mat
            updated_faces = 0

            open_faces.each do |face|
                next unless face && face.valid?

                fm_ok = face.material && self.Na__Handlers__FoliageBackface__IsSsotBotanicalMaterialName?(face.material.name)
                bm_ok = face.back_material && self.Na__Handlers__FoliageBackface__IsSsotBotanicalMaterialName?(face.back_material.name)
                target_mat = if fm_ok
                                 face.material
                             elsif bm_ok
                                 face.back_material
                             else
                                 fallback_mat
                             end
                next unless target_mat

                changed = false
                if face.material != target_mat
                    face.material = target_mat
                    changed = true
                end
                if face.back_material != target_mat
                    face.back_material = target_mat
                    changed = true
                end
                updated_faces += 1 if changed
            end

            [updated_faces, removed_sheets]
        end
        private_class_method :na_repair_botanical_definition

        def self.na_resolve_ssot_foliage_material(model, warnings)
            existing = model.materials[NA_SSOT_FOLIAGE_MAT_NAME]
            return existing if existing

            mat = model.materials.add(NA_SSOT_FOLIAGE_MAT_NAME)
            mat.color = Sketchup::Color.new(*NA_SSOT_FOLIAGE_RGB)
            mat.alpha = 1.0
            warnings << "Created SSOT foliage material '#{NA_SSOT_FOLIAGE_MAT_NAME}' rgb(#{NA_SSOT_FOLIAGE_RGB.join(', ')})."
            mat
        end
        private_class_method :na_resolve_ssot_foliage_material

        def self.na_item_summary(item, status, faces_updated, back_sheets_removed)
            {
                'id'                  => item[:inst].persistent_id,
                'name'                => item[:display],
                'definition'          => item[:defn].name.to_s,
                'path'                => item[:path_label],
                'issue'               => item[:issue],
                'status'              => status,
                'faces_updated'       => faces_updated,
                'back_sheets_removed' => back_sheets_removed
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
