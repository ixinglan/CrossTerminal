# CrossTerminal 维护指南

## SSH 跳转回归

v1.0.0 为减少额外窗口，曾将 `cd` 直接写入系统终端前台标签页。标签页由 SSH、编辑器或其他交互程序占用时，输入会送到这些程序。v1.1.0 改用系统文件夹打开事件，不读取终端内容，也不依赖进程名称判断会话类型。

维护时请保留以下行为。

1. `FinderBridge` 只读取访达窗口位置。拖入目录时优先使用 macOS 传入的 URL，避免额外打开访达前台目录。读取失败要提示用户，不能静默切换到主目录。
2. `TerminalApp.request(for:)` 先检查本机目录，再生成 URL 或参数数组。路径不应拼进脚本或发送给前台会话。
3. `AppDelegate` 在打开请求成功后才移除队首目录。失败时可重试或改选终端，已成功的目录无需重新打开。
4. 新增终端时，先确认其已运行时如何接收目录。检查启动参数及含空格、单引号、加号的路径，补充测试。第三方终端的单实例策略和用户启动脚本可能影响最终目录。

## 回归检查

在项目根目录执行以下命令。

```bash
swift test
swift test -c release
./build.sh
codesign --verify --strict --verbose=2 build/CrossTerminal.app
open -n "$PWD/build/CrossTerminal.app" --args --settings
```

| 场景 | 验收标准 |
| --- | --- |
| 系统终端已经连接 SSH 或正在运行任务 | 从访达打开目录，新 Shell 中的 `pwd` 对应本机目录，原会话没有新增输入 |
| 路径含空格、中文、引号、加号 | 新 Shell 的实际工作目录与目标完全一致 |
| 拖入多个文件夹 | 每个目录仅打开一次，未额外打开前台访达目录 |
| 按住 ⌥ 点击，保存或取消 | 保存后默认终端生效，取消后原配置不变，自定义终端保留 |
| 当前页面无真实目录或没有访达权限 | 出现错误提示，可重试或取消 |
| 配置损坏或写入失败 | 保留原文件，显示修复提示 |

自动测试验证启动请求和界面布局。实际会话行为还需在装有目标终端的 Mac 上检查。不要在用户正在使用的标签页写入测试命令。

## 打包与发布

1. 更新 `Resources/Info.plist` 的短版本号和构建号，在 [更新日志](../CHANGELOG.md) 顶部添加对应的二级标题，沿用 `## v1.1.0 · YYYY-MM-DD` 格式。工作流从该节生成发布说明。
2. 完成回归检查，运行以下命令核对本机安装包。未提供 Apple 公证凭据时，本地脚本会跳过公证。
3. 提交已核对的源码、测试和文档。推送 `main` 和对应的新版本标签，不覆盖已发布的标签。GitHub Actions 会运行测试、组装双架构应用、签名、制作 DMG、提交 Apple 公证并发布。
4. 核对工作流对应的提交、签名及公证日志，检查 Release 中的文件名和下载结果。仅有工作流成功状态不足以证明公证完成，缺少凭据时脚本支持跳过公证。

```bash
version="$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)"
./make-dmg.sh "$version"
hdiutil verify "build/CrossTerminal-$version.dmg"
```

对已下载的正式版 DMG 执行 `xcrun stapler validate <DMG路径>`。挂载后用 `codesign --verify --strict --verbose=2 <App路径>` 检查应用签名，用 `lipo -archs <App路径>/Contents/MacOS/CrossTerminal` 检查两个架构。

## 升级与回退

升级前备份原应用。配置在 `~/Library/Application Support/CrossTerminal/config.json`，与 App 分开存放。用新版替换原安装位置的应用后，从访达验证一次本机跳转。若需回退，退出新版并把备份恢复到原位置。回退到 v1.0.0 后，使用跳转前请确认当前标签页没有连接 SSH。
