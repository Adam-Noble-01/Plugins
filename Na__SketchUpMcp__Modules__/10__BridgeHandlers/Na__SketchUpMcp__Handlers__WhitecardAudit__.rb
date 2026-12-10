# =============================================================================
# NA SKETCHUP MCP - HANDLERS - WHITECARD ARCHITECTURAL DETAIL AUDIT
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__WhitecardAudit__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__WhitecardAudit
# PURPOSE    : whitecard_detail_audit (1.0.53, extended 1.0.56) - read-only
#              rule-based architectural QA gate for Vale whitecard models:
#              1. chimney_breaks_verge - flush gable chimney must break the
#                 roof verge rather than having a continuous verge/apex crossing it
#              2. existing_velux_protrusion - existing host roof Veluxes must
#                 be flat 2D linework only (<= threshold mm perpendicular thickness)
#              3. rwp_cuts_plinth - Vale downpipes must step around projecting
#                 plinth brickwork with an offset elbow, never notch or pierce it
#              4. existing_roof_eaves_thickness - flags chunky plumb-cut eaves
#                 faces (> threshold mm) on existing pitched roofs
#              5. lantern_eaves_plate (1.0.56) - overhanging lantern/orangery
#                 roofs (>= 20 mm) must carry a vertical fascia eaves plate
#                 (>= 20 mm tall, Vale standard 30 mm), not knife-edge tails
#              6. round_rwp_sharp_elbows (1.0.56) - round rainwater pipes must
#                 use smooth radiused elbow arcs, never sharp unradiused mitres
#              7. hanging_tile_border_l40 (1.0.56) - vertical wall-applied
#                 Na Face Pattern hanging tiles must carry a Dark Grey (L40)
#                 defining border along their free bottom horizontal edge
# CREATED    : 02-Dec-2026 (1.0.53)
# UPDATED    : 10-Dec-2026 (1.0.56)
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
            lantern_eaves_plate
            round_rwp_sharp_elbows
            hanging_tile_border_l40
        ].freeze

        NA_SKIP_SUBTREE_RE    = /\A00__OriginPoint|__HELPER|2D__CAD|(?:^|[^a-z0-9])cad(?:$|[^a-z0-9])|cad__|Reference__CAD|PhotoMatch|\APM\d{2}__|Topography|Terrain|Site__Ground/i.freeze
        NA_CHIMNEY_WRAP_RE    = /chimneys|wallsandchimneys|walls_and_chimneys/i.freeze
        NA_CHIMNEY_RE         = /chimney|(?:^|[^a-z0-9])ch\d+(?:$|[^a-z0-9])|flue/i.freeze
        NA_CHIMNEY_EX_RE      = /(?:^|[^a-z0-9_])pots?(?:$|[^a-z0-9_])|_pots?(?:$|_)|cowl|flashing|gutter|rwp_|_rwp|downpipe/i.freeze
        NA_VELUX_RE           = /velux|rooflight|skylight|roof_window|roofwindow/i.freeze
        NA_VELUX_EX_RE        = /lantern|orangery|proposed/i.freeze
        NA_RWP_WRAP_RE        = /downpipes|rainwater_?pipes/i.freeze
        NA_RWP_RE             = /(?:^|[^a-z0-9])rwp(?:$|[^a-z0-9])|rwp_|_rwp|valley_?downpipe|down_?pipe|rainwater_?pipe|rain_?pipe|drain_?pipe/i.freeze
        NA_RWP_EX_RE          = /gutter|hopper_only|clip|bracket/i.freeze
        NA_PLINTH_RE          = /plinth|dwarf_wall|dwarfwall|base_wall|brick_base|orangery.*brick|orangery.*wall|orangery.*plinth/i.freeze
        NA_PLINTH_EX_RE       = /(?:^|[^a-z0-9])rwp(?:$|[^a-z0-9])|rwp_|_rwp|downpipe|rainwater|window|door|glaz|cornice|fascia|roof|lantern|column|pilaster|entablature/i.freeze
        NA_ROOF_RE            = /roof|verge|barge|tile|slate|eave/i.freeze
        NA_ROOF_EX_RE         = /chimney|lantern|velux|rooflight|skylight|flat_roof|orangery|proposed|parapet|dormer|fascia|gutter|soffit|dentil|rwp_|_rwp/i.freeze

        NA_LANTERN_ROOF_RE    = /lantern.*roof|roof.*lantern|orangery.*roof|sub__orangery__roof/i.freeze
        NA_LANTERN_ROOF_EX_RE = /gutter|rwp_|_rwp|downpipe|finial|cresting|linework|pattern|tile|slate|flat_?roof/i.freeze
        NA_KERB_RE            = /kerb|curb|upstand|head_?beam|ring_?beam|wall_?plate|cornice|parapet|plinth|orangery.*wall|orangery.*brick/i.freeze
        NA_KERB_EX_RE         = /gutter|rwp_|_rwp|downpipe|lantern.*roof|roof.*lantern|orangery.*roof|window|door|glaz/i.freeze
        NA_FACE_PATTERN_RE    = /na\s+face\s+pattern|facepattern__|hanging.*tile|gable.*tile/i.freeze
        NA_L40_BORDER_MAT_RE  = /MTE103__LineColour__DarkGrey__L40|DarkGrey__L40|__L40(?:\b|#|\z)/i.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | whitecard_detail_audit
# -----------------------------------------------------------------------------

        def self.Na__Handlers__WhitecardAudit__Audit(params, ctx)
            model = ctx[:model]
            checks = Na__Params.Na__Params__Array(params, 'checks', NA_ALL_CHECKS, min_items: 1, max_items: 10)
            checks.each do |c|
                unless NA_ALL_CHECKS.include?(c.to_s)
                    raise Na__McpError.new('invalid_params', "Unknown whitecard check '#{c}'.",
                                           "Allowed checks: #{NA_ALL_CHECKS.join(', ')}.")
                end
            end
            checks = checks.map(&:to_s).uniq

            include_hidden            = Na__Params.Na__Params__Boolean(params, 'include_hidden', false)
            max_depth                 = Na__Params.Na__Params__Integer(params, 'max_depth', 16, min: 0, max: 32)
            verge_margin_mm           = Na__Params.Na__Params__Number(params, 'verge_margin_mm', 150.0, min: 20.0, max: 600.0)
            min_interior_mm           = Na__Params.Na__Params__Number(params, 'min_interior_mm', 80.0, min: 10.0, max: 400.0)
            max_velux_mm              = Na__Params.Na__Params__Number(params, 'max_velux_protrusion_mm', 12.0, min: 1.0, max: 200.0)
            min_elbow_mm              = Na__Params.Na__Params__Number(params, 'min_elbow_offset_mm', 20.0, min: 5.0, max: 200.0)
            max_eaves_mm              = Na__Params.Na__Params__Number(params, 'max_eaves_thickness_mm', 125.0, min: 30.0, max: 400.0)
            min_lantern_overhang_mm   = Na__Params.Na__Params__Number(params, 'min_lantern_overhang_mm', 20.0, min: 5.0, max: 300.0)
            min_lantern_plate_mm      = Na__Params.Na__Params__Number(params, 'min_lantern_eaves_plate_mm', 20.0, min: 5.0, max: 150.0)
            min_rwp_sharp_turn_deg    = Na__Params.Na__Params__Number(params, 'min_rwp_sharp_turn_deg', 22.0, min: 10.0, max: 80.0)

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
                rwp_meshes: [],
                plinth_faces: [],
                roof_sloped_edges: [],
                roof_eaves_faces: [],
                roof_all_points: [],
                lantern_roofs: [],
                kerb_boxes: [],
                face_patterns: [],
                checks: checks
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

            # 5. lantern_eaves_plate (1.0.56)
            if checks.include?('lantern_eaves_plate') && !bucket[:lantern_roofs].empty?
                bucket[:lantern_roofs].each do |lr|
                    hit = self.Na__Handlers__WhitecardAudit__CheckLanternEavesPlate(
                        lr[:faces], bucket[:kerb_boxes],
                        min_overhang_mm: min_lantern_overhang_mm,
                        min_plate_height_mm: min_lantern_plate_mm
                    )
                    next unless hit

                    findings << {
                        'check'       => 'lantern_eaves_plate',
                        'severity'    => 'error',
                        'entity_id'   => lr[:id],
                        'name'        => lr[:name],
                        'path'        => lr[:path],
                        'centroid_mm' => na_round_pt(hit['sample_point_mm']),
                        'metrics'     => {
                            'overhanging_eaves'   => hit['overhanging_eaves'],
                            'knife_edge_eaves'    => hit['knife_edge_eaves'],
                            'max_overhang_mm'     => hit['max_overhang_mm'].round(1),
                            'min_plate_height_mm' => hit['min_plate_height_mm'].round(1),
                            'required_plate_mm'   => min_lantern_plate_mm.round(1)
                        },
                        'message'     => "Lantern/orangery roof '#{lr[:name]}' overhangs by up to #{hit['max_overhang_mm'].round(1)} mm with #{hit['knife_edge_eaves']} of #{hit['overhanging_eaves']} eaves edge(s) lacking a vertical fascia eaves plate (min vertical nose #{hit['min_plate_height_mm'].round(1)} mm < #{min_lantern_plate_mm.round(1)} mm).",
                        'fix'         => 'Terminate overhanging lantern/orangery roof eaves with a vertical fascia eaves plate face (>= 20 mm tall, Vale standard 30 mm) instead of a razor-thin knife-edge tail.'
                    }
                end
            end

            # 6. round_rwp_sharp_elbows (1.0.56)
            if checks.include?('round_rwp_sharp_elbows') && !bucket[:rwp_meshes].empty?
                bucket[:rwp_meshes].each do |rwp|
                    hit = self.Na__Handlers__WhitecardAudit__CheckRoundRwpSharpElbows(
                        rwp[:faces],
                        min_sharp_turn_deg: min_rwp_sharp_turn_deg
                    )
                    next unless hit

                    findings << {
                        'check'       => 'round_rwp_sharp_elbows',
                        'severity'    => 'error',
                        'entity_id'   => rwp[:id],
                        'name'        => rwp[:name],
                        'path'        => rwp[:path],
                        'centroid_mm' => na_round_pt(hit['sample_point_mm']),
                        'metrics'     => {
                            'bands_detected'  => hit['bands_detected'],
                            'sharp_bends'     => hit['sharp_bends'],
                            'max_turn_deg'    => hit['max_turn_deg'].round(1),
                            'hard_ring_edges' => hit['hard_ring_edges'],
                            'limit_deg'       => min_rwp_sharp_turn_deg.round(1)
                        },
                        'message'     => "Round rainwater pipe '#{rwp[:name]}' has #{hit['sharp_bends']} sharp unradiused bend(s) (max axial turn #{hit['max_turn_deg'].round(1)} deg across hard mitre ring with no intermediate elbow arc segments).",
                        'fix'         => 'Replace sharp mitred RWP bends with smooth multi-segment curved elbow arcs (UK round rainwater pipe standard, e.g. 6-8 arc segments per bend) so consecutive pipe turns stay under 15 deg.'
                    }
                end
            end

            # 7. hanging_tile_border_l40 (1.0.56)
            if checks.include?('hanging_tile_border_l40') && !bucket[:face_patterns].empty?
                bucket[:face_patterns].each do |fp|
                    hit = self.Na__Handlers__WhitecardAudit__CheckHangingTileBorderL40(fp[:edges])
                    next unless hit

                    findings << {
                        'check'       => 'hanging_tile_border_l40',
                        'severity'    => 'error',
                        'entity_id'   => fp[:id],
                        'name'        => fp[:name],
                        'path'        => fp[:path],
                        'centroid_mm' => na_round_pt(hit['sample_point_mm']),
                        'metrics'     => {
                            'bottom_span_mm'   => hit['bottom_span_mm'].round(1),
                            'l40_length_mm'    => hit['l40_length_mm'].round(1),
                            'l40_coverage_pct' => hit['l40_coverage_pct'],
                            'bottom_materials' => hit['bottom_materials']
                        },
                        'message'     => "Vertical hanging-tile pattern '#{fp[:name]}' has only #{hit['l40_coverage_pct']}% Dark Grey (L40) coverage along its #{hit['bottom_span_mm'].round(0)} mm bottom horizontal transition edge (found #{hit['bottom_materials'].keys.first(3).join(', ')}).",
                        'fix'         => 'Paint or draw a crisp MTE103__LineColour__DarkGrey__L40 defining border line along the free bottom horizontal edge of vertical hanging tiles (or apply with face_pattern_apply defining_border: "bottom").'
                    }
                end
            end

            counts = {
                'chimneys_checked'              => bucket[:chimneys].length,
                'veluxes_checked'               => bucket[:veluxes].length,
                'downpipes_checked'             => bucket[:rwp_points].length,
                'plinth_faces_indexed'          => bucket[:plinth_faces].length,
                'roof_eaves_checked'            => bucket[:roof_eaves_faces].length,
                'lantern_roofs_checked'         => bucket[:lantern_roofs].length,
                'round_rwps_checked'            => bucket[:rwp_meshes].length,
                'hanging_tile_patterns_checked' => bucket[:face_patterns].length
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
                # Positive signed_behind means plinth face is FURTHER OUT along its outward normal than lower_xy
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

        # 5. lantern_eaves_plate (1.0.56): verify overhanging lantern/orangery roofs
        # terminate with a vertical fascia eaves plate (>= min_plate_height_mm, Vale 30 mm)
        # instead of razor-thin knife-edge overhanging tails.
        # faces: array of { pts: [[x,y,z], ...], normal: [nx,ny,nz], box: [xmin..zmax] } (mm)
        # kerb_boxes: array of [xmin, ymin, zmin, xmax, ymax, zmax] (mm)
        def self.Na__Handlers__WhitecardAudit__CheckLanternEavesPlate(faces, kerb_boxes = [],
                                                                      min_overhang_mm: 20.0,
                                                                      min_plate_height_mm: 20.0)
            return nil if faces.nil? || faces.empty?

            sloped_faces = faces.select { |f| f[:normal] && f[:normal][2] > 0.12 && f[:normal][2] < 0.97 }
            return nil if sloped_faces.empty?

            all_pts = faces.flat_map { |f| f[:pts] || [] }
            roof_box = na_points_box(all_pts)
            return nil unless roof_box

            nearby_kerbs = (kerb_boxes || []).select do |kb|
                kb && kb.length == 6 &&
                    na_boxes_near_xy?(roof_box, kb, 100.0) &&
                    kb[2] <= roof_box[5] + 50.0 &&
                    kb[5] >= roof_box[2] - 400.0
            end

            vertical_faces = faces.select { |f| f[:normal] && f[:normal][2].abs < 0.25 }
            soffit_faces   = faces.select { |f| f[:normal] && f[:normal][2] < -0.65 }

            overhanging_eaves = 0
            knife_edge_eaves  = 0
            max_overhang      = 0.0
            min_plate_h       = Float::INFINITY
            sample_pt         = nil

            sloped_faces.each do |sf|
                pts = sf[:pts]
                next if pts.nil? || pts.length < 3

                nx = sf[:normal][0].to_f
                ny = sf[:normal][1].to_f
                n_xy = Math.hypot(nx, ny)
                next if n_xy < 0.1

                ox = nx / n_xy
                oy = ny / n_xy
                tx = -oy
                ty = ox

                out_vals = pts.map { |p| (p[0] * ox) + (p[1] * oy) }
                max_out = out_vals.max

                count = pts.length
                count.times do |idx|
                    p1 = pts[idx]
                    p2 = pts[(idx + 1) % count]
                    o1 = out_vals[idx]
                    o2 = out_vals[(idx + 1) % count]
                    next unless (max_out - o1).abs <= 8.0 && (max_out - o2).abs <= 8.0
                    next unless (p2[2] - p1[2]).abs <= 15.0

                    elen = Math.hypot(p2[0] - p1[0], p2[1] - p1[1])
                    next if elen < 120.0

                    eaves_out = 0.5 * (o1 + o2)
                    eaves_z   = 0.5 * (p1[2] + p2[2])
                    u0, u1 = [(p1[0] * tx) + (p1[1] * ty), (p2[0] * tx) + (p2[1] * ty)].minmax

                    # Measure outward overhang past any nearby kerb/upstand OR self-contained soffit step.
                    overhang = 0.0
                    nearby_kerbs.each do |kb|
                        corners = [[kb[0], kb[1]], [kb[3], kb[1]], [kb[3], kb[4]], [kb[0], kb[4]]]
                        kb_u0, kb_u1 = corners.map { |cx, cy| (cx * tx) + (cy * ty) }.minmax
                        t_ov = [u1, kb_u1].min - [u0, kb_u0].max
                        next if t_ov < 80.0

                        kb_max_out = corners.map { |cx, cy| (cx * ox) + (cy * oy) }.max
                        diff = eaves_out - kb_max_out
                        overhang = diff if diff > overhang && diff <= 600.0
                    end

                    soffit_faces.each do |sof|
                        spts = sof[:pts]
                        next if spts.nil? || spts.length < 3

                        s_outs = spts.map { |p| (p[0] * ox) + (p[1] * oy) }
                        s_max_out = s_outs.max
                        s_min_out = s_outs.min
                        next if (eaves_out - s_max_out).abs > 15.0

                        s_z = sof[:box][5]
                        next if (eaves_z - s_z) < -15.0 || (eaves_z - sof[:box][2]) > 80.0

                        su0, su1 = spts.map { |p| (p[0] * tx) + (p[1] * ty) }.minmax
                        next if ([u1, su1].min - [u0, su0].max) < 80.0

                        depth = s_max_out - s_min_out
                        overhang = depth if depth > overhang && depth <= 600.0
                    end

                    next if overhang < min_overhang_mm

                    overhanging_eaves += 1
                    max_overhang = overhang if overhang > max_overhang

                    # Check for a vertical fascia eaves plate face at this eaves nose.
                    best_plate = 0.0
                    min_t_req = [100.0, (u1 - u0) * 0.4].min
                    vertical_faces.each do |vf|
                        vnx = vf[:normal][0].to_f
                        vny = vf[:normal][1].to_f
                        vn_len = Math.hypot(vnx, vny)
                        next if vn_len < 0.5
                        next if ((vnx * ox) + (vny * oy)) / vn_len < 0.85

                        vpts = vf[:pts]
                        next if vpts.nil? || vpts.length < 3

                        v_out = vpts.map { |p| (p[0] * ox) + (p[1] * oy) }.max
                        next if (v_out - eaves_out).abs > 15.0

                        vu0, vu1 = vpts.map { |p| (p[0] * tx) + (p[1] * ty) }.minmax
                        next if ([u1, vu1].min - [u0, vu0].max) < min_t_req

                        vbox = vf[:box]
                        next if vbox[5] < eaves_z - 15.0 || vbox[2] > eaves_z + 15.0

                        plate_h = vbox[5] - vbox[2]
                        best_plate = plate_h if plate_h > best_plate
                    end

                    min_plate_h = best_plate if best_plate < min_plate_h
                    if best_plate < min_plate_height_mm
                        knife_edge_eaves += 1
                        sample_pt ||= [0.5 * (p1[0] + p2[0]), 0.5 * (p1[1] + p2[1]), eaves_z]
                    end
                end
            end

            return nil if overhanging_eaves.zero? || knife_edge_eaves.zero?

            {
                'overhanging_eaves'   => overhanging_eaves,
                'knife_edge_eaves'    => knife_edge_eaves,
                'max_overhang_mm'     => max_overhang,
                'min_plate_height_mm' => min_plate_h.finite? ? min_plate_h : 0.0,
                'sample_point_mm'     => sample_pt || [0.0, 0.0, 0.0]
            }
        end

        # 6. round_rwp_sharp_elbows (1.0.56): detect sharp unradiused mitre bends
        # on round rainwater pipe solids (consecutive circular tube bands whose axes
        # turn >= min_sharp_turn_deg without intermediate elbow arc segments).
        # faces: array of { pts: [[x,y,z],...], normal: [nx,ny,nz], edges: [{ key:, p1:, p2:, soft: }, ...] }
        def self.Na__Handlers__WhitecardAudit__CheckRoundRwpSharpElbows(faces,
                                                                         min_sharp_turn_deg: 22.0,
                                                                         min_circle_sides: 8)
            return nil if faces.nil? || faces.length < min_circle_sides

            edge_faces = Hash.new { |h, k| h[k] = [] }
            edge_info  = {}
            faces.each_with_index do |f, fi|
                (f[:edges] || []).each do |ed|
                    key = ed[:key]
                    edge_faces[key] << fi
                    next if edge_info.key?(key)

                    p1 = ed[:p1]
                    p2 = ed[:p2]
                    dv = [p2[0] - p1[0], p2[1] - p1[1], p2[2] - p1[2]]
                    len = Math.sqrt((dv[0] * dv[0]) + (dv[1] * dv[1]) + (dv[2] * dv[2]))
                    next if len < 1.0e-6

                    ux = dv[0] / len; uy = dv[1] / len; uz = dv[2] / len
                    if ux < -1.0e-4 || (ux.abs <= 1.0e-4 && uy < -1.0e-4) || (ux.abs <= 1.0e-4 && uy.abs <= 1.0e-4 && uz < 0.0)
                        ux = -ux; uy = -uy; uz = -uz
                    end
                    edge_info[key] = { p1: p1, p2: p2, dir: [ux, uy, uz], len: len, soft: !!ed[:soft] }
                end
            end

            # Identify circumferential longitudinal edges shared by adjacent cylinder facets.
            long_adj = Hash.new { |h, k| h[k] = [] }
            edge_faces.each do |key, flist|
                next unless flist.length == 2

                ei = edge_info[key]
                next unless ei && ei[:len] >= 2.0

                fi, fj = flist[0], flist[1]
                ni = faces[fi][:normal]
                nj = faces[fj][:normal]
                next unless ni && nj

                axis = ei[:dir]
                next if Na__LinearMath.Na__LinearMath__Dot(ni, axis).abs > 0.14
                next if Na__LinearMath.Na__LinearMath__Dot(nj, axis).abs > 0.14

                cos_d = Na__LinearMath.Na__LinearMath__Dot(ni, nj)
                # Dihedral angle between 3 deg (120-gon) and 50 deg (7.2-gon); excludes 0 deg coplanar & 90 deg square.
                next if cos_d > 0.9986 || cos_d < 0.642

                cr = Na__LinearMath.Na__LinearMath__Cross(ni, nj)
                cr_u = Na__LinearMath.Na__LinearMath__Normalize(cr)
                next if Na__LinearMath.Na__LinearMath__Dot(cr_u, axis).abs < 0.90

                long_adj[fi] << [fj, axis]
                long_adj[fj] << [fi, axis]
            end

            # Flood-fill circular tube bands sharing a common parallel longitudinal axis.
            visited = {}
            bands = []
            faces.each_index do |seed|
                next if visited[seed] || long_adj[seed].empty?

                # Pick dominant axis among seed's longitudinal edges.
                best_comp = nil
                best_axis = nil
                long_adj[seed].map { |pair| pair[1] }.uniq.each do |cand_axis|
                    comp = [seed]
                    seen_local = { seed => true }
                    queue = [seed]
                    while (cur = queue.shift)
                        long_adj[cur].each do |nbr, e_axis|
                            next if seen_local[nbr]
                            next if Na__LinearMath.Na__LinearMath__Dot(e_axis, cand_axis).abs < 0.992

                            seen_local[nbr] = true
                            comp << nbr
                            queue << nbr
                        end
                    end
                    if best_comp.nil? || comp.length > best_comp.length
                        best_comp = comp
                        best_axis = cand_axis
                    end
                end

                next unless best_comp && best_comp.length >= min_circle_sides

                best_comp.each { |fi| visited[fi] = true }
                band = na_validate_circular_band(faces, best_comp, best_axis, bands.length)
                bands << band if band
            end

            return nil if bands.length < 2

            # Map each face index -> band index for fast cross-band ring edge detection.
            face_to_band = {}
            bands.each { |b| b[:face_indices].each { |fi| face_to_band[fi] = b[:idx] } }

            pair_edges = Hash.new { |h, k| h[k] = [] }
            edge_faces.each do |key, flist|
                next unless flist.length == 2

                bi = face_to_band[flist[0]]
                bj = face_to_band[flist[1]]
                next unless bi && bj && bi != bj

                pair_key = bi < bj ? [bi, bj] : [bj, bi]
                pair_edges[pair_key] << edge_info[key]
            end

            connected_ends = Hash.new { |h, k| h[k] = { start: false, end: false } }
            sharp_bends = []

            # Path A: Topologically connected bands sharing a cross-section ring.
            pair_edges.each do |(bi, bj), shared|
                next if shared.length < 4

                ba = bands[bi]
                bb = bands[bj]
                r_min, r_max = [ba[:radius_mm], bb[:radius_mm]].minmax
                next if r_max <= 0.0 || (r_min / r_max) < 0.65

                ring_pts = shared.flat_map { |ei| [ei[:p1], ei[:p2]] }
                ring_ctr = na_centroid_3d(ring_pts)
                na_mark_closest_end!(connected_ends[bi], ba, ring_ctr)
                na_mark_closest_end!(connected_ends[bj], bb, ring_ctr)

                cos_t = [Na__LinearMath.Na__LinearMath__Dot(ba[:axis], bb[:axis]).abs, 1.0].min
                turn_deg = Math.acos(cos_t) * 180.0 / Math::PI
                next if turn_deg < min_sharp_turn_deg

                hard_cnt = shared.count { |ei| !ei[:soft] }
                sharp_bends << {
                    'turn_deg'          => turn_deg.round(1),
                    'shared_ring_edges' => shared.length,
                    'hard_ring_edges'   => hard_cnt,
                    'mode'              => 'mitre_ring',
                    'point_mm'          => ring_ctr
                }
            end

            # Path B: Unconnected open ends abutting inside the same RWP container (e.g. separate cylinder sub-groups).
            (0...bands.length).each do |i|
                ((i + 1)...bands.length).each do |j|
                    next if pair_edges.key?([i, j])

                    ba = bands[i]
                    bb = bands[j]
                    r_min, r_max = [ba[:radius_mm], bb[:radius_mm]].minmax
                    next if r_max <= 0.0 || (r_min / r_max) < 0.65

                    cos_t = [Na__LinearMath.Na__LinearMath__Dot(ba[:axis], bb[:axis]).abs, 1.0].min
                    turn_deg = Math.acos(cos_t) * 180.0 / Math::PI
                    next if turn_deg < min_sharp_turn_deg

                    ends_a = []
                    ends_a << ba[:start_pt] unless connected_ends[i][:start]
                    ends_a << ba[:end_pt]   unless connected_ends[i][:end]
                    ends_b = []
                    ends_b << bb[:start_pt] unless connected_ends[j][:start]
                    ends_b << bb[:end_pt]   unless connected_ends[j][:end]
                    next if ends_a.empty? || ends_b.empty?

                    best_d = Float::INFINITY
                    best_pt = nil
                    ends_a.each do |pa|
                        ends_b.each do |pb|
                            d = Math.sqrt(((pa[0] - pb[0])**2) + ((pa[1] - pb[1])**2) + ((pa[2] - pb[2])**2))
                            if d < best_d
                                best_d = d
                                best_pt = [0.5 * (pa[0] + pb[0]), 0.5 * (pa[1] + pb[1]), 0.5 * (pa[2] + pb[2])]
                            end
                        end
                    end
                    next if best_d > (r_max * 1.4)

                    sharp_bends << {
                        'turn_deg'          => turn_deg.round(1),
                        'shared_ring_edges' => 0,
                        'hard_ring_edges'   => 0,
                        'mode'              => 'abutting_open_ends',
                        'point_mm'          => best_pt
                    }
                end
            end

            return nil if sharp_bends.empty?

            worst = sharp_bends.max_by { |b| b['turn_deg'] }
            {
                'bands_detected'  => bands.length,
                'sharp_bends'     => sharp_bends.length,
                'max_turn_deg'    => worst['turn_deg'],
                'hard_ring_edges' => sharp_bends.sum { |b| b['hard_ring_edges'] },
                'sample_point_mm' => worst['point_mm'],
                'bends'           => sharp_bends
            }
        end

        # 7. hanging_tile_border_l40 (1.0.56): verify vertical wall-applied Na Face Pattern
        # groups carry a Dark Grey (L40) defining border line along their bottom free
        # horizontal transition edge rather than bare Light Grey (L85).
        # edges: array of { p1: [x,y,z], p2: [x,y,z], material: String_or_nil } in world mm
        def self.Na__Handlers__WhitecardAudit__CheckHangingTileBorderL40(edges,
                                                                          z_tol_mm: 12.0,
                                                                          min_l40_coverage: 0.70)
            return nil if edges.nil? || edges.length < 4

            pts = []
            edges.each { |e| pts << e[:p1] << e[:p2] }
            ctr = na_centroid_3d(pts)

            # Fit planar normal using farthest-point span (no external PCA dependency).
            p_far = pts.max_by { |p| ((p[0] - ctr[0])**2) + ((p[1] - ctr[1])**2) + ((p[2] - ctr[2])**2) }
            v1 = Na__LinearMath.Na__LinearMath__Subtract(p_far, ctr)
            return nil if Na__LinearMath.Na__LinearMath__Length(v1) < 50.0

            u1 = Na__LinearMath.Na__LinearMath__Normalize(v1)
            best_cross = [0.0, 0.0, 0.0]
            best_clen  = 0.0
            pts.each do |p|
                cr = Na__LinearMath.Na__LinearMath__Cross(u1, Na__LinearMath.Na__LinearMath__Subtract(p, ctr))
                cl = Na__LinearMath.Na__LinearMath__Length(cr)
                if cl > best_clen
                    best_clen = cl
                    best_cross = cr
                end
            end
            return nil if best_clen < 50.0

            normal = Na__LinearMath.Na__LinearMath__Scale(best_cross, 1.0 / best_clen)
            # Must be planar (<= 25 mm thickness) and vertical (wall-applied, |nz| <= 0.15).
            max_dev = pts.map { |p| Na__LinearMath.Na__LinearMath__Dot(Na__LinearMath.Na__LinearMath__Subtract(p, ctr), normal).abs }.max
            return nil if max_dev > 25.0
            return nil if normal[2].abs > 0.15

            z_min, z_max = pts.map { |p| p[2] }.minmax
            return nil if (z_max - z_min) < 200.0

            # Horizontal tangent along wall plane
            t_len = Math.hypot(normal[0], normal[1])
            return nil if t_len < 0.5

            tx = -normal[1] / t_len
            ty =  normal[0] / t_len

            u_all_min, u_all_max = pts.map { |p| (p[0] * tx) + (p[1] * ty) }.minmax
            return nil if (u_all_max - u_all_min) < 200.0

            bottom_pts = pts.select { |p| p[2] <= z_min + 20.0 }
            return nil if bottom_pts.length < 2

            u_bot_min, u_bot_max = bottom_pts.map { |p| (p[0] * tx) + (p[1] * ty) }.minmax
            bottom_span_mm = u_bot_max - u_bot_min
            return nil if bottom_span_mm < 100.0

            l40_intervals = []
            bottom_mats   = Hash.new(0)
            edges.each do |e|
                p1 = e[:p1]
                p2 = e[:p2]
                next unless (p1[2] - z_min).abs <= z_tol_mm && (p2[2] - z_min).abs <= z_tol_mm
                next unless (p2[2] - p1[2]).abs <= 5.0

                u0, u1 = [(p1[0] * tx) + (p1[1] * ty), (p2[0] * tx) + (p2[1] * ty)].minmax
                next if (u1 - u0) < 1.0

                mat_name = (e[:material].nil? || e[:material].to_s.empty?) ? 'NIL' : e[:material].to_s
                bottom_mats[mat_name] += 1
                if NA_L40_BORDER_MAT_RE.match?(mat_name)
                    l40_intervals << [u0, u1]
                end
            end

            l40_len_mm = na_merged_interval_length(l40_intervals, 2.0)
            coverage = [l40_len_mm / bottom_span_mm, 1.0].min
            return nil if coverage >= min_l40_coverage

            sample_bottom = na_centroid_3d(bottom_pts)
            sample_bottom[2] = z_min
            {
                'bottom_span_mm'   => bottom_span_mm,
                'l40_length_mm'    => l40_len_mm,
                'l40_coverage_pct' => (coverage * 100.0).round(1),
                'bottom_materials' => bottom_mats.sort_by { |k, v| [-v, k] }.to_h,
                'sample_point_mm'  => sample_bottom
            }
        end

        def self.Na__Handlers__WhitecardAudit__SummarizeFindings(findings, counts, checks)
            errors   = findings.count { |f| f['severity'] == 'error' }
            warnings = findings.count { |f| f['severity'] == 'warning' }
            clean    = errors.zero? && warnings.zero?
            summary  = if clean
                           "PASS: 0 architectural whitecard issues across #{checks.length} check(s) " \
                           "(chimneys: #{counts['chimneys_checked']}, veluxes: #{counts['veluxes_checked']}, " \
                           "downpipes: #{counts['downpipes_checked']}, roof eaves faces: #{counts['roof_eaves_checked']}, " \
                           "lantern roofs: #{counts['lantern_roofs_checked'].to_i}, round RWPs: #{counts['round_rwps_checked'].to_i}, " \
                           "hanging tile patterns: #{counts['hanging_tile_patterns_checked'].to_i})."
                       else
                           brief = findings.first(4).map { |f| "#{f['check']}(#{f['name']})" }.join(', ')
                           "FAIL: #{errors} error(s), #{warnings} warning(s) found - #{brief}."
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
            checks  = bucket[:checks] || NA_ALL_CHECKS

            return if !explicit_root && (NA_SKIP_SUBTREE_RE.match?(display) || NA_SKIP_SUBTREE_RE.match?(tag))

            tr = parent_tr * inst.transformation

            # Collect vertical wall-applied Na Face Pattern groups for hanging_tile_border_l40.
            if checks.include?('hanging_tile_border_l40') && na_is_face_pattern_container?(inst, display, defn)
                child_insts = defn.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                pattern_children = child_insts.select do |c|
                    cd = c.definition
                    cn = c.name.to_s.empty? ? (cd ? cd.name.to_s : '') : c.name.to_s
                    cd && NA_FACE_PATTERN_RE.match?(cn)
                end
                if !pattern_children.empty? && defn.entities.grep(Sketchup::Edge).empty?
                    pattern_children.each do |c|
                        na_collect(c, tr, path, depth + 1, max_depth, include_hidden, false,
                                   in_chimney, in_velux, in_rwp, in_plinth, in_roof, bucket)
                    end
                    return
                end
                pat_edges = []
                na_collect_pattern_edges_mm(inst, parent_tr, include_hidden, pat_edges)
                if pat_edges.length >= 4
                    bucket[:face_patterns] << { id: inst.persistent_id, name: display, path: path, edges: pat_edges }
                end
                return
            end

            # Collect lantern/orangery roof solids for lantern_eaves_plate.
            if checks.include?('lantern_eaves_plate') && NA_LANTERN_ROOF_RE.match?(display) && !NA_LANTERN_ROOF_EX_RE.match?(display)
                lr_faces = []
                na_collect_subtree_faces_mm(inst, parent_tr, include_hidden, lr_faces, bucket[:kerb_boxes])
                unless lr_faces.empty?
                    bucket[:lantern_roofs] << { id: inst.persistent_id, name: display, path: path, faces: lr_faces }
                end
            end

            # Index kerb/upstand/wall boxes for lantern_eaves_plate overhang detection.
            if checks.include?('lantern_eaves_plate') && NA_KERB_RE.match?(display) && !NA_KERB_EX_RE.match?(display)
                kpts = []
                defn.entities.grep(Sketchup::Edge).each do |edge|
                    next if !include_hidden && !na_entity_shown?(edge)

                    kpts << na_world_mm(edge.start.position, tr)
                    kpts << na_world_mm(edge.end.position, tr)
                end
                kbox = na_points_box(kpts)
                bucket[:kerb_boxes] << kbox if kbox
            end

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

            # Collect RWP / downpipe: cluster disconnected pipes if one container holds multiple separated downpipes.
            if is_rwp
                child_insts = defn.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                rwp_children = child_insts.select { |c| na_subtree_height_mm(c, tr, include_hidden) >= 400.0 }
                if rwp_children.length >= 2 && defn.entities.grep(Sketchup::Edge).empty? && na_children_separated_xy?(rwp_children, tr, include_hidden, 600.0)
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
                if checks.include?('round_rwp_sharp_elbows')
                    rwp_faces = []
                    na_collect_rwp_mesh_mm(inst, parent_tr, include_hidden, rwp_faces)
                    if rwp_faces.length >= 8
                        bucket[:rwp_meshes] << { id: inst.persistent_id, name: display, path: path, faces: rwp_faces }
                    end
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

        def self.na_is_face_pattern_container?(_inst, display, defn)
            return true if NA_FACE_PATTERN_RE.match?(display) || NA_FACE_PATTERN_RE.match?(defn.name.to_s)

            defn.entities.any? do |child|
                child.is_a?(Sketchup::ComponentInstance) &&
                    child.definition &&
                    child.definition.name.to_s.start_with?('Na__FacePattern__')
            end
        end
        private_class_method :na_is_face_pattern_container?

        def self.na_collect_pattern_edges_mm(inst, parent_tr, include_hidden, out_edges)
            return unless inst && inst.valid?
            return if !include_hidden && !na_entity_shown?(inst)

            defn = inst.definition
            return unless defn

            tr = parent_tr * inst.transformation
            defn.entities.grep(Sketchup::Edge).each do |edge|
                next if !include_hidden && !na_entity_shown?(edge)

                out_edges << {
                    p1: na_world_mm(edge.start.position, tr),
                    p2: na_world_mm(edge.end.position, tr),
                    material: edge.material ? edge.material.name : 'NIL'
                }
            end
            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_collect_pattern_edges_mm(child, tr, include_hidden, out_edges)
            end
        end
        private_class_method :na_collect_pattern_edges_mm

        def self.na_collect_subtree_faces_mm(inst, parent_tr, include_hidden, out_faces, kerb_boxes_out = nil)
            return unless inst && inst.valid?
            return if !include_hidden && !na_entity_shown?(inst)

            defn = inst.definition
            return unless defn

            tr = parent_tr * inst.transformation
            defn.entities.grep(Sketchup::Face).each do |face|
                next if !include_hidden && !na_entity_shown?(face)

                pts = face.outer_loop.vertices.map { |v| na_world_mm(v.position, tr) }
                next if pts.length < 3

                norm = Na__LinearMath.Na__LinearMath__PolygonNormal(pts)
                next unless norm && Na__LinearMath.Na__LinearMath__Length(norm) > 0.5

                box = na_points_box(pts)
                out_faces << { pts: pts, normal: norm, box: box }
            end
            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                cname = child.name.to_s.empty? ? child.definition.name.to_s : child.name.to_s
                if NA_KERB_RE.match?(cname) && !NA_KERB_EX_RE.match?(cname)
                    if kerb_boxes_out
                        kpts = []
                        na_collect_subtree_points(child, tr, include_hidden, kpts)
                        kbox = na_points_box(kpts)
                        kerb_boxes_out << kbox if kbox
                    end
                    next
                end

                na_collect_subtree_faces_mm(child, tr, include_hidden, out_faces, kerb_boxes_out)
            end
        end
        private_class_method :na_collect_subtree_faces_mm

        def self.na_collect_rwp_mesh_mm(inst, parent_tr, include_hidden, out_faces)
            return unless inst && inst.valid?
            return if !include_hidden && !na_entity_shown?(inst)

            defn = inst.definition
            return unless defn

            tr = parent_tr * inst.transformation
            node_id = inst.persistent_id
            defn.entities.grep(Sketchup::Face).each do |face|
                next if !include_hidden && !na_entity_shown?(face)

                pts = face.outer_loop.vertices.map { |v| na_world_mm(v.position, tr) }
                next if pts.length < 3

                norm = Na__LinearMath.Na__LinearMath__PolygonNormal(pts)
                next unless norm && Na__LinearMath.Na__LinearMath__Length(norm) > 0.5

                edges_arr = face.outer_loop.edges.map do |ed|
                    {
                        key: [node_id, ed.entityID],
                        p1: na_world_mm(ed.start.position, tr),
                        p2: na_world_mm(ed.end.position, tr),
                        soft: ed.soft? || ed.smooth?
                    }
                end
                out_faces << { pts: pts, normal: norm, edges: edges_arr }
            end
            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                cname = child.name.to_s.empty? ? child.definition.name.to_s : child.name.to_s
                next if NA_RWP_EX_RE.match?(cname)

                na_collect_rwp_mesh_mm(child, tr, include_hidden, out_faces)
            end
        end
        private_class_method :na_collect_rwp_mesh_mm

        def self.na_validate_circular_band(faces, face_indices, axis, band_idx)
            pts = face_indices.flat_map { |fi| faces[fi][:pts] || [] }
            return nil if pts.length < 8

            # Orthonormal cross-section basis (u_ax, v_ax) perpendicular to axis.
            ref = axis[2].abs < 0.9 ? [0.0, 0.0, 1.0] : [1.0, 0.0, 0.0]
            u_ax = Na__LinearMath.Na__LinearMath__Normalize(Na__LinearMath.Na__LinearMath__Cross(ref, axis))
            v_ax = Na__LinearMath.Na__LinearMath__Cross(axis, u_ax)

            us = []
            vs = []
            ts = []
            pts.each do |p|
                us << Na__LinearMath.Na__LinearMath__Dot(p, u_ax)
                vs << Na__LinearMath.Na__LinearMath__Dot(p, v_ax)
                ts << Na__LinearMath.Na__LinearMath__Dot(p, axis)
            end
            u_min, u_max = us.minmax
            v_min, v_max = vs.minmax
            t_min, t_max = ts.minmax
            cu = 0.5 * (u_min + u_max)
            cv = 0.5 * (v_min + v_max)
            length_mm = t_max - t_min
            return nil if length_mm < 2.0

            radii = us.each_with_index.map { |u, idx| Math.hypot(u - cu, vs[idx] - cv) }
            mean_r = radii.sum / radii.length.to_f
            return nil if mean_r < 12.0 || mean_r > 110.0

            max_r_dev = radii.map { |r| (r - mean_r).abs }.max
            return nil if (max_r_dev / mean_r) > 0.22

            # Require full circular closure around axis (excludes half-round gutters / curved plates).
            return nil if (u_max - u_min) < (1.6 * mean_r) || (v_max - v_min) < (1.6 * mean_r)

            pt_at = lambda do |t|
                [
                    (cu * u_ax[0]) + (cv * v_ax[0]) + (t * axis[0]),
                    (cu * u_ax[1]) + (cv * v_ax[1]) + (t * axis[1]),
                    (cu * u_ax[2]) + (cv * v_ax[2]) + (t * axis[2])
                ]
            end

            {
                idx: band_idx,
                face_indices: face_indices,
                axis: axis,
                radius_mm: mean_r,
                length_mm: length_mm,
                start_pt: pt_at.call(t_min),
                end_pt: pt_at.call(t_max),
                center_pt: pt_at.call(0.5 * (t_min + t_max))
            }
        end
        private_class_method :na_validate_circular_band

        def self.na_mark_closest_end!(end_flags, band, pt)
            d_start = Math.sqrt(((band[:start_pt][0] - pt[0])**2) + ((band[:start_pt][1] - pt[1])**2) + ((band[:start_pt][2] - pt[2])**2))
            d_end   = Math.sqrt(((band[:end_pt][0] - pt[0])**2) + ((band[:end_pt][1] - pt[1])**2) + ((band[:end_pt][2] - pt[2])**2))
            if d_start <= d_end
                end_flags[:start] = true
            else
                end_flags[:end] = true
            end
        end
        private_class_method :na_mark_closest_end!

        def self.na_merged_interval_length(intervals, gap_tol = 2.0)
            return 0.0 if intervals.nil? || intervals.empty?

            sorted = intervals.sort_by { |iv| iv[0] }
            cur_s, cur_e = sorted.first
            total = 0.0
            sorted[1..-1].each do |s, e|
                if s <= cur_e + gap_tol
                    cur_e = e if e > cur_e
                else
                    total += (cur_e - cur_s)
                    cur_s = s
                    cur_e = e
                end
            end
            total + (cur_e - cur_s)
        end
        private_class_method :na_merged_interval_length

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

        # True when at least two child subtrees sit >= min_gap_mm apart in XY (distinct downpipes, not upper/lower halves of one pipe).
        def self.na_children_separated_xy?(children, parent_tr, include_hidden, min_gap_mm)
            boxes = children.map do |child|
                pts = []
                na_collect_subtree_points(child, parent_tr, include_hidden, pts)
                na_points_box(pts)
            end.compact
            return false if boxes.length < 2

            boxes.each_with_index do |ba, i|
                ((i + 1)...boxes.length).each do |j|
                    bb = boxes[j]
                    return true unless na_boxes_near_xy?(ba, bb, min_gap_mm)
                end
            end
            false
        end
        private_class_method :na_children_separated_xy?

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
