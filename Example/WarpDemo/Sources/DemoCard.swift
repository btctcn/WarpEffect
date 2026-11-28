import UIKit

enum DemoCard {
    /// A gradient card with horizontal guide lines so the bend is easy to read.
    @MainActor
    static func make(width: CGFloat) -> UIView {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: width, height: 220))

        let gradient = CAGradientLayer()
        gradient.frame = view.bounds
        gradient.colors = [
            UIColor.systemIndigo.cgColor,
            UIColor.systemTeal.cgColor,
            UIColor.systemPink.cgColor,
        ]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        view.layer.addSublayer(gradient)

        for index in 0..<6 {
            let line = UIView(frame: CGRect(x: 0, y: CGFloat(index) * 36 + 20, width: width, height: 2))
            line.backgroundColor = UIColor.white.withAlphaComponent(0.5)
            view.addSubview(line)
        }

        let label = UILabel(frame: view.bounds)
        label.text = "WARP"
        label.textColor = .white
        label.font = .systemFont(ofSize: 54, weight: .black)
        label.textAlignment = .center
        label.isUserInteractionEnabled = false
        view.addSubview(label)

        return view
    }
}
