# =============================================================================
# NA SKETCHUP MCP - HANDLERS - PATTERN TEXTURE BAKER
# =============================================================================
#
# FILE       : Na__SketchUpMcp__Handlers__PatternBake__.rb
# NAMESPACE  : Na__SketchUpMcp::Na__Handlers__PatternBake
# PURPOSE    : pattern_texture_bake - inspect, bake (rasterise), unbake
#              (vectorise), or rebake 3D vector surface patterns (Rosemary
#              tiles, slate, patio, brickwork, stonework, offset bands) onto
#              coplanar host faces as MAT000E__ bespoke textures via Noble 3D
#              Modelling Tools' PatternTextureBaker__Engine seam.
# CREATED    : 01-Dec-2026 (1.0.50)
#
# =============================================================================

module Na__SketchUpMcp
    module Na__Handlers__PatternBake

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_ACTIONS    = %w[status bake unbake rebake].freeze
        NA_UNDO_TITLE = 'MCP: Pattern Texture Bake'.freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public Handler Entry Point
# -----------------------------------------------------------------------------

        def self.Na__Handlers__PatternBake__Run(params, ctx)
            action  = Na__Params.Na__Params__Enum(params, 'action', NA_ACTIONS, nil, required: true)
            engine  = na_engine_seam
            model   = ctx[:model]
            dry_run = Na__Params.Na__Params__Boolean(params, 'dry_run', false)

            targets  = na_resolve_targets(model, params)
            bake_ids = na_resolve_bake_ids(params)
            options  = na_extract_options(params)

            if action == 'status'
                res = engine.Na__Engine__Inspect(
                    model:   model,
                    targets: targets,
                    options: options
                )
                return na_unwrap_result(res)
            end

            run_call = lambda do
                case action
                when 'bake'
                    engine.Na__Engine__Bake(
                        model:          model,
                        targets:        targets,
                        options:        options,
                        dry_run:        dry_run,
                        open_operation: false
                    )
                when 'unbake'
                    engine.Na__Engine__Unbake(
                        model:          model,
                        targets:        targets,
                        bake_ids:       bake_ids,
                        dry_run:        dry_run,
                        open_operation: false
                    )
                when 'rebake'
                    engine.Na__Engine__Rebake(
                        model:          model,
                        targets:        targets,
                        bake_ids:       bake_ids,
                        options:        options,
                        dry_run:        dry_run,
                        open_operation: false
                    )
                end
            end

            raw = if dry_run
                      run_call.call
                  else
                      ctx[:slow_reported] = true
                      Na__CommandRouter.Na__CommandRouter__WithOperation(ctx, "#{NA_UNDO_TITLE} (#{action})") do
                          run_call.call
                      end
                  end

            na_unwrap_result(raw)
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private Helpers
# -----------------------------------------------------------------------------

        def self.na_engine_seam
            if defined?(::Na__Noble3dModellingTools::Na__PatternTextureBaker__Engine) &&
               ::Na__Noble3dModellingTools::Na__PatternTextureBaker__Engine.respond_to?(:Na__Engine__Bake)
                return ::Na__Noble3dModellingTools::Na__PatternTextureBaker__Engine
            end

            raise Na__McpError.new(
                'unsupported',
                'pattern_texture_bake requires Na Noble3d Modelling Tools 0.9.52 or newer (Pattern Texture Baker).',
                'Run Reload Plugin Data in Na Noble3d Modelling Tools (Settings tab), then try again.'
            )
        end
        private_class_method :na_engine_seam

        def self.na_resolve_targets(model, params)
            if Na__Params.Na__Params__Has(params, 'ids')
                ids = Na__Params.Na__Params__IdArray(params, 'ids')
                return ids.map do |id|
                    ent = Na__EntityResolver.Na__EntityResolver__RequireEntity(model, id, 'ids')
                    unless ent.is_a?(Sketchup::Face) || Na__EntityResolver.Na__EntityResolver__IsInstance(ent)
                        raise Na__McpError.new(
                            'wrong_type',
                            "Entity #{id} is a #{Na__EntityResolver.Na__EntityResolver__TypeName(ent)}; expected a group, component instance, or face.",
                            'Pass container group/component ids (such as a roof container) or planar host face ids.'
                        )
                    end
                    ent
                end
            end

            use_sel = Na__Params.Na__Params__Boolean(params, 'use_selection', false)
            if use_sel
                if model.selection.empty?
                    raise Na__McpError.new(
                        'invalid_params',
                        'use_selection is true, but the current SketchUp selection is empty.',
                        'Pass explicit ids, select entities in SketchUp first, or omit use_selection to scan the model.'
                    )
                end
                return model.selection.to_a
            end

            [model]
        end
        private_class_method :na_resolve_targets

        def self.na_resolve_bake_ids(params)
            ids = []
            if Na__Params.Na__Params__Has(params, 'bake_id')
                ids << Na__Params.Na__Params__String(params, 'bake_id', nil, required: true)
            end
            if Na__Params.Na__Params__Has(params, 'bake_ids')
                arr = Na__Params.Na__Params__Array(params, 'bake_ids', nil, min_items: 1, max_items: 200)
                arr.each do |item|
                    unless item.is_a?(String) && !item.strip.empty?
                        raise Na__McpError.new('invalid_params', 'Each item in bake_ids must be a non-empty string (e.g. "NPB0001").', nil)
                    end
                    ids << item.strip
                end
            end
            ids.empty? ? nil : ids.uniq
        end
        private_class_method :na_resolve_bake_ids

        def self.na_extract_options(params)
            opts = {}
            if Na__Params.Na__Params__Has(params, 'mm_per_px')
                opts[:mm_per_px] = Na__Params.Na__Params__Number(params, 'mm_per_px', 5.0, min: 0.5, max: 50.0)
            end
            if Na__Params.Na__Params__Has(params, 'max_texture_px')
                opts[:max_texture_px] = Na__Params.Na__Params__Integer(params, 'max_texture_px', 2048, min: 128, max: 8192)
            end
            if Na__Params.Na__Params__Has(params, 'line_width_px')
                opts[:line_width_px] = Na__Params.Na__Params__Number(params, 'line_width_px', 1.6, min: 0.5, max: 16.0)
            end
            if Na__Params.Na__Params__Has(params, 'contrast')
                opts[:contrast] = Na__Params.Na__Params__Number(params, 'contrast', 1.2, min: 0.2, max: 4.0)
            end
            if Na__Params.Na__Params__Has(params, 'background_hex')
                opts[:background_hex] = Na__Params.Na__Params__String(params, 'background_hex', '#FFFFFF')
            end
            if Na__Params.Na__Params__Has(params, 'coplanar_tol_mm')
                opts[:coplanar_tol_mm] = Na__Params.Na__Params__Number(params, 'coplanar_tol_mm', 10.0, min: 0.5, max: 100.0)
            end
            if Na__Params.Na__Params__Has(params, 'keep_offset_bands_vector')
                opts[:keep_offset_bands_vector] = Na__Params.Na__Params__Boolean(params, 'keep_offset_bands_vector', false)
            end
            if Na__Params.Na__Params__Has(params, 'export_png_dir')
                opts[:export_png_dir] = Na__Params.Na__Params__String(params, 'export_png_dir', nil)
            end
            opts
        end
        private_class_method :na_extract_options

        def self.na_unwrap_result(res)
            unless res.is_a?(Hash) && res[:success]
                msg = res.is_a?(Hash) ? res[:message].to_s : 'Pattern Texture Baker returned an unexpected response.'
                raise Na__McpError.new('operation_failed', msg, 'Run pattern_texture_bake with action: "status" to inspect candidates and stored NPB#### records.')
            end

            na_stringify(res)
        end
        private_class_method :na_unwrap_result

        def self.na_stringify(obj)
            case obj
            when Hash
                obj.each_with_object({}) { |(k, v), out| out[k.to_s] = na_stringify(v) }
            when Array
                obj.map { |item| na_stringify(item) }
            else
                obj
            end
        end
        private_class_method :na_stringify

# endregion -------------------------------------------------------------------

    end # module Na__Handlers__PatternBake
end # module Na__SketchUpMcp

# =============================================================================
# END OF FILE
# =============================================================================
