import AppKit

struct TerminalApp: Identifiable {
    let id: String
    let name: String
    let bundleID: String?
    let appNames: [String]
    let strategy: Strategy

    enum Strategy {
        case directory
        case warp
        case arguments([String])
    }

    enum Request: Equatable {
        case open(URL)
        case launch([String])
    }

    /// 目录永远作为数据传递。尤其不能向前台 tab 发送 cd，那里可能是 SSH 或编辑器。
    func request(for directory: URL) throws -> Request {
        let path = directory.path
        var isDirectory: ObjCBool = false
        guard directory.isFileURL, directory.host?.isEmpty != false || directory.host == "localhost",
              FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw OpenError("无法打开这个文件夹，请确认目录存在且可以访问。\n\(path)")
        }
        switch strategy {
        case .directory:
            return .open(directory)
        case .warp:
            var components = URLComponents()
            components.scheme = "warp"
            components.host = "action"
            components.path = "/new_window"
            components.queryItems = [URLQueryItem(name: "path", value: path)]
            // 有些查询字符串解析器会把未转义的加号当作空格。
            components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
            guard let url = components.url else { throw OpenError("无法生成 Warp 目录链接。") }
            return .open(url)
        case .arguments(let template):
            guard template.contains(where: { $0.contains("{PATH}") }) else {
                throw OpenError("请在「\(name)」的自定义启动参数中加入 {PATH}。")
            }
            return .launch(template.map { $0.replacingOccurrences(of: "{PATH}", with: path) })
        }
    }

    var applicationURL: URL? {
        if let bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return url
        }
        let roots = [URL.homeDirectory.appending(path: "Applications").path,
                     "/Applications", "/Applications/Utilities", "/System/Applications/Utilities"]
        for name in appNames {
            let app = name.hasSuffix(".app") ? name : name + ".app"
            let paths = app.hasPrefix("/") ? [app] : roots.map { $0 + "/" + app }
            for path in paths where FileManager.default.fileExists(atPath: path) {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
        }
        return nil
    }

    @MainActor
    func open(directory: URL) async throws {
        guard let app = applicationURL else {
            throw OpenError("找不到「\(name)」，请重新选择已安装的终端。")
        }
        // 自定义终端误填本应用时，防止新实例不断启动自身。
        guard Bundle(url: app)?.bundleIdentifier != "com.crossterminal.app" else {
            throw OpenError("请将自定义终端的 appName 改为实际的终端应用。")
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.promptsUserIfNeeded = false
        switch try request(for: directory) {
        case .open(let url):
            _ = try await NSWorkspace.shared.open([url], withApplicationAt: app, configuration: configuration)
        case .launch(let arguments):
            // 已启动的 App 不会重新接收 argv，需显式请求新实例。
            configuration.createsNewApplicationInstance = true
            configuration.arguments = arguments
            _ = try await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
        }
    }
}

enum TerminalManager {
    static let builtIns: [TerminalApp] = [
        .init(id: "terminal", name: "系统终端 (Terminal)", bundleID: "com.apple.Terminal",
              appNames: ["Terminal"], strategy: .directory),
        .init(id: "iterm", name: "iTerm2", bundleID: "com.googlecode.iterm2",
              appNames: ["iTerm", "iTerm2"], strategy: .directory),
        .init(id: "warp", name: "Warp", bundleID: "dev.warp.Warp",
              appNames: ["Warp"], strategy: .warp),
        .init(id: "kitty", name: "Kitty", bundleID: "net.kovidgoyal.kitty",
              appNames: ["kitty"], strategy: .arguments(["--directory", "{PATH}"])),
        .init(id: "alacritty", name: "Alacritty", bundleID: "org.alacritty",
              appNames: ["Alacritty"], strategy: .arguments(["--working-directory", "{PATH}"])),
        .init(id: "ghostty", name: "Ghostty", bundleID: "com.mitchellh.ghostty",
              appNames: ["Ghostty"], strategy: .arguments(["--working-directory={PATH}"])),
        .init(id: "hyper", name: "Hyper", bundleID: "co.zeit.hyper",
              appNames: ["Hyper"], strategy: .arguments(["{PATH}"])),
        .init(id: "tabby", name: "Tabby", bundleID: "org.tabby",
              appNames: ["Tabby"], strategy: .arguments(["open", "{PATH}"])),
        .init(id: "wezterm", name: "WezTerm", bundleID: "com.github.wez.wezterm",
              appNames: ["WezTerm"], strategy: .arguments(["start", "--cwd", "{PATH}"]))
    ]

    static func terminals(for config: CrossTerminalConfig) -> [TerminalApp] {
        var result = builtIns
        for custom in config.customTerminals ?? [] {
            guard !custom.id.isEmpty, !result.contains(where: { $0.id == custom.id }) else { continue }
            let arguments = custom.openArguments ?? (custom.openCommand ?? "")
                .split(whereSeparator: { $0.isWhitespace }).map(String.init)
            result.append(.init(id: custom.id, name: custom.name, bundleID: nil,
                                appNames: [custom.appName], strategy: .arguments(arguments)))
        }
        return result
    }
}
