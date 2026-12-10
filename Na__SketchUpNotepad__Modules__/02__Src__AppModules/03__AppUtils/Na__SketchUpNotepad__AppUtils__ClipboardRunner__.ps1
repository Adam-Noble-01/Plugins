# =============================================================================
# NA SKETCHUP NOTEPAD - APP UTILS - CLIPBOARD RUNNER (WINDOWS POWERSHELL 5.1)
# =============================================================================
#
# FILE       : Na__SketchUpNotepad__AppUtils__ClipboardRunner__.ps1
# CALLED BY  : Na__SketchUpNotepad__AppUtils__Clipboard__.rb (Na__Clipboard)
# AUTHOR     : Adam Noble / Noble Architecture
# PURPOSE    : Put pictures, text and file lists on the Windows clipboard for
#              the Notepad, one step after another, then write a report
# CREATED    : 10-Dec-2026
#
# DESCRIPTION:
# - SketchUp's Ruby has no clipboard API. Ruby writes a small UTF-8 JSON job
#   file and starts this script hidden (CREATE_NO_WINDOW, so nothing flashes);
#   the script does the steps and writes a JSON report beside the job, which
#   Ruby polls from a timer. Ruby never waits on it.
# - A PICTURE goes on as two formats at once: "PNG" (Chromium apps, agent
#   chats and browsers read it, transparency kept) and a bitmap (every other
#   Windows app). A JPEG is turned into PNG bytes for the "PNG" format.
# - TEXT goes on as Unicode text, so accents, symbols and any script survive.
# - FILES go on as a file-drop list: one paste drops every file at once into
#   Explorer, a chat or any app that takes files.
# - READ_TEXT reads the clipboard's Unicode text into the report's Text ('' when
#   it holds none); it writes nothing, so clipboard history is untouched.
# - A SEQUENCE runs every step in this one process with a pause between them,
#   so Windows clipboard history (Win+V) can record each picture in turn.
# - Every write asks the clipboard ten times, 100 ms apart, before giving up:
#   another app may hold it open for a moment.
# - The data is copied onto the clipboard (copy = true), so it stays after
#   this script ends.
#
# JOB FILE (written by Ruby):
#   { "Job": "NJ_1a2b3c4d", "DelayMs": 700, "ReportPath": "...json",
#     "Steps": [ { "Kind": "image", "Path": "..." },
#                { "Kind": "text",  "Text": "..." },
#                { "Kind": "files", "Paths": [ "...", "..." ] },
#                { "Kind": "read_text" } ] }
#
# REPORT FILE (read by Ruby):
#   { "Job": "...", "Ok": true, "StepsDone": 3, "StepsTotal": 3,
#     "HistoryEnabled": true, "Message": "", "Text": null }
#
# =============================================================================

param(
    [Parameter(Mandatory = $true)][string]$JobPath
)

$ErrorActionPreference = 'Stop'

# -----------------------------------------------------------------------------
# REGION | Report Writer
# -----------------------------------------------------------------------------

$Na__Report = [ordered]@{
    Job            = ''
    Ok             = $false
    StepsDone      = 0
    StepsTotal     = 0
    HistoryEnabled = $null
    Message        = ''
    Text           = $null
}
$Na__ReportPath = [System.IO.Path]::ChangeExtension($JobPath, '.report.json')

# FUNCTION | Write the Report Atomically (a .writing file, then a rename)
# ------------------------------------------------------------
function Write-NaReport {
    $json    = $Na__Report | ConvertTo-Json -Depth 4
    $writing = $Na__ReportPath + '.writing'
    $utf8    = New-Object System.Text.UTF8Encoding($false)                    # <-- No byte order mark
    [System.IO.File]::WriteAllText($writing, $json, $utf8)
    Move-Item -LiteralPath $writing -Destination $Na__ReportPath -Force
}
# ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Clipboard Steps
# -----------------------------------------------------------------------------

# FUNCTION | Put a Data Object on the Clipboard, Asking Up to Ten Times
# ------------------------------------------------------------
function Set-NaClipboardData($dataObject) {
    [System.Windows.Forms.Clipboard]::SetDataObject($dataObject, $true, 10, 100)
}
# ---------------------------------------------------------------

# FUNCTION | A Picture: "PNG" Bytes Plus a Bitmap
# ------------------------------------------------------------
function Set-NaClipboardImage([string]$path) {
    if (-not [System.IO.File]::Exists($path)) { throw "Picture not found: $path" }
    $bytes  = [System.IO.File]::ReadAllBytes($path)
    $source = New-Object System.IO.MemoryStream(,$bytes)
    $image  = [System.Drawing.Image]::FromStream($source)
    $bitmap = New-Object System.Drawing.Bitmap($image)                       # <-- Detached from the stream
    $png    = New-Object System.IO.MemoryStream
    $bitmap.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
    $data   = New-Object System.Windows.Forms.DataObject
    $data.SetData('PNG', $false, $png)                                       # <-- Chromium and agent chats, alpha kept
    $data.SetImage($bitmap)                                                  # <-- Every other Windows app
    Set-NaClipboardData $data
    $image.Dispose()
    $source.Dispose()
}
# ---------------------------------------------------------------

# FUNCTION | Unicode Text
# ------------------------------------------------------------
function Set-NaClipboardText([string]$text) {
    $data = New-Object System.Windows.Forms.DataObject
    $data.SetText($text, [System.Windows.Forms.TextDataFormat]::UnicodeText)
    Set-NaClipboardData $data
}
# ---------------------------------------------------------------

# FUNCTION | Read Unicode Text ('' When the Clipboard Holds None)
# ------------------------------------------------------------
# Clipboard.GetDataObject asks ten times, 100 ms apart, when another app holds
# the clipboard open.
function Get-NaClipboardText {
    $format = [System.Windows.Forms.TextDataFormat]::UnicodeText
    if ([System.Windows.Forms.Clipboard]::ContainsText($format)) { return [string][System.Windows.Forms.Clipboard]::GetText($format) }
    return ''
}
# ---------------------------------------------------------------

# FUNCTION | A File-Drop List
# ------------------------------------------------------------
function Set-NaClipboardFiles($paths) {
    $list = New-Object System.Collections.Specialized.StringCollection
    foreach ($p in $paths) {
        if (-not [System.IO.File]::Exists($p)) { throw "File not found: $p" }
        [void]$list.Add($p)
    }
    $data = New-Object System.Windows.Forms.DataObject
    $data.SetFileDropList($list)
    Set-NaClipboardData $data
}
# ---------------------------------------------------------------

# endregion -------------------------------------------------------------------

# -----------------------------------------------------------------------------
# REGION | Run the Job
# -----------------------------------------------------------------------------

try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $raw   = [System.IO.File]::ReadAllText($JobPath, [System.Text.Encoding]::UTF8)
    $job   = $raw | ConvertFrom-Json
    $steps = @($job.Steps)
    $delay = [int]$job.DelayMs
    $Na__Report.Job        = [string]$job.Job
    $Na__Report.StepsTotal = $steps.Count

    for ($i = 0; $i -lt $steps.Count; $i++) {
        $step = $steps[$i]
        switch ([string]$step.Kind) {
            'image' { Set-NaClipboardImage ([string]$step.Path) }
            'text'  { Set-NaClipboardText  ([string]$step.Text) }
            'files' { Set-NaClipboardFiles @($step.Paths) }
            'read_text' { $Na__Report.Text = Get-NaClipboardText }
            default { throw "Unknown step kind: $($step.Kind)" }
        }
        $Na__Report.StepsDone = $i + 1
        if ($i -lt $steps.Count - 1 -and $delay -gt 0) { Start-Sleep -Milliseconds $delay }   # <-- Time for clipboard history
    }

    $history = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Clipboard' -Name EnableClipboardHistory -ErrorAction SilentlyContinue
    if ($history) { $Na__Report.HistoryEnabled = ([int]$history.EnableClipboardHistory -eq 1) } else { $Na__Report.HistoryEnabled = $false }
    $Na__Report.Ok = $true
}
catch {
    $Na__Report.Message = $_.Exception.Message
}
finally {
    Write-NaReport
}

# endregion -------------------------------------------------------------------
