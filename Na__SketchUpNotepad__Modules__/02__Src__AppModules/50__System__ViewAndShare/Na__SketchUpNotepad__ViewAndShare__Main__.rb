# =============================================================================
# NA SKETCHUP NOTEPAD - VIEW AND SHARE
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__ViewAndShare__Main__.rb
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : Ruby side of the View & Share tab: Copy All and Bake to PDF.
#
# DESCRIPTION:
# - Copy All: each image of the note, in order, goes on the clipboard one by one,
#   then the text with {{Image-01}} markers, through IMAGES' Na__Clipboard
#   (run_sequence). Windows clipboard history (Win+V) then holds them all, oldest
#   first. Measured 10-Dec-2026: a full-HD image needs at least 300 ms before the
#   next set (150 ms lost it), text 300 ms; 500 ms is used. History keeps 25
#   items, so a note with more images than that cannot all be held.
# - Bake to PDF: the page's rendered body is wrapped in a small HTML file with
#   MARKDOWN's rendered-document CSS inlined, printed by Microsoft Edge headless
#   (--print-to-pdf) into 90__UserData__UserFiles\02__AppCache__BakedPdfs, and
#   the PDF's absolute path goes on the clipboard. Edge runs as a child process
#   polled from a UI timer, so SketchUp never waits on it (note 18).
# - Both caches are purged after 30 days; the bake folder is purged here.
#
# =============================================================================

require 'json'
require 'fileutils'
require 'tmpdir'

module Na__SketchUpNotepad
    module Na__ViewAndShare

        # -----------------------------------------------------------------------------
        # REGION | Constants
        # -----------------------------------------------------------------------------

        NA_SHARE_COPY_DELAY_MS      = 500     unless defined?(NA_SHARE_COPY_DELAY_MS)       # <-- Per item; 300 measured as the floor for a full-HD image
        NA_SHARE_HISTORY_LIMIT      = 25      unless defined?(NA_SHARE_HISTORY_LIMIT)       # <-- Windows clipboard history holds 25 items
        NA_SHARE_PURGE_DAYS         = 30      unless defined?(NA_SHARE_PURGE_DAYS)          # <-- Baked PDFs older than this are deleted
        NA_SHARE_EDGE_TIMEOUT_S     = 90.0    unless defined?(NA_SHARE_EDGE_TIMEOUT_S)      # <-- Edge is killed after this
        NA_SHARE_POLL_S             = 0.25    unless defined?(NA_SHARE_POLL_S)              # <-- How often the bake timer looks
        NA_SHARE_NAME_MAX_CHARS     = 40      unless defined?(NA_SHARE_NAME_MAX_CHARS)      # <-- Model name part of the file name (MAX_PATH)
        NA_SHARE_IMAGE_ID_PATTERN   = /\AIMG_[0-9a-f]{8}\z/ unless defined?(NA_SHARE_IMAGE_ID_PATTERN)
        NA_SHARE_BAKE_SUFFIX        = 'NotepadBake' unless defined?(NA_SHARE_BAKE_SUFFIX)
        NA_SHARE_EDGE_PROFILE_PREFIX = 'Na__NotepadEdgeBake__' unless defined?(NA_SHARE_EDGE_PROFILE_PREFIX)
        NA_SHARE_IMAGE_SENTINEL     = 'file:///Na__NotepadImage/' unless defined?(NA_SHARE_IMAGE_SENTINEL)     # <-- Same string as the Share tab's JS
        NA_SHARE_EDGE_NOISE         = /sync|GetUpdates|gcm|registration_request|DEPRECATED_ENDPOINT|on_device_model|edge_auth/i unless defined?(NA_SHARE_EDGE_NOISE)

        NA_SHARE_REL_PDF_CACHE      = ['90__UserData__UserFiles', '02__AppCache__BakedPdfs'] unless defined?(NA_SHARE_REL_PDF_CACHE)
        NA_SHARE_REL_RENDERED_CSS   = ['03__Style__AppStylesheets', 'Na__SketchUpNotepad__Style__RenderedDocument__.css'] unless defined?(NA_SHARE_REL_RENDERED_CSS)

        @na_bake_job    ||= nil
        @na_copy_token  ||= 0
        @na_purged      ||= false

        # endregion -------------------------------------------------------------------


        # -----------------------------------------------------------------------------
        # REGION | Dialog Hooks (called by CORE's DialogManager)
        # -----------------------------------------------------------------------------

        # FUNCTION | Register the Tab's Callbacks
        # ------------------------------------------------------------
        # CORE parses the payload to a Hash and has its own broad rescue; ours
        # also frees the tab's button and says what failed in the tab.
        def self.register_callbacks(dialog)
            manager = Na__SketchUpNotepad::Na__DialogManager

            manager.Na__Dialog__AddCallback(dialog, 'Na__Notepad__Share__CopyAll') do |hash|
                begin
                    na_copy_all(na_parse_payload(hash))
                rescue StandardError => e
                    na_report_error('copyAll', "Copy All failed: #{e.message}", e)
                end
            end

            manager.Na__Dialog__AddCallback(dialog, 'Na__Notepad__Share__BakePdf') do |hash|
                begin
                    na_bake_pdf(na_parse_payload(hash))
                rescue StandardError => e
                    na_report_error('pdf', "Bake to PDF failed: #{e.message}", e)
                end
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | Page Ready: Purge Old Bakes Once per Session
        # ------------------------------------------------------------
        def self.on_dialog_ready(_dialog)
            return if @na_purged
            @na_purged = true
            na_purge_old_files(na_pdf_cache_dir, NA_SHARE_PURGE_DAYS)
        rescue StandardError => e
            puts "[Na__SketchUpNotepad] Bake folder purge failed: #{e.message}"
        end
        # ---------------------------------------------------------------

        # endregion -------------------------------------------------------------------


        # -----------------------------------------------------------------------------
        # REGION | Copy All
        # -----------------------------------------------------------------------------

        # FUNCTION | Images One by One, Then the Text
        # ------------------------------------------------------------
        def self.na_copy_all(payload)
            text   = payload['text'].to_s
            images = Array(payload['images'])
            if text.strip.empty? && images.empty?
                return na_send_status('copyAll', 'Nothing to copy: the note is empty.', 'error', false, title: 'Nothing to copy', detail: 'The note is empty.')
            end
            unless na_clipboard_ready?
                return na_send_status('copyAll', 'The clipboard system (Image Store) is not loaded: reload the plugin.', 'error', false,
                                      detail: 'The clipboard system is not loaded: reload the plugin.')
            end

            steps   = []
            missing = []
            images.each do |image|
                id    = image['id'].to_s
                label = image['label'].to_s.empty? ? id : image['label'].to_s
                path  = na_image_path(id)
                if path
                    steps << { kind: :image, path: path }
                else
                    missing << label
                end
            end
            steps << { kind: :text, text: text }

            token = (@na_copy_token += 1)
            na_send_status('copyAll', "Copying #{steps.length - 1} image(s) then the text...", 'info', true,
                           detail: "#{steps.length - 1} image(s), then the text.")

            # IMAGES' Na__Clipboard calls the block once: later from its timer,
            # or at once when it refuses the job (a missing file, no steps).
            Na__SketchUpNotepad::Na__Clipboard.run_sequence(steps, NA_SHARE_COPY_DELAY_MS) do |result|
                next unless token == @na_copy_token                                 # <-- A newer Copy All owns the status
                na_copy_all_done(result || {}, steps.length - 1, missing)
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | Report the Finished Sequence
        # ------------------------------------------------------------
        def self.na_copy_all_done(result, image_count, missing)
            ok      = result[:ok] == true
            history = na_history_state(result[:history_enabled])
            unless ok
                done  = result[:steps_done].to_i
                total = result[:steps_total].to_i
                return na_send_status('copyAll', "Copy All failed after #{done} of #{total} items: #{result[:message]}", 'error', false,
                                      detail: "Stopped after #{done} of #{total} items. #{na_clipboard_reason(result[:message])}")
            end
            clean = missing.empty? && history != :off
            na_send_status('copyAll', na_copy_all_message(image_count, missing, history), clean ? 'info' : 'error', false,
                           title: clean ? 'Copied' : 'Copied, with a warning',
                           detail: clean ? "#{image_count} image(s) then the text. Press Win+V to paste them in order." : na_copy_all_message(image_count, missing, history))
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Status Line After Copy All
        # ------------------------------------------------------------
        def self.na_copy_all_message(image_count, missing, history)
            parts = []
            parts << "Copied #{image_count} image(s) then the text: press Win+V and paste them in order."
            parts << "Missing from the model, skipped: #{missing.join(', ')}." unless missing.empty?
            if history == :off
                parts << 'Clipboard history is OFF, so only the text stayed: turn it on in Windows Settings, System, Clipboard.'
            end
            if image_count + 1 > NA_SHARE_HISTORY_LIMIT
                parts << "Clipboard history keeps #{NA_SHARE_HISTORY_LIMIT} items, so the first images were pushed out."
            end
            parts.join(' ')
        end
        # ---------------------------------------------------------------

        # FUNCTION | Clipboard History On (:on, :off, :unknown)
        # ------------------------------------------------------------
        # One home: IMAGES' Na__Clipboard reads the setting (Fiddle, since
        # win32/registry needs Encoding::UTF_16LE at load). The runner's own
        # report wins when it has one.
        def self.na_history_state(reported = nil)
            value = reported
            if value.nil? && na_clipboard_ready? && Na__SketchUpNotepad::Na__Clipboard.respond_to?(:history_enabled?)
                value = Na__SketchUpNotepad::Na__Clipboard.history_enabled?
            end
            return :unknown if value.nil?
            value ? :on : :off
        rescue StandardError
            :unknown
        end
        # ---------------------------------------------------------------

        # endregion -------------------------------------------------------------------


        # -----------------------------------------------------------------------------
        # REGION | Bake to PDF
        # -----------------------------------------------------------------------------

        # FUNCTION | Write the HTML, Start Edge, Poll It From a Timer
        # ------------------------------------------------------------
        def self.na_bake_pdf(payload)
            if @na_bake_job
                return na_send_status('pdf', 'A bake is already running: wait for it to finish.', 'info', true, detail: 'One is already running: wait for it to finish.')
            end
            body = payload['bodyHtml'].to_s
            return na_send_status('pdf', 'Nothing to bake: the note is empty.', 'error', false, title: 'Nothing to bake', detail: 'The note is empty.') if body.strip.empty?

            edge = na_find_edge
            unless edge
                return na_send_status('pdf', 'Bake to PDF needs Microsoft Edge, and msedge.exe was not found on this PC.', 'error', false,
                                      detail: 'It needs Microsoft Edge, and msedge.exe was not found on this PC.')
            end

            folder = na_pdf_cache_dir
            FileUtils.mkdir_p(folder)
            stem      = "#{Time.now.strftime('%Y%m%d-%H%M%S')}__#{na_model_name_part}__#{NA_SHARE_BAKE_SUFFIX}__"
            html_path = File.join(folder, "#{stem}.html")
            pdf_path  = File.join(folder, "#{stem}.pdf")
            log_path  = File.join(folder, "#{stem}.log")
            File.delete(pdf_path) if File.file?(pdf_path)

            body = na_rewrite_image_sources(body, Array(payload['imageIds']))
            File.write(html_path, na_build_document_html(body), mode: 'w:UTF-8')
            profile = Dir.mktmpdir(NA_SHARE_EDGE_PROFILE_PREFIX)                    # <-- A fresh profile per bake, deleted after

            args = [
                edge,
                '--headless=new',
                '--disable-gpu',
                '--no-first-run',
                '--no-default-browser-check',
                '--disable-extensions',
                '--disable-sync',                                                    # <-- No sign-in or sync chatter in the log
                '--disable-background-networking',
                '--allow-file-access-from-files',
                "--user-data-dir=#{na_win_path(profile)}",                            # <-- Never shared with another bake or Adam's Edge
                '--no-pdf-header-footer',
                '--run-all-compositor-stages-before-draw',
                '--virtual-time-budget=10000',                                       # <-- Lets every image decode before printing
                "--print-to-pdf=#{na_win_path(pdf_path)}",
                na_file_url(html_path)
            ]
            begin
                pid = Process.spawn(*args, [:out, :err] => [log_path, 'w'])
            rescue StandardError
                na_remove_profile(profile)
                raise
            end
            @na_bake_job = { pid: pid, started: Time.now, html: html_path, pdf: pdf_path, log: log_path, profile: profile }
            na_send_status('pdf', 'Baking the PDF with Microsoft Edge...', 'info', true, detail: 'Microsoft Edge is printing the note.')

            @na_bake_job[:timer] = UI.start_timer(NA_SHARE_POLL_S, true) { na_poll_bake }
        end
        # ---------------------------------------------------------------

        # FUNCTION | One Poll of the Edge Process
        # ------------------------------------------------------------
        def self.na_poll_bake
            job = @na_bake_job
            return unless job
            waited = Process.wait2(job[:pid], Process::WNOHANG)
            if waited.nil?
                return if Time.now - job[:started] < NA_SHARE_EDGE_TIMEOUT_S
                begin
                    Process.kill('KILL', job[:pid])
                rescue StandardError
                    # Already gone
                end
                return na_finish_bake(job, false, "Edge did not finish within #{NA_SHARE_EDGE_TIMEOUT_S.to_i} s.")
            end
            job[:exit_code] = waited[1].exitstatus
            na_finish_bake(job, true, nil)
        rescue Errno::ECHILD
            na_finish_bake(job, true, nil)                                           # <-- Reaped already: judge by the file
        rescue StandardError => e
            na_finish_bake(job, false, e.message) if job
        end
        # ---------------------------------------------------------------

        # FUNCTION | Judge the Output, Copy the Path, Clear the Job on Every Path
        # ------------------------------------------------------------
        def self.na_finish_bake(job, exited, reason)
            UI.stop_timer(job[:timer]) if job[:timer]
            @na_bake_job = nil
            na_remove_profile(job[:profile])

            if exited && na_valid_pdf?(job[:pdf])
                File.delete(job[:html]) if File.file?(job[:html])
                File.delete(job[:log])  if File.file?(job[:log])
                na_copy_pdf_path(na_win_path(job[:pdf]))
            else
                log    = File.file?(job[:log]) ? File.read(job[:log], encoding: 'bom|utf-8').to_s.strip : ''
                said   = log.lines.reject { |l| l =~ NA_SHARE_EDGE_NOISE }.join.strip      # <-- Sync and service chatter hides the reason
                said   = said[-600..] || said
                code   = job[:exit_code].nil? ? nil : "Edge exit code #{job[:exit_code]}."
                detail = [reason, code, said.empty? ? 'Edge exited without writing a PDF.' : "Edge said: #{said}"].compact.join(' ')
                na_send_status('pdf', "Bake to PDF failed. #{detail}", 'error', false, detail: detail)
                puts "[Na__SketchUpNotepad] Bake to PDF failed: #{detail} (HTML kept: #{job[:html]})"
                puts "[Na__SketchUpNotepad] Edge's full log:\n#{log}" unless log.empty? || log == said
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | Put the PDF's Path on the Clipboard, Then Say So
        # ------------------------------------------------------------
        def self.na_copy_pdf_path(path)
            puts "[Na__SketchUpNotepad] PDF baked: #{path}"
            unless na_clipboard_ready?
                return na_send_status('pdf', "PDF baked (path NOT copied, the clipboard system is not loaded): #{path}", 'error', false, path,
                                      title: 'PDF baked, path not copied', detail: 'The clipboard system is not loaded.')
            end
            na_send_status('pdf', "PDF baked, copying its path: #{path}", 'info', true, path, title: 'PDF baked', detail: 'Copying its path...')
            Na__SketchUpNotepad::Na__Clipboard.set_text(path) do |result|
                result ||= {}
                if result[:ok] == true
                    na_send_status('pdf', "PDF baked, path copied: #{path}", 'info', false, path, title: 'PDF baked', detail: 'Its path is on the clipboard.')
                else
                    na_send_status('pdf', "PDF baked, but the path was NOT copied (#{result[:message]}): #{path}", 'error', false, path,
                                   title: 'PDF baked, path not copied', detail: na_clipboard_reason(result[:message]))
                end
            end
        rescue StandardError => e
            puts "[Na__SketchUpNotepad] PDF baked, but the path was NOT copied (#{e.message}): #{path}"
            na_send_status('pdf', "PDF baked, but the path was NOT copied (#{e.message}): #{path}", 'error', false, path,
                           title: 'PDF baked, path not copied', detail: na_clipboard_reason(e.message))
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Real PDF: Signature and a Sensible Size
        # ------------------------------------------------------------
        def self.na_valid_pdf?(path)
            return false unless File.file?(path) && File.size(path) > 1000
            File.binread(path, 5) == '%PDF-'
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Self-Contained Document Edge Prints
        # ------------------------------------------------------------
        def self.na_build_document_html(body_html)
            css_path = File.join(na_modules_root, *NA_SHARE_REL_RENDERED_CSS)
            css      = File.file?(css_path) ? File.read(css_path, encoding: 'bom|utf-8') : ''
            title    = na_escape_html(na_model_title)
            stamp    = Time.now.strftime('%d-%b-%Y %H:%M')
            <<~HTML
                <!DOCTYPE html>
                <html lang="en-GB">
                <head>
                <meta charset="UTF-8">
                <title>#{title} | Notepad</title>
                <style>
                #{css.gsub('</style') { '<\\/style' }}
                </style>
                <style>
                @page { size: A4 portrait; margin: 16mm 15mm 16mm 15mm; }
                html, body { margin: 0; padding: 0; background: #ffffff; }
                body { font-family: 'Open Sans', 'Segoe UI', sans-serif; color: #333333; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
                .Na__NotepadBake__Header { display: flex; justify-content: space-between; align-items: baseline; gap: 12px;
                    font-size: 8.5pt; color: #787369; border-bottom: 0.4mm solid #d0d0d0; padding-bottom: 2mm; margin-bottom: 6mm; }
                .Na__NotepadBake__Header strong { color: #333333; font-weight: 600; }
                .Na__Notepad__Rendered img { max-width: 100%; height: auto; }
                .Na__Notepad__Rendered figure, .Na__Notepad__Rendered img, .Na__Notepad__Rendered pre,
                .Na__Notepad__Rendered table { break-inside: avoid; page-break-inside: avoid; }
                .Na__Notepad__Rendered h1, .Na__Notepad__Rendered h2, .Na__Notepad__Rendered h3 { break-after: avoid; page-break-after: avoid; }
                .Na__Notepad__Rendered pre { white-space: pre-wrap; word-wrap: break-word; }
                </style>
                </head>
                <body>
                <div class="Na__NotepadBake__Header"><span><strong>#{title}</strong> &middot; Notepad</span><span>Noble Architecture &middot; #{stamp}</span></div>
                <div class="Na__Notepad__Rendered">
                #{body_html}
                </div>
                </body>
                </html>
            HTML
        end
        # ---------------------------------------------------------------

        # FUNCTION | Point Every Image at a File on Disk
        # ------------------------------------------------------------
        # The page sends file:///Na__NotepadImage/<id> for an image its manifest
        # had no cache file for (a sentinel that passes MARKDOWN's URL check);
        # file: and data: sources pass through. Any image id is rebuilt from the
        # model when its cache file was purged (IMAGES' ensure_cached). An image
        # the model no longer holds becomes the same "not available" note the
        # tab shows (MARKDOWN's .Na__Notepad__FigMissing), never an empty box.
        def self.na_rewrite_image_sources(body, image_ids)
            image_ids.each { |id| na_image_path(id.to_s) }                          # <-- Rebuild purged cache files first
            sentinel = Regexp.escape(NA_SHARE_IMAGE_SENTINEL)
            body.gsub(/<img\b[^>]*\bsrc\s*=\s*["']#{sentinel}(IMG_[0-9a-f]{8})["'][^>]*>/) do
                tag  = Regexp.last_match(0)
                id   = Regexp.last_match(1)
                path = na_image_path(id)
                if path
                    url = na_file_url(path)
                    tag.sub(/#{sentinel}#{id}/) { url }
                else
                    %(<span class="Na__Notepad__FigMissing" data-na-missing="#{id}">#{id} is not in this model any more</span>)
                end
            end
        end
        # ---------------------------------------------------------------

        # endregion -------------------------------------------------------------------


        # -----------------------------------------------------------------------------
        # REGION | Collaborators (IMAGES, the clipboard, CORE's paths)
        # -----------------------------------------------------------------------------

        # FUNCTION | Is IMAGES' Clipboard Loaded
        # ------------------------------------------------------------
        def self.na_clipboard_ready?
            defined?(Na__SketchUpNotepad::Na__Clipboard) &&
                Na__SketchUpNotepad::Na__Clipboard.respond_to?(:run_sequence) &&
                Na__SketchUpNotepad::Na__Clipboard.respond_to?(:set_text) ? true : false
        end
        # ---------------------------------------------------------------

        # FUNCTION | An Image's Cache File (rebuilt from the model when purged)
        # ------------------------------------------------------------
        def self.na_image_path(id)
            return nil unless id.match?(NA_SHARE_IMAGE_ID_PATTERN)
            return nil unless defined?(Na__SketchUpNotepad::Na__ImageStore) &&
                              Na__SketchUpNotepad::Na__ImageStore.respond_to?(:ensure_cached)
            path = Na__SketchUpNotepad::Na__ImageStore.ensure_cached(id)
            path && File.file?(path) ? File.expand_path(path) : nil
        rescue StandardError => e
            puts "[Na__SketchUpNotepad] Image #{id} could not be resolved: #{e.message}"
            nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Modules Folder (two levels above this file)
        # ------------------------------------------------------------
        def self.na_modules_root
            File.expand_path('../..', __dir__)
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Bake Folder (CORE's constant when present)
        # ------------------------------------------------------------
        def self.na_pdf_cache_dir
            app_data = defined?(Na__SketchUpNotepad::Na__AppData) ? Na__SketchUpNotepad::Na__AppData : nil
            if app_data && app_data.const_defined?(:NA_PATH_CACHE_PDFS, false)
                return app_data.const_get(:NA_PATH_CACHE_PDFS).to_s
            end
            File.join(na_modules_root, *NA_SHARE_REL_PDF_CACHE)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Delete a Bake's Own Edge Profile Folder
        # ------------------------------------------------------------
        # Edge's helper processes can hold a file for a moment after the main
        # process exits: one retry on a timer, then a note on the console.
        def self.na_remove_profile(folder, retry_once = true)
            return if folder.nil? || !File.directory?(folder)
            FileUtils.rm_rf(folder)
            return unless File.directory?(folder)
            if retry_once
                UI.start_timer(2.0, false) { na_remove_profile(folder, false) }
            else
                puts "[Na__SketchUpNotepad] Could not delete Edge's bake profile: #{folder}"
            end
        rescue StandardError => e
            puts "[Na__SketchUpNotepad] Could not delete Edge's bake profile #{folder}: #{e.message}"
        end
        # ---------------------------------------------------------------

        # FUNCTION | Find msedge.exe in Its Install Folders
        # ------------------------------------------------------------
        # Edge installs per machine under Program Files (x86) (its App Paths
        # entry points there), per user under LOCALAPPDATA. The registry is not
        # read: win32/registry needs Encoding::UTF_16LE at load.
        def self.na_find_edge
            bases = %w[ProgramFiles(x86) ProgramFiles ProgramW6432 LOCALAPPDATA].map { |var| ENV[var] }
            bases += ['C:/Program Files (x86)', 'C:/Program Files']
            bases.compact.uniq
                 .map  { |base| File.join(base.tr('\\', '/'), 'Microsoft', 'Edge', 'Application', 'msedge.exe') }
                 .find { |path| File.file?(path) }
        end
        # ---------------------------------------------------------------

        # endregion -------------------------------------------------------------------


        # -----------------------------------------------------------------------------
        # REGION | Small Helpers
        # -----------------------------------------------------------------------------

        # FUNCTION | Parse a Bridge Payload (a JSON string or a Hash)
        # ------------------------------------------------------------
        def self.na_parse_payload(json)
            return json if json.is_a?(Hash)
            parsed = JSON.parse(json.to_s)
            parsed.is_a?(Hash) ? parsed : {}
        end
        # ---------------------------------------------------------------

        # FUNCTION | Status to the Page: { action, message, kind, busy, path }
        # ------------------------------------------------------------
        # Through CORE's one road to the page (false unless open and ready).
        # title, detail: the toast's words (1.0.8); without them the page uses
        # its own title for the action and the message.
        def self.na_send_status(action, message, kind, busy, path = nil, title: nil, detail: nil)
            data = { action: action, message: message.to_s, kind: kind, busy: busy ? true : false }
            data[:path]   = path          if path
            data[:title]  = title.to_s    if title
            data[:detail] = detail.to_s   if detail
            Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__CallJs('Na__Notepad.Share.onStatus', data)
        end

        # The clipboard runner's reason in plain words: Windows' "Requested
        # Clipboard operation did not succeed" means another app held it open
        # (Topham bake, 11-Dec-2026).
        def self.na_clipboard_reason(message)
            text = message.to_s.strip
            return 'Another app was holding the clipboard. Try again in a moment.' if text =~ /Requested Clipboard operation did not succeed|OpenClipboard|CLIPBRD_E/i
            return 'The clipboard did not answer.' if text.empty?

            text.length > 160 ? "#{text[0, 157]}..." : text
        end
        # ---------------------------------------------------------------

        # FUNCTION | Report an Error to the Page and the Ruby Console
        # ------------------------------------------------------------
        def self.na_report_error(action, message, error)
            puts "[Na__SketchUpNotepad] #{message}"
            puts error.backtrace.first(8).join("\n") if error && error.backtrace
            na_send_status(action, message, 'error', false)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Delete Files Older Than a Number of Days (one folder deep)
        # ------------------------------------------------------------
        def self.na_purge_old_files(folder, days)
            return 0 unless File.directory?(folder)
            cutoff  = Time.now - (days * 86_400)
            removed = 0
            Dir.glob(File.join(folder.tr('\\', '/'), '*')).each do |path|
                next unless File.file?(path)
                next unless File.mtime(path) < cutoff
                begin
                    File.delete(path)
                    removed += 1
                rescue StandardError => e
                    puts "[Na__SketchUpNotepad] Could not purge #{File.basename(path)}: #{e.message}"
                end
            end
            removed
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Model's Title for the Header
        # ------------------------------------------------------------
        def self.na_model_title
            model = Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__Model                # <-- The model the page shows, never active_model
            return 'Untitled model' unless model
            path = model.path.to_s
            return File.basename(path, '.*') unless path.empty?
            title = model.title.to_s
            title.empty? ? 'Untitled model' : title
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Model's Name as a Safe, Short File-Name Part
        # ------------------------------------------------------------
        def self.na_model_name_part
            part = na_model_title.gsub(/[^A-Za-z0-9_-]+/, '-').gsub(/-{2,}/, '-').gsub(/\A[-_]+|[-_]+\z/, '')
            part = 'UntitledModel' if part.empty?
            part[0, NA_SHARE_NAME_MAX_CHARS]
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Windows Path With Backslashes
        # ------------------------------------------------------------
        def self.na_win_path(path)
            File.expand_path(path).tr('/', '\\')
        end
        # ---------------------------------------------------------------

        # FUNCTION | A file:/// URL, Each Segment Percent-Encoded
        # ------------------------------------------------------------
        def self.na_file_url(path)
            parts = File.expand_path(path).tr('\\', '/').split('/')
            drive = parts.shift
            encoded = parts.map do |segment|
                segment.b.gsub(/[^A-Za-z0-9\-._~]/n) { |c| format('%%%02X', c.ord) }
            end
            "file:///#{drive}/#{encoded.join('/')}"
        end
        # ---------------------------------------------------------------

        # FUNCTION | Escape Text for HTML
        # ------------------------------------------------------------
        def self.na_escape_html(text)
            text.to_s.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;').gsub('"', '&quot;')
        end
        # ---------------------------------------------------------------

        # endregion -------------------------------------------------------------------

    end # module Na__ViewAndShare
end # module Na__SketchUpNotepad
