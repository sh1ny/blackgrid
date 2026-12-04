# Map-art history purge plan

- Date: 2026-12-04
- Milestone: M12, maps on the player's PC (`openspec/roadmap.md`, "History purge")
- Exit criterion: "The art is gone from git history and the checks in the purge plan pass. (user)"
- Runs it: the owner. This document plans the purge; it does not run it. Nothing here has been rewritten or force-pushed.
- Companion files, in `docs/plans/2026-12-04-map-art-history-purge/`:
  - `paths-to-purge.txt`: the path rules, in the format `git filter-repo --paths-from-file` reads.
  - `art-blob-ids.txt`: the 1,325 blob IDs those rules match. The checks in section 6 use it.

Since #187 (`3fe368b9`), `main` and new releases carry no map art. Every older commit, every branch and all 11 release tags still do. The purge rewrites history so that no reachable commit contains a map tile, a map source SVG or a screenshot of map art. Everything else stays byte for byte.

The owner's answers to questions **Q1** to **Q9** are in section 8 and in the steps they affect.

## 1. What gets removed

### The rules

`paths-to-purge.txt` holds six regular expressions:

| Rule | What it holds |
|---|---|
| `^assets/maps/versions/<64 hex>/artwork/` | Prepared art in every pack generation: PNG tiles, source and compiler SVGs, `.vec` vectors |
| `^assets/maps/versions/<64 hex>/evidence/.+\.(svg\|png)$` | Source copies: the original map SVGs per map and the `tile-alpha/` transparent PNG witnesses |
| `^docs/screenshots/map\.png$` | README Map screenshot |
| `^docs/vision/mapscreen\.png$` | Vision Map screenshot |
| `^docs/qualification/m3/[^/]+\.png$` | The five M3 qualification captures (Interchange, Labs) |
| `^\.impeccable/review/current/(0[1-8]-map-…\|17-map-narrow-960)\.png$` | The nine Map captures from the design review |

The screenshot list matches the one #187 recorded in `openspec/changes/archive/2026-12-04-unbundle-map-art/evidence/art-inventory.md`.

### Counts, measured on 2026-12-04

Measured in a fresh `git clone --mirror` of `sh1ny/targrid`: 35 branches, 128 `refs/pull/*` refs, 11 tags, 1,382 commits, pack 81.67 MiB.

| | Count |
|---|---|
| Distinct paths matched, across all history | 11,172 |
| By rule: `artwork/` | 11,050 (10,066 `.png`, 656 `.svg`, 328 `.vec`) |
| By rule: `evidence/*.svg\|png` | 106 |
| By rule: `docs/` screenshots | 7 |
| By rule: `.impeccable/` captures | 9 |
| Pack generations that held art | 9 of the 10 in history (the current `6023bcbc…` never did) |
| Distinct blobs matched | 1,325 |
| Their total size | 61.6 MiB uncompressed, 55.5 MiB in the pack |
| Matched blobs also used at a path that stays | 0 |

Many paths repeat across generations with the same bytes, so 11,172 paths share 1,325 blobs.

### How the list was built

Re-run it in any fresh mirror clone (Git Bash; `PLAN` points at this folder in a checkout of `main`):

```bash
PLAN=/f/Dev/Dart/blackgrid/docs/plans/2026-12-04-map-art-history-purge
mkdir -p /f/Temp/targrid-purge && cd /f/Temp/targrid-purge
# A Windows checkout may store these lists with CRLF; strip it so regexes and IDs match.
tr -d '\r' < "$PLAN/paths-to-purge.txt" > /f/Temp/targrid-purge/paths-to-purge.txt
tr -d '\r' < "$PLAN/art-blob-ids.txt" > /f/Temp/targrid-purge/art-blob-ids.txt
git clone --mirror https://github.com/sh1ny/targrid.git measure.git
cd measure.git
sed -n 's/^regex://p' ../paths-to-purge.txt > ../purge.re
# Every (blob, path) pair in history.
git log --all --raw --no-abbrev --no-renames --format= \
  | awk '{print $4"\t"$6}' | grep -v '^0\{40\}' | sort -u > ../blob-path.tsv
cut -f2 ../blob-path.tsv | sort -u | grep -E -f ../purge.re > ../purge-paths.txt
awk -F'\t' 'NR==FNR{p[$0]=1;next} ($2 in p){print $1}' \
  ../purge-paths.txt ../blob-path.tsv | sort -u > ../purge-blobs.txt
wc -l ../purge-paths.txt ../purge-blobs.txt          # 11172, 1325
git rev-list --objects --all \
  | git cat-file --batch-check='%(objectname) %(objectsize) %(objectsize:disk)' \
  | awk 'NR==FNR{b[$1]=1;next} ($1 in b){s+=$2;d+=$3} END{printf "%.1f MiB, %.1f MiB on disk\n",s/1048576,d/1048576}' \
    ../purge-blobs.txt -
diff ../purge-blobs.txt ../art-blob-ids.txt && echo "blob list unchanged"
```

`git log --raw` misses blobs that only a merge resolution introduced. Against `git rev-list --objects --all`, the pair list missed three blobs, all text files (`map_scene_test.dart`, a spec and `architecture.md`). No art is lost that way, and check 1 in section 6 uses `rev-list`, which sees everything.

How the rules were checked:

- Every image or vector path in history outside `assets/maps/` was listed and sorted into removed or kept. A content scan of all 7,698 blobs found no PNG, JPEG, WebP or ZIP data under a non-image name. The only SVG data under other names is small synthetic icons inside tests and tools.
- The large JSON records (`docs/qualification/m0/provenance.json` and the intake reports) are metadata only and embed no image data.
- The dialog captures that stay were looked at and show no map art.

### What stays

- Each pack generation's non-art files, in every commit: `manifest.json`, `NOTICE.txt`, `runtime-png-pins.json`, `evidence/sources.json`, `calibration.json`, marker, metadata and quest JSON, and the `terms/` files. These are the pins and hashes the first-run download checks against.
- `assets/maps/active.json`, all code, tests and tools.
- Marker glyphs (`assets/map_markers/`), the app icon and logo, their design candidates, and `brand/specimen.png`.
- Art-free captures: Scanner, dialog and Settings captures in `.impeccable/review/current/` (09 to 16), `docs/screenshots/scanner.png`, `docs/vision/scanscreen.png`, the floor-rail capture and the first-run and Maps-progress crops in the OpenSpec evidence folders.
- Synthetic PNG decoder fixtures in `test/fixtures/maps/runtime_artwork/`.
- Commit messages, authors, dates and the commit graph. Commits that only added art become empty but stay (see `--prune-empty never` below), so commit counts per ref don't change.

## 2. Tool and commands

Use `git filter-repo` 2.47 or later. It is already installed on this machine: `F:\scoop\apps\python\current\Scripts\git-filter-repo`, version 2.47.0 (the pip package `git_filter_repo-2.47.0`). On another Windows machine, install it with `pip install git-filter-repo` or `scoop install git-filter-repo`, then check with `git filter-repo --version`.

Run everything in Git Bash, in a new folder such as `F:\Temp\targrid-purge`. Never run it in `F:\Dev\Dart\blackgrid` or any Orca worktree. filter-repo refuses a clone that isn't fresh, which protects working checkouts.

```bash
mkdir -p /f/Temp/targrid-purge && cd /f/Temp/targrid-purge
PLAN=/f/Dev/Dart/blackgrid/docs/plans/2026-12-04-map-art-history-purge   # a main checkout that contains this plan
# A Windows checkout may store these lists with CRLF; strip it so regexes and IDs match.
tr -d '\r' < "$PLAN/paths-to-purge.txt" > /f/Temp/targrid-purge/paths-to-purge.txt
tr -d '\r' < "$PLAN/art-blob-ids.txt" > /f/Temp/targrid-purge/art-blob-ids.txt
git clone --mirror https://github.com/sh1ny/targrid.git targrid.git
cd targrid.git
git count-objects -vH > ../size-before.txt
# Snapshot each tag's tree without the purged paths, for check 3 in section 6.
sed -n 's/^regex://p' ../paths-to-purge.txt > ../purge.re
# Same rules, anchored after the tab that precedes each path in the ls-tree lines below.
sed 's/^\^/\t/' ../purge.re > ../purge-tab.re
mkdir -p ../trees
for t in $(git tag); do
  git ls-tree -r --format='%(objectmode) %(objectname)%x09%(path)' "$t^{commit}" \
    | grep -v -E -f ../purge-tab.re > "../trees/$t.before"
  git rev-list --count "$t" > "../trees/$t.count-before"
done
git filter-repo --sensitive-data-removal \
  --invert-paths --paths-from-file ../paths-to-purge.txt \
  --prune-empty never --prune-degenerate never
```

- `--sensitive-data-removal` is the mode GitHub's guide asks for. It writes `filter-repo/changed-refs` inside the Git directory (in this bare mirror, `targrid.git/filter-repo/changed-refs`; `git rev-parse --git-path filter-repo/changed-refs` prints it) and prints a "First Changed Commit(s)" note, which a GitHub Support request needs (section 4).
- `--prune-empty never` and `--prune-degenerate never` keep every commit, so the section 6 checks can compare commit counts and trees exactly. The owner chose to keep the art-only commits as empty commits (Q1).
- The rewrite also rewrites abbreviated commit IDs inside commit messages. Commit IDs written in files (ADRs, evidence, the CHANGELOG) are not rewritten and will point at commits that no longer exist. That is expected.
- 128 squash-merge commits signed by GitHub lose their signatures, so they no longer show "Verified". The 11 tags are annotated but unsigned, and keep their tagger and message.

Before pushing, run the section 6 checks inside this clone, then push:

```bash
git remote get-url origin || git remote add origin https://github.com/sh1ny/targrid.git
git push --force --mirror origin
```

The push fails for every `refs/pull/*` ref, because GitHub makes them read-only. That is expected; section 4 explains what it means.

## 3. Backup first

Take the backup from a fresh mirror clone, so it holds every branch, every tag and all 128 PR heads:

```bash
cd /f/Temp/targrid-purge
git clone --mirror https://github.com/sh1ny/targrid.git backup.git
git -C backup.git bundle create ../targrid-pre-purge-2026-12-04.bundle --all
git -C backup.git bundle verify ../targrid-pre-purge-2026-12-04.bundle
sha256sum targrid-pre-purge-2026-12-04.bundle > targrid-pre-purge-2026-12-04.bundle.sha256
git -C backup.git for-each-ref --format='%(objectname) %(refname)' > refs-before.txt
```

Also download the release assets into the backup folder, because the owner deletes them from GitHub later (section 4):

```bash
for t in v0.6.0-beta.1 v0.6.0 v0.7.0 v0.8.0 v0.8.5 v0.9.0 v0.10.0 v0.11.0; do
  gh release download "$t" -R sh1ny/targrid -D "/e/Backups/targrid/release-assets/$t"
done
```

Copy the bundle, its `.sha256` and `refs-before.txt` to `E:\Backups\targrid`, on the local HDD (Q2). The patches from section 5 and the release assets are already there. The bundle contains the art, so keep the folder private.

Verify the backup before going further:

```bash
sha256sum -c targrid-pre-purge-2026-12-04.bundle.sha256
git clone --mirror targrid-pre-purge-2026-12-04.bundle restore-test.git
git -C restore-test.git for-each-ref --format='%(objectname) %(refname)' | diff - refs-before.txt && echo "backup complete"
git -C restore-test.git fsck --full
```

To restore GitHub from the backup:

```bash
git clone --mirror targrid-pre-purge-2026-12-04.bundle restore.git
cd restore.git
git remote set-url origin https://github.com/sh1ny/targrid.git
git push --force --mirror origin    # refs/pull/* fail again; GitHub never changed them
```

Restoring brings the art back, so it is only for a purge that went wrong.

## 4. GitHub side

Measured with KintsugiBot's read access on 2026-12-04:

- **Open PRs: none.** Keep it that way until the push is done (section 7).
- **Forks: none.** If one appears before the purge, its owner gets the section 5 note. GitHub can't purge a fork.
- **Branch protection and rulesets:** the API showed no ruleset and no protection on `main`. KintsugiBot isn't an admin, so it may not see them. The owner checks Settings → Rules and Settings → Branches, lifts anything that blocks force pushes to branches or tags before the push, and restores it after (Q3).
- **Workflows:** pushing tags starts `release.yml` for each `v*` tag. Its preflight refuses tags that already have a release, so nothing would publish, but it makes 11 failed runs. Pause it first and restore it after:

  ```bash
  gh workflow disable release.yml -R sh1ny/targrid
  # ... push ...
  gh workflow enable release.yml -R sh1ny/targrid
  ```

  The push to `main` starts `ci.yml` on the new `main`. That run is one of the checks in section 6.

**Tags and releases.** All 11 tags (`v0.1.0`, `v0.4.0`, `v0.5.0`, `v0.6.0-beta.1`, `v0.6.0`, `v0.7.0`, `v0.8.0`, `v0.8.5`, `v0.9.0`, `v0.10.0`, `v0.11.0`) point at commits from before #187, so every tag is rewritten. The force push moves each tag name to its new commit. For the 8 GitHub Releases:

- The release stays published and attached to the tag name. Its title, notes and uploaded assets don't change.
- "Source code (zip/tar.gz)" is generated from the tag, so it comes from the new commit and holds no art. Its bytes differ from before.
- The notes link PR numbers (`#156`), which still work. Links to old commit IDs, in notes, the CHANGELOG or anywhere else, stop resolving once GitHub cleans up (see below).
- **The uploaded assets still contain the art.** Each `*-windows-x64.zip` and `*-setup.exe` for v0.6.0-beta.1 through v0.11.0 bundles the map pack. A git purge does not touch them. Once the next release, built after #187, ships, the owner deletes the zip and setup.exe assets of v0.6.0-beta.1 through v0.11.0 and keeps the release notes (Q4). Copies are in `E:\Backups\targrid\release-assets` (section 3). After that, nobody can download those old versions from GitHub.

**What a purge doesn't remove.** GitHub's guide to removing data from a repository says old commits stay reachable after a rewrite and force push:

- The `refs/pull/*` refs for all 128 PRs are read-only and keep pointing at the old commits. Old commits stay visible through those PRs' Commits and Files tabs and through direct `/commit/<old id>` URLs ("cached views").
- Clones and forks keep the old history. GitHub can't reach them; only their owners can.
- GitHub Support removes cached views and old PR references only for sensitive data, and the guide says they act only where "the risk can't be mitigated by rotating affected credentials". Map art under a missing redistribution right isn't a credential, so Support may decline. A request needs the owner and repository name, the number of affected PRs (inside `targrid.git`: `grep -c '^refs/pull/.*/head$' "$(git rev-parse --git-path filter-repo/changed-refs)"`), the "First Changed Commit(s)" from the filter-repo output, and the type of data and why it must go.

The owner decided that clean branches and tags are enough (Q5). There is no GitHub Support request and no recreated repository, so the old PR refs and cached views stay.

## 5. Note for existing clones and forks

Post this as a pinned issue or a discussion when the push is done, and link it from the next release notes:

> **Targrid's git history was rewritten on <date>.** We removed map artwork and screenshots of it from every commit, branch and tag. Commit IDs changed; no code changed. If you have a clone or fork, don't pull or push from it, because that would bring the old history back. Delete it and clone again: `git clone https://github.com/sh1ny/targrid.git`. If you have local work, save it as a patch first (`git format-patch origin/main`) and apply it to the fresh clone. Release tags keep their names and point at the rewritten commits. Old commit links may stop working.

On this machine, `git worktree list` on 2026-12-04 shows the main checkout and five Orca worktrees:

```text
F:/Dev/Dart/blackgrid                                    7b27fabb [main]
F:/Dev/Orca/Workspace/blackgrid/add-runtime-map-art      fc776ace [feat/add-runtime-map-art]
F:/Dev/Orca/Workspace/blackgrid/harden-catalog-download  e67cba4d [feat/harden-catalog-download]
F:/Dev/Orca/Workspace/blackgrid/map-art-purge-plan       3fe368b9 [docs/map-art-purge-plan]
F:/Dev/Orca/Workspace/blackgrid/release-0-11-0           0f06c019 [release/v0.11.0]
F:/Dev/Orca/Workspace/blackgrid/unbundle-map-art         11772946 [feat/unbundle-map-art]
```

They share one object store, which also holds refs that only local tools use (`refs/t3/*` checkpoints, `refs/orca/*`, a `backup/` branch). Any of those refs keeps the old art reachable on this PC. Items 1 and 2 come before the backup; items 3 and 4 come after the push.

1. Make sure nothing local is unpushed. On 2026-12-04, four local branches had commits that aren't on GitHub: `backup/main-before-fir-cleanup-fa3eaf2` (1), `bugfix/keep-panel-labels-on-one-line` (6), `docs/contributor-files` (3) and `test/m0-reference-qualification` (2). Export all four as patches into the backup folder before the backup in section 3 (Q6):

   ```bash
   cd /f/Dev/Dart/blackgrid
   for b in backup/main-before-fir-cleanup-fa3eaf2 bugfix/keep-panel-labels-on-one-line docs/contributor-files test/m0-reference-qualification; do
     git format-patch "$b" --not --remotes=origin -o "/e/Backups/targrid/patches/$b"
   done
   ```
2. Close the Orca worktrees (`orca` or `git worktree remove <path>`) before the backup, as the freeze in section 7 requires. Their branches are merged.
3. Rename `F:\Dev\Dart\blackgrid` to `F:\Dev\Dart\blackgrid-pre-purge`, clone fresh into `F:\Dev\Dart\blackgrid`, and re-apply any saved patches.
4. Once the section 6 checks pass, delete `blackgrid-pre-purge` and `F:\Temp\targrid-purge`. The bundle from section 3 is the only copy of the old history to keep.

The re-clone drops the local `refs/t3/*` and `refs/orca/*` refs (Q7).

## 6. Checks that prove it worked

Section 2 records each tag's tree in `../trees/` before the rewrite. Check 3 is only valid if that snapshot was taken before `git filter-repo` ran.

After filter-repo, and before pushing, inside `targrid.git`. filter-repo also rewrote the local copies of the `refs/pull/*` refs, so these checks cover every ref:

```bash
# 1. No art path in any reachable tree, merges included (expect no output).
git rev-list --objects --all | cut -s -d' ' -f2- | grep -E -f ../purge.re | sort -u
# 2. No listed art blob reachable under any name (expect 0). The list misses
#    blobs that only a merge resolution added; check 1 covers those by path.
git rev-list --objects --all | cut -d' ' -f1 | grep -c -x -F -f ../art-blob-ids.txt
# 3. Every tag keeps every other file byte for byte, and the same number of commits.
for t in $(git tag); do
  git ls-tree -r --format='%(objectmode) %(objectname)%x09%(path)' "$t^{commit}" | diff -q - "../trees/$t.before" >/dev/null \
    && [ "$(git rev-list --count "$t")" = "$(cat "../trees/$t.count-before")" ] \
    && echo "ok $t" || echo "FAIL $t"
done
# 4. Size before and after.
git count-objects -vH > ../size-after.txt; diff ../size-before.txt ../size-after.txt
git fsck --full
```

The pack is 81.67 MiB before. Removing 55.5 MiB of packed art should leave about 25 to 30 MiB. Record the measured value in the M12 close.

After the push:

5. **Branches and tags on GitHub.** Fetch only branches and tags into a new empty repository, then repeat checks 1, 2 and 4 there, writing check 4 to `../size-github.txt` so the local `size-after.txt` stays the number recorded for the M12 close. A `--mirror` clone would also fetch the 128 `refs/pull/*` refs, which still hold the old commits (section 4), so checks 1 and 2 would fail even after a correct purge.

   ```bash
   cd /f/Temp/targrid-purge
   git init --bare verify.git && cd verify.git
   git fetch https://github.com/sh1ny/targrid.git '+refs/heads/*:refs/heads/*' '+refs/tags/*:refs/tags/*'
   ```

   GitHub's repository size on the repo page or `gh api repos/sh1ny/targrid --jq .size` (81,107 KB before) updates only after GitHub's own cleanup, so it may lag.
   - **All refs, for information only.** Checks 1 and 2 on a fresh `git clone --mirror` fail while GitHub keeps the old PR refs, and old PR pages still show the art. Per Q5 this is not an exit gate.
6. **Main CI.** The push to `main` starts `ci.yml`, which builds the Release bundle, runs `bundle:check` and `maps:check` from the pinned source cache, and runs the tests. It must pass. Recent runs on `main` took about 55 minutes.
7. **Release tags.** No tag can rebuild as it was. All 11 tags predate #187, so their `pubspec.yaml` lists `artwork/` folders as Flutter assets, and with those folders gone `flutter build` stops. Check 3 is the real guarantee: each rewritten tag holds exactly the files it had, minus the art. No other byte changed, so every tag still builds the same as before except for the map art it used to bundle. Per Q8, "release tags still build" means check 3 passes and `main` CI is green.
8. **First-run download.** The download fetches pinned files from tarkov.dev and tarkov.dev's own repositories on GitHub, not from this repository, so the purge can't break it. Confirm it anyway: with the game closed and a clean profile, build `main` after the purge, run first run, download maps, and check that all 13 maps draw. This is the owner's check, like the other M12 clean-profile check, and can be done in the same sitting.

## 7. Timing and freeze

Rough times on this PC, measured or estimated from the 82 MiB mirror:

| Step | Time |
|---|---|
| Backup clone, bundle, verify, restore test | 5 to 10 min |
| Release asset download (16 files, about 1.1 GiB) | 5 to 15 min |
| Purge clone, filter-repo, checks 1 to 4 | 5 to 10 min |
| GitHub settings, push, re-enable | 10 min |
| Fresh-clone check, local re-clone | 10 min |
| `main` CI | about 55 min, unattended |
| First-run check | 10 min |

About an hour of hands-on work and an hour of waiting.

Freeze from the backup to the end of the local re-clone:

- No open PRs, and none opened. A PR opened from an old branch would bring the old commits back.
- No Orca workers, Codex or other agents running on this repository. Close their worktrees first (section 5).
- No scheduled or automatic jobs that push. Ormy pauses the "blackgrid deps" and "Dependency updates: weekly sweep" automations for the freeze and turns them back on afterwards (Q9).
- No releases and no tag pushes besides the purge push.
- After the freeze, every agent and machine works from a fresh clone.

## 8. Owner decisions (2026-12-04)

- **Q1**: keep art-only commits as empty commits (`--prune-empty never`, the plan's default).
- **Q2**: the backup bundle and release-asset copies go to `E:\Backups\targrid`, on the local HDD.
- **Q3**: the owner lifts any branch protection or rulesets before the force push and restores them after. KintsugiBot can't see them.
- **Q4**: once the next release, built after #187, ships, delete the zip and setup.exe assets of v0.6.0-beta.1 through v0.11.0 and keep the release notes. Download copies to the backup folder first.
- **Q5**: done means branches and tags are clean. No GitHub Support request and no recreated repository. The PR-refs check is for information only, not an exit gate.
- **Q6**: export all four local branches with unpushed commits as patches (`git format-patch`) into the backup folder before the backup.
- **Q7**: the re-clone drops the local `refs/t3/*` and `refs/orca/*` refs.
- **Q8**: "release tags still build" means each rewritten tag holds the same files minus the art (check 3), plus a green `main` CI.
- **Q9**: Ormy pauses the "blackgrid deps" and "Dependency updates: weekly sweep" automations for the freeze and turns them back on afterwards.
