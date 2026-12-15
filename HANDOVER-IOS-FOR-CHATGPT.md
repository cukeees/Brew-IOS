> Release update, 15 December 2026. See EXTERNAL-TESTFLIGHT.md first. This copy now exports for external and internal testing. Older release instructions below describe the previous build.

# Brew for iPhone: handover for ChatGPT

**State:** Brew-IOS **0.7.1**. Claude made versions 0.5.1 → 0.7.1, starting from the 0.5.0 that ChatGPT built.

**Files that come with this handover:**
- `Brew-iOS-0.7.1-changed-files.zip`: only the files changed or added since 0.5.0, in their real folders.
- `Brew-iOS-0.7.1.zip`: the whole project, if you'd rather start from that.

**⚠️ Not compiled yet.** Claude's workspace had no Swift compiler, so **0.7.0 and 0.7.1 have not been compiled**. Brackets were checked and the code was reviewed by hand. Your **first job** is to run **Actions → Brew iPhone preview** and fix any compile errors before anything else.

---

## 1. Who you're working with

- **Simo** ("cookie", handle cukees/cukeees). He is not a programmer.
- **How he wants answers:** short, bottom line first, plain words and click-by-click steps. Check screenshots before saying something visual is done.
- **Ideas:** he welcomes new ones, but he decides what gets built. Don't push big changes without asking.
- **His setup:** Windows PC only, no Mac. iPhone builds run on **GitHub Actions** (macOS runners) and ship through **TestFlight** (internal testing).
- **Copying files:** he copies files over his Brew-IOS repo himself, so give him zips with the real folder layout.

---

## 2. Hard rules (never break these)

1. Never damage his music files or JSON lyric files.
2. Desktop Brew: never change its `file://` origin or browser profile folder, because his whole library lives in that IndexedDB.
3. Cloudflare (cukees.com):
   - Never change the `SECRET`.
   - Never rename the bindings `BUCKET` (R2 *brew-music*) or `DB` (D1 *brew-db*).
   - Don't change R2 key formats.
   - Never drop columns; only add them through the `MIGRATIONS` array.
4. No secrets in files or chat: no passwords, tokens, `.p8`/`.p12` files, provisioning profiles or BrewSigning files in the repo.
5. No Discord self-bot / user-token features. Ever.
6. Uploads are never served or accepted as HTML, SVG or JS.
7. Desktop Brew must keep working (`WEB === false` paths).
8. Free Cloudflare plan: 10 ms CPU per request, and the worker must stay under 3 MB gzipped.
9. Never delete his music or other people's things without asking.
10. His home address must never appear on the website or in any file.

**iPhone-specific rules:**
- Never change the bundle IDs `com.cukees.brew` and `com.cukees.brew.widgets`, or the App Group `group.com.cukees.brew`.
- `Sources/Library.swift` and `Sources/Listening.swift` must stay **Foundation-only**. The workflow's test step compiles them alone with `swiftc`, together with `Tests/ListeningTests.swift`.
- `Shared/` is compiled into **both** the app and the widget extension, so no app-only types may go there.
- **The "drop predictor" was removed at Simo's request in 0.7.1.** Don't bring it back: no drop bursts, punches or drop haptics.

---

## 3. Project layout and build

- **Project:** XcodeGen `project.yml`, SwiftUI, iOS 17+, `MARKETING_VERSION` "0.7.1".
- **Targets:**
  - **Brew** (`com.cukees.brew`): sources `Sources`, `Shared`.
  - **BrewWidgets** (`com.cukees.brew.widgets`): sources `Widgets`, `Shared` and `Sources/Design/brew-cup.png`.
  - Both have an `entitlements:` block with the App Group `group.com.cukees.brew` (generated into `Generated/*.entitlements`).
- **`.github/workflows/ios.yml`, "Brew iPhone preview":** builds for the simulator, runs the tests and makes screenshots (the Brew-preview artifact). Always run this first.
- **`.github/workflows/testflight.yml`:**
  - Builds and uploads to TestFlight. Inputs: a widgets checkbox and the runner.
  - Uses Xcode 26.3, `MARKETING_VERSION=1.0` and build number `$(date +%s)`. Export is internal testing only.
  - Secrets: `BUILD_CERTIFICATE_BASE64`, `P12_PASSWORD`, `BUILD_PROVISION_PROFILE_BASE64`, `WIDGET_PROFILE_BASE64`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY`.
- **`prepare_release.py`** checks the provisioning profiles:
  - It checks the app IDs, beta-reports-active, the team and the certificate.
  - When widgets are off, it removes the widget target from `project.yml`.
  - When a profile lacks the App Group, it **strips that target's `entitlements:` block** and prints a `::warning::` pointing to BREW-IOS-0.7.1.md part 4, so the build never fails because of it.
- **History:** the widgets App ID was once typo'd as `om.cukees.brew.widgets`. Simo fixed it with a new profile, `Brew_Widgets_2.mobileprovision`.

---

## 4. What changed (0.5.1 → 0.7.1)

### 0.5.1
- **Crossfade:** Off by default (key `brewCrossfade`). With crossfade on, the next song only starts when it's buffered (`prepareBlend`), so there's no overlap stutter.
- **Pull to refresh:** never shows "cancelled". `CancellationError` and `URLError.cancelled` are ignored.
- **Swipe right to queue:** pill plus a toast (`p.note`).
- **Rows:** the track number above the title was removed. The playing song is only highlighted in the list it plays from (`p.source == label`).
- **Wrapped (`Recap.swift`, `Listening.swift`):** redesigned after the web version.

### 0.6.0
- **Song aura** (`Atmosphere.swift`: `SongAura`): the cover colour drives the background and what falls from the sky (hearts, stars, petals, snow, bubbles, notes).
- **Falling sky fixed:** `TimelineView` plus the `SkyClock` class. Low Power Mode drops it to 15 fps; Reduce Motion pauses it.
- **Session restore** (`brewSession`), a "sleep at end of song" option, and queue swipe-to-remove plus a Clear button.
- **Live Activity lyrics** (`Sources/LiveLyrics.swift`, `Widgets/BrewLyricsLive.swift`, `Shared/BrewLive.swift`). **Retired in 0.7:** iOS forbids updating a Live Activity from an app that is only playing background media. `LiveLyrics.endAll()` runs at launch.

### 0.7.0

**Fixes**
- **Scrolling and swipes:** `SidewaysPan` (a `UIPanGestureRecognizer` subclass) plus `SidewaysSwipe`, a `UIGestureRecognizerRepresentable` (iOS 18+); iOS 17 uses a `DragGesture` fallback.
  - The recognizer fails on vertical movement so scrolling is instant.
  - A swipe cancels the tap. `Player.justSwiped` (0.45 s) also guards row buttons.
  - Generic modifier `SwipeRow`; `SwipeToQueue` wraps it.
- **Lock Screen lyrics:** via `MPNowPlayingInfo`. While a line is sung, the title is the line and the artist is "song · artist" (`Player.liveUpdate` / `publish`, setting `lockLyrics`).
- **Player links:** tapping the title opens the album and tapping the artist opens the artist page (`p.route = "card:<id>"`, handled in `Shelf.handleRoute`).

**Artists**
- **Splitting:** "slayr, lucy bedroque" is two artists. `Song.all()` splits on `, ; feat ft & x with / +`; `Song.oneArtist` keeps "Them & I" together.
- **Keys:** `Song.key()` = the web's `norm()`.
- **Pictures chosen on the web:** `/api/library?view=phone` → `artists: [[key,{avatarId}]]` (`ArtistArt`). Albums use `album:<key album>|<key lead artist>`. The picture is shown through `CollectionCard.face` / `faceSong`.

**Offline downloads** (`Sources/Downloads.swift`)
- Stored in Application Support/Brew Downloads (excluded from backup): audio, `.lyrics.json`, `.bass.json`, covers `.t.jpg`/`.jpg`, and `index.json`.
- `library.json` is the offline library: Brew opens with no internet and shows `OfflineBanner`.
- Plays heard offline are kept under `brewPendingPlays` and sent later.
- Settings: Wi-Fi only (`brewWifiOnly`), Download all liked songs, Remove all. There's a Library → Downloads page.

**Home Screen widgets**
- `Shared/BrewShared.swift`: snapshot JSON in the App Group, plus the `AudioPlaybackIntent`s for play/pause and next. They run in the app process, through `BrewRemote.handler`.
- `Sources/WidgetBridge.swift`: the app writes `widget.json` and covers.
- `Widgets/BrewNowWidgets.swift`: "Now brewing" (small/medium) and "Recently played" (medium/large).
- Deep links: `cukeesbrew://play/<id>`, `cukeesbrew://lyrics`, `cukeesbrew://home`.

**Haptics and motion**
- `Sources/Haptics.swift`: respects `brewHaptics` and only plays while the app is active.
- "Feel the beat" (`brewBeat`): a knock on kick drums while the player is open. It reads `/api/bass/<id>` → `{d: base64}`, 20 values per second.
- `Sources/Motion.swift`: `Tilted` cover with CoreMotion.
- Skip slides by direction (`Player.skipDirection`).

**App icon**
- The "music bear" (a bear with headphones on pink), in `Sources/Assets.xcassets/AppIcon.appiconset` with dark and tinted variants.
- SVG sources are in `Design/icon/`.

### 0.7.1 (the latest round)

**Versions grouped like the web**
- `Song.baseTitle` / `versionLabel` / `versionKey` = the web's `baseTitle` / `versionLabel` / `groupKey`. `Catalog.grouped()` = the web's `groupList` + `mainOf`.
- **Main version:** chosen with "Make this the main version" (stored in UserDefaults `brewMainV`); otherwise most plays, then oldest added.
- **Rows:** `SongRows` shows a "N VERSIONS ⌄" pill, and the opened versions show a version label plus a MAIN badge. Main rows use separate sibling buttons: no nested buttons.
- **Play/Shuffle:** queue one song per group (`p.mains`).
- Setting: `brewGroupVersions`. Titles show "(…)"/"[…]" parts in latte (`SongTitle`).

**Artist page** (`Shelf.detailView`)
- Albums first (lead artist, newest first), then Popular (sorted by plays, `SongRows(limit:10)` with Show all), then "Appears on".
- Back uses `trail`, so album → artist works.

**Full-screen cover and video**
- `SoftEdges` (feathered mask) and `AmbientGlow` (blurred cover behind), both in `Motion.swift`. No hard boxes or square shadows.
- The video runs edge to edge (`BrewMovie(glow:)`).

**Seek bar** (`BrewSeek` in `PlayerDetails.swift`)
- Follows the finger 1:1. Grabbing near the dot drags relative to its position; touching elsewhere jumps. There are no per-step haptic notches.
- `Player.seek` sets `seekTarget` / `seekUntil`, so `tick()` doesn't snap back to the old time while AVPlayer seeks.
- The right label shows the time left.

**Calmer motion**
- The bass pulse on the cover is removed.
- Tilt is smoothed (factor 0.07, with a dead zone) and smaller. Setting: `brewTilt`.
- The sky speed eases toward the bass (`SkyClock.push`).

**Removed**
- The drop predictor: `findDrops`, `dropCount`, `DropBurst`, `BeatPulse`, `Haptics.drop`.

---

## 5. Open items and decisions waiting on Simo

1. **Compile check:** run "Brew iPhone preview" and fix compile errors. Watch for:
   - the `UIGestureRecognizerRepresentable` code
   - `ForEach(Array(...enumerated()), id:\.offset) { i, g in }`
   - `AnyTransition` ternaries
   - the `AudioPlaybackIntent` intents
2. **App Group setup (widgets):** Simo may not have done BREW-IOS-0.7.1.md part 4 yet. The steps are:
   - create `group.com.cukees.brew`
   - enable it on both App IDs
   - regenerate both profiles
   - update both GitHub secrets

   Until then the widgets show "Open Brew".
3. **Automatic TestFlight rebuild every 2 months** (so builds never hit the 90-day expiry): proposed, **not added**. It needs Simo's explicit OK because it changes the release workflow. The planned change:
   - add `schedule: cron '17 3 1 */2 *'`
   - `runs-on: ${{ inputs.runner || 'macos-15' }}`
   - the Xcode step condition `(inputs.runner || 'macos-15') == 'macos-15'`
   - on a schedule, include widgets when `WIDGET_PROFILE_BASE64` exists
4. **Native Windows Brew (idea, not started):** wrap the existing desktop Brew in Tauri (WebView2) and later merge Brew.exe (the Go Discord-presence helper) into it.
   - **Big risk:** desktop Brew's IndexedDB is tied to the browser's `file://` origin. A new app starts empty, so a careful one-time library move is needed, and the browser version must keep working until it's verified.
   - Simo hasn't said yes yet.
5. **Sharing:**
   - **Internal TestFlight testers:** up to 100 people added in App Store Connect → Users and Access. No review.
   - **External testers / App Store:** Beta App Review is needed, plus a one-line workflow change (not internal-only).
   - **Music-rights concern:** don't let friends stream other artists' songs from his server. Safest is each person with their own music.
   - TestFlight works as long as the membership is paid (about 100 a year) and a new build is uploaded within every 90 days.

---

## 6. How to give Simo changes

- Zip only the changed files, in their real folders, without `.git`. Or give the whole project zip.
- Update `README.md` and write a `BREW-IOS-x.y.z.md` with:
  - what changed
  - any steps he must do
  - a test checklist
  - notes for the next AI
- Bump `MARKETING_VERSION` in `project.yml` for both targets.
- Tell him to run **Brew iPhone preview** first and **TestFlight** after.
