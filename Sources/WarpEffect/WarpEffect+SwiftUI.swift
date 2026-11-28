#if canImport(UIKit) && canImport(SwiftUI)
import SwiftUI
import UIKit

/// SwiftUI wrapper around `WarpView`.
@available(iOS 13.0, macOS 10.15, *)
public struct WarpEffectView: UIViewRepresentable {
    public var source: UIView
    public var configuration: WarpView.Configuration

    public init(source: UIView, configuration: WarpView.Configuration = WarpView.Configuration()) {
        self.source = source
        self.configuration = configuration
    }

    @MainActor
    public func makeUIView(context: Context) -> WarpView {
        WarpView(sourceView: source, configuration: configuration)
    }

    @MainActor
    public func updateUIView(_ uiView: WarpView, context: Context) {
        if uiView.configuration != configuration { uiView.configuration = configuration }
        if uiView.sourceView !== source { uiView.sourceView = source }
    }
}
#endif
