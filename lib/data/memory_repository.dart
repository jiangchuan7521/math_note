import '../models/paper.dart';
import '../models/wrong_question.dart';
import 'paper_repository.dart';
import 'wrong_question_repository.dart';

/// 内存仓库：用于单元测试 / Widget 测试 / 无数据库环境预览。
///
/// 与 [SqfliteRepository] 实现同一组接口，保证测试与线上两条路径行为一致。
class InMemoryRepository
    implements
        WrongQuestionRepository,
        TagStatsRepository,
        PaperRepository,
        ExportRepository {
  InMemoryRepository([Iterable<WrongQuestion> seed = const []]) {
    for (final q in seed) {
      _items[q.id] = q;
    }
  }

  final Map<String, WrongQuestion> _items = {};
  final Map<String, Paper> _papers = {};

  static const int schemaVersion = 2;

  @override
  Future<List<WrongQuestion>> getAll() async {
    final list = _items.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<WrongQuestion?> getById(String id) async => _items[id];

  @override
  Future<void> add(WrongQuestion question) async {
    _items[question.id] = question;
  }

  @override
  Future<void> update(WrongQuestion question) async {
    _items[question.id] = question;
  }

  @override
  Future<void> delete(String id) async {
    _items.remove(id);
  }

  // ---------- TagStatsRepository ----------

  @override
  Future<Map<String, int>> tagCounts(String kind) async {
    final map = <String, int>{};
    for (final q in _items.values) {
      final tags = kind == 'error' ? q.errorTags : q.typeTags;
      for (final tag in tags) {
        if (tag.isEmpty) continue;
        map[tag] = (map[tag] ?? 0) + 1;
      }
    }
    return map;
  }

  // ---------- PaperRepository ----------

  @override
  Future<List<Paper>> getPapers() async {
    final list = _papers.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<Paper?> getPaper(String id) async => _papers[id];

  @override
  Future<void> savePaper(Paper paper) async {
    _papers[paper.id] = paper;
  }

  @override
  Future<void> deletePaper(String id) async {
    _papers.remove(id);
  }

  // ---------- ExportRepository ----------

  @override
  Future<Map<String, dynamic>> exportBundle() async {
    final questions = await getAll();
    final papers = await getPapers();
    final typeCounts = await tagCounts('type');
    final errorCounts = await tagCounts('error');

    final mastery = <String, int>{};
    var totalMistakes = 0;
    for (final q in questions) {
      mastery[q.mastery.name] = (mastery[q.mastery.name] ?? 0) + 1;
      totalMistakes += q.starred ? 1 : 0;
    }

    return {
      'schema': 'cuotixing.export',
      'schemaVersion': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'app': {'name': '错题星', 'version': '0.1.0', 'dbVersion': schemaVersion},
      'totals': {
        'questions': questions.length,
        'mistakes': totalMistakes,
        'mastery': mastery,
      },
      'tags': [
        for (final e in typeCounts.entries)
          {'name': e.key, 'kind': 'type', 'count': e.value},
        for (final e in errorCounts.entries)
          {'name': e.key, 'kind': 'error', 'count': e.value},
      ],
      'papers': papers.map((e) => e.toJson()).toList(),
      'questions': [
        for (final q in questions)
          {
            ...q.toJson(),
            'mistakeCount': q.starred ? 1 : 0,
            'problemImage': _relativeMediaPath(q.problemImage),
            'workingImage': _relativeMediaPath(q.workingImage),
            'notes': [
              for (final n in q.notes)
                {...n.toJson(), 'path': _relativeMediaPath(n.path)},
            ],
          },
      ],
    };
  }

  /// 与 SQLite 实现保持一致：归一为 `media/...` 相对路径。
  static String? _relativeMediaPath(String? path) {
    if (path == null || path.isEmpty || path.startsWith('asset:')) return path;
    final normalized = path.replaceAll('\\', '/');
    final index = normalized.lastIndexOf('/media/');
    if (index >= 0) return normalized.substring(index + 1);
    return path;
  }
}
