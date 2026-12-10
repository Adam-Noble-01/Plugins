# =============================================================================
# NA SKETCHUP NOTEPAD - LIBRARY ASSET - MAIN
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__LibraryAsset__Main__.rb
# NAMESPACE  : Na__SketchUpNotepad::Na__LibraryAsset
# MODULE     : Na__LibraryAsset (module functions)
# AUTHOR     : Adam Noble - Noble Architecture
# PURPOSE    : Component library assets in the note: the Component Editor
#              sends one in as a "Library Asset" block (one card in the
#              editor), and a click on the card opens the Component Editor's
#              Gallery on that asset
# CREATED    : 10-Dec-2026 (Notepad 1.0.3)
#
# DESCRIPTION:
# - Adam, 10-Dec-2026: "create an api and right click handling to pass a
#   component from my component library to the notebook ... style the chip in
#   the same way as the other and if its clicked it opens the asset browser to
#   that item so there is two way interactivability, on the agent side make it
#   easy for agents to locate the asset being referenced".
# - THE API, for the Component Editor (its Send to Notepad menu item) and for
#   anything else that holds a record:
#     Na__LibraryAsset__Insert(record) -> { ok:, message: }
#   The record says WHAT the asset is and is built by the plugin that owns the
#   library (Na__ComponentEditorTools::Na__AssetLink__Record); this file owns
#   HOW it looks in the note.
# - WHERE IT GOES: the note of the model the Notepad shows. Open and ready:
#   at the last caret, as Capture does. Not open (or still loading): the window
#   opens and the block goes at the END of the note once the page has the
#   model's notes, because a caret the page has not had yet means nothing.
# - THE BLOCK: "#### Library Asset: <code> · <name>", a blank line, then the
#   record in a json fence written by Na__JsonHouseStyle. That heading is what
#   the editor folds into one card (Cards.js, kind asset).
# - REVEAL: the page calls Na__Notepad__Asset__Reveal with what the card's JSON
#   names; this asks the Component Editor (Na__AssetLink__Reveal) behind
#   defined? and respond_to?. Not loaded: a clear message instead.
# - This module never edits the model itself: the page saves the note as it
#   saves any typing.
#
# =============================================================================

require 'json'
require File.expand_path(File.join(File.dirname(__FILE__), '..', '03__AppUtils', 'Na__SketchUpNotepad__AppUtils__JsonHouseStyle__.rb'))   # <-- The one house JSON writer

module Na__SketchUpNotepad
    module Na__LibraryAsset

# -----------------------------------------------------------------------------
# REGION | Constants
# -----------------------------------------------------------------------------

        NA_HEADING_WORDS  = 'Library Asset'                            unless defined?(NA_HEADING_WORDS)      # <-- Cards.js folds "#### Library Asset:" (keep the two in step)
        NA_RECORD_KEY     = 'SketchUp__LibraryAsset__Record'           unless defined?(NA_RECORD_KEY)
        NA_JS_RECEIVE     = 'Na__Notepad.LibraryAsset.receive'         unless defined?(NA_JS_RECEIVE)
        NA_CALLBACK       = 'Na__Notepad__Asset__Reveal'               unless defined?(NA_CALLBACK)
        NA_SEPARATOR      = " #{[0x00B7].pack('U')} "                  unless defined?(NA_SEPARATOR)          # <-- " · ", as the cards write it
        NA_PRIVATE_USE    = Regexp.new("[#{[0xE000].pack('U')}-#{[0xF8FF].pack('U')}]") unless defined?(NA_PRIVATE_USE)   # <-- The editor's card characters: never in a heading
        NA_TITLE_MAX      = 140                                        unless defined?(NA_TITLE_MAX)
        NA_WAIT_S         = 60                                         unless defined?(NA_WAIT_S)             # <-- A window that never became ready drops its blocks
        NA_REF_KEYS       = { 'path'          => 'File__Path',
                              'relative_path' => 'File__RelativePath',
                              'code'          => 'Asset__Code',
                              'file_name'     => 'File__Name',
                              'definition'    => 'Asset__Definition' }.freeze unless defined?(NA_REF_KEYS)

        @na_waiting = [] unless defined?(@na_waiting)

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Dialog Wiring (called by the Dialog Manager)
# -----------------------------------------------------------------------------

        # FUNCTION | Register the Card Click's Bridge Callback
        # ------------------------------------------------------------
        def self.register_callbacks(dialog)
            manager = Na__SketchUpNotepad::Na__DialogManager
            manager.Na__Dialog__AddCallback(dialog, NA_CALLBACK) do |payload|
                result = self.Na__LibraryAsset__Reveal(payload)
                manager.Na__Dialog__Status(result[:message], result[:ok] ? 'info' : 'error')
            end
            true
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Page Has the Model's Notes: Put In the Blocks That Waited
        # ------------------------------------------------------------
        def self.on_dialog_ready(_dialog)
            waiting     = @na_waiting
            @na_waiting = []
            now         = Time.now.to_f
            manager     = Na__SketchUpNotepad::Na__DialogManager
            waiting.each do |item|
                next if now - item[:at] > NA_WAIT_S

                manager.Na__Dialog__CallJs(NA_JS_RECEIVE, item[:payload].merge(place: 'end'))
            end
            true
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Public API
# -----------------------------------------------------------------------------

        # FUNCTION | Put a Library Asset Block in the Note
        # ------------------------------------------------------------
        # @param record [Hash] { 'SketchUp__LibraryAsset__Record' => {...}, ...}
        #   string or symbol keys; built by the library's owner
        # @return [Hash] { ok:, message: } for the sender's status line
        # ------------------------------------------------------------
        def self.Na__LibraryAsset__Insert(record)
            record = self.na_string_keys(record)
            asset  = record.is_a?(Hash) ? record[NA_RECORD_KEY] : nil
            return { ok: false, message: 'That is not a library asset record, so nothing was added to the note.' } unless asset.is_a?(Hash)
            return { ok: false, message: 'No model is open, so the asset has no note to go in.' } unless Sketchup.active_model

            title   = self.Na__LibraryAsset__Title(asset)
            payload = { ok: true, kind: 'asset', text: self.Na__LibraryAsset__BlockText(record), place: 'caret',
                        message: "#{title}: added to the note." }
            manager = Na__SketchUpNotepad::Na__DialogManager
            return { ok: false, message: 'The Notepad could not open.' } unless manager.Na__Dialog__Show

            unless manager.Na__Dialog__CallJs(NA_JS_RECEIVE, payload)                 # <-- false while the page loads: it goes in once the notes are there
                @na_waiting << { payload: payload, at: Time.now.to_f }
            end
            { ok: true, message: "#{title}: sent to the Notepad." }
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Block's Text: Heading, Blank Line, json Fence (Pure)
        # ------------------------------------------------------------
        def self.Na__LibraryAsset__BlockText(record)
            record = self.na_string_keys(record)
            asset  = record[NA_RECORD_KEY].is_a?(Hash) ? record[NA_RECORD_KEY] : {}
            json   = Na__SketchUpNotepad::Na__JsonHouseStyle.Na__Json__Dump(record)
            fence  = self.na_fence_for(json)
            "#### #{NA_HEADING_WORDS}: #{self.Na__LibraryAsset__Title(asset)}\n\n#{fence}json\n#{json}\n#{fence}"
        end
        # ---------------------------------------------------------------

        # FUNCTION | "11_2401 · CutStone Column TuscanOrder Rounded Type-01" (Pure)
        # ------------------------------------------------------------
        # The card shows the code as its reference and the name as its detail.
        def self.Na__LibraryAsset__Title(asset)
            asset = {} unless asset.is_a?(Hash)
            code  = self.na_one_line(asset['Asset__Code'])
            name  = self.na_one_line(asset['Asset__Name'])
            title = [code, name].reject(&:empty?).join(NA_SEPARATOR)
            title = self.na_one_line(asset['File__Name']) if title.empty?
            title = 'unnamed asset' if title.empty?
            title.length > NA_TITLE_MAX ? title[0, NA_TITLE_MAX].rstrip : title
        end
        # ---------------------------------------------------------------

        # FUNCTION | Ask the Component Editor to Show the Asset a Card Names
        # ------------------------------------------------------------
        # @param ref [Hash] { path, relative_path, code, file_name, definition }
        #   (or a whole record: its SketchUp__LibraryAsset__Record is read)
        # @return [Hash] { ok:, message: }
        def self.Na__LibraryAsset__Reveal(ref)
            want = self.na_ref_from(ref)
            return { ok: false, message: 'This card names no asset, so there is nothing to show.' } if want.empty?

            link = self.na_asset_link
            unless link
                return { ok: false, message: 'The Component Editor is not loaded, so the asset cannot be shown. It comes with Na Noble3d Modelling Tools.' }
            end

            result = link.Na__AssetLink__Reveal(want)
            return { ok: false, message: 'The Component Editor gave no answer.' } unless result.is_a?(Hash)

            ok = result.key?(:ok) ? result[:ok] : result['ok']
            { ok: !!ok, message: (result[:message] || result['message']).to_s }
        rescue StandardError => error
            puts "[!] Na Notepad: showing the asset failed: #{error.class}: #{error.message}"
            { ok: false, message: "Showing the asset failed: #{error.message}" }
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Small Helpers
# -----------------------------------------------------------------------------

        def self.na_asset_link
            return nil unless defined?(::Na__ComponentEditorTools::Na__AssetLink)

            link = ::Na__ComponentEditorTools::Na__AssetLink
            link.respond_to?(:Na__AssetLink__Reveal) ? link : nil
        end

        # The reference keys, from a plain reference or from a whole record.
        def self.na_ref_from(ref)
            ref = self.na_string_keys(ref)
            return {} unless ref.is_a?(Hash)

            asset = ref[NA_RECORD_KEY].is_a?(Hash) ? ref[NA_RECORD_KEY] : nil
            want  = {}
            NA_REF_KEYS.each do |key, record_key|
                value = asset ? asset[record_key] : ref[key]
                text  = self.na_one_line(value)
                want[key] = text unless text.empty?
            end
            want
        end

        def self.na_one_line(value)
            value.to_s.gsub(NA_PRIVATE_USE, '').gsub(/\s+/, ' ').strip
        end

        def self.na_fence_for(text)
            longest = text.scan(/`+/).map(&:length).max.to_i
            '`' * [3, longest + 1].max
        end

        # Symbol keys (from Ruby callers) become strings, all the way down.
        def self.na_string_keys(value)
            case value
            when Hash  then value.each_with_object({}) { |(key, item), out| out[key.to_s] = self.na_string_keys(item) }
            when Array then value.map { |item| self.na_string_keys(item) }
            else value
            end
        end

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
