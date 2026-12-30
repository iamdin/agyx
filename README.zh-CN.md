# agyx

[English](README.md) | 简体中文

在 macOS 和 Linux 上用多个 Google 账号运行官方 Antigravity CLI（`agy`）。

![agyx](assets/demo.svg)

## 安装

需要[官方 `agy`](https://antigravity.google/docs/cli/overview)（`>= 1.5.28`）。

```sh
# 安装或升级
curl -fsSL https://raw.githubusercontent.com/iamdin/agyx/main/scripts/install.sh | sh
```

```sh
# Homebrew（升级：brew upgrade iamdin/tap/agyx）
brew tap iamdin/tap && brew trust iamdin/tap && brew install iamdin/tap/agyx
```

## 使用

```sh
agyx profile login profile1     # 登录一个 profile
agyx profile login profile2     # 再登录一个 profile
agyx profile list               # 查看 profile 列表
agyx profile default profile1   # 设置默认 profile
agyx profile usage              # 查看额度
agyx                            # 启动默认 profile
agyx --profile profile2         # 启动指定 profile（可简写 -P）
agyx uninstall                  # 卸载 agyx
```

更多命令见 `agyx --help`。

IDE 和其他工具：将 `agy` 路径设为 `~/.local/share/agyx/agy`，并用 `AGYX_PROFILE` 指定 profile。

注意：登录 token 以明文文件保存在 `~/.local/share/agyx`，请勿同步或未加密备份该目录。

许可证：[MIT](LICENSE)。
