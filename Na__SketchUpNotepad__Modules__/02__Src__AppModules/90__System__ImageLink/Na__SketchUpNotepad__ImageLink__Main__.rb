# =============================================================================
# NA SKETCHUP NOTEPAD - IMAGE LINK - MAIN
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__ImageLink__Main__.rb
# NAMESPACE  : Na__SketchUpNotepad::Na__ImageLink
# MODULE     : Na__ImageLink (module functions)
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Picture files from other plugins (first, Noble 3D Tools' Image
#              Viewer) into the note, through the same pipeline as a paste
# CREATED    : 11-Dec-2026 (Notepad 1.0.5)
#
# DESCRIPTION:
# - Adam, 11-Dec-2026: "Add a API so my image viewer plugin can pass and embed
#   and image ... image viewer -> notebook / notebook <- Fetches from current
#   image visible ... treat it the same way as a pasted image so cache it etc
#   so it integrates into the same pipeline".
# - PUSH (another plugin sends a file): Na__ImageLink__InsertFile(path). The
#   file's bytes go to the page as base64 in pieces; the page makes a File of
#   them and hands it to Na__Notepad.Images.addFiles, the paste and drop
#   route, so the picture is readied (size, format, EXIF), kept in the cache
#   and the model, and its token goes in on its own line, exactly as a paste.
# - PULL (the Notepad's Fetch Image button): Na__Notepad__ImageLink__Fetch,
#   behind defined? and respond_to?. From 1.0.7 (Adam: "Fetch in notpad should
#   always fetch with markups if any") it asks the viewer's RequestFetch, which
#   sends the whole picture baked with its marks (InsertBytes, "Marked Up: ...")
#   or the file when nothing is drawn on it (InsertFile). An older viewer
#   without RequestFetch: its CurrentImage file, sent the same way.
# - SNAPSHOT (Adam, 11-Dec-2026: "takes the current zoom level and any markup
#   elements / dims / anyt otherlays from the image viewer, bakes a image and
#   passes that to the notebook ... label the image chip as a Marked Up
#   image"): the viewer bakes the view and calls Na__ImageLink__InsertBytes
#   with a caption "Marked Up: <photo> at <zoom>%" when anything is drawn on
#   it (none when nothing is). The caption is kept with the picture and in
#   its token, and the card reads "Marked Up Image NN". The Notepad's Fetch
#   Snapshot (right-click) asks the viewer to do the same.
# - WHERE: Notepad open and ready, at the last caret. Closed or loading: the
#   window opens and the picture goes at the end of the note once the notes
#   are there; anything that waited over a minute is dropped (as LibraryAsset).
# - Nothing here writes the model: the page's addFiles asks ImageStore, which
#   keeps the picture in one undoable operation.
#
# RUBY CALLBACKS : Na__Notepad__ImageLink__Fetch, Na__Notepad__ImageLink__FetchSnapshot
# PAGE CALLS     : Na__Notepad.ImageLink.receivePart({ requestId, index, count,
#                  data, name, caption, place, source })
#
# =============================================================================

module Na__SketchUpNotepad
    module Na__ImageLink

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_CALLBACK__FETCH = 'Na__Notepad__ImageLink__Fetch'                unless defined?(NA_CALLBACK__FETCH)
        NA_CALLBACK__SNAP  = 'Na__Notepad__ImageLink__FetchSnapshot'        unless defined?(NA_CALLBACK__SNAP)
        NA_JS_RECEIVE      = 'Na__Notepad.ImageLink.receivePart'            unless defined?(NA_JS_RECEIVE)
        NA_EXTENSIONS      = %w[.png .jpg .jpeg .webp .gif .bmp].freeze     unless defined?(NA_EXTENSIONS)        # <-- What the page's readying can decode
        NA_MAX_FILE_BYTES  = 40 * 1024 * 1024                               unless defined?(NA_MAX_FILE_BYTES)    # <-- A file bigger than this is refused before reading
        NA_PART_CHARS      = 1_000_000                                      unless defined?(NA_PART_CHARS)        # <-- base64 characters per execute_script, as the paste's upload
        NA_WAIT_S          = 60                                             unless defined?(NA_WAIT_S)

        @na_waiting = [] unless defined?(@na_waiting)
        @na_serial  = 0  unless defined?(@na_serial)

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Dialog Wiring (called by the Dialog Manager)
# -----------------------------------------------------------------------------

        # FUNCTION | Register the Fetch Image Callback
        # ------------------------------------------------------------
        def self.register_callbacks(dialog)
            manager = Na__SketchUpNotepad::Na__DialogManager
            manager.Na__Dialog__AddCallback(dialog, NA_CALLBACK__FETCH) do |_payload|
                result = self.Na__ImageLink__FetchFromViewer
                manager.Na__Dialog__Status(result[:message], result[:ok] ? 'info' : 'error')
            end
            manager.Na__Dialog__AddCallback(dialog, NA_CALLBACK__SNAP) do |_payload|
                result = self.Na__ImageLink__FetchSnapshot
                manager.Na__Dialog__Status(result[:message], result[:ok] ? 'info' : 'error')
            end
            true
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Page Has the Model's Notes: Send the Pictures That Waited
        # ------------------------------------------------------------
        def self.on_dialog_ready(_dialog)
            waiting     = @na_waiting
            @na_waiting = []
            now         = Time.now.to_f
            waiting.each do |item|
                next if now - item[:at] > NA_WAIT_S

                self.na_send_parts(item[:parts])
            end
            true
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Put a Picture File in the Note, as a Paste Would
        # ------------------------------------------------------------
        # @param path    [String] a picture file on this PC
        # @param source  [String] who sent it, for the status line
        # @param caption [String] kept with the picture and in its token
        # @return [Hash] { ok:, message: } for the sender's status line
        # ------------------------------------------------------------
        def self.Na__ImageLink__InsertFile(path, source: 'Image Viewer', caption: '')
            check = self.Na__ImageLink__CheckFile(path)
            return check unless check[:ok]

            self.na_insert(File.binread(check[:path]), File.basename(check[:path]), caption, source)
        rescue StandardError => error
            { ok: false, message: "The picture could not be sent: #{error.class}: #{error.message}" }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Put a Picture Made in Memory in the Note (the Viewer's Snapshot)
        # ------------------------------------------------------------
        # @param bytes   [String] the picture file's bytes (PNG for a Snapshot)
        # @param name    [String] its file name; the extension says its type
        # @param caption [String] "Marked Up: ..." makes its card a Marked Up Image
        # @return [Hash] { ok:, message: }
        # ------------------------------------------------------------
        def self.Na__ImageLink__InsertBytes(bytes, name, caption: '', source: 'Image Viewer')
            data  = bytes.to_s.b
            label = File.basename(name.to_s)
            return { ok: false, message: 'The picture was empty.' } if data.empty?
            return { ok: false, message: "#{label} is not a PNG, JPEG, WebP, GIF or BMP picture." } unless NA_EXTENSIONS.include?(File.extname(label).downcase)
            return { ok: false, message: "#{label} is over #{NA_MAX_FILE_BYTES / 1024 / 1024} MB." } if data.bytesize > NA_MAX_FILE_BYTES

            self.na_insert(data, label, caption, source)
        rescue StandardError => error
            { ok: false, message: "The picture could not be sent: #{error.class}: #{error.message}" }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Ask the Image Viewer to Bake What It Shows (Fetch Snapshot)
        # ------------------------------------------------------------
        # The picture comes back through Na__ImageLink__InsertBytes.
        # @return [Hash] { ok:, message: }
        def self.Na__ImageLink__FetchSnapshot
            viewer = self.na_image_viewer(:Na__ImageViewer__RequestSnapshot)
            return { ok: false, message: "Fetch Snapshot needs Noble 3D Tools' Image Viewer, which is not loaded." } unless viewer

            self.na_viewer_answer(viewer.Na__ImageViewer__RequestSnapshot, 'Fetch Snapshot')
        end
        # ---------------------------------------------------------------

        # FUNCTION | Fetch the Picture the Image Viewer Shows, With Its Marks
        # ------------------------------------------------------------
        # Adam, 11-Dec-2026, after a Fetch arrived without its polygon, arrow and
        # handwriting: "Fetch in notpad should always fetch with markups if any".
        # - A viewer with RequestFetch (Noble 3D Tools 0.9.56 on) bakes the whole
        #   picture with every mark and sends it back through InsertBytes
        #   ("Marked Up: ..."), or sends the file itself through InsertFile when
        #   nothing is drawn on it. Its answer here is only "asked".
        # - An older viewer has only CurrentImage: the file, as in 1.0.5.
        # - A viewer that has RequestFetch but fails is reported, never quietly
        #   swapped for the file without its marks.
        # @return [Hash] { ok:, message: }
        def self.Na__ImageLink__FetchFromViewer
            marked = self.na_image_viewer(:Na__ImageViewer__RequestFetch)
            return self.na_viewer_answer(marked.Na__ImageViewer__RequestFetch, 'Fetch Image') if marked

            viewer = self.na_image_viewer
            return { ok: false, message: "Fetch Image needs Noble 3D Tools' Image Viewer, which is not loaded." } unless viewer

            path = viewer.Na__ImageViewer__CurrentImage
            return { ok: false, message: 'Open the Image Viewer on a picture first, then Fetch Image.' } if path.to_s.empty?

            self.Na__ImageLink__InsertFile(path, source: 'Image Viewer')
        rescue StandardError => error
            { ok: false, message: "The Image Viewer could not fetch the picture: #{error.class}: #{error.message}" }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Is This a Picture File the Page Can Ready? (Pure but for File)
        # ------------------------------------------------------------
        # @return [Hash] { ok:, path:, message: }
        def self.Na__ImageLink__CheckFile(path)
            native = path.to_s.strip
            return { ok: false, message: 'No picture file was given.' } if native.empty?
            return { ok: false, message: "The picture file is not there: #{native}" } unless File.file?(native)

            ext = File.extname(native).downcase
            unless NA_EXTENSIONS.include?(ext)
                return { ok: false, message: "#{File.basename(native)} is not a PNG, JPEG, WebP, GIF or BMP picture." }
            end
            size = File.size(native)
            return { ok: false, message: "#{File.basename(native)} is empty." } if size.zero?
            return { ok: false, message: "#{File.basename(native)} is over #{NA_MAX_FILE_BYTES / 1024 / 1024} MB." } if size > NA_MAX_FILE_BYTES

            { ok: true, path: native, message: '' }
        end
        # ---------------------------------------------------------------

        # FUNCTION | The File's Bytes as Page Calls (Pure)
        # ------------------------------------------------------------
        # @return [Array<Hash>] { requestId, index, count, data, name, caption, source }
        def self.Na__ImageLink__Parts(bytes, name, source, caption = '')
            base64 = [bytes.to_s].pack('m0')
            pieces = base64.empty? ? [''] : (0...base64.length).step(NA_PART_CHARS).map { |at| base64[at, NA_PART_CHARS] }   # <-- Not a regex: {1,1000000} is over Ruby's repeat limit
            @na_serial += 1
            request = "LNK_#{Time.now.to_i.to_s(36)}_#{@na_serial}"
            pieces.each_with_index.map do |data, index|
                { requestId: request, index: index, count: pieces.length, data: data, name: name.to_s, caption: caption.to_s, source: source.to_s }
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Private Helpers
# -----------------------------------------------------------------------------

        # The window open, the parts sent at the caret, or kept for the end of
        # the note while the page loads.
        def self.na_insert(bytes, name, caption, source)
            return { ok: false, message: 'No model is open, so the picture has no note to go in.' } unless Sketchup.active_model

            manager = Na__SketchUpNotepad::Na__DialogManager
            return { ok: false, message: 'The Notepad could not open.' } unless manager.Na__Dialog__Show

            parts = self.Na__ImageLink__Parts(bytes, name, source, caption)
            unless self.na_send_parts(parts.map { |part| part.merge(place: 'caret') })   # <-- false while the page loads
                @na_waiting << { parts: parts.map { |part| part.merge(place: 'end') }, at: Time.now.to_f }
            end
            { ok: true, message: "#{name}: sent to the Notepad." }
        end

        # Every part in order; false (nothing sent) when the page is not ready.
        def self.na_send_parts(parts)
            manager = Na__SketchUpNotepad::Na__DialogManager
            parts.each_with_index do |part, index|
                sent = manager.Na__Dialog__CallJs(NA_JS_RECEIVE, part)
                return false if !sent && index.zero?
            end
            true
        end

        # The viewer's { ok:, message: } as the status line reads it (symbol or
        # string keys); anything else is said plainly.
        def self.na_viewer_answer(answer, what)
            return { ok: false, message: "The Image Viewer gave no answer to #{what}." } unless answer.is_a?(Hash)

            ok      = answer.key?(:ok) ? answer[:ok] : answer['ok']
            message = answer.key?(:message) ? answer[:message] : answer['message']
            text    = message.to_s
            text    = (ok == true ? "Asked the Image Viewer for #{what}." : "#{what}: the Image Viewer could not do it.") if text.empty?
            { ok: ok == true, message: text }
        end

        # Noble 3D Tools' Image Viewer when it answers to `method`, or nil.
        def self.na_image_viewer(method = :Na__ImageViewer__CurrentImage)
            return nil unless defined?(::Na__Noble3dModellingTools::Na__ImageCarousel__DialogManager)

            viewer = ::Na__Noble3dModellingTools::Na__ImageCarousel__DialogManager
            viewer.respond_to?(method) ? viewer : nil
        end

# endregion -------------------------------------------------------------------

    end # module Na__ImageLink
end # module Na__SketchUpNotepad

# =============================================================================
# END OF FILE
# =============================================================================
