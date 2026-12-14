import SwiftUI

struct QueuePage:View {
    @EnvironmentObject var p:Player
    var body:some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment:.leading,spacing:12) {
                    ForEach(p.queue.indices,id:\.self) { i in
                        if i == 0 && p.index > 0 { heading("Previously played") }
                        if i == p.index { heading("Now playing").id("current") }
                        if i == p.index + 1 {
                            HStack {
                                heading("Up next")
                                Spacer()
                                Button("Clear") { withAnimation(.snappy(duration:0.25)) { p.clearUpcoming() } }
                                    .font(.brew(13,"Bold")).foregroundStyle(Color.pale).padding(.top,6)
                            }
                        }
                        if i > p.index {
                            row(i,p.queue[i]).modifier(SwipeToRemove { p.editUpcoming(i,moveTo:nil) })
                        } else {
                            row(i,p.queue[i])
                        }
                    }
                }.padding(.vertical,10)
            }.onChange(of:p.index,initial:true) { proxy.scrollTo("current",anchor:.top) }
        }
    }
    func heading(_ name:String) -> some View {
        Text(name).font(.brew(17,"ExtraBold")).foregroundStyle(Color.cream).padding(.top,6)
    }
    func row(_ i:Int,_ song:Song) -> some View {
        HStack(spacing:4) {
            Button {
                if i == p.index { p.toggle() } else { p.start(p.queue,at:i) }
            } label: { TrackLabel(song:song,active:p.index == i) }
            if i == p.index { Meter(playing:p.playing) }
            if i > p.index {
                Menu {
                    if i > p.index+1 {
                        Button("Play next",systemImage:"arrow.up.to.line") { p.editUpcoming(i,moveTo:p.index+1) }
                        Button("Move up",systemImage:"arrow.up") { p.editUpcoming(i,moveTo:i-1) }
                    }
                    if i+1 < p.queue.count {
                        Button("Move down",systemImage:"arrow.down") { p.editUpcoming(i,moveTo:i+1) }
                    }
                    Button("Remove from queue",systemImage:"minus.circle",role:.destructive) { p.editUpcoming(i,moveTo:nil) }
                } label: { Glyph("more").frame(width:44,height:44) }.accessibilityLabel("Edit queue position")
            }
        }
    }
}

// In the queue, swipe an upcoming song to the left to take it out.
struct SwipeToRemove:ViewModifier {
    let action:() -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shift:CGFloat = 0
    @State private var armed = false
    @State private var tracking = false
    @State private var decided = false
    @GestureState private var dragging = false
    private func settle() {
        tracking = false
        decided = false
        armed = false
        withAnimation(reduce ? nil : .spring(response:0.32,dampingFraction:0.78)) { shift = 0 }
    }
    func body(content:Content) -> some View {
        content
            .offset(x:shift)
            .background(alignment:.trailing) {
                if shift < -2 {
                    HStack(spacing:6) {
                        Image(systemName:"minus.circle.fill")
                        Text("Remove").font(.brew(13,"ExtraBold"))
                    }
                    .foregroundStyle(armed ? Color.ink : Color.pale)
                    .padding(.horizontal,12).padding(.vertical,7)
                    .background(armed ? Color.rose : Color.rose.opacity(0.16),in:Capsule())
                    .opacity(Double(min(1,-shift/36)))
                    .padding(.trailing,8)
                    .animation(reduce ? nil : .snappy(duration:0.18),value:armed)
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance:16)
                    .updating($dragging) { _,state,_ in state = true }
                    .onChanged { v in
                        let dx = v.translation.width, dy = v.translation.height
                        if !decided {
                            decided = true
                            tracking = dx < 0 && -dx > abs(dy) * 1.6
                        }
                        guard tracking else { return }
                        shift = min(0,max(-130,dx * 0.8))
                        let ready = shift <= -86
                        if ready != armed { armed = ready }
                    }
                    .onEnded { _ in
                        let remove = tracking && armed
                        settle()
                        if remove { action() }
                    }
            )
            .onChange(of:dragging) { _,now in if !now && (tracking || decided) { settle() } }
            .sensoryFeedback(.impact(weight:.medium),trigger:armed) { _,now in now }
    }
}

struct BrewSeek:View {
    @EnvironmentObject var p:Player
    @ObservedObject var progress:PlaybackProgress
    @Environment(\.accessibilityReduceMotion) private var reduce
    @GestureState private var fraction:CGFloat? = nil
    var body:some View {
        let total = max(0.001,p.duration)
        let percent = fraction ?? CGFloat(min(1,progress.time/total))
        VStack(spacing:0) {
            GeometryReader { g in
                let width = max(1,g.size.width)
                let x = width*percent
                ZStack(alignment:.leading) {
                    Capsule().fill(.white.opacity(0.23)).frame(height:4)
                    Capsule().fill(fraction == nil ? Color.cream : Color.rose).frame(width:x,height:4)
                    Circle().fill(Color.cream).frame(width:12,height:12).scaleEffect(fraction == nil ? 1 : 1.45).offset(x:x-6)
                    if fraction != nil {
                        Text(stamp(Double(percent)*total)).font(.brew(13,"Bold")).monospacedDigit()
                            .frame(width:62,height:30).background(Color.ink,in:Capsule())
                            .offset(x:min(max(0,x-31),max(0,width-62)),y:-32)
                    }
                }.frame(width:width,height:g.size.height,alignment:.leading).contentShape(Rectangle())
                .animation(reduce || fraction != nil ? nil : .linear(duration:0.1),value:progress.time)
                .gesture(DragGesture(minimumDistance:0).updating($fraction) { event,state,_ in
                    state = min(1,max(0,event.location.x/width))
                }.onEnded { event in
                    p.seek(Double(min(1,max(0,event.location.x/width)))*total)
                })
            }.frame(height:44).disabled(p.duration <= 0)
            HStack { Text(stamp(Double(percent)*total)); Spacer(); Text(stamp(p.duration)) }
                .font(.brew(12)).monospacedDigit().foregroundStyle(.white.opacity(0.76)).padding(.top,-10)
        }.accessibilityElement(children:.ignore).accessibilityLabel("Playback position")
        .accessibilityValue(stamp(progress.time)+" of "+stamp(p.duration))
        .accessibilityAdjustableAction { direction in
            p.seek(progress.time + (direction == .increment ? 10 : -10))
        }
    }
    func stamp(_ seconds:Double) -> String {
        String(format:"%d:%02d",Int(seconds)/60,Int(seconds)%60)
    }
}

struct MiniBackground:View {
    let song:Song
    @AppStorage("artBackdrop") private var backdrop = true
    var body:some View {
        Color.mocha.overlay {
            if backdrop,let url = song.art {
                AsyncImage(url:url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill().blur(radius:26).overlay(Color.roast.opacity(0.63))
                    }
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius:12)).allowsHitTesting(false)
    }
}
