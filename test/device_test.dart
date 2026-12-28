import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hype_muse_device/hype_muse_device.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const address = 'AA:BB:CC:01:02:03';
  const qr =
      'https://hype-muse.com/download/?action=connect-device&mac=AABBCC010203';
  final target = BadgeAddress.parse(address)!;
  const channel = MethodChannel('com.hypemuse.device/v1');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final device = HypeMuseDevice.instance;
  final bytes = img.encodePng(img.Image(width: 10, height: 14));
  Future<void> emit(String event, Object arg) async {
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(event, arg)),
      (_) {},
    );
  }

  Future<void> notifyReady([String requested = address]) => emit(
    'onConnectionStateChanged',
    {'address': 'ios-badge-uuid', 'requested': requested, 'status': 2},
  );
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });
  });
  test('normalizes an address or an official QR without opening any URL', () {
    for (final input in [qr, 'aa-bb-cc-01-02-03', address, 'aabbcc010203']) {
      expect(BadgeAddress.parse(input)?.value, address);
    }
    for (final input in [
      'AA',
      'not a MAC',
      '$qr&mac=001122334455',
      '$qr#bad',
      qr.replaceFirst('https:', 'http:'),
      qr.replaceFirst('.com/', '.com.invalid/'),
      qr.replaceFirst('hype-', 'other@hype-'),
      qr.replaceFirst('connect-device', 'pay'),
    ]) {
      expect(BadgeAddress.parse(input), isNull);
    }
  });
  test('purchase URL carries only the public campaign code', () {
    expect(
      BadgeStore.product().toString(),
      'https://hype-muse.com/product/pixel-badge/',
    );
    final link = BadgeStore.product(partner: 'art_studio');
    expect(link.host, 'hype-muse.com');
    expect(link.queryParameters['utm_source'], 'art_studio');
    expect(
      () => BadgeStore.product(partner: 'a@example.org'),
      throwsArgumentError,
    );
  });
  test(
    'crops to the center, preserving no sidebars, at JPEG 360 by 360',
    () async {
      final input = img.Image(width: 900, height: 300);
      img.fill(input, color: img.ColorRgb8(255, 0, 0));
      img.fillRect(
        input,
        x1: 300,
        y1: 0,
        x2: 599,
        y2: 299,
        color: img.ColorRgb8(0, 255, 0),
      );
      final badge = await BadgeArtwork.prepare(img.encodePng(input));
      final jpeg = img.decodeJpg(badge.jpeg)!;
      expect((jpeg.width, jpeg.height), (360, 360));
      for (final x in [5, 180, 354]) {
        expect(jpeg.getPixel(x, 180).g, greaterThan(235));
      }
      expect(jpeg.exif.isEmpty, isTrue);
      expect(() => badge.jpeg[0] = 0, throwsUnsupportedError);
    },
  );
  test(
    'motion keeps the original, never sends the preview and waits for ACK',
    () async {
      final poster = img.encodeJpg(img.Image(width: 360, height: 360));
      final calls = <String>[];
      final ack = Completer<bool>();
      final writing = Completer<void>();
      final source = Uint8List.fromList('GIF89a-animated'.codeUnits);
      final expected = Uint8List.fromList(source);
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'motionPoster') return poster;
        if (call.method == 'connect') await notifyReady();
        if (call.method == 'sendMotion') {
          expect(call.arguments['mediaBytes'], expected);
          expect(call.arguments['jpegBytes'], isNull);
          expect(call.arguments['address'], 'ios-badge-uuid');
          writing.complete();
          return ack.future;
        }
        return true;
      });
      final art = await BadgeArtwork.prepare(source);
      source[0] = 0;
      expect(art.isMotion, isTrue);
      expect(art.jpeg, poster);
      expect(calls, ['motionPoster']);
      final transfer = device.send(artwork: art, device: target);
      await writing.future;
      expect(calls, ['motionPoster', 'connect', 'sendMotion']);
      ack.complete(true);
      await transfer;
      expect(calls.last, 'disconnect');
    },
  );

  test('bad files fail before pairing', () async {
    await expectLater(
      BadgeArtwork.prepare(Uint8List(0)),
      throwsFormatException,
    );
    await expectLater(
      BadgeArtwork.prepare(Uint8List.fromList([1, 2, 3])),
      throwsFormatException,
    );
  });
  test(
    'ready event may race connect reply, saved follows the device ACK only',
    () async {
      final art = await BadgeArtwork.prepare(bytes);
      final finalAck = Completer<bool>();
      final writing = Completer<void>();
      final progress = <(BadgeStage, double)>[];
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'connect') {
          expect(call.arguments['address'], address);
          await notifyReady();
        } else if (call.method == 'sendPhoto') {
          expect(call.arguments['address'], 'ios-badge-uuid');
          expect(call.arguments['jpegBytes'], art.jpeg);
          await emit('onUploadProgress', .45);
          writing.complete();
          return finalAck.future;
        }
        return true;
      });
      final send = device.send(
        artwork: art,
        device: target,
        onProgress: (s, p) => progress.add((s, p)),
      );
      await writing.future;
      expect(progress.last, (BadgeStage.writing, .45));
      await expectLater(
        device.send(artwork: art, device: target),
        throwsA(isA<PlatformException>()),
      );
      finalAck.complete(true);
      await send;
      expect(progress.last, (BadgeStage.saved, 1.0));
      expect(calls, ['connect', 'sendPhoto', 'disconnect']);
      expect(device.busy, isFalse);
    },
  );
  for (final error in [
    'wrong device',
    'disconnect',
    'storage full',
    'rejected',
  ]) {
    test('no false success on $error and release the session', () async {
      final art = await BadgeArtwork.prepare(bytes);
      final calls = <String>[];
      final stages = <BadgeStage>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'connect') {
          if (error == 'rejected') return false;
          await notifyReady(error == 'wrong device' ? '001122334455' : address);
        }
        if (call.method == 'sendPhoto') {
          if (error == 'disconnect') {
            await emit('onConnectionStateChanged', {'status': 0});
          }
          if (error == 'storage full') {
            throw PlatformException(code: 'WRITE_FAILED');
          }
        }
        return true;
      });
      await expectLater(
        device.send(
          artwork: art,
          device: target,
          onProgress: (s, p) => stages.add(s),
        ),
        throwsA(isA<PlatformException>()),
      );
      expect(stages, isNot(contains(BadgeStage.saved)));
      if (error == 'wrong device' || error == 'rejected') {
        expect(calls, isNot(contains('sendPhoto')));
      }
      expect(calls.last, 'disconnect');
      expect(device.busy, isFalse);
    });
  }

  test(
    'one verified connection can save twice until explicitly closed',
    () async {
      final artwork = await BadgeArtwork.prepare(bytes);
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'connect') {
          await emit('onConnectionStateChanged', {
            'address': 'ios-badge-uuid',
            'requested': address,
            'status': 2,
            'name': 'Hypemuse',
          });
        }
        return true;
      });
      final session = await device.connect(target);
      expect(session.connected, isTrue);
      expect(session.name, 'Hypemuse');
      await session.send(artwork);
      await session.send(artwork);
      expect(calls, ['connect', 'sendPhoto', 'sendPhoto']);
      expect(session.connected, isTrue);
      await session.disconnect();
      await session.disconnect();
      expect(calls.last, 'disconnect');
      expect(calls.length, 4);
      expect(device.busy, isFalse);
      await expectLater(
        session.send(artwork),
        throwsA(isA<PlatformException>()),
      );
    },
  );
  test(
    'a remote disconnect invalidates an idle session and allows reconnect',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'connect') await notifyReady();
        return true;
      });
      final session = await device.connect(target);
      await emit('onConnectionStateChanged', {'status': 0});
      await session.disconnected;
      expect(session.connected, isFalse);
      await session.disconnect();
      final second = await device.connect(target);
      expect(second.connected, isTrue);
      await second.disconnect();
    },
  );
  test('a second write cannot start until the first returns', () async {
    final ack = Completer<bool>();
    final art = await BadgeArtwork.prepare(bytes);
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'connect') await notifyReady();
      if (call.method == 'sendPhoto') return ack.future;
      return true;
    });
    final session = await device.connect(target);
    final first = session.send(art);
    await expectLater(session.send(art), throwsA(isA<PlatformException>()));
    ack.complete(true);
    await first;
    await session.disconnect();
  });
}
