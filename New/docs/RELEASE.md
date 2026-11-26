# Releasing Chaka Zulu 2.0.0

The game builds for both stores. The steps below happen in your Google, Apple and AdMob accounts: you do them, or I do
them in the browser when you ask and are signed in (as for AdMob on 2026-11-21).
Commands run from `New/`. Steps are marked ✅ **Done YYYY-MM-DD** when finished.

## Before either store

1. ✅ **Done 2026-11-21** (pushed to the site repo as `e4dfa76`; the address answers 200).
   **Privacy policy online.** `docs/privacy-policy.html` (EN + FR, contact studio.haiz@gmail.com) is in the folder
   `chaka-zulu/` of the site repo `HaizStudio/haizstudio.github.io` (next to `super-gassamanh/`). The address is
   the one the game opens: `https://haizstudio.github.io/chaka-zulu/privacy-policy.html`. After any change to the
   policy here, copy it there again and push.
2. ✅ **Done 2026-11-21** (the six ids are in the game, both builds made again with them).
   **AdMob apps** (in the Haiz Studio account `ca-app-pub-6901166788369759`, as you chose):

   | | Android | iOS |
   |---|---|---|
   | App | `ca-app-pub-6901166788369759~8479893811` | `ca-app-pub-6901166788369759~3633941791` |
   | Banner | `ca-app-pub-6901166788369759/2458084789` | `ca-app-pub-6901166788369759/3442370103` |
   | Interstitial | `ca-app-pub-6901166788369759/7573186807` | `ca-app-pub-6901166788369759/9816206760` |

   - The app ids are in Project Settings › Admob, the unit ids in `config/game_config.cfg`. Debug builds still use
     Google's test ads.
   - The **Android** app was already in AdMob (from the old game, linked to Google Play, status *Ready*); it got its
     two new units. The **iOS** app is new and shows *Requires review / limited ad serving*: **link it to its App
     Store page** (AdMob › Apps › Chaka Zulu iOS › App settings › *Add store*) once Apple has published the game.
3. ✅ **Done 2026-11-21** (all three published; Super Gassamanh's messages untouched).
   **Consent messages** (required, or there are no ads at all): AdMob › Privacy & messaging:
   - **European regulations (GDPR)**: "Chaka Zulu – GDPR", both apps, English + French, privacy policy address
     above, a **Do not consent** button on the first screen for every country (can be changed in the message).
   - **US state regulations**: "Chaka Zulu – US states", both apps, English (AdMob offers only English and Spanish
     there), opt-out on.
   - **IDFA explainer**: "Chaka Zulu iOS – IDFA explainer", the iOS app, English + French, Google's wording. It
     shows before Apple's tracking prompt.
4. ✅ **Done 2026-10-29** (checked 2026-10-30: answers 200, `pub-6901166788369759`). **app-ads.txt** at
   `https://haizstudio.github.io/app-ads.txt` covers the new apps too.

## Google Play

1. ✅ **Done 2026-10-30** (key found in the 2019 history: alias `key0`, CN=Haiz Studio, kept in `signing/`, git-ignored).
   **Key**: `tools/build_android.sh` refuses a bundle not signed with SHA-256 `08:BE:42:CB:…:85:B2`. If Play Console says
   the upload key is different, request an upload key reset in Test and release › App integrity.
2. ✅ **Done 2026-10-30**, rebuilt **2026-11-21** with the four worlds, after the cleanup `56ccad9` (123 MB bundle, about 100 MB to download;
   checked: package `com.HaizStudio.ChakaZulu`, version code 10, min SDK 24, target SDK 36, signed with the 2019 key).
   Rebuilt again **2026-11-21 13:59** with the real AdMob ids (checked in the bundle's manifest and in the config
   inside the APK; tests 109 checks, 0 failed): **this is the bundle to upload**.
   **Build**: `tools/build_android.sh` → `build/android/chakazulu-2.0.0.aab` (version code 10, target SDK 36).
   `--apk` adds a signed APK to try on a phone: `adb install -r build/android/chakazulu-2.0.0-release.apk`.
3. **Upload** to *Internal testing*, install it from Play on your phone, then promote to Production.
   Prepared **2026-11-21**: the draft release `2.0.0 (10)` exists in Test and release › Internal testing, with the
   release notes in English and French, and the tester list *Me* (2 people) is ticked. **Still to do: drop
   `build/android/chakazulu-2.0.0.aab` on that page** (a file from the disk: your drag-and-drop).
4. **Store listing**: phone screenshots, feature graphic and icon in `docs/store/` (made by `tools/store_art.py`).
   Pictures ✅ **made 2026-11-21** (7 per language in `docs/store/play/en` and `fr`, 1920×1080, plus
   `feature_graphic.png` 1024×500; all four worlds).
   Texts ✅ **Done 2026-11-21** (saved as a draft in Grow users › Store listings › Default listing): the 2019
   English texts (emoji, promised features) replaced by the ones below, French (fr-FR) added.
   Category ✅ **Done 2026-11-21**: Game › Action (was Arcade); tags Action, Adventure, Arcade, Platformer, Runner
   (Shooter removed; Play applies tags at once, without review).
   Pictures in the listing ✅ **Done 2026-11-21** (saved as a draft, nothing sent): the 2019 icon, feature graphic
   and 8 screenshots are out of the listing (they stay in Play's asset library; the old TV banner is left in
   place). English: `icon_512.png`, `en_feature_graphic.png`, `en_phone_1..7.png`. French: the same icon,
   `fr_feature_graphic.png`, `fr_phone_1..7.png`, in that order. Uploaded by you from `build/play_upload/`; I put
   the French screenshots back in order. Two traps of the *Add assets* panel: it only lists the pictures that fit
   the slot it was opened from (a picture that seems missing is hidden by its filter), and its search box wants
   the exact file name. The *Website* field is empty: Play publishes it at once, so it waits for your yes.
5. **App content**: ads yes; advertising ID yes (AdMob uses it); target audience 13+ (not Families); Data safety as in the skill's table (approximate location,
   device IDs, app interactions, crash logs, diagnostics: collected and shared, required).
   ✅ **Done 2026-11-21**, all saved and "ready to send for review" (nothing sent). What Play Console showed: the
   app **removed by Google** because the privacy policy link was dead (the old address), the only policy issue.
   Fixed: the new policy address; Advertising ID *No* → **Yes** (analytics, advertising or marketing, fraud
   prevention); Data safety *no data* → the five data types above, encrypted in transit; target audience 9-12
   removed → **13-15, 16-17, 18+**; financial features none, health none, government app no. Unchanged and right:
   ads yes, sign in details "nothing restricted".
   Content rating ✅ **Done 2026-11-21** (your yes to IARC's terms; saved, "ready to send for review"): a new
   questionnaire replaces the 2019 one (Everyone / PEGI 3, no descriptor). New ratings: ESRB Everyone 10+ (Fantasy
   Violence), PEGI 7 (Mild Violence, Fear), USK 12, Australia PG, Brazil 10+, South Korea 12+, Taiwan PG 12, Saudi
   Arabia 12, Indonesia 15+, rest of the world 7+. Answers: violence against humans (the bandits, the shots at the
   plane) and against non-humans (spirits, star-eaters, a vulture struck by the plane), both in a fantastical
   setting, unrealistic reactions, seen from a distance, no blood, with fierce sounds or intimidating characters
   (musket shots, the Great Ghost); scary elements, often; everything else no (no purchases, no chat: the share
   button uses the phone's own share sheet). The one answer open to debate is the *fantastical* setting (two worlds
   of four look like real places): *realistic* would raise the ratings. If the game gets purchases or a chat one
   day, the questionnaire must be done again.
6. **Release notes** (below) ✅ in the draft release **2026-11-21**, then send for review: *Publishing overview ›
   Send changes for review*, once, when everything above is in (each new send cancels the pending one). I show you
   a summary and wait for your yes before that click.
   Found in Publishing overview (2026-11-21): 7 changes wait there, and one of them is the **old 2019 build
   `2 (1.0)` in Production**, which Play's checks refuse (Google Mobile Ads SDK 18.3.0, out of date; a landscape
   screen required). So the new bundle must also go to **Production** in the same send, not only to the internal
   test: once it is uploaded, *Production › Create new release › Add from library* (no second upload). The new
   bundle is clean on both points (checked inside the file: the new ads SDK, no landscape requirement).

Your own step in the account, apart from this game: Play Console asks every developer to **declare their trader
status by February 2027** (the banner at the top of every page).

## App Store

**Under way since 2026-11-21, evening** (your word: "lets start publish the game on app store, do it in the browser
here"; the morning's hold is lifted). I do App Store Connect in the built-in browser once you have signed in, and the
archive and upload from the command line with Xcode's account.

1. **App Store Connect**: create the app, bundle id `com.HaizStudio.ChakaZulu` (team ZUGMSRF5HZ). Send me its numeric
   Apple ID (App Information) for `config/game_config.cfg` › `app_store_id`.
   ✅ **Done 2026-11-21** (explicit App ID `com.HaizStudio.ChakaZulu` registered on developer.apple.com; app record
   "Chaka Zulu", SKU `ChakaZulu`, Apple ID **6837785974**, English (U.S.) primary + French; the id is in
   `config/game_config.cfg`, so the iOS share and rate links open the App Store page).
   App Information ✅ **Done 2026-11-21**: subtitle in both languages, Games › Action + Adventure, Content Rights
   "No" (all art is ours), age rating **13+**. Pricing ✅ **Done 2026-11-21**: free, 174 countries; **China mainland
   left out** (it needs an AIGC declaration and a Security Assessment); not on Apple Silicon Macs or Vision Pro.
   If App Review asks for a Korean game rating number, untick Korea in Availability.
2. **Build**: `tools/build_ios.sh`, open `build/ios/ChakaZulu.xcodeproj` in Xcode, choose *Any iOS Device (arm64)*,
   Product › Archive › Distribute App › App Store Connect.
   ✅ **Done 2026-11-21** from the command line instead: `xcodebuild … archive` to `build/ios/ChakaZulu.xcarchive`,
   then `xcodebuild -exportArchive` with an `ExportOptions.plist` (`method` app-store-connect, `destination`
   upload, team ZUGMSRF5HZ, automatic signing; keep it outside `build/ios/`, which `build_ios.sh` wipes).
   Build **2.0.0 (10)** processed and attached to version 2.0.0.
   `tools/build_ios.sh --simulator "iPhone 18 Pro Max"` runs it in the Simulator.
   Checked **2026-11-21** with the four worlds: `tools/build_ios.sh --check` exports and compiles for iPhone
   (BUILD SUCCEEDED; bundle id, team, iOS 16, landscape, iPhone + iPad, tracking text in both languages).
   Exported and compiled again **2026-11-21** with the real AdMob app id (`GADApplicationIdentifier` checked in
   the Info.plist, BUILD SUCCEEDED): ready to archive once the App Store Connect record exists.
3. **Screenshots** from `docs/store/appstore/` (6.3" and 6.9" iPhone, 13" iPad, landscape).
   Pictures ✅ **made 2026-11-21** (7 per language and size: `iphone_*` 2868×1320, `iphone63_*` 2622×1206,
   `ipad_*` 2752×2064). Uploaded ✅ **Done 2026-11-21** by you (7 per box, English and French; iPhone Duo and the
   other iPhone sizes are optional and scale from these). The built-in browser can't pick files, so you drop them.
   The 2026 page opens on "Header and Search Results" (optional banners): its menu › **App Previews and
   Screenshots** shows the boxes. `appstore/en/iphone63_*` go on **iPhone with Dynamic Island (medium display)**
   (it takes 2622×1206), `appstore/en/ipad_*` on **iPad 13" display**; then the same from `appstore/fr/` with the
   language menu on French.
4. **App Privacy**: as in the skill's table (coarse location, device ID, product interaction, advertising data: tracking).
   Set up **2026-11-21**: policy URL (English) and `…/privacy-policy.html#fr` (French); 6 data types, none linked to
   the player: coarse location, device ID, product interaction, advertising data (analytics + third-party ads,
   tracking), performance and other diagnostic data (analytics). ✅ **Published 2026-11-21** with your yes.
5. **Already set by the build**: export compliance (no encryption), 120 Hz, the tracking prompt in English and French,
   landscape, iPhone and iPad, iOS 16+.
6. **Product page, age rating (13+), price (free)**, then submit for review.
   Version page ✅ **filled 2026-11-21** in English and French: promotional text, description, keywords, support URL,
   version 2.0.0, copyright, build 10, App Review notes, no sign-in, automatic release after approval.
   App Review contact ✅ filled by you 2026-11-21.
   ✅ **Submitted for review 2026-11-21, 19:55** with your yes: status **Waiting for Review** (Apple says up to 48 hours;
   an email comes when it's done). Release is automatic, so it goes live once approved. If App Review asks for a
   Korean game rating number, untick Korea in Availability and resubmit.

## Optional services (off until set up)

- **Firebase**: put `google-services.json` and `GoogleService-Info.plist` in `config/` and rebuild.
- **Remove ads**: create the non-consumable product `remove_ads` in both stores, then `[remove_ads] enabled=true`.
- **Leaderboards**: Play Games Services + Game Center leaderboard `most_red_bobs`, then `[leaderboards] enabled=true`.

## Store listing text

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
- Category: Play `Game › Action` (tags: Platformer, Runner); App Store `Games › Action + Adventure`
- Website and support URL: `https://haizstudio.github.io/chaka-zulu/privacy-policy.html`
- Contact email: `studio.haiz@gmail.com`
- Copyright (App Store): `2026 Haiz Studio`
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
