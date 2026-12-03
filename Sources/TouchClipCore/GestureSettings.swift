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
    public var edgeMargin: Float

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
        edgeMargin: Float = 0.15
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
        self.edgeMargin = edgeMargin
    }

    public func isInsideActiveZone(x: Float, y: Float) -> Bool {
        let m = max(0, min(edgeMargin, 0.45))
        return x >= m && x <= (1.0 - m) && y >= m && y <= (1.0 - m)
    }
}
