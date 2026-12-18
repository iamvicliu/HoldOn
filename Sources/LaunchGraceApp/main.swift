import AppKit
import Foundation
import LaunchGraceCore
import SwiftUI

// 手动入口：--run-delayed / --run-now 走纯 CLI，绝不触发 Dock 图标或窗口闪烁
let args = CommandLine.arguments
if args.contains("--version") {
    print("LaunchGrace 1.0.0")
    exit(0)
} else if args.contains("--run-delayed") {
    let runner = DelayedRunner()
    _ = runner.run(skipInitialDelay: false)
    exit(0)
} else if args.contains("--run-now") {
    let runner = DelayedRunner()
    _ = runner.run(skipInitialDelay: true)
    exit(0)
} else {
    LaunchGraceSwiftUIApp.main()
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

struct LaunchGraceSwiftUIApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup("LaunchGrace") {
            MainView(viewModel: viewModel)
                .frame(minWidth: 820, minHeight: 560)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 920, height: 640)
    }
}
