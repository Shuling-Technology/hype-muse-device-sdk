# Pixel Badge · Руководство по интеграции

[v0.3.0](../../README.md) · Русский · [Примеры](#sdk)

Добавьте отправку на Pixel Badge в меню экспорта. При первом запуске галерея пуста. Нажмите «+» или передайте изображение из приложения.

Сначала загрузите файл на телефон. Статичные JPEG и PNG до 32 МиБ, 64 мегапикселей и 16 384 пикселей по каждой стороне. SDK вырезает центральный квадрат и создаёт JPEG 360 × 360 с чёрным фоном.

**Готовый экран** · Добавить работу → Подключить → Сканировать QR-код / Ввести адрес вручную → Отправить на значок → Сохранено на значке

**Свой интерфейс** · Навигацией управляет приложение. Подключитесь по адресу или QR-коду, выбранному пользователем. Дождитесь подтверждения записи каждого файла и отключитесь.

## Установка

Поместите репозиторий в указанный каталог и выберите один способ интеграции.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## Как это работает

[![Посмотреть видео · Имитация Bluetooth](../media/device-demo.gif)](../media/device-demo.mp4)

[Посмотреть видео · MP4 · 30 s](../media/device-demo.mp4) · Имитация Bluetooth

Нажмите + и выберите GIF или поддерживаемое видео на телефоне либо передайте байты через тот же API. В галерее виден первый кадр. Только при отправке телефон без интернета создаёт AVI без звука. Не выключайте Bluetooth до подтверждения записи. Исходный и готовый файлы должны быть не больше 32 МиБ каждый. Поддержка зависит от кодека. Для iOS выполните скрипт до установки зависимостей CocoaPods.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Опишите доступ к Bluetooth, камере и фото в Info.plist. Добавьте локальный pod в целевую сборку и выполните pod install.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Готовый экран
BadgeDeviceView(image: data, partner: "studio")

// Свой интерфейс
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Добавьте модуль в settings.gradle. Для своего интерфейса сначала запросите разрешения из BadgeClient.permissions().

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

// Готовый экран
BadgeActivity.open(activity, bytes, partner = "studio")

// Свой интерфейс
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

Используйте стандартный Base64 с заполнением без префикса data URI. Установите пакет и соответствующие нативные SDK, затем пересоберите приложение.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Готовый экран
await Badge.open({imageBase64, partner: 'studio'});

// Свой интерфейс
const labels = badgeLabels('ru');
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

// Готовый экран
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Свой интерфейс
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Проверка без сети

Отключите интернет, оставьте Bluetooth включённым и отправьте фото с реального телефона. Перед повтором проверьте альбом значка. Для покупки нужен интернет. Использование и распространение требуют отдельного соглашения.

[Проверка без сети](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
