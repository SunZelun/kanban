import AppKit
import SwiftUI

final class KanbanAppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main
struct KanbanApp: App {
    @NSApplicationDelegateAdaptor(KanbanAppDelegate.self) private var appDelegate
    @StateObject private var store = WorkspaceStore()

    var body: some Scene {
        WindowGroup("Meeting Memory") {
            RootView(store: store)
        }
        .windowStyle(.titleBar)
    }
}
