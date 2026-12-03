import '../core/taxonomy.dart';
import '../models/wrong_question.dart';

/// 题型自动归类 + 相似错题检索。
///
/// 全部在本地完成：关键词加权 + 字符 bigram Jaccard 相似度，
/// 无需网络，适合作为端上基线；后续可无缝替换为模型 API。
class QuestionClassifier {
  const QuestionClassifier();

  /// 返回按置信度排序的题型标签（最多 [maxTags] 个）。
  List<TypeGuess> classify(String text, {int maxTags = 2}) {
    final source = text.toLowerCase();
    if (source.trim().isEmpty) return const [];

    final guesses = <_ScoredType>[];
    for (final type in Taxonomy.types) {
      var score = 0.0;
      for (final keyword in type.keywords) {
        final hit = _count(source, keyword.toLowerCase());
        if (hit > 0) {
          // 越长的关键词越有区分度。
          score += (1 + 0.25 * keyword.length) * hit;
        }
      }
      // 方程 / 函数类题干里常见的符号特征。
      score += _patternBoost(type.name, source);
      if (score > 0) guesses.add(_ScoredType(type.name, score));
    }

    if (guesses.isEmpty) return const [];
    guesses.sort((a, b) => b.score.compareTo(a.score));
    final top = guesses.take(maxTags).toList();
    final total = guesses.fold<double>(0, (s, g) => s + g.score);
    return top
        .map((g) => TypeGuess(
              g.name,
              (g.score / (total == 0 ? 1 : total)).clamp(0.35, 0.98).toDouble(),
            ))
        .toList();
  }

  /// 综合相似度 0~1：题型标签重合 + 题干文本相似 + 错误类型关联。
  double similarity(WrongQuestion a, WrongQuestion b) {
    if (a.id == b.id) return 0;
    final typeScore = _jaccard(a.typeTags.toSet(), b.typeTags.toSet());
    final textScore = textSimilarity(a.problemText, b.problemText);
    final errorScore = _jaccard(a.errorTags.toSet(), b.errorTags.toSet());
    return (typeScore * 0.5 + textScore * 0.4 + errorScore * 0.1)
        .clamp(0.0, 1.0);
  }

  /// 字符 bigram Jaccard 相似度，对中文短题干较稳。
  double textSimilarity(String a, String b) {
    final setA = _bigrams(_normalize(a));
    final setB = _bigrams(_normalize(b));
    if (setA.isEmpty || setB.isEmpty) return 0;
    final inter = setA.intersection(setB).length;
    final union = setA.union(setB).length;
    return union == 0 ? 0 : inter / union;
  }

  /// 相似错题（阈值过滤，按分数降序）。
  List<SimilarQuestion> similarTo(
    WrongQuestion target,
    List<WrongQuestion> pool, {
    int limit = 5,
    double threshold = 0.12,
  }) {
    final scored = <SimilarQuestion>[];
    for (final other in pool) {
      if (other.id == target.id) continue;
      final score = similarity(target, other);
      if (score >= threshold) {
        scored.add(SimilarQuestion(other, score, _reason(target, other)));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(limit).toList();
  }

  /// 同标签（题型或错误类型）题目。
  List<WrongQuestion> sameTagQuestions(
    WrongQuestion target,
    List<WrongQuestion> pool, {
    int limit = 8,
  }) {
    final tags = {...target.typeTags, ...target.errorTags};
    if (tags.isEmpty) return const [];
    final matches = pool.where((q) {
      if (q.id == target.id) return false;
      return q.typeTags.any(tags.contains) || q.errorTags.any(tags.contains);
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return matches.take(limit).toList();
  }

  String _reason(WrongQuestion a, WrongQuestion b) {
    final sharedTypes =
        a.typeTags.toSet().intersection(b.typeTags.toSet()).toList();
    if (sharedTypes.isNotEmpty) return '同为「${sharedTypes.first}」';
    final sharedErrors =
        a.errorTags.toSet().intersection(b.errorTags.toSet()).toList();
    if (sharedErrors.isNotEmpty) return '错因相似：${sharedErrors.first}';
    return '题干表述相近';
  }

  double _patternBoost(String type, String text) {
    var boost = 0.0;
    if (type == '方程与不等式') {
      if (RegExp(r'[xX]\s*[\^²]?\s*2|=\s*0|解方程|解不等式').hasMatch(text)) {
        boost += 3;
      }
    }
    if (type == '二次函数' && RegExp(r'y\s*=|顶点|抛物线').hasMatch(text)) {
      boost += 2;
    }
    if (type == '三角形' && RegExp(r'[△∠]|AB|BC|AC').hasMatch(text)) boost += 2;
    if (type == '圆' && RegExp(r'[⊙]|半径|切线').hasMatch(text)) boost += 2;
    if (type == '分式' && RegExp(r'/|分之').hasMatch(text)) boost += 2;
    if (type == '相似与全等' && RegExp(r'∽|≌|相似|全等').hasMatch(text)) boost += 4;
    return boost;
  }

  int _count(String source, String keyword) {
    if (keyword.isEmpty) return 0;
    var count = 0;
    var index = source.indexOf(keyword);
    while (index != -1) {
      count++;
      index = source.indexOf(keyword, index + keyword.length);
    }
    return count;
  }

  String _normalize(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll(RegExp(r'[，。；：？！、,.;:?!()（）【】\[\]“”…—]'), '')
      .replaceAll('"', '')
      .replaceAll("'", '');

  Set<String> _bigrams(String text) {
    if (text.length <= 1) return text.isEmpty ? {} : {text};
    final grams = <String>{};
    for (var i = 0; i < text.length - 1; i++) {
      grams.add(text.substring(i, i + 2));
    }
    return grams;
  }

  double _jaccard(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0;
    final inter = a.intersection(b).length;
    final union = a.union(b).length;
    return union == 0 ? 0 : inter / union;
  }
}

class _ScoredType {
  const _ScoredType(this.name, this.score);
  final String name;
  final double score;
}

class TypeGuess {
  const TypeGuess(this.name, this.confidence);
  final String name;
  final double confidence;
}

class SimilarQuestion {
  const SimilarQuestion(this.question, this.score, this.reason);
  final WrongQuestion question;
  final double score;
  final String reason;
}
