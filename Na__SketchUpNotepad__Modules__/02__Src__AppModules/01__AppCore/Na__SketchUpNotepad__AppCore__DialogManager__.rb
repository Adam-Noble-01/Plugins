# =============================================================================
# NA SKETCHUP NOTEPAD - APP CORE - DIALOG MANAGER
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__AppCore__DialogManager__.rb
# NAMESPACE  : Na__SketchUpNotepad
# MODULE     : Na__SketchUpNotepad::Na__DialogManager
# AUTHOR     : Noble Architecture
# PURPOSE    : Owns the notepad window: builds it from the UiLayout HTML,
#              registers CORE's callbacks and every system's, answers the
#              page's ready handshake, and is the ONE road from Ruby to the
#              page (Na__Dialog__CallJs)
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - LOADED WITH set_file, so the page's relative paths resolve and each
#   system's files load from disk (contract section 2).
# - A NEW WINDOW PER OPEN, built only when the old one is already closed (note
#   15: never close one HtmlDialog and build another in the same pass), so
#   every open registers each callback exactly once (L095).
# - THE HANDSHAKE: the page calls Na__Notepad__Core__Ready once every system's
#   files have loaded; Ruby then sends the active model's note and calls
#   on_dialog_ready(dialog) on every system module. A model switch sends the
#   new model's note and calls on_dialog_ready again (contract 4.2).
# - SYSTEMS: any module in NA_SYSTEM_MODULES that is defined and responds to
#   register_callbacks(dialog) / on_dialog_ready(dialog) is called, each in its
#   own rescue, so one broken system never stops the notepad opening.
# - HELPERS FOR SYSTEMS: Na__Dialog__AddCallback (JSON payload parsed, the one
#   broad rescue at the boundary, note 15), Na__Dialog__CallJs, Na__Dialog__Status,
#   Na__Dialog__Model and Na__Dialog__ModelToken.
#
# RUBY CALLBACKS : Na__Notepad__Core__Ready, Na__Notepad__Core__SaveNotes,
#                  Na__Notepad__Core__OpenUrl ({ url }: http, https, mailto only)
#
# =============================================================================

require 'json'

module Na__SketchUpNotepad
    module Na__DialogManager

# -----------------------------------------------------------------------------
# REGION | Module Constants and Variables
# -----------------------------------------------------------------------------

        NA_SYSTEM_MODULES = %i[
            Na__Clipboard
            Na__ImageEncoder
            Na__SpellCheck
            Na__ImageStore
            Na__ViewAndShare
            Na__AgentCapture
            Na__LibraryAsset
            Na__ImageLink
        ].freeze unless defined?(NA_SYSTEM_MODULES)                                  # <-- Order: utilities first, so a system's on_dialog_ready can use them

        NA_URL_ALLOWED = %r{\A(?:https?://|mailto:)}i unless defined?(NA_URL_ALLOWED)

        @na_dialog       = nil   unless defined?(@na_dialog)
        @na_page_ready   = false unless defined?(@na_page_ready)
        @na_dialog_token = ''    unless defined?(@na_dialog_token)                   # <-- The model token the page is showing

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Opening the Window
# -----------------------------------------------------------------------------

        # FUNCTION | Show the Notepad (Front if Open, Built if Closed)
        # ------------------------------------------------------------
        def self.Na__Dialog__Show
            if @na_dialog && @na_dialog.visible?
                @na_dialog.bring_to_front
                return @na_dialog
            end
            @na_page_ready   = false
            @na_dialog_token = ''
            @na_dialog       = self.Na__Dialog__Create
            @na_dialog.show
            @na_dialog
        end
        # ---------------------------------------------------------------

        # FUNCTION | Build the Window and Register Every Callback Once
        # ------------------------------------------------------------
        def self.Na__Dialog__Create
            dialog = UI::HtmlDialog.new(
                dialog_title:    Na__AppData::NA_DIALOG_TITLE,
                preferences_key: Na__AppData::NA_PREFERENCES_KEY,
                scrollable:      false,                                              # <-- The page never scrolls; the editor and panels scroll themselves
                resizable:       true,
                width:           Na__AppData::NA_DIALOG_WIDTH,
                height:          Na__AppData::NA_DIALOG_HEIGHT,
                min_width:       380,
                min_height:      420,
                style:           UI::HtmlDialog::STYLE_DIALOG
            )
            dialog.set_file(Na__AppData::NA_PATH_UI_LAYOUT)
            Na__Dialog__RegisterCoreCallbacks(dialog)
            Na__Dialog__ForEachSystem(:register_callbacks, dialog)
            dialog.set_on_closed { Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__OnClosed }
            dialog
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Window Closed
        # The model gets the text Ruby last received back if a Ctrl+Z rolled a
        # note save back (writes nothing when the model already holds it).
        # ------------------------------------------------------------
        def self.Na__Dialog__OnClosed
            @na_page_ready = false
            model = self.Na__Dialog__Model
            Na__SketchUpNotepad::Na__ModelNotes.Na__Notes__ReassertHeld(model) if model
        rescue StandardError => e
            puts "[!] Na Notepad: re-asserting the note on close failed: #{e.message}"
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | CORE's Callbacks
# -----------------------------------------------------------------------------

        # FUNCTION | Register CORE's Callbacks
        # ------------------------------------------------------------
        def self.Na__Dialog__RegisterCoreCallbacks(dialog)
            Na__Dialog__AddCallback(dialog, 'Na__Notepad__Core__Ready') do |_payload|
                Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__OnPageReady
            end
            Na__Dialog__AddCallback(dialog, 'Na__Notepad__Core__SaveNotes') do |payload|
                result = Na__SketchUpNotepad::Na__ModelNotes.Na__Notes__SaveFromDialog(payload)
                Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__CallJs('Na__Notepad.Editor.markSaved', result)
            end
            Na__Dialog__AddCallback(dialog, 'Na__Notepad__Core__OpenUrl') do |payload|
                Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__OpenUrl(payload['url'])
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Page Is Ready: Send the Note, Start Each System
        # ------------------------------------------------------------
        def self.Na__Dialog__OnPageReady
            @na_page_ready   = true
            @na_dialog_token = ''
            self.Na__Dialog__PushActiveModel
        end
        # ---------------------------------------------------------------

        # FUNCTION | Send the Active Model's Note if the Page Shows Another
        # ------------------------------------------------------------
        def self.Na__Dialog__PushActiveModel
            model = Sketchup.active_model
            return if model.nil?
            token = Na__SketchUpNotepad::Na__ModelNotes.Na__Notes__TokenFor(model)
            return if token == @na_dialog_token                                      # <-- Same model again (activate after new): nothing to resend
            @na_dialog_token = token
            Na__Dialog__CallJs('Na__Notepad.Editor.receiveNotes', {
                text:       Na__SketchUpNotepad::Na__ModelNotes.Na__Notes__Read(model),
                modelToken: token,
                modelTitle: model.title.to_s
            })
            Na__Dialog__ForEachSystem(:on_dialog_ready, @na_dialog)
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Model Opened, Closed or Came to the Front
        # ------------------------------------------------------------
        def self.Na__Dialog__OnModelChanged
            return unless @na_page_ready && Na__Dialog__Visible?
            self.Na__Dialog__PushActiveModel
        end
        # ---------------------------------------------------------------

        # FUNCTION | Open a Link From the Rendered Note in the System Browser
        # ------------------------------------------------------------
        def self.Na__Dialog__OpenUrl(url)
            url = url.to_s.strip
            return Na__Dialog__Status('Only web and mail links open from the notepad.', 'error') unless url.match?(NA_URL_ALLOWED)
            fired = false
            UI.start_timer(0, false) do                                              # <-- Note 15: shell calls leave the callback first
                next if fired
                fired = true
                UI.openURL(url)
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Helpers for Every System
# -----------------------------------------------------------------------------

        # FUNCTION | Register a Callback With a Parsed Payload and a Safe Boundary
        # ------------------------------------------------------------
        # The block receives a Hash (the page's JSON payload; {} when blank or
        # broken). An error is logged and shown in the footer, never left to
        # lock the page (note 15: one broad rescue at the callback boundary).
        # ------------------------------------------------------------
        def self.Na__Dialog__AddCallback(dialog, name, &block)
            dialog.add_action_callback(name) do |_action_context, raw = nil|
                begin
                    block.call(Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__ParsePayload(raw))
                rescue StandardError => e
                    puts "[!] Na Notepad: #{name} failed: #{e.class}: #{e.message}"
                    puts e.backtrace.first(8).join("\n") if e.backtrace
                    Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__Status("#{name.split('__').last(2).join(' ')} failed: #{e.message}", 'error')
                end
                nil                                                                  # <-- Small returns only (note 15, #754)
            end
        end
        # ---------------------------------------------------------------

        # FUNCTION | Parse a Page Payload Into a Hash
        # ------------------------------------------------------------
        def self.Na__Dialog__ParsePayload(raw)
            return raw if raw.is_a?(Hash)
            return {} if raw.nil? || raw.to_s.strip.empty?
            value = JSON.parse(raw.to_s)
            value.is_a?(Hash) ? value : { 'value' => value }
        rescue JSON::ParserError
            {}
        end
        # ---------------------------------------------------------------

        # FUNCTION | Call a Page Function With a JSON Payload (The One Funnel)
        # ------------------------------------------------------------
        # target  : 'Na__Notepad.Images.receiveManifest'
        # payload : anything JSON.generate takes
        # Returns false unless the window is open and the page is ready.
        # ------------------------------------------------------------
        def self.Na__Dialog__CallJs(target, payload = {})
            return false unless Na__Dialog__Visible? && @na_page_ready
            parts  = target.to_s.gsub(/[^A-Za-z0-9_.]/, '').split('.').reject(&:empty?)
            method = parts.pop
            return false if method.nil?
            chain  = ['window']
            parts.each { |part| chain << "#{chain.last}.#{part}" }
            owner  = chain.length > 1 ? chain.drop(1).join('&&') : 'window'
            json   = JSON.generate(payload)                                          # <-- Never interpolate a Length or raw text (note 15)
            @na_dialog.execute_script("(function(){try{var o=#{owner};if(o&&typeof o.#{method}==='function'){o.#{method}(#{json});}}catch(e){console.error('[Na Notepad] #{parts.join('.')}.#{method}',e);}})();")
            true
        end
        # ---------------------------------------------------------------

        # FUNCTION | Show a Message in the Page's Footer
        # ------------------------------------------------------------
        # kind: 'info' (clears itself) or 'error' (stays longer, red).
        # With the window closed, an error goes to the Ruby Console instead.
        # ------------------------------------------------------------
        def self.Na__Dialog__Status(message, kind = 'info')
            unless Na__Dialog__Visible? && @na_page_ready
                puts "[Na Notepad] #{message}" if kind.to_s == 'error'
                return false
            end
            options = JSON.generate({ kind: kind.to_s == 'error' ? 'error' : 'info' })
            @na_dialog.execute_script("window.Na__Notepad&&window.Na__Notepad.Status&&window.Na__Notepad.Status.show(#{JSON.generate(message.to_s)},#{options});")
            true
        end
        # ---------------------------------------------------------------

        # FUNCTION | Is the Window Open?
        # ------------------------------------------------------------
        def self.Na__Dialog__Visible?
            !@na_dialog.nil? && @na_dialog.visible?
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Open Window (nil When Closed)
        # ------------------------------------------------------------
        def self.Na__Dialog__Dialog
            Na__Dialog__Visible? ? @na_dialog : nil
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Token of the Model the Page Shows
        # ------------------------------------------------------------
        def self.Na__Dialog__ModelToken
            @na_dialog_token
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Model the Page Shows (nil if Closed)
        # ------------------------------------------------------------
        def self.Na__Dialog__Model
            Na__SketchUpNotepad::Na__ModelNotes.Na__Notes__ModelForToken(@na_dialog_token)
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Systems
# -----------------------------------------------------------------------------

        # FUNCTION | Call a Hook on Every System That Has It
        # ------------------------------------------------------------
        def self.Na__Dialog__ForEachSystem(hook, dialog)
            return if dialog.nil?
            NA_SYSTEM_MODULES.each do |name|
                next unless Na__SketchUpNotepad.const_defined?(name, false)
                mod = Na__SketchUpNotepad.const_get(name, false)
                next unless mod.respond_to?(hook)
                begin
                    mod.public_send(hook, dialog)
                rescue StandardError => e
                    puts "[!] Na Notepad: #{name}.#{hook} failed: #{e.class}: #{e.message}"
                    puts e.backtrace.first(8).join("\n") if e.backtrace
                end
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
