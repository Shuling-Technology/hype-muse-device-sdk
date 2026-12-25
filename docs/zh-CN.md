# Hype Muse Pixel Badge 合作接入

首版面向使用 Flutter 的 iOS 和 Android 图片创作 App。建议把「发送到 Pixel Badge」放在导出或分享菜单，用户无需安装 Hype Muse App 或登录额外账号。

## 从作品到徽章

1. 合作 App 传入已导出的 JPEG 或 PNG 文件字节。云端生成的作品需要由合作 App 先下载到手机。
2. SDK 在本地居中裁切，重新编码为 360 × 360 JPEG，去掉原图的 EXIF 信息。圆形预览使用相同的图片，透明区域会显示为黑色。
3. 用户输入徽章地址，也可以用宿主 App 的扫码器读取设备二维码。点击连接并发送时才启动蓝牙。
4. 设备确认写入后显示成功，SDK 随后断开本次连接。传输超时请先查看徽章相册，避免重复发送。
5. 未拥有徽章的用户可以选择打开[官方商品页](https://hype-muse.com/product/pixel-badge/)。购物需要联网，已下载的作品可离线传输。

## 接入步骤

iOS 15 及以上使用 CocoaPods。Android 最低 API 24，编译 SDK 36，使用 JDK 17。没有 Flutter 运行环境的原生、React Native 或 Unity 项目需要另行评估桥接。

获得私有仓库读取权限后，在宿主项目的 pubspec.yaml 中增加依赖。

```yaml
dependencies:
  hype_muse_device:
    git:
      url: https://github.com/Shuling-Technology/hype-muse-device-sdk.git
      ref: v0.1.0
```

iOS 在 Info.plist 添加 NSBluetoothAlwaysUsageDescription，说明需要连接电子徽章并发送所选作品。如果使用相机扫码或相册选择器，还需配置对应权限。Android 12 及以上请求附近设备权限，较旧版本请求定位权限以使用蓝牙功能。参考示例检查合并后的 AndroidManifest.xml，移除宿主不需要的旧存储权限。

```dart
import 'package:hype_muse_device/hype_muse_device.dart';

final saved = await showBadgeSheet(
  context: context,
  imageBytes: exportedPng,
  partner: 'studio_demo',
  // 可选，返回二维码原文，取消时返回 null。
  // scanCode: (context) => openYourQrReader(context),
);
```

传入 Uint8List 格式的图片。单张上限 32 MiB、6400 万像素、单边不超过 16384 像素。暂不支持动图和视频。宿主负责原文件保存和用户授权。Android 发送时使用应用私有临时文件。

如需自定义界面，使用 BadgeArtwork.prepare 生成图片、BadgeAddress.parse 解析地址、HypeMuseDevice.instance.send 发送。通过 onProgress 获取连接、写入、已保存三个阶段。请在前台一次发送一张，处理 FormatException、PlatformException 和 TimeoutException。

## 归因和验收

partner 填公开的合作方代号，可使用字母、数字、下划线和短横线，长度 1–48。购买链接附加 UTM 渠道标签。请勿传用户身份、设备地址或作品信息。订单统计、分佣和结算需要与商城另行约定。

在仓库目录运行 `flutter pub get` 和 `flutter test`，然后进入 example 目录运行 `flutter run`。请用真实手机和徽章完成[硬件验收](acceptance.md)。对外开放源码或二进制前，请核对[第三方原生库授权](vendor.md)。
