import CoreGraphics
import QuartzCore

/// Orientation of the bend: horizontal bands for the top/bottom edges,
/// vertical bands for the left/right edges.
public enum WarpAxis: Sendable {
    /// Chords run along the view's width; the band bends across the height
    /// (rotation about the x-axis).
    case horizontal
    /// Chords run along the view's height; the band bends across the width
    /// (rotation about the y-axis).
    case vertical
}

/// Builds the `CATransform3D` that places one segment on the arc.
///
/// The sheet is a quarter circle standing on the plane of the flat part: the
/// chord at the flat junction lies at `z = 0` and the rolled tip recedes to
/// `z = radius`, so the roll curves *away* from the viewer and the flat page
/// continues seamlessly. (The opposite depth mapping makes the band bulge
/// towards the viewer and leaves the junction hanging behind the flat part.)
///
/// The order of operations is significant: enable perspective (set `m34`),
/// translate so the chord's *midpoint* lands on the arc (the chord is rotated
/// around its center, so its start edge reaches the arc point), then tilt it
/// so it lies tangent to the arc (rotate around the axis). Translating the
/// center rather than the edge is what keeps adjacent chords sharing an edge —
/// otherwise thin gaps show between slices.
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

    public func transform(
        for segment: WarpSegment,
        arcHeight: CGFloat,
        axis: WarpAxis = .horizontal
    ) -> CATransform3D {
        let horizontal = horizontalTransform(for: segment, arcHeight: arcHeight)
        switch axis {
        case .horizontal:
            return horizontal
        case .vertical:
            return Self.swappingXY(horizontal)
        }
    }

    private func horizontalTransform(for segment: WarpSegment, arcHeight: CGFloat) -> CATransform3D {
        var t = CATransform3DIdentity
        t.m34 = 1 / perspective
        let rotation = sign * segment.angle
        let half = segment.length / 2
        t = CATransform3DTranslate(
            t,
            0,
            sign * (segment.arcPoint.x * arcHeight + half * cos(rotation)),
            segment.arcPoint.y * arcHeight + sign * half * sin(rotation)
        )
        t = CATransform3DRotate(t, rotation, 1, 0, 0)
        return t
    }

    /// Conjugates the matrix with the x↔y reflection: a rotation about x
    /// becomes a rotation about y, translations in y become translations in
    /// x, and the perspective term survives unchanged. Same placement, same
    /// continuity, just rotated around the other axis.
    private static func swappingXY(_ t: CATransform3D) -> CATransform3D {
        var r = CATransform3DIdentity
        r.m11 = t.m22
        r.m12 = t.m21
        r.m13 = t.m23
        r.m14 = t.m24
        r.m21 = t.m12
        r.m22 = t.m11
        r.m23 = t.m13
        r.m24 = t.m14
        r.m31 = t.m32
        r.m32 = t.m31
        r.m33 = t.m33
        r.m34 = t.m34
        r.m41 = t.m42
        r.m42 = t.m41
        r.m43 = t.m43
        r.m44 = t.m44
        return r
    }
}
