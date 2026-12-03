import 'package:cuotixing/models/wrong_question.dart';
import 'package:cuotixing/services/classifier.dart';
import 'package:flutter_test/flutter_test.dart';

WrongQuestion question({
  required String id,
  required String text,
  List<String> types = const [],
  List<String> errors = const [],
  DateTime? createdAt,
}) {
  return WrongQuestion(
    id: id,
    problemText: text,
    typeTags: types,
    errorTags: errors,
    createdAt: createdAt ?? DateTime(2026, 1, 1),
    updatedAt: createdAt ?? DateTime(2026, 1, 1),
  );
}

void main() {
  const classifier = QuestionClassifier();

  group('题型自动归类', () {
    test('识别一元二次方程', () {
      final guesses = classifier.classify('解方程：x² − 5x + 6 = 0');
      expect(guesses, isNotEmpty);
      expect(guesses.first.name, '方程与不等式');
      expect(guesses.first.confidence, greaterThan(0.3));
    });

    test('识别分式方程', () {
      final guesses = classifier.classify(
        '解分式方程：1/(x − 2) + 3 = (x − 1)/(x − 2)，注意增根',
      );
      final names = guesses.map((g) => g.name).toList();
      expect(names, contains('分式'));
      expect(names, contains('方程与不等式'));
    });

    test('空文本不返回标签', () {
      expect(classifier.classify('   '), isEmpty);
    });
  });

  group('相似度与关联', () {
    final base = question(
      id: 'a',
      text: '解方程 x² − 5x + 6 = 0',
      types: ['方程与不等式', '整式与因式分解'],
      errors: ['思路错误'],
    );
    final similar = question(
      id: 'b',
      text: '解方程 x² − 5x + 5 = 0',
      types: ['方程与不等式'],
      errors: ['计算失误'],
    );
    final unrelated = question(
      id: 'c',
      text: '已知圆的半径为 3，求圆的面积。',
      types: ['圆'],
      errors: ['公式记错'],
    );

    test('同题型错题更相似', () {
      expect(
        classifier.similarity(base, similar),
        greaterThan(classifier.similarity(base, unrelated)),
      );
    });

    test('相似题结果排除自身并按分数排序', () {
      final result = classifier.similarTo(base, [base, similar, unrelated]);
      expect(result.any((r) => r.question.id == 'a'), isFalse);
      expect(result.first.question.id, 'b');
      expect(result.first.score, greaterThan(0.12));
    });

    test('同标签题目命中', () {
      final result = classifier.sameTagQuestions(base, [similar, unrelated]);
      expect(result.map((q) => q.id), contains('b'));
      expect(result.map((q) => q.id), isNot(contains('c')));
    });
  });
}
