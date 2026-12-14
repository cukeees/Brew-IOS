import UIKit
import SwiftUI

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
                AsyncImage(url:large ? song.cover.map { API.root.appendingPathComponent("m/c/"+$0) } : song.art,transaction:Transaction(animation:.easeOut(duration:0.16))) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else {
                        CoverFallback(song:song)
                    }
                }
            } else { Glyph("music").foregroundStyle(Color.faded) }
        }.clipShape(RoundedRectangle(cornerRadius:radius))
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
                HStack(spacing:4) {
                    if song.hasLyrics == true || song.video != nil {
                        Text(song.video != nil ? "VIDEO" : "LYRICS")
                            .font(.brew(9,"ExtraBold")).foregroundStyle(Color.pale)
                            .padding(.horizontal,4).padding(.vertical,2).background(Color.rose.opacity(0.14),in:RoundedRectangle(cornerRadius:3))
                            .fixedSize()
                    }
                    Text(detail ?? song.artist).font(.brew(13,"Regular")).foregroundStyle(Color.faded)
                }
            }.lineLimit(1)
            Spacer(minLength:0)
        }.contentShape(Rectangle())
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
    var body: some View {
        Menu {
            Button("Play next", systemImage:"text.insert") { p.playNext(song) }
            Button("Add to queue",systemImage:"text.append") { p.append(song) }
            Button(p.likes.contains(song.id) ? "Unlike" : "Like",systemImage:"heart") { Task { await p.like(song) } }
        } label: { Glyph("more").frame(width:44,height:44).contentShape(Rectangle()) }.accessibilityLabel("More for "+song.title)
    }
}

struct SongRows: View {
    @EnvironmentObject var p:Player
    let tracks:[Song]
    let label:String
    var entrance = false
    var numbered = false
    var body: some View {
        LazyVStack(spacing:0) {
            ForEach(tracks.indices,id:\.self) { i in
                let t = tracks[i]
                HStack(spacing:4) {
                    Button { p.begin(tracks,at:i,from:label) } label: {
                        if numbered {
                            Text(String(t.m.track ?? i+1)).font(.brew(12)).monospacedDigit()
                                .frame(minWidth:18).foregroundStyle(Color.latte)
                        }
                        TrackLabel(song:t,active:p.current?.id == t.id)
                    }
                    if p.current?.id == t.id { Meter(playing:p.playing) }
                    if p.likes.contains(t.id) { Glyph("heartFill",15).foregroundStyle(Color.rose) }
                    SongMenu(song:t).foregroundStyle(Color.faded)
                }.frame(minHeight:62).padding(.leading,6)
                .background { if p.current?.id == t.id { RoundedRectangle(cornerRadius:7).fill(Color.rose.opacity(0.12)) } }
                .overlay(alignment:.leading) { if p.current?.id == t.id { Capsule().fill(Color.rose).frame(width:2,height:46) } }
                .modifier(Rise(index:entrance ? i : 99))
            }
        }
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
