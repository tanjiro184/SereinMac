import AppKit
import SwiftUI

#if !SELF_TEST
@main
struct SereinApp: App {
    @NSApplicationDelegateAdaptor(SereinAppDelegate.self) private var appDelegate
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .frame(minWidth: 1_080, minHeight: 720)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1_260, height: 820)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Run Smart Scan") {
                    state.selectedPage = .smartCare
                    state.smartScan()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Button("Open Action Library") {
                    state.selectedPage = .library
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
                .environmentObject(state)
                .frame(width: 680, height: 560)
        }
    }
}

final class SereinAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}
#endif
