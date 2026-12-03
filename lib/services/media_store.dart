import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// 统一的本地媒体文件管理：错题原图、手写备注、语音备注。
class MediaStore {
  MediaStore(this.root);

  final Directory root;

  static Future<MediaStore> create() async {
    final dir = await getApplicationDocumentsDirectory();
    final store = MediaStore(Directory(p.join(dir.path, 'media')));
    await store._ensure();
    return store;
  }

  Directory get imageDir => Directory(p.join(root.path, 'images'));
  Directory get audioDir => Directory(p.join(root.path, 'audio'));
  Directory get noteDir => Directory(p.join(root.path, 'notes'));

  /// 试卷 PDF、结构化 JSON 等导出物的落地目录。
  Directory get exportDir => Directory(p.join(root.path, 'exports'));

  Future<void> _ensure() async {
    for (final dir in [imageDir, audioDir, noteDir, exportDir]) {
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    }
  }

  /// 把拍照 / 相册里的临时文件复制到应用目录，避免被系统清理。
  Future<String> importImage(File source) async {
    await _ensure();
    final ext = p.extension(source.path).isEmpty ? '.jpg' : p.extension(source.path);
    final dest = p.join(imageDir.path, '${const Uuid().v4()}$ext');
    await source.copy(dest);
    return dest;
  }

  Future<String> saveBytes(List<int> bytes, {String extension = 'png'}) async {
    await _ensure();
    final dest = p.join(imageDir.path, '${const Uuid().v4()}.$extension');
    await File(dest).writeAsBytes(bytes);
    return dest;
  }

  Future<String> newAudioPath() async {
    await _ensure();
    return p.join(audioDir.path, '${const Uuid().v4()}.m4a');
  }

  /// 生成一个导出文件的绝对路径（仅拼接文件名，调用方负责写入）。
  Future<String> newExportPath(String fileName) async {
    await _ensure();
    final safe = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return p.join(exportDir.path, safe);
  }

  Future<void> deleteIfExists(String? path) async {
    if (path == null || path.isEmpty || path.startsWith('asset:')) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
