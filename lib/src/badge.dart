import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'artwork.dart';

/// A MAC printed on the badge or read from the official device QR code.
final class BadgeAddress {
  const BadgeAddress._(this.value);
  final String value;

  static BadgeAddress? parse(String text) {
    var raw = text.trim();
    if (raw.length > 1024) return null;
    if (raw.contains('://')) {
      final uri = Uri.tryParse(raw);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host != 'hype-muse.com' ||
          uri.userInfo.isNotEmpty ||
          uri.port != 443 ||
          uri.hasFragment ||
          (uri.path != '/download/' && uri.path != '/download') ||
          uri.queryParametersAll['action']?.singleOrNull != 'connect-device') {
        return null;
      }
      raw = uri.queryParametersAll['mac']?.singleOrNull ?? '';
    }
    final hex = raw.replaceAll(RegExp(r'[:\s-]'), '').toUpperCase();
    if (!RegExp(r'^[A-F0-9]{12}$').hasMatch(hex)) return null;
    return BadgeAddress._(
      [for (var i = 0; i < 12; i += 2) hex.substring(i, i + 2)].join(':'),
    );
  }
}

enum BadgeStage { connecting, writing, saved }

typedef BadgeProgress = void Function(BadgeStage stage, double fraction);

/// A send owns the Bluetooth session until the device confirms its album write.
final class HypeMuseDevice {
  HypeMuseDevice._();
  static final instance = HypeMuseDevice._();
  static const _channel = MethodChannel('com.hypemuse.device/v1');
  bool _busy = false;
  bool get busy => _busy;

  Future<void> _permissions() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return; // CoreBluetooth prompts on first use.
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('A phone with Bluetooth is required.');
    }
    final sdk = await _channel.invokeMethod<int>('getAndroidSdkVersion');
    if (sdk == null) throw PlatformException(code: 'ANDROID_VERSION');
    final permissions = sdk >= 31
        ? [Permission.bluetoothScan, Permission.bluetoothConnect]
        : [Permission.locationWhenInUse];
    final grants = await permissions.request();
    if (!permissions.every((p) => grants[p]?.isGranted == true)) {
      throw PlatformException(
        code: 'PERMISSION',
        message: 'Allow nearby device access in Settings.',
      );
    }
  }

  /// Call in response to an explicit user action. Do not close the app during
  /// transfer. A timeout is an unknown outcome and never triggers an auto-retry.
  Future<void> send({
    required BadgeArtwork artwork,
    required BadgeAddress device,
    BadgeProgress? onProgress,
  }) async {
    if (_busy) {
      throw PlatformException(
        code: 'BUSY',
        message: 'A send is already active.',
      );
    }
    _busy = true;
    var started = false;
    var writing = false;
    var disconnected = false;
    final ready = Completer<String?>();
    final expected = device.value.replaceAll(':', '');
    void notify(BadgeStage stage, double fraction) {
      if (onProgress != null) {
        Zone.current.runBinaryGuarded(onProgress, stage, fraction);
      }
    }

    try {
      await _permissions();
      notify(BadgeStage.connecting, 0);
      _channel.setMethodCallHandler((call) async {
        final data = call.arguments;
        if (call.method == 'onConnectionStateChanged' && data is Map) {
          if (data['status'] == 0) {
            disconnected = true;
            if (!ready.isCompleted) ready.complete(null);
          } else if (data['status'] == 2 && !ready.isCompleted) {
            final target = data['requested'];
            final address = data['address'];
            if (target is String &&
                target.replaceAll(':', '').toUpperCase() == expected &&
                address is String &&
                address.isNotEmpty) {
              ready.complete(address);
            } else {
              ready.complete(null);
            }
          }
        } else if (call.method == 'onUploadProgress' &&
            data is num &&
            data.isFinite &&
            writing) {
          notify(BadgeStage.writing, data.clamp(0.0, 0.99).toDouble());
        }
      });
      started = true;
      final accepted = await _channel
          .invokeMethod<bool>('connect', {'address': device.value})
          .timeout(const Duration(seconds: 10));
      if (accepted != true) {
        throw PlatformException(
          code: 'CONNECT_FAILED',
          message: 'Check that your badge is on and nearby.',
        );
      }
      final target = await ready.future.timeout(const Duration(seconds: 45));
      if (target == null || disconnected) {
        throw PlatformException(
          code: 'NOT_CONNECTED',
          message: 'Could not verify the selected badge.',
        );
      }
      writing = true;
      notify(BadgeStage.writing, 0);
      final saved = await _channel
          .invokeMethod<bool>('sendPhoto', {
            'address': target,
            'jpegBytes': artwork.jpeg,
          })
          .timeout(const Duration(minutes: 2));
      writing = false;
      if (saved != true || disconnected) {
        throw PlatformException(
          code: 'UNCONFIRMED',
          message: 'Check the badge before trying again.',
        );
      }
      notify(BadgeStage.saved, 1);
    } finally {
      writing = false;
      if (started) {
        _channel.setMethodCallHandler(null);
        try {
          await _channel
              .invokeMethod<bool>('disconnect')
              .timeout(const Duration(seconds: 5));
        } on Object {
          // The device's terminal result takes precedence over transport cleanup.
        }
      }
      _busy = false;
    }
  }
}
