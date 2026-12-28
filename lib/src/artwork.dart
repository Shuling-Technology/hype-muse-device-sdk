import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

/// A normalized still or a poster paired with a local GIF/video source.
final class BadgeArtwork {
  BadgeArtwork._(this.jpeg, [this.mediaBytes]);

  /// Retained for local conversion only when the user sends it.
  final Uint8List? mediaBytes;
  bool get isMotion => mediaBytes != null;

  static const side = 360;
  final Uint8List jpeg;

  /// Crop stills locally. Only extract a JPEG poster for motion media.
  static Future<BadgeArtwork> prepare(Uint8List encoded) async {
    if (encoded.isEmpty || encoded.length > 32 * 1024 * 1024) {
      throw const FormatException('Choose local media up to 32 MiB.');
    }
    if (encoded.length < 6) throw const FormatException('Invalid local media.');
    final prefix = String.fromCharCodes(encoded.take(6));
    if (!prefix.startsWith('\xff\xd8') && !prefix.startsWith('\x89PNG')) {
      final source = Uint8List.fromList(encoded).asUnmodifiableView();
      try {
        final poster = await const MethodChannel(
          'com.hypemuse.device/v1',
        ).invokeMethod<Uint8List>('motionPoster', {'mediaBytes': source});
        if (poster != null && poster.isNotEmpty) {
          return BadgeArtwork._(poster.asUnmodifiableView(), source);
        }
      } on PlatformException catch (error) {
        if (error.code != 'INVALID_PHOTO') rethrow;
      } on MissingPluginException {
        // Preserve software decoding of stills in non-mobile hosts.
      }
      if (prefix == 'GIF87a' || prefix == 'GIF89a') {
        throw const FormatException('GIF preview unavailable.');
      }
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(encoded);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    final ui.Image source;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final w = descriptor.width, h = descriptor.height;
      if (w < 1 || h < 1 || w * h > 64000000 || math.max(w, h) > 16384) {
        throw const FormatException(
          'Image dimensions exceed the preview limit.',
        );
      }
      final shrink = math.min(w, h) > side * 2;
      codec = await descriptor.instantiateCodec(
        targetWidth: shrink && w <= h ? side * 2 : null,
        targetHeight: shrink && h < w ? side * 2 : null,
      );
      if (codec.frameCount != 1) {
        throw const FormatException('Export a single still image first.');
      }
      source = (await codec.getNextFrame()).image;
    } on FormatException {
      rethrow;
    } on Exception {
      throw const FormatException('Choose a decodable photo, GIF or video.');
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final edge = math.min(source.width, source.height).toDouble();
    final crop = ui.Rect.fromLTWH(
      (source.width - edge) / 2,
      (source.height - edge) / 2,
      edge,
      edge,
    );
    canvas.drawColor(const ui.Color(0xff000000), ui.BlendMode.src);
    canvas.drawImageRect(
      source,
      crop,
      const ui.Rect.fromLTWH(0, 0, 360, 360),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final ui.Image output;
    try {
      output = await picture.toImage(side, side);
    } finally {
      picture.dispose();
      source.dispose();
    }
    final ByteData? pixels;
    try {
      pixels = await output.toByteData(format: ui.ImageByteFormat.rawRgba);
    } finally {
      output.dispose();
    }
    if (pixels == null) {
      throw const FormatException('Image could not be rendered.');
    }
    final jpeg = await compute(_encode, pixels);
    return BadgeArtwork._(jpeg.asUnmodifiableView());
  }
}

Uint8List _encode(ByteData rgba) {
  final square = img.Image.fromBytes(
    width: BadgeArtwork.side,
    height: BadgeArtwork.side,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    order: img.ChannelOrder.rgba,
  );
  return img.encodeJpg(square, quality: 88, chroma: img.JpegChroma.yuv420);
}
