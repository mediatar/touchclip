import CoreGraphics
import Foundation
import TouchClipCore

enum ShortcutSender {
    private static let virtualKeyC: CGKeyCode = 8
    private static let virtualKeyV: CGKeyCode = 9
    private static let virtualKey4: CGKeyCode = 21
    private static let virtualKeyReturn: CGKeyCode = 36
    private static let virtualKeyEscape: CGKeyCode = 53

    @MainActor
    static func send(_ action: ClipboardAction, releaseMouseFirst: Bool) async {
        guard action == .copy || action == .paste else { return }

        if releaseMouseFirst {
            postLeftMouseUpAtCurrentLocation()
            try? await Task.sleep(for: .milliseconds(30))
        }

        let keyCode: CGKeyCode = (action == .copy) ? virtualKeyC : virtualKeyV
        postKey(keyCode: keyCode, flags: .maskCommand)
    }

    static func sendReturn() {
        postKey(keyCode: virtualKeyReturn, flags: [])
    }

    static func sendEscape() {
        postKey(keyCode: virtualKeyEscape, flags: [])
    }

    static func sendScreenshotAreaToClipboard() {
        postKey(keyCode: virtualKey4, flags: [.maskControl, .maskShift, .maskCommand])
    }

    static func postRightClickAtCurrentLocation() {
        let currentPos = CGEvent(source: nil)?.location ?? .zero
        let source = CGEventSource(stateID: .hidSystemState)
        if let down = CGEvent(
            mouseEventSource: source,
            mouseType: .rightMouseDown,
            mouseCursorPosition: currentPos,
            mouseButton: .right
        ),
           let up = CGEvent(
               mouseEventSource: source,
               mouseType: .rightMouseUp,
               mouseCursorPosition: currentPos,
               mouseButton: .right
           ) {
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
    }

    private static func postLeftMouseUpAtCurrentLocation() {
        let currentPos = CGEvent(source: nil)?.location ?? .zero
        let source = CGEventSource(stateID: .hidSystemState)
        if let mouseUp = CGEvent(
            mouseEventSource: source,
            mouseType: .leftMouseUp,
            mouseCursorPosition: currentPos,
            mouseButton: .left
        ) {
            mouseUp.post(tap: .cghidEventTap)
        }
    }

    private static func postKey(keyCode: CGKeyCode, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        guard
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        else {
            return
        }

        if !flags.isEmpty {
            keyDown.flags = flags
            keyUp.flags = flags
        }

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
