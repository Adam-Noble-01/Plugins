# =============================================================================
# NA SKETCHUP NOTEPAD - LOADER SCRIPT
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__Loader__.rb
# AUTHOR     : Noble Architecture
# PURPOSE    : SketchUp entry point: requires the notepad's AppCore Main and
#              registers its one menu command
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - Replaces 1.0.0's single file Na__SketchUpNotepad__ModelPersistent__Main__.rb,
#   now kept in Na__SketchUpNotepad__Modules__\00__Archive as .RedundantScript
#   (never two loaders for one plugin: they double-register the menu).
# - THE MENU ITEM IS 1.0.0's, word for word (Plugins > Na__SketchUpNotepad):
#   Adam's keyboard shortcut is bound to that menu path (note 15).
# - The command calls the entry point BY NAME behind a respond_to? guard, so
#   it keeps working after Reload Plugin Data and never raises if Main failed.
#
# =============================================================================

require 'sketchup.rb'

unless file_loaded?(__FILE__)

# -----------------------------------------------------------------------------
# REGION | Path Setup
# -----------------------------------------------------------------------------

    na_notepad_root = File.join(File.dirname(__FILE__), 'Na__SketchUpNotepad__Modules__')
    na_notepad_main = File.join(na_notepad_root, '02__Src__AppModules', '01__AppCore', 'Na__SketchUpNotepad__AppCore__Main__.rb')

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Script Loading
# -----------------------------------------------------------------------------

    if File.exist?(na_notepad_main)
        begin
            require na_notepad_main
            puts '[+] Na SketchUp Notepad loaded successfully'
        rescue ScriptError, StandardError => e
            puts "[!] Error loading Na SketchUp Notepad: #{e.class}: #{e.message}"
            puts e.backtrace.join("\n") if e.backtrace
        end
    else
        puts "[!] Na SketchUp Notepad main file not found at: #{na_notepad_main}"
    end

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Command Setup and Menu Integration
# -----------------------------------------------------------------------------

    na_notepad_cmd = UI::Command.new('Na__SketchUpNotepad') do
        if defined?(Na__SketchUpNotepad) && Na__SketchUpNotepad.respond_to?(:Na__SketchUpNotepad__Run)
            Na__SketchUpNotepad.Na__SketchUpNotepad__Run
        else
            UI.messagebox('Na SketchUp Notepad did not load. See the Ruby Console for the error.')
        end
    end
    na_notepad_cmd.tooltip         = 'Open SketchUp Notepad'                         # <-- 1.0.0's texts, kept
    na_notepad_cmd.status_bar_text = 'Open model-persistent notepad'
    na_notepad_cmd.menu_text       = 'Na__SketchUpNotepad'

    UI.menu('Plugins').add_item(na_notepad_cmd)

# endregion -------------------------------------------------------------------

    file_loaded(__FILE__)
end

# =============================================================================
# END OF FILE
# =============================================================================
