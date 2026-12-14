import SwiftUI
import AVFoundation
import MediaPlayer

@MainActor final class Player: ObservableObject {
    @Published var songs = [Song]()
    @Published var mixes = [Mix]()
    @Published var likes = Set<String>()
    @Published var signedIn = false
    @Published var busy = false
    @Published var message: String?
    @Published var current: Song?
    @Published var seconds = 0.0
    @Published var duration = 0.0
    @Published var playing = false
    @Published var queue = [Song]()
    @Published var index = 0
    private let audio = AVQueuePlayer()
    private var observer: NSKeyValueObservation?
    private var clock: Any?
    private var pending = Set<String>()
    private var items = [ObjectIdentifier:Int]()
    private var session = UUID()
    private(set) var preview = false
    #if DEBUG
    func showPreview() {
        preview = true
        songs = ["After Hours", "Coffee Break", "Pink Skies", "Slow Sunday", "Window Seat", "Midnight Rain"].enumerated().map { i, title in
            Song(id: String(i), akey: "", cover: nil,
                 m: Song.Meta(title: title, artist: ["Simo", "Bear", "Cookie"][i % 3], album: nil, lyricsOffset: nil), addedAt: nil)
        }
        mixes = [Mix(id: "demo", name: "Late nights", ids: ["2","1","4"])]
        likes = ["0","4"]
        signedIn = true
    }
    #endif
    init() {
        observer = audio.observe(\.currentItem, options:[.new]) { [weak self] _,_ in
            Task { @MainActor in self?.syncItem() }
        }
        clock = audio.addPeriodicTimeObserver(forInterval:CMTime(seconds:0.25,preferredTimescale:600),queue:.main) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        let rc = MPRemoteCommandCenter.shared()
        rc.playCommand.addTarget { [weak self] _ in Task { @MainActor in self?.resume() }; return .success }
        rc.pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.audio.pause() }; return .success }
        rc.nextTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.next() }; return .success }
        rc.previousTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.previous() }; return .success }
    }
    func resume() {
        if audio.currentItem == nil { start(queue, at: index) } else { audio.play() }
    }
    func refresh(password:String? = nil) async {
        if preview { return }
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if let password { _ = try await API.call("/api/enter",["password":password,"device":"Brew iOS"]) }
            let data = try await API.library()
            songs = data.tracks.sorted { ($0.addedAt ?? 0) > ($1.addedAt ?? 0) }
            mixes = data.playlists
            likes = Set(data.state.filter(\.liked).map(\.id))
            signedIn = true
        } catch {
            let expired = (error as NSError).code == 401
            if expired { reset() }
            if password != nil || !expired { message = error.localizedDescription }
        }
    }
    func reset() {
        session = UUID()
        signedIn = false
        audio.pause(); audio.removeAllItems(); items.removeAll()
        playing = false; seconds = 0; duration = 0; index = 0
        current = nil; queue = []; songs = []; mixes = []; likes = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
    }
    func logout() async {
        if preview { reset(); preview = false; return }
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do { _ = try await API.call("/api/logout",[:]); reset() }
        catch { message = error.localizedDescription }
    }
    func like(_ song:Song) async {
        let id = song.id, on = !likes.contains(song.id), owner = session
        guard pending.insert(id).inserted else { return }
        defer { pending.remove(id) }
        do {
            if !preview { _ = try await API.call("/api/like",["id":id,"on":on]) }
            guard session == owner else { return }
            if on { likes.insert(id) } else { likes.remove(id) }
        } catch { message = error.localizedDescription }
    }
    func start(_ tracks:[Song], at i:Int) {
        guard tracks.indices.contains(i) else { return }
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playback)
            try s.setActive(true)
        } catch { message = error.localizedDescription; return }
        audio.pause(); audio.removeAllItems(); items.removeAll()
        queue = tracks; index = i; current = tracks[i]; seconds = 0; duration = 0
        fill(); audio.play(); publish()
    }
    func fill() {
        let cookies = HTTPCookieStorage.shared.cookies(for:API.root) ?? []
        for i in (index + audio.items().count)..<max(index + audio.items().count,min(index+3,queue.count)) {
            let url: URL
            if preview {
                guard let sample = Bundle.main.url(forResource: "Preview", withExtension: "wav") else {
                    message = "Run the preview setup to generate the sample audio."
                    return
                }
                url = sample
            } else {
                url = API.root.appendingPathComponent("m/" + queue[i].akey)
            }
            let asset = AVURLAsset(url:url,options:[AVURLAssetHTTPCookiesKey:cookies])
            let item = AVPlayerItem(asset:asset)
            items[ObjectIdentifier(item)] = i
            audio.insert(item,after:nil)
        }
    }
    func syncItem() {
        guard let item = audio.currentItem, let i = items[ObjectIdentifier(item)] else {
            playing = false; publish(); return
        }
        index = i; current = queue[i]; seconds = 0; duration = 0
        fill(); publish()
    }
    func tick() {
        let active = audio.rate > 0
        if playing != active { playing = active; publish() }
        guard let item = audio.currentItem else { return }
        if item.status == .failed {
            let error = item.error?.localizedDescription ?? "Couldn't play this track."
            audio.removeAllItems(); message = error; return
        }
        let time = item.currentTime().seconds
        if time.isFinite { seconds = time }
        let length = item.duration.seconds
        if length.isFinite && duration != length { duration = length; publish() }
    }
    func publish() {
        guard let t = current else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle:t.title, MPMediaItemPropertyArtist:t.artist,
            MPMediaItemPropertyPlaybackDuration:duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime:seconds,
            MPNowPlayingInfoPropertyPlaybackRate:audio.rate]
    }
    func seek(_ time:Double) {
        guard time.isFinite else { return }
        let target = max(0, duration > 0 ? min(time, duration) : time)
        seconds = target
        audio.seek(to:CMTime(seconds:target,preferredTimescale:600))
        publish()
    }
    func toggle() {
        if audio.currentItem == nil { start(queue,at:index) }
        else if audio.rate > 0 { audio.pause() } else { audio.play() }
        playing = audio.rate > 0; publish()
    }
    func next() { if index+1 < queue.count { audio.advanceToNextItem(); audio.play() } }
    func previous() { if seconds > 3 || index == 0 { seek(0) } else { start(queue,at:index-1) } }
    func append(_ t:Song) {
        if audio.currentItem == nil { start([t],at:0) }
        else { queue.append(t); fill() }
    }
}
