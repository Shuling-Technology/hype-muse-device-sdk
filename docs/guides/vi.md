# Pixel Badge · Hướng dẫn tích hợp

[v0.3.0](../../README.md) · Tiếng Việt · [Ví dụ](#sdk)

Thêm tùy chọn gửi đến Pixel Badge vào trình đơn xuất ảnh. Thư viện ban đầu trống. Nhấn + hoặc truyền ảnh từ ứng dụng.

Tải ảnh xuống điện thoại trước. Hỗ trợ JPEG hoặc PNG tĩnh tối đa 32 MiB, 64 megapixel và 16.384 pixel mỗi cạnh. SDK cắt phần giữa thành JPEG 360 × 360 và tô đen vùng trong suốt.

**Màn hình có sẵn** · Thêm tác phẩm → Kết nối → Quét mã QR / Nhập địa chỉ thủ công → Gửi đến huy hiệu → Đã lưu vào huy hiệu

**Giao diện riêng** · Ứng dụng quản lý điều hướng. Kết nối bằng địa chỉ hoặc mã QR người dùng chọn. Chờ xác nhận ghi từng ảnh rồi ngắt kết nối.

## Cài đặt

Đặt kho mã ở đường dẫn dưới đây và chọn một cách tích hợp cho ứng dụng.

```sh
git clone --branch v0.3.0 --depth 1 https://github.com/Shuling-Technology/hype-muse-device-sdk.git vendor/hype-muse-device-sdk
```

## Cách hoạt động

[![Xem hướng dẫn · Mô phỏng Bluetooth](../media/device-demo.gif)](../media/device-demo.mp4)

[Xem hướng dẫn · MP4 · 30 s](../media/device-demo.mp4) · Mô phỏng Bluetooth

Nhấn + để chọn GIF hoặc video được hỗ trợ trên điện thoại hoặc truyền dữ liệu qua cùng API. Thư viện hiển thị khung hình đầu tiên. Chỉ khi gửi, điện thoại mới tạo AVI không âm thanh khi ngoại tuyến. Bật Bluetooth cho đến khi có xác nhận ghi. Tệp nguồn và đầu ra mỗi tệp tối đa 32 MiB. Khả năng hỗ trợ tùy bộ giải mã. Với iOS, chạy lệnh bên dưới trước khi cài đặt pod.

`GIF / MP4 / MOV / MKV / WebM / AVI / …` → `360 × 360 · 15 fps · MJPEG AVI · yuvj420p`

```sh
# iOS · Swift / Flutter / React Native
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

## SDK

### [Swift](../../ios/Sample) · iOS 15+

Giải thích quyền Bluetooth, máy ảnh và ảnh trong Info.plist. Thêm pod cục bộ vào target rồi chạy pod install.

```ruby
# ios/Podfile · Swift / React Native
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

`NSBluetoothAlwaysUsageDescription` · `NSCameraUsageDescription` · `NSPhotoLibraryUsageDescription`

```swift
import HypeMuse

// Màn hình có sẵn
BadgeDeviceView(image: data, partner: "studio")

// Giao diện riêng
@MainActor func transfer(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

### [Kotlin](../../android/demo) · Android 24+ · compileSdk 36 · JDK 17

Thêm mô-đun vào settings.gradle. Nếu tự thiết kế giao diện, hãy xin các quyền do BadgeClient.permissions() trả về trước.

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

// Màn hình có sẵn
BadgeActivity.open(activity, bytes, partner = "studio")

// Giao diện riêng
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

Dùng Base64 chuẩn có ký tự đệm, bỏ tiền tố data URI. Cài gói và SDK gốc cho từng nền tảng rồi biên dịch lại ứng dụng.

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
(cd ios && pod install)
```

```ts
import {Badge, badgeLabels} from '@hypemuse/device';

// Màn hình có sẵn
await Badge.open({imageBase64, partner: 'studio'});

// Giao diện riêng
const labels = badgeLabels('vi');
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

// Màn hình có sẵn
MaterialApp(
  supportedLocales: BadgeText.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: BadgeDevicePage(imageBytes: bytes, partner: 'studio'),
);

// Giao diện riêng
final device = BadgeAddress.parse(code);
if (device == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(bytes),
  device: device,
);
```

## Thử ngoại tuyến

Tắt mạng, giữ Bluetooth bật và gửi từ điện thoại thật. Kiểm tra album huy hiệu trước khi thử lại. Mua hàng cần mạng. Việc sử dụng và phân phối cần có thỏa thuận riêng.

[Thử ngoại tuyến](../acceptance.md) · [LICENSE](../../LICENSE) · [SDK](../vendor.md)
