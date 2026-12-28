# Hype Muse Device SDK

**Partner integration preview · v0.2.1** · [Hardware checklist](docs/acceptance.md) · [Vendor terms](docs/vendor.md)

### Integration guides

[English (US)](README.md) · [English (UK)](docs/guides/en-GB.md) · [简体中文](docs/zh-CN.md) · [繁體中文](docs/guides/zh-Hant.md) · [日本語](docs/guides/ja.md) · [한국어](docs/guides/ko.md) · [Español](docs/guides/es.md) · [Français](docs/guides/fr.md) · [Deutsch](docs/guides/de.md) · [Italiano](docs/guides/it.md) · [Português](docs/guides/pt.md) · [العربية](docs/guides/ar.md) · [हिन्दी](docs/guides/hi.md) · [বাংলা](docs/guides/bn.md) · [Bahasa Indonesia](docs/guides/id.md) · [Русский](docs/guides/ru.md) · [ไทย](docs/guides/th.md) · [Türkçe](docs/guides/tr.md) · [Tiếng Việt](docs/guides/vi.md)

Add **Send to Pixel Badge** to a creative app. Pass a local image, let the customer pick their badge, and deliver the artwork over Bluetooth. The partner controls navigation. The optional [product link](https://hype-muse.com/product/pixel-badge/) opens on a user tap.

| Host | Full Device screen | Headless | Sample |
| --- | --- | --- | --- |
| [Swift](#swift) | SwiftUI view or UIKit controller | `BadgeClient.shared` | [Xcode](ios/Sample) |
| [Kotlin](#kotlin) | `BadgeActivity.open` | `BadgeClient.shared(context)` | [Android](android/demo) |
| [React Native](#react-native) | `Badge.open` | `Badge.connect`, `send`, `disconnect` | [TypeScript](react-native/example/App.tsx) |
| [Flutter](#flutter) | `BadgeDevicePage` | `HypeMuseDevice.instance` | [Flutter](example) |

The Device screen includes a round preview, local gallery, QR or manual pairing, connection and write status, a store link and a fixed Connect / Disconnect button. Headless mode leaves the UI to the host. Platform permission dialogs can still appear.

## Languages and photos

The Device screen supports 19 locale options, including both Chinese scripts and US and UK English. The guides above cover built-in and headless integration. Pick the host language before opening Device. An unsupported locale falls back to English.

- SwiftUI follows the environment locale. For UIKit or React Native, enable the supported languages in the iOS target. Adapt the [localized permission descriptions](ios/InfoPlist.xcstrings) to the host app. The host controls system prompts.
- Android uses the app configuration. Keep the SDK languages when filtering app resources and enable `android:supportsRtl="true"` for Arabic.
- React Native opens the native screen. For custom controls, `badgeLabels('zh-Hant')` or `badgeLabels()` returns localized labels. Use stable error codes to translate custom errors.
- Flutter follows the nearest `Localizations`. Include the Flutter SDK package `flutter_localizations`, set `supportedLocales: BadgeText.supportedLocales` and `localizationsDelegates: GlobalMaterialLocalizations.delegates` on the host MaterialApp, or use the host's existing locale setup. See the [demo](example/lib/main.dart).

A fresh install has an empty gallery. Tap **+** to add a local image or pass an export to the SDK. Updating preserves the user's own imports. The round badge product image stays in the interface.

## Integration contract

- Use **one** integration and one foreground session at a time. Close it before switching between the screen and headless controls. React Native uses the native SDKs. Flutter shares their platform transports. Native apps do not need Flutter.
- Download cloud artwork in your own app first. Supply a single JPEG or PNG, up to 32 MiB, 64 MP and 16,384 pixels per side. Use a smaller export for mobile. Local processing corrects orientation, crops the center to a 360 × 360 JPEG, flattens transparency onto black and drops source metadata. Animated media and video are outside this release.
- Let the customer choose the printed Bluetooth address or official pairing QR code. Opening the screen does not send a file. A successful write callback means the transport reported completion. On timeout, inspect the badge before retrying.
- Keep Bluetooth enabled even when offline. No Hype Muse login, cloud token or internet connection is needed for a local transfer. The default gallery is temporary. The Flutter demo opts into local storage for imports. Android may stage a temporary JPEG in app cache.
- `partner` is an optional public campaign identifier with 1–48 ASCII letters, digits, underscores or hyphens. Never use a customer ID, phone number, badge address or email. Shopping needs internet. Purchases, commissions and order reporting belong to the store.

Check out this repository at `v0.2.1`. In the following examples the host project contains `vendor/hype-muse-device-sdk`. Adjust relative paths for your layout.

### iOS setup

Use CocoaPods. Target iOS 15+ for Swift and Flutter, or at least 15.1 for the React Native sample. Set the host's deployment target accordingly. Include Bluetooth usage text in the host's Info.plist and camera and photo usage text for the Device screen.

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Connect to your Pixel Badge and send artwork you select.</string>
<key>NSCameraUsageDescription</key>
<string>Scan the pairing code on your Pixel Badge.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Choose local artwork to send to your Pixel Badge.</string>
```

For Swift and React Native, add this inside the target in the host's `ios/Podfile`. Use `pod install` and open the workspace. Keep `$(inherited) -ObjC` in Other Linker Flags. The Flutter plugin includes its own transport and must be used without this additional pod.

```ruby
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

### Android setup

Use Android API 24+, compile SDK 36, JDK 17 and the Android library and Kotlin plugins. The sample uses Gradle 8.13, AGP 8.11.1 and Kotlin 2.1.21. For Kotlin and React Native add the following in the host's `android/settings.gradle` (Groovy).

```groovy
include ':hypeMuseCore'
project(':hypeMuseCore').projectDir = file('../vendor/hype-muse-device-sdk/android/core')
```

For Kotlin also add `implementation project(':hypeMuseCore')` to the app dependencies. The RN adapter already declares this dependency. Flutter uses its own plugin module.

If Gradle disallows project repositories, set `hypeMuseRepositoriesInSettings=true` in the host's `gradle.properties` and add the bundled repository to `dependencyResolutionManagement.repositories` alongside Google and Maven Central. Use the matching checkout of the SDK.

```groovy
maven {
    url = uri('../vendor/hype-muse-device-sdk/android/vendor')
    content { includeGroup 'com.hypemuse.jl' }
}
```

Review the merged manifest, especially permissions from vendor libraries. See the [Flutter sample manifest](example/android/app/src/main/AndroidManifest.xml). Android 12+ uses nearby device permissions. Earlier releases need location permission for discovery. The Device screen requests permissions as needed.

## Swift

```swift
import HypeMuse

// SwiftUI
BadgeDeviceView(image: exportedData, partner: "studio")

// UIKit, from a visible controller
present(BadgeDeviceView.controller(image: exportedData, partner: "studio"), animated: true)
```

Headless, called from a user-confirmed action. Handle thrown errors in the host.

```swift
@MainActor func sendArtwork(_ data: Data, to code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

Observe `state`, `name` and `progress` if needed. Run the sample with `cd ios/Sample && pod install && open BadgeSwift.xcworkspace`. Select your own signing team for hardware.

## Kotlin

```kotlin
import com.hypemuse.device.BadgeActivity
import com.hypemuse.device.BadgeClient

BadgeActivity.open(activity, exportedBytes, partner = "studio")
```

For headless mode request `BadgeClient.permissions()` with the host's permission launcher, then call the following on the main thread once granted. Keep a reference to the client to disconnect on teardown.

```kotlin
val client = BadgeClient.shared(activity)
client.connect(code) { error ->
    if (error != null) {
        showError(error.message)
    } else {
        client.send(exportedBytes) { failure ->
            client.disconnect()
            if (failure == null) showSaved() else showError(failure.message)
        }
    }
}
```

Provide your own result handlers. Use `client.onChange` for state and progress, then clear it when the host closes. Open `android/` in Android Studio or run `cd android && gradle :demo:assembleDebug :hypeMuseCore:testDebugUnitTest`.

## React Native

The adapter targets React Native 0.81.x, checked with 0.81.5. Install the local package from the host root. Complete the native setup for each target, then run CocoaPods and rebuild the app. The host needs a native build with the modules linked. The tarball contains the adapter only. Keep the matching native checkout.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.2.1.tgz
cd ios && pod install
```

```ts
import {Badge} from '@hypemuse/device';

// Full native screen. Resolves on launch.
await Badge.open({imageBase64, partner: 'studio'});

// Alternative headless action with an explicit device choice.
async function sendArtwork(code: string, imageBase64: string) {
  await Badge.connect(code);
  try { await Badge.send(imageBase64); }
  finally { await Badge.disconnect(); }
}
```

Use standard padded Base64 with no URI prefix or line breaks. Prefer a small local export to bound JS memory. `Badge.getState()` returns `idle`, `connecting`, `ready` or `writing`. The [example component](react-native/example/App.tsx) shows both paths. Run adapter checks with `node --test react-native/test/*.test.js` from the SDK root.

## Flutter

The package remains at repository root. The sample uses Flutter 3.50.3. No separate Swift, Kotlin or React Native dependency is needed.

```yaml
dependencies:
  hype_muse_device:
    git:
      url: https://github.com/Shuling-Technology/hype-muse-device-sdk.git
      ref: v0.2.1
```

```dart
import 'package:hype_muse_device/hype_muse_device.dart';

await Navigator.of(context).push(MaterialPageRoute<void>(
  builder: (_) => BadgeDevicePage(imageBytes: exportedPng, partner: 'studio'),
));
```

The existing `showBadgeSheet(context: context, imageBytes: exportedPng)` remains available. For a single headless transfer use the following. It disconnects automatically.

```dart
final target = BadgeAddress.parse(code);
if (target == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(exportedPng),
  device: target,
);
```

For a batch, use `final session = await HypeMuseDevice.instance.connect(target)`, await each `session.send(artwork)` and `await session.disconnect()` in `finally`. Run `flutter pub get && flutter test` at the root, then `cd example && flutter test && flutter run`.

## Maintaining translations

Edit [the source catalogs](localization), run `node tool/localize.js` and commit the generated resources. Use `node tool/localize.js --check` to verify the Flutter, Swift, Android and RN resources match. The Apple permission catalog belongs to the sample apps. Hosts should declare only the permissions they need.

## Before distribution

Run the [offline device checklist](docs/acceptance.md) with the actual target phone and badge firmware, and review the [license](LICENSE) and [bundled libraries](docs/vendor.md) before sharing the preview. The [existing license](LICENSE) requires a separate agreement for use and distribution.
