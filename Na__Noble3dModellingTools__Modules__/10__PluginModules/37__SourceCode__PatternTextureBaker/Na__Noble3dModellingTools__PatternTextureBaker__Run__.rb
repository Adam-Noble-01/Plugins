# =============================================================================
# NA NOBLE3D MODELLING TOOLS - PATTERN TEXTURE BAKER - ENTRY POINT
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__PatternTextureBaker__Run__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__PatternTextureBaker
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Public entry points invoked by CommandRouter, shortcuts, and the
#              Face Pattern Generator "Bake / Unbake..." button.
# CREATED    : 01-Dec-2026
#
# =============================================================================

module Na__Noble3dModellingTools
    module Na__PatternTextureBaker

# -----------------------------------------------------------------------------
# REGION | Public Entry Points
# -----------------------------------------------------------------------------

        # FUNCTION | Open the Pattern Texture Baker Dialog
        # ------------------------------------------------------------
        def self.Na__PatternTextureBaker__Run
            model = Sketchup.active_model
            return { success: false, message: 'No active model available.' } unless model

            Na__PatternTextureBaker__DialogManager.Na__PatternTextureBaker__ShowDialog
            { success: true, message: 'Pattern Texture Baker opened.' }
        end
        # ------------------------------------------------------------

        # FUNCTION | Quick One-Click Bake of Current Selection Using Saved Settings
        # ------------------------------------------------------------
        def self.Na__PatternTextureBaker__RunBakeSelected
            model = Sketchup.active_model
            return { success: false, message: 'No active model available.' } unless model

            if model.selection.empty?
                UI.messagebox('Select one or more patterned containers or faces before running Quick Bake.')
                return { success: false, message: 'Selection is empty.' }
            end

            saved_opts = Na__PatternTextureBaker__DialogManager.Na__PatternTextureBaker__LoadSavedSettings
            result     = Na__PatternTextureBaker__Engine.Na__Engine__Bake(
                model:   model,
                targets: model.selection.to_a,
                options: saved_opts
            )
            UI.messagebox(result[:message]) unless result[:success]
            Na__PatternTextureBaker__DialogManager.Na__PatternTextureBaker__RefreshIfVisible
            result
        end
        # ------------------------------------------------------------

        # FUNCTION | Quick One-Click Unbake of Current Selection Back to 3D Vectors
        # ------------------------------------------------------------
        def self.Na__PatternTextureBaker__RunUnbakeSelected
            model = Sketchup.active_model
            return { success: false, message: 'No active model available.' } unless model

            if model.selection.empty?
                UI.messagebox('Select a baked container or baked face before running Quick Unbake.')
                return { success: false, message: 'Selection is empty.' }
            end

            result = Na__PatternTextureBaker__Engine.Na__Engine__Unbake(
                model:   model,
                targets: model.selection.to_a
            )
            UI.messagebox(result[:message]) unless result[:success]
            Na__PatternTextureBaker__DialogManager.Na__PatternTextureBaker__RefreshIfVisible
            result
        end
        # ------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end # module Na__PatternTextureBaker
end # module Na__Noble3dModellingTools

# =============================================================================
# END OF FILE
# =============================================================================
