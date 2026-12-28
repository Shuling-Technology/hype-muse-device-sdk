# Pixel Badge · คู่มือการเชื่อมต่อ

[v0.3.0](../../README.md) · ไทย · [ตัวอย่าง](#sdk)

เพิ่มคำสั่งส่งไปยัง Pixel Badge ในเมนูส่งออก คลังภาพจะว่างในครั้งแรก กด + หรือส่งภาพจากแอปได้เลย

ดาวน์โหลดภาพลงโทรศัพท์ก่อน ใช้ภาพนิ่ง JPEG หรือ PNG ไม่เกิน 32 MiB และ 64 ล้านพิกเซล แต่ละด้านไม่เกิน 16384 พิกเซล SDK จะครอบตรงกลางเป็น JPEG 360 × 360 และเติมสีดำในส่วนที่โปร่งใส

**หน้าจอสำเร็จรูป** · เพิ่มผลงาน → เชื่อมต่อ → สแกน QR Code / กรอกที่อยู่เอง → ส่งไปยังเข็มกลัด → บันทึกลงเข็มกลัดแล้ว

**หน้าจอของคุณเอง** · แอปหลักจัดการการนำทาง ใช้ที่อยู่หรือ QR Code ที่ผู้ใช้เลือก รอให้ยืนยันการบันทึกแต่ละภาพแล้วจึงตัดการเชื่อมต่อ

## การติดตั้ง

วางโค้ดในตำแหน่งด้านล่างและเลือกวิธีเชื่อมต่อเพียงหนึ่งวิธีต่อแอป

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## หลักการทำงาน

[![ดูวิดีโอสาธิต · จำลองการเชื่อมต่อบลูทูธ](../media/device-demo.gif)](../media/device-demo.mp4)

[ดูวิดีโอสาธิต · MP4 · 30 s](../media/device-demo.mp4) · จำลองการเชื่อมต่อบลูทูธ

แตะ + เพื่อเลือก GIF หรือวิดีโอที่รองรับจากเครื่อง หรือส่งไบต์ผ่าน API เดิม แกลเลอรีจะแสดงเฟรมแรก โทรศัพท์จะแปลงเป็น AVI แบบไม่มีเสียงโดยไม่ใช้อินเทอร์เน็ตเมื่อส่งเท่านั้น เปิดบลูทูธไว้จนยืนยันการบันทึก ไฟล์ต้นฉบับและไฟล์ที่แปลงแล้วต้องไม่เกินไฟล์ละ 32 MiB ขึ้นอยู่กับตัวแปลงสัญญาณ สำหรับ iOS ให้เรียกใช้คำสั่งด้านล่างก่อนติดตั้งพ็อด

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

ระบุเหตุผลการใช้บลูทูธ กล้อง และรูปภาพใน Info.plist เพิ่ม pod ในเครื่องลงใน target แล้วรัน pod install

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// หน้าจอสำเร็จรูป
BadgeDeviceView(image: data, partner: "studio")

// หน้าจอของคุณเอง
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

เพิ่มโมดูลใน settings.gradle หากใช้หน้าจอของคุณเอง ให้ขอสิทธิ์จาก BadgeClient.permissions() ก่อน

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

// หน้าจอสำเร็จรูป
BadgeActivity.open(activity, bytes, partner = "studio")

// หน้าจอของคุณเอง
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

ใช้ Base64 มาตรฐานที่มี padding โดยไม่ใส่คำนำหน้า data URI ติดตั้งแพ็กเกจและ SDK ของแต่ละแพลตฟอร์มแล้วสร้างแอปใหม่

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// หน้าจอสำเร็จรูป
await Badge.open({imageBase64, partner: 'studio'});

// หน้าจอของคุณเอง
const labels = badgeLabels('th');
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

// หน้าจอสำเร็จรูป
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// หน้าจอของคุณเอง
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## ทดสอบออฟไลน์

ปิดอินเทอร์เน็ตแต่เปิดบลูทูธไว้ ลองส่งจากโทรศัพท์จริง ตรวจดูอัลบั้มของเข็มกลัดก่อนส่งซ้ำ การซื้อต้องเชื่อมต่ออินเทอร์เน็ต การใช้งานและเผยแพร่ต้องได้รับอนุญาตแยกต่างหาก

[ทดสอบออฟไลน์](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
