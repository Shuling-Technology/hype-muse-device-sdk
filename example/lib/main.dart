import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:hype_muse_device/hype_muse_device.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() => runApp(const Demo());

class Demo extends StatelessWidget {
  const Demo({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.from(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xffa081ff),
        brightness: Brightness.dark,
      ),
    ),
    home: const _Editor(),
  );
}

class _Editor extends StatefulWidget {
  const _Editor();
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  Uint8List? _art;
  bool _busy = false;
  Future<void> _run({required bool pick}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (pick) {
        final image = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          requestFullMetadata: false,
        );
        if (image != null) _art = await image.readAsBytes();
      } else {
        final saved = await showBadgeSheet(
          context: context,
          imageBytes: _art!,
          partner: 'demo',
          scanCode: (context) => Navigator.of(
            context,
          ).push<String>(MaterialPageRoute(builder: (_) => const _Scan())),
        );
        if (mounted && saved) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Badge updated')));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Choose a still JPEG or PNG image up to 32 MiB.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Hype Muse  /  Studio')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Your art, on a badge',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text('Preview a design, then send it directly over Bluetooth.'),
          const SizedBox(height: 24),
          ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(
              height: (MediaQuery.sizeOf(context).height * .41).clamp(
                168.0,
                380.0,
              ),
              child: _art == null
                  ? const ColoredBox(
                      color: Color(0xff302940),
                      child: Icon(Icons.photo_outlined, size: 80),
                    )
                  : Image.memory(
                      _art!,
                      fit: BoxFit.contain,
                      cacheWidth: 900,
                      errorBuilder: (_, _, _) =>
                          const Center(child: Text('Choose another image.')),
                    ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : () => _run(pick: _art == null),
            icon: Icon(
              _art == null
                  ? Icons.add_photo_alternate_outlined
                  : Icons.bluetooth,
            ),
            label: Text(
              _art == null ? 'Choose artwork' : 'Send to Pixel Badge',
            ),
          ),
          if (_art != null)
            TextButton(
              onPressed: _busy ? null : () => _run(pick: true),
              child: const Text('Choose another image'),
            ),
          TextButton(
            onPressed: _busy
                ? null
                : () async {
                    try {
                      if (await BadgeStore.open(partner: 'demo')) return;
                    } catch (_) {}
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Visit hype-muse.com/product/pixel-badge/ when online.',
                          ),
                        ),
                      );
                    }
                  },
            child: const Text('Get a Pixel Badge ↗'),
          ),
        ],
      ),
    ),
  );
}

class _Scan extends StatefulWidget {
  const _Scan();
  @override
  State<_Scan> createState() => _ScanState();
}

class _ScanState extends State<_Scan> {
  bool _closing = false;
  void _close([String? value]) {
    if (_closing || !mounted || ModalRoute.isCurrentOf(context) != true) return;
    _closing = true;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Scan badge QR'),
      leading: BackButton(onPressed: () => _close()),
    ),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(
            onDetect: (capture) {
              for (final item in capture.barcodes) {
                final mac = BadgeAddress.parse(item.rawValue ?? '');
                if (mac != null) {
                  _close(mac.value);
                  return;
                }
              }
            },
            errorBuilder: (_, _) => const Center(
              child: Text('Camera unavailable. Enter the address instead.'),
            ),
          ),
        ),
        SafeArea(
          child: TextButton(
            onPressed: () => _close(),
            child: const Text('Enter address manually'),
          ),
        ),
      ],
    ),
  );
}
