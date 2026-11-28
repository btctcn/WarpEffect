# WarpEffect

A 3D "page roll" for **UIKit and SwiftUI** — one edge of a view (top, bottom,
left or right) curls away into a cylindrical roll, like the reaction picker in
Telegram. The rest of the view stays flat and continuous with the roll.

The effect splits the bent edge into slices. Each slice is a clipped container
that shows its band of the source through a portal and is placed on a
quarter-circle arc with `CATransform3D`. The portal replicates live content
without copying the hierarchy or snapshotting every frame — compositing happens
in the render server. Optional edge effects (fade mask, depth overlay, gradient
blur) finish the roll.

> Technique described by the **Lazy Var** channel (Telegram, `@lazy_var`). This
> is an independent clean-room implementation — see [Attribution](#attribution).

## Status

- `WarpGeometry` — pure math (arc → chords, `CATransform3D`, both axes),
  **unit-tested** on macOS (16/16).
- `WarpEffect` — flat part + rolled edge on any of the four edges, edge effects,
  animated roll in/out (`rollProgress`), App Store–safe mode (`usesPrivateAPIs`),
  UIKit `WarpView`, native SwiftUI `WarpedView`/`.warpEffect` and
  `WarpEffectView` (wraps an existing `UIView`). Compiles for iOS
  (arm64 + x86_64) and **verified on the simulator**: UIKit and SwiftUI content
  render live through portals, curl away from the viewer and join the flat part
  without seams; all four edges, all three edge effects, the mid-roll state and
  the safe mode were checked on screen.

Private API note: the effect relies on the private `_UIPortalView` and, for the
optional gradient blur, the private `CAFilter`/`CABackdropLayer`, resolved by
name at runtime. Missing classes degrade gracefully (snapshot slices / no blur).
For App Store submission use `Configuration.usesPrivateAPIs = false`; otherwise
the private APIs carry the usual review risk.

## Screenshots

Both from the demo app: the same roll over a UIKit `UIView` source and over
native SwiftUI content.

| UIKit source | SwiftUI content |
| --- | --- |
| ![UIKit tab](Screenshots/uikit.png) | ![SwiftUI tab](Screenshots/swiftui.png) |

The demo cycling through the four edges (recorded on the simulator):

![Demo](Screenshots/demo.gif)

## Architecture

```
WarpGeometry  — CoreGraphics/QuartzCore only, testable on macOS
  WarpSegment   one chord: angle, length, arc point
  WarpLayout    quarter circle → N equal chords
  WarpAxis      horizontal (top/bottom) or vertical (left/right) bands
  WarpTransform chord → CATransform3D (perspective + translate + rotate)

WarpEffect    — UIKit + SwiftUI (behind #if canImport(UIKit))
  PortalRuntime     minimal private `_UIPortalView` access
  EdgeFilterRuntime minimal private CAFilter/CABackdropLayer access (blur)
  WarpView          flat part + bent band of portal slices, edge effects
  WarpHostView      hosts SwiftUI content and feeds it to WarpView as the source
  WarpedView        SwiftUI container for arbitrary SwiftUI content (+ .warpEffect)
  WarpEffectView    SwiftUI wrapper around an existing UIView
```

The roll is a quarter circle standing on the plane of the flat part: the chord
at the junction lies at `z = 0` and the tip recedes to `z = arcHeight`, so the
sheet curls away from the viewer and the flat content continues seamlessly.

## Usage

SwiftUI content — bent directly, no `UIView` needed. `.warpEffect` sizes itself
to the content plus the roll:

```swift
import WarpEffect

Card()
    .warpEffect(configuration: .init(arcHeight: 70, edge: .top))

// or as a container with an explicit frame:
WarpedView(configuration: configuration) { Card() }
    .frame(width: cardWidth,
           height: configuration.warpExtent(forContentExtent: cardHeight))
```

Configuration:

```swift
var configuration = WarpView.Configuration(
    segmentCount: 12,        // chords in the roll; more = smoother
    arcHeight: 80,           // radius of the roll, in points
    perspective: 250,        // viewing distance for m34
    edge: .top,              // .top, .bottom, .left, .right
    fadeMask: true,          // fade the tip to transparent
    depthOverlay: 0.3,       // dark depth gradient at the tip; 0 = off
    edgeBlur: 0,             // blur radius at the tip; 0 = off (private filter)
    usesPrivateAPIs: true    // false = App Store-safe mode
)
```

Rolling in and out — `rollProgress` is `0` (flat) … `1` (fully rolled);
`animateRoll(to:duration:)` interpolates with a display link and a smoothstep
ease, recomputing the layout per frame without rebuilding the portals:

```swift
warp.animateRoll(to: 0)                       // unroll
warp.animateRoll(to: 1, duration: 0.5)        // roll back in

// SwiftUI: pass the value and let the view animate the change
WarpedView(configuration: configuration, rollProgress: rolled ? 1 : 0) { Card() }
```

App Store–safe mode — `usesPrivateAPIs: false` avoids every private class:
slices become static snapshots and the edge blur is skipped, so nothing
private is touched at runtime (static rendering matched the portal version
pixel-for-pixel on the simulator).

The content is hosted in a `UIHostingController` that becomes the portal
source, so it stays live — state changes and animations render through the
portals. The hosted content does not inherit the caller's SwiftUI environment
(`@EnvironmentObject`, custom keys); pass values in through the closure.

UIKit:

```swift
let warp = WarpView(sourceView: cardView)
warp.configuration = .init(segmentCount: 10, arcHeight: 70, edge: .top)
warp.translatesAutoresizingMaskIntoConstraints = false
warp.frame.size = CGSize(
    width: cardWidth,
    height: warp.configuration.warpExtent(forContentExtent: cardHeight)
)
view.addSubview(warp)
```

The view compresses `bandHeight` points of the source into `arcHeight`; use
`warpExtent(forContentExtent:)` to size the warp view so the whole source is
visible (flat part included).

SwiftUI wrapping an existing `UIView`:

```swift
WarpEffectView(source: cardUIView,
               configuration: .init(segmentCount: 10, arcHeight: 70))
    .frame(height: configuration.warpExtent(forContentExtent: cardUIView.bounds.height))
```

`sourceView` is shown 1:1 through the portal, so give it the same width as the
warp view (same height for left/right edges).

## Running the example

`Example/WarpDemo` is a SwiftUI app with two tabs — **UIKit** (a `UIView`
source) and **SwiftUI** (native SwiftUI content, bent via `.warpEffect`) — with
an edge picker, sliders for segments/arc height/perspective/roll, a
Roll in/out button, and toggles for the fade mask, depth overlay, edge blur and
App Store–safe mode. The Xcode project is generated from
`project.yml` and is not committed, so generate it first:

```bash
# XcodeGen is required: brew install xcodegen
cd Example/WarpDemo
xcodegen generate
open WarpDemo.xcodeproj
```

Then in Xcode pick the **WarpDemo** scheme, an iOS simulator, and press **Run**
(⌘R). Regenerate the project after changing `project.yml` or adding source files.

For scripted screenshots the demo reads launch arguments — e.g.
`simctl launch … com.warpeffect.WarpDemo -tab-swiftui -edge left -fade 0 -blur 1`
(also `-progress 0.45`, `-safe 1`, `-animate YES`).

## What is tested, what is not

- Tested (unit): chord geometry, unit-circle placement, equal chord lengths,
  flat-height formula, perspective term, sign mirroring, chord continuity
  (adjacent slices share an edge — no seams between segments), the vertical
  axis being the horizontal one with x/y swapped, the tip receding exactly
  `arcHeight` deep, and the junction staying in the flat plane
  (`Tests/WarpGeometryTests`).
- Verified on the simulator: flat part + roll for all four edges, both a
  `UIView` source and native SwiftUI content, the fade/depth/blur effects
  (compared on screen with effects toggled), the mid-roll layout
  (`rollProgress`), the animated roll (frame-by-frame from a recording), and
  App Store–safe mode (pixel-identical to the portal version at rest).
- Not yet done: fine slice alignment under extreme arc heights.

## Roadmap

- [x] Flat part + bent edge
- [x] Edge effects: gradient blur, depth overlay, fade mask
- [x] Parameterization for all four edges
- [x] UIKit `WarpView` + SwiftUI wrapper over an existing `UIView`
- [x] Native SwiftUI content (`WarpedView`, `.warpEffect`)
- [x] Runnable example (`Example/WarpDemo`, generated via XcodeGen)
- [x] CI: macOS test job + iOS build job
- [x] Animation helpers (roll in/out)
- [x] App Store–safe mode without private API

## Attribution

The technique and its explanation come from the Lazy Var Telegram channel
(`@lazy_var`). This repository does not reuse code from any existing project;
see `CONTRIBUTING.md` for the clean-room rule.

## License

MIT — see [LICENSE](LICENSE).
