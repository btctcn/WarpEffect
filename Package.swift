// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WarpEffect",
    platforms: [
        .iOS(.v13),
        .macOS(.v13),
    ],
    products: [
        .library(name: "WarpEffect", targets: ["WarpEffect"]),
        .library(name: "WarpGeometry", targets: ["WarpGeometry"]),
    ],
    targets: [
        // Pure geometry: quarter-circle split into chords + CATransform3D math.
        // Depends only on CoreGraphics/QuartzCore, so it builds and tests on macOS.
        .target(name: "WarpGeometry"),
        // UIKit view + SwiftUI wrappers (WarpView, WarpedView, WarpEffectView)
        // that lay the chords out in 3D and replicate the source through private
        // `_UIPortalView` (guarded by `#if canImport(UIKit)`).
        .target(
            name: "WarpEffect",
            dependencies: ["WarpGeometry"]
        ),
        .testTarget(
            name: "WarpGeometryTests",
            dependencies: ["WarpGeometry"]
        ),
    ]
)
