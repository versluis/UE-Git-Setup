# UE Git Setup

One command to put an Unreal Engine project under version control — correctly, and in the order that matters.

```powershell
cd "D:\My UE Project"
.\Init-UEGit.ps1
```

On macOS or Linux:

```bash
cd "/Users/me/My UE Project"
/path/to/init-uegit.sh
```

Not sure yet? Add `-DryRun` (or `--dry-run`) to preview everything without writing a thing.

That's it. The script writes a correct `.gitattributes` and `.gitignore`, initialises the
repository, enables Git LFS, and makes a rules-only first commit. Then it verifies its own
work and tells you what to do next.

## Why this exists

Setting up Git for an Unreal project has one trap that is genuinely unrecoverable:

**Git LFS must be active, and `.gitattributes` committed, *before* the first asset is staged.**

Stage assets first and every `.uasset` is baked into history as a raw binary. A mid-sized
project becomes a repository tens of gigabytes larger than it should be, and the only cure
is rewriting history. This script exists so that ordering is never left to memory.

The second trap is quieter. Both `.gitattributes` and `.gitignore` are line-oriented: one
rule per line. Copy them from a web page and the line breaks can arrive in the wrong places —
long lines soft-wrap on screen, and the copy captures those wrap points as real newlines.
The result is still a *valid* file that matches nothing at all. It looks present and does
absolutely nothing, and you find out weeks later. Generating the files from a script
sidesteps the copy-paste entirely.

The manual version of this setup, with the reasoning behind each step, is written up here:
[Setting Up an Unreal Engine Project for Version Control (Git + LFS)](https://wpguru.co.uk/2026/08/unreal-engine-version-control-git-lfs/).
That article is what this script automates — including the note on Perforce, Diversion and
Epic's Lore for when a team gets involved.

## What it does

1. Checks Git and Git LFS are installed, and that you're in a UE project root
2. Checks for the quiet traps (see below): cloud-synced folders, folder names starting
   with `!` or `#`, and leftover `.git` folders
3. Writes `.gitattributes` — LFS rules for `.uasset`, `.umap`, `.fbx`, textures, audio, archives
4. Writes `.gitignore` — excludes `Binaries/`, `Build/`, `DerivedDataCache/`, `Intermediate/`, `Saved/`, IDE files and OS cruft,
   but keeps plugin binaries (`Plugins/*/Binaries/`, see below)
5. Runs `git init` and `git lfs install --local`
6. Commits **only** those two files
7. Verifies: checks sample assets actually route to LFS, and counts what's excluded

After that, `git add .` is safe.

## Options

| PowerShell | macOS / Linux | Effect |
|---|---|---|
| `-Path <dir>` | `--path <dir>` | Target a different folder (default: current directory) |
| `-RulesOnly` | `--rules-only` | Write the two rule files and stop — no `git init`, no commit |
| `-Force` | `--force` | Overwrite existing rule files (timestamped `.bak` backups are kept) |
| `-DryRun` | `--dry-run` | Preview only — see below. Nothing is written |

Re-running is safe. Existing rule files are left alone unless you pass `-Force`, and an
existing repository's history is never touched.

### Dry run

A dry run makes the same checks, says what it *would* write, then scans the project:

- each top-level folder's size, file count, and whether Git would track or ignore it
- large folders that would be tracked but aren't standard UE folders (plates, renders,
  reference footage...), so you can exclude them **before** they go into history
- on Windows, files that are online-only cloud placeholders. Make the project available
  offline and let it finish syncing before `git add .`: with the sync app quit (which you
  want for a big add), Git can't read placeholders at all and stops with
  `Function not implemented`
- the total that would be tracked against the free space on the drive

Big projects take a minute or so to scan.

## Requirements

- **Windows:** Windows PowerShell 5.1 or PowerShell 7+ (`Init-UEGit.ps1`)
- **macOS / Linux:** bash (`init-uegit.sh`). On Linux, the Dropbox tip uses the `attr` package
- [Git](https://git-scm.com/)
- [Git LFS](https://git-lfs.com/)

## Two quiet traps the script now checks for

**Projects inside Dropbox, OneDrive, iCloud or Google Drive.** The sync client will try to
upload `.git` too, which is as big as the project, and syncing a live repository is a
known way to corrupt it. Dropbox can be told to ignore a folder: the script prints the
exact command (`Set-Content ... -Stream com.dropbox.ignored` on Windows, `xattr` on macOS,
`attr` on Linux) to run before `git add .`. Your project files keep syncing as normal;
the history just stays on that machine. The other services have no simple per-folder
exclude, so the script suggests moving the project or pausing sync.

**Folder names that start with `!` or `#`.** In `.gitignore`, a line starting with `!`
means *un-ignore*, and one starting with `#` is a comment. So `!PLATES/` silently matches
nothing. Write `\!PLATES/` instead. To test any rule:
`git check-ignore -v -- "!PLATES/some/file.exr"` prints the matching rule, or nothing if
the file is still tracked.

## Why the LFS rules look like `*.[fF][bB][xX]`

Exporters don't agree on capitals: some write `.fbx`, others `.Fbx` or `.FBX`. Git only
treats those as the same where `core.ignorecase` is on. It's off on case-sensitive drives,
and it's also missing on Windows when `git init` runs over a leftover `.git` folder. A plain
`*.fbx` rule then skips the capitalised files, and they go into history as raw binaries.
So the rules spell out both cases, and the script turns the setting on if a leftover
`.git` folder made Git skip it.

**Already set up a project with an older version?** Run `git lfs fsck --pointers HEAD`. It lists
any files that should be in LFS but aren't.

## Why plugin binaries are kept

Most `Binaries/` folders are rebuilt by Unreal and don't belong in Git. Plugins are the
exception: marketplace and vendor plugins (Reallusion's, for example) ship precompiled DLLs
for one engine version, and there's usually no source to rebuild them from. If those were
ignored, reverting after an engine or plugin upgrade would restore the plugin's assets but
not its old DLLs, and Unreal would refuse to load it. So the `.gitignore` re-includes
`Plugins/*/Binaries/` (the DLLs go to LFS), which costs a few hundred MB on a typical project.
The project's own `Binaries/` and every plugin's `Intermediate/` folder stay excluded.

## Things worth knowing before you commit 90 GB

**Disk space.** The repository roughly doubles the project's size — every asset exists once
in the working tree and once in `.git/lfs`. Check you have room before `git add .`.

**Time.** Staging a large project takes a while; LFS is copying every asset. It will look
frozen. It isn't.

**Hosting.** If you plan to push, check the LFS quota first. GitHub's free tier allows 1 GB
of storage and 1 GB/month of bandwidth, which a real UE project will exhaust immediately.
Paid GitHub plans, self-hosting, and Azure DevOps (free unlimited LFS) are the usual answers.
None of this applies to a local-only repository.

**Keeping LFS anyway, even locally.** Without it, Git tries to delta-compress and zlib every
`.uasset`. They're already compressed, so you get no space saving and a very slow `git add`.

## Customising the rules

The two files are single-quoted here-strings near the top of `Init-UEGit.ps1`, and quoted
heredocs in `init-uegit.sh`. Edit them there rather than editing the generated files —
otherwise your changes vanish on the next project. Keep the two scripts' rules identical.

## Not yet done

- The macOS / Linux script has been tested under Git Bash on Windows, not yet on a real
  Mac or Linux machine

## Licence

MIT — see [LICENSE](LICENSE).
