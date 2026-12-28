# Pixel Badge · Guía de integración

[v0.3.0](../../README.md) · Español · [Ejemplos](#sdk)

Añade el envío a Pixel Badge al menú de exportación. La galería empieza vacía. Usa el botón + o pasa una imagen desde la aplicación.

Descarga primero la imagen en el teléfono. Se aceptan JPEG o PNG estáticos de hasta 32 MiB, 64 megapíxeles y 16 384 píxeles por lado. El SDK recorta el centro en un JPEG de 360 × 360 y rellena la transparencia con negro.

**Pantalla integrada** · Añadir obra → Conectar → Escanear QR / Escribir la dirección → Enviar a la insignia → Guardado en la insignia

**Interfaz propia** · La aplicación controla la navegación. Con tu propia interfaz, usa la dirección o el código QR elegido por el usuario. Espera la confirmación de cada escritura y desconecta al terminar.

## Instalación

Coloca el repositorio en la ruta indicada y elige una sola integración por aplicación.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## Cómo funciona

[![Ver la demostración · Bluetooth simulado](../media/device-demo.gif)](../media/device-demo.mp4)

[Ver la demostración · MP4 · 30 s](../media/device-demo.mp4) · Bluetooth simulado

Elige un GIF o vídeo local compatible con + o pasa los bytes a la misma API. La galería muestra el primer fotograma. Solo al enviar, el móvil crea un AVI sin sonido y sin conexión a Internet. Mantén el Bluetooth activo hasta confirmar la escritura. La entrada y la salida admiten hasta 32 MiB cada una. La compatibilidad depende del códec. En iOS ejecuta el script antes de instalar los pods.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Indica el uso de Bluetooth, cámara y fotos en Info.plist. Añade el pod local al destino y ejecuta pod install.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Pantalla integrada
BadgeDeviceView(image: data, partner: "studio")

// Interfaz propia
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Añade el módulo a settings.gradle. Con una interfaz propia, pide los permisos que devuelve BadgeClient.permissions() antes de conectar.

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

// Pantalla integrada
BadgeActivity.open(activity, bytes, partner = "studio")

// Interfaz propia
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

Usa Base64 estándar con relleno y sin prefijo data URI. Instala el paquete y los SDK nativos correspondientes y recompila la aplicación.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Pantalla integrada
await Badge.open({imageBase64, partner: 'studio'});

// Interfaz propia
const labels = badgeLabels('es');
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

// Pantalla integrada
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Interfaz propia
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Prueba sin conexión

Desactiva Internet y deja Bluetooth activo. Envía una foto desde un teléfono físico y revisa el álbum de la insignia antes de reintentar. La compra requiere Internet. El uso y la distribución requieren un acuerdo aparte.

[Prueba sin conexión](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
