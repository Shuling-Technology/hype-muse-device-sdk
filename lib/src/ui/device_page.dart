import '../strings.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../artwork.dart';
import '../badge.dart';
import '../store.dart';

import 'device_view.dart';
import 'gallery.dart';
import 'pairing.dart';

class BadgeDevicePage extends StatefulWidget {
  const BadgeDevicePage({
    super.key,
    this.partner,
    this.imageBytes,
    this.sampleAssets = const [],
    this.persistImports = false,
  });
  final String? partner;
  final Uint8List? imageBytes;
  final List<String> sampleAssets;
  final bool persistImports;
  @override
  State<BadgeDevicePage> createState() => _BadgeDevicePageState();
}

class _BadgeDevicePageState extends State<BadgeDevicePage> {
  late final _art = widget.sampleAssets.map(Artwork.sample).toList();
  final _scroll = ScrollController();
  BadgeSession? _session;
  Uint8List? _saved;
  String? _savedPath;
  bool _expanded = false,
      _connecting = false,
      _picking = false,
      _closing = false;
  double? _progress;
  bool get _busy => _connecting || _picking || _closing || _progress != null;
  bool get _connected => _session?.connected == true;

  @override
  void initState() {
    super.initState();
    BadgeStore.product(partner: widget.partner);
    if (widget.persistImports) _restore();
    if (widget.imageBytes != null) _initial(widget.imageBytes!);
  }

  Future<void> _initial(Uint8List data) async {
    try {
      final item = Artwork.memory(await BadgeArtwork.prepare(data));
      if (mounted) setState(() => _insert(item));
    } on Exception {
      if (mounted) _notice(context.badge('photo'));
    }
  }

  void _insert(Artwork item) {
    _art.insert(0, item);
    var retained = 0;
    _art.removeWhere((entry) {
      final size = entry.prepared?.mediaBytes?.length;
      if (size == null) return false;
      retained += size;
      return retained > 64 * 1024 * 1024;
    });
  }

  Future<void> _restore() async {
    try {
      final imports = await Artwork.imports();
      if (!mounted || imports.isEmpty) return;
      final paths = _art.map((e) => e.path).toSet();
      setState(
        () => _art.insertAll(0, imports.where((e) => !paths.contains(e.path))),
      );
    } on Exception {
      // The host can still supply an image when local storage is unavailable.
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    unawaited(_session?.disconnect());
    super.dispose();
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  void _error(Object error) {
    if (!mounted) return;
    if (error is PlatformException) {
      if (mounted) _notice(context.badge(badgeErrorKey(error.code)));
    } else if (error is TimeoutException) {
      _notice(
        _progress == null ? context.badge('retry') : context.badge('noAck'),
      );
    } else {
      if (mounted) _notice(context.badge('retry'));
    }
  }

  void _gallery(bool value) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _expanded = value);
  }

  Future<void> _shop() async {
    try {
      if (await BadgeStore.open(partner: widget.partner)) return;
    } on Exception {
      /* Handled below. */
    }
    if (mounted) _notice(context.badge('offline'));
  }

  Future<void> _add() async {
    if (_busy) return;
    setState(() => _picking = true);
    try {
      final item = await Artwork.pick(persist: widget.persistImports);
      if (!mounted || item == null) return;
      setState(() => _insert(item));
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } on FormatException {
      if (mounted) _notice(context.badge('photo'));
    } on Exception {
      if (mounted) _notice(context.badge('photo'));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _remove(Artwork item) async {
    if (_busy || !item.local) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(context.badge('removeTitle')),
        content: Text(context.badge('original')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(context.badge('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.badge('remove')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await item.remove();
      if (mounted) setState(() => _art.remove(item));
    } on Exception {
      if (mounted) _notice(context.badge('cannotRemove'));
    }
  }

  Future<void> _connect() async {
    if (_connected || _busy) return;
    if (_expanded) _gallery(false);
    setState(() => _connecting = true);
    try {
      final device = await Navigator.of(context).push<BadgeAddress>(
        MaterialPageRoute(builder: (_) => const PairBadge()),
      );
      if (device == null || !mounted) return;
      final session = await HypeMuseDevice.instance.connect(device);
      if (!mounted) {
        await session.disconnect();
        return;
      }
      setState(() => _session = session);
      unawaited(
        session.disconnected.then((_) {
          if (!mounted || _session != session) return;
          final unexpected = !_closing && _progress == null;
          setState(() {
            _session = null;
            _saved = null;
            _savedPath = null;
          });
          if (unexpected) _notice(context.badge('lost'));
        }),
      );
    } on Exception catch (e) {
      _error(e);
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _disconnect() async {
    if (_busy) return;
    setState(() => _closing = true);
    try {
      await _session?.disconnect();
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  Future<void> _send(Artwork item) async {
    if (_busy) return;
    if (!_connected) {
      final confirm = await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        backgroundColor: const Color(0xFF1B1C2B),
        builder: (sheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(radius: 86, backgroundImage: item.thumbnail),
                const SizedBox(height: 20),
                BadgeAction(
                  text: context.badge('both'),
                  action: () => Navigator.pop(sheet, true),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(sheet),
                  child: Text(context.badge('cancel')),
                ),
              ],
            ),
          ),
        ),
      );
      if (!mounted || confirm != true) return;
      await _connect();
    }
    final session = _session;
    if (!mounted || session == null || !session.connected || _busy) return;
    _gallery(false);
    setState(() => _progress = 0);
    try {
      final artwork = await item.prepare();
      if (!mounted || _session != session || !session.connected) {
        if (mounted) _notice(context.badge('lost'));
        return;
      }
      await session.send(
        artwork,
        onProgress: (stage, progress) {
          if (mounted && stage == BadgeStage.writing && _session == session) {
            setState(() => _progress = progress);
          }
        },
      );
      if (!mounted || _session != session || !session.connected) return;
      setState(() {
        _saved = artwork.jpeg;
        _savedPath = item.path;
      });
    } on Exception catch (error) {
      _error(error);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Widget _tile(BuildContext context, int index) {
    if (index == 0) return AddArtwork(onTap: _busy ? null : _add);
    final item = _art[index - 1];
    final active = _savedPath == item.path;
    return Semantics(
      button: true,
      selected: active,
      label: "${context.badge(item.local ? 'mine' : 'sample')} $index",
      hint: _connected ? context.badge('send') : context.badge('preview'),
      child: GestureDetector(
        onLongPress: item.local && !_busy ? () => _remove(item) : null,
        onTap: _busy ? null : () => _send(item),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF1A1E28),
              shape: BoxShape.circle,
              border: Border.all(
                color: active ? accent : const Color(0xFF30333F),
                width: active ? 2 : 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: ClipOval(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image(
                      image: ResizeImage.resizeIfNeeded(
                        280,
                        null,
                        item.thumbnail,
                      ),
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white38,
                      ),
                    ),
                    if (item.isMotion)
                      const Center(
                        child: Icon(
                          Icons.play_circle_fill,
                          color: Colors.white,
                          shadows: [Shadow(blurRadius: 4)],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final connected = _connected;
    final label = _closing
        ? context.badge('disconnecting')
        : _connecting
        ? context.badge('connecting')
        : _picking
        ? context.badge('adding')
        : _progress != null
        ? context.badge('sending')
        : connected
        ? context.badge('disconnect')
        : context.badge('connect');
    return PopScope(
      canPop: !_expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _expanded) _gallery(false);
      },
      child: Scaffold(
        body: DecoratedBox(
          decoration: deviceBackground,
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    DeviceHeader(
                      expanded: _expanded,
                      toggle: () => _gallery(!_expanded),
                      shop: _busy ? null : _shop,
                    ),
                    Expanded(
                      child: CustomScrollView(
                        controller: _scroll,
                        slivers: [
                          if (!_expanded)
                            SliverToBoxAdapter(
                              child: BadgeHero(
                                connected: connected,
                                connecting: _connecting,
                                name: _session?.name ?? 'Hypemuse',
                                saved: _saved,
                                shop: _shop,
                                progress: _progress,
                              ),
                            ),
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              18,
                              _expanded ? 18 : 2,
                              18,
                              14,
                            ),
                            sliver: SliverGrid.builder(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: _expanded ? 3 : 4,
                                    mainAxisSpacing: _expanded ? 10 : 8,
                                    crossAxisSpacing: _expanded ? 8 : 24,
                                  ),
                              itemCount: _art.length + 1,
                              itemBuilder: _tile,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                      child: BadgeAction(
                        text: label,
                        secondary: connected,
                        action: _busy
                            ? null
                            : connected
                            ? _disconnect
                            : _connect,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
