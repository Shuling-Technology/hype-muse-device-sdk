# Pixel Badge · इंटीग्रेशन गाइड

[v0.3.0](../../README.md) · हिन्दी · [उदाहरण](#sdk)

एक्सपोर्ट मेनू में Pixel Badge पर भेजने का विकल्प जोड़ें। शुरुआत में गैलरी खाली है। + दबाएँ या ऐप से तस्वीर दें।

पहले फ़ाइल फ़ोन पर डाउनलोड करें। स्थिर JPEG या PNG की सीमा 32 MiB, 64 मेगापिक्सेल और हर तरफ 16384 पिक्सेल है। SDK बीच से काटकर 360 × 360 JPEG बनाता है और पारदर्शी हिस्सों को काला करता है।

**तैयार स्क्रीन** · कलाकृति जोड़ें → कनेक्ट करें → QR कोड स्कैन करें / पता खुद दर्ज करें → बैज पर भेजें → बैज में सहेजा गया

**अपना इंटरफ़ेस** · नेविगेशन ऐप संभालता है। उपयोगकर्ता के चुने पते या QR कोड से कनेक्ट करें। हर तस्वीर सहेजे जाने की पुष्टि के बाद ही आगे बढ़ें और अंत में डिस्कनेक्ट करें।

## इंस्टॉलेशन

रिपॉज़िटरी यहाँ रखें और ऐप के लिए सिर्फ़ एक तरीका चुनें।

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## यह कैसे काम करता है

[![डेमो देखें · ब्लूटूथ कनेक्शन का सिमुलेशन](../media/device-demo.gif)](../media/device-demo.mp4)

[डेमो देखें · MP4 · 30 s](../media/device-demo.mp4) · ब्लूटूथ कनेक्शन का सिमुलेशन

+ से फ़ोन पर GIF या समर्थित वीडियो चुनें या उसी API को फ़ाइल के बाइट दें। गैलरी में पहला फ़्रेम दिखता है। भेजते समय ही फ़ोन ऑफ़लाइन बिना आवाज़ की AVI फ़ाइल बनाता है। ब्लूटूथ चालू रखें और सहेजने की पुष्टि की प्रतीक्षा करें। इनपुट और आउटपुट की सीमा अलग-अलग 32 MiB है। समर्थन कोडेक पर निर्भर है। iOS पर पॉड इंस्टॉल करने से पहले नीचे की कमांड चलाएँ।

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Info.plist में ब्लूटूथ, कैमरा और फ़ोटो के इस्तेमाल की वजह लिखें। टारगेट में स्थानीय pod जोड़कर pod install चलाएँ।

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// तैयार स्क्रीन
BadgeDeviceView(image: data, partner: "studio")

// अपना इंटरफ़ेस
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

settings.gradle में मॉड्यूल जोड़ें। अपना इंटरफ़ेस इस्तेमाल करने से पहले BadgeClient.permissions() से मिली अनुमतियाँ माँगें।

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

// तैयार स्क्रीन
BadgeActivity.open(activity, bytes, partner = "studio")

// अपना इंटरफ़ेस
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

मानक Base64 में पैडिंग रखें और data URI उपसर्ग हटाएँ। पैकेज और संबंधित नेटिव SDK इंस्टॉल करके ऐप दोबारा बनाएँ।

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// तैयार स्क्रीन
await Badge.open({imageBase64, partner: 'studio'});

// अपना इंटरफ़ेस
const labels = badgeLabels('hi');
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

// तैयार स्क्रीन
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// अपना इंटरफ़ेस
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## ऑफ़लाइन जाँच

इंटरनेट बंद करें, ब्लूटूथ चालू रखें और फ़ोन से तस्वीर भेजें। फिर भेजने से पहले बैज का एल्बम देखें। खरीदारी के लिए इंटरनेट और उपयोग व वितरण के लिए अलग अनुमति चाहिए।

[ऑफ़लाइन जाँच](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
