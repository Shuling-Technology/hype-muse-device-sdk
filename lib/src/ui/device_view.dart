import '../strings.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart';

const accent = Color(0xFFDA68ED);
const readyInk = Color(0xFF64EBC1);
const deviceBackground = BoxDecoration(
  gradient: RadialGradient(
    center: Alignment.topLeft,
    radius: 1.13,
    colors: [Color(0xFF272246), Color(0xFF1B1C34), Color(0xFF090E12)],
    stops: [0, .44, 1],
  ),
);

class DeviceHeader extends StatelessWidget {
  const DeviceHeader({
    super.key,
    required this.expanded,
    required this.toggle,
    required this.shop,
  });
  final bool expanded;
  final VoidCallback toggle;
  final VoidCallback? shop;
  @override
  Widget build(BuildContext context) {
    final style = IconButton.styleFrom(
      backgroundColor: const Color(0x15FFFFFF),
      foregroundColor: Colors.white,
      side: const BorderSide(color: Color(0x20FFFFFF)),
      shape: const CircleBorder(),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          IconButton(
            onPressed: toggle,
            tooltip: expanded
                ? context.badge('back')
                : context.badge('gallery'),
            style: style,
            icon: Icon(
              expanded
                  ? Icons.arrow_back_ios_new_rounded
                  : Icons.grid_view_rounded,
              size: 19,
            ),
          ),
          Expanded(
            child: Text(
              context.badge('device'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 20,
              ),
            ),
          ),
          if (!expanded)
            IconButton(
              onPressed: shop,
              style: style,
              tooltip: context.badge('shop'),
              icon: const Icon(Icons.shopping_cart_outlined, size: 21),
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class BadgeHero extends StatelessWidget {
  const BadgeHero({
    super.key,
    required this.connected,
    required this.connecting,
    required this.name,
    required this.saved,
    required this.shop,
    required this.progress,
  });
  final bool connected, connecting;
  final String name;
  final Uint8List? saved;
  final VoidCallback shop;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final (status, ink, tint) = connected
        ? (context.badge('connected'), readyInk, const Color(0xff12302d))
        : connecting
        ? (
            context.badge('connecting'),
            const Color(0xffeba6fa),
            const Color(0xff362039),
          )
        : (
            context.badge('disconnected'),
            const Color(0xffff625b),
            const Color(0xff401916),
          );
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 740;
    final diameter = (size.width * .605).clamp(148.0, compact ? 184.0 : 236.0);
    final photo = saved;
    final sending = progress;
    return Column(
      children: [
        SizedBox(height: compact ? 10 : 18),
        Container(
          constraints: const BoxConstraints(minWidth: 156, minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(40),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.bluetooth, size: 16, color: ink),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  status,
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 18 : 30),
        SizedBox.square(
          dimension: diameter,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x4D514D9D),
                  blurRadius: 58,
                  spreadRadius: 6,
                ),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                ClipOval(
                  child: Image.asset(
                    'assets/device_badge.jpg',
                    package: 'hype_muse_device',
                    width: diameter,
                    height: diameter,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
                if (connected && photo != null)
                  ClipOval(
                    child: Image.memory(
                      photo,
                      width: diameter * .8,
                      height: diameter * .8,
                      fit: BoxFit.cover,
                      semanticLabel: context.badge('saved'),
                      gaplessPlayback: true,
                    ),
                  ),
                if (sending != null)
                  Positioned.fill(
                    child: CircularProgressIndicator(
                      value: sending == 0 ? null : sending,
                      color: accent,
                      strokeWidth: 3,
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(height: compact ? 12 : 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Text(
            connected ? name : context.badge('wear'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              height: 1.25,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (connected)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (photo != null && sending == null) ...[
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 17,
                    color: ink,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    sending != null
                        ? "${context.badge('sending').replaceFirst('…', '')} · ${(sending * 100).floor()}%"
                        : photo != null
                        ? context.badge('saved')
                        : context.badge('tap'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, height: 1.4, color: ink),
                  ),
                ),
              ],
            ),
          )
        else if (!connecting)
          TextButton.icon(
            onPressed: shop,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFF092FF),
            ),
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: Text(
              context.badge('buy'),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
            ),
          )
        else
          const SizedBox(height: 48),
        SizedBox(height: compact ? 4 : 5),
      ],
    );
  }
}

class BadgeAction extends StatelessWidget {
  const BadgeAction({
    super.key,
    required this.text,
    required this.action,
    this.secondary = false,
  });
  final String text;
  final VoidCallback? action;
  final bool secondary;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: secondary
          ? null
          : const LinearGradient(
              begin: Alignment(-.45, -.89),
              end: Alignment(1.36, .89),
              colors: [Color(0xFFE172F3), Color(0xFFD55EE9)],
            ),
      color: secondary ? const Color(0xFF1D1D2B) : null,
      border: secondary ? Border.all(color: Colors.white24) : null,
      borderRadius: BorderRadius.circular(999),
      boxShadow: secondary
          ? null
          : const [
              BoxShadow(
                color: Color(0x47DA68ED),
                blurRadius: 18,
                offset: Offset(0, 4),
              ),
            ],
    ),
    child: TextButton(
      onPressed: action,
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: const StadiumBorder(),
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white70,
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          height: 1.1,
        ),
      ),
      child: Text(text),
    ),
  );
}

class AddArtwork extends StatelessWidget {
  const AddArtwork({super.key, required this.onTap});
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.badge('add'),
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(1.5),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFADAFB1),
                Color(0xFF0C1016),
                Color(0xFF0C1016),
                Color(0xFFACAFB1),
              ],
              stops: [.03, .34, .66, .98],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(1.3),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF0B0E12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white12),
                    gradient: const LinearGradient(
                      begin: Alignment(-.8, -.8),
                      end: Alignment(.8, .8),
                      colors: [
                        Color(0xFFA2A2A6),
                        Color(0xFF211F21),
                        Color(0xFF1D1C1F),
                        Color(0xFF7F7E81),
                      ],
                      stops: [.03, .30, .68, 1],
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.add_rounded,
                      size: 30,
                      color: Color(0xFFAAAAAA),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
