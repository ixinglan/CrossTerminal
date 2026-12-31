import XCTest
import SwiftUI
@testable import CrossTerminal

final class CrossTerminalTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        // 只在项目内建测试目录，覆盖 shell、URL 及换行容易出错的字符。
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        folder = root.appending(path: ".build/测试 ' \" \\ + # & % $() \n \(UUID())", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: folder)
    }

    func testSystemAndITermOpenOnlyDirectoryURLs() throws {
        for id in ["terminal", "iterm"] {
            let terminal = try XCTUnwrap(TerminalManager.builtIns.first { $0.id == id })
            XCTAssertEqual(try terminal.request(for: folder), .open(folder))
        }
    }

    func testAllTerminalsReceiveFullPath() throws {
        for terminal in TerminalManager.builtIns {
            switch try terminal.request(for: folder) {
            case .open(let url) where terminal.id == "warp":
                let parts = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
                XCTAssertEqual(parts.scheme, "warp")
                XCTAssertEqual(parts.host, "action")
                XCTAssertEqual(parts.path, "/new_window")
                XCTAssertEqual(parts.queryItems, [URLQueryItem(name: "path", value: folder.path)])
                XCTAssertFalse(url.absoluteString.contains("+"))
            case .open(let url):
                XCTAssertEqual(url, folder)
            case .launch(let arguments):
                XCTAssertEqual(arguments.filter { $0.contains(folder.path) }.count, 1, terminal.name)
            }
        }
    }

    func testRejectFilesMissingFoldersAndRemoteURLs() throws {
        let file = folder.appending(path: "example.command")
        try Data().write(to: file)
        for url in [file, folder.appending(path: "missing"), try XCTUnwrap(URL(string: "https://example.com/")),
                    try XCTUnwrap(URL(string: "file://other-host/tmp/"))] {
            XCTAssertThrowsError(try TerminalManager.builtIns[0].request(for: url))
        }
    }

    func testFinderPreservesWhitespace() throws {
        let path = "/tmp/中文 \\ \n \t "
        XCTAssertEqual(try FinderBridge.directory(output: path + "\n", status: 0).path, path)
        XCTAssertEqual(try FinderBridge.directory(output: "/\n", status: 0).path, "/")
    }

    func testFinderFailureNeverOpensHome() {
        XCTAssertThrowsError(try FinderBridge.directory(output: "\n", status: 0))
        XCTAssertThrowsError(try FinderBridge.directory(output: "/tmp\n", status: 1))
        XCTAssertThrowsError(try FinderBridge.directory(output: "error -1743", status: 1)) {
            XCTAssertTrue($0.localizedDescription.contains("自动化"))
        }
    }

    func testFinderScriptCompiles() throws {
        var error: NSDictionary?
        let script = try XCTUnwrap(NSAppleScript(source: FinderBridge.script))
        XCTAssertTrue(script.compileAndReturnError(&error), "\(String(describing: error))")
    }

    func testLegacyConfigAndCustomArguments() throws {
        let config = try JSONDecoder().decode(CrossTerminalConfig.self, from: Data(#"""
        {"terminalId":"mine","customTerminals":[
          {"name":"My Term","appName":"MyTerm","id":"mine","openCommand":"--working-directory {PATH}"}
        ]}
        """#.utf8))
        let terminal = try XCTUnwrap(TerminalManager.terminals(for: config).last)
        XCTAssertEqual(try terminal.request(for: folder), .launch(["--working-directory", folder.path]))
    }

    func testSettingsRetainCustomTerminals() throws {
        let url = folder.appending(path: "config.json")
        XCTAssertNil(try CrossTerminalConfig.load(from: url))
        let custom = CustomTerminal(id: "myterm", name: "My Term", appName: "MyTerm",
                                    openArguments: ["--profile", "Work Space", "{PATH}"])
        var config = CrossTerminalConfig(terminalId: "terminal", customTerminals: [custom])
        try config.save(to: url)
        config = try XCTUnwrap(CrossTerminalConfig.load(from: url))
        config.terminalId = "myterm"
        try config.save(to: url)
        XCTAssertEqual(try CrossTerminalConfig.load(from: url)?.customTerminals, [custom])
        let terminal = try XCTUnwrap(TerminalManager.terminals(for: config).last)
        XCTAssertEqual(try terminal.request(for: folder), .launch(["--profile", "Work Space", folder.path]))
    }

    func testBadConfigIsNotTreatedAsFirstLaunch() throws {
        let url = folder.appending(path: "config.json")
        try Data("{oops".utf8).write(to: url)
        XCTAssertThrowsError(try CrossTerminalConfig.load(from: url))
        XCTAssertThrowsError(try CrossTerminalConfig(terminalId: "iterm").save(to: url.appending(path: "bad")))
        XCTAssertEqual(try Data(contentsOf: url), Data("{oops".utf8))
    }

    func testCustomIDsCannotOverrideBuiltInsAndPathIsRequired() throws {
        var custom = CustomTerminal(id: "terminal", name: "Test", appName: "Test", openCommand: "--new")
        var config = CrossTerminalConfig(terminalId: "terminal", customTerminals: [custom])
        XCTAssertEqual(TerminalManager.terminals(for: config).count, TerminalManager.builtIns.count)
        custom.id = "custom"
        config.customTerminals = [custom, custom]
        let terminals = TerminalManager.terminals(for: config)
        XCTAssertEqual(terminals.count, TerminalManager.builtIns.count + 1)
        XCTAssertThrowsError(try XCTUnwrap(terminals.last).request(for: folder))
    }
}

final class SettingsViewTests: XCTestCase {
    @MainActor
    func testSettingsLayout() throws {
        _ = NSApplication.shared
        for firstRun in [true, false] {
            let view = SettingsView(config: .init(terminalId: firstRun ? "terminal" : "missing"),
                                    terminals: [TerminalManager.builtIns[0]], firstRun: firstRun, onSave: {})
            let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
            host.setFrameSize(host.fittingSize)
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(host.bounds.width, 450, accuracy: 1)
            XCTAssertGreaterThan(host.bounds.height, 250)
            XCTAssertLessThan(host.bounds.height, 550)
            if let path = ProcessInfo.processInfo.environment["CROSS_TERMINAL_PREVIEW"] {
                let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                host.cacheDisplay(in: host.bounds, to: bitmap)
                let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
                try png.write(to: URL(fileURLWithPath: path + (firstRun ? "-setup.png" : "-missing.png")))
            }
        }
    }
}
