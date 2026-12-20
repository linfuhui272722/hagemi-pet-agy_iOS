# AGENT.md — AI 协作与开发规范

本文件为接手或迭代 **HagemiPet (`com.namiu.hagemipet`)** 的 AI Agent 提供项目架构、运行环境、关键工程约束与交叉编译流程。修改代码或编译打包前请先完整阅读。

## 1. 目标运行环境

- **目标设备**：iPad Air 5 (M1, `arm64e`)，iPadOS 15.5（兼容 iOS/iPadOS 14.0+）
- **越狱架构**：Rootless 无根越狱（Dopamine / ElleKit，前缀 `/var/jb`，包架构 `iphoneos-arm64`）
- **构建系统**：Theos (`THEOS_PACKAGE_SCHEME = rootless`，`TARGET := iphone:clang:15.6:14.0`，`ARCHS = arm64 arm64e`)
- **上游参考**：[KCFindstr/hagemi-pet-agy](https://github.com/KCFindstr/hagemi-pet-agy)

## 2. 模块职责与文件地图

| 文件 / 目录 | 职责 |
| --- | --- |
| `Tweak.xm` | 仅注入 `com.apple.springboard`，在 SpringBoard 启动完成后挂载 `HagemiOverlayController`。 |
| `Sources/HagemiOverlayController.h/.m` | 管理全局悬浮 `UIWindow`（仅桌宠区域响应触控，空白处穿透）、拖拽贴边、互动状态机、气泡提示与设置变更响应。 |
| `Sources/HagemiPetView.h/.m` | 渲染角色分层贴图与动作动画。 |
| `Sources/HagemiRigLoader.h/.m` | 从 Rootless 资源目录加载常服/贺岁冬装等图层资源。 |
| `Sources/HagemiFXView.h/.m` | 渲染互动粒子/表情特效。 |
| `Sources/HagemiLines.h/.m` | 内置中文互动台词集合。 |
| `Sources/HagemiVoicePlayer.h/.m` | 基于 `AVFoundation` 播放内置语音包，受设置中的语音开关控制，配置音频会话为不抢占系统媒体播放。 |
| `Sources/HagemiChatClient.h/.m` | 可选的远程对话接口封装。 |
| `Sources/HagemiPrefs.h/.m` | 读写插件偏好配置并监听变更通知。 |
| `hagemipetprefs/` | PreferenceLoader 设置面板（`HPRootListController` + `Resources/Root.plist`）。 |
| `layout/Library/Application Support/...` | 角色立绘/图层素材与语音文件，Theos Rootless 打包时自动映射到 `/var/jb/Library/...`。 |

## 3. 强制工程约束

1. **严禁使用 Objective-C Block (`^`)**
   - Linux Theos 交叉编译 `arm64e` 产物时，ObjC Block 易引发 PAC / chained fixups 运行时崩溃。
   - 全项目 `.m` / `.xm` 保持零 ObjC Block，统一使用 `dispatch_async_f` / `NSTimer` target-action / `performSelector:` / delegate / `NSNotificationCenter` selector 替代。
2. **悬浮窗触控穿透**
   - 顶层 `UIWindow` 必须在 `-hitTest:withEvent:` 中严格判断点击是否落在桌宠或气泡区域内，空白区域返回 `nil` 透传给下层桌面与应用。
3. **保留上游版权声明**
   - `LICENSE` 与 `NOTICE.md` 包含上游开源项目与美术署名，迭代时请勿删除。

## 4. Linux 交叉编译 `arm64e` 后处理流程

在 Linux + Theos (`iPhoneOS15.6.sdk`) 环境下为 M1 iPadOS 15.5 构建时：

1. 检查源码中无 ObjC Block 语法。
2. 编译 `HagemiPet.dylib` 与 `HagemiPetPrefs`（`hagemipetprefs`）。
3. 对两个 Mach-O 二进制分别执行：
   - `lipo -thin` 分离 `arm64` 与 `arm64e` 切片；
   - 使用 `allemande`（C++20 编译）配合 `arm64e` fixup 后处理脚本修正 `arm64e` 切片（确保 `errors=0`）；
   - `lipo -create` 重新合并胖二进制，并执行 `ldid -S` 伪签名。
4. 使用 `dpkg-deb -Zgzip --root-owner-group -b` 打包为 `com.namiu.hagemipet_<version>_iphoneos-arm64.deb`。
