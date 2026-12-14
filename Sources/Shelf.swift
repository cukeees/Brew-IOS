import SwiftUI

enum BrewTab: String, CaseIterable {
    case home, search, library, upload, settings
}

struct Shelf: View {
    @EnvironmentObject var p:Player
    @State private var tab = BrewTab.home
    @State private var category = "Playlists"
    @State private var detail:CollectionCard?
    @State private var expanded = false
    @AppStorage("brewWrappedHidden") private var hiddenYear = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Namespace private var nav
    var playlists:[CollectionCard] {
        let liked = p.songs.filter { p.likes.contains($0.id) }.sorted { p.likedAt[$0.id,default:0] > p.likedAt[$1.id,default:0] }
        return [CollectionCard(id:"liked",name:"Liked Songs",subtitle:CollectionCard.count(liked.count),tracks:liked)] + p.mixes.map { mix in
            let songs = mix.ids.compactMap { p.catalog.lookup[$0] }
            return CollectionCard(id:"mix:"+mix.id,name:mix.name,subtitle:"Playlist · "+CollectionCard.count(songs.count),tracks:songs)
        }
    }
    var recent:[Song] {
        p.recent.keys.sorted { p.recent[$0,default:0] > p.recent[$1,default:0] }.prefix(20).compactMap { p.catalog.lookup[$0] }
    }
    var body: some View {
        VStack(spacing:0) {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:0) {
                    if let selected = detail {
                        detailView(playlists.first { $0.id == selected.id } ?? selected)
                    } else {
                        header
                        switch tab {
                        case .home: home
                        case .library: LibraryPage(category:$category,playlists:playlists,detail:$detail)
                        case .search: SearchPage(detail:$detail,recent:recent)
                        case .settings: ListeningSettings()
                        case .upload: upload
                        }
                    }
                }.padding(.horizontal,16).padding(.bottom,24)
            }.id(detail?.id ?? tab.rawValue)
                .transition(reduce ? .opacity : .opacity.combined(with:.offset(y:8)))
                .scrollDismissesKeyboard(.immediately)
                .refreshable { await p.refresh() }
            if let t = p.current { mini(t).transition(.move(edge:.bottom).combined(with:.opacity)) }
            bar
        }.animation(.snappy(duration:0.25),value:p.current != nil).buttonStyle(.plain).background(Color.roast.ignoresSafeArea())
        .animation(reduce ? nil : .easeOut(duration:0.22),value:detail?.id ?? tab.rawValue)
        .fullScreenCover(isPresented:$expanded,onDismiss:{ p.showLyrics = false }) { NowPlaying().environmentObject(p) }
        .onChange(of:p.route,initial:true) { handleRoute() }
        .onAppear {
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            guard p.preview else { return }
            if args.contains("-mini") { p.begin(p.songs,at:1,from:"Recently played") }
            if args.contains("-album") { detail = p.catalog.albums.first }
            if args.contains("-songs") { tab = .library; category = "Songs" }
            if args.contains("-settings") { tab = .settings }
            if args.contains("-search") { tab = .search }
            if args.contains("-library") { tab = .library }
            if args.contains("-player") { p.begin(p.songs,at:0,from:"New in Brew"); expanded = true }
            #endif
        }
    }
    private func handleRoute() {
        guard let key = p.route else { return }
        p.route = nil
        if key == "lyrics" && p.current != nil {
            p.showLyrics = true; expanded = true
            return
        }
        expanded = false
        detail = nil
        tab = .home
        switch key {
        case "liked": tab = .library; category = "Playlists"; detail = playlists.first
        case "search": tab = .search
        case "shuffle": p.begin(p.songs,at:0,from:"Brew",shuffle:true)
        case "lyrics": p.message = "Play a song first, then open Lyrics."
        default: break
        }
    }
    var greeting:String {
        let h = Calendar.current.component(.hour,from:Date())
        return (h < 5 ? "up late" : h < 12 ? "morning" : h < 18 ? "afternoon" : "evening") + ", " + p.name
    }
    var header:some View {
        HStack {
            Text(tab == .home ? greeting : tab.rawValue.capitalized).font(.brew(28,"ExtraBold")).tracking(-0.55).lineLimit(1).minimumScaleFactor(0.7)
            Spacer()
            if tab == .home || tab == .library {
                Button { tab = .settings } label: {
                    Text(String(p.name.prefix(1)).uppercased()).font(.brew(16,"ExtraBold")).foregroundStyle(Color.pale)
                        .frame(width:36,height:36).background(Color.mocha,in:Circle())
                }.accessibilityLabel("Settings")
            }
        }.frame(minHeight:36).padding(.top,6).padding(.bottom,18)
    }
    var bar: some View {
        HStack(spacing:0) {
            ForEach(BrewTab.allCases.filter { !p.guest || $0 != .upload },id:\.self) { item in
                Button {
                    detail = nil
                    tab = item
                } label: {
                    VStack(spacing:3) {
                        Glyph(item.rawValue).foregroundStyle(tab == item ? Color.rose : .faded)
                        Text(item.rawValue.capitalized).font(.brew(11)).foregroundStyle(tab == item ? Color.cream : .faded)
                    }.frame(maxWidth:.infinity).frame(height:62).contentShape(Rectangle())
                    .background {
                        if item == tab {
                            RadialGradient(colors:[Color.rose.opacity(0.26),.clear],center:UnitPoint(x:0.5,y:0.36),startRadius:0,endRadius:34)
                                .matchedGeometryEffect(id:"glow",in:nav)
                        }
                    }
                }.accessibilityAddTraits(item == tab ? .isSelected : [])
            }
        }.animation(.snappy(duration:0.24),value:tab).sensoryFeedback(.selection,trigger:tab)
    }
    func mini(_ t:Song) -> some View {
        HStack(spacing:0) {
            Button { expanded = true } label: { TrackLabel(song:t) }
            Heart(song:t)
            Button { p.toggle() } label: { Glyph(p.playing ? "pause" : "play").frame(width:44,height:44) }
                .accessibilityLabel(p.playing ? "Pause" : "Play")
        }.padding(8).background { MiniBackground(song:t) }
            .overlay(alignment:.bottom) { ProgressLine(progress:p.progress,duration:p.duration).padding(.horizontal,10).padding(.bottom,2) }
            .padding(.horizontal,8).padding(.bottom,4)
            .simultaneousGesture(DragGesture(minimumDistance:30).onEnded { gesture in
                if gesture.translation.height < -36 { expanded = true }
                else if gesture.translation.width < -48 { p.next() }
                else if gesture.translation.width > 48 { p.previous() }
            })
    }
    var quick:[CollectionCard] {
        let albums = p.catalog.albums
        let played = albums.compactMap { card -> (CollectionCard,Double)? in
            guard let date = card.tracks.compactMap({ p.recent[$0.id] }).max() else { return nil }
            return (card,date)
        }.sorted { $0.1 > $1.1 }.map { $0.0 }
        return Array((Array(playlists.prefix(4)) + (played.isEmpty ? albums : played)).prefix(8))
    }
    @ViewBuilder var home:some View {
        let year = Calendar.current.component(.year,from:Date())
        let month = Calendar.current.component(.month,from:Date())
        let season = month == 1 ? year-1 : year
        if (month == 12 || (month == 1 && Calendar.current.component(.day,from:Date()) <= 7)) && hiddenYear != season {
            WrappedBanner(year:season) { withAnimation { hiddenYear = season } }
        }
        if p.songs.isEmpty {
            ContentUnavailableView("Nothing brewing yet",systemImage:"music.note")
        } else {
            LazyVGrid(columns:[GridItem(.flexible(),spacing:8),GridItem(.flexible())],spacing:8) {
                ForEach(quick) { c in
                    Button { detail = c } label: {
                        HStack(spacing:10) {
                            Cover(song:c.tracks.first,radius:0,liked:c.id == "liked").frame(width:56,height:56)
                            Text(c.name).font(.brew(13.5,"Bold")).lineLimit(2).multilineTextAlignment(.leading).padding(.trailing,6)
                            Spacer(minLength:0)
                        }.frame(maxWidth:.infinity).background(Color.mocha).clipShape(RoundedRectangle(cornerRadius:8))
                    }
                }
            }
            let history = recent
            if !history.isEmpty {
                SectionTitle(title:"Jump back in")
                ScrollView(.horizontal,showsIndicators:false) {
                    LazyHStack(spacing:14) {
                        ForEach(history.prefix(12).indices,id:\.self) { i in
                            Button { p.begin(history,at:i,from:"Recently played") } label: {
                                Tile(song:history[i],name:history[i].title,subtitle:history[i].artist).frame(width:138)
                            }
                        }
                    }.padding(.horizontal,16)
                }.padding(.horizontal,-16)
            }
            SectionTitle(title:"New in Brew")
            SongRows(tracks:Array(p.songs.prefix(8)),label:"New in Brew")
            if !p.catalog.albums.isEmpty { shelf("Albums",Array(p.catalog.albums.prefix(14))) }
            let ranked = p.catalog.artists.map { card in
                (card,card.tracks.reduce(0) { $0 + p.plays[$1.id,default:0] })
            }.sorted { $0.1 == $1.1 ? $0.0.tracks.count > $1.0.tracks.count : $0.1 > $1.1 }
            shelf("Artists",ranked.prefix(12).map { $0.0 })
        }
    }
    func shelf(_ title:String,_ cards:[CollectionCard]) -> some View {
        VStack(spacing:0) {
            SectionTitle(title:title,showAll:{ category = title; tab = .library })
            CardShelf(cards:cards,detail:$detail)
        }
    }
    func detailView(_ card:CollectionCard) -> some View {
        VStack(alignment:.leading,spacing:14) {
            Button { detail = nil } label: { Glyph("chevLeft").frame(width:44,height:44) }.accessibilityLabel("Back")
            HStack(spacing:16) {
                Cover(song:card.tracks.first,radius:card.round ? 80 : 9,liked:card.id == "liked").frame(width:114,height:114)
                VStack(alignment:.leading,spacing:5) {
                    Text(card.name).font(.brew(22,"ExtraBold")).lineLimit(2)
                    Text(card.subtitle).font(.brew(14)).foregroundStyle(Color.latte)
                    HStack {
                        Button { p.begin(card.tracks,at:0,from:card.name) } label: { Glyph("play").foregroundStyle(Color.ink).frame(width:44,height:44).background(Color.rose,in:Circle()) }.accessibilityLabel("Play")
                        Button { p.begin(card.tracks,at:0,from:card.name,shuffle:true) } label: { Glyph("shuffle").frame(width:44,height:44) }.accessibilityLabel("Shuffle")
                    }.disabled(card.tracks.isEmpty)
                }
            }
            SongRows(tracks:card.tracks,label:card.name)
        }
    }
    var upload:some View {
        VStack(spacing:16) {
            Image("brew-cup").resizable().scaledToFit().frame(width:106)
            Text("Upload music").font(.brew(22,"ExtraBold"))
            Text("Add songs, lyrics and videos in Brew on the web, then pull down to refresh your library here.").foregroundStyle(Color.latte).multilineTextAlignment(.center)
            Link("Open Brew uploads",destination:URL(string:"https://cukees.com/app#/upload")!)
                .padding().background(Color.rose,in:Capsule()).foregroundStyle(Color.ink)
        }.padding(.vertical,44).frame(maxWidth:.infinity)
    }
}
