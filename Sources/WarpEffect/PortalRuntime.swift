#if canImport(UIKit)
import UIKit

/// Minimal runtime access to the private `_UIPortalView`.
///
/// The class is resolved by name so no private symbol is linked at build time.
/// When it is unavailable the caller degrades to a snapshot instead of crashing.
@MainActor
enum PortalRuntime {
    private static let className = "_UIPortalView"

    static var isAvailable: Bool {
        NSClassFromString(className) as? UIView.Type != nil
    }

    /// Creates a portal view, or `nil` when the private class is unavailable.
    static func make() -> UIView? {
        guard let type = NSClassFromString(className) as? UIView.Type else { return nil }
        return type.init()
    }

    /// Points the portal at `source` and disables position matching so the
    /// visible slice is controlled by the portal's own frame.
    static func bind(_ portal: UIView, to source: UIView) {
        portal.setValue(false, forKey: "matchesPosition")
        portal.setValue(source, forKey: "sourceView")
    }
}
#endif
