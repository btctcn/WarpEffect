import CoreGraphics

/// One straight chord of the warped band.
///
/// The band is modelled as a quarter circle split into equal arcs. Each arc is
/// replaced by its chord; the chord is a single flat 3D plane that will show one
/// horizontal slice of the source.
public struct WarpSegment: Hashable, Sendable {
    /// Tilt of the chord around the x-axis, in radians.
    public let angle: CGFloat
    /// Chord length in points (already scaled by the arc height).
    public let length: CGFloat
    /// Position of the chord's start on the unit arc, in `(cos, sin)` space.
    public let arcPoint: CGPoint

    public init(angle: CGFloat, length: CGFloat, arcPoint: CGPoint) {
        self.angle = angle
        self.length = length
        self.arcPoint = arcPoint
    }
}
