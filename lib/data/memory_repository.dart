import '../models/wrong_question.dart';
import 'wrong_question_repository.dart';

/// 内存仓库：用于单元测试 / Widget 测试 / 无数据库环境预览。
class InMemoryRepository implements WrongQuestionRepository {
  InMemoryRepository([Iterable<WrongQuestion> seed = const []]) {
    for (final q in seed) {
      _items[q.id] = q;
    }
  }

  final Map<String, WrongQuestion> _items = {};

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
}
