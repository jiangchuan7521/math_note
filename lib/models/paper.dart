/// 试卷模型。题目以「快照」方式保存，删除原错题不影响已出的卷。
library;

import 'wrong_question.dart';

/// 试卷来源。
enum PaperSource {
  history('错题合并'),
  ai('AI 出题');

  const PaperSource(this.label);
  final String label;

  static PaperSource fromName(String? name) => PaperSource.values.firstWhere(
        (s) => s.name == name,
        orElse: () => PaperSource.history,
      );
}

/// 试卷中的一道题（快照，不随原错题变化）。
class PaperItem {
  const PaperItem({
    required this.id,
    required this.problemText,
    this.questionId,
    this.orderIndex = 0,
    this.correctAnswer = '',
    this.solutions = const [],
    this.typeTags = const [],
  });

  final String id;

  /// 来源错题 id；AI 生成题为 null。
  final String? questionId;
  final int orderIndex;
  final String problemText;
  final String correctAnswer;
  final List<Solution> solutions;
  final List<String> typeTags;

  PaperItem copyWith({int? orderIndex}) => PaperItem(
        id: id,
        questionId: questionId,
        orderIndex: orderIndex ?? this.orderIndex,
        problemText: problemText,
        correctAnswer: correctAnswer,
        solutions: solutions,
        typeTags: typeTags,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'questionId': questionId,
        'orderIndex': orderIndex,
        'problemText': problemText,
        'correctAnswer': correctAnswer,
        'solutions': solutions.map((e) => e.toJson()).toList(),
        'typeTags': typeTags,
      };

  factory PaperItem.fromJson(Map<String, dynamic> json) => PaperItem(
        id: json['id'] as String? ?? '',
        questionId: json['questionId'] as String?,
        orderIndex: json['orderIndex'] as int? ?? 0,
        problemText: json['problemText'] as String? ?? '',
        correctAnswer: json['correctAnswer'] as String? ?? '',
        solutions: (json['solutions'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(Solution.fromJson)
            .toList(),
        typeTags: (json['typeTags'] as List<dynamic>? ?? [])
            .whereType<String>()
            .toList(),
      );
}

/// 一套试卷。
class Paper {
  const Paper({
    required this.id,
    required this.title,
    required this.createdAt,
    this.source = PaperSource.history,
    this.typeTag,
    this.items = const [],
    this.meta,
  });

  final String id;
  final String title;
  final PaperSource source;

  /// 组卷依据的题型标签（AI 出题时使用）。
  final String? typeTag;
  final DateTime createdAt;
  final List<PaperItem> items;

  /// 附加信息（如 AI 出题使用的模型、提示词等）。
  final Map<String, dynamic>? meta;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'source': source.name,
        'typeTag': typeTag,
        'createdAt': createdAt.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
        'meta': meta,
      };

  factory Paper.fromJson(Map<String, dynamic> json) => Paper(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        source: PaperSource.fromName(json['source'] as String?),
        typeTag: json['typeTag'] as String?,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        items: (json['items'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(PaperItem.fromJson)
            .toList(),
        meta: json['meta'] as Map<String, dynamic>?,
      );
}
