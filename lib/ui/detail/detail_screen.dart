import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models/wrong_question.dart';
import '../../services/classifier.dart';
import '../../state/app_state.dart';
import '../widgets/app_image.dart';
import '../widgets/photo_viewer.dart';
import '../widgets/section_card.dart';
import '../widgets/tag_chip.dart';
import '../widgets/voice_note_player.dart';
import '../widgets/voice_recorder_sheet.dart';
import 'edit_screen.dart';
import 'handwriting_screen.dart';
import 'solve_sheet.dart';

/// 错题详情：原图、OCR 留档、答案与多解、相似题、备注。
class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.questionId});

  final String questionId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final question = state.findById(questionId);

    if (question == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text('错题详情'),
        ),
        body: const Center(
          child: Text(
            '这道错题已被删除',
            style: TextStyle(color: AppColors.inkFaint),
          ),
        ),
      );
    }

    final similar = state.similarTo(question, limit: 4);
    final sameTag = state.sameTagAs(question, limit: 6);
    final photos = <PhotoItem>[
      if (question.problemImage != null)
        PhotoItem(question.problemImage, '题目原图'),
      if (question.workingImage != null)
        PhotoItem(question.workingImage, '错题现场'),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('错题详情'),
        actions: [
          TextButton.icon(
            onPressed: () => state.star(question),
            icon: Icon(
              question.starred ? Icons.star_rounded : Icons.star_border_rounded,
              size: 18,
              color: question.starred ? AppColors.amber : AppColors.inkSoft,
            ),
            label: Text(
              question.mistakeCount > 0
                  ? '又错一次 ×${question.mistakeCount}'
                  : '又错一次',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: question.starred ? AppColors.amber : AppColors.inkSoft,
              ),
            ),
          ),
          IconButton(
            tooltip: '编辑',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => EditScreen(questionId: question.id),
              ),
            ),
            icon: const Icon(Icons.edit_outlined, size: 21),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'unstar') state.unstar(question);
              if (value == 'delete') _deleteQuestion(context, state, question);
            },
            itemBuilder: (_) => [
              if (question.mistakeCount > 0)
                const PopupMenuItem(
                  value: 'unstar',
                  child: Row(
                    children: [
                      Icon(
                        Icons.undo_rounded,
                        size: 18,
                        color: AppColors.inkSoft,
                      ),
                      SizedBox(width: 8),
                      Text('撤销一次（-1）'),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, size: 18, color: AppColors.coral),
                    SizedBox(width: 8),
                    Text('删除错题', style: TextStyle(color: AppColors.coral)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
        children: [
          if (photos.isNotEmpty) ...[
            _PhotoStrip(items: photos),
            const SizedBox(height: 16),
          ],
          _MetaHeader(question: question, state: state),
          const SizedBox(height: 14),
          _problemCard(context, question),
          const SizedBox(height: 12),
          _answerCard(question),
          const SizedBox(height: 12),
          _solutionsCard(context, question),
          const SizedBox(height: 12),
          _workingCard(context, question),
          const SizedBox(height: 12),
          _similarCard(context, similar),
          const SizedBox(height: 12),
          _sameTagCard(context, sameTag),
          const SizedBox(height: 12),
          _notesCard(context, state, question),
          const SizedBox(height: 18),
          Center(
            child: Text(
              '收录于 ${formatDate(question.createdAt)}',
              style: const TextStyle(fontSize: 11, color: AppColors.inkFaint),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- 题目 ----------

  Widget _problemCard(
    BuildContext context,
    WrongQuestion q,
  ) {
    final hasHistory =
        q.rawProblemOcr.isNotEmpty || q.ocrHistory.isNotEmpty;
    return SectionCard(
      title: '题目',
      icon: Icons.menu_book_outlined,
      subtitle: 'OCR 自动识别 · 已人工校对',
      trailing: TextButton(
        onPressed: () => _showOcrArchive(context, q),
        child: Text(
          hasHistory ? '识别记录' : '查看',
          style: const TextStyle(fontSize: 12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ...q.typeTags.map((t) => TypeTag(t)),
              ...q.errorTags.map((t) => ErrorTag(t)),
              if (q.typeTags.isEmpty && q.errorTags.isEmpty)
                const Text(
                  '暂无标签，点右上角编辑补充',
                  style: TextStyle(fontSize: 12, color: AppColors.inkFaint),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            q.problemText,
            style: const TextStyle(
              fontSize: 15.5,
              height: 1.65,
              color: AppColors.ink,
            ),
          ),
          if (q.rawProblemOcr.isNotEmpty) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => _showOcrArchive(context, q),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.lineSoft),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.raw_on, size: 14, color: AppColors.inkFaint),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        '原始 OCR 与校对过程已留档',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ),
                    if (q.ocrHistory.length > 1)
                      Text(
                        '${q.ocrHistory.length} 次',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.inkFaint,
                        ),
                      ),
                    const SizedBox(width: 2),
                    const Icon(Icons.chevron_right,
                        size: 16, color: AppColors.inkFaint),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------- 答案 ----------

  Widget _answerCard(WrongQuestion q) {
    final hasAnswer = q.correctAnswer.trim().isNotEmpty;
    return SectionCard(
      title: '正确答案',
      icon: Icons.check_circle_outline,
      subtitle: '先自己做一遍，再对照答案',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.greenSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.green.withValues(alpha: 0.15)),
        ),
        child: SelectableText(
          hasAnswer ? q.correctAnswer : '尚未填写正确答案，点右上角编辑补充',
          style: TextStyle(
            fontSize: 15,
            height: 1.6,
            fontWeight: hasAnswer ? FontWeight.w600 : FontWeight.w400,
            color: hasAnswer ? AppColors.green : AppColors.inkFaint,
          ),
        ),
      ),
    );
  }

  // ---------- 多解 ----------

  Widget _solutionsCard(BuildContext context, WrongQuestion q) {
    return SectionCard(
      title: '解析与多种做法',
      icon: Icons.lightbulb_outline,
      subtitle: q.solutions.isEmpty ? '还没有整理解法' : '共 ${q.solutions.length} 种思路',
      trailing: TextButton.icon(
        onPressed: () => SolveSheet.show(context, q.id),
        icon: const Icon(Icons.auto_awesome_outlined, size: 16),
        label: const Text('AI 解答', style: TextStyle(fontSize: 12)),
      ),
      child: q.solutions.isEmpty
          ? const Text(
              '点右上角编辑，把老师的讲解、同学的巧解都整理进来，\n一题多解能显著提升迁移能力。',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.7,
                color: AppColors.inkFaint,
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < q.solutions.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _SolutionTile(index: i, solution: q.solutions[i]),
                ],
              ],
            ),
    );
  }

  // ---------- 错题现场 ----------

  Widget _workingCard(BuildContext context, WrongQuestion q) {
    final hasImage = q.workingImage != null;
    final hasText = q.rawWorkingOcr.trim().isNotEmpty;
    return SectionCard(
      title: '错题现场',
      icon: Icons.edit_note_outlined,
      subtitle: '记录当时错误的解题过程',
      child: (hasImage || hasText)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasImage)
                  GestureDetector(
                    onTap: () => PhotoViewerScreen.open(
                      context,
                      [PhotoItem(q.workingImage, '错题现场')],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppImage(
                          path: q.workingImage,
                          width: 104,
                          height: 78,
                          borderRadius: BorderRadius.circular(10),
                          iconSize: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '当时的解题原图',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '保留笔迹、涂改和卡住的步骤，\n复盘时更容易找到真正的错因。',
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.55,
                                  color:
                                      AppColors.inkFaint.withValues(alpha: 0.95),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (hasImage && hasText) const SizedBox(height: 12),
                if (hasText)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.lineSoft),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.text_snippet_outlined,
                                size: 13, color: AppColors.inkFaint),
                            SizedBox(width: 5),
                            Text(
                              '现场 OCR 原文',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.inkFaint,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          q.rawWorkingOcr,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.65,
                            color: AppColors.inkSoft,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            )
          : const Text(
              '没有留下错题现场照片。下次遇到错题，顺手拍下自己的错误步骤，\n比只拍题目更有价值。',
              style: TextStyle(
                fontSize: 12,
                height: 1.7,
                color: AppColors.inkFaint,
              ),
            ),
    );
  }

  // ---------- 相似题 ----------

  Widget _similarCard(
    BuildContext context,
    List<SimilarQuestion> similar,
  ) {
    return SectionCard(
      title: '相似错题',
      icon: Icons.scatter_plot_outlined,
      subtitle: '按题型 + 题干相似度匹配',
      child: similar.isEmpty
          ? const Text(
              '题库里还没有相似题。多录几道同题型错题后，\n这里会自动串联起来。',
              style: TextStyle(
                fontSize: 12,
                height: 1.7,
                color: AppColors.inkFaint,
              ),
            )
          : Column(
              children: [
                for (var i = 0; i < similar.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _RelatedTile(
                    question: similar[i].question,
                    reason: similar[i].reason,
                    score: similar[i].score,
                  ),
                ],
              ],
            ),
    );
  }

  Widget _sameTagCard(BuildContext context, List<WrongQuestion> sameTag) {
    return SectionCard(
      title: '同标签题目',
      icon: Icons.link_outlined,
      subtitle: '题型或错因相同，适合一起复习',
      child: sameTag.isEmpty
          ? const Text(
              '暂无同标签错题',
              style: TextStyle(fontSize: 12, color: AppColors.inkFaint),
            )
          : Column(
              children: [
                for (final item in sameTag)
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DetailScreen(questionId: item.id),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 7,
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.arrow_outward,
                              size: 13, color: AppColors.inkFaint),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ellipsis(item.problemText, 46),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (item.typeTags.isNotEmpty)
                            TypeTag(item.typeTags.first, dense: true)
                          else if (item.errorTags.isNotEmpty)
                            ErrorTag(item.errorTags.first, dense: true),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  // ---------- 备注 ----------

  Widget _notesCard(BuildContext context, AppState state, WrongQuestion q) {
    final notes = q.notes.reversed.toList();
    return SectionCard(
      title: '我的备注',
      icon: Icons.sticky_note_2_outlined,
      subtitle: '文字 / 手写 / 语音，记录自己的话',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _addNoteButton(
                icon: Icons.keyboard_outlined,
                label: '文字',
                onTap: () => _addTextNote(context, state, q),
              ),
              _addNoteButton(
                icon: Icons.draw_outlined,
                label: '手写',
                onTap: () => _addHandwritingNote(context, state, q),
              ),
              _addNoteButton(
                icon: Icons.mic_none_rounded,
                label: '语音',
                onTap: () => _addVoiceNote(context, state, q),
              ),
            ],
          ),
          if (notes.isNotEmpty) const SizedBox(height: 12),
          for (final note in notes) ...[
            _NoteTile(
              note: note,
              onDelete: () => _deleteNote(context, state, q, note),
            ),
            const SizedBox(height: 8),
          ],
          if (notes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                '还没有备注。把“下次不要再……”写下来，复习时最先看这里。',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.6,
                  color: AppColors.inkFaint,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _addNoteButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.paper,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: AppColors.primary),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addTextNote(
    BuildContext context,
    AppState state,
    WrongQuestion q,
  ) async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('文字备注'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 5,
          minLines: 3,
          decoration: const InputDecoration(
            hintText: '例如：去分母后一定要检验增根',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    final value = text?.trim() ?? '';
    if (value.isEmpty) return;
    final current = state.findById(q.id);
    if (current == null) return;
    await state.updateQuestion(
      current.copyWith(
        notes: [
          ...current.notes,
          QuestionNote(
            id: const Uuid().v4(),
            kind: NoteKind.text,
            createdAt: DateTime.now(),
            text: value,
          ),
        ],
      ),
    );
  }

  Future<void> _addHandwritingNote(
    BuildContext context,
    AppState state,
    WrongQuestion q,
  ) async {
    final path = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => HandwritingScreen(
          onSave: (bytes) => state.media.saveBytes(bytes),
        ),
      ),
    );
    if (path == null) return;
    final current = state.findById(q.id);
    if (current == null) return;
    await state.updateQuestion(
      current.copyWith(
        notes: [
          ...current.notes,
          QuestionNote(
            id: const Uuid().v4(),
            kind: NoteKind.handwriting,
            createdAt: DateTime.now(),
            path: path,
          ),
        ],
      ),
    );
  }

  Future<void> _addVoiceNote(
    BuildContext context,
    AppState state,
    WrongQuestion q,
  ) async {
    final note = await VoiceRecorderSheet.show(context, state.media);
    if (note == null) return;
    final current = state.findById(q.id);
    if (current == null) return;
    await state.updateQuestion(
      current.copyWith(notes: [...current.notes, note]),
    );
  }

  Future<void> _deleteNote(
    BuildContext context,
    AppState state,
    WrongQuestion q,
    QuestionNote note,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条备注？'),
        content: Text(
          note.kind == NoteKind.text
              ? '删除后无法恢复。'
              : '对应的${note.kind.label}文件也会一并删除。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final current = state.findById(q.id);
    if (current == null) return;
    await state.updateQuestion(
      current.copyWith(
        notes: current.notes.where((n) => n.id != note.id).toList(),
      ),
    );
    if (note.kind != NoteKind.text) {
      await state.media.deleteIfExists(note.path);
    }
  }

  Future<void> _deleteQuestion(
    BuildContext context,
    AppState state,
    WrongQuestion q,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这道错题？'),
        content: const Text('原图、OCR 记录、答案与备注都会从本机删除，且无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.coral),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await state.deleteQuestion(q.id);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(const SnackBar(content: Text('已删除该错题')));
  }

  void _showOcrArchive(BuildContext context, WrongQuestion q) {
    final entries = <_ArchiveEntry>[];
    if (q.rawProblemOcr.isNotEmpty) {
      entries.add(_ArchiveEntry(
        title: '题目图 · 机器识别原文',
        text: q.rawProblemOcr,
        time: q.createdAt,
        engine: _firstOrNull(q.ocrHistory
            .where((e) => !e.isManual && e.text == q.rawProblemOcr)
            .map((e) => e.engine)
            .whereType<String>()),
        elapsedMs: _firstOrNull(q.ocrHistory
            .where((e) => !e.isManual && e.text == q.rawProblemOcr)
            .map((e) => e.elapsedMs)
            .whereType<int>()),
      ));
    }
    if (q.rawWorkingOcr.isNotEmpty) {
      entries.add(_ArchiveEntry(
        title: '错题现场 · 机器识别原文',
        text: q.rawWorkingOcr,
        time: q.createdAt,
      ));
    }
    for (final revision in q.ocrHistory) {
      if (revision.isManual) {
        entries.add(_ArchiveEntry(
          title: '人工校对版本',
          text: revision.text,
          time: revision.createdAt,
          manual: true,
        ));
      }
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'OCR 识别与校对记录',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '机器识别原文永久留档；人工校对另存版本，方便追溯。',
                style: TextStyle(fontSize: 11.5, color: AppColors.inkFaint),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: entry.manual
                              ? AppColors.green.withValues(alpha: 0.25)
                              : AppColors.lineSoft,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                entry.manual
                                    ? Icons.fact_check_outlined
                                    : Icons.raw_on,
                                size: 14,
                                color: entry.manual
                                    ? AppColors.green
                                    : AppColors.inkFaint,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  entry.title,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: entry.manual
                                        ? AppColors.green
                                        : AppColors.inkSoft,
                                  ),
                                ),
                              ),
                              Text(
                                _timeLabel(entry.time),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.inkFaint,
                                ),
                              ),
                            ],
                          ),
                          if (entry.engine != null || entry.elapsedMs != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                [
                                  if (entry.engine != null) entry.engine!,
                                  if (entry.elapsedMs != null)
                                    '${entry.elapsedMs} ms',
                                ].join(' · '),
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  color: AppColors.inkFaint,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          SelectableText(
                            entry.text,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.65,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  T? _firstOrNull<T>(Iterable<T> items) {
    for (final item in items) {
      return item;
    }
    return null;
  }

  String _timeLabel(DateTime time) =>
      '${formatDate(time)} ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
}

// ==================== 局部组件 ====================

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({required this.items});
  final List<PhotoItem> items;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 158,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: () => PhotoViewerScreen.open(
                  context,
                  items,
                  initialIndex: i,
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(
                      path: items[i].path,
                      borderRadius: BorderRadius.circular(14),
                      iconSize: 26,
                    ),
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          items[i].label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.zoom_out_map,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetaHeader extends StatelessWidget {
  const _MetaHeader({required this.question, required this.state});

  final WrongQuestion question;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '${formatDate(question.createdAt)} 收录',
              style: const TextStyle(fontSize: 11.5, color: AppColors.inkFaint),
            ),
            const SizedBox(width: 8),
            Text(
              formatRelativeDate(question.updatedAt),
              style: const TextStyle(fontSize: 11.5, color: AppColors.inkFaint),
            ),
            const Spacer(),
            MasteryBadge(question.mastery, dense: true),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.lineSoft),
          ),
          child: Row(
            children: [
              for (final mastery in Mastery.values)
                Expanded(
                  child: GestureDetector(
                    onTap: () => state.setMastery(question, mastery),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: question.mastery == mastery
                            ? MasteryBadge.backgroundOf(mastery)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        mastery.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: question.mastery == mastery
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: question.mastery == mastery
                              ? MasteryBadge.colorOf(mastery)
                              : AppColors.inkFaint,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SolutionTile extends StatelessWidget {
  const _SolutionTile({required this.index, required this.solution});
  final int index;
  final Solution solution;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  solution.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          if (solution.content.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText(
              solution.content,
              style: const TextStyle(
                fontSize: 13,
                height: 1.7,
                color: AppColors.inkSoft,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RelatedTile extends StatelessWidget {
  const _RelatedTile({
    required this.question,
    required this.reason,
    required this.score,
  });

  final WrongQuestion question;
  final String reason;
  final double score;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.paper,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DetailScreen(questionId: question.id),
          ),
        ),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Row(
            children: [
              AppImage(
                path: question.problemImage,
                width: 48,
                height: 48,
                borderRadius: BorderRadius.circular(9),
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ellipsis(question.problemText, 40),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          reason,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.inkFaint,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (question.errorTags.isNotEmpty)
                          ErrorTag(question.errorTags.first, dense: true),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatPercent(score),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: AppColors.inkFaint,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.note, required this.onDelete});

  final QuestionNote note;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                switch (note.kind) {
                  NoteKind.text => Icons.chat_bubble_outline,
                  NoteKind.handwriting => Icons.draw_outlined,
                  NoteKind.voice => Icons.mic_none_rounded,
                },
                size: 13,
                color: AppColors.inkFaint,
              ),
              const SizedBox(width: 5),
              Text(
                note.kind.label,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.inkFaint,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                formatRelativeDate(note.createdAt),
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.inkFaint,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: onDelete,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close,
                    size: 14,
                    color: AppColors.inkFaint,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (note.kind == NoteKind.text)
            SelectableText(
              note.text ?? '',
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.65,
                color: AppColors.ink,
              ),
            ),
          if (note.kind == NoteKind.handwriting && note.path != null)
            GestureDetector(
              onTap: () => PhotoViewerScreen.open(
                context,
                [PhotoItem(note.path, '手写备注')],
              ),
              child: AppImage(
                path: note.path,
                height: 130,
                width: double.infinity,
                fit: BoxFit.cover,
                borderRadius: BorderRadius.circular(9),
                iconSize: 22,
              ),
            ),
          if (note.kind == NoteKind.voice && note.path != null)
            VoiceNotePlayer(path: note.path!, durationMs: note.durationMs),
        ],
      ),
    );
  }
}

class _ArchiveEntry {
  const _ArchiveEntry({
    required this.title,
    required this.text,
    required this.time,
    this.engine,
    this.elapsedMs,
    this.manual = false,
  });

  final String title;
  final String text;
  final DateTime time;
  final String? engine;
  final int? elapsedMs;
  final bool manual;
}
