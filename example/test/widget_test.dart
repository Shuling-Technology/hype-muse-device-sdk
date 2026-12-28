import 'dart:convert';
import 'package:badge_demo/main.dart';
import 'package:hype_muse_device/hype_muse_device.dart';
import 'package:hype_muse_device/src/ui/device_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

void main() {
  testWidgets(
    'all localized screens fit a small phone, mirror Arabic and preserve empty gallery',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      for (final locale in BadgeText.supportedLocales) {
        tester.platformDispatcher.localesTestValue = [locale];
        await tester.pumpWidget(Demo(key: ValueKey(locale)));
        await tester.pumpAndSettle();
        expect(
          find.text(BadgeText.lookup(locale, 'device')),
          findsOneWidget,
          reason: locale.toString(),
        );
        expect(
          find.text(BadgeText.lookup(locale, 'connect')).hitTestable(),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(BadgeText.lookup(locale, 'add')),
          findsOneWidget,
        );
        final context = tester.element(find.byType(BadgeDevicePage));
        expect(
          Directionality.of(context),
          locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(tester.takeException(), isNull, reason: locale.toString());
      }
    },
  );
  test('host locale aliases and fallback', () {
    expect(BadgeText.lookup(const Locale('cmn'), 'device'), '设备');
    expect(BadgeText.lookup(const Locale('zh', 'HK'), 'connect'), '連線');
    expect(BadgeText.lookup(const Locale('pt', 'BR'), 'connect'), 'Conectar');
    expect(
      BadgeText.lookup(const Locale('en', 'GB'), 'wear'),
      contains('favourite'),
    );
    expect(BadgeText.lookup(const Locale('fi'), 'device'), 'Device');
  });
  for (final size in [
    const Size(428, 926),
    const Size(320, 568),
    const Size(844, 390),
  ]) {
    testWidgets('Device at $size, local gallery, cart and primary action', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const Demo());
      expect(find.text('Device'), findsOneWidget);
      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text('Wear your favorite work'), findsOneWidget);
      expect(find.text('Buy on website'), findsOneWidget);
      expect(find.text('Connect').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Shop Pixel Badge'), findsOneWidget);
      await tester.tap(find.byTooltip('Gallery'));
      await tester.pump();
      expect(find.text('Connect').hitTestable(), findsOneWidget);
      expect(find.text('Disconnected'), findsNothing);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      expect(find.text('Connect'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('start with no sample photos, then preview a host image offline', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(428, 926);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const Demo());
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Add artwork'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Sample artwork|My artwork')),
      findsNothing,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: BadgeDevicePage(
          imageBytes: base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNg6GAAAAEUAIkxMGk9AAAAAElFTkSuQmCC',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final imported = find.bySemanticsLabel('My artwork 1');
    for (
      var attempt = 0;
      imported.evaluate().isEmpty && attempt < 100;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(imported, findsWidgets);
    await tester.tap(imported.first);
    await tester.pumpAndSettle();
    expect(find.text('Connect & send'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Disconnected'), findsOneWidget);
  });

  testWidgets('connected page shows saved only after acknowledgement', (
    tester,
  ) async {
    Future<void> hero(Uint8List? saved, double? progress) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BadgeHero(
            connected: true,
            connecting: false,
            name: 'Hypemuse',
            saved: saved,
            shop: () {},
            progress: progress,
          ),
        ),
      ),
    );
    await hero(null, null);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Tap an image to send'), findsOneWidget);
    await hero(null, .5);
    expect(find.text('Sending · 50%'), findsOneWidget);
    expect(find.text('Saved to badge'), findsNothing);
    await hero(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNg6GAAAAEUAIkxMGk9AAAAAElFTkSuQmCC',
      ),
      null,
    );
    expect(find.text('Saved to badge'), findsOneWidget);
    expect(find.text('Buy on website'), findsNothing);
  });

  testWidgets(
    'camera unavailable: return, enter a badge address, then disconnect',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(428, 926);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const scan = MethodChannel(
        'dev.steenbakker.mobile_scanner/scanner/method',
      );
      messenger.setMockMethodCallHandler(scan, (call) async {
        if (call.method == 'state') return 2;
        if (call.method == 'request') return false;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(scan, null));
      for (final type in ['event', 'deviceOrientation']) {
        final stream = MethodChannel(
          'dev.steenbakker.mobile_scanner/scanner/$type',
        );
        messenger.setMockMethodCallHandler(stream, (call) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(stream, null));
      }
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      const channel = MethodChannel('com.hypemuse.device/v1');
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      });
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'connect') {
          await messenger.handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(
              const MethodCall('onConnectionStateChanged', {
                'requested': 'AABBCC010203',
                'status': 2,
                'address': 'mock-test',
                'name': 'Hypemuse',
              }),
            ),
            (_) {},
          );
        }
        return true;
      });
      await tester.pumpWidget(const Demo());
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enter address manually'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'AA:BB:CC:01:02:03');
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Saved to badge'), findsNothing);
      await tester.tap(find.text('Disconnect'));
      await tester.pumpAndSettle();
      expect(calls, ['connect', 'disconnect']);
      expect(find.text('Disconnected'), findsOneWidget);
    },
  );
}
