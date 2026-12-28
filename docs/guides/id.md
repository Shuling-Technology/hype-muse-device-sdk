# Pixel Badge · Panduan integrasi

[v0.3.0](../../README.md) · Bahasa Indonesia · [Contoh](#sdk)

Tambahkan pengiriman ke Pixel Badge pada menu ekspor. Galeri awal kosong. Ketuk + atau kirim gambar langsung dari aplikasi.

Unduh gambar ke ponsel terlebih dahulu. Gunakan JPEG atau PNG statis hingga 32 MiB, 64 megapiksel dan 16.384 piksel per sisi. SDK memotong bagian tengah menjadi JPEG 360 × 360 dengan latar hitam.

**Layar bawaan** · Tambah karya → Hubungkan → Pindai kode QR / Masukkan alamat manual → Kirim ke lencana → Disimpan di lencana

**Antarmuka sendiri** · Navigasi diatur aplikasi. Gunakan alamat atau kode QR pilihan pengguna. Tunggu konfirmasi penulisan setiap gambar lalu putuskan koneksi.

## Pemasangan

Letakkan repositori di lokasi berikut dan pilih satu integrasi untuk setiap aplikasi.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## Cara kerja

[![Tonton panduan · Simulasi Bluetooth](../media/device-demo.gif)](../media/device-demo.mp4)

[Tonton panduan · MP4 · 30 s](../media/device-demo.mp4) · Simulasi Bluetooth

Gunakan + untuk memilih GIF atau video yang didukung dari ponsel atau kirim byte melalui API yang sama. Galeri menampilkan bingkai pertama. Ponsel membuat AVI tanpa suara secara luring hanya saat mengirim. Aktifkan Bluetooth hingga penyimpanan dikonfirmasi. Batas berkas sumber dan hasil masing-masing 32 MiB. Dukungan bergantung pada kodek. Di iOS jalankan skrip di bawah sebelum memasang pod.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Jelaskan penggunaan Bluetooth, kamera dan foto di Info.plist. Tambahkan pod lokal ke target dan jalankan pod install.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Layar bawaan
BadgeDeviceView(image: data, partner: "studio")

// Antarmuka sendiri
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Tambahkan modul di settings.gradle. Untuk antarmuka sendiri, minta izin dari BadgeClient.permissions() terlebih dahulu.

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

// Layar bawaan
BadgeActivity.open(activity, bytes, partner = "studio")

// Antarmuka sendiri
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

Gunakan Base64 standar dengan padding tanpa awalan data URI. Pasang paket beserta SDK asli platform lalu bangun ulang aplikasi.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Layar bawaan
await Badge.open({imageBase64, partner: 'studio'});

// Antarmuka sendiri
const labels = badgeLabels('id');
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

// Layar bawaan
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Antarmuka sendiri
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Uji offline

Matikan internet, biarkan Bluetooth aktif, lalu kirim dari ponsel asli. Periksa album lencana sebelum mencoba lagi. Pembelian memerlukan internet. Penggunaan dan distribusi perlu perjanjian terpisah.

[Uji offline](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
