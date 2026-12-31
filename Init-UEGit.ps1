<#
.SYNOPSIS
    Sets up Git + Git LFS for an Unreal Engine project that is not yet under version control.

.DESCRIPTION
    Writes a correct .gitattributes and .gitignore, initialises the repo, enables LFS,
    and makes the rules-only first commit BEFORE any assets are staged.

    Safe to re-run: existing files are backed up, an existing repo is left alone.

.PARAMETER Path
    The UE project folder. Defaults to the current directory.

.PARAMETER RulesOnly
    Write .gitattributes and .gitignore, then stop. No git init, no commit.

.PARAMETER Force
    Overwrite existing .gitattributes / .gitignore (backups are still made).

.PARAMETER DryRun
    Preview only: run the checks, show what would be written, how big each folder
    is and whether Git would track it, and the free space. Nothing is written.

.EXAMPLE
    cd "D:\My UE Project"
    C:\Users\versluis\Scripts\Init-UEGit.ps1

.EXAMPLE
    C:\Users\versluis\Scripts\Init-UEGit.ps1 -Path "D:\My UE Project" -RulesOnly

.EXAMPLE
    C:\Users\versluis\Scripts\Init-UEGit.ps1 -DryRun
#>

[CmdletBinding()]
param(
    [string]$Path = (Get-Location).Path,
    [switch]$RulesOnly,
    [switch]$Force,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

# Windows PowerShell 5.1 turns a native command's stderr into a terminating
# error when $ErrorActionPreference is 'Stop'. Git writes perfectly normal
# messages to stderr, so every git call goes through this wrapper instead.
function Invoke-Git {
    param([Parameter(ValueFromRemainingArguments = $true)][string[]]$GitArgs)

    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = (& git @GitArgs 2>&1 | Out-String)
        return [pscustomobject]@{
            Code   = $LASTEXITCODE
            Output = $output.Trim()
            Ok     = ($LASTEXITCODE -eq 0)
        }
    }
    finally { $ErrorActionPreference = $previous }
}

function Write-Step  ($m) { Write-Host "  $m" }
function Write-Ok    ($m) { Write-Host "  [ok] $m"   -ForegroundColor Green }
function Write-Warn  ($m) { Write-Host "  [!]  $m"   -ForegroundColor Yellow }
function Write-Fail  ($m) { Write-Host "  [x]  $m"   -ForegroundColor Red }

Write-Host ""
Write-Host "Unreal Engine - Git + LFS setup" -ForegroundColor Cyan
Write-Host "-------------------------------"

# --- Validate the target ---------------------------------------------------

if (-not (Test-Path -LiteralPath $Path)) {
    Write-Fail "Folder not found: $Path"
    exit 1
}
$Path = (Resolve-Path -LiteralPath $Path).Path
Write-Step "Project folder : $Path"

$uproject = Get-ChildItem -LiteralPath $Path -Filter *.uproject -File -ErrorAction SilentlyContinue |
            Select-Object -First 1
if ($null -eq $uproject) {
    Write-Warn "No .uproject file here - is this really an Unreal project root?"
    $reply = Read-Host "  Continue anyway? (y/N)"
    if ($reply -ne 'y') { Write-Step "Aborted."; exit 0 }
} else {
    Write-Step "Project file   : $($uproject.Name)"
}

# --- Check prerequisites ---------------------------------------------------

$gitCmd = Get-Command git -ErrorAction SilentlyContinue
if ($null -eq $gitCmd) {
    Write-Fail "Git is not installed or not on PATH. Get it from https://git-scm.com/"
    exit 1
}

if (-not (Invoke-Git lfs version).Ok) {
    Write-Fail "Git LFS is not installed. Get it from https://git-lfs.com/"
    Write-Step "Without LFS, every .uasset would be committed as a raw binary."
    exit 1
}
Write-Ok "Git and Git LFS are both available"

# --- File contents ---------------------------------------------------------
# Single-quoted here-strings: nothing is interpolated, newlines are literal.

$gitattributes = @'
# Normalise line endings for text files
* text=auto

# The LFS rules spell out both cases, so .FBX and .Fbx match as well as .fbx.
# Git only ignores case where core.ignorecase is on, which is not everywhere.

# --- Unreal Engine binary assets (Git LFS) ---
*.[uU][aA][sS][sS][eE][tT] filter=lfs diff=lfs merge=lfs -text
*.[uU][mM][aA][pP]         filter=lfs diff=lfs merge=lfs -text
*.[uU][dD][kK]             filter=lfs diff=lfs merge=lfs -text
*.[uU][pP][kK]             filter=lfs diff=lfs merge=lfs -text

# --- Source art / meshes ---
*.[fF][bB][xX]             filter=lfs diff=lfs merge=lfs -text
*.[oO][bB][jJ]             filter=lfs diff=lfs merge=lfs -text
*.[bB][lL][eE][nN][dD]     filter=lfs diff=lfs merge=lfs -text
*.[pP][sS][dD]             filter=lfs diff=lfs merge=lfs -text

# --- Textures / images ---
*.[pP][nN][gG]             filter=lfs diff=lfs merge=lfs -text
*.[jJ][pP][gG]             filter=lfs diff=lfs merge=lfs -text
*.[jJ][pP][eE][gG]         filter=lfs diff=lfs merge=lfs -text
*.[tT][gG][aA]             filter=lfs diff=lfs merge=lfs -text
*.[bB][mM][pP]             filter=lfs diff=lfs merge=lfs -text
*.[tT][iI][fF]             filter=lfs diff=lfs merge=lfs -text
*.[tT][iI][fF][fF]         filter=lfs diff=lfs merge=lfs -text
*.[eE][xX][rR]             filter=lfs diff=lfs merge=lfs -text
*.[hH][dD][rR]             filter=lfs diff=lfs merge=lfs -text

# --- Audio / video ---
*.[wW][aA][vV]             filter=lfs diff=lfs merge=lfs -text
*.[mM][pP]3                filter=lfs diff=lfs merge=lfs -text
*.[oO][gG][gG]             filter=lfs diff=lfs merge=lfs -text
*.[aA][iI][fF]             filter=lfs diff=lfs merge=lfs -text
*.[aA][iI][fF][fF]         filter=lfs diff=lfs merge=lfs -text
*.[mM][pP]4                filter=lfs diff=lfs merge=lfs -text
*.[mM][oO][vV]             filter=lfs diff=lfs merge=lfs -text

# --- Archives / binaries ---
*.[zZ][iI][pP]             filter=lfs diff=lfs merge=lfs -text
*.7[zZ]                    filter=lfs diff=lfs merge=lfs -text
*.[dD][lL][lL]             filter=lfs diff=lfs merge=lfs -text
*.[lL][iI][bB]             filter=lfs diff=lfs merge=lfs -text
*.[pP][dD][bB]             filter=lfs diff=lfs merge=lfs -text
*.[dD][yY][lL][iI][bB]     filter=lfs diff=lfs merge=lfs -text
*.[sS][oO]                 filter=lfs diff=lfs merge=lfs -text

# --- Text files Unreal owns: keep them diffable ---
*.uproject text
*.uplugin  text
*.ini      text
*.cpp      text
*.h        text
*.cs       text
*.usf      text
*.ush      text
'@

$gitignore = @'
# --- Unreal Engine generated folders (regenerable, never commit) ---
Binaries/
Build/
DerivedDataCache/
Intermediate/
Saved/

# --- ...except plugin binaries: marketplace plugins ship precompiled DLLs that
# can't be rebuilt, so keep them to be able to revert an engine/plugin upgrade ---
!Plugins/*/Binaries/

# --- IDE / build system ---
.vs/
.vscode/
.idea/
*.sln
*.suo
*.sdf
*.opensdf
*.VC.db
*.VC.opendb
*.xcodeproj/
*.xcworkspace/
Makefile
CMakeLists.txt

# --- OS cruft ---
.DS_Store
Thumbs.db
desktop.ini

# --- Unreal crash / log leftovers ---
*.stackdump
'@

# --- Preflight checks ------------------------------------------------------
# The quick checks run every time. -DryRun adds a size scan, then stops
# before anything is written.

$existingIgnore  = Join-Path $Path '.gitignore'
$effectiveIgnore = if ((Test-Path -LiteralPath $existingIgnore) -and -not $Force) {
    [System.IO.File]::ReadAllText($existingIgnore)
} else { $gitignore }

function Get-CloudFolder {
    # A best guess from the folder names in the path, e.g. "WP Guru Dropbox"
    # or "OneDrive - Company".
    foreach ($part in ($Path -split '[\\/]')) {
        if ($part -like '*Dropbox*')              { return 'Dropbox' }
        if ($part -like 'OneDrive*')              { return 'OneDrive' }
        if ($part -eq 'iCloudDrive')              { return 'iCloud Drive' }
        if ($part -in 'Google Drive', 'My Drive') { return 'Google Drive' }
    }
}

function Test-DropboxIgnored {
    $gitDir = Join-Path $Path '.git'
    if (-not (Test-Path -LiteralPath $gitDir)) { return $false }
    try {
        $flag = Get-Content -LiteralPath $gitDir -Stream com.dropbox.ignored -ErrorAction Stop
        return ("$flag".Trim() -eq '1')
    }
    catch { return $false }
}

$cloud          = Get-CloudFolder
$dropboxCommand = "Set-Content -LiteralPath `"$(Join-Path $Path '.git')`" -Stream com.dropbox.ignored -Value 1"

Push-Location -LiteralPath $Path
try     { $isRepo = (Invoke-Git rev-parse --git-dir).Ok }
finally { Pop-Location }

Write-Host ""
Write-Host "Checking the project" -ForegroundColor Cyan
$issues = 0

# Folder names starting with ! or # need a backslash in .gitignore: a plain
# "!PLATES/" means "un-ignore PLATES/" and silently matches nothing.
$ignoreLines = @($effectiveIgnore -split "`r?`n" | ForEach-Object { $_.Trim() })
foreach ($d in @(Get-ChildItem -LiteralPath $Path -Directory -Force -ErrorAction SilentlyContinue |
                 Where-Object { $_.Name -match '^[!#]' })) {
    if ($ignoreLines -contains "\$($d.Name)/" -or $ignoreLines -contains "\$($d.Name)") { continue }
    Write-Warn "Folder '$($d.Name)' starts with '$($d.Name[0])' - to ignore it, write \$($d.Name)/ in .gitignore"
    $issues++
}
# Only flag lines that look like a single folder name ("!PLATES/"). A path with
# a slash inside, like "!Plugins/*/Binaries/", is a deliberate exception.
foreach ($line in @($effectiveIgnore -split "`r?`n" | Where-Object { $_ -match '^![^/]+/?$' })) {
    Write-Warn ".gitignore line '$line' UN-ignores a path - if it's a folder name, escape it as \$line"
    $issues++
}

if ($cloud -eq 'Dropbox') {
    if (Test-DropboxIgnored) { Write-Ok "Dropbox already ignores .git" }
    else {
        Write-Warn "Project is inside Dropbox: it would sync .git too (as big as the project) and can corrupt it"
        Write-Step "     After this script and before 'git add .', run:"
        Write-Step "     $dropboxCommand"
        $issues++
    }
}
elseif ($cloud) {
    Write-Warn "Project looks like it's inside $cloud, which has no simple way to exclude .git -"
    Write-Step "     consider moving it out of the synced folder, or pausing sync while using Git"
    $issues++
}

if ((Test-Path -LiteralPath (Join-Path $Path '.git')) -and -not $isRepo) {
    Write-Warn "A .git folder exists but isn't a working repository (a leftover?) - git init will reuse it"
    $issues++
}
if ($issues -eq 0) { Write-Ok "Nothing unusual found" }

# --- Dry run ---------------------------------------------------------------

if ($DryRun) {
    Write-Host ""
    Write-Host "Dry run - nothing will be written" -ForegroundColor Cyan

    foreach ($name in '.gitattributes', '.gitignore') {
        if (-not (Test-Path -LiteralPath (Join-Path $Path $name))) { Write-Step "Would write $name" }
        elseif ($Force) { Write-Step "Would replace $name (a backup is kept)" }
        else            { Write-Step "Would keep the existing $name" }
    }
    if ($RulesOnly)  { Write-Step "Would stop there (-RulesOnly) - no git init, no commit" }
    elseif ($isRepo) { Write-Step "Already a Git repository - its history would be left alone" }
    else             { Write-Step "Would run git init, enable LFS and commit only the two rule files" }

    Write-Host ""
    Write-Host "Folder sizes (this can take a minute on a big project)" -ForegroundColor Cyan

    # Only simple "Name/" lines are understood - enough to preview top-level folders.
    $ignoreNames = foreach ($line in ($effectiveIgnore -split "`r?`n")) {
        $l = $line.Trim()
        if ($l -eq '' -or $l -match '^[#!]') { continue }
        $l = $l.TrimStart('\').Trim('/')
        if ($l -notmatch '/') { $l }
    }

    $standard     = 'Content', 'Config', 'Source', 'Plugins', 'Platforms'
    $trackedBytes = 0L
    $onlineOnly   = 0
    $rows = foreach ($dir in @(Get-ChildItem -LiteralPath $Path -Directory -Force |
                               Where-Object { $_.Name -ne '.git' })) {
        $files   = @(Get-ChildItem -LiteralPath $dir.FullName -File -Recurse -Force -ErrorAction SilentlyContinue)
        $bytes   = [int64]($files | Measure-Object Length -Sum).Sum
        $ignored = @($ignoreNames | Where-Object { $dir.Name -like $_ }).Count -gt 0
        if (-not $ignored) {
            $trackedBytes += $bytes
            # Cloud placeholders: Offline, RecallOnOpen or RecallOnDataAccess
            $onlineOnly += @($files | Where-Object { ([int64]$_.Attributes -band 0x441000) -ne 0 }).Count
        }
        [pscustomobject]@{
            Folder = $dir.Name
            GB     = [math]::Round($bytes / 1GB, 2)
            Files  = $files.Count
            Git    = if ($ignored) { 'ignored' }
                     elseif ($bytes -ge 1GB -and $dir.Name -notin $standard) { 'TRACKED - check' }
                     else { 'tracked' }
        }
    }
    $trackedBytes += [int64](Get-ChildItem -LiteralPath $Path -File -Force | Measure-Object Length -Sum).Sum
    Write-Host ($rows | Sort-Object GB -Descending | Format-Table -AutoSize | Out-String).TrimEnd()
    Write-Host ""

    foreach ($r in @($rows | Where-Object { $_.Git -eq 'TRACKED - check' })) {
        Write-Warn "'$($r.Folder)' ($($r.GB) GB) would be tracked - if it's footage, renders or reference, add it to .gitignore"
    }
    if ($onlineOnly -gt 0) {
        Write-Warn "$onlineOnly file(s) are online-only cloud placeholders"
        Write-Step "     'git add .' can't read them while the sync app is quit, and downloads them one by one"
        Write-Step "     while it runs. Make the project available offline, let it finish syncing, then add."
    }

    try {
        $drive = New-Object System.IO.DriveInfo ([System.IO.Path]::GetPathRoot($Path))
        $free  = $drive.AvailableFreeSpace
        Write-Step ("Would be tracked: {0:N1} GB    Free on {1} {2:N1} GB" -f ($trackedBytes / 1GB), $drive.Name, ($free / 1GB))
        if ($free -lt $trackedBytes * 1.1) {
            Write-Fail ("Not enough room - the repo needs roughly another {0:N1} GB" -f ($trackedBytes / 1GB))
        } else {
            Write-Ok "Enough free space (the repo roughly doubles the tracked size)"
        }
    }
    catch { Write-Step "Couldn't read the free space for this drive." }

    Write-Host ""
    Write-Ok "Dry run complete - nothing was written."
    Write-Host ""
    exit 0
}

# --- Write the files -------------------------------------------------------

function Write-RuleFile {
    param([string]$Name, [string]$Content)

    $target = Join-Path $Path $Name

    if ((Test-Path -LiteralPath $target) -and -not $Force) {
        Write-Warn "$Name already exists - use -Force to replace it (a backup is kept)"
        return $false
    }

    if (Test-Path -LiteralPath $target) {
        $stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
        $backup = "$target.$stamp.bak"
        Copy-Item -LiteralPath $target -Destination $backup
        Write-Step "Backed up existing $Name -> $(Split-Path $backup -Leaf)"
    }

    # UTF8 without BOM, LF line endings - what Git expects.
    $lf = $Content -replace "`r`n", "`n"
    [System.IO.File]::WriteAllText($target, $lf, (New-Object System.Text.UTF8Encoding $false))

    $lines = ($lf -split "`n").Count
    Write-Ok "Wrote $Name ($lines lines)"
    return $true
}

Write-Host ""
Write-Host "Writing rule files" -ForegroundColor Cyan
$null = Write-RuleFile -Name '.gitattributes' -Content $gitattributes
$null = Write-RuleFile -Name '.gitignore'     -Content $gitignore

if ($RulesOnly) {
    Write-Host ""
    Write-Ok "Rules written. Skipping git init (-RulesOnly)."
    Write-Host ""
    exit 0
}

# --- Initialise the repository ---------------------------------------------

Write-Host ""
Write-Host "Setting up the repository" -ForegroundColor Cyan

Push-Location -LiteralPath $Path
try {
    if ((Invoke-Git rev-parse --git-dir).Ok) {
        Write-Warn "This folder is already a Git repository - leaving history alone"
        Write-Step "The rule files above are updated; commit them yourself when ready."
    }
    else {
        $r = Invoke-Git init --quiet
        if (-not $r.Ok) { throw "git init failed: $($r.Output)" }
        Write-Ok "Initialised empty repository"

        # A leftover .git/HEAD makes git init think it's re-initialising, so it
        # skips detecting a case-insensitive drive. Do that check here instead.
        if (-not (Invoke-Git config --local core.ignorecase).Ok -and
            (Test-Path -LiteralPath (Join-Path $Path '.git\CoNfIg'))) {
            $r = Invoke-Git config --local core.ignorecase true
            if (-not $r.Ok) { throw "git config failed: $($r.Output)" }
            Write-Ok "Set core.ignorecase (skipped by git init because of the leftover .git folder)"
        }

        $r = Invoke-Git lfs install --local
        if (-not $r.Ok) { throw "git lfs install failed: $($r.Output)" }
        Write-Ok "Enabled Git LFS for this repository"

        # The rules-only first commit. This is the important bit: LFS must be
        # active and the attributes committed BEFORE any asset is staged,
        # otherwise binaries are baked into history as raw blobs.
        $r = Invoke-Git add .gitattributes .gitignore
        if (-not $r.Ok) { throw "git add failed: $($r.Output)" }

        $r = Invoke-Git commit --quiet -m "Add Git LFS and ignore rules"
        if (-not $r.Ok) {
            throw "git commit failed - is user.name / user.email set?`n$($r.Output)"
        }
        Write-Ok "Committed the rules - assets are now safe to add"
    }

    # --- Verify, don't assume ----------------------------------------------

    Write-Host ""
    Write-Host "Verifying" -ForegroundColor Cyan

    $sampleMap = @{
        '.uasset' = 'lfs'
        '.umap'   = 'lfs'
        '.fbx'    = 'lfs'
    }
    $checked = 0
    foreach ($ext in $sampleMap.Keys) {
        $sample = Get-ChildItem -LiteralPath $Path -Filter "*$ext" -File -Recurse -ErrorAction SilentlyContinue |
                  Select-Object -First 1
        if ($null -eq $sample) { continue }

        $rel    = $sample.FullName.Substring($Path.Length).TrimStart('\', '/')
        $result = (Invoke-Git check-attr filter -- $rel).Output -replace '.*filter: ', ''

        if ($result -eq $sampleMap[$ext]) {
            Write-Ok "$ext files route to LFS"
        } else {
            Write-Fail "$ext files route to '$result' - expected 'lfs'"
        }
        $checked++
    }
    if ($checked -eq 0) { Write-Step "No sample assets found to verify against." }

    # check-attr works on names alone, so this file doesn't need to exist.
    $result = (Invoke-Git check-attr filter -- 'case-check.FBX').Output -replace '.*filter: ', ''
    if ($result -eq 'lfs') { Write-Ok "Capitalised extensions (.FBX) route to LFS too" }
    else { Write-Fail "Capitalised extensions (.FBX) route to '$result' - update .gitattributes before adding assets" }

    $ignored = @((Invoke-Git status --porcelain --ignored=matching).Output -split "`n" |
                 Where-Object { $_ -like '!!*' }).Count
    Write-Ok "$ignored path(s) correctly excluded by .gitignore"
}
finally {
    Pop-Location
}

# --- What to do next -------------------------------------------------------

Write-Host ""
Write-Host "Next steps" -ForegroundColor Cyan
if ($cloud -eq 'Dropbox' -and -not (Test-DropboxIgnored)) {
    Write-Step "0. Stop Dropbox syncing .git first:"
    Write-Step "   $dropboxCommand"
}
Write-Step "1. Stage the project:  git add ."
Write-Step "   Expect this to take a while - LFS copies every asset into .git/lfs."
Write-Step "2. Commit:             git commit -m `"Initial project import`""
Write-Host ""
Write-Step "Disk space: the repo roughly DOUBLES the project's size on disk,"
Write-Step "because every asset exists once in the working tree and once in .git."
Write-Host ""
Write-Step "Pushing to a remote later? Check the LFS quota first - GitHub's free"
Write-Step "tier is only 1 GB storage and 1 GB/month bandwidth."
Write-Host ""
