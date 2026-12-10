# =============================================================================
# NA SKETCHUP NOTEPAD - IMAGE STORE - MAIN (CACHE, MODEL DATA, DIALOG HOOKS)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__ImageStore__Main__.rb
# NAMESPACE  : Na__SketchUpNotepad::Na__ImageStore
# MODULE     : Na__ImageStore (module functions)
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : Keep the notepad's pictures: a quick cache file on this PC and
#              the encoded data in the model, so pictures travel with the .skp
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - Adam, 10-Dec-2026: "save the images in a temp cache folder in the plugins
#   own folder under a user files subfolder ... after 30 days these are
#   purged, but this allows for them in the background to be encoded and
#   serialised to a notebook images dictionary so they become portable with
#   models".
# - TWO HOMES, ONE TRUTH. The model is the truth: one attribute dictionary
#   per picture, named id first (IMG_8b2d4e10__Na__SketchUpNotepad__ImageData),
#   holding the encoder's JSON record and its base64 chunks. The cache file
#   (90__UserData__UserFiles\01__AppCache__NotepadImages\IMG_8b2d4e10__NotepadImage__.png)
#   is only a quick copy: shown by the page, copied to the clipboard, and
#   rebuilt from the model, byte for byte, whenever it is missing.
# - PASTE: the page sends the picture's bytes (base64) with
#   Na__Notepad__Images__Store; Ruby writes the cache file, writes the model
#   data in ONE named operation ("Notepad: Add Image"), and answers with the
#   new id. The page then puts ![](nbimg:IMG_xxxxxxxx) at the caret.
# - OPEN AND MODEL CHANGE (on_dialog_ready): every picture of the model gets
#   its cache file (rebuilt where missing) and its file time touched, then
#   cache files unused for 30 days are deleted (cache only, never model
#   data), then the manifest goes to the page so resolveUrl is synchronous.
# - ADOPT: when the note names a picture this model does not hold (note text
#   pasted from another model), the page asks Ruby to adopt it; if its cache
#   file is on this PC, it is stored in this model too, so it travels.
# - COPY: one picture goes on the clipboard as the picture; several go in
#   turn (so Win+V history holds each) and the clipboard ends on a file-drop
#   list of them all (Na__Clipboard).
# - REMOVE UNUSED: only pictures the note no longer names, only after the
#   page's own confirm, in one named operation (Edit > Undo brings them
#   back). Cache files stay until the purge, so an undo finds them.
#
# RUBY CALLBACKS (page to Ruby, one JSON string each):
#   Na__Notepad__Images__Store          { requestId, part, parts, base64, name, caption, modelToken }
#   Na__Notepad__Images__Copy           { requestId, ids: [], modelToken }
#   Na__Notepad__Images__Adopt          { ids: [], modelToken }
#   Na__Notepad__Images__RemoveUnused   { ids: [], text, modelToken }
#   Na__Notepad__Images__RequestManifest {}
#   Na__Notepad__Images__OpenCacheFolder {}
# RUBY TO PAGE (window.Na__Notepad.Images.<fn>(object)):
#   receiveManifest({ schema, modelTitle, config, images: [entry] })
#   onStored({ requestId, ok, id, image, message })
#   onCopied({ requestId, ok, count, rebuilt, historyEnabled, message })
#   onRemoved({ ok, removed: [], message })
#   onAdopted({ adopted: [], missing: [] }), onError({ action, message })
# PUBLIC RUBY (contract 4.2):
#   register_callbacks(dialog), on_dialog_ready(dialog), manifest(model),
#   ensure_cached(id, model) -> absolute path or nil
# CORE'S HELPERS (Na__DialogManager): callbacks registered through
#   Na__Dialog__AddCallback, the page called only through Na__Dialog__CallJs,
#   and the model is the one the page shows (Na__Dialog__Model, or the
#   page's own model token), never Sketchup.active_model while CORE is loaded.
#
# =============================================================================

require 'json'
require 'securerandom'
require 'fileutils'
require File.join(__dir__, 'Na__SketchUpNotepad__ImageStore__Encoder__.rb')
require File.join(File.expand_path('..', __dir__), '03__AppUtils', 'Na__SketchUpNotepad__AppUtils__Clipboard__.rb')

module Na__SketchUpNotepad
    module Na__ImageStore

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_DICT_SUFFIX     = '__Na__SketchUpNotepad__ImageData'.freeze                       unless defined?(NA_DICT_SUFFIX)
        NA_DICT_PATTERN    = /\A(IMG_[0-9a-f]{8})__Na__SketchUpNotepad__ImageData\z/        unless defined?(NA_DICT_PATTERN)
        NA_CACHE_TAG       = '__NotepadImage__'.freeze                                       unless defined?(NA_CACHE_TAG)
        NA_CACHE_PATTERN   = /\A(IMG_[0-9a-f]{8})__NotepadImage__\.(png|jpg)\z/              unless defined?(NA_CACHE_PATTERN)
        NA_RECORD_KEY      = 'Record'.freeze                                                 unless defined?(NA_RECORD_KEY)
        NA_CHUNK_KEY       = 'Chunk__%04d'.freeze                                            unless defined?(NA_CHUNK_KEY)
        NA_TOKEN_PATTERN   = /!\[[^\]\n]*\]\(nbimg:(IMG_[0-9a-f]{8})\)/                     unless defined?(NA_TOKEN_PATTERN)   # <-- The same rule as TextRules.IMAGE_TOKEN
        NA_CONFIG_PATH     = File.join(__dir__, 'Na__SketchUpNotepad__ImageStore__Config__.json').freeze unless defined?(NA_CONFIG_PATH)
        NA_MODULES_ROOT    = File.expand_path('../..', __dir__).freeze                       unless defined?(NA_MODULES_ROOT)
        NA_CACHE_RELATIVE  = File.join('90__UserData__UserFiles', '01__AppCache__NotepadImages').freeze unless defined?(NA_CACHE_RELATIVE)
        NA_JS_TARGET       = 'window.Na__Notepad && window.Na__Notepad.Images'.freeze         unless defined?(NA_JS_TARGET)
        NA_OP_ADD          = 'Notepad: Add Image'.freeze                                     unless defined?(NA_OP_ADD)
        NA_OP_ADOPT        = 'Notepad: Keep Image With This Model'.freeze                    unless defined?(NA_OP_ADOPT)
        NA_OP_REMOVE       = 'Notepad: Remove Unused Images'.freeze                          unless defined?(NA_OP_REMOVE)
        NA_LOG_PREFIX      = '[Na__SketchUpNotepad] Images:'.freeze                          unless defined?(NA_LOG_PREFIX)
        NA_UPLOAD_MAX_AGE  = 120                                                              unless defined?(NA_UPLOAD_MAX_AGE)   # <-- Seconds a half-arrived picture is kept
        NA_UPLOAD_MAX_PARTS = 64                                                              unless defined?(NA_UPLOAD_MAX_PARTS) # <-- 64 pieces of 1,000,000 characters is well past the 12 MB limit

        NA_DEFAULT_CONFIG  = {                                                                # <-- Used when the sidecar is missing or a key is absent
            png_keep_max_bytes:  1_500_000,
            jpeg_keep_max_bytes: 3_000_000,
            jpeg_quality:        0.9,
            max_edge_px:         4096,
            max_image_bytes:     12_000_000,
            purge_after_days:    30,
            sequence_delay_ms:   700,
            end_with_file_list:  true
        }.freeze unless defined?(NA_DEFAULT_CONFIG)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module State (survives Reload Plugin Data)
# -----------------------------------------------------------------------------

        @na_dialog     ||= nil
        @na_config     ||= nil
        @na_purged_day ||= nil                                               # <-- The purge runs at most once a day per session
        @na_uploads    ||= {}                                                # <-- requestId => { parts: [], at: Time }: a big picture arrives in pieces

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Config and Paths
# -----------------------------------------------------------------------------

        # FUNCTION | The Image Store's Tunables (the Sidecar Over the Defaults)
        # ------------------------------------------------------------
        def self.config(reload = false)
            return @na_config if @na_config && !reload
            cfg = NA_DEFAULT_CONFIG.dup
            begin
                doc = JSON.parse(File.read(NA_CONFIG_PATH, encoding: 'bom|utf-8'))
                enc = doc['NotepadImageStore__Paste__Encoding']      || {}
                cac = doc['NotepadImageStore__Cache__Behaviour']     || {}
                clp = doc['NotepadImageStore__Clipboard__Behaviour'] || {}
                cfg[:png_keep_max_bytes]  = enc['Encoding__PngKeepMaxBytes'].to_i   if enc['Encoding__PngKeepMaxBytes'].is_a?(Numeric)
                cfg[:jpeg_keep_max_bytes] = enc['Encoding__JpegKeepMaxBytes'].to_i  if enc['Encoding__JpegKeepMaxBytes'].is_a?(Numeric)
                cfg[:jpeg_quality]        = enc['Encoding__JpegQuality'].to_f       if enc['Encoding__JpegQuality'].is_a?(Numeric)
                cfg[:max_edge_px]         = enc['Encoding__MaxEdgePx'].to_i         if enc['Encoding__MaxEdgePx'].is_a?(Numeric)
                cfg[:max_image_bytes]     = enc['Encoding__MaxImageBytes'].to_i     if enc['Encoding__MaxImageBytes'].is_a?(Numeric)
                cfg[:purge_after_days]    = cac['Behaviour__PurgeAfterDays'].to_i   if cac['Behaviour__PurgeAfterDays'].is_a?(Numeric)
                cfg[:sequence_delay_ms]   = clp['Behaviour__SequenceDelayMs'].to_i  if clp['Behaviour__SequenceDelayMs'].is_a?(Numeric)
                cfg[:end_with_file_list]  = clp['Behaviour__EndWithFileList'] == true if clp.key?('Behaviour__EndWithFileList')
            rescue StandardError => e
                puts "#{NA_LOG_PREFIX} config sidecar not read (#{e.message}); using defaults"
            end
            @na_config = cfg.freeze
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Cache Folder (Made When Missing)
        # ------------------------------------------------------------
        # CORE's Na__AppData::NA_PATH_CACHE_IMAGES when loaded; otherwise the
        # same folder worked out from this file (offline tests).
        def self.cache_dir
            app = defined?(Na__SketchUpNotepad::Na__AppData) ? Na__SketchUpNotepad::Na__AppData : nil
            dir = app && app.const_defined?(:NA_PATH_CACHE_IMAGES) ? app::NA_PATH_CACHE_IMAGES.to_s : File.join(NA_MODULES_ROOT, NA_CACHE_RELATIVE)
            dir = dir.tr('\\', '/')
            FileUtils.mkdir_p(dir) unless File.directory?(dir)
            dir
        end
        # ---------------------------------------------------------------

        # FUNCTION | One Picture's Cache File Path
        # ------------------------------------------------------------
        def self.cache_path(id, format)
            File.join(self.cache_dir, "#{id}#{NA_CACHE_TAG}.#{format}")
        end
        # ---------------------------------------------------------------

        # FUNCTION | A file:/// URL the Page Can Show
        # ------------------------------------------------------------
        def self.file_url(path)
            parts = File.expand_path(path).tr('\\', '/').split('/')
            encoded = parts.map do |seg|
                seg =~ /\A[A-Za-z]:\z/ ? seg : seg.gsub(/[^A-Za-z0-9\-._~]/) { |c| c.bytes.map { |b| format('%%%02X', b) }.join }
            end
            "file:///#{encoded.join('/')}"
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Model Data (One Dictionary per Picture)
# -----------------------------------------------------------------------------

        # FUNCTION | The Dictionary Name for a Picture Id
        # ------------------------------------------------------------
        def self.dict_name(id)
            "#{id}#{NA_DICT_SUFFIX}"
        end
        # ---------------------------------------------------------------

        # FUNCTION | Every Picture Id the Model Holds, Sorted
        # ------------------------------------------------------------
        def self.ids_in_model(model)
            return [] unless model
            dicts = model.attribute_dictionaries
            return [] unless dicts
            ids = []
            dicts.each { |d| m = NA_DICT_PATTERN.match(d.name.to_s); ids << m[1] if m }
            ids.sort
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Picture's Checked Record, or nil
        # ------------------------------------------------------------
        def self.read_record(model, id)
            return nil unless model
            json = model.get_attribute(self.dict_name(id), NA_RECORD_KEY, nil)
            return nil unless json.is_a?(String) && !json.empty?
            rec = Na__ImageEncoder.validate_record(json)
            return nil if rec[:schema] > Na__ImageEncoder::NA_SCHEMA        # <-- Newer layout: "nothing remembered", never a crash (note 17)
            rec
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} record #{id} unreadable: #{e.message}"
            nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Picture's Data Chunks, by Index (Never by each)
        # ------------------------------------------------------------
        def self.read_chunks(model, id, count)
            name = self.dict_name(id)
            (1..count).map { |i| model.get_attribute(name, format(NA_CHUNK_KEY, i), nil) }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Write an Encoded Picture (the Caller Holds the Operation)
        # ------------------------------------------------------------
        # Any older dictionary of the same id is removed first, so no stale
        # chunk survives.
        def self.write_encoded(model, encoded)
            id   = encoded['record']['NotepadImage__Record__Id']
            name = self.dict_name(id)
            self.delete_image_data(model, id)
            model.set_attribute(name, NA_RECORD_KEY, JSON.generate(encoded['record']))
            encoded['chunks'].each_with_index do |chunk, i|
                model.set_attribute(name, format(NA_CHUNK_KEY, i + 1), chunk)
            end
            id
        end
        # ---------------------------------------------------------------

        # FUNCTION | Remove One Picture's Dictionary
        # ------------------------------------------------------------
        def self.delete_image_data(model, id)
            dicts = model.attribute_dictionaries
            return false unless dicts && dicts[self.dict_name(id)]
            dicts.delete(self.dict_name(id))
            true
        end
        # ---------------------------------------------------------------

        # FUNCTION | A New Id, Free in This Model and in the Cache
        # ------------------------------------------------------------
        def self.new_id(model)
            taken = self.ids_in_model(model)
            20.times do
                id = "IMG_#{SecureRandom.hex(4)}"
                next if taken.include?(id)
                next if %w[png jpg].any? { |f| File.file?(self.cache_path(id, f)) }
                return id
            end
            raise 'No free picture id after 20 tries.'
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Cache Files
# -----------------------------------------------------------------------------

        # FUNCTION | The Cache File for a Picture, Rebuilt From the Model When Missing
        # ------------------------------------------------------------
        # Contract 4.2. A cache file whose byte count differs from the record
        # is rebuilt too. The file time is touched: it is in use.
        # @return [String, nil] absolute path with forward slashes, or nil when
        #                       the model holds no such picture (or its data fails)
        def self.ensure_cached(id, model = self.na_active_model)
            path, _rebuilt = self.na_ensure_cached(id, model)
            path
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | ensure_cached, Also Saying Whether It Rebuilt
        # ------------------------------------------------------------
        def self.na_ensure_cached(id, model)
            rec = self.read_record(model, id)
            return [nil, false] unless rec
            path = self.cache_path(id, rec[:format])
            if File.file?(path) && File.size(path) == rec[:byte_count]
                self.na_touch(path)
                return [path, false]
            end
            chunks = self.read_chunks(model, id, rec[:chunk_count])
            Na__ImageEncoder.decode(model.get_attribute(self.dict_name(id), NA_RECORD_KEY), chunks, path)
            [path, true]
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} #{id} could not be rebuilt: #{e.message}"
            [nil, false]
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Cache File Already on This PC (Any Format), or nil
        # ------------------------------------------------------------
        def self.cached_file(id)
            %w[png jpg].map { |f| self.cache_path(id, f) }.find { |p| File.file?(p) }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Delete Cache Files Unused for N Days (Cache Only)
        # ------------------------------------------------------------
        # @return [Integer] how many were deleted
        def self.purge_cache(days = self.config[:purge_after_days], now = Time.now)
            return 0 unless days.to_i > 0
            cutoff  = now - days.to_i * 86_400
            deleted = 0
            Dir.glob(File.join(self.cache_dir, 'IMG_*')).each do |p|
                base = File.basename(p)
                next unless File.file?(p)
                if base.end_with?('.writing')
                    (File.delete(p); deleted += 1) if File.mtime(p) < now - 3600 rescue nil   # <-- A write cut short
                    next
                end
                next unless NA_CACHE_PATTERN.match?(base)
                next unless File.mtime(p) < cutoff
                begin
                    File.delete(p)
                    deleted += 1
                rescue StandardError => e
                    puts "#{NA_LOG_PREFIX} could not purge #{base}: #{e.message}"
                end
            end
            deleted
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

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Manifest
# -----------------------------------------------------------------------------

        # FUNCTION | Every Picture of the Model, Cached, as Page Entries
        # ------------------------------------------------------------
        # Contract 4.2: an array of hashes (string keys, the page's names).
        def self.manifest(model = self.na_active_model)
            entries = []
            self.ids_in_model(model).each do |id|
                rec = self.read_record(model, id)
                next unless rec
                path, _rebuilt = self.na_ensure_cached(id, model)
                entries << {
                    'id'      => id,
                    'url'     => path ? self.file_url(path) : nil,
                    'path'    => path,
                    'format'  => rec[:format],
                    'width'   => rec[:width],
                    'height'  => rec[:height],
                    'bytes'   => rec[:byte_count],
                    'created' => rec[:created_utc],
                    'caption' => rec[:caption],
                    'cached'  => !path.nil?
                }
            end
            entries.sort_by { |e| [e['created'].to_s, e['id']] }
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Whole Payload the Page Receives
        # ------------------------------------------------------------
        def self.manifest_payload(model = self.na_active_model)
            cfg = self.config
            {
                'schema'     => 1,
                'modelTitle' => model ? model.title.to_s : '',
                'config'     => {
                    'pngKeepMaxBytes'  => cfg[:png_keep_max_bytes],
                    'jpegKeepMaxBytes' => cfg[:jpeg_keep_max_bytes],
                    'jpegQuality'      => cfg[:jpeg_quality],
                    'maxEdgePx'        => cfg[:max_edge_px],
                    'maxImageBytes'    => cfg[:max_image_bytes],
                    'purgeAfterDays'   => cfg[:purge_after_days]
                },
                'images'     => self.manifest(model)
            }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Store, Adopt, Remove
# -----------------------------------------------------------------------------

        # FUNCTION | Store Picture Bytes: Cache File, Then the Model, One Operation
        # ------------------------------------------------------------
        # @return [Hash] the picture's manifest entry
        # @raise  [ArgumentError] a reason the person can read
        def self.store_bytes(model, bytes, source_name: '', caption: '')
            raise ArgumentError, 'There is no model open.' unless model
            id      = self.new_id(model)
            encoded = Na__ImageEncoder.encode_bytes(bytes, id: id, source_name: source_name, caption: caption,
                                                           max_bytes: self.config[:max_image_bytes])
            format  = encoded['record']['NotepadImage__Record__Format']
            path    = self.cache_path(id, format)
            self.na_write_file_atomic(path, bytes)
            begin
                self.na_in_operation(model, NA_OP_ADD) { self.write_encoded(model, encoded) }
            rescue StandardError
                File.delete(path) if File.file?(path) rescue nil           # <-- The model refused it: leave no orphan cache file
                raise
            end
            self.na_entry(model, id) || raise(ArgumentError, 'The picture was stored but could not be read back.')
        end
        # ---------------------------------------------------------------

        # FUNCTION | Keep Pictures the Note Names but This Model Lacks
        # ------------------------------------------------------------
        # From this PC's cache, in one operation.
        # @return [Hash] { adopted: [ids], missing: [ids] }
        def self.adopt(model, ids)
            raise ArgumentError, 'There is no model open.' unless model
            held    = self.ids_in_model(model)
            wanted  = Array(ids).map(&:to_s).select { |id| id =~ Na__ImageEncoder::NA_ID_PATTERN }.uniq - held
            adopted = []
            missing = []
            encoded = []
            wanted.each do |id|
                file = self.cached_file(id)
                if file
                    begin
                        encoded << Na__ImageEncoder.encode(file, id: id, source_name: File.basename(file), max_bytes: self.config[:max_image_bytes])
                        adopted << id
                    rescue StandardError => e
                        puts "#{NA_LOG_PREFIX} #{id} could not be adopted: #{e.message}"
                        missing << id
                    end
                else
                    missing << id
                end
            end
            unless encoded.empty?
                self.na_in_operation(model, NA_OP_ADOPT) { encoded.each { |enc| self.write_encoded(model, enc) } }
            end
            { adopted: adopted, missing: missing }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Remove Pictures the Note No Longer Names (After the Page's Confirm)
        # ------------------------------------------------------------
        # Ruby checks again: an id the text still names is never removed.
        # @return [Array<String>] the ids removed
        def self.remove_unused(model, ids, text)
            raise ArgumentError, 'There is no model open.' unless model
            still   = self.ids_in_text(text)
            targets = Array(ids).map(&:to_s).uniq.select { |id| self.ids_in_model(model).include?(id) && !still.include?(id) }
            return [] if targets.empty?
            self.na_in_operation(model, NA_OP_REMOVE) { targets.each { |id| self.delete_image_data(model, id) } }
            targets
        end
        # ---------------------------------------------------------------

        # FUNCTION | Picture Ids a Note's Text Names, in Order, Once Each
        # ------------------------------------------------------------
        def self.ids_in_text(text)
            text.to_s.scan(NA_TOKEN_PATTERN).flatten.uniq
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Manifest Entry
        # ------------------------------------------------------------
        def self.na_entry(model, id)
            self.manifest(model).find { |e| e['id'] == id }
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
# REGION | Clipboard
# -----------------------------------------------------------------------------

        # FUNCTION | Copy Pictures to the Clipboard, From the Cache or Rebuilt
        # ------------------------------------------------------------
        # One picture: the picture. Several: each in turn (Win+V history),
        # then a file-drop list of them all. The block gets
        # { ok:, count:, rebuilt:, history_enabled:, message: }.
        def self.copy_to_clipboard(model, ids, &done)
            paths   = []
            rebuilt = 0
            lost    = []
            Array(ids).map(&:to_s).uniq.each do |id|
                path, was_rebuilt = self.na_ensure_cached(id, model)
                if path
                    paths << path
                    rebuilt += 1 if was_rebuilt
                else
                    lost << id
                end
            end
            if paths.empty?
                done&.call({ ok: false, count: 0, rebuilt: 0, history_enabled: nil,
                             message: lost.empty? ? 'Nothing selected to copy.' : "These pictures are not in this model: #{lost.join(', ')}" })
                return nil
            end
            steps = paths.map { |p| { kind: :image, path: p } }
            steps << { kind: :files, paths: paths } if paths.length > 1 && self.config[:end_with_file_list]
            delay = paths.length > 1 ? self.config[:sequence_delay_ms] : 0
            Na__Clipboard.run_sequence(steps, delay) do |r|
                note = lost.empty? ? '' : " #{lost.length} could not be found in this model."
                done&.call({ ok: r[:ok], count: paths.length, rebuilt: rebuilt, history_enabled: r[:history_enabled],
                             message: r[:ok] ? note.strip : "#{r[:message]}#{note}" })
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Dialog Hooks (Contract 4.2)
# -----------------------------------------------------------------------------

        # FUNCTION | Register the Page's Callbacks (Once per Dialog)
        # ------------------------------------------------------------
        def self.register_callbacks(dialog)
            @na_dialog = dialog

            self.na_add_callback(dialog, 'Na__Notepad__Images__Store') do |data|
                req = data['requestId'].to_s
                begin
                    base64 = self.na_collect_part(data)
                    if base64                                                # <-- nil: more pieces to come
                        model = self.na_model_for_token(data['modelToken'], 'The model this note belongs to has closed: the picture was not kept.')
                        bytes = self.na_decode_base64(base64)
                        entry = self.store_bytes(model, bytes, source_name: data['name'].to_s, caption: data['caption'].to_s)
                        self.na_js('onStored', { 'requestId' => req, 'ok' => true, 'id' => entry['id'], 'image' => entry, 'message' => '' })
                        self.push_manifest
                    end
                rescue ArgumentError => e
                    @na_uploads.delete(req)
                    self.na_js('onStored', { 'requestId' => req, 'ok' => false, 'id' => nil, 'image' => nil, 'message' => e.message })
                end
            end

            self.na_add_callback(dialog, 'Na__Notepad__Images__Copy') do |data|
                req = data['requestId'].to_s
                self.copy_to_clipboard(self.na_model_for_token(data['modelToken']), data['ids']) do |r|
                    self.na_js('onCopied', { 'requestId' => req, 'ok' => r[:ok], 'count' => r[:count], 'rebuilt' => r[:rebuilt],
                                             'historyEnabled' => r[:history_enabled], 'message' => r[:message] })
                end
            end

            self.na_add_callback(dialog, 'Na__Notepad__Images__Adopt') do |data|
                result = self.adopt(self.na_model_for_token(data['modelToken']), data['ids'])
                self.na_js('onAdopted', { 'adopted' => result[:adopted], 'missing' => result[:missing] })
                self.push_manifest unless result[:adopted].empty?
            end

            self.na_add_callback(dialog, 'Na__Notepad__Images__RemoveUnused') do |data|
                removed = self.remove_unused(self.na_model_for_token(data['modelToken']), data['ids'], data['text'])
                self.na_js('onRemoved', { 'ok' => true, 'removed' => removed,
                                          'message' => removed.empty? ? 'Nothing was removed.' : "Removed #{removed.length} unused picture#{removed.length == 1 ? '' : 's'} from this model (Edit > Undo brings them back)." })
                self.push_manifest
            end

            self.na_add_callback(dialog, 'Na__Notepad__Images__RequestManifest') { |_data| self.push_manifest }

            self.na_add_callback(dialog, 'Na__Notepad__Images__OpenCacheFolder') do |_data|
                url = self.file_url(self.cache_dir)
                UI.start_timer(0, false) { UI.openURL(url) }                    # <-- Shell calls deferred out of the callback (note 15)
            end
            true
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Page Is Ready, or the Model Changed: Cache, Purge, Manifest
        # ------------------------------------------------------------
        def self.on_dialog_ready(dialog)
            @na_dialog = dialog if dialog
            payload = self.manifest_payload                                  # <-- Rebuilds missing cache files and touches the used ones FIRST
            today   = Time.now.strftime('%Y-%m-%d')
            if @na_purged_day != today
                @na_purged_day = today
                count = self.purge_cache
                puts "#{NA_LOG_PREFIX} purged #{count} cache file#{count == 1 ? '' : 's'} unused for #{self.config[:purge_after_days]} days" if count > 0
            end
            self.na_js('receiveManifest', payload)
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} on_dialog_ready failed: #{e.message}"
        end
        # ---------------------------------------------------------------

        # FUNCTION | Send the Manifest to the Page
        # ------------------------------------------------------------
        def self.push_manifest(dialog = @na_dialog)
            @na_dialog = dialog if dialog
            self.na_js('receiveManifest', self.manifest_payload)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Bridge Helpers
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | CORE's Dialog Manager, When It Is Loaded
        # ------------------------------------------------------------
        def self.na_manager
            return nil unless Na__SketchUpNotepad.const_defined?(:Na__DialogManager, false)
            manager = Na__SketchUpNotepad::Na__DialogManager
            manager.respond_to?(:Na__Dialog__AddCallback) && manager.respond_to?(:Na__Dialog__CallJs) ? manager : nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Register One Page Callback (Through CORE When Loaded)
        # ------------------------------------------------------------
        # The block gets the payload as a Hash. A failure goes to the console
        # and to the page's onError, so the page never waits on a dead request.
        def self.na_add_callback(dialog, name, &block)
            short   = name.sub('Na__Notepad__Images__', '')
            manager = self.na_manager
            if manager
                manager.Na__Dialog__AddCallback(dialog, name) do |data|
                    self.na_guard(short) { block.call(data.is_a?(Hash) ? data : {}) }
                end
            else
                dialog.add_action_callback(name) do |_ctx, json = nil|
                    self.na_guard(short) { block.call(self.na_parse(json)) }
                    nil                                                      # <-- Small returns only (note 15)
                end
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Call window.Na__Notepad.Images.<fn>(payload) When Visible
        # ------------------------------------------------------------
        # Through CORE's one funnel (Na__Dialog__CallJs) when it is loaded.
        def self.na_js(fn, payload)
            name    = fn.to_s.gsub(/[^A-Za-z0-9_]/, '')
            manager = self.na_manager
            return manager.Na__Dialog__CallJs("Na__Notepad.Images.#{name}", payload) if manager
            dialog = @na_dialog
            return false unless dialog && (!dialog.respond_to?(:visible?) || dialog.visible?)
            json = JSON.generate(payload)
            dialog.execute_script("#{NA_JS_TARGET} && typeof window.Na__Notepad.Images.#{name} === 'function' && window.Na__Notepad.Images.#{name}(#{json});")
            true
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Parse the Page's JSON Payload (a Hash Always)
        # ------------------------------------------------------------
        def self.na_parse(json)
            return json if json.is_a?(Hash)
            s = json.to_s.dup
            s.force_encoding('UTF-8')
            s = s.scrub('?') unless s.valid_encoding?
            data = s.empty? ? {} : JSON.parse(s)
            data.is_a?(Hash) ? data : {}
        rescue JSON::ParserError
            {}
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Gather a Picture Sent in Pieces; the Whole base64 When Complete
        # ------------------------------------------------------------
        # Payload { requestId, part (0-based), parts, base64 }. One piece
        # (parts 1 or absent) returns at once. Pieces may arrive in any order.
        # @return [String, nil] nil while pieces are still to come
        def self.na_collect_part(data)
            piece = data['base64'].to_s.sub(/\Adata:[^,]*,/, '')            # <-- A data URL is accepted too
            parts = data['parts'].to_i
            return piece if parts <= 1
            raise ArgumentError, 'The picture arrived in too many pieces.' if parts > NA_UPLOAD_MAX_PARTS
            req   = data['requestId'].to_s
            index = data['part'].to_i
            raise ArgumentError, 'A picture piece arrived without its request id.' if req.empty?
            now = Time.now
            @na_uploads.delete_if { |_k, u| now - u[:at] > NA_UPLOAD_MAX_AGE }
            upload = (@na_uploads[req] ||= { parts: Array.new(parts), at: now })
            if upload[:parts].length != parts || index < 0 || index >= parts
                @na_uploads.delete(req)
                raise ArgumentError, 'The picture pieces did not match up: paste it again.'
            end
            upload[:parts][index] = piece
            upload[:at] = now
            return nil if upload[:parts].any?(&:nil?)
            @na_uploads.delete(req)
            upload[:parts].join
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | base64 Text to Bytes, Strictly
        # ------------------------------------------------------------
        def self.na_decode_base64(base64)
            text = base64.to_s.delete("\r\n ")
            raise ArgumentError, 'No picture data arrived.' if text.empty?
            raise ArgumentError, 'The picture data was not valid base64.' unless text.match?(/\A[A-Za-z0-9+\/]*={0,2}\z/) && (text.length % 4).zero?
            text.unpack1('m0')
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Model a Paste Belongs To
        # ------------------------------------------------------------
        # CORE's token names the model the page was showing; when that model
        # has closed the paste is refused. No token: the model the page shows.
        def self.na_model_for_token(token, closed_message = 'The model this note belongs to has closed.')
            notes = defined?(Na__SketchUpNotepad::Na__ModelNotes) ? Na__SketchUpNotepad::Na__ModelNotes : nil
            if notes && notes.respond_to?(:Na__Notes__ModelForToken) && !token.to_s.empty?
                model = notes.Na__Notes__ModelForToken(token.to_s)
                raise ArgumentError, closed_message unless model
                return model
            end
            self.na_active_model
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Broad Rescue at the Callback Boundary Only (Note 15)
        # ------------------------------------------------------------
        def self.na_guard(name)
            yield
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} #{name} failed: #{e.class}: #{e.message}"
            puts e.backtrace.first(6).join("\n") if e.backtrace
            self.na_js('onError', { 'action' => name, 'message' => e.message })
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Model the Page Shows, or nil
        # ------------------------------------------------------------
        # CORE's Na__Dialog__Model: with two models open in SketchUp 2027 the
        # page may show one that is not the active one. Without CORE (offline
        # tests of this file alone): the active model.
        def self.na_active_model
            manager = Na__SketchUpNotepad.const_defined?(:Na__DialogManager, false) ? Na__SketchUpNotepad::Na__DialogManager : nil
            return manager.Na__Dialog__Model if manager && manager.respond_to?(:Na__Dialog__Model)
            defined?(Sketchup) && Sketchup.respond_to?(:active_model) ? Sketchup.active_model : nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end
