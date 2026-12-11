# =============================================================================
# NA NOBLE3D MODELLING TOOLS - IMAGE VIEWER - VIEWPORT CAPTURES IN THE DIALOG
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__ImageCarousel__CaptureDialog__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__ImageCarousel__CaptureDialog
# MODULE     : Na__ImageCarousel__CaptureDialog
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : The Captures gallery's side of the dialog: take a capture, list
#              the model's captures for the page, delete one, and keep the
#              list true to the model through undo, redo and a model change
# CREATED    : 11-Dec-2026
#
# DESCRIPTION:
# - Adam, 11-Dec-2026: "my vision is to have a quick way to capture a image
#   from the sketchup viewport, it appears in the new canvas and allows for
#   marking up, then when ready that image can be baked and passed to the
#   notepad whilst still remaining editable in the image viewer unless delete."
# - THE STORE is Na__ImageCarousel__CaptureStore (the model is the truth, the
#   cache a quick copy). This file only talks to the page and watches.
# - THE LIST goes to the page as window.Na__ImageViewer__OnCapturesListed({
#   captures: [{ path, key, caption, number, width, height }], select, open,
#   taken }), each capture's saved marks just ahead of it (the stores'
#   LoadForPaths, as the folder's photos get theirs). A list the page already
#   has is not sent again.
# - WATCHING (the MANAGER's M3 brief, 10:59; plugin skill note 13 section 3): a ModelObserver
#   on the model the dialog shows (undo and redo) and an AppObserver (a new,
#   opened or activated model, a model closing) only SCHEDULE one refresh with
#   UI.start_timer(0, false): no model write, no operation, nothing heavy in a
#   callback, and every callback body rescued and logged. Attached when the
#   dialog is ready, detached when it closes and on Reload Plugin Data
#   (DialogManager ResetDialog), never attached twice.
# - DELETE asks first (a SketchUp message box), writes the marks held so an
#   undo brings back the latest, deletes in ONE undo step (the store), then
#   answers window.Na__ImageViewer__OnCaptureDeleted({ ok, path, ... }); the
#   page forgets the capture only on ok (board post 7).
# - THE CARD MENU (contract 4.8, Adam 11:38): Duplicate (what is held written
#   first, then ONE undo step through every store's Copy), Rename (SketchUp's
#   input box, one undo step), and a picture baked by the page with every mark
#   for Copy Image (the Notepad's clipboard runner, behind defined?) or Save As
#   (UI.savepanel). The list carries 'abilities' so the page greys what this
#   SketchUp cannot do. Every native box opens from a one-shot UI.start_timer,
#   never inside a page callback, where Windows can hide it behind the dialog
#   (plugin skill note 15).
#
# =============================================================================

require 'json'
require 'tmpdir'
require 'fileutils'
require 'securerandom'

module Na__Noble3dModellingTools
    module Na__ImageCarousel__CaptureDialog

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_LOG_PREFIX = '[Na__ImageCarousel] Captures:'.freeze unless const_defined?(:NA_LOG_PREFIX)
        NA_DEFAULTS_SECTION = 'Na__Noble3dModellingTools__ImageViewer'.freeze unless const_defined?(:NA_DEFAULTS_SECTION)
        NA_CLIP_FOLDER      = 'Na__ImageViewer__ClipboardCopies'.freeze      unless const_defined?(:NA_CLIP_FOLDER)
        NA_PNG_SIGNATURE    = "\x89PNG\r\n\x1A\n".b.freeze                  unless const_defined?(:NA_PNG_SIGNATURE)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module State (Survives Reload Plugin Data)
# -----------------------------------------------------------------------------

        @na_dialog         = nil unless defined?(@na_dialog)
        @na_model          = nil unless defined?(@na_model)                  # <-- The model the model observer is on
        @na_model_observer = nil unless defined?(@na_model_observer)
        @na_app_observer   = nil unless defined?(@na_app_observer)
        @na_app_attached   = false unless defined?(@na_app_attached)
        @na_timer          = nil unless defined?(@na_timer)                  # <-- One refresh booked at a time
        @na_signature      = nil unless defined?(@na_signature)              # <-- The list the page has, to skip a repeat

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Observers: They Only Book a Refresh
# -----------------------------------------------------------------------------

        if defined?(::Sketchup::ModelObserver) && !const_defined?(:Na__ImageCarousel__CaptureModelObserver)
            # Undo and redo can bring a capture back or take one away.
            class Na__ImageCarousel__CaptureModelObserver < ::Sketchup::ModelObserver
                def onTransactionUndo(model)
                    Na__ImageCarousel__CaptureDialog.na_notice(:undo, model)
                end

                def onTransactionRedo(model)
                    Na__ImageCarousel__CaptureDialog.na_notice(:redo, model)
                end
            end
        end

        if defined?(::Sketchup::AppObserver) && !const_defined?(:Na__ImageCarousel__CaptureAppObserver)
            # Another model in front: the gallery follows it.
            class Na__ImageCarousel__CaptureAppObserver < ::Sketchup::AppObserver
                def onNewModel(model)
                    Na__ImageCarousel__CaptureDialog.na_notice(:model, model)
                end

                def onOpenModel(model)
                    Na__ImageCarousel__CaptureDialog.na_notice(:model, model)
                end

                def onActivateModel(model)
                    Na__ImageCarousel__CaptureDialog.na_notice(:model, model)
                end

                def onCloseModel(model)                                      # <-- 2027: let go while it is still valid
                    Na__ImageCarousel__CaptureDialog.na_notice(:close, model)
                end
            end
        end

        # HELPER FUNCTION | Every Observer Notice Lands Here: Book One Refresh
        # ------------------------------------------------------------
        # Never touches the model. A close lets go of that model's observer.
        def self.na_notice(kind, model)
            return unless @na_dialog
            if kind == :close
                na_release_model if na_same_model?(model, @na_model)
                return
            end
            na_schedule_refresh
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} observer notice (#{kind}) failed: #{e.class}: #{e.message}"
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Attach and Detach
# -----------------------------------------------------------------------------

        # FUNCTION | Watch for the Dialog (Ready): Model and App Observers, Once
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureDialog__Attach(dialog)
            @na_dialog    = dialog
            @na_signature = nil                                              # <-- A new page has no list yet
            na_watch_model(::Sketchup.active_model)
            if !@na_app_attached && defined?(Na__ImageCarousel__CaptureAppObserver)
                @na_app_observer ||= Na__ImageCarousel__CaptureAppObserver.new
                ::Sketchup.add_observer(@na_app_observer)
                @na_app_attached = true
            end
            true
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} attach failed: #{e.class}: #{e.message}"
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | Stop Watching (Dialog Closed, Reload Plugin Data)
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureDialog__Detach
            na_stop_timer
            na_release_model
            if @na_app_attached && @na_app_observer
                ::Sketchup.remove_observer(@na_app_observer)
            end
            @na_app_attached = false
            @na_dialog       = nil
            @na_signature    = nil
            true
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} detach failed: #{e.class}: #{e.message}"
            @na_app_attached = false
            @na_dialog       = nil
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | What Is Attached (for the Tests and the Checklist)
        # ------------------------------------------------------------
        def self.Na__ImageCarousel__CaptureDialog__State
            { 'dialog' => !@na_dialog.nil?, 'model' => !@na_model.nil?, 'app' => @na_app_attached, 'timer' => !@na_timer.nil? }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Put the Model Observer on This Model (Off Any Other)
        # ------------------------------------------------------------
        def self.na_watch_model(model)
            return if model.nil?
            return if @na_model && na_same_model?(model, @na_model)
            na_release_model
            return unless defined?(Na__ImageCarousel__CaptureModelObserver)
            @na_model_observer ||= Na__ImageCarousel__CaptureModelObserver.new
            model.add_observer(@na_model_observer)
            @na_model = model
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Take the Model Observer Off (the Model May Be Closing)
        # ------------------------------------------------------------
        def self.na_release_model
            model = @na_model
            @na_model = nil
            return unless model && @na_model_observer
            model.remove_observer(@na_model_observer) if !model.respond_to?(:valid?) || model.valid?
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} could not let go of a model: #{e.class}: #{e.message}"
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Same Model? (More Than Ruby Identity: Plugin Skill Note 13)
        # ------------------------------------------------------------
        def self.na_same_model?(a, b)
            return false if a.nil? || b.nil?
            return true if a.equal?(b)
            a.respond_to?(:guid) && b.respond_to?(:guid) && a.guid == b.guid
        rescue StandardError
            false
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Book One Refresh for When SketchUp Is Idle
        # ------------------------------------------------------------
        def self.na_schedule_refresh
            return if @na_timer
            @na_timer = ::UI.start_timer(0, false) do
                @na_timer = nil
                begin
                    na_watch_model(::Sketchup.active_model)                  # <-- Follow a new model in front
                    Na__ImageCarousel__CaptureDialog__Refresh(@na_dialog, ::Sketchup.active_model) if @na_dialog
                rescue StandardError => e
                    puts "#{NA_LOG_PREFIX} refresh failed: #{e.class}: #{e.message}"
                end
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Cancel a Booked Refresh
        # ------------------------------------------------------------
        def self.na_stop_timer
            ::UI.stop_timer(@na_timer) if @na_timer
            @na_timer = nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The List for the Page
# -----------------------------------------------------------------------------

        # FUNCTION | Send the Model's Captures to the Page (When They Changed)
        # ------------------------------------------------------------
        # Each capture's saved marks go just ahead of the list, as a folder's do.
        # @param force  [Boolean] send even when the page has this list
        # @param select [String, nil] the capture to show (its cache path)
        # @param open   [Boolean] switch to Captures and open Markup with the pen
        # @param taken  [Hash, nil] how a capture went, for the Capture tile
        # @return [Hash, nil] what was sent, or nil when nothing needed sending
        def self.Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: false, select: nil, open: false, taken: nil)
            return nil unless dialog
            entries   = model ? Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__Manifest(model) : []
            shown     = entries.select { |e| e['path'] }
            signature = shown.map { |e| [e['id'], e['number'], e['path'], e['caption']] }   # <-- A rename (or its undo) is a change
            return nil if !force && signature == @na_signature && select.nil? && !open && taken.nil?

            paths   = shown.map { |e| e['path'] }
            payload = {
                'captures' => shown.map { |e| { 'path' => e['path'], 'key' => e['key'], 'caption' => e['caption'], 'number' => e['number'], 'width' => e['width'], 'height' => e['height'] } },
                'select'   => select,
                'open'     => open ? true : false,
                'taken'    => taken,
                'abilities' => na_abilities,
                'limits'   => na_limits                                      # <-- What a clip may be (contract 4.10): the page keeps inside it
            }
            loaded = na_saved_work(model, paths)
            script = +"(function() {\n"
            loaded.each do |fn, map|
                next if map.empty?
                script << "if (window.#{fn}) window.#{fn}(#{map.to_json});\n"
            end
            script << "if (window.Na__ImageViewer__OnCapturesListed) window.Na__ImageViewer__OnCapturesListed(#{payload.to_json});\n})();"
            dialog.execute_script(script)
            @na_signature = signature
            payload
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Captures' Saved Work in Each Store, for the Page
        # ------------------------------------------------------------
        # Never in the way of the list: a store that fails sends nothing.
        def self.na_saved_work(model, paths)
            out = {}
            return out if model.nil? || paths.empty?
            root = begin
                Na__ImageCarousel__ModelPersistence.Na__ImageCarousel__ModelPersistence__LoadFolder(model) if defined?(Na__ImageCarousel__ModelPersistence)
            rescue StandardError
                nil
            end
            [
                ['Na__ImageViewer__OnMarkupLoaded',     :Na__ImageCarousel__MarkupPersistence,    :Na__ImageCarousel__MarkupPersistence__LoadForPaths],
                ['Na__ImageViewer__OnDimensionsLoaded', :Na__ImageCarousel__DimensionPersistence, :Na__ImageCarousel__DimensionPersistence__LoadForPaths],
                ['Na__ImageViewer__OnToolStateLoaded',  :Na__ImageCarousel__ToolStatePersistence, :Na__ImageCarousel__ToolStatePersistence__LoadForPaths]
            ].each do |fn, mod_name, meth|
                next unless Na__Noble3dModellingTools.const_defined?(mod_name)
                store = Na__Noble3dModellingTools.const_get(mod_name)
                next unless store.respond_to?(meth)
                begin
                    map = store.public_send(meth, model, paths, root)
                    out[fn] = map if map.is_a?(Hash)
                rescue StandardError => e
                    puts "#{NA_LOG_PREFIX} #{mod_name} could not read the captures' work: #{e.message}"
                end
            end
            out
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Capture and Delete (the Dialog's Callbacks)
# -----------------------------------------------------------------------------

        # FUNCTION | The One Capture Funnel: Take the View, Show It With the Pen Ready
        # ------------------------------------------------------------
        # The Capture tile, the bar's Capture New and the Capture New Markup
        # command all end here (0.9.57). The capture animation (CaptureFlight)
        # is armed first (its brackets; the viewport's pixels are taken before
        # them, and write_image leaves overlays out),
        # launched after the store answers and BEFORE the list shows the capture
        # (it veils the page's canvas first), and aborted on a failure. Every
        # animation call is guarded: a capture never fails because of it.
        # @return [Hash] the 'taken' answer sent with the list
        def self.Na__ImageCarousel__CaptureDialog__Capture(dialog, model = ::Sketchup.active_model)
            view   = model && model.active_view
            pixels = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__ScreenPixels(view)   # <-- BEFORE the brackets: they must not be in the picture
            na_flight(:Arm, model)
            entry = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__Capture(model, view, pixels: pixels)
            taken = { 'ok' => true, 'path' => entry['path'], 'caption' => entry['caption'],
                      'message' => "#{entry['caption']} taken (#{entry['width']} x #{entry['height']} px)." }
            na_status(taken['message'])
            na_flight(:Launch, dialog, model, entry)
            Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: true, select: entry['path'], open: true, taken: taken)
            taken                                                            # <-- A capture succeeded: this answer is what every caller gets
        rescue StandardError => e
            na_flight(:Abort, model)
            puts "#{NA_LOG_PREFIX} capture failed: #{e.class}: #{e.message}"
            taken = { 'ok' => false, 'message' => "Capture failed: #{e.message}" }
            na_status(taken['message'])
            Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: true, taken: taken) rescue nil
            taken
        end
        # ---------------------------------------------------------------

        # FUNCTION | Clip: Keep the Page's Clip of a Photo, Show It With the Pen Ready
        # ------------------------------------------------------------
        # Contract 4.10 (Adam, 11-Dec-2026). The page baked the part of the
        # photo on screen; it becomes the next capture in one undo step, and
        # the list answers as for a capture ('taken', 'select', 'open'): the
        # left bar switches to Captures, selects the clip and opens Markup with
        # the pen. 'kind' => 'clip' lets the page answer on the Clip button. No
        # capture animation: the picture never left the viewer.
        # @return [Hash] the 'taken' answer sent with the list
        def self.Na__ImageCarousel__CaptureDialog__Clip(dialog, bytes, source, model = ::Sketchup.active_model)
            entry = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__Clip(model, bytes, source)
            taken = { 'ok' => true, 'kind' => 'clip', 'path' => entry['path'], 'caption' => entry['caption'],
                      'message' => "#{entry['caption']} made (#{entry['width']} x #{entry['height']} px). Edit > Undo takes it away." }
            na_status(taken['message'])
            Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: true, select: entry['path'], open: true, taken: taken)
            taken
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} clip failed: #{e.class}: #{e.message}"
            Na__ImageCarousel__CaptureDialog__ClipFailed(dialog, "Not clipped: #{e.message}", model)
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Clip That Could Not Be Kept: Say So on the Clip Button
        # ------------------------------------------------------------
        # @return [Hash] the 'taken' answer sent with the list
        def self.Na__ImageCarousel__CaptureDialog__ClipFailed(dialog, message, model = ::Sketchup.active_model)
            taken = { 'ok' => false, 'kind' => 'clip', 'message' => message.to_s }
            na_status(taken['message'])
            Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: true, taken: taken) rescue nil
            taken
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Delete Button: Ask, Write What Is Held, Delete in One Step
        # ------------------------------------------------------------
        # @param confirm [Proc] asks the person; true to go ahead (a message box in SketchUp)
        # @param flush   [Proc] writes the marks held, so an undo brings back the latest
        # @return [Hash] the answer sent to the page
        def self.Na__ImageCarousel__CaptureDialog__Delete(dialog, path, model = ::Sketchup.active_model, confirm: nil, flush: nil)
            store  = Na__ImageCarousel__CaptureStore
            id     = store.Na__ImageCarousel__CaptureStore__IdForKey(path)
            answer = { 'ok' => false, 'path' => path.to_s }
            record = id && model ? store.Na__ImageCarousel__CaptureStore__ReadRecord(model, id) : nil
            if record.nil?
                answer['message'] = 'This capture is not in the model any more.'
            else
                caption = record[:caption].empty? ? store.Na__ImageCarousel__CaptureStore__Caption(record[:number]) : record[:caption]
                answer['caption'] = caption
                asked = confirm ? confirm.call(caption) : na_ask(caption)
                if !asked
                    answer['cancelled'] = true
                    answer['message']   = 'Not deleted.'
                else
                    flush.call if flush
                    result = store.Na__ImageCarousel__CaptureStore__Delete(model, id)
                    answer.merge!('ok' => true, 'key' => result['key'], 'message' => "#{caption} deleted. Edit > Undo brings it back.")
                end
            end
            na_status(answer['message'])
            na_execute(dialog, 'Na__ImageViewer__OnCaptureDeleted', answer)
            Na__ImageCarousel__CaptureDialog__Refresh(dialog, model) if answer['ok']
            answer
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} delete failed: #{e.class}: #{e.message}"
            answer = { 'ok' => false, 'path' => path.to_s, 'message' => "Not deleted: #{e.message}" }
            na_status(answer['message'])
            na_execute(dialog, 'Na__ImageViewer__OnCaptureDeleted', answer)
            Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: true) rescue nil   # <-- The model is the truth: show what it holds
            answer
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | The Card Menu: Duplicate, Rename, Copy Image, Save As (Contract 4.8)
# -----------------------------------------------------------------------------

        # FUNCTION | Duplicate: Write What Is Held, Then Copy in One Undo Step
        # ------------------------------------------------------------
        # @param flush [Proc] writes the marks held, so the copy has the latest
        # @return [Hash] the answer sent to the page
        def self.Na__ImageCarousel__CaptureDialog__Duplicate(dialog, path, model = ::Sketchup.active_model, flush: nil)
            flush.call if flush
            entry  = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__Duplicate(model, path.to_s)
            answer = { 'ok' => true, 'path' => entry['path'], 'from' => path.to_s, 'caption' => entry['caption'],
                       'message' => "#{entry['caption']} made, with every mark. Edit > Undo takes it away." }
            na_status(answer['message'])
            Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: true, select: entry['path'])
            na_execute(dialog, 'Na__ImageViewer__OnCaptureDuplicated', answer)
            answer
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} duplicate failed: #{e.class}: #{e.message}"
            answer = { 'ok' => false, 'from' => path.to_s, 'message' => "Not duplicated: #{e.message}" }
            na_status(answer['message'])
            Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: true) rescue nil
            na_execute(dialog, 'Na__ImageViewer__OnCaptureDuplicated', answer)
            answer
        end
        # ---------------------------------------------------------------

        # FUNCTION | Rename: Ask for the Name, Keep It in the Model (One Undo Step)
        # ------------------------------------------------------------
        # @param ask [Proc] (caption) -> the new name, or nil when cancelled
        #                   (SketchUp's input box in SketchUp)
        # @return [Hash] the answer sent to the page
        def self.Na__ImageCarousel__CaptureDialog__Rename(dialog, path, model = ::Sketchup.active_model, ask: nil)
            store  = Na__ImageCarousel__CaptureStore
            id     = store.Na__ImageCarousel__CaptureStore__IdForKey(path)
            record = id && model ? store.Na__ImageCarousel__CaptureStore__ReadRecord(model, id) : nil
            answer = { 'ok' => false, 'path' => path.to_s }
            if record.nil?
                answer['message'] = 'This capture is not in the model any more.'
            else
                caption = record[:caption].empty? ? store.Na__ImageCarousel__CaptureStore__Caption(record[:number]) : record[:caption]
                name    = ask ? ask.call(caption) : na_ask_name(caption)
                if name.nil?
                    answer.merge!('cancelled' => true, 'caption' => caption, 'message' => 'Not renamed.')
                else
                    result = store.Na__ImageCarousel__CaptureStore__Rename(model, id, name)
                    answer.merge!('ok' => true, 'caption' => result['caption'], 'changed' => result['changed'],
                                  'message' => result['changed'] ? "Renamed: #{result['caption']}." : 'The name is unchanged.')
                end
            end
            na_status(answer['message'])
            Na__ImageCarousel__CaptureDialog__Refresh(dialog, model, force: true) if answer['changed']
            na_execute(dialog, 'Na__ImageViewer__OnCaptureRenamed', answer)
            answer
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} rename failed: #{e.class}: #{e.message}"
            answer = { 'ok' => false, 'path' => path.to_s, 'message' => "Not renamed: #{e.message}" }
            na_status(answer['message'])
            na_execute(dialog, 'Na__ImageViewer__OnCaptureRenamed', answer)
            answer
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Picture the Page Baked: Onto the Clipboard, or Saved Where Adam Picks
        # ------------------------------------------------------------
        # @param action    [String] 'clipboard' (Copy Image) or 'saveas' (Save As)
        # @param bytes     [String] the PNG, every mark baked in
        # @param name      [String] the file name the page proposes
        # @param pick      [Proc]   (directory, name) -> a path or nil (UI.savepanel in SketchUp)
        # @param clipboard [Module] the Notepad's clipboard runner (a double in the tests)
        # @return [Hash] the answer; a copy still running answers 'pending' and
        #                tells the page itself when the runner reports
        def self.Na__ImageCarousel__CaptureDialog__Baked(dialog, action, bytes, name, pick: nil, clipboard: nil)
            raise ArgumentError, 'The picture did not arrive as a PNG.' unless bytes.to_s.b.start_with?(NA_PNG_SIGNATURE)
            answer = case action.to_s
                     when 'clipboard' then na_copy_image(dialog, bytes, name, clipboard || na_clipboard)
                     when 'saveas'    then na_save_as(bytes, name, pick)
                     else raise ArgumentError, "Nothing to do with a picture for '#{action}'."
                     end
            unless answer['pending']
                na_status(answer['message'])
                na_execute(dialog, 'Na__ImageViewer__OnImageBaked', answer)
            end
            answer
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} #{action} failed: #{e.class}: #{e.message}"
            answer = { 'ok' => false, 'action' => action.to_s, 'message' => "#{action.to_s == 'saveas' ? 'Not saved' : 'Not copied'}: #{e.message}" }
            na_status(answer['message'])
            na_execute(dialog, 'Na__ImageViewer__OnImageBaked', answer)
            answer
        end
        # ---------------------------------------------------------------

        # FUNCTION | Run a Step Once, Outside the Page's Callback
        # ------------------------------------------------------------
        # A native box (message, input, save panel) opened inside an HtmlDialog
        # callback can hide behind the dialog on Windows; a modal pumps events,
        # so the one-shot guard keeps the timer from firing twice (note 15).
        def self.Na__ImageCarousel__CaptureDialog__Defer(&block)
            fired = false
            ::UI.start_timer(0, false) do
                next if fired
                fired = true
                begin
                    block.call
                rescue StandardError => e
                    puts "#{NA_LOG_PREFIX} a deferred step failed: #{e.class}: #{e.message}"
                end
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Copy Image: a Temp PNG Handed to the Notepad's Runner
        # ------------------------------------------------------------
        # The runner reads the file later, from a timer, so the file is deleted
        # only when it reports.
        def self.na_copy_image(dialog, bytes, name, clipboard)
            return { 'ok' => false, 'action' => 'clipboard', 'message' => 'Copy Image needs the SketchUp Notepad, which is not loaded.' } unless clipboard
            dir = File.join(Dir.tmpdir, NA_CLIP_FOLDER)
            FileUtils.mkdir_p(dir)
            na_tidy_folder(dir, 24 * 60 * 60)
            path = File.join(dir, "CLIP_#{SecureRandom.hex(4)}__#{na_safe_name(name)}").tr('\\', '/')
            File.binwrite(path, bytes)
            clipboard.set_image_file(path) do |result|
                File.delete(path) if File.file?(path) rescue nil
                said   = result.is_a?(Hash) ? result : {}
                ok     = said[:ok] == true || said['ok'] == true              # <-- The runner answers with symbol keys; strings tolerated
                answer = { 'ok' => ok, 'action' => 'clipboard',
                           'message' => ok ? 'Copied: paste it anywhere with Ctrl+V.' : "Not copied: #{said[:message] || said['message'] || 'no answer'}" }
                na_status(answer['message'])
                na_execute(dialog, 'Na__ImageViewer__OnImageBaked', answer)
            end
            { 'ok' => true, 'action' => 'clipboard', 'pending' => true, 'file' => path }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Save As: Where Adam Picks, the Folder Remembered
        # ------------------------------------------------------------
        def self.na_save_as(bytes, name, pick)
            dir  = na_save_dir
            file = na_safe_name(name)
            path = pick ? pick.call(dir, file) : ::UI.savepanel('Save Image As', dir, file)
            return { 'ok' => false, 'action' => 'saveas', 'cancelled' => true, 'message' => 'Not saved.' } if path.nil? || path.to_s.strip.empty?
            path = path.to_s.tr('\\', '/')
            path += '.png' unless File.extname(path).casecmp('.png').zero?
            Na__ImageCarousel__CaptureStore.na_write_file_atomic(path, bytes)
            ::Sketchup.write_default(NA_DEFAULTS_SECTION, 'SaveAsDir', File.dirname(path)) if defined?(::Sketchup) && ::Sketchup.respond_to?(:write_default)
            { 'ok' => true, 'action' => 'saveas', 'path' => path, 'message' => "Saved: #{File.basename(path)}" }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Folder Save As Opens In: the Last One Used, Else Pictures
        # ------------------------------------------------------------
        # Never "": the panel would reopen a folder that may not exist here (note 15).
        def self.na_save_dir
            last = ::Sketchup.read_default(NA_DEFAULTS_SECTION, 'SaveAsDir', nil) if defined?(::Sketchup) && ::Sketchup.respond_to?(:read_default)
            home = ENV['USERPROFILE'] || Dir.home
            [last, File.join(home.to_s, 'Pictures'), File.join(home.to_s, 'Documents'), home, Dir.tmpdir].each do |dir|
                return dir.to_s.tr('\\', '/') if dir && !dir.to_s.empty? && File.directory?(dir.to_s)
            end
            Dir.tmpdir
        rescue StandardError
            Dir.tmpdir
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Plain File Name Ending .png
        # ------------------------------------------------------------
        def self.na_safe_name(name)
            base = File.basename(name.to_s.tr('\\', '/')).gsub(/[^A-Za-z0-9_.-]/, '_').sub(/\A[._]+/, '')
            base = base.sub(/\.png\z/i, '')[0, 100]
            base = 'Image__MarkedUp__' if base.empty?
            "#{base}.png"
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Files Older Than an Age Go (Copies the Runner Never Reported)
        # ------------------------------------------------------------
        def self.na_tidy_folder(dir, max_age_s)
            Dir.glob(File.join(dir, 'CLIP_*.png')).each do |f|
                File.delete(f) if Time.now - File.mtime(f) > max_age_s rescue nil
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | What a Clip May Be: the Store's Byte and Edge Limits
        # ------------------------------------------------------------
        def self.na_limits
            cfg = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__Config()
            { 'max_bytes' => cfg[:max_image_bytes].to_i, 'max_edge' => cfg[:max_edge_px].to_i }
        rescue StandardError
            { 'max_bytes' => 12_000_000, 'max_edge' => 4096 }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | What the Menu Can Offer in This SketchUp
        # ------------------------------------------------------------
        def self.na_abilities
            notepad = defined?(::Na__SketchUpNotepad::Na__ImageLink) && ::Na__SketchUpNotepad::Na__ImageLink.respond_to?(:Na__ImageLink__InsertBytes)
            { 'clipboard' => !na_clipboard.nil?, 'notepad' => notepad ? true : false }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Notepad's Clipboard Runner, or Nil (Never a Copy of It)
        # ------------------------------------------------------------
        def self.na_clipboard
            return nil unless defined?(::Na__SketchUpNotepad::Na__Clipboard)
            ::Na__SketchUpNotepad::Na__Clipboard.respond_to?(:set_image_file) ? ::Na__SketchUpNotepad::Na__Clipboard : nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Ask for a Capture's Name (SketchUp's Input Box)
        # ------------------------------------------------------------
        def self.na_ask_name(caption)
            result = ::UI.inputbox(['Name'], [caption.to_s], 'Rename Viewport Capture')
            result.is_a?(Array) ? result.first.to_s : nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Save From the Page for a Capture the Model No Longer Holds?
        # ------------------------------------------------------------
        # A mark sent while a delete was being asked about arrives after the
        # delete: it must not write marks for a capture that has gone. A photo,
        # and a capture the model holds, answer false.
        def self.Na__ImageCarousel__CaptureDialog__ForGoneCapture?(model, payload)
            text = payload.is_a?(String) ? payload : (payload.respond_to?(:to_json) ? payload.to_json : payload.to_s)
            return false unless text.include?(Na__ImageCarousel__CaptureStore::NA_CACHE_FOLDER)
            data = payload.is_a?(Hash) ? payload : JSON.parse(text)
            id   = Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__IdForKey(data.is_a?(Hash) ? data['path'] : nil)
            return false unless id
            !Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__IdsInModel(model).include?(id)
        rescue StandardError
            false
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Ask Before Deleting (SketchUp's Own Message Box)
        # ------------------------------------------------------------
        def self.na_ask(caption)
            ::UI.messagebox("Delete #{caption}?\n\nIts marks go with it. Edit > Undo in SketchUp brings it back.", ::MB_YESNO) == ::IDYES
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Call to the Capture Animation, Never in the Way
        # ------------------------------------------------------------
        # Na__ImageCarousel__CaptureFlight (the MANAGER's files) answers true or
        # false and should never raise; this still guards it, so a missing,
        # older or failing animation costs the animation only.
        # @param step [Symbol] :Arm, :Launch, :Abort, :Reset or :StageReport
        # @return [Boolean, nil] its answer, or nil when it could not be asked
        def self.na_flight(step, *args)
            return nil unless defined?(Na__Noble3dModellingTools::Na__ImageCarousel__CaptureFlight)
            flight = Na__Noble3dModellingTools::Na__ImageCarousel__CaptureFlight
            name   = "Na__ImageCarousel__CaptureFlight__#{step}"
            return nil unless flight.respond_to?(name)
            flight.public_send(name, *args)
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} capture animation (#{step}) skipped: #{e.class}: #{e.message}"
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | SketchUp's Status Bar, When There Is One
        # ------------------------------------------------------------
        def self.na_status(text)
            ::Sketchup.status_text = text.to_s if defined?(::Sketchup) && ::Sketchup.respond_to?(:status_text=)
        rescue StandardError
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Call a Page Function With JSON
        # ------------------------------------------------------------
        def self.na_execute(dialog, function_name, payload)
            return unless dialog
            dialog.execute_script("window.#{function_name} && window.#{function_name}(#{payload.to_json});")
        rescue StandardError => e
            puts "#{NA_LOG_PREFIX} #{function_name} notice skipped: #{e.class}: #{e.message}"
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end
