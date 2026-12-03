import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/app_theme.dart';
import '../../core/taxonomy.dart';
import '../../models/wrong_question.dart';
import '../../state/app_state.dart';

/// 编辑错题：题干、标签、答案、多解、掌握程度。
class EditScreen extends StatefulWidget {
  const EditScreen({super.key, required this.questionId});

  final String questionId;

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _SolutionEdit {
  _SolutionEdit({required this.id, required String title, required String content})
      : titleCtrl = TextEditingController(text: title),
        contentCtrl = TextEditingController(text: content);

  final String id;
  final TextEditingController titleCtrl;
  final TextEditingController contentCtrl;

  void dispose() {
    titleCtrl.dispose();
    contentCtrl.dispose();
  }
}

class _EditScreenState extends State<EditScreen> {
  WrongQuestion? _question;
  bool _saving = false;

  final _problemCtrl = TextEditingController();
  final _answerCtrl = TextEditingController();
  final Set<String> _typeTags = {};
  final Set<String> _errorTags = {};
  final List<_SolutionEdit> _solutions = [];
  Mastery _mastery = Mastery.unmastered;

  @override
  void initState() {
    super.initState();
    final question = context.read<AppState>().findById(widget.questionId);
    _question = question;
    if (question == null) return;
    _problemCtrl.text = question.problemText;
    _answerCtrl.text = question.correctAnswer;
    _typeTags.addAll(question.typeTags);
    _errorTags.addAll(question.errorTags);
    _mastery = question.mastery;
    for (final solution in question.solutions) {
      _solutions.add(_SolutionEdit(
        id: solution.id,
        title: solution.title,
        content: solution.content,
      ));
    }
  }

  @override
  void dispose() {
    _problemCtrl.dispose();
    _answerCtrl.dispose();
    for (final s in _solutions) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final question = _question;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('编辑错题'),
        actions: [
          TextButton(
            onPressed: question == null || _saving ? null : _save,
            child: Text(
              _saving ? '保存中' : '保存',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: question == null
          ? const Center(
              child: Text(
                '这道错题已被删除',
                style: TextStyle(color: AppColors.inkFaint),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
              children: [
                _label('题干', hint: 'OCR 原文可在详情页查看'),
                TextField(
                  controller: _problemCtrl,
                  maxLines: null,
                  minLines: 4,
                  style: const TextStyle(fontSize: 14.5, height: 1.6),
                ),
                const SizedBox(height: 20),
                _label('题型归类', hint: '可多选，支持自定义'),
                _tagSelector(
                  all: {...Taxonomy.typeNames, ..._typeTags}.toList(),
                  selected: _typeTags,
                  color: AppColors.primary,
                  background: AppColors.primarySoft,
                  onToggle: (tag) => setState(() {
                    if (!_typeTags.add(tag)) _typeTags.remove(tag);
                  }),
                  onAdd: () => _addTag(
                    title: '添加题型标签',
                    onAdd: (v) => _typeTags.add(v),
                  ),
                ),
                const SizedBox(height: 20),
                _label('错误类型', hint: '手动标注错因'),
                _tagSelector(
                  all: {...Taxonomy.errorTypes, ..._errorTags}.toList(),
                  selected: _errorTags,
                  color: AppColors.coral,
                  background: AppColors.coralSoft,
                  onToggle: (tag) => setState(() {
                    if (!_errorTags.add(tag)) _errorTags.remove(tag);
                  }),
                  onAdd: () => _addTag(
                    title: '添加错误类型',
                    onAdd: (v) => _errorTags.add(v),
                  ),
                ),
                const SizedBox(height: 20),
                _label('正确答案'),
                TextField(
                  controller: _answerCtrl,
                  maxLines: null,
                  minLines: 2,
                  style: const TextStyle(fontSize: 14.5, height: 1.6),
                  decoration: const InputDecoration(hintText: '最终答案 / 结论'),
                ),
                const SizedBox(height: 20),
                _label(
                  '多种解法',
                  hint: '每种思路单独成卡',
                  trailing: TextButton.icon(
                    onPressed: () => setState(() {
                      _solutions.add(_SolutionEdit(
                        id: const Uuid().v4(),
                        title: '',
                        content: '',
                      ));
                    }),
                    icon: const Icon(Icons.add, size: 15),
                    label: const Text('添加', style: TextStyle(fontSize: 12)),
                  ),
                ),
                for (var i = 0; i < _solutions.length; i++) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.lineSoft),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Text(
                              '解法 ${i + 1}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: () => setState(
                                () => _solutions.removeAt(i).dispose(),
                              ),
                              icon: const Icon(Icons.close, size: 16),
                              color: AppColors.inkFaint,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                            ),
                          ],
                        ),
                        TextField(
                          controller: _solutions[i].titleCtrl,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: const InputDecoration(
                            hintText: '解法名称',
                            isDense: true,
                            fillColor: AppColors.paper,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _solutions[i].contentCtrl,
                          maxLines: null,
                          minLines: 3,
                          style: const TextStyle(fontSize: 13, height: 1.55),
                          decoration: const InputDecoration(
                            hintText: '分步过程',
                            fillColor: AppColors.paper,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                _label('掌握程度'),
                Row(
                  children: [
                    for (final mastery in Mastery.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _mastery = mastery),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _mastery == mastery
                                  ? _masteryColor(mastery).withValues(alpha: 0.16)
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: _mastery == mastery
                                    ? _masteryColor(mastery)
                                    : AppColors.line,
                              ),
                            ),
                            child: Text(
                              mastery.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: _mastery == mastery
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _mastery == mastery
                                    ? _masteryColor(mastery)
                                    : AppColors.inkSoft,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
    );
  }

  Color _masteryColor(Mastery mastery) => switch (mastery) {
        Mastery.unmastered => AppColors.coral,
        Mastery.reviewing => AppColors.amber,
        Mastery.mastered => AppColors.green,
      };

  Widget _label(String title, {String? hint, Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          if (hint != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hint,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.inkFaint,
                ),
              ),
            ),
          ] else
            const Spacer(),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _tagSelector({
    required List<String> all,
    required Set<String> selected,
    required Color color,
    required Color background,
    required void Function(String) onToggle,
    required VoidCallback onAdd,
  }) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final tag in all)
          FilterChip(
            label: Text(tag),
            selected: selected.contains(tag),
            onSelected: (_) => onToggle(tag),
            checkmarkColor: color,
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight:
                  selected.contains(tag) ? FontWeight.w600 : FontWeight.w500,
              color: selected.contains(tag) ? color : AppColors.inkSoft,
            ),
            selectedColor: background,
            backgroundColor: AppColors.surface,
            side: BorderSide(
              color: selected.contains(tag)
                  ? color.withValues(alpha: 0.4)
                  : AppColors.line,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ActionChip(
          avatar: const Icon(Icons.add, size: 14, color: AppColors.inkFaint),
          label: const Text(
            '自定义',
            style: TextStyle(fontSize: 12, color: AppColors.inkFaint),
          ),
          onPressed: onAdd,
          backgroundColor: Colors.transparent,
          side: const BorderSide(color: AppColors.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ],
    );
  }

  Future<void> _addTag({
    required String title,
    required void Function(String) onAdd,
  }) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          onSubmitted: (v) => Navigator.of(context).pop(v),
          decoration: const InputDecoration(hintText: '输入标签名称'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('添加'),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return;
    setState(() => onAdd(trimmed));
  }

  Future<void> _save() async {
    final question = _question;
    if (question == null) return;
    final problem = _problemCtrl.text.trim();
    if (problem.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('题干不能为空')),
      );
      return;
    }
    setState(() => _saving = true);

    final solutions = <Solution>[];
    for (final draft in _solutions) {
      final title = draft.titleCtrl.text.trim();
      final content = draft.contentCtrl.text.trim();
      if (title.isEmpty && content.isEmpty) continue;
      solutions.add(Solution(
        id: draft.id,
        title: title.isEmpty ? '解法 ${solutions.length + 1}' : title,
        content: content,
      ));
    }

    final updated = question.copyWith(
      problemText: problem,
      correctAnswer: _answerCtrl.text.trim(),
      typeTags: _typeTags.toList(),
      errorTags: _errorTags.toList(),
      solutions: solutions,
      mastery: _mastery,
    );

    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await state.updateQuestion(updated);
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('已保存修改')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text('保存失败：$e')));
    }
  }
}
