# =============================================================================
# NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - VIEWPORT CAPTURE STORE
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__ImageCarousel__CaptureStore__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__ImageCarousel__CaptureStore
# MODULE     : Na__ImageCarousel__CaptureStore
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : The Captures gallery's store: viewport captures kept in the
#              SketchUp model, with a quick cache copy of each on disk
# CREATED    : 11-Dec-2026
#
# DESCRIPTION:
# - Adam, 11-Dec-2026: "Add a new button for Capture Viewport & Markup. It
#   should use an identical cache system to the notepad add weve been working
#   on." This store mirrors the SketchUp Notepad's image store,
#   Na__SketchUpNotepad__Modules__\02__Src__AppModules\30__System__ImageStore\
#   Na__SketchUpNotepad__ImageStore__Main__.rb. It never calls it: the viewer
#   works without the Notepad loaded.
# - THE MODEL IS THE TRUTH: one attribute dictionary per capture,
#   'CAP_3fa9c1d2__Na__Noble3dModellingTools__ImageCarousel__CaptureData',
#   holding 'Record' (the encoder's JSON) and 'Chunk__0001'... (base64). The
#   numbers live in 'Na__Noble3dModellingTools__ImageCarousel__Captures',
#   'NextNumber', so a deleted capture's number is never given again.
# - THE CACHE IS A QUICK COPY: CAP_3fa9c1d2__ViewportCapture__.png in
#   Na__Noble3dModellingTools__Modules__\90__AppCache__TempFilesCache\
#   01__AppCache__ViewportCaptures. Rebuilt byte for byte from the model when
#   missing or the wrong size; touched when used; deleted after 30 days unused
#   (at most once a day per session). Written atomically (.writing, rename).
# - THE CAPTURE (0.9.57) is the viewport's own pixels as they are on screen
#   (Settings__Source "screen": Windows' PrintWindow of the viewport window
#   alone, never the desktop, so nothing lying over SketchUp is in it), at
#   the viewport's device pixels, PNG. Adam, 11-Dec-2026, on the hotkey: "a
#   good 5 second delay". Measured on Topham: View#write_image renders the
#   model again off screen, 5 to 19 s; the viewport's pixels take 0.07 s.
#   View#write_image (antialiased, longest side at most 4096) is still the
#   capture when the source is "render", when the pixels cannot be taken
#   (not Windows, a blank answer) and when the viewport is over the longest
#   side.
# - DELETE is one undo step: the capture's dictionary and its marks in every
#   per-image store (each store's Forget, behind respond_to?). The cache file
#   goes after the step commits; an undo brings the model's copy back and the
#   cache is rebuilt from it.
# - DUPLICATE (contract 4.8, 0.9.56) is one undo step: the next numbered
#   capture, the same picture, and every store's work copied to its key (each
#   store's Copy, the twin of Forget). RENAME changes the caption in the
#   record, one undo step.
# - CLIP (contract 4.10, 0.9.56) keeps a picture the PAGE made (the part of a
#   photo on screen, at the photo's own pixels, its marks baked in) as the
#   next numbered capture, exactly as a viewport capture is kept: the cache
#   file first, then ONE undo step, "Clip NN: <photo name>".
# - THE KEY (frozen at M1, 11-Dec-2026): every per-image store keeps a
#   capture's work under 'capture:cap_3fa9c1d2'. A capture's file is not below
#   the chosen photo folder, so a store's KeyForPath asks
#   Na__ImageCarousel__CaptureStore__KeyForPath first. The colon can never
#   appear in a photo's key (a path below a folder on Windows).
#
# =============================================================================

require 'json'
require 'digest'
require 'fileutils'
require 'securerandom'
require_relative 'Na__Noble3dModellingTools__ImageCarousel__CaptureEncoder__'

module Na__Noble3dModellingTools
    module Na__ImageCarousel__CaptureStore

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_KEY_PREFIX     = 'capture:cap_'.freeze                                    unless const_defined?(:NA_KEY_PREFIX)
        NA_KEY_PATTERN    = /\Acapture:cap_([0-9a-f]{8})\z/.freeze                   unless const_defined?(:NA_KEY_PATTERN)
        NA_ID_PATTERN     = /\ACAP_[0-9a-f]{8}\z/.freeze                             unless const_defined?(:NA_ID_PATTERN)
        NA_CACHE_FOLDER   = '01__AppCache__ViewportCaptures'.freeze                  unless const_defined?(:NA_CACHE_FOLDER)
        NA_CACHE_TAG      = '__ViewportCapture__'.freeze                             unless const_defined?(:NA_CACHE_TAG)
        NA_FILE_PATTERN   = /\ACAP_([0-9a-f]{8})__ViewportCapture__\.(?:png|jpg)\z/i.freeze unless const_defined?(:NA_FILE_PATTERN)
        NA_TEMP_PATTERN   = /\ACAP_[0-9a-f]{8}__ViewportCapture__.*\.(?:writing|capturing\.png)\z/i.freeze unless const_defined?(:NA_TEMP_PATTERN)

        NA_DICT_SUFFIX    = '__Na__Noble3dModellingTools__ImageCarousel__CaptureData'.freeze unless const_defined?(:NA_DICT_SUFFIX)
        NA_DICT_PATTERN   = /\A(CAP_[0-9a-f]{8})__Na__Noble3dModellingTools__ImageCarousel__CaptureData\z/.freeze unless const_defined?(:NA_DICT_PATTERN)
        NA_INDEX_DICT     = 'Na__Noble3dModellingTools__ImageCarousel__Captures'.freeze unless const_defined?(:NA_INDEX_DICT)
        NA_NEXT_KEY       = 'NextNumber'.freeze                                      unless const_defined?(:NA_NEXT_KEY)
        NA_RECORD_KEY     = 'Record'.freeze                                          unless const_defined?(:NA_RECORD_KEY)
        NA_CHUNK_KEY      = 'Chunk__%04d'.freeze                                     unless const_defined?(:NA_CHUNK_KEY)

        NA_OP_CAPTURE     = 'Image Viewer: Capture Viewport'.freeze                  unless const_defined?(:NA_OP_CAPTURE)
        NA_OP_DELETE      = 'Image Viewer: Delete Viewport Capture'.freeze           unless const_defined?(:NA_OP_DELETE)
        NA_OP_DUPLICATE   = 'Image Viewer: Duplicate Viewport Capture'.freeze        unless const_defined?(:NA_OP_DUPLICATE)
        NA_OP_RENAME      = 'Image Viewer: Rename Viewport Capture'.freeze           unless const_defined?(:NA_OP_RENAME)
        NA_OP_CLIP        = 'Image Viewer: Clip View to Captures'.freeze             unless const_defined?(:NA_OP_CLIP)
        NA_CLIP_IMAGE_EXT = /\.(?:png|jpe?g|gif|bmp|webp|tiff?|heic)\z/i.freeze      unless const_defined?(:NA_CLIP_IMAGE_EXT)
        NA_CAPTION_MAX    = 80                                                       unless const_defined?(:NA_CAPTION_MAX)   # <-- A card's name fits its label
        NA_LOG_PREFIX     = '[Na__ImageCarousel] Captures:'.freeze                   unless const_defined?(:NA_LOG_PREFIX)
        NA_SOURCE_NAME    = 'SketchUp viewport'.freeze                               unless const_defined?(:NA_SOURCE_NAME)

        # The cache folder: Na__Noble3dModellingTools__Modules__\90__AppCache__TempFilesCache\01__AppCache__ViewportCaptures
        NA_CACHE_DIR      = File.expand_path(File.join('..', '..', '90__AppCache__TempFilesCache', NA_CACHE_FOLDER), __dir__).freeze unless const_defined?(:NA_CACHE_DIR)
        NA_CONFIG_PATH    = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__CaptureStore__Config__.json').freeze unless const_defined?(:NA_CONFIG_PATH)

        # Every per-image store, asked to forget a deleted capture's work
        # (contract 4.5). A store not loaded, or without Forget, is skipped.
        unless const_defined?(:NA_FORGET_STORES)
            NA_FORGET_STORES = [
                ['Na__ImageCarousel__MarkupPersistence',    'Na__ImageCarousel__MarkupPersistence__Forget'],
                ['Na__ImageCarousel__VectorPersistence',    'Na__ImageCarousel__VectorPersistence__Forget'],
                ['Na__ImageCarousel__DimensionPersistence', 'Na__ImageCarousel__DimensionPersistence__Forget'],
                ['Na__ImageCarousel__ToolStatePersistence', 'Na__ImageCarousel__ToolStatePersistence__Forget']
            ].freeze
        end

        # Every per-image store, asked to copy a duplicated capture's work
        # (contract 4.8): the twin of each Forget. Skipped the same way.
        unless const_defined?(:NA_COPY_STORES)
            NA_COPY_STORES = NA_FORGET_STORES.map { |mod_name, meth| [mod_name, meth.sub(/__Forget\z/, '__Copy')] }.freeze
        end

        unless const_defined?(:NA_DEFAULT_CONFIG)
            NA_DEFAULT_CONFIG = {                                            # <-- Used when the sidecar is missing or a key is absent
                max_edge_px:      4096,                                      # <-- Longest side of a capture
                antialias:        true,
                source:           'screen',                                  # <-- 'screen' (the viewport's pixels, instant) or 'render' (View#write_image)
                max_image_bytes:  12_000_000,                                # <-- The Notepad's limit
                purge_after_days: 30
            }.freeze
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module State (Survives Reload Plugin Data)
# -----------------------------------------------------------------------------

        @na_config     ||= nil
        @na_cache_dir  ||= nil                                               # <-- Offline suites point the cache at a temp folder
        @na_purged_day ||= nil                                               # <-- The purge runs at most once a day per session

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Capture Key (Frozen: Other Stores Call It)
# -----------------------------------------------------------------------------

        # FUNCTION | A Capture's Key, or Nil for Anything Else
        # ------------------------------------------------------------
        # Takes the path the dialog sends for an image (a capture's cache file,
        # either slash) or a key already made. A capture's cache file is
        # ...\01__AppCache__ViewportCaptures\CAP_3fa9c1d2__ViewportCapture__.png;
        # its key is 'capture:cap_3fa9c1d2'. The folder must match too, so a
        # capture file copied in among the photos stays a photo.
        # @param path [String, nil]
        # @return [String, nil] 'capture:cap_<8 hex>' or nil
        def self.Na__ImageCarousel__CaptureStore__KeyForPath(path)
            text = path.to_s.strip
            return nil if text.empty?
            return text if text =~ NA_KEY_PATTERN

            parts = text.tr('\\', '/').split('/').reject(&:empty?)
            return nil if parts.length < 2
            return nil unless parts[-2].casecmp?(NA_CACHE_FOLDER)

            match = NA_FILE_PATTERN.match(parts[-1])
            match ? "#{NA_KEY_PREFIX}#{match[1].downcase}" : nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Capture Id ('CAP_3fa9c1d2') From a Key or Path
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureStore__IdForKey(key_or_path)
            key   = Na__ImageCarousel__CaptureStore__KeyForPath(key_or_path)
            match = key && NA_KEY_PATTERN.match(key)
            match ? "CAP_#{match[1]}" : nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Key for a Capture Id
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureStore__KeyForId(id)
            id.to_s =~ NA_ID_PATTERN ? "#{NA_KEY_PREFIX}#{id.to_s[4, 8]}" : nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Config and Paths
# -----------------------------------------------------------------------------

        # FUNCTION | The Store's Tunables (the Sidecar Over the Defaults)
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureStore__Config(reload = false)
            return @na_config if @na_config && !reload
            cfg = NA_DEFAULT_CONFIG.dup
            begin
                doc = JSON.parse(File.read(NA_CONFIG_PATH, encoding: 'bom|utf-8'))
                cap = doc['ViewportCapture__Capture__Settings'] || {}
                lim = doc['ViewportCapture__Store__Limits']     || {}
                cac = doc['ViewportCapture__Cache__Behaviour']  || {}
                cfg[:max_edge_px]      = cap['Settings__MaxEdgePx'].to_i       if cap['Settings__MaxEdgePx'].is_a?(Numeric) && cap['Settings__MaxEdgePx'] >= 64
                cfg[:antialias]        = cap['Settings__Antialias'] == true    if cap.key?('Settings__Antialias')
                cfg[:source]           = cap['Settings__Source'].to_s          if %w[screen render].include?(cap['Settings__Source'])
                cfg[:max_image_bytes]  = lim['Limits__MaxImageBytes'].to_i     if lim['Limits__MaxImageBytes'].is_a?(Numeric)
                cfg[:purge_after_days] = cac['Behaviour__PurgeAfterDays'].to_i if cac['Behaviour__PurgeAfterDays'].is_a?(Numeric)
            rescue StandardError => e
                puts "#{NA_LOG_PREFIX} config sidecar not read (#{e.message}); using defaults"
            end
            @na_config = cfg.freeze
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Cache Folder (Made When Missing)
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureStore__CacheDir
            dir = (@na_cache_dir || NA_CACHE_DIR).to_s.tr('\\', '/')
            FileUtils.mkdir_p(dir) unless File.directory?(dir)
            dir
        end
        # ---------------------------------------------------------------

        # FUNCTION | Point the Cache Elsewhere (Offline Suites: a Temp Folder)
        # ------------------------------------------------------------
        # The folder's last name must stay 01__AppCache__ViewportCaptures, or
        # the key helper would not know its files.
        def self.Na__ImageCarousel__CaptureStore__SetCacheDir(dir)
            raise ArgumentError, "A capture cache folder must be named #{NA_CACHE_FOLDER}." if dir && !File.basename(dir.to_s).casecmp?(NA_CACHE_FOLDER)
            @na_cache_dir  = dir
            @na_purged_day = nil
            dir
        end
        # ---------------------------------------------------------------

        # FUNCTION | One Capture's Cache File Path (Forward Slashes)
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureStore__CachePath(id, format = 'png')
            File.join(Na__ImageCarousel__CaptureStore__CacheDir(), "#{id}#{NA_CACHE_TAG}.#{format}")
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Caption for a Capture Number
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureStore__Caption(number)
            format('Viewport Capture %02d', number.to_i)
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Caption for a Clip: "Clip 03: Front Elevation"
        # ------------------------------------------------------------
        # The photo's file name without its folder or extension; cut with "..."
        # so the whole caption fits a card (NA_CAPTION_MAX, as Rename).
        def self.Na__ImageCarousel__CaptureStore__ClipCaption(number, source)
            head = format('Clip %02d: ', number.to_i)
            name = na_clip_name(source)
            room = NA_CAPTION_MAX - head.length
            name = "#{name[0, room - 3].rstrip}..." if name.length > room
            head + name
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Photo's Name From Its Path or Name
        # ------------------------------------------------------------
        def self.na_clip_name(source)
            text = Na__ImageCarousel__CaptureEncoder.na_utf8(source.to_s).gsub(/[[:cntrl:]]/, ' ').tr('\\', '/')
            text = text.split('/').last.to_s.sub(NA_CLIP_IMAGE_EXT, '').gsub(/\s+/, ' ').strip
            text.empty? ? 'Photo' : text
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Model Data (One Dictionary per Capture)
# -----------------------------------------------------------------------------

        # FUNCTION | Every Capture Id the Model Holds, Sorted
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureStore__IdsInModel(model)
            return [] unless model
            dicts = model.attribute_dictionaries
            return [] unless dicts
            ids = []
            dicts.each { |d| m = NA_DICT_PATTERN.match(d.name.to_s); ids << m[1] if m }
            ids.sort
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Capture's Checked Record, or Nil
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureStore__ReadRecord(model, id)
            return nil unless model
            json = model.get_attribute(na_dict_name(id), NA_RECORD_KEY, nil)
            return nil unless json.is_a?(String) && !json.empty?
            rec = Na__ImageCarousel__CaptureEncoder.validate_record(json)
            return nil if rec[:schema] > Na__ImageCarousel__CaptureEncoder::NA_SCHEMA   # <-- A newer layout: "no capture", never a crash
            return nil unless rec[:id] == id
            rec
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} record #{id} unreadable: #{e.message}"
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Dictionary Name for a Capture Id
        # ------------------------------------------------------------
        def self.na_dict_name(id)
            "#{id}#{NA_DICT_SUFFIX}"
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Capture's Data Chunks, by Index
        # ------------------------------------------------------------
        def self.na_read_chunks(model, id, count)
            name = na_dict_name(id)
            (1..count).map { |i| model.get_attribute(name, format(NA_CHUNK_KEY, i), nil) }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Write an Encoded Capture (the Caller Holds the Operation)
        # ------------------------------------------------------------
        # Any older dictionary of the same id goes first, so no stale chunk survives.
        def self.na_write_encoded(model, encoded)
            id   = encoded['record']["#{Na__ImageCarousel__CaptureEncoder::NA_KEY_PREFIX}Id"]
            name = na_dict_name(id)
            na_delete_capture_data(model, id)
            model.set_attribute(name, NA_RECORD_KEY, JSON.generate(encoded['record']))
            encoded['chunks'].each_with_index do |chunk, i|
                model.set_attribute(name, format(NA_CHUNK_KEY, i + 1), chunk)
            end
            id
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Remove One Capture's Dictionary
        # ------------------------------------------------------------
        def self.na_delete_capture_data(model, id)
            dicts = model.attribute_dictionaries
            return false unless dicts && dicts[na_dict_name(id)]
            dicts.delete(na_dict_name(id))
            true
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A New Id, Free in This Model and in the Cache
        # ------------------------------------------------------------
        def self.na_new_id(model)
            taken = Na__ImageCarousel__CaptureStore__IdsInModel(model)
            20.times do
                id = "CAP_#{SecureRandom.hex(4)}"
                next if taken.include?(id)
                next if %w[png jpg].any? { |f| File.file?(Na__ImageCarousel__CaptureStore__CachePath(id, f)) }
                return id
            end
            raise 'No free capture id after 20 tries.'
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Next Capture Number: Never One Given Before
        # ------------------------------------------------------------
        # The stored counter, or past the highest number the model holds if
        # the counter went missing.
        def self.na_next_number(model)
            stored  = model.get_attribute(NA_INDEX_DICT, NA_NEXT_KEY, nil).to_i
            highest = Na__ImageCarousel__CaptureStore__IdsInModel(model).map { |id|
                rec = Na__ImageCarousel__CaptureStore__ReadRecord(model, id)
                rec ? rec[:number] : 0
            }.max.to_i
            [stored, highest + 1, 1].max
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Cache Files
# -----------------------------------------------------------------------------

        # FUNCTION | A Capture's Cache File, Rebuilt From the Model When Missing
        # ------------------------------------------------------------
        # A cache file whose size differs from the record is rebuilt too. The
        # file time is touched: it is in use.
        # @return [String, nil] the path (forward slashes), or nil when the
        #                       model holds no such capture or its data fails
        def self.Na__ImageCarousel__CaptureStore__EnsureCached(model, id)
            path, _rebuilt = na_ensure_cached(model, id)
            path
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | EnsureCached, Also Saying Whether It Rebuilt
        # ------------------------------------------------------------
        def self.na_ensure_cached(model, id)
            rec = Na__ImageCarousel__CaptureStore__ReadRecord(model, id)
            return [nil, false] unless rec
            path = Na__ImageCarousel__CaptureStore__CachePath(id, rec[:format])
            if File.file?(path) && File.size(path) == rec[:byte_count]
                na_touch(path)
                return [path, false]
            end
            chunks = na_read_chunks(model, id, rec[:chunk_count])
            Na__ImageCarousel__CaptureEncoder.decode(model.get_attribute(na_dict_name(id), NA_RECORD_KEY), chunks, path)
            [path, true]
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} #{id} could not be rebuilt: #{e.message}"
            [nil, false]
        end
        # ---------------------------------------------------------------

        # FUNCTION | Delete Cache Files Unused for N Days (the Cache Only)
        # ------------------------------------------------------------
        # Also clears writes cut short (.writing, .capturing.png) older than an hour.
        # @return [Integer] how many were deleted
        def self.Na__ImageCarousel__CaptureStore__PurgeCache(days = Na__ImageCarousel__CaptureStore__Config()[:purge_after_days], now = Time.now)
            return 0 unless days.to_i > 0
            cutoff  = now - days.to_i * 86_400
            deleted = 0
            Dir.glob(File.join(Na__ImageCarousel__CaptureStore__CacheDir(), 'CAP_*')).each do |p|
                base = File.basename(p)
                next unless File.file?(p)
                begin
                    if NA_TEMP_PATTERN.match?(base)
                        (File.delete(p); deleted += 1) if File.mtime(p) < now - 3600
                    elsif NA_FILE_PATTERN.match?(base) && File.mtime(p) < cutoff
                        File.delete(p)
                        deleted += 1
                    end
                rescue StandardError => e
                    puts "#{NA_LOG_PREFIX} could not purge #{base}: #{e.message}"
                end
            end
            deleted
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Purge, at Most Once a Day per Session
        # ------------------------------------------------------------
        def self.na_purge_once_a_day(now = Time.now)
            day = now.strftime('%Y-%m-%d')
            return 0 if @na_purged_day == day
            @na_purged_day = day
            Na__ImageCarousel__CaptureStore__PurgeCache(Na__ImageCarousel__CaptureStore__Config()[:purge_after_days], now)
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} purge failed: #{e.message}"
            0
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Mark a Cache File as Used Now
        # ------------------------------------------------------------
        def self.na_touch(path)
            now = Time.now
            File.utime(now, now, path)
        rescue StandardError
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Write a File Atomically
        # ------------------------------------------------------------
        def self.na_write_file_atomic(path, bytes)
            writing = "#{path}.writing"
            File.binwrite(writing, bytes.to_s.b)
            File.delete(path) if File.file?(path)
            File.rename(writing, path)
        ensure
            File.delete(writing) if writing && File.file?(writing) rescue nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Manifest
# -----------------------------------------------------------------------------

        # FUNCTION | Every Capture of the Model, Cached, as Page Entries
        # ------------------------------------------------------------
        # In number order. 'path' is the cache file the page shows (and the
        # tools key the capture's work by); nil when it could not be rebuilt.
        def self.Na__ImageCarousel__CaptureStore__Manifest(model)
            na_purge_once_a_day
            entries = []
            Na__ImageCarousel__CaptureStore__IdsInModel(model).each do |id|
                rec = Na__ImageCarousel__CaptureStore__ReadRecord(model, id)
                next unless rec
                path, _rebuilt = na_ensure_cached(model, id)
                entries << na_entry(id, rec, path)
            end
            entries.sort_by { |e| [e['number'], e['created'].to_s, e['id']] }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Page Entry
        # ------------------------------------------------------------
        def self.na_entry(id, rec, path)
            {
                'id'      => id,
                'key'     => Na__ImageCarousel__CaptureStore__KeyForId(id),
                'number'  => rec[:number],
                'caption' => rec[:caption].empty? ? Na__ImageCarousel__CaptureStore__Caption(rec[:number]) : rec[:caption],
                'path'    => path,
                'format'  => rec[:format],
                'width'   => rec[:width],
                'height'  => rec[:height],
                'bytes'   => rec[:byte_count],
                'created' => rec[:created_utc],
                'cached'  => !path.nil?
            }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Capture and Delete
# -----------------------------------------------------------------------------

        # FUNCTION | The Pixel Size a Capture of This View Is Taken At
        # ------------------------------------------------------------
        # The viewport's device pixels: View#device_width (2025.0+, the logical
        # size times the screen scale), else vpwidth (device pixels before
        # 2025). The longest side is held to max_edge_px, the shape kept.
        # @return [Array(Integer, Integer)]
        def self.Na__ImageCarousel__CaptureStore__CaptureSize(view, max_edge = Na__ImageCarousel__CaptureStore__Config()[:max_edge_px])
            w = view.respond_to?(:device_width) ? view.device_width.to_f : view.vpwidth.to_f
            h = view.respond_to?(:device_height) ? view.device_height.to_f : view.vpheight.to_f
            raise ArgumentError, 'The SketchUp view has no size to capture.' unless w >= 1 && h >= 1
            k = [1.0, max_edge.to_f / [w, h].max].min
            [[(w * k).round, 1].max, [(h * k).round, 1].max]
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Viewport's Pixels as They Are on Screen, When the Source Is "screen"
        # ------------------------------------------------------------
        # Called BEFORE anything is drawn over the viewport for the capture (the
        # animation's brackets), and handed to Capture as pixels:.
        # @return [Hash, nil] { width:, height:, bits_per_pixel:, row_padding:,
        #   data: }; nil when the source is "render", when the pixels cannot be
        #   taken, or when they are not the size a capture must be
        def self.Na__ImageCarousel__CaptureStore__ScreenPixels(view)
            cfg = Na__ImageCarousel__CaptureStore__Config()
            return nil if view.nil? || cfg[:source] == 'render'              # <-- A settings cache from before a reload has no source: the default is the screen
            return nil unless Na__Noble3dModellingTools.const_defined?(:Na__ImageCarousel__CaptureFlightNative)
            grabber = Na__Noble3dModellingTools.const_get(:Na__ImageCarousel__CaptureFlightNative)
            return nil unless grabber.respond_to?(:Na__ImageCarousel__CaptureFlightNative__GrabView)
            w, h   = Na__ImageCarousel__CaptureStore__CaptureSize(view, cfg[:max_edge_px])
            pixels = grabber.Na__ImageCarousel__CaptureFlightNative__GrabView(w, h)
            return nil unless na_pixels_fit?(pixels, w, h)
            pixels
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} the viewport's pixels were not taken (#{e.class}: #{e.message}); rendering instead"
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Are These Pixels a Whole Picture of the Capture's Size?
        # ------------------------------------------------------------
        def self.na_pixels_fit?(pixels, w, h)
            return false unless pixels.is_a?(Hash) && pixels[:data].is_a?(String)
            pw, ph, depth = pixels[:width].to_i, pixels[:height].to_i, pixels[:bits_per_pixel].to_i
            return false unless [24, 32].include?(depth) && (pw - w).abs <= 4 && (ph - h).abs <= 4 && pw >= 1 && ph >= 1
            pixels[:data].bytesize >= (pw * depth / 8 + pixels[:row_padding].to_i) * ph
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Write the Capture's Picture File: the Given Pixels, Else a Render
        # ------------------------------------------------------------
        # @return [String] 'screen' or 'render': where the picture came from
        def self.na_write_picture(view, temp, w, h, cfg, pixels)
            if na_pixels_fit?(pixels, w, h)
                begin
                    rep = ::Sketchup::ImageRep.new
                    rep.set_data(pixels[:width].to_i, pixels[:height].to_i, pixels[:bits_per_pixel].to_i, pixels[:row_padding].to_i, pixels[:data])
                    rep.save_file(temp)
                    return 'screen' if File.file?(temp) && File.size(temp) > 0
                rescue StandardError => e
                    puts "#{NA_LOG_PREFIX} the viewport's pixels were not saved (#{e.class}: #{e.message}); rendering instead"
                end
                File.delete(temp) if File.file?(temp) rescue nil
            end
            ok = view.write_image(filename: temp, width: w, height: h, antialias: cfg[:antialias] ? true : false, transparent: false)
            raise ArgumentError, 'SketchUp could not write the viewport image.' unless ok && File.file?(temp) && File.size(temp) > 0
            'render'
        end
        # ---------------------------------------------------------------

        # FUNCTION | Capture the SketchUp View Into the Model and the Cache
        # ------------------------------------------------------------
        # The picture is written to a temp file beside the cache, read, checked
        # and encoded; the cache file is written atomically; then the model
        # gets the record, the chunks and the next number in ONE undo step. If
        # the model refuses, the cache file goes too: no orphan.
        # @param pixels [Hash, nil] the viewport's pixels from ScreenPixels, taken
        #   before anything was drawn over the view; nil renders the view
        # @return [Hash] the capture's page entry, plus 'source' ('screen' or 'render')
        # @raise  [ArgumentError] a reason the person can read
        def self.Na__ImageCarousel__CaptureStore__Capture(model, view, pixels: nil)
            raise ArgumentError, 'There is no model open.' unless model
            raise ArgumentError, 'There is no SketchUp view to capture.' unless view
            cfg    = Na__ImageCarousel__CaptureStore__Config()
            w, h   = Na__ImageCarousel__CaptureStore__CaptureSize(view, cfg[:max_edge_px])
            id     = na_new_id(model)
            number = na_next_number(model)
            temp   = File.join(Na__ImageCarousel__CaptureStore__CacheDir(), "#{id}#{NA_CACHE_TAG}.capturing.png")
            final  = nil
            encoded = nil
            begin
                source  = na_write_picture(view, temp, w, h, cfg, pixels)
                bytes   = File.binread(temp)
                encoded = Na__ImageCarousel__CaptureEncoder.encode_bytes(bytes, id: id, number: number,
                                                                         caption: Na__ImageCarousel__CaptureStore__Caption(number),
                                                                         source_name: NA_SOURCE_NAME,
                                                                         max_bytes: cfg[:max_image_bytes])
                final = Na__ImageCarousel__CaptureStore__CachePath(id, encoded['record']["#{Na__ImageCarousel__CaptureEncoder::NA_KEY_PREFIX}Format"])
                na_write_file_atomic(final, bytes)
            ensure
                File.delete(temp) if File.file?(temp) rescue nil
            end

            begin
                na_in_operation(model, NA_OP_CAPTURE) do
                    na_write_encoded(model, encoded)
                    model.set_attribute(NA_INDEX_DICT, NA_NEXT_KEY, number + 1)
                end
            rescue StandardError
                File.delete(final) if final && File.file?(final) rescue nil  # <-- The model refused it: leave no orphan cache file
                raise
            end
            rec = Na__ImageCarousel__CaptureStore__ReadRecord(model, id) || raise(ArgumentError, 'The capture was kept but could not be read back.')
            na_entry(id, rec, final).merge('source' => source)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Delete a Capture and Its Marks in Every Store: One Undo Step
        # ------------------------------------------------------------
        # @param key_or_path [String] the capture's key, cache path or id
        # @return [Hash] { 'ok' => true, 'id', 'key', 'forgotten' => { store => Boolean } }
        # @raise  [ArgumentError] when the model holds no such capture
        def self.Na__ImageCarousel__CaptureStore__Delete(model, key_or_path)
            id        = na_id_in_model(model, key_or_path)
            key       = Na__ImageCarousel__CaptureStore__KeyForId(id)
            forgotten = {}
            na_in_operation(model, NA_OP_DELETE) do
                na_delete_capture_data(model, id)
                NA_FORGET_STORES.each do |mod_name, meth|
                    next unless Na__Noble3dModellingTools.const_defined?(mod_name)
                    store = Na__Noble3dModellingTools.const_get(mod_name)
                    next unless store.respond_to?(meth)
                    forgotten[mod_name] = store.public_send(meth, model, key) ? true : false
                end
            end
            %w[png jpg].each do |f|
                path = Na__ImageCarousel__CaptureStore__CachePath(id, f)
                File.delete(path) if File.file?(path) rescue nil             # <-- After the commit: an undo rebuilds it from the model
            end
            { 'ok' => true, 'id' => id, 'key' => key, 'forgotten' => forgotten }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Duplicate a Capture and Its Marks in Every Store: One Undo Step
        # ------------------------------------------------------------
        # The next numbered capture, the same picture byte for byte, and every
        # store's work copied to its key (each store's Copy, behind
        # respond_to?). The caller flushes every store first, so the model holds
        # the latest marks. If the model refuses, the new cache file goes too.
        # @return [Hash] the new capture's page entry, plus 'from' (the
        #                original's key) and 'copied' => { store => Boolean }
        # @raise  [ArgumentError] when the model holds no such capture
        def self.Na__ImageCarousel__CaptureStore__Duplicate(model, key_or_path)
            from_id = na_id_in_model(model, key_or_path)
            rec     = Na__ImageCarousel__CaptureStore__ReadRecord(model, from_id) || raise(ArgumentError, "Capture #{from_id} could not be read.")
            bytes   = Na__ImageCarousel__CaptureEncoder.decode_bytes(model.get_attribute(na_dict_name(from_id), NA_RECORD_KEY),
                                                                     na_read_chunks(model, from_id, rec[:chunk_count]))
            id      = na_new_id(model)
            number  = na_next_number(model)
            from    = rec[:caption].empty? ? Na__ImageCarousel__CaptureStore__Caption(rec[:number]) : rec[:caption]
            limit   = [Na__ImageCarousel__CaptureStore__Config()[:max_image_bytes], bytes.bytesize].max   # <-- A capture kept once is never too big to copy
            encoded = Na__ImageCarousel__CaptureEncoder.encode_bytes(bytes, id: id, number: number,
                                                                     caption: Na__ImageCarousel__CaptureStore__Caption(number),
                                                                     source_name: "Duplicate of #{from}", max_bytes: limit)
            final   = Na__ImageCarousel__CaptureStore__CachePath(id, rec[:format])
            na_write_file_atomic(final, bytes)

            from_key = Na__ImageCarousel__CaptureStore__KeyForId(from_id)
            to_key   = Na__ImageCarousel__CaptureStore__KeyForId(id)
            copied   = {}
            begin
                na_in_operation(model, NA_OP_DUPLICATE) do
                    na_write_encoded(model, encoded)
                    model.set_attribute(NA_INDEX_DICT, NA_NEXT_KEY, number + 1)
                    NA_COPY_STORES.each do |mod_name, meth|
                        next unless Na__Noble3dModellingTools.const_defined?(mod_name)
                        store = Na__Noble3dModellingTools.const_get(mod_name)
                        next unless store.respond_to?(meth)
                        copied[mod_name] = store.public_send(meth, model, from_key, to_key) ? true : false
                    end
                end
            rescue StandardError
                File.delete(final) if File.file?(final) rescue nil           # <-- The model refused it: leave no orphan cache file
                raise
            end
            new_rec = Na__ImageCarousel__CaptureStore__ReadRecord(model, id) || raise(ArgumentError, 'The copy was kept but could not be read back.')
            na_entry(id, new_rec, final).merge('from' => from_key, 'copied' => copied)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Rename a Capture (Its Caption, Kept in the Model): One Undo Step
        # ------------------------------------------------------------
        # Spaces are tidied; an empty or over-long name is refused. The same
        # name again writes nothing.
        # @return [Hash] { 'ok' => true, 'id', 'key', 'caption', 'changed' }
        # @raise  [ArgumentError] a reason the person can read
        def self.Na__ImageCarousel__CaptureStore__Rename(model, key_or_path, caption)
            id   = na_id_in_model(model, key_or_path)
            text = Na__ImageCarousel__CaptureEncoder.na_utf8(caption).gsub(/[[:cntrl:]]/, ' ').gsub(/\s+/, ' ').strip
            raise ArgumentError, 'A capture needs a name.' if text.empty?
            raise ArgumentError, "A capture's name is at most #{NA_CAPTION_MAX} characters." if text.length > NA_CAPTION_MAX

            name   = na_dict_name(id)
            record = JSON.parse(model.get_attribute(name, NA_RECORD_KEY).to_s)
            field  = "#{Na__ImageCarousel__CaptureEncoder::NA_KEY_PREFIX}Caption"
            answer = { 'ok' => true, 'id' => id, 'key' => Na__ImageCarousel__CaptureStore__KeyForId(id), 'caption' => text, 'changed' => false }
            return answer if record[field] == text

            record[field] = text
            na_in_operation(model, NA_OP_RENAME) { model.set_attribute(name, NA_RECORD_KEY, JSON.generate(record)) }
            answer.merge('changed' => true)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Keep a Clip of a Photo as the Next Capture: One Undo Step
        # ------------------------------------------------------------
        # Adam, 11-Dec-2026: "whatever your zoomed in on here is cropped and
        # passed as a image to the new markup tab". The page bakes the part of
        # the photo on screen (CaptureGallery.js, Core.renderClip); this keeps
        # its bytes as Capture keeps write_image's: checked and encoded, the
        # cache file written atomically, then the record, the chunks and the
        # next number in ONE undo step. If the model refuses, the cache file
        # goes too. A picture past the longest side captures keep is refused.
        # @param bytes  [String] PNG or JPEG bytes
        # @param source [String] the photo's path or name, for the caption
        # @return [Hash] the capture's page entry
        # @raise  [ArgumentError] a reason the person can read
        def self.Na__ImageCarousel__CaptureStore__Clip(model, bytes, source)
            raise ArgumentError, 'There is no model open.' unless model
            cfg     = Na__ImageCarousel__CaptureStore__Config()
            name    = na_clip_name(source)
            id      = na_new_id(model)
            number  = na_next_number(model)
            encoded = Na__ImageCarousel__CaptureEncoder.encode_bytes(bytes.to_s.b, id: id, number: number,
                                                                     caption: Na__ImageCarousel__CaptureStore__ClipCaption(number, name),
                                                                     source_name: "Clip of #{name}", max_bytes: cfg[:max_image_bytes])
            record  = encoded['record']
            prefix  = Na__ImageCarousel__CaptureEncoder::NA_KEY_PREFIX
            longest = [record["#{prefix}WidthPx"].to_i, record["#{prefix}HeightPx"].to_i].max
            if longest > cfg[:max_edge_px]
                raise ArgumentError, "The clip is #{longest} px on its longest side; captures keep at most #{cfg[:max_edge_px]}."
            end
            final = Na__ImageCarousel__CaptureStore__CachePath(id, record["#{prefix}Format"])
            na_write_file_atomic(final, bytes.to_s.b)
            begin
                na_in_operation(model, NA_OP_CLIP) do
                    na_write_encoded(model, encoded)
                    model.set_attribute(NA_INDEX_DICT, NA_NEXT_KEY, number + 1)
                end
            rescue StandardError
                File.delete(final) if File.file?(final) rescue nil           # <-- The model refused it: leave no orphan cache file
                raise
            end
            rec = Na__ImageCarousel__CaptureStore__ReadRecord(model, id) || raise(ArgumentError, 'The clip was kept but could not be read back.')
            na_entry(id, rec, final)
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Capture Id the Model Holds, From a Key, Path or Id
        # ------------------------------------------------------------
        # @raise [ArgumentError] when it names no capture, or one the model lacks
        def self.na_id_in_model(model, key_or_path)
            raise ArgumentError, 'There is no model open.' unless model
            text = key_or_path.to_s
            id   = text =~ NA_ID_PATTERN ? text : Na__ImageCarousel__CaptureStore__IdForKey(text)
            raise ArgumentError, "Not a viewport capture: #{text}" unless id
            raise ArgumentError, "This model holds no capture #{id}." unless Na__ImageCarousel__CaptureStore__IdsInModel(model).include?(id)
            id
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Named Operation; Aborted if Anything Raises
        # ------------------------------------------------------------
        def self.na_in_operation(model, name)
            model.start_operation(name, true)
            begin
                result = yield
                model.commit_operation
                result
            rescue StandardError
                model.abort_operation
                raise
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end
