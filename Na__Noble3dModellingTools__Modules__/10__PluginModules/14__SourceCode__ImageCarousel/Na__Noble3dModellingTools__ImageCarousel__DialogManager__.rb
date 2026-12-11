# =============================================================================
# NA NOBLE3D MODELLING TOOLS - IMAGE CAROUSEL - DIALOG MANAGER
# =============================================================================
#
# FILE       : Na__Noble3dModellingTools__ImageCarousel__DialogManager__.rb
# NAMESPACE  : Na__Noble3dModellingTools::Na__ImageCarousel__DialogManager
# PURPOSE    : Manage the dedicated HtmlDialog for the Image Viewer
# CREATED    : 2026
#
# DESIGN NOTES:
# - A new dialog is created fresh on each invocation; @na_dialog is nilled on
#   close so callbacks are always registered on the live instance.
# - No @callbacks_set guard is used: callbacks are registered unconditionally
#   on every new dialog creation to avoid the stale-guard bug where a re-opened
#   dialog would have no attached callbacks.
# - The last chosen folder is remembered per model (ModelPersistence). When
#   the page reports ready, a remembered folder is scanned and shown; a
#   missing one gets a quiet note on the canvas. A model with nothing
#   remembered opens empty and waits for Select Folder.
# - Scripts and styles are inlined with the block form of gsub, so a
#   backslash in a script (\1, \\, \') is inserted literally rather than
#   read as a replacement escape.
# - request_photo_info answers the Perspective Angle tool with the photo's
#   lens data (PhotoInfo). Only files with an image extension are read.
# - The Count tool (CountTool.js) is inlined last: it reads the Perspective
#   Angle tool's directions and the solver's counting maths.
# - The Markup tool (MarkupTool.js) is inlined straight after the UI bridge, so
#   its marks are drawn under the other tools' lines. Its marks reach the model
#   through markup_save: checked and held at once (MarkupPersistence), written
#   to the model dictionary by a timer a moment after the last change, and again
#   when the dialog closes. The model's marks for a folder go to the dialog with
#   that folder's image list.
# - Dimensions and the reference scale (Measurement.js) go the same way, in
#   their own dictionary (DimensionPersistence): dimensions_save holds them,
#   the same timer and the same close write them, and the folder's list comes
#   with the model's dimensions for its photos.
# - The Count tool's counts and the Perspective Angle tool's work go the same
#   way through ToolStatePersistence (tool_state_save), one dictionary per
#   tool, sent by the viewer's Core a moment after a change.
# - The top bar's nesting (ToolbarMenu.js) is inlined before the tools, so its
#   Esc listener runs first. Toolbar icons are inlined from
#   UiIcons__MenuIcons__ImageViewer through {{ICON:name}} placeholders.
# - Viewport captures (0.9.56): the Capture tile calls capture_viewport and
#   the Delete button capture_delete; CaptureDialog.rb takes, lists, deletes
#   and watches (undo, redo, another model) while the dialog is open, and
#   CaptureGallery.js is the page's side, inlined after the Notepad link. A
#   capture's Send to Notepad goes through notepad_snapshot_part with
#   which 'capture'. Marks sent for a capture the model no longer holds are
#   dropped, and Save Image is refused for a capture (its folder is the cache).
# - The card menu (contract 4.8, Adam 11:38): CardMenu.js replaces the
#   browser's own menu outside text fields; capture_duplicate, capture_rename
#   and image_baked_part (Copy Image, Save As) answer it through CaptureDialog.
# - Clip (contract 4.10): capture_clip_part brings the page's clip of a photo
#   in pieces; CaptureDialog keeps it as the next capture.
# - Capture New Markup (0.9.57, Adam 11-Dec-2026: "This hotkey handing will
#   need to be added"): the command Image Viewer: Capture New Markup calls
#   Na__ImageCarousel__DialogManager__CaptureNewMarkup. Viewer open and its
#   page ready: capture at once and bring the viewer forward (bring_to_front
#   restores a minimised window). Viewer hidden: shown, then the same. Viewer
#   closed, or its page still loading: ONE capture is held and taken when the
#   page reports ready (dialog_ready), never two. Every route ends in
#   CaptureDialog__Capture, the one funnel, which drives the capture
#   animation (CaptureFlight); its page script is inlined after the capture
#   gallery's, and capture_flight_stage passes the page's report to it.
#
# =============================================================================

require 'json'

module Na__Noble3dModellingTools
    module Na__ImageCarousel__DialogManager

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_DIALOG_TITLE          = 'Na Noble3d Tools : Image Viewer'.freeze
        NA_DIALOG_PREFERENCES_KEY = 'Na__Noble3dModellingTools__ImageCarousel'.freeze
        NA_DIALOG_WIDTH          = 1200
        NA_DIALOG_HEIGHT         = 800
        NA_DIALOG_MIN_WIDTH      = 640
        NA_DIALOG_MIN_HEIGHT     = 600
        NA_MARKUP_FLUSH_SECONDS  = 1.0   # quiet time after a mark before it is written to the model

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module State (Survives Reload Plugin Data)
# -----------------------------------------------------------------------------

        @na_page_ready      = false unless defined?(@na_page_ready)         # <-- The open dialog's page has said dialog_ready
        @na_capture_pending = false unless defined?(@na_capture_pending)    # <-- One Capture New Markup waits for that page

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Dialog Lifecycle
# -----------------------------------------------------------------------------

        def self.Na__ImageCarousel__DialogManager__ShowDialog
            if @na_dialog && @na_dialog.visible?
                @na_dialog.close
                @na_dialog = nil
            end

            @na_page_ready = false                                          # <-- A new page: not ready until it says so
            @na_dialog = na_create_dialog
            @na_dialog.set_html(na_render_html)
            na_register_callbacks(@na_dialog)
            @na_dialog.set_on_closed do
                na_flush_markup(nil)
                na_captures_detach
                na_flight_reset
                @na_dialog          = nil
                @na_current_path    = nil
                @na_page_ready      = false
                @na_capture_pending = false
            end
            @na_dialog.show
            @na_dialog.bring_to_front
            @na_dialog
        end

        # FUNCTION | Capture New Markup: the Command Adam Binds a Shortcut To
        # ------------------------------------------------------------
        # Open and ready: capture now. Hidden: shown, then capture. Closed: open
        # it and hold ONE capture for its page's ready. Still loading: the
        # capture already held stands (a second press adds none).
        # @param model [Sketchup::Model] the model to capture (the one in front)
        # @return [Symbol] :captured, :failed, :held or :already_held (for the tests and the status line)
        def self.Na__ImageCarousel__DialogManager__CaptureNewMarkup(model = Sketchup.active_model)
            dialog = @na_dialog
            if dialog.nil?
                @na_capture_pending = true
                self.Na__ImageCarousel__DialogManager__ShowDialog
                @na_capture_pending = true                                  # <-- ShowDialog's new page starts not ready; the capture still waits
                na_status_text('Image Viewer opening: the capture is taken when it is ready.')
                return :held
            end

            dialog.show unless dialog.visible?                              # <-- Hidden (HtmlDialog#hide, 2026.1): shown again, page kept
            dialog.bring_to_front                                           # <-- Also restores a minimised viewer
            unless @na_page_ready
                held = @na_capture_pending
                @na_capture_pending = true
                return held ? :already_held : :held
            end

            taken = Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Capture(dialog, model)
            taken.is_a?(Hash) && taken['ok'] ? :captured : :failed
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Page Is Ready: Take the Capture Held for It, Once
        # ------------------------------------------------------------
        def self.na_take_pending_capture(dialog)
            return false unless @na_capture_pending
            @na_capture_pending = false                                     # <-- Cleared first: a second ready takes nothing
            Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Capture(dialog, Sketchup.active_model)
            true
        rescue => error
            puts "[Na__ImageCarousel] held capture error: #{error.class}: #{error.message}"
            false
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Capture Animation Let Go (Dialog Closed, Reload Plugin Data)
        # ------------------------------------------------------------
        def self.na_flight_reset
            return unless defined?(Na__ImageCarousel__CaptureDialog)
            Na__ImageCarousel__CaptureDialog.na_flight(:Reset)
        rescue => error
            puts "[Na__ImageCarousel] capture animation reset skipped: #{error.class}: #{error.message}"
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | SketchUp's Status Bar
        # ------------------------------------------------------------
        def self.na_status_text(text)
            Sketchup.status_text = text.to_s if Sketchup.respond_to?(:status_text=)
        rescue => error
            puts "[Na__ImageCarousel] status text skipped: #{error.class}: #{error.message}"
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Picture the Viewer Shows (the SketchUp Notepad's Fetch Image)
        # ------------------------------------------------------------
        # @return [String, nil] its native path, or nil when the viewer is closed,
        #   empty, or the file has gone
        def self.Na__ImageViewer__CurrentImage
            return nil unless @na_dialog && @na_dialog.visible?
            return nil if @na_current_path.to_s.empty?

            path = na_native_path(@na_current_path)
            File.file?(path) ? path : nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | Bake the View and Send It to the Notepad (for the Notepad's Fetch Snapshot)
        # ------------------------------------------------------------
        # The page bakes what is on screen and sends it through
        # notepad_snapshot_part, as its own Snapshot to Notepad button does.
        # @return [Hash] { ok:, message: } for the Notepad's status line
        def self.Na__ImageViewer__RequestSnapshot
            return { ok: false, message: 'Open the Image Viewer on a picture first, then Fetch Snapshot.' } unless self.Na__ImageViewer__CurrentImage

            na_execute_safely(@na_dialog, 'Na__ImageViewer__SnapshotToNotepad', nil)
            { ok: true, message: 'Asked the Image Viewer for a snapshot of what it shows.' }
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Picture on Show, With Its Marks, Into the Notepad (for the Notepad's Fetch Image)
        # ------------------------------------------------------------
        # Contract 4.9, Adam: "Fetch in notpad should always fetch with markups
        # if any". Answers at once; the page bakes and sends: with marks, the
        # whole picture baked (InsertBytes, "Marked Up: <name>"); without, a
        # photo's file (InsertFile). A capture always goes baked.
        # @return [Hash] { ok:, message: } for the Notepad's status line
        def self.Na__ImageViewer__RequestFetch
            return { ok: false, message: 'Open the Image Viewer on a picture first, then Fetch Image.' } unless self.Na__ImageViewer__CurrentImage

            na_execute_safely(@na_dialog, 'Na__ImageViewer__FetchToNotepad', nil)
            { ok: true, message: 'Asked the Image Viewer for its picture, with any marks.' }
        end
        # ---------------------------------------------------------------

        def self.Na__ImageCarousel__DialogManager__ResetDialog
            na_captures_detach                                              # <-- Reload Plugin Data: no observer left behind
            na_flight_reset                                                 # <-- No animation timer or overlay left behind
            @na_page_ready      = false
            @na_capture_pending = false
            return unless @na_dialog

            na_flush_markup(nil)
            @na_dialog.close if @na_dialog.visible?
            @na_dialog = nil
            true
        rescue => error
            puts "[Na__ImageCarousel] reset dialog warning: #{error.class}: #{error.message}"
            @na_dialog = nil
            false
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Dialog Construction
# -----------------------------------------------------------------------------

        def self.na_create_dialog
            UI::HtmlDialog.new(
                dialog_title:    NA_DIALOG_TITLE,
                preferences_key: NA_DIALOG_PREFERENCES_KEY,
                style:           UI::HtmlDialog::STYLE_DIALOG,
                width:           NA_DIALOG_WIDTH,
                height:          NA_DIALOG_HEIGHT,
                min_width:       NA_DIALOG_MIN_WIDTH,
                min_height:      NA_DIALOG_MIN_HEIGHT,
                resizable:       true,
                scrollable:      false
            )
        end

        def self.na_render_html
            layout_path      = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__UiLayout__.html')
            style_path       = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__Styles__.css')
            script_path      = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__UiBridge__.js')
            markup_path      = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__MarkupTool__.js')
            measurement_path = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__Measurement__.js')
            solver_path      = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__PerspectiveSolver__.js')
            perspective_path = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__PerspectiveAngle__.js')
            count_path       = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__CountTool__.js')
            protractor_path  = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__ProtractorTool__.js')
            toolbar_path     = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__ToolbarMenu__.js')
            notepad_path     = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__NotepadLink__.js')
            captures_path    = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__CaptureGallery__.js')
            card_menu_path   = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__CardMenu__.js')
            flight_path      = File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__CaptureFlightArrival__.js')

            template = na_inline_icons(File.read(layout_path))
            template
                .gsub('{{STYLESHEET_CONTENT}}')        { File.read(style_path) }
                .gsub('{{UI_BRIDGE_SCRIPT}}')          { File.read(script_path) }
                .gsub('{{TOOLBAR_MENU_SCRIPT}}')       { File.read(toolbar_path) }
                .gsub('{{MARKUP_SCRIPT}}')             { File.read(markup_path) }
                .gsub('{{MEASUREMENT_SCRIPT}}')        { File.read(measurement_path) }
                .gsub('{{PROTRACTOR_SCRIPT}}')         { File.read(protractor_path) }
                .gsub('{{PERSPECTIVE_SOLVER_SCRIPT}}') { File.read(solver_path) }
                .gsub('{{PERSPECTIVE_ANGLE_SCRIPT}}')  { File.read(perspective_path) }
                .gsub('{{COUNT_TOOL_SCRIPT}}')         { File.read(count_path) }
                .gsub('{{NOTEPAD_LINK_SCRIPT}}')       { File.read(notepad_path) }
                .gsub('{{CAPTURE_GALLERY_SCRIPT}}')    { File.read(captures_path) }
                .gsub('{{CAPTURE_FLIGHT_SCRIPT}}')     { na_read_if_present(flight_path) }
                .gsub('{{CARD_MENU_SCRIPT}}')          { File.read(card_menu_path) }
                # NA-JOB 11-Dec-2026 | WORKER__VectorPolygons | start
                .gsub('{{VECTOR_TOOL_SCRIPT}}')        { File.read(File.join(__dir__, 'Na__Noble3dModellingTools__ImageCarousel__VectorTool__.js')) }
                # NA-JOB 11-Dec-2026 | WORKER__VectorPolygons | end
        end

        # A script the page can do without (the capture animation's): missing,
        # its holder is emptied and the viewer still opens.
        def self.na_read_if_present(path)
            File.file?(path) ? File.read(path) : ''
        end

        # {{ICON:name}} becomes that icon's SVG, inline so CSS can colour it. A
        # missing file costs the picture only: the button still has its name.
        def self.na_inline_icons(html)
            html.gsub(/\{\{ICON:(\w+)\}\}/) do
                icon_path = File.join(__dir__, 'UiIcons__MenuIcons__ImageViewer', "#{Regexp.last_match(1)}.svg")
                File.exist?(icon_path) ? File.read(icon_path) : ''
            end
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Callback Registration
# -----------------------------------------------------------------------------

        def self.na_register_callbacks(dialog)
            dialog.add_action_callback('dialog_ready') do |_ctx, _param|
                begin
                    na_restore_model_folder(dialog)
                rescue => error
                    puts "[Na__ImageCarousel] restore folder error: #{error.class}: #{error.message}"
                end
                na_captures_ready(dialog)
                @na_page_ready = true if dialog.equal?(@na_dialog)
                na_take_pending_capture(dialog) if dialog.equal?(@na_dialog)   # <-- Capture New Markup pressed while the viewer was closed
            end

            # The capture animation: the page reports where its canvas is (a JSON string).
            dialog.add_action_callback('capture_flight_stage') do |_ctx, payload|
                begin
                    Na__ImageCarousel__CaptureDialog.na_flight(:StageReport, payload.to_s) if defined?(Na__ImageCarousel__CaptureDialog)
                rescue => error
                    puts "[Na__ImageCarousel] capture_flight_stage error: #{error.class}: #{error.message}"
                end
            end

            # Viewport captures (0.9.56): take one, delete one. CaptureDialog.rb answers the page.
            dialog.add_action_callback('capture_viewport') do |_ctx, _param|
                begin
                    Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Capture(dialog)
                rescue => error
                    puts "[Na__ImageCarousel] capture_viewport error: #{error.class}: #{error.message}"
                end
            end

            dialog.add_action_callback('capture_delete') do |_ctx, path|
                begin
                    Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Delete(dialog, path.to_s, flush: -> { na_flush_markup(dialog) })
                rescue => error
                    puts "[Na__ImageCarousel] capture_delete error: #{error.class}: #{error.message}"
                end
            end

            # The card menu (contract 4.8): Duplicate writes what is held first;
            # Rename and Save As open a native box, so they run from a one-shot
            # timer, never inside this callback (plugin skill note 15).
            dialog.add_action_callback('capture_duplicate') do |_ctx, path|
                begin
                    Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Duplicate(dialog, path.to_s, flush: -> { na_flush_markup(dialog) })
                rescue => error
                    puts "[Na__ImageCarousel] capture_duplicate error: #{error.class}: #{error.message}"
                end
            end

            dialog.add_action_callback('capture_rename') do |_ctx, path|
                begin
                    Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Defer do
                        Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Rename(dialog, path.to_s)
                    end
                rescue => error
                    puts "[Na__ImageCarousel] capture_rename error: #{error.class}: #{error.message}"
                end
            end

            dialog.add_action_callback('image_baked_part') do |_ctx, json|
                begin
                    na_baked_part(dialog, json)
                rescue => error
                    na_execute_safely(dialog, 'Na__ImageViewer__OnImageBaked',
                                      { 'ok' => false, 'action' => '', 'message' => "The picture did not arrive: #{error.class}: #{error.message}" })
                end
            end

            # Clip (contract 4.10): the page's clip of a photo, in pieces; when
            # whole it becomes the next capture and opens with the pen.
            dialog.add_action_callback('capture_clip_part') do |_ctx, json|
                begin
                    na_clip_part(dialog, json)
                rescue => error
                    Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__ClipFailed(dialog, "The clip did not arrive: #{error.class}: #{error.message}")
                end
            end

            dialog.add_action_callback('choose_folder') do |_ctx, _param|
                begin
                    puts '[Na__ImageCarousel] choose_folder callback reached'
                    na_handle_folder_selection(dialog)
                rescue => error
                    puts "[Na__ImageCarousel] choose_folder error: #{error.class}: #{error.message}"
                    UI.messagebox("Image Viewer: folder selection error\n#{error.message}")
                end
            end

            dialog.add_action_callback('open_in_os') do |_ctx, path|
                begin
                    na_open_in_os(path)
                rescue => error
                    puts "[Na__ImageCarousel] open_in_os error: #{error.class}: #{error.message}"
                end
            end

            dialog.add_action_callback('current_image') do |_ctx, path|
                @na_current_path = path.to_s
            end

            dialog.add_action_callback('send_to_notepad') do |_ctx, path|
                begin
                    result = na_send_to_notepad(path)
                rescue => error
                    result = { ok: false, message: "Send to Notepad failed: #{error.class}: #{error.message}" }
                end
                Sketchup.status_text = result[:message].to_s
                na_execute_safely(dialog, 'Na__ImageViewer__OnSentToNotepad', result.merge(which: 'send'))
            end

            dialog.add_action_callback('notepad_snapshot_part') do |_ctx, json|
                begin
                    result = na_snapshot_part(json)
                rescue => error
                    result = { ok: false, message: "Snapshot to Notepad failed: #{error.class}: #{error.message}" }
                end
                if result
                    which = result.delete(:which) || 'snapshot'                # <-- 'capture' for a capture's Send to Notepad
                    Sketchup.status_text = result[:message].to_s
                    na_execute_safely(dialog, 'Na__ImageViewer__OnSentToNotepad', result.merge(which: which))
                end
            end

            dialog.add_action_callback('copy_path') do |_ctx, path|
                begin
                    na_copy_path_to_clipboard(path)
                rescue => error
                    puts "[Na__ImageCarousel] copy_path error: #{error.class}: #{error.message}"
                end
            end

            dialog.add_action_callback('request_photo_info') do |_ctx, path|
                begin
                    na_send_photo_info(dialog, path)
                rescue => error
                    puts "[Na__ImageCarousel] request_photo_info error: #{error.class}: #{error.message}"
                end
            end

            dialog.add_action_callback('read_image_data') do |_ctx, path|
                begin
                    na_send_image_data(dialog, path)
                rescue => error
                    puts "[Na__ImageCarousel] read_image_data error: #{error.class}: #{error.message}"
                    na_execute_safely(dialog, 'Na__ImageViewer__OnImageData', { 'path' => path.to_s, 'error' => error.message })
                end
            end

            dialog.add_action_callback('save_dimensioned_image') do |_ctx, payload|
                result = begin
                    na_save_dimensioned_image(payload)
                rescue => error
                    puts "[Na__ImageCarousel] save_dimensioned_image error: #{error.class}: #{error.message}"
                    { 'ok' => false, 'error' => error.message }
                end
                na_execute_safely(dialog, 'Na__ImageViewer__OnImageSaved', result)
            end

            dialog.add_action_callback('dimensions_save') do |_ctx, payload|
                begin
                    na_queue_dimensions(dialog, payload)
                rescue => error
                    puts "[Na__ImageCarousel] dimensions_save error: #{error.class}: #{error.message}"
                end
            end

            dialog.add_action_callback('tool_state_save') do |_ctx, payload|
                begin
                    na_queue_tool_state(dialog, payload)
                rescue => error
                    puts "[Na__ImageCarousel] tool_state_save error: #{error.class}: #{error.message}"
                end
            end

            dialog.add_action_callback('markup_save') do |_ctx, payload|
                begin
                    na_queue_markup(dialog, payload)
                rescue => error
                    puts "[Na__ImageCarousel] markup_save error: #{error.class}: #{error.message}"
                end
            end

            # NA-JOB 11-Dec-2026 | WORKER__VectorPolygons | start
            # Polygons: checked and held at once, written on the markup's flush timer.
            dialog.add_action_callback('vector_save') do |_ctx, payload|
                next if na_capture_gone?(payload)                           # <-- A's dead-key guard: no polygons for a deleted capture
                begin
                    vector = Na__ImageCarousel__VectorPersistence
                    root   = na_markup_root(Sketchup.active_model)
                    na_schedule_markup_flush(dialog) if vector.Na__ImageCarousel__VectorPersistence__DialogSave(dialog, payload, root)
                rescue => error
                    puts "[Na__ImageCarousel] vector_save error: #{error.class}: #{error.message}"
                end
            end
            dialog.add_action_callback('vector_load') do |_ctx, payload|
                begin
                    model = Sketchup.active_model
                    Na__ImageCarousel__VectorPersistence.Na__ImageCarousel__VectorPersistence__DialogLoad(dialog, payload, model, na_markup_root(model))
                rescue => error
                    puts "[Na__ImageCarousel] vector_load error: #{error.class}: #{error.message}"
                end
            end
            # NA-JOB 11-Dec-2026 | WORKER__VectorPolygons | end
        end

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Callback Handlers
# -----------------------------------------------------------------------------

        def self.na_restore_model_folder(dialog)
            folder = Na__ImageCarousel__ModelPersistence.Na__ImageCarousel__ModelPersistence__LoadFolder(Sketchup.active_model)
            return unless folder

            unless File.directory?(folder)
                puts "[Na__ImageCarousel] remembered folder not found: #{folder}"
                note_text = "This model's last image folder was not found: #{na_native_path(folder)}"
                dialog.execute_script("window.Na__ImageViewer__ShowRestoreNote && window.Na__ImageViewer__ShowRestoreNote(#{note_text.to_json});")
                return
            end

            paths = Na__ImageCarousel__FolderScanner.Na__ImageCarousel__FolderScanner__CollectImages(folder)
            puts "[Na__ImageCarousel] restored model folder: #{folder} (#{paths.length} image(s))"
            na_push_folder_images_to_dialog(dialog, paths)
        end

        def self.na_handle_folder_selection(dialog)
            model_dir   = Na__ImageCarousel__ModelPersistence.Na__ImageCarousel__ModelPersistence__LoadFolder(Sketchup.active_model)
            default_dir = model_dir && File.directory?(model_dir) ? model_dir : Sketchup.read_default(NA_DIALOG_PREFERENCES_KEY, 'last_dir', Dir.home)
            folder = UI.select_directory(title: 'Select image folder', directory: default_dir)

            unless folder
                puts '[Na__ImageCarousel] folder selection cancelled'
                return
            end

            Sketchup.write_default(NA_DIALOG_PREFERENCES_KEY, 'last_dir', folder)
            Na__ImageCarousel__ModelPersistence.Na__ImageCarousel__ModelPersistence__SaveFolder(Sketchup.active_model, folder)
            paths = Na__ImageCarousel__FolderScanner.Na__ImageCarousel__FolderScanner__CollectImages(folder)
            puts "[Na__ImageCarousel] selected folder: #{folder}"
            puts "[Na__ImageCarousel] image paths found: #{paths.length}"
            na_push_folder_images_to_dialog(dialog, paths)
        end

        # The folder's image list goes with the model's marks for those photos,
        # ahead of the list, so a photo's marks are there when it is shown.
        def self.na_push_folder_images_to_dialog(dialog, paths)
            image_json  = paths.to_json
            markup_json = na_markup_for_paths(paths).to_json
            dims_json   = na_dimensions_for_paths(paths).to_json
            tools_json  = na_tool_state_for_paths(paths).to_json
            script = <<~JS
                (function() {
                    var imagePaths = #{image_json};
                    var statusEl = document.getElementById('naImageViewer_meta');
                    if (window.Na__ImageViewer__OnMarkupLoaded) {
                        window.Na__ImageViewer__OnMarkupLoaded(#{markup_json});
                    }
                    if (window.Na__ImageViewer__OnDimensionsLoaded) {
                        window.Na__ImageViewer__OnDimensionsLoaded(#{dims_json});
                    }
                    if (window.Na__ImageViewer__OnToolStateLoaded) {
                        window.Na__ImageViewer__OnToolStateLoaded(#{tools_json});
                    }
                    if (statusEl) {
                        statusEl.textContent = 'Loading ' + imagePaths.length + ' image(s)...';
                    }
                    setTimeout(function() {
                        if (window.SKP_onFolderChosen) {
                            window.SKP_onFolderChosen(imagePaths);
                        } else if (window.Na__ImageViewer__OnFolderChosen) {
                            window.Na__ImageViewer__OnFolderChosen(imagePaths);
                        } else if (statusEl) {
                            statusEl.textContent = 'Image viewer JavaScript callback is unavailable.';
                        }
                    }, 0);
                })();
            JS
            dialog.execute_script(script)
        end

        # Lens data for the Perspective Angle tool. Only image files are read,
        # and only their header bytes.
        def self.na_send_photo_info(dialog, path)
            file_path = path.to_s
            info = if Na__ImageCarousel__FolderScanner.na_supported_extension?(file_path)
                Na__ImageCarousel__PhotoInfo.Na__ImageCarousel__PhotoInfo__Read(file_path)
            else
                { 'path' => file_path, 'none' => true }
            end
            dialog.execute_script("window.Na__ImageViewer__OnPhotoInfo && window.Na__ImageViewer__OnPhotoInfo(#{info.to_json});")
        end

        # The model's marks for the photos of the folder just chosen or restored.
        def self.na_markup_for_paths(paths)
            model = Sketchup.active_model
            Na__ImageCarousel__MarkupPersistence.Na__ImageCarousel__MarkupPersistence__LoadForPaths(model, paths, na_markup_root(model))
        end

        # The model's dimensions for the photos of the folder just chosen or restored.
        # Never in the way of the folder itself: no dimensions rather than no photos.
        def self.na_dimensions_for_paths(paths)
            return {} unless defined?(Na__ImageCarousel__DimensionPersistence)

            model = Sketchup.active_model
            Na__ImageCarousel__DimensionPersistence.Na__ImageCarousel__DimensionPersistence__LoadForPaths(model, paths, na_markup_root(model))
        rescue => error
            puts "[Na__ImageCarousel] read dimensions error: #{error.class}: #{error.message}"
            {}
        end

        # The model's counts and angle work for the photos of a folder. Never in
        # the way of the folder itself.
        def self.na_tool_state_for_paths(paths)
            return {} unless defined?(Na__ImageCarousel__ToolStatePersistence)

            model = Sketchup.active_model
            Na__ImageCarousel__ToolStatePersistence.Na__ImageCarousel__ToolStatePersistence__LoadForPaths(model, paths, na_markup_root(model))
        rescue => error
            puts "[Na__ImageCarousel] read tool state error: #{error.class}: #{error.message}"
            {}
        end

        # ---- Viewport captures (0.9.56) ---------------------------------------
        # Guarded: a suite that loads this file without the capture files still runs.

        # The page is ready: watch the model, send its captures (and their marks).
        def self.na_captures_ready(dialog)
            return unless defined?(Na__ImageCarousel__CaptureDialog)

            Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Attach(dialog)
            Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Refresh(dialog, Sketchup.active_model, force: true)
        rescue => error
            puts "[Na__ImageCarousel] captures list error: #{error.class}: #{error.message}"
        end

        # The dialog closed, or Reload Plugin Data: no observer left behind.
        def self.na_captures_detach
            return unless defined?(Na__ImageCarousel__CaptureDialog)

            Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Detach
        rescue => error
            puts "[Na__ImageCarousel] captures detach error: #{error.class}: #{error.message}"
        end

        # Marks sent for a capture the model no longer holds (sent while its
        # delete was being asked about) are dropped, never written.
        def self.na_capture_gone?(payload)
            return false unless defined?(Na__ImageCarousel__CaptureDialog)

            gone = Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__ForGoneCapture?(Sketchup.active_model, payload)
            puts '[Na__ImageCarousel] marks for a deleted capture dropped' if gone
            gone
        end

        # A photo's state for one tool: checked and held now, written with the marks.
        def self.na_queue_tool_state(dialog, payload)
            return if na_capture_gone?(payload)
            root   = na_markup_root(Sketchup.active_model)
            result = Na__ImageCarousel__ToolStatePersistence.Na__ImageCarousel__ToolStatePersistence__Queue(payload, root)
            if result['ok']
                na_schedule_markup_flush(dialog)
            else
                na_execute_safely(dialog, 'Na__ImageViewer__ToolStateOnSaved', result)
            end
        end

        # A photo's dimensions from the dialog: checked and held now, written
        # with the marks once the dialog has been quiet for a moment.
        def self.na_queue_dimensions(dialog, payload)
            return if na_capture_gone?(payload)
            root   = na_markup_root(Sketchup.active_model)
            result = Na__ImageCarousel__DimensionPersistence.Na__ImageCarousel__DimensionPersistence__Queue(payload, root)
            if result['ok']
                na_schedule_markup_flush(dialog)
            else
                na_execute_safely(dialog, 'Na__ImageViewer__DimensionsOnSaved', result)
            end
        end

        # The model's image folder, which a photo's marks are named under.
        def self.na_markup_root(model)
            Na__ImageCarousel__ModelPersistence.Na__ImageCarousel__ModelPersistence__LoadFolder(model)
        end

        # A photo's marks from the dialog: checked and held now, written to the
        # model once the dialog has been quiet for a moment. A mark that cannot
        # be kept is reported to the dialog at once.
        def self.na_queue_markup(dialog, payload)
            return if na_capture_gone?(payload)
            root   = na_markup_root(Sketchup.active_model)
            result = Na__ImageCarousel__MarkupPersistence.Na__ImageCarousel__MarkupPersistence__Queue(payload, root)
            if result['ok']
                na_schedule_markup_flush(dialog)
            else
                na_notify_markup_saved(dialog, result)
            end
        end

        def self.na_schedule_markup_flush(dialog)
            na_stop_markup_timer
            @na_markup_timer = UI.start_timer(NA_MARKUP_FLUSH_SECONDS, false) do
                @na_markup_timer = nil
                begin
                    na_flush_markup(dialog)
                rescue => error
                    puts "[Na__ImageCarousel] markup flush error: #{error.class}: #{error.message}"
                end
            end
        end

        def self.na_stop_markup_timer
            return unless @na_markup_timer

            UI.stop_timer(@na_markup_timer)
            @na_markup_timer = nil
        end

        # Write the marks held to the model now, and tell the dialog (when it is
        # still there) how it went.
        # Dimensions held are written here too, in their own undo step.
        def self.na_flush_markup(dialog)
            na_stop_markup_timer
            na_flush_dimensions(dialog)
            na_flush_tool_state(dialog)
            # NA-JOB 11-Dec-2026 | WORKER__VectorPolygons | start
            Na__ImageCarousel__VectorPersistence.Na__ImageCarousel__VectorPersistence__FlushToDialog(dialog, Sketchup.active_model) if defined?(Na__ImageCarousel__VectorPersistence)
            # NA-JOB 11-Dec-2026 | WORKER__VectorPolygons | end

            persistence = Na__ImageCarousel__MarkupPersistence
            return unless persistence.Na__ImageCarousel__MarkupPersistence__HasPending

            result = persistence.Na__ImageCarousel__MarkupPersistence__Flush(Sketchup.active_model)
            na_notify_markup_saved(dialog, result)
        end

        # Counts and angle work held: one undo step per tool. Never in the way of the marks.
        def self.na_flush_tool_state(dialog)
            return unless defined?(Na__ImageCarousel__ToolStatePersistence)

            store = Na__ImageCarousel__ToolStatePersistence
            return unless store.Na__ImageCarousel__ToolStatePersistence__HasPending

            result = store.Na__ImageCarousel__ToolStatePersistence__Flush(Sketchup.active_model)
            na_execute_safely(dialog, 'Na__ImageViewer__ToolStateOnSaved', result)
        rescue => error
            puts "[Na__ImageCarousel] tool state flush error: #{error.class}: #{error.message}"
        end

        # A problem here must never stop the marks being written.
        def self.na_flush_dimensions(dialog)
            return unless defined?(Na__ImageCarousel__DimensionPersistence)

            dims = Na__ImageCarousel__DimensionPersistence
            return unless dims.Na__ImageCarousel__DimensionPersistence__HasPending

            result = dims.Na__ImageCarousel__DimensionPersistence__Flush(Sketchup.active_model)
            na_execute_safely(dialog, 'Na__ImageViewer__DimensionsOnSaved', result)
        rescue => error
            puts "[Na__ImageCarousel] dimensions flush error: #{error.class}: #{error.message}"
        end

        def self.na_notify_markup_saved(dialog, result)
            return unless dialog

            dialog.execute_script("window.Na__ImageViewer__MarkupOnSaved && window.Na__ImageViewer__MarkupOnSaved(#{result.to_json});")
        rescue => error
            puts "[Na__ImageCarousel] markup notice skipped: #{error.class}: #{error.message}"
        end

        # ---- Save Dimensioned Image -------------------------------------------
        # The dialog draws the photo with its dimensions and marks at full size
        # and sends it as a data URL; it is written beside the original as
        # <name>__DimensionsAdded__<ext>. Only the photo's own folder is written
        # to, only that one derived name, and an earlier one is replaced.

        NA_DIMENSIONED_SUFFIX = '__DimensionsAdded__'.freeze unless const_defined?(:NA_DIMENSIONED_SUFFIX)
        NA_DIMENSIONED_TYPES  = { '.png' => 'png', '.jpg' => 'jpeg', '.jpeg' => 'jpeg', '.webp' => 'webp' }.freeze unless const_defined?(:NA_DIMENSIONED_TYPES)

        def self.na_dimensioned_path(source_path, ext)
            dir  = File.dirname(source_path)
            base = File.basename(source_path, File.extname(source_path))
            File.join(dir, "#{base}#{NA_DIMENSIONED_SUFFIX}#{ext}")
        end

        def self.na_save_dimensioned_image(payload)
            data   = JSON.parse(payload.to_s)
            source = data['path'].to_s.tr('\\', '/')
            ext    = data['ext'].to_s
            return { 'ok' => false, 'error' => 'no photo given' } if source.empty?
            return { 'ok' => false, 'error' => "photo not found: #{na_native_path(source)}" } unless File.file?(source)
            return { 'ok' => false, 'error' => 'not an image file' } unless Na__ImageCarousel__FolderScanner.na_supported_extension?(source)
            if defined?(Na__ImageCarousel__CaptureStore) && Na__ImageCarousel__CaptureStore.Na__ImageCarousel__CaptureStore__KeyForPath(source)
                return { 'ok' => false, 'error' => 'a viewport capture lives in the model, not a folder: use Send to put it in the Notepad' }
            end

            # The original's extension (and its case) unless the dialog had to write PNG.
            ext = File.extname(source) if ext.casecmp?(File.extname(source))
            type = NA_DIMENSIONED_TYPES[ext.downcase]
            return { 'ok' => false, 'error' => "cannot save as #{ext}" } unless type

            match = %r{\Adata:image/(png|jpeg|webp);base64,(.+)\z}m.match(data['data'].to_s)
            return { 'ok' => false, 'error' => 'the picture did not arrive' } unless match
            return { 'ok' => false, 'error' => "picture is #{match[1]}, name says #{ext}" } unless match[1] == type

            target   = na_dimensioned_path(source, ext)
            replaced = File.exist?(target)
            bytes    = match[2].unpack1('m')
            File.binwrite(target, bytes)
            puts "[Na__ImageCarousel] saved dimensioned image: #{na_native_path(target)} (#{bytes.bytesize} bytes#{replaced ? ', replaced' : ''})"
            { 'ok' => true, 'path' => target, 'name' => File.basename(target), 'replaced' => replaced, 'bytes' => bytes.bytesize }
        end

        # The photo's bytes for the dialog, when drawing the file itself would
        # taint its canvas. Only image files are read.
        def self.na_send_image_data(dialog, path)
            file_path = path.to_s
            info = if !File.file?(file_path)
                { 'path' => file_path, 'error' => 'photo not found' }
            elsif !Na__ImageCarousel__FolderScanner.na_supported_extension?(file_path)
                { 'path' => file_path, 'error' => 'not an image file' }
            else
                mime = { '.png' => 'image/png', '.gif' => 'image/gif', '.bmp' => 'image/bmp', '.webp' => 'image/webp' }
                       .fetch(File.extname(file_path).downcase, 'image/jpeg')
                { 'path' => file_path, 'data' => "data:#{mime};base64,#{[File.binread(file_path)].pack('m0')}" }
            end
            na_execute_safely(dialog, 'Na__ImageViewer__OnImageData', info)
        end

        def self.na_execute_safely(dialog, function_name, payload)
            return unless dialog

            dialog.execute_script("window.#{function_name} && window.#{function_name}(#{payload.to_json});")
        rescue => error
            puts "[Na__ImageCarousel] #{function_name} notice skipped: #{error.class}: #{error.message}"
        end

        def self.na_native_path(path)
            Sketchup.platform == :platform_win ? path.to_s.tr('/', '\\') : path.to_s
        end

        def self.na_open_in_os(path)
            return unless path && !path.empty?

            native_path = Sketchup.platform == :platform_win ? path.tr('/', '\\') : path

            if File.exist?(native_path)
                if Sketchup.platform == :platform_win
                    system('explorer', '/select,', native_path)
                else
                    system('open', '-R', native_path)
                end
            else
                UI.messagebox("File not found:\n#{native_path}")
            end
        end

        # One piece of a Snapshot; nil until the last piece is in, then the
        # Notepad's answer. The page sends { id, index, count, data, name, caption }.
        NA_SNAPSHOT_MAX_CHARS = 60 * 1024 * 1024 unless defined?(NA_SNAPSHOT_MAX_CHARS)

        def self.na_snapshot_part(json)
            part  = JSON.parse(json.to_s)
            which = %w[capture send fetch].include?(part['which']) ? part['which'] : 'snapshot'   # <-- Who hears the answer (contract 4.9: a photo's Send, the Fetch)
            result = na_snapshot_part_result(part)
            result.is_a?(Hash) ? result.merge(which: which) : result
        end

        def self.na_snapshot_part_result(part)
            base64 = na_join_pieces(part, 'Snapshot to Notepad')
            return base64 unless base64.is_a?(String)

            notepad = na_notepad_link(:Na__ImageLink__InsertBytes)
            return { ok: false, message: 'Snapshot to Notepad needs the SketchUp Notepad (1.0.5 or later), which is not loaded.' } unless notepad

            notepad.Na__ImageLink__InsertBytes(base64.unpack1('m0'), part['name'].to_s, caption: part['caption'].to_s, source: 'Image Viewer')
        end

        # One piece of a picture the page baked (the pieces of a Snapshot and
        # of the card menu's Copy Image and Save As join the same way).
        # @return [nil, Hash, String] nil while pieces are missing; a Hash
        #   { ok: false, message: } when they cannot join; the base64 when whole
        def self.na_join_pieces(part, label)
            id    = part['id'].to_s
            count = part['count'].to_i
            index = part['index'].to_i
            return { ok: false, message: "#{label}: a piece arrived without its picture." } if id.empty? || count < 1 || index.negative? || index >= count

            @na_snapshots ||= {}
            @na_snapshots.delete_if { |_key, held| Time.now.to_f - held[:at] > 120 }
            held = (@na_snapshots[id] ||= { pieces: Array.new(count), at: Time.now.to_f })
            return { ok: false, message: "#{label}: the pieces do not belong together." } if held[:pieces].length != count
            held[:pieces][index] = part['data'].to_s
            return nil if held[:pieces].any?(&:nil?)

            @na_snapshots.delete(id)
            base64 = held[:pieces].join
            return { ok: false, message: "#{label}: the picture is too big." } if base64.length > NA_SNAPSHOT_MAX_CHARS

            base64
        end

        # A piece of the card menu's baked picture: { id, index, count, data,
        # action ('clipboard' | 'saveas'), name }. When whole, Copy Image runs
        # now; Save As opens its panel from a one-shot timer.
        # @return [nil, Hash, Integer] nil while waiting; the answer; a timer
        def self.na_baked_part(dialog, json)
            part   = JSON.parse(json.to_s)
            action = part['action'].to_s
            joined = na_join_pieces(part, action == 'saveas' ? 'Save As' : 'Copy Image')
            return nil if joined.nil?
            if joined.is_a?(Hash)
                answer = { 'ok' => false, 'action' => action, 'message' => joined[:message] }
                Sketchup.status_text = answer['message']
                na_execute_safely(dialog, 'Na__ImageViewer__OnImageBaked', answer)
                return answer
            end

            bytes = joined.unpack1('m0')
            name  = part['name'].to_s
            return Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Baked(dialog, action, bytes, name) unless action == 'saveas'

            Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Defer do
                Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Baked(dialog, action, bytes, name)
            end
        end

        # A piece of a clip: { id, index, count, data, source (the photo's
        # path) }. When whole it is kept as the next capture (one undo step).
        # @return [nil, Hash] nil while waiting; the answer
        def self.na_clip_part(dialog, json)
            part   = JSON.parse(json.to_s)
            joined = na_join_pieces(part, 'Clip')
            return nil if joined.nil?
            return Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__ClipFailed(dialog, joined[:message]) if joined.is_a?(Hash)

            Na__ImageCarousel__CaptureDialog.Na__ImageCarousel__CaptureDialog__Clip(dialog, joined.unpack1('m0'), part['source'].to_s)
        end

        # The Notepad's ImageLink when it answers to `method`, else nil.
        def self.na_notepad_link(method)
            return nil unless defined?(::Na__SketchUpNotepad::Na__ImageLink)

            ::Na__SketchUpNotepad::Na__ImageLink.respond_to?(method) ? ::Na__SketchUpNotepad::Na__ImageLink : nil
        end

        # The photo into the SketchUp Notepad, through its own picture pipeline.
        def self.na_send_to_notepad(path)
            return { ok: false, message: 'Choose a folder and a photo first.' } if path.to_s.empty?
            notepad = na_notepad_link(:Na__ImageLink__InsertFile)
            return { ok: false, message: 'Send to Notepad needs the SketchUp Notepad (1.0.5 or later), which is not loaded.' } unless notepad

            notepad.Na__ImageLink__InsertFile(na_native_path(path), source: 'Image Viewer')
        end

        def self.na_copy_path_to_clipboard(path)
            return unless path && !path.empty?

            native_path = Sketchup.platform == :platform_win ? path.tr('/', '\\') : path
            begin
                if Sketchup.platform == :platform_win
                    IO.popen('clip', 'w') { |clipboard| clipboard.write(native_path) }
                elsif system('which pbcopy > /dev/null 2>&1')
                    IO.popen('pbcopy', 'w') { |clipboard| clipboard.write(native_path) }
                else
                    raise 'No supported clipboard command found for this platform.'
                end
                puts "[Na__ImageCarousel] copied path to clipboard: #{native_path}"
            rescue => error
                UI.messagebox("Copy to clipboard failed: #{error.message}")
            end
        end

# endregion -------------------------------------------------------------------

    end # module Na__ImageCarousel__DialogManager
end # module Na__Noble3dModellingTools

# =============================================================================
# END OF FILE
# =============================================================================
