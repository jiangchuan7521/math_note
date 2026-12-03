import 'package:uuid/uuid.dart';

import '../models/paper.dart';
import '../models/wrong_question.dart';
import 'ai/ai_service.dart';

/// 组卷：把「历史错题」或「AI 生成的题目」组装成一套试卷快照。
///
/// 题目以快照方式保存，删除原错题不会影响已出的卷。
class PaperBuilder {
  const PaperBuilder._();

  /// 从选中的历史错题合并成卷（保留题干、答案、解法与题型标签快照）。
  static Paper fromQuestions(
    List<WrongQuestion> questions, {
    String? title,
  }) {
    final now = DateTime.now();
    return Paper(
      id: const Uuid().v4(),
      title: title ?? _historyTitle(now),
      source: PaperSource.history,
      createdAt: now,
      items: [
        for (var i = 0; i < questions.length; i++)
          PaperItem(
            id: const Uuid().v4(),
            questionId: questions[i].id,
            orderIndex: i,
            problemText: questions[i].problemText,
            correctAnswer: questions[i].correctAnswer,
            solutions: questions[i].solutions,
            typeTags: questions[i].typeTags,
          ),
      ],
    );
  }

  /// 把 AI 生成的题目组装成卷（`questionId` 为空，表示非历史错题）。
  static Paper fromGenerated(
    String typeTag,
    List<GeneratedQuestion> generated, {
    String? title,
    Map<String, dynamic>? meta,
  }) {
    final now = DateTime.now();
    return Paper(
      id: const Uuid().v4(),
      title: title ?? '$typeTag · AI 出题',
      source: PaperSource.ai,
      typeTag: typeTag,
      createdAt: now,
      meta: meta,
      items: [
        for (var i = 0; i < generated.length; i++)
          PaperItem(
            id: const Uuid().v4(),
            orderIndex: i,
            problemText: generated[i].problemText,
            correctAnswer: generated[i].correctAnswer,
            solutions: generated[i].solution.trim().isEmpty
                ? const []
                : [
                    Solution(
                      id: const Uuid().v4(),
                      title: '解答',
                      content: generated[i].solution,
                    ),
                  ],
          ),
      ],
    );
  }

  static String _historyTitle(DateTime now) =>
      '错题重练 · ${now.month}月${now.day}日 '
      '${now.hour.toString().padLeft(2, '0')}:'
      '${now.minute.toString().padLeft(2, '0')}';
}
