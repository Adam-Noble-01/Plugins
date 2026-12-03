# =============================================================================
# NA SKETCHUP MCP - HANDLERS - WHITECARD ARCHITECTURAL DETAIL AUDIT
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__WhitecardAudit__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__WhitecardAudit
# PURPOSE    : whitecard_detail_audit (1.0.53) - read-only rule-based
#              architectural QA gate for Vale whitecard models:
#              1. chimney_breaks_verge - flush gable chimney must break the
#                 roof verge rather than having a continuous verge/apex crossing it
#              2. existing_velux_protrusion - existing host roof Veluxes must
#                 be flat 2D linework only (<= threshold mm perpendicular thickness)
#              3. rwp_cuts_plinth - Vale downpipes must step around projecting
#                 plinth brickwork with an offset elbow, never notch or pierce it
#              4. existing_roof_eaves_thickness - flags chunky plumb-cut eaves
#                 faces (> threshold mm) on existing pitched roofs
# CREATED    : 02-Dec-2026 (1.0.53)
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__WhitecardAudit

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_INCHES_TO_MM = 25.4
        NA_ALL_CHECKS   = %w[
            chimney_breaks_verge
            existing_velux_protrusion
            rwp_cuts_plinth
            existing_roof_eaves_thickness
        ].freeze

        NA_SKIP_SUBTREE_RE = /\A00__OriginPoint|__HELPER|2D__CAD|(?:^|[^a-z0-9])cad(?:$|[^a-z0-9])|cad__|Reference__CAD|PhotoMatch|\APM\d{2}__|Topography|Terrain|Site__Ground/i.freeze
        NA_CHIMNEY_WRAP_RE = /chimneys|wallsandchimneys|walls_and_chimneys/i.freeze
        NA_CHIMNEY_RE      = /chimney|(?:^|[^a-z0-9])ch\d+(?:$|[^a-z0-9])|flue/i.freeze
        NA_CHIMNEY_EX_RE   = /(?:^|[^a-z0-9_])pots?(?:$|[^a-z0-9_])|_pots?(?:$|_)|cowl|flashing|gutter|rwp_|_rwp|downpipe/i.freeze
        NA_VELUX_RE        = /velux|rooflight|skylight|roof_window|roofwindow/i.freeze
        NA_VELUX_EX_RE     = /lantern|orangery|proposed/i.freeze
        NA_RWP_WRAP_RE     = /downpipes|rainwater_pipes/i.freeze
        NA_RWP_RE          = /(?:^|[^a-z0-9])rwp(?:$|[^a-z0-9])|rwp_|_rwp|downpipe|down_pipe|rainwater_pipe|rain_pipe|drainpipe/i.freeze
        NA_RWP_EX_RE       = /gutter|hopper_only|clip|bracket/i.freeze
        NA_PLINTH_RE       = /plinth|dwarf_wall|dwarfwall|base_wall|brick_base|orangery.*brick|orangery.*wall|orangery.*plinth/i.freeze
        NA_PLINTH_EX_RE    = /(?:^|[^a-z0-9])rwp(?:$|[^a-z0-9])|rwp_|_rwp|downpipe|rainwater|window|door|glaz|cornice|fascia|roof|lantern|column|pilaster|entablature/i.freeze
        NA_ROOF_RE         = /roof|verge|barge|tile|slate|eave/i.freeze
        NA_ROOF_EX_RE      = /chimney|lantern|velux|rooflight|skylight|flat_roof|orangery|proposed|parapet|dormer|fascia|gutter|soffit|dentil|rwp_|_rwp/i.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | whitecard_detail_audit
# -----------------------------------------------------------------------------

        def self.Na__Handlers__WhitecardAudit__Audit(params, ctx)
            model = ctx[:model]
            checks = Na__Params.Na__Params__Array(params, 'checks', NA_ALL_CHECKS, min_items: 1, max_items: 8)
            checks.each do |c|
                unless NA_ALL_CHECKS.include?(c.to_s)
                    raise Na__McpError.new('invalid_params', "Unknown whitecard check '#{c}'.",
                                           "Allowed checks: #{NA_ALL_CHECKS.join(', ')}.")
                end
            end
            checks = checks.map(&:to_s).uniq

            include_hidden      = Na__Params.Na__Params__Boolean(params, 'include_hidden', false)
            max_depth           = Na__Params.Na__Params__Integer(params, 'max_depth', 16, min: 0, max: 32)
            verge_margin_mm     = Na__Params.Na__Params__Number(params, 'verge_margin_mm', 150.0, min: 20.0, max: 600.0)
            min_interior_mm     = Na__Params.Na__Params__Number(params, 'min_interior_mm', 80.0, min: 10.0, max: 400.0)
            max_velux_mm        = Na__Params.Na__Params__Number(params, 'max_velux_protrusion_mm', 12.0, min: 1.0, max: 200.0)
            min_elbow_mm        = Na__Params.Na__Params__Number(params, 'min_elbow_offset_mm', 20.0, min: 5.0, max: 200.0)
            max_eaves_mm        = Na__Params.Na__Params__Number(params, 'max_eaves_thickness_mm', 125.0, min: 30.0, max: 400.0)

            targets = if Na__Params.Na__Params__Has(params, 'ids')
                          ids = Na__Params.Na__Params__IdArray(params, 'ids')
                          ids.map { |id| Na__EntityResolver.Na__EntityResolver__RequireInstance(model, id, 'ids') }
                      else
                          model.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                      end

            bucket = {
                chimneys: [],
                veluxes: [],
                rwp_points: [],
                plinth_faces: [],
                roof_sloped_edges: [],
                roof_eaves_faces: [],
                roof_all_points: []
            }

            explicit_ids = Na__Params.Na__Params__Has(params, 'ids')
            targets.each do |inst|
                na_collect(inst, Geom::Transformation.new, '', 0, max_depth, include_hidden,
                           explicit_ids, false, false, false, false, false, bucket)
            end

            findings = []

            # 1. chimney_breaks_verge
            if checks.include?('chimney_breaks_verge') && !bucket[:chimneys].empty?
                roof_center = na_centroid_xy(bucket[:roof_all_points])
                bucket[:chimneys].each do |ch|
                    hit = self.Na__Handlers__WhitecardAudit__CheckChimneyVergeEdges(
                        ch[:shaft_box], roof_center, bucket[:roof_sloped_edges],
                        verge_margin_mm: verge_margin_mm, min_interior_mm: min_interior_mm
                    )
                    next unless hit

                    findings << {
                        'check'       => 'chimney_breaks_verge',
                        'severity'    => 'error',
                        'entity_id'   => ch[:id],
                        'name'        => ch[:name],
                        'path'        => ch[:path],
                        'centroid_mm' => na_round_pt(hit['sample_point_mm']),
                        'metrics'     => {
                            'bridging_edges'     => hit['bridging_edges'],
                            'max_penetration_mm' => hit['max_penetration_mm'].round(1),
                            'chimney_box_mm'     => ch[:shaft_box].map { |v| v.round(1) }
                        },
                        'message'     => "Chimney '#{ch[:name]}' has #{hit['bridging_edges']} sloped roof/verge edge(s) crossing its outer gable width (up to #{hit['max_penetration_mm'].round(0)} mm inside shaft).",
                        'fix'         => 'Break the gable roof verge and bargeboard cleanly at the chimney cheeks; never run a continuous triangular verge across a flush gable chimney.'
                    }
                end
            end

            # 2. existing_velux_protrusion
            if checks.include?('existing_velux_protrusion') && !bucket[:veluxes].empty?
                bucket[:veluxes].each do |vx|
                    next if vx[:points].length < 3

                    normal = vx[:normal]
                    next unless normal

                    thickness = self.Na__Handlers__WhitecardAudit__MeasurePlaneThickness(vx[:points], normal)
                    next if thickness <= max_velux_mm

                    findings << {
                        'check'       => 'existing_velux_protrusion',
                        'severity'    => 'error',
                        'entity_id'   => vx[:id],
                        'name'        => vx[:name],
                        'path'        => vx[:path],
                        'centroid_mm' => na_round_pt(na_centroid_3d(vx[:points])),
                        'metrics'     => {
                            'protrusion_mm' => thickness.round(1),
                            'limit_mm'      => max_velux_mm.round(1)
                        },
                        'message'     => "Existing roof Velux '#{vx[:name]}' protrudes #{thickness.round(1)} mm perpendicular to its roof plane (limit #{max_velux_mm.round(1)} mm).",
                        'fix'         => 'Draw existing-house roof Veluxes as flat 2D linework only (0 mm protrusion on the roof plane), never raised 3D extruded boxes.'
                    }
                end
            end

            # 3. rwp_cuts_plinth
            if checks.include?('rwp_cuts_plinth') && !bucket[:rwp_points].empty? && !bucket[:plinth_faces].empty?
                bucket[:rwp_points].each do |rwp|
                    rwp_box = na_points_box(rwp[:points])
                    next unless rwp_box && (rwp_box[5] - rwp_box[2]) >= 800.0

                    # Restrict to low plinth/dwarf-wall faces near the bottom of the downpipe (skip full-height return walls).
                    plinth_top_cap = rwp_box[2] + 950.0
                    nearby = bucket[:plinth_faces].select do |pf|
                        na_boxes_near_xy?(rwp_box, pf[:box], 450.0) &&
                            pf[:box][5] < rwp_box[5] - 350.0 &&
                            pf[:box][2] < plinth_top_cap &&
                            pf[:box][5] > rwp_box[2] + 20.0
                    end
                    next if nearby.empty?

                    # Focus on the bottom plinth band (lowest projecting masonry) vs clean mid-shaft (excluding top hopper).
                    low_faces = nearby.select { |pf| pf[:box][5] <= rwp_box[2] + 650.0 }
                    band_faces = low_faces.empty? ? nearby : low_faces
                    p_zmin = [band_faces.map { |pf| pf[:box][2] }.min, rwp_box[2]].max
                    p_zmax = [band_faces.map { |pf| pf[:box][5] }.max, rwp_box[2] + 650.0].min

                    lower_pts = rwp[:points].select { |p| p[2] >= p_zmin + 15.0 && p[2] <= p_zmax - 15.0 }
                    upper_z0  = [p_zmax + 250.0, rwp_box[2] + 750.0].max
                    upper_z1  = rwp_box[5] - 380.0
                    upper_pts = rwp[:points].select { |p| p[2] >= upper_z0 && p[2] <= upper_z1 }
                    next if lower_pts.empty? || upper_pts.empty?

                    lower_xy = na_centroid_xy(lower_pts)
                    upper_xy = na_centroid_xy(upper_pts)
                    verdict = self.Na__Handlers__WhitecardAudit__ClassifyRwpPlinth(
                        upper_xy, lower_xy, band_faces, min_elbow_offset_mm: min_elbow_mm
                    )
                    next unless verdict && verdict['cuts_plinth']

                    findings << {
                        'check'       => 'rwp_cuts_plinth',
                        'severity'    => 'error',
                        'entity_id'   => rwp[:id],
                        'name'        => rwp[:name],
                        'path'        => rwp[:path],
                        'centroid_mm' => [lower_xy[0].round(1), lower_xy[1].round(1), ((p_zmin + p_zmax) * 0.5).round(1)],
                        'metrics'     => {
                            'elbow_offset_mm'     => verdict['elbow_offset_mm'].round(1),
                            'plinth_overhang_mm'  => verdict['plinth_overhang_mm'].round(1),
                            'notch_faces_nearby'  => verdict['notch_faces_nearby']
                        },
                        'message'     => "Downpipe '#{rwp[:name]}' runs straight through/behind the projecting plinth (elbow offset #{verdict['elbow_offset_mm'].round(1)} mm; plinth projects #{verdict['plinth_overhang_mm'].round(1)} mm beyond pipe).",
                        'fix'         => 'Keep the brickwork plinth completely unbroken and route the Vale downpipe outward around it with an offset elbow.'
                    }
                end
            end

            # 4. existing_roof_eaves_thickness
            if checks.include?('existing_roof_eaves_thickness') && !bucket[:roof_eaves_faces].empty?
                flagged_eaves = {}
                bucket[:roof_eaves_faces].each do |ef|
                    next if ef[:z_span_mm] <= max_eaves_mm
                    # Keep the worst offending face per container so output stays crisp.
                    prev = flagged_eaves[ef[:id]]
                    flagged_eaves[ef[:id]] = ef if prev.nil? || ef[:z_span_mm] > prev[:z_span_mm]
                end
                flagged_eaves.each_value do |ef|
                    findings << {
                        'check'       => 'existing_roof_eaves_thickness',
                        'severity'    => 'warning',
                        'entity_id'   => ef[:id],
                        'name'        => ef[:name],
                        'path'        => ef[:path],
                        'centroid_mm' => na_round_pt(ef[:centroid_mm]),
                        'metrics'     => {
                            'eaves_thickness_mm' => ef[:z_span_mm].round(1),
                            'eaves_width_mm'     => ef[:horiz_span_mm].round(1),
                            'limit_mm'           => max_eaves_mm.round(1)
                        },
                        'message'     => "Existing pitched roof '#{ef[:name]}' has a #{ef[:z_span_mm].round(1)} mm thick vertical eaves face across #{ef[:horiz_span_mm].round(0)} mm width (limit #{max_eaves_mm.round(1)} mm).",
                        'fix'         => 'Detail pitched roof eaves with crisp thin tile overhang (40-90 mm) plus proper fascia/soffit/gutter rather than a chunky plumb-cut slab.'
                    }
                end
            end

            counts = {
                'chimneys_checked'       => bucket[:chimneys].length,
                'veluxes_checked'        => bucket[:veluxes].length,
                'downpipes_checked'      => bucket[:rwp_points].length,
                'plinth_faces_indexed'   => bucket[:plinth_faces].length,
                'roof_eaves_checked'     => bucket[:roof_eaves_faces].length
            }
            self.Na__Handlers__WhitecardAudit__SummarizeFindings(findings, counts, checks)
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Geometric Evaluators (tested offline in Tests__BridgeCore)
# -----------------------------------------------------------------------------

        # Check whether any sloped roof/verge edges bridge across the outer gable
        # width of a chimney stack.
        # chimney_box: [xmin, ymin, zmin, xmax, ymax, zmax] in mm
        # roof_center: [cx, cy] in mm (or nil)
        # sloped_edges: array of [x1, y1, z1, x2, y2, z2] in mm
        def self.Na__Handlers__WhitecardAudit__CheckChimneyVergeEdges(chimney_box, roof_center, sloped_edges,
                                                                      verge_margin_mm: 150.0, min_interior_mm: 80.0)
            return nil unless chimney_box && sloped_edges && !sloped_edges.empty?

            cxmin, cymin, czmin, cxmax, cymax, czmax = chimney_box
            ccx = (cxmin + cxmax) * 0.5
            ccy = (cymin + cymax) * 0.5
            z_low  = czmin - 200.0
            z_high = czmax - 120.0

            bridging = 0
            max_pen  = 0.0
            sample   = nil

            sloped_edges.each do |seg|
                x1, y1, z1, x2, y2, z2 = seg
                ez_min = z1 < z2 ? z1 : z2
                ez_max = z1 > z2 ? z1 : z2
                next if ez_max < z_low || ez_min > z_high

                dx = x2 - x1
                dy = y2 - y1
                hlen = Math.hypot(dx, dy)
                next if hlen < 120.0

                ux = dx / hlen
                uy = dy / hlen
                # Perpendicular horizontal axis v = (-uy, ux)
                vx = -uy
                vy = ux

                # Project chimney 4 XY corners onto u (slope travel axis) and v (ridge/normal axis)
                corners = [[cxmin, cymin], [cxmax, cymin], [cxmax, cymax], [cxmin, cymax]]
                u_vals = corners.map { |px, py| px * ux + py * uy }
                v_vals = corners.map { |px, py| px * vx + py * vy }
                ch_u0 = u_vals.min
                ch_u1 = u_vals.max
                ch_v0 = v_vals.min
                ch_v1 = v_vals.max
                ch_vmid = (ch_v0 + ch_v1) * 0.5

                e_u0 = [x1 * ux + y1 * uy, x2 * ux + y2 * uy].min
                e_u1 = [x1 * ux + y1 * uy, x2 * ux + y2 * uy].max
                e_v  = ((x1 + x2) * 0.5) * vx + ((y1 + y2) * 0.5) * vy

                # Edge must lie near the chimney along v (either intersecting or within verge_margin_mm outside)
                next if e_v < ch_v0 - verge_margin_mm || e_v > ch_v1 + verge_margin_mm

                # Exclude roof-facing (inward) edges and interior side-cheek abutments:
                # a bridged gable verge runs flush on or outward past the chimney's outer gable face.
                if roof_center
                    out_dot = (ccx - roof_center[0]) * vx + (ccy - roof_center[1]) * vy
                    if out_dot.abs > 150.0
                        out_sign = out_dot >= 0.0 ? 1.0 : -1.0
                        ch_v_outer = out_sign > 0.0 ? ch_v1 : ch_v0
                        next if (e_v - ch_v_outer) * out_sign < -10.0
                    end
                end

                # Measure how far the sloped edge penetrates strictly INSIDE the chimney's u-interval [ch_u0, ch_u1]
                # Require penetration into the chimney core (at least max(min_interior_mm, 28% of shaft width))
                # so minor tapered cheek/corbel abutments do not false-positive.
                ch_u_width = ch_u1 - ch_u0
                min_req = [min_interior_mm.to_f, ch_u_width * 0.28].max
                ov0 = e_u0 > ch_u0 ? e_u0 : ch_u0
                ov1 = e_u1 < ch_u1 ? e_u1 : ch_u1
                pen = ov1 - ov0
                next if pen < min_req

                bridging += 1
                if pen > max_pen
                    max_pen = pen
                    sample = [(x1 + x2) * 0.5, (y1 + y2) * 0.5, (z1 + z2) * 0.5]
                end
            end

            return nil if bridging.zero?

            { 'bridging_edges' => bridging, 'max_penetration_mm' => max_pen, 'sample_point_mm' => sample }
        end

        # Measure perpendicular thickness (mm) of a 3D point cloud along a unit plane normal.
        def self.Na__Handlers__WhitecardAudit__MeasurePlaneThickness(points, normal)
            return 0.0 if points.nil? || points.length < 2 || normal.nil?

            nx, ny, nz = normal
            len = Math.sqrt(nx * nx + ny * ny + nz * nz)
            return 0.0 if len < 1.0e-9

            nx /= len; ny /= len; nz /= len
            min_d = Float::INFINITY
            max_d = -Float::INFINITY
            points.each do |pt|
                d = pt[0] * nx + pt[1] * ny + pt[2] * nz
                min_d = d if d < min_d
                max_d = d if d > max_d
            end
            max_d - min_d
        end

        # Determine whether a vertical downpipe cuts/notches a projecting brickwork plinth
        # rather than bending outward around it with an offset elbow.
        # nearby_plinth_faces: array of { box: [...], normal_xy: [nx, ny], centroid_mm: [cx, cy, cz] }
        def self.Na__Handlers__WhitecardAudit__ClassifyRwpPlinth(upper_xy, lower_xy, nearby_plinth_faces,
                                                                 min_elbow_offset_mm: 20.0)
            return nil unless upper_xy && lower_xy && nearby_plinth_faces && !nearby_plinth_faces.empty?

            elbow_offset = Math.hypot(lower_xy[0] - upper_xy[0], lower_xy[1] - upper_xy[1])
            max_overhang = -Float::INFINITY
            notch_faces  = 0

            nearby_plinth_faces.each do |pf|
                nx, ny = pf[:normal_xy]
                nlen = Math.hypot(nx, ny)
                next if nlen < 0.5

                nx /= nlen; ny /= nlen
                cx, cy = pf[:centroid_mm][0], pf[:centroid_mm][1]
                # Tangent vector along plinth face
                tx = -ny; ty = nx
                tangential_dist = ((lower_xy[0] - cx) * tx + (lower_xy[1] - cy) * ty).abs
                # Positive signed_out means plinth face is FURTHER OUT along its outward normal than lower_xy
                # (i.e. lower_xy sits BEHIND the outer plinth face).
                signed_behind = (cx - lower_xy[0]) * nx + (cy - lower_xy[1]) * ny

                if tangential_dist <= 500.0 && signed_behind > 8.0 && signed_behind < 260.0
                    max_overhang = signed_behind if signed_behind > max_overhang
                end
                # Notch side-cheeks sit very close to the pipe centre in XY
                if na_point_to_box_xy_dist(lower_xy, pf[:box]) <= 35.0
                    notch_faces += 1
                end
            end

            overhang = max_overhang > 0.0 ? max_overhang : 0.0
            cuts = elbow_offset < min_elbow_offset_mm && (overhang >= 15.0 || notch_faces >= 2)
            {
                'cuts_plinth'        => cuts,
                'elbow_offset_mm'    => elbow_offset,
                'plinth_overhang_mm' => overhang,
                'notch_faces_nearby' => notch_faces
            }
        end

        def self.Na__Handlers__WhitecardAudit__SummarizeFindings(findings, counts, checks)
            errors   = findings.count { |f| f['severity'] == 'error' }
            warnings = findings.count { |f| f['severity'] == 'warning' }
            clean    = errors.zero? && warnings.zero?
            summary  = if clean
                           "PASS: 0 architectural whitecard issues across #{checks.length} check(s) " \
                           "(chimneys: #{counts['chimneys_checked']}, veluxes: #{counts['veluxes_checked']}, " \
                           "downpipes: #{counts['downpipes_checked']}, roof eaves faces: #{counts['roof_eaves_checked']})."
                       else
                           brief = findings.first(4).map { |f| "#{f['check']}(#{f['name']})" }.join(', ')
                           "FAIL: #{errors} error(s), #{warnings} warning(s) found — #{brief}."
                       end
            {
                'pass'     => clean,
                'errors'   => errors,
                'warnings' => warnings,
                'checks'   => checks,
                'counts'   => counts,
                'findings' => findings,
                'summary'  => summary
            }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Traversal & Geometry Helpers
# -----------------------------------------------------------------------------

        def self.na_collect(inst, parent_tr, prefix, depth, max_depth, include_hidden, explicit_root,
                            in_chimney, in_velux, in_rwp, in_plinth, in_roof, bucket)
            return unless inst && inst.valid?
            return if !include_hidden && !na_entity_shown?(inst)

            defn = inst.definition
            return unless defn

            display = inst.name.to_s.empty? ? defn.name.to_s : inst.name.to_s
            path    = prefix.empty? ? display : "#{prefix} > #{display}"
            tag     = Na__EntityResolver.Na__EntityResolver__TagDisplayName(inst.layer)
            label   = "#{display} #{defn.name} #{tag}"

            return if !explicit_root && (NA_SKIP_SUBTREE_RE.match?(display) || NA_SKIP_SUBTREE_RE.match?(tag))

            tr = parent_tr * inst.transformation

            is_chimney_wrap = NA_CHIMNEY_WRAP_RE.match?(display)
            is_chimney = !in_chimney && !is_chimney_wrap && NA_CHIMNEY_RE.match?(display) && !NA_CHIMNEY_EX_RE.match?(display)
            is_velux   = !in_velux   && NA_VELUX_RE.match?(display) && !NA_VELUX_EX_RE.match?(path) && !NA_VELUX_EX_RE.match?(tag)
            is_rwp_wrap = NA_RWP_WRAP_RE.match?(display)
            is_rwp     = !in_rwp && !is_rwp_wrap && NA_RWP_RE.match?(display) && !NA_RWP_EX_RE.match?(display)
            is_plinth  = in_plinth   || (NA_PLINTH_RE.match?(display) && !NA_PLINTH_EX_RE.match?(display))
            is_roof    = in_roof     || (NA_ROOF_RE.match?(display)   && !NA_ROOF_EX_RE.match?(display))

            # Collect Chimney as a single unified container (unless it wraps multiple distinct chimney children).
            if is_chimney
                child_insts = defn.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                chimney_children = child_insts.select do |c|
                    cn = c.name.to_s.empty? ? c.definition.name.to_s : c.name.to_s
                    NA_CHIMNEY_RE.match?(cn) && !NA_CHIMNEY_EX_RE.match?(cn)
                end
                if chimney_children.length >= 2 && defn.entities.grep(Sketchup::Edge).empty?
                    child_insts.each do |c|
                        na_collect(c, tr, path, depth + 1, max_depth, include_hidden, false,
                                   false, false, false, false, false, bucket)
                    end
                    return
                end
                pts = []
                na_collect_subtree_points(inst, parent_tr, include_hidden, pts)
                if pts.length >= 4
                    full_box = na_points_box(pts)
                    height = full_box[5] - full_box[2]
                    shaft_pts = height > 450.0 ? pts.select { |p| p[2] <= full_box[5] - 250.0 } : pts
                    shaft_box = na_points_box(shaft_pts.empty? ? pts : shaft_pts)
                    bucket[:chimneys] << {
                        id: inst.persistent_id, name: display, path: path,
                        full_box: full_box, shaft_box: shaft_box
                    }
                end
                return
            end

            # Collect Velux: if it contains individual Velux child instances, recurse so each Velux is measured cleanly.
            if is_velux
                child_insts = defn.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                if child_insts.length >= 2 && defn.entities.grep(Sketchup::Edge).empty?
                    child_insts.each do |c|
                        na_collect(c, tr, path, depth + 1, max_depth, include_hidden, false,
                                   false, false, false, false, false, bucket)
                    end
                    return
                end
                pts = []
                normal = na_collect_velux_geometry(inst, parent_tr, include_hidden, pts)
                if pts.length >= 3 && normal
                    bucket[:veluxes] << { id: inst.persistent_id, name: display, path: path, points: pts, normal: normal }
                end
                return
            end

            # Collect RWP / downpipe: cluster disconnected pipes if one container holds multiple downpipes.
            if is_rwp
                child_insts = defn.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                rwp_children = child_insts.select { |c| na_subtree_height_mm(c, tr, include_hidden) >= 400.0 }
                if rwp_children.length >= 2 && defn.entities.grep(Sketchup::Edge).empty?
                    rwp_children.each do |c|
                        na_collect(c, tr, path, depth + 1, max_depth, include_hidden, false,
                                   false, false, false, false, false, bucket)
                    end
                    return
                end
                pts = []
                na_collect_subtree_points(inst, parent_tr, include_hidden, pts)
                if pts.length >= 4
                    bucket[:rwp_points] << { id: inst.persistent_id, name: display, path: path, points: pts }
                end
                return
            end

            # Own raw geometry in this container:
            unless in_chimney
                # Collect sloped edges for chimney_breaks_verge (skip proposed orangery / lanterns).
                skip_verge_src = /orangery|proposed|lantern|velux|dormer|rwp|downpipe/i.match?(path) || /orangery|proposed/i.match?(tag)
                unless skip_verge_src
                    defn.entities.grep(Sketchup::Edge).each do |edge|
                        next if !include_hidden && !na_entity_shown?(edge)
                        next if edge.soft? || edge.smooth?

                        p1 = na_world_mm(edge.start.position, tr)
                        p2 = na_world_mm(edge.end.position, tr)
                        dz = (p2[2] - p1[2]).abs
                        hlen = Math.hypot(p2[0] - p1[0], p2[1] - p1[1])
                        next if hlen < 120.0 || dz < 30.0

                        slope = dz / hlen
                        next if slope < 0.21 || slope > 3.73 # ~12 deg to 75 deg

                        bucket[:roof_sloped_edges] << [p1[0], p1[1], p1[2], p2[0], p2[1], p2[2]]
                        bucket[:roof_all_points] << p1 << p2 if is_roof
                    end
                end
            end

            # Collect Plinth near-vertical faces
            if is_plinth
                defn.entities.grep(Sketchup::Face).each do |face|
                    next if !include_hidden && !na_entity_shown?(face)

                    pts = face.outer_loop.vertices.map { |v| na_world_mm(v.position, tr) }
                    next if pts.length < 3

                    box = na_points_box(pts)
                    next if (box[5] - box[2]) < 80.0

                    norm = Na__LinearMath.Na__LinearMath__PolygonNormal(pts)
                    next unless norm && norm[2].abs < 0.25

                    bucket[:plinth_faces] << {
                        box: box,
                        normal_xy: [norm[0], norm[1]],
                        centroid_mm: na_centroid_3d(pts)
                    }
                end
            end

            # Collect Existing Pitched Roof plumb-cut eaves faces
            if is_roof
                defn.entities.grep(Sketchup::Face).each do |face|
                    next if !include_hidden && !na_entity_shown?(face)

                    pts = face.outer_loop.vertices.map { |v| na_world_mm(v.position, tr) }
                    next if pts.length < 4

                    norm = Na__LinearMath.Na__LinearMath__PolygonNormal(pts)
                    next unless norm && norm[2].abs < 0.25

                    box = na_points_box(pts)
                    z_span = box[5] - box[2]
                    next if z_span < 30.0 || z_span > 450.0

                    h_span = Math.hypot(box[3] - box[0], box[4] - box[1])
                    next if h_span < 500.0 || (h_span / z_span) < 2.5

                    # Require at least 2 near-horizontal boundary edges (top & bottom of eaves cut)
                    horiz_edges = 0
                    face.outer_loop.edges.each do |e|
                        ep1 = na_world_mm(e.start.position, tr)
                        ep2 = na_world_mm(e.end.position, tr)
                        elen = Math.hypot(ep2[0] - ep1[0], ep2[1] - ep1[1])
                        horiz_edges += 1 if elen >= 400.0 && (ep2[2] - ep1[2]).abs <= 15.0
                    end
                    next if horiz_edges < 2

                    bucket[:roof_eaves_faces] << {
                        id: inst.persistent_id,
                        name: display,
                        path: path,
                        z_span_mm: z_span,
                        horiz_span_mm: h_span,
                        centroid_mm: na_centroid_3d(pts)
                    }
                end
            end

            return if depth >= max_depth

            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_collect(child, tr, path, depth + 1, max_depth, include_hidden, false,
                           in_chimney, in_velux, in_rwp, is_plinth, is_roof, bucket)
            end
        end
        private_class_method :na_collect

        def self.na_collect_subtree_points(inst, parent_tr, include_hidden, out_pts)
            return unless inst && inst.valid?
            return if !include_hidden && !na_entity_shown?(inst)

            defn = inst.definition
            return unless defn

            tr = parent_tr * inst.transformation
            defn.entities.grep(Sketchup::Edge).each do |edge|
                next if !include_hidden && !na_entity_shown?(edge)

                out_pts << na_world_mm(edge.start.position, tr)
                out_pts << na_world_mm(edge.end.position, tr)
            end
            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_collect_subtree_points(child, tr, include_hidden, out_pts)
            end
        end
        private_class_method :na_collect_subtree_points

        def self.na_collect_velux_geometry(inst, parent_tr, include_hidden, out_pts)
            best_area = -1.0
            best_norm = nil
            edge_dirs = []

            walker = lambda do |node, ptr|
                return unless node && node.valid?
                return if !include_hidden && !na_entity_shown?(node)

                defn = node.definition
                return unless defn

                tr = ptr * node.transformation
                defn.entities.grep(Sketchup::Face).each do |face|
                    next if !include_hidden && !na_entity_shown?(face)

                    pts = face.outer_loop.vertices.map { |v| na_world_mm(v.position, tr) }
                    next if pts.length < 3

                    a = face.area.to_f
                    if a > best_area
                        n = Na__LinearMath.Na__LinearMath__PolygonNormal(pts)
                        if n && Math.sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]) > 0.5
                            best_area = a
                            best_norm = n
                        end
                    end
                end
                defn.entities.grep(Sketchup::Edge).each do |edge|
                    next if !include_hidden && !na_entity_shown?(edge)

                    p1 = na_world_mm(edge.start.position, tr)
                    p2 = na_world_mm(edge.end.position, tr)
                    out_pts << p1 << p2
                    dv = [p2[0] - p1[0], p2[1] - p1[1], p2[2] - p1[2]]
                    dlen = Math.sqrt(dv[0] * dv[0] + dv[1] * dv[1] + dv[2] * dv[2])
                    edge_dirs << [dlen, dv[0] / dlen, dv[1] / dlen, dv[2] / dlen] if dlen > 20.0
                end
                defn.entities.each do |child|
                    walker.call(child, tr) if Na__EntityResolver.Na__EntityResolver__IsInstance(child)
                end
            end

            walker.call(inst, parent_tr)
            return best_norm if best_norm

            # Pure 2D linework (no faces): infer roof plane normal from two longest non-collinear edges.
            sorted = edge_dirs.sort_by { |e| -e[0] }
            return nil if sorted.length < 2

            e0 = sorted[0]
            sorted[1..-1].each do |e1|
                cx = e0[2] * e1[3] - e0[3] * e1[2]
                cy = e0[3] * e1[1] - e0[1] * e1[3]
                cz = e0[1] * e1[2] - e0[2] * e1[1]
                clen = Math.sqrt(cx * cx + cy * cy + cz * cz)
                return [cx / clen, cy / clen, cz / clen] if clen > 0.25
            end
            nil
        end
        private_class_method :na_collect_velux_geometry

        def self.na_subtree_height_mm(inst, parent_tr, include_hidden)
            pts = []
            na_collect_subtree_points(inst, parent_tr, include_hidden, pts)
            return 0.0 if pts.empty?

            box = na_points_box(pts)
            box[5] - box[2]
        end
        private_class_method :na_subtree_height_mm

        def self.na_world_mm(pt, tr)
            w = tr * pt
            [w.x.to_f * NA_INCHES_TO_MM, w.y.to_f * NA_INCHES_TO_MM, w.z.to_f * NA_INCHES_TO_MM]
        end
        private_class_method :na_world_mm

        def self.na_points_box(pts)
            return nil if pts.nil? || pts.empty?

            x0 = y0 = z0 = Float::INFINITY
            x1 = y1 = z1 = -Float::INFINITY
            pts.each do |p|
                x0 = p[0] if p[0] < x0; x1 = p[0] if p[0] > x1
                y0 = p[1] if p[1] < y0; y1 = p[1] if p[1] > y1
                z0 = p[2] if p[2] < z0; z1 = p[2] if p[2] > z1
            end
            [x0, y0, z0, x1, y1, z1]
        end
        private_class_method :na_points_box

        def self.na_boxes_near_xy?(a, b, pad)
            a[0] - pad <= b[3] && a[3] + pad >= b[0] && a[1] - pad <= b[4] && a[4] + pad >= b[1]
        end
        private_class_method :na_boxes_near_xy?

        def self.na_point_to_box_xy_dist(pt, box)
            dx = pt[0] < box[0] ? box[0] - pt[0] : (pt[0] > box[3] ? pt[0] - box[3] : 0.0)
            dy = pt[1] < box[1] ? box[1] - pt[1] : (pt[1] > box[4] ? pt[1] - box[4] : 0.0)
            Math.hypot(dx, dy)
        end
        private_class_method :na_point_to_box_xy_dist

        def self.na_centroid_xy(pts)
            return nil if pts.nil? || pts.empty?

            sx = 0.0; sy = 0.0
            pts.each { |p| sx += p[0]; sy += p[1] }
            [sx / pts.length, sy / pts.length]
        end
        private_class_method :na_centroid_xy

        def self.na_centroid_3d(pts)
            return [0.0, 0.0, 0.0] if pts.nil? || pts.empty?

            sx = 0.0; sy = 0.0; sz = 0.0
            pts.each { |p| sx += p[0]; sy += p[1]; sz += p[2] }
            n = pts.length.to_f
            [sx / n, sy / n, sz / n]
        end
        private_class_method :na_centroid_3d

        def self.na_round_pt(pt)
            return [0.0, 0.0, 0.0] unless pt

            [pt[0].to_f.round(1), pt[1].to_f.round(1), pt[2].to_f.round(1)]
        end
        private_class_method :na_round_pt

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

    end # module Na__Handlers__WhitecardAudit
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
