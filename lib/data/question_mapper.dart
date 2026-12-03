import '../models/wrong_question.dart';

/// 结构化行集合：把一道错题拆成「主表一行 + 四张子表若干行」。
///
/// 完全不依赖数据库，可直接用于单元测试、迁移与跨平台转换。
class StructuredQuestion {
  const StructuredQuestion({
    required this.question,
    this.ocrRevisions = const [],
    this.solutions = const [],
    this.notes = const [],
    this.tags = const [],
  });

  /// `questions` 表的一行。
  final Map<String, Object?> question;

  /// `ocr_revisions` 表的若干行。
  final List<Map<String, Object?>> ocrRevisions;

  /// `solutions` 表的若干行。
  final List<Map<String, Object?>> solutions;

  /// `notes` 表的若干行。
  final List<Map<String, Object?>> notes;

  /// `question_tags` 表的若干行。
  final List<Map<String, Object?>> tags;

  String get id => question['id'] as String;
}

/// 纯函数映射：`WrongQuestion ⇄ StructuredQuestion`。
///
/// 关键点：标签拆成带 `weight` 的行，标签次数即 `SUM(weight)`；
/// OCR 历史拆成带 `target`（problem / working）的行；
/// 解法按 `order_index` 保留原顺序。
class QuestionMapper {
  const QuestionMapper._();

  // ---------- 写：WrongQuestion → StructuredQuestion ----------

  /// [mistakeCount] 未指定时按 `starred` 推断（阶段 2 由模型字段直接提供）。
  static StructuredQuestion encode(WrongQuestion q, {int? mistakeCount}) {
    final count = mistakeCount ?? (q.starred ? 1 : 0);
    return StructuredQuestion(
      question: {
        'id': q.id,
        'problem_text': q.problemText,
        'correct_answer': q.correctAnswer,
        'problem_image': q.problemImage,
        'working_image': q.workingImage,
        'raw_problem_ocr': q.rawProblemOcr,
        'raw_working_ocr': q.rawWorkingOcr,
        'mastery': q.mastery.name,
        'mistake_count': count,
        'created_at': q.createdAt.toIso8601String(),
        'updated_at': q.updatedAt.toIso8601String(),
      },
      ocrRevisions: _ocrRows(q),
      solutions: [
        for (var i = 0; i < q.solutions.length; i++)
          {
            'id': q.solutions[i].id,
            'question_id': q.id,
            'title': q.solutions[i].title,
            'content': q.solutions[i].content,
            'order_index': i,
          },
      ],
      notes: [
        for (final n in q.notes)
          {
            'id': n.id,
            'question_id': q.id,
            'kind': n.kind.name,
            'text': n.text,
            'path': n.path,
            'duration_ms': n.durationMs,
            'created_at': n.createdAt.toIso8601String(),
          },
      ],
      tags: [
        for (final t in q.typeTags)
          {'question_id': q.id, 'tag_name': t, 'kind': 'type', 'weight': 1},
        for (final t in q.errorTags)
          {'question_id': q.id, 'tag_name': t, 'kind': 'error', 'weight': 1},
      ],
    );
  }

  static List<Map<String, Object?>> _ocrRows(WrongQuestion q) {
    final rows = <Map<String, Object?>>[];
    for (var i = 0; i < q.ocrHistory.length; i++) {
      final r = q.ocrHistory[i];
      rows.add({
        'id': '${q.id}::ocr::problem::$i',
        'question_id': q.id,
        'target': 'problem',
        'text': r.text,
        'source': r.source,
        'engine': r.engine,
        'elapsed_ms': r.elapsedMs,
        'created_at': r.createdAt.toIso8601String(),
      });
    }
    // 错题现场图的 OCR 原文也留档一条，便于复盘「当时的错误识别 / 错误过程」。
    if (q.rawWorkingOcr.isNotEmpty) {
      rows.add({
        'id': '${q.id}::ocr::working',
        'question_id': q.id,
        'target': 'working',
        'text': q.rawWorkingOcr,
        'source': 'ocr',
        'engine': null,
        'elapsed_ms': null,
        'created_at': q.createdAt.toIso8601String(),
      });
    }
    return rows;
  }

  // ---------- 读：StructuredQuestion → WrongQuestion ----------

  static WrongQuestion decode(StructuredQuestion s) => assemble(
        questionRow: s.question,
        ocrRows: s.ocrRevisions,
        solutionRows: s.solutions,
        noteRows: s.notes,
        tagRows: s.tags,
      );

  /// 由各表查询结果重组为领域对象；不改变 legacy 语义。
  static WrongQuestion assemble({
    required Map<String, Object?> questionRow,
    List<Map<String, Object?>> ocrRows = const [],
    List<Map<String, Object?>> solutionRows = const [],
    List<Map<String, Object?>> noteRows = const [],
    List<Map<String, Object?>> tagRows = const [],
  }) {
    var rawProblemOcr = questionRow['raw_problem_ocr'] as String? ?? '';
    var rawWorkingOcr = questionRow['raw_working_ocr'] as String? ?? '';

    final ocrHistory = <OcrRevision>[];
    for (final r in ocrRows) {
      final target = r['target'] as String? ?? 'problem';
      final revision = OcrRevision(
        text: r['text'] as String? ?? '',
        createdAt: _date(r['created_at']),
        source: r['source'] as String? ?? 'ocr',
        engine: r['engine'] as String?,
        elapsedMs: r['elapsed_ms'] as int?,
      );
      if (target == 'working') {
        if (rawWorkingOcr.isEmpty) rawWorkingOcr = revision.text;
      } else {
        ocrHistory.add(revision);
        if (rawProblemOcr.isEmpty) rawProblemOcr = revision.text;
      }
    }

    final sortedSolutions = [...solutionRows]..sort(
        (a, b) => _int(a['order_index']).compareTo(_int(b['order_index'])),
      );
    final sortedNotes = [...noteRows]..sort(
        (a, b) => _date(a['created_at']).compareTo(_date(b['created_at'])),
      );

    final mistakeCount = _int(questionRow['mistake_count']);

    return WrongQuestion(
      id: questionRow['id'] as String? ?? '',
      problemText: questionRow['problem_text'] as String? ?? '',
      problemImage: questionRow['problem_image'] as String?,
      workingImage: questionRow['working_image'] as String?,
      rawProblemOcr: rawProblemOcr,
      rawWorkingOcr: rawWorkingOcr,
      ocrHistory: ocrHistory,
      typeTags: _tags(tagRows, 'type'),
      errorTags: _tags(tagRows, 'error'),
      correctAnswer: questionRow['correct_answer'] as String? ?? '',
      solutions: [
        for (final r in sortedSolutions)
          Solution(
            id: r['id'] as String? ?? '',
            title: r['title'] as String? ?? '',
            content: r['content'] as String? ?? '',
          ),
      ],
      notes: [
        for (final r in sortedNotes)
          QuestionNote(
            id: r['id'] as String? ?? '',
            kind: NoteKind.fromName(r['kind'] as String?),
            createdAt: _date(r['created_at']),
            text: r['text'] as String?,
            path: r['path'] as String?,
            durationMs: r['duration_ms'] as int?,
          ),
      ],
      mastery: Mastery.fromName(questionRow['mastery'] as String?),
      // 阶段 2 起 starred 改为派生属性，此处保留字段赋值即可。
      starred: mistakeCount > 0,
      createdAt: _date(questionRow['created_at']),
      updatedAt: _date(questionRow['updated_at']),
    );
  }

  static List<String> _tags(List<Map<String, Object?>> rows, String kind) => [
        for (final r in rows)
          if ((r['kind'] as String?) == kind) r['tag_name'] as String? ?? '',
      ].where((e) => e.isNotEmpty).toList();

  static int _int(Object? value) =>
      value is int ? value : int.tryParse('${value ?? ''}') ?? 0;

  static DateTime _date(Object? value) =>
      DateTime.tryParse('${value ?? ''}') ?? DateTime.now();
}

/// 旧版（v1 单表 JSON）行到结构化行集合的转换。
class LegacyConversion {
  const LegacyConversion._();

  /// `mistakeCount` 优先取 payload；否则按旧字段 `starred` 折算为 1 / 0。
  static StructuredQuestion toStructured(Map<String, dynamic> payload) {
    final question = WrongQuestion.fromJson(payload);
    final raw = payload['mistakeCount'];
    final count = raw is int
        ? raw
        : ((payload['starred'] as bool? ?? false) ? 1 : 0);
    return QuestionMapper.encode(question, mistakeCount: count);
  }
}
