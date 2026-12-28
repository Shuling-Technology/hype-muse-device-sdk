# Pixel Badge · 導入ガイド

[v0.3.0](../../README.md) · 日本語 · [サンプル](#sdk)

書き出しメニューから作品を Pixel Badge に送れます。初回はギャラリーが空です。＋から画像を追加するか、アプリから画像を渡します。

画像を先に端末に保存します。静止画の JPEG または PNG に対応し、上限は 32 MiB、6400 万画素、一辺 16384 ピクセルです。端末内で中央を 360 × 360 の JPEG に切り抜き、透明部分を黒にします。

**標準画面** · 作品を追加 → 接続 → QR コードをスキャン / アドレスを手入力 → バッジに送信 → バッジに保存しました

**独自の画面** · 画面のナビゲーションはアプリ側で用意します。独自 UI ではユーザーが選んだアドレスまたは QR コードで接続し、画像ごとに書き込み完了を待ってから切断します。

## セットアップ

リポジトリを以下の場所に配置し、アプリに合わせて一つの方式を選びます。

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## 仕組み

[![操作デモを見る · Bluetooth 通信はシミュレーションです](../media/device-demo.gif)](../media/device-demo.mp4)

[操作デモを見る · MP4 · 30 s](../media/device-demo.mp4) · Bluetooth 通信はシミュレーションです

＋で端末の GIF や対応動画を選ぶか、同じ API にバイト列を渡します。取り込み時は先頭フレームだけを表示し、送信時に端末内で音声なしの AVI に変換します。Bluetooth を有効にしたまま書き込み完了を待ちます。変換前後それぞれ 32 MiB までです。対応はコーデックによって異なります。iOS では Pod のインストール前に以下を実行します。

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Info.plist に Bluetooth、カメラ、写真の利用目的を記載します。ターゲットにローカル pod を追加し、pod install を実行します。

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// 標準画面
BadgeDeviceView(image: data, partner: "studio")

// 独自の画面
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

settings.gradle にモジュールを登録します。独自の画面では BadgeClient.permissions() が返す権限を先にリクエストします。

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

// 標準画面
BadgeActivity.open(activity, bytes, partner = "studio")

// 独自の画面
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

画像は data URI の接頭辞を除いたパディング付き標準 Base64 で渡します。パッケージと各 OS のネイティブ SDK を導入後、アプリを再ビルドします。

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// 標準画面
await Badge.open({imageBase64, partner: 'studio'});

// 独自の画面
const labels = badgeLabels('ja');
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

// 標準画面
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// 独自の画面
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## オフラインテスト

通信をオフにし、Bluetooth をオンにした実機で送信してバッジのアルバムを確認します。タイムアウト時は再送前に確認してください。購入にはインターネットが必要です。利用と配布には別途許諾が必要です。

[オフラインテスト](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
