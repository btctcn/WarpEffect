import XCTest
import CoreGraphics
import WarpGeometry

final class WarpLayoutTests: XCTestCase {
    func testSegmentCountIsClampedToAtLeastOne() {
        XCTAssertEqual(WarpLayout.compute(segmentCount: 0, arcHeight: 50).segments.count, 1)
        XCTAssertEqual(WarpLayout.compute(segmentCount: -3, arcHeight: 50).segments.count, 1)
    }

    func testProducesRequestedNumberOfSegments() {
        XCTAssertEqual(WarpLayout.compute(segmentCount: 8, arcHeight: 50).segments.count, 8)
    }

    func testArcPointsLieOnUnitCircle() {
        for segment in WarpLayout.compute(segmentCount: 8, arcHeight: 50).segments {
            XCTAssertEqual(hypot(segment.arcPoint.x, segment.arcPoint.y), 1, accuracy: 1e-9)
        }
    }

    func testFirstArcPointIsTopOfArc() {
        let first = WarpLayout.compute(segmentCount: 8, arcHeight: 50).segments[0]
        XCTAssertEqual(first.arcPoint.x, 0, accuracy: 1e-9)
        XCTAssertEqual(first.arcPoint.y, 1, accuracy: 1e-9)
    }

    func testChordLengthsAreEqual() {
        let lengths = WarpLayout.compute(segmentCount: 8, arcHeight: 50).segments.map(\.length)
        let reference = lengths[0]
        for length in lengths { XCTAssertEqual(length, reference, accuracy: 1e-9) }
    }

    func testAnglesAreWithinSmoothRange() {
        for segment in WarpLayout.compute(segmentCount: 8, arcHeight: 50).segments {
            XCTAssertGreaterThan(abs(segment.angle), 0)
            XCTAssertLessThan(abs(segment.angle), .pi / 2)
        }
    }

    func testFlatHeightMatchesChordSumFormula() {
        let count = 8
        let arcHeight: CGFloat = 50
        let layout = WarpLayout.compute(segmentCount: count, arcHeight: arcHeight)
        let step = CGFloat.pi / 2 / CGFloat(count)
        let expected = arcHeight * CGFloat(count) * 2 * sin(step / 2)
        XCTAssertEqual(layout.flatHeight, expected, accuracy: 1e-6)
    }

    func testFlatHeightIsSmallerThanArcLength() {
        let layout = WarpLayout.compute(segmentCount: 8, arcHeight: 50)
        XCTAssertLessThan(layout.flatHeight, layout.arcHeight * .pi / 2)
    }
}
