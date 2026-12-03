import 'package:cuotixing/data/memory_repository.dart';
import 'package:cuotixing/models/paper.dart';
import 'package:cuotixing/models/wrong_question.dart';
import 'package:flutter_test/flutter_test.dart';

WrongQuestion _question(
  String id, {
  List<String> types = const [],
  List<String> errors = const [],
  int mistakeCount = 0,
  String? image,
}) =>
    WrongQuestion(
      id: id,
      problemText: '$id 的题干',
      problemImage: image,
      typeTags: types,
      errorTags: errors,
      mistakeCount: mistakeCount,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

void main() {
  group('InMemoryRepository · TagStatsRepository', () {
    test('tagCounts 分别聚合题型与错因', () async {
      final repo = InMemoryRepository([
        _question('1', types: ['分式'], errors: ['忽略检验'], mistakeCount: 1),
        _question('2', types: ['分式', '方程与不等式'], errors: ['忽略检验']),
      ]);
      expect(await repo.tagCounts('type'), {'分式': 2, '方程与不等式': 1});
      expect(await repo.tagCounts('error'), {'忽略检验': 2});
    });
  });

  group('InMemoryRepository · PaperRepository', () {
    test('savePaper / getPapers / deletePaper', () async {
      final repo = InMemoryRepository();
      final paper = Paper(
        id: 'p1',
        title: '第一次月考错题卷',
        source: PaperSource.history,
        createdAt: DateTime(2026, 1, 5),
        items: const [
          PaperItem(id: 'i1', problemText: '题一', orderIndex: 0),
          PaperItem(id: 'i2', problemText: '题二', orderIndex: 1),
        ],
      );

      await repo.savePaper(paper);
      expect((await repo.getPapers()).single.title, '第一次月考错题卷');
      expect((await repo.getPaper('p1'))!.items.length, 2);

      await repo.deletePaper('p1');
      expect(await repo.getPapers(), isEmpty);
      expect(await repo.getPaper('p1'), isNull);
    });
  });

  group('InMemoryRepository · ExportRepository', () {
    test('exportBundle 含 schema 与统计信息', () async {
      final repo = InMemoryRepository([
        _question('1', types: ['分式'], errors: ['忽略检验'], mistakeCount: 1),
        _question('2', types: ['分式'], errors: ['计算失误']),
      ]);
      await repo.savePaper(
        Paper(
          id: 'p1',
          title: '卷',
          createdAt: DateTime(2026, 1, 5),
        ),
      );

      final bundle = await repo.exportBundle();
      expect(bundle['schema'], 'cuotixing.export');
      expect(bundle['schemaVersion'], 2);
      expect((bundle['totals'] as Map)['questions'], 2);
      expect((bundle['totals'] as Map)['mistakes'], 1);
      final tags = bundle['tags'] as List;
      expect(
        tags.any((t) => t['name'] == '分式' && t['count'] == 2),
        isTrue,
      );
      expect((bundle['papers'] as List).length, 1);
      expect((bundle['questions'] as List).length, 2);
    });

    test('图片路径导出为相对 media/ 的路径，asset 前缀保持原样', () async {
      final repo = InMemoryRepository([
        _question(
          '1',
          image: '/data/user/0/app/media/images/a.jpg',
        ),
        _question('2', image: 'asset:assets/demo/q1_problem.png'),
      ]);
      final bundle = await repo.exportBundle();
      final questions = bundle['questions'] as List;
      final paths = {
        for (final q in questions) q['id'] as String: q['problemImage'],
      };
      expect(paths['1'], 'media/images/a.jpg');
      expect(paths['2'], 'asset:assets/demo/q1_problem.png');
    });
  });
}
