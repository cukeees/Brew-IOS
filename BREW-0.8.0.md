# Brew 5.0 · Shared library controls

Prepared 15 December 2026 for Simo. Built from the available Brew 4.20.0 website and desktop, pink Windows 1.0.0 shell, and iOS 0.7.1 external-export snapshot. This package is for the owner. Keep it private. No server, Apple or GitHub settings were changed. If you made newer edits, compare them with these copies before replacing files.

## Deploy the website first

1. Save the current Worker code, export the current D1 database, and keep a backup of the music and metadata. Compare the deployed code with the 4.20.0 source before replacing a newer live build. Preserve the existing R2 bucket, D1 database, domains and secrets.
2. In Cloudflare, open Workers & Pages and the existing Worker that serves cukees.com. Open Edit code. Replace the main module with the entire text of Brew-Worker-5.0.0.js and deploy. The compiled file contains the pages and sample media. The smaller source/worker/index.js alone is incomplete. Keep DB, BUCKET, SECRET and OWNER_PASSWORD. Never send those values to testers.
3. The first connected request creates the new fields and sample-state table. No manual SQL or music re-upload is needed. If there is a migration error, keep access closed and correct the binding or migration. Older Workers ignore the new permissions. Do not restore one while personal logins are enabled.
4. Open https://cukees.com/app?v=desktop as owner. Verify the private songs and original playlists. Check Settings → People & passwords. Every existing non-owner account, including Guest, starts with Samples only on first migration. Older member sessions need a fresh login. The owner keeps full access.
5. In a private window open https://cukees.com/app and choose Play the sample collection. Expect only First Light, Pink Tram and Velvet Hour. Try search, the video on First Light, timed lines, and sign out. Check the public homepage separately. Music you intentionally featured publicly stays public. The public live song broadcast is off by default. Only set BREW_PUBLIC_LIVE to on if you intend to broadcast your current track publicly. Active visible Discord covers can still be shared.
6. Create a separate test listener. Turn on sharing, sign back in on a second device and verify the songs. Revoke from your PC and refresh that device. Check that the next login returns to the three samples. Do this before sending invitations.

## Invite one person at a time

- Website and Windows Cloud → Settings → People & passwords → New password or Manage → Share my full library → Create or Save. Use a different random 12–128 character password per person. The existing owner password manager can reveal issued passwords. Never reuse a personal password. Use the direct /app address or the existing bear login on the homepage.
- Windows Local or classic desktop → Settings → Publish to web. Connect the owner account to https://cukees.com. Open Library access. Create a listener with samples, then grant access if desired. This changes the shared account on the server. It does not publish local files. Refresh Settings on another device to see the current list.
- For friends choose Biscuit for listening. Tea and Bear retain existing upload or helper rights when granted. Read the role before granting an old account. Sharing is for the entire hosted catalog, including future uploads. There is no per-album filter. Turning sharing off keeps the account usable for samples. Pause the account to prevent login. Never grant an account whose password you have distributed publicly.
- Permission changes invalidate that user's online sessions. Already buffered media, old browser data, downloads and files copied earlier cannot be recalled. Keep separate OS profiles on shared PCs. The local PC library is outside the online gate.
- Full accounts participate in existing social features, including listening activity. Named sample accounts have separate sample likes, plays and playlists. The password-free mode does not persist these on the server. The temporary cookie lasts up to a day. Some social and administrative tools need a shared account.

## Windows

Extract the full Windows folder to a new folder. Keep the DLLs, app, fonts and src together. Open Brew.exe. The existing pink Windows shell is unchanged. The bundled Local player has the new management panel, while Cloud loads the deployed website. Local data and linked folders stay on your PC. Preserve existing backups and profiles. The separate EXE in Brew/web-site is the legacy presence helper, not the Windows music app.

## iPhone and TestFlight

1. Merge the ios folder contents into the root of your private Brew-IOS repository. Include .github/workflows, Sources, Shared, Widgets, Tests, Preview, project.yml and the Python scripts. The standalone iOS ZIP already uses this layout. Preserve signing secrets. Run Brew iPhone preview in GitHub Actions, then Brew TestFlight. Leave widgets off unless you already configured the widget profile. Project version 0.8.0 retains your workflow's TestFlight marketing version 1.0 and timestamp build number. The export allows external testing.
2. The live server determines visibility even on older clients when they request a new library. The new welcome screen requires a new iPhone build. Test on a real device before opening the link. Check sign-out, lock screen, widgets, switching accounts, background playback and video. Only owner accounts can reopen a cached catalog at offline launch. Existing local download files are preserved. Earlier unsent plays without an account ID are not assigned to a new user.
3. In App Store Connect use a separate working demo account. Never give Apple the owner password. If you already sent a password, verify which account it opens now. Replace any owner credentials shared and end prior owner sessions before proceeding. Changing the owner secret alone does not invalidate issued sessions.
4. A demo Biscuit with sharing off can demonstrate listening. Apple requires access to all reviewable features. If uploads, downloads or other roles need review, provide a separate populated test environment with those features and disclose the access steps before submitting. This package does not provision a second production environment. Do not hide features from review. Share only content you have permission to distribute.
5. After approval, invite external testers. Keep Brew passwords separate from the TestFlight link. The link itself grants no private account. Limit invitations at first and monitor D1, R2, requests, latency and costs. No 10,000-person load test was run.

Suggested review notes for the listener flow, after confirming the demo account:

> Brew is a personal music player with an invitation-based shared library. Enter the supplied Brew password in the single password field. The demo account contains three original instrumentals with timed text and a video on First Light. The same sample collection is available without a password. Owners can grant individual accounts shared-library access, with separate permissions for listeners, uploaders and helpers. The test account contains no personal music.

Add real instructions for testing all additional roles before submission. See https://developer.apple.com/app-store/review/guidelines/ for Apple's review requirements.

## Engineering handover

The generated Worker is identical to Brew/web-site/worker.js and Brew/web-site/source/dist/worker.js. Edit source/worker/index.js, source/web and Brew/app, then run node dev/build.mjs from Brew/web-site/source and refresh the generated copies. Keep Windows/app/js/publish.js in sync. The automatic migration adds users.library_access, sessions.catalog and tasting(uid,item,value). Every authenticated request rereads the account. Sample sessions use a separate allowlist. Only owners manage grants. GET /api/access lists members without passwords. PATCH /api/access/{id} accepts a boolean libraryAccess.

Local checks passed with the bundled Node mock server and disposable SQLite storage. The 60 API checks cover personal audio, sample data, playback ranges, playlists, permissions, revocation and pausing. The upgrade test used the 4.20.0 Worker. Chromium exercised anonymous playback, web grants, mobile web management and local desktop changes including the Windows HTML. Four mock iOS export combinations passed. Swift syntax was checked separately. No Xcode compile, Windows executable launch, real Cloudflare deployment or Apple submission was performed. Earlier handovers and tests describe older defaults. Follow this document first.
