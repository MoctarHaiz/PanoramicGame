# Releasing Chaka Zulu 2.0.0

The game builds for both stores. The steps below happen in your Google, Apple and AdMob accounts, so only you can do them.
Commands run from `New/`. Steps are marked ✅ **Done YYYY-MM-DD** when finished.

## Before either store

1. ✅ **Done 2026-11-21** (pushed to the site repo as `e4dfa76`; the address answers 200).
   **Privacy policy online.** `docs/privacy-policy.html` (EN + FR, contact studio.haiz@gmail.com) is in the folder
   `chaka-zulu/` of the site repo `HaizStudio/haizstudio.github.io` (next to `super-gassamanh/`). The address is
   the one the game opens: `https://haizstudio.github.io/chaka-zulu/privacy-policy.html`. After any change to the
   policy here, copy it there again and push.
2. **AdMob apps** (in the Haiz Studio account `ca-app-pub-6901166788369759`, as you chose):
   - Add an **Android** app "Chaka Zulu" and an **iOS** app "Chaka Zulu". To *Is the app listed on a supported app
     store?* answer **No** for both (checked 2026-11-21: the old Play page answers 404, so the search would not find
     it). Link each app to its store page later, in AdMob › App settings, once the store has published it.
   - In each, two ad units: **Banner** and **Interstitial**.
   - Send me the 2 app ids (with `~`) and the 4 unit ids (with `/`). They go in Project Settings › Admob and in
     `config/game_config.cfg`. Until then, release builds have **no ads** (debug builds use Google's test ads).
3. **Consent messages** (required, or there are no ads at all): AdMob › Privacy & messaging, for both new apps:
   - **European regulations (GDPR)**: create and publish.
   - **IDFA explainer** (iOS app).
   - **US state regulations** (recommended).
4. ✅ **Done 2026-10-29** (checked 2026-10-30: answers 200, `pub-6901166788369759`). **app-ads.txt** at
   `https://haizstudio.github.io/app-ads.txt` covers the new apps too.

## Google Play

1. ✅ **Done 2026-10-30** (key found in the 2019 history: alias `key0`, CN=Haiz Studio, kept in `signing/`, git-ignored).
   **Key**: `tools/build_android.sh` refuses a bundle not signed with SHA-256 `08:BE:42:CB:…:85:B2`. If Play Console says
   the upload key is different, request an upload key reset in Test and release › App integrity.
2. ✅ **Done 2026-10-30**, rebuilt **2026-11-21** with the four worlds, after the cleanup `56ccad9` (123 MB bundle, about 100 MB to download;
   checked: package `com.HaizStudio.ChakaZulu`, version code 10, min SDK 24, target SDK 36, signed with the 2019 key).
   This bundle still carries Google's sample AdMob app id: **rebuild after step "AdMob apps"** and upload that one.
   **Build**: `tools/build_android.sh` → `build/android/chakazulu-2.0.0.aab` (version code 10, target SDK 36).
   `--apk` adds a signed APK to try on a phone: `adb install -r build/android/chakazulu-2.0.0-release.apk`.
3. **Upload** to *Internal testing*, install it from Play on your phone, then promote to Production.
4. **Store listing**: phone screenshots, feature graphic and icon in `docs/store/` (made by `tools/store_art.py`).
   Pictures ✅ **made 2026-11-21** (7 per language in `docs/store/play/en` and `fr`, 1920×1080, plus
   `feature_graphic.png` 1024×500; all four worlds). The listing page itself is still to fill.
5. **App content**: ads yes; advertising ID yes (AdMob uses it); target audience 13+ (not Families); Data safety as in the skill's table (approximate location,
   device IDs, app interactions, crash logs, diagnostics: collected and shared, required).
6. **Release notes** (below), then send for review.

## App Store

1. **App Store Connect**: create the app, bundle id `com.HaizStudio.ChakaZulu` (team ZUGMSRF5HZ). Send me its numeric
   Apple ID (App Information) for `config/game_config.cfg` › `app_store_id`.
2. **Build**: `tools/build_ios.sh`, open `build/ios/ChakaZulu.xcodeproj` in Xcode, choose *Any iOS Device (arm64)*,
   Product › Archive › Distribute App › App Store Connect.
   `tools/build_ios.sh --simulator "iPhone 18 Pro Max"` runs it in the Simulator.
   Checked **2026-11-21** with the four worlds: `tools/build_ios.sh --check` exports and compiles for iPhone
   (BUILD SUCCEEDED; bundle id, team, iOS 16, landscape, iPhone + iPad, tracking text in both languages).
   It still carries Google's sample AdMob app id: **export again after step "AdMob apps"**, then archive.
3. **Screenshots** from `docs/store/appstore/` (6.3" and 6.9" iPhone, 13" iPad, landscape).
   Pictures ✅ **made 2026-11-21** (7 per language and size: `iphone_*` 2868×1320, `iphone63_*` 2622×1206,
   `ipad_*` 2752×2064). Still to upload on the version page.
4. **App Privacy**: as in the skill's table (coarse location, device ID, product interaction, advertising data: tracking).
5. **Already set by the build**: export compliance (no encryption), 120 Hz, the tracking prompt in English and French,
   landscape, iPhone and iPad, iOS 16+.
6. **Product page, age rating (13+), price (free)**, then submit for review.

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
