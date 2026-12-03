import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../models/wrong_question.dart';

/// 小标签胶囊。
class TagChip extends StatelessWidget {
  const TagChip({
    super.key,
    required this.label,
    this.color = AppColors.primary,
    this.background = AppColors.primarySoft,
    this.icon,
    this.onTap,
    this.dense = false,
  });

  final String label;
  final Color color;
  final Color background;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 7 : 9,
        vertical: dense ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 11 : 12, color: color),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: dense ? 11 : 12,
                fontWeight: FontWeight.w600,
                color: color,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, child: content);
  }
}

class MasteryBadge extends StatelessWidget {
  const MasteryBadge(this.mastery, {super.key, this.dense = false});

  final Mastery mastery;
  final bool dense;

  static Color colorOf(Mastery mastery) => switch (mastery) {
        Mastery.unmastered => AppColors.coral,
        Mastery.reviewing => AppColors.amber,
        Mastery.mastered => AppColors.green,
      };

  static Color backgroundOf(Mastery mastery) => switch (mastery) {
        Mastery.unmastered => AppColors.coralSoft,
        Mastery.reviewing => AppColors.amberSoft,
        Mastery.mastered => AppColors.greenSoft,
      };

  static IconData iconOf(Mastery mastery) => switch (mastery) {
        Mastery.unmastered => Icons.error_outline,
        Mastery.reviewing => Icons.autorenew_rounded,
        Mastery.mastered => Icons.check_circle_outline,
      };

  @override
  Widget build(BuildContext context) {
    return TagChip(
      label: mastery.label,
      color: colorOf(mastery),
      background: backgroundOf(mastery),
      icon: iconOf(mastery),
      dense: dense,
    );
  }
}

/// 题型标签。
class TypeTag extends StatelessWidget {
  const TypeTag(this.label, {super.key, this.onTap, this.dense = false});

  final String label;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) => TagChip(
        label: label,
        color: AppColors.primary,
        background: AppColors.primarySoft,
        icon: Icons.category_outlined,
        onTap: onTap,
        dense: dense,
      );
}

/// 错误类型标签。
class ErrorTag extends StatelessWidget {
  const ErrorTag(this.label, {super.key, this.onTap, this.dense = false});

  final String label;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) => TagChip(
        label: label,
        color: AppColors.coral,
        background: AppColors.coralSoft,
        icon: Icons.bolt_outlined,
        onTap: onTap,
        dense: dense,
      );
}
