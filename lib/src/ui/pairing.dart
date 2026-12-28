import '../strings.dart';
import 'package:flutter/material.dart';
import '../badge.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class PairBadge extends StatefulWidget {
  const PairBadge({super.key});
  @override
  State<PairBadge> createState() => _PairBadgeState();
}

class _PairBadgeState extends State<PairBadge> {
  bool _manual = false, _closing = false;
  final _address = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  void _close([BadgeAddress? address]) {
    if (_closing || !mounted || ModalRoute.isCurrentOf(context) != true) return;
    _closing = true;
    Navigator.of(context).pop(address);
  }

  void _submit() {
    final address = BadgeAddress.parse(_address.text);
    if (address == null) {
      setState(() => _error = context.badge('enter'));
      return;
    }
    _close(address);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff090e12),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      title: Text(
        _manual ? context.badge('address') : context.badge('scan'),
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      centerTitle: true,
      leading: BackButton(onPressed: () => _close()),
    ),
    body: SafeArea(
      child: _manual
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [
                TextField(
                  textDirection: TextDirection.ltr,
                  controller: _address,
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: context.badge('address'),
                    hintText: 'AA:BB:CC:DD:EE:FF',
                    border: const OutlineInputBorder(),
                    errorText: _error,
                    errorMaxLines: 2,
                  ),
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: _submit,
                  child: Text(context.badge('connect')),
                ),
                TextButton(
                  onPressed: () => setState(() => _manual = false),
                  child: Text(context.badge('scan')),
                ),
              ],
            )
          : Column(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: [
                      MobileScanner(
                        onDetect: (capture) {
                          if (_manual) return;
                          for (final item in capture.barcodes) {
                            final address = BadgeAddress.parse(
                              item.rawValue ?? '',
                            );
                            if (address != null) {
                              _close(address);
                              return;
                            }
                          }
                        },
                        errorBuilder: (_, _) => Center(
                          child: Text(
                            context.badge('camera'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: Center(
                          child: FractionallySizedBox(
                            widthFactor: .68,
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(
                                    color: Colors.white70,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Text(
                    context.badge('point'),
                    textAlign: TextAlign.center,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _manual = true),
                  child: Text(context.badge('manual')),
                ),
              ],
            ),
    ),
  );
}
