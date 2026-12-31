# CrossTerminal

在访达里一键把「当前文件夹」打开到你常用的终端。无 Dock 图标、无菜单栏，轻量、安静，用完即退。

[下载最新版本](https://github.com/ixinglan/CrossTerminal/releases/latest) · [更新日志](CHANGELOG.md) · [维护与回归检查](docs/MAINTENANCE.md)

**v1.1.0** 在系统终端中新建本机会话，保护已有 SSH 连接。按住 ⌥ 点击可修改默认终端，也可以直接拖入文件夹。

## 为什么做

在访达里翻文件时，经常需要在这个目录里敲命令：复制路径、打开终端、再 `cd` 一遍——步骤又碎又烦。
CrossTerminal 把这个动作压成一步：把一个小按钮钉在访达工具栏上，点一下，当前所在的文件夹就直接在终端里打开。

它刻意做成一个「隐形」的小工具：

- 不占 Dock（没有常驻图标）；
- 没有菜单栏图标；
- 不后台常驻，点完就退。

你几乎感觉不到它的存在，直到某天你习惯性点了一下、终端唰地打开。

## 功能介绍

- **访达工具栏一键打开**：把应用拖进访达工具栏，点一下即在终端中打开当前所在目录。
- **无 Dock / 无菜单栏**：以辅助应用（agent）方式运行，不打扰你的桌面。
- **保护已有会话**：系统终端每次新开本机会话。即使前台正在运行 SSH、Vim 或构建任务，也不会往里面输入命令。
- **可选终端**：首次运行选择默认终端，以后按住 ⌥ 点击图标即可切换。
- **直接拖放**：将一个或多个文件夹拖到应用图标上，每个目录分别打开。
- **科幻极简图标**：深空渐变 + 霓虹终端提示符，年轻、克制。

## 用法指引

### 1. 下载安装或自行构建

从 [GitHub Releases](https://github.com/ixinglan/CrossTerminal/releases/latest) 下载 DMG，打开后将 CrossTerminal 拖入「应用程序」。升级时替换原应用即可，原有配置会保留。正式版支持 Apple 芯片和 Intel Mac，要求 macOS 14 或更高版本。

如需从源码构建，请使用自带 Swift 6 的 Xcode 命令行工具。

```bash
./build.sh
```

产物在 `build/CrossTerminal.app`（默认使用 ad-hoc 本机签名）。执行 `swift test` 可跑回归测试。

> 当前在 Apple 芯片 Mac 上编出的是 arm64 版本；要在 Intel Mac 上用，在对应机器重新 `./build.sh` 即可。

### 2. 首次设置

双击 `CrossTerminal.app`，在弹窗里选好默认终端 → 保存。
（这一步会在 `~/Library/Application Support/CrossTerminal/config.json` 写入配置。）

### 3. 装到访达工具栏

保持 **⌘** 按住，把 `CrossTerminal.app` 从访达拖到窗口工具栏上松手。

### 4. 日常使用

| 操作 | 效果 |
| --- | --- |
| 单击工具栏图标 | 打开访达当前窗口、当前标签页所在目录 |
| 按住 ⌥ 点击图标 | 打开设置，修改默认终端 |
| 将文件夹拖到图标 | 直接打开拖入的目录，跳过访达路径查询 |
| 关闭所有访达窗口后启动 | 优先使用选中项的父目录，否则打开桌面 |

首次读取目录时，macOS 可能请求控制访达的权限。可在「系统设置 → 隐私与安全性 → 自动化」中授权。遇到「最近使用」等没有实际路径的页面，请先进入具体文件夹。系统终端的新会话采用本机默认配置，窗口或标签页的展示方式由终端和 macOS 设置决定。

升级时，请确认工具栏指向新版应用。如果旧按钮仍打开旧版，可按住 ⌘ 将旧按钮拖出工具栏，再将新版拖入。

### 想换终端？

按住 ⌥ 点击，或运行 `open -a CrossTerminal --args --settings`。设置窗口的「显示配置文件」可定位到：

```
~/Library/Application Support/CrossTerminal/config.json
```

也可直接修改 `terminalId`。原终端已卸载时会自动进入设置。若 JSON 有误，应用会提示检查文件并保留原内容。

## 技术相关（给想魔改的人）

### 技术栈

Swift 6 + SwiftUI + AppKit，SwiftPM 可执行目标，手动打包成 `.app`。

### 目录结构

```
CrossTerminal/
├── Package.swift              # SwiftPM 可执行目标
├── build.sh                   # 编译 + 打包 .app + 签名
├── Resources/
│   ├── Info.plist             # LSUIElement=true 等
│   ├── AppIcon.svg            # 图标源文件
│   └── AppIcon.icns           # 编进 .app 的图标
├── Tests/CrossTerminalTests/  # 路径、启动请求、配置和界面回归测试
└── Sources/
    ├── main.swift             # NSApplication 入口（agent 模式）
    ├── AppDelegate.swift      # 启动逻辑：设置 or 打开终端
    ├── Config.swift           # 配置文件读写
    ├── TerminalManager.swift  # 终端检测与打开策略
    ├── FinderBridge.swift     # 读取访达当前目录
    └── SettingsView.swift     # 首次设置窗口
```

### 工作原理

- 应用以 `LSUIElement=true`（代码里 `setActivationPolicy(.accessory)`）运行，故无 Dock / 菜单栏。
- 普通点击通过 AppleScript 读取前台访达目录。拖入文件夹时直接接收 macOS 的文件打开事件。
- 校验目录后通过 NSWorkspace 启动终端。Terminal 和 iTerm2 接收文件夹 URL，Warp 接收带编码的 `warp://action/new_window` 链接，其余终端以独立启动参数接收目录。应用等待系统完成启动请求后退出。
- 不检测 SSH 进程，也不向已有标签页写入文本。终端自身配置的自动连接、启动脚本和第三方单实例策略仍可能改变启动行为。
- 首次（无配置）则弹出 SwiftUI 设置窗口，选好终端后写入配置文件。

### 可选终端 id

内置：`terminal`(系统终端,默认)、`iterm`、`warp`、`kitty`、`alacritty`、`ghostty`、`hyper`、`tabby`、`wezterm`。

### 添加自定义终端

在 `config.json` 里追加 `customTerminals`，用 `{PATH}` 占位当前目录：

```json
{
  "terminalId": "myterm",
  "customTerminals": [
    {
      "id": "myterm",
      "name": "我的终端",
      "appName": "MyTerm",
      "openArguments": ["--working-directory", "{PATH}"]
    }
  ]
}
```

每个数组元素对应一个参数，`{PATH}` 会被替换为完整路径。支持 `appName` 填应用名或绝对路径。仍兼容旧的 `"openCommand": "--working-directory {PATH}"`，按空白分隔后再替换路径。若参数本身包含空格，请用 `openArguments`。两者同时存在时优先使用数组。模板不会经由 shell 解释。

### 平台要求

macOS 14.0+。

## 自动发布（CI）

推送 `v*` 标签会触发 [GitHub Actions](.github/workflows/release.yml)。工作流核对标签与应用版本，提取中文更新日志并运行测试。随后构建双架构应用、签名、制作 DMG，在凭据齐全时提交 Apple 公证并附加票据，最后将安装包和本版说明发布到 GitHub Releases。

- 未配置签名/公证 Secrets 时自动回退 ad-hoc 签名、跳过公证（便于调试）。
- 本地可用 `./make-dmg.sh` 复现同样产物（需本机钥匙串有对应证书，或设置 `SIGN_ID` 等环境变量）。
- 仓库需在 `Settings → Secrets and variables → Actions` 配置以下 6 个 Secrets：
  - `BUILD_CERTIFICATE_BASE64`：Developer ID Application 证书（p12）经 base64 编码后的字符串。
  - `P12_PASSWORD`：导出 p12 时设置的密码。
  - `KEYCHAIN_PASSWORD`：CI 临时钥匙串的密码（任意强随机串即可，仅 CI 内部使用）。
  - `APPLE_ID`：Apple ID 邮箱（用于公证）。
  - `APPLE_APP_PASSWORD`：Apple ID「App 专用密码」（用于公证，非登录密码），在 `appleid.apple.com` 的「安全」项生成。
  - `APPLE_TEAM_ID`：开发者团队 ID（10 位大写字母数字，用于公证）。
  - 说明：签名标识（`SIGN_ID`）无需配置，脚本从已安装钥匙串自动选取 Developer ID Application 证书；未配置上述证书类 Secrets 时自动回退 ad-hoc 签名并跳过公证。

详见仓库 `.github/workflows/release.yml` 与 `make-dmg.sh`。
