# Changelog

## Unreleased

- `agyx --help` and the help of every command are easier to read, and wrong usage prints a short error with a hint instead of the whole help.
- Shorter README with only the install and usage steps.

## 0.2.9

- Only a fixed list of entries (conversations, history, skills, `media_cas`, `scratch`, `keybindings.json`, `themes`, and agy's shared support directories) is linked from `~/.gemini/antigravity-cli`; everything else stays private to its profile so new agy files never cross accounts.
- Support agy 1.6.5 unified logins (`antigravity-oauth-token-unified`) across `profile` commands and `agyx doctor`.
- `agyx doctor` accepts a `skills` link through `~/.gemini/config/skills`, names the exact file for bad token links, and `profile login` warns on keychain fallback even without an email address.
- After upgrading, launch each profile once to detach old shared links. If a profile only had a new-style login that was shared under 0.2.8, sign it in again with `agyx profile login`.
- MCP servers that use OAuth sign-in now keep credentials per profile and need a new sign-in in each profile.
- Do not downgrade to 0.2.8 with agy 1.6.5 or newer: 0.2.8 would share the unified login across all profiles again.

## 0.2.8

- `agyx --version` also prints the command that upgrades agyx the way it was installed (Homebrew or `install.sh`).
- README uses the full Homebrew name `iamdin/tap/agyx`, since plain `agyx` can pick an unrelated cask.

## 0.2.7

- `-P NAME` is a short alias for `--profile NAME`.

## 0.2.6

- `agyx profile login` now runs agy's own `agy login` inside the profile instead of the full agy app.
- agy 1.5.28 or newer is required; `agyx doctor` warns when the installed agy is older.
- `agyx doctor` prints one line when healthy and lists only problems, each with the command that fixes it.
- `agyx --help` is shorter; details moved to each command's `--help`.

## 0.2.5

- Each profile keeps its own agy installation ID; old shared links are detached automatically.
- Homebrew and `install.sh` install from the release tarball; `install.sh` defaults to the latest release.
- Refreshed README.

## 0.2.4

- Profiles force agy's file token storage with `AGY_CLI_FORCE_FILE_TOKEN_STORAGE=1` (agy 1.5.16 or newer).
- agy's own auto-update is no longer turned off on launch.
- Storage flags agyx manages are rejected in every spelling.

## 0.2.3

- Internal cleanup of startup, process checks and `agyx doctor` reporting.

## 0.2.2

- New `agyx profile usage` shows a profile's quota.
- New `agyx profile remove` moves a profile to the Trash.
- Faster launches for plain agy commands; consistent `--json` output and exit codes.
- `agyx setup t3code` was removed.

## 0.2.1

- Added `agyx setup t3code`; dropped the migration from 0.1.x.

## 0.2.0

- Profiles run agy with your real home and a private file login per profile; conversations and settings are shared.
- Linux support alongside macOS.
- Much faster launches, safe concurrent launches and automatic repair of shared links.
- Warns when agy's logs do not confirm file token storage.
- One-line `curl | sh` installer; Chinese README.

## 0.1.3

- `agyx uninstall` removes agyx and moves its data to the Trash.
- Per-profile agy logs in agy's own layout.

## 0.1.2

- Profiles share the whole `~/.gemini`, with a one-time migration.
- The profile's Google account is remembered for `agyx profile list`.

## 0.1.1

- `agyx --help` works before setup; clear message when agy is not installed.

## 0.1.0

- First release: `agyx` runs agy in separate profiles (`agyx profile login`, `list`, `default`), with `agyx doctor` and a Homebrew formula.
