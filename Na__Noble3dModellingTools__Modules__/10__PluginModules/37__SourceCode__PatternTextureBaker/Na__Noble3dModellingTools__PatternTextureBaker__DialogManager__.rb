# =============================================================================
# NA NOBLE3D MODELLING TOOLS - PATTERN TEXTURE BAKER - DIALOG MANAGER
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__PatternTextureBaker__DialogManager__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__PatternTextureBaker__DialogManager
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Manage the Pattern Texture Baker HtmlDialog, persist user raster
#              settings, push live candidate/archive inspection payloads, and
#              dispatch Bake, Unbake, Rebake, and Select actions.
# CREATED    : 01-Dec-2026
#
# =============================================================================

require 'json'

module Na__Noble3dModellingTools
    module Na__PatternTextureBaker__DialogManager

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_DIALOG_TITLE           = 'Na Noble3d Tools : Pattern Texture Baker'.freeze
        NA_DIALOG_PREFERENCES_KEY = 'Na__Noble3dModellingTools__PatternTextureBaker__Dialog'.freeze
        NA_SETTINGS_SECTION       = 'Na__Noble3dModellingTools__PatternTextureBaker'.freeze
        NA_SETTINGS_KEY           = 'LastSettingsJson'.freeze
        NA_DIALOG_WIDTH           = 1020
        NA_DIALOG_HEIGHT          = 740
        NA_DIALOG_MIN_WIDTH       = 840
        NA_DIALOG_MIN_HEIGHT      = 580

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Dialog Lifecycle and Settings Persistence
# -----------------------------------------------------------------------------

        # FUNCTION | Open or Focus the Pattern Texture Baker HtmlDialog
        # ------------------------------------------------------------
        def self.Na__PatternTextureBaker__ShowDialog
            if @na_dialog && @na_dialog.visible?
                @na_dialog.bring_to_front
                na_push_state(@na_dialog)
                return @na_dialog
            end

            @na_dialog = na_create_dialog
            @na_dialog.set_html(na_render_html)
            na_register_callbacks(@na_dialog)
            @na_dialog.set_on_closed { @na_dialog = nil }
            @na_dialog.show
            @na_dialog.bring_to_front
            @na_dialog
        end
        # ------------------------------------------------------------

        # FUNCTION | Close Dialog on Hot Reload So Fresh Assets Load Next Time
        # ------------------------------------------------------------
        def self.Na__PatternTextureBaker__ResetDialog
            if @na_dialog && @na_dialog.visible?
                @na_dialog.close
            end
            @na_dialog = nil
        end
        # ------------------------------------------------------------

        # FUNCTION | Refresh Open Dialog If Currently Visible
        # ------------------------------------------------------------
        def self.Na__PatternTextureBaker__RefreshIfVisible
            return unless @na_dialog && @na_dialog.visible?

            na_push_state(@na_dialog)
        end
        # ------------------------------------------------------------

        # FUNCTION | Load Saved User Raster Settings With Engine Defaults
        # ------------------------------------------------------------
        def self.Na__PatternTextureBaker__LoadSavedSettings
            raw_json = Sketchup.read_default(NA_SETTINGS_SECTION, NA_SETTINGS_KEY, nil)
            parsed   = raw_json.is_a?(String) && !raw_json.empty? ? JSON.parse(raw_json) : {}
            Na__PatternTextureBaker__Engine.Na__Engine__NormalizeOptions(parsed)
        rescue StandardError
            Na__PatternTextureBaker__Engine.Na__Engine__NormalizeOptions({})
        end
        # ------------------------------------------------------------

        # FUNCTION | Persist User Raster Settings
        # ------------------------------------------------------------
        def self.Na__PatternTextureBaker__SaveSettings(options_hash)
            clean = Na__PatternTextureBaker__Engine.Na__Engine__NormalizeOptions(options_hash).reject { |k, _| k == :export_png_dir }
            Sketchup.write_default(NA_SETTINGS_SECTION, NA_SETTINGS_KEY, JSON.generate(clean))
            clean
        rescue StandardError
            clean || {}
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Dialog Construction & Asset Inlining
# -----------------------------------------------------------------------------

        def self.na_create_dialog
            UI::HtmlDialog.new(
                dialog_title:    NA_DIALOG_TITLE,
                preferences_key: NA_DIALOG_PREFERENCES_KEY,
                style:           UI::HtmlDialog::STYLE_DIALOG,
                width:           NA_DIALOG_WIDTH,
                height:          NA_DIALOG_HEIGHT,
                min_width:       NA_DIALOG_MIN_WIDTH,
                min_height:      NA_DIALOG_MIN_HEIGHT,
                resizable:       true,
                scrollable:      false
            )
        end
        private_class_method :na_create_dialog

        def self.na_render_html
            layout_path = File.join(__dir__, 'Na__Noble3dModellingTools__PatternTextureBaker__UiLayout__.html')
            style_path  = File.join(__dir__, 'Na__Noble3dModellingTools__PatternTextureBaker__Styles__.css')
            script_path = File.join(__dir__, 'Na__Noble3dModellingTools__PatternTextureBaker__UiBridge__.js')

            File.read(layout_path)
                .gsub('{{STYLESHEET_CONTENT}}', File.read(style_path))
                .gsub('{{SCRIPTS_CONTENT}}', File.read(script_path))
        end
        private_class_method :na_render_html

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Callbacks & State Dispatch
# -----------------------------------------------------------------------------

        def self.na_register_callbacks(dialog)
            dialog.add_action_callback('na_dialog_ready') do |_ctx, _payload|
                na_safe_callback(dialog) { na_push_state(dialog) }
            end

            dialog.add_action_callback('na_refresh_state') do |_ctx, payload_json|
                na_safe_callback(dialog) do
                    req = na_parse_json(payload_json)
                    opts = req['options'].is_a?(Hash) ? self.Na__PatternTextureBaker__SaveSettings(req['options']) : self.Na__PatternTextureBaker__LoadSavedSettings
                    na_push_state(dialog, scope_override: req['scope'], options: opts)
                end
            end

            dialog.add_action_callback('na_bake') do |_ctx, payload_json|
                na_safe_callback(dialog) do
                    req     = na_parse_json(payload_json)
                    opts    = Na__PatternTextureBaker__SaveSettings(req['options'] || {})
                    scope   = req['scope'].to_s
                    model   = Sketchup.active_model
                    targets = scope == 'model' ? [model] : nil

                    res = Na__PatternTextureBaker__Engine.Na__Engine__Bake(
                        model:   model,
                        targets: targets,
                        options: opts
                    )
                    na_push_state(dialog, scope_override: scope, options: opts)
                    na_push_status(dialog, res[:message], res[:success])
                end
            end

            dialog.add_action_callback('na_unbake') do |_ctx, payload_json|
                na_safe_callback(dialog) do
                    req      = na_parse_json(payload_json)
                    scope    = req['scope'].to_s
                    bake_ids = req['bake_ids'].is_a?(Array) && !req['bake_ids'].empty? ? req['bake_ids'] : nil
                    model    = Sketchup.active_model
                    targets  = scope == 'model' ? [model] : nil

                    res = Na__PatternTextureBaker__Engine.Na__Engine__Unbake(
                        model:    model,
                        targets:  targets,
                        bake_ids: bake_ids
                    )
                    na_push_state(dialog, scope_override: scope)
                    na_push_status(dialog, res[:message], res[:success])
                end
            end

            dialog.add_action_callback('na_rebake') do |_ctx, payload_json|
                na_safe_callback(dialog) do
                    req      = na_parse_json(payload_json)
                    opts     = Na__PatternTextureBaker__SaveSettings(req['options'] || {})
                    scope    = req['scope'].to_s
                    bake_ids = req['bake_ids'].is_a?(Array) && !req['bake_ids'].empty? ? req['bake_ids'] : nil
                    model    = Sketchup.active_model
                    targets  = scope == 'model' ? [model] : nil

                    res = Na__PatternTextureBaker__Engine.Na__Engine__Rebake(
                        model:    model,
                        targets:  targets,
                        bake_ids: bake_ids,
                        options:  opts
                    )
                    na_push_state(dialog, scope_override: scope, options: opts)
                    na_push_status(dialog, res[:message], res[:success])
                end
            end

            dialog.add_action_callback('na_select_container') do |_ctx, container_id_str|
                na_safe_callback(dialog) do
                    model = Sketchup.active_model
                    pid   = container_id_str.to_i
                    if model && pid > 0 && model.respond_to?(:find_entity_by_persistent_id)
                        ent = model.find_entity_by_persistent_id(pid)
                        if ent && ent.valid?
                            model.selection.clear
                            model.selection.add(ent)
                            na_push_status(dialog, "Selected container (ID #{pid}) in SketchUp.", true)
                        else
                            na_push_status(dialog, 'Container entity could not be found in the active context.', false)
                        end
                    end
                end
            end
        end
        private_class_method :na_register_callbacks

        def self.na_push_state(dialog, scope_override: nil, options: nil)
            model = Sketchup.active_model
            opts  = options || self.Na__PatternTextureBaker__LoadSavedSettings
            scope = scope_override.to_s == 'model' ? 'model' : 'selection'

            targets =
                if scope == 'model'
                    [model]
                elsif model && !model.selection.empty?
                    model.selection.to_a
                else
                    [model]
                end

            inspect_data = Na__PatternTextureBaker__Engine.Na__Engine__Inspect(
                model:   model,
                targets: targets,
                options: opts
            )
            all_records = Na__PatternTextureBaker__DataSerializer.Na__DataSerializer__ListModelBakeRecords(model, include_payload: false)

            payload = {
                scope:            scope,
                selection_empty:  model ? model.selection.empty? : true,
                selection_count:  model ? model.selection.length : 0,
                saved_options:    opts.reject { |k, _| k == :export_png_dir },
                inspection:       inspect_data,
                all_bake_records: all_records.map do |r|
                    {
                        bake_id:                 r[:bake_id],
                        container_id:            r[:container_id],
                        container_name:          r[:container_name],
                        created_at:              r[:created_at],
                        baked_face_count:        r[:baked_face_count],
                        archived_group_count:    r[:archived_group_count],
                        archived_edge_count:     r[:archived_edge_count],
                        archived_instance_count: r[:archived_instance_count],
                        settings:                r[:settings]
                    }
                end
            }

            dialog.execute_script("window.Na__PatternBake__SetState(#{JSON.generate(payload)});")
        end
        private_class_method :na_push_state

        def self.na_push_status(dialog, message_text, success_flag)
            dialog.execute_script("window.Na__PatternBake__SetStatus(#{JSON.generate(message_text.to_s)}, #{!!success_flag});")
        end
        private_class_method :na_push_status

        def self.na_safe_callback(dialog)
            yield
        rescue => error
            puts "[Na__PatternTextureBaker] Callback error: #{error.class}: #{error.message}"
            na_push_status(dialog, "#{error.class}: #{error.message}", false)
        end
        private_class_method :na_safe_callback

        def self.na_parse_json(raw_json)
            return {} if raw_json.nil? || raw_json.to_s.empty?

            JSON.parse(raw_json.to_s)
        rescue JSON::ParserError
            {}
        end
        private_class_method :na_parse_json

# endregion -------------------------------------------------------------------

    end # module Na__PatternTextureBaker__DialogManager
end # module Na__Noble3dModellingTools

# =============================================================================
# END OF FILE
# =============================================================================
