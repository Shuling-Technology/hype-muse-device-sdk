import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'artwork.dart';
import 'badge.dart';
import 'store.dart';

/// Returns true only after the badge acknowledges the write. The optional
/// scanner belongs to the host so the SDK itself never requests camera access.
Future<bool> showBadgeSheet({
  required BuildContext context,
  required Uint8List imageBytes,
  String? partner,
  Future<String?> Function(BuildContext)? scanCode,
}) async {
  BadgeStore.product(partner: partner);
  final artwork = await BadgeArtwork.prepare(imageBytes);
  if (!context.mounted) return false;
  return await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        enableDrag: false,
        isDismissible: false,
        showDragHandle: false,
        builder: (_) => _Panel(artwork, partner, scanCode),
      ) ??
      false;
}

class _Panel extends StatefulWidget {
  const _Panel(this.artwork, this.partner, this.scan);
  final BadgeArtwork artwork;
  final String? partner;
  final Future<String?> Function(BuildContext)? scan;
  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> {
  final _address = TextEditingController();
  bool _busy = false;
  bool _saved = false;
  double? _fraction;
  String? _message;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    try {
      final code = await widget.scan!(context);
      if (!mounted || code == null) return;
      final mac = BadgeAddress.parse(code);
      if (mac == null) {
        setState(
          () => _message = 'Scan a Pixel Badge code or enter its address.',
        );
        return;
      }
      _address.text = mac.value;
      setState(() => _message = null);
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Enter the address on your badge.');
      }
    }
  }

  Future<void> _buy() async {
    var opened = false;
    try {
      opened = await BadgeStore.open(partner: widget.partner);
    } catch (_) {
      // Keep the device controls available if there is no browser.
    }
    if (!opened && mounted) {
      setState(
        () =>
            _message = 'Visit hype-muse.com/product/pixel-badge/ when online.',
      );
    }
  }

  Future<void> _send() async {
    if (_busy) return;
    final target = BadgeAddress.parse(_address.text);
    if (target == null) {
      setState(
        () => _message = 'Enter the 12 hexadecimal digits on your badge.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = 'Connecting to badge…';
      _fraction = null;
    });
    try {
      await HypeMuseDevice.instance.send(
        artwork: widget.artwork,
        device: target,
        onProgress: (stage, progress) {
          if (!mounted || stage != BadgeStage.writing) return;
          setState(() {
            _fraction = progress;
            _message = 'Sending artwork · ${(progress * 100).floor()}%';
          });
        },
      );
      if (!mounted) return;
      _saved = true;
      _message = 'Saved to your badge';
    } on TimeoutException {
      _message = 'No confirmation received. Check the badge before retrying.';
    } on PlatformException catch (error) {
      _message = error.message ?? 'Check Bluetooth and try again.';
    } catch (_) {
      _message = 'Cannot reach the badge. Check Bluetooth and try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void close() => Navigator.of(context).pop(_saved);
    return PopScope(
      canPop: !_busy && !_saved,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          24 +
              MediaQuery.viewInsetsOf(context).bottom +
              MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pixel Badge',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                IconButton(
                  onPressed: _busy ? null : close,
                  icon: const Icon(Icons.close),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: ClipOval(
                child: Image.memory(
                  widget.artwork.jpeg,
                  width: 188,
                  height: 188,
                  fit: BoxFit.cover,
                  semanticLabel: 'Preview of your artwork on the round display',
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (!_saved)
              TextField(
                controller: _address,
                enabled: !_busy,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                maxLength: 1024,
                decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Badge address',
                  hintText: 'AA:BB:CC:DD:EE:FF',
                  border: const OutlineInputBorder(),
                  suffixIcon: widget.scan == null
                      ? null
                      : IconButton(
                          onPressed: _busy ? null : _scan,
                          icon: const Icon(Icons.qr_code_scanner),
                          tooltip: 'Scan device QR code',
                        ),
                ),
              ),
            const SizedBox(height: 16),
            if (_busy) LinearProgressIndicator(value: _fraction),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Semantics(
                  liveRegion: true,
                  child: Text(_message!, textAlign: TextAlign.center),
                ),
              ),
            FilledButton(
              onPressed: _busy ? null : (_saved ? close : _send),
              child: Text(_saved ? 'Done' : 'Connect & send'),
            ),
            if (!_busy && !_saved)
              TextButton(
                onPressed: _buy,
                child: const Text('Get a Pixel Badge ↗'),
              ),
          ],
        ),
      ),
    );
  }
}
