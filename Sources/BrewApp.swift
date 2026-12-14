import SwiftUI

@main
struct BrewApp: App {
    @StateObject private var player = Player()
    var body: some Scene {
        WindowGroup {
            Root().environmentObject(player).preferredColorScheme(.dark)
                .tint(.rose).font(.brew(15)).foregroundStyle(Color.cream)
        }
    }
}

struct Root: View {
    @EnvironmentObject var p: Player
    @State private var password = ""
    @State private var checking = true

    @Environment(\.scenePhase) private var phase
    var body: some View {
        ZStack {
            Color.roast.ignoresSafeArea()
            if checking {
                ProgressView()
            } else if p.signedIn {
                Shelf()
            } else {
                VStack(spacing: 20) {
                    BrewArt.image("cup").resizable().scaledToFit().frame(width: 116)
                    Text("brew").font(.custom("BagelFatOne-Regular",size:52)).foregroundStyle(Color.rose)
                    SecureField("Brew password", text: $password)
                        .textContentType(.password).padding().background(Color.mocha, in: Capsule())
                        .onSubmit { signIn() }
                    Button(action: signIn) {
                        Text(p.busy ? "Signing in…" : "Sign in").bold().frame(maxWidth: .infinity).padding()
                            .background(Color.rose, in: Capsule()).foregroundStyle(Color.roast)
                    }.disabled(password.isEmpty || p.busy)
                }.padding(32)
            }
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-signInPreview") {
                checking = false
                return
            }
            if ProcessInfo.processInfo.arguments.contains("-previewLibrary") {
                p.showPreview()
                checking = false
                return
            }
            #endif
            await p.refresh()
            checking = false
        }
        .onOpenURL { url in
            guard url.scheme == "cukeesbrew", let route = url.host else { return }
            // From the Recently played widget: cukeesbrew://play/<song id>
            if route == "play", url.pathComponents.count > 1 {
                p.route = "play:" + url.lastPathComponent
                return
            }
            guard ["home","search","liked","shuffle","lyrics"].contains(route) else { return }
            p.route = route
        }
        .task(id:phase == .active && p.signedIn && !p.preview) {
            guard phase == .active, p.signedIn, !p.preview else { return }
            while !Task.isCancelled {
                // Back online after opening offline: load everything fresh. Otherwise just look for new uploads.
                if Downloads.shared.offline { await p.refresh() } else { await p.syncUploads() }
                do { try await Task.sleep(for:.seconds(30)) } catch { return }
            }
        }
        // Remember the queue and position so Brew can pick up where you left off next time.
        .onChange(of:phase) { if phase != .active { p.saveSession() } }
        .alert("Brew", isPresented: Binding(get: { p.message != nil }, set: { if !$0 { p.message = nil } })) {
            Button("OK") { p.message = nil }
        } message: { Text(p.message ?? "") }
    }
    func signIn() {
        guard !password.isEmpty, !p.busy else { return }
        let value = password
        password = ""
        Task { await p.refresh(password: value) }
    }
}

