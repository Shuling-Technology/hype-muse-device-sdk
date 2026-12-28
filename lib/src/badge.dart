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

/// One exclusive Bluetooth session per Flutter engine.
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

  /// One-off transfer. Use [connect] for a Device page with multiple writes.
  Future<void> send({
    required BadgeArtwork artwork,
    required BadgeAddress device,
    BadgeProgress? onProgress,
  }) async {
    final session = await connect(device, onProgress: onProgress);
    try {
      await session.send(artwork, onProgress: onProgress);
    } finally {
      await session.disconnect();
    }
  }

  /// Waits until the selected device's album is ready. Keep the session
  /// only while the Device screen is in use and disconnect on disposal.
  Future<BadgeSession> connect(
    BadgeAddress device, {
    BadgeProgress? onProgress,
  }) async {
    if (_busy) {
      throw PlatformException(
        code: 'BUSY',
        message: 'A badge session is already active.',
      );
    }
    _busy = true;
    final session = BadgeSession._(device);
    try {
      await _permissions();
      if (onProgress != null) {
        Zone.current.runBinaryGuarded(onProgress, BadgeStage.connecting, 0.0);
      }
      _channel.setMethodCallHandler(session._event);
      session._started = true;
      final accepted = await _channel
          .invokeMethod<bool>('connect', {'address': device.value})
          .timeout(const Duration(seconds: 10));
      if (accepted != true) {
        throw PlatformException(
          code: 'CONNECT_FAILED',
          message: 'Check that your badge is on and nearby.',
        );
      }
      await session._ready.future.timeout(const Duration(seconds: 45));
      if (!session.connected) {
        throw PlatformException(
          code: 'NOT_CONNECTED',
          message: 'Could not verify the selected badge.',
        );
      }
      return session;
    } catch (_) {
      await session.disconnect();
      rethrow;
    }
  }
}

/// Reusable, verified connection. Each send waits for a separate device ACK.
final class BadgeSession {
  BadgeSession._(this._device);
  final BadgeAddress _device;
  final _ready = Completer<void>();
  final _closed = Completer<void>();
  Future<void>? _cleanup;
  bool _started = false;
  String? _target;
  String _name = 'Hypemuse';
  BadgeProgress? _progress;
  bool _writing = false;
  String get name => _name;
  bool get connected => _target != null && !_closed.isCompleted;
  Future<void> get disconnected => _closed.future;

  void _notify(BadgeStage stage, double value) {
    final callback = _progress;
    if (callback != null) Zone.current.runBinaryGuarded(callback, stage, value);
  }

  Future<void> _event(MethodCall call) async {
    if (_closed.isCompleted) return;
    final data = call.arguments;
    if (call.method == 'onConnectionStateChanged' && data is Map) {
      if (data['status'] == 0) {
        unawaited(disconnect());
      } else if (data['status'] == 2) {
        final requested = data['requested'];
        final target = data['address'];
        if (requested is! String ||
            requested.replaceAll(':', '').toUpperCase() !=
                _device.value.replaceAll(':', '') ||
            target is! String ||
            target.isEmpty ||
            (_target != null && _target != target)) {
          unawaited(disconnect());
          return;
        }
        _target = target;
        final name = data['name'];
        if (name is String && name.trim().isNotEmpty && name != 'Unknown') {
          _name = name.trim();
        }
        if (!_ready.isCompleted) _ready.complete();
      }
    } else if (call.method == 'onUploadProgress' &&
        data is num &&
        data.isFinite &&
        _writing) {
      _notify(BadgeStage.writing, data.clamp(0.0, .99).toDouble());
    }
  }

  Future<void> send(BadgeArtwork artwork, {BadgeProgress? onProgress}) async {
    if (!connected) {
      throw PlatformException(
        code: 'NOT_CONNECTED',
        message: 'Connect your badge first.',
      );
    }
    if (_writing) {
      throw PlatformException(
        code: 'BUSY',
        message: 'A send is already active.',
      );
    }
    _writing = true;
    _progress = onProgress;
    try {
      _notify(BadgeStage.writing, 0);
      final saved = await HypeMuseDevice._channel
          .invokeMethod<bool>(artwork.isMotion ? 'sendMotion' : 'sendPhoto', {
            'address': _target,
            if (artwork.isMotion)
              'mediaBytes': artwork.mediaBytes
            else
              'jpegBytes': artwork.jpeg,
          })
          .timeout(Duration(minutes: artwork.isMotion ? 15 : 2));
      if (saved != true || !connected) {
        throw PlatformException(
          code: 'UNCONFIRMED',
          message: 'Check the badge before trying again.',
        );
      }
      _notify(BadgeStage.saved, 1);
    } catch (_) {
      await disconnect();
      rethrow;
    } finally {
      _writing = false;
      _progress = null;
    }
  }

  /// Idempotent, including when the badge goes out of range.
  Future<void> disconnect() => _cleanup ??= _close();

  Future<void> _close() async {
    _closed.complete();
    if (!_ready.isCompleted) _ready.complete();
    if (_started) {
      HypeMuseDevice._channel.setMethodCallHandler(null);
      try {
        await HypeMuseDevice._channel
            .invokeMethod<bool>('disconnect')
            .timeout(const Duration(seconds: 5));
      } on Object {
        // The terminal transfer result takes precedence over cleanup.
      }
    }
    HypeMuseDevice.instance._busy = false;
  }
}
