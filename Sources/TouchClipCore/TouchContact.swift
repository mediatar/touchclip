import CMultitouchBridge

public struct TouchContact: Sendable, Equatable {
    public let pathIndex: Int32
    public let fingerID: Int32
    public let state: Int32
    public let x: Float
    public let y: Float
    public let size: Float

    /// States 3 (makeTouch) and 4 (touching) represent active physical contact with the trackpad.
    public var isActiveTouch: Bool {
        state == 3 || state == 4
    }

    public init(
        pathIndex: Int32,
        fingerID: Int32,
        state: Int32,
        x: Float,
        y: Float,
        size: Float = 1.0
    ) {
        self.pathIndex = pathIndex
        self.fingerID = fingerID
        self.state = state
        self.x = x
        self.y = y
        self.size = size
    }

    public init(mtTouch: MTTouch) {
        self.pathIndex = mtTouch.pathIndex
        self.fingerID = mtTouch.fingerID
        self.state = mtTouch.state
        self.x = mtTouch.normalizedVector.position.x
        self.y = mtTouch.normalizedVector.position.y
        self.size = mtTouch.zTotal
    }
}
