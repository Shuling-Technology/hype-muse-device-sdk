# Hype Muse Device SDK

[![Badge SDK](https://github.com/Shuling-Technology/hype-muse-device-sdk/actions/workflows/sdk.yml/badge.svg)](https://github.com/Shuling-Technology/hype-muse-device-sdk/actions/workflows/sdk.yml)

Add **Send to Pixel Badge** to a Flutter editor's export menu. A user can preview a design, select a badge by its printed address or QR code, and send it over Bluetooth. People who do not own a badge can visit the [Pixel Badge product page](https://hype-muse.com/product/pixel-badge/).

**Private integration preview · 0.1.0** · [Example](example/lib/main.dart) · [中文接入说明](docs/zh-CN.md) · [Hardware checks](docs/acceptance.md)

| Function | What the host supplies | Network |
| --- | --- | --- |
| Preview | Encoded still image bytes, e.g. JPEG or PNG | Offline |
| Connect and send | A user-selected badge MAC or official device QR payload | Bluetooth only |
| Product page | Optional public campaign slug | Online, on tap only |

## Quick start

Use a Flutter app with repository access. The example uses Flutter 3.50.3, CocoaPods, iOS 15+, Android API 24+, compile SDK 36 and JDK 17. Start with a physical phone and a compatible Pixel Badge. Emulators can test the interface and image processing.

```yaml
dependencies:
  hype_muse_device:
    git:
      url: https://github.com/Shuling-Technology/hype-muse-device-sdk.git
      ref: v0.1.0
```

On iOS, add a Bluetooth explanation to the host's `ios/Runner/Info.plist` and set the iOS deployment target to 15 or later. Use CocoaPods for the native bridge. The example also declares camera and photo picker purposes for its own controls.

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Connect to your Pixel Badge and send the selected artwork.</string>
```

Android declares Bluetooth permissions through the plugin manifest. The SDK requests nearby device access on Android 12+ and location permission for Bluetooth discovery on older versions. Review the merged manifest. The sample removes legacy storage and task permissions from bundled vendor libraries. If your app centralizes repositories in Gradle settings, allow the local Maven directory `android/vendor` for group `com.hypemuse.jl` or mirror it internally.

### Add a button

Pass the editor's final local export as a `Uint8List`. A cloud-based editor should finish fetching that file in the host app before calling the SDK.

```dart
import 'package:hype_muse_device/hype_muse_device.dart';

final saved = await showBadgeSheet(
  context: context,
  imageBytes: exportedPng,
  partner: 'studio_demo',
  // Optional: return the scanned text or null on cancellation.
  // scanCode: (context) => openYourQrReader(context),
);
```

Manual address entry works without a camera. The sheet shows a round preview, requests Bluetooth access only when the user chooses to send, and returns true after the device confirms the write and the user closes the success panel. Handle a FormatException if the export cannot be decoded.

### Use your own interface

```dart
final target = BadgeAddress.parse(scannedText);
if (target == null) return;
final artwork = await BadgeArtwork.prepare(exportedPng);
// Preview artwork.jpeg and obtain confirmation before sending.
await HypeMuseDevice.instance.send(
  artwork: artwork,
  device: target,
  onProgress: (stage, fraction) => updateProgress(stage, fraction),
);
```

The SDK verifies readiness for the selected badge, allows one transfer per engine, waits for the device's final write result and then disconnects. Keep the app in the foreground. Handle PlatformException and TimeoutException. A timeout leaves the outcome unknown. Ask the user to check the badge before retrying. Use one Flutter engine per app with this SDK.

### Product discovery

Use `await BadgeStore.open(partner: 'studio_demo')` from an explicit user action. The external product URL includes only the optional public partner slug and campaign labels. Do not use emails, user IDs, or device identifiers as slugs. UTM parameters support marketing attribution. The SDK does not process payments, confirm purchases, or calculate commissions.

## Data and scope

- Local center crop, 360 × 360, JPEG quality 88, 4:2:0. Transparent regions become black. The JPEG is re-encoded from pixels without source EXIF.
- One still frame, maximum 32 MiB encoded, 64 megapixels and 16,384 pixels per side. No animation, video, or remote URLs in this preview.
- The SDK requires no Hype Muse account, API token, cloud storage or network connection for transfer. Android uses a temporary app-cache JPEG for the vendor file writer. The host owns its source and any persistent library.
- Uses device libraries from the existing Hype Muse mobile integration. See [vendor notes](docs/vendor.md) before giving a third party repository or binary access.
- Run `flutter pub get`, `flutter test`, then `cd example && flutter run`. Validate on hardware before releasing.
