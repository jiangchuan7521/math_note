import '../models/wrong_question.dart';

/// 首次启动写入的示例错题，帮助用户立刻理解完整流程。
/// 图片为内置演示资源（`asset:` 前缀）。
class DemoData {
  const DemoData._();

  static List<WrongQuestion> build({DateTime? now}) {
    final base = now ?? DateTime.now();
    return [
      _quadratic(base.subtract(const Duration(days: 2))),
      _fraction(base.subtract(const Duration(days: 5))),
      _triangle(base.subtract(const Duration(days: 9))),
    ];
  }

  static WrongQuestion _quadratic(DateTime createdAt) => WrongQuestion(
        id: 'demo-quadratic',
        problemText: '解方程：x² − 5x + 6 = 0',
        problemImage: 'asset:assets/demo/q1_problem.png',
        workingImage: 'asset:assets/demo/q1_working.png',
        rawProblemOcr: '解方程: x2-5x+6=0',
        rawWorkingOcr: '解: (x-1)(x-6)=0\nx1=1, x2=6',
        ocrHistory: [
          OcrRevision(
            text: '解方程: x2-5x+6=0',
            createdAt: createdAt,
            engine: 'ML Kit 中文识别（端上）',
            elapsedMs: 412,
          ),
        ],
        typeTags: const ['方程与不等式', '整式与因式分解'],
        errorTags: const ['思路错误', '公式记错'],
        correctAnswer: 'x₁ = 2，x₂ = 3',
        solutions: [
          const Solution(
            id: 'demo-q1-s1',
            title: '解法一 · 因式分解（十字相乘）',
            content: 'x² − 5x + 6 = 0\n'
                '寻找两数积为 6、和为 −5：−2 与 −3\n'
                '所以 (x − 2)(x − 3) = 0\n'
                'x₁ = 2，x₂ = 3',
          ),
          const Solution(
            id: 'demo-q1-s2',
            title: '解法二 · 求根公式',
            content: 'a = 1，b = −5，c = 6\n'
                'Δ = b² − 4ac = 25 − 24 = 1\n'
                'x = (5 ± 1) / 2\n'
                'x₁ = 3，x₂ = 2',
          ),
          const Solution(
            id: 'demo-q1-s3',
            title: '解法三 · 配方法',
            content: 'x² − 5x = −6\n'
                'x² − 5x + (5/2)² = −6 + 25/4\n'
                '(x − 5/2)² = 1/4\n'
                'x − 5/2 = ±1/2\n'
                'x₁ = 3，x₂ = 2',
          ),
        ],
        notes: [
          QuestionNote(
            id: 'demo-q1-n1',
            kind: NoteKind.text,
            createdAt: createdAt,
            text: '错因：拆项时只看了积、没核对和，分解后必须乘回去验算。',
          ),
        ],
        mastery: Mastery.reviewing,
        starred: true,
        createdAt: createdAt,
        updatedAt: createdAt,
      );

  static WrongQuestion _fraction(DateTime createdAt) => WrongQuestion(
        id: 'demo-fraction',
        problemText: '解分式方程：1/(x − 2) + 3 = (x − 1)/(x − 2)',
        problemImage: 'asset:assets/demo/q2_problem.png',
        workingImage: 'asset:assets/demo/q2_working.png',
        rawProblemOcr: '解分式方程: 1/(x-2)+3=(x-1)/(x-2)',
        rawWorkingOcr:
            '去分母: 1+3(x-2)=x-1\n1+3x-6=x-1\n2x=4\nx=2',
        ocrHistory: [
          OcrRevision(
            text: '解分式方程: 1/(x-2)+3=(x-1)/(x-2)',
            createdAt: createdAt,
            engine: 'ML Kit 中文识别（端上）',
            elapsedMs: 386,
          ),
        ],
        typeTags: const ['分式', '方程与不等式'],
        errorTags: const ['忽略检验', '步骤遗漏'],
        correctAnswer: 'x = 2 是增根，原方程无解',
        solutions: [
          const Solution(
            id: 'demo-q2-s1',
            title: '解法一 · 去分母后必须检验',
            content: '两边同乘 (x − 2)（x ≠ 2）：\n'
                '1 + 3(x − 2) = x − 1\n'
                '1 + 3x − 6 = x − 1\n'
                '2x = 4，x = 2\n'
                '检验：x = 2 使分母为 0，是增根。\n'
                '∴ 原方程无解。',
          ),
          const Solution(
            id: 'demo-q2-s2',
            title: '解法二 · 移项通分',
            content: '移项：1/(x − 2) − (x − 1)/(x − 2) = −3\n'
                '(2 − x)/(x − 2) = −3\n'
                '−1 = −3（x ≠ 2 时）\n'
                '矛盾，说明无解。',
          ),
        ],
        notes: [
          QuestionNote(
            id: 'demo-f2-n1',
            kind: NoteKind.text,
            createdAt: createdAt,
            text: '分式方程解完一定要写“检验”，\n分母为 0 的解要舍去。',
          ),
        ],
        mastery: Mastery.unmastered,
        createdAt: createdAt,
        updatedAt: createdAt,
      );

  static WrongQuestion _triangle(DateTime createdAt) => WrongQuestion(
        id: 'demo-triangle',
        problemText: '直角三角形的两条边长分别为 3 和 4，求第三条边长。',
        problemImage: 'asset:assets/demo/q3_problem.png',
        workingImage: 'asset:assets/demo/q3_working.png',
        rawProblemOcr: '直角三角形的两条边长分别为3和4, 求第三条边长。',
        rawWorkingOcr: '由勾股定理: c=√(3²+4²)=5\n答: 第三条边长为5。',
        ocrHistory: [
          OcrRevision(
            text: '直角三角形的两条边长分别为3和4, 求第三条边长。',
            createdAt: createdAt,
            engine: 'ML Kit 中文识别（端上）',
            elapsedMs: 297,
          ),
        ],
        typeTags: const ['三角形'],
        errorTags: const ['审题不清', '分类讨论遗漏'],
        correctAnswer: '5 或 √7',
        solutions: [
          const Solution(
            id: 'demo-q3-s1',
            title: '解法一 · 4 为直角边',
            content: '两条直角边为 3、4：\n'
                'c = √(3² + 4²) = √25 = 5',
          ),
          const Solution(
            id: 'demo-q3-s2',
            title: '解法二 · 4 为斜边',
            content: '4 是斜边、3 是直角边时：\n'
                '另一直角边 = √(4² − 3²) = √7\n'
                '∴ 第三边长为 5 或 √7。',
          ),
        ],
        notes: [
          QuestionNote(
            id: 'demo-q3-n1',
            kind: NoteKind.text,
            createdAt: createdAt,
            text: '题目没有说明 4 是直角边还是斜边，需要分类讨论。',
          ),
        ],
        mastery: Mastery.mastered,
        starred: false,
        createdAt: createdAt,
        updatedAt: createdAt,
      );
}
