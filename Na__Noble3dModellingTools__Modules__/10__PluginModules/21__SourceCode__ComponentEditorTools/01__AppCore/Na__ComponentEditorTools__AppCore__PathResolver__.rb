# =============================================================================
# NA COMPONENT EDITOR TOOLS - APPCORE PATH RESOLVER
# =============================================================================
#
# FILE       : Na__ComponentEditorTools__AppCore__PathResolver__.rb
# NAMESPACE  : Na__ComponentEditorTools::Na__PathResolver
# PURPOSE    : Centralize filesystem path resolution for plugin source + assets
# CREATED    : 2026
#
# =============================================================================

module Na__ComponentEditorTools
    module Na__PathResolver

# -----------------------------------------------------------------------------
# REGION | Root Paths
# -----------------------------------------------------------------------------

        def self.Na__ComponentEditorTools__ModulesRoot
            File.expand_path('..', __dir__)
        end

        def self.Na__ComponentEditorTools__PluginRoot
            File.expand_path('../../..', self.Na__ComponentEditorTools__ModulesRoot)
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | UI Asset Paths
# -----------------------------------------------------------------------------

        def self.Na__ComponentEditorTools__UiDirectory
            File.join(self.Na__ComponentEditorTools__ModulesRoot, '05__UserInterface')
        end

        def self.Na__ComponentEditorTools__UiLayoutFilePath
            File.join(self.Na__ComponentEditorTools__UiDirectory, 'Na__ComponentEditorTools__UiLayout__.html')
        end

        # The button icons (sent to the page as text and put inline, so CSS can
        # colour them) and the landing card pictures (shown as images by a
        # relative path from 05__UserInterface). 0.6.12, 10-Dec-2026.
        # Short folder names on purpose: SketchUp's Ruby and the dialog's browser
        # both fail on a path of 260 characters or more, and the module root is
        # already about 162 (17 cards failed at 260 to 273 under the longer name).
        def self.Na__ComponentEditorTools__DialogIconsDirectory
            File.join(self.Na__ComponentEditorTools__ModulesRoot, 'UiIcons__DialogIcons')
        end

        def self.Na__ComponentEditorTools__GalleryCardsDirectory
            File.join(self.Na__ComponentEditorTools__ModulesRoot, 'UiIcons__GalleryCards')
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | User Data Paths
# -----------------------------------------------------------------------------

        def self.Na__ComponentEditorTools__UserDataDirectory
            File.join(self.Na__ComponentEditorTools__ModulesRoot, '07__UserData')
        end

        def self.Na__ComponentEditorTools__UserConfigFilePath
            File.join(self.Na__ComponentEditorTools__UserDataDirectory, 'Na__ComponentEditorTools__UserConfig__.json')
        end

        def self.Na__ComponentEditorTools__CategoryTaxonomyFilePath
            File.join(self.Na__ComponentEditorTools__UserDataDirectory, 'Na__ComponentEditorTools__CategoryTaxonomy__.json')
        end

        def self.Na__ComponentEditorTools__LibraryCacheDirectory
            File.join(Sketchup.temp_dir, 'Na__ComponentEditorTools__LibraryCache')
        end

        def self.Na__ComponentEditorTools__LibraryCacheFilePath
            File.join(self.Na__ComponentEditorTools__LibraryCacheDirectory, 'Na__ComponentEditorTools__LibraryCache__.json')
        end

        def self.Na__ComponentEditorTools__LibraryThumbnailCacheDirectory
            File.join(self.Na__ComponentEditorTools__LibraryCacheDirectory, 'thumbnails')
        end

        def self.Na__ComponentEditorTools__LibraryLastResultFilePath
            File.join(self.Na__ComponentEditorTools__LibraryCacheDirectory, 'Na__ComponentEditorTools__LibraryLastResult__.json')
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Plugin And Shared Asset Paths
# -----------------------------------------------------------------------------

        def self.Na__ComponentEditorTools__SharedAssetsDirectory
            File.join(self.Na__ComponentEditorTools__PluginRoot, 'Na__Common__PluginDependencies')
        end

        def self.Na__ComponentEditorTools__ToolbarIconPath
            File.join(self.Na__ComponentEditorTools__SharedAssetsDirectory, 'IMG02__ICN__NaCompanyIcon.png')
        end

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
