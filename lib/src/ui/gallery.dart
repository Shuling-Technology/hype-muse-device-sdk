import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../artwork.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// App-private imports are separate from the offline artwork shipped with the demo.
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
  ImageProvider get thumbnail => prepared != null
      ? MemoryImage(prepared!.jpeg)
      : local
      ? FileImage(File(path))
      : AssetImage(path);
  Future<BadgeArtwork> prepare() async {
    if (prepared != null) return prepared!;
    final bytes = local
        ? await File(path).readAsBytes()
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
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (picked == null) return null;
    if (await picked.length() > 32 * 1024 * 1024) {
      throw const FormatException('Choose an image under 32 MiB.');
    }
    final prepared = await BadgeArtwork.prepare(await picked.readAsBytes());
    if (!persist) return Artwork.memory(prepared);
    final folder = await _folder();
    final path = '${folder.path}/${DateTime.now().microsecondsSinceEpoch}.jpg';
    final temporary = await File(
      '$path.tmp',
    ).writeAsBytes(prepared.jpeg, flush: true);
    await temporary.rename(path);
    return Artwork._import(path);
  }

  Future<void> remove() async {
    if (!local) return;
    if (prepared == null) await File(path).delete();
    await thumbnail.evict();
  }
}
