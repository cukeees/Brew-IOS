> Release update, 15 December 2026. See EXTERNAL-TESTFLIGHT.md first. This copy now exports for external and internal testing. Older release instructions below describe the previous build.

# Brew for iPhone 0.7.1

Read this before you build. Part 4 is the only part where you have to do something on the Apple site, and it's only needed for the Home Screen widgets.

---

## 0. What's new in 0.7.1

- **Versions are grouped, like on the web.**
  - "Burner (v1.2)" and "Burner [Sonic Master]" are one row with a pink **2 VERSIONS ⌄** pill. Tap the pill to open them, and tap a version to play it.
  - The **MAIN** one plays when you tap the song: the most played version, unless you choose one with ⋯ → **Make this the main version**.
  - Version tags like "(v1.2)" are shown softer in titles.
  - Play and Shuffle on a page play each song once.
  - To turn it off: Settings → **Group versions**.
- **Artist pages show albums first** (newest first), then **Popular**: the top 10 songs by your plays, with **Show all**. At the bottom, **Appears on** lists other artists' albums they're on. Back from an album goes back to the artist.
- **The cover and video melt into the background.**
  - In the full-screen player, the cover and the music video no longer sit in a box. Their edges fade out softly, into a glow of the cover's own colours.
  - The video runs edge to edge.
- **The seek bar follows your finger.**
  - No notches and no snapping back after you let go.
  - Grab the dot to drag it from where it is, or touch anywhere on the bar to jump there.
  - The bar gets thicker while you hold it, and the right side shows the time left.
- **Calmer cover.**
  - The bass pulse on the cover is gone (it made it twitch).
  - The tilt is much smoother and smaller, and can be turned off: Settings → Sounds & motion → **Tilt the cover**.
  - The falling sky eases its speed with the bass instead of jerking.
- **Removed: the drop predictor.** There are no more drop bursts, cover punches or drop knocks. **Feel the beat** (taps on the kick drum) stays.

The sections below are from 0.7.0. Anything about "the drop" there no longer applies.


## 1. What's new in 0.7.0

### Fixes you asked for
- **Scrolling reacts right away.** Before, every song row had a "swipe" gesture that competed with the scroll. Now (iOS 18) a small iPhone-native swipe detector sits on each row. It gives up the moment your finger moves up or down, so the list scrolls instantly. iOS 17 keeps the old way.
- **Swiping no longer plays the song.** A swipe cancels the tap. To be safe, a tap within half a second after a swipe is also ignored.
- **Tap the song title** in the full-screen player to open its album. **Tap the artist name** to open the artist page.
- **Lock Screen lyrics work properly now** (see part 2).
- **Artist pictures from the website show up.** The iPhone now reads the artist photos and album covers you chose on cukees.com.
- **Features are split.** "slayr, lucy bedroque" is now two artists: the song shows up on both artist pages. Commas, semicolons, "feat.", "ft.", "&", "x", "with" and "/" all split. "Them & I" stays one artist.

### New
- **Offline downloads.**
  - Tap ⬇︎ on any album, playlist or artist page, or choose **Download** in a song's ⋯ menu.
  - Each download saves the song, its cover, its timed lyrics and its bass map, so it plays, shows lyrics and reacts to the beat with no internet.
  - Library → **Downloads** lists them.
  - Settings → Downloads has three options: **Wi-Fi only**, **Download all liked songs** and **Remove all**.
  - Without internet, Brew opens your library from last time and shows a "You're offline" card with a Play button.
  - Songs you play offline are counted later, when you're back online.
- **Home Screen widgets** (after part 4):
  - **Now brewing** (small or medium): the cover, the song, and buttons for play/pause and next. The buttons work without opening Brew.
  - **Recently played** (medium or large): your last songs. Tap one to play it.
- **Real haptics** (see part 3).
- **Feel the drop.** When a song drops:
  - the phone knocks
  - the cover punches out
  - a flash, rings and a cookie burst fly across the screen in the song's aura colour
  - the falling snow and cookies speed up with the bass

  This needs songs that have a bass map from Brew on your PC.
- **The cover breathes with the bass** and **tilts when you tilt the phone**, with a soft shine sliding across it.
- **Skipping slides.** Next slides in from the right, previous from the left.
- **New app icon: the music bear** 🐻🎧, with its own dark-mode and tinted versions (iOS 18).

---

## 2. Lyrics on the Lock Screen: what changed

0.6 used a "Live Activity" (the card under the clock). It froze on one line because iOS doesn't let a music app update that card while it plays in the background. That's an Apple rule, not a bug in Brew.

0.7 uses the **Now Playing** card instead, which iOS *does* let a music app update. While a line is sung:
- the line is shown big, as the title
- "song · artist" is shown under it

It works on the Lock Screen, in Control Center, on the Dynamic Island, in the car and on an Apple Watch.

To turn it off: Settings → **Lyrics on the Lock Screen**. Any old frozen 0.6 card is removed when Brew opens.

---

## 3. What "real haptics" are

Haptics are the little taps you *feel* from the iPhone's vibration motor (Apple calls it the Taptic Engine). It's the same feeling as the click when you flick a timer wheel or long-press an icon. It isn't a buzz; it's short, sharp taps of different strengths.

Brew now uses them for:
- **Play/pause, next, previous:** light taps.
- **Scrubbing the seek bar:** tiny ticks.
- **Swiping a row past the line:** a click.
- **Downloads finished, refresh done:** a "success" pattern.
- **Feel the beat:** a knock on every kick drum while the full-screen player is open. Stronger bass gives a stronger knock.

They only play while Brew is on screen. To turn them off, use Settings → Sounds & motion → **Haptics** and **Feel the beat**. If your iPhone has "System Haptics" off in iOS Settings, iOS mutes them too.

---

## 4. One-time Apple setup for the widgets (App Group)

The app and its widgets share a little folder (an "App Group") so the widgets can show what's playing. Apple has to know about that folder.

**If you skip this, the build still works.** The widgets just say "Open Brew", and the GitHub log shows a yellow warning that points here.

On a computer, go to developer.apple.com → **Account** → **Certificates, IDs & Profiles**.

### 4.1 Make the App Group
1. Click **Identifiers**, then the blue **+**.
2. Pick **App Groups** and click **Continue**.
3. Description: `Brew`. Identifier: `group.com.cukees.brew`. Check that it starts with **group.com**, not "group.om".
4. Click **Continue**, then **Register**.

### 4.2 Turn it on for the app
1. In **Identifiers**, use the dropdown at the top right. Choose **App IDs** if you only see groups.
2. Click **com.cukees.brew**.
3. Scroll to **App Groups**, tick it, and click **Configure** (or **Edit**).
4. Tick `group.com.cukees.brew`, then click **Continue** and **Save**.
5. If it warns that profiles will need to be regenerated, click **Confirm**.
6. Do steps 2–5 again for **com.cukees.brew.widgets**.

### 4.3 Make both profiles again
After step 4.2, your two old profiles are out of date.
1. Click **Profiles**.
2. Click the Brew App Store profile, then **Edit**, then **Save**, then **Download**.
3. Do the same for the widgets profile.

If **Edit** isn't there, make a new **App Store Connect** profile for that App ID, with the same certificate as before.

### 4.4 Put them in GitHub
1. In PowerShell, run this once for each profile. Change the file name each time:
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Downloads\FILE.mobileprovision")) | Set-Clipboard
   ```
2. Go to GitHub → Brew-IOS → **Settings** → **Secrets and variables** → **Actions**.
3. Edit **BUILD_PROVISION_PROFILE_BASE64** and paste the Brew profile.
4. Edit **WIDGET_PROFILE_BASE64** and paste the widgets profile.

### 4.5 Build
Go to **Actions** → **TestFlight** → **Run workflow**, with the widgets box ticked.

In the log, the "prepare" step should **not** show the yellow App Group warning.

### 4.6 Add the widgets on the phone
1. Long-press the Home Screen and tap **Edit** → **Add Widget**.
2. Search for **Brew**.
3. Pick **Now brewing** or **Recently played**.

---

## 5. Giving Brew to friends, and keeping it forever

### Can I use TestFlight forever?
Yes, with two conditions:
1. **Each TestFlight build lasts 90 days.** Then it stops opening. Any new build you upload starts a new 90 days, and TestFlight updates your phone to it. So you need a new build at least every three months.
2. **Your Apple Developer membership must stay paid** (yearly). If it lapses, TestFlight stops.

**An automatic build every two months** can make this hands-free: GitHub would build and upload by itself, so it never expires. It is **not added yet**. It changes the TestFlight workflow, so it waits for your OK.

### Friends: the easy way (internal testers, no Apple review)
Up to 100 people. They must be added to your App Store Connect team.
1. Go to appstoreconnect.apple.com → **Users and Access** → **+**.
2. Enter their name and email, and give them the smallest role (for example **Customer Support**).
3. They accept the email invite.
4. Go to **Apps** → **Brew** → **TestFlight** → **Internal Testing**, open your group, and **add them as testers**.
5. They install the **TestFlight** app on their iPhone, open your invite and tap **Install**.

Brew's builds are currently "internal only", so this is the way that works today.

### Friends: the bigger way (external testers)
Up to 10,000 people, with an invite link. There's no need to add anyone to your team. But:
- The first build of each version goes through Apple's **Beta App Review** (usually a day or two). Apple needs a demo login.
- Brew would have to be built without "internal testing only". That's a one-line workflow change.
- **Be careful:** Brew streams your music library. If friends sign in and play songs by other artists from your server, that's sharing music you don't own the rights to. Apple can reject it, and it's a copyright risk. The safest setup is for each friend to have **their own account with their own music** (or yours only). That needs accounts on cukees.com first.

### When it's "done": the App Store
The same rules as external testing, but stricter and permanent. You'd need:
- a privacy policy page
- screenshots
- a review

For a personal music streamer, the music-rights question is the big one.

---

## 6. Test checklist

- [ ] Scroll Home, Library and a long album fast. It should move immediately.
- [ ] Swipe a row right: it is queued and **doesn't** play. Swipe a queued row left: it is removed. Then tap a row normally: it plays.
- [ ] Full-screen player: tap the title (the album opens), go back, tap the artist (the artist page opens).
- [ ] Artists: "slayr, lucy bedroque" gives two artist pages with the song on both. Photos you set on the web show.
- [ ] Lock the phone on a timed-lyrics song. The Lock Screen title changes line by line.
- [ ] Download an album and turn on airplane mode. Close and reopen Brew: the offline card shows, and the album plays with lyrics and cover.
- [ ] Back online: the card disappears within about 30 s.
- [ ] Play a song with a bass map and open the player. You feel the kicks. There is no drop burst any more.
- [ ] A song with versions shows **2 VERSIONS ⌄**. Open it, play each version, and use ⋯ → Make this the main version.
- [ ] Open an artist: albums come first, then Popular (10 songs) with Show all. Open an album from there, then Back returns to the artist.
- [ ] Drag the seek bar slowly and fast, then let go. It stays where you let go, with no jump back.
- [ ] Full-screen player: the cover and a music video have soft edges and no box.
- [ ] Tilt the phone with the player open. The cover leans and shines.
- [ ] Skip forward and back. The cover slides from the matching side.
- [ ] Settings → Haptics off: no taps anywhere.
- [ ] After part 4: add both widgets. Play/pause and next work from the widget. Tapping a recent song plays it.
- [ ] Turn on Reduce Motion in iOS. There's no tilt, slide, pulse or burst, and everything still works.

---

## 7. Notes for the next AI (or ChatGPT)

### Hard rules
- Don't change the bundle IDs `com.cukees.brew` and `com.cukees.brew.widgets`, or the group `group.com.cukees.brew`.
- No secrets, passwords or `.p8` keys in the repo. The test password lives only in the local mock server.

### Tests and project structure
- `Sources/Library.swift` and `Sources/Listening.swift` must stay **Foundation-only**. The test step compiles them with `swiftc` alone.
- `Shared/` is compiled into **both** targets: `BrewShared.swift` (widget data and the play/next intents) and `BrewLive.swift`. Don't use app-only types there.

### Lock Screen lyrics
- `MPNowPlayingInfo` title = the current line while `lockLyrics` is on (`Player.publish()`).
- The Live Activity code is kept but retired. `LiveLyrics.endAll()` runs at launch.

### Widgets
- The app writes `widget.json` and `covers/*.jpg` into the App Group (`WidgetBridge`).
- The widgets read them (`Widgets/BrewNowWidgets.swift`) and reload via `WidgetCenter`.
- Buttons are `AudioPlaybackIntent`s that iOS runs in the app process. `BrewRemote.handler` is set by `Player`.
- `prepare_release.py` removes the `entitlements:` blocks from `project.yml` when a profile lacks the App Group, so builds never fail because of it.

### Downloads
- Saved in Application Support/Brew Downloads (excluded from backup), with `index.json`.
- `Player.fill()` prefers the local file. `Cover.url`, `LockArt`, lyrics and bass all check local copies first.
- `library.json` is the offline library.

### Artists
- `Song.all()` splits the names. `Song.key()` = the web's `norm()`.
- Pictures come from `/api/library?view=phone` → `artists: [[key,{avatarId}]]`. Albums use the key `album:<norm album>|<norm lead artist>`.

### Beat
- `/api/bass/<id>` → `{d: base64}`, 20 values per second. It is used only by Feel the beat haptics and the sky speed.
- The drop predictor was removed in 0.7.1 at Simo's request. Don't add it back.

### Versions (0.7.1)
- `Song.versionKey` = `key(baseTitle(title)) + "|" + key(leadArtist)`, which is the web's `groupKey`.
- `Catalog.grouped()` = the web's `groupList` and `mainOf`.
- The main versions you choose are kept in UserDefaults `brewMainV`. The setting is `brewGroupVersions`.

### Swipe
- On iOS 18: `SidewaysPan`, a `UIPanGestureRecognizer` that fails on vertical movement, through `UIGestureRecognizerRepresentable`.
- On iOS 17: a SwiftUI `DragGesture`.
- `Player.justSwiped` stops the tap.

### Release
- TestFlight internal only (`testFlightInternalTestingOnly`). Builds expire after 90 days.
- A scheduled workflow run was proposed and is awaiting Simo's approval.
- App icon: the music bear (Sources/Assets.xcassets/AppIcon.appiconset, with dark and tinted variants). The SVG source is in Design/icon/.
