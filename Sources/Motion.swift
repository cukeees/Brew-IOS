import CoreMotion
import SwiftUI

// The player cover leans a little as you tilt the phone, with a soft shine sliding across it (0.7).
final class Tilt:ObservableObject {
    @Published var x = 0.0
    @Published var y = 0.0
    private let manager = CMMotionManager()
    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0/30
        manager.startDeviceMotionUpdates(to:.main) { [weak self] motion,_ in
            guard let self, let g = motion?.gravity else { return }
            // Upright in the hand is about y = -0.6: that's "straight".
            self.x = self.x + (max(-1,min(1,g.x)) - self.x) * 0.25
            self.y = self.y + (max(-1,min(1,g.y + 0.6)) - self.y) * 0.25
        }
    }
    func stop() { manager.stopDeviceMotionUpdates() }
}

struct Tilted<Content:View>:View {
    var radius:CGFloat = 10
    @ViewBuilder let content:Content
    @StateObject private var tilt = Tilt()
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    var body:some View {
        let x = reduce ? 0 : tilt.x, y = reduce ? 0 : tilt.y
        content
            .overlay {
                LinearGradient(colors:[.white.opacity(0.18),.clear,.clear],
                               startPoint:UnitPoint(x:0.2 - x*0.6,y:-0.1 + y*0.4),endPoint:UnitPoint(x:0.9 - x*0.6,y:1))
                    .blendMode(.plusLighter)
                    .clipShape(RoundedRectangle(cornerRadius:radius))
                    .allowsHitTesting(false)
            }
            .rotation3DEffect(.degrees(x * 10),axis:(x:0,y:1,z:0),perspective:0.55)
            .rotation3DEffect(.degrees(y * -8),axis:(x:1,y:0,z:0),perspective:0.55)
            .onAppear { if !reduce { tilt.start() } }
            .onDisappear { tilt.stop() }
            .onChange(of:phase) { if phase == .active && !reduce { tilt.start() } else { tilt.stop() } }
    }
}
