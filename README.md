# UE Git Setup

One command to put an Unreal Engine project under version control — correctly, and in the order that matters.

```powershell
cd "D:\My UE Project"
.\Init-UEGit.ps1
```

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
2. Writes `.gitattributes` — LFS rules for `.uasset`, `.umap`, `.fbx`, textures, audio, archives
3. Writes `.gitignore` — excludes `Binaries/`, `Build/`, `DerivedDataCache/`, `Intermediate/`, `Saved/`, IDE files and OS cruft
4. Runs `git init` and `git lfs install --local`
5. Commits **only** those two files
6. Verifies: checks sample assets actually route to LFS, and counts what's excluded

After that, `git add .` is safe.

## Options

| Flag | Effect |
|---|---|
| `-Path <dir>` | Target a different folder (default: current directory) |
| `-RulesOnly` | Write the two rule files and stop — no `git init`, no commit |
| `-Force` | Overwrite existing rule files (timestamped `.bak` backups are kept) |

Re-running is safe. Existing rule files are left alone unless you pass `-Force`, and an
existing repository's history is never touched.

## Requirements

- Windows PowerShell 5.1 or PowerShell 7+
- [Git](https://git-scm.com/)
- [Git LFS](https://git-lfs.com/)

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

The two files are single-quoted here-strings near the top of the script. Edit them there
rather than editing the generated files — otherwise your changes vanish on the next project.

## Not yet done

- macOS / Linux equivalent
- Optional `-DryRun` to preview without writing

## Licence

MIT — see [LICENSE](LICENSE).
