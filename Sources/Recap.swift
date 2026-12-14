import SwiftUI
import UIKit

struct BrewPress:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed && !reduce ? 0.965 : 1)
            .animation(reduce ? nil : .snappy(duration:0.16),value:configuration.isPressed)
    }
}

struct Rediscover:View {
    @EnvironmentObject private var p:Player
    @State private var mix = [Song]()
    @State private var turn = 0
    private func draw() {
        let cutoff = Date().addingTimeInterval(-14*86400).timeIntervalSince1970*1000
        let pool = p.songs.filter { p.likes.contains($0.id) && p.recent[$0.id,default:0] < cutoff }
        mix = Array(pool.shuffled().prefix(20))
    }
    var body:some View {
        Group {
            if let first = mix.first {
                SectionTitle(title:"Back on rotation")
                HStack(spacing:12) {
                    Button { p.begin(mix,at:0,from:"Back on rotation") } label: {
                        HStack(spacing:12) {
                            Cover(song:first,radius:8).frame(width:54,height:54)
                                .overlay { Image(systemName:"play.fill").foregroundStyle(.white).shadow(radius:3) }
                            VStack(alignment:.leading,spacing:3) {
                                Text(first.title).font(.brew(15,"Bold")).lineLimit(1)
                                Text("Likes you haven’t played in 2 weeks").font(.brew(12,"Regular")).foregroundStyle(Color.latte)
                            }.multilineTextAlignment(.leading)
                            Spacer(minLength:0)
                        }.contentShape(Rectangle())
                    }
                    if mix.count > 1 {
                        Button {
                            withAnimation(.snappy(duration:0.22)) {
                                let song = mix.removeFirst()
                                mix.append(song)
                                turn += 1
                            }
                            p.sound("tick")
                        } label: {
                            Image(systemName:"arrow.triangle.2.circlepath").foregroundStyle(Color.pale)
                                .rotationEffect(.degrees(Double(turn)*180)).frame(width:40,height:44)
                        }.accessibilityLabel("Another pick")
                    }
                }.padding(10).background(Color.mocha,in:RoundedRectangle(cornerRadius:14))
            }
        }
        .onAppear { draw() }
        .onChange(of:p.likes) { draw() }
        .onChange(of:p.recent) { draw() }
        .onChange(of:p.songs.count) { draw() }
    }
}

private struct RecapPoster:View {
    let data:RecapData
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("brew").font(.custom("BagelFatOne-Regular",size:32))
                Spacer()
                Image(systemName:"cup.and.saucer.fill").font(.title2)
            }
            Text(data.title+" in Brew").font(.brew(28,"ExtraBold")).lineLimit(1).minimumScaleFactor(0.6)
            Text("\(data.total) plays  ·  ~\(Int(min(data.seconds/60,1e12))) min  ·  \(data.days) days").font(.brew(14,"Bold")).lineLimit(1).minimumScaleFactor(0.65)
            VStack(alignment:.leading,spacing:8) {
                Text("TOP ARTIST").font(.brew(11,"ExtraBold")).tracking(2).foregroundStyle(Color.pale)
                Text(data.artist).font(.brew(22,"ExtraBold")).lineLimit(1).minimumScaleFactor(0.6)
                Divider().overlay(Color.latte.opacity(0.4))
                ForEach(Array(data.songs.prefix(5).enumerated()),id:\.offset) { pair in
                    HStack {
                        Text(String(pair.offset+1)).foregroundStyle(Color.pale)
                        Text(pair.element.title).lineLimit(1)
                        Spacer()
                        Text(String(data.counts[pair.element.id,default:0])).foregroundStyle(Color.latte)
                    }.font(.brew(15,"Bold"))
                }
            }.padding(16).foregroundStyle(Color.cream).background(Color.ink,in:RoundedRectangle(cornerRadius:16))
            Text("Your busiest hour started at "+data.peak).font(.brew(14,"Bold"))
        }.padding(22).foregroundStyle(Color.ink)
        .background(LinearGradient(colors:[Color.pale,Color(brew:0xf4caa9)],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}

struct RecapShortcut:View {
    @State private var show = false
    private var year:Int {
        let cal = Calendar(identifier:.gregorian)
        let today = Date()
        return cal.component(.year,from:today) - (cal.component(.month,from:today) == 12 ? 0 : 1)
    }
    var body:some View {
        Button { show = true } label: {
            Label("Your month & year in Brew",systemImage:"sparkles").foregroundStyle(Color.pale).frame(minHeight:44)
        }.sheet(isPresented:$show) { BrewRecap(year:year) }
    }
}

struct BrewRecap:View {
    let year:Int
    @EnvironmentObject private var p:Player
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var result:RecapData?
    @State private var errorText:String?
    @State private var retry = 0
    @State private var poster:Image?
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:18) {
                    Picker("Period",selection:$page) {
                        Text(String(year)).tag(0)
                        Text("This month").tag(1)
                        Text("Last month").tag(2)
                    }.pickerStyle(.segmented)
                    if let data = result {
                        if data.total == 0 {
                            ContentUnavailableView("No plays in "+data.title,systemImage:"music.note")
                        } else {
                            RecapPoster(data:data).clipShape(RoundedRectangle(cornerRadius:20))
                                .transition(.opacity.combined(with:.scale(scale:reduce ? 1 : 0.97)))
                            HStack {
                                Button {
                                    p.begin(Array(data.songs.prefix(25)),at:0,from:data.title+" in Brew")
                                    dismiss()
                                } label: {
                                    Label("Play top songs",systemImage:"play.fill").padding(12)
                                        .foregroundStyle(Color.ink).background(Color.rose,in:Capsule())
                                }
                                Spacer()
                                if let poster {
                                    ShareLink(item:poster,preview:SharePreview(data.title+" in Brew",image:poster)) {
                                        Label("Share",systemImage:"square.and.arrow.up")
                                    }
                                }
                            }
                            Text("Minutes are estimated from logged plays and track lengths.").font(.brew(12)).foregroundStyle(Color.latte)
                        }
                    } else if let errorText {
                        Text(errorText)
                        Button("Retry") { retry += 1 }
                    } else { ProgressView().padding(40) }
                }.padding()
            }.background(Color.roast).navigationTitle("Wrapped").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
        }.preferredColorScheme(.dark).tint(.rose)
        .task(id:page+retry*3) { await fetch() }
    }
    @MainActor private func fetch() async {
        errorText = nil; result = nil; poster = nil
        guard let id = p.accountID else { errorText = "Sign in and refresh your library to see your plays."; return }
        let cal = Calendar(identifier:.gregorian)
        let date = cal.date(byAdding:.month,value:page == 2 ? -1 : 0,to:Date()) ?? Date()
        do {
            let data = try await RecapData.read(id,year:page == 0 ? year : cal.component(.year,from:date),
                                                month:page == 0 ? nil : cal.component(.month,from:date),lookup:p.catalog.lookup)
            guard !Task.isCancelled, id == p.accountID else { return }
            withAnimation(reduce ? nil : .easeOut(duration:0.25)) { result = data }
            if data.total > 0 {
                let renderer = ImageRenderer(content:RecapPoster(data:data).frame(width:390))
                renderer.scale = 3
                if let image = renderer.uiImage { poster = Image(uiImage:image) }
            }
        } catch {
            if !Task.isCancelled { errorText = "Couldn't load your listening history. "+error.localizedDescription }
        }
    }
}

struct BearPick:View {
    @EnvironmentObject private var p:Player
    @AppStorage("musicBear") private var enabled = true
    @State private var pick:Song?
    var body:some View {
        if enabled {
            Button {
                guard let song = p.songs.randomElement() else { return }
                p.sound("sparkle")
                pick = song
            } label: {
                MusicBear(playing:p.playing).contentShape(Rectangle())
            }.accessibilityLabel("Let the bear pick a song")
            .sheet(item:$pick) { song in
                VStack(spacing:16) {
                    Text("Bear’s pick").font(.custom("BagelFatOne-Regular",size:26)).foregroundStyle(Color.pale)
                    Cover(song:song,radius:14).frame(width:134,height:134)
                        .shadow(color:Color.rose.opacity(0.24),radius:21)
                    VStack(spacing:4) {
                        SongTitle(song:song).font(.brew(21,"ExtraBold")).lineLimit(2)
                        Text(song.artist).font(.brew(15)).foregroundStyle(Color.latte).lineLimit(1)
                    }.multilineTextAlignment(.center)
                    HStack(spacing:22) {
                        Button("Play now") {
                            pick = nil
                            p.begin([song],at:0,from:"Bear’s pick")
                        }.foregroundStyle(Color.ink).padding(13).background(Color.rose,in:Capsule())
                        Button("Play next") { pick = nil; p.playNext(song) }.foregroundStyle(Color.pale)
                    }
                    if p.songs.count > 1 {
                        Button {
                            p.sound("tick")
                            pick = p.songs.filter { $0.id != song.id }.randomElement()
                        } label: { Label("Pick again",systemImage:"dice").foregroundStyle(Color.latte) }
                    }
                }.padding(20).frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(Color.roast).presentationDetents([.height(425),.large])
                .presentationDragIndicator(.visible)
            }
        }
    }
}
