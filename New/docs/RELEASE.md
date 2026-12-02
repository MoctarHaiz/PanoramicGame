# Releasing Chaka Zulu 2.0.0

Commands run from `New/`. ✅ = done, with the date.

## Where it stands

| Store | State | Next |
|---|---|---|
| App Store | **Waiting for Review**: 2.0.0 (12) resubmitted 2026-12-02 with the six answers and the iPhone recording (after the 2.1 "information needed" of 2026-11-22) | Wait for Apple (usually 1-2 days) |
| Google Play | ✅ **Accepted**, live: release 2.0.0 (11), sent 2026-11-22 (no release notes on it) | Nothing |
| Build 11 | 2.0.0 (11) from `e3c0051`: the 2017 theme `chaka.mp3`, no Godot logo at launch, the iPhone fixes. ✅ 2026-11-22 on TestFlight; live on Play | Share › *Save Image* closes it on iPhone (no permission text) and an iPad shows it between black bands: build 12 mends both |
| Build 12 | 2.0.0 (12) from `c20ad92`, iOS only: the *Save Image* permission text, the privacy manifest's fourth API, the game full screen on iPad, frame work a third to a half lower, less memory, two French tablet texts. ✅ 2026-12-01 21:39 uploaded to App Store Connect (archive kept in `build/release/ChakaZulu-2.0.0-12.xcarchive`) | Resubmitted 2026-12-02, waiting for review |

## Before either store

- ✅ 2026-11-21 **Privacy policy**: `https://haizstudio.github.io/chaka-zulu/privacy-policy.html` (French at `#fr`).
  After changing `docs/privacy-policy.html`, copy it to `chaka-zulu/` in the site repo `HaizStudio/haizstudio.github.io`
  and push.
- ✅ 2026-11-21 **AdMob** (account `ca-app-pub-6901166788369759`). The app ids are in Project Settings › Admob, the
  unit ids in `config/game_config.cfg`. Debug builds show test ads.

  | | Android | iOS |
  |---|---|---|
  | App | `~8479893811` | `~3633941791` |
  | Banner | `/2458084789` | `/3442370103` |
  | Interstitial | `/7573186807` | `/9816206760` |

  To do once the game is live on the App Store: AdMob › Apps › Chaka Zulu iOS › App settings › *Add store*.
- ✅ 2026-11-21 **Consent messages** published: GDPR (EN + FR), US states (EN), IDFA explainer (iOS, EN + FR).
- ✅ 2026-10-29 **app-ads.txt** at `https://haizstudio.github.io/app-ads.txt`.

## Google Play

1. ✅ 2026-10-30 **Key**: the 2019 key (`signing/`, git-ignored, alias `key0`). `tools/build_android.sh` refuses any other key.
2. ✅ 2026-11-21 **Bundle**: `tools/build_android.sh` makes `build/android/chakazulu-2.0.0.aab` (target SDK 36, the
   real AdMob ids). Add `--apk` for an APK to install on a phone. Version code 10 is in Play; the file is now
   code 11 (the code-10 files are kept as `chakazulu-2.0.0-code10*`).
3. ✅ 2026-11-21 **App content**:
   - The new policy link, ads yes, Advertising ID yes.
   - Data safety: 5 types.
   - Audience 13+.
   - IARC rating: ESRB E10+, PEGI 7, USK 12. Redo it if purchases or chat are ever added.
4. ✅ 2026-11-21 **Store listing** (draft):
   - Texts in English and French.
   - Category Game › Action; tags Action, Adventure, Arcade, Platformer, Runner.
   - Icon, feature graphic and 7 screenshots per language, from `build/play_upload/`.
   - The Website field is empty: Play publishes it at once, so it waits for your yes.
5. **Release**:
   - ✅ 2026-11-21 The bundle is in Play's library (`10 (2.0.0)`), your upload.
   - ✅ 2026-11-21 Production release `2.0.0 (10)`: that bundle (*Add from library*), notes in English and French,
     full rollout, the 2019 build left out. Saved in Publishing overview, not sent. Play's preview: no error, two
     warnings (658 devices of the 2019 build no longer covered; no debug symbols).
   - Internal test release `2.0.0 (10)`: a draft with the same bundle and notes, testers *Me*. *Save and publish*
     puts it on Play for the testers at once, so it waits for your yes.
   - ✅ 2026-11-21 **AI asset declaration** on the store listing's *Review* step: *Label assets as created or edited
     using AI*, ticked on the icon, both feature graphics and the 14 screenshots (their art was drawn with an image
     generator from your own art); the 2019 TV banner is not ticked. Then *Save*: the listing is in Publishing
     overview. To change it before the send: the listing's *Review* step › *Label AI-generated assets*.
   - ✅ 2026-11-21 20:36 **Sent for review** (Publishing overview › *Submit 13 changes for review*, on your yes). The
     13: the Production release, French added, five English listing changes (short and full description, icon,
     screenshots, feature graphic), content rating, audience 13+, privacy policy, Data safety, Health apps, category.
     Managed publishing is off: what Google approves goes live by itself. To pull it back: Publishing overview ›
     *Remove changes*.
   - ✅ 2026-11-22 **Build 11** (`chakazulu-2.0.0.aab`, code 11) uploaded and sent by you: it replaced 10 in the review.
   - Traps: a second upload of the same file says "Version code 10 has already been used" (use *Add from library*).
     The *Prepare release* page reopens with the English notes only, although both languages are saved: the
     *Preview and confirm* step shows what is stored.

Your own step: declare your trader status in Play Console by February 2027.

## App Store

1. ✅ 2026-11-21 **App record**: Apple ID 6837785974 (in `config/game_config.cfg`), SKU `ChakaZulu`, English and French.
2. ✅ 2026-11-21 **Build 2.0.0 (10)**: run `tools/build_ios.sh`, then `xcodebuild archive` and
   `xcodebuild -exportArchive`. Keep the ExportOptions.plist outside `build/ios/`: the script wipes that folder.
   To test: `--simulator "iPhone 18 Pro Max"` or `--check`. The build-10 archive (its symbols read that build's
   crash reports) is kept in `build/release/ChakaZulu-2.0.0-10.xcarchive`.
3. ✅ 2026-11-21 **App info**: Games › Action + Adventure, age 13+, free in 174 countries. China mainland is left out:
   it needs an AIGC declaration and a Security Assessment.
4. ✅ 2026-11-21 **App Privacy** published: 6 data types, none linked to the player, 4 used for tracking.
5. ✅ 2026-11-21 **Version page** in English and French. Screenshots: `appstore/{en,fr}/iphone63_*` and `ipad_*`.
6. ✅ 2026-11-21 19:55 **Submitted for review**, released automatically once approved. If Apple asks for a Korean
   rating number, untick Korea and resubmit.
7. **Answer to the rejection of 2026-11-22** (guideline 2.1, "Information Needed - New App Submission"):
   - Apple asks for six answers in the review notes and a screen recording made on a real iPhone.
   - ✅ 2026-11-30 The answers (`docs/store/app_review_notes.txt`, iPhone 16 Pro Max, iOS 27.2.1) are saved in the Notes.
   - ✅ 2026-11-22 Build 11 replaces build 10 on the version page (saved, not resubmitted).
   - ✅ 2026-12-01 Build 12 uploaded (`xcodebuild -exportArchive`, options in `build/release/ExportOptions.plist`;
     Xcode must be signed in under *Settings › Apple Accounts*).
   - ✅ 2026-12-01 Build 12 replaces 11 on the version page and the Notes say "(12)" (saved, not resubmitted).
   - ✅ 2026-12-02 Recorded on your iPhone (build 12, iOS 27.2.1): three clips joined into one 83 s video
     (`docs/store/ChakaZulu_review_recording.mp4`, not tracked): launch, consent form, menu, Savanna, Star Weave and
     its results, Sky Pilot. Home screen, Control Center and idle moments cut. Answer 1 of the notes says so.
   - ✅ 2026-11-22 `chaka.mp3` is your own work (now in the notes' answer 6).
   - ✅ 2026-12-02 Notes and video saved under *App Review Information* (checked after a reload), then *Update Review*
     › *Resubmit to App Review*: status **Waiting for Review**.
   - Still open (next version): on the version page, drop "90/120 Hz screens" from the description and What's New
     in both languages (the iPhone build is held at 60 Hz since `3bd01a7`). The App Store wording is under *Store texts*.

## Checks on the iPhone

- ✅ 2026-11-22 `tools/device_run.sh` (phone plugged in and unlocked): the game plays itself for 10 minutes, every
  frame timed; results and tables in `build/quality/device/`. It leaves a test copy on the phone: put the real build back.
- ✅ 2026-11-22 Fixed (`7e3f180`): the crash on every quit (the ads plugin's callbacks), the frame rate hunting between
  60, 80 and 120 Hz, the fight camera's in-out snaps, the end card's freeze, the menu's gear under the banner,
  pictures over 80 MB.
- ✅ 2026-11-22 Second phone run (`build/quality/device/after_7e3f180`): end card freeze 189 → none, zoom reversals
  about halved, pictures in memory 128 → 110 MB. Then fixed: a 172 ms menu freeze (shaders now warmed on the launch
  screen) and the camera's last 13% one-frame zoom-outs (now 6.5% at most).
- Before each build, on the Mac: `tests/run_tests.tscn`, `tests/perf.tscn`, `tests/soak.tscn` short and
  `--mode=long` (all must pass).
- ✅ 2026-12-01 Build 12's checks on the Mac: 110 checks, perf alone in the four worlds (no frame over 16 ms; pictures
  72.7, 68.0, 35.4, 40.6 MB), soak short and long (28 runs, no error, peak 78.4 MB), the menu in the iPhone and
  iPad Simulators (the iPad full screen, the banner at the bottom). Not yet run on the iPhone.
- `tools/build_ios.sh` wipes `build/ios/`: move the archive there to `build/release/` first.

## Optional services (off until set up)

- **Firebase**: put `google-services.json` and `GoogleService-Info.plist` in `config/`, then rebuild.
- **Remove ads**: create the product `remove_ads` in both stores, then set `[remove_ads] enabled=true`.
- **Leaderboards**: create the leaderboard `most_red_bobs` in Play Games and Game Center, then set
  `[leaderboards] enabled=true`.

## Store texts

**en-US**
- Name: `Chaka Zulu`
- Play short description: `Run, swim, weave the stars and fly over Kabylie with Panoramic in four worlds!`
- App Store subtitle: `Panoramic's four adventures`
- App Store keywords: `adventure,runner,platformer,africa,savanna,plane,pilot,kabylie,stars,swim,arcade,hero`
- App Store promotional text: `Four worlds, four ways to play: run the savanna, swim the Moon Lake, weave the stars and fly over Kabylie. Can you earn three stars in each?`
- Description:
```
Chaka Zulu is back, rebuilt from scratch! Help Panoramic find his way home across four hand-drawn worlds, each with its own way to play.

SAVANNA: run, jump and swing on vines, throw your ring at the bandits and collect the Red Bobs.
MOON KINGDOM: light the runes, swim the Moon Lake, dive under the spirits and escape the Great Ghost.
STAR WEAVE: leap from planet to planet, trail your thread of light and weave loops round the star-eaters.
SKY PILOT: fly a red racer over Kabylie, dodge jets, storms and shots from the ground, and land at every airport.

• Simple touch controls, easy to learn
• Up to 3 stars in every world and a best score to beat
• Hand-painted art, original music and sounds
• Smooth on phones and tablets, 90/120 Hz screens included
• In English and French
```

**fr-FR**
- Nom : `Chaka Zulu`
- Description courte (Play) : `Cours, nage, tisse les étoiles et survole la Kabylie avec Panoramic !`
- Sous-titre (App Store) : `Les 4 aventures de Panoramic`
- Mots-clés (App Store) : `aventure,course,plateforme,afrique,savane,avion,pilote,kabylie,étoiles,nage,arcade,héros`
- Texte promotionnel (App Store) : `Quatre mondes, quatre façons de jouer : cours dans la savane, nage dans le lac de la Lune, tisse les étoiles et survole la Kabylie. Trois étoiles partout ?`
- Description :
```
Chaka Zulu revient, entièrement refait ! Aide Panoramic à rentrer chez lui à travers quatre mondes dessinés à la main, chacun avec sa façon de jouer.

SAVANE : cours, saute, balance-toi aux lianes, lance ton anneau aux bandits et ramasse les Red Bobs.
ROYAUME DE LA LUNE : allume les runes, nage dans le lac de la Lune, plonge sous les esprits et fuis le Grand Fantôme.
TISSAGE D’ÉTOILES : saute de planète en planète, déroule ton fil de lumière et tisse des boucles autour des mangeurs d’étoiles.
PILOTE DU CIEL : pilote un avion rouge au-dessus de la Kabylie, esquive les chasseurs, les orages et les tirs venus du sol, et pose-toi à chaque aéroport.

• Des commandes tactiles simples, faciles à apprendre
• Jusqu’à 3 étoiles dans chaque monde et un record à battre
• Des décors peints à la main, une musique et des sons originaux
• Fluide sur téléphones et tablettes, écrans 90/120 Hz compris
• En français et en anglais
```

**Both languages**
- Category: Play `Game › Action` (tags Action, Adventure, Arcade, Platformer, Runner); App Store `Games › Action + Adventure`
- Website and support URL: `https://haizstudio.github.io/chaka-zulu/privacy-policy.html`
- Contact email: `studio.haiz@gmail.com`
- Copyright (App Store): `2026 Haiz Studio`
- App Store wording of the "Smooth…" line (description and What's New): `• Smooth on every iPhone and iPad` /
  `• Fluide sur tous les iPhone et iPad`
- App Review notes (App Store): `Free game with ads (AdMob, with Google's UMP consent form and Apple's tracking prompt). No account and no sign-in. All four worlds are open from the first launch: pick one on the menu, then PLAY.`

## Release notes

**en-US**
```
Chaka Zulu is back, rebuilt from scratch, with four worlds!
• Savanna: run, swing on vines and throw rings at the bandits
• Moon Kingdom: swim the Moon Lake and escape the Great Ghost
• Star Weave: leap between planets and weave loops of light
• Sky Pilot: fly a racer over Kabylie, land at each airport
• Up to 3 stars per world, in English and French
• Smooth on every phone, iPhone and iPad, 90/120 Hz screens
```

**fr-FR**
```
Chaka Zulu revient, entièrement refait, avec quatre mondes !
• Savane : cours, balance-toi aux lianes, lance des anneaux
• Royaume de la Lune : nage dans le lac et fuis le Grand Fantôme
• Tissage d’étoiles : saute de planète en planète, tisse des boucles
• Pilote du ciel : survole la Kabylie, pose-toi à chaque aéroport
• Jusqu'à 3 étoiles par monde, en français et en anglais
• Fluide sur tous les téléphones, iPhone et iPad, écrans 90/120 Hz
```
