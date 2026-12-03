import 'dart:convert';
import 'dart:io';

import '../data/paper_repository.dart';
import 'media_store.dart';

/// 结构化数据导出：把 `ExportRepository` 产出的数据包写成 JSON 文件，
/// 便于跨平台迁移或交给AI agent（如 Muse、小豆）分析。
class ExportService {
  const ExportService();

  /// 写入导出目录并返回文件绝对路径。
  Future<String> writeBundle(
    ExportRepository repository,
    MediaStore media, {
    DateTime? now,
  }) async {
    final bundle = await repository.exportBundle();
    final stamp = _stamp(now ?? DateTime.now());
    final path = await media.newExportPath('cuotixing-export-$stamp.json');
    final json = const JsonEncoder.withIndent('  ').convert(bundle);
    await File(path).writeAsString(json, encoding: utf8);
    return path;
  }

  static String _stamp(DateTime d) =>
      '${d.year}${_two(d.month)}${_two(d.day)}-'
      '${_two(d.hour)}${_two(d.minute)}${_two(d.second)}';

  static String _two(int v) => v.toString().padLeft(2, '0');
}
