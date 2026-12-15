import Foundation

@main struct ListeningTests {
    static func main() throws {
        let publicJSON = #"{"me":{"id":-1,"name":"Guest","kind":"biscuit","sample":true,"visit":true},"tracks":[{"id":"brewsample00","akey":"a/brewsample00/brew","m":{"title":"First Light","duration":24},"video":"brewsample00"}],"playlists":[],"state":[]}"#
        let publicCatalog = try JSONDecoder().decode(Library.self,from:Data(publicJSON.utf8))
        precondition(publicCatalog.me?.sample == true && publicCatalog.me?.visit == true)
        precondition(publicCatalog.tracks.first?.video == "brewsample00")
        let oldJSON = #"{"me":{"id":1,"name":"Owner","kind":"owner"},"tracks":[],"playlists":[],"state":[]}"#
        let oldCatalog = try JSONDecoder().decode(Library.self,from:Data(oldJSON.utf8))
        precondition(oldCatalog.me?.sample == nil && oldCatalog.me?.visit == nil)
        let fixture = #"""
        [
          {"id":"b","akey":"b","m":{"title":"Late","artist":"Simo","album":"club","trackNo":"10/14"}},
          {"id":"a","akey":"a","m":{"title":"Early","artist":"Simo feat. Bear","album":"Club","trackNo":"02/14","duration":"132"}},
          {"id":"d","akey":"d","m":{"title":"Again","albumArtist":"Simo","album":"Club","discNo":"2/2","trackNo":1}},
          {"id":"c","akey":"c","m":{"title":"Untitled","artist":"Simo","album":"Club"}}
        ]
        """#
        let tracks = try JSONDecoder().decode([Song].self,from:Data(fixture.utf8))
        let catalog = Catalog(tracks)
        precondition(catalog.albums.count == 1)
        precondition(catalog.albums[0].tracks.map(\.id) == ["a","b","c","d"])
        let cal = Calendar(identifier:.gregorian)
        func date(_ m:Int,_ d:Int) -> Date {
            cal.date(from:DateComponents(year:2026,month:m,day:d))!
        }
        precondition(BrewSeason(date(12,26)) == .christmas)
        precondition(BrewSeason(date(12,27)) == .winter)
        precondition(BrewSeason(date(2,14)) == .love)
        precondition(BrewSeason(date(2,15)) == .winter)
        precondition(BrewSeason(date(3,1)) == .spring)
        precondition(BrewSeason(date(6,1)) == .summer)
        precondition(BrewSeason(date(10,1)) == .halloween)
        precondition(BrewSeason(date(11,16)) == .birthday)
        let start = date(1,1).timeIntervalSince1970*1000
        let end = date(2,1).timeIntervalSince1970*1000
        let data = try JSONSerialization.data(withJSONObject:["id":1,"rows":[["a",4,[start-1,start,end-1,end]],["missing",1,[start]]]] as [String:Any])
        let jan = try RecapData.calculate(data,id:1,year:2026,month:1,lookup:catalog.lookup)
        precondition(jan.total == 2 && jan.seconds == 264 && jan.days == 2 && jan.artist == "Simo")
        let year = try RecapData.calculate(data,id:1,year:2026,month:nil,lookup:catalog.lookup)
        precondition(year.total == 3)
        print("Brew album, calendar and recap checks passed")
    }
}
