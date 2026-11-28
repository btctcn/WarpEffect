#if canImport(UIKit) && canImport(SwiftUI)
import SwiftUI
import UIKit
import WarpGeometry

/// A view that hosts SwiftUI content and feeds it to a `WarpView` as the
/// portal source. The content keeps its state and animations — the slices show
/// it live, not as a snapshot.
///
/// The content is laid out at the host's width and its own intrinsic height
/// (but at least the bent band's height), starting from the top edge.
@MainActor
public final class WarpHostView: UIView {

    public var configuration: WarpView.Configuration {
        didSet {
            guard configuration != oldValue else { return }
            warp.configuration = configuration
            setNeedsLayout()
        }
    }

    private let host: UIHostingController<AnyView>
    private let warp: WarpView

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
        guard width > 0 else { return }

        let bandHeight = configuration.bandHeight
        let contentHeight = max(intrinsicContentHeight(forWidth: width), bandHeight)
        host.view.frame = CGRect(x: 0, y: 0, width: width, height: contentHeight)
        warp.frame = bounds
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

/// SwiftUI container that bends arbitrary SwiftUI content into the 3D roll.
///
///     WarpedView(configuration: .init(segmentCount: 10, arcHeight: 70)) {
///         Card()
///     }
///
/// The view occupies the band's flat height by default; add `.frame(height:)`
/// for padding around the bent band.
@available(iOS 13.0, macOS 10.15, *)
public struct WarpedView<Content: View>: UIViewRepresentable {
    private let content: Content
    private let configuration: WarpView.Configuration

    public init(
        configuration: WarpView.Configuration = WarpView.Configuration(),
        @ViewBuilder content: () -> Content
    ) {
        self.configuration = configuration
        self.content = content()
    }

    public func makeUIView(context: Context) -> WarpHostView {
        WarpHostView(content: content, configuration: configuration)
    }

    public func updateUIView(_ uiView: WarpHostView, context: Context) {
        uiView.configuration = configuration
        uiView.setContent(AnyView(content))
    }

    public static func dismantleUIView(_ uiView: WarpHostView, coordinator: ()) {
        uiView.dismantle()
    }
}

@available(iOS 13.0, macOS 10.15, *)
public extension View {
    /// Bends the top edge of this view into the 3D roll.
    ///
    ///     Card().warpEffect(configuration: .init(arcHeight: 70))
    func warpEffect(configuration: WarpView.Configuration = WarpView.Configuration()) -> some View {
        WarpedView(configuration: configuration) { self }
            .frame(height: configuration.bandHeight)
    }
}
#endif
