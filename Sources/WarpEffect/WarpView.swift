#if canImport(UIKit)
import UIKit
import QuartzCore
import WarpGeometry

/// A view that bends one edge of its content into a 3D cylindrical roll.
///
/// The content is split into a flat part and a bent band at the configured
/// edge. The band is cut into slices; each slice shows its strip of the source
/// through a portal and is placed on a quarter-circle arc with
/// `CATransform3D`. Compositing happens in the render server, so everything
/// stays live without per-frame snapshots.
@MainActor
public final class WarpView: UIView {

    /// The edge of the content that rolls away.
    public enum Edge: Sendable, Hashable, CaseIterable {
        case top, bottom, left, right
    }

    public struct Configuration: Sendable, Equatable {
        /// Number of chords the arc is split into. More = smoother bend.
        public var segmentCount: Int
        /// Radius of the quarter circle — how much room the roll takes.
        public var arcHeight: CGFloat
        /// Perspective viewing distance; the perspective term is `1 / perspective`.
        public var perspective: CGFloat
        /// The edge that bends into the roll.
        public var edge: Edge
        /// Fade the rolled band to transparent towards its tip.
        public var fadeMask: Bool
        /// Opacity of the dark depth gradient at the tip; `0` disables it.
        public var depthOverlay: CGFloat
        /// Blur radius at the tip; `0` disables it. Uses a private
        /// `gaussianBlur` CA filter on a backdrop layer and is skipped when
        /// the private classes are unavailable.
        public var edgeBlur: CGFloat
        /// Whether private UIKit/Core Animation classes may be touched
        /// (`_UIPortalView`, `CAFilter`, `CABackdropLayer`). Set to `false`
        /// for an App Store–safe mode: slices become static snapshots and the
        /// edge blur is skipped.
        public var usesPrivateAPIs: Bool

        public init(
            segmentCount: Int = 8,
            arcHeight: CGFloat = 60,
            perspective: CGFloat = 250,
            edge: Edge = .top,
            fadeMask: Bool = true,
            depthOverlay: CGFloat = 0.3,
            edgeBlur: CGFloat = 0,
            usesPrivateAPIs: Bool = true
        ) {
            self.segmentCount = segmentCount
            self.arcHeight = arcHeight
            self.perspective = perspective
            self.edge = edge
            self.fadeMask = fadeMask
            self.depthOverlay = depthOverlay
            self.edgeBlur = edgeBlur
            self.usesPrivateAPIs = usesPrivateAPIs
        }

        /// `+1` rolls from the leading edge (top/left), `-1` from the trailing
        /// one (bottom/right).
        public var sign: CGFloat {
            edge == .bottom || edge == .right ? -1 : 1
        }

        /// Orientation of the bands: horizontal for top/bottom, vertical for
        /// left/right.
        public var axis: WarpAxis {
            edge == .left || edge == .right ? .vertical : .horizontal
        }

        /// Height the bent band occupies when laid out flat — the sum of the
        /// chord lengths.
        public var bandHeight: CGFloat {
            WarpLayout.compute(segmentCount: segmentCount, arcHeight: arcHeight).flatHeight
        }

        /// Extent the whole effect occupies across the bend for content of
        /// `extent` points: the flat part plus the rolled band. The band
        /// compresses `bandHeight` points of content into `arcHeight`; its
        /// junction edge stays in the plane of the flat part.
        public func warpExtent(forContentExtent extent: CGFloat) -> CGFloat {
            max(arcHeight, arcHeight + extent - bandHeight)
        }
    }

    public var configuration: Configuration {
        didSet { if configuration != oldValue { rebuild() } }
    }

    /// The view whose content is bent. Keep it alive; its slices mirror it live.
    public var sourceView: UIView? {
        didSet { rebuild() }
    }

    /// How far the edge is rolled: `0` leaves the content flat, `1` is the
    /// fully rolled state from the configuration. Animate it with
    /// `animateRoll(to:duration:)`.
    public var rollProgress: CGFloat = 1 {
        didSet {
            let clamped = min(max(rollProgress, 0), 1)
            if clamped != rollProgress {
                rollProgress = clamped
            } else if rollProgress != oldValue {
                setNeedsLayout()
            }
        }
    }

    private var rollLink: CADisplayLink?
    private var rollAnimation: (from: CGFloat, to: CGFloat, start: CFTimeInterval, duration: TimeInterval)?

    /// Interpolates `rollProgress` to `progress` over `duration` seconds with a
    /// smoothstep easing. The layout is recomputed per frame (no portals are
    /// rebuilt), so the roll animates without snapshots or view churn.
    public func animateRoll(to progress: CGFloat, duration: TimeInterval = 0.4) {
        let target = min(max(progress, 0), 1)
        rollLink?.invalidate()
        rollLink = nil
        rollAnimation = nil
        guard duration > 0, target != rollProgress else {
            rollProgress = target
            return
        }
        rollAnimation = (rollProgress, target, CACurrentMediaTime(), duration)
        let link = CADisplayLink(target: self, selector: #selector(stepRoll(_:)))
        link.add(to: .main, forMode: .common)
        rollLink = link
    }

    @objc private func stepRoll(_ link: CADisplayLink) {
        guard let animation = rollAnimation else {
            link.invalidate()
            rollLink = nil
            return
        }
        let t = min(1, (CACurrentMediaTime() - animation.start) / animation.duration)
        let eased = t * t * (3 - 2 * t)
        rollProgress = animation.from + (animation.to - animation.from) * eased
        if t >= 1 {
            link.invalidate()
            rollLink = nil
            rollAnimation = nil
        }
    }

    private let bentArea = UIView()
    private let flatContainer = UIView()
    private let fadeMaskLayer = CAGradientLayer()
    private let depthLayer = CAGradientLayer()
    private let blurMaskLayer = CAGradientLayer()
    private var blurLayer: CALayer?

    private var segmentViews: [UIView] = []
    private var sliceViews: [UIView] = []
    private var flatPortal: UIView?
    private weak var attachedSource: UIView?

    public init(sourceView: UIView? = nil, configuration: Configuration = Configuration()) {
        self.sourceView = sourceView
        self.configuration = configuration
        super.init(frame: .zero)
        clipsToBounds = false
        layer.masksToBounds = false

        bentArea.backgroundColor = .clear
        flatContainer.backgroundColor = .clear
        flatContainer.clipsToBounds = true
        addSubview(bentArea)
        addSubview(flatContainer)

        rebuild()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            rollLink?.invalidate()
            rollLink = nil
            rollAnimation = nil
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        layoutSegments()
    }

    // MARK: - Building

    private func rebuild() {
        segmentViews.forEach { $0.removeFromSuperview() }
        segmentViews.removeAll()
        sliceViews.removeAll()
        flatPortal?.removeFromSuperview()
        flatPortal = nil
        bentArea.layer.mask = nil
        bentArea.layer.filters = nil
        depthLayer.removeFromSuperlayer()
        blurLayer?.removeFromSuperlayer()
        blurLayer = nil

        guard let source = sourceView else { setNeedsLayout(); return }

        attachSource(source)

        let layout = WarpLayout.compute(
            segmentCount: configuration.segmentCount,
            arcHeight: configuration.arcHeight
        )
        for _ in layout.segments {
            guard let slice = makeSlice(for: source) else { continue }

            let container = UIView()
            container.backgroundColor = .clear
            container.clipsToBounds = true
            container.addSubview(slice)
            bentArea.addSubview(container)
            segmentViews.append(container)
            sliceViews.append(slice)
        }

        if let flat = makeSlice(for: source) {
            flatContainer.addSubview(flat)
            flatPortal = flat
        }

        bentArea.layer.addSublayer(depthLayer)
        configureEdgeEffects()

        setNeedsLayout()
    }

    /// A portal can only composite a source that is part of the render tree, so
    /// a detached source is attached here transparently (alpha 0) — its content
    /// is shown only through the portals. A source that already has a superview
    /// is left untouched.
    private func attachSource(_ source: UIView) {
        if attachedSource !== source {
            attachedSource?.removeFromSuperview()
            attachedSource = source
        }
        guard source.superview == nil else { return }
        source.alpha = 0
        source.frame = CGRect(origin: .zero, size: source.bounds.size)
        addSubview(source)
        sendSubviewToBack(source)
    }

    private func makeSlice(for source: UIView) -> UIView? {
        if configuration.usesPrivateAPIs, let portal = PortalRuntime.make() {
            PortalRuntime.bind(portal, to: source)
            return portal
        }
        // Degradation when the private portal class is missing: a static copy.
        // The bend still happens, but the slice is not live.
        return source.snapshotView(afterScreenUpdates: true)
    }

    // MARK: - Edge effects

    private func configureEdgeEffects() {
        let (start, end) = gradientPoints(for: configuration.edge)
        fadeMaskLayer.frame = bentArea.bounds
        fadeMaskLayer.colors = [UIColor.clear.cgColor, UIColor.white.cgColor]
        fadeMaskLayer.locations = [0, 0.55]
        fadeMaskLayer.startPoint = start
        fadeMaskLayer.endPoint = end
        bentArea.layer.mask = configuration.fadeMask ? fadeMaskLayer : nil

        depthLayer.frame = bentArea.bounds
        depthLayer.colors = [
            UIColor.black.withAlphaComponent(configuration.depthOverlay).cgColor,
            UIColor.clear.cgColor,
        ]
        depthLayer.locations = [0, 0.6]
        depthLayer.startPoint = start
        depthLayer.endPoint = end
        depthLayer.isHidden = configuration.depthOverlay <= 0
    }

    /// Gradient blur at the tip: a blurred backdrop over the slices, faded out
    /// towards the flat junction with a gradient mask, so the sharp slices
    /// cross-fade into the blurred copy.
    private func updateEdgeBlur(size: CGSize) {
        blurLayer?.removeFromSuperlayer()
        blurLayer = nil
        guard configuration.usesPrivateAPIs,
              configuration.edgeBlur > 0,
              size.width >= 1,
              size.height >= 1
        else { return }

        let (start, end) = gradientPoints(for: configuration.edge)
        guard let backdrop = EdgeFilterRuntime.makeBackdropLayer(),
              let filter = EdgeFilterRuntime.makeBlur(radius: configuration.edgeBlur)
        else { return }

        blurMaskLayer.frame = CGRect(origin: .zero, size: size)
        blurMaskLayer.colors = [UIColor.white.cgColor, UIColor.clear.cgColor]
        blurMaskLayer.locations = [0, 0.6]
        blurMaskLayer.startPoint = start
        blurMaskLayer.endPoint = end

        backdrop.frame = CGRect(origin: .zero, size: size)
        backdrop.filters = [filter]
        backdrop.mask = blurMaskLayer
        bentArea.layer.addSublayer(backdrop)
        blurLayer = backdrop
    }

    /// Gradient runs from the rolled tip (transparent) towards the flat part.
    private func gradientPoints(for edge: Edge) -> (CGPoint, CGPoint) {
        switch edge {
        case .top: return (CGPoint(x: 0.5, y: 0), CGPoint(x: 0.5, y: 1))
        case .bottom: return (CGPoint(x: 0.5, y: 1), CGPoint(x: 0.5, y: 0))
        case .left: return (CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5))
        case .right: return (CGPoint(x: 1, y: 0.5), CGPoint(x: 0, y: 0.5))
        }
    }

    // MARK: - Layout

    private func layoutSegments() {
        let width = bounds.width
        let height = bounds.height
        guard !segmentViews.isEmpty, let source = sourceView, width > 0, height > 0 else { return }

        let layout = WarpLayout.compute(
            segmentCount: configuration.segmentCount,
            arcHeight: configuration.arcHeight * rollProgress
        )
        let arc = layout.arcHeight
        let transform = WarpTransform(perspective: configuration.perspective, sign: configuration.sign)
        let flatHeight = layout.flatHeight
        let vertical = configuration.axis == .vertical

        let sourceAcross = vertical ? source.bounds.width : source.bounds.height
        // Until the source is sized, fall back to what the view can show.
        let acrossExtent = sourceAcross > 0 ? sourceAcross : (vertical ? width : height)

        let bandRect: CGRect
        let flatRect: CGRect
        let along: CGFloat
        switch configuration.edge {
        case .top:
            bandRect = CGRect(x: 0, y: 0, width: width, height: min(arc, height))
            flatRect = CGRect(x: 0, y: bandRect.maxY, width: width, height: max(0, height - bandRect.maxY))
            along = width
        case .bottom:
            bandRect = CGRect(x: 0, y: max(0, height - arc), width: width, height: min(arc, height))
            flatRect = CGRect(x: 0, y: 0, width: width, height: max(0, height - bandRect.height))
            along = width
        case .left:
            bandRect = CGRect(x: 0, y: 0, width: min(arc, width), height: height)
            flatRect = CGRect(x: bandRect.maxX, y: 0, width: max(0, width - bandRect.maxX), height: height)
            along = height
        case .right:
            bandRect = CGRect(x: max(0, width - arc), y: 0, width: min(arc, width), height: height)
            flatRect = CGRect(x: 0, y: 0, width: max(0, width - bandRect.width), height: height)
            along = height
        }

        bentArea.frame = bandRect
        fadeMaskLayer.frame = bentArea.bounds
        depthLayer.frame = bentArea.bounds
        updateEdgeBlur(size: bandRect.size)

        // The leading edge of the band shows the first `length` points of the
        // source; the trailing one shows the last points (the content is
        // mirrored across the band). The tip chord is the first one, so the
        // trailing order starts one chord further in.
        let firstChord = layout.segments.first?.length ?? 0
        var acrossOffset = configuration.sign > 0 ? 0 : max(0, acrossExtent - firstChord)

        for (index, container) in segmentViews.enumerated() {
            guard layout.segments.indices.contains(index) else { continue }
            let segment = layout.segments[index]
            let acrossOrigin = configuration.sign > 0 ? 0 : (vertical ? bandRect.width : bandRect.height)

            container.layer.transform = transform.transform(
                for: segment,
                arcHeight: layout.arcHeight,
                axis: configuration.axis
            )
            if vertical {
                container.bounds = CGRect(x: 0, y: 0, width: segment.length, height: along)
                container.center = CGPoint(x: acrossOrigin, y: along / 2)
            } else {
                container.bounds = CGRect(x: 0, y: 0, width: along, height: segment.length)
                container.center = CGPoint(x: along / 2, y: acrossOrigin)
            }

            if sliceViews.indices.contains(index) {
                if vertical {
                    sliceViews[index].frame = CGRect(x: -acrossOffset, y: 0, width: acrossExtent, height: along)
                } else {
                    sliceViews[index].frame = CGRect(x: 0, y: -acrossOffset, width: along, height: acrossExtent)
                }
            }

            acrossOffset += configuration.sign > 0 ? segment.length : -segment.length
        }

        flatContainer.frame = flatRect
        flatContainer.isHidden = flatRect.width <= 0 || flatRect.height <= 0
        if let flatPortal {
            if vertical {
                let offset = configuration.sign > 0 ? flatHeight : 0
                flatPortal.frame = CGRect(x: -offset, y: 0, width: acrossExtent, height: along)
            } else {
                let offset = configuration.sign > 0 ? flatHeight : 0
                flatPortal.frame = CGRect(x: 0, y: -offset, width: along, height: acrossExtent)
            }
        }
    }
}
#endif
