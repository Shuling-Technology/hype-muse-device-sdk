# Pixel Badge · 快速接入

[v0.3.0](../../README.md) · 繁體中文 · [範例](#sdk)

在作品匯出選單加入「傳送到 Pixel Badge」。範例的作品庫預設為空，請輕點加號或由宿主 App 傳入圖片。

先將作品下載至手機。靜態 JPEG 或 PNG 上限 32 MiB、6400 萬像素、單邊 16384 像素。SDK 在本機居中裁切為 360 × 360 JPEG，透明處補黑。

**完整頁面** · 加入作品 → 連線 → 掃描 QR 碼 / 手動輸入位址 → 傳送到徽章 → 已儲存到徽章

**自訂介面** · 完整頁面由宿主提供導覽。無介面接入時，先讓使用者選擇徽章位址或掃描配對碼，逐張等候寫入確認，最後中斷連線。

## 安裝

將程式碼放在宿主專案的下列路徑，只選擇一種接入方式。

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## 工作原理

[![觀看操作示範 · 藍牙連線與回執為模擬](../media/device-demo.gif)](../media/device-demo.mp4)

[觀看操作示範 · MP4 · 30 s](../media/device-demo.mp4) · 藍牙連線與回執為模擬

點「＋」選取本機 GIF 或支援的影片，也可沿用原介面傳入檔案內容。匯入時只擷取首幀，傳送時才在手機離線轉成無聲 AVI。保持藍牙開啟並等待徽章確認寫入。來源和輸出各自上限 32 MiB，能否解碼取決於實際編碼。iOS 請在安裝 Pods 前執行下方指令。

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

在 Info.plist 說明藍牙、相機及相簿用途。將本機 pod 加入 target 後執行 pod install。

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// 完整頁面
BadgeDeviceView(image: data, partner: "studio")

// 自訂介面
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

在 settings.gradle 加入模組。自行設計介面時，請先申請 BadgeClient.permissions() 所需權限。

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

// 完整頁面
BadgeActivity.open(activity, bytes, partner = "studio")

// 自訂介面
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

使用含填充字元的標準 Base64，移除 data URI 前綴。安裝套件和對應的 iOS、Android 原生 SDK 後，重新建置 App。

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// 完整頁面
await Badge.open({imageBase64, partner: 'studio'});

// 自訂介面
const labels = badgeLabels('zh-Hant');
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

// 完整頁面
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// 自訂介面
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## 離線測試

關閉網路並保持藍牙開啟，在實機上傳送一張照片並查看徽章相簿。逾時請先檢查相簿再重試。購買時才需要網路。使用及分發須另行取得授權。

[離線測試](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
