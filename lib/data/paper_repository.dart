import '../models/paper.dart';

/// 标签次数统计：标签次数 = 该标签下所有题目的 weight 之和。
/// 与 `WrongQuestionRepository` 分离，便于分别替换实现。
abstract class TagStatsRepository {
  /// [kind] 取 `type`（题型）或 `error`（错因）。
  Future<Map<String, int>> tagCounts(String kind);
}

/// 试卷存储。
abstract class PaperRepository {
  Future<List<Paper>> getPapers();
  Future<Paper?> getPaper(String id);

  /// 新增或整体覆盖一套试卷。
  Future<void> savePaper(Paper paper);
  Future<void> deletePaper(String id);
}

/// 结构化导出：产出可直接序列化为 JSON 的数据包，
/// 便于跨平台迁移或喂给 AI agent（如 Muse、小豆）分析。
abstract class ExportRepository {
  Future<Map<String, dynamic>> exportBundle();
}
