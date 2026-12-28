# Pixel Badge · دليل التكامل

[v0.3.0](../../README.md) · العربية · [أمثلة](#sdk)

أضف خيار الإرسال إلى Pixel Badge في قائمة التصدير. يبدأ المعرض فارغًا. اضغط على + أو مرّر الصورة من تطبيقك.

نزّل الصورة إلى الهاتف أولًا. يقبل SDK صور JPEG أو PNG الثابتة حتى 32 MiB و64 ميغابكسل و16384 بكسل لكل ضلع. يقتص الوسط محليًا إلى JPEG بحجم 360 × 360 ويملأ الشفافية بالأسود.

**الشاشة المدمجة** · إضافة عمل → اتصال → مسح رمز QR / إدخال العنوان يدويًا → إرسال إلى الشارة → تم الحفظ على الشارة

**واجهة مخصصة** · يتولى التطبيق التنقل. استخدم عنوان الشارة أو رمز QR الذي يختاره المستخدم. انتظر تأكيد حفظ كل صورة ثم اقطع الاتصال.

## التثبيت

ضع المستودع في هذا المسار واختر طريقة تكامل واحدة للتطبيق.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## آلية العمل

[![شاهد العرض · اتصال بلوتوث محاكى](../media/device-demo.gif)](../media/device-demo.mp4)

[شاهد العرض · MP4 · 30 s](../media/device-demo.mp4) · اتصال بلوتوث محاكى

اختر ملف GIF أو فيديو مدعومًا من الهاتف عبر زر + أو مرّر البايتات عبر الواجهة نفسها. يظهر الإطار الأول في المعرض. عند الإرسال فقط يحوّل الهاتف الملف محليًا إلى AVI بلا صوت أو إنترنت. أبقِ البلوتوث مفعّلًا حتى تأكيد الحفظ. الحد الأقصى لكل ملف قبل التحويل وبعده 32 MiB. يعتمد الدعم على الترميز. في iOS شغّل الأمر أدناه قبل تثبيت الحزم.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

وضّح سبب استخدام البلوتوث والكاميرا والصور في Info.plist. أضف الحزمة المحلية إلى الهدف ثم شغّل pod install.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// الشاشة المدمجة
BadgeDeviceView(image: data, partner: "studio")

// واجهة مخصصة
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

أضف الوحدة إلى settings.gradle. عند استخدام واجهتك الخاصة اطلب الأذونات التي تُرجعها BadgeClient.permissions() أولًا. فعّل android:supportsRtl في التطبيق.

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

// الشاشة المدمجة
BadgeActivity.open(activity, bytes, partner = "studio")

// واجهة مخصصة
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

استخدم Base64 القياسي مع الحشو وبدون بادئة data URI. ثبّت الحزمة ومكتبات النظام الأصلية لكل منصة ثم أعد بناء التطبيق.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// الشاشة المدمجة
await Badge.open({imageBase64, partner: 'studio'});

// واجهة مخصصة
const labels = badgeLabels('ar');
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

// الشاشة المدمجة
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// واجهة مخصصة
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## اختبار دون إنترنت

أوقف الإنترنت وأبقِ البلوتوث مفعّلًا ثم أرسل من هاتف حقيقي. افحص ألبوم الشارة قبل إعادة المحاولة. يتطلب الشراء اتصالًا بالإنترنت. يحتاج الاستخدام والتوزيع إلى اتفاق منفصل.

[اختبار دون إنترنت](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
