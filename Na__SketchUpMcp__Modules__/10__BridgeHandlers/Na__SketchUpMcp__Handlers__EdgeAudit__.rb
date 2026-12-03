# =============================================================================
# NA SKETCHUP MCP - HANDLERS - EDGE COLOUR AUDIT
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__EdgeAudit__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__EdgeAudit
# PURPOSE    : edge_colour_audit - fast read-only SSOT edge-colour audit
#              returning unpainted (NIL) edge counts, red helper edge flags,
#              and per-group material tallies for any entity ids or the model;
#              edge_colour_repair (1.0.53) - 1-click post-Boolean edge-colour
#              inheritance and repair inside a single undo step.
# CREATED    : 26-Nov-2026 (1.0.44)
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__EdgeAudit

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_UNPAINTED_KEY     = 'NIL'.freeze
        NA_RED_EDGE_MATERIAL = 'MTE201__LineColour__Red'.freeze
        NA_HELPER_TAG_PREFIX = '00__OriginPoint'.freeze
        NA_DEFAULT_MAX_DEPTH = 16
        NA_DEFAULT_LIMIT     = 200
        NA_MAX_LIMIT         = 1000
        NA_REPAIR_MODES      = %w[inherit_dominant force_material].freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | edge_colour_audit
# -----------------------------------------------------------------------------

        def self.Na__Handlers__EdgeAudit__Audit(params, ctx)
            model          = ctx[:model]
            include_hidden = Na__Params.Na__Params__Boolean(params, 'include_hidden', false)
            include_soft   = Na__Params.Na__Params__Boolean(params, 'include_soft', true)
            max_depth      = Na__Params.Na__Params__Integer(params, 'max_depth', NA_DEFAULT_MAX_DEPTH, min: 0, max: 32)
            only_issues    = Na__Params.Na__Params__Boolean(params, 'only_issues', false)
            limit          = Na__Params.Na__Params__Integer(params, 'limit', NA_DEFAULT_LIMIT, min: 1, max: NA_MAX_LIMIT)

            targets = if Na__Params.Na__Params__Has(params, 'ids')
                          ids = Na__Params.Na__Params__IdArray(params, 'ids')
                          ids.map { |id| Na__EntityResolver.Na__EntityResolver__RequireInstance(model, id, 'ids') }
                      else
                          model.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                      end

            rows         = []
            seen_defs    = {}
            root_edges   = 0
            root_nil     = 0
            root_mats    = Hash.new(0)

            # Include loose root edges only when auditing the whole model without explicit ids.
            unless Na__Params.Na__Params__Has(params, 'ids')
                model.entities.grep(Sketchup::Edge).each do |edge|
                    next if !include_hidden && !na_entity_shown?(edge)
                    next if !include_soft && (edge.soft? || edge.smooth?)

                    key = edge.material ? edge.material.name : NA_UNPAINTED_KEY
                    root_edges += 1
                    root_nil   += 1 if key == NA_UNPAINTED_KEY
                    root_mats[key] += 1
                end
                if root_edges > 0
                    rows << {
                        'id'          => 0,
                        'name'        => '<Model Root Edges>',
                        'definition'  => '<Model>',
                        'path'        => '<Model>',
                        'tag'         => 'Untagged',
                        'copies'      => 1,
                        'edges'       => root_edges,
                        'unpainted'   => root_nil,
                        'red_edges'   => root_mats[NA_RED_EDGE_MATERIAL].to_i,
                        'materials'   => na_sorted_tally(root_mats)
                    }
                end
            end

            targets.each do |inst|
                na_walk_instance(inst, '', 0, max_depth, include_hidden, include_soft, seen_defs, rows)
            end

            summary_data = self.Na__Handlers__EdgeAudit__SummarizeTallies(rows, only_issues: only_issues, limit: limit)
            summary_data['scope'] = Na__Params.Na__Params__Has(params, 'ids') ?
                                        "#{targets.length} target(s)" : 'entire model'
            summary_data
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | edge_colour_repair (1.0.53)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__EdgeAudit__Repair(params, ctx)
            model              = ctx[:model]
            mode               = Na__Params.Na__Params__Enum(params, 'mode', NA_REPAIR_MODES, 'inherit_dominant')
            only_unpainted     = Na__Params.Na__Params__Boolean(params, 'only_unpainted', true)
            repaint_red        = Na__Params.Na__Params__Boolean(params, 'repaint_red', false)
            hide_origin_points = Na__Params.Na__Params__Boolean(params, 'hide_origin_points', false)
            include_hidden     = Na__Params.Na__Params__Boolean(params, 'include_hidden', false)
            include_soft       = Na__Params.Na__Params__Boolean(params, 'include_soft', true)
            max_depth          = Na__Params.Na__Params__Integer(params, 'max_depth', NA_DEFAULT_MAX_DEPTH, min: 0, max: 32)
            dry_run            = Na__Params.Na__Params__Boolean(params, 'dry_run', false)
            limit              = Na__Params.Na__Params__Integer(params, 'limit', NA_DEFAULT_LIMIT, min: 1, max: NA_MAX_LIMIT)

            forced_mat = nil
            if mode == 'force_material'
                mat_name = Na__Params.Na__Params__String(params, 'material', nil, required: true)
                forced_mat = model.materials[mat_name]
                unless forced_mat
                    raise Na__McpError.new('not_found', "Material '#{mat_name}' does not exist in this model.",
                                           'Create it with material_manage or list existing materials with collection_list collection="materials".')
                end
            end

            fallback_name = Na__Params.Na__Params__String(params, 'fallback_material', nil)
            fallback_mat = nil
            if fallback_name && !fallback_name.empty?
                fallback_mat = model.materials[fallback_name]
                unless fallback_mat
                    raise Na__McpError.new('not_found', "fallback_material '#{fallback_name}' does not exist in this model.",
                                           'Create it with material_manage or pass an existing edge material name.')
                end
            end

            targets = if Na__Params.Na__Params__Has(params, 'ids')
                          ids = Na__Params.Na__Params__IdArray(params, 'ids')
                          ids.map { |id| Na__EntityResolver.Na__EntityResolver__RequireInstance(model, id, 'ids') }
                      else
                          model.entities.select { |e| Na__EntityResolver.Na__EntityResolver__IsInstance(e) }
                      end

            state = {
                seen_defs: {},
                groups_scanned: 0,
                groups_repaired: 0,
                edges_repaired: 0,
                red_repaired: 0,
                origin_points_hidden: 0,
                repaired_groups: [],
                unresolved_groups: []
            }

            opts = {
                model: model, mode: mode, forced_mat: forced_mat, fallback_mat: fallback_mat,
                only_unpainted: only_unpainted, repaint_red: repaint_red,
                hide_origin_points: hide_origin_points, include_hidden: include_hidden,
                include_soft: include_soft, max_depth: max_depth, dry_run: dry_run
            }

            targets.each do |inst|
                na_repair_instance(inst, '', 0, nil, opts, state)
            end

            repaired_capped   = state[:repaired_groups].first(limit)
            unresolved_capped = state[:unresolved_groups].first(limit)
            prefix = dry_run ? '[DRY RUN] ' : ''
            summary = "#{prefix}Repaired #{state[:edges_repaired]} edge(s) across #{state[:groups_repaired]} of #{state[:groups_scanned]} group(s)" \
                      "#{state[:red_repaired] > 0 ? " (#{state[:red_repaired]} red repainted)" : ''}" \
                      "#{state[:origin_points_hidden] > 0 ? ", hid #{state[:origin_points_hidden]} origin point(s)" : ''}" \
                      "#{state[:unresolved_groups].empty? ? '.' : "; #{state[:unresolved_groups].length} group(s) still unresolved (pass fallback_material)."}"

            {
                'dry_run'              => dry_run,
                'mode'                 => mode,
                'scope'                => Na__Params.Na__Params__Has(params, 'ids') ? "#{targets.length} target(s)" : 'entire model',
                'groups_scanned'       => state[:groups_scanned],
                'groups_repaired'      => state[:groups_repaired],
                'edges_repaired'       => state[:edges_repaired],
                'red_repaired'         => state[:red_repaired],
                'origin_points_hidden' => state[:origin_points_hidden],
                'unresolved_count'     => state[:unresolved_groups].length,
                'repaired_groups'      => repaired_capped,
                'unresolved_groups'    => unresolved_capped,
                'truncated'            => state[:repaired_groups].length > limit || state[:unresolved_groups].length > limit,
                'summary'              => summary
            }
        end

        # Pure helper (tested offline in Tests__BridgeCore): pick dominant non-NIL, non-red
        # edge material from a tally hash, falling back to ancestor then explicit fallback.
        def self.Na__Handlers__EdgeAudit__PickDominantMaterial(material_counts, ancestor_material: nil, fallback_material: nil)
            candidates = (material_counts || {}).select do |name, count|
                count.to_i > 0 && name != NA_UNPAINTED_KEY && name != NA_RED_EDGE_MATERIAL
            end
            unless candidates.empty?
                best_name = candidates.max_by { |name, count| [count.to_i, name.to_s] }.first
                return [best_name, 'dominant']
            end
            return [ancestor_material, 'ancestor'] if ancestor_material && !ancestor_material.to_s.empty?
            return [fallback_material, 'fallback'] if fallback_material && !fallback_material.to_s.empty?

            [nil, nil]
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Pure Tally & Gate Summary (tested offline in Tests__BridgeCore)
# -----------------------------------------------------------------------------

        def self.Na__Handlers__EdgeAudit__SummarizeTallies(rows, only_issues: false, limit: NA_DEFAULT_LIMIT)
            total_edges     = 0
            unpainted_edges = 0
            red_edges       = 0
            all_mats        = Hash.new(0)
            issue_groups    = []

            rows.each do |row|
                total_edges     += row['edges'].to_i
                unpainted_edges += row['unpainted'].to_i
                red_edges       += row['red_edges'].to_i
                (row['materials'] || {}).each { |mat, cnt| all_mats[mat] += cnt.to_i }
                if row['unpainted'].to_i > 0 || row['red_edges'].to_i > 0
                    issue_groups << row
                end
            end

            shown = only_issues ? issue_groups : rows
            truncated = shown.length > limit
            shown_capped = shown.first(limit)
            clean = unpainted_edges.zero? && red_edges.zero?

            sorted_mats = na_sorted_tally(all_mats)
            summary = if clean
                          top = sorted_mats.first(4).map { |k, v| "#{k}: #{v}" }.join(', ')
                          "Clean: #{total_edges} edges across #{rows.length} group(s), 0 unpainted, 0 red helper edges#{top.empty? ? '' : " (#{top})"}."
                      else
                          offenders = issue_groups.first(5).map { |r| "#{r['name']}: #{r['unpainted']} NIL#{r['red_edges'].to_i > 0 ? ", #{r['red_edges']} red" : ''}" }.join('; ')
                          "FAIL: #{unpainted_edges} unpainted edge(s), #{red_edges} red edge(s) across #{issue_groups.length} of #{rows.length} group(s) (#{offenders})."
                      end

            {
                'clean'              => clean,
                'total_edges'        => total_edges,
                'unpainted_edges'    => unpainted_edges,
                'red_edges'          => red_edges,
                'groups_audited'     => rows.length,
                'groups_with_issues' => issue_groups.length,
                'materials'          => sorted_mats,
                'groups'             => shown_capped,
                'truncated'          => truncated,
                'summary'            => summary
            }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Traversal Helpers
# -----------------------------------------------------------------------------

        def self.na_walk_instance(inst, prefix, depth, max_depth, include_hidden, include_soft, seen_defs, rows)
            return unless inst && inst.valid?
            return if !include_hidden && !na_entity_shown?(inst)

            defn = inst.definition
            return unless defn

            display = inst.name.to_s.empty? ? defn.name.to_s : inst.name.to_s
            path    = prefix.empty? ? display : "#{prefix} > #{display}"
            tag     = Na__EntityResolver.Na__EntityResolver__TagDisplayName(inst.layer)

            # Deduplicate shared definitions so each unique definition is tallied once.
            return if seen_defs[defn]

            seen_defs[defn] = true

            edge_count = 0
            nil_count  = 0
            red_count  = 0
            mats       = Hash.new(0)
            is_origin_helper = tag.start_with?(NA_HELPER_TAG_PREFIX) || display.start_with?(NA_HELPER_TAG_PREFIX)

            defn.entities.grep(Sketchup::Edge).each do |edge|
                next if !include_hidden && !na_entity_shown?(edge)
                next if !include_soft && (edge.soft? || edge.smooth?)

                key = edge.material ? edge.material.name : NA_UNPAINTED_KEY
                edge_count += 1
                nil_count  += 1 if key == NA_UNPAINTED_KEY
                red_count  += 1 if key == NA_RED_EDGE_MATERIAL && !is_origin_helper
                mats[key]  += 1
            end

            if edge_count > 0
                rows << {
                    'id'          => inst.persistent_id,
                    'name'        => display,
                    'definition'  => defn.name.to_s,
                    'path'        => path,
                    'tag'         => tag,
                    'copies'      => defn.instances.length,
                    'edges'       => edge_count,
                    'unpainted'   => nil_count,
                    'red_edges'   => red_count,
                    'materials'   => na_sorted_tally(mats)
                }
            end

            return if depth >= max_depth

            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_walk_instance(child, path, depth + 1, max_depth, include_hidden, include_soft, seen_defs, rows)
            end
        end
        private_class_method :na_walk_instance

        def self.na_repair_instance(inst, prefix, depth, ancestor_mat_name, opts, state)
            return unless inst && inst.valid?

            defn = inst.definition
            return unless defn

            display = inst.name.to_s.empty? ? defn.name.to_s : inst.name.to_s
            path    = prefix.empty? ? display : "#{prefix} > #{display}"
            tag     = Na__EntityResolver.Na__EntityResolver__TagDisplayName(inst.layer)
            is_origin_helper = tag.start_with?(NA_HELPER_TAG_PREFIX) || display.start_with?(NA_HELPER_TAG_PREFIX)

            if is_origin_helper
                if opts[:hide_origin_points] && !inst.hidden?
                    inst.hidden = true unless opts[:dry_run]
                    state[:origin_points_hidden] += 1
                end
                return
            end

            return if !opts[:include_hidden] && !na_entity_shown?(inst)

            chosen_name = ancestor_mat_name
            unless state[:seen_defs][defn]
                state[:seen_defs][defn] = true
                state[:groups_scanned] += 1

                edges = []
                mats  = Hash.new(0)
                defn.entities.grep(Sketchup::Edge).each do |edge|
                    next if !opts[:include_hidden] && !na_entity_shown?(edge)
                    next if !opts[:include_soft] && (edge.soft? || edge.smooth?)

                    edges << edge
                    key = edge.material ? edge.material.name : NA_UNPAINTED_KEY
                    mats[key] += 1
                end

                if opts[:mode] == 'force_material'
                    chosen_mat = opts[:forced_mat]
                    chosen_name = chosen_mat.name
                    source = 'forced'
                else
                    fb_name = opts[:fallback_mat] ? opts[:fallback_mat].name : nil
                    picked_name, source = self.Na__Handlers__EdgeAudit__PickDominantMaterial(
                        mats, ancestor_material: ancestor_mat_name, fallback_material: fb_name
                    )
                    chosen_name = picked_name
                    chosen_mat  = picked_name ? opts[:model].materials[picked_name] : nil
                end

                to_paint = []
                red_hits = 0
                edges.each do |edge|
                    cur_name = edge.material ? edge.material.name : NA_UNPAINTED_KEY
                    if cur_name == NA_UNPAINTED_KEY
                        to_paint << edge
                    elsif opts[:repaint_red] && cur_name == NA_RED_EDGE_MATERIAL
                        to_paint << edge
                        red_hits += 1
                    elsif !opts[:only_unpainted] && chosen_mat && edge.material != chosen_mat
                        to_paint << edge
                    end
                end

                if !to_paint.empty?
                    if chosen_mat
                        unless opts[:dry_run]
                            to_paint.each { |edge| edge.material = chosen_mat }
                        end
                        state[:groups_repaired] += 1
                        state[:edges_repaired]  += to_paint.length
                        state[:red_repaired]    += red_hits
                        state[:repaired_groups] << {
                            'id'          => inst.persistent_id,
                            'name'        => display,
                            'path'        => path,
                            'repaired'    => to_paint.length,
                            'red_fixed'   => red_hits,
                            'material'    => chosen_mat.name,
                            'source'      => source
                        }
                    else
                        state[:unresolved_groups] << {
                            'id'        => inst.persistent_id,
                            'name'      => display,
                            'path'      => path,
                            'unpainted' => to_paint.length,
                            'reason'    => 'No painted edge in this group or its ancestors, and no fallback_material passed.'
                        }
                    end
                end
            end

            return if depth >= opts[:max_depth]

            defn.entities.each do |child|
                next unless Na__EntityResolver.Na__EntityResolver__IsInstance(child)

                na_repair_instance(child, path, depth + 1, chosen_name, opts, state)
            end
        end
        private_class_method :na_repair_instance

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

        def self.na_sorted_tally(counts)
            counts.sort_by { |k, v| [-v, k] }.to_h
        end
        private_class_method :na_sorted_tally

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__EdgeAudit
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
