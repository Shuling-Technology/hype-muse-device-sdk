# Pixel Badge · Entegrasyon kılavuzu

[v0.3.0](../../README.md) · Türkçe · [Örnekler](#sdk)

Dışa aktarma menüsüne Pixel Badge’e gönderme seçeneği ekleyin. Galeri başlangıçta boştur. + düğmesiyle ya da uygulamadan görsel ekleyin.

Önce görseli telefona indirin. Sabit JPEG veya PNG için sınırlar 32 MiB, 64 megapiksel ve kenar başına 16.384 pikseldir. SDK ortayı kırpar, saydam alanları siyah yapar ve 360 × 360 JPEG oluşturur.

**Hazır ekran** · Eser ekle → Bağlan → QR kodunu tara / Adresi elle gir → Rozete gönder → Rozete kaydedildi

**Özel arayüz** · Gezinmeyi uygulama yönetir. Kullanıcının seçtiği adres veya QR koduyla bağlanın. Her yazma işleminin onayını bekleyip bağlantıyı kesin.

## Kurulum

Depoyu aşağıdaki dizine yerleştirin ve uygulama için tek bir entegrasyon seçin.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## Nasıl çalışır

[![Tanıtımı izle · Bluetooth simülasyonu](../media/device-demo.gif)](../media/device-demo.mp4)

[Tanıtımı izle · MP4 · 30 s](../media/device-demo.mp4) · Bluetooth simülasyonu

+ ile telefondan bir GIF veya desteklenen video seçin ya da aynı API’ye dosya baytlarını iletin. Galeri ilk kareyi gösterir. Telefon yalnızca gönderim sırasında çevrimdışı ve sessiz bir AVI oluşturur. Yazma onayına kadar Bluetooth’u açık tutun. Kaynak ve çıktı dosyaları ayrı ayrı en fazla 32 MiB olabilir. Destek kodeğe bağlıdır. iOS için pod kurulumundan önce aşağıdaki betiği çalıştırın.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Bluetooth, kamera ve fotoğraf erişimini Info.plist içinde açıklayın. Hedefe yerel pod ekleyip pod install çalıştırın.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Hazır ekran
BadgeDeviceView(image: data, partner: "studio")

// Özel arayüz
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Modülü settings.gradle içine ekleyin. Kendi arayüzünüz için önce BadgeClient.permissions() izinlerini isteyin.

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

// Hazır ekran
BadgeActivity.open(activity, bytes, partner = "studio")

// Özel arayüz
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

Data URI öneki olmadan standart dolgulu Base64 kullanın. Paketi ve ilgili yerel SDK’ları kurduktan sonra uygulamayı yeniden derleyin.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Hazır ekran
await Badge.open({imageBase64, partner: 'studio'});

// Özel arayüz
const labels = badgeLabels('tr');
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

// Hazır ekran
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Özel arayüz
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Çevrimdışı test

İnterneti kapatıp Bluetooth’u açık bırakın. Gerçek telefondan gönderin ve tekrar denemeden önce rozet albümünü kontrol edin. Satın alma internet gerektirir. Kullanım ve dağıtım ayrı sözleşmeye tabidir.

[Çevrimdışı test](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
