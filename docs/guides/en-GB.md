# Pixel Badge · Integration guide

[v0.3.0](../../README.md) · English (UK) · [Examples](#sdk)

Add Send to Pixel Badge to the export menu. The gallery starts empty. Tap + to choose a favourite image or pass artwork from your app.

Download the still image to the phone first. JPEG and PNG files are limited to 32 MiB, 64 megapixels and 16,384 pixels per side. The SDK crops the centre into a 360 × 360 JPEG and fills transparent pixels with black.

**Native screen** · Add artwork → Connect → Scan QR code / Enter address manually → Send to badge → Saved to badge

**Custom UI** · The host controls navigation. For a custom UI, use the address or QR code chosen by the user. Wait for each write confirmation and disconnect when finished.

## Installation

Check out this version in the following directory. Choose one integration per app.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## How it works

[![Watch the walkthrough · Simulated Bluetooth](../media/device-demo.gif)](../media/device-demo.mp4)

[Watch the walkthrough · MP4 · 30 s](../media/device-demo.mp4) · Simulated Bluetooth

Choose a local GIF or supported video with +, or pass its bytes through the same API. The gallery shows the first frame. Only on send does the phone create a silent AVI offline. Keep Bluetooth on and wait for write confirmation. The source and output must each fit within 32 MiB. Codec support varies. For iOS, run the script below before installing pods.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Describe your Bluetooth, camera and photo access in Info.plist. Add the local pod to the target and run pod install.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Native screen
BadgeDeviceView(image: data, partner: "studio")

// Custom UI
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Include the module in settings.gradle. When using your own controls, request the permissions listed by BadgeClient.permissions() before connecting.

```groovy
// android/settings.gradle · Kotlin / React Native
include ':hypeMuseCore'
project(':hypeMuseCore').projectDir = file('../vendor/hype-muse-device-sdk/android/core')

// android/app/build.gradle · Kotlin
dependencies { implementation project(':hypeMuseCore') }
```

```kotlin
import com.hypemuse.device.BadgeActivity
import com.hypemuse.device.BadgeClient

// Native screen
BadgeActivity.open(activity, bytes, partner = "studio")

// Custom UI
fun transfer(bytes: ByteArray, code: String, finished: (Throwable?) -> Unit) {
    val client = BadgeClient.shared(activity)
    client.connect(code) { error ->
        if (error != null) finished(error)
        else client.send(bytes) { result ->
            client.disconnect()
            finished(result)
        }
    }
}
```

### [React Native](../../react-native/example/App.tsx) · 0.81.x · iOS 15.1+ / Android 24+

Use standard padded Base64 with no data URI prefix. Rebuild the native app after installing the package and the iOS and Android dependencies.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Native screen
await Badge.open({imageBase64, partner: 'studio'});

// Custom UI
const labels = badgeLabels('en-GB');
async function transfer(code: string, imageBase64: string) {
  await Badge.connect(code);
  try { await Badge.send(imageBase64); }
  finally { await Badge.disconnect(); }
}
```

### [Flutter](../../example) · Flutter 3.50.3

```yaml
# pubspec.yaml
dependencies:
  hype_muse_device:
    path: vendor/hype-muse-device-sdk
  flutter_localizations:
    sdk: flutter
```

```dart
import 'package:hype_muse_device/hype_muse_device.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// Native screen
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Custom UI
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Test offline

Switch off internet access and keep Bluetooth on. Test with a physical phone and check the badge album before retrying. Shopping needs an internet connection. Use and distribution require a separate agreement.

[Test offline](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
