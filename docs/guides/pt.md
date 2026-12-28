# Pixel Badge · Guia de integração

[v0.3.0](../../README.md) · Português · [Exemplos](#sdk)

Adicione o envio para o Pixel Badge ao menu de exportação. A galeria começa vazia. Toque em + ou forneça uma imagem do aplicativo.

Baixe a imagem no celular. Use JPEG ou PNG estático de até 32 MiB, 64 megapixels e 16.384 pixels por lado. O SDK recorta o centro em JPEG de 360 × 360 e preenche a transparência com preto.

**Tela integrada** · Adicionar arte → Conectar → Ler código QR / Inserir endereço manualmente → Enviar para o broche → Salvo no broche

**Interface própria** · O aplicativo gerencia a navegação. Use o endereço ou QR escolhido pelo usuário. Aguarde a confirmação de gravação de cada imagem antes de desconectar.

## Instalação

Coloque o repositório neste caminho e escolha uma integração por aplicativo.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## Como funciona

[![Assistir à demonstração · Bluetooth simulado](../media/device-demo.gif)](../media/device-demo.mp4)

[Assistir à demonstração · MP4 · 30 s](../media/device-demo.mp4) · Bluetooth simulado

Use + para escolher um GIF ou vídeo compatível no aparelho ou passe os bytes pela mesma API. A galeria mostra o primeiro quadro. O telefone cria um AVI sem áudio e sem internet apenas ao enviar. Mantenha o Bluetooth ativo até a confirmação da gravação. Entrada e saída limitadas a 32 MiB cada. O suporte depende do codec. No iOS, execute o script abaixo antes de instalar os pods.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Descreva o uso de Bluetooth, câmera e fotos no Info.plist. Adicione o pod local ao destino e execute pod install.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Tela integrada
BadgeDeviceView(image: data, partner: "studio")

// Interface própria
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Inclua o módulo em settings.gradle. Com uma interface própria, solicite primeiro as permissões de BadgeClient.permissions().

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

// Tela integrada
BadgeActivity.open(activity, bytes, partner = "studio")

// Interface própria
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

Use Base64 padrão com preenchimento e sem prefixo data URI. Instale o pacote e os SDKs nativos de cada plataforma e recompile o aplicativo.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Tela integrada
await Badge.open({imageBase64, partner: 'studio'});

// Interface própria
const labels = badgeLabels('pt');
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

// Tela integrada
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Interface própria
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Teste offline

Desligue a internet, mantenha o Bluetooth ligado e envie uma imagem de um celular físico. Confira o álbum antes de tentar de novo. A compra exige internet. Uso e distribuição dependem de acordo separado.

[Teste offline](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
