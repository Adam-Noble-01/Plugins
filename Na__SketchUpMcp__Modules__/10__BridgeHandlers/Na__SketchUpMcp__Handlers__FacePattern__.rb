# =============================================================================
# NA SKETCHUP MCP - HANDLERS - FACE PATTERN APPLY (face_pattern_apply)
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__FacePattern__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__FacePattern
# PURPOSE    : face_pattern_apply (1.0.56) - wraps Adam's Face Pattern
#              Generator RosemaryBuilder and SlateBuilder cleanly in ONE
#              SketchUp undo step ("MCP: Apply Face Pattern"), supporting
#              either an existing planar face_id OR a world-mm polygon (using
#              a temporary face erased before return so host wall/roof solids
#              are never split or mutated), with SSOT edge colouring, optional
#              boundary-segment stripping, optional L40 defining bottom border,
#              and canonical Tile__001..NNN instance naming.
# CREATED    : 10-Dec-2026 (1.0.56)
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__FacePattern

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_MM_PER_INCH               = 25.4
        NA_INCHES_PER_MM             = 1.0 / 25.4
        NA_PATTERNS                  = %w[rosemary slate].freeze
        NA_DEFAULT_EDGE_MATERIAL     = 'MTE107__LineColour__LightGrey__L85'.freeze
        NA_DEFAULT_BORDER_MATERIAL   = 'MTE103__LineColour__DarkGrey__L40'.freeze
        NA_UNDO_TITLE                = 'MCP: Apply Face Pattern'.freeze

        NA_ROSEMARY_PRESETS = {
            'rosemary_265x165_65' => [265.0, 165.0, 65.0],
            'rosemary_265x165_75' => [265.0, 165.0, 75.0],
            'rosemary_265x165_85' => [265.0, 165.0, 85.0]
        }.freeze

        NA_SLATE_PRESETS = {
            'slate_600x300_100' => [600.0, 300.0, 100.0],
            'slate_500x300_100' => [500.0, 300.0, 100.0],
            'slate_500x250_100' => [500.0, 250.0, 100.0],
            'slate_460x220_80'  => [460.0, 220.0, 80.0],
            'slate_400x250_75'  => [400.0, 250.0, 75.0]
        }.freeze

        # Embedded fallback RGBs verbatim from Na__DataLib__CoreIndex__EdgeMaterials__.json
        # used only if the local DataLib JSON is absent on disk.
        NA_SSOT_FALLBACK_RGB = {
            'MTE101__LineColour__AbsoluteBlack'       => [0, 0, 0],
            'MTE102__LineColour__SoftBlack__L20'      => [51, 51, 51],
            'MTE103__LineColour__DarkGrey__L40'       => [102, 102, 102],
            'MTE103__LineColour__MediumDarkGrey__L50' => [115, 115, 115],
            'MTE103__LineColour__MediumDarkGrey__L45' => [115, 115, 115],
            'MTE104__LineColour__MidGrey__L60'        => [153, 153, 153],
            'MTE105__LineColour__LightMidGrey__L70'   => [180, 180, 180],
            'MTE106__LineColour__NearWhiteGrey__L80'  => [204, 204, 204],
            'MTE107__LineColour__LightGrey__L85'      => [217, 217, 217],
            'MTE108__LineColour__VeryLightGrey__L95'  => [242, 242, 242],
            'MTE109__LineColour__White'               => [255, 255, 255]
        }.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Handler (face_pattern_apply)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__FacePattern__Apply(params, ctx)
            model = ctx[:model]
            unit  = ctx[:unit]

            pattern = Na__Params.Na__Params__Enum(params, 'pattern', NA_PATTERNS, 'rosemary')
            has_face = Na__Params.Na__Params__Has(params, 'face_id')
            has_poly = Na__Params.Na__Params__Has(params, 'polygon')

            if has_face && has_poly
                raise Na__McpError.new(
                    'invalid_params',
                    "Pass either 'face_id' or 'polygon', not both.",
                    'Use face_id to tile an existing planar face, or polygon for a standalone world-space outline.'
                )
            end
            unless has_face || has_poly
                raise Na__McpError.new(
                    'invalid_params',
                    "Missing target: pass either 'face_id' or 'polygon'.",
                    'Pass face_id (planar face persistent ID) or polygon (array of >= 3 coplanar world points).'
                )
            end

            payload = self.Na__Handlers__FacePattern__BuildBuilderPayload(params, pattern)
            edge_mat_name   = Na__Params.Na__Params__String(params, 'edge_material', NA_DEFAULT_EDGE_MATERIAL)
            border_mat_name = Na__Params.Na__Params__String(params, 'defining_border_material', NA_DEFAULT_BORDER_MATERIAL)
            name_instances  = Na__Params.Na__Params__Boolean(params, 'name_instances', true)
            group_name_arg  = Na__Params.Na__Params__String(params, 'group_name', nil)
            border_spec     = self.Na__Handlers__FacePattern__ParseDefiningBorder(params, unit)
            strip_segs_mm   = na_parse_segments_mm(params, 'strip_boundary_segments', unit)

            if Na__EntityResolver.Na__EntityResolver__IsNoMaterial(edge_mat_name)
                raise Na__McpError.new(
                    'invalid_params',
                    "edge_material cannot be '#{edge_mat_name}'; face pattern edges must carry an SSOT colour material.",
                    "Use the default '#{NA_DEFAULT_EDGE_MATERIAL}' or another MTE edge material."
                )
            end

            builder = na_pattern_builder(pattern)

            # Resolve target geometry in world coordinates (host solid is never mutated).
            outer_pts_in, hole_loops_in, expected_normal, default_parent_id = if has_face
                                                                                  na_extract_face_world_loops(model, params, ctx)
                                                                              else
                                                                                  na_extract_polygon_world_loop(params, unit)
                                                                              end

            outer_pts_mm = outer_pts_in.map { |pt| na_pt_to_mm(pt) }
            resolved_parent_id = if Na__Params.Na__Params__Has(params, 'parent_id')
                                     Na__Params.Na__Params__Integer(params, 'parent_id', nil, required: true, min: 0)
                                 else
                                     default_parent_id
                                 end
            path_ids = Na__Params.Na__Params__IdArray(params, 'path', required: false)
            parent = Na__Coordinates.Na__Coordinates__ResolveContainer(model, resolved_parent_id, path_ids, ctx[:warnings])

            edge_mat = na_resolve_ssot_edge_material(model, edge_mat_name, ctx[:warnings])
            border_mat = border_spec[:mode] == :none ? nil : na_resolve_ssot_edge_material(model, border_mat_name, ctx[:warnings])
            untagged = model.layers[0]

            # Build tile options and shared tile component definition via Adam's builder.
            builder_opts = builder.send(:na_read_options, payload)
            visible_gauge_mm = if pattern == 'slate'
                                   (builder_opts[:slate_length_mm] - builder_opts[:headlap_mm]) / 2.0
                               else
                                   (builder_opts[:tile_length_mm] - builder_opts[:headlap_mm]) / 2.0
                               end
            if visible_gauge_mm <= 0.0
                raise Na__McpError.new('invalid_params', 'headlap_mm must be smaller than tile_length_mm.', nil)
            end

            tile_defn = na_obtain_painted_tile_definition(model, builder, pattern, builder_opts, visible_gauge_mm, edge_mat, untagged)

            # Outer wrapper group pinned to world space inside parent (Coordinate Rule).
            wrapper_name = (group_name_arg && !group_name_arg.strip.empty?) ?
                               group_name_arg.strip :
                               (pattern == 'slate' ? 'FacePattern__Slate' : 'FacePattern__Rosemary')
            wrapper_group = parent[:entities].add_group
            wrapper_group.transformation = parent[:to_world].inverse
            wrapper_group.name  = wrapper_name
            wrapper_group.layer = untagged

            pattern_group = wrapper_group.entities.add_group
            pattern_group.transformation = Geom::Transformation.new
            pattern_group.name  = (pattern == 'slate' ? 'Na Face Pattern - Slate' : 'Na Face Pattern - Rosemary')
            pattern_group.layer = untagged

            temp_group = nil
            tally = nil
            basis_z = nil
            base_origin_mm = outer_pts_mm.first

            begin
                temp_group = wrapper_group.entities.add_group
                temp_group.transformation = Geom::Transformation.new
                temp_group.name = '__NA_TEMP__FacePatternHost__'
                temp_face = na_build_temp_face(temp_group.entities, outer_pts_in, hole_loops_in, expected_normal)

                # Mirror RosemaryBuilder/SlateBuilder outward basis Z for lift_mm border placement.
                z_vec = temp_face.normal.clone
                z_vec.normalize!
                z_vec.reverse! if z_vec.z < 0.0
                basis_z = [z_vec.x.to_f, z_vec.y.to_f, z_vec.z.to_f]

                tally = builder.send(
                    :na_populate_face,
                    pattern_group.entities,
                    tile_defn,
                    temp_face,
                    builder_opts.merge(visible_gauge_mm: visible_gauge_mm)
                )
            ensure
                temp_group.erase! if temp_group && temp_group.valid?
            end

            if tally.nil? || tally[:total].to_i.zero?
                raise Na__McpError.new(
                    'operation_failed',
                    "No #{pattern} tiles fit inside the target face.",
                    'Check tile dimensions, polygon size, or enable trim_to_face: true.'
                )
            end

            # Name and untag placed whole-tile component instances (Tile__001..NNN).
            tile_idx = 0
            pattern_group.entities.grep(Sketchup::ComponentInstance).each do |ci|
                tile_idx += 1
                ci.name  = format('Tile__%03d', tile_idx) if name_instances
                ci.layer = untagged
            end

            # Paint every loose trimmed edge in pattern_group so 0 unpainted edges ever exist.
            pattern_group.entities.grep(Sketchup::Edge).each do |edge|
                edge.material = edge_mat
                edge.layer    = untagged
            end

            lift_mm = builder_opts[:lift_mm].to_f

            # Optional boundary segment stripping (e.g. sloped gable verges against L20 mass).
            stripped_count = 0
            unless strip_segs_mm.empty?
                strip_tol = [2.5, lift_mm.abs + 1.5].max
                to_strip = pattern_group.entities.grep(Sketchup::Edge).select do |edge|
                    e1 = na_pt_to_mm(edge.start.position)
                    e2 = na_pt_to_mm(edge.end.position)
                    strip_segs_mm.any? do |seg|
                        self.Na__Handlers__FacePattern__EdgeOnSegment?(e1, e2, seg[0], seg[1], strip_tol)
                    end
                end
                unless to_strip.empty?
                    stripped_count = to_strip.length
                    pattern_group.entities.erase_entities(to_strip)
                end
            end

            # Optional L40 defining border along free bottom horizontal transition edge.
            defining_border_edges = 0
            border_segs_mm = if border_spec[:mode] == :bottom
                                 segs = self.Na__Handlers__FacePattern__FindBottomHorizontalSegments(outer_pts_mm)
                                 if segs.empty?
                                     ctx[:warnings] << 'defining_border="bottom" found no horizontal bottom edge on the target face; 0 border edges drawn.'
                                 end
                                 segs
                             elsif border_spec[:mode] == :segments
                                 border_spec[:segments_mm]
                             else
                                 []
                             end

            unless border_segs_mm.empty?
                lifted_border_segs = border_segs_mm.map do |seg|
                    na_lift_segment_to_tile_plane(seg[0], seg[1], base_origin_mm, basis_z, lift_mm)
                end

                # Remove any overlapping light-grey loose edges strictly along the defining border first.
                existing_on_border = pattern_group.entities.grep(Sketchup::Edge).select do |edge|
                    e1 = na_pt_to_mm(edge.start.position)
                    e2 = na_pt_to_mm(edge.end.position)
                    lifted_border_segs.any? do |seg|
                        self.Na__Handlers__FacePattern__EdgeOnSegment?(e1, e2, seg[0], seg[1], 1.5)
                    end
                end
                pattern_group.entities.erase_entities(existing_on_border) unless existing_on_border.empty?

                # Draw crisp continuous border lines (may split at touching vertical tile joints).
                lifted_border_segs.each do |seg|
                    pa = na_mm_to_pt(seg[0])
                    pb = na_mm_to_pt(seg[1])
                    next if pa.distance(pb).to_f < 1.0e-5

                    pattern_group.entities.add_line(pa, pb)
                end

                # Paint every loose edge along the border with defining_border_material (handles splits).
                pattern_group.entities.grep(Sketchup::Edge).each do |edge|
                    e1 = na_pt_to_mm(edge.start.position)
                    e2 = na_pt_to_mm(edge.end.position)
                    next unless lifted_border_segs.any? do |seg|
                        self.Na__Handlers__FacePattern__EdgeOnSegment?(e1, e2, seg[0], seg[1], 1.5)
                    end

                    edge.material = border_mat
                    edge.layer    = untagged
                    defining_border_edges += 1
                end
            end

            # Tally final edge materials across loose edges + placed component instances.
            loose_edges = pattern_group.entities.grep(Sketchup::Edge)
            defn_edges  = tile_defn.entities.grep(Sketchup::Edge)
            mat_counts  = Hash.new(0)
            loose_edges.each do |edge|
                mat_counts[edge.material ? edge.material.name : 'NIL'] += 1
            end
            inst_count = tally[:instances].to_i
            if inst_count > 0
                defn_edges.each do |edge|
                    mat_counts[edge.material ? edge.material.name : 'NIL'] += inst_count
                end
            end

            total_edges = loose_edges.length + (inst_count * defn_edges.length)
            sorted_mats = mat_counts.sort_by { |k, v| [-v, k] }.to_h
            undo_step   = ctx[:undo_name] || NA_UNDO_TITLE

            summary = "Applied #{pattern} face pattern in '#{wrapper_group.name}' (id #{wrapper_group.persistent_id}): " \
                      "#{inst_count} instance(s), #{tally[:trimmed]} trimmed (#{tally[:total]} total tiles, #{total_edges} edges)" \
                      "#{stripped_count > 0 ? ", stripped #{stripped_count} boundary edge(s)" : ''}" \
                      "#{defining_border_edges > 0 ? ", #{defining_border_edges} defining border edge(s)" : ''}."

            {
                'group_id'                => wrapper_group.persistent_id,
                'pattern_group_id'        => pattern_group.persistent_id,
                'pattern'                 => pattern,
                'instances'               => inst_count,
                'trimmed'                 => tally[:trimmed].to_i,
                'total_tiles'             => tally[:total].to_i,
                'total_edges'             => total_edges,
                'edge_materials'          => sorted_mats,
                'stripped_boundary_edges' => stripped_count,
                'defining_border_edges'   => defining_border_edges,
                'undo_step'               => undo_step,
                'summary'                 => summary
            }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Helpers (offline-tested in Tests__BridgeCore)
# -----------------------------------------------------------------------------

        # Validate pattern parameters and construct the exact Hash expected by
        # RosemaryBuilder.na_read_options or SlateBuilder.na_read_options.
        def self.Na__Handlers__FacePattern__BuildBuilderPayload(params, pattern)
            presets = pattern == 'slate' ? NA_SLATE_PRESETS : NA_ROSEMARY_PRESETS
            default_preset = pattern == 'slate' ? 'slate_500x250_100' : 'rosemary_265x165_65'

            preset_key = if Na__Params.Na__Params__Has(params, 'preset_key')
                             key = Na__Params.Na__Params__String(params, 'preset_key', nil, required: true)
                             unless presets.key?(key)
                                 raise Na__McpError.new(
                                     'invalid_params',
                                     "Unknown preset_key '#{key}' for pattern '#{pattern}'.",
                                     "Allowed presets for #{pattern}: #{presets.keys.join(', ')}."
                                 )
                             end
                             key
                         else
                             default_preset
                         end

            preset_vals = presets[preset_key]
            tile_length_mm = Na__Params.Na__Params__Number(params, 'tile_length_mm', preset_vals[0], min: 20.0, max: 5000.0)
            tile_width_mm  = Na__Params.Na__Params__Number(params, 'tile_width_mm',  preset_vals[1], min: 20.0, max: 5000.0)
            headlap_mm     = Na__Params.Na__Params__Number(params, 'headlap_mm',     preset_vals[2], min: 0.0,  max: 2000.0)
            if headlap_mm >= tile_length_mm
                raise Na__McpError.new(
                    'invalid_params',
                    "headlap_mm (#{headlap_mm}) must be smaller than tile_length_mm (#{tile_length_mm}).",
                    'Reduce headlap_mm or increase tile_length_mm so visible gauge (length - headlap) / 2 is positive.'
                )
            end

            side_gap_mm       = Na__Params.Na__Params__Number(params, 'side_gap_mm', 0.0, min: 0.0, max: 200.0)
            base_thickness_mm = Na__Params.Na__Params__Number(params, 'base_thickness_mm', pattern == 'rosemary' ? 10.0 : 0.0, min: 0.0, max: 200.0)
            stagger           = Na__Params.Na__Params__Boolean(params, 'stagger', true)
            offset_x_mm       = Na__Params.Na__Params__Number(params, 'offset_x_mm', 0.0, min: -5000.0, max: 5000.0)
            offset_y_mm       = Na__Params.Na__Params__Number(params, 'offset_y_mm', 0.0, min: -5000.0, max: 5000.0)
            trim_to_face      = Na__Params.Na__Params__Boolean(params, 'trim_to_face', true)
            rotation_steps    = Na__Params.Na__Params__Integer(params, 'rotation_steps', 0, min: 0, max: 3)
            lift_mm           = Na__Params.Na__Params__Number(params, 'lift_mm', 0.0, min: -50.0, max: 50.0)

            payload = {
                'preset_key'     => preset_key,
                'headlap_mm'     => headlap_mm,
                'side_gap_mm'    => side_gap_mm,
                'lift_mm'        => lift_mm,
                'stagger'        => stagger,
                'offset_x_mm'    => offset_x_mm,
                'offset_y_mm'    => offset_y_mm,
                'trim_to_face'   => trim_to_face,
                'rotation_steps' => rotation_steps
            }
            if pattern == 'slate'
                payload['slate_length_mm'] = tile_length_mm
                payload['slate_width_mm']  = tile_width_mm
            else
                payload['tile_length_mm']    = tile_length_mm
                payload['tile_width_mm']     = tile_width_mm
                payload['base_thickness_mm'] = base_thickness_mm
            end
            payload
        end

        # Parse defining_border: false/nil -> :none, "bottom"/true -> :bottom, [[p1,p2],...] -> :segments.
        def self.Na__Handlers__FacePattern__ParseDefiningBorder(params, unit = 'mm')
            return { mode: :none, segments_mm: [] } unless Na__Params.Na__Params__Has(params, 'defining_border')

            val = params['defining_border']
            return { mode: :none, segments_mm: [] } if val == false
            return { mode: :bottom, segments_mm: [] } if val == true

            if val.is_a?(String)
                return { mode: :bottom, segments_mm: [] } if val.strip.downcase == 'bottom'

                raise Na__McpError.new(
                    'invalid_params',
                    "Invalid defining_border value #{val.inspect}.",
                    'Pass false, "bottom", or an array of [[p1, p2], ...] world segments.'
                )
            end

            if val.is_a?(Array)
                segs = na_parse_segment_list_mm(val, 'defining_border', unit)
                return { mode: :segments, segments_mm: segs }
            end

            raise Na__McpError.new(
                'invalid_params',
                "Invalid defining_border type #{val.class}.",
                'Pass false, "bottom", or an array of [[p1, p2], ...] world segments.'
            )
        end

        # Validate >= 3 distinct coplanar 3D points (mm) and return cleaned ring + unit Newell normal.
        def self.Na__Handlers__FacePattern__ValidatePolygonMm(points_mm, plane_tol_mm = 1.0)
            unless points_mm.is_a?(Array) && points_mm.length >= 3
                raise Na__McpError.new('invalid_params', 'polygon requires at least 3 coplanar 3D points.', nil)
            end

            cleaned = []
            points_mm.each do |pt|
                prev = cleaned.last
                next if prev && na_dist3(prev, pt) < 0.05

                cleaned << pt
            end
            cleaned.pop if cleaned.length > 1 && na_dist3(cleaned.first, cleaned.last) < 0.05

            if cleaned.length < 3
                raise Na__McpError.new('invalid_params', 'polygon has fewer than 3 distinct points.', nil)
            end

            normal = Na__LinearMath.Na__LinearMath__PolygonNormal(cleaned)
            if Na__LinearMath.Na__LinearMath__Length(normal) < 0.5
                raise Na__McpError.new('invalid_params', 'polygon points are collinear or have zero area.',
                                       'Pass at least 3 non-collinear coplanar points.')
            end

            origin = cleaned.first
            max_dev = 0.0
            cleaned.each do |pt|
                dev = Na__LinearMath.Na__LinearMath__Dot(Na__LinearMath.Na__LinearMath__Subtract(pt, origin), normal).abs
                max_dev = dev if dev > max_dev
            end
            if max_dev > plane_tol_mm
                raise Na__McpError.new(
                    'invalid_params',
                    "polygon points are not coplanar (max deviation #{max_dev.round(2)} mm > #{plane_tol_mm} mm).",
                    'Ensure every polygon vertex lies on the same plane.'
                )
            end

            { points_mm: cleaned, normal: normal, max_deviation_mm: max_dev }
        end

        # True when edge (e1, e2) lies parallel to and within tol_mm of segment (s1, s2) in 3D mm.
        def self.Na__Handlers__FacePattern__EdgeOnSegment?(e1, e2, s1, s2, tol_mm = 2.5, min_cos = 0.998)
            sv = Na__LinearMath.Na__LinearMath__Subtract(s2, s1)
            slen = Na__LinearMath.Na__LinearMath__Length(sv)
            return false if slen < 1.0e-6

            ev = Na__LinearMath.Na__LinearMath__Subtract(e2, e1)
            elen = Na__LinearMath.Na__LinearMath__Length(ev)
            return false if elen < 1.0e-6

            su = Na__LinearMath.Na__LinearMath__Scale(sv, 1.0 / slen)
            eu = Na__LinearMath.Na__LinearMath__Scale(ev, 1.0 / elen)
            return false if Na__LinearMath.Na__LinearMath__Dot(eu, su).abs < min_cos

            [e1, e2].all? do |pt|
                rel = Na__LinearMath.Na__LinearMath__Subtract(pt, s1)
                t = Na__LinearMath.Na__LinearMath__Dot(rel, su)
                return false if t < -tol_mm || t > slen + tol_mm

                proj = Na__LinearMath.Na__LinearMath__Add(s1, Na__LinearMath.Na__LinearMath__Scale(su, t))
                na_dist3(pt, proj) <= tol_mm
            end
        end

        # Find horizontal boundary edge(s) at the lowest Z of an outer polygon loop (world mm).
        def self.Na__Handlers__FacePattern__FindBottomHorizontalSegments(outer_pts_mm, z_tol_mm = 5.0, min_len_mm = 20.0)
            return [] if outer_pts_mm.nil? || outer_pts_mm.length < 3

            min_z = outer_pts_mm.map { |pt| pt[2].to_f }.min
            segments = []
            count = outer_pts_mm.length
            count.times do |idx|
                p1 = outer_pts_mm[idx]
                p2 = outer_pts_mm[(idx + 1) % count]
                next unless (p1[2].to_f - min_z).abs <= z_tol_mm && (p2[2].to_f - min_z).abs <= z_tol_mm
                next unless (p2[2].to_f - p1[2].to_f).abs <= z_tol_mm
                next unless Math.hypot(p2[0].to_f - p1[0].to_f, p2[1].to_f - p1[1].to_f) >= min_len_mm

                segments << [p1, p2]
            end
            segments
        end

        # Look up an MTE edge material's canonical [SketchUpName, [r,g,b]] from local DataLib SSOT
        # JSON (no network), falling back to the embedded greyscale table.
        def self.Na__Handlers__FacePattern__LookupSsotEdgeRgb(mat_name)
            return nil if mat_name.nil? || mat_name.to_s.strip.empty?

            key = mat_name.to_s.strip
            index = na_load_ssot_edge_index
            if index && index[key]
                return index[key]
            end

            rgb = NA_SSOT_FALLBACK_RGB[key]
            rgb ? [key, rgb] : nil
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private Helpers
# -----------------------------------------------------------------------------

        def self.na_pattern_builder(pattern)
            unless defined?(::Na__Noble3dModellingTools::Na__FacePatternGenerator__RectClip)
                raise Na__McpError.new(
                    'unsupported',
                    'face_pattern_apply requires Na Noble3d Modelling Tools (Face Pattern Generator).',
                    'Install or reload Na Noble3d Modelling Tools, then try again.'
                )
            end

            builder = if pattern == 'slate'
                          defined?(::Na__Noble3dModellingTools::Na__FacePatternGenerator__SlateBuilder) ?
                              ::Na__Noble3dModellingTools::Na__FacePatternGenerator__SlateBuilder : nil
                      else
                          defined?(::Na__Noble3dModellingTools::Na__FacePatternGenerator__RosemaryBuilder) ?
                              ::Na__Noble3dModellingTools::Na__FacePatternGenerator__RosemaryBuilder : nil
                      end
            unless builder && builder.respond_to?(:na_populate_face, true)
                raise Na__McpError.new(
                    'unsupported',
                    "face_pattern_apply requires Na Noble3d Modelling Tools Face Pattern Generator (#{pattern} builder).",
                    'Run Reload Plugin Data in Na Noble3d Modelling Tools, then try again.'
                )
            end
            builder
        end
        private_class_method :na_pattern_builder

        def self.na_extract_face_world_loops(model, params, ctx)
            face_id = Na__Params.Na__Params__Integer(params, 'face_id', nil, required: true, min: 1)
            face = Na__EntityResolver.Na__EntityResolver__RequireOfClass(model, face_id, Sketchup::Face, 'face_id')
            face_path = Na__Serializer.Na__Serializer__ContainerPath(ctx, face)
            face_world = Na__Serializer.Na__Serializer__ToWorld(ctx, face_path)
            to_world = face_world[:transform]

            outer_pts = face.outer_loop.vertices.map { |v| to_world * v.position }
            hole_loops = face.loops.reject(&:outer?).map do |loop|
                loop.vertices.map { |v| to_world * v.position }
            end
            wn = Na__Serializer.Na__Serializer__WorldNormal(face.normal, face_world)
            expected_normal = Geom::Vector3d.new(wn[0], wn[1], wn[2])

            # Default output parent: sibling of the face's container so host wall/roof solid stays manifold.
            default_parent_id = face_path.length >= 2 ? face_path[-2].persistent_id : 0
            [outer_pts, hole_loops, expected_normal, default_parent_id]
        end
        private_class_method :na_extract_face_world_loops

        def self.na_extract_polygon_world_loop(params, unit)
            raw_poly = Na__Params.Na__Params__Array(params, 'polygon', nil, required: true, min_items: 3, max_items: 500)
            pts_in = raw_poly.each_with_index.map do |pt, idx|
                Na__Units.Na__Units__Point(pt, unit, "polygon[#{idx}]")
            end
            pts_mm = pts_in.map { |pt| na_pt_to_mm(pt) }
            validated = self.Na__Handlers__FacePattern__ValidatePolygonMm(pts_mm)
            clean_in = validated[:points_mm].map { |mm| na_mm_to_pt(mm) }
            norm = validated[:normal]
            expected_normal = Geom::Vector3d.new(norm[0], norm[1], norm[2])
            [clean_in, [], expected_normal, nil]
        end
        private_class_method :na_extract_polygon_world_loop

        def self.na_build_temp_face(temp_ents, outer_pts_in, hole_loops_in, expected_normal)
            face = temp_ents.add_face(outer_pts_in)
            unless face && face.valid?
                raise Na__McpError.new(
                    'operation_failed',
                    'SketchUp could not create a planar temporary face from the target boundary.',
                    'Verify polygon points are coplanar, distinct, and non-self-intersecting.'
                )
            end

            if expected_normal && expected_normal.length > 1.0e-6 && face.normal.dot(expected_normal) < 0.0
                face.reverse!
            end

            hole_loops_in.each do |hole_pts|
                next if hole_pts.length < 3

                begin
                    hole_face = temp_ents.add_face(hole_pts)
                    hole_face.erase! if hole_face && hole_face.valid?
                rescue ArgumentError, StandardError
                    nil
                end
            end

            return face if face.valid?

            best = temp_ents.grep(Sketchup::Face).max_by(&:area)
            unless best && best.valid?
                raise Na__McpError.new('operation_failed', 'Temporary host face became invalid after cutting inner loops.', nil)
            end
            best
        end
        private_class_method :na_build_temp_face

        def self.na_obtain_painted_tile_definition(model, builder, pattern, opts, visible_gauge_mm, edge_mat, untagged)
            base_defn = if pattern == 'slate'
                            builder.send(:na_build_slate_definition, model, opts[:slate_width_mm], visible_gauge_mm)
                        else
                            builder.send(:na_build_tile_definition, model, opts[:tile_width_mm], visible_gauge_mm, opts[:base_thickness_mm])
                        end

            existing_edges = base_defn.entities.grep(Sketchup::Edge)
            has_other_colour = base_defn.count_instances > 0 && existing_edges.any? { |e| e.material && e.material != edge_mat }

            target_defn = if has_other_colour
                              safe_mat = edge_mat.name.gsub(/[^A-Za-z0-9_]/, '_')
                              alt_name = "#{base_defn.name}__#{safe_mat}"
                              alt = model.definitions[alt_name]
                              unless alt
                                  alt = model.definitions.add(alt_name)
                                  w_mm = pattern == 'slate' ? opts[:slate_width_mm] : opts[:tile_width_mm]
                                  na_draw_tile_definition_edges(alt.entities, w_mm, visible_gauge_mm, pattern == 'slate' ? 0.0 : opts[:base_thickness_mm])
                              end
                              alt
                          else
                              base_defn
                          end

            target_defn.entities.grep(Sketchup::Edge).each do |edge|
                edge.material = edge_mat
                edge.layer    = untagged
            end
            target_defn
        end
        private_class_method :na_obtain_painted_tile_definition

        def self.na_draw_tile_definition_edges(ents, width_mm, gauge_mm, base_mm)
            w = width_mm * NA_INCHES_PER_MM
            g = gauge_mm * NA_INCHES_PER_MM
            p0 = Geom::Point3d.new(0.0, 0.0, 0.0)
            p1 = Geom::Point3d.new(w,   0.0, 0.0)
            p2 = Geom::Point3d.new(w,   g,   0.0)
            p3 = Geom::Point3d.new(0.0, g,   0.0)
            ents.add_line(p0, p1)
            ents.add_line(p1, p2)
            ents.add_line(p2, p3)
            ents.add_line(p3, p0)
            if base_mm > 0.0 && base_mm < gauge_mm
                b = base_mm * NA_INCHES_PER_MM
                ents.add_line(Geom::Point3d.new(0.0, b, 0.0), Geom::Point3d.new(w, b, 0.0))
            end
        end
        private_class_method :na_draw_tile_definition_edges

        def self.na_resolve_ssot_edge_material(model, mat_name, warnings)
            existing = model.materials[mat_name]
            return existing if existing

            ssot = self.Na__Handlers__FacePattern__LookupSsotEdgeRgb(mat_name)
            if ssot
                su_name, rgb = ssot
                by_su_name = model.materials[su_name]
                return by_su_name if by_su_name

                mat = model.materials.add(su_name)
                mat.color = Sketchup::Color.new(rgb[0], rgb[1], rgb[2])
                warnings << "Created SSOT edge material '#{su_name}' rgb(#{rgb.join(', ')})." if warnings
                return mat
            end

            Na__EntityResolver.Na__EntityResolver__ResolveMaterial(model, mat_name, warnings)
        end
        private_class_method :na_resolve_ssot_edge_material

        def self.na_load_ssot_edge_index
            return @na_ssot_edge_index if @na_ssot_edge_index

            index = {}
            path = File.join(
                Na__PathResolver.Na__PathResolver__PluginsRoot,
                'Na__Common__DataLib__CoreSuEntityStandards',
                'Na__DataLib__CoreIndex__EdgeMaterials__.json'
            )
            if File.file?(path)
                raw = JSON.parse(File.read(path, encoding: 'UTF-8'))
                %w[Na__DataLib__CoreIndex__EdgeMaterials Na__DataLib__CoreIndex__ConstructionLinework].each do |root_key|
                    section = raw[root_key]
                    next unless section.is_a?(Hash)

                    section.each_value do |series|
                        next unless series.is_a?(Hash)

                        series.each do |entry_key, entry|
                            next unless entry.is_a?(Hash)

                            rgb = entry['RgbValue']
                            su_name = entry['SketchUpName'] || entry_key
                            next unless rgb.is_a?(Array) && rgb.length == 3

                            pair = [su_name.to_s, rgb.map(&:to_i)]
                            index[entry_key.to_s] = pair
                            index[su_name.to_s] = pair
                        end
                    end
                end
            end
            @na_ssot_edge_index = index
        rescue StandardError
            @na_ssot_edge_index = {}
        end
        private_class_method :na_load_ssot_edge_index

        def self.na_parse_segments_mm(params, key, unit)
            return [] unless Na__Params.Na__Params__Has(params, key)

            raw = Na__Params.Na__Params__Array(params, key, [], max_items: 200)
            na_parse_segment_list_mm(raw, key, unit)
        end
        private_class_method :na_parse_segments_mm

        def self.na_parse_segment_list_mm(raw_list, label, unit)
            raw_list.each_with_index.map do |seg, idx|
                unless seg.is_a?(Array) && seg.length == 2
                    raise Na__McpError.new('invalid_params', "#{label}[#{idx}] must be a [p1, p2] pair of 3D points.", nil)
                end

                p1 = Na__Units.Na__Units__Point(seg[0], unit, "#{label}[#{idx}][0]")
                p2 = Na__Units.Na__Units__Point(seg[1], unit, "#{label}[#{idx}][1]")
                [na_pt_to_mm(p1), na_pt_to_mm(p2)]
            end
        end
        private_class_method :na_parse_segment_list_mm

        def self.na_lift_segment_to_tile_plane(p1_mm, p2_mm, base_origin_mm, basis_z, lift_mm)
            return [p1_mm, p2_mm] if lift_mm.abs < 1.0e-6 || basis_z.nil?

            mid = [(p1_mm[0] + p2_mm[0]) * 0.5, (p1_mm[1] + p2_mm[1]) * 0.5, (p1_mm[2] + p2_mm[2]) * 0.5]
            dist_from_base = Na__LinearMath.Na__LinearMath__Dot(Na__LinearMath.Na__LinearMath__Subtract(mid, base_origin_mm), basis_z)
            # Only lift if segment lies on the base face plane (not already pre-lifted by caller).
            return [p1_mm, p2_mm] if (dist_from_base - lift_mm).abs < 0.5

            shift = Na__LinearMath.Na__LinearMath__Scale(basis_z, lift_mm)
            [
                Na__LinearMath.Na__LinearMath__Add(p1_mm, shift),
                Na__LinearMath.Na__LinearMath__Add(p2_mm, shift)
            ]
        end
        private_class_method :na_lift_segment_to_tile_plane

        def self.na_pt_to_mm(pt)
            [pt.x.to_f * NA_MM_PER_INCH, pt.y.to_f * NA_MM_PER_INCH, pt.z.to_f * NA_MM_PER_INCH]
        end
        private_class_method :na_pt_to_mm

        def self.na_mm_to_pt(arr)
            Geom::Point3d.new(arr[0].to_f * NA_INCHES_PER_MM, arr[1].to_f * NA_INCHES_PER_MM, arr[2].to_f * NA_INCHES_PER_MM)
        end
        private_class_method :na_mm_to_pt

        def self.na_dist3(a, b)
            Math.sqrt(((a[0] - b[0])**2) + ((a[1] - b[1])**2) + ((a[2] - b[2])**2))
        end
        private_class_method :na_dist3

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__FacePattern
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
