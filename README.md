# agyx

English | [简体中文](README.zh-CN.md)

Run multiple Google accounts with the official Antigravity CLI (`agy`, macOS & Linux).

![agyx](assets/demo.svg)

## Install

Requires [official `agy`](https://antigravity.google/docs/cli/overview) (`>= 1.5.28`).

```sh
# install or upgrade
curl -fsSL https://raw.githubusercontent.com/iamdin/agyx/main/scripts/install.sh | sh
```

```sh
# Homebrew (upgrade: brew upgrade iamdin/tap/agyx)
brew tap iamdin/tap && brew trust iamdin/tap && brew install iamdin/tap/agyx
```

## Usage

```sh
agyx profile login profile1     # sign in to a profile
agyx profile login profile2     # sign in to another profile
agyx profile list               # list profiles
agyx profile default profile1   # set default profile
agyx profile usage              # check quota
agyx                            # launch default profile
agyx --profile profile2         # launch named profile (or -P)
agyx uninstall                  # uninstall agyx
```

More commands: `agyx --help`.

IDEs and tools: set `agy` path to `~/.local/share/agyx/agy` and choose the profile with `AGYX_PROFILE`.

Warning: login tokens are stored as plain files in `~/.local/share/agyx`, so do not sync that directory or back it up unencrypted.

License: [MIT](LICENSE).
