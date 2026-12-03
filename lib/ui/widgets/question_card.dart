import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models/wrong_question.dart';
import 'app_image.dart';
import 'tag_chip.dart';

/// 错题列表卡片。
class QuestionCard extends StatelessWidget {
  const QuestionCard({super.key, required this.question, required this.onTap});

  final WrongQuestion question;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final typeTags = question.typeTags.take(2).toList();
    final extraTypes = question.typeTags.length - typeTags.length;
    final errorTags = question.errorTags.take(2).toList();
    final extraErrors = question.errorTags.length - errorTags.length;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.lineSoft),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  AppImage(
                    path: question.problemImage,
                    width: 86,
                    height: 86,
                    borderRadius: BorderRadius.circular(12),
                    iconSize: 24,
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: const BoxDecoration(
                        color: AppColors.ink,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(10),
                          bottomRight: Radius.circular(8),
                        ),
                      ),
                      child: const Text(
                        '原题',
                        style: TextStyle(color: Colors.white, fontSize: 9),
                      ),
                    ),
                  ),
                  if (question.workingImage != null)
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.edit_note,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        MasteryBadge(question.mastery, dense: true),
                        const SizedBox(width: 6),
                        if (question.starred) ...[
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: AppColors.amber,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '×${question.mistakeCount}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.amber,
                            ),
                          ),
                          const SizedBox(width: 2),
                        ],
                        const Spacer(),
                        Text(
                          formatRelativeDate(question.createdAt),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.inkFaint,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ellipsis(question.problemText, 80),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        ...typeTags.map((t) => TypeTag(t, dense: true)),
                        if (extraTypes > 0)
                          TagChip(
                            label: '+$extraTypes',
                            color: AppColors.inkFaint,
                            background: AppColors.lineSoft,
                            dense: true,
                          ),
                        ...errorTags.map((t) => ErrorTag(t, dense: true)),
                        if (extraErrors > 0)
                          TagChip(
                            label: '+$extraErrors',
                            color: AppColors.coral,
                            background: AppColors.coralSoft,
                            dense: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.lightbulb_outline,
                          size: 12,
                          color: AppColors.inkFaint,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${question.solutions.length} 种解法',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.inkFaint,
                          ),
                        ),
                        if (question.notes.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          const Icon(
                            Icons.sticky_note_2_outlined,
                            size: 12,
                            color: AppColors.inkFaint,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${question.notes.length} 条备注',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.inkFaint,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
