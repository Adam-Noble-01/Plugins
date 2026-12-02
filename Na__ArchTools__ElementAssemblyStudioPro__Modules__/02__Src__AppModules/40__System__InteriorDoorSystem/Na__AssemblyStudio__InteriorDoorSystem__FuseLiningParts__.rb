# =============================================================================
# ELEMENT ASSEMBLY STUDIO PRO - INTERIOR DOOR SYSTEM - FUSE LINING PARTS
# =============================================================================
#
# FILE       : Na__AssemblyStudio__InteriorDoorSystem__FuseLiningParts__.rb
# NAMESPACE  : Na__AssemblyStudio::Na__InteriorDoorSystem
# MODULE     : Na__FuseLiningParts
# AUTHOR     : Noble Architecture
# PURPOSE    : Optional post-processing fusion of the three lining sections
#              into a single upside-down U-shaped solid using outer_shell.
# CREATED    : 01-May-2026
#
# DESCRIPTION:
# - Takes the lining container group produced by Na__GeometryBuilders.na_build_lining
#   and fuses the three child groups (Jamb_L, Head, Jamb_R) into a single
#   "Na__Lining__Fused" group using sequential outer_shell.
# - Architraves are NOT fused: they are produced as single Follow-Me solids
#   by Na__ArchitraveBuilder and have no jointing requirement.
# - Returns a result hash so the caller can log fused/failed/skipped counts.
#
# NAMING CONVENTION:
# - All custom identifiers use Na__ or na_ prefix.
#
# =============================================================================

require 'sketchup.rb'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__DebugTools__'
require_relative '../03__AppUtils/Na__AssemblyStudio__AppUtils__TagManager__'

module Na__AssemblyStudio
module Na__InteriorDoorSystem
    module Na__FuseLiningParts

# -----------------------------------------------------------------------------
# REGION | Module References
# -----------------------------------------------------------------------------

        DebugTools = Na__AssemblyStudio::Na__AppUtils::Na__DebugTools
        TagManager = Na__AssemblyStudio::Na__AppUtils::Na__TagManager

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module Constants
# -----------------------------------------------------------------------------

        # Ordered adjacency chain so every sequential outer_shell step shares a
        # full positive-area face with the accumulator (both 3-piece hinged
        # linings and 6-piece split-jamb pocket door linings).
        NA_LINING_FUSION_ORDER = [
            "Na__Lining__Jamb_L",
            "Na__Lining__Jamb_R",
            "Na__Lining__Head",
            "Na__Lining__Head_Front",
            "Na__Lining__Head_TrackBridge",
            "Na__Lining__Head_Back",
            "Na__Lining__PocketJamb_Front",
            "Na__Lining__PocketJamb_Back"
        ].freeze

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Fuse the Three Lining Sections into a Single Solid
        # ------------------------------------------------------------
        # Walks the lining container group's children, collects all
        # groups whose name begins with "Na__Lining__Jamb_" or
        # "Na__Lining__Head", and runs sequential outer_shell on them.
        #
        # @param lining_container [Sketchup::Group] Group returned by GeometryBuilders.na_build_lining
        # @return [Hash] { :fused => Integer, :failed => Integer, :skipped => Integer }
        def self.na_fuse_lining_parts(lining_container)
            result = { :fused => 0, :failed => 0, :skipped => 0 }

            return result unless lining_container && lining_container.valid?

            sections = na_collect_lining_section_groups(lining_container.entities)
            if sections.length < 2
                DebugTools.na_debug_warn("Lining: fewer than 2 sections, skipping fusion")
                result[:skipped] += sections.length
                return result
            end

            DebugTools.na_debug_geometry("Lining: fusing #{sections.length} sections")

            fused = na_sequential_outer_shell(sections, "Na__Lining__Fused")
            if fused
                result[:fused] += 1
                DebugTools.na_debug_success("Lining fused into: #{fused.name}")
            else
                result[:failed] += 1
                DebugTools.na_debug_error("Lining fusion failed")
            end

            result
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Internal Helpers
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Collect Lining Section Groups in Adjacency Order
        # ------------------------------------------------------------
        # @param entities [Sketchup::Entities] Lining container entities
        # @return [Array<Sketchup::Group>] Groups ordered so sequential outer_shell touches face-to-face
        def self.na_collect_lining_section_groups(entities)
            by_name = {}
            entities.grep(Sketchup::Group).each do |group|
                by_name[group.name] = group if NA_LINING_FUSION_ORDER.include?(group.name)
            end

            # Classic 3-piece hinged lining: keep Jamb_L -> Head -> Jamb_R so
            # Head always bridges both jambs in order.
            if by_name.key?("Na__Lining__Head")
                return ["Na__Lining__Jamb_L", "Na__Lining__Head", "Na__Lining__Jamb_R"].filter_map { |n| by_name[n] }
            end

            NA_LINING_FUSION_ORDER.filter_map { |n| by_name[n] }
        end
        private_class_method :na_collect_lining_section_groups
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Sequential Outer Shell
        # ------------------------------------------------------------
        # Mirrors the Window System's na_sequential_outer_shell
        # pattern: shifts the first group as accumulator and folds the
        # remaining groups in with outer_shell, naming the final result.
        #
        # @param groups [Array<Sketchup::Group>] (mutated by shift)
        # @param result_name [String]
        # @return [Sketchup::Group, nil]
        def self.na_sequential_outer_shell(groups, result_name)
            return nil if groups.nil? || groups.length < 2

            groups.each do |g|
                unless g.manifold?
                    DebugTools.na_debug_warn("Lining group '#{g.name}' is NOT manifold - outer_shell may fail")
                end
            end

            accumulator = groups.shift

            groups.each_with_index do |item, i|
                unless accumulator && accumulator.valid?
                    DebugTools.na_debug_error("Lining accumulator became invalid at step #{i}")
                    return nil
                end

                next unless item.valid?

                begin
                    new_result   = accumulator.outer_shell(item)
                    accumulator  = new_result if new_result
                rescue => e
                    DebugTools.na_debug_error("outer_shell error at lining step #{i + 1}: #{e.message}")
                    return nil
                end
            end

            return nil unless accumulator && accumulator.valid?
            accumulator.name = result_name
            TagManager.na_apply_tag_to_entity(accumulator, :door_lining) if defined?(TagManager)
            accumulator
        end
        private_class_method :na_sequential_outer_shell
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end # module Na__FuseLiningParts
end # module Na__InteriorDoorSystem
end # module Na__AssemblyStudio

# =============================================================================
# END OF FILE
# =============================================================================
