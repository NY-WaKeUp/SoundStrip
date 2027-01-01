# SoundStrip

**[下载 SoundStrip 1.1 · Download DMG](https://github.com/NY-WaKeUp/SoundStrip/releases/download/v1.1/SoundStrip-1.1.dmg)** · macOS 14.2+ · Apple silicon & Intel · [SHA-256](https://github.com/NY-WaKeUp/SoundStrip/releases/tag/v1.1)

A live macOS menu bar spectrum visualizer. Choose a single color, adjust the width, and let it fold away after four seconds of silence.

把 Mac 正在播放的声音显示为一排向上跳动的频谱柱。点击菜单栏即可调整颜色、宽度和灵敏度。静音 4 秒后自动缩成图标，恢复播放时再展开。

[工具合集](https://github.com/NY-WaKeUp/macOS-MenuBar-Tools) · [ExitBar 出口监测](https://github.com/NY-WaKeUp/ExitBar) · [MIT](LICENSE)

![SoundStrip 的实时预览和八种柔和配色，使用模拟频谱](preview.png)

## 安装 / Install

打开 DMG，将 SoundStrip 拖入「应用程序」，推出安装盘后从「应用程序」启动。在菜单栏中使用，无需安装 Xcode。首次启动请允许系统音频访问。

Open the DMG, drag SoundStrip to Applications, eject the disk image and launch the app from Applications. Look for it in the menu bar. Allow system audio access when prompted.

此版本使用临时签名，未经 Apple 公证。若 macOS 拦截首次启动，请先核对上方 SHA-256，确认信任来源后参阅 [Apple 官方说明](https://support.apple.com/zh-cn/102445)。

This build is ad hoc signed and has not been notarized by Apple. If macOS blocks it, verify the checksum and follow [Apple’s guidance](https://support.apple.com/102445) only if you trust the source.

## 从源码构建（可选）

需要 macOS 14.2 或更新版本、Swift 6 编译器和 macOS SDK。使用 Xcode 16 或更新版本，或安装对应的 Command Line Tools。无需安装第三方包。

```sh
git clone https://github.com/NY-WaKeUp/SoundStrip.git
cd SoundStrip
./build.sh
open build/SoundStrip.app
```

也可以从 GitHub 的 **Code → Download ZIP** 下载源码，解压后在项目目录执行最后两条命令。需要长期使用时，建议在首次打开前把 App 拖到「应用程序」。

## 首次启动

1. 允许 SoundStrip 访问**系统音频**，然后播放音乐。无需麦克风或完整屏幕录制权限。
2. 点击频谱选择 8 种柔和预设色之一。最右侧的调色盘按钮打开 macOS 系统颜色面板，可以自选单色。
3. 宽度可调至 44–220 点，灵敏度范围为 −12 到 +12 dB。调整只影响显示，系统音量保持不变。设置会保存在本机。
4. 点击「暂停分析」可停止音频采集。静音自动收窄仅改变显示，应用仍监听系统声音以便自动展开。

如果播放时没有反应，请在「系统设置 → 隐私与安全性 → 录屏与系统录音」检查 SoundStrip 的系统音频权限，然后退出并重新打开。系统版本不同，设置名称可能略有不同。本地重新编译后，macOS 可能再次请求授权。

## 音频与隐私

SoundStrip 使用 Core Audio 读取系统混音，因此也可能响应通知、通话和其他应用的声音。音频只在本机内存中短暂处理，不录制到文件、不上传，也不访问麦克风。

频谱使用 Accelerate 对最近 2,048 个采样点应用 Hann 窗和 FFT。低频在左，高频在右。快速上升和较慢回落让节奏变化更容易辨认。频谱会随信号强度调整参考值，不能充当校准过的响度计。

## 验证

在有图形桌面的 Mac 上运行 `./test.sh`。测试使用合成音调检查频率响应、缓冲区、静音收窄、配色和预览渲染，不需要系统音频权限。预览图写入 `build/preview.png`。
