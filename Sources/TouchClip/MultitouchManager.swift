import CMultitouchBridge
import Foundation
import TouchClipCore

private final class CallbackRegistry: @unchecked Sendable {
    static let shared = CallbackRegistry()
    private let lock = NSLock()
    private var handler: (@Sendable ([TouchContact], Double) -> Void)?

    func setHandler(_ newHandler: (@Sendable ([TouchContact], Double) -> Void)?) {
        lock.lock()
        handler = newHandler
        lock.unlock()
    }

    func dispatch(touches: UnsafePointer<MTTouch>?, count: Int32, timestamp: Double) {
        lock.lock()
        let currentHandler = handler
        lock.unlock()

        guard let currentHandler else { return }

        var contacts: [TouchContact] = []
        if let touches, count > 0 {
            contacts.reserveCapacity(Int(count))
            for i in 0..<Int(count) {
                contacts.append(TouchContact(mtTouch: touches[i]))
            }
        }
        currentHandler(contacts, timestamp)
    }
}

private let cFrameTrampoline: MTBridgeFrameHandler = { touches, count, timestamp, _ in
    CallbackRegistry.shared.dispatch(touches: touches, count: count, timestamp: timestamp)
}

final class MultitouchManager: @unchecked Sendable {
    func start(onFrame: @escaping @Sendable ([TouchContact], Double) -> Void) -> Int32 {
        CallbackRegistry.shared.setHandler(onFrame)
        return MTBridgeStart(cFrameTrampoline)
    }

    func stop() {
        MTBridgeStop()
        CallbackRegistry.shared.setHandler(nil)
    }

    func restart(onFrame: @escaping @Sendable ([TouchContact], Double) -> Void) -> Int32 {
        stop()
        return start(onFrame: onFrame)
    }

    var connectedDeviceCount: Int32 {
        MTBridgeDeviceCount()
    }
}
