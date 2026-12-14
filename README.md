# The Last Delivery

![The Last Delivery](docs/feature_graphic.png)

A top-down cyberpunk bicycle-courier game for iPhone, iPad and Android,
built with Flutter and Flame.

Vesper City is drowning in neon and rain, and Helix Logistics' drones have
taken almost every delivery route. You ride for the Last Mile Collective, the
city's last human couriers. Steer with a virtual joystick, beat the clock,
weave through traffic and storms, and get every parcel where it needs to go.
Along the way, hidden data shards show what Helix has been hiding about the
weather.

**Fully offline. No ads, analytics, tracking, accounts or network access.**
Progress is saved only on the device. See [PRIVACY.md](PRIVACY.md).

## Screenshots

| Main menu | Missions | Briefing |
|:---:|:---:|:---:|
| <img src="docs/screenshots/menu.png" width="240" alt="Main menu"> | <img src="docs/screenshots/missions.png" width="240" alt="Mission select"> | <img src="docs/screenshots/briefing.png" width="240" alt="Mission briefing"> |
| **Gameplay** | **Garage** | **Settings** |
| <img src="docs/screenshots/gameplay.png" width="240" alt="Gameplay"> | <img src="docs/screenshots/garage.png" width="240" alt="Garage"> | <img src="docs/screenshots/settings.png" width="240" alt="Settings"> |

## App Store

Everything needed for the App Store listing is in
[docs/app-store/listing.md](docs/app-store/listing.md): description,
keywords, category (Games › Racing, Action), age rating, review notes and
upload-ready screenshots for iPhone 6.9" and iPad 13". The public privacy
policy is [PRIVACY_POLICY.md](PRIVACY_POLICY.md); the technical privacy
audit is [PRIVACY.md](PRIVACY.md).

## Features

- 8 story missions with pickups, drop-offs, timers and star ratings
- Free Ride mode for exploring and collecting coins
- Procedurally laid-out city with lane-following traffic and obstacles
- Rain, splashes, night lighting with headlight cones, lightning storms,
  particles and screen shake
- Original, locally synthesized music and sound effects
- Garage with 5 bikes (bought with coins, unlocked by stars or data shards)
- Hidden data shards that unlock story logs in the Data Archive
- Settings: music/effects volume, haptics, reduce motion, joystick size
- Portrait, safe-area aware, iPhone SE through iPad Pro, and Android phones

## Project layout

```
lib/
  app/        App shell, routes, theme, service wiring
  game/       Flame game: components, systems (movement, collisions,
              missions, routing), VFX, city generation
  models/     Missions, bikes, settings, progress, story logs
  screens/    Flutter UI screens
  services/   Storage (SharedPreferences), audio, haptics
  widgets/    Custom neon UI components
assets/audio/ Generated WAV files
docs/         Feature graphic and screenshots
tools/
  audio/      generate_audio.py: synthesizes all audio (Python stdlib)
  branding/   Renders the app icon, launch logo and feature graphic
test/         Unit, widget, layout-size and performance tests
```

Game logic (`lib/game`, `lib/models`, `lib/services`) is independent of the
UI; screens talk to the game through `ValueNotifier`s and a `GameEvent`
callback.

## Development

```sh
flutter pub get
flutter analyze
flutter test
flutter run            # simulator or device
```

Regenerate assets (outputs are committed, so this is optional):

```sh
python3 -I tools/audio/generate_audio.py
flutter test tools/branding/render_branding_test.dart
sh tools/branding/install_branding.sh
```

## Release (iOS)

1. The app is published under team `B365NP3ZV8` with bundle id
   `com.libaasmahal.thelastdelivery`. To use your own account, change the
   Team and bundle id under *Signing & Capabilities* in Xcode
   (`ios/Runner.xcworkspace`) and `teamID` in `tool/ExportOptions.plist`.
2. Bump `version:` in `pubspec.yaml` for each upload.
3. Build and upload (Xcode must be signed in to the team's Apple account):
   ```sh
   flutter build ipa --release --no-codesign
   xcodebuild -exportArchive -archivePath build/ios/archive/Runner.xcarchive \
     -exportPath build/ios/upload -exportOptionsPlist tool/ExportOptions.plist \
     -allowProvisioningUpdates
   ```
4. App Store Connect privacy label: **Data Not Collected**. No tracking.
   Export compliance: no non-exempt encryption (already set in
   `Info.plist`).

Minimum iOS version: 15.0.

## Android

Uses system fonts only (Roboto and the built-in monospace stand in for
Avenir Next and Menlo). Release builds request no permissions: the
`INTERNET` permission exists only in the debug/profile manifests, for
Flutter hot reload.

```sh
flutter build apk --release --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Release builds are signed with the debug key for local testing. Before a
Play Store upload, add your own keystore (never commit it; `*.jks`,
`*.keystore` and `key.properties` are gitignored) and change the
`applicationId` in `android/app/build.gradle.kts` if you want a different
one.

## About the developer

Made by **Sameer** ([@Sameer348](https://github.com/Sameer348)), an indie
developer building small, polished mobile games with Flutter. You can find
my other projects on my [GitHub profile](https://github.com/Sameer348).

Bug reports and ideas are welcome as
[issues](https://github.com/Sameer348/The-Last-Delivery/issues).
