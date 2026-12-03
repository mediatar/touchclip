import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

@main
struct TouchClipApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra(
            "TouchClip",
            systemImage: appDelegate.model.isEnabled ? "hand.tap.fill" : "hand.tap"
        ) {
            MenuBarView(model: appDelegate.model)
        }
        .menuBarExtraStyle(.window)
    }
}
