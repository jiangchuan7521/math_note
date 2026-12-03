import 'package:flutter/foundation.dart';

import '../data/paper_repository.dart';
import '../data/wrong_question_repository.dart';
import '../models/paper.dart';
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

  /// 按题型统计数量；优先使用仓库的 SQL 聚合（标签次数 = SUM(weight)）。
  Map<String, int> get typeCounts => _typeCounts;
  Map<String, int> get errorCounts => _errorCounts;

  Map<String, int> _typeCounts = const {};
  Map<String, int> _errorCounts = const {};

  /// 标签次数：优先走 [TagStatsRepository] 的聚合查询，否则回退内存 fold。
  Future<void> _refreshCounts() async {
    final repo = repository;
    if (repo is TagStatsRepository) {
      final statsRepo = repo as TagStatsRepository;
      _typeCounts = await statsRepo.tagCounts('type');
      _errorCounts = await statsRepo.tagCounts('error');
      return;
    }
    _typeCounts = _foldCounts((q) => q.typeTags);
    _errorCounts = _foldCounts((q) => q.errorTags);
  }

  Map<String, int> _foldCounts(List<String> Function(WrongQuestion) selector) {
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
    await _refreshCounts();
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
    await _refreshCounts();
    notifyListeners();
  }

  Future<void> updateQuestion(WrongQuestion question) async {
    final updated = question.copyWith(updatedAt: DateTime.now());
    await repository.update(updated);
    _questions = [
      for (final q in _questions) q.id == updated.id ? updated : q,
    ];
    await _refreshCounts();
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
    await _refreshCounts();
    notifyListeners();
  }

  Future<void> setMastery(WrongQuestion question, Mastery mastery) =>
      updateQuestion(question.copyWith(mastery: mastery));

  /// 又错一次：错误次数 +1（同时即收藏）。
  Future<void> star(WrongQuestion question) =>
      updateQuestion(question.copyWith(mistakeCount: question.mistakeCount + 1));

  /// 撤销一次：错误次数 -1（不为负）。
  Future<void> unstar(WrongQuestion question) => updateQuestion(
        question.copyWith(
          mistakeCount:
              question.mistakeCount > 0 ? question.mistakeCount - 1 : 0,
        ),
      );

  /// 兼容旧调用；语义统一为「又错一次，+1」。
  Future<void> toggleStar(WrongQuestion question) => star(question);

  /// 汇总统计，供分析报告使用。
  Future<QuestionStats> buildStats() async {
    final mastery = <Mastery, int>{
      for (final m in Mastery.values) m: 0,
    };
    var totalMistakes = 0;
    var starred = 0;
    for (final q in _questions) {
      mastery[q.mastery] = (mastery[q.mastery] ?? 0) + 1;
      totalMistakes += q.mistakeCount;
      if (q.starred) starred++;
    }
    return QuestionStats(
      totalQuestions: _questions.length,
      totalMistakes: totalMistakes,
      starredQuestions: starred,
      masteryCounts: mastery,
      typeCounts: Map.unmodifiable(_typeCounts),
      errorCounts: Map.unmodifiable(_errorCounts),
    );
  }

  // ---------- 关联 ----------

  List<SimilarQuestion> similarTo(WrongQuestion q, {int limit = 5}) =>
      classifier.similarTo(q, _questions, limit: limit);

  List<WrongQuestion> sameTagAs(WrongQuestion q, {int limit = 8}) =>
      classifier.sameTagQuestions(q, _questions, limit: limit);

  /// 自动题型归类，返回推荐标签。
  List<TypeGuess> suggestTypes(String text) => classifier.classify(text);

  // ---------- 试卷与导出 ----------

  PaperRepository? get _papers =>
      repository is PaperRepository ? repository as PaperRepository : null;

  Future<List<Paper>> loadPapers() async => _papers?.getPapers() ?? const [];

  Future<void> savePaper(Paper paper) async => _papers?.savePaper(paper);

  Future<void> deletePaper(String id) async => _papers?.deletePaper(id);

  /// 导出结构化数据包；仓库不支持时返回 null。
  Future<Map<String, dynamic>?> exportBundle() async {
    final repo = repository;
    if (repo is! ExportRepository) return null;
    return (repo as ExportRepository).exportBundle();
  }
}

/// 错题统计快照，供分析报告与结构化导出使用。
class QuestionStats {
  const QuestionStats({
    required this.totalQuestions,
    required this.totalMistakes,
    required this.starredQuestions,
    required this.masteryCounts,
    required this.typeCounts,
    required this.errorCounts,
  });

  final int totalQuestions;

  /// 所有错题的「错误次数」之和。
  final int totalMistakes;

  /// 至少错过一次的题目数。
  final int starredQuestions;

  final Map<Mastery, int> masteryCounts;
  final Map<String, int> typeCounts;
  final Map<String, int> errorCounts;

  Map<String, dynamic> toJson() => {
        'totalQuestions': totalQuestions,
        'totalMistakes': totalMistakes,
        'starredQuestions': starredQuestions,
        'mastery': {
          for (final e in masteryCounts.entries) e.key.name: e.value,
        },
        'typeCounts': typeCounts,
        'errorCounts': errorCounts,
      };
}
