import SwiftUI

struct NowPlaying: View {
    @EnvironmentObject var p: Player
    @Environment(\.dismiss) var dismiss
    @State private var tab = 0
    @State private var scrub: Double?
    var body: some View {
        if let song = p.current {
            VStack(spacing: 18) {
                HStack {
                    Button("Close", systemImage: "chevron.down") { dismiss() }.labelStyle(.iconOnly)
                    Picker("Now playing", selection: $tab) {
                        Text("Cover").tag(0)
                        Text("Lyrics").tag(1)
                        Text("Queue").tag(2)
                    }.pickerStyle(.segmented)
                }
                Group {
                    if tab == 0 {
                        Cover(song: song, large: true).shadow(color: .black.opacity(0.35), radius: 16, y: 8)
                    } else if tab == 1 {
                        LyricView(song: song).id(song.id)
                    } else {
                        ScrollViewReader { scroll in
                            ScrollView {
                                LazyVStack(spacing: 12) {
                                    ForEach(p.queue.indices, id: \.self) { i in
                                        Button { p.start(p.queue, at: i) } label: {
                                            TrackLabel(song: p.queue[i]).foregroundStyle(i == p.index ? Color.rose : .white)
                                        }.id(i)
                                    }
                                }
                            }.onAppear { scroll.scrollTo(p.index, anchor: .top) }
                        }
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack {
                    VStack(alignment: .leading) {
                        Text(song.title).font(.title2.bold()).lineLimit(2)
                        Text(song.artist).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button { Task { await p.like(song) } } label: {
                        Image(systemName: p.likes.contains(song.id) ? "heart.fill" : "heart").font(.title2)
                    }.accessibilityLabel(p.likes.contains(song.id) ? "Unlike" : "Like")
                }
                VStack(spacing: 0) {
                    Slider(value: Binding(get: { min(scrub ?? p.seconds, max(1,p.duration)) }, set: { scrub = $0 }),
                           in: 0...max(1,p.duration), onEditingChanged: { editing in
                        if !editing, let target = scrub { p.seek(target); scrub = nil }
                    }).disabled(p.duration <= 0).accessibilityLabel("Playback position")
                    HStack { Text(stamp(scrub ?? p.seconds)); Spacer(); Text(stamp(p.duration)) }
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                HStack(spacing: 40) {
                    Button { p.previous() } label: { Image(systemName: "backward.fill") }.accessibilityLabel("Previous")
                    Button { p.toggle() } label: {
                        Image(systemName: p.playing ? "pause.fill" : "play.fill")
                            .frame(width: 72, height: 72).background(Color.rose, in: Circle()).foregroundStyle(Color.roast)
                    }.accessibilityLabel(p.playing ? "Pause" : "Play")
                    Button { p.next() } label: { Image(systemName: "forward.fill") }
                        .disabled(p.index + 1 >= p.queue.count).accessibilityLabel("Next")
                }.font(.title).padding(.bottom)
            }.padding(24).background(Color.roast.ignoresSafeArea()).onChange(of: p.index) { scrub = nil }
            .alert("Brew", isPresented: Binding(get: { p.message != nil }, set: { if !$0 { p.message = nil } })) {
                Button("OK") { p.message = nil }
            } message: { Text(p.message ?? "") }
        }
    }
    func stamp(_ value: Double) -> String {
        let n = Int(max(0, value))
        return String(format: "%d:%02d", n / 60, n % 60)
    }
}

struct LyricView: View {
    @EnvironmentObject var p: Player
    let song: Song
    @State private var lines = [Lyrics.Line]()
    @State private var synced = false
    @State private var status = "Loading lyrics…"
    var body: some View {
        let offset = song.m.lyricsOffset ?? 0
        let active = synced ? lines.lastIndex { ($0.start ?? .infinity) + offset <= p.seconds } : nil
        ScrollViewReader { proxy in
            ScrollView {
                if lines.isEmpty { Text(status).padding(.top, 60).foregroundStyle(.secondary) }
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(lines.indices, id: \.self) { i in
                        Button {
                            if let t = lines[i].start { p.seek(max(0, t + offset)) }
                        } label: {
                            Text(lines[i].text).font(.title2.bold()).multilineTextAlignment(.leading)
                                .foregroundStyle(active == i ? Color.rose : .white.opacity(synced ? 0.55 : 1))
                        }.buttonStyle(.plain).disabled(!synced || lines[i].start == nil).id(i)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.onChange(of: active) {
                if let active { withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(active, anchor: .center) } }
            }
        }.task {
            do {
                if p.preview {
                    lines = ["Pour another cup", "Watch the sky turn pink", "Let the morning in"].enumerated().map { Lyrics.Line(start: Double($0.offset * 4), text: $0.element) }
                    synced = true
                    return
                }
                let data = try await API.call("/api/lyrics/" + song.id)
                let model = try JSONDecoder().decode(Lyrics?.self, from: data)?.model
                lines = model?.lines ?? []
                synced = model?.synced == true
                status = "No saved lyrics"
            } catch { status = error.localizedDescription }
        }
    }
}
