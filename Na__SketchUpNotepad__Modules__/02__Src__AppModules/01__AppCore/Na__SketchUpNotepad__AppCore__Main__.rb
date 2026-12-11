# =============================================================================
# NA SKETCHUP NOTEPAD - APP CORE - MAIN
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__AppCore__Main__.rb
# NAMESPACE  : Na__SketchUpNotepad
# MODULE     : Na__SketchUpNotepad
# AUTHOR     : Noble Architecture
# PURPOSE    : Wires the notepad together: loads every Ruby file in order from
#              ONE manifest, exposes the run entry point, keeps 1.0.0's
#              NotepadPlugin entry working, and starts the model watch
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - ONE LOAD MANIFEST (NA_LOAD_MANIFEST): every Ruby file of the notepad, in
#   dependency order, relative to 02__Src__AppModules. A file not built yet is
#   skipped; a file that fails to load is logged and skipped, so one broken
#   system never stops the notepad opening (rescue ScriptError too: a
#   SyntaxError is not a StandardError, note 01 trap 9).
# - SYSTEM MODULES are Na__SketchUpNotepad::<Name> (contract 4.2); the
#   DialogManager calls their register_callbacks / on_dialog_ready hooks.
# - 1.0.0 COMPATIBILITY: NotepadPlugin.Na__SketchUpNotepad__Run still opens
#   the notepad, for anything that called 1.0.0 by that name.
#
# =============================================================================

require 'sketchup.rb'
require 'json'

module Na__SketchUpNotepad

# -----------------------------------------------------------------------------
# REGION | Load Manifest (The One List)
# -----------------------------------------------------------------------------

    NA_LOAD_MANIFEST = [
        '02__AppData/Na__SketchUpNotepad__AppData__Constants__.rb',
        '03__AppUtils/Na__SketchUpNotepad__AppUtils__JsonHouseStyle__.rb',              # <-- Shared utilities before every system (CAPTURE's; SPELL uses it)
        '03__AppUtils/Na__SketchUpNotepad__AppUtils__Clipboard__.rb',                   # <-- IMAGES'; SHARE uses it
        '01__AppCore/Na__SketchUpNotepad__AppCore__ModelNotes__.rb',
        '01__AppCore/Na__SketchUpNotepad__AppCore__DialogManager__.rb',
        '20__System__SpellCheck/Na__SketchUpNotepad__SpellCheck__Main__.rb',
        '30__System__ImageStore/Na__SketchUpNotepad__ImageStore__Encoder__.rb',
        '30__System__ImageStore/Na__SketchUpNotepad__ImageStore__Main__.rb',
        '50__System__ViewAndShare/Na__SketchUpNotepad__ViewAndShare__Main__.rb',
        '60__System__AgentCapture/Na__SketchUpNotepad__AgentCapture__Main__.rb',
        '80__System__LibraryAsset/Na__SketchUpNotepad__LibraryAsset__Main__.rb',         # <-- 1.0.3: Component Editor assets in the note
        '90__System__ImageLink/Na__SketchUpNotepad__ImageLink__Main__.rb'                # <-- 1.0.5: Image Viewer pictures in the note
    ].freeze unless defined?(NA_LOAD_MANIFEST)

    NA_SRC_ROOT = File.expand_path(File.join(__dir__, '..')) unless defined?(NA_SRC_ROOT)

    @na_load_report = [] unless defined?(@na_load_report)

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Loading
# -----------------------------------------------------------------------------

    # FUNCTION | Load Every File in the Manifest
    # ------------------------------------------------------------
    def self.Na__Load__All
        @na_load_report = []
        NA_LOAD_MANIFEST.each do |relative|
            path = File.join(NA_SRC_ROOT, relative)
            unless File.exist?(path)
                @na_load_report << [:skipped, relative, 'not built yet']
                next
            end
            begin
                require path
                @na_load_report << [:loaded, relative, '']
            rescue ScriptError, StandardError => e
                @na_load_report << [:failed, relative, "#{e.class}: #{e.message}"]
                puts "[!] Na Notepad: #{relative} failed to load: #{e.class}: #{e.message}"
            end
        end
        @na_load_report
    end
    # ---------------------------------------------------------------

    # FUNCTION | What Loaded, What Was Skipped, What Failed
    # ------------------------------------------------------------
    def self.Na__Load__Report
        @na_load_report.dup
    end
    # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Public Entry Point
# -----------------------------------------------------------------------------

    # FUNCTION | Open the Notepad (Menu Item and Shortcut)
    # ------------------------------------------------------------
    def self.Na__SketchUpNotepad__Run
        return unless Sketchup.active_model                                          # <-- 1.0.0's guard: no model, no notes
        Na__SketchUpNotepad::Na__DialogManager.Na__Dialog__Show
    end
    # ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

end


# -----------------------------------------------------------------------------
# REGION | 1.0.0 Compatibility Shim
# -----------------------------------------------------------------------------

module NotepadPlugin

    # FUNCTION | 1.0.0's Entry Point, Now Opening 1.0.1
    # ------------------------------------------------------------
    def self.Na__SketchUpNotepad__Run
        Na__SketchUpNotepad.Na__SketchUpNotepad__Run
    end
    # ---------------------------------------------------------------

end

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Start
# -----------------------------------------------------------------------------

Na__SketchUpNotepad.Na__Load__All
Na__SketchUpNotepad::Na__ModelNotes.Na__Observers__InstallSoon if defined?(Na__SketchUpNotepad::Na__ModelNotes)

# endregion -------------------------------------------------------------------

# =============================================================================
# END OF FILE
# =============================================================================
