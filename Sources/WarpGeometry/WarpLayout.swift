import CoreGraphics

/// Geometry of a warped band: ordered chords from the flat edge towards the
/// bent edge, plus the height they occupy when laid out flat.
public struct WarpLayout: Sendable {
    public let segments: [WarpSegment]
    public let arcHeight: CGFloat

    /// Sum of the chord lengths — the flat height before the band is bent.
    public var flatHeight: CGFloat {
        segments.reduce(0) { $0 + $1.length }
    }

    /// Splits a quarter circle into `segmentCount` equal chords.
    ///
    /// Segment `0` is the outermost chord; its `arcPoint` starts at the top of
    /// the arc `(0, 1)`. Increasing `segmentCount` makes the bend smoother at
    /// the cost of more portal views.
    public static func compute(segmentCount: Int, arcHeight: CGFloat) -> WarpLayout {
        let count = max(1, segmentCount)
        let step = CGFloat.pi / 2 / CGFloat(count)
        let segments: [WarpSegment] = (0..<count).map { i in
            let a = CGFloat.pi / 2 - CGFloat(i + 1) * step
            let end = CGPoint(x: cos(a), y: sin(a))
            let start = CGPoint(x: cos(a + step), y: sin(a + step))
            let dx = end.x - start.x
            let dy = end.y - start.y
            return WarpSegment(
                angle: atan2(dy, dx),
                length: hypot(dx, dy) * arcHeight,
                arcPoint: start
            )
        }
        return WarpLayout(segments: segments, arcHeight: arcHeight)
    }

    public init(segments: [WarpSegment], arcHeight: CGFloat) {
        self.segments = segments
        self.arcHeight = arcHeight
    }
}
