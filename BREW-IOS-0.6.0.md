# Brew for iPhone: version 0.6.0

Written 14 Dec 2026. This file explains:
- everything that changed since 0.5.0
- how to install it
- how to turn on **lyrics on the Lock Screen**, with every Apple step
- what to test on your phone

It also explains how the code works, for any AI that helps you next.

> **Important:** iPhone apps can only be built on a Mac, and no Mac was available here. I checked every change by hand against the code that was already there. To be safe, the first step is always the **Brew iPhone preview** on GitHub, which builds the app before anything goes to Apple. If it shows a red ❌, copy the error text and send it to me.

---

## 1. What's new

### Fixed
| What you saw | What was wrong | Now |
|---|---|---|
| The next song started before the old one ended, and it stuttered | A crossfade was switched on by default (2 s). Two songs downloaded and played at once. | Crossfade is **Off** for everyone. Songs follow each other with no gap and no overlap. If you turn crossfade on again (Settings → Sounds & motion), the next song only starts fading in once it has loaded enough. If it isn't ready, the switch happens normally. |
| Pull to refresh showed a "cancelled" error | Letting go of the pull cancelled the download, and the app showed that as an error | The refresh always finishes, and a cancelled request is never shown as an error |
| Track numbers sat above the song titles in albums | A layout mistake | Track numbers removed |
| The falling cookies, notes and snow stood still | The sky's clock ran, but the drawing never got told to repaint | The sky now runs on a real animation clock. In Low Power Mode it keeps moving, just a little less smoothly. |

### New
- **Lyrics on the Lock Screen and in the Dynamic Island:**
  - The line being sung shows in big letters, with the next line greyed out underneath.
  - A pink progress bar moves on its own, and each new line slides in from below.
  - The card shows the song title and artist, plus a waveform or pause icon.
  - Tapping it opens Brew's lyrics.
  - Setup in **section 3**.
- **Song aura:** the background takes the playing cover's colour, and what falls matches it.

  | Cover colour | What falls |
  |---|---|
  | Red or pink | Hearts |
  | Orange or yellow | Stars |
  | Green | Petals |
  | Cyan | Snow |
  | Blue | Bubbles that float **up** |
  | Purple | Stars |
  | Grey or brown | Music notes |

  Each album drifts at its own speed. The Now Playing screen glows in the same colour. Switch it off in Settings → Sounds & motion → **Song aura**.
- **Swipe right on any song to add it to the queue:**
  - A pink "Queue" pill slides out from under the song.
  - Past a certain point it turns solid and the phone gives a little tap.
  - When you let go, "Added to queue" pops up.
- **In the queue, swipe an upcoming song left to remove it.** There's also a **Clear** button next to "Up next".
- **Pick up where you left off:** close Brew and open it again, and your queue, the song and the exact position come back, paused. Press play to continue.
- **Sleep timer → "End of this song":** Brew pauses when the current song finishes.
- **The playing song is only highlighted in the list it's playing from:** a playlist, but not also its album or "New in Brew".
- **Wrapped redesign:**
  - a big "X hours" headline on a plum and caramel glow
  - Song of the year with a big cover
  - top 5 songs and top 5 artists with pink numbers
  - a pink "Mostly a night listener · X%" card
  - your busiest hour
  - month-by-month or day-by-day bars that grow in
  - pink sliding buttons to switch between the year and the months
  - a cleaner picture to share
- **A light tap on the phone** when you press play or pause.

---

## 2. Install 0.6.0

1. Unzip **Brew-iOS-0.6.0.zip** somewhere, for example on your Desktop.
2. Open **GitHub Desktop** → select **Brew-IOS** → *Repository → Show in Explorer*.
3. Copy **everything** from the unzipped folder into that repository folder, and choose **Replace** when asked. Check that these all arrived:
   - **Shared** is a new folder, next to Sources and Widgets.
   - **Sources\LiveLyrics.swift** is new.
   - **Widgets\BrewLyricsLive.swift** is new.
   - **.github\workflows** still has ios.yml and testflight.yml.
4. In GitHub Desktop, write the summary "Brew 0.6.0" → **Commit to main** → **Push origin**.
5. On github.com, open your repository → **Actions** → **Brew iPhone preview** → **Run workflow**.
   - **Wait** for a green ✅ (about 10–20 minutes).
   - Open the run → **Artifacts** → **Brew-preview** to look at the screenshots and Motion.mp4.
   - **Red ❌?** Click the failed step, copy the red text and send it to me. Don't upload anything to Apple yet.
6. Only after the green ✅:
   - **With** Lock Screen lyrics: do **section 3** first.
   - **Without** them for now: run **Actions → Brew TestFlight → Run workflow → main → macos-15**, and leave "Include Brew widgets" **unchecked**.
7. After Apple has processed the build (App Store Connect → Brew Music Player → TestFlight), add it to your tester group like before. Then open **TestFlight** on your iPhone → Brew → **Update**.

---

## 3. Lyrics on the Lock Screen: one-time setup with Apple (about 15 minutes)

**Why this is needed:** iPhone only shows things on the Lock Screen from a small add-on that comes with the app, called a *widget extension*. Brew already has one (the Brew Home Screen widgets). Apple needs to know about it once: it gets its own ID and its own signing file (a "profile"). Nothing to pay, no new Apple review.

You only do steps 3.1–3.4 **once**. After that, every build just needs the checkbox in step 3.5.

### 3.1 Register the widget ID
1. Go to **https://developer.apple.com/account/resources/identifiers/list** and sign in.
2. Click the blue **+** next to "Identifiers".
3. Choose **App IDs** → Continue → choose **App** → Continue.
4. Fill in:
   - **Description:** `Brew Widgets`
   - **Bundle ID:** choose **Explicit** and type exactly `com.cukees.brew.widgets`
5. Don't tick anything in the long list of capabilities.
6. Click **Continue** → **Register**.

*(If Apple says the ID already exists, you did this before. Just go on to 3.2.)*

### 3.2 Make the signing file (profile) for it
1. Go to **https://developer.apple.com/account/resources/profiles/list**.
2. Click the blue **+**.
3. Under **Distribution**, choose **App Store Connect** → Continue.
4. **App ID:** pick `Brew Widgets (com.cukees.brew.widgets)` → Continue.
5. **Certificate:** pick the **same Apple Distribution certificate** that your main Brew profile uses → Continue.
   - If there are several, pick the one with the latest date.
   - The build checks that both profiles use the same certificate and tells you if they don't.
6. **Name:** `Brew Widgets` → **Generate** → **Download**.
7. Rename the downloaded file to **`BrewWidgets.mobileprovision`** and put it in your **BrewSigning** folder (the one in your user folder, next to your other Brew signing files).

### 3.3 Copy it as text
1. Open **Windows PowerShell** (Start menu → type "PowerShell" → Enter).
2. Paste this block and press **Enter**:

```powershell
& {
    $ErrorActionPreference = "Stop"
    $file = Join-Path $env:USERPROFILE "BrewSigning\BrewWidgets.mobileprovision"
    $bytes = [System.IO.File]::ReadAllBytes($file)
    [Convert]::ToBase64String($bytes) | Set-Clipboard
}
```

3. Nothing appears, and that's normal. The long text is now on your clipboard.
   - **If it shows a red error:** the file isn't at `C:\Users\<you>\BrewSigning\BrewWidgets.mobileprovision`. Check the name and folder.

### 3.4 Give it to GitHub (as a secret)
1. On github.com, open your **Brew-IOS** repository → **Settings** (the tab at the top).
2. On the left: **Secrets and variables** → **Actions**.
3. Click **New repository secret**.
4. **Name:** `WIDGET_PROFILE_BASE64`
5. **Secret:** press **Ctrl+V** to paste.
6. Click **Add secret**.
7. Leave your other six secrets alone.

### 3.5 Build with the widgets included
1. On github.com → **Actions** → **Brew TestFlight** → **Run workflow**.
2. Branch **main**, Mac **macos-15**, and **tick "Include Brew widgets"** ✅.
3. Click **Run workflow** and wait for the green ✅.
4. Then update the app in TestFlight like in section 2, step 7.

*(Always tick "Include Brew widgets" from now on. Without it, the Lock Screen lyrics and the Home Screen widgets are left out of that build.)*

### 3.6 On the iPhone
1. Open **Settings** → scroll down to **Brew** → make sure **Live Activities** is **on**. It's on by default.
2. Open **Settings → Face ID & Passcode** → scroll to "Allow Access When Locked" → make sure **Live Activities** is **on**. It's on by default.
3. Open **Brew** → Settings → **Lock Screen** → "Lyrics on the Lock Screen" should be on.
4. Play a song **that has synced lyrics** while Brew is open, then lock the phone. 🎉

**Good to know:**
- **Start a song with Brew open once.** Apple only lets an app *start* a Lock Screen card while it's on screen. After that, the card follows every next song by itself, even with the phone locked.
- **Swiped the card away?** It comes back the next time you play something with Brew open.
- **Songs without synced lyrics** show "♪" with the title and the moving bar.
- **The Lock Screen shows whole lines, not word by word.** iPhone doesn't allow word-by-word animation there, so the new line slides in exactly when it starts. The full karaoke effect stays inside the app.
- **Close Brew from the app switcher** and the card switches to "paused" after a while, then disappears.

---

## 4. Test checklist on the phone

Tick these off after updating:

- [ ] A full album plays with no gap and no overlap between songs.
- [ ] Pull down on Home to refresh: no "cancelled" message.
- [ ] Swipe a song right in an album, playlist, search or Songs list: it's added to the queue, and the note pops up.
- [ ] Scrolling up and down through long lists still works normally. Swiping only starts on clearly sideways moves.
- [ ] The queue: swipe an upcoming song left to remove it, and Clear empties "Up next".
- [ ] Album pages: no track numbers.
- [ ] Play from a playlist: the song is highlighted there, but not on its album page.
- [ ] Cookies and snow fall on Home. They change colour and shape with the cover, for example hearts on a pink cover and bubbles rising on a blue one.
- [ ] The Now Playing screen glows in the cover's colour.
- [ ] Close Brew completely, then open it again: the last song is in the mini player, paused at the same spot. Press play and it continues from there.
- [ ] Moon → "End of this song": it pauses when the song ends.
- [ ] Wrapped (Home banner, or Settings → "Your month & year in Brew"): switch between the year and the months, play top songs, share.
- [ ] Lock Screen lyrics (section 3): lines change in time, pause and play update, and tapping the card opens the lyrics.

---

## 5. For the next AI: how it's built

**Project basics:**
- SwiftUI, iOS 17+, XcodeGen (`project.yml`), built on GitHub's macOS runners. There's no Mac locally, so the **preview workflow is the compile check**.
- Targets:
  - **Brew** (`com.cukees.brew`): sources `Sources` and `Shared`.
  - **BrewWidgets** (`com.cukees.brew.widgets`): sources `Widgets`, `Shared` and `brew-cup.png`.
- `prepare_release.py` cuts everything from `    dependencies:` to `\nschemes:` when widgets are not included. Keep that layout in `project.yml`.
- The test step compiles **only** `Library.swift` + `Listening.swift` + `Tests/ListeningTests.swift`. Keep those two files free of SwiftUI and UIKit.

**What's where (0.5.1 / 0.6.0):**
- **Crossfade** (`Player.crossfade`, key `brewCrossfade`, default 0):
  - `prepareBlend()` makes a second muted player ≤ 20 s before the end.
  - It starts that player only when it's `readyToPlay` and `isPlaybackLikelyToKeepUp`.
  - Off means the normal AVQueuePlayer handover (no gap).
- **Refresh:**
  - `.refreshable { await Task { await p.refresh() }.value }`, so the refresh can't be cancelled.
  - `refresh()` ignores `CancellationError` and `URLError.cancelled`.
- **Song rows** (`SongRows` in `Design.swift`):
  - `here = current == song && p.source == label` is the highlight.
  - `SwipeToQueue` (right, 76 pt) calls `p.append` + `p.note("Added to queue")`.
  - `Player.notice` drives the cream toast in `Shelf`.
- **Queue** (`PlayerDetails.swift`):
  - `SwipeToRemove` (left, 86 pt) calls `editUpcoming(i, moveTo:nil)`.
  - The Clear button calls `Player.clearUpcoming()`.
- **Sky** (`Atmosphere.swift`):
  - `TimelineView(.animation)` drives the `Canvas` (30 fps, or 15 in Low Power Mode, paused for Reduce Motion or when the app is in the background).
  - The drift lives in a small class (`SkyClock`), so frames don't re-render SwiftUI.
- **Song aura:**
  - `SongAura.from(image,id:)` averages an 8×8 copy of the lock-screen cover, weighted by saturation, then picks `kind` by hue and brightens the colour.
  - It's stored in `Player.aura` (set in `current.didSet` when the cover loads; id = cover key).
  - It's used by `BrewSky` (wash, particle shape and colour, pace, rising bubbles) and the Now Playing background.
  - Setting `songAura`.
- **Wrapped** (`Recap.swift` + `RecapData` in `Listening.swift`):
  - New fields: `artists`, `mood`/`moodShare` (morning 5–11, afternoon 12–16, evening 17–21, night), and `buckets` (per month or per day).
  - The share poster is rendered with `ImageRenderer` and has no network images.
- **Resume:**
  - `Player.saveSession()` runs when the app leaves the foreground (`Root`). It saves up to 500 ids around the current one, the song, the time, the source and the account in `brewSession`.
  - `restoreSession()` runs after a successful `refresh()` when nothing is loaded.
  - `startFromSaved()` sets `jump` to seek after the item loads.
- **Sleep after this song:**
  - `sleepAtEnd()` sets `actionAtItemEnd = .pause`.
  - The end-of-item observer then advances to the next item, paused.
  - `sleepTimer(nil)` clears it.
  - Crossfade is skipped while it's set.
- **Lock Screen lyrics:**
  - The shared file is `Shared/BrewLive.swift` (`BrewLyricsAttributes.ContentState`: title, artist, line, next, playing, elapsed, duration, stamp).
  - **App side:** `Sources/LiveLyrics.swift` plus `Player.loadLiveLyrics` / `liveUpdate`.
    - The timed lines are fetched once per song from `/api/lyrics/<id>`.
    - `liveUpdate()` runs from `tick()` (every 0.1 s of playback, also in the background) with a 0.15 s lead.
    - It pushes only when the line, next line, title or play state changes, or the clock jumps more than 2 s.
    - Updates go out in order through a task chain.
    - The card is started only when the app is active (Apple rule).
    - Leftover cards from earlier runs are ended once.
    - The stale date is the rest of the song + 90 s (or 20 min while paused).
  - **Widget side:** `Widgets/BrewLyricsLive.swift`.
    - It has the Lock Screen view, the Dynamic Island, and `@main BrewWidgetBundle` (the Home Screen widget + the Live Activity).
    - `ProgressView(timerInterval:)` animates the bar with no updates.
  - Info.plist has `NSSupportsLiveActivities: true` (in `project.yml`). No push notifications, no extra capability.
  - Setting `lockLyrics`.

**Settings keys added:** `brewCrossfade`, `songAura`, `lockLyrics`, `brewSession`.

---

## 6. More ideas for later (just tell me the numbers)

1. **Offline downloads:** save liked songs or playlists to the phone for the plane or subway.
2. **Drop effect from the web:** the pink flash and cookie burst at the big moment of a song.
3. **Up next peek:** a tiny "next: …" line under the Now Playing controls.
4. **Shake to shuffle:** shake the phone and the bear picks a song.
5. **Lyric cards:** long-press a lyric line to get a pretty picture to share, with the cover colour and Brew style.
6. **Listening streak:** "🔥 12 days" on Home, with stickers like on the web.
7. **Bear on the Lock Screen:** the music bear dancing next to the lyrics in the Dynamic Island.
8. **CarPlay:** Brew in the car, with your playlists and likes.
9. **Siri and Shortcuts:** "Hey Siri, play my liked songs in Brew."
10. **Home Screen widget with the current song:** cover, title and a play button.
