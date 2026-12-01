# =============================================================================
# NA NOBLE3D MODELLING TOOLS - CORE RELOAD MANAGER
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__CoreAppLogic__ReloadManager__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__ReloadManager
# PURPOSE    : Hot reload Ruby files and refresh dialog/config state
# CREATED    : 2026
#
# CONFIG-FIRST DESIGN NOTE:
# Reloading invalidates and refreshes config-driven UI state. Tool placement,
# grouping, labels, and command metadata should be changed in the JSON registry,
# then reloaded here, rather than hardcoded into Ruby UI scripts.
#
# =============================================================================

module Na__Noble3dModellingTools
    module Na__ReloadManager

# -----------------------------------------------------------------------------
# REGION | Public Reload API
# -----------------------------------------------------------------------------

        def self.Na__Noble3dModellingTools__ReloadPluginData
            standard_cache_sources = na_refresh_standard_cache_before_reload
            ruby_reload_result = self.Na__Noble3dModellingTools__ReloadRubyFiles
            Na__ConfigLoader.Na__Noble3dModellingTools__InvalidateConfigCache

            if defined?(Na__ModuleLoaders) &&
               Na__ModuleLoaders.respond_to?(:Na__Noble3dModellingTools__ResetModuleLoadState)
                Na__ModuleLoaders.Na__Noble3dModellingTools__ResetModuleLoadState
                Na__ModuleLoaders.Na__Noble3dModellingTools__LoadFeatureModules
            end

            na_reset_feature_dialogs_after_reload                       # <-- Also appends new registry toolbar items
            Na__DialogManager.Na__Noble3dModellingTools__RefreshDialogIfVisible

            cache_has_failures = standard_cache_sources.values.any? { |source| source == :failed }
            has_error = ruby_reload_result[:error_count] > 0 || cache_has_failures
            summary_text = "Ruby reload: #{ruby_reload_result[:reload_count]} loaded, #{ruby_reload_result[:error_count]} errors. " \
                "SSOT cache: #{na_standard_cache_summary_text(standard_cache_sources)}."

            {
                success: !has_error,
                message: summary_text,
                reload_count: ruby_reload_result[:reload_count],
                error_count: ruby_reload_result[:error_count],
                standard_cache_sources: standard_cache_sources
            }
        rescue => error
            {
                success: false,
                message: "Reload failed: #{error.class}: #{error.message}",
                reload_count: 0,
                error_count: 1
            }
        end

        def self.Na__Noble3dModellingTools__ReloadRubyFiles
            rb_files = na_module_rb_files
            reload_count = 0
            error_count = 0

            rb_files.each do |rb_file|
                begin
                    load rb_file
                    reload_count += 1
                rescue => error
                    puts "[Na__Noble3dModellingTools] Reload error in #{File.basename(rb_file)}: #{error.class}: #{error.message}"
                    error_count += 1
                end
            end

            na_reload_root_loader
            { reload_count: reload_count, error_count: error_count }
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private Helpers
# -----------------------------------------------------------------------------

        def self.na_module_rb_files
            modules_root = Na__PathResolver.Na__Noble3dModellingTools__ModulesRoot
            Dir.glob(File.join(modules_root, '**', '*.rb')).sort
        end

        def self.na_reload_root_loader
            root_loader_path = Na__PathResolver.Na__Noble3dModellingTools__RootLoaderFilePath
            return unless File.exist?(root_loader_path)

            load root_loader_path
        rescue => error
            puts "[Na__Noble3dModellingTools] Root loader reload warning: #{error.class}: #{error.message}"
        end

        def self.na_refresh_standard_cache_before_reload
            return {} unless defined?(Na__StandardDataCache) &&
                Na__StandardDataCache.respond_to?(:Na__Noble3dModellingTools__PurgeAndForceReloadStandardCache)

            Na__StandardDataCache.Na__Noble3dModellingTools__PurgeAndForceReloadStandardCache
        rescue => error
            puts "[Na__Noble3dModellingTools] Standard cache refresh warning: #{error.class}: #{error.message}"
            {}
        end

        def self.na_reset_feature_dialogs_after_reload
            # Toolbar first. It runs from here, not from ReloadPluginData, because the
            # reload that brings in new code is still running the old ReloadPluginData,
            # which finds this method by name after the files have loaded.
            na_sync_toolbar_after_reload

            if defined?(Na__VegetationSketcher__DialogManager) &&
               Na__VegetationSketcher__DialogManager.respond_to?(:Na__VegetationSketcher__ResetDialog)
                Na__VegetationSketcher__DialogManager.Na__VegetationSketcher__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset Vegetation Sketcher dialog.'
            end

            if defined?(Na__ImageCarousel__DialogManager) &&
               Na__ImageCarousel__DialogManager.respond_to?(:Na__ImageCarousel__DialogManager__ResetDialog)
                Na__ImageCarousel__DialogManager.Na__ImageCarousel__DialogManager__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset Image Viewer dialog.'
            end

            if defined?(Na__SelectSimilarFilter__DialogManager) &&
               Na__SelectSimilarFilter__DialogManager.respond_to?(:Na__SelectSimilarFilter__DialogManager__ResetDialog)
                Na__SelectSimilarFilter__DialogManager.Na__SelectSimilarFilter__DialogManager__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset Select Similar Filter dialog.'
            end

            if defined?(Na__SceneImageExporter__DialogManager) &&
               Na__SceneImageExporter__DialogManager.respond_to?(:Na__SceneImageExporter__ResetDialog)
                Na__SceneImageExporter__DialogManager.Na__SceneImageExporter__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset Scene Image Exporter dialog.'
            end

            if defined?(Na__SceneDataTransfer__DialogManager) &&
               Na__SceneDataTransfer__DialogManager.respond_to?(:Na__SceneDataTransfer__ResetDialog)
                Na__SceneDataTransfer__DialogManager.Na__SceneDataTransfer__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset Scene Data Transfer dialog.'
            end

            if defined?(Na__PaintDeepNestedFaces__DialogManager) &&
               Na__PaintDeepNestedFaces__DialogManager.respond_to?(:Na__PaintDeepNestedFaces__ResetDialog)
                Na__PaintDeepNestedFaces__DialogManager.Na__PaintDeepNestedFaces__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset Paint Deep Nested Faces dialog.'
            end

            if defined?(Na__MegaExplode__DialogManager) &&
               Na__MegaExplode__DialogManager.respond_to?(:Na__MegaExplode__ResetDialog)
                Na__MegaExplode__DialogManager.Na__MegaExplode__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset Mega Explode dialog.'
            end

            if defined?(Na__GroupComponentConverter__DialogManager) &&
               Na__GroupComponentConverter__DialogManager.respond_to?(:Na__GroupComponentConverter__ResetDialog)
                Na__GroupComponentConverter__DialogManager.Na__GroupComponentConverter__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset Group / Component Converter dialog.'
            end

            if defined?(Na__ToScaleOrthoTextureMaker__DialogManager) &&
               Na__ToScaleOrthoTextureMaker__DialogManager.respond_to?(:Na__ToScaleOrthoTextureMaker__DialogManager__ResetDialog)
                Na__ToScaleOrthoTextureMaker__DialogManager.Na__ToScaleOrthoTextureMaker__DialogManager__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset To Scale Ortho Texture Maker dialog.'
            end

            if defined?(Na__PatternTextureBaker__DialogManager) &&
               Na__PatternTextureBaker__DialogManager.respond_to?(:Na__PatternTextureBaker__ResetDialog)
                Na__PatternTextureBaker__DialogManager.Na__PatternTextureBaker__ResetDialog
                puts '[Na__Noble3dModellingTools] Reload reset Pattern Texture Baker dialog.'
            end

            # Agent Outliner: its observers stay attached (their classes were
            # reopened by the reload); the dialog closes and reopens so its
            # HTML, CSS and JS reload too.
            if defined?(::Na__AgentOutliner) &&
               ::Na__AgentOutliner.respond_to?(:Na__AgentOutliner__AfterHostReload)
                ::Na__AgentOutliner.Na__AgentOutliner__AfterHostReload
                puts '[Na__Noble3dModellingTools] Reload refreshed the Agent Outliner.'
            end
        rescue => error
            puts "[Na__Noble3dModellingTools] Feature dialog reset warning: #{error.class}: #{error.message}"
        end

        # A reload can only append to a toolbar: a new registry toolbar item shows
        # now; a removed one stays until SketchUp restarts. Never raises.
        def self.na_sync_toolbar_after_reload
            return unless defined?(Na__ToolbarIconLoader) &&
                Na__ToolbarIconLoader.respond_to?(:Na__Noble3dModellingTools__SyncToolbarItems)

            added_count = Na__ToolbarIconLoader.Na__Noble3dModellingTools__SyncToolbarItems
            puts "[Na__Noble3dModellingTools] Reload added #{added_count} toolbar button(s)." if added_count > 0
        rescue => error
            puts "[Na__Noble3dModellingTools] Toolbar sync warning: #{error.class}: #{error.message}"
        end

        def self.na_standard_cache_summary_text(source_map)
            return 'not-loaded' if source_map.nil? || source_map.empty?

            ordered_keys = if defined?(Na__StandardDataCache) &&
                Na__StandardDataCache.respond_to?(:Na__Noble3dModellingTools__StandardDataKeys)
                Na__StandardDataCache.Na__Noble3dModellingTools__StandardDataKeys
            else
                source_map.keys
            end

            ordered_keys.map do |file_key|
                source = source_map[file_key] || :failed
                "#{file_key}=#{source}"
            end.join(', ')
        end

# endregion -------------------------------------------------------------------

    end # module Na__ReloadManager
end # module Na__Noble3dModellingTools

# =============================================================================
# END OF FILE
# =============================================================================
