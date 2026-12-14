import Foundation

enum BrewSeason {
    case christmas, winter, love, spring, summer, autumn, halloween, birthday
    init(_ date:Date) {
        let parts = Calendar(identifier:.gregorian).dateComponents([.month,.day],from:date)
        switch (parts.month ?? 0, parts.day ?? 0) {
        case (11,16): self = .birthday
        case (12,1...26): self = .christmas
        case (2,1...14): self = .love
        case (12,_),(1,_),(2,_): self = .winter
        case (3...5,_): self = .spring
        case (6...8,_): self = .summer
        case (10,_): self = .halloween
        default: self = .autumn
        }
    }
    var particle:String? {
        switch self {
        case .christmas,.winter: return "snowflake"
        case .love: return "heart.fill"
        case .spring: return "camera.macro"
        case .summer: return nil
        default: return "leaf.fill"
        }
    }
}
struct ChartLog:Decodable {
    let id:String
    let rows:[Entry]
    struct Entry:Decodable {
        let key:String
        let times:[Double]
        init(from decoder:Decoder) throws {
            var c = try decoder.unkeyedContainer()
            key = try c.decode(String.self)
            _ = try c.decode(Int.self)
            times = try c.decode([Double].self)
        }
    }
    init(from decoder:Decoder) throws {
        let c = try decoder.container(keyedBy:Keys.self)
        id = String(try c.decode(Int.self,forKey:.id))
        rows = try c.decode([Entry].self,forKey:.rows)
    }
    enum Keys:String,CodingKey { case id,rows }
}

struct RecapArtist {
    let name:String
    let plays:Int
    let song:Song?
}
struct RecapData {
    let title:String
    var songs = [Song]()
    var counts = [String:Int]()
    var artist = ""
    var total = 0
    var seconds = 0.0
    var peak = ""
    var days = 0
    var artists = [RecapArtist]()
    var mood = ""          // morning, afternoon, evening or night: when most of the plays happened
    var moodShare = 0      // percent of the plays in that part of the day
    var buckets = [Int]()  // plays per month (a year) or per day (a month)
    static func timeText(_ seconds:Double) -> String {
        let minutes = Int(max(0,min(seconds/60,1e9)))
        if minutes >= 120 { return Int((Double(minutes)/60).rounded()).formatted() + " hours" }
        return minutes.formatted() + (minutes == 1 ? " minute" : " minutes")
    }
    static func block(_ hour:Int) -> String {
        switch hour {
        case 5...11: return "morning"
        case 12...16: return "afternoon"
        case 17...21: return "evening"
        default: return "night"
        }
    }
    static func read(_ id:Int, year:Int, month:Int?, lookup:[String:Song]) async throws -> Self {
        let data = try await API.call("/api/charts/"+String(id))
        return try calculate(data,id:id,year:year,month:month,lookup:lookup)
    }
    static func calculate(_ data:Data,id:Int,year:Int,month:Int?,lookup:[String:Song]) throws -> Self {
        let log = try JSONDecoder().decode(ChartLog.self,from:data)
        guard log.id == String(id) else { throw URLError(.badServerResponse) }
        let cal = Calendar(identifier:.gregorian)
        guard let start = cal.date(from:DateComponents(year:year,month:month ?? 1,day:1)),
              let end = cal.date(byAdding:month == nil ? .year : .month,value:1,to:start) else { throw URLError(.badURL) }
        let label = month == nil ? String(year) : start.formatted(.dateTime.month(.wide).year())
        var result = Self(title:label)
        let slots = month == nil ? 12 : (cal.range(of:.day,in:.month,for:start)?.count ?? 31)
        result.buckets = Array(repeating:0,count:slots)
        var artists = [String:Int](), hours = [Int:Int]()
        var dates = Set<Date>()
        for row in log.rows {
            try Task.checkCancellation()
            guard let song = lookup[row.key] else { continue }
            var n = 0
            for stamp in row.times {
                let date = Date(timeIntervalSince1970:stamp/1000)
                guard date >= start && date < end else { continue }
                hours[cal.component(.hour,from:date),default:0] += 1
                dates.insert(cal.startOfDay(for:date))
                let slot = (month == nil ? cal.component(.month,from:date) : cal.component(.day,from:date)) - 1
                if result.buckets.indices.contains(slot) { result.buckets[slot] += 1 }
                n += 1
            }
            guard n > 0 else { continue }
            result.counts[row.key] = n
            result.songs.append(song)
            result.total += n
            result.seconds += Double(n) * max(0,song.m.duration ?? 0)
            artists[song.leadArtist,default:0] += n
        }
        result.days = dates.count
        result.artist = artists.keys.sorted().max { artists[$0,default:0] < artists[$1,default:0] } ?? ""
        let hour = hours.keys.sorted().max { hours[$0,default:0] < hours[$1,default:0] } ?? 0
        result.peak = String(format:"%02d:00",hour)
        let scores = result.counts
        result.songs.sort { a,b in
            let x = scores[a.id,default:0], y = scores[b.id,default:0]
            return x == y ? a.title < b.title : x > y
        }
        let ranked = result.songs
        let leaders = artists.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(5)
        result.artists = leaders.map { pair in
            RecapArtist(name:pair.key,plays:pair.value,song:ranked.first { $0.leadArtist == pair.key })
        }
        var blocks = [String:Int]()
        for (h,n) in hours { blocks[block(h),default:0] += n }
        if result.total > 0, let best = blocks.max(by: { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }) {
            result.mood = best.key
            result.moodShare = Int((Double(best.value) / Double(result.total) * 100).rounded())
        }
        return result
    }
}

