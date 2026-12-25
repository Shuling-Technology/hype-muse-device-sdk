import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// A metadata-free device image. The preview uses exactly the bytes sent.
final class BadgeArtwork {
  BadgeArtwork._(this.jpeg);

  static const side = 360;
  final Uint8List jpeg;

  /// Center crop a single still. Flatten transparency over black.
  /// The caller retains its source. No user files are opened or persisted.
  static Future<BadgeArtwork> prepare(Uint8List encoded) async {
    if (encoded.isEmpty || encoded.length > 32 * 1024 * 1024) {
      throw const FormatException('Choose an image under 32 MiB.');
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
      throw const FormatException('Choose a decodable JPEG or PNG image.');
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
