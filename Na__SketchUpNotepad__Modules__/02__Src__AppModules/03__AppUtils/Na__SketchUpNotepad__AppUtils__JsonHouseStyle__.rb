# =============================================================================
# NA SKETCHUP NOTEPAD - APP UTILS - JSON HOUSE STYLE
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__AppUtils__JsonHouseStyle__.rb
# NAMESPACE  : Na__SketchUpNotepad::Na__JsonHouseStyle
# MODULE     : Na__JsonHouseStyle (module functions)
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : The ONE writer of Adam's columnified house JSON in the Notepad:
#              the Capture Camera block and the user word list both use it
# CREATED    : 10-Dec-2026 (Notepad 1.0.1)
#
# DESCRIPTION:
# - Adam's own statement of the style (ValeVision3D__Api__UserConfig__.py):
#   "four-space indents, the keys of each object padded so their colons line
#   up, a blank line between the top-level blocks".
# - SCALAR LISTS (numbers, strings, booleans, null): inline on one line
#   ([x, y, z], the camera's vectors) or one item per line (ValeVision's
#   dump_house_style rule, for word lists). Lists holding objects or lists
#   are always one item per line.
# - ROOT KEYS: padded to one colon column (default, the camera block), or
#   hugging their colon ("key": value) as dump_house_style writes them.
# - Output always parses with JSON.parse; strings are escaped by to_json.
#
# =============================================================================

require 'json'

module Na__SketchUpNotepad
    module Na__JsonHouseStyle

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_INDENT        = 4                                           unless defined?(NA_INDENT)
        NA_SCALAR_LISTS  = %i[inline one_per_line].freeze              unless defined?(NA_SCALAR_LISTS)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Write a Value in the House Layout
        # ------------------------------------------------------------
        # @param value          [Hash, Array, String, Numeric, true, false, nil]
        # @param scalar_lists   [Symbol] :inline (default) or :one_per_line
        # @param pad_root_keys  [Boolean] true (default): root colons line up;
        #                       false: root keys hug their colon
        # @param root_blank_lines [Boolean] true (default): a blank line between root blocks
        # @return [String] JSON text, no trailing newline
        def self.Na__Json__Dump(value, scalar_lists: :inline, pad_root_keys: true, root_blank_lines: true)
            raise ArgumentError, "scalar_lists must be one of #{NA_SCALAR_LISTS.inspect}" unless NA_SCALAR_LISTS.include?(scalar_lists)

            options = { scalar_lists: scalar_lists, pad_root_keys: pad_root_keys, root_blank_lines: root_blank_lines }
            self.na_write(value, 0, options)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Private Helpers
# -----------------------------------------------------------------------------

        def self.na_write(value, depth, options)
            case value
            when Hash  then self.na_write_hash(value, depth, options)
            when Array then self.na_write_array(value, depth, options)
            else value.to_json
            end
        end

        def self.na_write_hash(hash, depth, options)
            return '{}' if hash.empty?

            pad   = ' ' * (NA_INDENT * depth)
            inner = ' ' * (NA_INDENT * (depth + 1))
            root  = depth.zero?
            keys  = hash.keys.map { |key| key.to_s.to_json }
            width = (root && !options[:pad_root_keys]) ? 0 : keys.map(&:length).max
            sep   = (root && options[:root_blank_lines]) ? ",\n\n" : ",\n"
            lines = hash.values.each_with_index.map do |item, index|
                key = keys[index]
                head = width.zero? ? "#{key}:" : "#{key.ljust(width)} :"
                "#{inner}#{head} #{self.na_write(item, depth + 1, options)}"
            end
            "{\n#{lines.join(sep)}\n#{pad}}"
        end

        def self.na_write_array(array, depth, options)
            return '[]' if array.empty?

            scalars = array.all? { |item| !item.is_a?(Hash) && !item.is_a?(Array) }
            return "[#{array.map(&:to_json).join(', ')}]" if scalars && options[:scalar_lists] == :inline

            pad   = ' ' * (NA_INDENT * depth)
            inner = ' ' * (NA_INDENT * (depth + 1))
            "[\n#{array.map { |item| "#{inner}#{self.na_write(item, depth + 1, options)}" }.join(",\n")}\n#{pad}]"
        end

# endregion -------------------------------------------------------------------

    end # module Na__JsonHouseStyle
end # module Na__SketchUpNotepad

# =============================================================================
# END OF FILE
# =============================================================================
