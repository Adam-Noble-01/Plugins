# =============================================================================
# TRUEVISION3D - GLB BUILDER UTILITY - MATERIAL HANDLING MODULE
# =============================================================================
#
# FILE       : Na__TrueVision__GlbBuilder__EngineCore__MaterialHandling__.rb
# NAMESPACE  : TrueVision3D::GlbBuilderUtility
# MODULE     : Material Handling
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Material processing for GLB export with 3 export modes
# CREATED    : 2025
#
# DESCRIPTION:
# - Supports three material export modes controlled via the UI:
#   :no_materials   - Sanitised whitecard export; MAT000E__ exempt materials
#                     still export with colour + embedded texture, and so
#                     does water (MAT###__Water__ / SSOT WaterSurface)
#   :all_materials  - All SketchUp materials exported with PBR enrichment
#   :indexed_only   - Only standard indexed materials (MAT___) and exempt
#                     materials (MAT000E__) exported
# - MAT000E__ ("Material Exempt") always writes to the GLB in every mode —
#   colour + opacity + texture, no DataLib / SSOT PBR enrichment.
# - Non-indexed materials (MAT000E__ exempt, plus everything in
#   :all_materials mode) carry the SketchUp Materials tray Opacity slider
#   into the glTF as baseColorFactor alpha + alphaMode BLEND.
# - Integrates with MaterialLookupSystem for PBR enrichment of indexed
#   materials, injecting opacity, metallic, roughness, and doubleSided
#   directly into the glTF material entries.
# - Integrates with TextureHandling to embed texture images in GLB binary.
#
# -----------------------------------------------------------------------------
#
# DEVELOPMENT LOG:
# 01-Dec-2026 - Version 3.2.2 (GLB Builder 2.16.4)
# - Unenriched embedded texture baseColorFactor RGB pin: SketchUp automatically
#   sets material.color to a texture's average RGB while TextureHandling already
#   writes colorized PNG bytes via texture.write(path, true). Multiplying both
#   in glTF darkened #FFFFFF whitecard backgrounds on MAT000E__ bespoke pattern
#   textures in MaxEngine and TrueVision 3D. When baseColorTexture is embedded
#   on an unenriched material, RGB is now pinned to [1.0, 1.0, 1.0] (preserving
#   [3] SketchUp opacity alpha).
#
# 30-Nov-2026 - Version 3.2.1 (GLB Builder 2.16.3)
# - SketchUp duplicate material suffix normalisation and uncatalogued opacity
#   safeguard: when an indexed MAT###__ material carries a SketchUp import
#   duplicate suffix (e.g. MAT101__Glass__ClearDefault1) whose base name exists
#   in the SSOT, gltf_material["name"] is normalised to the canonical SSOT name
#   and enriched from the SSOT config. If an indexed material still has no SSOT
#   entry (!enriched, e.g. an unpushed local SSOT material or legacy code) and
#   its SketchUp alpha < 1.0, SketchUp opacity now passes through as
#   alphaMode BLEND + doubleSided instead of baking opaque alpha 1.0.
#
# 17-Nov-2026 - Version 3.2.0 (GLB Builder 2.16.0)
# - WATER exports in every mode, :no_materials (whitecard) included, so the
#   water in a hot tub or a pool reaches TrueVision whatever the export. It is
#   a MAT###__Water__ name or an SSOT entry with WaterSurface (MAT150). It is
#   enriched from the SSOT in every mode; when the SSOT this export read has
#   no entry for it, the SketchUp material's own opacity passes through
#   instead. extras.Na__WaterSurface carries its ripple settings into the
#   GLB, so TrueVision knows it for water before the SSOT is pushed.
#
# 21-Aug-2026 - Version 3.1.1
# - SketchUp opacity passthrough for non-indexed materials: MAT000E__ exempt
#   materials now export their tray Opacity as baseColorFactor alpha with
#   alphaMode BLEND + doubleSided, so glazing (e.g. MAT000E__Glass__Balcony)
#   reads as see-through downstream in ValeVision3D PureEngine. Indexed
#   MAT###__ alpha still comes from the SSOT library, unchanged.
#
# 16-Jul-2026 - Version 3.1.0
# - MAT000E__ exempt materials now export in :no_materials mode as well
#   (colour + texture embed). Whitecard Cloud Sync and TrueVision whitecard
#   exports can carry one-off fake-detail textures without switching mode.
#
# 2025 - Version 1.0.0
# - Initial debug-safe implementation with texture export disabled.
#
# 23-Feb-2026 - Version 2.0.0
# - Added three export modes: no_materials, all_materials, indexed_only.
# - Integrated MaterialLookupSystem for PBR enrichment of indexed materials.
# - Added IsDoubleSided support for glTF doubleSided flag.
#
# 12-Mar-2026 - Version 3.0.0
# - Integrated TextureHandling for PNG texture embedding in GLB binary.
# - Added bin_buffer parameter to EnsureMaterialRegistered and callers.
# - Added MAT000E__ exempt prefix support in indexed_only mode.
# - Face-only material resolution (no group/component inheritance).
#
# =============================================================================

module TrueVision3D
    module GlbBuilderUtility

    # -----------------------------------------------------------------------------
    # REGION | Module State
    # -----------------------------------------------------------------------------

        @material_map  = {}
        @export_mode   = :no_materials

    # endregion -------------------------------------------------------------------


    # -----------------------------------------------------------------------------
    # REGION | Export Mode Control
    # -----------------------------------------------------------------------------

        # FUNCTION | Set Material Export Mode
        # ---------------------------------------------------------------
        def self.Na__MaterialEngine__SetExportMode(mode)
            valid_modes = [:no_materials, :all_materials, :indexed_only]
            unless valid_modes.include?(mode)
                Na__Log__Warn "    [MaterialEngine] Invalid export mode: #{mode}, defaulting to :no_materials"
                mode = :no_materials
            end
            @export_mode = mode
            Na__Log__Puts "    [MaterialEngine] Export mode set to: #{mode}"
        end
        # ---------------------------------------------------------------


        # FUNCTION | Get Current Material Export Mode
        # ---------------------------------------------------------------
        def self.Na__MaterialEngine__GetExportMode
            @export_mode
        end
        # ---------------------------------------------------------------

    # endregion -------------------------------------------------------------------


    # -----------------------------------------------------------------------------
    # REGION | Material Processing
    # -----------------------------------------------------------------------------

        # FUNCTION | Ensure Single Material Is Registered for Export
        # ---------------------------------------------------------------
        # Registers a SketchUp material into gltf["materials"] according
        # to the current export mode. Reuses @material_map if already
        # registered. Applies MaterialLookup enrichment for indexed
        # materials and embeds textures via TextureEngine when present.
        #
        # @param material   [Sketchup::Material|nil]
        # @param gltf       [Hash]    glTF JSON structure
        # @param bin_buffer  [String]  Binary buffer for texture embedding (ASCII-8BIT)
        # @return           [Integer]  glTF material index (0 = default fallback)
        # ---------------------------------------------------------------
        def self.Na__MaterialEngine__EnsureMaterialRegistered(material, gltf, bin_buffer = nil)
            return 0 unless material

            @material_map ||= {}
            return @material_map[material] if @material_map.key?(material)

            material_name = material.respond_to?(:display_name) ? material.display_name : ""
            is_indexed    = self.Na__MaterialLookup__IsIndexedMaterial?(material_name)
            is_exempt     = self.Na__MaterialLookup__IsExemptMaterial?(material_name)
            is_water      = self.Na__MaterialLookup__IsWaterMaterial?(material_name)

            # MODE GATES | MAT000E__ exempt materials and water always pass (every mode).
            # :no_materials  -> whitecard unless exempt or water
            # :indexed_only  -> indexed + exempt only
            # :all_materials -> everything
            if @export_mode == :no_materials
                return 0 unless is_exempt || is_water
            elsif @export_mode == :indexed_only
                return 0 unless is_indexed || is_exempt
            end

            rgba = if material.respond_to?(:color) && material.color
                c = material.color
                [c.red.to_f / 255.0, c.green.to_f / 255.0, c.blue.to_f / 255.0, 1.0]
            else
                [0.8, 0.8, 0.8, 1.0]
            end

            gltf_material = {
                "name" => material_name,
                "pbrMetallicRoughness" => {
                    "baseColorFactor" => rgba,
                    "metallicFactor"  => 0.0,
                    "roughnessFactor" => 1.0
                }
            }

            # Enrich indexed materials with PBR metadata (not exempt materials).
            # Water is enriched in every mode, whitecard included.
            # SketchUp auto-duplicate suffixes (e.g. MAT101__Glass__ClearDefault1)
            # are normalised back to their canonical SSOT name when that base name
            # exists in the library index, so both the GLB and TrueVision's downstream
            # overrides recognise the material cleanly.
            enriched     = false
            water_config = nil
            if is_indexed && (@export_mode == :indexed_only || @export_mode == :all_materials || is_water)
                library_data = self.Na__MaterialLookup__FetchLibrary
                if library_data
                    self.Na__MaterialLookup__BuildIndex
                    canonical_name = self.Na__MaterialLookup__ResolveCanonicalName(material_name)
                    if canonical_name && canonical_name != material_name
                        gltf_material["name"] = canonical_name
                        Na__Log__Puts "    [MaterialEngine] Normalised SketchUp duplicate: #{material_name} -> #{canonical_name}"
                    end
                    config = self.Na__MaterialLookup__GetConfig(canonical_name || material_name)
                    if config
                        self.Na__MaterialLookup__EnrichGltfMaterial(gltf_material, config)
                        enriched     = true
                        water_config = config["WaterSurface"] if config["WaterSurface"].is_a?(Hash)
                        Na__Log__Puts "    [MaterialEngine] Enriched: #{gltf_material['name']}"
                    end
                end
            end

            # WATER SURFACE | Its ripple settings travel with the GLB, from the SSOT
            # entry or the MAT150 defaults, so TrueVision draws it as water even
            # where its own copy of the SSOT has no entry for this name yet.
            if is_water
                gltf_material["extras"] = (gltf_material["extras"] || {}).merge(
                    "Na__WaterSurface" => (water_config || WATER_SURFACE_DEFAULTS).to_h
                )
                Na__Log__Puts "    [MaterialEngine] Water material exported: #{gltf_material['name']} (enriched=#{enriched})"
            end

            # SKETCHUP OPACITY PASSTHROUGH | MAT000E__ exempt materials, plain
            # materials in :all_materials mode, and any indexed MAT###__ material
            # that was NOT found in the fetched SSOT (!enriched — e.g. an unpushed
            # local material or legacy name) carry SketchUp's own tray Opacity as
            # baseColorFactor alpha + alphaMode BLEND + doubleSided, instead of
            # silently baking an opaque alpha 1.0 block. Enriched SSOT materials
            # are excluded so EnrichGltfMaterial remains the single source of truth.
            if !is_indexed || !enriched                                       # <-- Enriched SSOT entries keep SSOT alpha; all others preserve SU opacity
                su_alpha = self.Na__MaterialEngine__ResolveSketchUpAlpha(material)
                if su_alpha < 1.0
                    gltf_material["pbrMetallicRoughness"]["baseColorFactor"][3] = su_alpha  # <-- Alpha channel carries SU opacity
                    gltf_material["alphaMode"]   = "BLEND"                    # <-- Downstream viewers blend instead of writing opaque
                    gltf_material["doubleSided"] = true                       # <-- Glazing must read from both sides
                    Na__Log__Puts "    [MaterialEngine] Opacity passthrough: #{gltf_material['name']} alpha=#{su_alpha.round(3)}"
                end
            end

            # Embed texture when material has a valid texture and bin_buffer is available.
            if bin_buffer && material.respond_to?(:texture) && material.texture && material.texture.valid?
                if respond_to?(:Na__TextureEngine__ExtractAndEmbedTexture)
                    texture_index = self.Na__TextureEngine__ExtractAndEmbedTexture(material, gltf, bin_buffer)
                    if texture_index
                        gltf_material["pbrMetallicRoughness"]["baseColorTexture"] = {
                            "index"    => texture_index,
                            "texCoord" => 0
                        }
                        # SketchUp auto-sets material.color to the texture's average RGB while
                        # TextureHandling exports colorized PNG bytes via texture.write(path, true).
                        # Pin unenriched RGB to [1.0, 1.0, 1.0] so MAT000E__ #FFFFFF backgrounds
                        # are not tinted grey by glTF baseColorFactor * baseColorTexture multiplication.
                        unless enriched
                            bcf = gltf_material["pbrMetallicRoughness"]["baseColorFactor"]
                            bcf[0] = 1.0
                            bcf[1] = 1.0
                            bcf[2] = 1.0
                        end
                    end
                end
            end

            material_index = gltf["materials"].length
            gltf["materials"] << gltf_material
            @material_map[material] = material_index

            if is_exempt
                Na__Log__Puts "    [MaterialEngine] Exempt material exported: #{material_name}"
            end

            material_index
        end
        # ---------------------------------------------------------------


        # HELPER FUNCTION | Resolve SketchUp Material Alpha as 0.0 - 1.0
        # ---------------------------------------------------------------
        # Sketchup::Material#alpha reports 0.0 - 1.0 and is the value driven
        # by the Materials tray Opacity slider (Opacity 50 -> alpha 0.5).
        # Falls back to the colour's 0 - 255 alpha channel, then to opaque.
        #
        # @param material [Sketchup::Material|nil]
        # @return         [Float] clamped 0.0 (invisible) - 1.0 (opaque)
        # ---------------------------------------------------------------
        def self.Na__MaterialEngine__ResolveSketchUpAlpha(material)
            return 1.0 unless material

            alpha = if material.respond_to?(:alpha)
                material.alpha.to_f                                       # <-- 0.0 - 1.0 (Materials tray Opacity slider)
            elsif material.respond_to?(:color) && material.color && material.color.respond_to?(:alpha)
                material.color.alpha.to_f / 255.0                         # <-- 0 - 255 colour channel fallback
            else
                1.0                                                       # <-- No alpha surface available; treat as opaque
            end

            alpha = 0.0 if alpha < 0.0                                    # <-- Clamp low
            alpha = 1.0 if alpha > 1.0                                    # <-- Clamp high
            alpha
        end
        # ---------------------------------------------------------------


        # FUNCTION | Prepare Materials for GLB Export
        # ---------------------------------------------------------------
        # Builds the glTF materials array based on the current export
        # mode. Always provides a default whitecard material at index 0.
        # Resets TextureEngine state for a clean export run.
        #
        # Modes:
        #   :no_materials  - Whitecard default; MAT000E__ exempt still exported
        #   :all_materials - All unique materials exported, indexed ones enriched
        #   :indexed_only  - Only indexed/exempt materials exported, others default
        # ---------------------------------------------------------------
        def self.Na__MaterialEngine__PrepareMaterialsForExport(face_groups, gltf, binary_buffer)
            @material_map ||= {}
            @material_map.clear

            if respond_to?(:Na__TextureEngine__ResetState)
                self.Na__TextureEngine__ResetState
            end

            gltf["materials"] << {
                "name" => "Default",
                "pbrMetallicRoughness" => {
                    "baseColorFactor" => [0.8, 0.8, 0.8, 1.0],
                    "metallicFactor"  => 0.0,
                    "roughnessFactor" => 1.0
                }
            }

            unique_materials = []
            face_groups.each_value do |group_data|
                material = group_data[:material]
                next unless material
                unique_materials << material unless unique_materials.include?(material)
            end

            if @export_mode == :indexed_only || @export_mode == :all_materials
                library_data = self.Na__MaterialLookup__FetchLibrary
                if library_data
                    self.Na__MaterialLookup__BuildIndex
                end
            end

            # Register materials allowed by the current mode. EnsureMaterialRegistered
            # is the single gate — in :no_materials only MAT000E__ exempt pass.
            unique_materials.each do |material|
                self.Na__MaterialEngine__EnsureMaterialRegistered(material, gltf, binary_buffer)
            end

            mode_label = case @export_mode
                         when :indexed_only then "indexed-only"
                         when :all_materials then "all-materials"
                         else "no-materials (whitecard + MAT000E__ exempt)"
                         end
            Na__Log__Puts "    [MaterialEngine] #{mode_label} mode: #{@material_map.length} material(s) exported"
            true
        end
        # ---------------------------------------------------------------

    # endregion -------------------------------------------------------------------


    # -----------------------------------------------------------------------------
    # REGION | Material Index Resolution
    # -----------------------------------------------------------------------------

        # FUNCTION | Resolve Material Index for Group Data
        # ---------------------------------------------------------------
        # Returns the glTF material index for a face group's material.
        # Returns 0 (default whitecard) if the material was not exported
        # (including non-exempt materials under :no_materials). When gltf
        # and bin_buffer are provided, registers on demand so all mesh
        # export paths use the same mode + MAT000E__ exempt rules.
        # ---------------------------------------------------------------
        def self.Na__MaterialEngine__ResolveMaterialIndexForGroup(group_data, gltf = nil, bin_buffer = nil)
            material = group_data[:material]
            return 0 unless material
            if gltf
                return self.Na__MaterialEngine__EnsureMaterialRegistered(material, gltf, bin_buffer)
            end
            return 0 unless @material_map && @material_map.has_key?(material)
            @material_map[material]
        end
        # ---------------------------------------------------------------

    # endregion -------------------------------------------------------------------

    end  # module GlbBuilderUtility
end  # module TrueVision3D
