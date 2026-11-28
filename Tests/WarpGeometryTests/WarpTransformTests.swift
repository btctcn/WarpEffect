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
}
