<p align="center">
  <img src="assets/logo.png" alt="linkrate 图标" width="96" height="96">
</p>

# linkrate

在 macOS 菜单栏显示网口的当前链路速率。linkrate 只读本机网络接口，无需联网测速，也不占用网络带宽。

- 有线默认优先，千兆显示 `1000M`，百兆显示 `100M`。所有有线口断开时自动切到 Wi-Fi 的发送速率。
- 点击菜单可查看各网口，也可以固定一个接口。固定接口断开时显示 `—`。
- 收到网络变化通知后更新，显示 Wi-Fi 时订阅无线速率变化，平时每 30 秒补查一次。

## 构建与运行

需要 macOS 13 或更新版本，以及 Xcode Command Line Tools（可用 `xcode-select --install` 安装）。

```sh
./build.sh
open build/linkrate.app
```

构建脚本为当前 Mac 编译，并进行本地签名。可以用以下命令查看本机接口及读数。

```sh
build/linkrate.app/Contents/MacOS/linkrate --status
```

[MIT 许可证](LICENSE)
