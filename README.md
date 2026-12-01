# Claude 中文启动器

一个用于启动本机 Claude 简体中文副本的 macOS 启动器。默认打开聊天首页，也可以打开 Claude Code 编程模式。

> 本项目只提供启动器，不包含 Claude.app、Claude 中文语言资源或 Anthropic 服务凭据。使用前需自行安装 Claude 中文副本，并放在 `~/Applications/Claude-zh-CN.app`。

## 功能

- 默认启动简体中文聊天首页，可选择 Code 编程模式。
- 启动时检查中文资源、语言设置和代码签名。
- 将 Claude 与 Claude-3p 的界面语言设为 `zh-CN`，修改前保留配置备份。
- 检测官方版 Claude 是否运行，并在启动汉化版前提示保存工作、退出官方版。

## 系统要求

- macOS 13 或更新版本。
- 已安装并配置 Claude 简体中文副本，路径为 `~/Applications/Claude-zh-CN.app`。
- 当前发布包为 macOS 通用构建，支持 Apple Silicon（arm64）与 Intel（x86_64）。

## 安装和使用

1. 从本仓库的 Releases 下载 `Claude-Chinese-Launcher-macOS-universal.zip`。
2. 解压并将 `Claude 中文启动器.app` 放入“应用程序”文件夹。
3. 打开启动器，选择“启动 Claude 聊天模式”或“Code 编程模式”。

汉化副本由独立的翻译项目准备。该项目不随启动器分发。请遵循其仓库说明安装，并确认应用路径符合上面的要求。[ldk-tokyo/claude-desktop-zh-cn](https://github.com/ldk-tokyo/claude-desktop-zh-cn)

## 钥匙串提示

汉化副本使用本机签名，与 Anthropic 官方签名不同。macOS 可能请求访问“Claude Safe Storage”。选择“始终允许”可记住该程序的访问授权。选择“拒绝”仍能打开 Claude，但加密保存的密钥可能无法读取。启动器不会读取、导出或绕过钥匙串保护。

## 从源码构建

需要安装 Xcode Command Line Tools。运行：

```sh
./scripts/build-app.sh
```

构建产物位于 `dist/`。签名为本机 ad-hoc 签名，未进行 Developer ID 签名或公证。

## 项目结构

```text
Sources/ClaudeZhLauncher/ClaudeZhLauncher.swift  启动器源码
Resources/Info.plist                              应用元数据
Resources/AppIcon.iconset/                        启动器图标源文件
scripts/build-app.sh                              本地构建脚本
docs/USER_GUIDE.md                                中文使用说明
```

## 免责声明

Claude 和 Anthropic 是其各自所有者的商标。本项目为独立的第三方启动器，与 Anthropic 无关。Claude 本体及账号服务仍受 Anthropic 的条款约束。
