# Brew for iPhone 0.10.0 (Brew 6.0 · cukees.com)

Brew is now a player for your own music files, the same app as cukees.com and Brew for Windows.

## What's new

- **Sign in with a username.** The sign-in screen has Username + Password. Accounts from before usernames can still leave the username empty (password only, like the build Apple is reviewing).
- **"Create a free account on cukees.com"** link on the sign-in screen (opens cukees.com/#signup).
- **Free accounts play their own files.** Accounts without access to cookie's library get **Your music**:
  - the Add tab (and an empty Home) has **Add from Files**: pick songs or whole folders (iCloud Drive, On My iPhone, USB…). MP3, M4A, AAC, FLAC, WAV, AIFF, CAF.
  - Brew copies them into its own folder on the iPhone (`Application Support/Brew Music`, not in iCloud backups). The originals in Files aren't touched.
  - Tags, length and cover art are read from the file. Untagged files are named like on the PC ("Artist - Title", "12 - Title").
  - `.lrc` or `.txt` lyric files with the same name (or the song's title) are attached and sync to the account.
  - **Remove from Brew** in a song's ••• menu (with a confirm), and **Remove all music from this iPhone** in Settings (with a confirm).
- **Text-only sync** (`/api/local`, the same as the PC): likes, plays, last played, playlists and lyric files. Songs are matched by a fingerprint of title + artist, worked out exactly like `Brew/app/js/account.js` (tested in `Tests/ListeningTests.swift` against values from the PC code). Offsets and other fields the PC wrote are kept when the iPhone sends its changes. A song added later picks up its likes, plays, playlists and lyrics on the next sync. Every 30 s while open, at most every ~2 min, plus 8 s after a change; Settings → **Sync now**.
- **Your music opens offline** (the files are on the phone).
- **Settings → Account:** @username, **Change password** (asks for the current one) and **Delete account** (asks for the password + a confirm; Apple requires this for apps with sign-up). Free accounts' copied music is removed with it.
- **Playlist pictures** you upload on the PC or the web now show on the iPhone (tiles, Library, the playlist page). They come from `data.coverId` (the PC) or `cover`.
- Branding: **brew · cukees.com** on the sign-in screen, What's New ("Welcome to Brew", explains the files app) and the recap card. Settings links to Brew on the web and the Windows download.
- Server messages are shown as they are ("Wrong username or password.", rate limits…).

## Files

- New: `Sources/MyMusic.swift` (your files, import, sync), `Sources/BrewFiles.swift` (Foundation-only helpers: fingerprint, file-name parsing, .lrc → lyric model; also built by the test step), `Sources/Account.swift` (account settings, password, delete, the Your music panel).
- Changed: `BrewApp.swift` (sign-in), `Player.swift` (own mode: library, likes, plays, playlists, lyrics, audio from files), `Library.swift` (Account fields, Mix picture, API errors + DELETE), `Shelf.swift`, `BrewStyle.swift`, `Design.swift`, `Browse.swift`, `NowPlaying.swift`, `Sync.swift`, `Social.swift`, `Extras.swift`, `Recap.swift`, `Downloads.swift`, `Tests/ListeningTests.swift`, both workflows (test step also builds `BrewFiles.swift`), `project.yml` (0.10.0).
- No new permissions or Info.plist keys: the Files picker needs none.

## Notes

- The TestFlight workflow still stamps the build as version 1.0 (`MARKETING_VERSION=1.0` in `testflight.yml`), with a new build number each run.
- Free accounts don't send now-playing or Last.fm (their songs aren't on cukees.com). Discord from the iPhone still works.
- Checked here: all Swift parsed for syntax (tree-sitter); the fingerprint and lyric parsing logic was compared with the PC's code. Not compiled in Xcode yet: run **Brew iPhone preview** first.
