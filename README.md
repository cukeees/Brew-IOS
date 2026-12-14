# Brew for iPhone · 0.1.0 prototype

This is SwiftUI source for iOS 17+. The first build and device tests are pending. The app uses the existing cukees.com endpoints. No changes to the website, music or lyrics are needed. Liking a real track updates the account. Playback requires a connection. Offline downloads, play history reporting, video and word highlighting are outside this build.

## Run the preview from Windows

1. Extract the ZIP. In GitHub Desktop choose File → Create a new repository. Name it Brew-iOS and choose an empty parent folder.
2. Choose Repository → Show in Explorer. Copy the extracted contents into the repository. Check that project.yml, Sources and .github sit directly in the repository root. Enable View → Show → Hidden items if needed.
3. In GitHub Desktop enter “First Brew iPhone preview” in Summary and click Commit to main. Click Publish repository, keep it private and publish. Only the iPhone source belongs here. Leave passwords, signing files and your music out.
4. On GitHub open Actions → Brew iPhone preview → Run workflow. Check the account’s available Actions minutes before running the macOS job.
5. Open the finished run. A successful run provides Brew-preview under Artifacts. Download and open Library.png. If the build fails, open the failed step and copy the first compiler error.

This manual job builds both configurations on a Mac and captures a simulator screen. It does not sign or install an iPhone app. No Apple account is used in this job.

## Interactive test on a Mac

With Xcode and XcodeGen installed, run these from the extracted folder.

```sh
python3 preview.py
xcodegen generate
open Brew.xcodeproj
```

Choose an iPhone simulator. Under Product → Scheme → Edit Scheme → Run → Arguments add -previewLibrary as a launch argument in Debug. Run the app. The sample library uses six fictional tracks sharing one quiet 12-second melody. Likes and lyrics are local in this mode. Signing out leaves preview mode.

- Search for Bear, clear the search and open Late nights. Check track order and change a like.
- Play a song, tap the mini-player, switch to Lyrics and tap the last line. Playback should jump to 8 seconds. Check auto-advance, pause, previous and queue selection.
- Remove the argument and relaunch for real sign-in. Check covers, streaming, saved lyrics, lock-screen controls, background playback and sign-out on a signed device. Select your own team in Signing & Capabilities for a device build. The bundle ID is com.cukees.brew.

## Project files

Sources/BrewApp.swift contains startup, sign-in, library and mini-player. Sources/NowPlaying.swift contains the player sheet, queue and lyrics. Sources/Player.swift manages audio, remote controls and account state. Sources/Library.swift contains the network client and response models. Sources/Assets.xcassets contains the app icon. project.yml defines the Xcode project. preview.py generates sample audio. .github/workflows/ios.yml runs the simulator preview.
