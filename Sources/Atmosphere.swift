import SwiftUI
import Combine
import UIKit

extension BrewSeason {
    var colors:[Color] {
        switch self {
        case .halloween: return [.orange,.purple,.mint]
        case .autumn: return [.orange,.red,.yellow]
        case .love: return [.pale,.rose,.pink]
        case .winter: return [.cyan,.white,.cream]
        case .spring: return [.pale,.cream,.yellow]
        default: return [.rose,.yellow,.mint,.pale,.cyan]
        }
    }
}

private func dot(_ ctx: inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ color:Color) {
    let rect = CGRect(x:x-r,y:y-r,width:r*2,height:r*2)
    ctx.fill(Path(ellipseIn:rect),with:.color(color))
}
private func cookie(_ ctx: inout GraphicsContext) {
    dot(&ctx,0,0,10,.latte)
    for (x,y) in [(-5,-3),(2,-6),(4,2),(-2,5),(-1,0)] {
        dot(&ctx,CGFloat(x),CGFloat(y),1.45,.roast)
    }
}

struct BrewSky:View {
    let song:Song?
    let playing:Bool
    let celebration:Int
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage("fallingSky") var sky = true
    @AppStorage("seasonDecor") var seasons = true
    @AppStorage("artBackdrop") var aura = true
    @State private var start = Date()
    @State private var rain = Date.distantPast
    @State private var drift:CGFloat = 0
    @State private var lastFrame = Date()
    @State private var low = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var theme = BrewSeason(Date())
    private var running:Bool { !reduce && !low && phase == .active && sky }
    var body:some View {
        ZStack {
            Color.roast
            if aura, let url = song?.art {
                GeometryReader { box in
                    AsyncImage(url:url) { image in
                        image.resizable().scaledToFill().frame(width:box.size.width,height:box.size.height)
                            .clipped().blur(radius:65).opacity(0.23)
                    } placeholder: { Color.clear }
                }.id(url).transition(.opacity)
            }
            if sky {
                RadialGradient(colors:[Color(brew:0x713646).opacity(0.29),.clear],center:.topTrailing,startRadius:0,endRadius:480)
                Canvas { ctx,size in
                    paint(&ctx,size)
                }
            }
        }
        .animation(reduce ? nil : .easeInOut(duration:0.85),value:song?.cover)
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.significantTimeChangeNotification)) { _ in theme = BrewSeason(Date()) }
        .onChange(of:phase) { theme = BrewSeason(Date()) }
        .onChange(of:celebration) { if running { rain = Date() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) { _ in low = ProcessInfo.processInfo.isLowPowerModeEnabled }
        .task(id:running) {
            guard running else { return }
            while !Task.isCancelled {
                let now = Date()
                let dt = min(0.1,now.timeIntervalSince(lastFrame))
                lastFrame = now
                drift += CGFloat(dt) * (playing ? 15 : 7)
                try? await Task.sleep(for:.milliseconds(45))
            }
        }
    }
    private func paint(_ ctx:inout GraphicsContext,_ size:CGSize) {
        let elapsed = CGFloat(lastFrame.timeIntervalSince(start))
        let age = CGFloat(lastFrame.timeIntervalSince(rain))
        // Stagger six lanes. Neighbours in a lane keep their spacing on every screen size.
        let span = max(1, size.height - 155)
        let laneWidth = size.width / 6
        for i in 0..<36 {
            var c = ctx
            let k = CGFloat(i)
            let row = i / 6
            let lane = (i + row * 5) % 6
            let speed = CGFloat(0.74) + CGFloat((lane * 5 + 2) % 6) * 0.13
            let sway = sin(elapsed * 0.42 + k * 2.4) * 0.17
            let jitter = CGFloat((i * 17) % 29) / 100 - 0.14
            let x = laneWidth * (CGFloat(lane) + 0.5 + jitter + sway)
            let stagger = CGFloat((lane * 13 + row * 7) % 23) / 40
            let origin = span * (CGFloat(row) + stagger) / 6
            let travel = (origin + drift * speed).truncatingRemainder(dividingBy:span)
            let fade = min(1, min(travel, span - travel) / 36)
            c.translateBy(x:x,y:travel + 68)
            c.rotate(by:.radians(Double(k+elapsed*0.18)))
            c.opacity = Double(fade) * (i%4 == 0 ? 0.21 : 0.15)
            if i%5 == 0 {
                let scale:CGFloat = 0.55 + CGFloat(i%4)*0.09
                c.scaleBy(x:scale,y:scale)
                cookie(&c)
            } else if i%3 == 0 {
                let icon = seasons && i%2 == 0 ? (theme.particle ?? "music.note") : "music.note"
                c.draw(Image(systemName:icon),in:CGRect(x:-6,y:-6,width:12,height:12))
            } else {
                c.fill(Path(roundedRect:CGRect(x:0,y:0,width:3,height:5),cornerRadius:1),with:.color(i%2 == 0 ? .pale : .cream))
            }
        }
        if age>=0 && age<2 {
            for i in 0..<14 {
                var c = ctx
                let delay = CGFloat((i * 9) % 14) * 0.036
                let t = age - delay
                guard t > 0 else { continue }
                let y = 68 + t*t*0.63*size.height
                guard y < size.height - 87 else { continue }
                c.translateBy(x:size.width*CGFloat(1 + (i*5)%14)/15,y:y)
                c.rotate(by:.radians(Double(age)*4+Double(i)))
                c.opacity = 0.6 * Double(min(1, min(y - 68, size.height - 87 - y) / 35))
                cookie(&c)
            }
        }
    }
}

struct Garland:View {
    @AppStorage("seasonDecor") var enabled = true
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var theme = BrewSeason(Date())
    var body:some View {
        Group {
        if enabled && theme != .summer {
            TimelineView(.animation(minimumInterval:0.12,paused:reduce || ProcessInfo.processInfo.isLowPowerModeEnabled)) { tick in
                Canvas { ctx,size in
                    let step = size.width/14
                    let colors = theme.colors
                    for i in 0...14 {
                        let x = CGFloat(i)*step
                        var wire = Path()
                        wire.move(to:CGPoint(x:x-step,y:1))
                        wire.addQuadCurve(to:CGPoint(x:x,y:1),control:CGPoint(x:x-step/2,y:8))
                        ctx.stroke(wire,with:.color(.latte.opacity(0.35)),lineWidth:0.7)
                        var c = ctx
                        c.opacity = 0.76+0.23*sin(tick.date.timeIntervalSinceReferenceDate*2+Double(i))
                        let color = colors[i%colors.count]
                        c.addFilter(.shadow(color:color,radius:4))
                        if theme == .christmas || theme == .halloween {
                            c.fill(Path(ellipseIn:CGRect(x:x-2,y:2,width:4,height:6)),with:.color(color))
                        } else {
                            let icon = theme == .birthday ? "triangle.fill" : (theme.particle ?? "music.note")
                            c.addFilter(.colorMultiply(color))
                            c.draw(Image(systemName:icon),in:CGRect(x:x-4,y:1,width:8,height:8))
                        }
                    }
                }
            }.frame(height:12).allowsHitTesting(false).accessibilityHidden(true)
        }
        }
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.significantTimeChangeNotification)) { _ in theme = BrewSeason(Date()) }
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.didBecomeActiveNotification)) { _ in theme = BrewSeason(Date()) }
    }
}

struct MusicBear:View {
    let playing:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @AppStorage("musicBear") var show = true
    var body:some View {
        if show {
            TimelineView(.animation(minimumInterval:0.06,paused:reduce || !playing || ProcessInfo.processInfo.isLowPowerModeEnabled)) { tick in
                Canvas { ctx,_ in
                    let hour = Calendar.current.component(.hour,from:tick.date)
                    let seconds = tick.date.timeIntervalSinceReferenceDate
                    let sleepy = hour < 5 || !playing || (!reduce && seconds.truncatingRemainder(dividingBy:4.3) < 0.15)
                    let bounce = playing && !reduce ? CGFloat(1 + sin(seconds*4.6))*1.3 : 0
                    ctx.translateBy(x:20,y:23-bounce)
                    let brown = Color(brew:0xad7658)
                    for x:CGFloat in [-10,10] {
                        dot(&ctx,x,-9,5.5,brown)
                        dot(&ctx,x,-9,3,.pale)
                    }
                    dot(&ctx,0,0,13.5,brown)
                    dot(&ctx,0,4,5,.cream)
                    dot(&ctx,0,2,1.8,.roast)
                    for x:CGFloat in [-6,6] {
                        if sleepy {
                            let r = CGRect(x:x-2,y:-2,width:4,height:1.6)
                            ctx.fill(Path(roundedRect:r,cornerRadius:0.8),with:.color(.roast))
                        } else { dot(&ctx,x,-2,1.6,.roast) }
                        dot(&ctx,x*1.35,2,1.7,.pale)
                        if playing {
                            ctx.fill(Path(roundedRect:CGRect(x:x*2.4-2.5,y:-4,width:5,height:10),cornerRadius:2),with:.color(.rose))
                        }
                    }
                }
            }.frame(width:40,height:40).accessibilityHidden(true)
        }
    }
}

struct HeartPop:View {
    @State private var spread = false
    var body:some View {
        ZStack {
            ForEach(0..<8,id:\.self) { i in
                Image(systemName:"heart.fill").font(.system(size:9)).foregroundStyle(i%2 == 0 ? Color.pale : Color.rose)
                    .offset(y:spread ? -38 : -6).rotationEffect(.degrees(Double(i)*45))
                    .opacity(spread ? 0 : 1)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
        .onAppear { withAnimation(.easeOut(duration:0.62)) { spread = true } }
    }
}
