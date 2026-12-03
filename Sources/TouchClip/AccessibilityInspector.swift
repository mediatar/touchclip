import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import TouchClipCore

struct AccessibilitySnapshot: Sendable {
    let selectionState: SelectionState
    let isEditable: Bool?
    let isFocusedImage: Bool
    let isHoveringImage: Bool
    let role: String?

    var hasSelectedText: Bool {
        selectionState == .hasSelection
    }
}

enum AccessibilityInspector {
    private static let editableRoles: Set<String> = [
        "AXTextField",
        "AXTextArea",
        "AXComboBox",
        "AXSearchField"
    ]

    private static let editableSubroles: Set<String> = [
        "AXSearchField",
        "AXSecureTextField",
        "AXContentEditable"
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
        "AXDisclosureTriangle",
        "AXWebArea",
        "AXStaticText",
        "AXLink",
        "AXHeading",
        "AXDocument",
        "AXScrollArea",
        "AXList",
        "AXTable",
        "AXOutline",
        "AXCell",
        "AXRow"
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

    static func enableManualAccessibilityForFrontmostApp() {
        guard isTrusted(), let app = NSWorkspace.shared.frontmostApplication else { return }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    static func inspectFocusedElement() -> AccessibilitySnapshot {
        guard isTrusted() else {
            return AccessibilitySnapshot(
                selectionState: .unknown,
                isEditable: nil,
                isFocusedImage: false,
                isHoveringImage: false,
                role: nil
            )
        }

        enableManualAccessibilityForFrontmostApp()

        let hitElement = elementUnderCursor()
        let hoveringImage = hitElement.map { isImageInHierarchy(startingAt: $0) } ?? false
        let focused = resolveFocusedElement()

        var state = focused.map { selectionStateInHierarchy(startingAt: $0) } ?? .unknown
        if state != .hasSelection, let hit = hitElement {
            let hitState = selectionStateInHierarchy(startingAt: hit)
            if hitState == .hasSelection {
                state = .hasSelection
            } else if state == .unknown && hitState == .definitelyEmpty {
                state = .definitelyEmpty
            }
        }

        guard let focused else {
            return AccessibilitySnapshot(
                selectionState: state,
                isEditable: nil,
                isFocusedImage: false,
                isHoveringImage: hoveringImage,
                role: nil
            )
        }

        let role = copyStringAttribute(focused, attribute: kAXRoleAttribute as CFString)
        let editable = determineEditability(on: focused, role: role)

        return AccessibilitySnapshot(
            selectionState: state,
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

    private static func elementUnderCursor() -> AXUIElement? {
        guard let pt = CGEvent(source: nil)?.location else { return nil }
        let systemWide = AXUIElementCreateSystemWide()
        var hitElement: AXUIElement?
        let status = AXUIElementCopyElementAtPosition(systemWide, Float(pt.x), Float(pt.y), &hitElement)
        guard status == .success else { return nil }
        return hitElement
    }

    private static func isImageInHierarchy(startingAt element: AXUIElement) -> Bool {
        var current: AXUIElement? = element
        for _ in 0..<3 {
            guard let el = current else { break }
            if copyStringAttribute(el, attribute: kAXRoleAttribute as CFString) == "AXImage" {
                return true
            }
            current = copyElementAttribute(el, attribute: kAXParentAttribute as CFString)
        }
        return false
    }

    private static func selectionStateInHierarchy(startingAt element: AXUIElement) -> SelectionState {
        var current: AXUIElement? = element
        var firstSawEmpty = false
        for idx in 0..<4 {
            guard let el = current else { break }
            let state = selectionState(on: el)
            if state == .hasSelection {
                return .hasSelection
            }
            if idx == 0 && state == .definitelyEmpty {
                firstSawEmpty = true
            }
            current = copyElementAttribute(el, attribute: kAXParentAttribute as CFString)
        }
        return firstSawEmpty ? .definitelyEmpty : .unknown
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

    private static func selectionState(on element: AXUIElement) -> SelectionState {
        var sawEmptyText = false
        if let selectedText = copyStringAttribute(element, attribute: kAXSelectedTextAttribute as CFString) {
            if !selectedText.isEmpty {
                return .hasSelection
            }
            sawEmptyText = true
        }

        var sawZeroRange = false
        var rangeRef: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef)
        if status == .success, let valueRef = rangeRef, CFGetTypeID(valueRef) == AXValueGetTypeID() {
            let axValue = unsafeDowncast(valueRef, to: AXValue.self)
            if AXValueGetType(axValue) == .cfRange {
                var range = CFRange()
                if AXValueGetValue(axValue, .cfRange, &range) {
                    if range.length > 0 {
                        return .hasSelection
                    }
                    sawZeroRange = true
                }
            }
        }

        var markerRangeRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, "AXSelectedTextMarkerRange" as CFString, &markerRangeRef) == .success,
           let markerRange = markerRangeRef {
            var stringRef: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(
                element,
                "AXStringForTextMarkerRange" as CFString,
                markerRange,
                &stringRef
            ) == .success,
               let text = stringRef as? String {
                if !text.isEmpty {
                    return .hasSelection
                }
                sawEmptyText = true
            }
        }

        if sawZeroRange || sawEmptyText {
            return .definitelyEmpty
        }

        return .unknown
    }

    private static func determineEditability(on element: AXUIElement, role: String?) -> Bool? {
        if let role, editableRoles.contains(role) {
            return true
        }

        if let subrole = copyStringAttribute(element, attribute: kAXSubroleAttribute as CFString),
           editableSubroles.contains(subrole) {
            return true
        }

        var isSelectedTextSettable = DarwinBoolean(false)
        if AXUIElementIsAttributeSettable(element, kAXSelectedTextAttribute as CFString, &isSelectedTextSettable) == .success,
           isSelectedTextSettable.boolValue {
            return true
        }

        var isValueSettable = DarwinBoolean(false)
        if AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &isValueSettable) == .success,
           isValueSettable.boolValue {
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
