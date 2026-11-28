import SwiftUI
import UIKit
import WarpEffect

struct ContentView: View {
    @State private var segmentCount: Double = 12
    @State private var arcHeight: Double = 80
    @State private var perspective: Double = 250
    @State private var edge: WarpView.Edge = .top
    @State private var fadeMask = true
    @State private var depthOverlay = true
    @State private var edgeBlur = false
    @State private var roll: Double = 1
    @State private var safeMode = false
    @State private var warpCard: UIView?
    @State private var originalCard: UIView?
    @State private var selection = ProcessInfo.processInfo.arguments.contains("-tab-swiftui") ? 1 : 0

    private let cardHeight: CGFloat = 220
    private var cardWidth: CGFloat { UIScreen.main.bounds.width - 32 }
    private var autoplay = UserDefaults.standard.bool(forKey: "autoplay")
    private let autoplayTimer = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()
    private var animateRoll = UserDefaults.standard.bool(forKey: "animate")
    private let rollTimer = Timer.publish(every: 1.2, on: .main, in: .common).autoconnect()

    /// Launch arguments for scripted screenshots, e.g.
    /// `simctl launch … -edge left -fade 0 -depth 0 -blur 1`.
    init() {
        let defaults = UserDefaults.standard
        switch defaults.string(forKey: "edge") {
        case "bottom": _edge = State(initialValue: .bottom)
        case "left": _edge = State(initialValue: .left)
        case "right": _edge = State(initialValue: .right)
        default: break
        }
        if defaults.object(forKey: "fade") != nil { _fadeMask = State(initialValue: defaults.bool(forKey: "fade")) }
        if defaults.object(forKey: "depth") != nil { _depthOverlay = State(initialValue: defaults.bool(forKey: "depth")) }
        if defaults.object(forKey: "blur") != nil { _edgeBlur = State(initialValue: defaults.bool(forKey: "blur")) }
        if defaults.string(forKey: "progress") != nil {
            _roll = State(initialValue: min(max(defaults.double(forKey: "progress"), 0), 1))
        }
        if defaults.object(forKey: "safe") != nil { _safeMode = State(initialValue: defaults.bool(forKey: "safe")) }
    }

    private var configuration: WarpView.Configuration {
        WarpView.Configuration(
            segmentCount: Int(segmentCount),
            arcHeight: arcHeight,
            perspective: perspective,
            edge: edge,
            fadeMask: fadeMask,
            depthOverlay: depthOverlay ? 0.3 : 0,
            edgeBlur: edgeBlur ? 8 : 0,
            usesPrivateAPIs: !safeMode
        )
    }

    /// The warp view compresses `bandHeight` points of the card into
    /// `arcHeight`, so its frame is the content extent minus the compression.
    private var warpSize: CGSize {
        if configuration.axis == .vertical {
            return CGSize(
                width: configuration.warpExtent(forContentExtent: cardWidth),
                height: cardHeight
            )
        }
        return CGSize(
            width: cardWidth,
            height: configuration.warpExtent(forContentExtent: cardHeight)
        )
    }

    var body: some View {
        TabView(selection: $selection) {
            uiKitTab
                .tabItem { Label("UIKit", systemImage: "square.stack.3d.up.fill") }
                .tag(0)

            swiftUITab
                .tabItem { Label("SwiftUI", systemImage: "swift") }
                .tag(1)
        }
        .onAppear(perform: makeCards)
        .onReceive(autoplayTimer) { _ in
            guard autoplay else { return }
            switch edge {
            case .top: edge = .bottom
            case .bottom: edge = .left
            case .left: edge = .right
            case .right: edge = .top
            }
        }
        .onReceive(rollTimer) { _ in
            guard animateRoll else { return }
            roll = roll > 0.6 ? 0.15 : 1
        }
    }

    private var uiKitTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("UIKit source (UIView)")
                    .font(.title3.bold())

                if let warpCard {
                    WarpEffectView(
                        source: warpCard,
                        configuration: configuration,
                        rollProgress: roll
                    )
                    .frame(width: warpSize.width, height: warpSize.height)
                        .background(Color.black)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                Text("Original").font(.headline)
                if let originalCard {
                    CardView(view: originalCard)
                        .frame(width: cardWidth, height: cardHeight)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                controls
            }
            .padding()
        }
    }

    private var swiftUITab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("SwiftUI content")
                    .font(.title3.bold())

                DemoCardView()
                    .warpEffect(configuration: configuration, rollProgress: roll)
                    .background(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                Text("Original").font(.headline)
                DemoCardView()
                    .frame(width: cardWidth)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                controls
            }
            .padding()
        }
    }

    private func makeCards() {
        guard warpCard == nil else { return }
        warpCard = DemoCard.make(width: cardWidth)
        originalCard = DemoCard.make(width: cardWidth)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Edge", selection: $edge) {
                Text("Top").tag(WarpView.Edge.top)
                Text("Bottom").tag(WarpView.Edge.bottom)
                Text("Left").tag(WarpView.Edge.left)
                Text("Right").tag(WarpView.Edge.right)
            }
            .pickerStyle(.segmented)

            slider("Segments", value: $segmentCount, range: 2...24, format: "%.0f")
            slider("Arc height", value: $arcHeight, range: 20...140, format: "%.0f")
            slider("Perspective", value: $perspective, range: 100...1000, format: "%.0f")
            slider("Roll", value: $roll, range: 0...1, format: "%.2f")

            Button(roll > 0.5 ? "Roll out" : "Roll in") {
                roll = roll > 0.5 ? 0 : 1
            }

            Toggle("Fade mask", isOn: $fadeMask)
            Toggle("Depth overlay", isOn: $depthOverlay)
            Toggle("Edge blur", isOn: $edgeBlur)
            Toggle("Safe mode (no private API)", isOn: $safeMode)
        }
        .font(.footnote)
    }

    private func slider(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        format: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(title): \(String(format: format, value.wrappedValue))")
                .font(.caption.monospaced())
            Slider(value: value, in: range)
        }
    }
}

private struct CardView: UIViewRepresentable {
    let view: UIView
    func makeUIView(context: Context) -> UIView { view }
    func updateUIView(_ uiView: UIView, context: Context) {}
}
