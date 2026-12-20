# HagemiPet for iOS / iPadOS (哈基米桌宠)

适用于越狱 iOS / iPadOS（Rootless / 无根越狱，iOS 14.0 – 15.x+，支持 `arm64` / `arm64e`）的全局悬浮 Gemini 猫娘桌宠插件，基于开源项目 [KCFindstr/hagemi-pet-agy](https://github.com/KCFindstr/hagemi-pet-agy) 移植并深度适配移动端。

> 本项目为 AI 辅助移植与开发项目，面向 AI Agent 的架构说明与编译约束详见 [AGENT.md](./AGENT.md)。

## 主要特性

- **全局悬浮桌宠**：常驻 SpringBoard 顶层透明窗口（不拦截空白区域触控），无论在桌面还是应用内都可陪伴显示。
- **双服装切换与分层骨骼动画**：内置常服与贺岁冬装素材，支持待机、走动、拖拽、摸头、开心/傲娇反应与特效粒子（`HagemiFXView`）。
- **定制语音包与声音开关**：内置语音播放模块（`HagemiVoicePlayer`），支持在系统设置中一键开启/关闭语音，不打断系统其他音频。
- **互动对话与 AI 聊天**：支持点击互动台词气泡（`HagemiLines`）与可选的 AI 聊天接口接入（`HagemiChatClient`）。
- **系统设置面板**：在系统「设置 -> HagemiPet」中调整启用开关、服装、缩放尺寸、语音开关及互动选项。

## 环境要求

- 设备：iPad / iPhone（已在 iPad Air 5 / M1 `arm64e` + iPadOS 15.5 实机验证）
- 越狱环境：Rootless 无根越狱（Dopamine / ElleKit 等，`/var/jb`）
- 依赖：`mobilesubstrate (>= 0.9.5000)`、`preferenceloader`、`firmware (>= 14.0)`

## 安装方法

1. 前往本仓库 [Releases](https://github.com/linfuhui272722/hagemi-pet-agy_iOS/releases) 下载最新版 `.deb` 安装包（`com.namiu.hagemipet_*_iphoneos-arm64.deb`）。
2. 通过 **Sileo** 或 **Filza** 安装 `.deb`。
3. 注销（Respring）后即可在屏幕看到哈基米桌宠，可在「设置 -> HagemiPet」中调整参数。

## 目录结构

```text
.
├── Makefile                    # Theos 根构建脚本（rootless, arm64 + arm64e）
├── control                     # Debian 打包元数据（com.namiu.hagemipet）
├── HagemiPet.plist             # Substrate 注入过滤器（SpringBoard）
├── Tweak.xm                    # SpringBoard 启动与悬浮窗初始化 Hook
├── Sources/
│   ├── HagemiOverlayController.h/.m  # 全局悬浮窗容器、拖拽吸附、手势与状态机
│   ├── HagemiPetView.h/.m            # 角色分层视图与帧/骨骼动画驱动
│   ├── HagemiRigLoader.h/.m          # 角色资源与服装图层加载器
│   ├── HagemiFXView.h/.m             # 互动粒子与表情特效层
│   ├── HagemiLines.h/.m              # 互动台词库
│   ├── HagemiVoicePlayer.h/.m        # AVFoundation 语音播放器
│   ├── HagemiChatClient.h/.m         # 可选 AI 对话客户端
│   ├── HagemiPrefs.h/.m              # 偏好设置读取与热更新
│   └── HagemiLog.h/.m                # 调试日志
├── hagemipetprefs/             # PreferenceLoader 系统设置面板
├── layout/                     # 资源包（立绘、贴图、语音与偏好入口）
├── LICENSE                     # 开源协议
└── NOTICE.md                   # 上游开源项目与美术版权声明
```

## 编译说明

在已配置 Theos 与 `iPhoneOS15.6.sdk` 的环境中运行：

```bash
make package FINALPACKAGE=1
```

> 若在 Linux 环境下交叉编译 `arm64e` 并部署到 iOS 15.x（M1/A12+）设备，请参考 [AGENT.md](./AGENT.md) 中的 `arm64e` 指针签名与 `ldid` 后处理流程。

## 致谢与版权声明

本项目基于 [KCFindstr/hagemi-pet-agy](https://github.com/KCFindstr/hagemi-pet-agy) 移植，原始角色美术与设定版权归原作者（KCFindstr、ZipZipPipe、白芷芷芷芷芷芷 等）所有，详情请参阅 [LICENSE](./LICENSE) 与 [NOTICE.md](./NOTICE.md)。
