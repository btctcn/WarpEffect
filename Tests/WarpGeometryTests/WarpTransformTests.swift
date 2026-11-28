import XCTest
import CoreGraphics
import QuartzCore
import WarpGeometry

final class WarpTransformTests: XCTestCase {
    private let segment = WarpSegment(angle: 0.3, length: 20, arcPoint: CGPoint(x: 0.5, y: 0.8))

    private func elements(of t: CATransform3D) -> [CGFloat] {
        [t.m11, t.m12, t.m13, t.m14,
         t.m21, t.m22, t.m23, t.m24,
         t.m31, t.m32, t.m33, t.m34,
         t.m41, t.m42, t.m43, t.m44]
    }

    func testPerspectiveTermIsApplied() {
        let t = WarpTransform(perspective: 250, sign: 1).transform(for: segment, arcHeight: 60)
        // Rotating around x after setting m34 scales the perspective term by
        // cos(angle) — the composed matrix folds the rotation into that element.
        XCTAssertEqual(t.m34, (1.0 / 250) * cos(segment.angle), accuracy: 1e-12)
        XCTAssertNotEqual(t.m34, 0)
    }

    func testTransformsAreFinite() {
        let layout = WarpLayout.compute(segmentCount: 8, arcHeight: 60)
        let builder = WarpTransform(perspective: 250, sign: 1)
        for seg in layout.segments {
            let t = builder.transform(for: seg, arcHeight: layout.arcHeight)
            for value in elements(of: t) { XCTAssertTrue(value.isFinite) }
        }
    }

    func testSignMirrorsTheBend() {
        let plus = WarpTransform(perspective: 250, sign: 1).transform(for: segment, arcHeight: 60)
        let minus = WarpTransform(perspective: 250, sign: -1).transform(for: segment, arcHeight: 60)
        XCTAssertNotEqual(elements(of: plus), elements(of: minus))
    }

    func testPerspectiveScalesWithInverseViewingDistance() {
        let near = WarpTransform(perspective: 100, sign: 1).transform(for: segment, arcHeight: 60)
        let far = WarpTransform(perspective: 1000, sign: 1).transform(for: segment, arcHeight: 60)
        XCTAssertEqual(near.m34, 10 * far.m34, accuracy: 1e-12)
        XCTAssertEqual(near.m34, (1.0 / 100) * cos(segment.angle), accuracy: 1e-12)
        XCTAssertEqual(far.m34, (1.0 / 1000) * cos(segment.angle), accuracy: 1e-12)
    }

    /// A point on a segment's rect, offset `(dx, dy)` from the rect's center,
    /// in the segment layer's space (row-vector convention:
    /// `p' = [dx, dy, 0, 1] · M`).
    private func transformed(_ t: CATransform3D, dx: CGFloat = 0, dy: CGFloat = 0) -> [CGFloat] {
        [t.m11 * dx + t.m21 * dy + t.m41,
         t.m12 * dx + t.m22 * dy + t.m42,
         t.m13 * dx + t.m23 * dy + t.m43,
         t.m14 * dx + t.m24 * dy + t.m44]
    }

    /// Edge offsets along the bend axis: horizontal bands extend in y,
    /// vertical bands in x.
    private func offset(_ distance: CGFloat, axis: WarpAxis) -> (dx: CGFloat, dy: CGFloat) {
        axis == .vertical ? (distance, 0) : (0, distance)
    }

    func testAdjacentChordsShareEdges() {
        for sign: CGFloat in [1, -1] {
            for axis in [WarpAxis.horizontal, .vertical] {
                let layout = WarpLayout.compute(segmentCount: 9, arcHeight: 60)
                let builder = WarpTransform(perspective: 250, sign: sign)
                let transforms = layout.segments.map {
                    builder.transform(for: $0, arcHeight: layout.arcHeight, axis: axis)
                }

                // Every container has the same center and size, so the seam is
                // a single shared edge: if the chords did not line up exactly,
                // the background would show through as thin black stripes. A
                // mirrored strip (`sign = -1`) lays the content edges the other
                // way round, so the meeting pair swaps.
                for index in 0..<(transforms.count - 1) {
                    let length = layout.segments[index].length
                    let start = offset(length / 2, axis: axis)
                    let end = offset(-length / 2, axis: axis)
                    let tail = transformed(transforms[index], dx: start.dx, dy: start.dy)
                    let head = transformed(transforms[index + 1], dx: end.dx, dy: end.dy)
                    let nextStart = transformed(transforms[index + 1], dx: start.dx, dy: start.dy)
                    let mirrorTail = transformed(transforms[index], dx: end.dx, dy: end.dy)
                    let (a, b) = sign > 0 ? (tail, head) : (mirrorTail, nextStart)
                    for (x, y) in zip(a, b) {
                        XCTAssertEqual(x, y, accuracy: 1e-9, "seam \(index)/\(index + 1), sign \(sign), \(axis)")
                    }
                }
            }
        }
    }

    func testFirstChordTipRecedesByTheArcHeight() {
        for axis in [WarpAxis.horizontal, .vertical] {
            let layout = WarpLayout.compute(segmentCount: 9, arcHeight: 60)
            let first = layout.segments[0]
            let t = WarpTransform(perspective: 250, sign: 1)
                .transform(for: first, arcHeight: layout.arcHeight, axis: axis)

            // Segment 0 is the rolled tip: it sits at the band origin but
            // `arcHeight` deep, so the sheet curves away from the viewer and
            // the homogeneous w picks up the depth.
            let edge = offset(-first.length / 2, axis: axis)
            let point = transformed(t, dx: edge.dx, dy: edge.dy)
            let w = 1 + layout.arcHeight / 250
            for (component, expected) in zip(point, [CGFloat(0), 0, layout.arcHeight, w]) {
                XCTAssertEqual(component, expected, accuracy: 1e-9, "\(axis)")
            }
        }
    }

    func testLastChordJunctionStaysInTheFlatPlane() {
        let layout = WarpLayout.compute(segmentCount: 9, arcHeight: 60)
        let last = layout.segments[layout.segments.count - 1]
        let t = WarpTransform(perspective: 250, sign: 1).transform(for: last, arcHeight: layout.arcHeight)

        // The far edge of the band is where the flat content continues, so it
        // must lie in the plane `z = 0` and exactly `arcHeight` from the tip.
        let point = transformed(t, dy: last.length / 2)
        XCTAssertEqual(point[1], layout.arcHeight, accuracy: 1e-9)
        XCTAssertEqual(point[2], 0, accuracy: 1e-9)
    }

    func testVerticalAxisIsHorizontalAxisWithXAndYSwapped() {
        let layout = WarpLayout.compute(segmentCount: 7, arcHeight: 50)
        let builder = WarpTransform(perspective: 250, sign: 1)
        for segment in layout.segments {
            let horizontal = builder.transform(for: segment, arcHeight: layout.arcHeight)
            let vertical = builder.transform(for: segment, arcHeight: layout.arcHeight, axis: .vertical)
            let h = transformed(horizontal, dy: 12)
            let v = transformed(vertical, dx: 12)
            XCTAssertEqual(v[0], h[1], accuracy: 1e-12)
            XCTAssertEqual(v[1], h[0], accuracy: 1e-12)
            XCTAssertEqual(v[2], h[2], accuracy: 1e-12)
            XCTAssertEqual(v[3], h[3], accuracy: 1e-12)
        }
    }
}
