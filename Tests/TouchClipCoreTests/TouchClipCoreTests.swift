import CMultitouchBridge
import Testing
@testable import TouchClipCore

private func makeContact(
    pathIndex: Int32,
    state: Int32 = 4,
    x: Float = 0.5,
    y: Float = 0.5
) -> TouchContact {
    TouchContact(pathIndex: pathIndex, fingerID: pathIndex, state: state, x: x, y: y)
}

@Suite("TouchClipCore Tests")
struct TouchClipCoreTests {
    @Test("MTTouch ABI size is 96 bytes")
    func mtTouchSize() {
        #expect(MemoryLayout<MTTouch>.size == 96)
    }

    // MARK: - TipDoubleTapRecognizer Tests

    @Test("Basic 1-finger hold + 2nd finger double-tap triggers")
    func basicHoldAndDoubleTap() {
        let recognizer = TipDoubleTapRecognizer()
        let anchor = makeContact(pathIndex: 1, x: 0.3, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.6, y: 0.5)

        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.06) == nil)

        // Tap 1 down & up
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.14) == .firstTapDetected)

        // Tap 2 down & up
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.22) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.28) == .doubleTapTriggered)
    }

    @Test("Anchor drag-select movement followed by pause and double-tap triggers")
    func anchorDragThenDoubleTap() {
        let recognizer = TipDoubleTapRecognizer()

        // Anchor moves across trackpad while selecting text
        for step in 0...5 {
            let x = Float(0.2) + Float(step) * 0.05
            let c = makeContact(pathIndex: 1, x: x, y: 0.5)
            #expect(recognizer.processFrame(contacts: [c], timestamp: Double(step) * 0.03) == nil)
        }

        let settledAnchor = makeContact(pathIndex: 1, x: 0.45, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.65, y: 0.5)

        #expect(recognizer.processFrame(contacts: [settledAnchor, tapper], timestamp: 0.20) == nil)
        #expect(recognizer.processFrame(contacts: [settledAnchor], timestamp: 0.26) == .firstTapDetected)
        #expect(recognizer.processFrame(contacts: [settledAnchor, tapper], timestamp: 0.34) == nil)
        #expect(recognizer.processFrame(contacts: [settledAnchor], timestamp: 0.40) == .doubleTapTriggered)
    }

    @Test("Simultaneous 2-finger tap (right click) does NOT trigger")
    func simultaneousTwoFingerTapSuppressed() {
        let recognizer = TipDoubleTapRecognizer()
        let f1 = makeContact(pathIndex: 1, x: 0.4, y: 0.5)
        let f2 = makeContact(pathIndex: 2, x: 0.6, y: 0.5)

        // Both land in same frame, then lift, twice
        #expect(recognizer.processFrame(contacts: [f1, f2], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [], timestamp: 0.06) == nil)
        #expect(recognizer.processFrame(contacts: [f1, f2], timestamp: 0.15) == nil)
        #expect(recognizer.processFrame(contacts: [], timestamp: 0.21) == nil)

        // Even 1ms staggered simultaneous touch (< minAnchorHoldBeforeTap) should not trigger
        #expect(recognizer.processFrame(contacts: [f1], timestamp: 0.50) == nil)
        #expect(recognizer.processFrame(contacts: [f1, f2], timestamp: 0.51) == nil)
        #expect(recognizer.processFrame(contacts: [f1], timestamp: 0.57) == nil)
    }

    @Test("Two-finger scroll where both fingers move does NOT trigger")
    func twoFingerScrollSuppressed() {
        let recognizer = TipDoubleTapRecognizer()
        let f1 = makeContact(pathIndex: 1, x: 0.4, y: 0.3)
        #expect(recognizer.processFrame(contacts: [f1], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [f1], timestamp: 0.07) == nil)

        // Both fingers scroll downward significantly
        #expect(recognizer.processFrame(contacts: [f1, makeContact(pathIndex: 2, x: 0.55, y: 0.3)], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [makeContact(pathIndex: 1, x: 0.4, y: 0.45), makeContact(pathIndex: 2, x: 0.55, y: 0.45)], timestamp: 0.14) == nil)
        #expect(recognizer.processFrame(contacts: [makeContact(pathIndex: 1, x: 0.4, y: 0.45)], timestamp: 0.16) == nil)

        // Second quick touch + move
        #expect(recognizer.processFrame(contacts: [makeContact(pathIndex: 1, x: 0.4, y: 0.45), makeContact(pathIndex: 2, x: 0.55, y: 0.45)], timestamp: 0.22) == nil)
        #expect(recognizer.processFrame(contacts: [makeContact(pathIndex: 1, x: 0.4, y: 0.60), makeContact(pathIndex: 2, x: 0.55, y: 0.60)], timestamp: 0.28) == nil)
        #expect(recognizer.processFrame(contacts: [makeContact(pathIndex: 1, x: 0.4, y: 0.60)], timestamp: 0.30) == nil)
    }

    @Test("Two-finger pinch does NOT trigger")
    func twoFingerPinchSuppressed() {
        let recognizer = TipDoubleTapRecognizer()
        let anchor = makeContact(pathIndex: 1, x: 0.3, y: 0.5)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, makeContact(pathIndex: 2, x: 0.7, y: 0.5)], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, makeContact(pathIndex: 2, x: 0.55, y: 0.5)], timestamp: 0.13) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.15) == nil)
    }

    @Test("Three-finger touch suppresses gesture")
    func threeFingerTouchSuppressed() {
        let recognizer = TipDoubleTapRecognizer()
        let f1 = makeContact(pathIndex: 1, x: 0.2, y: 0.5)
        let f2 = makeContact(pathIndex: 2, x: 0.5, y: 0.5)
        let f3 = makeContact(pathIndex: 3, x: 0.8, y: 0.5)

        #expect(recognizer.processFrame(contacts: [f1], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [f1, f2], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [f1, f2, f3], timestamp: 0.10) == nil)
        #expect(recognizer.phase == .suppressed)
        #expect(recognizer.processFrame(contacts: [f1], timestamp: 0.15) == nil)
        #expect(recognizer.phase == .anchorHeld)
    }

    @Test("Slow tap exceeding maxTapDuration does NOT count")
    func slowTapRejected() {
        let recognizer = TipDoubleTapRecognizer()
        let anchor = makeContact(pathIndex: 1, x: 0.3, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.6, y: 0.5)

        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.08) == nil)
        // Held for 0.35s (> 0.28s)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.43) == nil)

        // Follow with one fast tap - should count only as firstTapDetected, not doubleTapTriggered
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.50) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.56) == .firstTapDetected)
    }

    @Test("Expired inter-tap interval resets Tap 1, and next two taps trigger")
    func expiredInterTapInterval() {
        let recognizer = TipDoubleTapRecognizer()
        let anchor = makeContact(pathIndex: 1, x: 0.3, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.6, y: 0.5)

        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.14) == .firstTapDetected)

        // Wait 0.60s (> 0.40s) before next tap -> treated as new Tap 1
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.74) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.80) == .firstTapDetected)

        // Quick Tap 2 -> triggers!
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.90) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.96) == .doubleTapTriggered)
    }

    @Test("Cooldown prevents triple-tap from double-firing")
    func cooldownPreventsDoubleFire() {
        let recognizer = TipDoubleTapRecognizer()
        let anchor = makeContact(pathIndex: 1, x: 0.3, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.6, y: 0.5)

        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.13) == .firstTapDetected)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.20) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.25) == .doubleTapTriggered)

        // Immediate 3rd and 4th taps during 0.35s cooldown should not trigger
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.32) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.37) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.44) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.49) == nil)
    }

    @Test("Anchor lift after Tap 1 cancels gesture")
    func anchorLiftAfterFirstTapCancels() {
        let recognizer = TipDoubleTapRecognizer()
        let anchor = makeContact(pathIndex: 1, x: 0.3, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.6, y: 0.5)

        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.13) == .firstTapDetected)

        // Anchor lifts completely
        #expect(recognizer.processFrame(contacts: [], timestamp: 0.18) == nil)
        #expect(recognizer.phase == .idle)

        // New single finger + tap should start over from Tap 1
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.22) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.28) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.33) == .firstTapDetected)
    }

    @Test("Anchor lifting simultaneously or within grace window of Tap 2 still triggers")
    func anchorLiftGraceOnSecondTap() {
        let recognizer = TipDoubleTapRecognizer()
        let anchor = makeContact(pathIndex: 1, x: 0.3, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.6, y: 0.5)

        // Case A: Simultaneous lift on Tap 2
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.13) == .firstTapDetected)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.20) == nil)
        #expect(recognizer.processFrame(contacts: [], timestamp: 0.25) == .doubleTapTriggered)

        // Case B: Anchor lifts 20ms before tapper lifts on Tap 2 (after cooldown)
        recognizer.reset()
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 1.00) == nil)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 1.08) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 1.13) == .firstTapDetected)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 1.20) == nil)
        #expect(recognizer.processFrame(contacts: [tapper], timestamp: 1.24) == nil)
        #expect(recognizer.processFrame(contacts: [], timestamp: 1.26) == .doubleTapTriggered)
    }

    @Test("Contacts on trackpad edges (left, right, top, bottom) are ignored")
    func edgeContactsIgnored() {
        let recognizer = TipDoubleTapRecognizer()
        let centerAnchor = makeContact(pathIndex: 1, x: 0.4, y: 0.5)
        let edgePositions: [(Float, Float)] = [
            (0.05, 0.50), // left edge
            (0.92, 0.50), // right edge
            (0.50, 0.08), // bottom edge
            (0.50, 0.90)  // top edge
        ]

        for (i, (ex, ey)) in edgePositions.enumerated() {
            let base = Double(i) * 1.0
            let edgeTapper = makeContact(pathIndex: 2, x: ex, y: ey)
            #expect(recognizer.processFrame(contacts: [centerAnchor], timestamp: base + 0.00) == nil)
            #expect(recognizer.processFrame(contacts: [centerAnchor, edgeTapper], timestamp: base + 0.08) == nil)
            #expect(recognizer.processFrame(contacts: [centerAnchor], timestamp: base + 0.13) == nil)
            #expect(recognizer.processFrame(contacts: [centerAnchor, edgeTapper], timestamp: base + 0.20) == nil)
            #expect(recognizer.processFrame(contacts: [centerAnchor], timestamp: base + 0.25) == nil)
            recognizer.reset()
        }
    }

    @Test("Palm resting on edge + center finger tapping twice does NOT trigger")
    func palmOnEdgePlusCenterTapsIgnored() {
        let recognizer = TipDoubleTapRecognizer()
        let edgePalm = makeContact(pathIndex: 1, x: 0.05, y: 0.3)
        let centerFinger = makeContact(pathIndex: 2, x: 0.45, y: 0.5)

        #expect(recognizer.processFrame(contacts: [edgePalm], timestamp: 0.00) == nil)
        #expect(recognizer.phase == .idle)
        #expect(recognizer.processFrame(contacts: [edgePalm, centerFinger], timestamp: 0.10) == nil)
        #expect(recognizer.processFrame(contacts: [edgePalm], timestamp: 0.15) == nil)
        #expect(recognizer.processFrame(contacts: [edgePalm, centerFinger], timestamp: 0.22) == nil)
        #expect(recognizer.processFrame(contacts: [edgePalm], timestamp: 0.27) == nil)
    }

    @Test("Contact starting in edge zone and sliding inward remains ignored until liftoff")
    func edgeStartSlidingInwardStaysIgnored() {
        let recognizer = TipDoubleTapRecognizer()
        let centerAnchor = makeContact(pathIndex: 1, x: 0.45, y: 0.5)

        #expect(recognizer.processFrame(contacts: [centerAnchor], timestamp: 0.00) == nil)
        // Tapper starts at edge x = 0.08, then moves inward to x = 0.30
        #expect(recognizer.processFrame(contacts: [centerAnchor, makeContact(pathIndex: 2, x: 0.08, y: 0.5)], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [centerAnchor, makeContact(pathIndex: 2, x: 0.30, y: 0.5)], timestamp: 0.11) == nil)
        #expect(recognizer.processFrame(contacts: [centerAnchor], timestamp: 0.14) == nil)

        // Second tap also starts on edge and slides in -> still ignored
        #expect(recognizer.processFrame(contacts: [centerAnchor, makeContact(pathIndex: 2, x: 0.10, y: 0.5)], timestamp: 0.22) == nil)
        #expect(recognizer.processFrame(contacts: [centerAnchor, makeContact(pathIndex: 2, x: 0.30, y: 0.5)], timestamp: 0.25) == nil)
        #expect(recognizer.processFrame(contacts: [centerAnchor], timestamp: 0.28) == nil)
    }

    @Test("Valid center gesture still triggers while ignored palm rests on edge")
    func centerGestureWorksAlongsideIgnoredEdgePalm() {
        let recognizer = TipDoubleTapRecognizer()
        let edgePalm = makeContact(pathIndex: 9, x: 0.04, y: 0.25)
        let anchor = makeContact(pathIndex: 1, x: 0.35, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.60, y: 0.5)

        #expect(recognizer.processFrame(contacts: [edgePalm, anchor], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [edgePalm, anchor, tapper], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [edgePalm, anchor], timestamp: 0.13) == .firstTapDetected)
        #expect(recognizer.processFrame(contacts: [edgePalm, anchor, tapper], timestamp: 0.21) == nil)
        #expect(recognizer.processFrame(contacts: [edgePalm, anchor], timestamp: 0.26) == .doubleTapTriggered)
    }

    @Test("Ultra-short capacitive bounce (< minTapDuration) is rejected")
    func ultraShortBounceRejected() {
        let recognizer = TipDoubleTapRecognizer()
        let anchor = makeContact(pathIndex: 1, x: 0.35, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.60, y: 0.5)

        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.00) == nil)
        // 8ms bounce (< 15ms)
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.080) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.088) == nil)

        // Followed by one normal tap -> counts only as firstTapDetected
        #expect(recognizer.processFrame(contacts: [anchor, tapper], timestamp: 0.160) == nil)
        #expect(recognizer.processFrame(contacts: [anchor], timestamp: 0.210) == .firstTapDetected)
    }

    // MARK: - TwoHoldDoubleTapRecognizer (Enter) Tests

    @Test("2 resting fingers + 3rd finger double-tap triggers Enter")
    func enterGestureTriggers() {
        let r = TwoHoldDoubleTapRecognizer()
        let a1 = makeContact(pathIndex: 1, x: 0.30, y: 0.5)
        let a2 = makeContact(pathIndex: 2, x: 0.50, y: 0.5)
        let t = makeContact(pathIndex: 3, x: 0.70, y: 0.5)

        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [a1, a2, t], timestamp: 0.22) == nil)
        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.28) == nil)
        #expect(r.phase == .awaitingSecondTap)
        #expect(r.processFrame(contacts: [a1, a2, t], timestamp: 0.36) == nil)
        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.42) == .enterTriggered)
    }

    @Test("Single tap of 3rd finger does not trigger Enter")
    func enterSingleTapIgnored() {
        let r = TwoHoldDoubleTapRecognizer()
        let a1 = makeContact(pathIndex: 1, x: 0.30, y: 0.5)
        let a2 = makeContact(pathIndex: 2, x: 0.50, y: 0.5)
        let t = makeContact(pathIndex: 3, x: 0.70, y: 0.5)

        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [a1, a2, t], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.26) == nil)
        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.90) == nil)
        #expect(r.phase == .idle)
    }

    @Test("Three fingers landing together (3-finger gesture) do NOT trigger Enter")
    func enterSimultaneousThreeFingersIgnored() {
        let r = TwoHoldDoubleTapRecognizer()
        let a1 = makeContact(pathIndex: 1, x: 0.30, y: 0.5)
        let a2 = makeContact(pathIndex: 2, x: 0.50, y: 0.5)
        let t = makeContact(pathIndex: 3, x: 0.70, y: 0.5)

        #expect(r.processFrame(contacts: [a1, a2, t], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [], timestamp: 0.06) == nil)
        #expect(r.processFrame(contacts: [a1, a2, t], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [], timestamp: 0.26) == nil)
        #expect(r.phase == .idle)
    }

    @Test("Moving anchors (3-finger swipe) do NOT trigger Enter")
    func enterMovingAnchorsIgnored() {
        let r = TwoHoldDoubleTapRecognizer()
        let t = makeContact(pathIndex: 3, x: 0.70, y: 0.5)

        #expect(r.processFrame(contacts: [makeContact(pathIndex: 1, x: 0.30, y: 0.4), makeContact(pathIndex: 2, x: 0.50, y: 0.4)], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [makeContact(pathIndex: 1, x: 0.30, y: 0.4), makeContact(pathIndex: 2, x: 0.50, y: 0.4), t], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [makeContact(pathIndex: 1, x: 0.30, y: 0.6), makeContact(pathIndex: 2, x: 0.50, y: 0.6), t], timestamp: 0.24) == nil)
        #expect(r.processFrame(contacts: [makeContact(pathIndex: 1, x: 0.30, y: 0.6), makeContact(pathIndex: 2, x: 0.50, y: 0.6)], timestamp: 0.28) == nil)
        #expect(r.phase == .idle)
    }

    @Test("Edge touches are ignored by Enter gesture")
    func enterEdgeTapperIgnored() {
        let r = TwoHoldDoubleTapRecognizer()
        let a1 = makeContact(pathIndex: 1, x: 0.30, y: 0.5)
        let a2 = makeContact(pathIndex: 2, x: 0.50, y: 0.5)
        let edge = makeContact(pathIndex: 3, x: 0.95, y: 0.5)

        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [a1, a2, edge], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.26) == nil)
        #expect(r.processFrame(contacts: [a1, a2, edge], timestamp: 0.34) == nil)
        #expect(r.processFrame(contacts: [a1, a2], timestamp: 0.40) == nil)
        #expect(r.phase == .idle)
    }

    @Test("1-finger copy/paste gesture does not trigger Enter and vice versa")
    func enterAndCopyPasteAreIndependent() {
        let enter = TwoHoldDoubleTapRecognizer()
        let anchor = makeContact(pathIndex: 1, x: 0.3, y: 0.5)
        let tapper = makeContact(pathIndex: 2, x: 0.6, y: 0.5)

        #expect(enter.processFrame(contacts: [anchor], timestamp: 0.00) == nil)
        #expect(enter.processFrame(contacts: [anchor, tapper], timestamp: 0.20) == nil)
        #expect(enter.processFrame(contacts: [anchor], timestamp: 0.26) == nil)
        #expect(enter.processFrame(contacts: [anchor, tapper], timestamp: 0.34) == nil)
        #expect(enter.processFrame(contacts: [anchor], timestamp: 0.40) == nil)
    }

    // MARK: - ThreeHoldDoubleTapRecognizer (Screenshot) Tests

    @Test("3 resting fingers + 4th finger double-tap triggers Screenshot")
    func screenshotGestureTriggers() {
        let r = ThreeHoldDoubleTapRecognizer()
        let a1 = makeContact(pathIndex: 1, x: 0.25, y: 0.5)
        let a2 = makeContact(pathIndex: 2, x: 0.40, y: 0.5)
        let a3 = makeContact(pathIndex: 3, x: 0.55, y: 0.5)
        let t = makeContact(pathIndex: 4, x: 0.72, y: 0.5)

        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3, t], timestamp: 0.22) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.28) == nil)
        #expect(r.phase == .awaitingSecondTap)
        #expect(r.processFrame(contacts: [a1, a2, a3, t], timestamp: 0.36) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.42) == .screenshotTriggered)
    }

    @Test("Single tap of 4th finger does not trigger Screenshot")
    func screenshotSingleTapIgnored() {
        let r = ThreeHoldDoubleTapRecognizer()
        let a1 = makeContact(pathIndex: 1, x: 0.25, y: 0.5)
        let a2 = makeContact(pathIndex: 2, x: 0.40, y: 0.5)
        let a3 = makeContact(pathIndex: 3, x: 0.55, y: 0.5)
        let t = makeContact(pathIndex: 4, x: 0.72, y: 0.5)

        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3, t], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.26) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.90) == nil)
        #expect(r.phase == .idle)
    }

    @Test("Four fingers landing together do NOT trigger Screenshot")
    func screenshotSimultaneousFourFingersIgnored() {
        let r = ThreeHoldDoubleTapRecognizer()
        let a1 = makeContact(pathIndex: 1, x: 0.25, y: 0.5)
        let a2 = makeContact(pathIndex: 2, x: 0.40, y: 0.5)
        let a3 = makeContact(pathIndex: 3, x: 0.55, y: 0.5)
        let t = makeContact(pathIndex: 4, x: 0.72, y: 0.5)

        #expect(r.processFrame(contacts: [a1, a2, a3, t], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [], timestamp: 0.06) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3, t], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [], timestamp: 0.26) == nil)
        #expect(r.phase == .idle)
    }

    @Test("Moving 3 anchors (4-finger swipe) do NOT trigger Screenshot")
    func screenshotMovingAnchorsIgnored() {
        let r = ThreeHoldDoubleTapRecognizer()
        let t = makeContact(pathIndex: 4, x: 0.72, y: 0.5)

        #expect(r.processFrame(contacts: [
            makeContact(pathIndex: 1, x: 0.25, y: 0.4),
            makeContact(pathIndex: 2, x: 0.40, y: 0.4),
            makeContact(pathIndex: 3, x: 0.55, y: 0.4)
        ], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [
            makeContact(pathIndex: 1, x: 0.25, y: 0.4),
            makeContact(pathIndex: 2, x: 0.40, y: 0.4),
            makeContact(pathIndex: 3, x: 0.55, y: 0.4),
            t
        ], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [
            makeContact(pathIndex: 1, x: 0.25, y: 0.6),
            makeContact(pathIndex: 2, x: 0.40, y: 0.6),
            makeContact(pathIndex: 3, x: 0.55, y: 0.6),
            t
        ], timestamp: 0.24) == nil)
        #expect(r.processFrame(contacts: [
            makeContact(pathIndex: 1, x: 0.25, y: 0.6),
            makeContact(pathIndex: 2, x: 0.40, y: 0.6),
            makeContact(pathIndex: 3, x: 0.55, y: 0.6)
        ], timestamp: 0.28) == nil)
        #expect(r.phase == .idle)
    }

    @Test("Edge touch by 4th finger is ignored by Screenshot gesture")
    func screenshotEdgeTapperIgnored() {
        let r = ThreeHoldDoubleTapRecognizer()
        let a1 = makeContact(pathIndex: 1, x: 0.25, y: 0.5)
        let a2 = makeContact(pathIndex: 2, x: 0.40, y: 0.5)
        let a3 = makeContact(pathIndex: 3, x: 0.55, y: 0.5)
        let edge = makeContact(pathIndex: 4, x: 0.94, y: 0.5)

        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.00) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3, edge], timestamp: 0.20) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.26) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3, edge], timestamp: 0.34) == nil)
        #expect(r.processFrame(contacts: [a1, a2, a3], timestamp: 0.40) == nil)
        #expect(r.phase == .idle)
    }

    @Test("1-finger and 2-finger gestures do not trigger Screenshot")
    func screenshotIndependentFromFewerFingers() {
        let screenshot = ThreeHoldDoubleTapRecognizer()
        let a1 = makeContact(pathIndex: 1, x: 0.30, y: 0.5)
        let a2 = makeContact(pathIndex: 2, x: 0.45, y: 0.5)
        let tapper = makeContact(pathIndex: 3, x: 0.65, y: 0.5)

        // 1+2
        #expect(screenshot.processFrame(contacts: [a1], timestamp: 0.00) == nil)
        #expect(screenshot.processFrame(contacts: [a1, tapper], timestamp: 0.20) == nil)
        #expect(screenshot.processFrame(contacts: [a1], timestamp: 0.26) == nil)
        #expect(screenshot.processFrame(contacts: [a1, tapper], timestamp: 0.34) == nil)
        #expect(screenshot.processFrame(contacts: [a1], timestamp: 0.40) == nil)

        // 2+2
        screenshot.reset()
        #expect(screenshot.processFrame(contacts: [a1, a2], timestamp: 1.00) == nil)
        #expect(screenshot.processFrame(contacts: [a1, a2, tapper], timestamp: 1.20) == nil)
        #expect(screenshot.processFrame(contacts: [a1, a2], timestamp: 1.26) == nil)
        #expect(screenshot.processFrame(contacts: [a1, a2, tapper], timestamp: 1.34) == nil)
        #expect(screenshot.processFrame(contacts: [a1, a2], timestamp: 1.40) == nil)
    }

    // MARK: - ActionDecider Tests

    @Test("Smart mode copies when text is selected, even inside editable field")
    func smartCopiesSelectedTextInEditableField() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: true,
                isFocusedElementEditable: true
            )
        )
        #expect(decision.action == .copy)
        #expect(decision.shouldReleaseMouseFirst == false)
    }

    @Test("Smart mode copies and releases mouse when actively dragging")
    func smartCopiesDuringActiveDrag() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: true,
                isLeftMouseCurrentlyDown: true,
                isActiveDrag: true
            )
        )
        #expect(decision.action == .copy)
        #expect(decision.shouldReleaseMouseFirst == true)
    }

    @Test("Smart mode copies after recent mouse drag selection within window")
    func smartCopiesAfterRecentSelection() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: nil,
                secondsSinceSelectionMouseGesture: 1.2
            )
        )
        #expect(decision.action == .copy)
    }

    @Test("Smart mode pastes in editable field without selection")
    func smartPastesInEditableField() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: true,
                secondsSinceSelectionMouseGesture: nil
            )
        )
        #expect(decision.action == .paste)
    }

    @Test("Smart mode pastes in ambiguous web/electron element without selection")
    func smartPastesInAmbiguousField() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: nil,
                secondsSinceSelectionMouseGesture: nil
            )
        )
        #expect(decision.action == .paste)
    }

    @Test("Smart mode skips non-editable control without selection")
    func smartSkipsNonEditableControl() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: false,
                secondsSinceSelectionMouseGesture: nil
            )
        )
        #expect(decision.action == .none)
    }

    @Test("Explicit copyOnly and pasteOnly modes override context")
    func explicitModes() {
        let copyDecision = ActionDecider.decide(
            ActionContext(mode: .copyOnly, hasSelectedText: false, isFocusedElementEditable: true, isLeftMouseCurrentlyDown: true)
        )
        #expect(copyDecision.action == .copy)
        #expect(copyDecision.shouldReleaseMouseFirst == true)

        let pasteDecision = ActionDecider.decide(
            ActionContext(mode: .pasteOnly, hasSelectedText: true, isFocusedElementEditable: false)
        )
        #expect(pasteDecision.action == .paste)
        #expect(pasteDecision.shouldReleaseMouseFirst == false)
    }

    @Test("Smart mode copies focused image without text selection")
    func smartCopiesFocusedImage() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: false,
                isFocusedImage: true
            )
        )
        #expect(decision.action == .copy)
        #expect(decision.shouldReleaseMouseFirst == false)
    }

    @Test("Smart mode copies hovered image on webpage when not in editable field")
    func smartCopiesHoveredImageOnWebpage() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: nil,
                isFocusedImage: false,
                isHoveringImage: true
            )
        )
        #expect(decision.action == .copyHoveredImage)
    }

    @Test("Smart mode pastes in editable field even if cursor hovers an image")
    func smartPastesInEditableFieldOverHoveredImage() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: true,
                isFocusedImage: false,
                isHoveringImage: true
            )
        )
        #expect(decision.action == .paste)
    }

    @Test("Smart mode prefers text selection copy over hovered image")
    func smartPrefersSelectedTextOverHoveredImage() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: true,
                isFocusedElementEditable: nil,
                isFocusedImage: false,
                isHoveringImage: true
            )
        )
        #expect(decision.action == .copy)
    }

    @Test("Smart mode pastes in editable field when mouse button is down without drag")
    func smartPastesOnStationaryMouseButtonDown() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: true,
                isLeftMouseCurrentlyDown: true,
                isActiveDrag: false
            )
        )
        #expect(decision.action == .paste)
        #expect(decision.shouldReleaseMouseFirst == false)
    }

    @Test("Smart mode respects 6s selection recency window when selectionState is unknown")
    func smartCopiesWithinSixSecondWindow() {
        let within = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                selectionState: .unknown,
                isFocusedElementEditable: false,
                secondsSinceSelectionMouseGesture: 4.5
            )
        )
        #expect(within.action == .copy)

        let expired = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                selectionState: .unknown,
                isFocusedElementEditable: false,
                secondsSinceSelectionMouseGesture: 7.5
            )
        )
        #expect(expired.action == .none)
    }

    @Test("Smart mode never copies in editable field when selectionState is definitelyEmpty even after recent drag")
    func smartDefinitelyEmptyInEditableFieldPastes() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                selectionState: .definitelyEmpty,
                isFocusedElementEditable: true,
                secondsSinceSelectionMouseGesture: 1.0
            )
        )
        #expect(decision.action == .paste)
    }

    @Test("Smart mode never copies on read-only page when selectionState is definitelyEmpty even after recent drag")
    func smartDefinitelyEmptyOnReadOnlyPageSkips() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                selectionState: .definitelyEmpty,
                isFocusedElementEditable: false,
                secondsSinceSelectionMouseGesture: 1.0
            )
        )
        #expect(decision.action == .none)
    }

    @Test("ClipboardContentValidator rejects empty/whitespace and accepts meaningful text, images, and files")
    func clipboardContentValidator() {
        #expect(ClipboardContentValidator.isMeaningful(text: nil, hasImage: false, hasFileURL: false) == false)
        #expect(ClipboardContentValidator.isMeaningful(text: "", hasImage: false, hasFileURL: false) == false)
        #expect(ClipboardContentValidator.isMeaningful(text: "   \n\t  ", hasImage: false, hasFileURL: false) == false)
        #expect(ClipboardContentValidator.isMeaningful(text: "hello", hasImage: false, hasFileURL: false) == true)
        #expect(ClipboardContentValidator.isMeaningful(text: nil, hasImage: true, hasFileURL: false) == true)
        #expect(ClipboardContentValidator.isMeaningful(text: nil, hasImage: false, hasFileURL: true) == true)
    }

    @Test("Smart mode never pastes on read-only webpage without selection")
    func smartSkipsReadOnlyWebpageWithoutSelection() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: false,
                isHoveringImage: false,
                secondsSinceSelectionMouseGesture: nil
            )
        )
        #expect(decision.action == .none)
    }

    @Test("Smart mode copies hovered image on read-only webpage")
    func smartCopiesHoveredImageOnReadOnlyWebpage() {
        let decision = ActionDecider.decide(
            ActionContext(
                mode: .smart,
                hasSelectedText: false,
                isFocusedElementEditable: false,
                isHoveringImage: true,
                secondsSinceSelectionMouseGesture: nil
            )
        )
        #expect(decision.action == .copyHoveredImage)
    }

    // MARK: - TrackpadActiveZone Tests

    @Test("Asymmetric 4-sided TrackpadActiveZone enforces exact margins")
    func asymmetricActiveZoneBounds() {
        let zone = TrackpadActiveZone(left: 0.25, right: 0.10, top: 0.05, bottom: 0.20, ignoreBottomCorners: false)

        #expect(zone.contains(x: 0.25, y: 0.50) == true)
        #expect(zone.contains(x: 0.24, y: 0.50) == false)
        #expect(zone.contains(x: 0.90, y: 0.50) == true)
        #expect(zone.contains(x: 0.91, y: 0.50) == false)
        #expect(zone.contains(x: 0.50, y: 0.95) == true)
        #expect(zone.contains(x: 0.50, y: 0.96) == false)
        #expect(zone.contains(x: 0.50, y: 0.20) == true)
        #expect(zone.contains(x: 0.50, y: 0.19) == false)
    }

    @Test("TrackpadActiveZone clamping keeps at least 20% active width and height")
    func activeZoneClamping() {
        let extreme = TrackpadActiveZone(left: 0.60, right: 0.60, top: 0.50, bottom: 0.50)
        let bounds = extreme.clampedBounds()

        #expect(bounds.left + bounds.right <= 0.8001)
        #expect(bounds.top + bounds.bottom <= 0.8001)
        #expect(extreme.contains(x: 0.50, y: 0.50) == true)
    }

    @Test("Bottom corners palm rejection excludes bottom corners while keeping top corners and center")
    func bottomCornersPalmRejection() {
        let zone = TrackpadActiveZone(left: 0.0, right: 0.0, top: 0.0, bottom: 0.0, ignoreBottomCorners: true)

        // Bottom-left and bottom-right rejected
        #expect(zone.contains(x: 0.12, y: 0.12) == false)
        #expect(zone.contains(x: 0.88, y: 0.12) == false)
        // Top-left, top-right, and center allowed
        #expect(zone.contains(x: 0.12, y: 0.88) == true)
        #expect(zone.contains(x: 0.88, y: 0.88) == true)
        #expect(zone.contains(x: 0.50, y: 0.50) == true)
    }

    @Test("All TrackpadZonePresets keep center active")
    func presetsKeepCenterActive() {
        for preset in TrackpadZonePreset.allCases {
            #expect(preset.zone.contains(x: 0.50, y: 0.50) == true)
        }
    }

    @Test("TipDoubleTapRecognizer uses asymmetric TrackpadActiveZone margins")
    func recognizerUsesAsymmetricZone() {
        let zone = TrackpadActiveZone(left: 0.22, right: 0.10, top: 0.10, bottom: 0.10)
        let recognizer = TipDoubleTapRecognizer(config: RecognizerConfig(activeZone: zone))

        // Left-side palm at x = 0.18 is inside ignored left margin (< 0.22)
        let leftPalm = makeContact(pathIndex: 1, x: 0.18, y: 0.50)
        let centerTapper = makeContact(pathIndex: 2, x: 0.50, y: 0.50)
        #expect(recognizer.processFrame(contacts: [leftPalm], timestamp: 0.00) == nil)
        #expect(recognizer.processFrame(contacts: [leftPalm, centerTapper], timestamp: 0.08) == nil)
        #expect(recognizer.processFrame(contacts: [leftPalm], timestamp: 0.13) == nil)
        #expect(recognizer.processFrame(contacts: [leftPalm, centerTapper], timestamp: 0.20) == nil)
        #expect(recognizer.processFrame(contacts: [leftPalm], timestamp: 0.25) == nil)

        recognizer.reset()

        // Anchor at x = 0.50, tapper on right side at x = 0.86 (allowed because right margin = 0.10 -> max 0.90)
        let centerAnchor = makeContact(pathIndex: 1, x: 0.50, y: 0.50)
        let rightTapper = makeContact(pathIndex: 2, x: 0.86, y: 0.50)
        #expect(recognizer.processFrame(contacts: [centerAnchor], timestamp: 1.00) == nil)
        #expect(recognizer.processFrame(contacts: [centerAnchor, rightTapper], timestamp: 1.08) == nil)
        #expect(recognizer.processFrame(contacts: [centerAnchor], timestamp: 1.13) == .firstTapDetected)
        #expect(recognizer.processFrame(contacts: [centerAnchor, rightTapper], timestamp: 1.21) == nil)
        #expect(recognizer.processFrame(contacts: [centerAnchor], timestamp: 1.26) == .doubleTapTriggered)
    }
}
