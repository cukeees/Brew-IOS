import SwiftUI
import UIKit
import AVFoundation
import MediaPlayer

@MainActor final class Player: ObservableObject {
    @Published var songs = [Song]() { didSet { catalog = Catalog(songs) } }
    private(set) var catalog = Catalog()
    @Published var name = "Brew"
    @Published var guest = false
    @Published var recent = [String:Double]()
    @Published var plays = [String:Int]()
    @Published var likedAt = [String:Double]()
    @Published var source = "Songs"
    @Published var speed: Float = 1
    @Published var repeatMode = 0
    @Published var shuffled = false
    private var original = [Song]()
    private var heard = 0.0
    private var counted = false
    private var lastTime = 0.0
    private var jump = 0.0
    let progress = PlaybackProgress()
    var seconds: Double {
        get { progress.time }
        set { progress.time = newValue }
    }
    @Published var mixes = [Mix]()
    @Published var likes = Set<String>()
    @Published var signedIn = false
    @Published var busy = false
    @Published var message: String?
    private var artTask:Task<Void,Never>?
    private var artwork:MPMediaItemArtwork?
    @Published var current: Song? = nil {
        didSet {
            guard oldValue?.id != current?.id || oldValue?.cover != current?.cover else { return }
            artTask?.cancel()
            artwork = nil
            guard let song = current else { return }
            if let cup = BrewArt.original("cup") { artwork = LockArt.media(cup) }
            guard let key = song.cover else { return }
            artTask = Task { [weak self] in
                guard let image = await LockArt.load(key), !Task.isCancelled,
                      self?.current?.cover == key else { return }
                self?.artwork = LockArt.media(image)
                self?.publish()
            }
        }
    }
    @Published var duration = 0.0
    @Published var playing = false
    @Published var queue = [Song]()
    @Published var index = 0
    private let audio = AVQueuePlayer()
    var isRunning:Bool { audio.rate != 0 }
    var mobileVideos = Set<String>()
    @Published var celebration = 0
    private weak var monitored:AVPlayerItem?
    private func monitor(_ item:AVPlayerItem) {
        guard UserDefaults.standard.object(forKey:"audioAnalysis") as? Bool != false else { return }
        guard monitored !== item else { return }
        monitored = item
        Task { [weak self, weak item] in
            guard let asset = item?.asset,
                  let tracks = try? await asset.loadTracks(withMediaType:.audio),
                  let first = tracks.first, let item, self?.audio.currentItem === item else { return }
            BrewMonitor(item,first)
        }
    }
    private var observer: NSKeyValueObservation?
    private var clock: Any?
    private var pending = Set<String>()
    private var items = [ObjectIdentifier:Int]()
    private var session = UUID()
    var syncID:UUID { session }
    var changeCursor = 0.0
    @Published var route:String?
    @Published var showLyrics = false
    private(set) var preview = false
    #if DEBUG
    func showPreview() {
        preview = true
        songs = ["After Hours", "Coffee Break", "Pink Skies", "Slow Sunday", "Window Seat", "Midnight Rain"].enumerated().map { i, title in
            Song(id: String(i), akey: "", cover: nil,
                 m: Song.Meta(title: title, artist: ["Simo", "Bear", "Cookie"][i % 3], album: ["Late Shift", "Café au lait", "Sunday Club"][i % 3], lyricsOffset: nil), addedAt: nil)
        }
        if ProcessInfo.processInfo.arguments.contains("-video") { songs[0].video = "preview" }
        songs[0].hasLyrics = true
        mixes = [Mix(id: "demo", name: "Late nights", ids: ["2","1","4"])]
        likes = ["0","4"]
        recent = ["1":9,"3":8,"2":5,"4":4]
        name = "Simo"; guest = false
        signedIn = true
    }
    #endif
    init() {
        observer = audio.observe(\.currentItem, options:[.new]) { [weak self] _,_ in
            Task { @MainActor in self?.syncItem() }
        }
        clock = audio.addPeriodicTimeObserver(forInterval:CMTime(seconds:0.1,preferredTimescale:600),queue:.main) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        NotificationCenter.default.addObserver(forName:.AVPlayerItemDidPlayToEndTime,object:nil,queue:.main) { [weak self] note in
            guard let item = note.object as? AVPlayerItem else { return }
            Task { @MainActor in
                guard let self, let finished = self.items[ObjectIdentifier(item)] else { return }
                if self.repeatMode == 1 && self.audio.currentItem === item {
                    self.start(self.queue,at:finished)
                } else if self.repeatMode == 2 && finished == self.queue.count - 1 && self.audio.currentItem == nil {
                    self.start(self.queue,at:0)
                }
            }
        }
        let rc = MPRemoteCommandCenter.shared()
        rc.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let time = event.positionTime
            Task { @MainActor in self?.seek(time) }
            return .success
        }
        rc.playCommand.addTarget { [weak self] _ in Task { @MainActor in self?.resume() }; return .success }
        rc.pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.audio.pause() }; return .success }
        rc.nextTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.next() }; return .success }
        rc.previousTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.previous() }; return .success }
    }
    func resume() {
        if audio.currentItem == nil { start(queue, at: index) } else { BrewSounds.shared.stop(); audio.play() }
    }
    func refresh(password:String? = nil) async {
        if preview { return }
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if let password { _ = try await API.call("/api/enter",["password":password,"device":"Brew iOS"]) }
            let data = try await API.library()
            mobileVideos = Set(data.vm ?? [])
            installTracks(data.tracks)
            changeCursor = max(changeCursor, data.tracks.compactMap { $0.updated }.max() ?? 0)
            name = data.me?.name ?? "Brew"
            guest = data.me?.kind == "biscuit"
            var dates = [String:Double](), counts = [String:Int](), hearts = [String:Double]()
            for state in data.state {
                if state.last > 0 { dates[state.id] = state.last }
                counts[state.id] = state.plays
                hearts[state.id] = state.likedAt
            }
            recent = dates; plays = counts; likedAt = hearts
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
        session = UUID(); changeCursor = 0; showLyrics = false; route = nil
        signedIn = false
        mobileVideos.removeAll()
        audio.pause(); audio.removeAllItems(); items.removeAll()
        repeatMode = 0; audio.actionAtItemEnd = .advance; speed = 1; audio.defaultRate = 1
        playing = false; seconds = 0; duration = 0; index = 0
        original = []; shuffled = false; recent = [:]; plays = [:]; likedAt = [:]; jump = 0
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
            if on { celebration += 1; sound("pop"); likes.insert(id); likedAt[id] = Date().timeIntervalSince1970 * 1000 } else { likes.remove(id) }
        } catch { message = error.localizedDescription }
    }
    func begin(_ tracks:[Song], at i:Int, from label:String, shuffle:Bool = false, position:Double = 0) {
        guard tracks.indices.contains(i) else { return }
        source = label
        shuffled = shuffle
        original = tracks
        start(shuffle ? tracks.shuffled() : tracks, at:i)
        jump = max(0,position)
    }
    func changeSpeed(_ value:Float) {
        speed = value
        audio.defaultRate = value
        if audio.rate > 0 { audio.rate = value }
        publish()
    }
    func changeShuffle() {
        guard let t = current else { return }
        shuffled.toggle()
        if shuffled {
            original = queue
            queue = Array(queue.prefix(index+1)) + queue.dropFirst(index+1).shuffled()
        } else {
            queue = original.map { catalog.lookup[$0.id] ?? $0 }
            index = queue.firstIndex(where: { $0.id == t.id }) ?? 0
        }
        reloadUpcoming()
    }
    private func reloadUpcoming() {
        guard let item = audio.currentItem else { return }
        for other in audio.items().dropFirst() { audio.remove(other) }
        items = [ObjectIdentifier(item):index]
        fill()
    }
    func playNext(_ song:Song) {
        guard audio.currentItem != nil else { begin([song],at:0,from:"Queue"); return }
        queue.insert(song, at:index+1)
        if !shuffled { original = queue } else if let i = original.firstIndex(where: { $0.id == current?.id }) { original.insert(song,at:i+1) }
        reloadUpcoming()
    }
    func editUpcoming(_ i:Int,moveTo target:Int?) {
        guard i > index, queue.indices.contains(i) else { return }
        if let target, target <= index || !queue.indices.contains(target) { return }
        var updated = queue
        let moved = updated.remove(at:i)
        if let target { updated.insert(moved,at:target) }
        queue = updated
        // A manual edit establishes the new queue order.
        original = updated
        shuffled = false
        reloadUpcoming()
    }
    func cycleRepeat() {
        repeatMode = (repeatMode+1)%3
        audio.actionAtItemEnd = repeatMode == 1 ? .pause : .advance
    }
    func start(_ tracks:[Song], at i:Int) {
        guard tracks.indices.contains(i) else { return }
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playback)
            try s.setActive(true)
        } catch { message = error.localizedDescription; return }
        audio.pause(); audio.removeAllItems(); items.removeAll()
        jump = 0; heard = 0; lastTime = 0; counted = false
        queue = tracks; index = i; current = tracks[i]; seconds = 0; duration = 0
        fill(); BrewSounds.shared.stop(); audio.play(); publish()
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
            item.preferredForwardBufferDuration = 6
            items[ObjectIdentifier(item)] = i
            audio.insert(item,after:audio.items().last)
        }
    }
    func syncItem() {
        guard let item = audio.currentItem, let i = items[ObjectIdentifier(item)] else {
            playing = false; publish(); return
        }
        monitor(item)
        items = items.filter { $0.value >= i }
        if index != i { heard = 0; lastTime = 0; counted = false; jump = 0 }
        guard queue.indices.contains(i) else { return }
        if index != i || current?.id != queue[i].id {
            index = i; current = queue[i]; seconds = 0; duration = 0
        }
        fill(); publish()
    }
    func tick() {
        let active = audio.currentItem != nil && audio.rate > 0
        if playing != active { playing = active; publish() }
        guard let item = audio.currentItem else { return }
        if item.status == .failed {
            let error = item.error?.localizedDescription ?? "Couldn't play this track."
            audio.removeAllItems(); message = error; return
        }
        guard items[ObjectIdentifier(item)] == index else { return }
        let time = item.currentTime().seconds
        if time.isFinite {
            let delta = time - lastTime
            if active && delta > 0 && delta < 1.5 { heard += delta }
            lastTime = time; seconds = max(0,time)
        }
        let length = item.duration.seconds
        if length.isFinite && length > 0 && duration != length { duration = length; publish() }
        if jump > 0 && duration > 0 { let t = jump; jump = 0; seek(t) }
        if !counted, duration > 0, heard >= min(30,duration / 2), let id = current?.id {
            counted = true
            let now = Date().timeIntervalSince1970 * 1000
            recent[id] = now; plays[id,default:0] += 1
            if !preview { Task { _ = try? await API.call("/api/play",["id":id,"at":now]) } }
        }
    }
    func publish() {
        guard let t = current else { return }
        var info:[String:Any] = [
            MPMediaItemPropertyTitle:t.title, MPMediaItemPropertyArtist:t.artist,
            MPMediaItemPropertyPlaybackDuration:duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime:seconds,
            MPNowPlayingInfoPropertyPlaybackRate:audio.rate]
        if let artwork { info[MPMediaItemPropertyArtwork] = artwork }
        if let album = t.m.album { info[MPMediaItemPropertyAlbumTitle] = album }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
    func seek(_ time:Double) {
        guard time.isFinite else { return }
        let target = max(0, duration > 0 ? min(time, duration) : time)
        seconds = target
        lastTime = target
        audio.seek(to:CMTime(seconds:target,preferredTimescale:600),toleranceBefore:.zero,toleranceAfter:.zero)
        publish()
    }
    func toggle() {
        if audio.currentItem == nil { start(queue,at:index) }
        else if audio.rate > 0 { audio.pause() } else { BrewSounds.shared.stop(); audio.play() }
        playing = audio.rate > 0; publish()
    }
    func next() {
        if index+1 < queue.count {
            if audio.items().count > 1 { audio.advanceToNextItem(); syncItem(); BrewSounds.shared.stop(); audio.play() }
            else { start(queue,at:index+1) }
        } else if repeatMode == 2 { start(queue,at:0) }
    }
    func previous() {
        if seconds > 3 || index == 0 { seek(0) }
        else { start(queue,at:index-1) }
    }
    func append(_ t:Song) {
        if audio.currentItem == nil { begin([t],at:0,from:"Queue") }
        else { queue.append(t); original.append(t); fill() }
    }
}

@MainActor final class PlaybackProgress: ObservableObject { @Published var time = 0.0 }

extension Player {
    func createPlaylist(_ text:String, including tracks:[String] = []) async {
        let title = String(text.trimmingCharacters(in:.whitespacesAndNewlines).prefix(120))
        guard !title.isEmpty, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let mix:Mix
            if preview { mix = Mix(id:UUID().uuidString,name:title,ids:tracks) }
            else {
                let data = try await API.call("/api/playlists",["name":title,"ids":tracks])
                mix = try JSONDecoder().decode(Mix.self,from:data)
            }
            mixes.append(mix)
        } catch { message = error.localizedDescription }
    }
}
