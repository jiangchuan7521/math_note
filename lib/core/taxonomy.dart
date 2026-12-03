/// 题型 / 错误类型标签体系。
library;

class QuestionType {
  const QuestionType(this.name, this.keywords);
  final String name;
  final List<String> keywords;
}

/// 题型（自动归类维度）。
class Taxonomy {
  static const List<QuestionType> types = [
    QuestionType('有理数与实数', ['绝对值', '相反数', '倒数', '平方根', '立方根', '无理数', '科学记数法', '数轴']),
    QuestionType('整式与因式分解', ['整式', '单项式', '多项式', '因式分解', '提公因式', '完全平方', '平方差', '合并同类项']),
    QuestionType('分式', ['分式', '通分', '约分', '最简公分母', '增根', '分式方程']),
    QuestionType('方程与不等式', ['方程', '不等式', '解集', '一元一次', '二元一次', '一元二次', '判别式', '韦达定理']),
    QuestionType('一次函数', ['一次函数', '正比例', '斜率', '截距', 'y=kx+b']),
    QuestionType('二次函数', ['二次函数', '抛物线', '顶点', '对称轴', '开口', '最值', 'y=ax²']),
    QuestionType('反比例函数', ['反比例', '双曲线', 'y=k/x']),
    QuestionType('三角形', ['三角形', '勾股', '内角', '外角', '中线', '高线', '角平分线', '等腰', '等边', '直角']),
    QuestionType('四边形', ['四边形', '平行四边形', '矩形', '菱形', '正方形', '梯形', '对角线']),
    QuestionType('圆', ['圆', '圆周角', '圆心角', '切线', '弦', '弧', '半径', '直径', '扇形']),
    QuestionType('相似与全等', ['相似', '全等', '对应边', '对应角', '位似', '比例线段']),
    QuestionType('统计与概率', ['统计', '概率', '平均数', '中位数', '众数', '方差', '频率', '抽样']),
    QuestionType('应用题', ['应用题', '实际', '利润', '行程', '工程', '浓度', '增长率', '方案']),
    QuestionType('规律探究', ['规律', '探究', '第n个', '数列', '猜想', '归纳']),
    QuestionType('综合压轴', ['综合', '压轴', '动点', '分类讨论', '存在性']),
  ];

  /// 错误类型（手动标注维度）。
  static const List<String> errorTypes = [
    '计算失误',
    '审题不清',
    '概念混淆',
    '公式记错',
    '思路错误',
    '步骤遗漏',
    '分类讨论遗漏',
    '符号/单位错误',
    '忽略检验',
    '粗心大意',
    '时间不够',
    '其他',
  ];

  static List<String> get typeNames => types.map((e) => e.name).toList();

  static List<String> keywordsOf(String name) {
    for (final t in types) {
      if (t.name == name) return t.keywords;
    }
    return const [];
  }
}
