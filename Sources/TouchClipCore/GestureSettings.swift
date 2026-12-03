import Foundation

public enum GestureActionMode: String, CaseIterable, Sendable, Codable, Identifiable {
    case smart
    case copyOnly
    case pasteOnly

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .smart:
            return "Авто"
        case .copyOnly:
            return "Только ⌘C"
        case .pasteOnly:
            return "Только ⌘V"
        }
    }
}

public struct TrackpadActiveZone: Sendable, Equatable, Codable {
    public var left: Float
    public var right: Float
    public var top: Float
    public var bottom: Float
    public var ignoreBottomCorners: Bool

    public static let bottomCornerWidth: Float = 0.26
    public static let bottomCornerHeight: Float = 0.26

    public init(
        left: Float = 0.15,
        right: Float = 0.15,
        top: Float = 0.15,
        bottom: Float = 0.15,
        ignoreBottomCorners: Bool = false
    ) {
        self.left = left
        self.right = right
        self.top = top
        self.bottom = bottom
        self.ignoreBottomCorners = ignoreBottomCorners
    }

    public init(uniform margin: Float, ignoreBottomCorners: Bool = false) {
        self.left = margin
        self.right = margin
        self.top = margin
        self.bottom = margin
        self.ignoreBottomCorners = ignoreBottomCorners
    }

    public func clampedBounds() -> (left: Float, right: Float, top: Float, bottom: Float) {
        var l = max(0, min(left, 0.45))
        var r = max(0, min(right, 0.45))
        if l + r > 0.80 {
            let scale = 0.80 / (l + r)
            l *= scale
            r *= scale
        }

        var t = max(0, min(top, 0.45))
        var b = max(0, min(bottom, 0.45))
        if t + b > 0.80 {
            let scale = 0.80 / (t + b)
            t *= scale
            b *= scale
        }

        return (l, r, t, b)
    }

    /// Checks whether a normalized MultitouchSupport coordinate (x: 0 left..1 right, y: 0 bottom..1 top)
    /// falls inside the active trackpad zone.
    public func contains(x: Float, y: Float) -> Bool {
        let b = clampedBounds()
        guard x >= b.left && x <= (1.0 - b.right) && y >= b.bottom && y <= (1.0 - b.top) else {
            return false
        }

        if ignoreBottomCorners {
            let inBottomLeft = x < Self.bottomCornerWidth && y < Self.bottomCornerHeight
            let inBottomRight = x > (1.0 - Self.bottomCornerWidth) && y < Self.bottomCornerHeight
            if inBottomLeft || inBottomRight {
                return false
            }
        }

        return true
    }
}

public enum TrackpadZonePreset: String, CaseIterable, Sendable, Identifiable {
    case standard
    case rightHanded
    case leftHanded
    case centerStrict
    case full

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .standard: return "Стандарт"
        case .rightHanded: return "Правша"
        case .leftHanded: return "Левша"
        case .centerStrict: return "Центр"
        case .full: return "Весь тач"
        }
    }

    public var zone: TrackpadActiveZone {
        switch self {
        case .standard:
            return TrackpadActiveZone(left: 0.15, right: 0.15, top: 0.15, bottom: 0.15, ignoreBottomCorners: false)
        case .rightHanded:
            return TrackpadActiveZone(left: 0.22, right: 0.10, top: 0.10, bottom: 0.22, ignoreBottomCorners: true)
        case .leftHanded:
            return TrackpadActiveZone(left: 0.10, right: 0.22, top: 0.10, bottom: 0.22, ignoreBottomCorners: true)
        case .centerStrict:
            return TrackpadActiveZone(left: 0.25, right: 0.25, top: 0.22, bottom: 0.25, ignoreBottomCorners: false)
        case .full:
            return TrackpadActiveZone(left: 0.0, right: 0.0, top: 0.0, bottom: 0.0, ignoreBottomCorners: false)
        }
    }
}

public struct RecognizerConfig: Sendable, Equatable {
    public var minAnchorHoldBeforeTap: Double
    public var minTapDuration: Double
    public var maxTapDuration: Double
    public var maxInterTapInterval: Double
    public var maxTapMovement: Float
    public var maxAnchorDriftDuringTap: Float
    public var maxTapPairDistance: Float
    public var cooldownDuration: Double
    public var anchorLiftGraceWindow: Double
    public var activeZone: TrackpadActiveZone

    public init(
        minAnchorHoldBeforeTap: Double = 0.05,
        minTapDuration: Double = 0.015,
        maxTapDuration: Double = 0.28,
        maxInterTapInterval: Double = 0.40,
        maxTapMovement: Float = 0.07,
        maxAnchorDriftDuringTap: Float = 0.07,
        maxTapPairDistance: Float = 0.30,
        cooldownDuration: Double = 0.35,
        anchorLiftGraceWindow: Double = 0.04,
        edgeMargin: Float? = nil,
        activeZone: TrackpadActiveZone = TrackpadActiveZone()
    ) {
        self.minAnchorHoldBeforeTap = minAnchorHoldBeforeTap
        self.minTapDuration = minTapDuration
        self.maxTapDuration = maxTapDuration
        self.maxInterTapInterval = maxInterTapInterval
        self.maxTapMovement = maxTapMovement
        self.maxAnchorDriftDuringTap = maxAnchorDriftDuringTap
        self.maxTapPairDistance = maxTapPairDistance
        self.cooldownDuration = cooldownDuration
        self.anchorLiftGraceWindow = anchorLiftGraceWindow
        if let edgeMargin {
            self.activeZone = TrackpadActiveZone(uniform: edgeMargin)
        } else {
            self.activeZone = activeZone
        }
    }

    public func isInsideActiveZone(x: Float, y: Float) -> Bool {
        activeZone.contains(x: x, y: y)
    }
}
