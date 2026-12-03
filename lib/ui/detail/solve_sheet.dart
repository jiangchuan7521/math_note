import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/app_theme.dart';
import '../../models/wrong_question.dart';
import '../../services/ai/ai_exception.dart';
import '../../services/ai/ai_service.dart';
import '../../state/app_state.dart';
import '../../state/settings_controller.dart';

/// 「AI 解答」底部弹层：调用当前启用的模型解答本题，
/// 并可将结果一键保存为这道错题的一条解法。
class SolveSheet extends StatefulWidget {
  const SolveSheet({super.key, required this.questionId});

  final String questionId;

  static Future<void> show(BuildContext context, String questionId) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SolveSheet(questionId: questionId),
    );
  }

  @override
  State<SolveSheet> createState() => _SolveSheetState();
}

class _SolveSheetState extends State<SolveSheet> {
  bool _loading = true;
  bool _saved = false;
  SolveResult? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final state = context.read<AppState>();
    final settings = context.read<SettingsController>();

    final question = state.findById(widget.questionId);
    if (question == null) {
      setState(() {
        _loading = false;
        _error = '题目不存在';
      });
      return;
    }
    if (!settings.aiSolveEnabled) {
      setState(() {
        _loading = false;
        _error = 'AI 解答已在设置中关闭。';
      });
      return;
    }
    final profile = settings.activeProfile;
    if (profile == null) {
      setState(() {
        _loading = false;
        _error = '尚未配置 AI 模型，请到「设置 → AI 模型」添加。';
      });
      return;
    }
    final apiKey = await settings.apiKeyOf(profile.id);
    if (apiKey == null || apiKey.trim().isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '当前模型未填写 API Key。';
      });
      return;
    }

    try {
      final result = await settings.ai.solve(
        profile: profile,
        apiKey: apiKey,
        problemText: question.problemText,
        correctAnswer:
            question.correctAnswer.trim().isEmpty ? null : question.correctAnswer,
        typeTags: question.typeTags,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _result = result;
      });
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.userMessage;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '解答失败：$e';
      });
    }
  }

  Future<void> _save() async {
    final result = _result;
    if (result == null) return;
    final state = context.read<AppState>();
    final question = state.findById(widget.questionId);
    if (question == null) return;

    final content = [
      if (result.answer.isNotEmpty) '答案：${result.answer}',
      ...result.steps,
      if (result.isFallback) result.raw,
    ].join('\n');

    await state.updateQuestion(
      question.copyWith(
        solutions: [
          ...question.solutions,
          Solution(
            id: const Uuid().v4(),
            title: 'AI 解答',
            content: content,
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _saved = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已保存为一条解法')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.auto_awesome_outlined,
                    size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                const Text(
                  'AI 解答',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  color: AppColors.inkFaint,
                ),
              ],
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.6,
              ),
              child: SingleChildScrollView(child: _buildBody()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Text(
          _error!,
          style: const TextStyle(fontSize: 13.5, color: AppColors.inkSoft, height: 1.6),
        ),
      );
    }

    final result = _result!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (result.isFallback)
          _section('模型回复', [result.raw])
        else ...[
          if (result.answer.isNotEmpty) ...[
            const Text(
              '答案',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              result.answer,
              style: const TextStyle(fontSize: 14, color: AppColors.ink),
            ),
            const SizedBox(height: 14),
          ],
          if (result.steps.isNotEmpty) _section('解题步骤', result.steps),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _saved ? null : _save,
                icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                label: Text(_saved ? '已保存' : '保存为解法'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'AI 生成内容仅供参考，请核对后使用。',
          style: TextStyle(fontSize: 11, color: AppColors.inkFaint),
        ),
      ],
    );
  }

  Widget _section(String title, List<String> lines) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < lines.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SelectableText(
              '${i + 1}. ${lines[i]}',
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.6,
                color: AppColors.ink,
              ),
            ),
          ),
      ],
    );
  }
}
