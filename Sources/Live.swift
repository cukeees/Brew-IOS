import Foundation

extension Player {
    // One foreground subscription per account. Socket messages never contain library data.
    @MainActor func followChanges() async {
        let session = syncID
        var delay = 2
        while !Task.isCancelled && !visitor && signedIn && session == syncID {
            do {
                let raw = try await API.call("/api/signal-ticket")
                guard let info = try JSONSerialization.jsonObject(with:raw) as? [String:Any],
                      let ticket = info["ticket"] as? String else { return }
                let socket = URLSession.shared.webSocketTask(with:URL(string:"wss://" + (API.root.host ?? "cukees.com") + "/api/signal")!,protocols:["brew",ticket])
                defer { socket.cancel(with:.goingAway,reason:nil) }
                socket.resume()
                try await withTaskCancellationHandler(operation:{
                    try await withCheckedThrowingContinuation { (ping: CheckedContinuation<Void, Error>) in
                        socket.sendPing(pongReceiveHandler: { error in
                            if let error = error {
                                ping.resume(throwing: error)
                            } else {
                                ping.resume(returning: ())
                            }
                        })
                    }
                    let sharing = info["sharing"] as? Bool == true
                    let status = Task { @MainActor in
                        var last = "", elapsed = 0
                        while sharing && !Task.isCancelled && self.syncID == session && self.own {
                            let fp = self.current.flatMap { MyMusic.shared.fp(of:$0.id) }
                            let next = self.playing ? (fp ?? "paused") : "paused"
                            if next != last || elapsed >= 30 {
                                do { try await socket.send(.string(next)) } catch { return }
                                last = next; elapsed = 0
                            }
                            do { try await Task.sleep(for:.seconds(1)) } catch { return }
                            elapsed += 1
                        }
                    }
                    defer { status.cancel() }
                    await relay.refresh(self)
                    delay = 2
                    while !Task.isCancelled && session == syncID && signedIn {
                        if own {
                            while MyMusic.shared.working { try await Task.sleep(for:.milliseconds(150)) }
                            guard session == syncID && own else { return }
                            if await MyMusic.shared.sync(force:true), session == syncID { applyOwn() }
                        }
                        while !Task.isCancelled {
                            let event = try await socket.receive()
                            if case .string("playback") = event { await relay.refresh(self) }
                            else if case .string("together") = event { Together.shared.poke() } // (build 32) a song change in the session: follow at once
                            else { break }
                        }
                        try await Task.sleep(for:.milliseconds(250))
                    }
                },onCancel:{ socket.cancel(with:.goingAway,reason:nil) })
            } catch {
                do { try await Task.sleep(for:.seconds(delay)) } catch { return }
                delay = min(delay * 2,60)
            }
        }
    }
}
