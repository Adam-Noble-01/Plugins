# =============================================================================
# NA SKETCHUP NOTEPAD - APP DATA - CONSTANTS
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__AppData__Constants__.rb
# NAMESPACE  : Na__SketchUpNotepad
# MODULE     : Na__SketchUpNotepad::Na__AppData
# AUTHOR     : Noble Architecture
# PURPOSE    : The one home of the notepad's version, names, dictionary keys
#              and every folder path (team contract, section 3)
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - PATHS RESOLVE FROM THIS FILE, never from a user name or a drive letter, so
#   the same code runs on the Vale PC, the Studio PC and the laptop.
# - RELOAD SAFE: each constant is set only if it is not already there, so
#   Reload Plugin Data never prints "already initialized constant".
# - THE MODEL DATA KEYS stay 1.0.0's (na_notebook_dictionary / notes), so every
#   model saved with 1.0.0 opens unchanged.
# - VERSION is the contract's name; NA_VERSION the house name. Both are 1.0.3.
#
# =============================================================================

module Na__SketchUpNotepad
    module Na__AppData

# -----------------------------------------------------------------------------
# REGION | Identity
# -----------------------------------------------------------------------------

        NA_VERSION             = '1.0.3'                                             unless defined?(NA_VERSION)
        VERSION                = NA_VERSION                                          unless defined?(VERSION)
        NA_PLUGIN_NAME         = 'Na SketchUp Notepad'                               unless defined?(NA_PLUGIN_NAME)
        NA_DIALOG_TITLE        = 'Noble Architecture | Notepad'                      unless defined?(NA_DIALOG_TITLE)        # <-- 1.0.0's, kept
        NA_PREFERENCES_KEY     = 'com.noble-architecture.notepad'                    unless defined?(NA_PREFERENCES_KEY)     # <-- 1.0.0's, so the window keeps its size
        NA_MENU_TEXT           = 'Na__SketchUpNotepad'                               unless defined?(NA_MENU_TEXT)           # <-- 1.0.0's: Adam's shortcut binds to this menu item
        NA_DIALOG_WIDTH        = 625                                                 unless defined?(NA_DIALOG_WIDTH)
        NA_DIALOG_HEIGHT       = 900                                                 unless defined?(NA_DIALOG_HEIGHT)

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Model Data
# -----------------------------------------------------------------------------

        NA_NOTES_DICTIONARY    = 'na_notebook_dictionary'                            unless defined?(NA_NOTES_DICTIONARY)    # <-- 1.0.0's, never renamed
        NA_NOTES_KEY           = 'notes'                                             unless defined?(NA_NOTES_KEY)
        NA_OPERATION_SAVE      = 'Save Notebook Notes'                               unless defined?(NA_OPERATION_SAVE)
        NA_CACHE_PURGE_DAYS    = 30                                                  unless defined?(NA_CACHE_PURGE_DAYS)    # <-- Adam: "after 30 days these are purged"

# endregion -------------------------------------------------------------------


# -----------------------------------------------------------------------------
# REGION | Folder and File Paths (Contract Section 3)
# -----------------------------------------------------------------------------

        NA_PATH_MODULES_ROOT   = File.expand_path(File.join(__dir__, '..', '..'))                       unless defined?(NA_PATH_MODULES_ROOT)
        NA_PATH_PLUGINS_ROOT   = File.dirname(NA_PATH_MODULES_ROOT)                                     unless defined?(NA_PATH_PLUGINS_ROOT)
        NA_PATH_ARCHIVE        = File.join(NA_PATH_MODULES_ROOT, '00__Archive')                         unless defined?(NA_PATH_ARCHIVE)
        NA_PATH_SRC            = File.join(NA_PATH_MODULES_ROOT, '02__Src__AppModules')                 unless defined?(NA_PATH_SRC)
        NA_PATH_STYLES         = File.join(NA_PATH_MODULES_ROOT, '03__Style__AppStylesheets')           unless defined?(NA_PATH_STYLES)
        NA_PATH_VENDOR         = File.join(NA_PATH_MODULES_ROOT, '04__Lib__ThirdParty__VersionLocked')  unless defined?(NA_PATH_VENDOR)
        NA_PATH_DICTIONARIES   = File.join(NA_PATH_MODULES_ROOT, '05__Data__Dictionaries')              unless defined?(NA_PATH_DICTIONARIES)
        NA_PATH_USER_FILES     = File.join(NA_PATH_MODULES_ROOT, '90__UserData__UserFiles')             unless defined?(NA_PATH_USER_FILES)
        NA_PATH_CACHE_IMAGES   = File.join(NA_PATH_USER_FILES,   '01__AppCache__NotepadImages')         unless defined?(NA_PATH_CACHE_IMAGES)
        NA_PATH_CACHE_PDFS     = File.join(NA_PATH_USER_FILES,   '02__AppCache__BakedPdfs')             unless defined?(NA_PATH_CACHE_PDFS)
        NA_PATH_USER_DICT_DIR  = File.join(NA_PATH_USER_FILES,   '03__UserData__CustomDictionary')      unless defined?(NA_PATH_USER_DICT_DIR)
        NA_PATH_USER_DICT_FILE = File.join(NA_PATH_USER_DICT_DIR, 'Na__SketchUpNotepad__UserData__CustomDictionary__.json') unless defined?(NA_PATH_USER_DICT_FILE)
        NA_PATH_DEV_REPORTS    = File.join(NA_PATH_MODULES_ROOT, '95__DevReports')                      unless defined?(NA_PATH_DEV_REPORTS)
        NA_PATH_DEV_TESTS      = File.join(NA_PATH_MODULES_ROOT, '96__DevTests')                        unless defined?(NA_PATH_DEV_TESTS)
        NA_PATH_UI_LAYOUT      = File.join(NA_PATH_MODULES_ROOT, 'Na__SketchUpNotepad__UiLayout__.html') unless defined?(NA_PATH_UI_LAYOUT)
        NA_PATH_DEVLOG         = File.join(NA_PATH_MODULES_ROOT, 'Na__SketchUpNotepad__DEVLOG__.md')    unless defined?(NA_PATH_DEVLOG)

# endregion -------------------------------------------------------------------

    end
end

# =============================================================================
# END OF FILE
# =============================================================================
