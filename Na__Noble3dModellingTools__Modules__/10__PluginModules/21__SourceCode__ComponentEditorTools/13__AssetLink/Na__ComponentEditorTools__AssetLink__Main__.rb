# =============================================================================
# NA COMPONENT EDITOR TOOLS - ASSET LINK - MAIN
# =============================================================================
#
# FILE       : Na__ComponentEditorTools__AssetLink__Main__.rb
# NAMESPACE  : Na__ComponentEditorTools::Na__AssetLink
# MODULE     : Na__AssetLink (module functions)
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : The two-way link between the component library and the SketchUp
#              Notepad: send a library asset into the note as an agent-ready
#              card, and open the Gallery on the asset a card names
# CREATED    : 10-Dec-2026 (Component Editor Tools 0.6.13)
#
# DESCRIPTION:
# - Adam, 10-Dec-2026: "create an api and right click handling to pass a
#   component from my component library to the notebook ... if its clicked it
#   opens the asset browser to that item so there is two way interactivability
#   ... make it easy for agents to locate the asset being referenced so create
#   a helpful json block etc like the camera tool but to optimise for rapid
#   asset id and retrieval".
# - SEND: "Send to Notepad" on the Gallery's and the Index's right-click menus
#   calls na_componenteditortools_send_to_notepad with the entry's path. The
#   entry is looked up in the library the dialog read last, and its record goes
#   to the Notepad's public API (Na__SketchUpNotepad::Na__LibraryAsset). This
#   file owns WHAT the record says, because it owns the library; the Notepad
#   owns HOW the block looks in the note (heading, fence, house JSON).
# - THE RECORD puts the code first (the library's id for an asset), then three
#   ready-made SketchUp MCP arguments: asset_library get (by the path inside
#   the library, so it works on any PC with the same library), asset_library
#   browse (by the code, for a file that has moved) and component_place (the
#   absolute path on this PC). Keys never change shape: an empty value stays
#   an empty string, so an agent can rely on every key being there.
# - REVEAL: the Notepad calls Na__AssetLink__Reveal(ref) when Adam clicks an
#   asset card. The dialog opens on the Gallery, or comes to the front and
#   switches to it, and the page finds the asset by path, then by the path
#   inside the library, the code, the file name and the definition name, so
#   another PC's drive letter never breaks the link.
# - A script pushed into a page that is still loading is lost (note 15), so a
#   reveal for a NEW window waits here until the page asks for it, as the page
#   asks for its icons once it has loaded.
# - Each plugin reaches the other only behind defined? and respond_to?: either
#   may be missing or still loading, and nothing here raises into a callback.
#
# PUBLIC API:
#   Na__AssetLink__Find(ref)                  -> the library entry Hash, or nil
#   Na__AssetLink__Record(entry, hints)       -> the agent record (a Hash)
#   Na__AssetLink__SendToNotepad(ref, hints)  -> { ok:, message: }
#   Na__AssetLink__Reveal(ref)                -> { ok:, message: }
#   Na__AssetLink__DeliverPendingReveal       -> true when a waiting reveal went to the page
#
# =============================================================================

require 'json'

module Na__ComponentEditorTools
    module Na__AssetLink

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_RECORD_KEY    = 'SketchUp__LibraryAsset__Record'             unless defined?(NA_RECORD_KEY)
        NA_GET_KEY       = 'SketchUp__LibraryAsset__AssetLibraryGet'    unless defined?(NA_GET_KEY)
        NA_BROWSE_KEY    = 'SketchUp__LibraryAsset__AssetLibraryBrowse' unless defined?(NA_BROWSE_KEY)
        NA_PLACE_KEY     = 'SketchUp__LibraryAsset__ComponentPlace'     unless defined?(NA_PLACE_KEY)
        NA_NOTE_KEY      = 'SketchUp__LibraryAsset__AgentNote'          unless defined?(NA_NOTE_KEY)

        NA_DATE_FORMAT   = '%d-%b-%Y %H:%M'                             unless defined?(NA_DATE_FORMAT)
        NA_GALLERY_TAB   = 'gallery'                                    unless defined?(NA_GALLERY_TAB)
        NA_JS_REVEAL     = 'Na__ComponentEditorTools__RevealAsset'      unless defined?(NA_JS_REVEAL)
        NA_REVEAL_WAIT_S = 60                                           unless defined?(NA_REVEAL_WAIT_S)   # <-- A new window that has not asked within a minute never will
        NA_REF_KEYS      = %w[path relative_path code file_name definition].freeze unless defined?(NA_REF_KEYS)
        NA_PATH_KEYS     = %w[path relative_path].freeze                unless defined?(NA_PATH_KEYS)

        NA_AGENT_NOTE = 'Asset__Code is the library\'s id for this asset. To read it, call the SketchUp MCP tool ' \
                        'asset_library with SketchUp__LibraryAsset__AssetLibraryGet (the path is inside the library, so ' \
                        'it works on any PC with this library; add include_thumbnail: true to see it). If the file has ' \
                        'moved or been renamed, call asset_library with SketchUp__LibraryAsset__AssetLibraryBrowse, ' \
                        'which searches by the code. To place it, call component_place with ' \
                        'SketchUp__LibraryAsset__ComponentPlace (millimetres, world coordinates: set position, and add ' \
                        'rotation_z or tag as needed). File__Path and Thumbnail__Path are this PC\'s own paths; ' \
                        'Asset__Is2d null means the sender did not say.'.freeze unless defined?(NA_AGENT_NOTE)

        @na_pending_reveal = nil unless defined?(@na_pending_reveal)

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Finding an Asset
# -----------------------------------------------------------------------------

        # FUNCTION | Find a Library Entry From Whatever the Caller Knows
        # ------------------------------------------------------------
        # @param ref [String, Hash] a path, or { path, relative_path, code,
        #   file_name, definition } with string or symbol keys. The first that
        #   matches wins, in that order (a path is exact; a code may be shared
        #   by an old duplicate, so it comes after both paths).
        # @return [Hash, nil] the entry exactly as the Gallery has it
        # ------------------------------------------------------------
        def self.Na__AssetLink__Find(ref)
            want    = self.na_clean_ref(ref)
            entries = self.na_entries
            return nil if entries.empty?

            NA_REF_KEYS.each do |key|
                target = self.na_match_value(key, want[key])
                next if target.empty?

                found = entries.find { |entry| self.na_match_value(key, self.na_entry_ref(entry, key)) == target }
                return found if found
            end
            nil
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Caller's Reference as { key => text }
        # ------------------------------------------------------------
        def self.na_clean_ref(ref)
            clean = {}
            if ref.is_a?(Hash)
                NA_REF_KEYS.each { |key| clean[key] = self.na_text(ref[key] || ref[key.to_sym]) }
            else
                NA_REF_KEYS.each { |key| clean[key] = '' }
                clean['path'] = self.na_text(ref)
            end
            clean
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | What an Entry Says for One Reference Key
        # ------------------------------------------------------------
        def self.na_entry_ref(entry, key)
            case key
            when 'code'       then self.na_entry_code(entry)
            when 'definition' then self.na_value(entry, 'def_name')
            else                   self.na_value(entry, key)
            end
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Value Made Comparable: Slashes and Case for Paths, Trailing Underscores for Codes
        # ------------------------------------------------------------
        def self.na_match_value(key, value)
            text = self.na_text(value)
            text = text.tr('\\', '/') if NA_PATH_KEYS.include?(key)
            text = text.sub(/_+\z/, '') if key == 'code'
            text.downcase
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Entries the Dialog Read Last (Memory, Else Its Disk Copy)
        # ------------------------------------------------------------
        def self.na_entries
            data    = self.na_library_data
            entries = data['entries'] || data[:entries]
            entries.is_a?(Array) ? entries.select { |entry| entry.is_a?(Hash) } : []
        end
        # ---------------------------------------------------------------

        def self.na_library_data
            manager = Na__ComponentEditorTools::Na__DialogManager
            data    = manager.respond_to?(:Na__ComponentEditorTools__LibraryData) ? manager.Na__ComponentEditorTools__LibraryData : nil
            data.is_a?(Hash) ? data : {}
        rescue StandardError => error
            puts "[Na__ComponentEditorTools] AssetLink could not read the library: #{error.class}: #{error.message}"
            {}
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | The Agent Record
# -----------------------------------------------------------------------------

        # FUNCTION | The Record an Agent Reads: Who the Asset Is, Then How to Get It
        # ------------------------------------------------------------
        # @param entry [Hash]  a library entry (Na__AssetLink__Find)
        # @param hints [Hash]  what only the page knows: { 'is_2d' => true/false }
        #   (the 2D rule lives in the Gallery's JS, its one home)
        # @return [Hash] { Record, AssetLibraryGet, AssetLibraryBrowse,
        #   ComponentPlace, AgentNote }, in that order
        # ------------------------------------------------------------
        def self.Na__AssetLink__Record(entry, hints = {})
            entry    = {} unless entry.is_a?(Hash)
            hints    = {} unless hints.is_a?(Hash)
            root     = self.na_slashes(self.na_value(self.na_library_data, 'library_path'))
            root     = self.na_slashes(self.na_configured_root) if root.empty?
            path     = self.na_slashes(self.na_value(entry, 'path'))
            relative = self.na_slashes(self.na_value(entry, 'relative_path'))
            relative = self.na_inside(root, path) if relative.empty?
            folder   = self.na_slashes(self.na_value(entry, 'relative_dir'))
            set      = folder.split('/').first.to_s
            code     = self.na_entry_code(entry)
            name     = self.na_friendly_name(entry, code)
            saved_by = self.na_value(entry, 'file_version')
            is_2d    = hints.key?('is_2d') ? hints['is_2d'] : hints[:is_2d]

            browse          = { 'action' => 'browse', 'query' => code.empty? ? name : code }
            browse['set']   = set unless set.empty?

            {
                NA_RECORD_KEY => {
                    'Asset__Code'        => code,
                    'Asset__Name'        => name,
                    'Asset__Definition'  => self.na_value(entry, 'def_name'),
                    'Asset__Category'    => self.na_value(entry, 'category'),
                    'Asset__Type'        => self.na_value(entry, 'type'),
                    'Asset__Is2d'        => is_2d.nil? ? nil : (is_2d == true || is_2d.to_s == 'true'),
                    'Asset__Description' => self.na_value(entry, 'description'),
                    'File__Name'         => self.na_value(entry, 'file_name'),
                    'File__RelativePath' => relative,
                    'File__Path'         => path,
                    'File__SavedBy'      => saved_by.empty? ? '' : "SketchUp #{saved_by}",
                    'Library__Root'      => root,
                    'Library__Set'       => set,
                    'Library__Folder'    => folder,
                    'Thumbnail__Path'    => self.na_thumbnail_path(self.na_value(entry, 'thumbnail_uri')),
                    'Sent__At'           => Time.now.strftime(NA_DATE_FORMAT)
                },
                NA_GET_KEY    => { 'action' => 'get', 'path' => relative.empty? ? path : relative },
                NA_BROWSE_KEY => browse,
                NA_PLACE_KEY  => { 'skp_path' => path, 'name' => name, 'position' => [0, 0, 0] },
                NA_NOTE_KEY   => NA_AGENT_NOTE
            }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Code Without Its Trailing Underscores (Stored, Else Derived)
        # ------------------------------------------------------------
        def self.na_entry_code(entry)
            %w[code code_stored code_derived].each do |key|
                code = self.na_value(entry, key).sub(/_+\z/, '')
                return code unless code.empty?
            end
            ''
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Name Adam Reads: the Gallery Name, Else the Definition Without Its Code
        # ------------------------------------------------------------
        # "11_2401__CutStone__Column__TuscanOrder__Rounded__Type-01__" reads
        # "CutStone Column TuscanOrder Rounded Type-01".
        # ------------------------------------------------------------
        def self.na_friendly_name(entry, code)
            gallery = self.na_value(entry, 'gallery_name')
            return gallery unless gallery.empty?

            base = self.na_value(entry, 'def_name')
            base = self.na_value(entry, 'file_name').sub(/\.skp\z/i, '') if base.empty?
            stem = code.empty? ? base : base.sub(/\A#{Regexp.escape(code)}_*/i, '')
            words = stem.split('__').map(&:strip).reject(&:empty?)
            words.empty? ? base.sub(/_+\z/, '') : words.join(' ')
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Gallery Picture's Plain Path ('file:///C:/a%20b.png' Reads 'C:/a b.png')
        # ------------------------------------------------------------
        def self.na_thumbnail_path(uri)
            path = uri.to_s.sub(%r{\Afile:///}i, '').gsub('%20', ' ')
            return '' if path.empty?

            File.exist?(path) ? path : ''
        rescue StandardError
            ''
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | A Path Inside the Library Root, or ''
        # ------------------------------------------------------------
        def self.na_inside(root, path)
            return '' if root.empty? || path.empty?

            prefix = root.sub(%r{/+\z}, '') + '/'
            path.downcase.start_with?(prefix.downcase) ? path[prefix.length..-1].to_s : ''
        end
        # ---------------------------------------------------------------

        def self.na_configured_root
            config = Na__ComponentEditorTools::Na__UserConfig
            config.respond_to?(:Na__ComponentEditorTools__LibraryPath) ? config.Na__ComponentEditorTools__LibraryPath.to_s : ''
        rescue StandardError
            ''
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Send to the Notepad
# -----------------------------------------------------------------------------

        # FUNCTION | Put a Library Asset in the Notepad (the Right-Click Menus' Action)
        # ------------------------------------------------------------
        # @param ref   [String, Hash] the entry's path, or any reference Find takes
        # @param hints [Hash]         { 'is_2d' => true/false } from the page
        # @return [Hash] { ok:, message: } for the dialog's status line
        # ------------------------------------------------------------
        def self.Na__AssetLink__SendToNotepad(ref, hints = {})
            entry = self.Na__AssetLink__Find(ref)
            unless entry
                return { ok: false, message: "#{self.na_ref_label(ref)} is not in the library the Gallery read last. Reload the library, then send it again." }
            end

            notepad = self.na_notepad_api
            unless notepad
                return { ok: false, message: 'The SketchUp Notepad is not loaded, so nothing was sent. Open it once from its menu, then try again.' }
            end

            self.na_result(notepad.Na__LibraryAsset__Insert(self.Na__AssetLink__Record(entry, hints)))
        rescue StandardError => error
            puts "[Na__ComponentEditorTools] Send to Notepad failed: #{error.class}: #{error.message}"
            { ok: false, message: "Send to Notepad failed: #{error.message}" }
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | The Notepad's Public API, or nil
        # ------------------------------------------------------------
        def self.na_notepad_api
            return nil unless defined?(::Na__SketchUpNotepad::Na__LibraryAsset)

            api = ::Na__SketchUpNotepad::Na__LibraryAsset
            api.respond_to?(:Na__LibraryAsset__Insert) ? api : nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Show an Asset in the Gallery (the Notepad's Card Click)
# -----------------------------------------------------------------------------

        # FUNCTION | Open the Gallery on an Asset
        # ------------------------------------------------------------
        # @param ref [String, Hash] as Find takes; what the card's JSON names
        # @return [Hash] { ok:, message: } for the Notepad's status line
        # ------------------------------------------------------------
        def self.Na__AssetLink__Reveal(ref)
            want = self.na_clean_ref(ref)
            return { ok: false, message: 'This card names no asset, so there is nothing to show.' } if want.values.all?(&:empty?)

            entry    = self.Na__AssetLink__Find(want)
            payload  = self.na_reveal_payload(want, entry)
            manager  = Na__ComponentEditorTools::Na__DialogManager
            dialog   = manager.Na__ComponentEditorTools__DialogHandle
            was_open = !!(dialog && dialog.visible?)

            manager.Na__ComponentEditorTools__SetActiveTab(NA_GALLERY_TAB)              # <-- Before Show: a new window then opens on the Gallery
            dialog = manager.Na__ComponentEditorTools__ShowDialog
            return { ok: false, message: 'The Component Editor could not open.' } unless dialog

            if was_open
                @na_pending_reveal = nil
                Na__UiBridge.Na__ComponentEditorTools__ExecuteJsonFunction(dialog, NA_JS_REVEAL, payload)
            else
                @na_pending_reveal = { 'payload' => payload, 'at' => Time.now.to_f }   # <-- The page asks once it has loaded
            end

            label = self.na_payload_label(payload)
            if entry
                { ok: true, message: "#{label}: shown in the Component Editor Gallery." }
            else
                { ok: true, message: "#{label} is not in the library the Gallery read last, so the Gallery searches for it instead." }
            end
        rescue StandardError => error
            puts "[Na__ComponentEditorTools] Show asset failed: #{error.class}: #{error.message}"
            { ok: false, message: "Showing the asset failed: #{error.message}" }
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Page Has Loaded: Give It the Reveal That Waited (Its Ask)
        # ------------------------------------------------------------
        def self.Na__AssetLink__DeliverPendingReveal
            waiting = @na_pending_reveal
            @na_pending_reveal = nil
            return false unless waiting.is_a?(Hash)
            return false if Time.now.to_f - waiting['at'].to_f > NA_REVEAL_WAIT_S

            dialog = Na__ComponentEditorTools::Na__DialogManager.Na__ComponentEditorTools__DialogHandle
            Na__UiBridge.Na__ComponentEditorTools__ExecuteJsonFunction(dialog, NA_JS_REVEAL, waiting['payload'])
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | What the Page Needs to Find the Card (the Entry's Own Values When Found)
        # ------------------------------------------------------------
        def self.na_reveal_payload(want, entry)
            return want.merge('found' => false) unless entry

            {
                'path'          => self.na_slashes(self.na_value(entry, 'path')),
                'relative_path' => self.na_slashes(self.na_value(entry, 'relative_path')),
                'code'          => self.na_entry_code(entry),
                'file_name'     => self.na_value(entry, 'file_name'),
                'definition'    => self.na_value(entry, 'def_name'),
                'found'         => true
            }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Small Helpers
# -----------------------------------------------------------------------------

        def self.na_value(hash, key)
            return '' unless hash.is_a?(Hash)

            self.na_text(hash.key?(key) ? hash[key] : hash[key.to_sym])
        end

        def self.na_text(value)
            value.nil? ? '' : value.to_s.strip
        end

        def self.na_slashes(path)
            path.to_s.strip.tr('\\', '/')
        end

        def self.na_result(result)
            return { ok: false, message: 'The Notepad gave no answer.' } unless result.is_a?(Hash)

            ok = result.key?(:ok) ? result[:ok] : result['ok']
            { ok: !!ok, message: (result[:message] || result['message']).to_s }
        end

        def self.na_ref_label(ref)
            want = self.na_clean_ref(ref)
            label = want['code'].empty? ? File.basename(want['path'].empty? ? want['file_name'] : want['path']) : want['code']
            label.empty? ? 'That component' : label
        end

        def self.na_payload_label(payload)
            code = self.na_text(payload['code']).sub(/_+\z/, '')
            return code unless code.empty?

            name = File.basename(self.na_text(payload['file_name'].to_s.empty? ? payload['path'] : payload['file_name']))
            name.empty? ? 'The asset' : name
        end

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
