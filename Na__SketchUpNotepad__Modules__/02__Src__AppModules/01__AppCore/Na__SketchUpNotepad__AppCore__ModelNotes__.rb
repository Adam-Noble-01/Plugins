# =============================================================================
# NA SKETCHUP NOTEPAD - APP CORE - MODEL NOTES
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__AppCore__ModelNotes__.rb
# NAMESPACE  : Na__SketchUpNotepad
# MODULE     : Na__SketchUpNotepad::Na__ModelNotes
# AUTHOR     : Noble Architecture
# PURPOSE    : Reads and writes the note in the model, keeps each model the
#              dialog has shown under a token, and watches models open, come
#              to the front, save and close
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - THE DATA: model dictionary na_notebook_dictionary, key notes, a plain
#   String (1.0.0's keys, so every older model opens unchanged). The note is
#   Markdown from 1.0.1, and plain text is valid Markdown.
# - UNDO CONTRACT (1.0.1): 1.0.0 opened a NAMED operation for every pause in
#   typing, so "Save Notebook Notes" filled Adam's undo stack and Ctrl+Z in the
#   model undid his notes before his modelling. Note 13: nothing on the undo
#   stack Adam did not do. Now a write happens only when the text changed, in a
#   TRANSPARENT operation that joins Adam's last step. It is never empty (an
#   empty transparent operation can corrupt the stack) and never aborted
#   (aborting a transparent operation aborts the step it joined): a failure
#   inside it still commits.
# - AFTER A CTRL+Z IN THE MODEL that undoes the step a note write joined, the
#   model's stored note goes back to its earlier text, while the dialog still
#   shows the newest. The dialog is the truth: the next pause in typing, the
#   Save Notes button, closing the notepad or saving the model writes it back
#   (onPreSaveModel re-asserts the text Ruby holds). Nothing is written on the
#   undo itself, because a new operation there would clear Adam's Redo.
# - TOKENS (note 15, requests carry a context token): each model the dialog
#   shows gets a token ('M1', 'M2'...). A save carries the token it was loaded
#   with, so a late save after a 2027 tab switch still lands in the right
#   model. Models are matched by identity or guid, never identity alone (note
#   13: a second Ruby wrapper of one model is possible).
#
# =============================================================================

require 'json'

module Na__SketchUpNotepad
    module Na__ModelNotes

# -----------------------------------------------------------------------------
# REGION | Module Variables (Reload Safe)
# -----------------------------------------------------------------------------

        @na_models          = {}    unless defined?(@na_models)                      # <-- token => Sketchup::Model
        @na_held_text       = {}    unless defined?(@na_held_text)                   # <-- token => the last text the dialog sent
        @na_token_seq       = 0     unless defined?(@na_token_seq)
        @na_observed_models = []    unless defined?(@na_observed_models)             # <-- Models that carry our ModelObserver
        @na_app_observer    = nil   unless defined?(@na_app_observer)
        @na_change_pending  = false unless defined?(@na_change_pending)

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Observer Classes
# -----------------------------------------------------------------------------

        # CLASS | Model Observer: Re-Assert the Note Just Before a Save
        # ------------------------------------------------------------
        class NotepadModelObserver < Sketchup::ModelObserver
            def onPreSaveModel(model)
                Na__SketchUpNotepad::Na__ModelNotes.Na__Notes__ReassertHeld(model)
            rescue StandardError => e
                puts "[!] Na Notepad: re-asserting the note before a save failed: #{e.message}"
            end
        end
        # ---------------------------------------------------------------

        # CLASS | App Observer: Models Opened, Brought Forward, Closed
        # ------------------------------------------------------------
        # Each notice only schedules work (note 13: never change the model
        # inside an observer); new and activate notices overlap, so the
        # refresh is coalesced into one timer.
        # ------------------------------------------------------------
        class NotepadAppObserver < Sketchup::AppObserver
            def expectsStartupModelNotifications
                true
            end

            def onNewModel(model)
                Na__SketchUpNotepad::Na__ModelNotes.Na__Observers__ModelSeen(model)
            end

            def onOpenModel(model)
                Na__SketchUpNotepad::Na__ModelNotes.Na__Observers__ModelSeen(model)
            end

            def onActivateModel(model)
                Na__SketchUpNotepad::Na__ModelNotes.Na__Observers__ModelSeen(model)
            end

            def onCloseModel(model)                                                  # <-- SketchUp 2027 only; never called on 2026
                Na__SketchUpNotepad::Na__ModelNotes.Na__Observers__ModelClosed(model)
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Model Identity and Tokens
# -----------------------------------------------------------------------------

        # FUNCTION | Are These the Same Model?
        # ------------------------------------------------------------
        def self.Na__Notes__SameModel?(a, b)
            return false if a.nil? || b.nil?
            return true if a.equal?(b)
            a.valid? && b.valid? && a.guid == b.guid                                 # <-- guid changes on save, identity covers that case
        rescue StandardError
            false
        end
        # ---------------------------------------------------------------

        # FUNCTION | Is This Model Still Open?
        # ------------------------------------------------------------
        def self.Na__Notes__Valid?(model)
            !model.nil? && model.valid?
        rescue StandardError
            false                                                                    # <-- A wrapper of a closed model can raise on any call
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Token for a Model, Made if New
        # ------------------------------------------------------------
        def self.Na__Notes__TokenFor(model)
            @na_models.each { |token, known| return token if Na__Notes__SameModel?(known, model) }
            @na_token_seq += 1
            token = "M#{@na_token_seq}"
            @na_models[token] = model
            token
        end
        # ---------------------------------------------------------------

        # FUNCTION | The Model Behind a Token (nil When Closed or Unknown)
        # ------------------------------------------------------------
        def self.Na__Notes__ModelForToken(token)
            model = @na_models[token.to_s]
            Na__Notes__Valid?(model) ? model : nil
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Reading and Writing the Note
# -----------------------------------------------------------------------------

        # FUNCTION | Read a Model's Note (UTF-8, Never nil)
        # ------------------------------------------------------------
        def self.Na__Notes__Read(model)
            return '' if model.nil?
            value = model.get_attribute(Na__AppData::NA_NOTES_DICTIONARY, Na__AppData::NA_NOTES_KEY, '')
            Na__Notes__Utf8(value)
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | Any Value as Clean UTF-8 Text
        # ------------------------------------------------------------
        def self.Na__Notes__Utf8(value)
            value.to_s.dup.force_encoding(Encoding::UTF_8).scrub('?')                 # <-- JSON.generate raises on bad bytes; one bad byte must not lose a note
        end
        # ---------------------------------------------------------------

        # FUNCTION | Write a Model's Note, Only if It Changed (Undo Contract)
        # ------------------------------------------------------------
        # Returns { ok:, changed:, message: }.
        # ------------------------------------------------------------
        def self.Na__Notes__Write(model, text)
            return { ok: false, changed: false, message: 'The model this note belongs to is closed.' } unless Na__Notes__Valid?(model)
            text = Na__Notes__Utf8(text)
            return { ok: true, changed: false, message: '' } if Na__Notes__Read(model) == text   # <-- Unchanged: no operation at all, so none can be empty
            model.start_operation(Na__AppData::NA_OPERATION_SAVE, true, false, true)  # <-- Transparent: joins Adam's last step, never a step of its own
            begin
                model.set_attribute(Na__AppData::NA_NOTES_DICTIONARY, Na__AppData::NA_NOTES_KEY, text)
            ensure
                model.commit_operation                                               # <-- Never abort a transparent operation (note 13)
            end
            { ok: true, changed: true, message: '' }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Save the Text the Dialog Sent
        # ------------------------------------------------------------
        # payload: { 'text' => String, 'modelToken' => String }
        # No text String, no write: a broken payload parses to {} and must
        # never become an empty note (an empty String from the page is a
        # cleared note and is written).
        # ------------------------------------------------------------
        def self.Na__Notes__SaveFromDialog(payload)
            unless payload.is_a?(Hash) && payload['text'].is_a?(String)
                return { ok: false, changed: false, message: 'The notepad sent no text, so nothing was saved.', modelToken: payload.is_a?(Hash) ? payload['modelToken'].to_s : '' }
            end
            token = payload['modelToken'].to_s
            model = Na__Notes__ModelForToken(token)
            if model.nil? && !@na_models.key?(token)                                 # <-- A token from before a SketchUp restart: the active model is the only guess
                model = Sketchup.active_model
                token = Na__Notes__TokenFor(model) if model
            end
            text   = payload['text'].to_s
            result = Na__Notes__Write(model, text)
            @na_held_text[token] = Na__Notes__Utf8(text) if result[:ok]
            result.merge(modelToken: token)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Write Back the Held Text if the Model Lost It (Pre-Save)
        # ------------------------------------------------------------
        # Rare: only after a Ctrl+Z in the model rolled a note write back.
        # ------------------------------------------------------------
        def self.Na__Notes__ReassertHeld(model)
            @na_models.each do |token, known|
                next unless Na__Notes__SameModel?(known, model)
                held = @na_held_text[token]
                Na__Notes__Write(model, held) unless held.nil?
                return
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Watching Models
# -----------------------------------------------------------------------------

        # FUNCTION | Install the App Observer Shortly After Load
        # ------------------------------------------------------------
        def self.Na__Observers__InstallSoon
            return if @na_app_observer
            UI.start_timer(0.2, false) { Na__SketchUpNotepad::Na__ModelNotes.Na__Observers__Install }
        end
        # ---------------------------------------------------------------

        # FUNCTION | Install the App Observer (Once Per Session)
        # ------------------------------------------------------------
        def self.Na__Observers__Install
            return if @na_app_observer
            @na_app_observer = NotepadAppObserver.new
            Sketchup.add_observer(@na_app_observer)
            Na__Observers__AttachModel(Sketchup.active_model)
        end
        # ---------------------------------------------------------------

        # FUNCTION | Give a Model Our Pre-Save Observer (Once)
        # ------------------------------------------------------------
        def self.Na__Observers__AttachModel(model)
            return if model.nil?
            return if @na_observed_models.any? { |known| known.equal?(model) }
            @na_observed_models.reject! { |known| !Na__Notes__Valid?(known) }       # <-- Let go of models that have closed
            model.add_observer(NotepadModelObserver.new)
            @na_observed_models << model
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Model Was Opened, Made or Brought Forward
        # ------------------------------------------------------------
        def self.Na__Observers__ModelSeen(model)
            Na__Observers__AttachModel(model)
            self.Na__Observers__ScheduleRefresh
        rescue StandardError => e
            puts "[!] Na Notepad: watching a model failed: #{e.message}"
        end
        # ---------------------------------------------------------------

        # FUNCTION | A Model Is Closing (SketchUp 2027)
        # ------------------------------------------------------------
        def self.Na__Observers__ModelClosed(model)
            @na_observed_models.reject! { |known| known.equal?(model) }
            self.Na__Observers__ScheduleRefresh
        rescue StandardError => e
            puts "[!] Na Notepad: letting go of a model failed: #{e.message}"
        end
        # ---------------------------------------------------------------

        # HELPER FUNCTION | One Dialog Refresh for a Burst of Notices
        # ------------------------------------------------------------
        def self.Na__Observers__ScheduleRefresh
            return if @na_change_pending
            @na_change_pending = true
            UI.start_timer(0.1, false) do
                @na_change_pending = false
                Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__OnModelChanged if defined?(Na__SketchUpNotepad::Na__DialogManager)
            end
        end
        # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
