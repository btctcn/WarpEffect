import CoreGraphics
import QuartzCore

/// Builds the `CATransform3D` that places one segment on the arc.
///
/// The order of operations is significant and matches the effect's model:
/// enable perspective (set `m34`), move the segment to its point on the arc
/// (translate in Y along the surface, in Z into the screen), then tilt it so it
/// lies tangent to the arc (rotate around x).
public struct WarpTransform: Sendable {
    /// Viewing distance for the perspective term (`m34 = 1 / perspective`).
    /// Smaller values give a sharper, wide-angle look; larger values flatten
    /// towards an orthographic projection.
    public let perspective: CGFloat
    /// `+1` bends the band towards one edge, `-1` mirrors it.
    public let sign: CGFloat

    public init(perspective: CGFloat = 250, sign: CGFloat = 1) {
        self.perspective = perspective
        self.sign = sign
    }

    public func transform(for segment: WarpSegment, arcHeight: CGFloat) -> CATransform3D {
        var t = CATransform3DIdentity
        t.m34 = 1 / perspective
        t = CATransform3DTranslate(
            t,
            0,
            sign * segment.arcPoint.x * arcHeight,
            (1 - segment.arcPoint.y) * arcHeight
        )
        t = CATransform3DRotate(t, -sign * segment.angle, 1, 0, 0)
        return t
    }
}
