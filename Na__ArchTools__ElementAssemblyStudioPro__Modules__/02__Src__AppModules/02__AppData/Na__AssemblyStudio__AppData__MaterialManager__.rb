# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - MATERIAL MANAGER
# =============================================================================
#
# FILE       : Na__AssemblyStudio__AppData__MaterialManager__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__AppData
# MODULE     : Na__MaterialManager
# AUTHOR     : Noble Architecture
# PURPOSE    : Centralised material library management. Loads from the shared
#              Na__DataLib__CoreSuEntityStandards, creates standard SketchUp
#              materials, looks up by ID or by SketchUp name.
#
# REFACTOR NOTES (v2 / EASP):
# - Routes all diagnostic output through Na__DebugTools.
# - Removed dead `na_cleanup_old_materials` (unwired in source).
# - Public API is otherwise unchanged so callers migrate by namespace only.
#
# =============================================================================

require 'sketchup.rb'
require 'json'
require_relative '../../../Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CacheData__'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__DebugTools__'

module Na__AssemblyStudio
    module Na__AppData
        module Na__MaterialManager

            DebugTools = Na__AssemblyStudio::Na__AppUtils::Na__DebugTools

            NA_MATERIALS_ROOT_KEY = "Na__DataLib__CoreIndex__Materials".freeze
            NA_META_KEY           = "meta".freeze

            # SAFETY MATERIALS | Hardcoded last-resort fallbacks
            # These are the ONLY hardcoded materials in the plugin. They exist
            # so geometry that requires Default or Glass can still be created
            # when the materials JSON cannot be loaded from the web or cache.
            # All other finishes must come from the live JSON library.
            NA_SAFETY_DEFAULT_ID    = "MAT001__Default".freeze
            NA_SAFETY_GLASS_ID      = "MAT101__GenericGlass".freeze
            NA_SAFETY_GLASS_NAME    = "MAT101__Glass__ClearDefault".freeze
            NA_SAFETY_GLASS_COLOR   = [46, 48, 51].freeze
            NA_SAFETY_GLASS_ALPHA   = 0.32
            NA_SAFETY_MIRROR_ID     = "MAT140__GenericMirror".freeze
            NA_SAFETY_MIRROR_NAME   = "MAT140__Mirror__ClearDefault".freeze
            NA_SAFETY_MIRROR_COLOR  = [240, 240, 240].freeze
            NA_MIRROR_DEFAULT_TILE_MM = 3000.0                                 # <-- V2.7.16: 3m default tile avoids seams even on manual full-height mirrors
            NA_MIRROR_TEXTURE_PATHS = [
                File.expand_path("../../../Na__Common__DataLib__CoreSuEntityStandards/Na__DataLib__CoreTextures__/MAT140__Mirror__ClearDefault__Albedo__.png", __dir__),
                "D:/35__WebLib__PbrMaterials/TrueVision__WebApp__TextureLib/MAT140__Mirror__ClearDefault__Albedo__.png"
            ].freeze

            @na_materials_library = nil
            @na_material_cache    = {}
            @na_meta              = nil
            @na_load_status       = :pending                                   # :pending | :url | :cache | :failed

            # -----------------------------------------------------------------
            # REGION | Load Status
            # -----------------------------------------------------------------

            def self.na_load_status
                @na_load_status
            end

            def self.na_meta
                @na_meta
            end

            # -----------------------------------------------------------------
            # REGION | Library Loading
            # -----------------------------------------------------------------

            def self.na_load_materials_library(_unused = nil)
                DebugTools.na_debug_info("MaterialManager: loading materials library via DataLib")
                begin
                    data = Na__DataLib__CacheData.Na__Cache__LoadData(:materials)
                rescue StandardError => e
                    DebugTools.na_debug_error("MaterialManager: DataLib load failed", e)
                    @na_load_status = :failed
                    return nil
                end

                unless data
                    DebugTools.na_debug_error("MaterialManager: DataLib returned nil for :materials")
                    @na_load_status = :failed
                    return nil
                end

                @na_materials_library = data[NA_MATERIALS_ROOT_KEY]
                @na_meta              = data[NA_META_KEY]

                if @na_materials_library.nil?
                    DebugTools.na_debug_error("MaterialManager: invalid library (missing #{NA_MATERIALS_ROOT_KEY})")
                    @na_load_status = :failed
                    return nil
                end

                last_source     = Na__DataLib__CacheData.Na__Cache__LastSource(:materials)
                @na_load_status = (last_source == :failed) ? :failed : last_source
                DebugTools.na_debug_success("MaterialManager: loaded #{na_count_materials} materials (source: #{@na_load_status})")
                @na_materials_library
            end

            # FUNCTION | Force-Refresh Materials Library from the Live URL
            # ---------------------------------------------------------------
            # Bypasses the in-memory cache and the on-disk TTL. Used by the
            # DialogManager every time the dialog is opened so the user always
            # sees the latest materials JSON when the network is reachable.
            # Cache file is preserved as fallback for internet dropouts.
            # ---------------------------------------------------------------
            def self.na_force_refresh_from_url
                DebugTools.na_debug_info("MaterialManager: force-refreshing materials from URL")
                @na_materials_library = nil
                @na_material_cache    = {}
                @na_meta              = nil
                @na_load_status       = :pending

                begin
                    data = Na__DataLib__CacheData.Na__Cache__LoadData(:materials, true)
                rescue StandardError => e
                    DebugTools.na_debug_error("MaterialManager: force-refresh failed", e)
                    @na_load_status = :failed
                    return nil
                end

                unless data
                    DebugTools.na_debug_error("MaterialManager: force-refresh returned no data")
                    @na_load_status = :failed
                    return nil
                end

                @na_materials_library = data[NA_MATERIALS_ROOT_KEY]
                @na_meta              = data[NA_META_KEY]
                last_source           = Na__DataLib__CacheData.Na__Cache__LastSource(:materials)
                @na_load_status       = (last_source == :failed) ? :failed : last_source
                DebugTools.na_debug_success("MaterialManager: force-refresh complete (source: #{@na_load_status})")
                @na_materials_library
            end

            # FUNCTION | Ensure Safety Materials Always Exist on the Active Model
            # ---------------------------------------------------------------
            # Default and Glass are the ONLY two hardcoded fallback materials
            # so geometry can still be created when the materials library is
            # unavailable. All other finishes come from the live JSON.
            # ---------------------------------------------------------------
            def self.na_ensure_safety_materials
                model = Sketchup.active_model
                return false unless model

                begin
                    glass = model.materials[NA_SAFETY_GLASS_NAME] || model.materials.add(NA_SAFETY_GLASS_NAME)
                    glass.color = Sketchup::Color.new(*NA_SAFETY_GLASS_COLOR)
                    glass.alpha = NA_SAFETY_GLASS_ALPHA
                    @na_material_cache[NA_SAFETY_GLASS_ID] = glass

                    mirror = model.materials[NA_SAFETY_MIRROR_NAME] || model.materials.add(NA_SAFETY_MIRROR_NAME)
                    mirror.color = Sketchup::Color.new(*NA_SAFETY_MIRROR_COLOR) unless mirror.texture
                    mirror.alpha = 1.0
                    na_ensure_mirror_texture(mirror)
                    @na_material_cache[NA_SAFETY_MIRROR_ID] = mirror

                    DebugTools.na_debug_success("MaterialManager: safety materials ensured (Default + Glass + Mirror)")
                    true
                rescue StandardError => e
                    DebugTools.na_debug_error("MaterialManager: ensure_safety_materials failed", e)
                    false
                end
            end

            def self.na_initialize_standard_materials(_unused = nil)
                if @na_materials_library.nil?
                    na_load_materials_library
                    if @na_materials_library.nil?
                        DebugTools.na_debug_warn("MaterialManager: library unavailable - safety materials only")
                        return false
                    end
                end

                model = Sketchup.active_model
                unless model
                    DebugTools.na_debug_warn("MaterialManager: no active model - materials deferred")
                    return false
                end

                created_count = 0
                @na_materials_library.each do |_series_name, series_materials|
                    series_materials.each do |material_id, material_props|
                        sketchup_name = material_props["SketchUpName"]
                        next if na_should_skip_material?(sketchup_name, material_props)

                        material = na_create_or_update_material(sketchup_name, material_props)
                        if material
                            @na_material_cache[material_id] = material
                            created_count += 1
                        end
                    end
                end

                DebugTools.na_debug_success("MaterialManager: initialised #{created_count} standard materials")
                true
            rescue StandardError => e
                DebugTools.na_debug_error("MaterialManager: initialise failed", e)
                false
            end

            def self.na_should_skip_material?(sketchup_name, material_props)
                sketchup_name.nil? ||
                sketchup_name == "N/A Assigned By SketchUp" ||
                sketchup_name == "__SKETCHUP_DEFAULT__" ||
                material_props["IsDefault"] == true
            end
            private_class_method :na_should_skip_material?

            # -----------------------------------------------------------------
            # REGION | Material Creation / Update
            # -----------------------------------------------------------------

            def self.na_create_or_update_material(name, properties)
                return nil if name == "__SKETCHUP_DEFAULT__"
                model = Sketchup.active_model
                return nil unless model

                materials = model.materials
                material  = materials[name] || materials.add(name)

                base_color = properties["BaseColor"]
                if base_color
                    color = na_parse_rgb_string(base_color)
                    material.color = color if color
                end

                opacity = properties["Opacity"]
                material.alpha = opacity.to_f if opacity

                # Apply SSOT PBR factors when supported (SketchUp 2025+ PBR materials:
                # e.g. MAT140__GenericMirror metallic 1.0 / roughness 0.0, MAT101 glass roughness 0.05)
                if properties.key?("PbrMetallic") && material.respond_to?(:metallic_factor=)
                    metallic = properties["PbrMetallic"].to_f
                    material.metalness_enabled = true if material.respond_to?(:metalness_enabled=) && metallic > 0.0
                    material.metallic_factor   = metallic
                end
                if properties.key?("PbrRoughness") && material.respond_to?(:roughness_factor=)
                    roughness = properties["PbrRoughness"].to_f
                    material.roughness_enabled = true if material.respond_to?(:roughness_enabled=) && roughness < 1.0
                    material.roughness_factor  = roughness
                end

                na_ensure_mirror_texture(material) if name == NA_SAFETY_MIRROR_NAME

                material
            rescue StandardError => e
                DebugTools.na_debug_error("MaterialManager: create/update '#{name}' failed", e)
                nil
            end

            # HELPER FUNCTION | Attach Bundled Untiled Mirror Sheen Texture (V2.7.16)
            # ---------------------------------------------------------------
            # Keeps the single canonical SSOT material name MAT140__Mirror__ClearDefault
            # so TrueVision 3D continues to swap it to its live HDR mirror shader
            # automatically. When a model lacks a mirror viewport texture, attaches
            # the bundled 1024x1024 albedo gradient at 3000 x 3000 mm so manual faces
            # up to 3 m do not tile; cabinetry builders also fit 0..1 UVs per pane.
            def self.na_ensure_mirror_texture(material)
                return false unless material && material.valid?
                return false unless material.name == NA_SAFETY_MIRROR_NAME
                return false if material.texture && material.texture.valid?

                tex_path = NA_MIRROR_TEXTURE_PATHS.find { |p| File.exist?(p) }
                return false unless tex_path

                material.texture = tex_path
                if material.texture && material.texture.valid?
                    material.texture.size = [NA_MIRROR_DEFAULT_TILE_MM.mm, NA_MIRROR_DEFAULT_TILE_MM.mm]
                    true
                else
                    false
                end
            rescue StandardError => e
                DebugTools.na_debug_warn("MaterialManager: mirror texture attach skipped: #{e.message}")
                false
            end
            private_class_method :na_ensure_mirror_texture

            def self.na_parse_rgb_string(rgb_string)
                return nil if rgb_string.nil? || rgb_string.empty?
                match = rgb_string.match(/rgb\s*\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)/)
                if match
                    Sketchup::Color.new(match[1].to_i, match[2].to_i, match[3].to_i)
                else
                    DebugTools.na_debug_warn("MaterialManager: invalid RGB format '#{rgb_string}'")
                    nil
                end
            end

            # -----------------------------------------------------------------
            # REGION | Material Lookup
            # -----------------------------------------------------------------

            def self.na_get_material_by_id(material_id)
                return nil if material_id.nil? || material_id.empty?

                if @na_material_cache.key?(material_id)
                    cached = @na_material_cache[material_id]
                    return cached if cached && cached.valid?
                end

                na_load_materials_library if @na_materials_library.nil? && @na_load_status == :pending

                if @na_materials_library.nil?
                    DebugTools.na_debug_warn("MaterialManager: library not loaded; cannot resolve '#{material_id}'")
                    return nil
                end

                @na_materials_library.each do |_series_name, series_materials|
                    if series_materials.key?(material_id)
                        material_props = series_materials[material_id]

                        if material_props["IsDefault"] == true ||
                           material_props["SketchUpName"] == "__SKETCHUP_DEFAULT__"
                            return nil
                        end

                        sketchup_name = material_props["SketchUpName"]
                        model         = Sketchup.active_model
                        return nil unless model

                        material = model.materials[sketchup_name]
                        material = na_create_or_update_material(sketchup_name, material_props) if material.nil?
                        na_ensure_mirror_texture(material) if material && sketchup_name == NA_SAFETY_MIRROR_NAME
                        @na_material_cache[material_id] = material if material
                        return material
                    end
                end

                DebugTools.na_debug_warn("MaterialManager: material not found '#{material_id}'")
                nil
            end

            def self.na_get_material_by_sketchup_name(sketchup_name)
                return nil if sketchup_name.nil? || sketchup_name.empty?
                model = Sketchup.active_model
                return nil unless model
                model.materials[sketchup_name]
            end

            def self.na_get_material_id_from_name(sketchup_name)
                return nil if sketchup_name.nil? || @na_materials_library.nil?
                @na_materials_library.each do |_series_name, series_materials|
                    series_materials.each do |material_id, material_props|
                        return material_id if material_props["SketchUpName"] == sketchup_name
                    end
                end
                nil
            end

            # -----------------------------------------------------------------
            # REGION | Utility
            # -----------------------------------------------------------------

            def self.na_count_materials
                return 0 if @na_materials_library.nil?
                count = 0
                @na_materials_library.each { |_, series_materials| count += series_materials.count }
                count
            end

            def self.na_get_all_material_ids
                ids = []
                return ids if @na_materials_library.nil?
                @na_materials_library.each { |_, series_materials| ids.concat(series_materials.keys) }
                ids
            end

        end
    end
end
