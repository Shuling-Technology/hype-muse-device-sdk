# Hype Muse Device SDK 接入指南

**v0.3.0 · 合作接入预览版**

[全部语言与接入指南](../README.md#integration-guides)

合作 App 可在导出菜单增加「发送到 Pixel Badge」。用户选好作品、确认目标徽章后，通过蓝牙发送。无需 Hype Muse 账号。使用和分发需另行取得授权，详见[仓库许可](../LICENSE)。购买入口由用户主动点击，打开官网时需要联网。

| 合作 App | 完整 Device 页面 | 自定义 UI 下的蓝牙接口 | 示例 |
| --- | --- | --- | --- |
| Swift | `BadgeDeviceView` 或 UIKit 控制器 | `BadgeClient.shared` | [Xcode 工程](../ios/Sample) |
| Kotlin | `BadgeActivity.open` | `BadgeClient.shared(context)` | [Android 工程](../android/demo) |
| React Native | `Badge.open` | `Badge.connect / send / disconnect` | [TypeScript 组件](../react-native/example/App.tsx) |
| Flutter | `BadgeDevicePage` | `HypeMuseDevice.instance` | [Flutter 工程](../example) |

完整页面有圆形徽章预览、作品网格、扫码或手动配对、蓝牙状态、发送反馈、购物入口和底部固定的连接按钮。底部导航由合作 App 提供。无 UI 模式允许合作方沿用自己的页面，系统蓝牙授权弹窗仍可能出现。

## GIF 和视频操作演示

[![点击打开 30 秒高清演示，蓝牙连接和设备回执为模拟](media/device-demo.gif)](media/device-demo.mp4)

[播放完整 MP4 · 30 秒](media/device-demo.mp4)。视频使用 Flutter 示例的实际页面和原创动画，配有中英文说明。配对、进度和写入回执均为模拟，演示时长不代表真机传输速度。

## 工作原理

1. **导入作品**。点「＋」选择手机上的照片、GIF 或视频。合作 App 也可直接传入本地文件内容，Swift、Kotlin 和 Flutter 传原始字节，React Native 传标准 Base64。现有的 `image`、`imageBytes`、`imageBase64` 参数均可继续使用。云端作品需由合作 App 先下载。
2. **预览封面**。动态作品只提取第一帧，缩略图带播放标记。保留原始文件内容用于发送，避免只把封面发给徽章。静态照片居中裁切，视频和 GIF 直接缩放为正方形，建议创作时使用方形画布。
3. **连接徽章**。未连接时，点作品缩略图，确认「连接并发送」，扫描徽章二维码或手动输入蓝牙地址。已经连接时，点作品即可直接发送。传输过程中保持蓝牙开启和 App 在前台。
4. **手机离线转码**。只有发送时才生成设备文件。选择第一条有效视频流，缩放为 **360 × 360**，按 **15 FPS** 采样，编码为 **MJPEG AVI**，去掉声音。SDK 会检查 AVI 文件头、流数量、尺寸、帧率和帧数，原文件保持不变。
5. **蓝牙写入和确认**。一次向选定的徽章发送一个文件。只有传输层确认写入成功后才显示「已保存到徽章」。实际播放效果需在徽章上检查。超时后先查看徽章相册，再决定是否重试。

| 手机中的作品 | 发送到徽章的文件 | 处理方式 |
| --- | --- | --- |
| JPEG、PNG | 360 × 360 JPEG | 修正方向、居中裁切、透明区域填黑 |
| GIF | 360 × 360 MJPEG AVI | 按帧延时采样一轮，15 FPS |
| 本地视频 | 360 × 360 MJPEG AVI | 15 FPS、yuvj420p、无音频 |

SDK 根据文件内容识别媒体，本地样本已验证 **MP4、MOV、M4V、MKV、WebM、AVI、3GP、WMV、FLV、MPEG、TS** 和 **GIF**。同一扩展名可包含不同编码，具体取决于内置解码器。系统相册只展示部分格式，合作 App 可直接传入其他支持的格式。不支持加密或 DRM 保护视频、播放列表、纯音频及损坏文件。

**容量限制**。源文件和生成的 AVI 各自最大 32 MiB。MJPEG 文件可能比原视频大，建议导出短片，超限时先裁短再发送。SDK 不自动截断视频。默认作品库仅在会话内保留，Flutter 示例启用本地保存，动态作品会同时保留封面和源文件副本，删除作品时一起清理。转换产生的临时文件会在处理完成后清理。徽章需支持 AVI 播放并有足够空间。

以下命令可在电脑上复核输出规格，输入文件也可以换成 GIF。SDK 已在手机上执行转换，合作方无需搭建转码服务器。

```sh
ffmpeg -i input.mp4 -map 0:V:0 -vf "scale=360:360,fps=15" -c:v mjpeg -pix_fmt yuvj420p -q:v 5 -an output.avi
```

## 界面语言与作品

Device 页面支持 19 个语言及地区选项。美式英语、英式英语、简体中文、繁体中文、日语、韩语、西班牙语、法语、德语、意大利语、葡萄牙语、阿拉伯语、印地语、孟加拉语、印尼语、俄语、泰语、土耳其语和越南语均可离线显示。未匹配的语言回退到英语。

- SwiftUI 跟随宿主的环境语言。iOS 宿主需启用要支持的语言。可参考[示例权限文案](../ios/InfoPlist.xcstrings)配置蓝牙、相机和照片用途。
- Android 跟随应用语言。打包时保留各语言资源，使用阿拉伯语时在 application 启用 `android:supportsRtl="true"`。
- React Native 打开对应系统的原生页面。自定义页面可以用 `badgeLabels('zh-Hant')` 读取繁体文案，也可调用 `badgeLabels()` 自动选择。无界面模式的错误码保持不变。
- Flutter 跟随最近的 `Localizations`。在宿主中引入 Flutter SDK 的 `flutter_localizations`，配置 `supportedLocales: BadgeText.supportedLocales` 和 `localizationsDelegates: GlobalMaterialLocalizations.delegates`。参考[示例](../example/lib/main.dart)。

首次安装时作品库为空，点击「＋」自行添加本地照片、GIF 或视频，或由合作 App 直接传入作品。更新后保留已有的个人导入记录和徽章产品外观图。

## 接入约定

- 同一个宿主只选择一种接入方式引入原生库。React Native 复用 Swift 和 Kotlin 实现。Flutter 保留独立插件入口，两端分别共用相应的底层蓝牙传输代码。
- 宿主先把云端作品下载到本地。静态图传入 JPEG 或 PNG。单张最多 32 MiB、6400 万像素、单边 16384 像素。SDK 在本地居中裁切，输出 360 × 360 JPEG，透明部分铺黑并去除原始 EXIF。
- 地址来源为用户选择的徽章地址或官方二维码内容。一次保持一个前台会话，等上一张完成再发下一张。只有设备写入回调成功后才显示成功。超时后先检查徽章相册，避免重复写入。
- 完整页面与无 UI 模式分开使用。先结束当前会话再切换。默认不持久化作品库，Flutter 示例主动开启了导入文件保留。Android 文件写入过程中可能使用应用缓存目录。
- `partner` 是可选的公开渠道标识，允许 1 至 48 位英文字母、数字、下划线或连字符。不要传入用户标识。官网使用 UTM 参数区分来源，SDK 不处理订单和分佣。

## 原生环境

将本仓库的 `v0.3.0` 放在宿主的 `vendor/hype-muse-device-sdk`。下文以宿主包含 `ios/`、`android/` 子目录为例。实际项目可调整相对路径。

接入 iOS 的 Swift、React Native 或 Flutter 宿主，在项目根目录执行以下命令，再运行 `pod install`。首次检出及 CI 新环境均需准备依赖，示例 Podfile 已自动执行。脚本会复用本机 SwiftPM 缓存或下载并校验固定版本的 FFmpegKit。Android 通过 Gradle 自动引入。已使用 FFmpegKit 的项目请先核对[依赖清单](vendor.md)，避免重复链接。

```sh
ruby vendor/hype-muse-device-sdk/ios/prepare_media.rb
```

### iOS

Swift 和 Flutter 最低 iOS 15，React Native 0.81 示例最低 iOS 15.1。使用 CocoaPods。在 Info.plist 添加 `NSBluetoothAlwaysUsageDescription`，使用完整页面时还要配置 `NSCameraUsageDescription` 和 `NSPhotoLibraryUsageDescription`。参考 [Info.plist 示例](../example/ios/Runner/Info.plist)。

Swift 和 React Native 在宿主 `ios/Podfile` 对应 target 中加入以下本地依赖。保留 Other Linker Flags 中的 `$(inherited) -ObjC`，执行 `pod install`，打开工作区。Flutter 使用插件自带的 pod，跳过下面这行。

```ruby
pod 'HypeMuse', :path => '../vendor/hype-muse-device-sdk/ios'
```

### Android

使用 API 24 及以上、compileSdk 36、JDK 17。原生示例使用 Gradle 8.13、AGP 8.11.1、Kotlin 2.1.21。宿主需启用 Android library 和 Kotlin Android 插件。

Kotlin 和 React Native 在宿主 `android/settings.gradle` 加入以下内容。Kotlin 还要在 app 模块声明 `implementation project(':hypeMuseCore')`。React Native 的桥接模块已经声明这项依赖。Flutter 跳过手动引入模块。

```groovy
include ':hypeMuseCore'
project(':hypeMuseCore').projectDir = file('../vendor/hype-muse-device-sdk/android/core')
```

如果 Gradle 只接受 settings 中声明的仓库，在 `gradle.properties` 设置 `hypeMuseRepositoriesInSettings=true`，并把 [本地 Maven 仓库](../README.md#android-setup) 加入 `dependencyResolutionManagement.repositories`。检查合并后的清单，参考 [示例](../example/android/app/src/main/AndroidManifest.xml) 排除宿主用不到的旧权限。

## Swift

```swift
import HypeMuse

// SwiftUI。UIKit 也可 present 下方的控制器。
BadgeDeviceView(image: data, partner: "studio")
let screen = BadgeDeviceView.controller(image: data, partner: "studio")

// 无 UI。调用处用 do / catch 显示结果。
@MainActor func send(_ data: Data, code: String) async throws {
    let client = BadgeClient.shared
    try await client.connect(code)
    defer { client.disconnect() }
    try await client.send(data)
}
```

可观察 `state`、`progress` 和 `name`。运行示例时执行 `cd ios/Sample && pod install && open BadgeSwift.xcworkspace`，在真机上选择自己的签名团队。

## Kotlin

```kotlin
import com.hypemuse.device.BadgeActivity
import com.hypemuse.device.BadgeClient

// 完整页面
BadgeActivity.open(activity, exportedBytes, partner = "studio")

// 独立的无 UI 操作。先由宿主请求 BadgeClient.permissions()，授权后在主线程调用。
val client = BadgeClient.shared(activity)
client.connect(code) { error ->
    if (error != null) {
        showError(error.message)
    } else {
        client.send(exportedBytes) { failure ->
            client.disconnect()
            if (failure == null) showSaved() else showError(failure.message)
        }
    }
}
```

`showSaved` 和 `showError` 由宿主实现。Android 12 及以上需要附近设备权限，旧版本蓝牙发现需要定位权限。页面退出时清理 `client.onChange` 并断开。通过 Android Studio 打开 `android` 目录运行 demo。

## React Native

按 React Native 0.81.5 验证。先在宿主根目录安装本地包，再按上文引入对应的 iOS 和 Android 原生库。压缩包只含桥接层，需要保留相同版本的原生 SDK。安装后重新构建原生 App。

```sh
npm pack ./vendor/hype-muse-device-sdk/react-native
npm install ./hypemuse-device-0.3.0.tgz
cd ios && pod install
```

```ts
import {Badge} from '@hypemuse/device';

// 只打开原生 Device 页面。此处返回表示页面已启动。
await Badge.open({imageBase64, partner: 'studio'});

// 另一个按钮直接发送
async function send(code: string, imageBase64: string) {
  await Badge.connect(code);
  try { await Badge.send(imageBase64); }
  finally { await Badge.disconnect(); }
}
```

传入带标准填充的纯 Base64 字符串，去掉 data URI 前缀和换行。优先导出较小的本地图片，减少跨端复制。使用 `await Badge.getState()` 查询连接状态。请在第一个操作完成并退出页面后再使用另一种方式。

## Flutter

包仍在仓库根目录。示例使用 Flutter 3.50.3。

```yaml
dependencies:
  hype_muse_device:
    path: vendor/hype-muse-device-sdk
```

```dart
import 'package:hype_muse_device/hype_muse_device.dart';

// 完整页面
await Navigator.of(context).push(MaterialPageRoute<void>(
  builder: (_) => BadgeDevicePage(imageBytes: exportedBytes, partner: 'studio'),
));

// 独立的无 UI 操作
final target = BadgeAddress.parse(code);
if (target == null) return;
await HypeMuseDevice.instance.send(
  artwork: await BadgeArtwork.prepare(exportedBytes),
  device: target,
);
```

原来的 `showBadgeSheet` 和单次发送入口继续可用。连续发送时通过 `HypeMuseDevice.instance.connect(target)` 获取会话，逐张等待 `session.send(artwork)`，在 `finally` 里调用 `await session.disconnect()`。如果宿主希望保留本地导入的缩略图，可设置 `persistImports: true`。

## 交付前

按[真机验收清单](acceptance.md)覆盖断网、断连、拒绝权限和重连。模拟器及单元测试无法确认真实徽章收图。外发代码或二进制前核实[供应商授权](vendor.md)与[仓库许可](../LICENSE)。
