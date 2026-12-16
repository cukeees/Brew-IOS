import UIKit
import SwiftUI
import UIKit.UIGestureRecognizerSubclass

extension Color {
    init(brew hex: Int) {
        self.init(red:Double(hex >> 16)/255,green:Double((hex >> 8) & 255)/255,blue:Double(hex & 255)/255)
    }
    static let roast = Color(brew:0x110b08)
    static let rose = Color(brew:0xff7fb5)
    static let pale = Color(brew:0xffa6cb)
    static let cream = Color(brew:0xf6ebdf)
    static let faded = Color(brew:0x8f7767)
    static let latte = Color(brew:0xc8b2a0)
    static let mocha = Color(brew:0x2a1e18)
    static let ink = Color(brew:0x2a0f1c)
}
extension Font {
    static func brew(_ size: CGFloat, _ weight: String = "SemiBold") -> Font {
        .custom("Figtree-"+weight, size:size)
    }
}
struct Glyph: View {
    let name:String
    let size:CGFloat
    init(_ name:String,_ size:CGFloat = 22) { self.name = name; self.size = size }
    var body: some View {
        BrewArt.image(name).renderingMode(.template).resizable().frame(width:size,height:size)
    }
}

struct Cover: View {
    let song: Song?
    var large = false
    var radius: CGFloat = 5
    var liked = false
    var body: some View {
        Color.mocha.aspectRatio(1,contentMode:.fit).overlay {
            if liked {
                LinearGradient(colors:[.rose,Color(brew:0x6b3a52)],startPoint:.topLeading,endPoint:.bottomTrailing)
                GeometryReader { g in Glyph("heartFill",g.size.width*0.4).foregroundStyle(.white).frame(maxWidth:.infinity,maxHeight:.infinity) }
            } else if let song {
                AsyncImage(url:Cover.url(song,large:large),transaction:Transaction(animation:.easeOut(duration:0.16))) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else {
                        CoverFallback(song:song)
                    }
                }
            } else { Glyph("music").foregroundStyle(Color.faded) }
        }.clipShape(RoundedRectangle(cornerRadius:radius))
    }
}

extension Cover {
    // Downloaded covers come from the iPhone; the big one falls back to the small one when offline.
    @MainActor static func url(_ song:Song,large:Bool) -> URL? {
        guard let key = song.cover else { return nil }
        if let local = Downloads.coverURL(key,large:large) { return local }
        if large {
            if Downloads.shared.offline, let thumb = Downloads.coverURL(key,large:false) { return thumb }
            return API.root.appendingPathComponent("m/c/"+key)
        }
        return song.art
    }
}

struct TrackLabel: View {
    let song: Song
    var active = false
    var detail: String? = nil
    var body: some View {
        HStack(spacing:12) {
            Cover(song:song).frame(width:48,height:48)
            VStack(alignment:.leading,spacing:3) {
                SongTitle(song:song,active:active).font(.brew(15))
                TrackTags(song:song,detail:detail)
            }.lineLimit(1)
            Spacer(minLength:0)
        }.contentShape(Rectangle())
    }
}
// The second line of a song row: LYRICS/VIDEO, downloaded, and the artist (or other detail).
struct TrackTags: View {
    let song: Song
    let detail: String?
    var body: some View {
        HStack(spacing:4) {
            if song.hasLyrics == true || song.video != nil {
                Text(song.video != nil ? "VIDEO" : "LYRICS")
                    .font(.brew(9,"ExtraBold")).foregroundStyle(Color.pale)
                    .padding(.horizontal,4).padding(.vertical,2).background(Color.rose.opacity(0.14),in:RoundedRectangle(cornerRadius:3))
                    .fixedSize()
            }
            DownloadMark(id:song.id)
            Text(detail ?? song.artist).font(.brew(13,"Regular")).foregroundStyle(Color.faded)
        }
    }
}

struct Heart: View {
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var popped = false
    @EnvironmentObject var p: Player
    let song:Song
    var body: some View {
        let liked = p.likes.contains(song.id)
        Button { Task { await p.like(song) } } label: {
            Glyph(liked ? "heartFill" : "heart",24).foregroundStyle(liked ? Color.rose : .cream)
                .frame(width:44,height:44).contentShape(Rectangle())
        }.overlay { if popped && !reduce { HeartPop() } }
        .onChange(of:liked) { popped = liked }
        .accessibilityLabel(liked ? "Unlike" : "Like").sensoryFeedback(.selection,trigger:liked)
    }
}
struct SongMenu: View {
    @EnvironmentObject var p:Player
    let song:Song
    @State private var removing = false
    var body: some View {
        Menu {
            Button("Play next", systemImage:"text.insert") { p.playNext(song) }
            Button("Add to queue",systemImage:"text.append") { p.append(song); p.note("Added to queue") }
            if MyMusic.isLocal(song.id) {
                Button("Remove from Brew",systemImage:"trash",role:.destructive) { removing = true }
            } else if !p.guest && Downloads.shared.has(song.id) {
                Button("Remove download",systemImage:"trash") { Downloads.shared.remove([song]) }
            } else if !p.guest {
                Button("Download",systemImage:"arrow.down.circle") { Downloads.shared.download([song]) }
            }
            Button(p.likes.contains(song.id) ? "Unlike" : "Like",systemImage:"heart") { Task { await p.like(song) } }
            if p.groupsVersions && p.versions(of:song).count > 1 && !p.isMain(song) {
                Button("Make this the main version",systemImage:"checkmark.circle") { p.makeMain(song) }
            }
        } label: { Glyph("more").frame(width:44,height:44).contentShape(Rectangle()) }.accessibilityLabel("More for "+song.title)
        .confirmationDialog("Remove \u{201C}\(song.title)\u{201D} from Brew?",isPresented:$removing,titleVisibility:.visible) {
            Button("Remove",role:.destructive) { p.removeOwn([song.id]) }
        } message: { Text("Only Brew's copy on this iPhone goes. The original file in the Files app stays.") }
    }
}

struct SongRows: View {
    @EnvironmentObject var p:Player
    let tracks:[Song]
    let label:String
    var entrance = false
    var numbered = false
    // Long lists (an artist's songs) show this many first, with "Show all".
    var limit:Int? = nil
    @AppStorage("brewGroupVersions") private var grouping = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var open = Set<String>()
    @State private var all = false
    var body: some View {
        // Versions of a song share one row, like the web: "2 VERSIONS ⌄" opens them.
        let groups = grouping ? p.catalog.grouped(tracks,plays:p.plays,main:p.mainVersions)
                              : tracks.map { VersionGroup(key:$0.id,main:$0,members:[$0]) }
        let mains = groups.map(\.main)
        let cut = limit.map { !all && groups.count > $0 + 2 } ?? false
        let shown = cut ? Array(groups.prefix(limit ?? groups.count)) : groups
        LazyVStack(spacing:0) {
            ForEach(Array(shown.enumerated()),id:\.offset) { i,g in
                row(g,at:i,mains:mains)
                if open.contains(g.key) {
                    ForEach(g.members,id:\.id) { v in
                        versionRow(v,group:g,at:i,mains:mains)
                            .transition(.opacity.combined(with:.move(edge:.top)))
                    }
                }
            }
            if cut {
                Button { withAnimation(reduce ? nil : .easeOut(duration:0.25)) { all = true } } label: {
                    Text("Show all \(groups.count) songs").font(.brew(14,"ExtraBold"))
                        .padding(.horizontal,18).padding(.vertical,10).background(Color.rose.opacity(0.14),in:Capsule())
                }.padding(.top,10)
            }
        }
    }
    private func play(_ list:[Song],_ i:Int) {
        guard !p.justSwiped else { return }
        p.begin(list,at:i,from:label)
    }
    private func flip(_ key:String) {
        guard !p.justSwiped else { return }
        Haptics.tick()
        withAnimation(reduce ? nil : .snappy(duration:0.26)) {
            if open.contains(key) { open.remove(key) } else { open.insert(key) }
        }
    }
    @ViewBuilder private func row(_ g:VersionGroup,at i:Int,mains:[Song]) -> some View {
        let t = g.main
        let opened = open.contains(g.key)
        // Only light up the playing song in the list it is playing from (a playlist, not also its album).
        // A closed group lights up when any of its versions plays.
        let here = p.source == label && (p.current?.id == t.id || (!opened && g.members.contains { $0.id == p.current?.id }))
        HStack(spacing:4) {
            if g.members.count > 1 {
                // Separate buttons side by side: the versions pill opens the group, the rest plays the song.
                HStack(spacing:12) {
                    Button { play(mains,i) } label: { Cover(song:t).frame(width:48,height:48) }
                    VStack(alignment:.leading,spacing:3) {
                        Button { play(mains,i) } label: {
                            SongTitle(song:t,active:here).font(.brew(15)).frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                        }
                        HStack(spacing:5) {
                            Button { flip(g.key) } label: {
                                HStack(spacing:3) {
                                    Text("\(g.members.count) VERSIONS").font(.brew(9,"ExtraBold"))
                                    Image(systemName:"chevron.down").font(.system(size:8,weight:.heavy))
                                        .rotationEffect(.degrees(opened ? 180 : 0))
                                }
                                .foregroundStyle(opened ? Color.ink : Color.pale)
                                .padding(.horizontal,6).padding(.vertical,3)
                                .background(opened ? Color.rose : Color.rose.opacity(0.16),in:Capsule())
                                .padding(.vertical,8).contentShape(Rectangle()).padding(.vertical,-8)
                                .fixedSize()
                            }.accessibilityLabel(opened ? "Hide versions" : "Show \(g.members.count) versions")
                            Button { play(mains,i) } label: {
                                TrackTags(song:t,detail:nil).frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                            }
                        }
                    }.lineLimit(1)
                }
            } else {
                Button { play(mains,i) } label: { TrackLabel(song:t,active:here) }
            }
            if here { Meter(playing:p.playing) }
            if p.likes.contains(t.id) { Glyph("heartFill",15).foregroundStyle(Color.rose) }
            SongMenu(song:t).foregroundStyle(Color.faded)
        }.frame(minHeight:62).padding(.leading,6)
        .background { if here { RoundedRectangle(cornerRadius:7).fill(Color.rose.opacity(0.12)) } }
        .overlay(alignment:.leading) { if here { Capsule().fill(Color.rose).frame(width:2,height:46) } }
        .modifier(SwipeToQueue(song:t))
        .modifier(Rise(index:entrance ? i : 99))
    }
    // An opened version: "(v1.2)" big, then MAIN and the full title, on a thin line under the cover.
    @ViewBuilder private func versionRow(_ v:Song,group g:VersionGroup,at i:Int,mains:[Song]) -> some View {
        let here = p.source == label && p.current?.id == v.id
        HStack(spacing:4) {
            Button {
                var list = mains
                if list.indices.contains(i) { list[i] = v }
                play(list,i)
            } label: {
                HStack(spacing:12) {
                    Capsule().fill(Color.rose.opacity(0.4)).frame(width:2).frame(maxHeight:.infinity).frame(width:48)
                    VStack(alignment:.leading,spacing:3) {
                        Text(v.versionLabel).font(.brew(15,"Bold")).foregroundStyle(here ? Color.rose : Color.cream)
                        HStack(spacing:4) {
                            if v.id == g.main.id {
                                Text("MAIN").font(.brew(9,"ExtraBold")).foregroundStyle(Color.ink)
                                    .padding(.horizontal,5).padding(.vertical,2).background(Color.rose,in:RoundedRectangle(cornerRadius:3)).fixedSize()
                            }
                            TrackTags(song:v,detail:v.title)
                        }
                    }.lineLimit(1)
                    Spacer(minLength:0)
                }.contentShape(Rectangle())
            }
            if here { Meter(playing:p.playing) }
            if p.likes.contains(v.id) { Glyph("heartFill",15).foregroundStyle(Color.rose) }
            SongMenu(song:v).foregroundStyle(Color.faded)
        }.frame(minHeight:52).padding(.leading,6)
        .background { RoundedRectangle(cornerRadius:7).fill(Color.rose.opacity(here ? 0.12 : 0.04)) }
        .modifier(SwipeToQueue(song:v))
    }
}
// Sideways swipes on song rows (0.7). On iOS 18+ a UIKit pan recognizer decides in the first few points
// whether a drag is sideways; if not, it steps aside at once so the list scrolls normally. When it does
// take a swipe it also cancels the touch for the row's button, so a swipe never plays the song.
final class SidewaysPan:UIPanGestureRecognizer,UIGestureRecognizerDelegate {
    var direction:CGFloat = 1
    private var start:CGPoint?
    // Gives up right away on an up/down drag, so the list scrolls with no wait. (Works even if SwiftUI
    // takes over the delegate below.)
    override func touchesBegan(_ touches:Set<UITouch>,with event:UIEvent) {
        start = touches.first?.location(in:view)
        super.touchesBegan(touches,with:event)
    }
    override func touchesMoved(_ touches:Set<UITouch>,with event:UIEvent) {
        if state == .possible, let start, let now = touches.first?.location(in:view) {
            let dx = now.x - start.x, dy = now.y - start.y
            if hypot(dx,dy) > 6 && !(dx * direction > 0 && abs(dx) > abs(dy) * 1.4) { state = .failed; return }
        }
        super.touchesMoved(touches,with:event)
    }
    override func reset() {
        super.reset()
        start = nil
    }
    override func shouldBeRequiredToFail(by other:UIGestureRecognizer) -> Bool {
        other.view is UIScrollView || super.shouldBeRequiredToFail(by:other)
    }
    func gestureRecognizerShouldBegin(_ recognizer:UIGestureRecognizer) -> Bool {
        let v = velocity(in:view)
        return v.x * direction > 0 && abs(v.x) > abs(v.y) * 1.4
    }
    // The list's own scrolling waits only for this quick sideways check.
    func gestureRecognizer(_ recognizer:UIGestureRecognizer,shouldBeRequiredToFailBy other:UIGestureRecognizer) -> Bool {
        other.view is UIScrollView
    }
}
@available(iOS 18.0, *)
struct SidewaysSwipe:UIGestureRecognizerRepresentable {
    let direction:CGFloat
    let changed:(CGFloat) -> Void
    let finished:(Bool) -> Void
    func makeUIGestureRecognizer(context:Context) -> SidewaysPan {
        let pan = SidewaysPan(target:nil,action:nil)
        pan.direction = direction
        pan.delegate = pan
        return pan
    }
    func handleUIGestureRecognizerAction(_ pan:SidewaysPan,context:Context) {
        switch pan.state {
        case .began,.changed: changed(pan.translation(in:pan.view).x)
        case .ended: finished(true)
        case .cancelled,.failed: finished(false)
        default: break
        }
    }
}

// Shared by "swipe right to queue" and "swipe left to remove".
struct SwipeRow:ViewModifier {
    let direction:CGFloat
    let icon:String
    let label:String
    let action:() -> Void
    @EnvironmentObject var p:Player
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shift:CGFloat = 0
    @State private var armed = false
    @State private var tracking = false
    @State private var decided = false
    @GestureState private var dragging = false
    private var line:CGFloat { direction > 0 ? 76 : 86 }
    private func move(_ dx:CGFloat) {
        p.lastSwipe = Date()
        shift = direction > 0 ? max(0,min(120,dx * 0.8)) : min(0,max(-130,dx * 0.8))
        let ready = abs(shift) >= line
        if ready != armed { armed = ready }
    }
    private func settle(_ done:Bool) {
        let fire = done && armed
        if tracking || decided || shift != 0 { p.lastSwipe = Date() }
        tracking = false
        decided = false
        armed = false
        withAnimation(reduce ? nil : .spring(response:0.32,dampingFraction:0.78)) { shift = 0 }
        if fire { action() }
    }
    private var pill:some View {
        HStack(spacing:6) {
            Image(systemName:icon).font(.system(size:13,weight:.bold))
            Text(label).font(.brew(13,"ExtraBold"))
        }
        .foregroundStyle(armed ? Color.ink : Color.pale)
        .padding(.horizontal,12).padding(.vertical,7)
        .background(armed ? Color.rose : Color.rose.opacity(0.16),in:Capsule())
        .scaleEffect(armed && !reduce ? 1.06 : 1)
        .opacity(Double(min(1,abs(shift)/36)))
        .animation(reduce ? nil : .snappy(duration:0.18),value:armed)
    }
    @ViewBuilder func body(content:Content) -> some View {
        let base = content
            .offset(x:shift)
            .background(alignment:direction > 0 ? .leading : .trailing) {
                if abs(shift) > 2 { pill.padding(direction > 0 ? .leading : .trailing,8) }
            }
            .sensoryFeedback(.impact(weight:.medium),trigger:armed) { _,now in now }
        if #available(iOS 18.0, *) {
            base.gesture(SidewaysSwipe(direction:direction,changed:{ move($0) },finished:{ settle($0) }))
        } else {
            base.simultaneousGesture(
                DragGesture(minimumDistance:16)
                    .updating($dragging) { _,state,_ in state = true }
                    .onChanged { v in
                        let dx = v.translation.width, dy = v.translation.height
                        if !decided {
                            decided = true
                            tracking = dx * direction > 0 && abs(dx) > abs(dy) * 1.6
                        }
                        guard tracking else { return }
                        move(dx)
                    }
                    .onEnded { _ in settle(true) }
            )
            .onChange(of:dragging) { _,now in if !now && (tracking || decided) { settle(false) } }
        }
    }
}
struct SwipeToQueue:ViewModifier {
    @EnvironmentObject var p:Player
    let song:Song
    func body(content:Content) -> some View {
        content.modifier(SwipeRow(direction:1,icon:"text.append",label:"Queue") {
            let idle = !p.loaded
            p.append(song)
            p.note(idle ? "Playing " + song.title : "Added to queue")
        })
    }
}

struct ProgressLine: View {
    @ObservedObject var progress:PlaybackProgress
    let duration:Double
    var body: some View {
        GeometryReader { g in
            Capsule().fill(.white.opacity(0.15)).overlay(alignment:.leading) {
                Capsule().fill(Color.cream).frame(width:g.size.width * min(1,progress.time/max(1,duration)))
            }
        }.frame(height:2)
    }
}

enum BrewArt {
    private static let symbols = [
        "home":"house.fill", "search":"magnifyingglass", "library":"books.vertical.fill",
        "upload":"square.and.arrow.up", "settings":"gearshape", "heart":"heart",
        "heartFill":"heart.fill", "more":"ellipsis", "lyrics":"quote.bubble",
        "prev":"backward.end.fill", "next":"forward.end.fill", "play":"play.fill",
        "pause":"pause.fill", "queue":"list.bullet", "repeat":"repeat", "repeat1":"repeat.1",
        "chevDown":"chevron.down", "chevLeft":"chevron.left", "shuffle":"shuffle",
        "plus":"plus", "music":"music.note", "cup":"cup.and.saucer.fill", "vinyl":"opticaldisc"
    ]
    static func original(_ key:String) -> UIImage? {
        UIImage(named:"BrewArt-"+key) ?? UIImage(named:"brew-"+key+".png")
    }
    static func image(_ key:String) -> Image {
        if let asset = original(key) { return Image(uiImage:asset) }
        return Image(systemName:symbols[key] ?? "music.note")
    }
}
