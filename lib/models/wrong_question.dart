/// 核心数据模型。保持纯 Dart，便于在任意平台与单元测试中复用。
library;

/// 掌握程度。
enum Mastery {
  unmastered('未掌握'),
  reviewing('需复习'),
  mastered('已掌握');

  const Mastery(this.label);
  final String label;

  static Mastery fromName(String? name) => Mastery.values.firstWhere(
        (m) => m.name == name,
        orElse: () => Mastery.unmastered,
      );
}

/// 备注类型：文字 / 手写 / 语音。
enum NoteKind {
  text('文字'),
  handwriting('手写'),
  voice('语音');

  const NoteKind(this.label);
  final String label;

  static NoteKind fromName(String? name) => NoteKind.values.firstWhere(
        (k) => k.name == name,
        orElse: () => NoteKind.text,
      );
}

/// 一次 OCR 识别结果的留档。
class OcrRevision {
  const OcrRevision({
    required this.text,
    required this.createdAt,
    this.source = 'ocr',
    this.engine,
    this.elapsedMs,
  });

  /// 识别 / 校对后的文本。
  final String text;
  final DateTime createdAt;

  /// ocr：机器识别原文；manual：人工校对版本。
  final String source;
  final String? engine;
  final int? elapsedMs;

  bool get isManual => source == 'manual';

  Map<String, dynamic> toJson() => {
        'text': text,
        'createdAt': createdAt.toIso8601String(),
        'source': source,
        if (engine != null) 'engine': engine,
        if (elapsedMs != null) 'elapsedMs': elapsedMs,
      };

  factory OcrRevision.fromJson(Map<String, dynamic> json) => OcrRevision(
        text: json['text'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        source: json['source'] as String? ?? 'ocr',
        engine: json['engine'] as String?,
        elapsedMs: json['elapsedMs'] as int?,
      );
}

/// 一种解法（可有多解）。
class Solution {
  const Solution({
    required this.id,
    required this.title,
    required this.content,
  });

  final String id;
  final String title;
  final String content;

  Solution copyWith({String? title, String? content}) => Solution(
        id: id,
        title: title ?? this.title,
        content: content ?? this.content,
      );

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'content': content};

  factory Solution.fromJson(Map<String, dynamic> json) => Solution(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        content: json['content'] as String? ?? '',
      );
}

/// 错题备注：支持文字、手写图、语音。
class QuestionNote {
  const QuestionNote({
    required this.id,
    required this.kind,
    required this.createdAt,
    this.text,
    this.path,
    this.durationMs,
  });

  final String id;
  final NoteKind kind;
  final DateTime createdAt;
  final String? text;
  final String? path;
  final int? durationMs;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'createdAt': createdAt.toIso8601String(),
        if (text != null) 'text': text,
        if (path != null) 'path': path,
        if (durationMs != null) 'durationMs': durationMs,
      };

  factory QuestionNote.fromJson(Map<String, dynamic> json) => QuestionNote(
        id: json['id'] as String? ?? '',
        kind: NoteKind.fromName(json['kind'] as String?),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        text: json['text'] as String?,
        path: json['path'] as String?,
        durationMs: json['durationMs'] as int?,
      );
}

/// 一道数学错题。
class WrongQuestion {
  const WrongQuestion({
    required this.id,
    required this.problemText,
    required this.createdAt,
    required this.updatedAt,
    this.problemImage,
    this.workingImage,
    this.rawProblemOcr = '',
    this.rawWorkingOcr = '',
    this.ocrHistory = const [],
    this.typeTags = const [],
    this.errorTags = const [],
    this.correctAnswer = '',
    this.solutions = const [],
    this.notes = const [],
    this.mastery = Mastery.unmastered,
    this.mistakeCount = 0,
  });

  final String id;

  /// 题干（OCR 后经人工校对）。
  final String problemText;

  /// 题目原图路径。以 `asset:` 开头表示内置资源，否则为本地文件。
  final String? problemImage;

  /// 错题现场原图（记录错误做题过程）。
  final String? workingImage;

  /// 题目图的 OCR 原始识别结果。
  final String rawProblemOcr;

  /// 错题现场图的 OCR 原始识别结果。
  final String rawWorkingOcr;

  /// OCR 识别与校对历史（包含“错误 OCR 过程”的留档）。
  final List<OcrRevision> ocrHistory;

  /// 题型标签（自动归类，可调整）。
  final List<String> typeTags;

  /// 错误类型标签（手动标注）。
  final List<String> errorTags;

  final String correctAnswer;
  final List<Solution> solutions;
  final List<QuestionNote> notes;
  final Mastery mastery;

  /// 错误次数 = 收藏次数（每点一次「又错一次」累加）。
  final int mistakeCount;

  /// 是否已收藏（派生属性：错误次数大于 0）。
  bool get starred => mistakeCount > 0;

  final DateTime createdAt;
  final DateTime updatedAt;

  WrongQuestion copyWith({
    String? problemText,
    String? problemImage,
    String? workingImage,
    String? rawProblemOcr,
    String? rawWorkingOcr,
    List<OcrRevision>? ocrHistory,
    List<String>? typeTags,
    List<String>? errorTags,
    String? correctAnswer,
    List<Solution>? solutions,
    List<QuestionNote>? notes,
    Mastery? mastery,
    int? mistakeCount,
    DateTime? updatedAt,
  }) =>
      WrongQuestion(
        id: id,
        problemText: problemText ?? this.problemText,
        problemImage: problemImage ?? this.problemImage,
        workingImage: workingImage ?? this.workingImage,
        rawProblemOcr: rawProblemOcr ?? this.rawProblemOcr,
        rawWorkingOcr: rawWorkingOcr ?? this.rawWorkingOcr,
        ocrHistory: ocrHistory ?? this.ocrHistory,
        typeTags: typeTags ?? this.typeTags,
        errorTags: errorTags ?? this.errorTags,
        correctAnswer: correctAnswer ?? this.correctAnswer,
        solutions: solutions ?? this.solutions,
        notes: notes ?? this.notes,
        mastery: mastery ?? this.mastery,
        mistakeCount: mistakeCount ?? this.mistakeCount,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'problemText': problemText,
        'problemImage': problemImage,
        'workingImage': workingImage,
        'rawProblemOcr': rawProblemOcr,
        'rawWorkingOcr': rawWorkingOcr,
        'ocrHistory': ocrHistory.map((e) => e.toJson()).toList(),
        'typeTags': typeTags,
        'errorTags': errorTags,
        'correctAnswer': correctAnswer,
        'solutions': solutions.map((e) => e.toJson()).toList(),
        'notes': notes.map((e) => e.toJson()).toList(),
        'mastery': mastery.name,
        'mistakeCount': mistakeCount,
        'starred': starred,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory WrongQuestion.fromJson(Map<String, dynamic> json) => WrongQuestion(
        id: json['id'] as String? ?? '',
        problemText: json['problemText'] as String? ?? '',
        problemImage: json['problemImage'] as String?,
        workingImage: json['workingImage'] as String?,
        rawProblemOcr: json['rawProblemOcr'] as String? ?? '',
        rawWorkingOcr: json['rawWorkingOcr'] as String? ?? '',
        ocrHistory: (json['ocrHistory'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(OcrRevision.fromJson)
            .toList(),
        typeTags: (json['typeTags'] as List<dynamic>? ?? [])
            .whereType<String>()
            .toList(),
        errorTags: (json['errorTags'] as List<dynamic>? ?? [])
            .whereType<String>()
            .toList(),
        correctAnswer: json['correctAnswer'] as String? ?? '',
        solutions: (json['solutions'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(Solution.fromJson)
            .toList(),
        notes: (json['notes'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(QuestionNote.fromJson)
            .toList(),
        mastery: Mastery.fromName(json['mastery'] as String?),
        mistakeCount: (json['mistakeCount'] as int?) ??
            ((json['starred'] as bool? ?? false) ? 1 : 0),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}
