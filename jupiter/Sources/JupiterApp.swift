import SwiftUI

@main
struct JupiterApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

/// Jupiter turning in deep space, rendered entirely by one SwiftUI `colorEffect`
/// shader: creamy zones and brown belts sheared by opposing zonal jets, curling
/// storm filaments, the Great Red Spot rolling around the limb, and a small moon
/// crossing in front with its shadow on the cloud tops. Touch the planet to stir
/// up a bright new storm.
struct ContentView: View {
    @State private var touch: CGPoint?
    @State private var isTouching = false
    private let start = Date()

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let t = timeline.date.timeIntervalSince(start)
                let center = CGPoint(x: geo.size.width / 2, y: geo.size.height * 0.44)
                Rectangle()
                    .colorEffect(ShaderLibrary.jupiter(
                        .float2(geo.size),
                        .float(Float(t)),
                        .float2(touch ?? center),
                        .float(isTouching ? 1 : 0)
                    ))
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { touch = $0.location; isTouching = true }
                    .onEnded { _ in isTouching = false }
            )
        }
        .ignoresSafeArea()
        .background(.black)
        .statusBarHidden()
    }
}
