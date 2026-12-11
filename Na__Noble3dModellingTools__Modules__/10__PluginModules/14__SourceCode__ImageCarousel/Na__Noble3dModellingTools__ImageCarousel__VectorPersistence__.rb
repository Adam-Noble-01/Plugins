# =============================================================================
# NA NOBLE3D MODELLING TOOLS - IMAGE CAROUSEL - VECTOR PERSISTENCE
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__ImageCarousel__VectorPersistence__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__ImageCarousel__VectorPersistence
# PURPOSE    : Keep the Image Viewer's polygons (the Vector tool's filled,
#              see-through highlights) in the model, so they come back with it
# CREATED    : 11-Dec-2026
#
# DESIGN NOTES:
# - The markup's approach (MarkupPersistence), in a dictionary of its own: one
#   key per image, each holding that image's polygons as one versioned JSON
#   string:
#     { "schema":1, "name":"IMG_0001.jpg", "w":4032, "h":3024,
#       "polygons":[ { "k":"pg", "c":"#e15c3e", "a":0.25, "w":3.2, "p":[x, y, ...] } ] }
#   c is the colour, a the fill's opacity, w the edge width in image pixels and
#   p the corners in image pixels, origin at the image's top-left. w and h are
#   the image's own size, so a copy of it at another size can take them scaled.
# - An image is named by its path under the model's image folder (lower case,
#   forward slashes), the markup's key. A viewport capture is named by the
#   capture key helper's own key (contract 4.1), asked first when it is there.
# - The dialog sends an image's polygons after every change. They are checked
#   and held here (Queue); Flush writes everything held in one undo step, on
#   the markup's timer and when the dialog closes.
# - Forget removes an image's polygons without opening an operation of its own,
#   so the capture code can call it inside its own single undo step.
# - Nothing the dialog sends is trusted. An image with no polygons has no key,
#   and an empty dictionary is removed.
#
# =============================================================================

require 'json'

module Na__Noble3dModellingTools
    module Na__ImageCarousel__VectorPersistence

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_DICTIONARY_NAME = 'Na__Noble3dModellingTools__ImageCarousel__Vector'.freeze
        NA_STATE_SCHEMA    = 1
        NA_OPERATION_NAME  = 'Image Viewer: Polygons'.freeze

        NA_KIND            = 'pg'.freeze
        NA_DEFAULT_COLOUR  = '#e15c3e'.freeze
        NA_COLOUR_PATTERN  = /\A#[0-9a-f]{6}\z/i
        NA_DECIMALS        = 2

        NA_MAX_POLYGONS    = 2000        # per image
        NA_MIN_CORNERS     = 3
        NA_MAX_CORNERS     = 2000        # per polygon
        NA_MAX_ENTRY_BYTES = 2_000_000   # per image, serialised
        NA_MAX_DIMENSION   = 100_000     # image pixels
        NA_MAX_COORDINATE  = 1_000_000.0
        NA_MIN_OPACITY     = 0.05
        NA_DEFAULT_OPACITY = 0.25
        NA_MIN_WIDTH       = 0.01
        NA_MAX_WIDTH       = 5_000.0

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # The key an image's polygons are kept under. The capture key helper
        # (contract 4.1) is asked first; otherwise the markup's rule: the path
        # below the image folder, lower case, or the file name outside it.
        def self.Na__ImageCarousel__VectorPersistence__KeyForPath(path, root)
            helper = na_capture_key(path)
            return helper unless helper.nil?

            normal = na_normalise_path(path)
            return nil if normal.empty?

            base = na_normalise_path(root).chomp('/')
            relative = if !base.empty? && normal.downcase.start_with?("#{base.downcase}/")
                normal.sub(/\A#{Regexp.escape(base)}\//i, '')
            else
                File.basename(normal)
            end
            relative = relative.sub(%r{\A/+}, '')
            relative.empty? ? nil : relative.downcase
        end

        # Check one image's polygons as the dialog sent them (JSON text or a
        # Hash) and hold them for Flush. Returns { 'ok' => true, 'key', 'name',
        # 'polygons' } or { 'ok' => false, 'path', 'error' }.
        def self.Na__ImageCarousel__VectorPersistence__Queue(payload, root)
            path = nil
            data = payload.is_a?(String) ? JSON.parse(payload) : payload
            raise ArgumentError, 'the polygons were not sent as an object' unless data.is_a?(Hash)

            path = data['path'].to_s
            key  = Na__ImageCarousel__VectorPersistence__KeyForPath(path, root)
            raise ArgumentError, 'the polygons have no image path' if key.nil?

            entry = na_clean_entry(data, File.basename(na_normalise_path(path)))
            text  = nil
            unless entry['polygons'].empty?
                text = JSON.generate(entry)
                raise ArgumentError, "too many polygons to keep on one image (#{text.bytesize} bytes)" if text.bytesize > NA_MAX_ENTRY_BYTES
            end

            na_pending[key] = { 'text' => text, 'name' => entry['name'], 'polygons' => entry['polygons'].length }
            { 'ok' => true, 'key' => key, 'name' => entry['name'], 'polygons' => entry['polygons'].length }
        rescue JSON::ParserError, ArgumentError, TypeError => error
            puts "[Na__ImageCarousel] polygons not kept: #{error.message}"
            { 'ok' => false, 'path' => path, 'error' => error.message }
        end

        def self.Na__ImageCarousel__VectorPersistence__HasPending
            !na_pending.empty?
        end

        # Write everything held to the model in one undo step. Returns
        # { 'ok' => true, 'saved' => [ { 'key', 'name', 'polygons', 'bytes', 'written' } ] }
        # or { 'ok' => false, 'error' } with the polygons still held for another try.
        def self.Na__ImageCarousel__VectorPersistence__Flush(model)
            started = false   # abort only an operation this method opened
            pending = na_pending
            return { 'ok' => true, 'saved' => [] } if pending.empty?
            return { 'ok' => false, 'error' => 'no model is open', 'saved' => [] } if model.nil?

            batch   = pending.dup
            changes = batch.select { |key, item| na_differs?(model, key, item['text']) }
            unless changes.empty?
                model.start_operation(NA_OPERATION_NAME, true)
                started = true
                changes.each { |key, item| na_write(model, key, item['text']) }
                model.commit_operation
                started = false
            end

            batch.each { |key, item| pending.delete(key) if pending[key].equal?(item) }
            saved = batch.map do |key, item|
                { 'key' => key, 'name' => item['name'], 'polygons' => item['polygons'],
                  'bytes' => item['text'].to_s.bytesize, 'written' => changes.key?(key) }
            end
            { 'ok' => true, 'saved' => saved }
        rescue => error
            model.abort_operation if started
            puts "[Na__ImageCarousel] save polygons to model failed: #{error.class}: #{error.message}"
            { 'ok' => false, 'error' => error.message, 'saved' => [] }
        end

        # The model's polygons for a list of images, as { path => { 'w', 'h',
        # 'polygons' } } for the images that have any. Polygons still held (not
        # yet written) win over what the model holds.
        def self.Na__ImageCarousel__VectorPersistence__LoadForPaths(model, paths, root)
            found = {}
            dict  = model.nil? ? nil : model.attribute_dictionary(NA_DICTIONARY_NAME)

            Array(paths).each do |path|
                key = Na__ImageCarousel__VectorPersistence__KeyForPath(path, root)
                next if key.nil?

                held  = na_pending[key]
                text  = held ? held['text'] : (dict.nil? ? nil : dict[key])
                entry = na_read_entry(text)
                found[path.to_s] = entry if entry
            end
            found
        rescue => error
            puts "[Na__ImageCarousel] read polygons from model failed: #{error.class}: #{error.message}"
            {}
        end

        # An image is gone for good (a deleted capture, contract 4.5): its
        # polygons go from the model and from anything held. No operation is
        # opened here and nothing is rescued (board post 7): the caller's one
        # delete step aborts whole on a failure. The model is written first and
        # the held entry dropped after, so a failed delete loses no unsaved
        # polygons. Returns true when anything went, false for nothing to remove.
        def self.Na__ImageCarousel__VectorPersistence__Forget(model, key)
            key = na_normalise_path(key).downcase
            return false if key.empty?

            dict    = model.nil? ? nil : model.attribute_dictionary(NA_DICTIONARY_NAME)
            written = !dict.nil? && !dict[key].nil?
            na_write(model, key, nil) if written
            held = !na_pending.delete(key).nil?
            written || held
        end

        # A capture is duplicated (contract 4.8): its polygons are copied to the
        # new capture's key. The twin of Forget: no operation opened here and
        # nothing rescued, so the caller's one Duplicate step aborts whole on a
        # failure. Anything still held for the source is copied in preference
        # to the model's older entry, though the caller flushes first. The
        # source is left as it is. Returns true when anything was copied, false
        # when there was nothing to copy.
        def self.Na__ImageCarousel__VectorPersistence__Copy(model, from_key, to_key)
            from_key = na_normalise_path(from_key).downcase
            to_key   = na_normalise_path(to_key).downcase
            return false if model.nil? || from_key.empty? || to_key.empty? || from_key == to_key

            held = na_pending[from_key]
            text = if held
                       held['text']
                   else
                       dict = model.attribute_dictionary(NA_DICTIONARY_NAME)
                       dict.nil? ? nil : dict[from_key]
                   end
            return false if na_read_entry(text).nil?

            na_write(model, to_key, text)
            true
        end

        # Forget anything held (the tests start from nothing).
        def self.Na__ImageCarousel__VectorPersistence__DiscardPending
            na_pending.clear
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Dialog Glue (called from the DialogManager's NA-JOB blocks)
# -----------------------------------------------------------------------------

        # vector_save: check and hold. True when the caller should schedule the
        # flush; a payload that cannot be kept is reported to the dialog now.
        def self.Na__ImageCarousel__VectorPersistence__DialogSave(dialog, payload, root)
            result = Na__ImageCarousel__VectorPersistence__Queue(payload, root)
            return true if result['ok']

            na_notify(dialog, result)
            false
        rescue => error
            puts "[Na__ImageCarousel] vector_save error: #{error.class}: #{error.message}"
            false
        end

        # vector_load: the dialog sends a JSON list of image paths; the model's
        # polygons for them go back to Na__ImageViewer__OnVectorLoaded.
        def self.Na__ImageCarousel__VectorPersistence__DialogLoad(dialog, payload, model, root)
            paths = payload.is_a?(String) ? JSON.parse(payload) : payload
            paths = Array(paths).map(&:to_s).reject(&:empty?).first(10_000)
            map   = Na__ImageCarousel__VectorPersistence__LoadForPaths(model, paths, root)
            return map if dialog.nil?

            dialog.execute_script("window.Na__ImageViewer__OnVectorLoaded && window.Na__ImageViewer__OnVectorLoaded(#{map.to_json});")
            map
        rescue => error
            puts "[Na__ImageCarousel] vector_load error: #{error.class}: #{error.message}"
            {}
        end

        # Flush what is held and tell the dialog (when it is still there). Never
        # raises: a problem here must not stop the marks being written.
        def self.Na__ImageCarousel__VectorPersistence__FlushToDialog(dialog, model)
            return nil unless self.Na__ImageCarousel__VectorPersistence__HasPending

            result = Na__ImageCarousel__VectorPersistence__Flush(model)
            na_notify(dialog, result)
            result
        rescue => error
            puts "[Na__ImageCarousel] polygons flush error: #{error.class}: #{error.message}"
            nil
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Model Dictionary
# -----------------------------------------------------------------------------

        def self.na_pending
            @na_pending ||= {}
        end

        def self.na_notify(dialog, result)
            return unless dialog

            dialog.execute_script("window.Na__ImageViewer__VectorOnSaved && window.Na__ImageViewer__VectorOnSaved(#{result.to_json});")
        rescue => error
            puts "[Na__ImageCarousel] polygons notice skipped: #{error.class}: #{error.message}"
        end

        # The capture key helper's key for a path, when the helper is there and
        # knows it (contract 4.1). nil otherwise.
        def self.na_capture_key(path)
            helper = na_capture_helper
            return nil if helper.nil?

            key = helper.call(path.to_s)
            key.is_a?(String) && !key.strip.empty? ? key.strip.downcase : nil
        rescue => error
            puts "[Na__ImageCarousel] capture key helper failed: #{error.class}: #{error.message}"
            nil
        end

        # The capture store's frozen key helper (contract 4.1): 'capture:cap_<8 hex>'
        # for a capture's cache file or key, nil for a photo. nil when the store
        # is not loaded, so photos keep working without it.
        def self.na_capture_helper
            return nil unless defined?(Na__Noble3dModellingTools::Na__ImageCarousel__CaptureStore)

            store = Na__Noble3dModellingTools::Na__ImageCarousel__CaptureStore
            return nil unless store.respond_to?(:Na__ImageCarousel__CaptureStore__KeyForPath)

            store.method(:Na__ImageCarousel__CaptureStore__KeyForPath)
        end

        # Would writing text (nil: remove) change what the model holds?
        def self.na_differs?(model, key, text)
            if text.nil?
                dict = model.attribute_dictionary(NA_DICTIONARY_NAME)
                !dict.nil? && !dict[key].nil?
            else
                model.get_attribute(NA_DICTIONARY_NAME, key) != text
            end
        end

        def self.na_write(model, key, text)
            unless text.nil?
                model.set_attribute(NA_DICTIONARY_NAME, key, text)
                return
            end

            dict = model.attribute_dictionary(NA_DICTIONARY_NAME)
            return if dict.nil?

            dict.delete_key(key)
            dict = model.attribute_dictionary(NA_DICTIONARY_NAME)
            return unless dict && dict.length.zero?

            all = model.attribute_dictionaries
            all.delete(NA_DICTIONARY_NAME) unless all.nil?
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Checking What The Dialog Sends
# -----------------------------------------------------------------------------

        # An image's polygons, checked: raises ArgumentError for a payload that
        # is not polygons at all, and drops a single polygon that cannot be one.
        def self.na_clean_entry(data, name)
            raw = data['polygons']
            raise ArgumentError, 'the polygons are missing' unless raw.is_a?(Array)
            raise ArgumentError, "too many polygons on one image (#{raw.length})" if raw.length > NA_MAX_POLYGONS

            {
                'schema'   => NA_STATE_SCHEMA,
                'name'     => name,
                'w'        => na_dimension(data['w']),
                'h'        => na_dimension(data['h']),
                'polygons' => raw.map { |polygon| na_clean_polygon(polygon) }.compact
            }
        end

        def self.na_clean_polygon(raw)
            return nil unless raw.is_a?(Hash)
            return nil unless raw['k'].to_s == NA_KIND

            points = raw['p']
            return nil unless points.is_a?(Array) && points.length >= NA_MIN_CORNERS * 2 && points.length.even?
            raise ArgumentError, 'a polygon has too many corners' if points.length > NA_MAX_CORNERS * 2

            flat = points.map { |value| na_number(value, NA_MAX_COORDINATE) }
            return nil if flat.any?(&:nil?)

            colour  = raw['c'].to_s
            colour  = NA_DEFAULT_COLOUR unless colour.match?(NA_COLOUR_PATTERN)
            opacity = na_number(raw['a'], 1.0)
            opacity = NA_DEFAULT_OPACITY if opacity.nil? || opacity < NA_MIN_OPACITY
            width   = na_number(raw['w'], NA_MAX_WIDTH) || NA_MIN_WIDTH
            width   = NA_MIN_WIDTH if width < NA_MIN_WIDTH

            { 'k' => NA_KIND, 'c' => colour.downcase, 'a' => opacity, 'w' => width, 'p' => flat }
        end

        # A finite number within a limit, rounded; a whole one comes back as an
        # Integer so it serialises short. nil for anything else.
        def self.na_number(value, limit)
            return nil unless value.is_a?(Numeric)

            float = value.to_f
            return nil unless float.finite? && float.abs <= limit

            rounded = float.round(NA_DECIMALS)
            rounded == rounded.to_i ? rounded.to_i : rounded
        end

        def self.na_dimension(value)
            number = value.is_a?(Numeric) ? value.to_f : nil
            ok = number && number.finite? && number >= 1 && number <= NA_MAX_DIMENSION
            raise ArgumentError, 'the image size is missing or out of range' unless ok

            number.round
        end

        # A saved entry, read back: nil for text that is not one, or has no polygons.
        def self.na_read_entry(text)
            return nil unless text.is_a?(String) && !text.strip.empty?

            data = JSON.parse(text)
            return nil unless data.is_a?(Hash) && data['polygons'].is_a?(Array)
            return nil if data['schema'].to_i > NA_STATE_SCHEMA

            polygons = data['polygons'].first(NA_MAX_POLYGONS).map { |polygon| na_clean_polygon(polygon) }.compact
            return nil if polygons.empty?

            { 'w' => na_dimension(data['w']), 'h' => na_dimension(data['h']), 'polygons' => polygons }
        rescue JSON::ParserError, ArgumentError, TypeError
            nil
        end

        def self.na_normalise_path(path)
            path.to_s.strip.gsub('\\', '/')
        end

# endregion -------------------------------------------------------------------

    end # module Na__ImageCarousel__VectorPersistence
end # module Na__Noble3dModellingTools

# =============================================================================
# END OF FILE
# =============================================================================
