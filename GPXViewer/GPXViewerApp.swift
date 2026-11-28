import SwiftUI
import AppKit

@main
struct GPXViewerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var library = TrackLibrary.shared

    var body: some Scene {
        Window("GPX Viewer", id: "main") {
            ContentView()
                .environment(library)
                .frame(minWidth: 860, minHeight: 540)
        }
        .defaultSize(width: 1240, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") { library.presentOpenPanel() }
                    .keyboardShortcut("o")
            }
            InspectorCommands()
        }

        Settings {
            SettingsView()
        }
    }
}

/// Receives files opened from Finder ("Open With", double-click, dropping on the Dock icon).
final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        TrackLibrary.shared.open(urls)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
