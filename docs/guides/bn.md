# Pixel Badge · সংযুক্তির নির্দেশিকা

[v0.3.0](../../README.md) · বাংলা · [উদাহরণ](#sdk)

এক্সপোর্ট মেনুতে Pixel Badge-এ পাঠানোর বিকল্প যোগ করুন। শুরুতে গ্যালারি খালি থাকে। + চাপুন বা অ্যাপ থেকে ছবি দিন।

আগে ফোনে ছবি নামান। স্থির JPEG বা PNG সর্বোচ্চ ৩২ MiB, ৬৪ মেগাপিক্সেল ও প্রতি পাশে ১৬৩৮৪ পিক্সেল হতে পারে। SDK মাঝখান থেকে ৩৬০ × ৩৬০ JPEG তৈরি করে এবং স্বচ্ছ অংশ কালো করে।

**প্রস্তুত স্ক্রিন** · ছবি যোগ করুন → সংযোগ করুন → QR কোড স্ক্যান করুন / নিজে ঠিকানা লিখুন → ব্যাজে পাঠান → ব্যাজে সংরক্ষিত

**নিজস্ব ইন্টারফেস** · অ্যাপ নেভিগেশন নিয়ন্ত্রণ করে। ব্যবহারকারীর বেছে নেওয়া ঠিকানা বা QR কোড দিয়ে সংযোগ করুন। প্রতিটি ছবি সংরক্ষণের নিশ্চিত বার্তার জন্য অপেক্ষা করুন এবং শেষে সংযোগ বিচ্ছিন্ন করুন।

## ইনস্টলেশন

রিপোজিটরি এখানে রাখুন এবং অ্যাপের জন্য একটি পদ্ধতি বেছে নিন।

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## কীভাবে কাজ করে

[![ডেমো দেখুন · ব্লুটুথ সংযোগটি সিমুলেটেড](../media/device-demo.gif)](../media/device-demo.mp4)

[ডেমো দেখুন · MP4 · 30 s](../media/device-demo.mp4) · ব্লুটুথ সংযোগটি সিমুলেটেড

+ দিয়ে ফোনের GIF বা সমর্থিত ভিডিও বাছুন অথবা একই API-তে ফাইলের বাইট দিন। গ্যালারিতে প্রথম ফ্রেম দেখা যায়। পাঠানোর সময় ফোন অফলাইনে শব্দহীন AVI তৈরি করে। ব্লুটুথ চালু রেখে সংরক্ষণের নিশ্চয়তার জন্য অপেক্ষা করুন। মূল ও রূপান্তরিত ফাইলের প্রতিটির সীমা 32 MiB। কোডেক অনুযায়ী সমর্থন বদলায়। iOS-এ পড ইনস্টলের আগে নিচের কমান্ড চালান।

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Info.plist-এ ব্লুটুথ, ক্যামেরা ও ছবি ব্যবহারের কারণ লিখুন। টার্গেটে স্থানীয় pod যোগ করে pod install চালান।

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// প্রস্তুত স্ক্রিন
BadgeDeviceView(image: data, partner: "studio")

// নিজস্ব ইন্টারফেস
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

settings.gradle-এ মডিউল যোগ করুন। নিজস্ব ইন্টারফেসে আগে BadgeClient.permissions() থেকে পাওয়া অনুমতি নিন।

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

// প্রস্তুত স্ক্রিন
BadgeActivity.open(activity, bytes, partner = "studio")

// নিজস্ব ইন্টারফেস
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

data URI উপসর্গ বাদ দিয়ে প্যাডিংসহ মানক Base64 ব্যবহার করুন। প্যাকেজ ও সংশ্লিষ্ট নেটিভ SDK ইনস্টল করে অ্যাপ আবার বিল্ড করুন।

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// প্রস্তুত স্ক্রিন
await Badge.open({imageBase64, partner: 'studio'});

// নিজস্ব ইন্টারফেস
const labels = badgeLabels('bn');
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

// প্রস্তুত স্ক্রিন
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// নিজস্ব ইন্টারফেস
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## অফলাইন পরীক্ষা

ইন্টারনেট বন্ধ করে ব্লুটুথ চালু রেখে ফোন থেকে ছবি পাঠান। আবার পাঠানোর আগে ব্যাজের অ্যালবাম দেখুন। কেনাকাটার জন্য ইন্টারনেট লাগে। ব্যবহার ও বিতরণে আলাদা অনুমোদন প্রয়োজন।

[অফলাইন পরীক্ষা](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
