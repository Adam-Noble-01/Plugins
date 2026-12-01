# =============================================================================
# TRUEVISION3D - GLB BUILDER UTILITY - MATERIAL LOOKUP SYSTEM
# =============================================================================
#
# FILE       : Na__TrueVision__GlbBuilder__EngineCore__MaterialLookupSystem__.rb
# NAMESPACE  : TrueVision3D::GlbBuilderUtility
# MODULE     : Material Lookup System
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Fetch materials library from URL, build index, enrich glTF materials
# CREATED    : 23-Feb-2026
#
# DESCRIPTION:
# - Loads materials library from the centralised Na__DataLib via URL/cache/fallback.
# - Builds a Hash index keyed by SketchUpName for O(1) material lookups.
# - Provides methods to check if a material is indexed and retrieve its config.
# - Enriches glTF material hashes with PBR values from the library.
# - Used by MaterialHandling during export to inject PBR metadata into GLB files.
#
# -----------------------------------------------------------------------------
#
# DEVELOPMENT LOG:
# 30-Nov-2026 - Version 1.2.1 (GLB Builder 2.16.3)
# - SketchUp duplicate material suffix normalisation: added
#   Na__MaterialLookup__ResolveCanonicalName so indexed material names that
#   SketchUp auto-suffixed on component import (e.g. MAT101__Glass__ClearDefault1,
#   MAT617__Metal__Ironmongery__SatinChrome1) fall back to their canonical SSOT
#   name when an exact match is absent from @material_lookup_index. Exact SSOT
#   matches always take priority. Updated InLibrary?, GetConfig and
#   IsWaterMaterial? to resolve through it.
#
# 17-Nov-2026 - Version 1.2.0 (GLB Builder 2.16.0)
# - Na__MaterialLookup__IsWaterMaterial?: a MAT###__Water__ name, or an indexed
#   name whose SSOT entry carries a WaterSurface block (MAT150__GenericWater,
#   SSOT 1.10.0). MaterialHandling lets water through every export mode.
# - WATER_SURFACE_DEFAULTS: the MAT150 WaterSurface values, written into the
#   GLB as extras when the SSOT this export read has no entry for the name.
#
# 15-Mar-2026 - Version 1.1.0
# - Migrated from bespoke GitHub Pages HTTP fetch to centralised Na__DataLib
#   cache system (URL -> temp cache -> local fallback).
# - Root key updated from Na__AppConfig__MaterialsLibrary to
#   Na__DataLib__CoreIndex__Materials.
#
# 23-Feb-2026 - Version 1.0.0
# - Initial implementation with URL fetch, index build, and PBR enrichment.
#
# =============================================================================

require 'json'

module TrueVision3D
    module GlbBuilderUtility

    # -----------------------------------------------------------------------------
    # REGION | Module Constants
    # -----------------------------------------------------------------------------

        # MODULE CONSTANTS | Materials Library Pattern Matching
        # ------------------------------------------------------------
        MATERIALS_ROOT_KEY     = "Na__DataLib__CoreIndex__Materials".freeze   # <-- Root key in centralised JSON
        INDEXED_MATERIAL_REGEX = /^MAT\d{3}__/                               # <-- Matches MAT + 3 digits + __
        EXEMPT_MATERIAL_REGEX  = /^MAT000E__/                                # <-- "Material Exempt" prefix for indexed_only inclusion
        WATER_MATERIAL_REGEX   = /^MAT\d{3}__Water__/                        # <-- Water by name (MAT150__Water__ClearDefault), SSOT or not
        WATER_SURFACE_DEFAULTS = {                                           # <-- MAT150__GenericWater's WaterSurface (SSOT 1.10.0)
            "TileSizeMm"       => 700,
            "SecondTileSizeMm" => 430,
            "RippleStrength"   => 1.4
        }.freeze
        # ------------------------------------------------------------

    # endregion -------------------------------------------------------------------


    # -----------------------------------------------------------------------------
    # REGION | Module State (Session Cache)
    # -----------------------------------------------------------------------------

        # MODULE VARIABLES | Cached Library Data
        # ------------------------------------------------------------
        @material_library_data  = nil                                         # <-- Raw parsed JSON hash
        @material_lookup_index  = nil                                         # <-- { SketchUpName => config_hash }
        # ------------------------------------------------------------

    # endregion -------------------------------------------------------------------


    # -----------------------------------------------------------------------------
    # REGION | Library Fetch and Parse
    # -----------------------------------------------------------------------------

        # FUNCTION | Fetch Materials Library via DataLib (URL/Cache/Fallback)
        # ---------------------------------------------------------------
        # Loads the materials library via the centralised Na__DataLib
        # cache system. Returns the parsed Hash on success, nil on failure.
        # Caches the result in session state. Pass force_reload=true
        # to force a fresh DataLib fetch.
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__FetchLibrary(force_reload = false)
            if @material_library_data && !force_reload
                return @material_library_data
            end

            begin
                Na__Log__Puts "    [MaterialLookup] Loading materials library via DataLib..."
                data = Na__DataLib__CacheData.Na__Cache__LoadData(:materials, force_reload)

                unless data
                    Na__Log__Warn "    [MaterialLookup] DataLib returned nil for :materials"
                    return nil
                end

                @material_library_data = data
                @material_lookup_index = nil

                Na__Log__Puts "    [MaterialLookup] Materials library loaded successfully via DataLib"
                @material_library_data

            rescue StandardError => e
                Na__Log__Warn "    [MaterialLookup] Failed to load library via DataLib: #{e.message}"
                nil
            end
        end
        # ---------------------------------------------------------------

    # endregion -------------------------------------------------------------------


    # -----------------------------------------------------------------------------
    # REGION | Index Builder
    # -----------------------------------------------------------------------------

        # FUNCTION | Build Flat Lookup Index from Library Data
        # ---------------------------------------------------------------
        # Flattens the nested series structure into a single Hash
        # keyed by SketchUpName for O(1) lookups. Skips the default
        # material entry. Returns the cached index if already built.
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__BuildIndex
            return @material_lookup_index if @material_lookup_index            # <-- Return cached index

            library_data = @material_library_data
            unless library_data && library_data[MATERIALS_ROOT_KEY]
                Na__Log__Warn "    [MaterialLookup] No library data to index"
                return {}
            end

            index   = {}
            library = library_data[MATERIALS_ROOT_KEY]

            library.each do |_series_key, series|
                next unless series.is_a?(Hash)

                series.each do |_material_key, config|
                    next unless config.is_a?(Hash)
                    next if config["IsDefault"]                               # <-- Skip default fallback entry

                    sketchup_name = config["SketchUpName"]
                    next unless sketchup_name && !sketchup_name.empty?

                    index[sketchup_name] = config                             # <-- Index by SketchUpName
                end
            end

            @material_lookup_index = index                                    # <-- Cache the built index
            Na__Log__Puts "    [MaterialLookup] Index built: #{index.size} indexed materials"
            index
        end
        # ---------------------------------------------------------------

    # endregion -------------------------------------------------------------------


    # -----------------------------------------------------------------------------
    # REGION | Lookup Functions
    # -----------------------------------------------------------------------------

        # HELPER FUNCTION | Check If Material Name Is Indexed
        # ---------------------------------------------------------------
        # Returns true if the name matches the MAT{NNN}__ pattern.
        # Does NOT require the library to be loaded (regex-only check).
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__IsIndexedMaterial?(material_name)
            return false unless material_name.is_a?(String)
            INDEXED_MATERIAL_REGEX.match?(material_name)
        end
        # ---------------------------------------------------------------


        # HELPER FUNCTION | Check If Material Name Is Exempt
        # ---------------------------------------------------------------
        # Returns true if the name matches the MAT000E__ prefix.
        # Exempt materials always export (every mode, including
        # :no_materials) with SketchUp colour + texture, but do NOT
        # receive PBR enrichment from the library / DataLib SSOT.
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__IsExemptMaterial?(material_name)
            return false unless material_name.is_a?(String)
            EXEMPT_MATERIAL_REGEX.match?(material_name)
        end
        # ---------------------------------------------------------------


        # HELPER FUNCTION | Resolve Canonical SSOT Material Name
        # ---------------------------------------------------------------
        # SketchUp appends a trailing integer (e.g. MAT101__Glass__ClearDefault1,
        # MAT617__Metal__Ironmongery__SatinChrome1) whenever an imported component
        # carries an SSOT material whose SketchUp 2026 PBR flags, colour, opacity,
        # or attribute dictionaries differ from an existing model material of the
        # same name. Exact SSOT matches always win; only when the exact name is
        # absent from @material_lookup_index do we strip trailing digits and
        # resolve to that base name if the SSOT holds it.
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__ResolveCanonicalName(material_name)
            return nil unless material_name.is_a?(String) && !material_name.empty?
            return material_name unless @material_lookup_index
            return material_name if @material_lookup_index.key?(material_name)

            if INDEXED_MATERIAL_REGEX.match?(material_name)
                stripped = material_name.sub(/\d+\z/, '')
                if stripped != material_name && @material_lookup_index.key?(stripped)
                    return stripped
                end
            end

            material_name
        end
        # ---------------------------------------------------------------


        # HELPER FUNCTION | Check If Material Is Water
        # ---------------------------------------------------------------
        # True for a MAT###__Water__ name (regex only, so it works in
        # :no_materials, where the library is not loaded), or for an
        # indexed name whose library entry carries a WaterSurface block.
        # Water exports in every mode: a hot tub or a pool keeps its water
        # in a whitecard export (SSOT 1.10.0, meta.waterNote).
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__IsWaterMaterial?(material_name)
            return false unless material_name.is_a?(String)
            return true if WATER_MATERIAL_REGEX.match?(material_name)
            return false unless INDEXED_MATERIAL_REGEX.match?(material_name) && @material_lookup_index
            canonical = self.Na__MaterialLookup__ResolveCanonicalName(material_name)
            config = @material_lookup_index[canonical]
            config.is_a?(Hash) && config["WaterSurface"].is_a?(Hash)
        end
        # ---------------------------------------------------------------


        # HELPER FUNCTION | Check If Material Exists in Library Index
        # ---------------------------------------------------------------
        # Returns true if the material name (or its suffix-normalised
        # canonical SSOT name) exists as a key in the built lookup index.
        # Requires BuildIndex to have been called.
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__InLibrary?(material_name)
            return false unless @material_lookup_index
            canonical = self.Na__MaterialLookup__ResolveCanonicalName(material_name)
            !canonical.nil? && @material_lookup_index.key?(canonical)         # <-- O(1) hash key check
        end
        # ---------------------------------------------------------------


        # FUNCTION | Get Config for a Material by SketchUpName
        # ---------------------------------------------------------------
        # Returns the full config hash for the material (resolving
        # SketchUp auto-duplicate trailing digits when an exact match is
        # absent), or nil if not found. Requires BuildIndex to have been
        # called.
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__GetConfig(material_name)
            return nil unless @material_lookup_index
            canonical = self.Na__MaterialLookup__ResolveCanonicalName(material_name)
            return nil unless canonical
            @material_lookup_index[canonical]                                 # <-- O(1) hash lookup
        end
        # ---------------------------------------------------------------

    # endregion -------------------------------------------------------------------


    # -----------------------------------------------------------------------------
    # REGION | glTF Material Enrichment
    # -----------------------------------------------------------------------------

        # FUNCTION | Enrich a glTF Material Hash with PBR Values
        # ---------------------------------------------------------------
        # Takes an existing glTF material hash and patches it with PBR
        # values from the library config. This injects opacity, metallic,
        # roughness, doubleSided, etc. into the GLB so downstream
        # renderers have correct PBR metadata embedded in the file.
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__EnrichGltfMaterial(gltf_material, config)
            return gltf_material unless config.is_a?(Hash)

            pbr = gltf_material["pbrMetallicRoughness"] ||= {}

            # PBR SCALAR VALUES
            if config.key?("PbrMetallic")
                pbr["metallicFactor"] = config["PbrMetallic"].to_f            # <-- Metallic factor
            end

            if config.key?("PbrRoughness")
                pbr["roughnessFactor"] = config["PbrRoughness"].to_f          # <-- Roughness factor
            end

            # OPACITY / TRANSPARENCY
            if config.key?("Opacity") && config["Opacity"].to_f < 1.0
                rgba = pbr["baseColorFactor"] || [0.8, 0.8, 0.8, 1.0]
                rgba[3] = config["Opacity"].to_f                              # <-- Set alpha channel
                pbr["baseColorFactor"] = rgba
                gltf_material["alphaMode"] = "BLEND"                          # <-- Enable alpha blending
            end

            # BASE COLOUR OVERRIDE FROM LIBRARY
            if config.key?("BaseColor")
                rgb = Na__MaterialLookup__ParseRgbString(config["BaseColor"])
                if rgb
                    alpha = (config.key?("Opacity")) ? config["Opacity"].to_f : 1.0
                    pbr["baseColorFactor"] = [rgb[0], rgb[1], rgb[2], alpha]  # <-- Override base colour
                end
            end

            # DOUBLE-SIDED RENDERING
            if config.key?("IsDoubleSided")
                gltf_material["doubleSided"] = (config["IsDoubleSided"] == true)
            end

            # EMISSIVE FACTOR
            if config.key?("EmissiveFactor")
                emissive_rgb = Na__MaterialLookup__ParseRgbString(config["EmissiveFactor"])
                if emissive_rgb
                    gltf_material["emissiveFactor"] = emissive_rgb            # <-- Set emissive colour
                end
            end

            gltf_material
        end
        # ---------------------------------------------------------------


        # HELPER FUNCTION | Parse RGB String to Float Array
        # ---------------------------------------------------------------
        # Accepts "rgb(R, G, B)" format and returns [r, g, b] with
        # values normalised to 0.0-1.0. Returns nil if parsing fails.
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__ParseRgbString(rgb_string)
            return nil unless rgb_string.is_a?(String)

            match = rgb_string.match(/rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)/)
            return nil unless match

            [
                match[1].to_f / 255.0,                                        # <-- R normalised
                match[2].to_f / 255.0,                                        # <-- G normalised
                match[3].to_f / 255.0                                         # <-- B normalised
            ]
        end
        # ---------------------------------------------------------------

    # endregion -------------------------------------------------------------------


    # -----------------------------------------------------------------------------
    # REGION | Cache Management
    # -----------------------------------------------------------------------------

        # FUNCTION | Clear All Cached Library Data
        # ---------------------------------------------------------------
        def self.Na__MaterialLookup__ClearCache
            @material_library_data  = nil
            @material_lookup_index  = nil
            Na__Log__Puts "    [MaterialLookup] Cache cleared"
        end
        # ---------------------------------------------------------------

    # endregion -------------------------------------------------------------------

    end  # module GlbBuilderUtility
end  # module TrueVision3D
