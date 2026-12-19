import Foundation
import AVFoundation
import UIKit
import ImageIO
import UniformTypeIdentifiers
import CryptoKit

// 6.0: Brew is a player for your own music files.
// Accounts without access to cookie's library keep their songs on this iPhone (copied in from the Files app).
// Only text goes through cukees.com (/api/local): likes, plays, playlists and lyric files. Never the audio.
// A song is matched across devices by its title + artist ("fingerprint"), worked out exactly like Brew on the PC.
@MainActor final class MyMusic: ObservableObject {
    static let shared = MyMusic()

    struct Item: Codable {
        var id: String          // "f:<uuid>"
        var file: String        // file name in Brew Music/files
        var origin: String      // the file's own name, for matching lyric files
        var title: String
        var artist: String
        var album: String
        var duration: Double
        var cover: String?      // "l_<uuid>", saved in Brew Music/covers
        var added: Double
        var bytes: Int64
        var lyrics: Bool        // a lyric file is on this iPhone
        var lyricsSent: Bool    // …and has gone to your account
        var fp: String
        var sha: String? = nil  // (6.3) SHA-256 of the file: the same bytes are the same song, whatever the file is called
        // (build 47) the song's place on its album, from the file's tags (or a number at the start of the file name).
        // nil = not looked up yet (songs added before build 47), 0 = looked up, the file doesn't say
        var track: Int? = nil
        var disc: Int? = nil
        // (build 49) when someone put this album in their own order (on this iPhone or another device), ms. nil = never:
        // the numbers come from the file. The newest order wins on every device (account fields tn, dn, ta).
        var orderAt: Double? = nil
    }
    // (6.9) A song in your private cloud (sent up from Brew on your computer). It streams, and can be downloaded.
    struct CloudSong: Codable, Equatable {
        var fp: String          // "t:<16 letters>", the same fingerprint as the song has on your computer
        var title: String
        var artist: String
        var album: String
        var albumArtist: String
        var genre: String
        var year: String
        var track: Int
        var disc: Int
        var duration: Double
        var cover: Bool
        var bytes: Int64
        var added: Double
    }
    struct CloudRoom: Codable, Equatable { var used: Int64 = 0; var limit: Int64 = 0; var running = false; var ending = false; var until = 0.0 }
    struct Mark: Codable { var lk = false; var la = 0.0; var pc = 0; var lp = 0.0 }
    struct PlaylistEntry: Codable { var id: String; var name: String; var fps: [String]; var at: Double; var made: Double }
    struct Saved: Codable {
        var items = [Item]()
        var marks = [String:Mark]()       // by fingerprint
        var lists = [PlaylistEntry]()
        var gone = [String:Double]()      // deleted playlists (id → when), until the delete has been sent
        var dirty = Set<String>()         // what still has to go up: "t:…" or "pl:<id>"
        var remote = [String:String]()    // the last data the server had for a fingerprint (keeps what other Brews wrote, like offsets)
        var lyr = Set<String>()           // fingerprints with a lyric file in your account
        var since = 0.0
        var after = ""
        var art: [String:String]? = nil   // (6.3) fingerprint → the custom cover (picture hash) already shown here. Optional: older saved files decode as before
        var cloud: [CloudSong]? = nil     // (6.9) your cloud songs, kept so downloaded ones still show with no internet
        var room: CloudRoom? = nil        // (6.9) how full your cloud is
    }

    @Published private(set) var saved = Saved()
    @Published private(set) var working = false
    @Published private(set) var importing = ""
    @Published var problem: String?
    @Published private(set) var syncedAt: Date?
    private(set) var account = -1
    private var changeSerial = 0
    private var soonTask: Task<Void,Never>?
    private var lastPull = Date.distantPast
    private(set) var attachedLyrics = Set<URL>()
    // (6.9) set when signing in: the account has cloud songs to show
    var cloudOn = false
    private var lastCloud = Date.distantPast

    // ---------------- where things live (BrewFiles.swift) ----------------
    nonisolated static var folder: URL { BrewFiles.folder }
    nonisolated static func isLocal(_ id:String) -> Bool { BrewFiles.isLocal(id) }
    nonisolated static func coverURL(_ key:String,large:Bool) -> URL? { BrewFiles.coverURL(key,large:large) }
    nonisolated static func lyricsFile(_ id:String) -> URL { BrewFiles.lyricsFile(id) }
    nonisolated static func lyrics(_ id:String) -> Data? { BrewFiles.lyrics(id) }
    nonisolated static func nrm(_ s:String) -> String { BrewFiles.nrm(s) }
    nonisolated static func fingerprint(title:String,artist:String) -> String { BrewFiles.fingerprint(title:title,artist:artist) }
    nonisolated static func parseFileName(_ name:String,knownArtist:String) -> (title:String?,artist:String?) { BrewFiles.parseFileName(name,knownArtist:knownArtist) }
    nonisolated static func lyricModel(_ text:String) -> [String:Any]? { BrewFiles.lyricModel(text) }
    nonisolated static func number(_ v:Any?) -> Double { BrewFiles.number(v) }
    // (build 41) songs added from now on are kept where people can see them: Files → On My iPhone → Brew → Brew Music.
    // Their Item.file is "v/<file name>". Songs added before stay inside Brew (Item.file is a bare name in files/).
    nonisolated static let visibleName = "Brew Music"
    nonisolated static var visible: URL {
        let url = inbox.appendingPathComponent(visibleName,isDirectory:true)
        if !FileManager.default.fileExists(atPath:url.path) {
            try? FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
            var values = URLResourceValues(); values.isExcludedFromBackup = true
            var marked = url; try? marked.setResourceValues(values)
        }
        return url
    }
    nonisolated static func fileURL(_ file:String) -> URL {
        file.hasPrefix("v/") ? visible.appendingPathComponent(String(file.dropFirst(2))) : folder.appendingPathComponent("files/" + file)
    }
    nonisolated static func freeName(_ origin:String,ext:String) -> String {
        var base = (origin as NSString).deletingPathExtension.replacingOccurrences(of:"/",with:"-").replacingOccurrences(of:":",with:"-")
            .trimmingCharacters(in:.whitespacesAndNewlines)
        if base.isEmpty || base.hasPrefix(".") { base = "Song" }
        var name = base + "." + ext, n = 2
        while FileManager.default.fileExists(atPath:visible.appendingPathComponent(name).path) { name = "\(base) \(n).\(ext)"; n += 1 }
        return name
    }
    // A song whose file was renamed in the Files app is found again by its content; one that was deleted there leaves the library.
    func tidyVisible() async -> Int {
        guard account >= 0, !working else { return 0 }
        let fm = FileManager.default
        guard fm.fileExists(atPath:MyMusic.visible.path) else { return 0 }
        var missing = saved.items.filter { $0.file.hasPrefix("v/") && !fm.fileExists(atPath:MyMusic.fileURL($0.file).path) }
        guard !missing.isEmpty else { return 0 }
        let known = Set(saved.items.map(\.file))
        let all = (try? fm.contentsOfDirectory(at:MyMusic.visible,includingPropertiesForKeys:[.fileSizeKey],options:[.skipsHiddenFiles])) ?? []
        for url in all where !known.contains("v/" + url.lastPathComponent) && MyMusic.audioTypes.contains(url.pathExtension.lowercased()) {
            let size = Int64((try? url.resourceValues(forKeys:[.fileSizeKey]))?.fileSize ?? 0)
            guard missing.contains(where: { $0.bytes == size && $0.sha != nil }), let sha = await MyMusic.sha256(url) else { continue }
            if let m = missing.first(where: { $0.sha == sha }), let i = saved.items.firstIndex(where: { $0.id == m.id }) {
                saved.items[i].file = "v/" + url.lastPathComponent
                missing.removeAll { $0.id == m.id }
            }
        }
        if missing.isEmpty { store() } else { remove(Set(missing.map(\.id))) }
        return missing.count
    }
    var knownVisible: Set<String> { Set(saved.items.compactMap { $0.file.hasPrefix("v/") ? String($0.file.dropFirst(2)) : nil }) }
    private var indexFile: URL { MyMusic.folder.appendingPathComponent("library-\(account).json") }
    func file(_ id:String) -> URL? {
        guard MyMusic.isLocal(id), let item = saved.items.first(where: { $0.id == id }) else { return nil }
        let url = MyMusic.fileURL(item.file)
        return FileManager.default.fileExists(atPath:url.path) ? url : nil
    }
    var count: Int { saved.items.count }
    var bytes: Int64 { saved.items.reduce(0) { $0 + $1.bytes } }
    // (6.9) cloud songs that aren't on this iPhone as a file already (the same song is shown once)
    var cloudSongs: [CloudSong] {
        guard let all = saved.cloud, !all.isEmpty else { return [] }
        let here = Set(saved.items.map(\.fp))
        return all.filter { !here.contains($0.fp) }
    }
    var cloudCount: Int { saved.cloud?.count ?? 0 }
    var room: CloudRoom? { saved.room }

    func open(_ id:Int) {
        guard id != account else { return }
        account = id
        saved = (try? Data(contentsOf:indexFile)).flatMap { try? JSONDecoder().decode(Saved.self,from:$0) } ?? Saved()
        syncedAt = nil; lastPull = .distantPast; lastCloud = .distantPast; problem = nil
    }
    func close() { soonTask?.cancel(); account = -1; saved = Saved(); syncedAt = nil; cloudOn = false; lastCloud = .distantPast }
    private func store() {
        guard account >= 0, let data = try? JSONEncoder().encode(saved) else { return }
        try? data.write(to:indexFile,options:.atomic)
    }

    // ---------------- what the player shows ----------------
    var songs: [Song] {
        let files: [Song] = saved.items.map { item -> Song in
            var meta = Song.Meta(title:item.title,artist:item.artist,album:item.album.isEmpty ? nil : item.album,lyricsOffset:nil)
            meta.duration = item.duration > 0 ? item.duration : nil
            if let n = item.track, n > 0 { meta.track = n }   // (build 47) albums play in album order, not by name
            if let n = item.disc, n > 0 { meta.disc = n }
            var song = Song(id:item.id,akey:"",cover:item.cover,m:meta,addedAt:item.added)
            song.hasLyrics = item.lyrics
            return song
        }
        let cloud: [Song] = cloudSongs.compactMap { c -> Song? in
            guard let id = BrewFiles.cloudID(c.fp) else { return nil }
            var meta = Song.Meta(title:c.title,artist:c.artist,album:c.album.isEmpty ? nil : c.album,lyricsOffset:nil)
            meta.albumArtist = c.albumArtist.isEmpty ? nil : c.albumArtist
            meta.genre = c.genre.isEmpty ? nil : c.genre
            meta.year = c.year.isEmpty ? nil : c.year
            meta.track = c.track > 0 ? c.track : nil
            meta.disc = c.disc > 0 ? c.disc : nil
            meta.duration = c.duration > 0 ? c.duration : nil
            let tail = String(id.dropFirst())
            var song = Song(id:id,akey:"p/" + tail,cover:c.cover ? "p-" + tail : nil,m:meta,addedAt:c.added)
            song.hasLyrics = saved.lyr.contains(c.fp)
            return song
        }
        return files + cloud
    }
    private var idsByFp: [String:[String]] {
        var out = [String:[String]]()
        for item in saved.items { out[item.fp,default:[]].append(item.id) }
        for c in cloudSongs { if let id = BrewFiles.cloudID(c.fp) { out[c.fp,default:[]].append(id) } }
        for (id,fp) in sharedIDs.sorted(by:{ $0.key < $1.key }) { out[fp,default:[]].append(id) }   // (build 49) after your own copies
        return out
    }
    /// (build 49) songs of a library shared with this account: id → fingerprint (title + artist, as on the computer).
    /// Only playlists use them; likes and plays of shared songs keep going to cukees.com by the song's id.
    private var sharedIDs = [String:String]()
    func setShared(_ songs:[(id:String,title:String,artist:String)]) {
        var map = [String:String]()
        for s in songs { map[s.id] = MyMusic.fingerprint(title:s.title,artist:s.artist) }
        sharedIDs = map
    }
    /// the fingerprint a playlist stores for a song: your own file or cloud song, else a shared song
    func listFp(of id:String) -> String? { fp(of:id) ?? sharedIDs[id] }
    private func has(fp:String) -> Bool {
        saved.items.contains { $0.fp == fp } || (saved.cloud ?? []).contains { $0.fp == fp }
    }
    var mixes: [Mix] {
        let map = idsByFp
        return saved.lists.map { list in Mix(id:list.id,name:list.name,ids:list.fps.compactMap { map[$0]?.first }) }
    }
    func fp(of id:String) -> String? {
        if let fp = BrewFiles.cloudFingerprint(id) { return (saved.cloud ?? []).contains { $0.fp == fp } ? fp : nil }
        return saved.items.first { $0.id == id }?.fp
    }
    func mark(_ id:String) -> Mark { fp(of:id).flatMap { saved.marks[$0] } ?? Mark() }

    // ---------------- changes made on this iPhone ----------------
    func like(_ id:String,_ on:Bool) {
        guard let fp = fp(of:id) else { return }
        var m = saved.marks[fp] ?? Mark()
        m.lk = on; m.la = MyMusic.now
        saved.marks[fp] = m; saved.dirty.insert(fp); store(); soon()
    }
    func played(_ id:String,at:Double) {
        guard let fp = fp(of:id) else { return }
        var m = saved.marks[fp] ?? Mark()
        m.pc += 1; m.lp = max(m.lp,at)
        saved.marks[fp] = m; saved.dirty.insert(fp); store(); soon()
    }
    /// (build 48) the order you gave an album: track 1, 2, 3… (one disc)
    func setOrder(_ ids:[String]) {
        let at = MyMusic.now
        for (n,id) in ids.enumerated() {
            guard let i = saved.items.firstIndex(where:{ $0.id == id }) else { continue }
            saved.items[i].track = n + 1; saved.items[i].disc = 0; saved.items[i].orderAt = at
            saved.dirty.insert(saved.items[i].fp)   // (build 49) the order goes to your other devices
        }
        store(); soon()
    }
    /// (build 49) an album order made on another device: taken when it is newer than this iPhone's
    private func takeOrder(_ fp:String,_ d:[String:Any]) -> Bool {
        let at = MyMusic.number(d["ta"]), tn = Int(MyMusic.number(d["tn"])), dn = Int(MyMusic.number(d["dn"]))
        guard at > 0, tn > 0 else { return false }
        var changed = false
        for i in saved.items.indices where saved.items[i].fp == fp && (saved.items[i].orderAt ?? 0) < at {
            saved.items[i].track = tn; saved.items[i].disc = max(0,dn); saved.items[i].orderAt = at
            changed = true
        }
        return changed
    }
    func newList(_ name:String,ids:[String]) -> Mix {
        let id = "i" + UUID().uuidString.replacingOccurrences(of:"-",with:"").prefix(15).lowercased()
        let fps = ids.compactMap { listFp(of:$0) }
        saved.lists.append(PlaylistEntry(id:id,name:name,fps:fps,at:MyMusic.now,made:MyMusic.now))
        saved.dirty.insert("pl:" + id); store(); soon()
        return Mix(id:id,name:name,ids:ids)
    }
    func updateList(_ id:String,name:String?,ids:[String]?) { // (build 32)
        guard let i = saved.lists.firstIndex(where:{ $0.id == id }) else { return }
        if let name { saved.lists[i].name = name }
        if let ids {
            // (build 49) songs of this playlist that this iPhone can't show (only on the computer, or from a shared library
            // that isn't here right now) were dropped by every change made here. They keep their place now.
            let known = idsByFp
            saved.lists[i].fps = BrewFiles.keepUnseen(ids.compactMap { listFp(of:$0) },old:saved.lists[i].fps) { known[$0] != nil }
        }
        saved.lists[i].at = MyMusic.now
        saved.dirty.insert("pl:" + id); store(); soon()
    }
    func deleteList(_ id:String) {
        saved.lists.removeAll { $0.id == id }
        saved.gone[id] = MyMusic.now
        saved.dirty.insert("pl:" + id); store(); soon()
    }
    // Removes the copy Brew keeps (the original in the Files app is not touched).
    func remove(_ ids:Set<String>) {
        for item in saved.items where ids.contains(item.id) { wipe(item) }
        saved.items.removeAll { ids.contains($0.id) }
        store()
    }
    func removeAll() {
        for item in saved.items { wipe(item) }
        saved.items.removeAll()
        store()
    }
    private func wipe(_ item:Item) {
        let fm = FileManager.default
        try? fm.removeItem(at:MyMusic.fileURL(item.file))
        try? fm.removeItem(at:MyMusic.lyricsFile(item.id))
        if let key = item.cover, !saved.items.contains(where: { $0.cover == key && $0.id != item.id }) {
            for large in [true,false] { try? fm.removeItem(at:MyMusic.folder.appendingPathComponent("covers/" + Downloads.safe(key) + (large ? ".jpg" : ".t.jpg"))) }
        }
    }

    // ---------------- adding files ----------------
    nonisolated static let audioTypes: Set<String> = LocalUploadServer.audioTypes
    nonisolated static let lyricTypes: Set<String> = LocalUploadServer.lyricTypes
    static var pickerTypes: [UTType] {
        let base: [UTType] = [.audio,.folder,.plainText]
        return base + ["lrc","flac","m4a"].compactMap { UTType(filenameExtension:$0) }
    }
    struct Report { var added = 0, same = 0, failed = 0, lyrics = 0, gone = 0 }

    // urls come from the Files picker: single files and/or folders (looked through, sub-folders too).
    func add(_ urls:[URL]) async -> Report {
        var report = Report()
        guard account >= 0 else { return report }
        // (build 35) a sync that happens to run right now is waited for (before, the files you picked were dropped silently)
        var waited = 0
        while working && waited < 300 { try? await Task.sleep(for:.milliseconds(100)); waited += 1 }
        guard !working else { return report }
        working = true
        defer { working = false; importing = ""; store() }
        var scoped = [URL]()
        for url in urls where url.startAccessingSecurityScopedResource() { scoped.append(url) }
        defer { for url in scoped { url.stopAccessingSecurityScopedResource() } }
        var audio = [URL](), lyrics = [URL]()
        for url in urls {
            if (try? url.resourceValues(forKeys:[.isDirectoryKey]))?.isDirectory == true {
                let walk = FileManager.default.enumerator(at:url,includingPropertiesForKeys:[.isRegularFileKey],options:[.skipsHiddenFiles])
                while let child = walk?.nextObject() as? URL {
                    let ext = child.pathExtension.lowercased()
                    if MyMusic.audioTypes.contains(ext) { audio.append(child) } else if MyMusic.lyricTypes.contains(ext) { lyrics.append(child) }
                }
            } else {
                let ext = url.pathExtension.lowercased()
                if MyMusic.lyricTypes.contains(ext) { lyrics.append(url) } else { audio.append(url) }
            }
        }
        for (n,url) in audio.enumerated() {
            importing = "Adding \(n + 1) of \(audio.count)…"
            switch await addSong(url) {
            case .added: report.added += 1
            case .same: report.same += 1
            case .failed: report.failed += 1
            }
            await Task.yield()
        }
        attachedLyrics = []
        for url in lyrics where attach(url) { report.lyrics += 1; attachedLyrics.insert(url) }
        if report.added > 0 || report.lyrics > 0 { soon() }
        return report
    }
    private enum Outcome { case added, same, failed }
    private func addSong(_ url:URL) async -> Outcome {
        let ext = url.pathExtension.lowercased().isEmpty ? "m4a" : url.pathExtension.lowercased()
        let size = Int64((try? url.resourceValues(forKeys:[.fileSizeKey]))?.fileSize ?? 0)
        let origin = url.lastPathComponent
        let uuid = UUID().uuidString.lowercased()
        let id = "f:" + uuid
        // (build 41) the file goes to the visible Brew Music folder under its own name; one already lying there stays where it is
        let inPlace = url.deletingLastPathComponent().standardizedFileURL.path == MyMusic.visible.standardizedFileURL.path
        let shown = inPlace ? url.lastPathComponent : MyMusic.freeName(origin,ext:ext)
        let name = "v/" + shown
        let target = MyMusic.visible.appendingPathComponent(shown)
        // (6.3) files received over Wi-Fi or dropped into Brew's own Files folder are moved, not copied (no second copy on the phone)
        let adopt = MyMusic.adoptable(url)
        do {
            if inPlace {
            } else if adopt {
                try await Task.detached(priority:.userInitiated) { try? FileManager.default.removeItem(at:target); try FileManager.default.moveItem(at:url,to:target) }.value
            } else {
                // Files can live in iCloud Drive: NSFileCoordinator downloads them first. Copying runs off the main thread.
                try await Task.detached(priority:.userInitiated) {
                    var failure: Error?
                    var coordinated: NSError?
                    NSFileCoordinator().coordinate(readingItemAt:url,options:[],error:&coordinated) { real in
                        do { try? FileManager.default.removeItem(at:target); try FileManager.default.copyItem(at:real,to:target) }
                        catch { failure = error }
                    }
                    if let e = failure { throw e }
                    if let e = coordinated { throw e }
                }.value
            }
        } catch { return .failed }
        // (6.3) duplicates by content, not by name + size: two different "Track 01.mp3" of the same size both come in,
        // and the same file renamed does not come in twice
        let sha = await MyMusic.sha256(target)
        if let sha, await isDuplicate(sha:sha,bytes:size) { try? FileManager.default.removeItem(at:target); return .same }
        let tags = await MyMusic.readTags(target)
        guard tags.playable else {
            if adopt && MyMusic.isInInbox(url) { MyMusic.setAside(target,name:origin) } else { try? FileManager.default.removeItem(at:target) }
            return .failed
        }
        let guess = MyMusic.parseFileName(origin,knownArtist:tags.artist ?? "")
        let artist = tags.artist ?? guess.artist ?? "Unknown artist"
        let title = tags.title ?? guess.title ?? "Untitled"
        var cover: String?
        if let art = tags.art {
            let key = "l_" + uuid.replacingOccurrences(of:"-",with:"")
            if await MyMusic.saveCover(art,key:key) { cover = key }
        }
        let fp = MyMusic.fingerprint(title:title,artist:artist)
        let item = Item(id:id,file:name,origin:origin,title:title,artist:artist,album:tags.album ?? "",duration:tags.duration,
                        cover:cover,added:MyMusic.now,bytes:size,lyrics:false,lyricsSent:false,fp:fp,sha:sha,
                        track:tags.track > 0 ? tags.track : MyMusic.leadingNumber(origin).track,disc:tags.disc > 0 ? tags.disc : MyMusic.leadingNumber(origin).disc)
        saved.items.append(item)
        saved.dirty.insert(fp)
        return .added
    }
    // Songs added before 6.3 have no hash yet: it's worked out once, only for songs of exactly the same size.
    private func isDuplicate(sha:String,bytes:Int64) async -> Bool {
        if saved.items.contains(where: { $0.sha == sha }) { return true }
        let candidates = saved.items.filter { $0.sha == nil && $0.bytes == bytes }.map { ($0.id,$0.file) }
        for (id,file) in candidates {
            guard let old = await MyMusic.sha256(MyMusic.fileURL(file)) else { continue }
            if let i = saved.items.firstIndex(where: { $0.id == id }) { saved.items[i].sha = old }
            if old == sha { return true }
        }
        return false
    }
    nonisolated static func sha256(_ url:URL) async -> String? {
        await Task.detached(priority:.utility) { () -> String? in
            guard let h = try? FileHandle(forReadingFrom:url) else { return nil }
            defer { try? h.close() }
            var hasher = SHA256()
            do {
                while true {
                    let chunk: Data? = try autoreleasepool { try h.read(upToCount:1 << 20) }
                    guard let chunk, !chunk.isEmpty else { break }
                    hasher.update(data:chunk)
                }
            } catch { return nil }
            return hasher.finalize().map { String(format:"%02x",$0) }.joined()
        }.value
    }

    // ---------------- (6.3) the Brew folder in Files, Finder and Apple Devices ----------------
    // Documents is shared (UIFileSharingEnabled): drop music into Files → On My iPhone → Brew, or copy it there with a cable
    // from Apple Devices (Windows) or Finder (Mac). Brew moves it into its library the next time it opens.
    nonisolated static var inbox: URL { FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0] }
    nonisolated static let asideName = "Couldn't add"
    nonisolated static func isInInbox(_ url:URL) -> Bool { url.standardizedFileURL.path.hasPrefix(inbox.standardizedFileURL.path + "/") }
    nonisolated static func adoptable(_ url:URL) -> Bool {
        let p = url.standardizedFileURL.path
        return isInInbox(url) || p.hasPrefix(WiFiReceiver.staging.standardizedFileURL.path + "/")
    }
    nonisolated static func setAside(_ file:URL,name:String) {
        let dir = inbox.appendingPathComponent(asideName,isDirectory:true)
        try? FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let dest = dir.appendingPathComponent(name)
        try? FileManager.default.removeItem(at:dest)
        try? FileManager.default.moveItem(at:file,to:dest)
    }
    // music in the inbox that has stopped growing (a copy from the computer may still be on its way)
    nonisolated static func inboxFiles(known:Set<String> = []) async -> [URL] {
        let visiblePath = visible.standardizedFileURL.path
        func scan() -> [URL: Int64] {
            var out = [URL: Int64]()
            let walk = FileManager.default.enumerator(at:inbox,includingPropertiesForKeys:[.isRegularFileKey,.fileSizeKey],options:[.skipsHiddenFiles])
            while let url = walk?.nextObject() as? URL {
                if url.pathComponents.contains(asideName) { walk?.skipDescendants(); continue }
                if url.deletingLastPathComponent().standardizedFileURL.path == visiblePath && known.contains(url.lastPathComponent) { continue }
                let ext = url.pathExtension.lowercased()
                guard audioTypes.contains(ext) || lyricTypes.contains(ext),
                      let v = try? url.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey]), v.isRegularFile == true else { continue }
                out[url] = Int64(v.fileSize ?? 0)
            }
            return out
        }
        let first = scan()
        guard !first.isEmpty else { return [] }
        try? await Task.sleep(for:.seconds(2))
        let second = scan()
        return first.filter { second[$0.key] == $0.value }.map(\.key).sorted { $0.path < $1.path }
    }
    /// (build 47) songs added before build 47 have no track number on record: read it once from each file
    /// (a few at a time, so opening Brew stays quick). Albums then play in album order.
    func fillTrackNumbers(limit:Int = 60) async {
        guard account >= 0, !working else { return }
        let mine = account
        let todo = saved.items.filter { $0.track == nil }.prefix(limit)
        guard !todo.isEmpty else { return }
        var found: [String:(Int,Int)] = [:]
        for item in todo {
            let url = MyMusic.fileURL(item.file)
            var t = 0, d = 0
            if FileManager.default.fileExists(atPath:url.path) {
                let tags = await MyMusic.readTags(url)
                let guess = MyMusic.leadingNumber(item.origin)
                t = tags.track > 0 ? tags.track : guess.track
                d = tags.disc > 0 ? tags.disc : guess.disc
            }
            found[item.id] = (t,d)
        }
        guard account == mine else { return }
        for i in saved.items.indices { if let f = found[saved.items[i].id], saved.items[i].track == nil { saved.items[i].track = f.0; saved.items[i].disc = f.1 } }
        store()
    }
    func importInbox() async -> Report? {
        guard account >= 0, !working else { return nil }
        let gone = await tidyVisible()
        await fillTrackNumbers()
        let files = await MyMusic.inboxFiles(known:knownVisible)
        guard !files.isEmpty else { return gone > 0 ? Report(gone:gone) : nil }
        var r = await add(files)
        r.gone = gone
        // lyric files that found their song are moved away; ones that didn't stay for next time
        for url in attachedLyrics where MyMusic.isInInbox(url) { try? FileManager.default.removeItem(at:url) }
        // empty album folders left behind
        if let dirs = try? FileManager.default.contentsOfDirectory(at:MyMusic.inbox,includingPropertiesForKeys:[.isDirectoryKey]) {
            for d in dirs where d.lastPathComponent != MyMusic.asideName && d.lastPathComponent != MyMusic.visibleName && (try? d.resourceValues(forKeys:[.isDirectoryKey]))?.isDirectory == true {
                if (FileManager.default.enumerator(at:d,includingPropertiesForKeys:nil,options:[.skipsHiddenFiles])?.nextObject()) == nil { try? FileManager.default.removeItem(at:d) }
            }
        }
        return r
    }

    // A lyric file (.lrc or .txt) goes with the song of the same file name, or the same title.
    private func attach(_ url:URL) -> Bool {
        guard let text = (try? String(contentsOf:url,encoding:.utf8)) ?? (try? String(contentsOf:url,encoding:.isoLatin1)),
              let model = MyMusic.lyricModel(text) else { return false }
        let base = MyMusic.nrm(url.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of:#"(?i)[-_ (]*\b(lyrics?|synced|sync|karaoke|lrc)\b[-_ )]*"#,with:" ",options:.regularExpression))
        guard !base.isEmpty else { return false }
        guard let i = saved.items.firstIndex(where: { MyMusic.nrm(($0.origin as NSString).deletingPathExtension) == base })
                ?? saved.items.firstIndex(where: { MyMusic.nrm($0.title) == base || MyMusic.nrm($0.artist + $0.title) == base || MyMusic.nrm($0.title + $0.artist) == base }),
              let data = try? JSONSerialization.data(withJSONObject:model) else { return false }
        guard (try? data.write(to:MyMusic.lyricsFile(saved.items[i].id),options:.atomic)) != nil else { return false }
        saved.items[i].lyrics = true
        saved.items[i].lyricsSent = false
        saved.dirty.insert(saved.items[i].fp)
        return true
    }

    // ---------------- sync (text only) ----------------
    func soon() {
        changeSerial &+= 1
        soonTask?.cancel()
        soonTask = Task { [weak self] in
            do { try await Task.sleep(for:.milliseconds(550)) } catch { return }
            guard let self else { return }
            while self.working { do { try await Task.sleep(for:.milliseconds(150)) } catch { return } }
            _ = await self.sync()
        }
    }
    // Returns true when something came down that the player should show.
    @discardableResult func sync(force:Bool = false) async -> Bool {
        guard account >= 0, !working else { return false }
        if !force && saved.dirty.isEmpty && Date().timeIntervalSince(lastPull) < 110 { return false }
        working = true
        defer { working = false; store() }
        let mine = account
        do {
            var changed = try await pull()
            guard mine == account else { return false }
            if await pullCloud(force:force) { changed = true }
            guard mine == account else { return false }
            try await push()
            guard mine == account else { return false }
            lastPull = Date(); syncedAt = Date(); problem = nil
            return changed
        } catch {
            if mine == account && !(error is CancellationError) { problem = error.localizedDescription }
            return false
        }
    }
    private func pull() async throws -> Bool {
        let session = account
        var changed = false
        var artWanted = [String:String]()   // (6.3) fingerprint → custom cover set in Brew on another device
        for _ in 0..<40 {
            let after = saved.after.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? ""
            let raw = try await API.call("/api/local?since=\(Int64(saved.since))&after=\(after)")
            guard session == account else { throw CancellationError() }
            guard let page = try JSONSerialization.jsonObject(with:raw) as? [String:Any],
                  let rows = page["items"] as? [[String:Any]] else { throw URLError(.cannotParseResponse) }
            for row in rows {
                guard let fp = row["fp"] as? String else { continue }
                let data = row["data"] as? [String:Any] ?? [:]
                let updated = MyMusic.number(row["updated"])
                if let text = try? JSONSerialization.data(withJSONObject:data) { saved.remote[fp] = String(decoding:text,as:UTF8.self) }
                if fp.hasPrefix("st:") {   // (6.5) settings entries: st:look = the look picked on another device
                    if fp == "st:look" { BrewLook.takeSynced(data) }
                    saved.since = updated; saved.after = fp   // the paging cursor must move past it too
                    continue
                }
                if fp.hasPrefix("pl:") { changed = takeList(String(fp.dropFirst(3)),data) || changed }
                else if fp.hasPrefix("t:"), takeMark(fp,data) { changed = true }   // ar: (artist pictures) are for the computer apps
                if fp.hasPrefix("t:"), takeOrder(fp,data) { changed = true }   // (build 49) album order from another device
                if fp.hasPrefix("t:"), let cv = data["cv"] as? String, cv.count == 64, cv.allSatisfy({ $0.isHexDigit }) { artWanted[fp] = cv }
                if row["lyr"] as? Bool == true { saved.lyr.insert(fp) } else { saved.lyr.remove(fp) }
                saved.since = updated; saved.after = fp
            }
            if page["more"] as? Bool != true { break }
        }
        // (6.3) covers you set in Brew on your computer replace the one from the file (at most 40 per sync)
        var pictures = 0
        for (fp,cv) in artWanted where saved.art?[fp] != cv && saved.items.contains(where: { $0.fp == fp }) {
            if pictures >= 40 { break }
            pictures += 1
            guard let raw = try? await API.call("/api/art/" + cv), !raw.isEmpty else { continue }
            guard session == account else { throw CancellationError() }
            let key = "l_" + String(cv.prefix(32))
            guard await MyMusic.saveCover(raw,key:key) else { continue }
            var old = Set<String>()
            for i in saved.items.indices where saved.items[i].fp == fp {
                if let c = saved.items[i].cover, c != key { old.insert(c) }
                saved.items[i].cover = key
            }
            for c in old where !saved.items.contains(where: { $0.cover == c }) {
                for large in [true,false] { try? FileManager.default.removeItem(at:MyMusic.folder.appendingPathComponent("covers/" + Downloads.safe(c) + (large ? ".jpg" : ".t.jpg"))) }
            }
            if saved.art == nil { saved.art = [:] }
            saved.art?[fp] = cv
            changed = true
        }
        // Lyric files from your other devices, for songs here without lyrics (also songs added here later).
        var fetched = 0
        for fp in Set(saved.items.filter { !$0.lyrics && saved.lyr.contains($0.fp) }.map(\.fp)) where fetched < 60 {
            fetched += 1
            guard let got = try? await API.call("/api/local/lyrics/" + (fp.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? fp)),
                  let obj = try? JSONSerialization.jsonObject(with:got) as? [String:Any], obj["model"] != nil else { continue }
            guard session == account else { throw CancellationError() }
            for i in saved.items.indices where saved.items[i].fp == fp && !saved.items[i].lyrics {
                try? got.write(to:MyMusic.lyricsFile(saved.items[i].id),options:.atomic)
                saved.items[i].lyrics = true; saved.items[i].lyricsSent = true
            }
            changed = true
        }
        return changed
    }
    // (6.9) The list of your cloud songs. A failed request keeps the list from last time (so downloads keep playing).
    private func pullCloud(force:Bool) async -> Bool {
        guard cloudOn || cloudCount > 0 else { return false }
        if !force && Date().timeIntervalSince(lastCloud) < 110 { return false }
        let session = account
        guard let raw = try? await API.call("/api/cloud"), session == account,
              let page = try? JSONSerialization.jsonObject(with:raw) as? [String:Any],
              let rows = page["files"] as? [[String:Any]] else { return false }
        lastCloud = Date()
        var list = [CloudSong]()
        for row in rows {
            guard let fp = row["fp"] as? String, BrewFiles.cloudID(fp) != nil else { continue }
            let m = row["meta"] as? [String:Any] ?? [:]
            func text(_ key:String) -> String {
                if let s = m[key] as? String { return s.trimmingCharacters(in:.whitespacesAndNewlines) }
                if let n = m[key] as? NSNumber { return n.stringValue }
                return ""
            }
            let title = text("title").isEmpty ? ((row["name"] as? String) ?? "Untitled") : text("title")
            list.append(CloudSong(fp:fp,title:title,artist:text("artist").isEmpty ? "Unknown artist" : text("artist"),album:text("album"),
                                  albumArtist:text("albumArtist"),genre:text("genre"),year:text("year"),
                                  track:Int(MyMusic.number(m["trackNo"] ?? m["no"])),disc:Int(MyMusic.number(m["discNo"] ?? m["disc"])), // (build 47) the account calls them trackNo and discNo; "no" was never sent, so albums fell back to A-Z
                                  duration:MyMusic.number(m["duration"]),
                                  cover:(row["cover"] as? Bool) == true || MyMusic.number(row["cover"]) > 0,
                                  bytes:Int64(MyMusic.number(row["size"])),added:MyMusic.number(row["at"])))
        }
        let room = CloudRoom(used:Int64(MyMusic.number(page["used"])),limit:Int64(MyMusic.number(page["limit"])),
                             running:(page["plus"] as? Bool) == true,ending:(page["ending"] as? Bool) == true,until:MyMusic.number(page["until"]))
        let before = saved.cloud ?? []
        guard before != list || saved.room != room else { return false }
        // songs taken out of the cloud: their downloads on this iPhone go too
        let kept = Set(list.map(\.fp))
        let gone = before.filter { !kept.contains($0.fp) }.compactMap { BrewFiles.cloudID($0.fp) }
        if !gone.isEmpty { Downloads.shared.remove(ids:gone) }
        saved.cloud = list; saved.room = room
        return true
    }
    private func takeMark(_ fp:String,_ d:[String:Any]) -> Bool {
        var m = saved.marks[fp] ?? Mark()
        let before = (m.lk,m.pc,m.lp)
        let la = MyMusic.number(d["la"])
        if la > m.la { m.lk = MyMusic.number(d["lk"]) > 0 || d["lk"] as? Bool == true; m.la = la }
        let pc = Int(MyMusic.number(d["pc"])), lp = MyMusic.number(d["lp"])
        if m.pc > pc || m.lp > lp { saved.dirty.insert(fp) }   // this iPhone heard more: send it back up
        m.pc = max(m.pc,pc); m.lp = max(m.lp,lp)
        saved.marks[fp] = m
        return before != (m.lk,m.pc,m.lp) && has(fp:fp)
    }
    private func takeList(_ id:String,_ d:[String:Any]) -> Bool {
        let at = MyMusic.number(d["at"])
        if saved.dirty.contains("pl:" + id) {
            // changed here too: the newer one wins
            let mine = saved.lists.first { $0.id == id }?.at ?? saved.gone[id] ?? 0
            if mine >= at { return false }
            saved.dirty.remove("pl:" + id)
        }
        if MyMusic.number(d["del"]) > 0 || d["del"] as? Bool == true {
            let had = saved.lists.contains { $0.id == id }
            saved.lists.removeAll { $0.id == id }
            return had
        }
        let list = PlaylistEntry(id:id,name:(d["name"] as? String) ?? "Playlist",fps:(d["fps"] as? [String]) ?? [],at:at,made:MyMusic.number(d["made"]))
        if let i = saved.lists.firstIndex(where: { $0.id == id }) { saved.lists[i] = list } else { saved.lists.append(list) }
        return true
    }
    private func push() async throws {
        // (6.5) the look travels with the account: send it when it was picked here after the last time it went up
        if let look = BrewLook.toSync() {
            _ = try await API.call("/api/local",["items":[["fp":"st:look","data":look]]])
            BrewLook.markSent(look["at"] as? Double ?? 0)
        }
        let generation = changeSerial, session = account
        let todo = Array(saved.dirty)
        var parcel = [[String:Any]](), sent = [String](), size = 0
        func flush() async throws {
            guard !parcel.isEmpty else { return }
            _ = try await API.call("/api/local",["items":parcel])
            guard generation == changeSerial, session == account else { throw CancellationError() }
            for fp in sent {
                saved.dirty.remove(fp)
                if fp.hasPrefix("t:"), saved.items.contains(where: { $0.fp == fp && $0.lyrics }) {
                    for i in saved.items.indices where saved.items[i].fp == fp && saved.items[i].lyrics { saved.items[i].lyricsSent = true }
                    saved.lyr.insert(fp)
                }
            }
            for entry in parcel {
                if let fp = entry["fp"] as? String, let data = entry["data"], let text = try? JSONSerialization.data(withJSONObject:data) {
                    saved.remote[fp] = String(decoding:text,as:UTF8.self)
                }
            }
            parcel = []; sent = []; size = 0
        }
        for fp in todo {
            var entry: [String:Any] = ["fp":fp]
            if fp.hasPrefix("pl:") {
                let id = String(fp.dropFirst(3))
                if let list = saved.lists.first(where: { $0.id == id }) {
                    entry["data"] = ["name":list.name,"fps":list.fps,"at":list.at,"made":list.made]
                } else { let at: Double = saved.gone[id] ?? MyMusic.now
                    entry["data"] = ["del":1,"at":at] as [String:Any] }
            } else {
                let item = saved.items.first(where: { $0.fp == fp })
                let cloud = item == nil ? (saved.cloud ?? []).first(where: { $0.fp == fp }) : nil   // (6.9) liked or played from the cloud
                guard item != nil || cloud != nil else { saved.dirty.remove(fp); continue }
                var data = saved.remote[fp].flatMap { try? JSONSerialization.jsonObject(with:Data($0.utf8)) as? [String:Any] } ?? [:]
                let m = saved.marks[fp] ?? Mark()
                data["ti"] = item?.title ?? cloud?.title ?? ""; data["ar"] = item?.artist ?? cloud?.artist ?? ""; data["al"] = item?.album ?? cloud?.album ?? ""
                data["du"] = ((item?.duration ?? cloud?.duration ?? 0) * 10).rounded() / 10
                data["lk"] = m.lk ? 1 : 0; data["la"] = m.la; data["pc"] = m.pc; data["lp"] = m.lp
                if let item, let at = item.orderAt, at > 0, let tn = item.track, tn > 0 {   // (build 49) album order made here
                    if at >= MyMusic.number(data["ta"]) { data["tn"] = tn; data["dn"] = item.disc ?? 0; data["ta"] = at }
                }
                entry["data"] = data
                if let item, item.lyrics && !item.lyricsSent, let raw = MyMusic.lyrics(item.id),
                   let lyrics = try? JSONSerialization.jsonObject(with:raw), raw.count < 290_000 {
                    entry["lyrics"] = lyrics
                    size += raw.count
                }
            }
            parcel.append(entry); sent.append(fp)
            if parcel.count >= 200 || size > 1_800_000 { try await flush() }
        }
        try await flush()
        saved.gone = saved.gone.filter { saved.dirty.contains("pl:" + $0.key) }
    }

    // ---------------- helpers ----------------
    static var now: Double { (Date().timeIntervalSince1970 * 1000).rounded() }
    struct Tags { var title,artist,album:String?; var duration = 0.0; var art:Data?; var playable = false; var track = 0; var disc = 0 }
    nonisolated static func leadingNumber(_ name:String) -> (track:Int,disc:Int) { BrewFiles.leadingNumber(name) }
    nonisolated static func firstNumber(_ text:String) -> Int { BrewFiles.firstNumber(text) }
    nonisolated static func readTags(_ url:URL) async -> Tags {
        let asset = AVURLAsset(url:url,options:[AVURLAssetPreferPreciseDurationAndTimingKey:true]) // (build 32) the real length, not an estimate
        var tags = Tags()
        tags.playable = (try? await asset.load(.isPlayable)) ?? false
        if let d = try? await asset.load(.duration), d.seconds.isFinite { tags.duration = d.seconds }
        let common = (try? await asset.load(.commonMetadata)) ?? []
        let items = common + ((try? await asset.load(.metadata)) ?? [])
        func text(_ ids:[AVMetadataIdentifier]) async -> String? {
            for id in ids {
                for item in AVMetadataItem.metadataItems(from:items,filteredByIdentifier:id) {
                    if let s = try? await item.load(.stringValue) {
                        let t = s.trimmingCharacters(in:.whitespacesAndNewlines)
                        if !t.isEmpty { return t }
                    }
                }
            }
            return nil
        }
        tags.title = await text([.commonIdentifierTitle,.id3MetadataTitleDescription,.iTunesMetadataSongName])
        tags.artist = await text([.commonIdentifierArtist,.id3MetadataLeadPerformer,.iTunesMetadataArtist])
        tags.album = await text([.commonIdentifierAlbumName,.id3MetadataAlbumTitle,.iTunesMetadataAlbum])
        // (build 47) track and disc number: MP3 keeps them as text ("3/12"), M4A as a few bytes (the number is bytes 2-3)
        func place(_ ids:[AVMetadataIdentifier]) async -> Int {
            for id in ids {
                for item in AVMetadataItem.metadataItems(from:items,filteredByIdentifier:id) {
                    if let s = try? await item.load(.stringValue) { let n = MyMusic.firstNumber(s); if n > 0 { return n } }
                    if let n = try? await item.load(.numberValue), n.intValue > 0, n.intValue < 1000 { return n.intValue }
                    if let d = try? await item.load(.dataValue), d.count >= 4 { let b = [UInt8](d); let n = Int(b[2]) << 8 | Int(b[3]); if n > 0, n < 1000 { return n } }
                }
            }
            return 0
        }
        tags.track = await place([.id3MetadataTrackNumber,.iTunesMetadataTrackNumber])
        tags.disc = await place([.id3MetadataPartOfASet,.iTunesMetadataDiscNumber])
        for item in AVMetadataItem.metadataItems(from:items,filteredByIdentifier:.commonIdentifierArtwork) + AVMetadataItem.metadataItems(from:items,filteredByIdentifier:.id3MetadataAttachedPicture) {
            if let data = try? await item.load(.dataValue), !data.isEmpty { tags.art = data; break }
        }
        return tags
    }
    nonisolated static func saveCover(_ data:Data,key:String) async -> Bool {
        await Task.detached(priority:.utility) {
            guard let source = CGImageSourceCreateWithData(data as CFData,nil) else { return false }
            var ok = false
            for (large,edge) in [(true,900),(false,180)] {
                let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,
                                               kCGImageSourceThumbnailMaxPixelSize:edge]
                guard let cg = CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary),
                      let jpg = UIImage(cgImage:cg).jpegData(compressionQuality:large ? 0.86 : 0.8) else { continue }
                let url = MyMusic.folder.appendingPathComponent("covers/" + Downloads.safe(key) + (large ? ".jpg" : ".t.jpg"))
                if (try? jpg.write(to:url,options:.atomic)) != nil { ok = true }
            }
            return ok
        }.value
    }
}
