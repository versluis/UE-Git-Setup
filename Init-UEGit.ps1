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

.EXAMPLE
    cd "D:\My UE Project"
    C:\Users\versluis\Scripts\Init-UEGit.ps1

.EXAMPLE
    C:\Users\versluis\Scripts\Init-UEGit.ps1 -Path "D:\My UE Project" -RulesOnly
#>

[CmdletBinding()]
param(
    [string]$Path = (Get-Location).Path,
    [switch]$RulesOnly,
    [switch]$Force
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

# --- Unreal Engine binary assets (Git LFS) ---
*.uasset filter=lfs diff=lfs merge=lfs -text
*.umap   filter=lfs diff=lfs merge=lfs -text
*.udk    filter=lfs diff=lfs merge=lfs -text
*.upk    filter=lfs diff=lfs merge=lfs -text

# --- Source art / meshes ---
*.fbx    filter=lfs diff=lfs merge=lfs -text
*.obj    filter=lfs diff=lfs merge=lfs -text
*.blend  filter=lfs diff=lfs merge=lfs -text
*.psd    filter=lfs diff=lfs merge=lfs -text

# --- Textures / images ---
*.png    filter=lfs diff=lfs merge=lfs -text
*.jpg    filter=lfs diff=lfs merge=lfs -text
*.jpeg   filter=lfs diff=lfs merge=lfs -text
*.tga    filter=lfs diff=lfs merge=lfs -text
*.bmp    filter=lfs diff=lfs merge=lfs -text
*.tif    filter=lfs diff=lfs merge=lfs -text
*.tiff   filter=lfs diff=lfs merge=lfs -text
*.exr    filter=lfs diff=lfs merge=lfs -text
*.hdr    filter=lfs diff=lfs merge=lfs -text

# --- Audio / video ---
*.wav    filter=lfs diff=lfs merge=lfs -text
*.mp3    filter=lfs diff=lfs merge=lfs -text
*.ogg    filter=lfs diff=lfs merge=lfs -text
*.aif    filter=lfs diff=lfs merge=lfs -text
*.aiff   filter=lfs diff=lfs merge=lfs -text
*.mp4    filter=lfs diff=lfs merge=lfs -text
*.mov    filter=lfs diff=lfs merge=lfs -text

# --- Archives / binaries ---
*.zip    filter=lfs diff=lfs merge=lfs -text
*.7z     filter=lfs diff=lfs merge=lfs -text
*.dll    filter=lfs diff=lfs merge=lfs -text
*.lib    filter=lfs diff=lfs merge=lfs -text
*.pdb    filter=lfs diff=lfs merge=lfs -text
*.dylib  filter=lfs diff=lfs merge=lfs -text
*.so     filter=lfs diff=lfs merge=lfs -text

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
