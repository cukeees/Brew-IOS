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

// Song aura (0.6): the colour of the playing cover tints the sky, and what falls depends on that colour.
// Red and pink covers bring hearts, orange and yellow stars, green petals, cyan snow, blue bubbles (they rise),
// purple stars, and grey or brown covers music notes. Each song also drifts at its own steady pace.
struct SongAura:Equatable {
    enum Kind { case heart, star, petal, snow, bubble, note }
    let id:String
    let color:Color
    let light:Color
    let kind:Kind
    let pace:CGFloat
    var symbol:String {
        switch kind {
        case .heart: return "heart.fill"
        case .star: return "sparkle"
        case .petal: return "camera.macro"
        case .snow: return "snowflake"
        case .bubble: return "circle"
        case .note: return "music.note"
        }
    }
    static func == (a:SongAura,b:SongAura) -> Bool { a.id == b.id }
    // Average an 8×8 copy of the cover, leaning towards its most colourful pixels.
    static func from(_ image:UIImage,id:String) -> SongAura? {
        guard let cg = image.cgImage,
              let ctx = CGContext(data:nil,width:8,height:8,bitsPerComponent:8,bytesPerRow:32,
                                  space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(cg,in:CGRect(x:0,y:0,width:8,height:8))
        guard let raw = ctx.data else { return nil }
        let px = raw.bindMemory(to:UInt8.self,capacity:256)
        var r = 0.0, g = 0.0, b = 0.0, weight = 0.0
        for i in 0..<64 {
            let pr = Double(px[i*4])/255, pg = Double(px[i*4+1])/255, pb = Double(px[i*4+2])/255
            let hi = max(pr,pg,pb), lo = min(pr,pg,pb)
            let w = 0.25 + (hi > 0 ? (hi-lo)/hi : 0)
            r += pr*w; g += pg*w; b += pb*w; weight += w
        }
        guard weight > 0 else { return nil }
        var hue:CGFloat = 0, sat:CGFloat = 0, bright:CGFloat = 0, alpha:CGFloat = 0
        UIColor(red:r/weight,green:g/weight,blue:b/weight,alpha:1).getHue(&hue,saturation:&sat,brightness:&bright,alpha:&alpha)
        let degrees = hue*360
        let kind:Kind
        if sat < 0.18 || bright < 0.14 { kind = .note }
        else if degrees < 18 || degrees >= 320 { kind = .heart }
        else if degrees < 65 { kind = .star }
        else if degrees < 165 { kind = .petal }
        else if degrees < 200 { kind = .snow }
        else if degrees < 260 { kind = .bubble }
        else { kind = .star }
        // Covers are often dark: keep the hue, make it bright enough to glow.
        let vivid = sat < 0.18 ? sat : min(0.85,max(0.5,sat))
        var hash:UInt32 = 0
        for u in id.unicodeScalars { hash = hash &* 31 &+ u.value }
        return SongAura(id:id,color:Color(hue:Double(hue),saturation:Double(vivid),brightness:0.95),
                        light:Color(hue:Double(hue),saturation:Double(vivid)*0.45,brightness:1),
                        kind:kind,pace:0.8 + CGFloat(hash % 50)/100)
    }
}

// The sky keeps its own clock outside SwiftUI state, so drawing a frame never re-renders the screen around it.
private final class SkyClock {
    let start = Date()
    var last:Date?
    var drift:CGFloat = 0
    func advance(to now:Date,speed:CGFloat) {
        let dt = min(0.1,max(0,now.timeIntervalSince(last ?? now)))
        last = now
        drift += CGFloat(dt) * speed
    }
}

struct BrewSky:View {
    let song:Song?
    let playing:Bool
    let celebration:Int
    var aura:SongAura? = nil
    var level:(() -> Double)? = nil
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage("fallingSky") var sky = true
    @AppStorage("seasonDecor") var seasons = true
    @AppStorage("artBackdrop") var backdrop = true
    @AppStorage("songAura") var auraOn = true
    @State private var clock = SkyClock()
    @State private var rain = Date.distantPast
    @State private var low = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var theme = BrewSeason(Date())
    private var running:Bool { !reduce && phase == .active && sky }
    private var tint:SongAura? { auraOn ? aura : nil }
    var body:some View {
        ZStack {
            Color.roast
            if backdrop, let url = song?.art {
                GeometryReader { box in
                    AsyncImage(url:url) { image in
                        image.resizable().scaledToFill().frame(width:box.size.width,height:box.size.height)
                            .clipped().blur(radius:65).opacity(0.23)
                    } placeholder: { Color.clear }
                }.id(url).transition(.opacity)
            }
            if let tint {
                RadialGradient(colors:[tint.color.opacity(0.24),tint.color.opacity(0.07),.clear],
                               center:.bottom,startRadius:0,endRadius:620)
                    .id(tint.id).transition(.opacity)
            }
            if sky {
                RadialGradient(colors:[Color(brew:0x713646).opacity(0.29),.clear],center:.topTrailing,startRadius:0,endRadius:480)
                // Low Power Mode keeps the sky moving, just at fewer frames per second.
                TimelineView(.animation(minimumInterval:low ? 1.0/15 : 1.0/30,paused:!running)) { timeline in
                    Canvas { ctx,size in
                        // The bass of the song pushes the sky along (when Brew has the song's bass map).
                        let beat = playing ? (level?() ?? 0) : 0
                        clock.advance(to:timeline.date,speed:(playing ? 15 + CGFloat(beat)*24 : 7) * (tint?.pace ?? 1))
                        paint(&ctx,size,now:timeline.date)
                    }
                }
            }
        }
        .animation(reduce ? nil : .easeInOut(duration:0.85),value:song?.cover)
        .animation(reduce ? nil : .easeInOut(duration:0.9),value:tint)
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.significantTimeChangeNotification)) { _ in theme = BrewSeason(Date()) }
        .onChange(of:phase) { theme = BrewSeason(Date()) }
        .onChange(of:celebration) { if running { rain = Date() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) { _ in
            Task { @MainActor in low = ProcessInfo.processInfo.isLowPowerModeEnabled }
        }
    }
    private func paint(_ ctx:inout GraphicsContext,_ size:CGSize,now:Date) {
        let elapsed = CGFloat(now.timeIntervalSince(clock.start))
        let age = CGFloat(now.timeIntervalSince(rain))
        let drift = clock.drift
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
            let fall = (origin + drift * speed).truncatingRemainder(dividingBy:span)
            let special = i%5 != 0 && i%3 == 0
            // Bubbles float up instead of falling.
            let travel = special && tint?.kind == .bubble ? span - fall : fall
            let fade = min(1, min(travel, span - travel) / 36)
            c.translateBy(x:x,y:travel + 68)
            c.rotate(by:.radians(Double(k+elapsed*0.18)))
            c.opacity = Double(fade) * (i%4 == 0 ? 0.21 : 0.15)
            if i%5 == 0 {
                let scale:CGFloat = 0.55 + CGFloat(i%4)*0.09
                c.scaleBy(x:scale,y:scale)
                cookie(&c)
            } else if special {
                if let tint {
                    c.opacity = Double(fade) * 0.3
                    if tint.kind == .bubble {
                        let r:CGFloat = 4 + CGFloat(i%4)*1.5
                        c.stroke(Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2)),with:.color(tint.light),lineWidth:1.2)
                    } else {
                        var symbol = c.resolve(Image(systemName:tint.symbol))
                        symbol.shading = .color(i%2 == 0 ? tint.light : tint.color)
                        c.draw(symbol,in:CGRect(x:-6,y:-6,width:12,height:12))
                    }
                } else {
                    let icon = seasons && i%2 == 0 ? (theme.particle ?? "music.note") : "music.note"
                    c.draw(Image(systemName:icon),in:CGRect(x:-6,y:-6,width:12,height:12))
                }
            } else {
                let pinkBit = tint?.color ?? .pale
                let creamBit = tint?.light ?? .cream
                c.fill(Path(roundedRect:CGRect(x:0,y:0,width:3,height:5),cornerRadius:1),with:.color(i%2 == 0 ? pinkBit : creamBit))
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

// The drop (0.7): when a song drops, a pink flash, two shockwave rings and a burst of cookies and
// sprinkles fly out over the screen (with a firm knock from the phone). Like the web player.
struct DropBurst:View {
    let trigger:Int
    var tint:Color = .rose
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var start:Date?
    var body:some View {
        Group {
            if let start {
                TimelineView(.animation) { timeline in
                    Canvas { ctx,size in draw(&ctx,size,age:timeline.date.timeIntervalSince(start)) }
                }.ignoresSafeArea()
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
        .onChange(of:trigger) {
            guard !reduce else { return }
            let mine = Date()
            start = mine
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(1700))
                if start == mine { start = nil }
            }
        }
    }
    private func draw(_ ctx:inout GraphicsContext,_ size:CGSize,age:Double) {
        let t = CGFloat(max(0,age))
        let cx = size.width/2, cy = size.height*0.42
        if t < 0.45 {
            var c = ctx
            c.opacity = Double(0.34 * (1 - t/0.45))
            c.fill(Path(CGRect(origin:.zero,size:size)),
                   with:.radialGradient(Gradient(colors:[tint,tint.opacity(0)]),center:CGPoint(x:cx,y:cy),
                                        startRadius:0,endRadius:max(size.width,size.height)*0.8))
        }
        for k in 0..<2 {
            let rt = t - CGFloat(k)*0.12
            guard rt > 0, rt < 0.8 else { continue }
            var c = ctx
            c.opacity = Double(0.7 * (1 - rt/0.8))
            let r = 30 + rt*size.height*0.9
            c.stroke(Path(ellipseIn:CGRect(x:cx-r,y:cy-r,width:r*2,height:r*2)),
                     with:.color(k == 0 ? Color.pale : tint),lineWidth:6*(1-rt/0.8)+1)
        }
        for i in 0..<30 {
            let angle = Double(i) * 2.399
            let speed = CGFloat(340 + (i*53)%260)
            let x = cx + CGFloat(cos(angle)) * speed * t
            let y = cy + CGFloat(sin(angle)) * speed * t + 520 * t * t
            var c = ctx
            c.opacity = Double(max(0,1 - t/1.6))
            c.translateBy(x:x,y:y)
            c.rotate(by:.radians(angle + Double(t)*6))
            if i%3 == 0 {
                let s = 0.8 + CGFloat(i%4)*0.2
                c.scaleBy(x:s,y:s)
                cookie(&c)
            } else {
                c.fill(Path(roundedRect:CGRect(x:-2,y:-4,width:4,height:8),cornerRadius:2),with:.color(i%2 == 0 ? tint : Color.cream))
            }
        }
    }
}

// The cover gently pumps with the bass of the song (when Brew has its bass map).
struct BeatPulse:ViewModifier {
    @EnvironmentObject private var p:Player
    @Environment(\.accessibilityReduceMotion) private var reduce
    @ViewBuilder func body(content:Content) -> some View {
        if reduce || !p.beatReady {
            content
        } else {
            TimelineView(.animation(minimumInterval:1.0/30,paused:!p.playing)) { _ in
                content.scaleEffect(1 + CGFloat(max(0,p.bass(at:p.lyricTime) - 0.35)) * 0.07)
            }
        }
    }
}
