import SwiftUI

// (0.11 / Brew 6.7) Friends, profiles and listening together — the same as Brew on the computer and cukees.com.
// Everything is decided by the server (who may see what); this screen only shows it.

private func nk(_ s:String) -> String {
    String(s.lowercased().folding(options:.diacriticInsensitive,locale:Locale(identifier:"en_US_POSIX")).filter { $0.isLetter || $0.isNumber })
}
private func emojiFor(_ animal:String?) -> String {
    ["bear":"🐻","cat":"🐱","bunny":"🐰","fox":"🦊","panda":"🐼","frog":"🐸","dog":"🐶","mouse":"🐭","penguin":"🐧","koala":"🐨","wolf":"🐺"][animal ?? ""] ?? ""
}
private let reactions = ["🔥","💗","😭","🕺","🍪","🤯","👀","🎧"]

struct SocialData:Decodable {
    struct Me:Decodable { let username:String?; let animal:String?; let vis:String; let bio:String; let live:Bool; let quiet:Double; let streak:Int; let best:Int; let hidden:Hidden }
    struct Hidden:Decodable { let songs:Int; let artists:[String] }
    struct Live:Decodable { let title:String; let artist:String }
    struct Friend:Decodable,Identifiable { let id:Int; let username:String; let name:String; let animal:String?; let bio:String; let streak:Int; let live:Live?; let room:String? }
    struct Person:Decodable,Identifiable { let id:Int; let username:String; let name:String; let animal:String? }
    struct React:Decodable,Identifiable { let id:Int; let e:String; let ti:String; let ar:String; let username:String }
    let room:String?; let me:Me; let friends:[Friend]; let incoming:[Person]; let outgoing:[Person]; let reacts:[React]
}
struct ProfileData:Decodable {
    struct User:Decodable { let id:Int; let username:String; let name:String; let animal:String?; let bio:String; let streak:Int; let best:Int; let `self`:Bool; let friend:Bool; let requested:Bool; let asked:Bool
        // (6.9 build 21) badges ("staff", "plus", "donator", "nitro", "bughunter", "alpha", "top10") and the profile colour ("#rrggbb")
        var badges:[String]? = nil; var tint:String? = nil }
    struct Song:Decodable { let title:String; let artist:String; let plays:Int? }
    struct Artist:Decodable { let name:String; let plays:Int }
    struct Album:Decodable { let title:String; let artist:String; let plays:Int }
    struct Stats:Decodable { let plays:Int; let minutes:Int; let songs:Int; let topSongs:[Song]; let topArtists:[Artist]; let topAlbums:[Album] }
    struct Both:Decodable { let count:Int; let songs:[Song] }
    struct Live:Decodable { let title:String; let artist:String }
    let user:User; let hidden:Bool?; let stats:Stats?; let live:Live?; let match:Int?; let both:Both?; let bothArtists:[String]?
}

private struct Face:View {
    let name:String; let animal:String?; var size:CGFloat = 40
    var body:some View {
        let e = emojiFor(animal)
        Text(e.isEmpty ? String(name.prefix(1)).uppercased() : e)
            .font(e.isEmpty ? .brew(size * 0.42,"ExtraBold") : .system(size:size * 0.55))
            .foregroundStyle(Color.cream)
            .frame(width:size,height:size).background(Color.rose.opacity(0.22),in:Circle())
            .accessibilityHidden(true)
    }
}

/// The entry on the Charts tab.
struct FriendsLink:View {
    @State private var open = false
    @EnvironmentObject var p:Player
    var body:some View {
        Button { open = true } label: {
            HStack(spacing:12) {
                Image(systemName:"person.2.fill").font(.system(size:18,weight:.bold)).foregroundStyle(Color.rose)
                VStack(alignment:.leading,spacing:2) {
                    Text("Friends").font(.brew(16,"ExtraBold")).foregroundStyle(Color.cream)
                    Text("What friends play, their charts, listening together").font(.brew(12.5)).foregroundStyle(Color.latte)
                }
                Spacer()
                Image(systemName:"chevron.right").foregroundStyle(Color.faded)
            }.padding(14).background(Color.mocha,in:RoundedRectangle(cornerRadius:16))
        }.buttonStyle(.plain).padding(.vertical,10)
        .sheet(isPresented:$open) { FriendsScreen().environmentObject(p) }
    }
}

struct FriendsScreen:View {
    @EnvironmentObject var p:Player
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var together = Together.shared
    @ObservedObject private var net = Net.shared
    @ObservedObject private var live = LiveSound.shared
    @ObservedObject private var liveHost = LiveHost.shared
    @State private var data:SocialData?
    @State private var error = ""
    @State private var addName = ""
    @State private var bio = ""
    @State private var busy = false
    @State private var notice = ""

    @MainActor private func load() async {
        do { let d = try JSONDecoder().decode(SocialData.self,from:try await API.call("/api/social")); data = d; bio = d.me.bio; error = "" }
        catch { self.error = error.localizedDescription }
    }
    @MainActor private func act(_ path:String,_ body:[String:Any],method:String? = nil,ok:String = "") async {
        guard !busy else { return }
        busy = true; defer { busy = false }
        do { _ = try await API.call(path,body,method:method); notice = ok; Haptics.tap(); await load() }
        catch { notice = error.localizedDescription }
    }
    var body:some View {
        NavigationStack {
            List {
                if !net.online { Section { OfflineNote(text:"Friends and listening together need the internet.") } } // (build 31)
                if let d = data {
                    Section {
                        HStack(spacing:12) {
                            Face(name:d.me.username ?? "?",animal:d.me.animal,size:52)
                            VStack(alignment:.leading,spacing:3) {
                                Text("@" + (d.me.username ?? "")).font(.brew(17,"ExtraBold"))
                                if d.me.streak > 1 { Text("🔥 \(d.me.streak) days in a row").font(.brew(13)).foregroundStyle(Color.latte) }
                            }
                            Spacer()
                            NavigationLink("My profile") { ProfileScreen(username:d.me.username ?? "") }.font(.brew(14,"Bold")).fixedSize()
                        }
                        Picker("Who sees your profile",selection:Binding(get:{ d.me.vis },set:{ v in Task { await act("/api/social/profile",["vis":v],method:"PUT") } })) {
                            Text("Only me").tag("private"); Text("Friends").tag("friends"); Text("Everyone").tag("public")
                        }.pickerStyle(.segmented)
                        Toggle("Show friends what I'm playing",isOn:Binding(get:{ d.me.live },set:{ v in Task { await act("/api/social/profile",["live":v],method:"PUT") } }))
                        Menu {
                            if d.me.quiet > Date().timeIntervalSince1970 * 1000 { Button("Turn off") { Task { await act("/api/social/profile",["quiet":0],method:"PUT") } } }
                            Button("1 hour") { Task { await act("/api/social/profile",["quiet":60],method:"PUT") } }
                            Button("8 hours") { Task { await act("/api/social/profile",["quiet":480],method:"PUT") } }
                            Button("1 day") { Task { await act("/api/social/profile",["quiet":1440],method:"PUT") } }
                        } label: {
                            LabeledContent("Private listening",value:d.me.quiet > Date().timeIntervalSince1970 * 1000 ? "On" : "Off")
                        }
                        TextField("A line about you",text:$bio).onSubmit { Task { await act("/api/social/profile",["bio":bio],method:"PUT",ok:"Saved") } }
                    } header: { Text("You") } footer: { Text("Private listening: nothing you play is shown or counted while it's on. Hidden from others: \(d.me.hidden.songs) songs\(d.me.hidden.artists.isEmpty ? "" : ", \(d.me.hidden.artists.count) artists") (hide them in Brew on your computer).") }

                    Section("Listen together") {
                        if together.id != nil {
                            HStack { Text(together.host ? "You're hosting." : "You're listening together."); Spacer(); Button(together.host ? "End" : "Leave",role:.destructive) { together.leave() } }
                            if !together.song.isEmpty { Text(together.song).font(.brew(15)) }
                            if together.alone { Text("Nobody else is here yet. A session ends after 15 minutes alone.").font(.brew(12.5)).foregroundStyle(Color.latte) }
                            if together.endsInMin > 0 { Text("This session ends in \(together.endsInMin) min (sessions last 4 hours at most).").font(.brew(12.5)).foregroundStyle(Color.latte) }
                            if !together.host && together.missing && !together.song.isEmpty {
                                // (build 26) no copy of this song on the phone: the host's sound, live
                                Text(live.state == "on" ? "🔊 You don't have this song, so you hear the host's sound live."
                                     : live.state == "full" ? "You don't have this song, and the session's live sound is full right now."
                                     : together.asking ? "You don't have this song. Asking the host for their sound…"
                                     : !together.hostLive ? "You don't have this song. The host isn't sending live sound, so you follow along without sound."
                                     : live.state == "retry" ? "Live sound dropped. Connecting again…"
                                     : "Connecting to the host's sound…")
                                    .font(.brew(12.5)).foregroundStyle(Color.latte)
                            } else if together.host && together.otherDevice {
                                // (build 27) only one device hosts
                                HStack {
                                    Text("You're hosting this session from another device. What plays here isn't sent.").font(.brew(12.5)).foregroundStyle(Color.latte)
                                    Spacer()
                                    Button("Host from here") { together.hostHere() }.buttonStyle(.bordered)
                                }
                            } else if together.host {
                                // (build 27) friends without the song hear this iPhone live
                                Toggle(isOn:$liveHost.on) {
                                    VStack(alignment:.leading,spacing:2) {
                                        Text("Live sound")
                                        Text(!liveHost.on ? "Off: friends need their own copy of the song."
                                             : liveHost.state == "idle" || liveHost.state.isEmpty ? "Starts when a friend without the song joins."
                                             : liveHost.state == "on" ? "🔊 Friends without the song hear yours live."
                                             : liveHost.state == "no" ? "Live sound isn't available right now."
                                             : liveHost.state == "retry" ? "Live sound dropped. Connecting again…"
                                             : "Starting live sound…").font(.brew(12.5)).foregroundStyle(Color.latte)
                                    }
                                }
                            }
                            SessionChat(together:together) // (build 30) chat between the people in the session
                        } else {
                            if !together.endedNote.isEmpty { Text(together.endedNote).font(.brew(12.5)).foregroundStyle(Color.latte) }
                            Button("Start a session") { Task { await together.start(p) } }
                            Text("Join a friend's session and you hear what they play: your own copy if you have the song, their sound live if you don't.").font(.brew(12.5)).foregroundStyle(Color.latte)
                        }
                    }

                    Section("Add a friend") {
                        HStack {
                            TextField("Their exact username",text:$addName).textInputAutocapitalization(.never).autocorrectionDisabled()
                            Button("Send") { let n = addName; addName = ""; Task { await act("/api/social/request",["username":n],ok:"Request sent") } }.disabled(addName.trimmingCharacters(in:.whitespaces).count < 3 || busy)
                        }
                        if !notice.isEmpty { Text(notice).font(.brew(13)).foregroundStyle(Color.latte) }
                    }
                    if !d.incoming.isEmpty {
                        Section("Requests") {
                            ForEach(d.incoming) { u in
                                HStack {
                                    Face(name:u.username,animal:u.animal); Text("@" + u.username).font(.brew(15,"Bold")); Spacer()
                                    Button("Accept") { Task { await act("/api/social/accept",["id":u.id],ok:"You're friends now") } }.buttonStyle(.borderedProminent).tint(Color.rose)
                                    Button("Not now") { Task { await act("/api/social/decline",["id":u.id]) } }
                                }
                            }
                        }
                    }
                    if !d.outgoing.isEmpty {
                        Section("Waiting for an answer") {
                            ForEach(d.outgoing) { u in HStack { Text("@" + u.username); Spacer(); Button("Cancel") { Task { await act("/api/social/cancel",["id":u.id]) } } } }
                        }
                    }
                    if !d.reacts.isEmpty {
                        Section("Reactions") {
                            ForEach(d.reacts.prefix(12)) { r in Text("\(r.e)  @\(r.username) · \(r.ti) — \(r.ar)").font(.brew(14)) }
                        }
                    }
                    Section(d.friends.isEmpty ? "Friends" : "Friends · \(d.friends.count)") {
                        if d.friends.isEmpty { Text("No friends yet. Ask a friend for their Brew username.").foregroundStyle(Color.latte) }
                        ForEach(d.friends) { f in
                            NavigationLink { ProfileScreen(username:f.username) } label: {
                                HStack(spacing:12) {
                                    Face(name:f.username,animal:f.animal)
                                    VStack(alignment:.leading,spacing:2) {
                                        Text("@" + f.username + (f.streak > 1 ? "  🔥\(f.streak)" : "")).font(.brew(15,"Bold"))
                                        if let l = f.live { Text("▶ \(l.title) — \(l.artist)").font(.brew(13,"Bold")).foregroundStyle(Color.rose).lineLimit(1) }
                                        else if !f.bio.isEmpty { Text(f.bio).font(.brew(13)).foregroundStyle(Color.latte).lineLimit(1) }
                                    }
                                    Spacer()
                                    if let room = f.room, together.id != room { Button("Join") { together.join(room) }.buttonStyle(.borderedProminent).tint(Color.rose) }
                                }
                            }
                        }
                    }
                } else if !error.isEmpty {
                    Text(error).foregroundStyle(Color.rose)
                    Button("Try again") { Task { await load() } }
                } else { ProgressView() }
            }
            .navigationTitle("Friends").navigationBarTitleDisplayMode(.large)
            .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
            .refreshable { await load() }
            .task { await load() }
        }
        .tint(Color.rose)
        .onAppear { together.player = p }
    }
}

struct ProfileScreen:View {
    @ObservedObject private var net = Net.shared
    let username:String
    @EnvironmentObject var p:Player
    @State private var data:ProfileData?
    @State private var range = "month"
    @State private var error = ""
    @State private var notice = ""
    @State private var confirmBlock = false
    @MainActor private func load() async {
        do { data = try JSONDecoder().decode(ProfileData.self,from:try await API.call("/api/profile/\(username.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? username)?range=\(range)")); error = "" }
        catch { self.error = error.localizedDescription }
    }
    @MainActor private func act(_ path:String,_ body:[String:Any],ok:String) async {
        do { _ = try await API.call(path,body); notice = ok; Haptics.tap(); await load() } catch { notice = error.localizedDescription }
    }
    private func playable(_ title:String,_ artist:String) -> [Song] {
        p.songs.filter { nk($0.title) == nk(title) && nk($0.artist) == nk(artist) }
    }
    var body:some View {
        List {
            if !net.online { Section { OfflineNote(text:"Profiles need the internet.") } } // (build 31)
            if let d = data {
                Section {
                    HStack(spacing:14) {
                        Face(name:d.user.username,animal:d.user.animal,size:64)
                        VStack(alignment:.leading,spacing:3) {
                            Text("@" + d.user.username).font(.brew(22,"ExtraBold"))
                            BadgeRow(ids:d.user.badges ?? [])
                            if !d.user.bio.isEmpty { Text(d.user.bio).font(.brew(14)).foregroundStyle(Color.latte) }
                            if d.user.streak > 1 { Text("🔥 \(d.user.streak) days · longest \(d.user.best)").font(.brew(12.5)).foregroundStyle(Color.latte) }
                        }
                    }.padding(.vertical,10)
                    .listRowBackground(ProfileWaves(tint:BadgeRow.tint(d.user.tint)))   // (6.9 build 21) brown on top, waves in the profile colour below
                    if !d.user.`self` {
                        if d.user.friend { Button("Remove friend",role:.destructive) { Task { await act("/api/social/remove",["id":d.user.id],ok:"Removed") } } }
                        else if d.user.asked { Button("Accept request") { Task { await act("/api/social/accept",["id":d.user.id],ok:"You're friends now") } } }
                        else if d.user.requested { Text("Request sent").foregroundStyle(Color.latte) }
                        else { Button("Add friend") { Task { await act("/api/social/request",["username":d.user.username],ok:"Request sent") } } }
                        Menu("Block or report") {
                            Button("Block @\(d.user.username)",role:.destructive) { confirmBlock = true }
                            ForEach(["Harassment","Inappropriate content","Spam","Other"],id:\.self) { r in
                                Button("Report: \(r)") { Task { await act("/api/safety",["action":"report","target":d.user.id,"reason":r,"detail":""],ok:"Report sent. Thank you.") } }
                            }
                        }
                    }
                    if !notice.isEmpty { Text(notice).font(.brew(13)).foregroundStyle(Color.latte) }
                }
                if d.hidden == true {
                    Section { Text(d.user.friend ? "They keep their charts to themselves." : "This profile is private. Become friends to see their charts.").foregroundStyle(Color.latte) }
                } else if let st = d.stats {
                    if let l = d.live {
                        Section("Playing now") {
                            Text("\(l.title) — \(l.artist)").font(.brew(15,"Bold"))
                            if d.user.friend && !d.user.`self` {
                                HStack { ForEach(reactions,id:\.self) { e in Button(e) { Task { await act("/api/social/react",["to":d.user.id,"e":e,"title":l.title,"artist":l.artist],ok:"Sent \(e)") } }.buttonStyle(.borderless).font(.system(size:22)) } }
                            }
                        }
                    }
                    if let m = d.match {
                        Section("Taste match") {
                            Text("\(m)%").font(.brew(30,"ExtraBold")).foregroundStyle(Color.rose)
                            if let a = d.bothArtists, !a.isEmpty { Text("You both listen to " + a.prefix(4).joined(separator:", ") + ".").font(.brew(13)) }
                            if let b = d.both, b.count > 0 { Text("\(b.count) songs in both your libraries").font(.brew(13)).foregroundStyle(Color.latte) }
                        }
                    }
                    Section {
                        Picker("Time",selection:$range) { Text("7 days").tag("week"); Text("30 days").tag("month"); Text("12 months").tag("year"); Text("All").tag("all") }.pickerStyle(.segmented)
                        HStack { stat("\(st.plays)","plays"); stat("\(st.minutes)","minutes"); stat("\(st.songs)","songs") }
                    }
                    if !st.topSongs.isEmpty {
                        Section("Top songs") {
                            ForEach(Array(st.topSongs.enumerated()),id:\.offset) { i,s in
                                let mine = playable(s.title,s.artist)
                                Button { if !mine.isEmpty { p.begin(mine,at:0,from:"@" + d.user.username) } } label: {
                                    HStack { Text("\(i+1)").foregroundStyle(Color.faded).frame(width:22); VStack(alignment:.leading) { Text(s.title).font(.brew(15,"Bold")); Text(s.artist + (mine.isEmpty ? " · not in your library" : "")).font(.brew(12.5)).foregroundStyle(Color.latte) }; Spacer(); Text("\(s.plays ?? 0)").font(.brew(12.5)).foregroundStyle(Color.faded) }
                                }.disabled(mine.isEmpty)
                            }
                        }
                    }
                    if !st.topArtists.isEmpty { Section("Top artists") { ForEach(Array(st.topArtists.enumerated()),id:\.offset) { i,a in HStack { Text("\(i+1)").foregroundStyle(Color.faded).frame(width:22); Text(a.name); Spacer(); Text("\(a.plays)").foregroundStyle(Color.faded) } } } }
                    if !st.topAlbums.isEmpty { Section("Top albums") { ForEach(Array(st.topAlbums.enumerated()),id:\.offset) { i,a in HStack { Text("\(i+1)").foregroundStyle(Color.faded).frame(width:22); VStack(alignment:.leading) { Text(a.title); Text(a.artist).font(.brew(12.5)).foregroundStyle(Color.latte) }; Spacer(); Text("\(a.plays)").foregroundStyle(Color.faded) } } } }
                    if st.plays == 0 { Section { Text(range == "all" ? "Nothing played yet." : "No plays in this time yet. Plays count from Brew 6.7 on.").foregroundStyle(Color.latte) } }
                }
            } else if !error.isEmpty { Text(error).foregroundStyle(Color.rose) } else { ProgressView() }
        }
        .navigationTitle("@" + username).navigationBarTitleDisplayMode(.inline)
        .task(id:range) { await load() }
        .refreshable { await load() }
        .alert("Block @\(username)?",isPresented:$confirmBlock) {
            Button("Block",role:.destructive) { if let id = data?.user.id { Task { await act("/api/safety",["action":"block","target":id],ok:"Blocked") } } }
            Button("Cancel",role:.cancel) { }
        } message: { Text("You stop being friends and can't see or find each other.") }
    }
    private func stat(_ n:String,_ label:String) -> some View {
        VStack(alignment:.leading) { Text(n).font(.brew(20,"ExtraBold")); Text(label).font(.brew(12)).foregroundStyle(Color.latte) }.frame(maxWidth:.infinity,alignment:.leading)
    }
}

/// Listening together on the iPhone: the host sends what plays; a guest plays their own copy of the same song in sync.
@MainActor final class Together:ObservableObject {
    static let shared = Together()
    @Published var id:String?
    @Published var host = false
    @Published var song:String = ""
    @Published var missing = false
    /// (build 26) true while the host's Brew sends its sound live (so a friend without the song can hear it)
    @Published var hostLive = false
    /// (build 27) another of my devices hosts this session (only one device hosts at a time)
    @Published var otherDevice = false
    private var take = false
    private var n = 0
    /// (build 31) the server has live sound on: a guest without the song then asks for the host's sound with each check
    private var canLive = false
    /// (build 31) why the last session ended, when the server said (4 hours, or 15 minutes alone)
    @Published var endedNote = ""
    /// (build 31) minutes left before the 4-hour limit, when under 10; for the host also: nobody else is here yet
    @Published var endsInMin = 0
    @Published var alone = false
    /// (build 31) asked the host for their sound less than 20 seconds ago and it hasn't started yet
    @Published var asking = false
    private var needSince:Date?
    /// (build 30) the session's chat: what cukees.com has, then my own lines that are still on their way
    struct ChatLine:Identifiable,Equatable { let id:String; let mine:Bool; let username:String; let text:String; let pending:Bool }
    @Published var chat:[ChatLine] = []
    private var waiting:[(at:Date,text:String)] = []
    private var served:[[String:Any]] = []
    private var myId = 0
    /// Sends one line. Returns what went wrong, or nil.
    func say(_ text:String) async -> String? {
        guard let rid = id else { return nil }
        let t = String(text.prefix(240))
        waiting.append((at:Date(),text:t)); showChat(served)
        do { _ = try await API.call("/api/together/\(rid)/chat",["text":t]); await tick(); return nil }
        catch { waiting.removeAll { $0.text == t }; showChat(served); return error.localizedDescription }
    }
    private func showChat(_ lines:[[String:Any]]) {
        served = lines
        var out:[ChatLine] = []
        for c in lines {
            guard let text = c["text"] as? String else { continue }
            let uid = (c["id"] as? NSNumber)?.intValue ?? 0
            let at = (c["at"] as? NSNumber)?.doubleValue ?? 0
            out.append(ChatLine(id:"\(Int(at)):\(uid):\(out.count)",mine:myId != 0 && uid == myId,username:c["username"] as? String ?? "",text:text,pending:false))
        }
        let now = Date()
        waiting.removeAll { w in now.timeIntervalSince(w.at) > 8 || out.contains { $0.mine && $0.text == w.text } }
        for (i,w) in waiting.enumerated() {
            out.append(ChatLine(id:"w\(Int(w.at.timeIntervalSince1970 * 1000)):\(i)",mine:true,username:"",text:w.text,pending:true))
        }
        if out != chat { chat = out }
    }
    private func clearChat() { chat = []; waiting = []; served = [] }
    /// this app's own id, so cukees.com can tell my devices apart
    static let device:String = { let c = Array("abcdefghijklmnopqrstuvwxyz0123456789"); return String((0..<16).map { _ in c[Int.random(in:0..<c.count)] }) }()
    /// "Host from here": this iPhone takes over from my other device
    func hostHere() { otherDevice = false; take = true; sent = nil; Task { await tick() } }
    weak var player:Player?
    private var timer:Timer?
    private var sent:[String:Any]?
    private var sentAt = Date.distantPast
    private var lastKey = ""
    func start(_ p:Player) async {
        player = p
        guard let data = try? await API.call("/api/together",[:]),
              let j = try? JSONSerialization.jsonObject(with:data) as? [String:Any], let rid = j["id"] as? String else { return }
        begin(rid,host:true)
    }
    func join(_ rid:String) { begin(rid,host:false) }
    /// (6.9 build 25) Came through an invite link: the server lets this account in (also when it isn't the host's friend), then join.
    func joinLink(_ rid:String) async {
        guard (try? await API.call("/api/together/\(rid)/join",[:])) != nil else { return }
        join(rid)
    }
    private func begin(_ rid:String,host:Bool) {
        timer?.invalidate(); id = rid; self.host = host; sent = nil; lastKey = ""; otherDevice = false; take = false; endedNote = ""; alone = false; endsInMin = 0; clearChat()
        LiveHost.shared.player = player
        timer = Timer.scheduledTimer(withTimeInterval:host ? 1.5 : 2.5,repeats:true) { [weak self] _ in Task { @MainActor in await self?.tick() } }
        Task { await tick() }
    }
    func leave() {
        if let rid = id { Task { _ = try? await API.call("/api/together/\(rid)/leave",[:]) } }
        timer?.invalidate(); timer = nil; id = nil; song = ""; missing = false; hostLive = false; otherDevice = false
        clearChat()
        LiveSound.shared.stop(); LiveHost.shared.stop(tell:false) // the session ends anyway
    }
    private func tick() async {
        guard let rid = id, let p = player else { return }
        do {
            let data:Data
            if host && otherDevice { data = try await API.call("/api/together/\(rid)") }
            else if host {
                var s:[String:Any]? = nil
                if let cur = p.current { s = ["title":cur.title,"artist":cur.artist,"dur":p.duration,"pos":p.seconds,"playing":p.playing] }
                let old = sent
                let expect = (old?["pos"] as? Double ?? 0) + ((old?["playing"] as? Bool ?? false) ? Date().timeIntervalSince(sentAt) : 0)
                let changed = (old == nil) != (s == nil) || (s?["title"] as? String) != (old?["title"] as? String) || (s?["playing"] as? Bool) != (old?["playing"] as? Bool) || abs((s?["pos"] as? Double ?? 0) - expect) > 2.5
                if changed || Date().timeIntervalSince(sentAt) > 8 { let value:Any = s != nil ? s! : NSNull(); n = max(Int(Date().timeIntervalSince1970 * 1000),n + 1)
                    let t = take; take = false
                    data = try await API.call("/api/together/\(rid)",["song":value,"n":n,"dev":Together.device,"take":t]); sent = s; sentAt = Date() } // n only goes up: a late message can't bring an old song back
                else { data = try await API.call("/api/together/\(rid)") }
            } else { data = try await API.call("/api/together/\(rid)" + (canLive && missing && !song.isEmpty ? "?need=1" : "")) }
            guard let j = try JSONSerialization.jsonObject(with:data) as? [String:Any] else { return }
            canLive = j["canLive"] as? Bool ?? false
            alone = host && (j["alone"] as? Bool ?? false)
            if let ends = (j["endsAt"] as? NSNumber)?.doubleValue, let now = (j["now"] as? NSNumber)?.doubleValue, ends - now < 10 * 60e3 { endsInMin = max(1,Int(((ends - now) / 60e3).rounded())) } else { endsInMin = 0 }
            if let s = j["song"] as? [String:Any], let t = s["title"] as? String, let a = s["artist"] as? String {
                song = "\(t) — \(a)"
                if !host { follow(p,s,t,a,now:j["now"] as? Double ?? Date().timeIntervalSince1970 * 1000) }
            } else { song = ""; missing = false }
            // (build 26) live sound: without the song on this phone, hear the host's sound instead of silence
            guard id == rid else { return }
            if let me = (j["me"] as? NSNumber)?.intValue { myId = me }
            showChat(j["chat"] as? [[String:Any]] ?? [])
            let live = j["live"] as? String
            hostLive = live != nil
            let needing = !host && canLive && missing && !song.isEmpty
            if needing { if needSince == nil { needSince = Date() } } else { needSince = nil }
            asking = needing && live == nil && Date().timeIntervalSince(needSince ?? Date()) < 20
            LiveSound.shared.sync(room:rid,live:live,want:!host && missing && !song.isEmpty)
            if host { LiveHost.shared.sync(room:rid,canLive:(j["canLive"] as? Bool ?? false) && !otherDevice,need:j["needLive"] as? Bool ?? false) } // (build 27) friends hear this iPhone; (build 31) only while one needs it
        } catch let e as NSError where e.code == 409 && host {
            if !otherDevice { otherDevice = true; LiveHost.shared.stop(tell:false) } // another of my devices hosts: just look
        } catch {
            let code = (error as NSError).code
            if code == 404 || code == 403 {
                let said = error.localizedDescription
                endedNote = said.contains("4 hours") || said.contains("15 minutes") ? said : ""
                timer?.invalidate(); timer = nil; id = nil; song = ""; missing = false; hostLive = false; alone = false; endsInMin = 0; clearChat(); LiveSound.shared.stop(); LiveHost.shared.stop(tell:false)
            }
        }
    }
    private func follow(_ p:Player,_ s:[String:Any],_ title:String,_ artist:String,now:Double) {
        let key = nk(title) + "|" + nk(artist)
        let mine = p.songs.filter { nk($0.title) + "|" + nk($0.artist) == key }
        let playing = s["playing"] as? Bool ?? false
        let at = s["at"] as? Double ?? now, pos = s["pos"] as? Double ?? 0
        let want = pos + (playing ? max(0,(now - at) / 1000) + 0.25 : 0)
        if key != lastKey { lastKey = key; missing = mine.isEmpty; if mine.isEmpty && p.playing { p.toggle() } }
        guard let song = mine.first else { return }
        if p.current?.id != song.id { p.begin([song],at:0,from:"Listening together",position:want); return }
        if abs(p.seconds - want) > 2 { p.seek(want) }
        if playing != p.playing { p.toggle() }
    }
}
