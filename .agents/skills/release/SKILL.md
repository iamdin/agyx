---
name: release
description: Use when asked to release, publish or ship an agyx version, stable or beta.
---

# Release agyx

Details live in RELEASING.md; read it first. This is the agent checklist.

1. Ask the user before doing anything: stable or beta, and which version (patch for fixes, minor for behaviour changes; beta is `X.Y.Z-beta.N`). Do not guess.
2. Never touch the user's own checkout. Release from your own worktree or a fresh clone at `origin/main` (for a beta, from the branch being released). `scripts/release.sh` accepts a detached HEAD at the local or origin `main` commit and pushes it to `main`.
3. Check before running:
   - `CHANGELOG.md` has a filled `## Unreleased` section (the script renames it to `## VERSION`, sets `AGYX_VERSION` and the stable formula url, and commits the bump as `VERSION` itself; do not bump by hand).
   - The tap checkout (`AGYX_TAP_DIR`, usually `/Volumes/SSD/GitHub/iamdin/homebrew-tap`) is clean and current with its origin.
4. Run, from the repo root:

   ```sh
   AGYX_TAP_DIR=/Volumes/SSD/GitHub/iamdin/homebrew-tap scripts/release.sh --dry-run VERSION
   AGYX_TAP_DIR=/Volumes/SSD/GitHub/iamdin/homebrew-tap scripts/release.sh --yes VERSION
   ```

   If the dry run refuses, fix the failed check; do not work around it.
5. Verify afterwards: `gh release view vVERSION -R iamdin/agyx`, and in the tap `Formula/agyx.rb` (beta: `Formula/agyx-beta.rb`) the url points to `vVERSION/agyx-VERSION.tar.gz` with a real sha256. Report the release URL, the tap commit and the brew audit result.
6. Never force push, never delete or move a pushed tag. If a release is bad, fix forward with a new patch version (rollback steps are in RELEASING.md).
