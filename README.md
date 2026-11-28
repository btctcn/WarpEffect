# WarpEffect

A 3D "page roll" — the top (or bottom) edge of a view bends into a cylindrical
curve, like the reaction picker in Telegram.

The effect is built from horizontal slices. Each slice is a clipped container
that shows its band of the source through a portal and is placed on a
quarter-circle arc with `CATransform3D`. The portal replicates live content
without copying the hierarchy or snapshotting every frame — compositing happens
in the render server.

> Technique described by the **Lazy Var** channel (Telegram, `@lazy_var`). This
> is an independent clean-room implementation — see [Attribution](#attribution).

## Status

- `WarpGeometry` — pure math (arc → chords, `CATransform3D`), **unit-tested** on macOS (12/12).
- `WarpEffect` — the UIKit `WarpView` + SwiftUI wrapper. Compiles for iOS (arm64 + x86_64)
  and **verified on the simulator**: the source's slices render live through portals and
  bend in 3D. Artistic parity with the reference (edge effects, flat + bent split) is still pending.

Private API note: the effect relies on the private `_UIPortalView`, resolved by
name at runtime. It has a snapshot fallback when the class is unavailable. Not
intended for App Store submission without an App Review risk assessment.

## Architecture

```
WarpGeometry  — CoreGraphics/QuartzCore only, testable on macOS
  WarpSegment   one chord: angle, length, arc point
  WarpLayout    quarter circle → N equal chords
  WarpTransform chord → CATransform3D (perspective + translate + rotate)

WarpEffect    — UIKit (behind #if canImport(UIKit))
  PortalRuntime minimal private `_UIPortalView` access
  WarpView      lays the chords out in 3D, mirrors the source through portals
  WarpEffectView SwiftUI wrapper
```

## Usage

```swift
import WarpEffect

let warp = WarpView(sourceView: cardView)
warp.configuration = .init(segmentCount: 10, arcHeight: 70, perspective: 250, sign: 1)
warp.translatesAutoresizingMaskIntoConstraints = false
view.addSubview(warp)
```

SwiftUI:

```swift
WarpEffectView(source: cardUIView,
               configuration: .init(segmentCount: 10, arcHeight: 70))
    .frame(height: 90)
```

`sourceView` is shown 1:1 through the portal, so give it the same width as the
warp view.

## What is tested, what is not

- Tested (unit): chord geometry, unit-circle placement, equal chord lengths,
  flat-height formula, perspective term, sign mirroring (`Tests/WarpGeometryTests`).
- Verified on the simulator: the effect renders — a detached source is attached
  transparently, its slices are shown live through `_UIPortalView`, and the
  `CATransform3D` bend is applied. See `Example/WarpDemo`.
- Not yet done: artistic parity with the reference (edge blur/overlay/fade mask,
  splitting the view into a flat part plus a bent edge), fine slice alignment.

## Roadmap

- [ ] Flat part + bent edge (currently the whole visible strip is bent)
- [ ] Edge effects: gradient blur, depth overlay, fade mask
- [ ] Parameterization for all four edges
- [x] Runnable example (`Example/WarpDemo`, generated via XcodeGen)
- [x] CI: macOS test job + iOS build job

## Attribution

The technique and its explanation come from the Lazy Var Telegram channel
(`@lazy_var`). This repository does not reuse code from any existing project;
see `CONTRIBUTING.md` for the clean-room rule.

## License

MIT — see [LICENSE](LICENSE).
