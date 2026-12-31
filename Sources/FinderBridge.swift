import Foundation

enum FinderBridge {
    // Finder 的「最近使用」等虚拟窗口没有可供终端打开的本机路径。
    static let script = #"""
    tell application "Finder"
        if (count of Finder windows) > 0 then
            try
                return POSIX path of (target of front Finder window as alias)
            on error number -1700
                return ""
            end try
        end if
        set sel to selection
        if (count of sel) > 0 then
            return POSIX path of (container of (item 1 of sel) as alias)
        end if
        return POSIX path of (path to desktop)
    end tell
    """#

    /// 在后台等待自动化授权。先读完管道再等待退出，启动失败则直接抛错。
    static func currentDirectory() throws -> URL {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return try directory(output: String(decoding: data, as: UTF8.self), status: process.terminationStatus)
    }

    static func directory(output: String, status: Int32) throws -> URL {
        guard status == 0 else {
            if output.contains("-1743") || output.contains("-10004") {
                throw OpenError("请在「系统设置 → 隐私与安全性 → 自动化」中允许 CrossTerminal 控制访达，或直接拖入文件夹。")
            }
            throw OpenError("无法获取访达目录。请打开普通文件夹后重试。\n\n\(output)")
        }
        // 只去掉 osascript 额外输出的换行，文件夹名称本身可能包含空白字符。
        let path = output.hasSuffix("\n") ? String(output.dropLast()) : output
        guard path.hasPrefix("/") else {
            throw OpenError("访达当前页面没有对应的本机目录。请进入具体文件夹再试。")
        }
        return URL(fileURLWithPath: path, isDirectory: true)
    }
}
