<p align="center">
  <img src="assets/linkrate-icon.png" alt="linkrate app icon" width="96" height="96">
</p>

# linkrate

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-30363D?logo=apple&logoColor=white)](#download)
[![Swift and AppKit](https://img.shields.io/badge/Swift-AppKit-F05138?logo=swift&logoColor=white)](Sources/main.swift)
[![MIT license](https://img.shields.io/badge/license-MIT-238636)](LICENSE)

[English](#linkrate) · [简体中文](#zh-cn)

See your Ethernet link speed or Wi-Fi transmit rate in the macOS menu bar. linkrate reads interface data directly from macOS.

<img src="assets/linkrate-preview.png" alt="English menu preview showing 1000M and the Drag to Top to Maximize setting enabled" width="536">

- Ethernet takes priority in automatic mode. A gigabit link shows `1000M` and a 100 Mbps link shows `100M`. When Ethernet is disconnected, linkrate shows the Wi-Fi transmit rate.
- Open the menu to see all detected interfaces or pin one. A disconnected pinned interface shows `—`.
- Turn on **Drag to Top to Maximize** and grant linkrate Accessibility access in **System Settings → Privacy & Security → Accessibility**. Drag a resizable window to the top edge of its display and release to fill the usable area without entering full screen. This setting is off by default.
- Link changes trigger an update, with a 30-second fallback check. When Wi-Fi is displayed, linkrate also listens for changes in the transmit rate.
- The menu defaults to English. Choose **Language → 简体中文** to switch to Simplified Chinese. linkrate remembers your selection.

## Download

[Download the universal DMG](https://github.com/richaction/linkrate/releases/latest/download/linkrate-macos-universal.dmg), open it, then drag `linkrate.app` into **Applications**. The same download runs on Apple silicon and Intel Macs with macOS 13 or later. A ZIP is also available on the [release page](https://github.com/richaction/linkrate/releases/latest).

The download uses an ad hoc signature. If Gatekeeper asks for approval, see [Apple’s instructions for opening an app that hasn’t been notarized](https://support.apple.com/en-us/102445#if-you-want-to-open-an-app-that-hasnt-been-notarized-or-is-from-an-unidentified-developer).

## Build from source

Install the Xcode Command Line Tools with `xcode-select --install`, then run these commands from the repository root.

```sh
./build.sh
open build/linkrate.app
```

The script builds and signs an app for your Mac. Use `./build.sh --universal` to build for both architectures. Print interface readings in Terminal with the following command.

```sh
build/linkrate.app/Contents/MacOS/linkrate --status
```

[MIT license](LICENSE)

<a name="zh-cn"></a>

## 简体中文

在 macOS 菜单栏查看有线网口的链路速率或 Wi-Fi 的发送速率。linkrate 直接读取 macOS 提供的网络接口数据。

<img src="assets/linkrate-preview-zh-cn.png" alt="简体中文菜单示意图，显示 1000M，已勾选拖到顶边时最大化" width="536">

- 自动模式优先显示有线速率。千兆显示 `1000M`，百兆显示 `100M`。所有有线口断开后，切换到 Wi-Fi 发送速率。
- 点击菜单可查看检测到的接口，也可以固定一个接口。固定的接口断开时显示 `—`。
- 在菜单里开启 **拖到顶边时最大化**，并在 **系统设置 → 隐私与安全性 → 辅助功能** 中授权 linkrate。将可调整大小的窗口拖到所在屏幕顶边并松手，窗口就会填满屏幕可用区域，无需进入全屏。此功能默认关闭。
- 网络链路变化时刷新，每 30 秒补查一次。显示 Wi-Fi 时也会监听发送速率的变化。
- 菜单默认使用英文。选择 **Language → 简体中文** 即可切换，重启后会记住选择。

### 下载

[下载通用 DMG](https://github.com/richaction/linkrate/releases/latest/download/linkrate-macos-universal.dmg)，打开后将 `linkrate.app` 拖进「应用程序」。同一个包支持运行 macOS 13 或更新版本的 Apple 芯片和 Intel Mac。[发布页](https://github.com/richaction/linkrate/releases/latest) 也提供 ZIP。

下载包使用临时签名。如果 macOS 要求确认，可参考 [Apple 的打开指引](https://support.apple.com/zh-cn/102445)。

### 从源码构建

用 `xcode-select --install` 安装 Xcode 命令行工具，然后在仓库根目录运行下面的命令。

```sh
./build.sh
open build/linkrate.app
```

脚本会针对当前 Mac 编译并签名。运行 `./build.sh --universal` 可编译兼容两种芯片的通用包。在终端查看各接口的读数可运行以下命令。

```sh
build/linkrate.app/Contents/MacOS/linkrate --status
```

[MIT 许可证](LICENSE)
