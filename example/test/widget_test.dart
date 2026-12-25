import 'dart:ui';
import 'package:badge_demo/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('offers artwork and product discovery before pairing', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const Demo());
    expect(find.text('Choose artwork'), findsOneWidget);
    expect(find.text('Get a Pixel Badge ↗'), findsOneWidget);
  });
}
