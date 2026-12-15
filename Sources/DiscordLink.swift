import SwiftUI
import Security

// Discord Rich Presence straight from the iPhone (0.9), through Discord's Social SDK (BrewDiscord.mm).
// You connect your Discord once ("Connect Discord" opens the Discord app to approve). After that, while Brew
// plays, your profile shows "Listening to Brew": the song, the artist, the cover, a time bar and a
// "listen along on cukees.com" button, like Brew for Windows. Pausing clears it. Your PC isn't needed.
// The cover is the same public picture Brew for Windows uses (cukees.com/cv/…), which cukees.com only shows
// while you're actually playing that song and never for songs marked "Hide cover on Discord".
@MainActor final class DiscordLink:ObservableObject {
    static let shared = DiscordLink()
    @Published private(set) var status = "Off"
    @Published private(set) var linked = false
    @Published private(set) var ready = false
    @Published var enabled = UserDefaults.standard.object(forKey:"discordOn") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled,forKey:"discordOn"); shownKey = "" }
    }
    @Published var showCover = UserDefaults.standard.object(forKey:"discordCover") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showCover,forKey:"discordCover"); shownKey = "" }
    }
    @Published var showButton = UserDefaults.standard.object(forKey:"discordButton") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showButton,forKey:"discordButton"); shownKey = "" }
    }
    let appID = (Bundle.main.object(forInfoDictionaryKey:"BrewDiscordAppID") as? String ?? "").filter(\.isNumber)
    var inBuild:Bool { BrewDiscord.shared.available && (15...22).contains(appID.count) }
    private var shownKey = ""
    private var shownStart = 0.0
    private var showing = false
    private var retryAt = Date.distantPast
    private var pump:Timer?
    private weak var player:Player?

    private init() {
        guard inBuild else { status = "Not in this build"; return }
        let sdk = BrewDiscord.shared
        sdk.onStatus = { [weak self] text, ready in
            Task { @MainActor in
                guard let self else { return }
                self.status = text
                let was = self.ready
                self.ready = ready
                if ready && !was { self.shownKey = ""; self.showing = false; self.show(self.player) }
            }
        }
        sdk.onToken = { [weak self] token in
            Task { @MainActor in
                BrewKeychain.set(token,for:"discordRefresh")
                self?.linked = token != nil
            }
        }
        let token = BrewKeychain.get("discordRefresh")
        linked = token != nil
        status = linked ? "Connecting…" : "Not connected"
        sdk.start(app:appID,refreshToken:token)
        // The SDK answers through callbacks that run when we ask it to (5 times a second, also in the background while music plays).
        pump = Timer.scheduledTimer(withTimeInterval:0.2,repeats:true) { _ in BrewDiscord.shared.tick() }
    }

    func connect() {
        guard inBuild else { return }
        Haptics.tap(0.5)
        BrewDiscord.shared.linkAccount()
    }
    func disconnect() {
        BrewDiscord.shared.unlinkAccount()
        BrewKeychain.set(nil,for:"discordRefresh")
        linked = false; ready = false; showing = false; shownKey = ""
        status = "Not connected"
    }

    // What's playing → Discord. Only sends when something Discord shows changed (song, pause, a jump, settings).
    func show(_ p:Player?) {
        guard inBuild else { return }
        if let p { player = p }
        guard linked else { return }
        if !ready {
            if Date() > retryAt { retryAt = Date().addingTimeInterval(60); BrewDiscord.shared.retry() }
            return
        }
        guard enabled, let p, p.playing, let t = p.current, p.duration > 0 else {
            if showing { showing = false; shownKey = ""; BrewDiscord.shared.clear() }
            return
        }
        let rate = Double(max(p.rate,0.01))
        let start = Date().timeIntervalSince1970 - p.seconds / rate
        let key = t.id + "|" + t.title + "|" + t.artist + "|\(rate)"
        guard key != shownKey || abs(start - shownStart) > 2 else { return }
        shownKey = key; shownStart = start; showing = true
        let cover = showCover ? t.cover.map { API.root.absoluteString + "/cv/" + $0 } : nil
        BrewDiscord.shared.show(title:Self.clip(t.title),artist:Self.clip(t.artist),album:Self.clip(t.m.album ?? "Brew"),cover:cover,
                                start:start * 1000,end:(start + p.duration / rate) * 1000,
                                button:showButton ? API.root.absoluteString + "/#room" : nil)
    }
    // Discord wants 2 to 128 characters.
    static func clip(_ text:String) -> String {
        var s = text.trimmingCharacters(in:.whitespacesAndNewlines)
        while s.utf8.count > 125 { s.removeLast() }
        return s.count < 2 ? s + "\u{200B}\u{200B}" : s
    }
}

// The Discord sign-in is kept in the iPhone's Keychain (this device only), never on cukees.com.
enum BrewKeychain {
    private static func query(_ key:String) -> [String:Any] {
        [kSecClass as String:kSecClassGenericPassword, kSecAttrService as String:"com.cukees.brew", kSecAttrAccount as String:key]
    }
    static func get(_ key:String) -> String? {
        var q = query(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out:AnyObject?
        guard SecItemCopyMatching(q as CFDictionary,&out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func set(_ value:String?,for key:String) {
        SecItemDelete(query(key) as CFDictionary)
        guard let value, !value.isEmpty, let data = value.data(using:.utf8) else { return }
        var q = query(key)
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary,nil)
    }
}

struct DiscordSettings:View {
    @ObservedObject private var d = DiscordLink.shared
    @State private var confirm = false
    var body:some View {
        Text("Discord").font(.brew(20,"ExtraBold"))
        VStack(alignment:.leading,spacing:14) {
            if !d.inBuild {
                Text("Discord isn't in this build of Brew yet.").font(.brew(14)).foregroundStyle(Color.latte)
            } else if !d.linked {
                Text("Show the song you're playing on your Discord profile, with the cover and a time bar. Works anywhere, no computer needed.")
                    .font(.brew(14)).foregroundStyle(Color.latte)
                Button { d.connect() } label: {
                    Label("Connect Discord",systemImage:"link").font(.brew(16,"ExtraBold")).frame(maxWidth:.infinity).padding(.vertical,13)
                        .background(Color(brew:0x5865F2),in:Capsule()).foregroundStyle(.white)
                }
                if d.status != "Not connected" { Text(d.status).font(.brew(13)).foregroundStyle(Color.faded) }
            } else {
                HStack(spacing:8) {
                    Circle().fill(d.ready ? Color.green : Color.orange).frame(width:8,height:8)
                    Text(d.ready ? "Connected" : d.status).font(.brew(14,"Bold"))
                }
                Toggle("Show what I'm playing",isOn:$d.enabled)
                Toggle("Show the cover",isOn:$d.showCover).disabled(!d.enabled)
                Toggle("\u{201C}Listen along\u{201D} button",isOn:$d.showButton).disabled(!d.enabled)
                Text("Pausing clears your status. Songs marked \u{201C}Hide cover on Discord\u{201D} on your PC never show their cover. The button opens the bear's room on cukees.com. Discord hides your own button from you, but your friends see it.")
                    .font(.brew(13)).foregroundStyle(Color.latte)
                Button("Disconnect Discord") { confirm = true }.foregroundStyle(Color.latte)
                    .confirmationDialog("Disconnect Discord?",isPresented:$confirm,titleVisibility:.visible) {
                        Button("Disconnect",role:.destructive) { d.disconnect() }
                    }
            }
        }.padding().frame(maxWidth:.infinity,alignment:.leading).background(Color.mocha,in:RoundedRectangle(cornerRadius:16))
    }
}
