#!/usr/bin/env bash
# init-uegit.sh - Git + Git LFS setup for an Unreal Engine project (macOS / Linux).
#
# The macOS / Linux twin of Init-UEGit.ps1: same rules, same order, same checks.
# Writes .gitattributes and .gitignore, initialises the repo, enables LFS, and
# makes the rules-only first commit BEFORE any assets are staged.
#
# Usage:
#   cd "/Users/me/My UE Project"
#   /path/to/init-uegit.sh [--path DIR] [--rules-only] [--force] [--dry-run]
#
#   --path DIR     The UE project folder (default: current directory)
#   --rules-only   Write the two rule files and stop - no git init, no commit
#   --force        Overwrite existing rule files (timestamped .bak backups are kept)
#   --dry-run      Preview only: checks, folder sizes, free space. Nothing is written.

set -eu

path="$PWD"
rules_only=0
force=0
dry_run=0

while [ $# -gt 0 ]; do
    case "$1" in
        --path)       [ $# -ge 2 ] || { echo "--path needs a folder" >&2; exit 1; }
                      path="$2"; shift 2 ;;
        --rules-only) rules_only=1; shift ;;
        --force)      force=1; shift ;;
        --dry-run)    dry_run=1; shift ;;
        -h|--help)    sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)            echo "Unknown option: $1 (try --help)" >&2; exit 1 ;;
    esac
done

if [ -t 1 ]; then
    c_cyan=$'\033[36m'; c_green=$'\033[32m'; c_yellow=$'\033[33m'; c_red=$'\033[31m'; c_off=$'\033[0m'
else
    c_cyan=''; c_green=''; c_yellow=''; c_red=''; c_off=''
fi

step()    { printf '  %s\n' "$*"; }
ok()      { printf '  %s[ok]%s %s\n' "$c_green" "$c_off" "$*"; }
warn()    { printf '  %s[!]%s  %s\n' "$c_yellow" "$c_off" "$*"; }
fail()    { printf '  %s[x]%s  %s\n' "$c_red" "$c_off" "$*"; }
section() { printf '\n%s%s%s\n' "$c_cyan" "$*" "$c_off"; }

printf '\n%sUnreal Engine - Git + LFS setup%s\n' "$c_cyan" "$c_off"
echo "-------------------------------"

# --- Validate the target ---------------------------------------------------

if [ ! -d "$path" ]; then
    fail "Folder not found: $path"
    exit 1
fi
path="$(cd "$path" && pwd)"
step "Project folder : $path"

uproject="$(find "$path" -maxdepth 1 -type f -name '*.uproject' | head -n 1)"
if [ -z "$uproject" ]; then
    warn "No .uproject file here - is this really an Unreal project root?"
    printf '  Continue anyway? (y/N) '
    read -r reply || reply=""
    [ "$reply" = "y" ] || { step "Aborted."; exit 0; }
else
    step "Project file   : $(basename "$uproject")"
fi

# --- Check prerequisites ---------------------------------------------------

if ! command -v git >/dev/null 2>&1; then
    fail "Git is not installed or not on PATH. Get it from https://git-scm.com/"
    exit 1
fi
if ! git lfs version >/dev/null 2>&1; then
    fail "Git LFS is not installed. Get it from https://git-lfs.com/"
    step "Without LFS, every .uasset would be committed as a raw binary."
    exit 1
fi
ok "Git and Git LFS are both available"

# --- File contents ---------------------------------------------------------
# Quoted heredocs: nothing is expanded. Keep these identical to Init-UEGit.ps1.

gitattributes="$(cat <<'EOF'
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
EOF
)"

gitignore="$(cat <<'EOF'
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
EOF
)"

# --- Preflight checks ------------------------------------------------------
# The quick checks run every time. --dry-run adds a size scan, then stops
# before anything is written.

if [ -f "$path/.gitignore" ] && [ "$force" -eq 0 ]; then
    effective_ignore="$(cat "$path/.gitignore")"
else
    effective_ignore="$gitignore"
fi

# A best guess from the path: ~/Dropbox, ~/Library/CloudStorage/OneDrive-...,
# iCloud's "Mobile Documents", Google Drive's "My Drive"...
cloud=""
case "$path" in
    *Dropbox*)                                    cloud="Dropbox" ;;
    *OneDrive*)                                   cloud="OneDrive" ;;
    *"/Library/Mobile Documents/"*|*iCloud*)      cloud="iCloud Drive" ;;
    *"Google Drive"*|*GoogleDrive*|*"My Drive"*)  cloud="Google Drive" ;;
esac

if [ "$(uname)" = "Darwin" ]; then
    dropbox_command="xattr -w com.dropbox.ignored 1 \"$path/.git\""
else
    dropbox_command="attr -s com.dropbox.ignored -V 1 \"$path/.git\""
fi

dropbox_ignored() {
    [ -d "$path/.git" ] || return 1
    if [ "$(uname)" = "Darwin" ]; then
        xattr -p com.dropbox.ignored "$path/.git" >/dev/null 2>&1
    else
        attr -q -g com.dropbox.ignored "$path/.git" >/dev/null 2>&1
    fi
}

is_repo=0
git -C "$path" rev-parse --git-dir >/dev/null 2>&1 && is_repo=1

section "Checking the project"
issues=0

# Folder names starting with ! or # need a backslash in .gitignore: a plain
# "!PLATES/" means "un-ignore PLATES/" and silently matches nothing.
for d in "$path"/'!'* "$path"/'#'*; do
    [ -d "$d" ] || continue
    n="$(basename "$d")"
    if printf '%s\n' "$effective_ignore" | grep -qxF -e "\\$n/" -e "\\$n"; then continue; fi
    warn "Folder '$n' starts with '${n:0:1}' - to ignore it, write \\$n/ in .gitignore"
    issues=$((issues + 1))
done
# Only flag lines that look like a single folder name ("!PLATES/"). A path with
# a slash inside, like "!Plugins/*/Binaries/", is a deliberate exception.
while IFS= read -r line; do
    case "$line" in
        '!'*/?*) ;;   # a slash with something after it: a path, not a folder name
        '!'*) warn ".gitignore line '$line' UN-ignores a path - if it's a folder name, escape it as \\$line"
              issues=$((issues + 1)) ;;
    esac
done <<EOF
$effective_ignore
EOF

if [ "$cloud" = "Dropbox" ]; then
    if dropbox_ignored; then
        ok "Dropbox already ignores .git"
    else
        warn "Project is inside Dropbox: it would sync .git too (as big as the project) and can corrupt it"
        step "     After this script and before 'git add .', run:"
        step "     $dropbox_command"
        issues=$((issues + 1))
    fi
elif [ -n "$cloud" ]; then
    warn "Project looks like it's inside $cloud, which has no simple way to exclude .git -"
    step "     consider moving it out of the synced folder, or pausing sync while using Git"
    issues=$((issues + 1))
fi

if [ -d "$path/.git" ] && [ "$is_repo" -eq 0 ]; then
    warn "A .git folder exists but isn't a working repository (a leftover?) - git init will reuse it"
    issues=$((issues + 1))
fi
[ "$issues" -gt 0 ] || ok "Nothing unusual found"

# --- Dry run ---------------------------------------------------------------

if [ "$dry_run" -eq 1 ]; then
    section "Dry run - nothing will be written"

    for name in .gitattributes .gitignore; do
        if [ ! -e "$path/$name" ]; then step "Would write $name"
        elif [ "$force" -eq 1 ];  then step "Would replace $name (a backup is kept)"
        else                           step "Would keep the existing $name"
        fi
    done
    if [ "$rules_only" -eq 1 ]; then step "Would stop there (--rules-only) - no git init, no commit"
    elif [ "$is_repo" -eq 1 ];  then step "Already a Git repository - its history would be left alone"
    else                             step "Would run git init, enable LFS and commit only the two rule files"
    fi

    section "Folder sizes (this can take a minute on a big project)"

    # Only simple "Name/" lines are understood - enough to preview top-level folders.
    ignore_names="$(printf '%s\n' "$effective_ignore" |
        sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' |
        grep -v -e '^$' -e '^#' -e '^!' |
        sed -e 's/^\\//' -e 's#^/##' -e 's#/$##' |
        grep -v '/' || true)"

    tracked_kb=0
    to_check=""
    for d in "$path"/* "$path"/.[!.]*; do
        [ -d "$d" ] || continue
        n="$(basename "$d")"
        [ "$n" = ".git" ] && continue

        kb="$(du -sk "$d" 2>/dev/null | awk '{print $1}')"
        kb="${kb:-0}"
        files="$(find "$d" -type f 2>/dev/null | wc -l | tr -d ' ')"

        state="tracked"
        while IFS= read -r pattern; do
            [ -n "$pattern" ] || continue
            # Unquoted on purpose: the .gitignore line is a glob.
            # shellcheck disable=SC2254
            case "$n" in $pattern) state="ignored"; break ;; esac
        done <<EOF
$ignore_names
EOF
        if [ "$state" = "tracked" ]; then
            tracked_kb=$((tracked_kb + kb))
            case "$n" in
                Content|Config|Source|Plugins|Platforms) ;;
                *) if [ "$kb" -ge 1048576 ]; then
                       state="TRACKED - check"
                       to_check="$to_check$n|$kb
"
                   fi ;;
            esac
        fi
        printf '  %-28s %9s GB %9s files   %s\n' "$n" \
            "$(awk -v k="$kb" 'BEGIN { printf "%.2f", k / 1048576 }')" "$files" "$state"
    done

    root_kb="$(find "$path" -maxdepth 1 -type f -exec du -sk {} + 2>/dev/null | awk '{ s += $1 } END { print s + 0 }')"
    tracked_kb=$((tracked_kb + root_kb))
    echo ""

    while IFS='|' read -r n kb; do
        [ -n "$n" ] || continue
        warn "'$n' ($(awk -v k="$kb" 'BEGIN { printf "%.2f", k / 1048576 }') GB) would be tracked - if it's footage, renders or reference, add it to .gitignore"
    done <<EOF
$to_check
EOF

    free_kb="$(df -Pk "$path" 2>/dev/null | awk 'NR == 2 { print $4 }')"
    if [ -n "$free_kb" ]; then
        step "$(awk -v t="$tracked_kb" -v f="$free_kb" \
            'BEGIN { printf "Would be tracked: %.1f GB    Free: %.1f GB", t / 1048576, f / 1048576 }')"
        if [ $((free_kb * 10)) -lt $((tracked_kb * 11)) ]; then
            fail "$(awk -v t="$tracked_kb" 'BEGIN { printf "Not enough room - the repo needs roughly another %.1f GB", t / 1048576 }')"
        else
            ok "Enough free space (the repo roughly doubles the tracked size)"
        fi
    else
        step "Couldn't read the free space for this drive."
    fi

    echo ""
    ok "Dry run complete - nothing was written."
    echo ""
    exit 0
fi

# --- Write the files -------------------------------------------------------

write_rule() {  # write_rule <name> <content>
    target="$path/$1"
    if [ -e "$target" ] && [ "$force" -eq 0 ]; then
        warn "$1 already exists - use --force to replace it (a backup is kept)"
        return 0
    fi
    if [ -e "$target" ]; then
        backup="$target.$(date +%Y%m%d-%H%M%S).bak"
        cp "$target" "$backup"
        step "Backed up existing $1 -> $(basename "$backup")"
    fi
    printf '%s\n' "$2" > "$target"
    ok "Wrote $1 ($(wc -l < "$target" | tr -d ' ') lines)"
}

section "Writing rule files"
write_rule .gitattributes "$gitattributes"
write_rule .gitignore "$gitignore"

if [ "$rules_only" -eq 1 ]; then
    echo ""
    ok "Rules written. Skipping git init (--rules-only)."
    echo ""
    exit 0
fi

# --- Initialise the repository ---------------------------------------------

section "Setting up the repository"
cd "$path"

if git rev-parse --git-dir >/dev/null 2>&1; then
    warn "This folder is already a Git repository - leaving history alone"
    step "The rule files above are updated; commit them yourself when ready."
else
    out="$(git init --quiet 2>&1)" || { fail "git init failed: $out"; exit 1; }
    ok "Initialised empty repository"

    # A leftover .git/HEAD makes git init think it's re-initialising, so it
    # skips detecting a case-insensitive drive. Do that check here instead.
    if ! git config --local core.ignorecase >/dev/null && [ -e .git/CoNfIg ]; then
        out="$(git config --local core.ignorecase true 2>&1)" || { fail "git config failed: $out"; exit 1; }
        ok "Set core.ignorecase (skipped by git init because of the leftover .git folder)"
    fi

    out="$(git lfs install --local 2>&1)" || { fail "git lfs install failed: $out"; exit 1; }
    ok "Enabled Git LFS for this repository"

    # The rules-only first commit. This is the important bit: LFS must be
    # active and the attributes committed BEFORE any asset is staged,
    # otherwise binaries are baked into history as raw blobs.
    out="$(git add .gitattributes .gitignore 2>&1)" || { fail "git add failed: $out"; exit 1; }

    if ! out="$(git commit --quiet -m "Add Git LFS and ignore rules" 2>&1)"; then
        fail "git commit failed - is user.name / user.email set?"
        printf '%s\n' "$out"
        exit 1
    fi
    ok "Committed the rules - assets are now safe to add"
fi

# --- Verify, don't assume --------------------------------------------------

section "Verifying"
checked=0
for ext in uasset umap fbx; do
    sample="$(find . -path ./.git -prune -o -type f -name "*.$ext" -print 2>/dev/null | head -n 1)"
    [ -n "$sample" ] || continue
    sample="${sample#./}"
    result="$(git check-attr filter -- "$sample" | sed 's/.*filter: //')"
    if [ "$result" = "lfs" ]; then
        ok ".$ext files route to LFS"
    else
        fail ".$ext files route to '$result' - expected 'lfs'"
    fi
    checked=$((checked + 1))
done
[ "$checked" -gt 0 ] || step "No sample assets found to verify against."

# check-attr works on names alone, so this file doesn't need to exist.
result="$(git check-attr filter -- case-check.FBX | sed 's/.*filter: //')"
if [ "$result" = "lfs" ]; then
    ok "Capitalised extensions (.FBX) route to LFS too"
else
    fail "Capitalised extensions (.FBX) route to '$result' - update .gitattributes before adding assets"
fi

ignored="$(git status --porcelain --ignored=matching | grep -c '^!!' || true)"
ok "$ignored path(s) correctly excluded by .gitignore"

# --- What to do next -------------------------------------------------------

section "Next steps"
if [ "$cloud" = "Dropbox" ] && ! dropbox_ignored; then
    step "0. Stop Dropbox syncing .git first:"
    step "   $dropbox_command"
fi
step "1. Stage the project:  git add ."
step "   Expect this to take a while - LFS copies every asset into .git/lfs."
step "2. Commit:             git commit -m \"Initial project import\""
echo ""
step "Disk space: the repo roughly DOUBLES the project's size on disk,"
step "because every asset exists once in the working tree and once in .git."
echo ""
step "Pushing to a remote later? Check the LFS quota first - GitHub's free"
step "tier is only 1 GB storage and 1 GB/month bandwidth."
echo ""
