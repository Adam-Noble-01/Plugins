# =============================================================================
# NA SKETCHUP NOTEPAD - SPELL CHECK - MAIN (RUBY SIDE)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__SpellCheck__Main__.rb
# NAMESPACE  : Na__SketchUpNotepad
# MODULE     : Na__SketchUpNotepad::Na__SpellCheck
# AUTHOR     : Noble Architecture
# PURPOSE    : Reads and writes Adam's own word list (My Dictionary) and the
#              shipped starter list for the notepad's British spellcheck, and
#              is the right-click menu's road to the Windows clipboard
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - TWO FILES, both Adam's house JSON, in the layout of ValeVision's own
#   ValeVision__UserSpellings__.json (Meta, UpdatedIso, Groups of Group__Key,
#   Group__Title, Group__Note, Group__Words), so a word list can move between
#   the two apps:
#     90__UserData__UserFiles\03__UserData__CustomDictionary\
#         Na__SketchUpNotepad__UserData__CustomDictionary__.json   My Dictionary (git tracked)
#     05__Data__Dictionaries\
#         Na__SketchUpNotepad__Dictionary__ArchitecturalTerms__.json   the starter list (shipped)
# - THE APP WRITES ONE GROUP ONLY: AddedInTheApp ("Added in the Notepad"),
#   kept in alphabetical order. Every other group is Adam's, by hand.
# - A FILE THAT WILL NOT PARSE IS NEVER OVERWRITTEN: the page is told what is
#   wrong (line and column where Ruby's JSON gives them) and Add is refused
#   until the file is put right. A missing file is created on the first Add.
# - WRITES ARE ATOMIC: a temporary file beside it, read back and checked, then
#   renamed over the old one, so a crash never leaves half a file.
# - THE JSON LAYOUT comes from the ONE writer, Na__JsonHouseStyle (CAPTURE's),
#   in ValeVision's dump_house_style form: root keys hugging their colons, a
#   blank line between root blocks, word lists one to a line.
# - CLIPBOARD: Copy and Cut fall back to Na__Clipboard.set_text when the
#   browser refuses; Paste asks Na__Clipboard.get_text (IMAGES) when it exists.
#
# RUBY CALLBACKS : Na__Notepad__Spell__GetDictionaries, Na__Notepad__Spell__AddWord,
#                  Na__Notepad__Spell__RemoveWord, Na__Notepad__Spell__ClipboardSetText,
#                  Na__Notepad__Spell__ClipboardGetText
# JS CALLED      : Na__Notepad.Spell.onUserDictionary, Na__Notepad.Spell.onUserDictionarySaved,
#                  Na__Notepad.ContextMenu.onClipboardText
#
# =============================================================================

require 'json'
require 'fileutils'
require 'securerandom'

module Na__SketchUpNotepad
    module Na__SpellCheck

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_MODULES_ROOT      = File.expand_path(File.join(__dir__, '..', '..'))                                    unless defined?(NA_MODULES_ROOT)
        NA_USER_FILE_DEFAULT = File.join(NA_MODULES_ROOT, '90__UserData__UserFiles', '03__UserData__CustomDictionary',
                                         'Na__SketchUpNotepad__UserData__CustomDictionary__.json')                 unless defined?(NA_USER_FILE_DEFAULT)
        NA_STARTER_FILE_NAME = 'Na__SketchUpNotepad__Dictionary__ArchitecturalTerms__.json'                         unless defined?(NA_STARTER_FILE_NAME)

        NA_USER_PREFIX       = 'Na__SketchUpNotepad__CustomDictionary__'                                            unless defined?(NA_USER_PREFIX)
        NA_STARTER_PREFIX    = 'Na__SketchUpNotepad__ArchitecturalTerms__'                                          unless defined?(NA_STARTER_PREFIX)
        NA_APP_GROUP_KEY     = 'AddedInTheApp'                                                                      unless defined?(NA_APP_GROUP_KEY)
        NA_APP_GROUP_TITLE   = 'Added in the Notepad'                                                               unless defined?(NA_APP_GROUP_TITLE)
        NA_APP_GROUP_NOTE    = 'Words added from the notepad with Add to My Dictionary. The notepad keeps this group in alphabetical order and only ever writes here; move a word into a group above whenever you like.' unless defined?(NA_APP_GROUP_NOTE)
        NA_MAX_WORD_LENGTH   = 60                                                                                   unless defined?(NA_MAX_WORD_LENGTH)
        NA_WORD_PATTERN      = /\A[\p{L}\p{N}]+(?:['’][\p{L}\p{N}]+)*\z/u                                          unless defined?(NA_WORD_PATTERN)   # <-- ValeVision's WORD_PATTERN

        NA_JS_DICTIONARY     = 'Na__Notepad.Spell.onUserDictionary'                                                 unless defined?(NA_JS_DICTIONARY)
        NA_JS_SAVED          = 'Na__Notepad.Spell.onUserDictionarySaved'                                            unless defined?(NA_JS_SAVED)
        NA_JS_CLIPBOARD      = 'Na__Notepad.ContextMenu.onClipboardText'                                            unless defined?(NA_JS_CLIPBOARD)

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Paths (CORE's Constants When Loaded, Else This File's Own)
# -----------------------------------------------------------------------------

        # FUNCTION | My Dictionary's Full Path
        # ------------------------------------------------------------
        def self.Na__Spell__UserFile
            app = Na__SketchUpNotepad.const_defined?(:Na__AppData, false) ? Na__SketchUpNotepad::Na__AppData : nil
            return app::NA_PATH_USER_DICT_FILE if app && app.const_defined?(:NA_PATH_USER_DICT_FILE, false)
            NA_USER_FILE_DEFAULT
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Shipped Starter List's Full Path
        # ------------------------------------------------------------
        def self.Na__Spell__StarterFile
            app    = Na__SketchUpNotepad.const_defined?(:Na__AppData, false) ? Na__SketchUpNotepad::Na__AppData : nil
            folder = (app && app.const_defined?(:NA_PATH_DICTIONARIES, false)) ? app::NA_PATH_DICTIONARIES : File.join(NA_MODULES_ROOT, '05__Data__Dictionaries')
            File.join(folder, NA_STARTER_FILE_NAME)
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Path Shown to Adam: From the Modules Folder Down
        # ------------------------------------------------------------
        def self.na_short_path(path)
            root = NA_MODULES_ROOT.tr('\\', '/')
            full = path.to_s.tr('\\', '/')
            full.start_with?("#{root}/") ? full[(root.length + 1)..-1] : File.basename(full)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Reading the Files
# -----------------------------------------------------------------------------

        # FUNCTION | Read One Word-List File
        # ------------------------------------------------------------
        # @param path   [String]
        # @param prefix [String] the file's key prefix (NA_USER_PREFIX or NA_STARTER_PREFIX)
        # @return [Hash] { ok:, missing:, data:, groups:, error: }
        #         groups: [{ key:, title:, note:, words: [String] }]
        # ---------------------------------------------------------------
        def self.Na__Spell__ReadFile(path, prefix)
            return { ok: true, missing: true, data: nil, groups: [], error: '' } unless File.file?(path)
            text = File.read(path, mode: 'r:bom|utf-8')                                 # <-- BOM tolerant, as ValeVision reads (utf-8-sig)
            data = JSON.parse(text)
            raise JSON::ParserError, 'the file is not a JSON object' unless data.is_a?(Hash)
            groups = data["#{prefix}Groups"]
            raise JSON::ParserError, "it has no #{prefix}Groups list" unless groups.is_a?(Array)
            clean = groups.each_with_index.map do |group, index|
                raise JSON::ParserError, "group #{index + 1} is not an object" unless group.is_a?(Hash)
                words = group['Group__Words']
                raise JSON::ParserError, "group #{group['Group__Key'] || index + 1} has no Group__Words list" unless words.is_a?(Array)
                {
                    key:   group['Group__Key'].to_s,
                    title: group['Group__Title'].to_s,
                    note:  group['Group__Note'].to_s,
                    words: words.select { |word| word.is_a?(String) && !word.strip.empty? }.map(&:strip)
                }
            end
            { ok: true, missing: false, data: data, groups: clean, error: '' }
        rescue JSON::ParserError => e
            { ok: false, missing: false, data: nil, groups: [], error: "#{na_short_path(path)} will not read: #{na_parse_message(e)}" }
        rescue SystemCallError, IOError, EncodingError => e
            { ok: false, missing: false, data: nil, groups: [], error: "#{na_short_path(path)} could not be opened: #{e.message}" }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Parse Error Adam Can Act On (Short, Line and Column Kept)
        # ------------------------------------------------------------
        def self.na_parse_message(error)
            message = error.message.to_s.gsub(/\s+/, ' ').strip
            message.length > 160 ? "#{message[0, 157]}..." : message
        end
        # ---------------------------------------------------------------

        # FUNCTION | Both Files as the Page Wants Them
        # ------------------------------------------------------------
        # @return [Hash] the payload for Na__Notepad.Spell.onUserDictionary
        # ---------------------------------------------------------------
        def self.Na__Spell__Payload
            user    = Na__Spell__ReadFile(self.Na__Spell__UserFile, NA_USER_PREFIX)
            starter = Na__Spell__ReadFile(self.Na__Spell__StarterFile, NA_STARTER_PREFIX)
            {
                ok:          user[:ok],
                file:        na_short_path(self.Na__Spell__UserFile),
                error:       user[:error],
                appGroupKey: NA_APP_GROUP_KEY,
                groups:      user[:groups],
                starter:     {
                    ok:     starter[:ok] && !starter[:missing],
                    file:   na_short_path(self.Na__Spell__StarterFile),
                    error:  starter[:missing] ? "#{na_short_path(self.Na__Spell__StarterFile)} is missing" : starter[:error],
                    groups: starter[:groups]
                }
            }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Changing My Dictionary
# -----------------------------------------------------------------------------

        # FUNCTION | Is This One Word a Dictionary Could Hold? (ValeVision's Rule)
        # ------------------------------------------------------------
        # @return [String, nil] the word, tidied, or nil
        # ---------------------------------------------------------------
        def self.Na__Spell__CleanWord(raw)
            word = raw.to_s.dup.force_encoding('UTF-8').scrub('').strip                       # <-- The page sends it NFC already (no unicode_normalize: it needs encodings SketchUp's Ruby may lack)
            return nil if word.empty? || word.length > NA_MAX_WORD_LENGTH
            return nil unless NA_WORD_PATTERN.match?(word)
            return nil unless word.match?(/\p{L}/u)
            word
        rescue ArgumentError, EncodingError
            nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | A New, Empty My Dictionary (First Add When the File Is Gone)
        # ------------------------------------------------------------
        # The same two groups as the shipped file: My Words, then the app's.
        # ---------------------------------------------------------------
        def self.Na__Spell__NewUserData
            {
                "#{NA_USER_PREFIX}Meta" => {
                    'Meta__FileName'    => File.basename(NA_USER_FILE_DEFAULT),
                    'Meta__Description' => "Adam's own words for the SketchUp Notepad's British English spellcheck: the words it accepts that its dictionary does not know.",
                    'Meta__Version'     => '0.0.1',
                    'Meta__Created'     => Time.now.strftime('%d-%b-%Y'),
                    'Meta__Author'      => 'Adam Noble - Noble Architecture'
                },
                "#{NA_USER_PREFIX}UpdatedIso" => na_now_iso,
                "#{NA_USER_PREFIX}Groups"     => [
                    {
                        'Group__Key'   => 'MyWords',
                        'Group__Title' => 'My Words',
                        'Group__Note'  => 'Words added by hand. The notepad reads this group and never writes to it.',
                        'Group__Words' => []
                    },
                    na_app_group([])
                ]
            }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The App's Own Group
        # ------------------------------------------------------------
        def self.na_app_group(words)
            {
                'Group__Key'   => NA_APP_GROUP_KEY,
                'Group__Title' => NA_APP_GROUP_TITLE,
                'Group__Note'  => NA_APP_GROUP_NOTE,
                'Group__Words' => words
            }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Now, the Way ValeVision Writes UpdatedIso
        # ------------------------------------------------------------
        def self.na_now_iso
            Time.now.utc.strftime('%Y-%m-%dT%H:%M:%S.%LZ')
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Alphabetical, Ignoring Case (Then Capitals First)
        # ------------------------------------------------------------
        def self.na_sorted(words)
            words.uniq.sort_by { |word| [word.downcase, word] }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Add a Word to My Dictionary (the AddedInTheApp Group)
        # ------------------------------------------------------------
        # @return [Hash] { ok:, action:, word:, message: }
        # ---------------------------------------------------------------
        def self.Na__Spell__AddWord(raw)
            word = Na__Spell__CleanWord(raw)
            return na_result(false, 'add', raw, "“#{raw}” is not one word: a dictionary word is letters and digits, with an apostrophe inside it if it needs one.") if word.nil?
            na_change_user_file('add', word) do |data, app_words, all_words|
                next "“#{word}” is already in My Dictionary." if all_words.any? { |known| known.casecmp?(word) }
                app_words << word
                nil
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | Take a Word Out of the AddedInTheApp Group
        # ------------------------------------------------------------
        def self.Na__Spell__RemoveWord(raw)
            word = Na__Spell__CleanWord(raw)
            return na_result(false, 'remove', raw, "“#{raw}” is not a word in My Dictionary.") if word.nil?
            na_change_user_file('remove', word) do |_data, app_words, _all_words|
                before = app_words.length
                app_words.reject! { |known| known.casecmp?(word) }
                next "“#{word}” was not added from the notepad, so it stays: take it out of the file by hand." if app_words.length == before
                nil
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Read, Change the App's Group, Write Atomically
        # ------------------------------------------------------------
        # The block gets (data, app_words, all_words) and returns nil to write,
        # or a message to stop without writing.
        # ---------------------------------------------------------------
        def self.na_change_user_file(action, word)
            path = self.Na__Spell__UserFile
            read = Na__Spell__ReadFile(path, NA_USER_PREFIX)
            return na_result(false, action, word, "My Dictionary was not changed: #{read[:error]}. Put the file right first; it has not been touched.") unless read[:ok]

            data   = read[:missing] ? self.Na__Spell__NewUserData : read[:data]
            groups = data["#{NA_USER_PREFIX}Groups"]
            group  = groups.find { |item| item.is_a?(Hash) && item['Group__Key'] == NA_APP_GROUP_KEY }
            if group.nil?
                group = na_app_group([])
                groups << group
            end
            app_words = Array(group['Group__Words']).select { |item| item.is_a?(String) }
            all_words = groups.flat_map { |item| item.is_a?(Hash) ? Array(item['Group__Words']) : [] }.select { |item| item.is_a?(String) }

            stop = yield(data, app_words, all_words)
            return na_result(action == 'add', action, word, stop) if stop                 # <-- Already there counts as added

            group['Group__Words'] = na_sorted(app_words)
            data["#{NA_USER_PREFIX}UpdatedIso"] = na_now_iso
            Na__Spell__WriteAtomic(path, Na__Spell__Dump(data))
            done = action == 'add' ? "Added “#{word}” to My Dictionary." : "Took “#{word}” out of My Dictionary."
            na_result(true, action, word, done)
        rescue SystemCallError, IOError => e
            na_result(false, action, word, "My Dictionary was not changed: #{e.message}")
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Answer for the Page
        # ------------------------------------------------------------
        def self.na_result(ok, action, word, message)
            { ok: ok, action: action, word: word.to_s, message: message.to_s }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Writing: House JSON, Atomically
# -----------------------------------------------------------------------------

        # FUNCTION | My Dictionary as House JSON (ValeVision's dump_house_style Form)
        # ------------------------------------------------------------
        def self.Na__Spell__Dump(data)
            writer = Na__SketchUpNotepad.const_defined?(:Na__JsonHouseStyle, false) ? Na__SketchUpNotepad::Na__JsonHouseStyle : nil
            raise IOError, 'the house JSON writer (Na__JsonHouseStyle) is not loaded' unless writer && writer.respond_to?(:Na__Json__Dump)
            "#{writer.Na__Json__Dump(data, scalar_lists: :one_per_line, pad_root_keys: false, root_blank_lines: true)}\n"
        end
        # ---------------------------------------------------------------

        # FUNCTION | Write a File So It Is Never Half Written
        # ------------------------------------------------------------
        # A temporary file beside the target, read back and parsed, then renamed
        # over it. If the rename is refused (the file open in another program),
        # the checked text is written in place instead.
        # ---------------------------------------------------------------
        def self.Na__Spell__WriteAtomic(path, text)
            JSON.parse(text)                                                              # <-- Never write what will not read back
            folder = File.dirname(path)
            FileUtils.mkdir_p(folder)
            temp = File.join(folder, ".#{File.basename(path)}.#{SecureRandom.hex(4)}.tmp")
            begin
                File.open(temp, 'wb') { |file| file.write(text.encode('UTF-8')) }
                raise IOError, 'the temporary copy did not read back' unless File.binread(temp).force_encoding('UTF-8') == text
                begin
                    File.rename(temp, path)
                rescue SystemCallError
                    File.open(path, 'wb') { |file| file.write(text.encode('UTF-8')) }
                end
            ensure
                File.delete(temp) if File.exist?(temp)
            end
            true
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | The Page (Callbacks and Ready)
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | Call the Page Through CORE's One Funnel
        # ------------------------------------------------------------
        def self.na_call_js(target, payload)
            manager = Na__SketchUpNotepad.const_defined?(:Na__DialogManager, false) ? Na__SketchUpNotepad::Na__DialogManager : nil
            return false unless manager && manager.respond_to?(:Na__Dialog__CallJs)
            manager.Na__Dialog__CallJs(target, payload)
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Register One Callback (CORE's Helper When There)
        # ------------------------------------------------------------
        def self.na_add_callback(dialog, name, &block)
            manager = Na__SketchUpNotepad.const_defined?(:Na__DialogManager, false) ? Na__SketchUpNotepad::Na__DialogManager : nil
            if manager && manager.respond_to?(:Na__Dialog__AddCallback)
                manager.Na__Dialog__AddCallback(dialog, name, &block)
            else
                dialog.add_action_callback(name) do |_context, raw = nil|
                    begin
                        payload = raw.is_a?(String) && !raw.strip.empty? ? JSON.parse(raw) : {}
                        block.call(payload.is_a?(Hash) ? payload : {})
                    rescue StandardError => e
                        puts "[!] Na Notepad: #{name} failed: #{e.class}: #{e.message}"
                    end
                    nil
                end
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | Register Every Spellcheck and Menu Callback (Contract 4.2)
        # ------------------------------------------------------------
        def self.register_callbacks(dialog)
            na_add_callback(dialog, 'Na__Notepad__Spell__GetDictionaries') do |_payload|
                na_call_js(NA_JS_DICTIONARY, self.Na__Spell__Payload)
            end
            na_add_callback(dialog, 'Na__Notepad__Spell__AddWord') do |payload|
                result = Na__Spell__AddWord(payload['word'])
                na_call_js(NA_JS_SAVED, result.merge(dictionary: self.Na__Spell__Payload))
            end
            na_add_callback(dialog, 'Na__Notepad__Spell__RemoveWord') do |payload|
                result = Na__Spell__RemoveWord(payload['word'])
                na_call_js(NA_JS_SAVED, result.merge(dictionary: self.Na__Spell__Payload))
            end
            na_add_callback(dialog, 'Na__Notepad__Spell__ClipboardSetText') do |payload|
                Na__Spell__ClipboardSetText(payload['text'])
            end
            na_add_callback(dialog, 'Na__Notepad__Spell__ClipboardGetText') do |_payload|
                self.Na__Spell__ClipboardGetText
            end
            true
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Page Is Ready: Send Both Word Lists
        # ------------------------------------------------------------
        def self.on_dialog_ready(_dialog)
            na_call_js(NA_JS_DICTIONARY, self.Na__Spell__Payload)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | The Clipboard (Through IMAGES' Na__Clipboard)
# -----------------------------------------------------------------------------

        # HELPER FUNCTION | IMAGES' Clipboard Module, When Loaded
        # ------------------------------------------------------------
        def self.na_clipboard
            Na__SketchUpNotepad.const_defined?(:Na__Clipboard, false) ? Na__SketchUpNotepad::Na__Clipboard : nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | Copy Text When the Browser Refused
        # ------------------------------------------------------------
        def self.Na__Spell__ClipboardSetText(text)
            clipboard = na_clipboard
            unless clipboard && clipboard.respond_to?(:set_text)
                na_status('Could not copy: the clipboard helper is not loaded.', 'error')
                return false
            end
            clipboard.set_text(text.to_s) do |result|
                ok = result.is_a?(Hash) && result[:ok]
                na_status("Could not copy: #{result.is_a?(Hash) ? result[:message] : 'no answer'}", 'error') unless ok
            end
            true
        end
        # ---------------------------------------------------------------

        # FUNCTION | Read the Clipboard's Text for the Menu's Paste
        # ------------------------------------------------------------
        # Needs Na__Clipboard.get_text { |result| } with result { ok:, text:, message: }
        # (requested from IMAGES, 10-Dec-2026). Until it exists the page is told
        # to use Ctrl+V.
        # ---------------------------------------------------------------
        def self.Na__Spell__ClipboardGetText
            clipboard = na_clipboard
            unless clipboard && clipboard.respond_to?(:get_text)
                na_call_js(NA_JS_CLIPBOARD, { ok: false, text: '', message: 'This window cannot read the clipboard from a menu yet: paste with Ctrl+V.' })
                return false
            end
            clipboard.get_text do |result|
                result = { ok: true, text: result } if result.is_a?(String)
                result = {} unless result.is_a?(Hash)
                na_call_js(NA_JS_CLIPBOARD, { ok: result[:ok] == true, text: result[:text].to_s, message: result[:message].to_s })
            end
            true
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Line on the Page's Status Bar
        # ------------------------------------------------------------
        def self.na_status(message, kind = 'info')
            manager = Na__SketchUpNotepad.const_defined?(:Na__DialogManager, false) ? Na__SketchUpNotepad::Na__DialogManager : nil
            return puts("[Na Notepad] #{message}") unless manager && manager.respond_to?(:Na__Dialog__Status)
            manager.Na__Dialog__Status(message, kind)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
