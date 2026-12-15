# Brew iPhone 0.9.0 · Last.fm, Charts, Discord

Built on 0.8.0 (15 December 2026). No website change is needed: this uses what cukees.com 5.0.1 already has.

## What's new

- **Last.fm, always on (owner account).** "Now playing" when a song starts, a scrobble after half the song or 4 minutes. It goes through cukees.com, which keeps the Last.fm login your PC handed over, so nothing to set up on the phone. Offline scrobbles wait (up to 500) and are sent later. Songs marked "Don't scrobble" on the PC stay off Last.fm.
- **Charts** (Library → Charts): top 10 songs with play bars, top artists, top albums, plays, hours listened, different songs and top artist, for Last 7 days, Last 30 days, This year and All time. The same numbers as desktop Charts. Tap a song to play the top 10, an artist or album to open it.
- **The phone reports what's playing to cukees.com.** The listening room, the live page and Brew for Windows now see your phone's song.
- **Discord Rich Presence from the iPhone, no PC needed** (Settings → Discord → Connect Discord): "Listening to Brew" with the song, artist, cover, time bar and a "listen along on cukees.com" button. Pausing clears it. Switches for the whole thing, the cover and the button. Songs marked "Hide cover on Discord" never show their cover. The Discord sign-in stays in this iPhone's Keychain.

## Also new in 0.9.0

- **Practice loop**: in Lyrics, press and hold a line → *Practice this line* (or *…and the next*). A banner shows 0.5× / 0.75× / 1× and Stop. The looped lines get a pink mark.
- **Backing vocals** are smaller and softer than the main line.
- **Nightstand**: the clock button in the player. Big time, date, song and the line being sung; the screen stays on and dims after 45 s. Tap to leave.
- **Vinyl cover**: Settings → Appearance → Vinyl cover. The cover becomes a spinning record (only while playing).
- **What's new**: a card once after this update.
- **Handoff**: paused or playing on your PC? Home shows it; *Continue* plays the same song at the same spot with what the PC had coming up. Your iPhone also tells cukees.com what it plays next, so the PC can continue from the phone too.
- **Search forgives typos** and finds songs when the words are spread over title and artist ("wrld lucid").
- **Albums → Oldest first** in the album order menu.

## One-time Discord setup (about 10 minutes)

Without these steps Brew still builds and works; Settings just says Discord isn't in this build.

1. Open https://discord.com/developers/applications and choose the Brew application (the same Application ID Brew for Windows uses).
2. Left menu → **Discord Social SDK** → **Getting Started**. Fill in the short form to turn the Social SDK on.
3. Left menu → **OAuth2**. Under **Redirects** add `discord-YOUR_APP_ID:/authorize/callback` (your number in place of YOUR_APP_ID). Turn on **Public Client**. Save.
4. **Discord Social SDK → Downloads**: download the iOS / Apple package (a .zip). Don't unzip it.
5. GitHub → your **Brew-IOS** repo → **Releases** → **Draft a new release** → tag `discord-sdk` (type it and choose "Create new tag") → title "Discord SDK" → drag the .zip into the attachments box → **Publish release**. The repo is private, so the release is too.
6. In the repo, open **DISCORD_APP_ID.txt** → pencil → put your Application ID on the last line → Commit.

The workflows download the SDK from that release on every run (`discord_sdk.py`). Nothing big is committed to the repo.

## Build for yourself without Apple review

The build Apple is reviewing stays as it is. New builds only reach testers you add them to:

1. Upload this folder's contents to the root of Brew-IOS (keep `.github`). Commit.
2. Actions → **Brew iPhone preview** → Run. Green = it compiles. If it's red, send the log.
3. Actions → **Brew TestFlight** → Run.
4. App Store Connect → TestFlight → the new build → add it to your **internal** group only. Internal testing needs no Apple review. Don't add it to the external group (Brew Beta 99) until you're ready; that's what sends a build to review.

## Check on the phone

- Play a song for half its length: it shows up on last.fm/user/<you>, and "now playing" appears when it starts.
- Library → Charts: switch the four ranges; the bars grow. Tap a top artist.
- Lyrics: hold a line → Practice this line; it loops. Try 0.75×, then Stop.
- Player → clock button: the nightstand. Settings → Vinyl cover: the record spins.
- Pause a song on cukees.com on your PC, open Brew on the phone: Home offers to continue it.
- Search "juise" or "lucid dremas".
- Settings → Discord → Connect Discord → approve in Discord → back in Brew it says Connected. Play a song; check your profile from another device (with the cover and the button). Pause: the status disappears. Lock the phone while playing: it stays.
- With Brew for Windows open and "Also show my other devices" on, your PC shows your phone's song too. Turn that off if Discord shows the song twice.

## Not verified here

No Xcode build, simulator run or real Discord sign-in was possible in this environment. The Swift was parsed for syntax, the search logic was checked with a port of the same code, and the Discord bridge (BrewDiscord.mm) was type-checked against the documented SDK calls. Tests/ListeningTests.swift now also checks charts and search (it runs at the start of both workflows). The GitHub preview run is the first real compile.
