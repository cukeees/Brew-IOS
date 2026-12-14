import Foundation

struct Song: Identifiable, Decodable {
    struct Meta: Decodable { let title, artist, album: String?; let lyricsOffset: Double?
        var albumArtist: String? = nil
        var genre: String? = nil
        var disc: Int? = nil
        var track: Int? = nil
        var videoOffset: Double? = nil
        var duration: Double? = nil
        var year: String? = nil
        enum CodingKeys: String, CodingKey { case title, artist, album, lyricsOffset, albumArtist, genre, discNo, track, trackNo, videoOffset, duration, year }
        init(title: String?, artist: String?, album: String?, lyricsOffset: Double?) {
            self.title = title; self.artist = artist; self.album = album; self.lyricsOffset = lyricsOffset
        }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            self.init(title: try? c.decode(String.self, forKey: .title), artist: try? c.decode(String.self, forKey: .artist),
                      album: try? c.decode(String.self, forKey: .album), lyricsOffset: try? c.decode(Double.self, forKey: .lyricsOffset))
            genre = try? c.decode(String.self, forKey: .genre)
            albumArtist = try? c.decode(String.self, forKey: .albumArtist)
            func number(_ key:CodingKeys) -> Int? {
                if let n = try? c.decode(Int.self,forKey:key), n > 0 { return n }
                guard let raw = try? c.decode(String.self,forKey:key),
                      let n = Int(raw.trimmingCharacters(in:.whitespaces).prefix(while:{ $0.isNumber })), n > 0 else { return nil }
                return n
            }
            disc = number(.discNo)
            track = number(.trackNo) ?? number(.track)
            videoOffset = try? c.decode(Double.self,forKey:.videoOffset)
            duration = try? c.decode(Double.self,forKey:.duration)
            if duration == nil, let raw = try? c.decode(String.self,forKey:.duration), let d = Double(raw), d.isFinite { duration = d }
            year = try? c.decode(String.self,forKey:.year)
            if let n = try? c.decode(Int.self,forKey:.year) { year = String(n) }
        }
     }
    let id, akey: String
    let cover: String?
    let m: Meta
    let addedAt: Double?
    var updated: Double? = nil
    var video: String? = nil
    var hasLyrics: Bool? = nil
    var title: String { m.title ?? "Untitled" }
    var artist: String { m.artist ?? "Unknown artist" }
    var leadArtist:String {
        let tag = m.albumArtist?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
        let value = tag.isEmpty ? artist : tag
        if value.lowercased().hasPrefix("them & i") { return "Them & I" }
        let sep = value.range(of:#"(?i)[,;]|\s+(?:/|&|\+|x|with|\(?feat(?:uring)?\.?|ft\.?)\s+"#,options:.regularExpression)
        let first = String(value[..<(sep?.lowerBound ?? value.endIndex)]).trimmingCharacters(in:.whitespaces)
        return first.isEmpty ? artist : first
    }
    var art: URL? { cover.map { API.root.appendingPathComponent("m/c/" + $0 + ".t") } }
}
struct Mix: Decodable, Identifiable { let id, name: String; let ids: [String] }
struct Library: Decodable {
    struct Account: Decodable { let name: String; let kind: String?; let id:Int? }
    let me: Account?
    struct Status: Decodable {
        let id: String
        let liked: Bool
        let likedAt, last: Double
        let plays: Int
        init(from decoder: Decoder) throws {
            var row = try decoder.unkeyedContainer()
            id = try row.decode(String.self)
            liked = try row.decode(Int.self) == 1
            likedAt = try row.decodeIfPresent(Double.self) ?? 0
            plays = try row.decodeIfPresent(Int.self) ?? 0
            last = try row.decodeIfPresent(Double.self) ?? 0
        }
    }
    var vm: [String]? = nil
    let tracks: [Song]
    let playlists: [Mix]
    let state: [Status]
}
struct Lyrics: Decodable {
    struct Word: Decodable { let text: String; let start: Double?; let space: Bool?; var end: Double? = nil }
    struct Line: Decodable {
        let start: Double?
        let text: String
        var words: [Word]? = nil
        var backgroundVocal = false
        var section: String? = nil
        enum CodingKeys: String, CodingKey { case start,text,words,bg,section }
        init(start: Double?,text:String) { self.start = start; self.text = text }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy:CodingKeys.self)
            start = try? c.decode(Double.self,forKey:.start)
            text = (try? c.decode(String.self,forKey:.text)) ?? ""
            words = try? c.decode([Word].self,forKey:.words)
            backgroundVocal = (try? c.decode(Bool.self,forKey:.bg)) ?? false
            section = try? c.decode(String.self,forKey:.section)
        }
    }
    struct Model: Decodable { let synced: Bool?; let lines: [Line] }
    let model: Model?
}
enum API {
    static let root = URL(string: "https://cukees.com")!
    static func call(_ path: String, _ body: [String:Any]? = nil) async throws -> Data {
        var req = URLRequest(url: URL(string:path,relativeTo:root)!.absoluteURL)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        if let body {
            req.httpMethod = "POST"
            req.setValue("1", forHTTPHeaderField:"X-Brew")
            req.setValue("application/json", forHTTPHeaderField:"Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject:body)
        }
        let (data,response) = try await URLSession.shared.data(for:req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else {
            throw NSError(domain:"Brew",code:status,userInfo:[NSLocalizedDescriptionKey:status == 401 ? "Please check your Brew password or sign in again." : "Brew returned HTTP \(status). Try again."])
        }
        return data
    }
    static func library() async throws -> Library {
        let data = try await call("/api/library?view=phone")
        return try JSONDecoder().decode(Library.self,from:data)
    }
}

struct CollectionCard: Identifiable {
    let id, name, subtitle: String
    let tracks: [Song]
    var round: Bool { id.hasPrefix("artist:") }
    static func count(_ n: Int) -> String { "\(n) song" + (n == 1 ? "" : "s") }
}

struct Catalog {
    var lookup = [String: Song]()
    var albums = [CollectionCard]()
    var artists = [CollectionCard]()
    var picks = [String]()
    init(_ songs: [Song] = []) {
        var counts = [String:Int]()
        for t in songs {
            lookup[t.id] = t
            for key in [t.artist, t.m.genre ?? ""] where !key.isEmpty && key.count <= 32 && key != "Unknown artist" {
                counts[key, default: 0] += 1
            }
        }
        picks = Array(counts.keys.sorted {
            counts[$0] == counts[$1] ? $0 < $1 : counts[$0,default:0] > counts[$1,default:0]
        }.prefix(6))
        let groups = Dictionary(grouping: songs.filter { !($0.m.album ?? "").isEmpty }) {
            (($0.m.album ?? "").trimmingCharacters(in:.whitespaces) + "|" + $0.leadArtist).folding(options:[.caseInsensitive,.diacriticInsensitive],locale:.current)
        }
        for (key, tracks) in groups where tracks.count >= 2 {
            guard let first = tracks.first, let name = first.m.album else { continue }
            let ordered = tracks.sorted { a,b in
                let da = a.m.disc ?? 1, db = b.m.disc ?? 1
                if da != db { return da < db }
                let na = a.m.track ?? Int.max, nb = b.m.track ?? Int.max
                if na != nb { return na < nb }
                let order = a.title.localizedStandardCompare(b.title)
                return order == .orderedSame ? a.id < b.id : order == .orderedAscending
            }
            albums.append(CollectionCard(id:"album:"+key, name:name, subtitle:first.leadArtist, tracks:ordered))
        }
        albums.sort { a,b in
            let x = a.tracks.compactMap { $0.addedAt }.max() ?? 0
            let y = b.tracks.compactMap { $0.addedAt }.max() ?? 0
            return x == y ? a.id < b.id : x > y
        }
        for (key, tracks) in Dictionary(grouping:songs, by:{ $0.artist.lowercased() }) {
            artists.append(CollectionCard(id:"artist:"+key, name:tracks[0].artist, subtitle:CollectionCard.count(tracks.count), tracks:tracks))
        }
        artists.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
struct LyricHit: Decodable, Identifiable { let id, line: String; let start: Double? }

extension CollectionCard {
    var albumInfo:String {
        var parts = [String]()
        if let year = tracks.first?.m.year, !year.isEmpty { parts.append(year) }
        parts.append(Self.count(tracks.count))
        let times = tracks.compactMap { $0.m.duration }
        let total = times.reduce(0,+)
        if times.count == tracks.count && total >= 60 && total < 1e9 { parts.append("\(Int(total/60)) min") }
        return parts.joined(separator:" · ")
    }
}
