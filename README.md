<p align="center">
  <img src="assets/linkrate-icon.png" alt="BarPouch app icon" width="96" height="96">
</p>

# BarPouch

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-30363D?logo=apple&logoColor=white)](#download)
[![Swift and AppKit](https://img.shields.io/badge/Swift-AppKit-F05138?logo=swift&logoColor=white)](Sources/main.swift)
[![MIT license](https://img.shields.io/badge/license-MIT-238636)](LICENSE)

[English](#barpouch) · [简体中文](#zh-cn)

BarPouch is a lightweight toolkit for the macOS menu bar. Check your network link speed and keyboard or mouse battery at a glance, and drag windows to the top edge to maximize them.

<img src="assets/linkrate-preview.png" alt="BarPouch 0.4.0 menu in English showing network link speeds, keyboard and mouse battery levels, and charging status" width="536" height="470">

- Ethernet takes priority in automatic mode. A gigabit link shows `1000M` and a 100 Mbps link shows `100M`. When Ethernet is disconnected, BarPouch shows the Wi-Fi transmit rate.
- Open the menu to see all detected interfaces or pin one. A disconnected pinned interface shows `—`.
- **Keyboard and Mouse Battery** shows the charge percentage and charging status for supported devices, including Magic Keyboard and Magic Mouse. BarPouch reads fresh values when the menu opens, then responds to macOS power updates and checks again every five seconds until the menu closes.
- Turn on **Drag to Top to Maximize** and grant BarPouch Accessibility access in **System Settings → Privacy & Security → Accessibility**. Drag a resizable window to the top edge of its display and release to fill the usable area without entering full screen. This setting is off by default.
- Link changes trigger an update, with a 30-second fallback check. When Wi-Fi is displayed, BarPouch also listens for changes in the transmit rate.
- The menu defaults to English. Choose **Language → 简体中文** to switch to Simplified Chinese. BarPouch remembers your selection.

## Download

[Download the universal DMG](https://github.com/richaction/barpouch/releases/latest/download/barpouch-macos-universal.dmg), open it, then drag `BarPouch.app` into **Applications**. The app supports Apple silicon and Intel Macs with macOS 13 or later. A ZIP is also available on the [release page](https://github.com/richaction/barpouch/releases/latest).

The download uses an ad hoc signature. If Gatekeeper asks for approval, see [Apple’s instructions for opening an app that hasn’t been notarized](https://support.apple.com/en-us/102445#if-you-want-to-open-an-app-that-hasnt-been-notarized-or-is-from-an-unidentified-developer).

## Build from source

Install the Xcode Command Line Tools with `xcode-select --install`, then run these commands from the repository root.

```sh
./build.sh
open build/BarPouch.app
```

The script builds and signs an app for your Mac. Use `./build.sh --universal` to build for both architectures. Print interface readings in Terminal with the following command.

```sh
build/BarPouch.app/Contents/MacOS/BarPouch --status
```

[MIT license](LICENSE)

<a name="zh-cn"></a>

## 简体中文

BarPouch 是一款轻量的 macOS 菜单栏工具包。随时查看有线链路速率、Wi-Fi 发送速率和键鼠电量，也可以把窗口拖到屏幕顶边来最大化。

<img src="assets/linkrate-preview-zh-cn.png" alt="BarPouch 0.4.0 简体中文菜单，显示网络链路速率、键盘和鼠标电量及充电状态" width="536" height="470">

- 自动模式优先显示有线速率。千兆显示 `1000M`，百兆显示 `100M`。所有有线口断开后，切换到 Wi-Fi 发送速率。
- 点击菜单可查看检测到的接口，也可以固定一个接口。固定的接口断开时显示 `—`。
- **键盘和鼠标电量**显示受支持设备的电量百分比和充电状态，包括 Magic Keyboard 和 Magic Mouse。打开菜单时立即读取，菜单打开期间响应 macOS 的电源状态通知，并每 5 秒补查一次。关闭菜单后停止补查。
- 在菜单里开启 **拖到顶边时最大化**，并在 **系统设置 → 隐私与安全性 → 辅助功能** 中授权 BarPouch。将可调整大小的窗口拖到所在屏幕顶边并松手，窗口就会填满屏幕可用区域，无需进入全屏。此功能默认关闭。
- 网络链路变化时刷新，每 30 秒补查一次。显示 Wi-Fi 时也会监听发送速率的变化。
- 菜单默认使用英文。选择 **Language → 简体中文** 即可切换，重启后会记住选择。

### 下载

[下载通用 DMG](https://github.com/richaction/barpouch/releases/latest/download/barpouch-macos-universal.dmg)，打开后将 `BarPouch.app` 拖进「应用程序」。应用支持运行 macOS 13 或更新版本的 Apple 芯片和 Intel Mac。[发布页](https://github.com/richaction/barpouch/releases/latest)也提供 ZIP。

下载包使用临时签名。如果 macOS 要求确认，可参考 [Apple 的打开指引](https://support.apple.com/zh-cn/102445)。

### 从源码构建

用 `xcode-select --install` 安装 Xcode 命令行工具，然后在仓库根目录运行下面的命令。

```sh
./build.sh
open build/BarPouch.app
```

脚本会针对当前 Mac 编译并签名。运行 `./build.sh --universal` 可编译兼容两种芯片的通用包。在终端查看各接口的读数可运行以下命令。

```sh
build/BarPouch.app/Contents/MacOS/BarPouch --status
```

[MIT 许可证](LICENSE)
