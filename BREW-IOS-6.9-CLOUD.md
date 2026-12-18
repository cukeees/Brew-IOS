# Brew for iPhone: cloud songs, Get started, Friends on Home (Brew 6.9 build 21, 17 December 2026)

Written without a Mac: **not compiled yet**. Run the "Brew iPhone preview" workflow on the branch before anything else.

## What's new
- **Cloud songs join the library.** An account whose `me.cloud` is true asks `GET /api/cloud` at sign-in and every sync.
  Each song is `Song(id: "p" + 16 letters, akey: "p/…", cover: "p-…")`: it streams from `/m/p/…` with the session
  cookie and shows its cover from `/m/c/p-….t`. A song that is also on the iPhone as a file is shown once (the file wins).
- **Download for offline** uses the existing Downloads code (song ⋯ menu, ⬇︎ on albums and playlists, Library → Downloads,
  and "Download all cloud songs" in Settings). Lyrics come along. Downloads of cloud songs are removed at sign-out, when
  the account is deleted, and when a song leaves the cloud.
- **Likes, plays, playlists and lyrics** of cloud songs go through `/api/local` by fingerprint (`t:` + the 16 letters),
  the same record the computer app uses, so a like on the computer shows on the iPhone.
- **Settings → Your cloud**: how many songs, how full the cloud is, how many are on the iPhone, Wi-Fi only, remove
  downloads. Shown only when the account has cloud songs or a running subscription. **Nothing about buying, prices or
  the website** (App Store rule 3.1.1).
- **Get started** card on Home for own-files accounts (add music, like, playlist, lyrics, friend, look), and
  **Friends** is now on Home (it was only under Library → Charts).
- **Sign-up and forgot-password** open `cukees.com/signup?app=ios` and `/login?app=ios#forgot`. With `app=ios` the page hides
  Plus, the Windows download, the web player and the TestFlight link, and ends with "go back to Brew and sign in".

## Files
- New: `Sources/Cloud.swift` (CloudPanel, GetStarted).
- Changed: `MyMusic.swift` (CloudSong, CloudRoom, pullCloud, songs, marks by fingerprint), `BrewFiles.swift` (isCloud,
  cloudFingerprint, cloudID), `Library.swift` (Account.cloud, API.lyricsPath), `Player.swift`, `Downloads.swift`,
  `NowPlaying.swift`, `Shelf.swift`, `Browse.swift`, `BrewStyle.swift`, `Account.swift`, `BrewApp.swift`,
  `Tests/ListeningTests.swift`.

## Test on a phone
1. A Plus account with songs sent up from the computer: sign in, the songs appear with a small cloud mark and play.
2. Download one, switch on flight mode, play it; lyrics show.
3. Like a cloud song on the phone, check the computer shows it (and the other way round).
4. Remove a song from the cloud on the computer: after the next sync it is gone from the phone, with its download.
5. Sign out: Library → Downloads of the next account is empty.
6. A free account without cloud: no "Your cloud" in Settings, no Downloads tab.

## Build 31 (18 December 2026)

- **Relay for live sound** (Cloudflare TURN): `LiveRTC.config(room:)` asks cukees.com for relay addresses
  (`op: ice`) before listening or hosting, kept 3 hours. Needed on work and school Wi-Fi.
- Hosting sends sound only while a friend without the song needs it (`needLive` from the server; `LiveHost.sync`
  takes `need:`); a guest without the song asks with `?need=1`. "Asking the host for their sound…" meanwhile.
- Session limits from the server (4 hours, 15 minutes alone): the reason shows under "Listen together" when it ends,
  a countdown in the last 10 minutes, "Nobody else is here yet" for the host.
- Offline: `Sources/Net.swift` watches the connection; Friends, profiles and Charts show "You're offline" at the top;
  the Home banner says "Your songs on this iPhone still play" for own-music accounts.
- Simulator build and launch on GitHub passed (run 50247629712, branch `claude/build27-live-sound`). Not on a phone.

## Build 30 (18 December 2026)

- **Chat in the session.** `Sources/SessionChat.swift` is the view (lines, eight reactions, text field); `Together`
  in `Friends.swift` holds `chat` and `say(_:)`. Lines come with every session answer (`chat`, with `me` to tell which
  are mine); a line you send shows at once, greyed, until cukees.com has it. A reaction is a chat line.
- Compiles and launches in the simulator on GitHub: run 50236250645, branch `claude/build27-live-sound`.
- Not tried on a phone and not against a real session: the keyboard over the list, scrolling to the newest line and
  the look in the other colour looks are unseen.
- The new session intro and page motion of the computer app and phone site are not in the iPhone app.

## Build 29 (18 December 2026)

- Live sound is sent and asked for at 256 kbit/s stereo Opus (was lower), in `LiveSound.swift`.
- Compiles and launches in the simulator on GitHub: branch `claude/build27-live-sound`, workflow "Brew iPhone preview",
  run 50200831348. Nothing on `main`, no TestFlight upload.
- Never run on a real phone: sound, lock screen, AirPods, hosting and how it copes with a song change every few
  seconds are all unheard.
- Chat in the session is not in the iPhone app yet (the phone site has it). Reactions still work.
- To test against staging, set `BrewServer` in `project.yml` to `https://cukees-staging.saltysimonx.workers.dev`.

## Build 27 (18 December 2026): live sound with the native WebRTC library (replaces build 26's web view)

New: `Sources/LiveAudio.swift` (Brew's own sound device for WebRTC + the audio tap on songs), `Sources/LiveSound.swift`
rewritten (`LiveSound` = listening, `LiveHost` = hosting). Changed: `Friends.swift` (class `Together`, "Listen together"
section), `Player.swift` (taps on songs, `liveTaps()`), `Library.swift` (`API.root`), `Live.swift`, `project.yml`,
`prepare_release.py`.

- Library: `https://github.com/stasel/WebRTC.git`, version 157 (Swift package, in `project.yml` under `packages:`).
  Xcode / the GitHub workflow downloads it on the first build.
- Listening: join a session, don't have the song → you hear the host's sound live. It plays through Brew's own
  AVAudioEngine as music (stereo, no phone-call sound processing), so it should keep playing with the screen locked.
- Hosting: friends without the song hear what this iPhone plays. Each song gets an audio tap (MTAudioProcessingTap);
  the sound goes out in 10 ms pieces at 48 kHz stereo, never the microphone. On the Friends screen: "Live sound" switch.
  During a crossfade the new song takes over at the handover (no fade for friends).
- One device hosts a session (same rule as the computer): another device shows "Host from here".
- Testing against staging: in `project.yml` set `BrewServer: https://cukees-staging.saltysimonx.workers.dev`, build,
  test, and set it back to `https://cukees.com` before a real release.

**Compiles (18 December 2026).** Branch `claude/build27-live-sound` of cukeees/Brew-IOS (made from
`brew-6.3-wifi-transfer`), GitHub workflow "Brew iPhone preview": Release and Debug build for the simulator and the
sample-library launch pass (run 50190259907). One fix was needed (the audio tap's creation type). Nothing was pushed to
`main`, no TestFlight upload. Not yet run on a real iPhone: sound itself is untested. Things to watch:
1. On a real iPhone: does a friend's live sound play, also with the screen locked; does hosting send sound.
2. Sound quality when hosting: WebRTC may still apply voice processing (noise removal, loudness) to what is sent; the
   code asks it not to (`LiveRTC.music`). If music sounds squashed or quiet, say so.
3. App Store export compliance: the app now contains WebRTC's own encryption (DTLS-SRTP). `ITSAppUsesNonExemptEncryption`
   is still `false`; check this in App Store Connect when submitting.

