import Foundation

public enum ClipboardAction: String, Sendable, Equatable {
    case copy
    case copyHoveredImage
    case paste
    case none
}

public enum SelectionState: String, Sendable, Equatable {
    case hasSelection
    case definitelyEmpty
    case unknown
}

public enum ClipboardContentValidator {
    public static func isMeaningful(text: String?, hasImage: Bool, hasFileURL: Bool) -> Bool {
        if hasImage || hasFileURL { return true }
        guard let text else { return false }
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public struct ActionContext: Sendable, Equatable {
    public var mode: GestureActionMode
    public var selectionState: SelectionState
    public var isFocusedElementEditable: Bool?
    public var isFocusedImage: Bool
    public var isHoveringImage: Bool
    public var isLeftMouseCurrentlyDown: Bool
    public var isActiveDrag: Bool
    public var secondsSinceSelectionMouseGesture: Double?
    public var selectionRecencyWindow: Double

    public var hasSelectedText: Bool {
        selectionState == .hasSelection
    }

    public init(
        mode: GestureActionMode = .smart,
        hasSelectedText: Bool = false,
        selectionState: SelectionState? = nil,
        isFocusedElementEditable: Bool? = nil,
        isFocusedImage: Bool = false,
        isHoveringImage: Bool = false,
        isLeftMouseCurrentlyDown: Bool = false,
        isActiveDrag: Bool = false,
        secondsSinceSelectionMouseGesture: Double? = nil,
        selectionRecencyWindow: Double = 6.0
    ) {
        self.mode = mode
        if let selectionState {
            self.selectionState = selectionState
        } else {
            self.selectionState = hasSelectedText ? .hasSelection : .unknown
        }
        self.isFocusedElementEditable = isFocusedElementEditable
        self.isFocusedImage = isFocusedImage
        self.isHoveringImage = isHoveringImage
        self.isLeftMouseCurrentlyDown = isLeftMouseCurrentlyDown
        self.isActiveDrag = isActiveDrag
        self.secondsSinceSelectionMouseGesture = secondsSinceSelectionMouseGesture
        self.selectionRecencyWindow = selectionRecencyWindow
    }
}

public struct ActionDecision: Sendable, Equatable {
    public let action: ClipboardAction
    public let reason: String
    public let shouldReleaseMouseFirst: Bool

    public init(action: ClipboardAction, reason: String, shouldReleaseMouseFirst: Bool) {
        self.action = action
        self.reason = reason
        self.shouldReleaseMouseFirst = shouldReleaseMouseFirst
    }
}

public enum ActionDecider {
    public static func decide(_ ctx: ActionContext) -> ActionDecision {
        switch ctx.mode {
        case .copyOnly:
            return ActionDecision(
                action: .copy,
                reason: "Режим «Только ⌘C»",
                shouldReleaseMouseFirst: ctx.isLeftMouseCurrentlyDown
            )

        case .pasteOnly:
            return ActionDecision(
                action: .paste,
                reason: "Режим «Только ⌘V»",
                shouldReleaseMouseFirst: false
            )

        case .smart:
            if ctx.selectionState == .hasSelection {
                return ActionDecision(
                    action: .copy,
                    reason: "Обнаружен выделенный текст (AX)",
                    shouldReleaseMouseFirst: ctx.isLeftMouseCurrentlyDown
                )
            }

            if ctx.isActiveDrag {
                return ActionDecision(
                    action: .copy,
                    reason: "Активное выделение перетаскиванием",
                    shouldReleaseMouseFirst: true
                )
            }

            if ctx.selectionState == .unknown,
               let elapsed = ctx.secondsSinceSelectionMouseGesture,
               elapsed <= ctx.selectionRecencyWindow,
               (ctx.isFocusedElementEditable != true || elapsed <= 2.5) {
                return ActionDecision(
                    action: .copy,
                    reason: "Недавнее выделение мышью",
                    shouldReleaseMouseFirst: ctx.isLeftMouseCurrentlyDown
                )
            }

            if ctx.isFocusedImage {
                return ActionDecision(
                    action: .copy,
                    reason: "Активное изображение",
                    shouldReleaseMouseFirst: false
                )
            }

            if ctx.isFocusedElementEditable == true {
                return ActionDecision(
                    action: .paste,
                    reason: "Фокус в поле ввода без выделения",
                    shouldReleaseMouseFirst: false
                )
            }

            if ctx.isHoveringImage {
                return ActionDecision(
                    action: .copyHoveredImage,
                    reason: "Изображение под курсором",
                    shouldReleaseMouseFirst: false
                )
            }

            if ctx.isFocusedElementEditable == false {
                return ActionDecision(
                    action: .none,
                    reason: "Нет выделения и фокус не в поле ввода",
                    shouldReleaseMouseFirst: false
                )
            }

            return ActionDecision(
                action: .paste,
                reason: "Поле ввода (эвристика без выделения)",
                shouldReleaseMouseFirst: false
            )
        }
    }
}
