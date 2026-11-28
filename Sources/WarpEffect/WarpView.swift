#if canImport(UIKit)
import UIKit
import QuartzCore
import WarpGeometry

/// A view that bends the top of its content into a 3D cylindrical roll.
///
/// The content is split into horizontal slices; each slice lives in its own
/// clipped container that shows its band of the source through a portal and is
/// placed on a quarter-circle arc with `CATransform3D`. Compositing happens in
/// the render server, so the slices stay live without per-frame snapshots.
@MainActor
public final class WarpView: UIView {

    public struct Configuration: Sendable, Equatable {
        /// Number of chords the arc is split into. More = smoother bend.
        public var segmentCount: Int
        /// Height the bend occupies. Controls how much the edge rolls.
        public var arcHeight: CGFloat
        /// Perspective viewing distance; the perspective term is `1 / perspective`.
        public var perspective: CGFloat
        /// `+1` bends one edge, `-1` mirrors it.
        public var sign: CGFloat

        public init(
            segmentCount: Int = 8,
            arcHeight: CGFloat = 60,
            perspective: CGFloat = 250,
            sign: CGFloat = 1
        ) {
            self.segmentCount = segmentCount
            self.arcHeight = arcHeight
            self.perspective = perspective
            self.sign = sign
        }

        /// Height the bent band occupies when laid out flat — the natural
        /// height of a warp view for this configuration.
        public var bandHeight: CGFloat {
            WarpLayout.compute(segmentCount: segmentCount, arcHeight: arcHeight).flatHeight
        }
    }

    public var configuration: Configuration {
        didSet { if configuration != oldValue { rebuild() } }
    }

    /// The view whose content is bent. Keep it alive; its slices mirror it live.
    public var sourceView: UIView? {
        didSet { rebuild() }
    }

    private var segmentViews: [UIView] = []
    private var sliceViews: [UIView] = []
    private weak var attachedSource: UIView?

    public init(sourceView: UIView? = nil, configuration: Configuration = Configuration()) {
        self.sourceView = sourceView
        self.configuration = configuration
        super.init(frame: .zero)
        clipsToBounds = false
        layer.masksToBounds = false
        rebuild()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func layoutSubviews() {
        super.layoutSubviews()
        layoutSegments()
    }

    // MARK: - Building

    private func rebuild() {
        segmentViews.forEach { $0.removeFromSuperview() }
        segmentViews.removeAll()
        sliceViews.removeAll()

        guard let source = sourceView else { setNeedsLayout(); return }

        attachSource(source)

        let layout = WarpLayout.compute(
            segmentCount: configuration.segmentCount,
            arcHeight: configuration.arcHeight
        )
        let transform = WarpTransform(perspective: configuration.perspective, sign: configuration.sign)

        for segment in layout.segments {
            guard let slice = makeSlice(for: source) else { continue }

            let container = UIView()
            container.backgroundColor = .clear
            container.clipsToBounds = true
            container.addSubview(slice)
            container.layer.transform = transform.transform(for: segment, arcHeight: layout.arcHeight)

            addSubview(container)
            segmentViews.append(container)
            sliceViews.append(slice)
        }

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
        if let portal = PortalRuntime.make() {
            PortalRuntime.bind(portal, to: source)
            return portal
        }
        // Degradation when the private portal class is missing: a static copy.
        // The bend still happens, but the slice is not live.
        return source.snapshotView(afterScreenUpdates: true)
    }

    private func layoutSegments() {
        guard !segmentViews.isEmpty, let source = sourceView else { return }

        let layout = WarpLayout.compute(
            segmentCount: configuration.segmentCount,
            arcHeight: configuration.arcHeight
        )
        let width = bounds.width
        // The portal shows the source 1:1, so the source width should match the
        // warp width for slices to line up; height comes from the source.
        let sourceHeight = source.bounds.height > 0 ? source.bounds.height : bounds.height

        // Every segment is based at the same spot; the 3D transform places it on
        // the arc. Each segment clips the source band [flatY, flatY + length).
        // The container's center (the transform's anchor) sits at the band's
        // origin so the transform alone positions the chord midpoint on the arc.
        var flatY: CGFloat = 0
        for (index, container) in segmentViews.enumerated() {
            let segment = layout.segments[index]
            container.bounds = CGRect(x: 0, y: 0, width: width, height: segment.length)
            container.center = CGPoint(x: width / 2, y: 0)
            if sliceViews.indices.contains(index) {
                sliceViews[index].frame = CGRect(
                    x: 0,
                    y: -flatY,
                    width: width,
                    height: sourceHeight
                )
            }
            flatY += segment.length
        }
    }
}
#endif
