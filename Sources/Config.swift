import Foundation

struct CrossTerminalConfig: Codable, Equatable {
    var terminalId: String
    var customTerminals: [CustomTerminal]?

    static let defaultURL = URL.applicationSupportDirectory
        .appending(path: "CrossTerminal/config.json")

    /// 只有文件确实不存在才进入首次设置，避免用默认配置覆盖损坏的 JSON。
    static func load(from url: URL = defaultURL) throws -> Self? {
        do {
            return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    func save(to url: URL = defaultURL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}

struct CustomTerminal: Codable, Equatable {
    var id: String
    var name: String
    var appName: String
    /// 兼容原有字符串模板。包含空格的参数可使用 openArguments 逐项指定。
    var openCommand: String?
    var openArguments: [String]?
}

struct OpenError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
