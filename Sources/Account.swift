import SwiftUI
import UniformTypeIdentifiers

// 6.0 — your account (username, password, closing it) and, for free accounts, your own music files.

extension Player {
    func changePassword(old:String,new:String) async throws {
        _ = try await API.call("/api/me/password",["old":old,"password":new])
    }
    // Apple asks apps with sign-up to let people delete their account from inside the app.
    func deleteAccount(password:String) async throws {
        _ = try await API.call("/api/me",["password":password],method:"DELETE")
        if own { MyMusic.shared.removeAll(); Downloads.shared.removeCloud() }
        reset()
    }
    func removeOwn(_ ids:Set<String>) {
        MyMusic.shared.remove(ids)
        applyOwn()
    }
}

struct AccountSettings:View {
    @EnvironmentObject var p:Player
    @State private var sheet:Sheet?
    private enum Sheet:String,Identifiable { case password, delete; var id:String { rawValue } }
    var body:some View {
        if !p.visitor && !p.owner && !p.preview {
            VStack(alignment:.leading,spacing:14) {
                Text("Account").font(.brew(20,"ExtraBold"))
                VStack(alignment:.leading,spacing:12) {
                    HStack {
                        Image(systemName:"person.crop.circle").font(.system(size:22)).foregroundStyle(Color.rose)
                        VStack(alignment:.leading,spacing:2) {
                            Text(p.username.map { "@" + $0 } ?? p.name).font(.brew(16,"Bold"))
                            Text(p.own ? "Free account · your own music" : "Member of cookie's library").font(.brew(13)).foregroundStyle(Color.latte)
                        }
                    }
                    Link("Privacy policy",destination:API.root.appendingPathComponent("privacy"))
                    Link("Help & support",destination:API.root.appendingPathComponent("support"))
                    Link("Report a problem or ask for a feature (Discord)",destination:URL(string:"https://discord.gg/cukees")!)
                    Button { sheet = .password } label: { Label("Change password",systemImage:"key") }
                    Button(role:.destructive) { sheet = .delete } label: { Label("Delete account",systemImage:"person.crop.circle.badge.xmark") }
                    Text("Your username can only be changed by cookie.").font(.brew(13)).foregroundStyle(Color.latte)
                }.padding().background(Color.mocha,in:RoundedRectangle(cornerRadius:16))
            }
            .sheet(item:$sheet) { which in
                Group {
                    switch which {
                    case .password: PasswordSheet()
                    case .delete: DeleteAccountSheet()
                    }
                }.environmentObject(p)
            }
        }
    }
}

private struct PasswordSheet:View {
    @EnvironmentObject var p:Player
    @Environment(\.dismiss) private var dismiss
    @State private var old = ""
    @State private var new = ""
    @State private var again = ""
    @State private var busy = false
    @State private var problem:String?
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Current password",text:$old).textContentType(.password)
                    SecureField("New password",text:$new).textContentType(.newPassword)
                    SecureField("New password again",text:$again).textContentType(.newPassword)
                } footer: { Text("8 to 128 characters. Don't reuse a password from another site.") }
                if let problem { Text(problem).foregroundStyle(Color.rose) }
            }
            .scrollContentBackground(.hidden).background(Color.roast)
            .navigationTitle("Change password").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button(busy ? "Saving…" : "Save") { save() }.disabled(busy || old.isEmpty || new.isEmpty)
                }
            }
        }.tint(.rose).presentationDetents([.medium,.large])
    }
    func save() {
        guard new == again else { problem = "The two new passwords aren't the same."; return }
        busy = true; problem = nil
        Task {
            do { try await p.changePassword(old:old,new:new); Haptics.success(); p.note("Password changed"); dismiss() }
            catch { problem = error.localizedDescription }
            busy = false
        }
    }
}

private struct DeleteAccountSheet:View {
    @EnvironmentObject var p:Player
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var sure = false
    @State private var busy = false
    @State private var problem:String?
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    Text("This closes your Brew account for good: your username, likes, plays, playlists and synced lyrics are deleted from cukees.com.")
                    if p.own { Text("The music Brew copied onto this iPhone is removed too. The originals in the Files app are not touched.") }
                    if p.hasCloud { Text("The songs in your cloud are deleted as well, and a running subscription is cancelled.") }
                    SecureField("Your password",text:$password).textContentType(.password)
                }
                if let problem { Text(problem).foregroundStyle(Color.rose) }
                Section {
                    Button(busy ? "Deleting…" : "Delete my account",role:.destructive) { sure = true }
                        .disabled(password.isEmpty || busy)
                }
            }
            .scrollContentBackground(.hidden).background(Color.roast)
            .navigationTitle("Delete account").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } } }
            .confirmationDialog("Delete your Brew account? This can't be undone.",isPresented:$sure,titleVisibility:.visible) {
                Button("Delete account",role:.destructive) { delete() }
            }
        }.tint(.rose).presentationDetents([.medium,.large])
    }
    func delete() {
        busy = true; problem = nil
        Task {
            do { try await p.deleteAccount(password:password); dismiss() }
            catch { problem = error.localizedDescription }   // a wrong password must not sign you out
            busy = false
        }
    }
}

// Free accounts: the music files on this iPhone. Used in Settings, the Add tab and an empty Home.
struct MyMusicPanel:View {
    @EnvironmentObject var p:Player
    @ObservedObject private var mine = MyMusic.shared
    var big = false
    @State private var picking = false
    @State private var confirm = false
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            if big {
                VStack(spacing:10) {
                    BrewArt.image("cup").resizable().scaledToFit().frame(width:96)
                    Text(mine.count == 0 ? "Add your music" : "Your music").font(.brew(24,"ExtraBold"))
                    Text("Brew plays the music files you own: MP3, M4A, FLAC, WAV and more. Pick songs or whole folders from the Files app (iCloud Drive, On My iPhone, a USB drive…). Add .lrc files too and the lyrics follow along.")
                        .font(.brew(14)).foregroundStyle(Color.latte).multilineTextAlignment(.center)
                }.frame(maxWidth:.infinity).padding(.top,big ? 18 : 0)
            } else {
                Text("Your music").font(.brew(20,"ExtraBold"))
            }
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    VStack(alignment:.leading,spacing:3) {
                        Text("\(mine.count) \(mine.count == 1 ? "song" : "songs") on this iPhone")
                        Text(ByteCountFormatter.string(fromByteCount:mine.bytes,countStyle:.file)).font(.brew(13)).foregroundStyle(Color.latte)
                        // (build 40) say where the music is: people asked where their songs went after copying them over
                        Text("Songs you add from now on are in the Files app: On My iPhone → Brew → Brew Music. Songs added earlier are kept inside Brew. Both count toward Brew's size in iPhone Settings → General → iPhone Storage and aren't in iCloud backups; deleting Brew removes them, so keep your originals. Deleting a file in Brew Music removes the song from Brew.")
                            .font(.brew(12)).foregroundStyle(Color.latte).fixedSize(horizontal:false,vertical:true).padding(.top,2)
                    }
                    Spacer()
                    if mine.working { ProgressView().tint(Color.rose) }
                }
                if !mine.importing.isEmpty { Text(mine.importing).font(.brew(13,"Bold")).foregroundStyle(Color.rose) }
                Button { picking = true } label: {
                    Label("Add from Files",systemImage:"folder.badge.plus").font(.brew(16,"ExtraBold")).frame(maxWidth:.infinity).padding(.vertical,12)
                        .background(Color.rose,in:Capsule()).foregroundStyle(Color.roast).contentShape(Capsule())
                }.buttonStyle(BrewPress()).disabled(!mine.importing.isEmpty) // (build 35) the whole pill takes the tap; not greyed out during a sync
                // (6.3) like foobar2000: the computer sends straight to this iPhone over Wi-Fi
                Button { p.wifiOpen = true } label: { // (build 39) opened from the top of the app: this panel disappears when the first song arrives
                    Label("Copy from computer over Wi-Fi",systemImage:"wifi").font(.brew(16,"ExtraBold")).frame(maxWidth:.infinity).padding(.vertical,12)
                        .overlay(Capsule().stroke(Color.rose,lineWidth:2)).foregroundStyle(Color.rose).contentShape(Capsule())
                }.buttonStyle(BrewPress())
                Text("With a cable: Apple Devices (Windows) or Finder (Mac) → your iPhone → Files → Brew. Or drop music into Files → On My iPhone → Brew. Brew adds it the next time it opens.")
                    .font(.brew(13)).foregroundStyle(Color.latte)
                HStack {
                    Image(systemName:mine.problem == nil ? "checkmark.icloud" : "exclamationmark.icloud").foregroundStyle(mine.problem == nil ? Color.latte : Color.rose)
                    Text(syncText).font(.brew(13)).foregroundStyle(Color.latte)
                    Spacer()
                    Button("Sync now") { Task { if await mine.sync(force:true) { p.applyOwn() }; p.note(mine.problem ?? "Synced") } }
                        .font(.brew(14,"Bold")).disabled(mine.working)
                }
                Text("Your files stay on your devices. The one exception is a listening session you host: the songs you play are copied to the people in it and deleted when it ends. Likes, plays, playlists and lyric files sync with your account, so the same song on your PC and here shares them. To have a song on both, add the file on both.")
                    .font(.brew(13)).foregroundStyle(Color.latte)
                if !big && mine.count > 0 {
                    Button("Remove all music from this iPhone",role:.destructive) { confirm = true }
                        .confirmationDialog("Remove all \(mine.count) songs from Brew on this iPhone?",isPresented:$confirm,titleVisibility:.visible) {
                            Button("Remove all",role:.destructive) { mine.removeAll(); p.applyOwn() }
                        } message: { Text("Only Brew's copies are removed. Your originals in the Files app stay where they are, and your likes and playlists stay in your account.") }
                }
            }.padding().background(Color.mocha,in:RoundedRectangle(cornerRadius:16))
        }
        .fileImporter(isPresented:$picking,allowedContentTypes:MyMusic.pickerTypes,allowsMultipleSelection:true) { result in
            guard case .success(let urls) = result, !urls.isEmpty else { return }
            Task {
                let r = await mine.add(urls)
                p.applyOwn()
                var parts = [String]()
                if r.added > 0 { parts.append("Added \(r.added) \(r.added == 1 ? "song" : "songs")") }
                if r.lyrics > 0 { parts.append("\(r.lyrics) lyric \(r.lyrics == 1 ? "file" : "files")") }
                if r.same > 0 { parts.append("\(r.same) already here") }
                if r.failed > 0 { parts.append("\(r.failed) couldn't play") }
                p.note(parts.isEmpty ? "Nothing new to add" : parts.joined(separator:" · "))
                if r.added > 0 { Haptics.success() }
            }
        }
    }
    private var syncText:String {
        if let problem = mine.problem { return problem }
        guard let at = mine.syncedAt else { return "Syncs your likes, playlists and lyrics" }
        return "Synced " + at.formatted(.relative(presentation:.named))
    }
}
