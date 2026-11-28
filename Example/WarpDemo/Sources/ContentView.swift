import SwiftUI
import UIKit
import WarpEffect

struct ContentView: View {
    @State private var segmentCount: Double = 12
    @State private var arcHeight: Double = 80
    @State private var perspective: Double = 250
    @State private var warpCard: UIView?
    @State private var originalCard: UIView?
    @State private var selection = ProcessInfo.processInfo.arguments.contains("-tab-swiftui") ? 1 : 0

    private var configuration: WarpView.Configuration {
        WarpView.Configuration(
            segmentCount: Int(segmentCount),
            arcHeight: arcHeight,
            perspective: perspective,
            sign: 1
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
    }

    private var uiKitTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("UIKit source (UIView)")
                    .font(.title3.bold())

                if let warpCard {
                    WarpEffectView(source: warpCard, configuration: configuration)
                        .frame(height: configuration.bandHeight + 40)
                        .background(Color.black)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                Text("Original").font(.headline)
                if let originalCard {
                    CardView(view: originalCard)
                        .frame(height: 220)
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

                WarpedView(configuration: configuration) {
                    DemoCardView()
                }
                .frame(height: configuration.bandHeight + 40)
                .background(Color.black)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                Text("Original").font(.headline)
                DemoCardView()
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                controls
            }
            .padding()
        }
    }

    private func makeCards() {
        guard warpCard == nil else { return }
        let width = UIScreen.main.bounds.width - 32
        warpCard = DemoCard.make(width: width)
        originalCard = DemoCard.make(width: width)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            slider("Segments", value: $segmentCount, range: 2...24, format: "%.0f")
            slider("Arc height", value: $arcHeight, range: 20...140, format: "%.0f")
            slider("Perspective", value: $perspective, range: 100...1000, format: "%.0f")
        }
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
