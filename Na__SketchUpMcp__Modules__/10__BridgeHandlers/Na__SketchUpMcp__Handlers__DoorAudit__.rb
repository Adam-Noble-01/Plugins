# =============================================================================
# NA SKETCHUP MCP - HANDLERS - DOOR ANIMATION READINESS AUDIT
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__DoorAudit__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__DoorAudit
# PURPOSE    : door_animation_audit (read-only, 1.0.55) - audits every door
#              assembly on 25__ProposedBuilding__Doors and
#              15__ExistingBuilding__Doors (flat or inside 90..93 storeys),
#              hunts stranded/misnamed doors on 10__/11__/20__/21__/Untagged,
#              and verifies TrueVision3D animation readiness: canonical ADR###
#              and MOD###__(ROT|MVE|FIXED) naming, no single-child wrapper,
#              paired Na__Door__Closed / Na__Door__Open leaves, ROT/MVE helpers
#              and 02__Linetype__DoorSwings presence, pivot-to-hinge-stile
#              distance, mirrored transform determinant sign, and open-leaf
#              3D swing clearance against 11__/21__/28__ obstacles.
# CREATED    : 08-Dec-2026 (1.0.55)
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__DoorAudit

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_MM_PER_INCH               = 25.4
        NA_DEFAULT_CLEARANCE_MM      = 50.0
        NA_DEFAULT_PIVOT_TOL_MM      = 25.0
        NA_OPEN_LEAF_INSET_MM        = 5.0
        NA_DEFAULT_MAX_DEPTH         = 16

        # Canonical naming contracts (mirrored from Na__AssemblyStudio__DoorNamingContract__.rb)
        NA_ADR_PREFIX_RE             = /\AADR(\d{3})__(.+)\z/.freeze
        NA_MOD_ROT_ONLY_RE           = /\AMOD(\d{3})__ROT__(-?\d+)-Deg__([A-Za-z][A-Za-z0-9_]*)\z/.freeze
        NA_MOD_ROT_MVE_RE            = /\AMOD(\d{3})__ROT__(-?\d+)-Deg__MVE__([XYZ])([+-]\d+)-mm__([A-Za-z][A-Za-z0-9_]*)\z/.freeze
        NA_MOD_MVE_ONLY_RE           = /\AMOD(\d{3})__MVE__([XYZ])([+-]\d+)-mm__([A-Za-z][A-Za-z0-9_]*)\z/.freeze
        NA_MOD_FIXED_RE              = /\AMOD(\d{3})__FIXED__([A-Za-z][A-Za-z0-9_]*)\z/.freeze
        NA_ROT_HELPER_RE             = /\AROT(\d{3})__RotationPoint__([A-Za-z][A-Za-z0-9_]*)\z/.freeze
        NA_MVE_HELPER_RE             = /\AMVE(\d{3})__MovementPoint__([A-Za-z][A-Za-z0-9_]*)\z/.freeze

        NA_STOREY_TAG_RE             = /\A9[0-3]__/.freeze
        NA_DOOR_TAG_RE               = /\A(15|25)__/.freeze
        NA_STRANDED_SCAN_TAG_RE      = /\A(?:10__|11__|20__|21__|Untagged\z|Layer0\z)/i.freeze
        NA_OBSTACLE_TAG_RE           = /\A(?:11__|21__|28__)/.freeze
        NA_HELPER_TAG_RE             = /\A0[02]__/.freeze

        NA_STRANDED_NAME_RE          = /HostDoor|DoubleDoor|SingleDoor|Bifold|Door/i.freeze
        NA_STRANDED_IGNORE_RE        = /\A(?:00__|02__|DoorwayOpening|DoorOpening|Opening__Door)/i.freeze
        NA_CONFIGURATOR_DICT_RE      = /ConfiguratorInfo/i.freeze
        NA_DOOR_CLOSED_TAG           = 'Na__Door__Closed'.freeze
        NA_DOOR_OPEN_TAG             = 'Na__Door__Open'.freeze
        NA_ROT_PIVOTS_TAG            = '02__DoorHelpers__RotationPivots'.freeze
        NA_DOOR_SWINGS_TAG           = '02__Linetype__DoorSwings'.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Handler (door_animation_audit)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__DoorAudit__Audit(params, ctx)
            model               = ctx[:model]
            unit                = ctx[:unit]
            clearance_radius_mm = Na__Params.Na__Params__Number(params, 'clearance_radius_mm', NA_DEFAULT_CLEARANCE_MM, min: 0.0, max: 1000.0)
            pivot_tol_mm        = Na__Params.Na__Params__Number(params, 'pivot_tol_mm', NA_DEFAULT_PIVOT_TOL_MM, min: 0.5, max: 250.0)
            check_clearance     = Na__Params.Na__Params__Boolean(params, 'check_clearance', true)

            door_targets = []
            stranded_hits = []
            seen_door_ids = {}
            max_adr_num = 0

            if Na__Params.Na__Params__Has(params, 'ids')
                roots = na_resolve_target_instances(model, params)
                roots.each do |inst|
                    parent_path = Na__Serializer.Na__Serializer__ContainerPath(ctx, inst)
                    na_discover_explicit_doors(inst, parent_path, '', model, door_targets, seen_door_ids)
                end
            else
                na_discover_model_doors(model, door_targets, seen_door_ids)
                na_scan_stranded_doors(model, seen_door_ids, stranded_hits)
            end

            # Track highest existing ADR### number to recommend clean sequential ADR codes.
            door_targets.each do |entry|
                m = NA_ADR_PREFIX_RE.match(entry[:display])
                max_adr_num = m[1].to_i if m && m[1].to_i > max_adr_num
            end

            obstacles = check_clearance && !door_targets.empty? ? na_collect_obstacles(model, seen_door_ids, ctx) : []

            all_findings = []
            adr_code_owners = {}
            door_reports = door_targets.map do |entry|
                report = na_audit_single_door(entry, pivot_tol_mm, clearance_radius_mm, check_clearance, obstacles, ctx)
                if report['adr_code']
                    if adr_code_owners[report['adr_code']]
                        dup_finding = {
                            'check'     => 'duplicate_adr_code',
                            'severity'  => 'fail',
                            'entity_id' => report['id'],
                            'name'      => report['name'],
                            'path'      => report['path'],
                            'message'   => "Duplicate ADR code '#{report['adr_code']}' also used by '#{adr_code_owners[report['adr_code']]}'.",
                            'fix'       => 'Assign a unique zero-padded 3-digit ADR### prefix to each door assembly.'
                        }
                        report['findings'] << dup_finding
                        report['pass'] = false
                    else
                        adr_code_owners[report['adr_code']] = report['name']
                    end
                end
                all_findings.concat(report['findings'])
                report
            end

            # Format stranded door findings with sequential recommended ADR### names.
            next_adr = max_adr_num + 1
            stranded_reports = stranded_hits.map do |hit|
                rec_tag = hit[:existing_hint] ? '15__ExistingBuilding__Doors' : '25__ProposedBuilding__Doors'
                clean_stem = na_clean_door_stem(hit[:name])
                rec_name = format('ADR%03d__%s', next_adr, clean_stem)
                next_adr += 1

                finding = {
                    'check'            => 'stranded_door',
                    'severity'         => 'fail',
                    'entity_id'        => hit[:id],
                    'name'             => hit[:name],
                    'path'             => hit[:path],
                    'current_tag'      => hit[:tag],
                    'recommended_tag'  => rec_tag,
                    'recommended_name' => rec_name,
                    'reason'           => hit[:reason],
                    'message'          => "Stranded/misnamed door '#{hit[:name]}' (id #{hit[:id]}) sits on '#{hit[:tag]}' (#{hit[:reason]}). Move to '#{rec_tag}' and rename to '#{rec_name}'.",
                    'fix'              => "Reparent/retag id #{hit[:id]} onto '#{rec_tag}' and rename to '#{rec_name}' with canonical MOD###/ROT### structure."
                }
                all_findings << finding
                {
                    'entity_id'        => hit[:id],
                    'name'             => hit[:name],
                    'path'             => hit[:path],
                    'current_tag'      => hit[:tag],
                    'recommended_tag'  => rec_tag,
                    'recommended_name' => rec_name,
                    'reason'           => hit[:reason]
                }
            end

            errors = all_findings.count { |f| f['severity'] == 'fail' }
            warnings = all_findings.count { |f| f['severity'] == 'warning' }
            doors_passed = door_reports.count { |d| d['pass'] }
            doors_failed = door_reports.length - doors_passed
            overall_pass = errors.zero?

            summary = if overall_pass
                          "PASS: #{door_reports.length} door(s) audited, 0 failures, 0 stranded doors#{warnings > 0 ? " (#{warnings} warning(s))" : ''}."
                      else
                          "FAIL: #{errors} failure(s) across #{doors_failed} of #{door_reports.length} door(s) and #{stranded_reports.length} stranded door(s)."
                      end

            {
                'pass'           => overall_pass,
                'doors_audited'  => door_reports.length,
                'doors_passed'   => doors_passed,
                'doors_failed'   => doors_failed,
                'stranded_count' => stranded_reports.length,
                'errors'         => errors,
                'warnings'       => warnings,
                'units'          => unit,
                'doors'          => door_reports,
                'stranded_doors' => stranded_reports,
                'findings'       => all_findings,
                'summary'        => summary
            }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Grammar, Pivot & Clearance Maths (tested offline in BridgeCore)
# -----------------------------------------------------------------------------

        # Validate canonical ADR root/instance naming: ^ADR\d{3}__<stem>
        def self.Na__Handlers__DoorAudit__ValidAdrName?(name)
            return false unless name.is_a?(String)

            NA_ADR_PREFIX_RE.match?(name.strip)
        end

        # Parse and strictly validate MOD###__(ROT|MVE|FIXED)__... naming.
        # Rejects decimal degrees/mm, missing +/- signs on MVE, and wrong digit counts.
        def self.Na__Handlers__DoorAudit__ParseModName(name)
            text = name.to_s.strip
            if (m = NA_MOD_ROT_MVE_RE.match(text))
                return { ok: true, index: m[1], kind: 'ROT_MVE', deg: m[2].to_i,
                         mve_axis: m[3], mve_mm: m[4].to_i, panel_tag: m[5], error: nil }
            end
            if (m = NA_MOD_ROT_ONLY_RE.match(text))
                return { ok: true, index: m[1], kind: 'ROT', deg: m[2].to_i,
                         mve_axis: nil, mve_mm: nil, panel_tag: m[3], error: nil }
            end
            if (m = NA_MOD_MVE_ONLY_RE.match(text))
                return { ok: true, index: m[1], kind: 'MVE', deg: nil,
                         mve_axis: m[2], mve_mm: m[3].to_i, panel_tag: m[4], error: nil }
            end
            if (m = NA_MOD_FIXED_RE.match(text))
                return { ok: true, index: m[1], kind: 'FIXED', deg: nil,
                         mve_axis: nil, mve_mm: nil, panel_tag: m[2], error: nil }
            end

            reason = if /\d+\.\d+/.match?(text)
                         'decimal numbers are forbidden; degrees and mm distances must be whole integers'
                     elsif /__MVE__[XYZ]\d+-mm/.match?(text)
                         'MVE distance must include an explicit + or - sign (e.g. X+600-mm or X-600-mm)'
                     elsif /__MVE__[XYZ]--/.match?(text)
                         'double hyphen in MVE distance; use signed integer (e.g. X-600-mm)'
                     elsif !/\AMOD\d{3}__/.match?(text)
                         'must start with 3-digit zero-padded MOD###__ prefix'
                     else
                         'does not match canonical MOD###__(ROT|MVE|FIXED)__... grammar'
                     end
            { ok: false, index: (text[/\AMOD(\d+)/, 1]), kind: nil, deg: nil, mve_axis: nil, mve_mm: nil, panel_tag: nil, error: reason }
        end

        def self.Na__Handlers__DoorAudit__ParseHelperName(name)
            text = name.to_s.strip
            if (m = NA_ROT_HELPER_RE.match(text))
                return { ok: true, kind: 'ROT', index: m[1], suffix: m[2] }
            end
            if (m = NA_MVE_HELPER_RE.match(text))
                return { ok: true, kind: 'MVE', index: m[1], suffix: m[2] }
            end

            { ok: false, kind: nil, index: nil, suffix: nil }
        end

        def self.Na__Handlers__DoorAudit__IsStrandedDoorName?(name)
            text = name.to_s.strip
            return false if text.empty?
            return false if NA_STRANDED_IGNORE_RE.match?(text)

            NA_STRANDED_NAME_RE.match?(text)
        end

        # Determinant sign check on a 3x3 column matrix [[cx], [cy], [cz]].
        def self.Na__Handlers__DoorAudit__CheckDeterminant(columns)
            det = Na__LinearMath.Na__LinearMath__Determinant(columns)
            { det: det.round(6), mirrored: det < -1.0e-9 }
        end

        # Measure 3D distance (mm) from a ROT### world origin to the nearest hinge-stile
        # bounding edge of a door leaf's oriented XY footprint rectangle [c0, c1, c2, c3]
        # (in cyclic perimeter order around the rectangle) and Z span [z_min, z_max].
        # Picks the two short (stile) sides when aspect ratio >= 1.5, else all 4 sides.
        def self.Na__Handlers__DoorAudit__PivotToLeafDistanceMm(pivot_xyz, leaf_corners_xy, leaf_z_min, leaf_z_max)
            return nil if pivot_xyz.nil? || leaf_corners_xy.nil? || leaf_corners_xy.length < 4

            edges = [
                [leaf_corners_xy[0], leaf_corners_xy[1]],
                [leaf_corners_xy[1], leaf_corners_xy[2]],
                [leaf_corners_xy[2], leaf_corners_xy[3]],
                [leaf_corners_xy[3], leaf_corners_xy[0]]
            ]
            lengths = edges.map { |a, b| Math.hypot(b[0] - a[0], b[1] - a[1]) }
            max_len = lengths.max
            min_len = lengths.min

            # For an elongated door leaf (e.g. 826 mm x 44 mm), hinge stiles are the two short ends.
            candidate_edges = if min_len > 1.0e-3 && (max_len / min_len) >= 1.5
                                  edges.each_with_index.select { |_e, idx| lengths[idx] <= min_len * 1.25 }.map(&:first)
                              else
                                  edges
                              end

            px, py, pz = pivot_xyz[0].to_f, pivot_xyz[1].to_f, pivot_xyz[2].to_f
            min_xy = Float::INFINITY
            candidate_edges.each do |a, b|
                d = na_point_to_seg_2d(px, py, a[0].to_f, a[1].to_f, b[0].to_f, b[1].to_f)
                min_xy = d if d < min_xy
            end

            z_over = if pz < leaf_z_min.to_f
                         leaf_z_min.to_f - pz
                     elsif pz > leaf_z_max.to_f
                         pz - leaf_z_max.to_f
                     else
                         0.0
                     end

            dist_3d = Math.hypot(min_xy, z_over)
            { distance_mm: dist_3d.round(2), xy_distance_mm: min_xy.round(2), z_overshoot_mm: z_over.round(2) }
        end

        def self.na_point_to_seg_2d(px, py, ax, ay, bx, by)
            dx = bx - ax
            dy = by - ay
            len_sq = dx * dx + dy * dy
            return Math.hypot(px - ax, py - ay) if len_sq < 1.0e-12

            t = ((px - ax) * dx + (py - ay) * dy) / len_sq
            t = 0.0 if t < 0.0
            t = 1.0 if t > 1.0
            Math.hypot(px - (ax + t * dx), py - (ay + t * dy))
        end
        private_class_method :na_point_to_seg_2d

        # Inset a 3D box [x0, y0, z0, x1, y1, z1] by inset_mm on each side
        # (clamped per axis to 25% of span so thin 44 mm door leaves retain core thickness).
        def self.Na__Handlers__DoorAudit__InsetBox(box, inset_mm = NA_OPEN_LEAF_INSET_MM)
            return nil unless box && box.length == 6

            x0, y0, z0, x1, y1, z1 = box.map(&:to_f)
            ix = [inset_mm.to_f, (x1 - x0) * 0.25].min
            iy = [inset_mm.to_f, (y1 - y0) * 0.25].min
            iz = [inset_mm.to_f, (z1 - z0) * 0.25].min
            [x0 + ix, y0 + iy, z0 + iz, x1 - ix, y1 - iy, z1 - iz]
        end

        # Exact 3D AABB vs triangle intersection via Separating Axis Theorem (Akenine-Moller).
        # tri: [[x,y,z], [x,y,z], [x,y,z]], box: [x0, y0, z0, x1, y1, z1].
        def self.Na__Handlers__DoorAudit__TriangleIntersectsBox?(tri, box)
            return false unless tri && tri.length == 3 && box && box.length == 6

            cx = (box[0] + box[3]) * 0.5
            cy = (box[1] + box[4]) * 0.5
            cz = (box[2] + box[5]) * 0.5
            hx = (box[3] - box[0]) * 0.5
            hy = (box[4] - box[1]) * 0.5
            hz = (box[5] - box[2]) * 0.5
            return false if hx <= 0.0 || hy <= 0.0 || hz <= 0.0

            p0 = [tri[0][0] - cx, tri[0][1] - cy, tri[0][2] - cz]
            p1 = [tri[1][0] - cx, tri[1][1] - cy, tri[1][2] - cz]
            p2 = [tri[2][0] - cx, tri[2][1] - cy, tri[2][2] - cz]

            # 1. Three box face normal axes (X, Y, Z)
            return false if [p0[0], p1[0], p2[0]].min > hx || [p0[0], p1[0], p2[0]].max < -hx
            return false if [p0[1], p1[1], p2[1]].min > hy || [p0[1], p1[1], p2[1]].max < -hy
            return false if [p0[2], p1[2], p2[2]].min > hz || [p0[2], p1[2], p2[2]].max < -hz

            e0 = Na__LinearMath.Na__LinearMath__Subtract(p1, p0)
            e1 = Na__LinearMath.Na__LinearMath__Subtract(p2, p1)
            e2 = Na__LinearMath.Na__LinearMath__Subtract(p0, p2)

            # 2. Triangle plane normal axis
            normal = Na__LinearMath.Na__LinearMath__Cross(e0, e1)
            if Na__LinearMath.Na__LinearMath__Dot(normal, normal) > 1.0e-12
                r = hx * normal[0].abs + hy * normal[1].abs + hz * normal[2].abs
                s = Na__LinearMath.Na__LinearMath__Dot(normal, p0)
                return false if s.abs > r
            end

            # 3. Nine edge-cross-box-axis separating axes
            unit_axes = [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]
            [e0, e1, e2].each do |edge|
                unit_axes.each do |u|
                    ax = Na__LinearMath.Na__LinearMath__Cross(u, edge)
                    next if Na__LinearMath.Na__LinearMath__Dot(ax, ax) < 1.0e-12

                    r = hx * ax[0].abs + hy * ax[1].abs + hz * ax[2].abs
                    d0 = Na__LinearMath.Na__LinearMath__Dot(ax, p0)
                    d1 = Na__LinearMath.Na__LinearMath__Dot(ax, p1)
                    d2 = Na__LinearMath.Na__LinearMath__Dot(ax, p2)
                    min_d = d0 < d1 ? (d0 < d2 ? d0 : d2) : (d1 < d2 ? d1 : d2)
                    max_d = d0 > d1 ? (d0 > d2 ? d0 : d2) : (d1 > d2 ? d1 : d2)
                    return false if min_d > r || max_d < -r
                end
            end

            true
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Model Discovery (Doors on 15__/25__ & Stranded Doors)
# -----------------------------------------------------------------------------

        def self.na_resolve_target_instances(model, params)
            raw = Na__Params.Na__Params__Array(params, 'ids', nil, required: true, min_items: 1, max_items: 500)
            raw.map do |token|
                if token.is_a?(Integer) || (token.is_a?(Float) && token == token.floor)
                    Na__EntityResolver.Na__EntityResolver__RequireInstance(model, token.to_i, 'ids')
                elsif token.is_a?(String) && !token.strip.empty?
                    na_find_by_name(model, token.strip)
                else
                    raise Na__McpError.new('invalid_params', "Invalid entry #{token.inspect} in 'ids'.",
                                           'Pass persistent ids (integers) or entity names (strings).')
                end
            end.uniq
        end
        private_class_method :na_resolve_target_instances

        def self.na_find_by_name(model, name)
            needle = name.downcase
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
            raise Na__McpError.new('not_found', "No group or component named '#{name}'.",
                                   'Check outliner_tree or entity_query for exact names or persistent ids.')
        end
        private_class_method :na_find_by_name

        def self.na_discover_explicit_doors(inst, parent_path, prefix, model, out, seen_ids)
            return unless inst && inst.valid? && inst.definition

            tag = na_tag_name(inst, model)
            display = na_display_name(inst)
            path_label = prefix.empty? ? display : "#{prefix} > #{display}"

            if NA_STOREY_TAG_RE.match?(tag)
                inst.definition.entities.each do |child|
                    next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                    ctag = na_tag_name(child, model)
                    if NA_DOOR_TAG_RE.match?(ctag)
                        na_collect_door_assemblies(child, parent_path + [inst], path_label, model, out, seen_ids)
                    end
                end
            elsif na_is_door_container_wrapper?(inst)
                inst.definition.entities.each do |child|
                    next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                    na_collect_door_assemblies(child, parent_path + [inst], path_label, model, out, seen_ids)
                end
            else
                na_register_door_target(inst, parent_path, path_label, tag, display, out, seen_ids)
            end
        end
        private_class_method :na_discover_explicit_doors

        def self.na_discover_model_doors(model, out, seen_ids)
            model.entities.each do |entity|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(entity)

                tag = na_tag_name(entity, model)
                if NA_DOOR_TAG_RE.match?(tag)
                    na_collect_door_assemblies(entity, [], '', model, out, seen_ids)
                elsif NA_STOREY_TAG_RE.match?(tag)
                    storey_name = na_display_name(entity)
                    entity.definition.entities.each do |child|
                        next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                        ctag = na_tag_name(child, model)
                        if NA_DOOR_TAG_RE.match?(ctag)
                            na_collect_door_assemblies(child, [entity], storey_name, model, out, seen_ids)
                        end
                    end
                end
            end
        end
        private_class_method :na_discover_model_doors

        def self.na_collect_door_assemblies(inst, parent_path, prefix, model, out, seen_ids)
            return unless inst && inst.valid? && inst.definition

            tag = na_tag_name(inst, model)
            display = na_display_name(inst)
            path_label = prefix.empty? ? display : "#{prefix} > #{display}"

            if na_is_door_container_wrapper?(inst)
                inst.definition.entities.each do |child|
                    next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                    na_collect_door_assemblies(child, parent_path + [inst], path_label, model, out, seen_ids)
                end
            else
                na_register_door_target(inst, parent_path, path_label, tag, display, out, seen_ids)
            end
        end
        private_class_method :na_collect_door_assemblies

        # A container wrapper holds multiple individual door assemblies (e.g. a
        # "25__ProposedBuilding__Doors" folder group with no own ADR name and no
        # direct MOD/ROT children or own faces).
        def self.na_is_door_container_wrapper?(inst)
            display = na_display_name(inst)
            return false if NA_ADR_PREFIX_RE.match?(display)

            ents = inst.definition.entities
            return false unless ents.grep(Sketchup::Face).empty?

            children = ents.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
            return false if children.length < 2

            has_mod_or_rot = children.any? do |c|
                cn = na_display_name(c)
                cn.start_with?('MOD') || cn.start_with?('ROT') || cn.start_with?('MVE')
            end
            !has_mod_or_rot
        end
        private_class_method :na_is_door_container_wrapper?

        def self.na_register_door_target(inst, parent_path, path_label, tag, display, out, seen_ids)
            return if seen_ids[inst.persistent_id]

            seen_ids[inst.persistent_id] = true
            out << {
                inst: inst,
                parent_path: parent_path,
                path_label: path_label,
                tag: tag,
                display: display
            }
        end
        private_class_method :na_register_door_target

        def self.na_scan_stranded_doors(model, seen_door_ids, hits)
            seen_stranded = {}
            model.entities.each do |entity|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(entity)
                next if seen_door_ids[entity.persistent_id]

                tag = na_tag_name(entity, model)
                if NA_STOREY_TAG_RE.match?(tag)
                    storey_name = na_display_name(entity)
                    entity.definition.entities.each do |child|
                        next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)
                        next if seen_door_ids[child.persistent_id]

                        ctag = na_tag_name(child, model)
                        next unless NA_STRANDED_SCAN_TAG_RE.match?(ctag)

                        na_walk_for_stranded(child, storey_name, ctag, model, seen_door_ids, seen_stranded, hits, 0)
                    end
                elsif NA_STRANDED_SCAN_TAG_RE.match?(tag)
                    na_walk_for_stranded(entity, '', tag, model, seen_door_ids, seen_stranded, hits, 0)
                end
            end
        end
        private_class_method :na_scan_stranded_doors

        def self.na_walk_for_stranded(inst, prefix, host_tag, model, seen_door_ids, seen_stranded, hits, depth)
            return unless inst && inst.valid? && inst.definition
            return if depth > 8 || seen_door_ids[inst.persistent_id] || seen_stranded[inst.persistent_id]

            own_tag = na_tag_name(inst, model)
            return if NA_HELPER_TAG_RE.match?(own_tag)

            effective_tag = (own_tag == 'Untagged' || own_tag == 'Layer0') ? host_tag : own_tag
            display = na_display_name(inst)
            path_label = prefix.empty? ? display : "#{prefix} > #{display}"

            reason = na_stranded_door_reason(inst, display)
            if reason
                seen_stranded[inst.persistent_id] = true
                existing_hint = effective_tag.start_with?('10__', '11__') || /HostDoor|Existing/i.match?(display)
                hits << {
                    id: inst.persistent_id,
                    name: display,
                    path: path_label,
                    tag: effective_tag,
                    existing_hint: existing_hint,
                    reason: reason
                }
                return # Do not emit duplicate hits for sub-leaves of the same stranded door
            end

            inst.definition.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_walk_for_stranded(child, path_label, effective_tag, model, seen_door_ids, seen_stranded, hits, depth + 1)
            end
        end
        private_class_method :na_walk_for_stranded

        def self.na_stranded_door_reason(inst, display)
            return "name '#{display}' matches door pattern" if self.Na__Handlers__DoorAudit__IsStrandedDoorName?(display)

            defn_name = inst.is_a?(Sketchup::ComponentInstance) ? inst.definition.name.to_s : ''
            return "definition '#{defn_name}' matches door pattern" if self.Na__Handlers__DoorAudit__IsStrandedDoorName?(defn_name)

            if na_has_door_configurator_attr?(inst)
                return 'contains ConfiguratorInfo door attributes'
            end

            children = inst.definition.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
            has_state_child = children.any? do |c|
                lt = c.layer ? c.layer.name.to_s : ''
                cn = na_display_name(c)
                lt == NA_DOOR_CLOSED_TAG || lt == NA_DOOR_OPEN_TAG || cn.include?(NA_DOOR_CLOSED_TAG) || cn.include?(NA_DOOR_OPEN_TAG)
            end
            return 'contains Na__Door__Closed / Na__Door__Open children' if has_state_child

            nil
        end
        private_class_method :na_stranded_door_reason

        def self.na_has_door_configurator_attr?(inst)
            [inst, inst.definition].each do |obj|
                dicts = obj.respond_to?(:attribute_dictionaries) ? obj.attribute_dictionaries : nil
                next unless dicts

                dicts.each do |dict|
                    dname = dict.name.to_s
                    next unless NA_CONFIGURATOR_DICT_RE.match?(dname)
                    return true if /door/i.match?(dname)

                    dict.each_pair do |k, v|
                        return true if /door/i.match?(k.to_s) || /door/i.match?(v.to_s)
                    end
                end
            end
            false
        end
        private_class_method :na_has_door_configurator_attr?

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Per-Door Assembly Audit
# -----------------------------------------------------------------------------

        def self.na_audit_single_door(entry, pivot_tol_mm, clearance_radius_mm, check_clearance, obstacles, ctx)
            model       = ctx[:model]
            inst        = entry[:inst]
            parent_path = entry[:parent_path]
            door_path   = parent_path + [inst]
            path_label  = entry[:path_label]
            display     = entry[:display]
            tag         = entry[:tag]
            defn        = inst.definition
            findings    = []

            # 1. Canonical ^ADR\d{3}__ naming check
            adr_match = NA_ADR_PREFIX_RE.match(display)
            adr_code = adr_match ? "ADR#{adr_match[1]}" : nil
            unless adr_match
                findings << {
                    'check'     => 'adr_naming',
                    'severity'  => 'fail',
                    'entity_id' => inst.persistent_id,
                    'name'      => display,
                    'path'      => path_label,
                    'message'   => "Door '#{display}' does not match canonical '^ADR\\d{3}__' naming.",
                    'fix'       => "Rename door instance to 'ADR###__#{na_clean_door_stem(display)}'."
                }
            end

            # 2. Root mirrored transform determinant check
            root_world_tr = Na__Coordinates.Na__Coordinates__PlacementForPath(model, door_path)
            root_det = self.Na__Handlers__DoorAudit__CheckDeterminant(Na__Coordinates.Na__Coordinates__LinearColumns(root_world_tr))
            if root_det[:mirrored]
                findings << {
                    'check'     => 'mirrored_transform',
                    'severity'  => 'fail',
                    'entity_id' => inst.persistent_id,
                    'name'      => display,
                    'path'      => path_label,
                    'det'       => root_det[:det],
                    'message'   => "Door root '#{display}' has a negative/mirrored transform determinant (#{root_det[:det]}).",
                    'fix'       => 'Rebuild or un-mirror the door assembly so determinant is positive (+1.0); mirrored transforms invert TrueVision3D swing directions.'
                }
            end

            direct_children = defn.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
            direct_faces = defn.entities.grep(Sketchup::Face)

            # 3. Single-child wrapper check (collapsing MOD/ROT away from direct children of ADR)
            wrapper_detected = false
            if direct_children.length == 1 && direct_faces.empty?
                sole = direct_children.first
                if na_subtree_has_mod_or_rot?(sole)
                    wrapper_detected = true
                    findings << {
                        'check'     => 'single_child_wrapper',
                        'severity'  => 'fail',
                        'entity_id' => sole.persistent_id,
                        'name'      => na_display_name(sole),
                        'path'      => "#{path_label} > #{na_display_name(sole)}",
                        'message'   => "Door '#{display}' wraps MOD/ROT children inside a single intermediate child '#{na_display_name(sole)}'.",
                        'fix'       => 'Explode the single-child wrapper so MOD### and ROT### nodes are direct children of the ADR### root.'
                    }
                end
            end

            # Check for MOD/ROT buried deeper than direct children even when there are multiple direct children.
            unless wrapper_detected
                direct_children.each do |child|
                    cn = na_display_name(child)
                    next if cn.start_with?('MOD', 'ROT', 'MVE')

                    nested_hits = na_find_nested_mod_or_rot(child, "#{path_label} > #{cn}", 1)
                    nested_hits.each do |nh|
                        findings << {
                            'check'     => 'nested_mod_or_rot',
                            'severity'  => 'fail',
                            'entity_id' => nh[:id],
                            'name'      => nh[:name],
                            'path'      => nh[:path],
                            'message'   => "Animation node '#{nh[:name]}' is nested inside '#{cn}' instead of being a direct child of '#{display}'.",
                            'fix'       => 'Move MOD### / ROT### / MVE### nodes to be direct children of the ADR### door assembly.'
                        }
                    end
                end
            end

            # 4. Inspect direct MOD### and ROT###/MVE### children (plus 2D swing linework)
            mod_entries = []
            rot_helpers = {}
            mve_helpers = {}
            has_rot_pivot_tag = false
            has_door_swings = na_subtree_has_tag?(inst, NA_DOOR_SWINGS_TAG)

            direct_children.each do |child|
                cn = na_display_name(child)
                ctag = na_tag_name(child, model)
                child_path = door_path + [child]
                child_world_tr = Na__Coordinates.Na__Coordinates__PlacementForPath(model, child_path)
                child_det = self.Na__Handlers__DoorAudit__CheckDeterminant(Na__Coordinates.Na__Coordinates__LinearColumns(child_world_tr))

                if child_det[:mirrored] && (cn.start_with?('MOD', 'ROT', 'MVE') || ctag == NA_DOOR_CLOSED_TAG || ctag == NA_DOOR_OPEN_TAG)
                    findings << {
                        'check'     => 'mirrored_transform',
                        'severity'  => 'fail',
                        'entity_id' => child.persistent_id,
                        'name'      => cn,
                        'path'      => "#{path_label} > #{cn}",
                        'det'       => child_det[:det],
                        'message'   => "Door child '#{cn}' has a negative/mirrored transform determinant (#{child_det[:det]}).",
                        'fix'       => 'Un-mirror the child group/component so determinant is positive.'
                    }
                end

                if cn.start_with?('MOD')
                    parsed = self.Na__Handlers__DoorAudit__ParseModName(cn)
                    unless parsed[:ok]
                        findings << {
                            'check'     => 'mod_naming',
                            'severity'  => 'fail',
                            'entity_id' => child.persistent_id,
                            'name'      => cn,
                            'path'      => "#{path_label} > #{cn}",
                            'message'   => "Invalid MOD name '#{cn}': #{parsed[:error]}.",
                            'fix'       => 'Use MOD###__ROT__<int>-Deg__<Panel>, MOD###__MVE__<Axis><+/-int>-mm__<Panel>, MOD###__ROT__<int>-Deg__MVE__<Axis><+/-int>-mm__<Panel>, or MOD###__FIXED__<Panel> (whole integers only).'
                        }
                    end

                    state = if ctag == NA_DOOR_CLOSED_TAG || cn.include?(NA_DOOR_CLOSED_TAG)
                                'closed'
                            elsif ctag == NA_DOOR_OPEN_TAG || cn.include?(NA_DOOR_OPEN_TAG)
                                'open'
                            else
                                'untagged'
                            end
                    mod_entries << {
                        inst: child, name: cn, tag: ctag, state: state,
                        path: child_path, world_tr: child_world_tr, parsed: parsed
                    }
                elsif cn.start_with?('ROT', 'MVE') || ctag == NA_ROT_PIVOTS_TAG
                    has_rot_pivot_tag = true if ctag == NA_ROT_PIVOTS_TAG
                    hp = self.Na__Handlers__DoorAudit__ParseHelperName(cn)
                    if hp[:ok]
                        origin_in = Na__Coordinates.Na__Coordinates__OriginArray(child_world_tr)
                        origin_mm = origin_in.map { |v| v * NA_MM_PER_INCH }
                        hrec = {
                            inst: child, name: cn, tag: ctag, index: hp[:index],
                            kind: hp[:kind], origin_mm: origin_mm
                        }
                        if hp[:kind] == 'ROT'
                            rot_helpers[hp[:index]] = hrec
                        else
                            mve_helpers[hp[:index]] = hrec
                        end
                        if ctag != NA_ROT_PIVOTS_TAG
                            findings << {
                                'check'     => 'helper_tag',
                                'severity'  => 'fail',
                                'entity_id' => child.persistent_id,
                                'name'      => cn,
                                'path'      => "#{path_label} > #{cn}",
                                'message'   => "Helper '#{cn}' is tagged '#{ctag}' instead of '#{NA_ROT_PIVOTS_TAG}'.",
                                'fix'       => "Assign tag '#{NA_ROT_PIVOTS_TAG}' to '#{cn}'."
                            }
                        end
                    elsif cn.start_with?('ROT', 'MVE')
                        findings << {
                            'check'     => 'helper_naming',
                            'severity'  => 'fail',
                            'entity_id' => child.persistent_id,
                            'name'      => cn,
                            'path'      => "#{path_label} > #{cn}",
                            'message'   => "Malformed pivot/movement helper name '#{cn}'.",
                            'fix'       => 'Use ROT###__RotationPoint__<Suffix> or MVE###__MovementPoint__<Suffix>.'
                        }
                    end
                end
            end

            if mod_entries.empty? && !wrapper_detected
                findings << {
                    'check'     => 'missing_mod_children',
                    'severity'  => 'fail',
                    'entity_id' => inst.persistent_id,
                    'name'      => display,
                    'path'      => path_label,
                    'message'   => "Door '#{display}' has no direct MOD### child leaves.",
                    'fix'       => 'Add canonical MOD###__(ROT|MVE|FIXED)__... door panel groups as direct children of the ADR### assembly.'
                }
            end

            # 5. Paired Na__Door__Closed & Na__Door__Open check + pivot-to-stile distance check
            has_swing_mod = false
            pivot_checks = []
            swing_collisions = []
            mods_by_index = mod_entries.group_by { |m| m[:parsed][:index] || m[:name] }

            mods_by_index.each do |idx, group|
                kinds = group.map { |m| m[:parsed][:kind] }.compact.uniq
                is_fixed = kinds == ['FIXED']
                has_rot = kinds.include?('ROT') || kinds.include?('ROT_MVE')
                has_mve = kinds.include?('MVE') || kinds.include?('ROT_MVE')
                has_swing_mod = true if has_rot

                next if is_fixed

                closed_leaves = group.select { |m| m[:state] == 'closed' }
                open_leaves   = group.select { |m| m[:state] == 'open' }

                if closed_leaves.empty?
                    findings << {
                        'check'     => 'missing_closed_leaf',
                        'severity'  => 'fail',
                        'entity_id' => group.first[:inst].persistent_id,
                        'name'      => group.first[:name],
                        'path'      => "#{path_label} > #{group.first[:name]}",
                        'message'   => "MOD#{idx} in '#{display}' has no leaf tagged '#{NA_DOOR_CLOSED_TAG}'.",
                        'fix'       => "Tag the closed runtime leaf of MOD#{idx} with '#{NA_DOOR_CLOSED_TAG}'."
                    }
                elsif closed_leaves.length > 1
                    findings << {
                        'check'     => 'duplicate_closed_leaf',
                        'severity'  => 'fail',
                        'entity_id' => closed_leaves.last[:inst].persistent_id,
                        'name'      => closed_leaves.last[:name],
                        'path'      => "#{path_label} > #{closed_leaves.last[:name]}",
                        'message'   => "MOD#{idx} in '#{display}' has #{closed_leaves.length} leaves tagged '#{NA_DOOR_CLOSED_TAG}' (causes double-panel TrueVision bug).",
                        'fix'       => "Keep exactly one '#{NA_DOOR_CLOSED_TAG}' leaf and one '#{NA_DOOR_OPEN_TAG}' leaf per MOD#{idx}."
                    }
                end

                if open_leaves.empty?
                    findings << {
                        'check'     => 'missing_open_leaf',
                        'severity'  => 'fail',
                        'entity_id' => group.first[:inst].persistent_id,
                        'name'      => group.first[:name],
                        'path'      => "#{path_label} > #{group.first[:name]}",
                        'message'   => "MOD#{idx} in '#{display}' has no paired preview leaf tagged '#{NA_DOOR_OPEN_TAG}'.",
                        'fix'       => "Create the paired open-state preview leaf tagged '#{NA_DOOR_OPEN_TAG}' for MOD#{idx}."
                    }
                end

                # 6. Helper presence + ROT### pivot-to-hinge-stile distance check
                if has_rot
                    rot = rot_helpers[idx]
                    if rot.nil?
                        findings << {
                            'check'     => 'missing_rotation_pivot',
                            'severity'  => 'fail',
                            'entity_id' => inst.persistent_id,
                            'name'      => display,
                            'path'      => path_label,
                            'message'   => "ROT MOD#{idx} in '#{display}' is missing matching 'ROT#{idx}__RotationPoint__...' on '#{NA_ROT_PIVOTS_TAG}'.",
                            'fix'       => "Add 'ROT#{idx}__RotationPoint__DoorHingeCentre' at the hinge axis on tag '#{NA_ROT_PIVOTS_TAG}'."
                        }
                    elsif !closed_leaves.empty?
                        leaf = closed_leaves.first
                        geom = na_leaf_oriented_footprint_mm(leaf[:inst], leaf[:path], leaf[:world_tr], ctx)
                        if geom
                            pdist = self.Na__Handlers__DoorAudit__PivotToLeafDistanceMm(
                                rot[:origin_mm], geom[:corners_xy], geom[:z_min], geom[:z_max]
                            )
                            if pdist
                                pivot_checks << {
                                    'mod_index'      => idx,
                                    'rot_name'       => rot[:name],
                                    'distance_mm'    => pdist[:distance_mm],
                                    'xy_distance_mm' => pdist[:xy_distance_mm],
                                    'z_overshoot_mm' => pdist[:z_overshoot_mm],
                                    'pass'           => pdist[:distance_mm] <= pivot_tol_mm
                                }
                                if pdist[:distance_mm] > pivot_tol_mm
                                    findings << {
                                        'check'       => 'pivot_distance',
                                        'severity'    => 'fail',
                                        'entity_id'   => rot[:inst].persistent_id,
                                        'name'        => rot[:name],
                                        'path'        => "#{path_label} > #{rot[:name]}",
                                        'distance_mm' => pdist[:distance_mm],
                                        'limit_mm'    => pivot_tol_mm,
                                        'message'     => "Pivot '#{rot[:name]}' origin is #{pdist[:distance_mm]} mm from MOD#{idx} hinge stile (limit #{pivot_tol_mm} mm).",
                                        'fix'         => "Move '#{rot[:name]}' origin directly onto the hinge stile edge of MOD#{idx}."
                                    }
                                end
                            end
                        end
                    end
                end

                if has_mve && !has_rot && mve_helpers[idx].nil?
                    findings << {
                        'check'     => 'missing_movement_helper',
                        'severity'  => 'warning',
                        'entity_id' => inst.persistent_id,
                        'name'      => display,
                        'path'      => path_label,
                        'message'   => "Sliding MOD#{idx} in '#{display}' has no 'MVE#{idx}__MovementPoint__...' helper on '#{NA_ROT_PIVOTS_TAG}'.",
                        'fix'       => "Add 'MVE#{idx}__MovementPoint__SlidingPanelTrack' on '#{NA_ROT_PIVOTS_TAG}'."
                    }
                end

                # 7. Open-leaf 3D swing clearance check against nearby 11__/21__/28__ geometry
                if check_clearance && !open_leaves.empty? && !obstacles.empty?
                    open_leaves.each do |open_leaf|
                        hits = na_check_open_leaf_clearance(open_leaf, inst.persistent_id, clearance_radius_mm, obstacles, ctx)
                        hits.each do |col|
                            swing_collisions << col
                            findings << {
                                'check'         => 'swing_collision',
                                'severity'      => 'fail',
                                'entity_id'     => open_leaf[:inst].persistent_id,
                                'name'          => open_leaf[:name],
                                'path'          => "#{path_label} > #{open_leaf[:name]}",
                                'obstacle_id'   => col['obstacle_id'],
                                'obstacle_name' => col['obstacle_name'],
                                'obstacle_tag'  => col['obstacle_tag'],
                                'message'       => "Open door leaf '#{open_leaf[:name]}' in '#{display}' collides with '#{col['obstacle_name']}' (#{col['obstacle_tag']}).",
                                'fix'           => 'Reverse swing hand, reduce opening angle, or move the obstructing furniture/wall clear of the open leaf.'
                            }
                        end
                    end
                end
            end

            if has_swing_mod && !has_door_swings
                findings << {
                    'check'     => 'missing_door_swings',
                    'severity'  => 'fail',
                    'entity_id' => inst.persistent_id,
                    'name'      => display,
                    'path'      => path_label,
                    'message'   => "Swing door '#{display}' is missing 2D swing arc geometry on tag '#{NA_DOOR_SWINGS_TAG}'.",
                    'fix'       => "Add 2D door swing linework tagged '#{NA_DOOR_SWINGS_TAG}' inside '#{display}'."
                }
            end

            door_pass = findings.none? { |f| f['severity'] == 'fail' }
            {
                'id'                   => inst.persistent_id,
                'name'                 => display,
                'adr_code'             => adr_code,
                'tag'                  => tag,
                'path'                 => path_label,
                'pass'                 => door_pass,
                'det'                  => root_det[:det],
                'has_rotation_pivots'  => has_rot_pivot_tag || !rot_helpers.empty?,
                'has_door_swings'      => has_door_swings,
                'mod_count'            => mod_entries.length,
                'pivot_checks'         => pivot_checks,
                'swing_collisions'     => swing_collisions,
                'findings'             => findings
            }
        end
        private_class_method :na_audit_single_door

        def self.na_subtree_has_mod_or_rot?(inst, depth = 0)
            return false unless inst && inst.valid? && inst.definition && depth < 6

            inst.definition.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                cn = na_display_name(child)
                return true if cn.start_with?('MOD', 'ROT', 'MVE')
                return true if na_subtree_has_mod_or_rot?(child, depth + 1)
            end
            false
        end
        private_class_method :na_subtree_has_mod_or_rot?

        def self.na_find_nested_mod_or_rot(inst, prefix, depth)
            hits = []
            return hits unless inst && inst.valid? && inst.definition && depth < 6

            inst.definition.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                cn = na_display_name(child)
                cpath = "#{prefix} > #{cn}"
                if cn.start_with?('MOD', 'ROT', 'MVE')
                    hits << { id: child.persistent_id, name: cn, path: cpath }
                else
                    hits.concat(na_find_nested_mod_or_rot(child, cpath, depth + 1))
                end
            end
            hits
        end
        private_class_method :na_find_nested_mod_or_rot

        def self.na_subtree_has_tag?(inst, target_tag, depth = 0)
            return false unless inst && inst.valid? && inst.definition && depth < 8

            inst.definition.entities.each do |ent|
                return true if ent.respond_to?(:layer) && ent.layer && ent.layer.name.to_s == target_tag

                if Na__EntityResolver.Na__EntityResolver__IsInstance(ent)
                    return true if na_subtree_has_tag?(ent, target_tag, depth + 1)
                end
            end
            false
        end
        private_class_method :na_subtree_has_tag?

        # Compute oriented XY rectangle corners + Z span (in world mm) of a closed door leaf
        # via Na__Serializer__ToWorld (handles open contexts and nested transforms cleanly).
        def self.na_leaf_oriented_footprint_mm(leaf_inst, leaf_path, leaf_world_tr, ctx)
            world_pts = []
            na_collect_world_edge_points(leaf_inst, leaf_path, ctx, world_pts, 0)
            return nil if world_pts.empty?

            inv_leaf = leaf_world_tr.inverse
            lx0 = ly0 = lz0 = Float::INFINITY
            lx1 = ly1 = lz1 = -Float::INFINITY
            world_pts.each do |wp|
                pt = inv_leaf * wp
                x, y, z = pt.x.to_f, pt.y.to_f, pt.z.to_f
                lx0 = x if x < lx0; lx1 = x if x > lx1
                ly0 = y if y < ly0; ly1 = y if y > ly1
                lz0 = z if z < lz0; lz1 = z if z > lz1
            end

            z_mid = (lz0 + lz1) * 0.5
            local_rect = [
                Geom::Point3d.new(lx0, ly0, z_mid),
                Geom::Point3d.new(lx1, ly0, z_mid),
                Geom::Point3d.new(lx1, ly1, z_mid),
                Geom::Point3d.new(lx0, ly1, z_mid)
            ]
            corners_xy = local_rect.map do |p|
                wp = leaf_world_tr * p
                [wp.x.to_f * NA_MM_PER_INCH, wp.y.to_f * NA_MM_PER_INCH]
            end

            world_zs = world_pts.map { |wp| wp.z.to_f * NA_MM_PER_INCH }
            { corners_xy: corners_xy, z_min: world_zs.min, z_max: world_zs.max }
        end
        private_class_method :na_leaf_oriented_footprint_mm

        def self.na_collect_world_edge_points(inst, inst_path, ctx, out_pts, depth)
            return unless inst && inst.valid? && inst.definition && depth < 10

            world = Na__Serializer.Na__Serializer__ToWorld(ctx, inst_path)
            to_world = world[:transform]
            inst.definition.entities.grep(Sketchup::Edge).each do |ed|
                next if ed.hidden?

                out_pts << (to_world * ed.start.position)
                out_pts << (to_world * ed.end.position)
            end
            inst.definition.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)
                next if child.hidden?

                na_collect_world_edge_points(child, inst_path + [child], ctx, out_pts, depth + 1)
            end
        end
        private_class_method :na_collect_world_edge_points

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Swing Clearance Against 11__/21__/28__ Obstacles
# -----------------------------------------------------------------------------

        def self.na_collect_obstacles(model, door_ids, ctx)
            obstacles = []
            model.entities.each do |entity|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(entity)
                next if door_ids[entity.persistent_id] || !na_entity_shown?(entity)

                tag = na_tag_name(entity, model)
                if NA_STOREY_TAG_RE.match?(tag)
                    entity.definition.entities.each do |child|
                        next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)
                        next if door_ids[child.persistent_id] || !na_entity_shown?(child)

                        ctag = na_tag_name(child, model)
                        if NA_OBSTACLE_TAG_RE.match?(ctag)
                            na_walk_obstacle_leaves(child, [entity], ctag, door_ids, ctx, obstacles, 0)
                        end
                    end
                elsif NA_OBSTACLE_TAG_RE.match?(tag)
                    na_walk_obstacle_leaves(entity, [], tag, door_ids, ctx, obstacles, 0)
                end
            end
            obstacles
        end
        private_class_method :na_collect_obstacles

        def self.na_walk_obstacle_leaves(inst, parent_path, root_tag, door_ids, ctx, out, depth)
            return unless inst && inst.valid? && inst.definition
            return if depth > 12 || door_ids[inst.persistent_id] || !na_entity_shown?(inst)

            own_tag = na_tag_name(inst, ctx[:model])
            return if NA_HELPER_TAG_RE.match?(own_tag) || NA_DOOR_TAG_RE.match?(own_tag)

            inst_path = parent_path + [inst]
            faces = inst.definition.entities.grep(Sketchup::Face).select { |f| na_entity_shown?(f) }
            unless faces.empty?
                world = Na__Serializer.Na__Serializer__ToWorld(ctx, inst_path)
                to_world = world[:transform]
                box = na_edge_aabb_world_mm(inst.definition, to_world)
                if box
                    out << {
                        id: inst.persistent_id,
                        name: na_display_name(inst),
                        tag: root_tag,
                        faces: faces,
                        to_world: to_world,
                        world_box: box,
                        world_tris_in: nil # Lazy-built only when coarse AABB overlaps an open leaf
                    }
                end
            end

            inst.definition.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_walk_obstacle_leaves(child, inst_path, root_tag, door_ids, ctx, out, depth + 1)
            end
        end
        private_class_method :na_walk_obstacle_leaves

        def self.na_edge_aabb_world_mm(defn, to_world)
            edges = defn.entities.grep(Sketchup::Edge)
            return nil if edges.empty?

            x0 = y0 = z0 = Float::INFINITY
            x1 = y1 = z1 = -Float::INFINITY
            edges.each do |ed|
                [ed.start.position, ed.end.position].each do |pos|
                    w = to_world * pos
                    x = w.x.to_f * NA_MM_PER_INCH
                    y = w.y.to_f * NA_MM_PER_INCH
                    z = w.z.to_f * NA_MM_PER_INCH
                    x0 = x if x < x0; x1 = x if x > x1
                    y0 = y if y < y0; y1 = y if y > y1
                    z0 = z if z < z0; z1 = z if z > z1
                end
            end
            return nil unless x0.finite?

            [x0, y0, z0, x1, y1, z1]
        end
        private_class_method :na_edge_aabb_world_mm

        def self.na_check_open_leaf_clearance(open_leaf, door_root_id, clearance_radius_mm, obstacles, ctx)
            leaf_inst = open_leaf[:inst]
            leaf_world_tr = open_leaf[:world_tr]
            world_pts = []
            na_collect_world_edge_points(leaf_inst, open_leaf[:path], ctx, world_pts, 0)
            return [] if world_pts.empty?

            inv_leaf = leaf_world_tr.inverse
            wx0 = wy0 = wz0 = Float::INFINITY
            wx1 = wy1 = wz1 = -Float::INFINITY
            lx0 = ly0 = lz0 = Float::INFINITY
            lx1 = ly1 = lz1 = -Float::INFINITY
            world_pts.each do |wp|
                wx = wp.x.to_f * NA_MM_PER_INCH
                wy = wp.y.to_f * NA_MM_PER_INCH
                wz = wp.z.to_f * NA_MM_PER_INCH
                wx0 = wx if wx < wx0; wx1 = wx if wx > wx1
                wy0 = wy if wy < wy0; wy1 = wy if wy > wy1
                wz0 = wz if wz < wz0; wz1 = wz if wz > wz1
                p = inv_leaf * wp
                lx = p.x.to_f; ly = p.y.to_f; lz = p.z.to_f
                lx0 = lx if lx < lx0; lx1 = lx if lx > lx1
                ly0 = ly if ly < ly0; ly1 = ly if ly > ly1
                lz0 = lz if lz < lz0; lz1 = lz if lz > lz1
            end

            # Build inset local box in mm using the leaf's axis scale factors so rotated leaves stay razor-tight.
            parts = Na__Coordinates.Na__Coordinates__Decompose(leaf_world_tr)
            sx = [parts[:scale][0].abs, 1.0e-6].max * NA_MM_PER_INCH
            sy = [parts[:scale][1].abs, 1.0e-6].max * NA_MM_PER_INCH
            sz = [parts[:scale][2].abs, 1.0e-6].max * NA_MM_PER_INCH
            local_box_mm = [lx0 * sx, ly0 * sy, lz0 * sz, lx1 * sx, ly1 * sy, lz1 * sz]
            inset_local_mm = self.Na__Handlers__DoorAudit__InsetBox(local_box_mm, NA_OPEN_LEAF_INSET_MM)
            return [] unless inset_local_mm

            pad = clearance_radius_mm.to_f
            hits = []

            obstacles.each do |obs|
                next if obs[:id] == door_root_id || obs[:id] == leaf_inst.persistent_id

                ob = obs[:world_box]
                next if wx1 + pad < ob[0] || ob[3] + pad < wx0
                next if wy1 + pad < ob[1] || ob[4] + pad < wy0
                next if wz1 + pad < ob[2] || ob[5] + pad < wz0

                obs[:world_tris_in] ||= na_build_world_tris_in(obs[:faces], obs[:to_world])
                collided = obs[:world_tris_in].any? do |tri_in|
                    tri_local_mm = tri_in.map do |pt_w|
                        lp = inv_leaf * pt_w
                        [lp.x.to_f * sx, lp.y.to_f * sy, lp.z.to_f * sz]
                    end
                    self.Na__Handlers__DoorAudit__TriangleIntersectsBox?(tri_local_mm, inset_local_mm)
                end
                next unless collided

                hits << {
                    'obstacle_id'   => obs[:id],
                    'obstacle_name' => obs[:name],
                    'obstacle_tag'  => obs[:tag]
                }
                break if hits.length >= 10
            end

            hits
        end
        private_class_method :na_check_open_leaf_clearance

        def self.na_build_world_tris_in(faces, to_world)
            tris = []
            faces.each do |face|
                mesh = face.mesh(0)
                (1..mesh.count_polygons).each do |pi|
                    idxs = mesh.polygon_at(pi)
                    next unless idxs && idxs.length >= 3

                    p0 = to_world * mesh.point_at(idxs[0].abs)
                    p1 = to_world * mesh.point_at(idxs[1].abs)
                    p2 = to_world * mesh.point_at(idxs[2].abs)
                    tris << [p0, p1, p2]
                end
            end
            tris
        end
        private_class_method :na_build_world_tris_in

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Small Utility Helpers
# -----------------------------------------------------------------------------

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

        def self.na_clean_door_stem(raw_name)
            stem = raw_name.to_s.gsub(/[^A-Za-z0-9]+/, '__').gsub(/\A_+|_+\z/, '')
            stem.empty? ? 'Door' : stem
        end
        private_class_method :na_clean_door_stem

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

    end # module Na__Handlers__DoorAudit
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
