#if canImport(UIKit)
import UIKit

/// Minimal runtime access to the private `CAFilter` (`gaussianBlur`) and
/// `CABackdropLayer` used for the blur at the rolled edge. The gradient is
/// applied by masking the backdrop layer, not by the filter itself.
///
/// Both are resolved by name, so no private symbol is linked at build time.
/// When anything is unavailable the blur is skipped instead of failing.
@MainActor
enum EdgeFilterRuntime {

    static var isAvailable: Bool {
        NSClassFromString("CAFilter") != nil && NSClassFromString("CABackdropLayer") != nil
    }

    /// Builds a `gaussianBlur` filter.
    static func makeBlur(radius: CGFloat) -> NSObject? {
        guard let type = NSClassFromString("CAFilter") as? NSObject.Type else { return nil }
        let selector = NSSelectorFromString("filterWithName:")
        guard type.responds(to: selector),
              let filter = type.perform(selector, with: "gaussianBlur")?.takeUnretainedValue() as? NSObject
        else { return nil }
        filter.setValue(radius, forKey: "inputRadius")
        return filter
    }

    static func makeBackdropLayer() -> CALayer? {
        guard let type = NSClassFromString("CABackdropLayer") as? NSObject.Type else { return nil }
        return type.init() as? CALayer
    }

}
#endif
