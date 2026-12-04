# Privacy — The Last Delivery

The Last Delivery is a fully offline game. It collects no personal data and
sends nothing off the device.

## What the game does NOT contain

- No advertising SDKs (no AdMob or any ad network)
- No analytics, crash reporting or telemetry
- No Firebase or any other backend
- No tracking, no IDFA / advertising identifier, no App Tracking Transparency prompt
- No user accounts, login or registration
- No cloud sync, online leaderboards or remote configuration
- No network requests of any kind

## What is stored, and where

| Data | Storage | Leaves device? |
|------|---------|----------------|
| Campaign progress (coins, unlocked missions, best scores, owned bikes) | `SharedPreferences` → iOS `NSUserDefaults` in the app sandbox, key `tld.progress.v1` | Never |
| Settings (music / effects volume, haptics, reduce motion, joystick size) | Same store, key `tld.settings.v1` | Never |

Deleting the app deletes this data. "New Game" overwrites progress and
Settings → "Erase progress" wipes it; both keep settings.

## Dependencies (direct)

| Package | Purpose | Network / tracking |
|---------|---------|--------------------|
| `flame` | 2D game engine | None — pure Dart rendering/game loop |
| `flame_audio` (→ `audioplayers`) | Play bundled offline sound files | The underlying player *can* stream URLs, but the game only ever passes bundled asset paths. No telemetry. |
| `shared_preferences` | Local save data | None — local key/value store |

Fonts are iOS system fonts (Avenir Next, Menlo); nothing is downloaded at runtime.

## Audio

- Every sound and music file in `assets/audio/` is synthesized locally by
  `tools/audio/generate_audio.py` (Python standard library only, fixed seed).
  No third-party, downloaded or streamed audio.
- Playback uses only `AssetSource` / `FlameAudio` asset pools; no `UrlSource`
  or other network source appears in the code.
- iOS audio session: category **ambient** (set explicitly in
  `lib/services/audio_backend.dart`). It mixes with the player's own music,
  obeys the silent switch, and never opens the microphone, so no microphone
  permission is needed. Android: game usage, no audio-focus request.
- Audio pauses when the app leaves the foreground (calls, Control Center,
  app switcher) and resumes when it returns. No background audio mode.

## iOS permissions

The app requests **no** permissions. `Info.plist` contains no
`NS*UsageDescription` keys, no `NSUserTrackingUsageDescription`, no
`SKAdNetworkItems`, and no background modes. `ITSAppUsesNonExemptEncryption`
is `false`.

## Android permissions

The release manifest (`android/app/src/main/AndroidManifest.xml`) declares
**no** `uses-permission` entries, so the release APK has no `INTERNET`
permission and cannot open network connections. Flutter's template adds
`INTERNET` only to the debug and profile manifests, for hot reload during
development. Verified on a device with `adb shell dumpsys package`: the only
permission is the signature-level
`DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` that Android generates for every
app. Progress is stored in the app's private SharedPreferences file.

## App Store privacy label

"Data Not Collected".

## Apple privacy manifest

`ios/Runner/PrivacyInfo.xcprivacy` (bundled in the app) declares:

- `NSPrivacyTracking`: false, no tracking domains
- `NSPrivacyCollectedDataTypes`: none
- Required-reason API: `UserDefaults`, reason **CA92.1** (data read and
  written only by the app itself; used for the local save)

The Flutter engine and `shared_preferences_foundation` ship their own
manifests, which are also bundled.

## Audit (Phase 6)

### Runtime dependency closure

`flutter pub deps --no-dev` resolves to Flutter, `flame` 1.38.2,
`flame_audio` 2.12.2, `audioplayers` 6.8.1, `shared_preferences` and their
support packages (`path_provider`, `uuid`, `crypto`, `http`, `synchronized`,
`ordered_set`, `vector_math`, ...). None is an ads, analytics, crash
reporting or tracking SDK.

- **`http` (pulled in by `audioplayers`)**: only called by
  `AudioCache.fetchToMemory` when running **on the web** (`kIsWeb`) to warm
  the browser cache. On iOS the same method loads bytes from the app bundle
  (`rootBundle`) and writes a temp file; the web branch never runs.
- **`uuid`**: generates local player ids for audio players. Nothing leaves
  the device.
- **`path_provider`**: temp directory for decoded audio files.

### Native iOS code in the app

| Binary | Source | Notes |
|--------|--------|-------|
| `Runner` | `AppDelegate.swift`, `SceneDelegate.swift` | Stock Flutter templates, no custom native code |
| `Flutter.framework` | Flutter engine | Links WebKit/Security for engine features (platform views, text input); no networking initiated by the app |
| `audioplayers_darwin` 6.5.0 | AVFoundation player | Plays `file://` paths we give it. It *can* open remote URLs, but the game never passes one. Its audio-category table references the `record` constants; the game only ever sets `ambient` and never requests microphone permission (there is no `NSMicrophoneUsageDescription`, so iOS could not prompt anyway) |
| `shared_preferences_foundation` 2.5.7 | `UserDefaults` wrapper | Local only |
| `objective_c` | Dart FFI bridge | No I/O of its own |

`libswiftCoreLocation.dylib` appears in the Swift runtime list because
the Swift compiler links overlays automatically; the CoreLocation framework
itself is not linked and no location API is called.

### Release binary checks (`flutter build ios --release`)

- Imported symbols of every binary scanned for `ASIdentifierManager`,
  `ATTrackingManager`, `advertisingIdentifier`, `SKAdNetwork`,
  `requestRecordPermission`, CoreLocation, Contacts and Photos APIs:
  **none** (only the `AVAudioSessionCategoryRecord` constant noted above).
- Compiled Dart code (`App.framework`) scanned for URLs: only Flutter
  documentation links inside framework error messages. No SDK names
  (Firebase, AdMob, analytics, Crashlytics, Facebook, ...); the single
  "analytics" match is the game's own Settings text.
- `Info.plist`: no usage-description keys, no tracking keys, no background
  modes, no App Transport Security exceptions.

### Earlier phases

- Phase 1: dependencies selected; Info.plist reviewed.
- Phase 4: audio added. `lib/` scanned for `http`, `Uri`, `Socket`,
  `HttpClient` and `UrlSource`; none found. Audio session verified on the
  iOS Simulator (ambient, no microphone).
- Phase 5: settings added (local only, see table above).
