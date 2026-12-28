# Pixel Badge · 연동 가이드

[v0.3.0](../../README.md) · 한국어 · [예제](#sdk)

내보내기 메뉴에서 작품을 Pixel Badge로 보낼 수 있습니다. 처음에는 갤러리가 비어 있습니다. 더하기 버튼으로 사진을 추가하거나 앱에서 이미지를 전달하세요.

작품을 먼저 휴대폰에 저장하세요. 정지 JPEG 또는 PNG 파일의 한도는 32 MiB, 6400만 화소, 한 변 16384픽셀입니다. 기기에서 중앙을 잘라 360 × 360 JPEG로 만들고 투명한 부분을 검게 채웁니다.

**기본 화면** · 작품 추가 → 연결 → QR 코드 스캔 / 주소 직접 입력 → 배지로 전송 → 배지에 저장됨

**자체 UI** · 화면 탐색은 앱에서 담당합니다. 자체 UI에서는 사용자가 선택한 주소나 QR 코드로 연결하고 이미지마다 저장 확인을 기다린 뒤 연결을 해제하세요.

## 설치

저장소를 아래 위치에 놓고 앱에 맞는 연동 방식 하나를 선택하세요.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## 작동 방식

[![사용 영상 보기 · 블루투스 연결은 모의 시연입니다](../media/device-demo.gif)](../media/device-demo.mp4)

[사용 영상 보기 · MP4 · 30 s](../media/device-demo.mp4) · 블루투스 연결은 모의 시연입니다

＋로 기기에 저장된 GIF나 지원되는 영상을 선택하거나 같은 API에 파일 바이트를 전달하세요. 가져올 때 첫 프레임만 표시하고 보낼 때 휴대폰에서 오프라인으로 무음 AVI를 만듭니다. 블루투스를 켜 두고 저장 확인을 기다리세요. 원본과 출력은 각각 최대 32 MiB이며 코덱에 따라 지원 여부가 달라집니다. iOS에서는 Pod 설치 전에 아래 명령을 실행하세요.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Info.plist에 블루투스, 카메라, 사진 사용 목적을 적으세요. 대상에 로컬 pod를 추가한 뒤 pod install을 실행하세요.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// 기본 화면
BadgeDeviceView(image: data, partner: "studio")

// 자체 UI
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

settings.gradle에 모듈을 추가하세요. 자체 화면을 쓸 때는 BadgeClient.permissions()의 권한을 먼저 요청하세요.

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

// 기본 화면
BadgeActivity.open(activity, bytes, partner = "studio")

// 자체 UI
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

data URI 접두사 없이 패딩을 포함한 표준 Base64를 사용하세요. 패키지와 각 운영체제의 네이티브 SDK를 설치한 뒤 앱을 다시 빌드하세요.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// 기본 화면
await Badge.open({imageBase64, partner: 'studio'});

// 자체 UI
const labels = badgeLabels('ko');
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

// 기본 화면
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// 자체 UI
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## 오프라인 테스트

인터넷을 끄고 블루투스를 켠 실제 휴대폰으로 전송한 뒤 배지 앨범을 확인하세요. 시간 초과 시 다시 보내기 전에 앨범을 확인하세요. 구매에는 인터넷이 필요합니다. 사용 및 배포는 별도 허가가 필요합니다.

[오프라인 테스트](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
