import 'dart:convert';

import '../../models/ai_config.dart';
import 'ai_client.dart';
import 'ai_exception.dart';

/// 由「配置 + 密钥」构造 [AiClient]，构造注入便于测试替换。
typedef AiClientBuilder = AiClient Function(AiProfile profile, String apiKey);

/// AI 能力服务：识图、解答、出题、连通性测试。
///
/// 全部方法都以「显式传入 [AiProfile] 与 apiKey」的方式调用，
/// 因此本类自身不持有任何状态，也不需要感知设置页的存在。
class AiService {
  AiService({AiClientBuilder? clientBuilder})
      : _build = clientBuilder ?? _defaultBuilder;

  final AiClientBuilder _build;

  static AiClient _defaultBuilder(AiProfile profile, String apiKey) =>
      AiClient(baseUrl: profile.baseUrl, apiKey: apiKey);

  // ---------- 提示词 ----------

  static const String _ocrPrompt =
      '你是一个中文数学题目识别引擎。请识别图片中的所有文字与公式，'
      '保持运算符、上下标与符号的原始含义，按阅读顺序输出纯文本，'
      '不要添加任何解释、标题或 Markdown 代码块。';

  // ---------- 能力 ----------

  /// 云端拍照识图：返回识别到的文本。
  Future<String> recognizeImage({
    required AiProfile profile,
    required String apiKey,
    required String imagePath,
  }) async {
    final model = _visionModelOf(profile);
    final raw = await _build(profile, apiKey).vision(
      _ocrPrompt,
      imagePath,
      model: model,
    );
    return AiJson.stripFences(raw).trim();
  }

  /// 解答一道题，要求模型返回严格 JSON；解析失败时以纯文本兜底。
  Future<SolveResult> solve({
    required AiProfile profile,
    required String apiKey,
    required String problemText,
    String? correctAnswer,
    List<String> typeTags = const [],
  }) async {
    final prompt = StringBuffer()
      ..writeln('你是一位中学数学老师。请解答下面的题目，并严格按 JSON 输出。')
      ..writeln('题目：${problemText.trim()}');
    if (correctAnswer != null && correctAnswer.trim().isNotEmpty) {
      prompt.writeln('参考答案：${correctAnswer.trim()}');
    }
    if (typeTags.isNotEmpty) {
      prompt.writeln('涉及题型：${typeTags.join('、')}');
    }
    prompt
      ..writeln('只输出如下 JSON，不要有额外文字：')
      ..writeln('{"answer":"最终答案","steps":["第一步","第二步","……"]}');

    final raw = await _build(profile, apiKey).chat(
      [AiMessage('user', prompt.toString())],
      model: profile.model,
      temperature: 0.2,
    );
    return SolveResult.parse(raw);
  }

  /// 依据题型标签生成一套试题；解析失败时以纯文本兜底为一道题。
  Future<List<GeneratedQuestion>> generatePaper({
    required AiProfile profile,
    required String apiKey,
    required String typeTag,
    int count = 10,
    String difficulty = '中等',
  }) async {
    final safeCount = count.clamp(1, 50);
    final prompt = StringBuffer()
      ..writeln('你是一位中学数学命题老师。请围绕「$typeTag」这一题型，'
          '出 $safeCount 道难度为「$difficulty」的题目，并给出答案与简要解答。')
      ..writeln('只输出如下 JSON，不要有额外文字：')
      ..writeln('{"questions":[{"problem":"题干","answer":"答案",'
          '"solution":"解答过程"}]}');

    final raw = await _build(profile, apiKey).chat(
      [AiMessage('user', prompt.toString())],
      model: profile.model,
      temperature: 0.7,
    );
    return GeneratedQuestion.parseList(raw);
  }

  /// 连通性测试：成功返回模型回复，失败抛出 [AiException]。
  Future<String> testConnection({
    required AiProfile profile,
    required String apiKey,
  }) async {
    final reply = await _build(profile, apiKey).chat(
      const [AiMessage('user', '你好，请只回复「连接成功」四个字。')],
      model: profile.model,
      temperature: 0,
    );
    return reply.trim();
  }

  static String _visionModelOf(AiProfile profile) {
    final vision = profile.visionModel?.trim();
    if (vision != null && vision.isNotEmpty) return vision;
    return profile.model;
  }
}

/// 解答结果。
class SolveResult {
  const SolveResult({
    required this.answer,
    required this.steps,
    required this.raw,
    required this.parsed,
  });

  final String answer;
  final List<String> steps;

  /// 模型原始回复（留档，便于人工校对）。
  final String raw;

  /// 是否为结构化解析结果；false 表示走纯文本兜底。
  final bool parsed;

  bool get isFallback => !parsed;

  factory SolveResult.parse(String raw) {
    final json = AiJson.tryDecodeObject(raw);
    if (json == null) {
      return SolveResult(
        answer: '',
        steps: const [],
        raw: raw.trim(),
        parsed: false,
      );
    }
    final answer = '${json['answer'] ?? json['答案'] ?? ''}'.trim();
    final steps = <String>[];
    final rawSteps = json['steps'] ?? json['步骤'];
    if (rawSteps is List) {
      for (final step in rawSteps) {
        final text = '${step ?? ''}'.trim();
        if (text.isNotEmpty) steps.add(text);
      }
    } else if (rawSteps is String && rawSteps.trim().isNotEmpty) {
      steps.add(rawSteps.trim());
    }
    return SolveResult(
      answer: answer,
      steps: steps,
      raw: raw.trim(),
      parsed: true,
    );
  }
}

/// AI 生成的一道题。
class GeneratedQuestion {
  const GeneratedQuestion({
    required this.problemText,
    this.correctAnswer = '',
    this.solution = '',
  });

  final String problemText;
  final String correctAnswer;
  final String solution;

  static List<GeneratedQuestion> parseList(String raw) {
    final items = <GeneratedQuestion>[];
    final json = AiJson.tryDecodeObject(raw);
    if (json != null) {
      final list = json['questions'] ?? json['题目'];
      if (list is List) {
        for (final item in list) {
          if (item is! Map<String, dynamic>) continue;
          final problem =
              '${item['problem'] ?? item['problemText'] ?? item['题干'] ?? ''}'.trim();
          if (problem.isEmpty) continue;
          items.add(
            GeneratedQuestion(
              problemText: problem,
              correctAnswer:
                  '${item['answer'] ?? item['correctAnswer'] ?? item['答案'] ?? ''}'
                      .trim(),
              solution: '${item['solution'] ?? item['解答'] ?? ''}'.trim(),
            ),
          );
        }
      }
    }
    if (items.isEmpty) {
      // 文本兜底：不报错，把整段回复作为一道题，交用户人工校对。
      final text = raw.trim();
      if (text.isNotEmpty) {
        items.add(GeneratedQuestion(problemText: text));
      }
    }
    return items;
  }
}

/// AI 文本 → JSON 的宽松解析工具。
class AiJson {
  const AiJson._();

  /// 剥离 Markdown 围栏后尝试解析出 JSON 对象；失败返回 null。
  static Map<String, dynamic>? tryDecodeObject(String raw) {
    final text = stripFences(raw);
    final direct = _tryDecode(text);
    if (direct != null) return direct;
    // 退一步：截取首个 `{` 到末个 `}` 之间的内容。
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start >= 0 && end > start) {
      return _tryDecode(text.substring(start, end + 1));
    }
    return null;
  }

  /// 去掉 Markdown 代码围栏，如 ` ```json ... ``` `。
  static String stripFences(String raw) {
    final text = raw.trim();
    if (!text.contains('```')) return text;
    final start = text.indexOf('```');
    var tail = text.substring(start + 3);
    if (tail.toLowerCase().startsWith('json')) {
      tail = tail.substring(4);
    }
    final end = tail.indexOf('```');
    if (end >= 0) tail = tail.substring(0, end);
    return tail.trim();
  }

  static Map<String, dynamic>? _tryDecode(String text) {
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // 忽略，交由上层兜底。
    }
    return null;
  }
}
