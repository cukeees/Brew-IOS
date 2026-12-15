# Brew handover • 15 December 2026

Simo works on Windows and uses GitHub Actions for iPhone builds. Start with the current GitHub main branch if available. This snapshot records what was accessible in the Brew conversation. Keep the full archive private. It includes personal screenshots, technical notes and historic projects. Give testers only the Apple invitation and their own Brew access.

## Next task for a new chat

> Help me get Brew into external TestFlight for 99 link signups. Check my latest main branch before replacing files. My supplied 0.7.1 release script forced internal-only builds. I have an external-capable export fix. Help me verify the new build, guest access and Apple review status. Preserve my live accounts, library, metadata and signing setup. Give me short steps for Windows.

## Fix on GitHub

1. Open the Brew-IOS repository on GitHub. Select main. The snapshot's project root contains project.yml, Sources, prepare_release.py and .github. Edit the files on your actual branch. Avoid replacing newer code with the snapshot.
2. In prepare_release.py click the pencil. Find testFlightInternalTestingOnly=True and change it to **testFlightInternalTestingOnly=False**. Keep the closing parenthesis and all surrounding code. Commit to main or merge your change into main. This one line is the functional fix for 0.7.1.
3. Check .github/workflows/testflight.yml. In 0.7.1 this calls prepare_release.py. The older standalone workflows put the same Python option directly in the YAML. If yours is older, edit that occurrence instead. A step name saying “internal” has no effect. Check the release path for any remaining true override. The included two-file patch also renames the step. If your tree matches, extract the patch into the repo root and commit both files, including the hidden .github folder. Use one method only.
4. Actions → Brew iPhone preview → Run workflow → main. Check for a green result. This simulator job does not upload anything. Then Actions → Brew TestFlight → Run workflow → main. Use the working Mac runner. Leave widgets unchecked unless the additional profile is ready. Check the run is for the commit you just changed. Rerunning the old failed run would use the older code.
5. Wait for the upload step and Apple processing. The workflow sets marketing version 1.0 and uses a Unix timestamp for a new build number. Check the newest build, even though the source snapshot is called 0.7.1. No need to delete an existing build. The old internal-only upload cannot become external. A normal TestFlight build can serve both groups.

## Prepare Brew access before inviting anyone

The website at cukees.com and iPhone player use Brew accounts. TestFlight only provides app installation. The 4.20.0 worker library query selects all tracks with audio and returns user names. Likes and playlists are scoped per user. A biscuit account restricts actions but does not isolate the catalog. Check the current deployment with a fresh guest before inviting people. If the guest can access private material or music you cannot distribute, keep the link disabled and set up a separate authorized demo library or server-enforced catalog restrictions first. Do not delete your music to achieve this.

On Brew web go to Settings → People & passwords → New password. Create a dedicated biscuit guest for Apple review with access throughout review. Try it on a clean installation. Use a different account for each tester who needs independent listening history. Deliver passwords privately. Never share your owner account, private signing keys or GitHub secrets. A public TestFlight link can be forwarded. For a fixed named list, use email invites instead.

## App Store Connect checklist

1. Open [Brew TestFlight](https://appstoreconnect.apple.com/teams/b6017c9b-e0eb-4e51-8eac-f1b187ef85f6/apps/6847222938/testflight/ios) with Account Holder, Admin or App Manager access. Check the newest build is processed, unexpired and has no Internal label. For Missing Compliance, click Manage and answer based on the app's actual encryption. Resolve any processing errors in Apple's email.
2. Under TestFlight → Additional → Test Information enter the beta description, feedback email, review contact and any required URLs. Mark sign-in required and put the working reviewer credentials in Apple's private review fields. Explain that the only input is the Brew password. If a username field is mandatory, use the demo account name and clarify it is not typed. Keep the service online. Save.
3. Ensure an internal group exists. Under External Testing press + and create a fresh empty group called Brew Beta 99. Select it → Add Builds or Builds → + → iOS → version 1.0 → newest eligible build → Add. Supply What to Test. Select Automatically notify testers. Click Submit Review or Start Testing as offered. This is TestFlight App Review. The first build needs full review. If manual distribution was selected, start testing after approval.
4. Once approved and active, open Brew Beta 99 → Testers → Create Public Link → Open to Anyone → Tester Limit → Set Limit → 99 → Confirm. If the link already exists, use Manage → Set Limit → 99 → Save. Copy the testflight.apple.com/join/… URL and verify it on one compatible iPhone first. That signup counts toward the 99. Use only this group and link if 99 is a hard total. Separate invites and other groups can add people independently.
5. Testers install Apple's TestFlight, open the link on an iPhone running iOS 17 or later, accept, install Brew and enter their own Brew password. To stop new joins use Manage → Disable Link. Manage existing testers separately. Replace each build before its 90-day expiry and assign the eligible replacement to the same group.

### Suggested Apple text

**Beta description**

Brew is a music player for invited listeners. Play tracks from a shared library, browse albums and follow timed lyrics. You need a Brew password to sign in.

**What to Test**

Sign in, play a song, lock and unlock your phone, skip tracks, seek within synced lyrics and try a video. Report playback interruptions, timing drift and animation stutters through TestFlight. Include your iPhone model and iOS version.

**Private review notes** — adapt to the real demo before submission

The app uses a single password field. Enter the supplied review password and tap Sign in. Open Library, choose Songs and play a track. Open the mini player and tap Lyrics to check timing. The supplied guest account is for listening. Upload and editing controls are restricted.

### If stuck

- Build is Internal or absent from the picker. Confirm the workflow commit, build number, platform, version and processing status. Check for another review already open on that version.
- External Testing controls are missing. Confirm the app, role, team and existing internal group.
- Rejected. Read the beta review message under App Review, correct the issue and follow the resubmission instructions.
- Link says unavailable. Check the group has an active approved build, remaining places, compatible criteria and an enabled link.

[Apple external testing](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/) · [Test information](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information/) · [TestFlight overview](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/) · [TestFlight for iPhone](https://apps.apple.com/app/testflight/id899247664)

## Project map for the next developer

- In the master ZIP, start with 01-current. It contains the external-capable iOS tree, release patch, Windows Pink full build, paired Brew web and desktop 4.20.0 package and worker, plus the bear icon reference. 02-history mirrors accessible project files, including earlier builds, screenshots, tests, reference material, the original 0.7.1 upload and its delta. Check SHA256SUMS.txt for exact paths and hashes. Some files are duplicates with different names. Historical scripts can still be internal-only.
- iOS uses SwiftUI, XcodeGen, com.cukees.brew, optional com.cukees.brew.widgets and group.com.cukees.brew. Read Sources, Shared, Widgets, Tests and both workflows. The versioned docs inside the original upload describe an earlier internal-only setup. Keep existing signing secrets in GitHub. The corrected Python generator passed four synthetic fixture combinations for widgets and App Groups. This is not a signed IPA. No Mac build, live GitHub commit, App Store Connect change, review submission or public link was performed here.
- The reported iOS priorities were fluid word highlighting, no pauses in transitions, seasonal effects that turn off on time, correct album ordering, native yearly recap and no visualizer. Recheck against the actual current build before assuming any is unresolved. Use the smiling headphone bear, normal pink by default, for future branding. This export fix leaves iOS artwork alone.
- Web and classic desktop use the matched v420 files. Read the handbook inside Brew.zip. Keep Cloudflare DB, BUCKET, SECRET, object key formats, migration history and user data intact. The live D1/R2 contents are not in the source archive. Do not deploy an older worker over the live site. Never modify original music or lyric files. Preserve the classic file origin and Windows profile.
- Windows Pink uses C# .NET Framework 4.8 x64 and WebView2. Keep Brew.exe with its DLLs, app, fonts and src. It has Cloud and separate Local modes, a mini player, tray, Listening Room and opt-in Discord IPC. Windows profile is %LOCALAPPDATA%\BrewWindows. The original classic profile is separate. Use full backup and restore for transfer. Avoid competing presence helpers. Browser sample tests and simulated Discord messages passed, but actual Windows and Discord behavior remain unverified. The latest icon is embedded in the full pink package.
- This is a private historical collection, not a live account export. No signing assets, private GitHub history, TestFlight binaries, server database, personal cloud music or files unavailable to this conversation are claimed. Simulator media and test fixtures are examples. Keep private screenshots and the archive off public repos. Only the iOS project files belong in Brew-IOS.
