# Releasing agyx

Maintainer notes. A release is one checked command: `scripts/release.sh VERSION`. It bumps the version itself.

## Version policy

0.x. Bump the patch number for fixes and the minor number for behaviour changes (a changed prompt, layout, or file the user can see).

## Steps

1. Write the release notes in `CHANGELOG.md` under `## Unreleased` at the top (or directly under `## VERSION`): a few short user-facing lines. They become the GitHub release notes. Commit on `main`.
2. Dry run, which bumps copies of the files in a temporary directory, runs every check (including the tests and shellcheck) against them and prints the commands without running them:

   ```sh
   scripts/release.sh --dry-run 0.1.3
   ```

3. For real (`--yes` skips the confirmation prompt, for runs without a terminal):

   ```sh
   scripts/release.sh 0.1.3
   ```

   It first bumps the version: renames `## Unreleased` in `CHANGELOG.md` to `## VERSION`, sets `AGYX_VERSION` in `runtime/sync.sh` and the `url` line of `Formula/agyx.rb` (`releases/download/vVERSION/agyx-VERSION.tar.gz`; the sha256 stays the placeholder, and the script writes the real one into the tap copy only), and commits the changed files as `VERSION` (nothing is committed when they already match). It then refuses unless: you are on `main` (a detached HEAD at the local or `origin` `main` commit, as in a worktree or a fresh clone, counts and is pushed to `main`); `VERSION` equals `AGYX_VERSION` and matches `releases/download/vVERSION/agyx-VERSION.tar.gz` in the formula url; `CHANGELOG.md` has a non-empty `## VERSION` section; the tag does not exist; the tap checkout (`AGYX_TAP_DIR`, default `../homebrew-tap`) exists; tests and shellcheck pass. It checks nothing else. It then asks `Release VERSION? [y/N]` (unless `--yes`), tags `vVERSION` (annotated), pushes `main` and the tag (retrying over HTTPS when SSH fails), builds `agyx-VERSION.tar.gz` via `git archive`, runs `gh release create vVERSION <tarball> --notes-file <that CHANGELOG.md section>`, downloads the uploaded release asset, writes the formula with the real sha256 into the tap, commits `agyx VERSION`, pushes, and runs `brew update --quiet` (output hidden) then `brew audit --strict --online iamdin/tap/agyx`. It never installs agyx on the machine.

Your own checklist, because the script does not check it: working tree clean and `main` pushed (the tag is made on your local `main`); commits use your noreply email (`git log --format='%h %ae %ce' vPREV..HEAD`); README and docs are up to date; the tap checkout is clean and current.

Set up yourself first: `gh auth login` with a token that may create releases on `iamdin/agyx` (the `repo` scope, or fine-grained Contents: write), push access to both `iamdin/agyx` and `iamdin/homebrew-tap`, and a clone of the tap next to the repo.

The script's own tests: `sh test/release.sh` (temporary repos, stubbed `gh`, `brew`, `curl`, no network). CI runs them with `test/run.sh` on macOS.

## Beta / pre-release builds

1. Write the notes under `## Unreleased` (or `## X.Y.Z-beta.N`) in `CHANGELOG.md` and commit on your branch (`main` or a feature branch). The script sets `AGYX_VERSION=X.Y.Z-beta.N` and leaves `Formula/agyx.rb` on the stable tag.
2. Dry run, then release:

   ```sh
   scripts/release.sh --dry-run 0.2.2-beta.1
   scripts/release.sh 0.2.2-beta.1
   ```

   It tags `vX.Y.Z-beta.N`, pushes that branch and tag, builds `agyx-X.Y.Z-beta.N.tar.gz` via `git archive`, creates a GitHub pre-release (`gh release create vX.Y.Z-beta.N <tarball> --prerelease --notes-file <its CHANGELOG.md section>`), downloads the uploaded release asset, writes `Formula/agyx-beta.rb` in the tap (leaving `Formula/agyx.rb` untouched), and audits `iamdin/tap/agyx-beta`.

## Verify on a second machine

```sh
brew update && brew upgrade iamdin/tap/agyx && agyx --version
```

## Roll back a bad release

Re-point the tap formula to the previous tag: restore its `url` and `sha256` from the tap history (`git revert` the `agyx VERSION` commit in the tap) and push, then `brew update && brew upgrade iamdin/tap/agyx` on the machines that took the bad version. Never delete or move a pushed tag; fix forward with a new patch version.
