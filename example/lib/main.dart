import 'package:flutter/material.dart';
import 'package:hype_muse_device/hype_muse_device.dart';

void main() => runApp(const Demo());

class Demo extends StatelessWidget {
  const Demo({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFDA68ED),
        brightness: Brightness.dark,
      ).copyWith(primary: const Color(0xFFDA68ED)),
      scaffoldBackgroundColor: const Color(0xFF090E12),
    ),
    home: const BadgeDevicePage(
      partner: 'demo',
      persistImports: true,
      sampleAssets: [
        'assets/gallery/night_owls.jpg',
        'assets/gallery/spark_squad.jpg',
        'assets/gallery/brand_mascot.png',
        'assets/gallery/love_bound.jpg',
        'assets/gallery/taylor_swift.jpg',
        'assets/gallery/thugs_n_harmony.jpg',
        'assets/gallery/date_quest.jpg',
        'assets/gallery/drake.jpg',
        'assets/gallery/weeknd.jpg',
        'assets/gallery/barcelona.jpg',
        'assets/gallery/real_madrid.jpg',
      ],
    ),
  );
}
