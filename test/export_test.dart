import 'dart:convert';
import 'dart:io';

import 'package:cuotixing/data/memory_repository.dart';
import 'package:cuotixing/models/wrong_question.dart';
import 'package:cuotixing/services/export_service.dart';
import 'package:cuotixing/services/media_store.dart';
import 'package:flutter_test/flutter_test.dart';

WrongQuestion _question(String id) => WrongQuestion(
      id: id,
      problemText: '题$id',
      typeTags: const ['方程与不等式'],
      errorTags: const ['计算失误'],
      mistakeCount: 2,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

void main() {
  test('导出结构化 JSON 到导出目录，文件名含时间戳', () async {
    final repo = InMemoryRepository();
    await repo.add(_question('a'));
    await repo.add(_question('b'));

    final root = await Directory.systemTemp.createTemp('cuotixing_export_');
    final media = MediaStore(root);
    final path = await const ExportService().writeBundle(
      repo,
      media,
      now: DateTime(2026, 1, 2, 3, 4, 5),
    );

    expect(path, endsWith('cuotixing-export-20260102-030405.json'));
    expect(File(path).existsSync(), isTrue);

    final decoded =
        jsonDecode(await File(path).readAsString()) as Map<String, dynamic>;
    expect(decoded['schema'], 'cuotixing.export');
    expect((decoded['questions'] as List<dynamic>).length, 2);
    expect((decoded['tags'] as List<dynamic>).isNotEmpty, isTrue);
    final totals = decoded['totals'] as Map<String, dynamic>;
    expect(totals['questions'], 2);
    expect(totals['mistakes'], 4);

    await root.delete(recursive: true);
  });

  test('文件名中的非法字符会被替换', () async {
    final root = await Directory.systemTemp.createTemp('cuotixing_export_');
    final media = MediaStore(root);
    final path = await media.newExportPath('a/b:c*.pdf');
    expect(path, isNot(contains('/')));
    expect(path, endsWith('a_b_c_.pdf'));
    await root.delete(recursive: true);
  });
}
