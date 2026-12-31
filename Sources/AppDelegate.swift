import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var settingsWindow: NSWindow?
    private var pendingFolders: [URL] = []
    private var launched = false
    private var opening = false
    private var wantsSettings = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        wantsSettings = NSEvent.modifierFlags.contains(.option) || CommandLine.arguments.contains("--settings")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        launched = true
        start()
    }

    // 拖放的打开事件可能早于 didFinishLaunching。先收集目录，避免再额外打开访达前台窗口。
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where !pendingFolders.contains(url) {
            pendingFolders.append(url)
        }
        if launched { start() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            sender.activate()
        }
        return false
    }

    private func start() {
        guard !opening, settingsWindow == nil else { return }
        let config: CrossTerminalConfig
        do {
            guard let saved = try CrossTerminalConfig.load() else {
                showSettings(config: .init(terminalId: "terminal"), firstRun: true)
                return
            }
            config = saved
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法读取 CrossTerminal 配置"
            alert.informativeText = "原配置已保留。请检查 config.json 的格式和访问权限。\n\n\(error.localizedDescription)"
            alert.addButton(withTitle: "在访达中显示")
            alert.addButton(withTitle: "关闭")
            NSApp.activate()
            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.activateFileViewerSelecting([CrossTerminalConfig.defaultURL])
            }
            NSApp.terminate(nil)
            return
        }

        let terminals = TerminalManager.terminals(for: config)
        guard !wantsSettings,
              let terminal = terminals.first(where: { $0.id == config.terminalId }),
              terminal.applicationURL != nil else {
            showSettings(config: config)
            return
        }

        opening = true
        Task {
            do {
                if pendingFolders.isEmpty {
                    let folder = try await Task.detached { try FinderBridge.currentDirectory() }.value
                    pendingFolders.insert(folder, at: 0)
                }
                while let folder = pendingFolders.first {
                    try await terminal.open(directory: folder)
                    pendingFolders.removeFirst()
                }
                NSApp.terminate(nil)
            } catch {
                let alert = NSAlert()
                alert.messageText = "无法在「\(terminal.name)」中打开目录"
                alert.informativeText = error.localizedDescription
                alert.addButton(withTitle: "重试")
                alert.addButton(withTitle: "终端设置…")
                alert.addButton(withTitle: "取消")
                NSApp.activate()
                let response = alert.runModal()
                opening = false
                switch response {
                case .alertFirstButtonReturn: start()
                case .alertSecondButtonReturn: showSettings(config: config)
                default: NSApp.terminate(nil)
                }
            }
        }
    }

    private func showSettings(config: CrossTerminalConfig, firstRun: Bool = false) {
        let available = TerminalManager.terminals(for: config).filter { $0.applicationURL != nil }
        let view = SettingsView(config: config, terminals: available, firstRun: firstRun) { [weak self] in
            guard let self else { return }
            settingsWindow?.orderOut(nil)
            settingsWindow = nil
            wantsSettings = false
            if pendingFolders.isEmpty {
                NSApp.terminate(nil)
            } else {
                start()
            }
        }
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "CrossTerminal 设置"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ application: NSApplication) -> Bool {
        settingsWindow != nil
    }
}
