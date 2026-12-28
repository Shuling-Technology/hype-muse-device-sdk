# Pixel Badge · Guide d’intégration

[v0.3.0](../../README.md) · Français · [Exemples](#sdk)

Ajoutez l’envoi vers Pixel Badge au menu d’export. La galerie est vide au premier lancement. Utilisez le bouton + ou fournissez une image depuis l’application.

Téléchargez d’abord l’image sur le téléphone. Limites pour un JPEG ou PNG fixe : 32 Mio, 64 mégapixels et 16 384 pixels par côté. Le SDK recadre le centre en JPEG 360 × 360 et remplace la transparence par du noir.

**Écran intégré** · Ajouter une œuvre → Connecter → Scanner le QR code / Saisir l’adresse → Envoyer au badge → Enregistré sur le badge

**Interface personnalisée** · L’application gère la navigation. Avec votre propre interface, utilisez l’adresse ou le QR code choisi par la personne. Attendez la confirmation de chaque écriture puis déconnectez le badge.

## Installation

Placez le dépôt à cet emplacement et choisissez une seule intégration par application.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## Fonctionnement

[![Voir la démonstration · Bluetooth simulé](../media/device-demo.gif)](../media/device-demo.mp4)

[Voir la démonstration · MP4 · 30 s](../media/device-demo.mp4) · Bluetooth simulé

Avec +, choisissez un GIF ou une vidéo compatible sur le téléphone, ou passez les octets via la même API. La galerie affiche la première image. Le téléphone crée un AVI sans son hors ligne uniquement à l’envoi. Gardez le Bluetooth actif et attendez la confirmation d’écriture. Limite de 32 Mio par fichier avant et après conversion. La prise en charge dépend du codec. Sous iOS, exécutez le script ci-dessous avant d’installer les pods.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Expliquez l’accès au Bluetooth, à la caméra et aux photos dans Info.plist. Ajoutez le pod local à la cible puis lancez pod install.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Écran intégré
BadgeDeviceView(image: data, partner: "studio")

// Interface personnalisée
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Ajoutez le module à settings.gradle. Avec votre propre interface, demandez au préalable les autorisations renvoyées par BadgeClient.permissions().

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

// Écran intégré
BadgeActivity.open(activity, bytes, partner = "studio")

// Interface personnalisée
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

Utilisez du Base64 standard avec remplissage sans préfixe data URI. Installez le paquet et les SDK natifs correspondants, puis recompilez l’application.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Écran intégré
await Badge.open({imageBase64, partner: 'studio'});

// Interface personnalisée
const labels = badgeLabels('fr');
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

// Écran intégré
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Interface personnalisée
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Test hors ligne

Coupez Internet, gardez le Bluetooth actif et vérifiez l’album du badge après l’envoi depuis un vrai téléphone. En cas de délai dépassé, vérifiez avant de réessayer. L’achat nécessite Internet. Utilisation et distribution soumises à un accord distinct.

[Test hors ligne](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
