import Foundation

struct Song: Identifiable, Decodable {
    struct Meta: Decodable { let title, artist, album: String?; let lyricsOffset: Double? }
    let id, akey: String
    let cover: String?
    let m: Meta
    let addedAt: Double?
    var title: String { m.title ?? "Untitled" }
    var artist: String { m.artist ?? "Unknown artist" }
    var art: URL? { cover.map { API.root.appendingPathComponent("m/c/" + $0 + ".t") } }
}
struct Mix: Decodable, Identifiable { let id, name: String; let ids: [String] }
struct Library: Decodable {
    struct Status: Decodable {
        let id: String
        let liked: Bool
        init(from decoder: Decoder) throws {
            var row = try decoder.unkeyedContainer()
            id = try row.decode(String.self)
            liked = try row.decode(Int.self) == 1
        }
    }
    let tracks: [Song]
    let playlists: [Mix]
    let state: [Status]
}
struct Lyrics: Decodable {
    struct Line: Decodable { let start: Double?; let text: String }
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
