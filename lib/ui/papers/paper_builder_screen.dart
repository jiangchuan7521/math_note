import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/taxonomy.dart';
import '../../services/ai/ai_exception.dart';
import '../../services/paper_builder.dart';
import '../../state/app_state.dart';
import '../../state/settings_controller.dart';
import '../widgets/section_card.dart';

/// 组卷方式。
enum PaperBuildMode {
  history('从错题本组卷'),
  ai('AI 自动出题');

  const PaperBuildMode(this.label);
  final String label;
}

/// 组卷页：支持「勾选历史错题合并」与「让 AI 按题型出新题」两种方式。
class PaperBuilderScreen extends StatefulWidget {
  const PaperBuilderScreen({super.key, required this.mode});

  final PaperBuildMode mode;

  @override
  State<PaperBuilderScreen> createState() => _PaperBuilderScreenState();
}

class _PaperBuilderScreenState extends State<PaperBuilderScreen> {
  // 历史组卷
  final Set<String> _selected = {};

  // AI 出题
  String _typeTag = Taxonomy.typeNames.first;
  int _count = 10;
  String _difficulty = '中等';
  bool _generating = false;

  static const List<String> _difficulties = ['简单', '中等', '困难'];

  @override
  void initState() {
    super.initState();
    if (widget.mode == PaperBuildMode.history) {
      // 默认全选，方便一键重练。
      final questions = context.read<AppState>().questions;
      _selected.addAll(questions.map((q) => q.id));
    }
  }

  Future<void> _generateHistory() async {
    final appState = context.read<AppState>();
    final selected = appState.questions
        .where((q) => _selected.contains(q.id))
        .toList();
    if (selected.isEmpty) return;
    final paper = PaperBuilder.fromQuestions(selected);
    await appState.savePaper(paper);
    if (!mounted) return;
    Navigator.of(context).pop(paper);
  }

  Future<void> _generateAi() async {
    final settings = context.read<SettingsController>();
    final appState = context.read<AppState>();

    final profile = settings.activeProfile;
    if (profile == null) {
      _toast('请先在「设置 → AI 模型」配置并选择一个模型');
      return;
    }
    final apiKey = await settings.apiKeyOf(profile.id);
    if (apiKey == null || apiKey.trim().isEmpty) {
      _toast('当前模型未填写 API Key');
      return;
    }

    setState(() => _generating = true);
    try {
      final generated = await settings.ai.generatePaper(
        profile: profile,
        apiKey: apiKey,
        typeTag: _typeTag,
        count: _count,
        difficulty: _difficulty,
      );
      final paper = PaperBuilder.fromGenerated(
        _typeTag,
        generated,
        meta: {
          'provider': profile.providerId,
          'model': profile.model,
          'difficulty': _difficulty,
        },
      );
      await appState.savePaper(paper);
      if (!mounted) return;
      Navigator.of(context).pop(paper);
    } on AiException catch (e) {
      if (mounted) _toast(e.userMessage);
    } catch (e) {
      if (mounted) _toast('出题失败：$e');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.mode.label)),
      body: widget.mode == PaperBuildMode.history
          ? _buildHistory()
          : _buildAi(),
    );
  }

  // ---------- 历史组卷 ----------

  Widget _buildHistory() {
    final questions = context.watch<AppState>().questions;
    if (questions.isEmpty) {
      return const Center(
        child: Text(
          '错题本还是空的，先去拍几道题吧。',
          style: TextStyle(fontSize: 13.5, color: AppColors.inkSoft),
        ),
      );
    }
    final allSelected = _selected.length == questions.length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(
            children: [
              Text(
                '已选 ${_selected.length} / ${questions.length} 题',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => setState(() {
                  if (allSelected) {
                    _selected.clear();
                  } else {
                    _selected
                      ..clear()
                      ..addAll(questions.map((q) => q.id));
                  }
                }),
                child: Text(allSelected ? '取消全选' : '全选'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            itemCount: questions.length,
            itemBuilder: (context, index) {
              final q = questions[index];
              return CheckboxListTile(
                value: _selected.contains(q.id),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    _selected.add(q.id);
                  } else {
                    _selected.remove(q.id);
                  }
                }),
                title: Text(
                  q.problemText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, color: AppColors.ink),
                ),
                subtitle: q.typeTags.isEmpty
                    ? null
                    : Text(
                        q.typeTags.join(' · '),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.inkFaint,
                        ),
                      ),
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.primary,
              );
            },
          ),
        ),
        _bottomBar(
          label: '生成试卷（${_selected.length} 题）',
          enabled: _selected.isNotEmpty,
          onPressed: _generateHistory,
        ),
      ],
    );
  }

  // ---------- AI 出题 ----------

  Widget _buildAi() {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              SectionCard(
                title: '出题设置',
                icon: Icons.tune_rounded,
                subtitle: '由当前启用的 AI 模型按题型生成一套新题。',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _FieldLabel('题型'),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: DropdownButton<String>(
                        value: _typeTag,
                        isExpanded: true,
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final name in Taxonomy.typeNames)
                            DropdownMenuItem(value: name, child: Text(name)),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _typeTag = value);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    const _FieldLabel('难度'),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final level in _difficulties)
                          ChoiceChip(
                            label: Text(level),
                            selected: _difficulty == level,
                            onSelected: (_) =>
                                setState(() => _difficulty = level),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const _FieldLabel('题目数量'),
                        const Spacer(),
                        IconButton(
                          onPressed: _count > 1
                              ? () => setState(() => _count--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                          color: AppColors.primary,
                        ),
                        Text(
                          '$_count',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        IconButton(
                          onPressed: _count < 30
                              ? () => setState(() => _count++)
                              : null,
                          icon: const Icon(Icons.add_circle_outline_rounded),
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _bottomBar(
          label: _generating ? 'AI 出题中…' : '生成试卷（$_count 题）',
          enabled: !_generating,
          loading: _generating,
          onPressed: _generateAi,
        ),
      ],
    );
  }

  Widget _bottomBar({
    required String label,
    required bool enabled,
    required VoidCallback onPressed,
    bool loading = false,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.lineSoft)),
      ),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: enabled ? onPressed : null,
          icon: loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.description_outlined, size: 18),
          label: Text(label),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: AppColors.inkSoft,
      ),
    );
  }
}
