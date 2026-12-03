import Foundation

/// Recognizes "`anchorCount` fingers resting + 1 additional finger double-tap".
public class MultiHoldDoubleTapRecognizer {
    private struct Seen {
        var time: Double
        var x: Float
        var y: Float
    }

    /// Resting anchor fingers must already be down this long before the tapping finger lands.
    private let anchorSettleTime: Double = 0.12

    public let anchorCount: Int
    public let triggerEvent: GestureEvent
    public var config: RecognizerConfig

    private var totalCount: Int { anchorCount + 1 }

    private var seen: [Int32: Seen] = [:]
    private var ignored: Set<Int32> = []

    private var tapId: Int32?
    private var tapAnchors: Set<Int32> = []
    private var tapAnchorStart: [Int32: (x: Float, y: Float)] = [:]
    private var tapDownTime: Double = 0
    private var tapDownPos: (x: Float, y: Float) = (0, 0)
    private var tapMaxDisp: Float = 0
    private var tapInvalid = false
    private var tapIsSecond = false

    private var awaiting = false
    private var awaitingAnchors: Set<Int32> = []
    private var firstTapUpTime: Double = 0
    private var firstTapPos: (x: Float, y: Float) = (0, 0)

    private var cooldownUntil: Double = 0

    public init(
        anchorCount: Int,
        triggerEvent: GestureEvent,
        config: RecognizerConfig = RecognizerConfig()
    ) {
        self.anchorCount = anchorCount
        self.triggerEvent = triggerEvent
        self.config = config
    }

    public var phase: RecognizerPhase {
        if tapId != nil {
            return tapIsSecond ? .secondTapDown : .firstTapDown
        }
        if awaiting {
            return .awaitingSecondTap
        }
        return .idle
    }

    public func reset() {
        seen.removeAll()
        ignored.removeAll()
        clearTapState()
        cooldownUntil = 0
    }

    public func processFrame(contacts: [TouchContact], timestamp: Double) -> GestureEvent? {
        let raw = contacts.filter(\.isActiveTouch)
        let rawIds = Set(raw.map(\.pathIndex))
        let previousIds = Set(seen.keys).union(ignored)
        let newIds = rawIds.subtracting(previousIds)

        seen = seen.filter { rawIds.contains($0.key) }
        ignored.formIntersection(rawIds)

        for c in raw {
            if var s = seen[c.pathIndex] {
                s.x = c.x
                s.y = c.y
                seen[c.pathIndex] = s
            } else if !ignored.contains(c.pathIndex) {
                if config.isInsideActiveZone(x: c.x, y: c.y) {
                    seen[c.pathIndex] = Seen(time: timestamp, x: c.x, y: c.y)
                } else {
                    ignored.insert(c.pathIndex)
                }
            }
        }

        let activeIds = Set(seen.keys)

        if timestamp < cooldownUntil {
            clearTapState()
            return nil
        }

        if activeIds.count > totalCount {
            clearTapState()
            return nil
        }

        if let tid = tapId {
            if activeIds.contains(tid), let tapSeen = seen[tid] {
                tapMaxDisp = max(tapMaxDisp, dist(tapSeen.x, tapSeen.y, tapDownPos.x, tapDownPos.y))
                if timestamp - tapDownTime > config.maxTapDuration || tapMaxDisp > config.maxTapMovement {
                    tapInvalid = true
                }

                if activeIds.count != totalCount || !tapAnchors.isSubset(of: activeIds) {
                    clearTapState()
                    return nil
                }

                for a in tapAnchors {
                    if let start = tapAnchorStart[a], let cur = seen[a],
                       dist(cur.x, cur.y, start.x, start.y) > config.maxAnchorDriftDuringTap {
                        tapInvalid = true
                    }
                }
                return nil
            }

            // Tapping finger lifted
            let duration = timestamp - tapDownTime
            let anchorsStillDown = tapAnchors.isSubset(of: activeIds)
            let valid = !tapInvalid
                && anchorsStillDown
                && duration >= config.minTapDuration
                && duration <= config.maxTapDuration
                && tapMaxDisp <= config.maxTapMovement
            let wasSecond = tapIsSecond
            let anchors = tapAnchors
            let downPos = tapDownPos

            tapId = nil
            tapAnchors = []
            tapAnchorStart = [:]
            tapInvalid = false
            tapIsSecond = false

            if valid {
                if wasSecond, dist(downPos.x, downPos.y, firstTapPos.x, firstTapPos.y) <= config.maxTapPairDistance {
                    awaiting = false
                    cooldownUntil = timestamp + config.cooldownDuration
                    return triggerEvent
                }
                awaiting = true
                awaitingAnchors = anchors
                firstTapUpTime = timestamp
                firstTapPos = downPos
            } else {
                awaiting = false
            }
            return nil
        }

        if awaiting {
            if timestamp - firstTapUpTime > config.maxInterTapInterval || !awaitingAnchors.isSubset(of: activeIds) {
                awaiting = false
            }
        }

        if activeIds.count == totalCount, newIds.count == 1, let newId = newIds.first, let newSeen = seen[newId] {
            let anchors = activeIds.subtracting([newId])
            let settled = anchors.allSatisfy { id in
                guard let s = seen[id] else { return false }
                return timestamp - s.time >= anchorSettleTime
            }
            if anchors.count == anchorCount, settled, !awaiting || awaitingAnchors == anchors {
                tapId = newId
                tapAnchors = anchors
                tapAnchorStart = [:]
                for a in anchors {
                    if let s = seen[a] {
                        tapAnchorStart[a] = (s.x, s.y)
                    }
                }
                tapDownTime = timestamp
                tapDownPos = (newSeen.x, newSeen.y)
                tapMaxDisp = 0
                tapInvalid = false
                tapIsSecond = awaiting
            }
        }

        return nil
    }

    private func clearTapState() {
        tapId = nil
        tapAnchors = []
        tapAnchorStart = [:]
        tapInvalid = false
        tapIsSecond = false
        awaiting = false
        awaitingAnchors = []
    }

    private func dist(_ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float) -> Float {
        let dx = x1 - x2
        let dy = y1 - y2
        return (dx * dx + dy * dy).squareRoot()
    }
}

/// Recognizes "two fingers resting + third finger double-tap" (used for Enter).
public final class TwoHoldDoubleTapRecognizer: MultiHoldDoubleTapRecognizer {
    public init(config: RecognizerConfig = RecognizerConfig()) {
        super.init(anchorCount: 2, triggerEvent: .enterTriggered, config: config)
    }
}

/// Recognizes "three fingers resting + fourth finger double-tap" (used for Area Screenshot).
public final class ThreeHoldDoubleTapRecognizer: MultiHoldDoubleTapRecognizer {
    public init(config: RecognizerConfig = RecognizerConfig()) {
        super.init(anchorCount: 3, triggerEvent: .screenshotTriggered, config: config)
    }
}
