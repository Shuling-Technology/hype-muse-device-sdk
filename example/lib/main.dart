import 'package:flutter/material.dart';
import 'package:hype_muse_device/hype_muse_device.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

void main() => runApp(const Demo());

class Demo extends StatelessWidget {
  const Demo({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    supportedLocales: BadgeText.supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFDA68ED),
        brightness: Brightness.dark,
      ).copyWith(primary: const Color(0xFFDA68ED)),
      scaffoldBackgroundColor: const Color(0xFF090E12),
    ),
    home: const BadgeDevicePage(partner: 'demo', persistImports: true),
  );
}
