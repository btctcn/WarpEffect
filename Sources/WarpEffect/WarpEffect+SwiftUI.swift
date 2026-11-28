#if canImport(UIKit) && canImport(SwiftUI)
import SwiftUI
import UIKit

/// SwiftUI wrapper around `WarpView`.
@available(iOS 13.0, macOS 10.15, *)
public struct WarpEffectView: UIViewRepresentable {
    public var source: UIView
    public var configuration: WarpView.Configuration
    /// `1` is fully rolled; animate changes with `withAnimation`-friendly state
    /// toggles — the view smoothly animates towards the new value.
    public var rollProgress: CGFloat

    public init(
        source: UIView,
        configuration: WarpView.Configuration = WarpView.Configuration(),
        rollProgress: CGFloat = 1
    ) {
        self.source = source
        self.configuration = configuration
        self.rollProgress = rollProgress
    }

    @MainActor
    public func makeUIView(context: Context) -> WarpView {
        let view = WarpView(sourceView: source, configuration: configuration)
        view.rollProgress = rollProgress
        return view
    }

    @MainActor
    public func updateUIView(_ uiView: WarpView, context: Context) {
        if uiView.configuration != configuration { uiView.configuration = configuration }
        if uiView.sourceView !== source { uiView.sourceView = source }
        if uiView.rollProgress != rollProgress { uiView.animateRoll(to: rollProgress) }
    }
}
#endif
