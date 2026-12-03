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
    private var mouseDownPoint: CGPoint?
    private var didDragThisPress = false
    private var lastSelectionGestureDate: Date?

    private let dragDistanceThreshold: CGFloat = 6.0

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
        didDragThisPress = false
        lock.unlock()

        if let existing {
            NSEvent.removeMonitor(existing)
        }
    }

    func snapshot() -> Snapshot {
        let systemLeftDown = CGEventSource.buttonState(.combinedSessionState, button: .left)

        lock.lock()
        let activeDrag = didDragThisPress && systemLeftDown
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
        mouseDownPoint = nil
        lock.unlock()
    }

    private func handleMouseEvent(_ event: NSEvent) {
        let loc = event.locationInWindow
        let clickCount = event.clickCount
        let type = event.type

        lock.lock()
        defer { lock.unlock() }

        switch type {
        case .leftMouseDown:
            mouseDownPoint = loc
            didDragThisPress = false
            if clickCount >= 2 {
                lastSelectionGestureDate = Date()
            } else {
                lastSelectionGestureDate = nil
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
            if didDragThisPress {
                lastSelectionGestureDate = Date()
            }
            mouseDownPoint = nil
            didDragThisPress = false

        default:
            break
        }
    }
}
