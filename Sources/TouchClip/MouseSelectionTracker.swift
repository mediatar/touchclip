import AppKit
import CoreGraphics
import Foundation

final class MouseSelectionTracker: @unchecked Sendable {
    struct Snapshot: Sendable {
        let isLeftMouseDown: Bool
        let isActiveDrag: Bool
        let secondsSinceSelection: Double?
    }

    private let lock = NSLock()
    private nonisolated(unsafe) var monitor: Any?

    // NSEvent global monitor state
    private var mouseDownPoint: CGPoint?
    private var mouseDownClickCount: Int = 0
    private var didDragThisPress = false

    // Hardware polling fallback state (runs at multitouch frame rate)
    private var polledButtonWasDown = false
    private var polledDownPoint: CGPoint?
    private var polledDidDrag = false
    private var polledLastUpTime: Date?
    private var polledLastUpPoint: CGPoint?
    private var polledWasDoubleClick = false

    private var lastSelectionGestureDate: Date?

    private let dragDistanceThreshold: CGFloat = 8.0

    func start() {
        lock.lock()
        let alreadyStarted = (monitor != nil)
        lock.unlock()
        guard !alreadyStarted else { return }

        let newMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            self?.handleMouseEvent(event)
        }

        lock.lock()
        monitor = newMonitor
        lock.unlock()
    }

    func stop() {
        lock.lock()
        let existing = monitor
        monitor = nil
        mouseDownPoint = nil
        mouseDownClickCount = 0
        didDragThisPress = false
        lock.unlock()

        if let existing {
            NSEvent.removeMonitor(existing)
        }
    }

    func restart() {
        stop()
        start()
    }

    func pollHardwareButtonState() {
        let isDown = CGEventSource.buttonState(.combinedSessionState, button: .left)
        let loc = CGEvent(source: nil)?.location ?? .zero
        let now = Date()

        lock.lock()
        defer { lock.unlock() }

        if isDown {
            if !polledButtonWasDown {
                polledButtonWasDown = true
                polledDownPoint = loc
                polledDidDrag = false

                if let prevUp = polledLastUpTime,
                   let prevPt = polledLastUpPoint,
                   now.timeIntervalSince(prevUp) <= 0.45,
                   hypot(loc.x - prevPt.x, loc.y - prevPt.y) <= 8.0 {
                    polledWasDoubleClick = true
                    lastSelectionGestureDate = now
                } else {
                    polledWasDoubleClick = false
                }
            } else if let start = polledDownPoint {
                if hypot(loc.x - start.x, loc.y - start.y) >= dragDistanceThreshold {
                    polledDidDrag = true
                    lastSelectionGestureDate = now
                }
            }
        } else if polledButtonWasDown {
            if polledDidDrag || polledWasDoubleClick {
                lastSelectionGestureDate = now
            } else if !didDragThisPress && mouseDownClickCount < 2 {
                lastSelectionGestureDate = nil
            }
            polledButtonWasDown = false
            polledDownPoint = nil
            polledDidDrag = false
            polledWasDoubleClick = false
            polledLastUpTime = now
            polledLastUpPoint = loc
        }
    }

    func snapshot() -> Snapshot {
        let systemLeftDown = CGEventSource.buttonState(.combinedSessionState, button: .left)

        lock.lock()
        let activeDrag = (didDragThisPress || polledDidDrag) && systemLeftDown
        let elapsed = lastSelectionGestureDate.map { Date().timeIntervalSince($0) }
        lock.unlock()

        return Snapshot(
            isLeftMouseDown: systemLeftDown,
            isActiveDrag: activeDrag,
            secondsSinceSelection: elapsed
        )
    }

    func clearRecentSelection() {
        lock.lock()
        lastSelectionGestureDate = nil
        didDragThisPress = false
        polledDidDrag = false
        mouseDownPoint = nil
        mouseDownClickCount = 0
        lock.unlock()
    }

    private func handleMouseEvent(_ event: NSEvent) {
        let loc = NSEvent.mouseLocation
        let clickCount = event.clickCount
        let type = event.type

        lock.lock()
        defer { lock.unlock() }

        switch type {
        case .leftMouseDown:
            mouseDownPoint = loc
            mouseDownClickCount = clickCount
            didDragThisPress = false
            if clickCount >= 2 {
                lastSelectionGestureDate = Date()
            }

        case .leftMouseDragged:
            if let start = mouseDownPoint {
                let dx = loc.x - start.x
                let dy = loc.y - start.y
                if hypot(dx, dy) >= dragDistanceThreshold {
                    didDragThisPress = true
                    lastSelectionGestureDate = Date()
                }
            }

        case .leftMouseUp:
            if didDragThisPress || mouseDownClickCount >= 2 {
                lastSelectionGestureDate = Date()
            } else {
                lastSelectionGestureDate = nil
            }
            mouseDownPoint = nil
            mouseDownClickCount = 0
            didDragThisPress = false

        default:
            break
        }
    }
}
