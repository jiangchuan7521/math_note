import '../models/wrong_question.dart';

/// 错题仓库抽象：便于替换实现（SQLite / 内存 / 未来的云同步）。
abstract class WrongQuestionRepository {
  Future<List<WrongQuestion>> getAll();
  Future<WrongQuestion?> getById(String id);
  Future<void> add(WrongQuestion question);
  Future<void> update(WrongQuestion question);
  Future<void> delete(String id);
}
