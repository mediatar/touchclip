import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

struct AccessibilitySnapshot: Sendable {
    let hasSelectedText: Bool
    let isEditable: Bool?
    let isFocusedImage: Bool
    let isHoveringImage: Bool
    let role: String?
}

enum AccessibilityInspector {
    private static let editableRoles: Set<String> = [
        "AXTextField",
        "AXTextArea",
        "AXComboBox",
        "AXSearchField"
    ]

    private static let nonEditableRoles: Set<String> = [
        "AXButton",
        "AXCheckBox",
        "AXRadioButton",
        "AXPopUpButton",
        "AXSlider",
        "AXMenuBarItem",
        "AXMenuItem",
        "AXTabGroup",
        "AXToolbar",
        "AXImage",
        "AXDisclosureTriangle"
    ]

    private static let copyImageMenuTitles: Set<String> = [
        "copy image",
        "скопировать изображение",
        "копировать изображение",
        "копировать картинку",
        "скопировать картинку",
        "copy photo",
        "скопировать фото",
        "копировать фото"
    ]

    static func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    static func requestPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    static func inspectFocusedElement() -> AccessibilitySnapshot {
        guard isTrusted() else {
            return AccessibilitySnapshot(
                hasSelectedText: false,
                isEditable: nil,
                isFocusedImage: false,
                isHoveringImage: false,
                role: nil
            )
        }

        if let app = NSWorkspace.shared.frontmostApplication {
            let appElement = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        }

        let hoveringImage = isImageUnderCursor()

        guard let focused = resolveFocusedElement() else {
            return AccessibilitySnapshot(
                hasSelectedText: false,
                isEditable: nil,
                isFocusedImage: false,
                isHoveringImage: hoveringImage,
                role: nil
            )
        }

        let role = copyStringAttribute(focused, attribute: kAXRoleAttribute as CFString)
        let hasSelected = hasSelectedText(on: focused)
        let editable = determineEditability(on: focused, role: role)

        return AccessibilitySnapshot(
            hasSelectedText: hasSelected,
            isEditable: editable,
            isFocusedImage: role == "AXImage",
            isHoveringImage: hoveringImage,
            role: role
        )
    }

    @MainActor
    static func copyHoveredImageViaContextMenu() async -> Bool {
        guard isTrusted() else { return false }

        ShortcutSender.postRightClickAtCurrentLocation()

        let pollDelaysMs = [70, 60, 60]
        for delayMs in pollDelaysMs {
            try? await Task.sleep(for: .milliseconds(delayMs))
            if triggerCopyImageMenuItemIfOpen() {
                return true
            }
        }

        ShortcutSender.sendEscape()
        return false
    }

    // MARK: - Helpers

    private static func isImageUnderCursor() -> Bool {
        guard let pt = CGEvent(source: nil)?.location else { return false }
        let systemWide = AXUIElementCreateSystemWide()
        var hitElement: AXUIElement?
        let status = AXUIElementCopyElementAtPosition(systemWide, Float(pt.x), Float(pt.y), &hitElement)
        guard status == .success, let hit = hitElement else { return false }

        var current: AXUIElement? = hit
        for _ in 0..<3 {
            guard let el = current else { break }
            if copyStringAttribute(el, attribute: kAXRoleAttribute as CFString) == "AXImage" {
                return true
            }
            current = copyElementAttribute(el, attribute: kAXParentAttribute as CFString)
        }
        return false
    }

    @MainActor
    private static func triggerCopyImageMenuItemIfOpen() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication else { return false }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)

        if let menu = findOpenMenu(in: appElement, depth: 0) {
            return pressCopyImageItem(in: menu)
        }
        return false
    }

    private static func findOpenMenu(in element: AXUIElement, depth: Int) -> AXUIElement? {
        if depth > 3 { return nil }
        if copyStringAttribute(element, attribute: kAXRoleAttribute as CFString) == "AXMenu" {
            return element
        }

        if depth == 0 {
            let windows = copyElementArrayAttribute(element, attribute: kAXWindowsAttribute as CFString)
            for window in windows {
                if let found = findOpenMenu(in: window, depth: depth + 1) {
                    return found
                }
            }
        }

        let children = copyElementArrayAttribute(element, attribute: kAXChildrenAttribute as CFString)
        for child in children {
            if let found = findOpenMenu(in: child, depth: depth + 1) {
                return found
            }
        }
        return nil
    }

    private static func pressCopyImageItem(in menu: AXUIElement) -> Bool {
        let items = copyElementArrayAttribute(menu, attribute: kAXChildrenAttribute as CFString)
        for item in items {
            let role = copyStringAttribute(item, attribute: kAXRoleAttribute as CFString)
            guard role == "AXMenuItem" else { continue }
            guard let title = copyStringAttribute(item, attribute: kAXTitleAttribute as CFString)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            else { continue }

            if copyImageMenuTitles.contains(title), isElementEnabled(item) {
                return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
            }
        }
        return false
    }

    private static func isElementEnabled(_ element: AXUIElement) -> Bool {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, kAXEnabledAttribute as CFString, &value)
        if status == .success, let enabled = value as? Bool {
            return enabled
        }
        return true
    }

    private static func resolveFocusedElement() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        if let element = copyElementAttribute(systemWide, attribute: kAXFocusedUIElementAttribute as CFString) {
            return element
        }

        if let app = NSWorkspace.shared.frontmostApplication {
            let appElement = AXUIElementCreateApplication(app.processIdentifier)
            if let element = copyElementAttribute(appElement, attribute: kAXFocusedUIElementAttribute as CFString) {
                return element
            }
        }
        return nil
    }

    private static func hasSelectedText(on element: AXUIElement) -> Bool {
        if let selectedText = copyStringAttribute(element, attribute: kAXSelectedTextAttribute as CFString),
           !selectedText.isEmpty {
            return true
        }

        var rangeRef: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef)
        if status == .success, let valueRef = rangeRef, CFGetTypeID(valueRef) == AXValueGetTypeID() {
            let axValue = unsafeDowncast(valueRef, to: AXValue.self)
            if AXValueGetType(axValue) == .cfRange {
                var range = CFRange()
                if AXValueGetValue(axValue, .cfRange, &range), range.length > 0 {
                    return true
                }
            }
        }

        return false
    }

    private static func determineEditability(on element: AXUIElement, role: String?) -> Bool? {
        if let role, editableRoles.contains(role) {
            return true
        }

        var isSettable = DarwinBoolean(false)
        if AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &isSettable) == .success,
           isSettable.boolValue {
            return true
        }

        var editableRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, "AXEditable" as CFString, &editableRef) == .success,
           let editableBool = editableRef as? Bool,
           editableBool {
            return true
        }

        if let role, nonEditableRoles.contains(role) {
            return false
        }

        return nil
    }

    private static func copyElementAttribute(_ element: AXUIElement, attribute: CFString) -> AXUIElement? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private static func copyElementArrayAttribute(_ element: AXUIElement, attribute: CFString) -> [AXUIElement] {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success, let array = value as? [AnyObject] else {
            return []
        }
        return array.compactMap { item in
            let ref: CFTypeRef = item
            guard CFGetTypeID(ref) == AXUIElementGetTypeID() else { return nil }
            return unsafeDowncast(ref, to: AXUIElement.self)
        }
    }

    private static func copyStringAttribute(_ element: AXUIElement, attribute: CFString) -> String? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success else { return nil }
        return value as? String
    }
}
