import SwiftUI

struct NowPlaying: View {
    @EnvironmentObject var p:Player
    @Environment(\.dismiss) var dismiss
    @AppStorage("artBackdrop") private var backdrop = true
    @AppStorage("songAura") private var auraOn = true
    @AppStorage("brewBeat") private var feelBeat = true
    @State private var punch = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @GestureState private var pull:CGFloat = 0
    private var pullDown:some Gesture {
        DragGesture(minimumDistance:12)
            .updating($pull) { event,state,_ in
                if event.translation.height > abs(event.translation.width) { state = event.translation.height }
            }.onEnded { event in
                if event.translation.height > 85 || event.predictedEndTranslation.height > 230 { dismiss() }
            }
    }
    @State private var mode = 0
    @AppStorage("brewVideo") private var video = true
    @State private var saveQueue = false
    @State private var queueTitle = ""
    var body:some View {
        ZStack {
            Color.roast.ignoresSafeArea()
            if let t = p.current {
                ZStack { background(t).id(t.cover ?? t.id).transition(.opacity) }
                    .animation(reduce ? nil : .easeInOut(duration:0.45),value:t.cover)
                VStack(spacing:6) {
                    HStack {
                        Button { dismiss() } label: { Glyph("chevDown").frame(width:44,height:44) }.accessibilityLabel("Close")
                        VStack(spacing:1) {
                            Text("Playing from").font(.brew(11)).foregroundStyle(.white.opacity(0.7))
                            Text(p.source).font(.brew(13,"Bold")).lineLimit(1)
                        }.frame(maxWidth:.infinity)
                        SongMenu(song:t)
                    }.padding(.horizontal,-10).contentShape(Rectangle()).simultaneousGesture(pullDown)
                    if mode == 1 { HStack { TrackLabel(song:t); Heart(song:t) } }
                    mainPanel(t)
                    if mode == 0 {
                        HStack {
                            VStack(alignment:.leading,spacing:2) {
                                // Tap the title for its album, the artist for the artist page.
                                Button { open(albumOf(t) ?? artistOf(t)) } label: {
                                    SongTitle(song:t).font(.brew(22,"ExtraBold")).tracking(-0.22).contentTransition(.interpolate)
                                }.buttonStyle(.plain).foregroundStyle(Color.cream)
                                Button { open(artistOf(t)) } label: {
                                    Text(t.artist).font(.brew(16,"Regular")).foregroundStyle(.white.opacity(0.72))
                                }.buttonStyle(.plain)
                            }.lineLimit(1)
                            Spacer()
                            Heart(song:t)
                        }.padding(.top,8).animation(reduce ? nil : .easeOut(duration:0.23),value:t.id)
                    }
                    BrewSeek(progress:p.progress).id(t.id)
                    controls
                    footer
                }.padding(.horizontal,22).padding(.bottom,8)
            }
        }.buttonStyle(.plain).foregroundStyle(Color.cream)
            .overlay { DropBurst(trigger:p.dropCount,tint:p.aura?.color ?? .rose) }
            .offset(y:reduce ? 0 : pull)
            // The drop: the cover punches out, then settles.
            .onChange(of:p.dropCount) {
                withAnimation(.spring(response:0.18,dampingFraction:0.5)) { punch = true }
                Task { @MainActor in
                    try? await Task.sleep(for:.milliseconds(200))
                    withAnimation(.spring(response:0.5,dampingFraction:0.6)) { punch = false }
                }
            }
            // Feel the beat: a small knock from the phone on every kick drum while the player is open.
            .task(id:"\(p.current?.id ?? "")|\(p.playing)|\(p.beatReady)|\(feelBeat)") {
                guard feelBeat, p.playing, p.beatReady else { return }
                Haptics.prepare()
                var average = 0.3, last = 0.0
                while !Task.isCancelled {
                    let level = p.bass(at:p.lyricTime)
                    average += (level - average) * 0.08
                    let now = ProcessInfo.processInfo.systemUptime
                    if level > 0.55 && level > average * 1.35 + 0.08 && now - last > 0.24 {
                        last = now
                        Haptics.beat(level)
                    }
                    do { try await Task.sleep(for:.milliseconds(30)) } catch { return }
                }
            }
            .animation(reduce || pull > 0 ? nil : .snappy(duration:0.24),value:pull)
            .alert("Brew",isPresented:Binding(get:{ p.message != nil },set:{ if !$0 { p.message = nil } })) {
                Button("OK") { p.message = nil }
            } message: { Text(p.message ?? "") }
            .onChange(of:mode) { p.sound("whoosh") }
            .onChange(of:p.showLyrics,initial:true) {
                if p.showLyrics { mode = 1; p.showLyrics = false }
            }
            .onAppear {
                #if DEBUG
                if p.preview && ProcessInfo.processInfo.arguments.contains("-lyrics") { mode = 1 }
                if p.preview && ProcessInfo.processInfo.arguments.contains("-queue") { mode = 2 }
                #endif
            }
    }
    private func albumOf(_ t:Song) -> String? {
        p.catalog.albums.first { card in card.tracks.contains { $0.id == t.id } }?.id
    }
    private func artistOf(_ t:Song) -> String? {
        let id = "artist:" + Song.key(t.mainArtist)
        return p.catalog.artists.contains { $0.id == id } ? id : nil
    }
    private func open(_ id:String?) {
        guard let id else { return }
        p.sound("whoosh")
        p.route = "card:" + id
    }
    @ViewBuilder private func media(_ t:Song) -> some View {
        if video, let key = t.video, !key.isEmpty {
            BrewMovie(key:key,mobile:p.mobileVideos.contains(key),offset:t.m.videoOffset ?? 0,clock:p.progress)
                .id(key).padding(.vertical,10)
        } else {
                            Tilted { Cover(song:t,large:true,radius:10) }.id(t.id)
                                .modifier(BeatPulse())
                                .scaleEffect(punch && !reduce ? 1.09 : 1)
                                .shadow(color:.black.opacity(0.45),radius:25,y:20)
                                .scaleEffect(p.playing || reduce ? 1 : 0.94)
                                .animation(reduce ? nil : .snappy(duration:0.33),value:p.playing)
                                // Next slides in from the right, previous from the left.
                                .transition(reduce ? AnyTransition.opacity : AnyTransition.asymmetric(
                                    insertion:.offset(x:70*p.skipDirection).combined(with:.opacity).combined(with:.scale(scale:0.9)),
                                    removal:.offset(x:-70*p.skipDirection).combined(with:.opacity).combined(with:.scale(scale:0.9))))
                                .padding(.vertical,10).gesture(DragGesture(minimumDistance:35).onEnded { v in
                                    if v.translation.height > 75 { dismiss() }
                                    else if v.translation.width < -50 { p.next() }
                                    else if v.translation.width > 50 { p.previous() }
                                })
        }
    }
    private func mainPanel(_ t:Song) -> some View {
                    ZStack {
                        switch mode {
                        case 1: LyricView(song:t,progress:p.progress).id(t.id).transition(.opacity)
                        case 2: QueuePage().transition(.opacity)
                        default:
                            media(t)
                        }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                        .animation(reduce ? nil : .easeInOut(duration:0.22),value:t.id)
    }
    func background(_ t:Song) -> some View {
        GeometryReader { g in
            ZStack {
                LinearGradient(colors:[Color(brew:0x7b414c),Color.roast,Color(brew:0x402533)],startPoint:.topLeading,endPoint:.bottomTrailing)
                AsyncImage(url:backdrop ? t.art : nil) { phase in
                    if let image = phase.image { image.resizable().scaledToFill().scaleEffect(1.3).blur(radius:65) }
                }
                LinearGradient(colors:[.black.opacity(0.36),Color.roast.opacity(0.75)],startPoint:.top,endPoint:.bottom)
                if auraOn, let aura = p.aura {
                    // The song's own colour glows up from the bottom of the player.
                    RadialGradient(colors:[aura.color.opacity(0.3),.clear],center:.bottom,startRadius:0,endRadius:g.size.height*0.8)
                }
            }.frame(width:g.size.width,height:g.size.height).clipped()
        }.ignoresSafeArea().allowsHitTesting(false)
    }
    var controls:some View {
        HStack(spacing:0) {
            Button { p.changeShuffle() } label: { Glyph("shuffle").frame(width:44,height:48).foregroundStyle(p.shuffled ? Color.rose : .cream) }.accessibilityLabel("Shuffle")
            Spacer()
            Button { p.previous() } label: { Glyph("prev",30).frame(width:44,height:48) }.accessibilityLabel("Previous")
            Spacer()
            Button { p.toggle() } label: {
                Glyph(p.playing ? "pause" : "play",30).foregroundStyle(Color.roast).frame(width:72,height:72).background(.white,in:Circle())
            }.accessibilityLabel(p.playing ? "Pause" : "Play")
            Spacer()
            Button { p.next() } label: { Glyph("next",30).frame(width:44,height:48) }.accessibilityLabel("Next")
            Spacer()
            Button { p.cycleRepeat() } label: {
                Glyph(p.repeatMode == 1 ? "repeat1" : "repeat").foregroundStyle(p.repeatMode == 0 ? Color.cream : .rose).frame(width:44,height:48)
            }.accessibilityLabel(["Repeat off","Repeat one","Repeat all"][p.repeatMode])
        }.padding(.top,8).sensoryFeedback(.impact(weight:.light),trigger:p.playing)
    }
    var footer:some View {
        HStack {
            Menu {
                ForEach([Float(0.75),1,1.25,1.5,1.75,2],id:\.self) { value in
                    Button(String(format:"%gx",value)) { p.changeSpeed(value) }
                }
            } label: { Text(String(format:"%gx",p.speed)).font(.brew(14,"ExtraBold")).frame(minWidth:44,minHeight:44) }
            Spacer()
            Button { queueTitle = "Queue · "+p.source; saveQueue = true } label: {
                Image(systemName:"text.badge.plus").frame(width:44,height:44)
            }.accessibilityLabel("Save queue as playlist")
                .alert("Save queue as playlist",isPresented:$saveQueue) {
                    TextField("Playlist name",text:$queueTitle)
                    Button("Cancel",role:.cancel) {}
                    Button("Save") { Task { await p.createPlaylist(queueTitle,including:p.queue.map(\.id)) } }
                }
            Spacer()
            Menu {
                if let end = p.sleepUntil {
                    Text("Pausing at " + end.formatted(date:.omitted,time:.shortened))
                    Button("Cancel timer",role:.destructive) { p.sleepTimer(nil) }
                } else if p.sleepAfterSong {
                    Text("Pausing after this song")
                    Button("Cancel timer",role:.destructive) { p.sleepTimer(nil) }
                }
                Button("End of this song",systemImage:"music.note") { p.sleepAtEnd() }
                ForEach([10,15,30,45,60,90],id:\.self) { minutes in
                    Button("\(minutes) minutes") { p.sleepTimer(minutes) }
                }
            } label: {
                let sleeping = p.sleepUntil != nil || p.sleepAfterSong
                Image(systemName:sleeping ? "moon.fill" : "moon")
                    .foregroundStyle(sleeping ? Color.rose : Color.cream)
                    .frame(width:44,height:44)
            }.accessibilityLabel("Sleep timer")
            Spacer()
            if p.current?.video != nil {
                Button { video.toggle(); mode = 0 } label: {
                    Image(systemName:video ? "film.fill" : "film").foregroundStyle(video ? Color.rose : Color.cream)
                        .frame(width:44,height:44)
                }.accessibilityLabel(video ? "Show album cover" : "Show music video")
                Spacer()
            }
            modeButton(1,"lyrics")
            Spacer()
            modeButton(2,"queue")
        }.padding(.top,6)
    }
    func modeButton(_ n:Int,_ icon:String) -> some View {
        Button { withAnimation(reduce ? nil : .snappy(duration:0.2)) { mode = mode == n ? 0 : n } } label: {
            Glyph(icon).frame(width:44,height:44).foregroundStyle(n == mode ? Color.rose : .cream)
                .background(.white.opacity(n == mode ? 0.1 : 0),in:Circle())
        }.accessibilityLabel(icon)
    }
}

struct LyricView: View {
    @EnvironmentObject var p: Player
    let song: Song
    @ObservedObject var progress:PlaybackProgress
    @AppStorage("lyricSize") private var lyricSize = 30
    @AppStorage("lyricPink") private var pink = false
    @Environment(\.accessibilityReduceMotion) private var reduceLyrics
    @State private var following = true
    @State private var activeLine:Int?
    @Environment(\.scenePhase) private var scene
    private func locate(_ offset:Double) {
        let time = p.lyricTime-offset
        let hit = synced ? lines.lastIndex { ($0.start ?? .infinity) <= time } : nil
        if hit != activeLine { activeLine = hit }
    }
    @State private var offsetAdjust = 0.0
    @State private var tuning = false
    @State private var lines = [Lyrics.Line]()
    @State private var synced = false
    @State private var status = "Loading lyrics…"
    private func adjust(_ delta:Double) {
        offsetAdjust = max(-10,min(10,((offsetAdjust + delta)*10).rounded()/10))
        UserDefaults.standard.set(offsetAdjust,forKey:"lyric-offset-"+song.id)
    }
    @State private var ink = [LyricInk]()
    private let focus = UnitPoint(x:0.5,y:0.34)

    private func load(_ incoming:[Lyrics.Line], timed:Bool) {
        ink = incoming.enumerated().map { LyricInk($0.element,index:$0.offset) }
        lines = incoming
        synced = timed && incoming.contains { $0.start != nil }
        locate((song.m.lyricsOffset ?? 0) + offsetAdjust)
    }

    private func phrase(_ item:LyricInk,size:CGFloat,current:Bool,past:Bool,clock:Double) -> some View {
            VStack(alignment:.leading,spacing:4) {
                if item.hasLead {
                    item.text(active:current,past:past,plain:!synced,time:clock,pink:pink,reduced:reduceLyrics)
                        .font(.brew(size,"ExtraBold")).tracking(-0.015 * size)
                }
                if item.hasAside {
                    item.text(aside:true,active:current,past:past,plain:!synced,time:clock,pink:pink,reduced:reduceLyrics)
                        .font(.brew(size * 0.62,"Bold")).opacity(0.9)
                }
            }
    }

    private func row(_ i:Int, active:Int?, offset:Double) -> some View {
        let current = active == i
        let past = i < (active ?? -1)
        let size = CGFloat(lyricSize) * (lines[i].backgroundVocal ? 0.72 : 1.0)
        let item = ink[i]
        let clock = progress.time - offset
        return Button {
            if synced, let t = lines[i].start {
                following = true
                p.seek(max(0,t+offset))
            }
        } label: {
            Group {
                if current && !reduceLyrics && item.timed && p.playing {
                    TimelineView(.animation(minimumInterval:1.0/60)) { _ in
                        phrase(item,size:size,current:true,past:false,clock:p.lyricTime-offset)
                    }
                } else {
                    phrase(item,size:size,current:current,past:past,clock:clock)
                }
            }
            .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
            .frame(maxWidth:.infinity,minHeight:32,alignment:.leading)
            .padding(.vertical,size * 0.36).contentShape(Rectangle())
            .shadow(color:Color.rose.opacity(current ? 0.22 : 0),radius:10)
            .scaleEffect(current || !synced || reduceLyrics ? 1 : 0.97,anchor:.leading)
            .animation(reduceLyrics ? nil : .easeOut(duration:0.3),value:current)
        }.buttonStyle(.plain).accessibilityLabel(lines[i].text)
        .contextMenu {
            ShareLink(item:lines[i].text+"\n— "+song.title+" · "+song.artist) {
                Label("Share this line",systemImage:"square.and.arrow.up")
            }
        }
    }

    @ViewBuilder private func interlude(_ active:Int?,offset:Double) -> some View {
        let next = (active ?? -1)+1
        if following && synced && lines.indices.contains(next), let end = lines[next].start {
            let left = end + offset - progress.time
            let prior = active.flatMap { lines[$0].words?.last?.end } ?? (active == nil ? 0 : end)
            if end-prior > 4 && left > 0 && left <= end-prior {
                HStack(spacing:7) {
                    ForEach(0..<3,id:\.self) { i in
                        Circle().fill(Color.pale).frame(width:8,height:8)
                            .opacity(left > Double(i) ? 1 : 0.25)
                            .scaleEffect(reduceLyrics ? 1 : 1+0.18*sin(left*4+Double(i)))
                    }
                    Text("\(Int(ceil(left)))s").monospacedDigit().font(.brew(12))
                }.padding(10).background(Color.roast.opacity(0.86),in:Capsule())
            }
        }
    }

    private var fade: LinearGradient {
        LinearGradient(stops:[
            .init(color:.clear,location:0), .init(color:.white,location:0.12),
            .init(color:.white,location:0.82), .init(color:.clear,location:1)
        ],startPoint:.top,endPoint:.bottom)
    }

    private func lyrics(active:Int?,offset:Double) -> some View {
        GeometryReader { bounds in
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:0) {
                        ForEach(ink.indices,id: \.self) { i in
                            if let section = lines[i].section, !section.isEmpty {
                                Text(verbatim:section).font(.brew(12,"ExtraBold"))
                                    .tracking(1).foregroundStyle(Color.latte).padding(.top,10)
                            }
                            row(i,active:active,offset:offset).id(i)
                        }
                    }
                    .padding(.top,bounds.size.height * (synced ? 0.34 : 0.12))
                    .padding(.bottom,bounds.size.height * (synced ? 0.66 : 0.18))
                }
                .scrollIndicators(.hidden)
                .mask(fade)
                .overlay(alignment:.bottomLeading) { interlude(active,offset:offset) }
                .simultaneousGesture(DragGesture(minimumDistance:12).onChanged { _ in
                    if synced { following = false }
                })
                .onChange(of:following ? active : nil,initial:true) { _,target in
                    guard let target else { return }
                    withAnimation(reduceLyrics ? nil : .easeOut(duration:0.36)) {
                        proxy.scrollTo(target,anchor:focus)
                    }
                }
                .overlay(alignment:.bottom) {
                    if !following, active != nil {
                        Button("Back to the song") { following = true }
                            .font(.brew(14,"Bold")).padding(.horizontal,18).padding(.vertical,11)
                            .foregroundStyle(Color.ink).background(Color.rose,in:Capsule()).shadow(radius:8)
                    }
                }
            }
        }
    }

    @ViewBuilder private func timing(_ active:Int?) -> some View {
        if synced && !lines.isEmpty {
            HStack(spacing:10) {
                Button { tuning.toggle() } label: {
                    Label(tuning ? "Done" : "Timing",systemImage:"slider.horizontal.3")
                        .font(.brew(13,"Bold")).foregroundStyle(Color.pale).frame(height:38)
                }
                Spacer()
                if tuning {
                    Button { adjust(-0.1) } label: { Image(systemName:"minus.circle").frame(width:34,height:38) }.accessibilityLabel("Lyrics earlier")
                    Button(String(format:"%+.1fs",offsetAdjust)) { adjust(-offsetAdjust) }.monospacedDigit().accessibilityLabel("Reset lyric timing")
                    Button { adjust(0.1) } label: { Image(systemName:"plus.circle").frame(width:34,height:38) }.accessibilityLabel("Lyrics later")
                } else if let active {
                    Text("\(active+1) / \(lines.count)").font(.brew(12)).monospacedDigit().foregroundStyle(Color.latte)
                }
            }
        }
    }

    var body: some View {
        let offset = (song.m.lyricsOffset ?? 0) + offsetAdjust
        let active = activeLine
        VStack(spacing:0) {
            if lines.isEmpty {
                Text(status).foregroundStyle(.secondary).frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                lyrics(active:active,offset:offset)
                timing(active)
            }
        }
        .onChange(of:progress.time) { locate(offset) }
        .onChange(of:offset) { locate(offset) }
        .task(id:synced && p.playing && scene == .active && !reduceLyrics) {
            guard synced && p.playing && scene == .active && !reduceLyrics else { return }
            while !Task.isCancelled {
                // Wake more often near the next line, without republishing the whole player.
                let shift = (song.m.lyricsOffset ?? 0) + offsetAdjust
                let next = (activeLine ?? -1)+1
                let due = lines.indices.contains(next) ? lines[next].start : nil
                let left = (due ?? .infinity)+shift-p.lyricTime
                if left <= 0 { locate(shift) }
                do { try await Task.sleep(for:.milliseconds(left < 0.22 ? 16 : 85)) }
                catch { return }
            }
        }
        .task {
            offsetAdjust = UserDefaults.standard.double(forKey:"lyric-offset-"+song.id)
            do {
                if p.preview {
                    let sample = ["Pour another cup", "Leave the light on", "Watch the sky turn pink (so pink)",
                                  "Let the morning in", "Sugar on the windowsill", "Steam against the glass",
                                  "We can stay a little longer", "Till the last train passes"]
                    let demo: [Lyrics.Line] = sample.enumerated().map { i, phrase in
                        let base = Double(i) * 1.5
                        var line = Lyrics.Line(start:base,text:phrase)
                        let words = phrase.components(separatedBy:" ")
                        let step = 1.5 / Double(words.count)
                        line.words = words.enumerated().map { j, word in
                            let start = base + Double(j) * step
                            return Lyrics.Word(text:word,start:start,space:true,end:start + step)
                        }
                        return line
                    }
                    load(demo,timed:true)
                    return
                }
                // Downloaded lyrics when there's no internet.
                let data:Data
                do { data = try await API.call("/api/lyrics/" + song.id) }
                catch {
                    guard let local = Downloads.localLyrics(song.id) else { throw error }
                    data = local
                }
                let model = try JSONDecoder().decode(Lyrics?.self, from: data)?.model
                load(model?.lines ?? [],timed:model?.synced == true)
                status = "No saved lyrics"
            } catch { status = error.localizedDescription }
        }
    }
}
