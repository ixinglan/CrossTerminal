import SwiftUI

struct SettingsView: View {
    let config: CrossTerminalConfig
    let terminals: [TerminalApp]
    let firstRun: Bool
    let onSave: () -> Void
    @State private var selectedId: String
    @State private var saveError: String?

    init(config: CrossTerminalConfig, terminals: [TerminalApp], firstRun: Bool, onSave: @escaping () -> Void) {
        self.config = config
        self.terminals = terminals
        self.firstRun = firstRun
        self.onSave = onSave
        let current = terminals.first { $0.id == config.terminalId }
        _selectedId = State(initialValue: current?.id ?? terminals.first?.id ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().frame(width: 60, height: 60)
                VStack(alignment: .leading, spacing: 4) {
                    Text("CrossTerminal").font(.title.bold())
                    Text("从访达打开目录，保留当前 SSH 会话。")
                        .foregroundStyle(.secondary)
                }
            }
            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("默认终端", selection: $selectedId) {
                        ForEach(terminals) { terminal in
                            Text(terminal.name).tag(terminal.id)
                        }
                    }
                    if !terminals.contains(where: { $0.id == config.terminalId }) {
                        Label("原终端不可用，请选择已安装的终端。", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }

            VStack(alignment: .leading, spacing: 12) {
                Label("按住 ⌘ 将应用拖到访达工具栏", systemImage: "command")
                Label("单击打开当前目录，也可直接拖入文件夹", systemImage: "folder")
                Label("按住 ⌥ 点击工具栏图标，重新选择终端", systemImage: "option")
            }
            .foregroundStyle(.secondary)
            .labelStyle(.titleAndIcon)

            if let saveError {
                Text(saveError).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack {
                if !firstRun {
                    Button("显示配置文件") {
                        NSWorkspace.shared.activateFileViewerSelecting([CrossTerminalConfig.defaultURL])
                    }
                    .buttonStyle(.link)
                }
                Spacer()
                Button("取消") { NSApp.terminate(nil) }.keyboardShortcut(.cancelAction)
                Button("保存", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(selectedId.isEmpty)
            }
        }
        .padding(24)
        .frame(width: 450)
    }

    private func save() {
        do {
            var updated = config
            updated.terminalId = selectedId
            try updated.save()
            onSave()
        } catch {
            saveError = "保存失败，请检查配置目录的写入权限。\n\(error.localizedDescription)"
        }
    }
}
