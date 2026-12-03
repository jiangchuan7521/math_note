import 'package:cuotixing/models/paper.dart';
import 'package:cuotixing/models/wrong_question.dart';
import 'package:cuotixing/services/ai/ai_service.dart';
import 'package:cuotixing/services/paper_builder.dart';
import 'package:flutter_test/flutter_test.dart';

WrongQuestion _question(String id, String text) => WrongQuestion(
      id: id,
      problemText: text,
      correctAnswer: 'ans-$id',
      typeTags: const ['方程与不等式'],
      solutions: [Solution(id: 's-$id', title: '解法', content: '过程$id')],
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

void main() {
  test('fromQuestions 生成快照并保持顺序与关联', () {
    final paper = PaperBuilder.fromQuestions([
      _question('a', '题A'),
      _question('b', '题B'),
    ]);

    expect(paper.source, PaperSource.history);
    expect(paper.items.length, 2);
    expect(paper.items[0].questionId, 'a');
    expect(paper.items[0].orderIndex, 0);
    expect(paper.items[1].orderIndex, 1);
    expect(paper.items[0].problemText, '题A');
    expect(paper.items[0].correctAnswer, 'ans-a');
    expect(paper.items[0].solutions.single.content, '过程a');
    expect(paper.items[0].typeTags, ['方程与不等式']);
    expect(paper.items.every((e) => e.id.isNotEmpty), isTrue);
  });

  test('fromGenerated 组装 AI 题，无解法的题不生成空解法', () {
    final paper = PaperBuilder.fromGenerated('分式', const [
      GeneratedQuestion(
        problemText: '1/x+1=2',
        correctAnswer: 'x=1',
        solution: '移项得 1/x=1',
      ),
      GeneratedQuestion(problemText: '2/x=1'),
    ]);

    expect(paper.source, PaperSource.ai);
    expect(paper.typeTag, '分式');
    expect(paper.title, contains('AI'));
    expect(paper.items.length, 2);
    expect(paper.items[0].questionId, isNull);
    expect(paper.items[0].correctAnswer, 'x=1');
    expect(paper.items[0].solutions.single.title, '解答');
    expect(paper.items[1].solutions, isEmpty);
  });

  test('空列表也能生成，不抛异常', () {
    expect(PaperBuilder.fromQuestions(const []).items, isEmpty);
    expect(PaperBuilder.fromGenerated('圆', const []).items, isEmpty);
  });
}
