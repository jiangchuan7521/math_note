import 'package:cuotixing/data/question_mapper.dart';
import 'package:cuotixing/models/wrong_question.dart';
import 'package:flutter_test/flutter_test.dart';

WrongQuestion _sample({bool starred = false}) => WrongQuestion(
      id: 'q1',
      problemText: '解方程 x² − 5x + 6 = 0',
      problemImage: '/data/user/0/app/media/images/a.jpg',
      workingImage: '/data/user/0/app/media/images/b.jpg',
      rawProblemOcr: '解方程: x2-5x+6=0',
      rawWorkingOcr: '解: (x-1)(x-6)=0',
      ocrHistory: [
        OcrRevision(
          text: '解方程: x2-5x+6=0',
          createdAt: DateTime(2026, 1, 1),
          engine: 'ML Kit 中文识别（端上）',
          elapsedMs: 412,
        ),
      ],
      typeTags: const ['方程与不等式', '整式与因式分解'],
      errorTags: const ['思路错误', '公式记错'],
      correctAnswer: 'x₁ = 2，x₂ = 3',
      solutions: const [
        Solution(id: 's1', title: '解法一', content: '因式分解'),
        Solution(id: 's2', title: '解法二', content: '求根公式'),
      ],
      notes: [
        QuestionNote(
          id: 'n1',
          kind: NoteKind.text,
          createdAt: DateTime(2026, 1, 2),
          text: '注意检验',
        ),
      ],
      mastery: Mastery.reviewing,
      starred: starred,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 3),
    );

void main() {
  group('QuestionMapper', () {
    test('结构化往返不丢字段', () {
      final original = _sample();
      final decoded = QuestionMapper.decode(QuestionMapper.encode(original));
      expect(decoded.toJson(), equals(original.toJson()));
    });

    test('题目行包含 mistake_count，且 starred 折算为 1', () {
      final row = QuestionMapper.encode(_sample(starred: true)).question;
      expect(row['mistake_count'], 1);
      final plain = QuestionMapper.encode(_sample()).question;
      expect(plain['mistake_count'], 0);
    });

    test('标签拆成带 weight 的行，题型 / 错因分开', () {
      final s = QuestionMapper.encode(_sample());
      final types = s.tags.where((t) => t['kind'] == 'type').toList();
      final errors = s.tags.where((t) => t['kind'] == 'error').toList();
      expect(types.length, 2);
      expect(errors.length, 2);
      expect(types.every((t) => t['weight'] == 1), isTrue);
      expect(types.every((t) => t['question_id'] == 'q1'), isTrue);
    });

    test('ocrHistory 与错题现场 OCR 拆成 ocr_revisions 行', () {
      final s = QuestionMapper.encode(_sample());
      final problem =
          s.ocrRevisions.where((r) => r['target'] == 'problem').toList();
      final working =
          s.ocrRevisions.where((r) => r['target'] == 'working').toList();
      expect(problem.length, 1);
      expect(problem.single['engine'], 'ML Kit 中文识别（端上）');
      expect(problem.single['elapsed_ms'], 412);
      expect(working.length, 1);
      expect(working.single['text'], '解: (x-1)(x-6)=0');
    });

    test('解法按 order_index 还原顺序', () {
      final decoded = QuestionMapper.decode(QuestionMapper.encode(_sample()));
      expect(decoded.solutions.map((s) => s.id).toList(), ['s1', 's2']);
    });

    test('assemble 在原始 OCR 列为空时用 ocr_revisions 兜底', () {
      final decoded = QuestionMapper.assemble(
        questionRow: {
          'id': 'q2',
          'problem_text': 'x',
          'mastery': 'unmastered',
          'mistake_count': 0,
          'created_at': DateTime(2026, 1, 1).toIso8601String(),
          'updated_at': DateTime(2026, 1, 1).toIso8601String(),
        },
        ocrRows: [
          {
            'target': 'problem',
            'text': '兜底题干',
            'source': 'ocr',
            'created_at': DateTime(2026, 1, 1).toIso8601String(),
          },
        ],
      );
      expect(decoded.rawProblemOcr, '兜底题干');
    });
  });

  group('LegacyConversion', () {
    test('starred=true 的旧数据折算为 mistakeCount=1', () {
      final structured = LegacyConversion.toStructured({
        'id': 'demo-quadratic',
        'problemText': 'x² − 5x + 6 = 0',
        'starred': true,
        'typeTags': ['方程与不等式'],
        'createdAt': '2026-01-01T00:00:00.000',
        'updatedAt': '2026-01-01T00:00:00.000',
      });
      expect(structured.question['mistake_count'], 1);
      expect(structured.id, 'demo-quadratic');
      expect(structured.tags.single['tag_name'], '方程与不等式');
    });

    test('旧数据已有 mistakeCount 时优先使用', () {
      final structured = LegacyConversion.toStructured({
        'id': 'q',
        'problemText': 'x',
        'starred': true,
        'mistakeCount': 5,
      });
      expect(structured.question['mistake_count'], 5);
    });

    test('未收藏的旧数据 mistakeCount=0', () {
      final structured = LegacyConversion.toStructured({
        'id': 'q',
        'problemText': 'x',
        'starred': false,
      });
      expect(structured.question['mistake_count'], 0);
    });
  });
}
