import AppKit

// AppKit 入口在主线程上运行。delegate 为弱引用，需要持有到事件循环结束。
MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
