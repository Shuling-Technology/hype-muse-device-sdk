import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../artwork.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Separate private imports from optional artwork provided by the host.
class Artwork {
  const Artwork.sample(this.path) : local = false, prepared = null;
  Artwork.memory(BadgeArtwork value)
    : prepared = value,
      path = UniqueKey().toString(),
      local = true;
  final BadgeArtwork? prepared;
  const Artwork._import(this.path) : local = true, prepared = null;

  final String path;
  final bool local;
  bool get isMotion =>
      prepared?.isMotion ?? (local && path.endsWith('.motion.jpg'));
  File get _source => File('$path.source');
  ImageProvider get thumbnail => prepared != null
      ? MemoryImage(prepared!.jpeg)
      : local
      ? FileImage(File(path))
      : AssetImage(path);
  Future<BadgeArtwork> prepare() async {
    if (prepared != null) return prepared!;
    final bytes = local
        ? await (isMotion ? _source : File(path)).readAsBytes()
        : Uint8List.sublistView(await rootBundle.load(path));
    return BadgeArtwork.prepare(bytes);
  }

  static Future<Directory> _folder() async {
    final app = await getApplicationSupportDirectory();
    return Directory('${app.path}/badge-gallery').create(recursive: true);
  }

  static Future<List<Artwork>> imports() async {
    final folder = await _folder();
    final paths = await folder
        .list(followLinks: false)
        .where((file) => file is File && file.path.endsWith('.jpg'))
        .map((file) => file.path)
        .toList();
    paths.sort((a, b) => b.compareTo(a));
    return paths.map(Artwork._import).toList();
  }

  static Future<Artwork?> pick({required bool persist}) async {
    final picked = await ImagePicker().pickMedia(requestFullMetadata: false);
    if (picked == null) return null;
    if (await picked.length() > 32 * 1024 * 1024) {
      throw const FormatException('Choose local media up to 32 MiB.');
    }
    final prepared = await BadgeArtwork.prepare(await picked.readAsBytes());
    if (!persist) return Artwork.memory(prepared);
    final folder = await _folder();
    final ext = prepared.isMotion ? '.motion.jpg' : '.jpg';
    final path = '${folder.path}/${DateTime.now().microsecondsSinceEpoch}$ext';
    final item = Artwork._import(path);
    final temporary = File('$path.tmp');
    try {
      if (prepared.isMotion) {
        await item._source.writeAsBytes(prepared.mediaBytes!, flush: true);
      }
      await temporary.writeAsBytes(prepared.jpeg, flush: true);
      await temporary.rename(path);
      return item;
    } on FileSystemException {
      if (await temporary.exists()) await temporary.delete();
      if (prepared.isMotion && await item._source.exists()) {
        await item._source.delete();
      }
      rethrow;
    }
  }

  Future<void> remove() async {
    if (!local) return;
    if (prepared == null) {
      if (isMotion && await _source.exists()) await _source.delete();
      await File(path).delete();
    }
    await thumbnail.evict();
  }
}
