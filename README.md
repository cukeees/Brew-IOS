> Start with BREW-0.9.0.md (Last.fm, Charts, Discord), then BREW-0.8.0.md for permissions and rollout. The notes below are historical.

> Release update, 15 December 2026. See EXTERNAL-TESTFLIGHT.md first. This copy now exports for external and internal testing. Older release instructions below describe the previous build.

# Brew Native 0.7.1 · Windows to iPhone

**Start with BREW-IOS-0.7.1.md** (next to this file): what changed, the one-time Apple setup for the Home Screen widgets (part 4), how to give Brew to friends and keep TestFlight running, and a test checklist. BREW-IOS-0.6.0.md covers the earlier versions.

## What's new in 0.7.1

- Song versions are grouped like on the web ("2 VERSIONS ⌄"), with Make this the main version.
- Artist pages: albums first, then Popular (top 10, Show all), then Appears on.
- The full-screen cover and video fade into the background (no boxes); the video runs edge to edge.
- The seek bar follows your finger smoothly and doesn't snap back.
- A calmer cover: no bass pulse, a gentle tilt (can be turned off). The drop predictor is removed.

## What's new in 0.7.0

- Scrolling reacts right away, and swiping a row to queue or remove no longer plays it.
- Tap the title in the player for the album, and the artist for the artist page.
- Lock Screen lyrics now use the Now Playing card (iOS doesn't let music apps update a Live Activity in the background).
- Artist photos and album covers chosen on cukees.com show up, and "A, B" / "A feat. B" make two artists.
- Offline downloads (songs, covers, lyrics, bass maps), an offline mode, and plays counted later.
- Home Screen widgets: Now brewing (play/pause, next) and Recently played.
- New app icon: the music bear.
- Haptics, Feel the beat, a cover that tilts with the phone, and skip slides.

## What's new in 0.6.0

- Lyrics on the Lock Screen and in the Dynamic Island (a Live Activity). Needs a build with Brew widgets: see BREW-IOS-0.6.0.md.
- Song aura: the background takes the playing cover's colour, and what falls matches it (hearts, stars, petals, snow, bubbles, notes). The player glows in the same colour.
- The falling cookies and snow move again (they now run on a real animation clock; Low Power Mode slows them instead of freezing them).
- Pick up where you left off: after closing Brew, the queue, song and position come back (paused).
- Sleep timer: "End of this song".
- Queue: swipe an upcoming song left to remove it, and a Clear button for Up next.
- A light tap when you play or pause.

## What's new in 0.5.1

- Song changes: crossfade is now Off by default (new setting key, so everyone starts at Off). Songs hand over with no gap and no overlap. Turning crossfade on still works, but the next song only starts fading in once it has buffered enough to play smoothly; otherwise it plays normally.
- Pull to refresh no longer shows "cancelled". The refresh runs on its own, and a cancelled request is never shown as an error.
- Swipe any song row to the right to add it to the queue: a pink Queue pill appears, turns solid with a tap past the line, and a little "Added to queue" note pops up.
- Album rows no longer show the track number above the title.
- The playing song is only highlighted in the list it plays from (a playlist, not also its album or New in Brew).
- Wrapped redesigned after the web version: a big hours/minutes hero on a plum-and-caramel glow, Song of the year with a big cover, top songs and top artists with pink ranks and covers, a pink "Mostly a night listener" card, busiest hour, month-by-month (or day-by-day) bars, and a cleaner share picture.

Run Actions → Brew iPhone preview first. It compiles the app and makes screenshots before anything goes to TestFlight.



Copy this complete source update over the existing Brew-IOS project, including Tests and .github. The app still uses com.cukees.brew and the existing cukees.com library. TestFlight uses marketing version 1.0 with a fresh build number for each run.

## What to try first

- Play a word-timed song. The current phrase reads the player clock up to 60 times a second. Check fast syllables, scrubbing and changing playback speed.
- Settings → Sounds & motion → Crossfade defaults to Off (0.5.1). Off keeps the regular queue. At normal speed on tracks over ten seconds and longer than twice the fade, Brew prepares an overlapping stream for the next queued song. This may use extra data. Repeat-one, external playback and slow streams can fall back to normal playback. Try pausing, skipping and locking during a fade.
- Tap the moon for a sleep timer. Tap the bear on Home or Library for a surprise song. Back on rotation surfaces up to 20 likes with no plays logged in the past two weeks.
- Tap the annual banner or Settings → Your month & year in Brew. Check the top five, play up to 25 favorites or share the poster. Logged plays of tracks still in your library count. Minutes use full track lengths and are estimates. A real account is needed.
- Albums default to newest additions. Change the order in Library → Albums. Inside albums, disc and track numbers come first, then titles. Missing track numbers sort last within a disc.
- The calendar follows the web app. December 27 switches to winter, February 1–14 has hearts, late February returns to snow, March brings flowers and June removes the garland. October has Halloween lights and November 16 has birthday bunting.

The two workflows run Tests/ListeningTests.swift on the Mac runner. These tests cover metadata, calendar boundaries and play totals without contacting your account.

## Preview checks for 0.5.0

You can go directly from 0.1 to 0.5.0. The preview runs on GitHub before you upload anything to Apple. Watch Motion.mp4 for the intro, vinyl, selection, particles and playback. Simulator screen recordings may be silent. Video.png uses a synthetic 12-second H.264 clock. The MP4 and WAV fixtures are copied into the simulator project by preview.py only. The app package contains five short generated interface sounds.

Settings → Sounds & motion controls the effects. Type and delete in Search, change tabs, open an album and like a song with playback paused to hear them. The song intro can be skipped by disabling Opening animations. The bear appears in Home and Library. Pull down on the player header to close it.

For actual songs, open Now Playing and tap the film button on a track with a linked Brew video. Playback uses your existing music audio, with the video muted and aligned to its saved offset. This switch persists across tracks. The phone version is preferred when listed. An unsupported or missing file can leave the video unavailable while the audio continues. Streaming video can use mobile data. No upload or transcoding is performed here.

The visualizer and audio analyzer are retired. Their old source files are intentionally replaced with empty stubs so upgrading by copying works. Test a linked video, seek, pause, skip, lock and unlock on the phone before relying on it. The simulator cannot verify background audio or lock-screen controls.

Open Lyrics.png and check that individual words show pink and latte accents, that the active line has room above it and that Timing sits above the scrubber. Check Player.png and Home.png for visible transport and tab icons. The eight preview lines use synthetic timestamps. On your phone, try a song with word timestamps, a line-timed song and plain lyrics. Only word-timed tracks get progressive word highlighting. Reduce Motion uses instant word changes.

## Update

1. In GitHub Desktop select Brew-IOS, branch main, then Repository → Show in Explorer. Keep your existing repository.
2. Extract the ZIP elsewhere. Copy its contents directly into that repository. Merge folders and replace matching project files. Check that .github/workflows contains ios.yml and testflight.yml. The new Widgets folder belongs beside Sources. Never put BrewSigning, your .p8 key or other credentials in this folder.
3. Commit the changes and Push origin. On GitHub open Actions → Brew iPhone preview → Run workflow. The preview tests simulator compilation, including the widget extension, with synthetic songs. Open the Brew-preview artifact and inspect the twelve screenshots and Motion.mp4. A Mac is unnecessary on your end.
4. For the fastest phone update choose Actions → Brew TestFlight → Run workflow → main → macos-15. Leave Include Brew widgets unchecked. This reuses your original six repository secrets and does not bundle the extension. For widgets in the first update, finish the next section before starting this job.
5. After processing in App Store Connect → Brew Music Player → TestFlight, complete any compliance prompt based on the submitted app. The code uses Apple system HTTPS. If your tester group is manual, select the same group that installed your first build, choose Builds → + or Add Builds, select the latest build, enter a short test note and Add. For automatic distribution check the new build is listed.
6. Open TestFlight on the iPhone, select Brew Music Player and tap Update. Keep the previous build installed until then. No new invitation is necessary if you are still in the same group.

## Optional widgets

1. Go to https://developer.apple.com/account/resources/identifiers/list and create another explicit App ID named Brew Widgets with the exact bundle ID com.cukees.brew.widgets. Leave capabilities at their defaults. No separate App Store Connect app or App Group is used.
2. Go to https://developer.apple.com/account/resources/profiles/list and create an App Store Connect distribution profile for that widget ID. Select the same Apple Distribution certificate as the main app. Call the profile Brew Widgets. Download it and save it as BrewWidgets.mobileprovision in your existing BrewSigning folder. Check the extension in Explorer.
3. In Windows PowerShell run this block to copy just that profile for your own private repository.

~~~powershell
& {
    $ErrorActionPreference = "Stop"
    $file = Join-Path $env:USERPROFILE "BrewSigning\BrewWidgets.mobileprovision"
    $bytes = [System.IO.File]::ReadAllBytes($file)
    [Convert]::ToBase64String($bytes) | Set-Clipboard
}
~~~

4. In the private repository go to Settings → Secrets and variables → Actions → New repository secret. Set the name to WIDGET_PROFILE_BASE64 and paste the clipboard into Secret. Leave all six existing secrets alone.
5. Run Brew TestFlight with Include Brew widgets checked. After installing, open Brew once. Long press the Home Screen → Edit → Add Widget → Brew. For the Lock Screen, long press → Customize → Lock Screen → Add Widgets → Brew.
6. Small and circular widgets start shuffle. The medium widget also opens likes, search and lyrics. The rectangular Lock Screen widget opens the lyrics of the current song. These are launch shortcuts. They do not display live lyric text. Album covers and transport controls use the system Now Playing panel, including on app-only builds.

## Verify on the phone

- Upload one song through web Brew. With the native app active and online, allow one 30-second check plus network time. Returning to the app also triggers a check. Pull down for a full refresh including likes and playlists. Desktop-only files never leave the PC automatically.
- Play a song with a cover, lock the screen and skip twice. Check the image and elapsed time update. Try a track without a cover to see the Brew cup.
- Tap the mini-player. Swipe artwork horizontally to skip, down to dismiss. The design uses visual fades and queues upcoming tracks. Audio is not mixed across songs.
- In Lyrics, tap a timed line to seek, drag to suspend following, or long press to share a line. Timing changes the local offset by 0.1 seconds per tap. Tap the numeric offset to reset it. Settings controls lyric size, highlighting, background and title colors.
- Try queue edits, repeat, speed, song search and lyric search. Saving a playlist, liking tracks and logging plays write to your normal Brew account. Music files and lyric originals are unchanged.
- Upload opens the website. Wrapped runs inside Brew. Offline downloads, background library polling and live lyric widgets are not included.

## Files

Sources contains the native application, licensed fonts and Brew art. Widgets contains the separate WidgetKit target. project.yml defines the XcodeGen project. prepare_release.py prepares the target-specific signing configuration in the GitHub runner. preview.py creates a simulator-only audio fixture. The two manual workflows live under .github/workflows. No web server deployment is required.
