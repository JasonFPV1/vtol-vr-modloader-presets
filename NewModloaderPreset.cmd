<# : ---- batch part: starts PowerShell on this same file (PowerShell skips this block) ----
@echo off
setlocal
set "MP_DIR=%~dp0"
set "MP_FILE=%~f0"
set "MP_A1=%~1"
set "MP_A2=%~2"
set "MP_A3=%~3"
set "MP_A4=%~4"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:MP_FILE); Invoke-Expression ('& {' + $t + [char]10 + '}')"
if "%errorlevel%"=="3" exit /b
echo.
pause
exit /b
---- PowerShell part below ---- #>
# VTOL VR Mod Loader preset. EVERY copy of this file is a mod pack: the code is on top,
# this pack's mod list is at the bottom. No other files are needed.
#   Use       = tick exactly the mods listed at the bottom of this file in the Mod Loader.
#   Stack     = tick this file's mods too, keeping the mods ticked now (add packs together).
#   Preset Update = first installs a newer version from GitHub if there is one (checked, see below), then
#               rebuilds older packs in the same folder with this file's code (their mod lists are kept).
#   Generate  = write this pack's Workshop mods as one line of plain text ("VTMP1: id id id"), to <name>.txt
#               and the clipboard. Safe to post anywhere (mission/Workshop description, Discord).
#   Import    = paste such a line: it replaces this pack's mod list (the base file makes a new pack instead).
#               Only numbers are taken from the text, nothing in it can run. Neither touches Steam or the Mod Loader.
#   Rip       = enable exactly the mods of the last multiplayer lobby you clicked in VTOL VR. Needs the mod
#               "Mod Loader Queue Fix" (1.4.0+), which saves that lobby's mod list when you click a lobby.
#               The list holds the host's Host Enforced mods, plus (if the host runs Queue Fix 1.6.0+) all its
#               other Workshop mods not tagged Client Side, so mis-tagged aircraft and maps come along too.
#   Overwrite = save the mods ticked right now into a pack file (<name>.cmd next to this one;
#               press Enter at the name question to overwrite THIS file; NewModloaderPreset.cmd
#               itself is never overwritten, it always makes a new pack).
# Send a pack to a friend by sending its .cmd file. Safer for the friend: put the received pack in
# the folder of their own trusted copy and choose Preset Update there; it is rebuilt with that
# copy's code and only its mod list is kept (dragging it onto the trusted copy does the same).
#
# How the Mod Loader stores Load on Start:
#   Steam Cloud file "Load on Start" of app 3018410 (VTOL VR Mod Loader), JSON:
#   {"WorkshopItems":{"<workshop id>":true/false,...},"LocalItems":{"<folder in @Mod Loader\Mods>":true/false,...}}
#   The Mod Manager reads and writes it through Steam (SteamRemoteStorage). This file does the
#   same, through the Mod Loader's own steam_api64.dll, so Steam Cloud stays in sync.
#
# Command line:  <pack>.cmd use  |  stack  |  overwrite [name]  |  update  |  generate  |  import  |  rip   (add -DryRun to preview Use/Stack)

param(
    [string]$Action = "",
    [string]$Name = "",
    [switch]$DryRun,
    [switch]$DriveScanOnly   # test: ignore the registry, find the Mod Loader by scanning drives only
)

$ErrorActionPreference = "Stop"

# Command-line words (and a dropped file's path) arrive one per variable (MP_A1..MP_A4), already
# without quotes, and are only ever used as plain TEXT. They are never evaluated as code, so a file
# name like  a$(something).cmd  or  a;something.cmd  can't run anything here.
$pos = @()
foreach ($w in @($env:MP_A1, $env:MP_A2, $env:MP_A3, $env:MP_A4)) {
    if (-not $w) { continue }
    if ($w -eq "-DryRun") { $DryRun = $true }
    elseif ($w -eq "-DriveScanOnly") { $DriveScanOnly = $true }
    else { $pos += $w }
}
if ($pos.Count -ge 1 -and -not $Action) { $Action = $pos[0] }
if ($pos.Count -ge 2 -and -not $Name) { $Name = $pos[1] }
$Here       = $env:MP_DIR.TrimEnd("\")
$Self       = $env:MP_FILE
$SelfName   = [IO.Path]::GetFileNameWithoutExtension($Self)
$ListMark   = "# ===== MOD LIST ====="
$CloudFile  = "Load on Start"
$ModLoaderAppId = 3018410

function Fail($msg) { Write-Host ""; Write-Host "ERROR: $msg" -ForegroundColor Red; exit 1 }
function Info($msg) { Write-Host $msg }
function Good($msg) { Write-Host $msg -ForegroundColor Green }
function Head($msg) { Write-Host $msg -ForegroundColor Cyan }
function Note($msg) { Write-Host $msg -ForegroundColor Yellow }

$PresetVersion = "1.3.5"
if ($Host.UI.SupportsVirtualTerminal) { Write-Host ([char]27 + "[38;2;255;140;0mMod list: $SelfName" + [char]27 + "[0m") }
else { Write-Host "Mod list: $SelfName" -ForegroundColor DarkYellow }
$Host.UI.RawUI.WindowTitle = "Mod list: $SelfName"
Head "VTOL VR Mod Loader preset v$PresetVersion"
# A dropped file always arrives as a full path; a plain word like "use" is never treated as a file.
$Dropped = ($Action -match '[\\/]' -and (Test-Path -LiteralPath $Action -PathType Leaf))
# Rebuild a pack file: this file's code + only the clean mod lines of that file's list.
# Returns @{ Ws; Loc; Bad } or $null if the file has no mod list (not a pack). Never runs that file.
function Rebuild-Pack($in) {
    $inName = [IO.Path]::GetFileNameWithoutExtension($in)
    $txt = [IO.File]::ReadAllText($in)
    $cut = $txt.LastIndexOf("`n" + $ListMark)
    if ($cut -lt 0) { return $null }
    $lines = @(); $nWs = 0; $nLoc = 0; $nBad = 0
    foreach ($ln in ($txt.Substring($cut + 1) -split "`r?`n" | Select-Object -Skip 1)) {
        $t = $ln.Trim()
        if (-not $t -or $t -eq "<#" -or $t -eq "#>") { continue }
        if ($t -match '^(\d{1,20})(\s+(.*))?$' -and [uint64]::TryParse($Matches[1], [ref]$null)) {
            $title = ("" + $Matches[3]) -replace '[^\x20-\x7E]', '' -replace '<#|#>', ''
            $lines += ("{0}  {1}" -f $Matches[1], $title.Trim()).TrimEnd(); $nWs++
        } elseif ($t -match '^local\s+(.+)$') {
            $f = $Matches[1].Trim()
            foreach ($c in [IO.Path]::GetInvalidFileNameChars()) { $f = $f.Replace([string]$c, "") }
            $f = ($f -replace '[^\x20-\x7E]', '' -replace '<#|#>', '').Trim()
            if ($f -and $f -notmatch '^\.+$') { $lines += "local  $f"; $nLoc++ } else { $nBad++ }
        } else { $nBad++ }
    }
    $mine = [IO.File]::ReadAllText($Self)
    $mc = $mine.LastIndexOf("`n" + $ListMark)
    $headLine = $ListMark + " rebuilt " + (Get-Date -Format "yyyy-MM-dd HH:mm") + ". One mod per line: Workshop id + title, or: local <folder>"
    $out = $mine.Substring(0, $mc + 1) + ((@($headLine, "<#") + $lines + @("#>")) -join "`r`n") + "`r`n"
    [IO.File]::WriteAllText($in, $out, (New-Object Text.ASCIIEncoding))
    return @{ Ws = $nWs; Loc = $nLoc; Bad = $nBad }
}

# ---------- 1. Questions ----------
# Safe way to take a pack from someone else: drag their .cmd file onto your own copy.
# Their file is then REBUILT: this file's own code + only the clean mod lines (Workshop ids and
# local folder names) from their list. Their code is thrown away and never runs. This file is
# not changed. Nothing touches Steam or the Mod Loader during the rebuild.
$ListFile = $Self
if ($Dropped) {
    $in = (Resolve-Path -LiteralPath $Action).Path
    $inName = [IO.Path]::GetFileNameWithoutExtension($in)
    if ($in -eq $Self) { Fail "Drop a different pack onto this file, not the file itself." }
    if ([IO.Path]::GetExtension($in).ToLower() -ne ".cmd") { Fail "Only .cmd pack files can be dropped here. Nothing was changed." }
    $r = Rebuild-Pack $in
    if (-not $r) { Fail "'$inName' has no mod list, so it is not a mod pack. Nothing was changed." }
    $nWs = $r.Ws; $nLoc = $r.Loc; $nBad = $r.Bad
    Good ("SUCCESS: Rebuilt '{0}' with this file's own code: kept {1} Workshop + {2} local mods, its old code was removed." -f $inName, $nWs, $nLoc)
    if ($nBad) { Note ("{0} line(s) in its mod list were not mods and were dropped." -f $nBad) }
    Info "It is now safe to double-click '$inName' and choose Use or Stack. This file was not changed."
    exit 0
}
$Foreign = ($ListFile -ne $Self)
if (-not $Action) {
    Note "  Use           - enable only this pack's mods"
    Note "  Stack         - add this pack's mods to the ones enabled now"
    if (-not $Foreign) { Note "  Overwrite     - save the mods enabled now as a pack" }
    if (-not $Foreign) { Note "  Preset Update - update the other packs in this folder to v$PresetVersion" }
    if (-not $Foreign) { Note "  Generate      - save this pack's mod list as shareable text (.txt + clipboard)" }
    if (-not $Foreign) { Note "  Import        - replace this pack's mod list with pasted mod list text" }
    if (-not $Foreign) { Note "  Rip           - enable only the mods of the last lobby you clicked in VTOL VR" }
    $q = if ($Foreign) { "Use or Stack Mod Preset?" } else { "Use, Stack, Overwrite, Preset Update, Generate, Import or Rip? (U/S/O/P/G/I/R)" }
    $Action = Read-Host $q
}
$Action = $Action.Trim().ToLower()
if ($Action -in @("u", "use", "load"))            { $Action = "use" }
elseif ($Action -in @("o", "overwrite", "save"))  { $Action = "overwrite" }
elseif ($Action -in @("s", "stack", "add"))       { $Action = "stack" }
elseif ($Action -in @("p", "preset update", "presetupdate", "update")) { $Action = "update" }
elseif ($Action -in @("g", "generate"))           { $Action = "generate" }
elseif ($Action -in @("i", "import"))             { $Action = "import" }
elseif ($Action -in @("r", "rip"))                { $Action = "rip" }
else { if ($Foreign) { Fail "Type Use or Stack (got '$Action')." } else { Fail "Type Use, Stack, Overwrite, Preset Update, Generate, Import or Rip (U/S/O/P/G/I/R) (got '$Action')." } }

# ---------- Newer version on GitHub? ----------
# Every run: one plain web request to GitHub (no account, no data), at most 3 s, silent when offline.
# Other options only show one red line. Preset Update (P) installs it, after these checks:
#   - only the file NewModloaderPreset.zip attached to the latest release of THIS repository, max 1 MB;
#   - the zip holds exactly one file, NewModloaderPreset.cmd: plain ASCII, Windows line endings, a mod list
#     marker, and the same version number as the release;
#   - its batch part (the first lines) is identical to this file's, so the running window is not disturbed.
# Only the code part of each pack is replaced; every pack keeps its own mod list.
$RepoApi = "https://api.github.com/repos/JasonFPV1/vtol-vr-modloader-presets/releases/latest"
$RepoDl  = "https://github.com/JasonFPV1/vtol-vr-modloader-presets/releases/download/"
$RepoPage = "https://github.com/JasonFPV1/vtol-vr-modloader-presets/releases/latest"
$Ua = @{ "User-Agent" = "NewModloaderPreset" }
$NewVer = $null; $NewRel = $null
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $NewRel = Invoke-RestMethod -Uri $RepoApi -TimeoutSec 3 -Headers $Ua
    if (("" + $NewRel.tag_name) -match '^v?(\d{1,4}(\.\d{1,4}){1,3})$' -and [version]$Matches[1] -gt [version]$PresetVersion) { $NewVer = $Matches[1] }
} catch { }
if ($NewVer -and $Action -ne "update") {
    Write-Host ("Update available: v{0} at {1} (or choose P to install it)" -f $NewVer, $RepoPage) -ForegroundColor Red
}
if ($NewVer -and $Action -eq "update") {
    $why = $null
    try {
        $asset = @($NewRel.assets | Where-Object { $_.name -eq "NewModloaderPreset.zip" }) | Select-Object -First 1
        $url = if ($asset) { "" + $asset.browser_download_url } else { "" }
        if (-not $url.StartsWith($RepoDl, [StringComparison]::Ordinal)) { $why = "the release has no NewModloaderPreset.zip from this repository" }
        elseif ([int64]$asset.size -gt 1MB) { $why = "the download is too big" }
        else {
            $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 30 -Headers $Ua
            $zb = [byte[]]$resp.Content
            if ($zb.Length -gt 1MB) { throw "the download is bigger than the release said" }
            Add-Type -AssemblyName System.IO.Compression
            $zip = New-Object IO.Compression.ZipArchive((New-Object IO.MemoryStream(,$zb)), [IO.Compression.ZipArchiveMode]::Read)
            $ent = @($zip.Entries)
            if ($ent.Count -ne 1 -or $ent[0].FullName -ne "NewModloaderPreset.cmd" -or $ent[0].Length -gt 1MB) { $why = "the zip does not hold exactly one NewModloaderPreset.cmd" }
            else {
                $ms = New-Object IO.MemoryStream; $es = $ent[0].Open(); $es.CopyTo($ms); $es.Close()
                $nb = $ms.ToArray(); $zip.Dispose()
                $newText = [Text.Encoding]::ASCII.GetString($nb)
                $hdrEnd = "---- PowerShell part below ---- #>"
                $mine = [IO.File]::ReadAllText($Self)
                $mh = $mine.IndexOf($hdrEnd); $nh = $newText.IndexOf($hdrEnd)
                if (@($nb | Where-Object { $_ -gt 127 }).Count) { $why = "the new file is not plain ASCII" }
                elseif (([regex]::Matches($newText, "`n")).Count -ne ([regex]::Matches($newText, "`r`n")).Count) { $why = "the new file has the wrong line endings" }
                elseif ($newText.LastIndexOf("`n" + $ListMark) -lt 0) { $why = "the new file has no mod list marker" }
                elseif (-not $newText.Contains("`$PresetVersion = `"$NewVer`"")) { $why = "the new file's version does not match the release" }
                elseif ($mh -lt 0 -or $nh -lt 0 -or $mine.Substring(0, $mh) -ne $newText.Substring(0, $nh)) { $why = "its batch part changed, so it can't replace the running file" }
                else {
                    # This file first (its own list kept); the loop below then rebuilds the other packs with the new code.
                    $newCode = $newText.Substring(0, $newText.LastIndexOf("`n" + $ListMark) + 1)
                    [IO.File]::WriteAllText($Self, $newCode + $mine.Substring($mine.LastIndexOf("`n" + $ListMark) + 1), (New-Object Text.ASCIIEncoding))
                    Good ("Installed v{0} from GitHub into '{1}'." -f $NewVer, $SelfName)
                    $PresetVersion = $NewVer
                }
            }
        }
    } catch { $why = "the download failed (" + $_.Exception.Message + ")" }
    if ($why) { Write-Host ("Update available: v{0}, but it was NOT installed: {1}. Get it from {2}" -f $NewVer, $why, $RepoPage) -ForegroundColor Red }
}

# ---------- Update: rebuild older packs in this folder with this file's code (keeps their mod lists) ----------
if ($Action -eq "update") {
    $done = 0
    $mine = [IO.File]::ReadAllText($Self); $myCode = $mine.Substring(0, $mine.LastIndexOf("`n" + $ListMark))
    foreach ($f in Get-ChildItem -LiteralPath $Here -Filter *.cmd -File) {
        if ($f.FullName -eq $Self) { continue }
        $t = [IO.File]::ReadAllText($f.FullName)
        if ($t.LastIndexOf("`n" + $ListMark) -lt 0) { continue }   # not a mod pack
        $m = [regex]::Match($t, '\$PresetVersion = "([0-9.]+)"')
        $old = if ($m.Success) { [version]$m.Groups[1].Value } else { [version]"1.0.0" }
        $oldText = if ($m.Success) { "v$old" } else { "an old version" }
        # Never downgrade a newer pack. Same version: update only if its code differs from this file's
        # (so fixes made without a version bump still reach every pack).
        if ($old -gt [version]$PresetVersion) { Write-Host ("  {0}: says it is newer ({1}), so it was NOT rebuilt or checked. Only open it if you trust who made it." -f $f.BaseName, $oldText) -ForegroundColor Red; continue }
        $theirCode = $t.Substring(0, $t.LastIndexOf("`n" + $ListMark))
        if ($old -eq [version]$PresetVersion -and $theirCode -eq $myCode) { Info ("  {0}: already up to date (v{1}), skipped" -f $f.BaseName, $PresetVersion); continue }
        $r = Rebuild-Pack $f.FullName
        Good ("  {0}: {1} -> v{2} ({3} Workshop + {4} local mods kept)" -f $f.BaseName, $oldText, $PresetVersion, $r.Ws, $r.Loc)
        if ($r.Bad) { Note ("    {0} line(s) in its list were not mods and were dropped." -f $r.Bad) }
        $done++
    }
    Good ("SUCCESS: Updated {0} pack(s) to v{1}." -f $done, $PresetVersion)
    exit 0
}
# ---------- Generate / Import: plain-text mod lists. Only pack files are read or written: no Steam, no Mod Loader ----------
$TextTag = "VTMP1:"
function Get-PackIds($file) {
    $txt = [IO.File]::ReadAllText($file)
    $cut = $txt.LastIndexOf("`n" + $ListMark)
    $ids = @(); $nLoc = 0
    if ($cut -lt 0) { return @{ Ids = $ids; Loc = 0 } }
    foreach ($ln in ($txt.Substring($cut + 1) -split "`r?`n" | Select-Object -Skip 1)) {
        $t = $ln.Trim()
        if ($t -match '^(\d{1,20})(\s|$)' -and [uint64]::TryParse($Matches[1], [ref]$null) -and $ids -notcontains $Matches[1]) { $ids += $Matches[1] }
        elseif ($t -match '^local\s') { $nLoc++ }
    }
    return @{ Ids = $ids; Loc = $nLoc }
}
if ($Action -eq "generate") {
    $g = Get-PackIds $Self
    if (-not $g.Ids.Count) { Fail "This pack has no Workshop mods to share yet. Choose Overwrite first." }
    $line = $TextTag + " " + ($g.Ids -join " ")
    $out = Join-Path $Here "$SelfName.txt"
    [IO.File]::WriteAllText($out, $line + "`r`n", (New-Object Text.ASCIIEncoding))
    $clip = $false; try { Set-Clipboard -Value $line; $clip = $true } catch { }
    Info ""
    Info $line
    Info ""
    Good ("SUCCESS: Wrote {0} Workshop mod(s) to '{1}.txt'{2}." -f $g.Ids.Count, $SelfName, $(if ($clip) { " and copied the line to the clipboard" } else { "" }))
    Info ("Length: {0} characters. A VTOL VR mission description holds 140, a Workshop description much more." -f $line.Length)
    if ($g.Loc) { Note ("{0} local mod(s) were left out: other players can't download local mods." -f $g.Loc) }
    Info "Others paste this line into their own NewModloaderPreset.cmd with Import (I)."
    exit 0
}
if ($Action -eq "import") {
    # Questions first, the paste last: extra pasted lines can then never answer a question.
    if ($SelfName -eq "NewModloaderPreset") {
        $Name = ("" + (Read-Host "write preset name")).Trim()
        if ($Name.ToLower().EndsWith(".cmd")) { $Name = $Name.Substring(0, $Name.Length - 4) }
        foreach ($c in [IO.Path]::GetInvalidFileNameChars()) { $Name = $Name.Replace([string]$c, "") }
        if (-not $Name -or $Name -match '^[.\s]+$') { Fail "Type a name for the new pack. Nothing was changed." }
        if ($Name -eq "NewModloaderPreset") { Fail "NewModloaderPreset is the empty base file and is never overwritten. Pick another name." }
    } else { $Name = $SelfName }
    $target = Join-Path $Here "$Name.cmd"
    if (Test-Path -LiteralPath $target) {
        $old = [IO.File]::ReadAllText($target)
        if ($old.LastIndexOf("`n" + $ListMark) -lt 0) { Fail "'$Name.cmd' already exists and is not a mod pack, so it was not overwritten. Pick another name." }
        $n = (Get-PackIds $target).Ids.Count
        $ok = Read-Host ("Replace the {0} Workshop mod(s) in '{1}' with a pasted mod list? (Y/N)" -f $n, $Name)
        if (-not "$ok".Trim().ToLower().StartsWith("y")) { Info "Nothing was changed."; exit 0 }
    }
    Info ""
    Info "Paste the mod list line (it starts with $TextTag) and press Enter. Right-click or Ctrl+V pastes."
    # zero-width characters (chat apps add them) are removed; everything else must be an id
    $paste = ("" + (Read-Host "Mod list")) -replace '[\u200B-\u200D\u2060\uFEFF]', ''
    $paste = $paste.Trim()
    if (-not $paste.StartsWith($TextTag, [StringComparison]::OrdinalIgnoreCase)) { Fail "That is not a mod list line (it must start with $TextTag). Nothing was changed." }
    $ids = @(); $bad = @()
    foreach ($tok in ($paste.Substring($TextTag.Length) -split '[\s,;]+' | Where-Object { $_ })) {
        if ($tok -match '^\d{1,20}$' -and [uint64]::TryParse($tok, [ref]$null) -and $tok -ne "0") { if ($ids -notcontains $tok) { $ids += $tok } }
        else { $bad += $tok }
    }
    if ($bad.Count) { Fail ("The text has {0} part(s) that are not Workshop ids (first: '{1}'). Nothing was changed: check that the whole line was pasted." -f $bad.Count, (($bad[0] -replace '[^\x20-\x7E]', '?')).Substring(0, [Math]::Min(30, $bad[0].Length))) }
    if (-not $ids.Count) { Fail "The text has no Workshop ids in it. Nothing was changed." }
    if ($ids.Count -gt 500) { Fail "More than 500 mods in one list, refused. Nothing was changed." }
    $mine = [IO.File]::ReadAllText($Self)
    $mc = $mine.LastIndexOf("`n" + $ListMark)
    $headLine = $ListMark + " imported " + (Get-Date -Format "yyyy-MM-dd HH:mm") + ". One mod per line: Workshop id + title, or: local <folder>"
    $text = $mine.Substring(0, $mc + 1) + ((@($headLine, "<#") + $ids + @("#>")) -join "`r`n") + "`r`n"
    [IO.File]::WriteAllText($target, $text, (New-Object Text.ASCIIEncoding))
    Good ("SUCCESS: Imported {0} Workshop mod(s) into '{1}.cmd'." -f $ids.Count, $Name)
    Info "Run '$Name' and choose Use to tick them (it offers to download any you don't have)."
    exit 0
}

# ---------- Rip: the mod list of the last lobby clicked in VTOL VR ----------
# Mod Loader Queue Fix writes LastLobbyMods.json (next to the game's Player.log) when you click a lobby.
# Its content comes from a stranger (the lobby host), so it is checked as strictly as a pasted Import line:
# only the exact format is accepted, only Workshop ids are used, the lobby name is only displayed.
# After that, R works like Use: same Steam checks, same Y/N before any download, same write.
$Rip = $false
$QueueFixId = "3858624076"
if ($Action -eq "rip") {
    if ($Foreign) { Fail "Rip is not possible on a dropped file." }
    $ripFile = Join-Path $env:USERPROFILE "AppData\LocalLow\Boundless Dynamics, LLC\VTOLVR\LastLobbyMods.json"
    if (-not (Test-Path -LiteralPath $ripFile -PathType Leaf)) {
        Fail "No lobby mod list saved yet. Load the mod 'Mod Loader Queue Fix' (1.4.0 or newer), open the multiplayer lobby list in VTOL VR, click the lobby you want, close the game, then choose R again."
    }
    if ((Get-Item -LiteralPath $ripFile).Length -gt 4096) { Fail "The saved lobby mod list is too big to be real, refused." }
    $rt = [IO.File]::ReadAllText($ripFile).Trim()
    $rm = [regex]::Match($rt, '^\{"format":1,"savedUtc":"(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ)","lobby":"([\x20-\x21\x23-\x5B\x5D-\x7E]{0,64})","hasList":(true|false),"ids":\[((\d{1,20})(,\d{1,20}){0,99})?\]\}$')
    if (-not $rm.Success) { Fail "The saved lobby mod list is not in the expected format, refused. Click the lobby again in VTOL VR." }
    $ripIds = @()
    foreach ($t in ($rm.Groups[4].Value -split ',' | Where-Object { $_ })) { if ([uint64]::TryParse($t, [ref]$null) -and $t -ne "0" -and $ripIds -notcontains $t) { $ripIds += $t } }
    $ripName = $rm.Groups[2].Value
    $ripWhen = [DateTime]::ParseExact($rm.Groups[1].Value, "yyyy-MM-ddTHH:mm:ssZ", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AdjustToUniversal -bor [Globalization.DateTimeStyles]::AssumeUniversal)
    $ripAge = [DateTime]::UtcNow - $ripWhen
    Info ""
    Head ("Last lobby clicked: '{0}', {1:yyyy-MM-dd HH:mm} ({2})" -f $ripName, $ripWhen.ToLocalTime(), $(if ($ripAge.TotalHours -lt 1) { "{0:N0} min ago" -f $ripAge.TotalMinutes } else { "{0:N1} hours ago" -f $ripAge.TotalHours }))
    if ($rm.Groups[3].Value -eq "false") { Fail "That lobby's host sent no mod list (its Mod Loader is too old or it is not a modded lobby). Nothing was changed." }
    if ($ripAge.TotalHours -gt 24) { Note "This list is more than a day old: the host may have changed mods since. Click the lobby again for a fresh list." }
    if ($ripIds.Count) { Info ("The host runs {0} Workshop mod(s) to copy; they are listed below once Steam is checked." -f $ripIds.Count) }
    else { Info "The host shared no mods to copy: R will turn off your mods except Mod Loader Queue Fix." }
    Note "R turns off every other mod you have enabled (save them first with Overwrite if you want them back later)."
    Note "These mods were chosen by the lobby's host, a stranger: only download mods you trust."
    $Rip = $true
    $Action = "use"
    $Name = "last lobby '$ripName'"
}

if ($Foreign -and $Action -eq "overwrite") { Fail "Overwrite is not possible on a dropped file. Run your own pack and choose Overwrite." }

# The base file "NewModloaderPreset" is never overwritten: Overwrite from it always makes a new pack.
$IsBase = ($SelfName -eq "NewModloaderPreset")
if ($Action -eq "overwrite") {
    if (-not $Name) {
        $q = if ($IsBase) { "write preset name" } else { "write preset name (Enter = overwrite '$SelfName')" }
        $Name = Read-Host $q
    }
    $Name = $Name.Trim()
    if ($Name.ToLower().EndsWith(".cmd")) { $Name = $Name.Substring(0, $Name.Length - 4) }
    foreach ($c in [IO.Path]::GetInvalidFileNameChars()) { $Name = $Name.Replace([string]$c, "") }
    if (-not $Name) { $Name = $SelfName }
    if ($Name -match '^[.\s]+$') { Fail "'$Name' is not a usable file name. Run again and type a normal name." }
    $target = Join-Path $Here "$Name.cmd"
    if ((Test-Path -LiteralPath $target) -and ([IO.File]::ReadAllText($target).LastIndexOf("`n" + $ListMark) -lt 0)) {
        Fail "'$Name.cmd' already exists and is not a mod pack, so it was not overwritten. Pick another name."
    }
    if ($Name -eq "NewModloaderPreset") { Fail "NewModloaderPreset is the empty base file and is never overwritten. Run it again and type a name for the new pack." }
} elseif (-not $Rip) { $Name = [IO.Path]::GetFileNameWithoutExtension($ListFile) }

# ---------- 2. Safety: nothing that uses the settings may be running ----------
$busy = Get-Process -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -in @("VTOLVR", "Mod Manager", "SteamQueries") }
if ($busy) {
    Fail ("Close these first, then run again: " + (($busy | ForEach-Object { $_.Name } | Sort-Object -Unique) -join ", "))
}
if (-not (Get-Process -Name steam -ErrorAction SilentlyContinue)) { Fail "Steam is not running. Start Steam first." }

# ---------- 3. Find Steam, the Mod Loader and the game ----------
# Nothing here depends on the Windows user name: Steam's registry entry first, then every drive.
$libs = @()
$steamPath = $null
if (-not $DriveScanOnly) { $steamPath = (Get-ItemProperty "HKCU:\Software\Valve\Steam" -ErrorAction SilentlyContinue).SteamPath }
if ($steamPath) { $steamPath = $steamPath -replace "/", "\"; $libs += $steamPath }
$vdf = if ($steamPath) { Join-Path $steamPath "steamapps\libraryfolders.vdf" } else { "" }
if ($vdf -and (Test-Path $vdf)) {
    foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
        $libs += $m.Groups[1].Value -replace "\\\\", "\"
    }
}
$libs = @($libs | Select-Object -Unique)
# Also look on every drive (other PCs: Steam libraries in the usual places, any drive letter)
foreach ($d in [IO.DriveInfo]::GetDrives()) {
    if ($d.DriveType -ne "Fixed" -and $d.DriveType -ne "Removable") { continue }
    $r = $d.RootDirectory.FullName
    foreach ($sub in @("SteamLibrary", "Steam", "Games\SteamLibrary", "Games\Steam", "Program Files (x86)\Steam", "Program Files\Steam")) {
        $libs += [IO.Path]::Combine($r, $sub)
    }
}
$libs = @($libs | Select-Object -Unique)
$loaderDir = $libs | ForEach-Object { [IO.Path]::Combine($_, "steamapps\common\VTOL VR Mod Loader") } |
    Where-Object { [IO.File]::Exists([IO.Path]::Combine($_, "Manager\steam_api64.dll")) } | Select-Object -First 1
if (-not $loaderDir) { Fail "VTOL VR Mod Loader not found (looked in Steam's library list and in SteamLibrary / Steam folders on every drive)." }
Info "Mod Loader: $loaderDir"
$steamDll = Join-Path $loaderDir "Manager\steam_api64.dll"

$gameDir = $null
$pathTxt = Join-Path $loaderDir "vtolvrpath.txt"
if (Test-Path $pathTxt) { $gameDir = (Get-Content $pathTxt -Raw).Trim() }
if (-not $gameDir -or -not (Test-Path $gameDir)) {
    $gameDir = $libs | ForEach-Object { [IO.Path]::Combine($_, "steamapps\common\VTOL VR") } |
        Where-Object { [IO.Directory]::Exists($_) } | Select-Object -First 1
}
$localModsDir = if ($gameDir) { Join-Path $gameDir "@Mod Loader\Mods" } else { $null }

# ---------- 4. Steam API (the same calls the Mod Manager makes) ----------
if (-not ("ModPresetSteam" -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class ModPresetSteam {
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern IntPtr LoadLibrary(string path);
    [DllImport("kernel32", SetLastError = true)] static extern IntPtr GetStdHandle(int which);
    [DllImport("kernel32", SetLastError = true)] static extern bool SetStdHandle(int which, IntPtr h);
    [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateFile(string name, uint access, uint share, IntPtr sec, uint disp, uint flags, IntPtr tmpl);
    [DllImport("kernel32")] static extern bool CloseHandle(IntPtr h);
    // Steam's DLL prints its own debug lines (including the Steam ID) to the console when it starts.
    // Point its output at NUL while it loads and starts, then put the console back.
    static IntPtr oldOut, oldErr, nul;
    public static void Quiet() {
        oldOut = GetStdHandle(-11); oldErr = GetStdHandle(-12);
        nul = CreateFile("NUL", 0x40000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
        if (nul != new IntPtr(-1)) { SetStdHandle(-11, nul); SetStdHandle(-12, nul); }
    }
    public static void Loud() {
        SetStdHandle(-11, oldOut); SetStdHandle(-12, oldErr);
    }
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_Init();
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern void SteamAPI_Shutdown();
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern IntPtr SteamAPI_SteamRemoteStorage_v016();
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern IntPtr SteamAPI_SteamUGC_v017();
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamRemoteStorage_FileExists(IntPtr self, string name);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    public static extern int SteamAPI_ISteamRemoteStorage_GetFileSize(IntPtr self, string name);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    public static extern int SteamAPI_ISteamRemoteStorage_FileRead(IntPtr self, string name, byte[] data, int size);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamRemoteStorage_FileWrite(IntPtr self, string name, byte[] data, int size);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern uint SteamAPI_ISteamUGC_GetNumSubscribedItems(IntPtr self);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern uint SteamAPI_ISteamUGC_GetSubscribedItems(IntPtr self, [Out] ulong[] ids, uint max);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl, CharSet = CharSet.Ansi)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUGC_GetItemInstallInfo(IntPtr self, ulong id, out ulong size, StringBuilder folder, uint folderSize, out uint stamp);

    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern void SteamAPI_RunCallbacks();
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern ulong SteamAPI_ISteamUGC_SubscribeItem(IntPtr self, ulong id);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUGC_DownloadItem(IntPtr self, ulong id, [MarshalAs(UnmanagedType.I1)] bool highPriority);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUGC_GetItemDownloadInfo(IntPtr self, ulong id, out ulong done, out ulong total);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern uint SteamAPI_ISteamUGC_GetItemState(IntPtr self, ulong id);

    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern IntPtr SteamAPI_SteamUtils_v010();
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern IntPtr SteamAPI_SteamUser_v023();
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUser_BLoggedOn(IntPtr self);
    // true = Steam is online and logged in (false in Steam's offline mode: nothing can be downloaded then)
    public static bool Online() {
        try { IntPtr u = SteamAPI_SteamUser_v023(); return u != IntPtr.Zero && SteamAPI_ISteamUser_BLoggedOn(u); }
        catch { return true; }   // unknown Steam DLL version: don't block, the download step reports problems itself
    }
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUtils_IsAPICallCompleted(IntPtr self, ulong call, [MarshalAs(UnmanagedType.I1)] out bool failed);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUtils_GetAPICallResult(IntPtr self, ulong call, byte[] data, int size, int expected, [MarshalAs(UnmanagedType.I1)] out bool failed);

    // Result of SubscribeItem (RemoteStorageSubscribePublishedFileResult_t, callback 1313): -1 = not finished yet, else Steam EResult (1 = OK)
    public static int SubscribeResult(IntPtr utils, ulong call) {
        bool failed;
        if (!SteamAPI_ISteamUtils_IsAPICallCompleted(utils, call, out failed)) return -1;
        byte[] b = new byte[16];
        if (!SteamAPI_ISteamUtils_GetAPICallResult(utils, call, b, 16, 1313, out failed) || failed) return 2;
        return BitConverter.ToInt32(b, 0);
    }

    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern ulong SteamAPI_ISteamUGC_CreateQueryUGCDetailsRequest(IntPtr self, ulong[] ids, uint n);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUGC_SetReturnChildren(IntPtr self, ulong h, [MarshalAs(UnmanagedType.I1)] bool on);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    public static extern ulong SteamAPI_ISteamUGC_SendQueryUGCRequest(IntPtr self, ulong h);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUGC_GetQueryUGCResult(IntPtr self, ulong h, uint index, byte[] details);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUGC_GetQueryUGCChildren(IntPtr self, ulong h, uint index, ulong[] ids, uint max);
    [DllImport("steam_api64", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.I1)] public static extern bool SteamAPI_ISteamUGC_ReleaseQueryUGCRequest(IntPtr self, ulong h);

    // Steam "required items" (= the Mod Loader's DependenciesIds) for up to 50 items.
    // Returns pairs: id, then its dependency ids (0 ends each list). Empty array if Steam did not answer.
    public static ulong[] Dependencies(IntPtr ugc, IntPtr utils, ulong[] ids) {
        var outp = new System.Collections.Generic.List<ulong>();
        ulong h = SteamAPI_ISteamUGC_CreateQueryUGCDetailsRequest(ugc, ids, (uint)ids.Length);
        if (h == ulong.MaxValue) return outp.ToArray();
        try {
            SteamAPI_ISteamUGC_SetReturnChildren(ugc, h, true);
            ulong call = SteamAPI_ISteamUGC_SendQueryUGCRequest(ugc, h);
            bool failed = false;
            DateTime end = DateTime.Now.AddSeconds(20);
            while (!SteamAPI_ISteamUtils_IsAPICallCompleted(utils, call, out failed)) {
                if (DateTime.Now > end) return outp.ToArray();
                SteamAPI_RunCallbacks(); System.Threading.Thread.Sleep(100);
            }
            byte[] res = new byte[280];   // SteamUGCQueryCompleted_t (callback 3401)
            if (!SteamAPI_ISteamUtils_GetAPICallResult(utils, call, res, res.Length, 3401, out failed) || failed) return outp.ToArray();
            if (BitConverter.ToInt32(res, 8) != 1) return outp.ToArray();
            uint num = BitConverter.ToUInt32(res, 12);
            byte[] det = new byte[32768];  // SteamUGCDetails_t (id at offset 0), oversized on purpose
            for (uint i = 0; i < num; i++) {
                Array.Clear(det, 0, det.Length);
                if (!SteamAPI_ISteamUGC_GetQueryUGCResult(ugc, h, i, det)) continue;
                outp.Add(BitConverter.ToUInt64(det, 0));
                ulong[] kids = new ulong[256];
                if (SteamAPI_ISteamUGC_GetQueryUGCChildren(ugc, h, i, kids, 256))
                    foreach (ulong k in kids) if (k != 0) outp.Add(k);
                outp.Add(0);
            }
        } finally { SteamAPI_ISteamUGC_ReleaseQueryUGCRequest(ugc, h); }
        return outp.ToArray();
    }

    // Item details as THIS Steam account sees them (so friends-only items of friends are visible).
    // One line per item: id|result|consumerAppId|visibility|banned|title. SteamUGCDetails_t offsets (Windows, pack 8):
    // id 0, result 8, consumer app 20, title 24 (129 chars), updated 8172, visibility 8180, banned 8184.
    public static string[] ClientDetails(IntPtr ugc, IntPtr utils, ulong[] ids) {
        var outp = new System.Collections.Generic.List<string>();
        ulong h = SteamAPI_ISteamUGC_CreateQueryUGCDetailsRequest(ugc, ids, (uint)ids.Length);
        if (h == ulong.MaxValue) return null;
        try {
            ulong call = SteamAPI_ISteamUGC_SendQueryUGCRequest(ugc, h);
            bool failed = false;
            DateTime end = DateTime.Now.AddSeconds(20);
            while (!SteamAPI_ISteamUtils_IsAPICallCompleted(utils, call, out failed)) {
                if (DateTime.Now > end) return null;
                SteamAPI_RunCallbacks(); System.Threading.Thread.Sleep(100);
            }
            byte[] res = new byte[280];
            if (!SteamAPI_ISteamUtils_GetAPICallResult(utils, call, res, res.Length, 3401, out failed) || failed) return null;
            if (BitConverter.ToInt32(res, 8) != 1) return null;
            uint num = BitConverter.ToUInt32(res, 12);
            byte[] det = new byte[32768];
            for (uint i = 0; i < num; i++) {
                Array.Clear(det, 0, det.Length);
                if (!SteamAPI_ISteamUGC_GetQueryUGCResult(ugc, h, i, det)) continue;
                int tl = 0; while (tl < 129 && det[24 + tl] != 0) tl++;
                string title = Encoding.UTF8.GetString(det, 24, tl).Replace("|", " ");
                outp.Add(string.Format("{0}|{1}|{2}|{3}|{4}|{5}|{6}", BitConverter.ToUInt64(det, 0), BitConverter.ToInt32(det, 8),
                    BitConverter.ToUInt32(det, 20), BitConverter.ToInt32(det, 8180), det[8184], BitConverter.ToUInt32(det, 8172), title));
            }
        } finally { SteamAPI_ISteamUGC_ReleaseQueryUGCRequest(ugc, h); }
        return outp.ToArray();
    }

    public static string ReadText(IntPtr rs, string name) {
        if (!SteamAPI_ISteamRemoteStorage_FileExists(rs, name)) return null;
        int n = SteamAPI_ISteamRemoteStorage_GetFileSize(rs, name);
        byte[] b = new byte[n];
        int got = SteamAPI_ISteamRemoteStorage_FileRead(rs, name, b, n);
        return Encoding.UTF8.GetString(b, 0, got);
    }
    public static bool WriteText(IntPtr rs, string name, string text) {
        byte[] b = Encoding.UTF8.GetBytes(text);
        return SteamAPI_ISteamRemoteStorage_FileWrite(rs, name, b, b.Length);
    }
    public static ulong[] Subscribed(IntPtr ugc) {
        uint n = SteamAPI_ISteamUGC_GetNumSubscribedItems(ugc);
        ulong[] ids = new ulong[n];
        uint got = SteamAPI_ISteamUGC_GetSubscribedItems(ugc, ids, n);
        if (got < n) Array.Resize(ref ids, (int)got);
        return ids;
    }
    // Unix time this item was last downloaded to this PC (0 if not installed)
    public static uint Stamp(IntPtr ugc, ulong id) {
        ulong size; uint stamp; StringBuilder sb = new StringBuilder(1024);
        return SteamAPI_ISteamUGC_GetItemInstallInfo(ugc, id, out size, sb, 1024, out stamp) ? stamp : 0;
    }
    public static string Folder(IntPtr ugc, ulong id) {
        ulong size; uint stamp; StringBuilder sb = new StringBuilder(1024);
        return SteamAPI_ISteamUGC_GetItemInstallInfo(ugc, id, out size, sb, 1024, out stamp) ? sb.ToString() : null;
    }
}
"@
}

[ModPresetSteam]::Quiet()
if ([ModPresetSteam]::LoadLibrary($steamDll) -eq [IntPtr]::Zero) { [ModPresetSteam]::Loud(); Fail "Could not load $steamDll" }
$env:SteamAppId = "$ModLoaderAppId"
$env:SteamGameId = "$ModLoaderAppId"
$steamOk = [ModPresetSteam]::SteamAPI_Init()
[ModPresetSteam]::Loud()
if (-not $steamOk) { Fail "Steam did not accept the connection (is Steam running and logged in, and do you own VTOL VR Mod Loader?)." }

try {
    $rs  = [ModPresetSteam]::SteamAPI_SteamRemoteStorage_v016()
    $ugc = [ModPresetSteam]::SteamAPI_SteamUGC_v017()
    $utils = [ModPresetSteam]::SteamAPI_SteamUtils_v010()
    if ($rs -eq [IntPtr]::Zero -or $ugc -eq [IntPtr]::Zero) { Fail "Steam interfaces not available." }

    # Current Load on Start (keep the file's order)
    $curText = [ModPresetSteam]::ReadText($rs, $CloudFile)
    $curWs = [ordered]@{}; $curLocal = [ordered]@{}
    if ($curText) {
        try { $cur = $curText | ConvertFrom-Json } catch { Fail "The Mod Loader's Load on Start file could not be read (damaged?). Open the Mod Manager once, tick any mod, untick it, close it, then try again." }
        if ($cur.WorkshopItems) { foreach ($p in $cur.WorkshopItems.PSObject.Properties) { $curWs[$p.Name] = [bool]$p.Value } }
        if ($cur.LocalItems)    { foreach ($p in $cur.LocalItems.PSObject.Properties)    { $curLocal[$p.Name] = [bool]$p.Value } }
    }

    $subscribed = @{}
    foreach ($id in [ModPresetSteam]::Subscribed($ugc)) { $subscribed["$id"] = $true }

    function Get-Title($id) {
        $f = [ModPresetSteam]::Folder($ugc, [uint64]$id)
        if ($f) {
            $j = Join-Path $f "item.json"
            # regex, not a JSON parser: some mods ship a broken item.json
            if (Test-Path $j) { $m = [regex]::Match((Get-Content $j -Raw), '"Title"\s*:\s*"([^"]*)"'); if ($m.Success) { return $m.Groups[1].Value } }
            foreach ($md in Get-ChildItem $f -Filter *_metadata.json -ErrorAction SilentlyContinue) {
                $m = [regex]::Match((Get-Content $md.FullName -Raw), '"bundleName"\s*:\s*"([^"]*)"'); if ($m.Success) { return $m.Groups[1].Value }
            }
            # some mods ship no item.json (e.g. Media Controls): ask Steam for the Workshop title
            if (-not $TitleCache.ContainsKey("$id")) {
                $TitleCache["$id"] = $null
                try { $sd = Get-ItemDetails @("$id"); if ($sd -and $sd["$id"] -and $sd["$id"].result -eq 1) { $TitleCache["$id"] = ($sd["$id"].title -replace '[^\x20-\x7E]', '' -replace '<#|#>', '').Trim() } } catch { }
            }
            if ($TitleCache["$id"]) { return $TitleCache["$id"] }
            return "(no title found)"
        }
        return "(not installed)"
    }
    $TitleCache = @{}

    # A pack file = this file's code + a mod list at the end (one mod per line)
    function Write-Pack($file, $wsIds, $locNames) {
        $all = [IO.File]::ReadAllText($Self)
        $cut = $all.LastIndexOf("`n" + $ListMark)
        if ($cut -lt 0) { Fail "This file has no '$ListMark' line; get a fresh copy." }
        $head = $ListMark + " written " + (Get-Date -Format "yyyy-MM-dd HH:mm") + ". One mod per line: Workshop id + title, or: local <folder>"
        $lines = @($head, "<#")
        foreach ($w in $wsIds) { $lines += ("{0}  {1}" -f $w, ((Get-Title $w) -replace '#>', '')) }
        foreach ($l in $locNames) { $lines += "local  $l" }
        $lines += "#>"
        $text = $all.Substring(0, $cut + 1) + ($lines -join "`r`n") + "`r`n"
        [IO.File]::WriteAllText($file, $text, (New-Object Text.ASCIIEncoding))
    }
    function Read-Pack($file) {
        $all = [IO.File]::ReadAllText($file)
        $cut = $all.LastIndexOf("`n" + $ListMark)
        $r = @{ Ws = @(); Local = @(); Bad = @() }
        if ($cut -lt 0) { return $r }
        foreach ($ln in ($all.Substring($cut + 1) -split "`r?`n" | Select-Object -Skip 1)) {
            $t = $ln.Trim()
            if (-not $t -or $t -eq "<#" -or $t -eq "#>" -or $t.StartsWith("#")) { continue }
            if ($t -match '^(\d+)(\s+(.*))?$' -and [uint64]::TryParse($Matches[1], [ref]$null)) { $r.Ws += ,@($Matches[1], ("" + $Matches[3])) }
            elseif ($t -match '^local\s+(.+)$') { $r.Local += $Matches[1].Trim() }
            else { $r.Bad += $t }
        }
        return $r
    }

    # Returns @{ id = details } or $null if Steam could not be reached.
    # Details as this Steam account sees them (finds unlisted items, and friends-only items of friends).
    # Anything Steam's client query does not answer falls back to the public web lookup.
    function Get-ItemDetails($ids) {
        $out = @{}
        for ($o = 0; $o -lt $ids.Count; $o += 50) {
            $chunk = [uint64[]]@($ids[$o..([Math]::Min($o + 49, $ids.Count - 1))])
            $lines = [ModPresetSteam]::ClientDetails($ugc, $utils, $chunk)
            foreach ($l in @($lines)) {
                if (-not $l) { continue }
                $f = $l.Split("|", 7)
                if ($f[1] -ne "1") { continue }
                $out[$f[0]] = [pscustomobject]@{ result = 1; consumer_app_id = $f[2]; visibility = $f[3]; banned = $f[4]; time_updated = $f[5]; title = $f[6] }
            }
        }
        $rest = @($ids | Where-Object { -not $out.ContainsKey("$_") })
        if (-not $rest.Count) { return $out }
        $web = Get-WebDetails $rest
        if (-not $web) { if ($out.Count) { return $out } else { return $null } }
        foreach ($k in $web.Keys) { $out[$k] = $web[$k] }
        return $out
    }

    # Steam's public item details (no login or key; sends only the item ids to api.steampowered.com).
    function Get-WebDetails($ids) {
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $out = @{}
            for ($o = 0; $o -lt $ids.Count; $o += 50) {
                $chunk = @($ids[$o..([Math]::Min($o + 49, $ids.Count - 1))])
                $body = @{ itemcount = $chunk.Count }
                for ($n = 0; $n -lt $chunk.Count; $n++) { $body["publishedfileids[$n]"] = $chunk[$n] }
                $r = Invoke-RestMethod -Method Post -Uri "https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/" -Body $body -TimeoutSec 20
                foreach ($d in $r.response.publishedfiledetails) { $out["$($d.publishedfileid)"] = $d }
            }
            return $out
        } catch { return $null }
    }

    # Download updates for installed mods, one progress bar each. Done when the copy on this PC is
    # at least as new as the Workshop's last update and Steam shows no pending download.
    function Update-WorkshopItems($items) {
        $pend = @{}; $i = 0
        foreach ($m in $items) {
            $i++
            [void][ModPresetSteam]::SteamAPI_ISteamUGC_DownloadItem($ugc, [uint64]$m[0], $true)
            $pend[$m[0]] = @{ Bar = 100 + $i; Name = "$($m[1]) ($($m[0]))"; Want = $m[2]; Start = Get-Date; Last = Get-Date; Bytes = [uint64]0 }
        }
        while ($pend.Count) {
            [ModPresetSteam]::SteamAPI_RunCallbacks()
            Start-Sleep -Milliseconds 250
            foreach ($k in @($pend.Keys)) {
                $p = $pend[$k]; $id = [uint64]$k
                $st = [ModPresetSteam]::SteamAPI_ISteamUGC_GetItemState($ugc, $id)
                [uint64]$got = 0; [uint64]$tot = 0
                [void][ModPresetSteam]::SteamAPI_ISteamUGC_GetItemDownloadInfo($ugc, $id, [ref]$got, [ref]$tot)
                if ($got -ne $p.Bytes) { $p.Bytes = $got; $p.Last = Get-Date }
                $stamp = [ModPresetSteam]::Stamp($ugc, $id)
                if (($st -band 4) -and -not ($st -band (8 + 16 + 32)) -and [uint64]$stamp -ge $p.Want) {
                    Write-Progress -Id $p.Bar -Activity $p.Name -Completed
                    Good ("  Updated: {0}" -f $p.Name); $pend.Remove($k); continue
                }
                # Steam starts nothing: its files are already the newest (only the Workshop page changed)
                if ($tot -eq 0 -and -not ($st -band (8 + 16 + 32)) -and ((Get-Date) - $p.Start).TotalSeconds -gt 15) {
                    Write-Progress -Id $p.Bar -Activity $p.Name -Completed
                    Good ("  Already has the newest files: {0}" -f $p.Name); $pend.Remove($k); continue
                }
                if (((Get-Date) - $p.Last).TotalSeconds -gt 180) {
                    Write-Progress -Id $p.Bar -Activity $p.Name -Completed
                    Write-Host ("  ERROR: update of {0} made no progress for 3 minutes, skipped (Steam will retry later)" -f $p.Name) -ForegroundColor Red
                    $pend.Remove($k); continue
                }
                $pct = if ($tot -gt 0) { [int](100 * $got / $tot) } else { 0 }
                $status = if ($tot -gt 0) { "{0:N1} of {1:N1} MB" -f ($got / 1MB), ($tot / 1MB) } else { "waiting for Steam..." }
                Write-Progress -Id $p.Bar -Activity $p.Name -Status $status -PercentComplete $pct
            }
        }
    }

    # Subscribe + download, one progress bar per mod. Returns @{ id = $true } for the ones that finished.
    function Get-WorkshopItems($items) {
        # At most 3 subscribe requests are open at once (Steam handles a few at a time more reliably
        # than a burst); each mod gets 60 s from its own request to be subscribed.
        $done = @{}; $pend = [ordered]@{}; $wait = [System.Collections.Queue]::new(); $i = 0
        foreach ($m in $items) { $i++; $wait.Enqueue(@{ Id = $m[0]; Bar = $i; Name = "$($m[1]) ($($m[0]))" }) }
        while ($pend.Count -or $wait.Count) {
            while ($wait.Count -and @($pend.Values | Where-Object { -not $_.Subbed }).Count -lt 3) {
                $p = $wait.Dequeue(); $id = [uint64]$p.Id
                $p.Call = [ModPresetSteam]::SteamAPI_ISteamUGC_SubscribeItem($ugc, $id)
                [void][ModPresetSteam]::SteamAPI_ISteamUGC_DownloadItem($ugc, $id, $true)
                $p.Start = Get-Date; $p.Last = Get-Date; $p.Bytes = [uint64]0; $p.Result = -1; $p.Subbed = $false
                $pend[$p.Id] = $p
            }
            foreach ($q in $wait) { Write-Progress -Id $q.Bar -Activity $q.Name -Status "queued..." -PercentComplete 0 }
            [ModPresetSteam]::SteamAPI_RunCallbacks()
            Start-Sleep -Milliseconds 250
            foreach ($k in @($pend.Keys)) {
                $p = $pend[$k]; $id = [uint64]$k
                $st = [ModPresetSteam]::SteamAPI_ISteamUGC_GetItemState($ugc, $id)
                if ($st -band 1) { $p.Subbed = $true }
                [uint64]$got = 0; [uint64]$tot = 0
                [void][ModPresetSteam]::SteamAPI_ISteamUGC_GetItemDownloadInfo($ugc, $id, [ref]$got, [ref]$tot)
                if ($got -ne $p.Bytes) { $p.Bytes = $got; $p.Last = Get-Date }
                $now = Get-Date
                if (($st -band 1) -and ($st -band 4) -and -not ($st -band (8 + 16 + 32))) {
                    Write-Progress -Id $p.Bar -Activity $p.Name -Completed
                    Write-Host ("  Downloaded: {0}" -f $p.Name) -ForegroundColor Green
                    $done[$k] = $true; $pend.Remove($k); continue
                }
                $fail = $null
                if ($p.Result -eq -1 -and $p.Call -ne 0) { $p.Result = [ModPresetSteam]::SubscribeResult($utils, $p.Call) }
                if ($p.Result -eq 15) { $fail = "private or friends-only on the Workshop, you have no access" }
                elseif ($p.Result -eq 9) { $fail = "not found on the Workshop: removed, wrong id, or private/friends-only" }
                elseif ($p.Result -gt 1) { $fail = "Steam refused the subscription (Steam error $($p.Result))" }
                elseif (-not ($st -band 1) -and ($now - $p.Start).TotalSeconds -gt 60) {
                    $fail = if ($p.Call -eq 0) { "Steam would not start the request" }
                            elseif ($p.Result -eq -1) { "Steam never answered the request (offline, or Steam busy?)" }
                            else { "Steam said OK but the mod never showed up as subscribed" }
                }
                elseif (($now - $p.Last).TotalSeconds -gt 180) { $fail = "no download progress for 3 minutes" }
                if ($fail) {
                    Write-Progress -Id $p.Bar -Activity $p.Name -Completed
                    Write-Host ("  Failed: {0}: {1}" -f $p.Name, $fail) -ForegroundColor Red
                    $pend.Remove($k); continue
                }
                $pct = if ($tot -gt 0) { [int](100 * $got / $tot) } else { 0 }
                $status = if ($tot -gt 0) { "{0:N1} of {1:N1} MB" -f ($got / 1MB), ($tot / 1MB) } elseif ($st -band 1) { "waiting for Steam..." } else { "subscribing..." }
                Write-Progress -Id $p.Bar -Activity $p.Name -Status $status -PercentComplete $pct
            }
        }
        return $done
    }

    # ---------- OVERWRITE: save what is enabled now ----------
    if ($Action -eq "overwrite") {
        # Only save mods that can actually load (enabled AND subscribed / folder present)
        $ws = @(); $loc = @()
        foreach ($k in $curWs.Keys) {
            if (-not $curWs[$k]) { continue }
            if ($subscribed.ContainsKey($k)) { $ws += $k }
            else { Write-Host "Note: $k is ticked in the Mod Loader but not subscribed, not saved." -ForegroundColor Yellow }
        }
        foreach ($k in $curLocal.Keys) {
            if (-not $curLocal[$k]) { continue }
            if ($localModsDir -and (Test-Path -LiteralPath (Join-Path $localModsDir $k))) { $loc += $k }
            else { Write-Host "Note: local mod '$k' is ticked but its folder is gone, not saved." -ForegroundColor Yellow }
        }
        $presetFile = Join-Path $Here "$Name.cmd"
        $existed = Test-Path -LiteralPath $presetFile
        Write-Pack $presetFile $ws $loc
        Info ""
        Good ("{0} preset '{1}': {2} Workshop mods, {3} local mods." -f ($(if ($existed) {"SUCCESS: Overwrote"} else {"SUCCESS: Saved"})), $Name, $ws.Count, $loc.Count)
        foreach ($w in $ws) { Info ("  {0}  {1}" -f $w, (Get-Title $w)) }
        foreach ($l in $loc) { Info ("  local  {0}" -f $l) }
        Info ""
        Head "File: $presetFile"
        Info "Run that file and choose Use to load this pack. Send it to a friend as it is."
        exit 0
    }

    # ---------- USE: make the Mod Loader match the list at the end of this file ----------
    if ($Rip) { $pack = @{ Ws = @(); Local = @(); Bad = @() }; foreach ($i in $ripIds) { $pack.Ws += ,@($i, "") } }
    else { $pack = Read-Pack $ListFile }
    if (-not $Rip -and -not $pack.Ws.Count -and -not $pack.Local.Count) { Fail "This pack has no mods in it yet. Choose Overwrite first to save your ticked mods into it." }
    $errors = 0; $wantWs = @{}; $wantLocal = @{}
    foreach ($b in $pack.Bad) { Write-Host "ERROR: unreadable line in the mod list, skipped: $b" -ForegroundColor Red; $errors++ }
    # Item state flags (Steamworks EItemState): 1 subscribed, 4 installed, 8 needs update, 16 downloading, 32 download pending
    $missing = @()
    foreach ($w in $pack.Ws) {
        $id = $w[0]
        $st = [ModPresetSteam]::SteamAPI_ISteamUGC_GetItemState($ugc, [uint64]$id)
        if ($subscribed.ContainsKey($id) -and ($st -band 4)) { $wantWs[$id] = $true }
        else { $missing += ,@($id, $w[1], $false) }
    }

    # ---------- Dependencies (Steam "required items", which the Mod Loader loads automatically) ----------
    # Missing ones are offered for download too, but never ticked: the Mod Loader loads a dependency
    # right before the mod that needs it, whether it is ticked or not.
    $inPack = @{}; foreach ($w in $pack.Ws) { $inPack[$w[0]] = $w[1] }
    $seen = @{}; foreach ($k in $inPack.Keys) { $seen[$k] = $true }
    $queue = @($inPack.Keys); $depOk = $true; $round = 0
    while ($queue.Count -and $round -lt 6) {
        $round++; $next = @()
        for ($o = 0; $o -lt $queue.Count; $o += 50) {
            $chunk = [uint64[]]@($queue[$o..([Math]::Min($o + 49, $queue.Count - 1))])
            $r = [ModPresetSteam]::Dependencies($ugc, $utils, $chunk)
            if (-not $r.Count) { $depOk = $false; continue }
            $parent = $null
            foreach ($v in $r) {
                if ($v -eq 0) { $parent = $null; continue }
                if (-not $parent) { $parent = "$v"; continue }
                $d = "$v"
                if ($seen.ContainsKey($d)) { continue }
                $seen[$d] = $true; $next += $d
                $st = [ModPresetSteam]::SteamAPI_ISteamUGC_GetItemState($ugc, [uint64]$d)
                if (-not ($st -band 1) -or -not ($st -band 4)) {
                    $pname = if ($inPack.ContainsKey($parent) -and $inPack[$parent]) { $inPack[$parent] } else { $parent }
                    $missing += ,@($d, "dependency of $pname", $true)
                }
            }
        }
        $queue = $next
    }
    if (-not $depOk) { Write-Host "Note: could not ask Steam for dependencies of every mod; the Mod Loader will still try to get them when the game starts." -ForegroundColor Yellow }

    # ---------- Missing Workshop mods: offer to subscribe + download them ----------
    # Guardrails: an item is only ever downloaded if Steam's item details say it is a VTOL VR Mod
    # Loader item (app 3018410), public, unlisted or friends-only (Steam itself refuses friends-only
    # items of non-friends), not private, not banned; the user must answer Y; the titles
    # shown come from Steam, not from the pack; at most 100 per run; this file never unsubscribes
    # or deletes anything. If Steam's details can't be fetched, nothing is downloaded.
    if ($missing.Count) {
        Info ""
        Head "Mods missing from this PC (checking them on the Workshop):"
        foreach ($m in $missing) { Info ("  {0}  {1}" -f $m[0], $m[1]) }
        $allowed = @(); $gone = @()
        $details = Get-ItemDetails @($missing | ForEach-Object { $_[0] })
        foreach ($m in $missing) {
            $d = if ($details) { $details[$m[0]] } else { $null }
            $why = $null
            if (-not $details) { $why = "could not check it with Steam (offline?)" }
            elseif (-not $d -or $d.result -ne 1) { $why = "not found on the Workshop: removed, wrong id, private, or friends-only and you are not friends with its author"; if (-not $m[2]) { $gone += ,@($m[0], $m[1]) } }
            elseif ([string]$d.consumer_app_id -ne "$ModLoaderAppId") { $why = "not a VTOL VR Mod Loader item (it belongs to app $($d.consumer_app_id)), refused" }
            elseif ($d.banned -and "$($d.banned)" -ne "0") { $why = "banned on the Workshop, refused" }
            elseif ("$($d.visibility)" -notin @("0", "1", "3")) { $why = "private on the Workshop, only its author can download it" }
            if ($why) { Write-Host ("ERROR: {0}  {1}: {2}, skipped" -f $m[0], $m[1], $why) -ForegroundColor Red; $errors++ }
            else { $allowed += ,@($m[0], ($d.title -replace '[^\x20-\x7E]', ''), $m[2], $m[1]) }
        }
        if ($allowed.Count -gt 100) {
            foreach ($m in $allowed[100..($allowed.Count - 1)]) { Write-Host ("ERROR: more than 100 downloads in one run, skipped: {0}  {1}" -f $m[0], $m[1]) -ForegroundColor Red; $errors++ }
            $allowed = $allowed[0..99]
        }
        if ($allowed.Count) {
            Info ""
            Head ("Mods missing from this PC that can be downloaded ({0} of {1}):" -f $allowed.Count, $missing.Count)
            foreach ($m in $allowed) {
                $tag = if ($m[2]) { "  [$($m[3]), stays unticked]" } else { "" }
                Info ("  {0}  {1}{2}   https://steamcommunity.com/sharedfiles/filedetails/?id={0}" -f $m[0], $m[1], $tag)
            }
            $ans = if ($DryRun) { "n" } else { Read-Host ("Subscribe to and download these {0} mod(s) now? (Y/N)" -f $allowed.Count) }
            if ("$ans".Trim().ToLower().StartsWith("y") -and -not [ModPresetSteam]::Online()) {
                Write-Host "ERROR: Steam is in offline mode or not logged in, so nothing can be downloaded." -ForegroundColor Red
                Write-Host "       Go online in Steam (Steam menu > Go Online) and run this again, or subscribe with the links above." -ForegroundColor Red
                $ans = "n"
            }
            if ("$ans".Trim().ToLower().StartsWith("y")) {
                $ok = Get-WorkshopItems $allowed
                foreach ($m in $allowed) {
                    if ($ok.ContainsKey($m[0])) { $subscribed[$m[0]] = $true; if (-not $m[2]) { $wantWs[$m[0]] = $true } }
                    else { Write-Host ("ERROR: download failed, skipped: {0}  {1}" -f $m[0], $m[1]) -ForegroundColor Red; $errors++ }
                }
                if ($ok.Count -lt $allowed.Count) {
                    Note "Tip: if Steam keeps not answering, fully exit Steam (Steam menu > Exit), start it again, check"
                    Note "     Steam > Downloads for paused VTOL VR Mod Loader items, then run this pack again."
                }
            } else {
                foreach ($m in $allowed) { Write-Host ("ERROR: not on this PC, skipped: {0}  {1}" -f $m[0], $m[1]) -ForegroundColor Red; $errors++ }
            }
        }
    }
    foreach ($l in $pack.Local) {
        # a plain folder name only (no path, not "." or ".."), and it must exist in the Mods folder
        $plain = ($l -notmatch '[\\/:]' -and $l -notmatch '^\.+$')
        if ($plain -and $localModsDir -and (Test-Path -LiteralPath (Join-Path $localModsDir $l) -PathType Container)) { $wantLocal["$l"] = $true }
        else { Write-Host "ERROR: local mod folder not found, skipped: $l" -ForegroundColor Red; $errors++ }
    }

    # ---------- Workshop updates: is any installed mod of this pack (or its dependencies) outdated? ----------
    # Outdated = Steam flags it "needs update", or the Workshop's last update is newer than the copy on this PC.
    $check = @($seen.Keys | Where-Object { ([ModPresetSteam]::SteamAPI_ISteamUGC_GetItemState($ugc, [uint64]$_) -band 5) -eq 5 })
    if ($check.Count) {
        $info = Get-ItemDetails $check
        if (-not $info) { Note "Note: could not ask the Workshop for mod updates (offline?), skipped the update check." }
        else {
            $old = @()
            foreach ($id in $check) {
                $d = $info[$id]
                if (-not $d -or $d.result -ne 1 -or [string]$d.consumer_app_id -ne "$ModLoaderAppId") { continue }
                $st = [ModPresetSteam]::SteamAPI_ISteamUGC_GetItemState($ugc, [uint64]$id)
                $local = [ModPresetSteam]::Stamp($ugc, [uint64]$id)
                if (($st -band 8) -or ([uint64]$d.time_updated -gt [uint64]$local)) { $old += ,@($id, ($d.title -replace '[^\x20-\x7E]', ''), [uint64]$d.time_updated) }
            }
            if ($old.Count) {
                Info ""
                Head "Workshop updates available:"
                $epoch = [DateTime]'1970-01-01'
                foreach ($o in $old) { Info ("  {0}  {1}  (updated {2:yyyy-MM-dd})" -f $o[0], $o[1], $epoch.AddSeconds($o[2]).ToLocalTime()) }
                $ans = if ($DryRun) { "n" } else { Read-Host ("Update these {0} mod(s) now? (Y/N)" -f $old.Count) }
                if ("$ans".Trim().ToLower().StartsWith("y") -and -not [ModPresetSteam]::Online()) { Write-Host "ERROR: Steam is in offline mode or not logged in, so nothing can be updated now." -ForegroundColor Red }
                elseif ("$ans".Trim().ToLower().StartsWith("y")) { Update-WorkshopItems $old }
                else { Note "Not updated. Steam will update them on its own later." }
            } else { Good "All mods are up to date." }
        }
    }

    # ---------- Offer to remove mods that are not on the Workshop at all from this pack ----------
    # Only for your own pack (not a dropped file), only pack mods (not dependencies), only after Y.
    if ($gone.Count -and -not $Foreign -and -not $Rip -and -not $DryRun) {
        Info ""
        Head "These mods in '$Name' can't be found on the Steam Workshop:"
        foreach ($g in $gone) { Info ("  {0}  {1}" -f $g[0], $g[1]) }
        $ans = Read-Host ("Remove the {0} mod(s) above from this pack's list? (Y/N)" -f $gone.Count)
        if ("$ans".Trim().ToLower().StartsWith("y")) {
            $all = [IO.File]::ReadAllText($Self)
            $cut = $all.LastIndexOf("`n" + $ListMark)
            $drop = @{}; foreach ($g in $gone) { $drop[$g[0]] = $true }
            $keep = @($all.Substring($cut + 1) -split "`r?`n" | Where-Object { -not ($_ -match '^\s*(\d+)\b' -and $drop.ContainsKey($Matches[1])) })
            [IO.File]::WriteAllText($Self, $all.Substring(0, $cut + 1) + (($keep -join "`r`n").TrimEnd() + "`r`n"), (New-Object Text.ASCIIEncoding))
            Good ("SUCCESS: Removed {0} mod(s) from '{1}'." -f $gone.Count, $Name)
        }
    }

    # New state: every known mod off, then the preset's mods on
    $newWs = [ordered]@{}
    # Use: start from all off. Stack: start from what is ticked now.
    foreach ($k in $curWs.Keys) { $newWs[$k] = ($Action -eq "stack") -and $curWs[$k] }
    foreach ($k in $subscribed.Keys) { if (-not $newWs.Contains($k)) { $newWs[$k] = $false } }
    foreach ($k in $wantWs.Keys) { $newWs[$k] = $true }
    $newLocal = [ordered]@{}
    foreach ($k in $curLocal.Keys) { $newLocal[$k] = ($Action -eq "stack") -and $curLocal[$k] }
    if ($localModsDir -and (Test-Path $localModsDir)) {
        foreach ($d in Get-ChildItem $localModsDir -Directory) { if (-not $newLocal.Contains($d.Name)) { $newLocal[$d.Name] = $false } }
    }
    foreach ($k in $wantLocal.Keys) { $newLocal[$k] = $true }
    if ($Rip) {
        # Keep Mod Loader Queue Fix (Workshop or local copy) on, or the next lobby could not be grabbed.
        $keptQf = $false
        if ($curWs.Contains($QueueFixId) -and $curWs[$QueueFixId]) { $newWs[$QueueFixId] = $true; $keptQf = $true }
        foreach ($k in @($curLocal.Keys)) { if ($curLocal[$k] -and $k -match 'QueueFix') { $newLocal[$k] = $true; $keptQf = $true } }
        if (-not $keptQf) { Note "Note: Mod Loader Queue Fix is not enabled now, so the next lobby you click won't be saved. Enable it in the Mod Loader." }
    }

    $newText = [ordered]@{ WorkshopItems = $newWs; LocalItems = $newLocal } | ConvertTo-Json -Compress -Depth 5

    # What changes
    Info ""
    foreach ($k in $newWs.Keys) {
        $was = $curWs.Contains($k) -and $curWs[$k]
        if ($was -ne $newWs[$k]) { Info ("  {0}  {1}  {2}" -f ($(if ($newWs[$k]) {"ON "} else {"off"})), $k, (Get-Title $k)) }
    }
    foreach ($k in $newLocal.Keys) {
        $was = $curLocal.Contains($k) -and $curLocal[$k]
        if ($was -ne $newLocal[$k]) { Info ("  {0}  local  {1}" -f ($(if ($newLocal[$k]) {"ON "} else {"off"})), $k) }
    }
    $total = @($newWs.Values | Where-Object { $_ }).Count + @($newLocal.Values | Where-Object { $_ }).Count
    # Dependencies stay unticked but the Mod Loader loads them too: count them so the total isn't misleading.
    $depCount = @($seen.Keys | Where-Object { -not $inPack.ContainsKey($_) -and -not ($newWs.Contains($_) -and $newWs[$_]) }).Count
    $depText = if ($depCount) { " ticked + {0} dependenc{1} = {2} mods running" -f $depCount, $(if ($depCount -eq 1) { "y" } else { "ies" }), ($total + $depCount) }
               elseif (-not $depOk) { " (plus any dependencies the Mod Loader loads with them)" } else { "" }
    Note ("Preset '{0}': {1} Workshop + {2} local mods from the pack, {3} error(s). Mods enabled in total: {4}{5}." -f $Name, $wantWs.Count, $wantLocal.Count, $errors, $total, $depText)

    if ($DryRun) { Info "Dry run: nothing written."; Info $newText; exit 0 }

    if (-not [ModPresetSteam]::WriteText($rs, $CloudFile, $newText)) { Fail "Steam refused the write. Nothing changed." }
    $check = [ModPresetSteam]::ReadText($rs, $CloudFile)
    if ($check -ne $newText) { Fail "Read-back after the write did not match." }
    Info ""
    if ($Action -eq "stack") { Good "SUCCESS: Added '$Name' to the mods that were already enabled." }
    else { Good "SUCCESS: Mod Loader Load on Start now matches '$Name'." }

    # ---------- Optional: start VTOL VR with mods, the same way the Mod Loader's Play button does ----------
    # (steam -applaunch 667970 --doorstop-enabled true, plus the VR mode saved in the Mod Loader's settings)
    Info ""
    $go = Read-Host "Press Enter to close, or L + Enter to open the Mod Loader and launch VTOL VR with mods"
    if ("$go".Trim().ToLower().StartsWith("l")) {
        $vr = ""
        try { $sj = [ModPresetSteam]::ReadText($rs, "settings.json"); if ($sj) { $m = [regex]::Match($sj, '"VRMode"\s*:\s*(\d)'); if ($m.Success) { $vr = @{ "1" = " oculus"; "2" = " openxr" }[$m.Groups[1].Value] } } } catch { }
        $steamExe = $null
        try { $steamExe = (Get-Process -Name steam -ErrorAction Stop | Select-Object -First 1).MainModule.FileName } catch { }
        if (-not $steamExe -and $steamPath) { $steamExe = Join-Path $steamPath "steam.exe" }
        if (-not $steamExe -or -not (Test-Path -LiteralPath $steamExe)) { Fail "Could not find steam.exe. Start VTOL VR with the Mod Loader's Play button instead." }
        # Let go of Steam first, so Steam doesn't think the Mod Loader is already running
        [ModPresetSteam]::SteamAPI_Shutdown()
        Remove-Item Env:SteamAppId, Env:SteamGameId -ErrorAction SilentlyContinue
        Info "Opening the Mod Loader..."
        Start-Process "steam://rungameid/$ModLoaderAppId"
        Info "Launching VTOL VR with mods..."
        Start-Process -FilePath $steamExe -ArgumentList ("-applaunch 667970 --doorstop-enabled true" + $vr)
        Good "SUCCESS: VTOL VR is starting through Steam."
        Start-Sleep -Seconds 3
    }
    exit 3
}
finally {
    [ModPresetSteam]::SteamAPI_Shutdown()
}

# ===== MOD LIST ===== (empty: run Overwrite to fill it). One mod per line: Workshop id + title, or: local <folder>
<#
#>
