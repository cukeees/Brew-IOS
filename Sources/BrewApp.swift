import SwiftUI

extension Color {
    static let roast = Color(red: 0.105, green: 0.065, blue: 0.059)
    static let rose = Color(red: 1, green: 0.56, blue: 0.75)
    static let mocha = Color(red: 0.21, green: 0.14, blue: 0.13)
}

@main
struct BrewApp: App {
    @StateObject private var player = Player()
    var body: some Scene {
        WindowGroup {
            Root().environmentObject(player).preferredColorScheme(.dark)
                .tint(.rose).fontDesign(.rounded)
        }
    }
}

struct Root: View {
    @EnvironmentObject var p: Player
    @State private var password = ""
    @State private var checking = true
    var body: some View {
        ZStack {
            Color.roast.ignoresSafeArea()
            if checking {
                ProgressView()
            } else if p.signedIn {
                Shelf()
            } else {
                VStack(spacing: 20) {
                    Image(systemName: "cup.and.saucer.fill").font(.system(size: 58)).foregroundStyle(Color.rose)
                    Text("brew").font(.system(size: 56, weight: .black, design: .rounded))
                    SecureField("Brew password", text: $password)
                        .textContentType(.password).padding().background(Color.mocha, in: Capsule())
                        .onSubmit { signIn() }
                    Button(action: signIn) {
                        Text(p.busy ? "Signing in…" : "Sign in").bold().frame(maxWidth: .infinity).padding()
                            .background(Color.rose, in: Capsule()).foregroundStyle(Color.roast)
                    }.disabled(password.isEmpty || p.busy)
                }.padding(32)
            }
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-previewLibrary") {
                p.showPreview()
                checking = false
                return
            }
            #endif
            await p.refresh()
            checking = false
        }
        .alert("Brew", isPresented: Binding(get: { p.message != nil }, set: { if !$0 { p.message = nil } })) {
            Button("OK") { p.message = nil }
        } message: { Text(p.message ?? "") }
    }
    func signIn() {
        guard !password.isEmpty, !p.busy else { return }
        let value = password
        password = ""
        Task { await p.refresh(password: value) }
    }
}

struct Cover: View {
    let song: Song
    var large = false
    var body: some View {
        Color.mocha.aspectRatio(1, contentMode: .fit).overlay {
            AsyncImage(url: large ? song.cover.map { API.root.appendingPathComponent("m/c/" + $0) } : song.art) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    Image(systemName: "music.note").font(large ? .largeTitle : .title3).foregroundStyle(Color.rose)
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius: large ? 24 : 11))
    }
}

struct TrackLabel: View {
    let song: Song
    var body: some View {
        HStack(spacing: 12) {
            Cover(song: song).frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(song.title).font(.headline)
                Text(song.artist).font(.subheadline).foregroundStyle(.secondary)
            }.lineLimit(1)
            Spacer(minLength: 0)
        }.contentShape(Rectangle())
    }
}

struct Shelf: View {
    @EnvironmentObject var p: Player
    @State private var filter = "all"
    @State private var query = ""
    @State private var expanded = false
    var tracks: [Song] {
        var result = p.songs
        if filter == "liked" { result = result.filter { p.likes.contains($0.id) } }
        if let mix = p.mixes.first(where: { "mix-" + $0.id == filter }) {
            let lookup = Dictionary(uniqueKeysWithValues: result.map { ($0.id, $0) })
            result = mix.ids.compactMap { lookup[$0] }
        }
        return query.isEmpty ? result : result.filter {
            [$0.title, $0.artist, $0.m.album ?? ""].contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }
    var body: some View {
        let list = tracks
        ScrollView {
            LazyVStack(spacing: 15) {
                HStack {
                    Label("brew", systemImage: "cup.and.saucer.fill").font(.largeTitle.bold()).foregroundStyle(Color.rose)
                    Spacer()
                    Menu {
                        Button("Refresh") { Task { await p.refresh() } }
                        Button("Sign out", role: .destructive) { Task { await p.logout() } }
                    } label: { Image(systemName: "ellipsis.circle").font(.title2).frame(width: 44, height: 44) }
                }
                HStack {
                    Image(systemName: "magnifyingglass")
                    TextField("Search your library", text: $query).autocorrectionDisabled()
                    if !query.isEmpty { Button("Clear", systemImage: "xmark.circle.fill") { query = "" }.labelStyle(.iconOnly) }
                }.padding(13).background(Color.mocha, in: Capsule())
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        chip("Songs", "all")
                        chip("♥ Liked", "liked")
                        ForEach(p.mixes) { chip($0.name, "mix-" + $0.id) }
                    }
                }
                HStack {
                    Text("\(list.count) \(list.count == 1 ? "song" : "songs")").foregroundStyle(.secondary)
                    Spacer()
                    Button("Shuffle", systemImage: "shuffle") { p.start(list.shuffled(), at: 0) }.disabled(list.isEmpty)
                }.font(.subheadline.bold())
                if list.isEmpty { ContentUnavailableView("No songs here", systemImage: "music.note") }
                ForEach(list.indices, id: \.self) { i in
                    let song = list[i]
                    HStack {
                        Button { p.start(list, at: i) } label: {
                            TrackLabel(song: song).foregroundStyle(p.current?.id == song.id ? Color.rose : .white)
                        }
                        Menu {
                            Button(p.likes.contains(song.id) ? "Unlike" : "Like", systemImage: "heart") { Task { await p.like(song) } }
                            Button("Add to queue", systemImage: "text.append") { p.append(song) }
                        } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }
                    }
                }
            }.padding()
        }.scrollDismissesKeyboard(.immediately).refreshable { await p.refresh() }
        .safeAreaInset(edge: .bottom) {
            if let song = p.current {
                HStack {
                    Button { expanded = true } label: { TrackLabel(song: song) }
                    Button { p.toggle() } label: { Image(systemName: p.playing ? "pause.fill" : "play.fill").frame(width: 44, height: 44) }
                    Button { p.next() } label: { Image(systemName: "forward.fill").frame(width: 44, height: 44) }
                        .disabled(p.index + 1 >= p.queue.count)
                }.buttonStyle(.plain).padding(10).background(Color.mocha, in: RoundedRectangle(cornerRadius: 19))
                    .padding(.horizontal, 10).padding(.bottom, 4)
            }
        }.sheet(isPresented: $expanded) { NowPlaying().presentationDragIndicator(.visible) }
    }
    func chip(_ title: String, _ key: String) -> some View {
        Button(title) { filter = key }.font(.subheadline.bold()).padding(.horizontal, 16).padding(.vertical, 10)
            .foregroundStyle(filter == key ? Color.roast : .white)
            .background(filter == key ? Color.rose : .mocha, in: Capsule())
    }
}
