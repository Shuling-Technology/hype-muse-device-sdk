# Pixel Badge · Guida all’integrazione

[v0.3.0](../../README.md) · Italiano · [Esempi](#sdk)

Aggiungi l’invio a Pixel Badge al menu di esportazione. La galleria parte vuota. Usa + o passa un’immagine dall’app.

Scarica prima l’immagine sul telefono. JPEG o PNG statico fino a 32 MiB, 64 megapixel e 16.384 pixel per lato. Il ritaglio centrale diventa un JPEG 360 × 360 con le aree trasparenti in nero.

**Schermata integrata** · Aggiungi opera → Connetti → Scansiona il QR / Inserisci l’indirizzo → Invia al badge → Salvato sul badge

**Interfaccia personalizzata** · L’app gestisce la navigazione. Con la tua interfaccia usa l’indirizzo o il QR scelto dall’utente, attendi la conferma di ogni scrittura e disconnetti il badge.

## Installazione

Colloca il repository qui e scegli una sola integrazione per app.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## Come funziona

[![Guarda la demo · Bluetooth simulato](../media/device-demo.gif)](../media/device-demo.mp4)

[Guarda la demo · MP4 · 30 s](../media/device-demo.mp4) · Bluetooth simulato

Usa + per scegliere una GIF o un video compatibile sul telefono, oppure passa i byte alla stessa API. La galleria mostra il primo fotogramma. Solo all’invio il telefono crea offline un AVI senza audio. Lascia attivo il Bluetooth e attendi la conferma di scrittura. Massimo 32 MiB per ciascun file prima e dopo la conversione. Il supporto dipende dal codec. Su iOS esegui lo script prima di installare i pod.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Descrivi l’uso di Bluetooth, fotocamera e foto in Info.plist. Aggiungi il pod locale al target ed esegui pod install.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Schermata integrata
BadgeDeviceView(image: data, partner: "studio")

// Interfaccia personalizzata
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Aggiungi il modulo in settings.gradle. Con una tua interfaccia richiedi prima le autorizzazioni di BadgeClient.permissions().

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

// Schermata integrata
BadgeActivity.open(activity, bytes, partner = "studio")

// Interfaccia personalizzata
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

Usa Base64 standard con riempimento senza prefisso data URI. Installa il pacchetto e gli SDK nativi necessari e ricompila l’app.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Schermata integrata
await Badge.open({imageBase64, partner: 'studio'});

// Interfaccia personalizzata
const labels = badgeLabels('it');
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

// Schermata integrata
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Interfaccia personalizzata
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Prova offline

Disattiva Internet, lascia attivo il Bluetooth e invia da un telefono reale. Controlla l’album del badge prima di riprovare. L’acquisto richiede Internet. Uso e distribuzione richiedono un accordo separato.

[Prova offline](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
