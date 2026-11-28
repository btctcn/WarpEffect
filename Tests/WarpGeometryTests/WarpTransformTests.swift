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

    /// A point on a segment's rect, offset `dy` from the rect's center, in the
    /// segment layer's space (row-vector convention: `p' = [0, dy, 0, 1] · M`).
    private func transformedOffset(_ t: CATransform3D, dy: CGFloat) -> [CGFloat] {
        [t.m21 * dy + t.m41,
         t.m22 * dy + t.m42,
         t.m23 * dy + t.m43,
         t.m24 * dy + t.m44]
    }

    func testAdjacentChordsShareEdges() {
        for sign: CGFloat in [1, -1] {
            let layout = WarpLayout.compute(segmentCount: 9, arcHeight: 60)
            let builder = WarpTransform(perspective: 250, sign: sign)
            let transforms = layout.segments.map { builder.transform(for: $0, arcHeight: layout.arcHeight) }

            // Every container has the same center and size, so the seam is a
            // single shared edge: if the chords did not line up exactly, the
            // background would show through as thin black stripes. A mirrored
            // strip (`sign = -1`) lays the content edges the other way round,
            // so the meeting pair swaps.
            for index in 0..<(transforms.count - 1) {
                let length = layout.segments[index].length
                let bottom = transformedOffset(transforms[index], dy: length / 2)
                let top = transformedOffset(transforms[index], dy: -length / 2)
                let nextBottom = transformedOffset(transforms[index + 1], dy: length / 2)
                let nextTop = transformedOffset(transforms[index + 1], dy: -length / 2)
                let (tail, head) = sign > 0 ? (bottom, nextTop) : (top, nextBottom)
                for (a, b) in zip(tail, head) {
                    XCTAssertEqual(a, b, accuracy: 1e-9, "seam \(index)/\(index + 1), sign \(sign)")
                }
            }
        }
    }

    func testFirstChordStartsAtTheArcPoint() {
        let layout = WarpLayout.compute(segmentCount: 9, arcHeight: 60)
        let first = layout.segments[0]
        let t = WarpTransform(perspective: 250, sign: 1).transform(for: first, arcHeight: layout.arcHeight)

        // Segment 0 starts at the top of the arc `(0, 1)`, i.e. `(y: 0, z: 0)`,
        // so its top edge must land exactly there.
        let edge = transformedOffset(t, dy: -first.length / 2)
        XCTAssertEqual(edge[0], 0, accuracy: 1e-9)
        XCTAssertEqual(edge[1], 0, accuracy: 1e-9)
        XCTAssertEqual(edge[2], 0, accuracy: 1e-9)
        XCTAssertEqual(edge[3], 1, accuracy: 1e-9)
    }
}
