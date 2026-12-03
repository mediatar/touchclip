import Foundation

public enum GestureEvent: Sendable, Equatable {
    case firstTapDetected
    case doubleTapTriggered
    case enterTriggered
    case screenshotTriggered
}

public enum RecognizerPhase: String, Sendable, Equatable {
    case idle
    case anchorHeld
    case firstTapDown
    case awaitingSecondTap
    case secondTapDown
    case cooldown
    case suppressed
}

public final class TipDoubleTapRecognizer {
    private struct Point2D: Equatable {
        var x: Float
        var y: Float
    }

    private enum State {
        case idle
        case anchorHeld(anchorId: Int32, downTime: Double, lastPos: Point2D)
        case firstTapDown(
            anchorId: Int32,
            anchorDownTime: Double,
            tapperId: Int32,
            tapDownTime: Double,
            tapDownPos: Point2D,
            tapMaxDisp: Float,
            anchorStartPos: Point2D,
            anchorMaxDisp: Float,
            invalidated: Bool
        )
        case awaitingSecondTap(
            anchorId: Int32,
            anchorDownTime: Double,
            anchorLastPos: Point2D,
            firstTapUpTime: Double,
            firstTapPos: Point2D
        )
        case secondTapDown(
            anchorId: Int32,
            anchorDownTime: Double,
            tapperId: Int32,
            tapDownTime: Double,
            tapDownPos: Point2D,
            tapMaxDisp: Float,
            anchorStartPos: Point2D,
            anchorMaxDisp: Float,
            firstTapPos: Point2D,
            invalidated: Bool,
            anchorLiftedAt: Double?
        )
        case cooldown(until: Double)
        case suppressedUntilTwoUp
        case suppressedUntilReset
    }

    public var config: RecognizerConfig
    private var state: State = .idle
    private var trackedActiveIds: Set<Int32> = []
    private var ignoredEdgeIds: Set<Int32> = []

    public init(config: RecognizerConfig = RecognizerConfig()) {
        self.config = config
    }

    public var phase: RecognizerPhase {
        switch state {
        case .idle:
            return .idle
        case .anchorHeld:
            return .anchorHeld
        case .firstTapDown:
            return .firstTapDown
        case .awaitingSecondTap:
            return .awaitingSecondTap
        case .secondTapDown:
            return .secondTapDown
        case .cooldown:
            return .cooldown
        case .suppressedUntilTwoUp, .suppressedUntilReset:
            return .suppressed
        }
    }

    public func reset() {
        state = .idle
        trackedActiveIds.removeAll()
        ignoredEdgeIds.removeAll()
    }

    public func processFrame(contacts: [TouchContact], timestamp: Double) -> GestureEvent? {
        let rawActive = contacts.filter(\.isActiveTouch)
        let rawIds = Set(rawActive.map(\.pathIndex))
        ignoredEdgeIds.formIntersection(rawIds)
        trackedActiveIds.formIntersection(rawIds)

        for contact in rawActive where !trackedActiveIds.contains(contact.pathIndex) {
            trackedActiveIds.insert(contact.pathIndex)
            if !config.isInsideActiveZone(x: contact.x, y: contact.y) {
                ignoredEdgeIds.insert(contact.pathIndex)
            }
        }

        let active = rawActive.filter {
            !ignoredEdgeIds.contains($0.pathIndex) && config.isInsideActiveZone(x: $0.x, y: $0.y)
        }

        if active.count >= 3 {
            state = .suppressedUntilReset
            return nil
        }

        switch active.count {
        case 0:
            return handleZeroContacts(timestamp: timestamp)
        case 1:
            return handleOneContact(active[0], timestamp: timestamp)
        case 2:
            return handleTwoContacts(active[0], active[1], timestamp: timestamp)
        default:
            state = .suppressedUntilReset
            return nil
        }
    }

    // MARK: - Frame Handlers

    private func handleZeroContacts(timestamp: Double) -> GestureEvent? {
        switch state {
        case let .secondTapDown(
            _, _, _, tapDownTime, tapDownPos, tapMaxDisp, _, anchorMaxDisp, firstTapPos, invalidated, anchorLiftedAt
        ):
            let anchorOk: Bool
            if let liftedAt = anchorLiftedAt {
                anchorOk = (timestamp - liftedAt) <= config.anchorLiftGraceWindow
            } else {
                // Anchor and tapper lifted together in this exact frame
                anchorOk = true
            }

            let tapDuration = timestamp - tapDownTime
            let isValid = anchorOk
                && !invalidated
                && tapDuration >= config.minTapDuration
                && tapDuration <= config.maxTapDuration
                && tapMaxDisp <= config.maxTapMovement
                && anchorMaxDisp <= config.maxAnchorDriftDuringTap
                && distance(tapDownPos, firstTapPos) <= config.maxTapPairDistance

            if isValid {
                state = .cooldown(until: timestamp + config.cooldownDuration)
                return .doubleTapTriggered
            }
            state = .idle
            return nil

        case let .cooldown(until):
            if timestamp >= until {
                state = .idle
            }
            return nil

        default:
            state = .idle
            return nil
        }
    }

    private func handleOneContact(_ c: TouchContact, timestamp: Double) -> GestureEvent? {
        let pos = Point2D(x: c.x, y: c.y)

        switch state {
        case .idle, .suppressedUntilTwoUp, .suppressedUntilReset:
            state = .anchorHeld(anchorId: c.pathIndex, downTime: timestamp, lastPos: pos)
            return nil

        case let .cooldown(until):
            if timestamp >= until {
                state = .anchorHeld(anchorId: c.pathIndex, downTime: timestamp, lastPos: pos)
            }
            return nil

        case let .anchorHeld(anchorId, downTime, _):
            if c.pathIndex == anchorId {
                state = .anchorHeld(anchorId: anchorId, downTime: downTime, lastPos: pos)
            } else {
                state = .anchorHeld(anchorId: c.pathIndex, downTime: timestamp, lastPos: pos)
            }
            return nil

        case let .firstTapDown(
            anchorId, anchorDownTime, _, tapDownTime, tapDownPos, tapMaxDisp, anchorStartPos, anchorMaxDisp, invalidated
        ):
            guard c.pathIndex == anchorId else {
                // Anchor lifted before tapper
                state = .anchorHeld(anchorId: c.pathIndex, downTime: timestamp, lastPos: pos)
                return nil
            }

            let finalAnchorDisp = max(anchorMaxDisp, distance(pos, anchorStartPos))
            let tapDuration = timestamp - tapDownTime
            let validTap = !invalidated
                && tapDuration >= config.minTapDuration
                && tapDuration <= config.maxTapDuration
                && tapMaxDisp <= config.maxTapMovement
                && finalAnchorDisp <= config.maxAnchorDriftDuringTap

            if validTap {
                state = .awaitingSecondTap(
                    anchorId: anchorId,
                    anchorDownTime: anchorDownTime,
                    anchorLastPos: pos,
                    firstTapUpTime: timestamp,
                    firstTapPos: tapDownPos
                )
                return .firstTapDetected
            } else {
                state = .anchorHeld(anchorId: anchorId, downTime: anchorDownTime, lastPos: pos)
                return nil
            }

        case let .awaitingSecondTap(anchorId, anchorDownTime, _, firstTapUpTime, firstTapPos):
            guard c.pathIndex == anchorId else {
                state = .anchorHeld(anchorId: c.pathIndex, downTime: timestamp, lastPos: pos)
                return nil
            }
            if timestamp - firstTapUpTime > config.maxInterTapInterval {
                state = .anchorHeld(anchorId: anchorId, downTime: anchorDownTime, lastPos: pos)
            } else {
                state = .awaitingSecondTap(
                    anchorId: anchorId,
                    anchorDownTime: anchorDownTime,
                    anchorLastPos: pos,
                    firstTapUpTime: firstTapUpTime,
                    firstTapPos: firstTapPos
                )
            }
            return nil

        case let .secondTapDown(
            anchorId, anchorDownTime, tapperId, tapDownTime, tapDownPos, tapMaxDisp, anchorStartPos, anchorMaxDisp, firstTapPos, invalidated, anchorLiftedAt
        ):
            if c.pathIndex == anchorId && anchorLiftedAt == nil {
                let finalAnchorDisp = max(anchorMaxDisp, distance(pos, anchorStartPos))
                let tapDuration = timestamp - tapDownTime
                let validTap = !invalidated
                    && tapDuration >= config.minTapDuration
                    && tapDuration <= config.maxTapDuration
                    && tapMaxDisp <= config.maxTapMovement
                    && finalAnchorDisp <= config.maxAnchorDriftDuringTap
                    && distance(tapDownPos, firstTapPos) <= config.maxTapPairDistance

                if validTap {
                    state = .cooldown(until: timestamp + config.cooldownDuration)
                    return .doubleTapTriggered
                } else {
                    state = .anchorHeld(anchorId: anchorId, downTime: anchorDownTime, lastPos: pos)
                    return nil
                }
            } else if c.pathIndex == tapperId {
                // Anchor lifted slightly early while tapper is still down
                let newTapMaxDisp = max(tapMaxDisp, distance(pos, tapDownPos))
                let liftedTime = anchorLiftedAt ?? timestamp
                if timestamp - liftedTime > config.anchorLiftGraceWindow {
                    state = .anchorHeld(anchorId: tapperId, downTime: liftedTime, lastPos: pos)
                } else {
                    let stillInvalid = invalidated || (timestamp - tapDownTime > config.maxTapDuration) || (newTapMaxDisp > config.maxTapMovement)
                    state = .secondTapDown(
                        anchorId: anchorId,
                        anchorDownTime: anchorDownTime,
                        tapperId: tapperId,
                        tapDownTime: tapDownTime,
                        tapDownPos: tapDownPos,
                        tapMaxDisp: newTapMaxDisp,
                        anchorStartPos: anchorStartPos,
                        anchorMaxDisp: anchorMaxDisp,
                        firstTapPos: firstTapPos,
                        invalidated: stillInvalid,
                        anchorLiftedAt: liftedTime
                    )
                }
                return nil
            } else {
                state = .anchorHeld(anchorId: c.pathIndex, downTime: timestamp, lastPos: pos)
                return nil
            }
        }
    }

    private func handleTwoContacts(_ c1: TouchContact, _ c2: TouchContact, timestamp: Double) -> GestureEvent? {
        switch state {
        case .idle, .suppressedUntilTwoUp, .suppressedUntilReset:
            state = .suppressedUntilTwoUp
            return nil

        case let .cooldown(until):
            if timestamp < until {
                return nil
            }
            // Cooldown expired while 2 contacts are present; suppress until back to <=1
            state = .suppressedUntilTwoUp
            return nil

        case let .anchorHeld(anchorId, anchorDownTime, _):
            guard let (anchor, tapper) = splitAnchorAndTapper(c1, c2, anchorId: anchorId) else {
                state = .suppressedUntilTwoUp
                return nil
            }
            if timestamp - anchorDownTime < config.minAnchorHoldBeforeTap {
                state = .suppressedUntilTwoUp
                return nil
            }
            let anchorPos = Point2D(x: anchor.x, y: anchor.y)
            let tapperPos = Point2D(x: tapper.x, y: tapper.y)
            state = .firstTapDown(
                anchorId: anchor.pathIndex,
                anchorDownTime: anchorDownTime,
                tapperId: tapper.pathIndex,
                tapDownTime: timestamp,
                tapDownPos: tapperPos,
                tapMaxDisp: 0,
                anchorStartPos: anchorPos,
                anchorMaxDisp: 0,
                invalidated: false
            )
            return nil

        case let .firstTapDown(
            anchorId, anchorDownTime, tapperId, tapDownTime, tapDownPos, tapMaxDisp, anchorStartPos, anchorMaxDisp, invalidated
        ):
            guard let (anchor, tapper) = pairMatching(c1, c2, anchorId: anchorId, tapperId: tapperId) else {
                state = .suppressedUntilTwoUp
                return nil
            }
            let newTapDisp = max(tapMaxDisp, distance(Point2D(x: tapper.x, y: tapper.y), tapDownPos))
            let newAnchorDisp = max(anchorMaxDisp, distance(Point2D(x: anchor.x, y: anchor.y), anchorStartPos))
            let isInvalid = invalidated
                || (timestamp - tapDownTime > config.maxTapDuration)
                || newTapDisp > config.maxTapMovement
                || newAnchorDisp > config.maxAnchorDriftDuringTap

            state = .firstTapDown(
                anchorId: anchorId,
                anchorDownTime: anchorDownTime,
                tapperId: tapperId,
                tapDownTime: tapDownTime,
                tapDownPos: tapDownPos,
                tapMaxDisp: newTapDisp,
                anchorStartPos: anchorStartPos,
                anchorMaxDisp: newAnchorDisp,
                invalidated: isInvalid
            )
            return nil

        case let .awaitingSecondTap(anchorId, anchorDownTime, _, firstTapUpTime, firstTapPos):
            guard let (anchor, tapper) = splitAnchorAndTapper(c1, c2, anchorId: anchorId) else {
                state = .suppressedUntilTwoUp
                return nil
            }
            let anchorPos = Point2D(x: anchor.x, y: anchor.y)
            let tapperPos = Point2D(x: tapper.x, y: tapper.y)

            if timestamp - firstTapUpTime <= config.maxInterTapInterval {
                state = .secondTapDown(
                    anchorId: anchor.pathIndex,
                    anchorDownTime: anchorDownTime,
                    tapperId: tapper.pathIndex,
                    tapDownTime: timestamp,
                    tapDownPos: tapperPos,
                    tapMaxDisp: 0,
                    anchorStartPos: anchorPos,
                    anchorMaxDisp: 0,
                    firstTapPos: firstTapPos,
                    invalidated: false,
                    anchorLiftedAt: nil
                )
            } else {
                state = .firstTapDown(
                    anchorId: anchor.pathIndex,
                    anchorDownTime: anchorDownTime,
                    tapperId: tapper.pathIndex,
                    tapDownTime: timestamp,
                    tapDownPos: tapperPos,
                    tapMaxDisp: 0,
                    anchorStartPos: anchorPos,
                    anchorMaxDisp: 0,
                    invalidated: false
                )
            }
            return nil

        case let .secondTapDown(
            anchorId, anchorDownTime, tapperId, tapDownTime, tapDownPos, tapMaxDisp, anchorStartPos, anchorMaxDisp, firstTapPos, invalidated, anchorLiftedAt
        ):
            if anchorLiftedAt != nil {
                state = .suppressedUntilTwoUp
                return nil
            }
            guard let (anchor, tapper) = pairMatching(c1, c2, anchorId: anchorId, tapperId: tapperId) else {
                state = .suppressedUntilTwoUp
                return nil
            }
            let newTapDisp = max(tapMaxDisp, distance(Point2D(x: tapper.x, y: tapper.y), tapDownPos))
            let newAnchorDisp = max(anchorMaxDisp, distance(Point2D(x: anchor.x, y: anchor.y), anchorStartPos))
            let isInvalid = invalidated
                || (timestamp - tapDownTime > config.maxTapDuration)
                || newTapDisp > config.maxTapMovement
                || newAnchorDisp > config.maxAnchorDriftDuringTap

            state = .secondTapDown(
                anchorId: anchorId,
                anchorDownTime: anchorDownTime,
                tapperId: tapperId,
                tapDownTime: tapDownTime,
                tapDownPos: tapDownPos,
                tapMaxDisp: newTapDisp,
                anchorStartPos: anchorStartPos,
                anchorMaxDisp: newAnchorDisp,
                firstTapPos: firstTapPos,
                invalidated: isInvalid,
                anchorLiftedAt: nil
            )
            return nil
        }
    }

    // MARK: - Helpers

    private func splitAnchorAndTapper(_ c1: TouchContact, _ c2: TouchContact, anchorId: Int32) -> (anchor: TouchContact, tapper: TouchContact)? {
        if c1.pathIndex == anchorId {
            return (c1, c2)
        }
        if c2.pathIndex == anchorId {
            return (c2, c1)
        }
        return nil
    }

    private func pairMatching(_ c1: TouchContact, _ c2: TouchContact, anchorId: Int32, tapperId: Int32) -> (anchor: TouchContact, tapper: TouchContact)? {
        if c1.pathIndex == anchorId && c2.pathIndex == tapperId {
            return (c1, c2)
        }
        if c2.pathIndex == anchorId && c1.pathIndex == tapperId {
            return (c2, c1)
        }
        return nil
    }

    private func distance(_ a: Point2D, _ b: Point2D) -> Float {
        let dx = a.x - b.x
        let dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot()
    }
}
