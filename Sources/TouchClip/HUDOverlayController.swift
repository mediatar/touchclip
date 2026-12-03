import AppKit
import SwiftUI
import TouchClipCore

private struct HUDPillView: View {
    let symbol: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
        .padding(10)
    }
}

@MainActor
final class HUDOverlayController {
    private var panel: NSPanel?
    private var dismissTask: Task<Void, Never>?

    func show(action: ClipboardAction) {
        guard action != .none else { return }

        let symbol: String
        let text: String
        let tint: Color

        switch action {
        case .copy:
            symbol = "doc.on.doc.fill"
            text = "Скопировано · ⌘C"
            tint = .accentColor
        case .copyHoveredImage:
            symbol = "photo.on.rectangle"
            text = "Фото скопировано"
            tint = .accentColor
        case .paste:
            symbol = "clipboard.fill"
            text = "Вставлено · ⌘V"
            tint = .green
        case .none:
            return
        }

        present(symbol: symbol, text: text, tint: tint)
    }

    func showEnter() {
        present(symbol: "return", text: "Enter · ↩", tint: .purple)
    }

    func showScreenshot() {
        present(symbol: "camera.viewfinder", text: "Скриншот · ⌃⇧⌘4", tint: .teal)
    }

    private func present(symbol: String, text: String, tint: Color) {
        let panel = ensurePanel()
        let hostingView = NSHostingView(rootView: HUDPillView(symbol: symbol, text: text, tint: tint))
        hostingView.setFrameSize(hostingView.fittingSize)
        panel.contentView = hostingView

        let size = hostingView.fittingSize
        let origin = clampedOrigin(for: size)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)

        dismissTask?.cancel()
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            panel.animator().alphaValue = 1
        }

        dismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(850))
            guard !Task.isCancelled, let self, let panel = self.panel else { return }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.22
                panel.animator().alphaValue = 0
            }, completionHandler: {
                Task { @MainActor in
                    panel.orderOut(nil)
                }
            })
        }
    }

    private func ensurePanel() -> NSPanel {
        if let panel {
            return panel
        }

        let newPanel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 50),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.level = .floating
        newPanel.ignoresMouseEvents = true
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = false
        newPanel.sharingType = .none
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        self.panel = newPanel
        return newPanel
    }

    private func clampedOrigin(for size: NSSize) -> NSPoint {
        let mouse = NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let visibleFrame = targetScreen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        let rawX = mouse.x - size.width / 2
        let rawY = mouse.y + 22

        let minX = visibleFrame.minX + 8
        let maxX = max(minX, visibleFrame.maxX - size.width - 8)
        let minY = visibleFrame.minY + 8
        let maxY = max(minY, visibleFrame.maxY - size.height - 8)

        let x = min(max(rawX, minX), maxX)
        let y = min(max(rawY, minY), maxY)
        return NSPoint(x: x, y: y)
    }
}
