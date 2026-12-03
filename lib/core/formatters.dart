/// 轻量日期/文本格式化，不依赖 locale 初始化。
library;

String formatDate(DateTime date) => '${date.year}年${date.month}月${date.day}日';

String formatShortDate(DateTime date) => '${date.month}月${date.day}日';

String formatRelativeDate(DateTime date, {DateTime? now}) {
  final target = DateTime(date.year, date.month, date.day);
  final today = now ?? DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);
  final diff = todayDate.difference(target).inDays;
  if (diff <= 0) return '今天';
  if (diff == 1) return '昨天';
  if (diff < 7) return '$diff 天前';
  if (diff < 30) return '${diff ~/ 7} 周前';
  return formatShortDate(date);
}

String formatDuration(int? milliseconds) {
  final ms = milliseconds ?? 0;
  final totalSeconds = (ms / 1000).round();
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

String formatPercent(double value) => '${(value * 100).round()}%';

String ellipsis(String text, int maxLength) {
  final singleLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (singleLine.length <= maxLength) return singleLine;
  return '${singleLine.substring(0, maxLength)}…';
}
