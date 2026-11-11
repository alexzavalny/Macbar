import SwiftUI
import os

/// View with: log stream --level info --predicate 'subsystem == "studio.macbar.app"'
/// Crashes land in ~/Library/Logs/DiagnosticReports/Macbar-*.ips.
let appLog = Logger(subsystem: "studio.macbar.app", category: "app")

@main
struct MacbarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: TaskbarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // XCTest loads the application without putting a second bar on the desktop.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        let info = Bundle.main.infoDictionary ?? [:]
        appLog.notice("Launched \(info["CFBundleShortVersionString"] as? String ?? "?", privacy: .public) (\(info["CFBundleVersion"] as? String ?? "?", privacy: .public)) from \(Bundle.main.bundlePath, privacy: .public)")
        NSApp.setActivationPolicy(.accessory)
        coordinator = TaskbarController()
        coordinator?.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        appLog.notice("Terminating")
        coordinator?.restoreDock()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
