# =============================================================================
# NA SKETCHUP NOTEPAD - APP UTILS - CLIPBOARD (PICTURES, TEXT, FILE LISTS)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__AppUtils__Clipboard__.rb
# NAMESPACE  : Na__SketchUpNotepad::Na__Clipboard
# MODULE     : Na__Clipboard (module functions)
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : Put pictures, text and file lists on the Windows clipboard,
#              one at a time or as a timed sequence, without blocking SketchUp
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - SketchUp's Ruby has no clipboard API (note 15) and clip.exe takes text
#   only. Every job here goes to Windows PowerShell 5.1 running
#   Na__SketchUpNotepad__AppUtils__ClipboardRunner__.ps1 with a small UTF-8
#   JSON job file. The runner writes a JSON report; a UI.start_timer polls for
#   it and calls the caller's block. No Ruby thread, no wait on the main
#   thread (note 18: Ruby worker threads stall in SketchUp).
# - NO CONSOLE FLASH: the runner starts through kernel32 CreateProcessW with
#   CREATE_NO_WINDOW (Fiddle). Process.spawn from SketchUp, a GUI app, would
#   open a console window for a moment; it is only the fallback.
# - ONE AT A TIME: jobs queue, so a Copy All sequence and a later single copy
#   never interleave on the clipboard.
# - A job that writes no report within its time limit is stopped, and its
#   block is told so.
# - Steps: { kind: :image, path: }, { kind: :text, text: },
#   { kind: :files, paths: [] }. A picture goes on as "PNG" and as a bitmap;
#   text as Unicode; files as a file-drop list.
# - READING (get_text, for SPELL's menu Paste): a read_text step in the same
#   queue, so a read never overtakes a copy still running. The runner reads
#   the Unicode text and puts it in its report; no text gives ''.
#
# PUBLIC API (contract 4.2):
#   Na__Clipboard.set_text(text) { |result| ... }            -> job id or nil
#   Na__Clipboard.set_image_file(path) { |result| ... }      -> job id or nil
#   Na__Clipboard.set_file_list(paths) { |result| ... }      -> job id or nil
#   Na__Clipboard.run_sequence(steps, delay_ms) { |r| ... }  -> job id or nil
#   Na__Clipboard.get_text { |r| ... }                       -> job id or nil
#   Na__Clipboard.history_enabled?                           -> true, false or nil
#   result = { ok:, job_id:, steps_done:, steps_total:, history_enabled:, message: }
#   get_text's r = { ok:, text:, message: } (text '' when there is none)
#   The block is called later from a timer; on a refused job (a missing file,
#   no steps) it is called at once and the method returns nil.
#
# =============================================================================

require 'json'
require 'tmpdir'
require 'securerandom'

module Na__SketchUpNotepad
    module Na__Clipboard

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_RUNNER_PATH       = File.join(__dir__, 'Na__SketchUpNotepad__AppUtils__ClipboardRunner__.ps1').freeze unless defined?(NA_RUNNER_PATH)
        NA_JOB_FOLDER_NAME   = 'Na__SketchUpNotepad__ClipboardJobs'.freeze  unless defined?(NA_JOB_FOLDER_NAME)
        NA_DEFAULT_DELAY_MS  = 700                                          unless defined?(NA_DEFAULT_DELAY_MS)   # <-- Time for Win+V history to record each step (provisional)
        NA_POLL_SECONDS      = 0.15                                         unless defined?(NA_POLL_SECONDS)
        NA_BASE_TIMEOUT_S    = 20.0                                         unless defined?(NA_BASE_TIMEOUT_S)     # <-- PowerShell cold start plus the first step
        NA_STEP_TIMEOUT_S    = 4.0                                          unless defined?(NA_STEP_TIMEOUT_S)     # <-- Each further step, on top of its delay
        NA_JOB_FILE_MAX_AGE  = 24 * 60 * 60                                 unless defined?(NA_JOB_FILE_MAX_AGE)   # <-- Stale job files tidied after a day
        NA_CREATE_NO_WINDOW  = 0x08000000                                   unless defined?(NA_CREATE_NO_WINDOW)
        NA_STARTF_SHOWWINDOW = 0x00000001                                   unless defined?(NA_STARTF_SHOWWINDOW)
        NA_STEP_KINDS        = %w[image text files read_text].freeze        unless defined?(NA_STEP_KINDS)

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Module State (survives Reload Plugin Data)
# -----------------------------------------------------------------------------

        @na_queue           ||= []
        @na_current         ||= nil
        @na_timer_id        ||= nil
        @na_ticking         ||= false
        @na_history_enabled   = nil unless defined?(@na_history_enabled)
        @na_last_launch     ||= ''                                           # <-- 'create_process' or 'spawn', for diagnostics

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Unicode Text on the Clipboard
        # ------------------------------------------------------------
        def self.set_text(text, &on_done)
            self.run_sequence([{ kind: :text, text: text.to_s }], 0, &on_done)
        end
        # ---------------------------------------------------------------

        # FUNCTION | One Picture on the Clipboard ("PNG" plus a bitmap)
        # ------------------------------------------------------------
        def self.set_image_file(path, &on_done)
            self.run_sequence([{ kind: :image, path: path }], 0, &on_done)
        end
        # ---------------------------------------------------------------

        # FUNCTION | A File-Drop List on the Clipboard
        # ------------------------------------------------------------
        def self.set_file_list(paths, &on_done)
            self.run_sequence([{ kind: :files, paths: Array(paths) }], 0, &on_done)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Read the Clipboard's Unicode Text, Without Blocking
        # ------------------------------------------------------------
        # Queued like every job, so it waits for a copy still running. The
        # block gets { ok:, text:, message: }; text is '' when the clipboard
        # holds no text (a picture, files, or nothing).
        # @return [String, nil] the job id
        def self.get_text(&on_done)
            self.run_sequence([{ kind: :read_text }], 0) do |r|
                self.na_call_back(on_done, { ok: r[:ok] == true, text: r[:text].to_s, message: r[:message].to_s })
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Timed Sequence of Steps, Run in One Hidden Process
        # ------------------------------------------------------------
        # @param steps    [Array<Hash>] { kind: :image|:text|:files, path:|text:|paths: }
        # @param delay_ms [Integer]     pause between steps (clipboard history needs one)
        # @return [String, nil] the job id, or nil when the job was refused
        def self.run_sequence(steps, delay_ms = NA_DEFAULT_DELAY_MS, &on_done)
            clean, problem = self.na_validate_steps(steps)
            if problem
                self.na_call_back(on_done, { ok: false, job_id: nil, steps_done: 0, steps_total: Array(steps).length,
                                             history_enabled: @na_history_enabled, message: problem })
                return nil
            end
            job_id = "NJ_#{SecureRandom.hex(4)}"
            delay  = [[delay_ms.to_i, 0].max, 10_000].min
            @na_queue << { id: job_id, steps: clean, delay_ms: delay, on_done: on_done }
            self.na_pump
            self.na_ensure_timer
            job_id
        end
        # ---------------------------------------------------------------

        # FUNCTION | Is Windows Clipboard History (Win+V) Switched On?
        # ------------------------------------------------------------
        # Read from the registry; nil when it cannot be read (then the last
        # runner report is the answer, if any).
        def self.history_enabled?
            value = self.na_read_history_registry
            @na_history_enabled = value unless value.nil?
            @na_history_enabled
        end
        # ---------------------------------------------------------------

        # FUNCTION | Is a Job Running or Waiting?
        # ------------------------------------------------------------
        def self.busy?
            !@na_current.nil? || !@na_queue.empty?
        end
        # ---------------------------------------------------------------

        # FUNCTION | Wait for Every Job to Finish (OFFLINE TESTS ONLY)
        # ------------------------------------------------------------
        # Never call this inside SketchUp: it sleeps on the main thread. The
        # live path is the timer.
        def self.na_wait_until_idle(timeout_s = 60.0)
            deadline = Time.now + timeout_s
            while self.busy? && Time.now < deadline
                self.na_tick
                sleep(NA_POLL_SECONDS)
            end
            !self.busy?
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Queue and Timer
# -----------------------------------------------------------------------------

        # FUNCTION | Start the Next Job When None Is Running
        # ------------------------------------------------------------
        def self.na_pump
            return if @na_current || @na_queue.empty?
            job = @na_queue.shift
            begin
                self.na_start_job(job)
                @na_current = job
            rescue StandardError => e
                self.na_call_back(job[:on_done], { ok: false, job_id: job[:id], steps_done: 0, steps_total: job[:steps].length,
                                                   history_enabled: @na_history_enabled, message: "Clipboard could not start: #{e.message}" })
                self.na_pump
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | One Repeating Timer While There Is Work
        # ------------------------------------------------------------
        def self.na_ensure_timer
            return unless defined?(UI) && UI.respond_to?(:start_timer)
            return if @na_timer_id
            @na_timer_id = UI.start_timer(NA_POLL_SECONDS, true) { self.na_tick }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Stop the Timer When Idle
        # ------------------------------------------------------------
        def self.na_stop_timer
            return unless @na_timer_id
            UI.stop_timer(@na_timer_id) if defined?(UI) && UI.respond_to?(:stop_timer)
            @na_timer_id = nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | Timer Tick: Read a Finished Report, or Time a Job Out
        # ------------------------------------------------------------
        def self.na_tick
            return if @na_ticking                                            # <-- A modal can re-fire the timer (note 15)
            @na_ticking = true
            begin
                job = @na_current
                if job
                    if File.file?(job[:report_path])
                        self.na_finish(job, self.na_read_report(job))
                    elsif Time.now > job[:deadline]
                        self.na_kill(job[:pid])
                        self.na_finish(job, { ok: false, steps_done: 0, message: 'The clipboard runner did not answer in time, so it was stopped.' })
                    end
                end
                self.na_pump
                self.na_stop_timer unless self.busy?
            rescue StandardError => e
                puts "[Na__SketchUpNotepad] Clipboard timer error: #{e.message}"
                @na_current = nil
            ensure
                @na_ticking = false
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | Close a Job: Tidy Its Files and Call Its Block
        # ------------------------------------------------------------
        def self.na_finish(job, report)
            @na_current = nil
            @na_history_enabled = report[:history_enabled] unless report[:history_enabled].nil?
            [job[:job_path], job[:report_path]].each { |p| File.delete(p) if p && File.file?(p) rescue nil }
            result = {
                ok:              report[:ok] == true,
                job_id:          job[:id],
                steps_done:      report[:steps_done].to_i,
                steps_total:     job[:steps].length,
                history_enabled: @na_history_enabled,
                message:         report[:message].to_s
            }
            result[:text] = report[:text].to_s if job[:steps].any? { |s| s['Kind'] == 'read_text' }
            self.na_call_back(job[:on_done], result)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Call a Caller's Block, Never Letting It Break the Queue
        # ------------------------------------------------------------
        def self.na_call_back(block, result)
            return unless block
            block.call(result)
        rescue StandardError => e
            puts "[Na__SketchUpNotepad] Clipboard callback error: #{e.message}"
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Jobs on Disk
# -----------------------------------------------------------------------------

        # FUNCTION | Check and Normalise the Steps
        # ------------------------------------------------------------
        # @return [Array] [clean_steps, nil] or [nil, problem]
        def self.na_validate_steps(steps)
            list = Array(steps)
            return [nil, 'Nothing to copy.'] if list.empty?
            clean = []
            list.each_with_index do |step, i|
                kind = (step[:kind] || step['kind']).to_s
                return [nil, "Step #{i + 1} has an unknown kind: #{kind}"] unless NA_STEP_KINDS.include?(kind)
                case kind
                when 'image'
                    path = self.na_native_path(step[:path] || step['path'])
                    return [nil, "Picture not found: #{path}"] unless File.file?(path)
                    clean << { 'Kind' => 'image', 'Path' => path }
                when 'text'
                    text = self.na_utf8(step[:text] || step['text'])
                    clean << { 'Kind' => 'text', 'Text' => text }
                when 'read_text'
                    clean << { 'Kind' => 'read_text' }
                when 'files'
                    paths = Array(step[:paths] || step['paths']).map { |p| self.na_native_path(p) }
                    return [nil, 'No files to copy.'] if paths.empty?
                    missing = paths.find { |p| !File.file?(p) }
                    return [nil, "File not found: #{missing}"] if missing
                    clean << { 'Kind' => 'files', 'Paths' => paths }
                end
            end
            [clean, nil]
        end
        # ---------------------------------------------------------------

        # FUNCTION | Write the Job File and Start the Runner
        # ------------------------------------------------------------
        def self.na_start_job(job)
            folder = self.na_job_folder
            job[:job_path]    = File.join(folder, "#{job[:id]}__ClipboardJob__.json")
            job[:report_path] = File.join(folder, "#{job[:id]}__ClipboardJob__.report.json")
            payload = { 'Job' => job[:id], 'DelayMs' => job[:delay_ms], 'Steps' => job[:steps] }
            File.binwrite(job[:job_path], JSON.generate(payload))           # <-- UTF-8, no byte order mark
            job[:deadline] = Time.now + NA_BASE_TIMEOUT_S + job[:steps].length * (NA_STEP_TIMEOUT_S + job[:delay_ms] / 1000.0)
            job[:pid]      = self.na_launch(job[:job_path])
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Job Folder, Tidied of Stale Files
        # ------------------------------------------------------------
        def self.na_job_folder
            folder = File.join(Dir.tmpdir, NA_JOB_FOLDER_NAME).tr('\\', '/')
            Dir.mkdir(folder) unless File.directory?(folder)
            cutoff = Time.now - NA_JOB_FILE_MAX_AGE
            Dir.glob(File.join(folder, 'NJ_*')).each do |p|
                File.delete(p) if File.file?(p) && File.mtime(p) < cutoff rescue nil
            end
            folder
        end
        # ---------------------------------------------------------------

        # FUNCTION | Read the Runner's Report (UTF-8, maybe with a byte order mark)
        # ------------------------------------------------------------
        def self.na_read_report(job)
            raw  = File.read(job[:report_path], encoding: 'bom|utf-8')
            data = JSON.parse(raw)
            {
                ok:              data['Ok'] == true,
                steps_done:      data['StepsDone'].to_i,
                history_enabled: data['HistoryEnabled'].nil? ? nil : data['HistoryEnabled'] == true,
                message:         data['Message'].to_s,
                text:            data['Text'].is_a?(String) ? self.na_utf8(data['Text']) : nil
            }
        rescue StandardError => e
            { ok: false, steps_done: 0, message: "The clipboard report could not be read: #{e.message}" }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Starting the Runner Without a Console Window
# -----------------------------------------------------------------------------

        # FUNCTION | Start PowerShell on the Job; Returns the Process Id
        # ------------------------------------------------------------
        def self.na_launch(job_path)
            exe  = File.join(ENV['SystemRoot'] || 'C:/Windows', 'System32', 'WindowsPowerShell', 'v1.0', 'powershell.exe')
            args = ['-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-STA',
                    '-WindowStyle', 'Hidden', '-File', self.na_native_path(NA_RUNNER_PATH), self.na_native_path(job_path)]
            begin
                pid = self.na_create_process_hidden(self.na_native_path(exe), args)
                @na_last_launch = 'create_process'
                return pid
            rescue StandardError, LoadError => e
                puts "[Na__SketchUpNotepad] CreateProcessW unavailable (#{e.message}); using Process.spawn"
            end
            @na_last_launch = 'spawn'
            pid = Process.spawn(self.na_native_path(exe), *args, [:out, :err] => File::NULL)
            Process.detach(pid)
            pid
        end
        # ---------------------------------------------------------------

        # FUNCTION | kernel32 CreateProcessW With CREATE_NO_WINDOW (Fiddle)
        # ------------------------------------------------------------
        # STARTUPINFOW is 104 bytes and PROCESS_INFORMATION 24 on 64-bit
        # Windows (SketchUp is 64-bit only).
        def self.na_create_process_hidden(exe, args)
            require 'fiddle'
            @na_kernel32       ||= Fiddle.dlopen('kernel32')
            @na_create_process ||= Fiddle::Function.new(
                @na_kernel32['CreateProcessW'],
                [Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP, Fiddle::TYPE_INT,
                 Fiddle::TYPE_INT, Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP],
                Fiddle::TYPE_INT)
            @na_close_handle   ||= Fiddle::Function.new(@na_kernel32['CloseHandle'], [Fiddle::TYPE_VOIDP], Fiddle::TYPE_INT)

            command = ([exe] + args).map { |a| self.na_quote_arg(a) }.join(' ')
            wide    = self.na_utf16le_z(command)
            cmdline = Fiddle::Pointer.malloc(wide.bytesize, Fiddle::RUBY_FREE)   # <-- CreateProcessW may write into it
            cmdline[0, wide.bytesize] = wide

            startup = Fiddle::Pointer.malloc(104, Fiddle::RUBY_FREE)
            startup[0, 104] = "\0" * 104
            startup[0, 4]   = [104].pack('V')                                # <-- cb
            startup[60, 4]  = [NA_STARTF_SHOWWINDOW].pack('V')               # <-- dwFlags
            startup[64, 2]  = [0].pack('v')                                  # <-- wShowWindow = SW_HIDE
            info = Fiddle::Pointer.malloc(24, Fiddle::RUBY_FREE)
            info[0, 24] = "\0" * 24

            ok = @na_create_process.call(nil, cmdline, nil, nil, 0, NA_CREATE_NO_WINDOW, nil, nil, startup, info)
            raise "CreateProcessW failed (#{Fiddle.win32_last_error rescue '?'})" if ok.zero?

            h_process, h_thread = info[0, 16].unpack('Q<Q<')
            pid = info[16, 4].unpack1('V')
            @na_close_handle.call(h_thread)
            @na_close_handle.call(h_process)
            pid
        end
        # ---------------------------------------------------------------

        # FUNCTION | Quote One Argument for a Windows Command Line
        # ------------------------------------------------------------
        # The MSVC rules: backslashes before a quote are doubled, quotes are
        # escaped, and the whole is wrapped when it holds a space or a tab.
        def self.na_quote_arg(arg)
            s = arg.to_s
            return s if !s.empty? && s !~ /[ \t"]/
            out = +'"'
            slashes = 0
            s.each_char do |c|
                if c == '\\'
                    slashes += 1
                elsif c == '"'
                    out << ('\\' * (slashes * 2 + 1)) << '"'
                    slashes = 0
                else
                    out << ('\\' * slashes) << c
                    slashes = 0
                end
            end
            out << ('\\' * (slashes * 2)) << '"'
            out
        end
        # ---------------------------------------------------------------

        # FUNCTION | Stop a Runner That Overran
        # ------------------------------------------------------------
        def self.na_kill(pid)
            Process.kill('KILL', pid) if pid
        rescue StandardError
            nil                                                              # <-- Already gone
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Clipboard History Setting (HKCU\Software\Microsoft\Clipboard)
# -----------------------------------------------------------------------------

        # FUNCTION | Read EnableClipboardHistory Through advapi32 RegGetValueW
        # ------------------------------------------------------------
        # Absent means off (Windows' default). nil only when the read itself
        # fails. win32/registry is avoided: it needs Encoding::UTF_16LE at load.
        def self.na_read_history_registry
            require 'fiddle'
            @na_advapi32     ||= Fiddle.dlopen('advapi32')
            @na_reg_get_value ||= Fiddle::Function.new(
                @na_advapi32['RegGetValueW'],
                [Fiddle::TYPE_LONG_LONG, Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP, Fiddle::TYPE_INT,
                 Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP],
                Fiddle::TYPE_LONG)
            hkcu   = -2147483647                                             # <-- HKEY_CURRENT_USER, 0x80000001 sign-extended
            data   = Fiddle::Pointer.malloc(4, Fiddle::RUBY_FREE)
            size   = Fiddle::Pointer.malloc(4, Fiddle::RUBY_FREE)
            data[0, 4] = [0].pack('V')
            size[0, 4] = [4].pack('V')
            status = @na_reg_get_value.call(hkcu, self.na_utf16le_z('Software\\Microsoft\\Clipboard'),
                                            self.na_utf16le_z('EnableClipboardHistory'), 0x00000010, nil, data, size)
            return false if status == 2                                      # <-- ERROR_FILE_NOT_FOUND: never switched on
            return nil unless status.zero?
            data[0, 4].unpack1('V') == 1
        rescue StandardError, LoadError
            nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Text Helpers
# -----------------------------------------------------------------------------

        # FUNCTION | A Windows Path With Backslashes
        # ------------------------------------------------------------
        def self.na_native_path(path)
            File.expand_path(self.na_utf8(path)).tr('/', '\\')
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Valid UTF-8 String
        # ------------------------------------------------------------
        def self.na_utf8(value)
            s    = value.to_s.dup
            name = s.encoding.name                                           # <-- By name: offline Ruby lacks some Encoding constants
            s.force_encoding('UTF-8') if name == 'ASCII-8BIT' || name == 'US-ASCII'
            s = s.encode('UTF-8', invalid: :replace, undef: :replace, replace: '?') unless s.encoding.name == 'UTF-8'
            s.valid_encoding? ? s : s.scrub('?')
        end
        # ---------------------------------------------------------------

        # FUNCTION | UTF-16LE Bytes With a Terminating Null
        # ------------------------------------------------------------
        # Built by hand from code points: it works even where the UTF-16
        # encodings are not loaded (SketchUp's Ruby used offline).
        def self.na_utf16le_z(value)
            units = []
            self.na_utf8(value).each_codepoint do |cp|
                if cp > 0xFFFF
                    cp -= 0x10000
                    units << (0xD800 + (cp >> 10)) << (0xDC00 + (cp & 0x3FF))
                else
                    units << cp
                end
            end
            units << 0
            units.pack('v*')
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end
