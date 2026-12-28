# Pixel Badge · Integrationsanleitung

[v0.3.0](../../README.md) · Deutsch · [Beispiele](#sdk)

Ergänze das Exportmenü um „An Pixel Badge senden“. Die Galerie ist anfangs leer. Füge über + ein Bild hinzu oder übergib es direkt aus der App.

Lade das Bild zuerst auf das Smartphone. Statische JPEG- oder PNG-Dateien dürfen höchstens 32 MiB, 64 Megapixel und 16.384 Pixel pro Seite haben. Das SDK erzeugt lokal einen mittigen JPEG-Ausschnitt von 360 × 360 Pixeln mit schwarzem Hintergrund.

**Integrierte Ansicht** · Motiv hinzufügen → Verbinden → QR-Code scannen / Adresse manuell eingeben → An Badge senden → Auf dem Badge gespeichert

**Eigene Oberfläche** · Die App übernimmt die Navigation. Nutze für die eigene Oberfläche die gewählte Adresse oder den QR-Code. Warte für jedes Bild auf die Schreibbestätigung und trenne anschließend die Verbindung.

## Installation

Lege das Repository im folgenden Ordner ab und wähle pro App eine Integration.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## Funktionsweise

[![Anleitung ansehen · Simulierte Bluetooth-Verbindung](../media/device-demo.gif)](../media/device-demo.mp4)

[Anleitung ansehen · MP4 · 30 s](../media/device-demo.mp4) · Simulierte Bluetooth-Verbindung

Mit + eine lokale GIF- oder unterstützte Videodatei auswählen oder die Bytes über dieselbe API übergeben. Die Galerie zeigt das erste Bild. Erst beim Senden erzeugt das Handy offline eine AVI-Datei ohne Ton. Bluetooth eingeschaltet lassen und die Schreibbestätigung abwarten. Ein- und Ausgabe dürfen jeweils höchstens 32 MiB groß sein. Die Unterstützung hängt vom Codec ab. Unter iOS vor der Pod-Installation das folgende Skript ausführen.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Beschreibe Bluetooth-, Kamera- und Fotozugriff in Info.plist. Ergänze den lokalen Pod im Target und führe pod install aus.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Integrierte Ansicht
BadgeDeviceView(image: data, partner: "studio")

// Eigene Oberfläche
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Binde das Modul in settings.gradle ein. Fordere bei eigener Oberfläche zuerst die von BadgeClient.permissions() gelieferten Berechtigungen an.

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

// Integrierte Ansicht
BadgeActivity.open(activity, bytes, partner = "studio")

// Eigene Oberfläche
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

Übergib Standard-Base64 mit Auffüllzeichen ohne Data-URI-Präfix. Installiere das Paket und die jeweiligen nativen SDKs und erstelle die App erneut.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Integrierte Ansicht
await Badge.open({imageBase64, partner: 'studio'});

// Eigene Oberfläche
const labels = badgeLabels('de');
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

// Integrierte Ansicht
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Eigene Oberfläche
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Offline-Test

Schalte das Internet aus und lasse Bluetooth an. Sende mit einem echten Smartphone und prüfe das Badge-Album vor jedem erneuten Versuch. Der Kauf benötigt Internet. Nutzung und Weitergabe erfordern eine gesonderte Vereinbarung.

[Offline-Test](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
