import 'package:flutter/foundation.dart';

import '../data/wrong_question_repository.dart';
import '../models/wrong_question.dart';
import '../services/classifier.dart';
import '../services/media_store.dart';
import '../services/ocr_service.dart';

/// 应用级状态：错题集合、筛选条件、相似题计算。
class AppState extends ChangeNotifier {
  AppState({
    required this.repository,
    required this.ocr,
    required this.media,
    this.classifier = const QuestionClassifier(),
    String? startupError,
  }) : _startupError = startupError;

  final WrongQuestionRepository repository;
  final OcrService ocr;
  final MediaStore media;
  final QuestionClassifier classifier;

  /// 启动阶段的致命错误（如数据库打不开），在 [init] 后作为 [error] 呈现给用户。
  final String? _startupError;

  List<WrongQuestion> _questions = const [];
  bool _loading = true;
  String? _error;

  String _query = '';
  final Set<String> _typeFilter = {};
  final Set<String> _errorFilter = {};
  Mastery? _masteryFilter;

  // ---------- 只读状态 ----------

  bool get loading => _loading;
  String? get error => _error;
  List<WrongQuestion> get questions => List.unmodifiable(_questions);

  String get query => _query;
  Set<String> get typeFilter => Set.unmodifiable(_typeFilter);
  Set<String> get errorFilter => Set.unmodifiable(_errorFilter);
  Mastery? get masteryFilter => _masteryFilter;

  bool get hasActiveFilter =>
      _typeFilter.isNotEmpty ||
      _errorFilter.isNotEmpty ||
      _masteryFilter != null ||
      _query.trim().isNotEmpty;

  WrongQuestion? findById(String id) {
    for (final q in _questions) {
      if (q.id == id) return q;
    }
    return null;
  }

  List<WrongQuestion> get visibleQuestions {
    final keyword = _query.trim().toLowerCase();
    final list = _questions.where((q) {
      if (_typeFilter.isNotEmpty && !q.typeTags.any(_typeFilter.contains)) {
        return false;
      }
      if (_errorFilter.isNotEmpty && !q.errorTags.any(_errorFilter.contains)) {
        return false;
      }
      if (_masteryFilter != null && q.mastery != _masteryFilter) return false;
      if (keyword.isNotEmpty) {
        final haystack = [
          q.problemText,
          q.correctAnswer,
          ...q.typeTags,
          ...q.errorTags,
        ].join(' ').toLowerCase();
        if (!haystack.contains(keyword)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// 按题型统计真实数量（用于筛选芯片角标）。
  Map<String, int> get typeCounts => _counts((q) => q.typeTags);
  Map<String, int> get errorCounts => _counts((q) => q.errorTags);

  Map<String, int> _counts(List<String> Function(WrongQuestion) selector) {
    final map = <String, int>{};
    for (final q in _questions) {
      for (final tag in selector(q)) {
        map[tag] = (map[tag] ?? 0) + 1;
      }
    }
    return map;
  }

  int get totalCount => _questions.length;

  int get thisWeekCount {
    final threshold = DateTime.now().subtract(const Duration(days: 7));
    return _questions.where((q) => q.createdAt.isAfter(threshold)).length;
  }

  int get reviewCount => _questions
      .where((q) => q.mastery != Mastery.mastered)
      .length;

  int get masteredCount =>
      _questions.where((q) => q.mastery == Mastery.mastered).length;

  // ---------- 生命周期 ----------

  Future<void> init() async {
    _loading = true;
    notifyListeners();
    try {
      _questions = await repository.getAll();
      _error = _startupError;
    } catch (e) {
      _error = '读取本地错题失败：$e';
    }
    _loading = false;
    notifyListeners();
  }

  // ---------- 筛选 ----------

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  void toggleType(String tag) {
    if (!_typeFilter.add(tag)) _typeFilter.remove(tag);
    notifyListeners();
  }

  void toggleError(String tag) {
    if (!_errorFilter.add(tag)) _errorFilter.remove(tag);
    notifyListeners();
  }

  void setMasteryFilter(Mastery? mastery) {
    _masteryFilter = mastery;
    notifyListeners();
  }

  void clearFilters() {
    _typeFilter.clear();
    _errorFilter.clear();
    _masteryFilter = null;
    _query = '';
    notifyListeners();
  }

  // ---------- 增删改 ----------

  Future<void> addQuestion(WrongQuestion question) async {
    await repository.add(question);
    _questions = [question, ..._questions];
    notifyListeners();
  }

  Future<void> updateQuestion(WrongQuestion question) async {
    final updated = question.copyWith(updatedAt: DateTime.now());
    await repository.update(updated);
    _questions = [
      for (final q in _questions) q.id == updated.id ? updated : q,
    ];
    notifyListeners();
  }

  Future<void> deleteQuestion(String id) async {
    final target = findById(id);
    await repository.delete(id);
    _questions = _questions.where((q) => q.id != id).toList();
    if (target != null) {
      await media.deleteIfExists(target.problemImage);
      await media.deleteIfExists(target.workingImage);
      for (final note in target.notes) {
        if (note.kind != NoteKind.text) {
          await media.deleteIfExists(note.path);
        }
      }
    }
    notifyListeners();
  }

  Future<void> setMastery(WrongQuestion question, Mastery mastery) =>
      updateQuestion(question.copyWith(mastery: mastery));

  Future<void> toggleStar(WrongQuestion question) =>
      updateQuestion(question.copyWith(starred: !question.starred));

  // ---------- 关联 ----------

  List<SimilarQuestion> similarTo(WrongQuestion q, {int limit = 5}) =>
      classifier.similarTo(q, _questions, limit: limit);

  List<WrongQuestion> sameTagAs(WrongQuestion q, {int limit = 8}) =>
      classifier.sameTagQuestions(q, _questions, limit: limit);

  /// 自动题型归类，返回推荐标签。
  List<TypeGuess> suggestTypes(String text) => classifier.classify(text);
}
