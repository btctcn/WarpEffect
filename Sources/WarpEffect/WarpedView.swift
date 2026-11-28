#if canImport(UIKit) && canImport(SwiftUI)
import SwiftUI
import UIKit
import WarpGeometry

/// A view that hosts SwiftUI content and feeds it to a `WarpView` as the
/// portal source. The content keeps its state and animations — the slices show
/// it live, not as a snapshot.
///
/// The band compresses `bandHeight` points of content into `arcHeight`, so the
/// hosted content is laid out at the extent that was compressed (for a top
/// edge: `bounds.height - arcHeight + bandHeight` tall, at least for a frame
/// sized via `warpExtent(forContentExtent:)`). The leading edge of the content
/// bends; the rest shows flat.
@MainActor
public final class WarpHostView: UIView {

    public var configuration: WarpView.Configuration {
        didSet {
            guard configuration != oldValue else { return }
            warp.configuration = configuration
            setNeedsLayout()
        }
    }

    var onNaturalSizeChange: ((CGSize) -> Void)?

    /// `1` is fully rolled; changes animate smoothly.
    var rollProgress: CGFloat = 1 {
        didSet {
            guard rollProgress != oldValue else { return }
            if window == nil {
                warp.rollProgress = rollProgress
            } else {
                warp.animateRoll(to: rollProgress)
            }
        }
    }

    private let host: UIHostingController<AnyView>
    private let warp: WarpView
    private var reportedNaturalSize: CGSize?

    public init<Content: View>(
        content: Content,
        configuration: WarpView.Configuration = WarpView.Configuration()
    ) {
        self.configuration = configuration
        self.host = UIHostingController(rootView: AnyView(content))
        self.warp = WarpView(configuration: configuration)
        super.init(frame: .zero)
        clipsToBounds = false

        host.view.backgroundColor = .clear
        // Portals are visual only; touches are not forwarded to the source.
        host.view.isUserInteractionEnabled = false

        addSubview(warp)
        // The source has no superview yet, so `WarpView` attaches it at alpha 0
        // and shows its content only through the portals.
        warp.sourceView = host.view
        warp.rollProgress = rollProgress
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public func setContent(_ content: AnyView) {
        host.rootView = content
        setNeedsLayout()
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, host.parent == nil, let parent = enclosingViewController() else { return }
        parent.addChild(host)
        host.didMove(toParent: parent)
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width
        let height = bounds.height
        guard width > 0, height > 0 else { return }

        let vertical = configuration.axis == .vertical
        let contentSize: CGSize
        if vertical {
            // The width was compressed by the band; lay the content out at
            // its uncompressed width.
            let contentWidth = max(0, width - configuration.arcHeight + configuration.bandHeight)
            let contentHeight = max(intrinsicContentHeight(forWidth: contentWidth), height)
            contentSize = CGSize(width: contentWidth, height: contentHeight)
        } else {
            let contentHeight = max(intrinsicContentHeight(forWidth: width), configuration.bandHeight)
            contentSize = CGSize(width: width, height: contentHeight)
        }

        host.view.frame = CGRect(origin: .zero, size: contentSize)
        warp.frame = bounds

        let natural = vertical
            ? CGSize(
                width: configuration.warpExtent(forContentExtent: contentSize.width),
                height: contentSize.height
            )
            : CGSize(
                width: contentSize.width,
                height: configuration.warpExtent(forContentExtent: contentSize.height)
            )
        if natural != reportedNaturalSize {
            reportedNaturalSize = natural
            onNaturalSizeChange?(natural)
        }
    }

    /// Tears down the child view controller when SwiftUI releases the view.
    func dismantle() {
        host.willMove(toParent: nil)
        host.removeFromParent()
    }

    private func intrinsicContentHeight(forWidth width: CGFloat) -> CGFloat {
        if #available(iOS 16.0, *) {
            return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
        }
        return host.view.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
    }

    private func enclosingViewController() -> UIViewController? {
        var responder: UIResponder? = self
        while let current = responder {
            if let controller = current as? UIViewController { return controller }
            responder = current.next
        }
        return nil
    }
}

/// SwiftUI container that bends one edge of arbitrary SwiftUI content into the
/// 3D roll.
///
///     WarpedView(configuration: .init(segmentCount: 10, arcHeight: 70)) {
///         Card()
///     }
///     .frame(width: cardWidth, height: configuration.warpExtent(forContentExtent: cardHeight))
@available(iOS 13.0, macOS 10.15, *)
public struct WarpedView<Content: View>: UIViewRepresentable {
    private let content: Content
    private let configuration: WarpView.Configuration
    private let rollProgress: CGFloat
    private let onNaturalSizeChange: ((CGSize) -> Void)?

    public init(
        configuration: WarpView.Configuration = WarpView.Configuration(),
        rollProgress: CGFloat = 1,
        @ViewBuilder content: () -> Content
    ) {
        self.configuration = configuration
        self.rollProgress = rollProgress
        self.content = content()
        self.onNaturalSizeChange = nil
    }

    init(
        configuration: WarpView.Configuration,
        rollProgress: CGFloat,
        content: Content,
        onNaturalSizeChange: @escaping (CGSize) -> Void
    ) {
        self.configuration = configuration
        self.rollProgress = rollProgress
        self.content = content
        self.onNaturalSizeChange = onNaturalSizeChange
    }

    public func makeUIView(context: Context) -> WarpHostView {
        let view = WarpHostView(content: content, configuration: configuration)
        view.onNaturalSizeChange = onNaturalSizeChange
        view.rollProgress = rollProgress
        return view
    }

    public func updateUIView(_ uiView: WarpHostView, context: Context) {
        uiView.onNaturalSizeChange = onNaturalSizeChange
        uiView.rollProgress = rollProgress
        uiView.configuration = configuration
        uiView.setContent(AnyView(content))
    }

    public static func dismantleUIView(_ uiView: WarpHostView, coordinator: ()) {
        uiView.dismantle()
    }
}

@available(iOS 13.0, macOS 10.15, *)
public extension View {
    /// Bends one edge of this view into the 3D roll. The view sizes itself to
    /// the content plus the roll.
    ///
    ///     Card().warpEffect(configuration: .init(arcHeight: 70))
    func warpEffect(
        configuration: WarpView.Configuration = WarpView.Configuration(),
        rollProgress: CGFloat = 1
    ) -> some View {
        WarpedEffectView(content: self, configuration: configuration, rollProgress: rollProgress)
    }
}

/// Self-sizing wrapper: `WarpHostView` reports the natural extent (content
/// plus the roll) and the frame follows it.
@available(iOS 13.0, macOS 10.15, *)
private struct WarpedEffectView<Content: View>: View {
    let content: Content
    let configuration: WarpView.Configuration
    let rollProgress: CGFloat
    @State private var naturalSize: CGSize?

    var body: some View {
        WarpedView(
            configuration: configuration,
            rollProgress: rollProgress,
            content: content,
            onNaturalSizeChange: { size in
                if naturalSize != size { naturalSize = size }
            }
        )
        // A provisional height lets the host lay out and measure the content;
        // a flexible height can be proposed as zero and the layout would not
        // run.
        .frame(width: naturalSize?.width, height: naturalSize?.height ?? configuration.bandHeight)
    }
}
#endif
