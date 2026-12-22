import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            SnapshotMode.runIfRequested()
            // Debug aid: run as a pure menu bar app (no window) so the
            // background sampling cost can be measured.
            if ProcessInfo.processInfo.environment["WIFIKEPT_BACKGROUND"] != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    NSApp.windows.forEach { if $0.frame.height > 100 { $0.close() } }
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Don't lose the last minute of usage accounting.
        MainActor.assumeIsolated {
            AppState.shared.flushUsage()
            AppState.shared.db.checkpoint()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false // menu bar app keeps sampling with the window closed
    }
}

@main
struct WiFiKeptApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @ObservedObject private var app = AppState.shared
    @AppStorage("menubar.show") private var showMenuBarItem = true

    /// MenuBarExtra writes its own state back through `isInserted`. Writing an
    /// unchanged value to AppStorage still invalidates the scene, which makes
    /// MenuBarExtra write again: an endless main-thread loop. Only store real
    /// changes.
    private var menuBarInserted: Binding<Bool> {
        Binding(get: { showMenuBarItem },
                set: { if $0 != showMenuBarItem { showMenuBarItem = $0 } })
    }

    var body: some Scene {
        Window("WiFiKept", id: "main") {
            MainWindow()
                .environmentObject(app)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1000, height: 780)

        MenuBarExtra(isInserted: menuBarInserted) {
            MenuBarView()
                .environmentObject(app)
        } label: {
            MenuBarLabel()
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(app)
        }
    }
}
