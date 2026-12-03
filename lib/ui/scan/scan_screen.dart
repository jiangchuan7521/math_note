import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/app_theme.dart';
import '../../core/taxonomy.dart';
import '../../models/wrong_question.dart';
import '../../services/classifier.dart';
import '../../state/app_state.dart';
import '../widgets/app_image.dart';
import '../widgets/photo_viewer.dart';

/// 扫描入库：拍题 → OCR 校对 & 打标签 → 录入答案与多解。
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  int _step = 0;

  String? _problemImage;
  String? _workingImage;

  bool _recognizing = false;
  bool _saving = false;
  String _progress = '';
  String? _ocrWarning;

  String _rawProblemOcr = '';
  String _rawWorkingOcr = '';
  String? _ocrEngine;
  int? _ocrElapsed;
  List<TypeGuess> _recommendations = const [];

  final Set<String> _typeTags = {};
  final Set<String> _errorTags = {};
  final List<_SolutionDraft> _solutions = [];

  final _problemCtrl = TextEditingController();
  final _workingCtrl = TextEditingController();
  final _answerCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  final _picker = ImagePicker();

  @override
  void dispose() {
    _problemCtrl.dispose();
    _workingCtrl.dispose();
    _answerCtrl.dispose();
    _noteCtrl.dispose();
    for (final s in _solutions) {
      s.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_recognizing) return;
        setState(() => _step = 0);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _recognizing
                ? null
                : () {
                    if (_step == 0) {
                      Navigator.of(context).maybePop();
                    } else {
                      setState(() => _step = 0);
                    }
                  },
          ),
          title: Text(_step == 0 ? '扫描错题' : 'OCR 校对与入库'),
          actions: [
            if (_step == 0)
              TextButton.icon(
                onPressed: _recognizing ? null : () => _manualEntry(state),
                icon: const Icon(Icons.keyboard_outlined, size: 16),
                label: const Text('手动录入'),
              ),
          ],
        ),
        body: Stack(
          children: [
            if (_step == 0) _buildCaptureStep() else _buildReviewStep(state),
            if (_recognizing) _buildProgressMask(),
          ],
        ),
        bottomNavigationBar: _step == 0 ? _buildCaptureBar() : _buildSaveBar(state),
      ),
    );
  }

  // ==================== Step 1: 拍照 ====================

  Widget _buildCaptureStep() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      children: [
        const _Stepper(current: 0),
        const SizedBox(height: 18),
        _CaptureCard(
          title: '题目原图',
          required: true,
          hint: '拍清楚题干、图形和已知条件',
          image: _problemImage,
          icon: Icons.menu_book_outlined,
          onCamera: () => _pickImage(isProblem: true, source: ImageSource.camera),
          onGallery: () => _pickImage(isProblem: true, source: ImageSource.gallery),
          onRemove: () => setState(() => _problemImage = null),
          onPreview: () => _preview(_problemImage, '题目原图'),
        ),
        const SizedBox(height: 14),
        _CaptureCard(
          title: '错题现场',
          required: false,
          hint: '拍下当时的错误过程，保留“案发现场”',
          image: _workingImage,
          icon: Icons.edit_note_rounded,
          onCamera: () => _pickImage(isProblem: false, source: ImageSource.camera),
          onGallery: () => _pickImage(isProblem: false, source: ImageSource.gallery),
          onRemove: () => setState(() => _workingImage = null),
          onPreview: () => _preview(_workingImage, '错题现场'),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primarySoft.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.tips_and_updates_outlined,
                  size: 16, color: AppColors.primary),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '两张图都会原样保存，并分别做 OCR：题目图识别题干，\n'
                  '现场图识别你的解题过程。识别结果可逐字校对。',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.6,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Icon(Icons.privacy_tip_outlined,
                size: 13, color: AppColors.inkFaint),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                '图片与文字仅保存在本机，不会上传服务器。',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.inkFaint.withValues(alpha: 0.9),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCaptureBar() {
    final hasImage = _problemImage != null || _workingImage != null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton.icon(
          onPressed: hasImage ? () => _runOcr(context.read<AppState>()) : null,
          icon: const Icon(Icons.document_scanner_outlined, size: 18),
          label: Text(hasImage ? '开始识别' : '请先拍摄或选择题目'),
        ),
      ),
    );
  }

  Future<void> _pickImage({
    required bool isProblem,
    required ImageSource source,
  }) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 2200,
      );
      if (file == null) return;
      if (!mounted) return;
      final state = context.read<AppState>();
      final saved = await state.media.importImage(File(file.path));
      if (!mounted) return;
      setState(() {
        if (isProblem) {
          _problemImage = saved;
        } else {
          _workingImage = saved;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('无法获取图片：$e')),
      );
    }
  }

  void _preview(String? path, String label) {
    if (path == null) return;
    PhotoViewerScreen.open(context, [PhotoItem(path, label)]);
  }

  void _manualEntry(AppState state) {
    setState(() {
      _step = 1;
      _ocrWarning = _problemImage == null
          ? '已跳过拍照：请手动输入题干，题型可由系统自动推荐。'
          : null;
    });
  }

  // ==================== OCR ====================

  Future<void> _runOcr(AppState state) async {
    setState(() {
      _recognizing = true;
      _ocrWarning = null;
      _progress = '正在识别题目...';
    });

    var failed = false;
    try {
      if (_problemImage != null) {
        final outcome = await state.ocr.recognize(_problemImage!);
        _rawProblemOcr = outcome.text;
        _ocrEngine = outcome.engine;
        _ocrElapsed = outcome.elapsedMs;
        if (_problemCtrl.text.trim().isEmpty) {
          _problemCtrl.text = outcome.text;
        }
        if (outcome.isEmpty) failed = true;
      }

      if (_workingImage != null && mounted) {
        setState(() => _progress = '正在识别错题现场...');
        final outcome = await state.ocr.recognize(_workingImage!);
        _rawWorkingOcr = outcome.text;
        if (_workingCtrl.text.trim().isEmpty) {
          _workingCtrl.text = outcome.text;
        }
        if (outcome.isEmpty) failed = true;
      }
    } catch (e) {
      failed = true;
      _ocrWarning = 'OCR 识别失败，可手动输入题干与解题过程。（$e）';
    }

    if (!mounted) return;
    if (failed) {
      _ocrWarning ??= '没有识别到文字，请检查照片清晰度，或手动校对输入。';
    }

    final guesses = state.suggestTypes(_problemCtrl.text);
    setState(() {
      _recognizing = false;
      _step = 1;
      _recommendations = guesses;
      for (final g in guesses.take(2)) {
        _typeTags.add(g.name);
      }
    });
  }

  void _rerunClassification(AppState state) {
    final guesses = state.suggestTypes(_problemCtrl.text);
    setState(() {
      _recommendations = guesses;
      for (final g in guesses.take(2)) {
        _typeTags.add(g.name);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已根据题干重新归类题型')),
    );
  }

  // ==================== Step 2: 校对 ====================

  Widget _buildReviewStep(AppState state) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
      children: [
        const _Stepper(current: 1),
        const SizedBox(height: 16),
        if (_ocrWarning != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.amberSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 16, color: AppColors.amber),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _ocrWarning!,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.amber,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (_problemImage != null || _workingImage != null) ...[
          _buildImageStrip(),
          const SizedBox(height: 14),
        ],
        _sectionTitle(
          '题干',
          trailing: _rawProblemOcr.isNotEmpty
              ? Text(
                  'OCR ${_ocrElapsed ?? 0} ms',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.inkFaint,
                  ),
                )
              : null,
        ),
        TextField(
          controller: _problemCtrl,
          maxLines: null,
          minLines: 3,
          style: const TextStyle(fontSize: 14.5, height: 1.55),
          decoration: const InputDecoration(
            hintText: 'OCR 结果可在此逐字校对，例如：解方程 x² − 5x + 6 = 0',
          ),
        ),
        if (_rawProblemOcr.isNotEmpty) ...[
          const SizedBox(height: 8),
          _OcrRawPanel(
            raw: _rawProblemOcr,
            engine: _ocrEngine,
            elapsedMs: _ocrElapsed,
            edited: _problemCtrl.text.trim() != _rawProblemOcr.trim(),
          ),
        ],
        const SizedBox(height: 20),
        _sectionTitle(
          '题型归类',
          trailing: TextButton.icon(
            onPressed: () => _rerunClassification(state),
            icon: const Icon(Icons.auto_awesome, size: 14),
            label: const Text('自动归类', style: TextStyle(fontSize: 12)),
          ),
        ),
        if (_recommendations.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '推荐：${_recommendations.map((g) => '${g.name} ${(g.confidence * 100).round()}%').join(' · ')}',
              style: const TextStyle(fontSize: 11, color: AppColors.inkFaint),
            ),
          ),
        _tagSelector(
          all: {
            ...Taxonomy.typeNames,
            ..._typeTags,
          }.toList(),
          selected: _typeTags,
          color: AppColors.primary,
          background: AppColors.primarySoft,
          onToggle: (tag) => setState(() {
            if (!_typeTags.add(tag)) _typeTags.remove(tag);
          }),
          onAdd: () => _addCustomTag(
            title: '添加题型标签',
            onAdd: (value) => setState(() => _typeTags.add(value)),
          ),
        ),
        const SizedBox(height: 20),
        _sectionTitle(
          '错误类型',
          trailing: const Text(
            '手动标注',
            style: TextStyle(fontSize: 10.5, color: AppColors.inkFaint),
          ),
        ),
        _tagSelector(
          all: {
            ...Taxonomy.errorTypes,
            ..._errorTags,
          }.toList(),
          selected: _errorTags,
          color: AppColors.coral,
          background: AppColors.coralSoft,
          onToggle: (tag) => setState(() {
            if (!_errorTags.add(tag)) _errorTags.remove(tag);
          }),
          onAdd: () => _addCustomTag(
            title: '添加错误类型',
            onAdd: (value) => setState(() => _errorTags.add(value)),
          ),
        ),
        const SizedBox(height: 20),
        _sectionTitle('正确答案'),
        TextField(
          controller: _answerCtrl,
          maxLines: null,
          minLines: 2,
          style: const TextStyle(fontSize: 14.5, height: 1.55),
          decoration: const InputDecoration(
            hintText: '填写正确答案 / 最终结论',
          ),
        ),
        const SizedBox(height: 20),
        _sectionTitle(
          '解析与多种做法',
          trailing: TextButton.icon(
            onPressed: _addSolution,
            icon: const Icon(Icons.add, size: 15),
            label: const Text('添加解法', style: TextStyle(fontSize: 12)),
          ),
        ),
        if (_solutions.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.lineSoft),
            ),
            child: const Text(
              '可添加多种解法（如因式分解 / 公式法 / 配方法），\n每种解法单独成卡，复习时可对比思路。',
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: AppColors.inkFaint,
              ),
            ),
          ),
        for (var i = 0; i < _solutions.length; i++) ...[
          _SolutionDraftCard(
            draft: _solutions[i],
            index: i,
            onRemove: () => setState(() {
              _solutions.removeAt(i).dispose();
            }),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 10),
        _sectionTitle(
          '备注',
          trailing: const Text(
            '保存后还可添加手写 / 语音',
            style: TextStyle(fontSize: 10.5, color: AppColors.inkFaint),
          ),
        ),
        TextField(
          controller: _noteCtrl,
          maxLines: null,
          minLines: 2,
          style: const TextStyle(fontSize: 14, height: 1.5),
          decoration: const InputDecoration(
            hintText: '写一句提醒自己的话，例如：分解后一定要乘回去验算',
            prefixIcon: Padding(
              padding: EdgeInsets.only(left: 12, right: 6),
              child: Icon(Icons.sticky_note_2_outlined,
                  size: 18, color: AppColors.inkFaint),
            ),
          ),
        ),
        if (_workingCtrl.text.trim().isNotEmpty || _rawWorkingOcr.isNotEmpty) ...[
          const SizedBox(height: 20),
          _sectionTitle('错题现场 OCR'),
          TextField(
            controller: _workingCtrl,
            maxLines: null,
            minLines: 2,
            style: const TextStyle(fontSize: 13.5, height: 1.55),
            decoration: const InputDecoration(
              hintText: '当时的解题过程（可校对）',
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildImageStrip() {
    final items = <Widget>[];
    if (_problemImage != null) {
      items.add(_thumb(_problemImage!, '题目原图'));
    }
    if (_workingImage != null) {
      items.add(_thumb(_workingImage!, '错题现场'));
    }
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          items[i],
        ],
        const Spacer(),
        const Icon(Icons.image_outlined, size: 13, color: AppColors.inkFaint),
        const SizedBox(width: 3),
        const Text(
          '点图可放大',
          style: TextStyle(fontSize: 10.5, color: AppColors.inkFaint),
        ),
      ],
    );
  }

  Widget _thumb(String path, String label) {
    return GestureDetector(
      onTap: () => _preview(path, label),
      child: Stack(
        children: [
          AppImage(
            path: path,
            width: 74,
            height: 74,
            borderRadius: BorderRadius.circular(10),
            iconSize: 20,
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: const BoxDecoration(
                color: Color(0x99000000),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(10),
                ),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 9),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveBar(AppState state) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        decoration: const BoxDecoration(
          color: AppColors.paper,
          border: Border(top: BorderSide(color: AppColors.lineSoft)),
        ),
        child: Row(
          children: [
            OutlinedButton(
              onPressed: () => setState(() => _step = 0),
              child: const Text('上一步'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _saving || _recognizing
                    ? null
                    : () => _save(state),
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 18),
                label: Text(_saving ? '正在保存...' : '保存到错题本'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save(AppState state) async {
    final problem = _problemCtrl.text.trim();
    if (problem.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('题干不能为空，请先输入或校对 OCR 结果')),
      );
      return;
    }
    if (_typeTags.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('至少选择一个题型标签，便于后续归类')),
      );
      return;
    }

    setState(() => _saving = true);
    final now = DateTime.now();
    final history = <OcrRevision>[];
    if (_rawProblemOcr.isNotEmpty) {
      history.add(OcrRevision(
        text: _rawProblemOcr,
        createdAt: now,
        engine: _ocrEngine,
        elapsedMs: _ocrElapsed,
      ));
      if (problem != _rawProblemOcr.trim()) {
        history.add(OcrRevision(text: problem, createdAt: now, source: 'manual'));
      }
    }
    if (_rawWorkingOcr.isNotEmpty) {
      history.add(OcrRevision(
        text: _rawWorkingOcr,
        createdAt: now,
        engine: _ocrEngine,
        elapsedMs: _ocrElapsed,
      ));
    }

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

    final notes = <QuestionNote>[];
    final noteText = _noteCtrl.text.trim();
    if (noteText.isNotEmpty) {
      notes.add(QuestionNote(
        id: const Uuid().v4(),
        kind: NoteKind.text,
        createdAt: now,
        text: noteText,
      ));
    }

    final question = WrongQuestion(
      id: const Uuid().v4(),
      problemText: problem,
      problemImage: _problemImage,
      workingImage: _workingImage,
      rawProblemOcr: _rawProblemOcr,
      rawWorkingOcr: _rawWorkingOcr,
      ocrHistory: history,
      typeTags: _typeTags.toList(),
      errorTags: _errorTags.toList(),
      correctAnswer: _answerCtrl.text.trim(),
      solutions: solutions,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );

    final messenger = ScaffoldMessenger.of(context);
    try {
      await state.addQuestion(question);
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('已收录「${_short(problem)}」'),
          action: SnackBarAction(label: '知道了', onPressed: () {}),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text('保存失败：$e')));
    }
  }

  String _short(String text) =>
      text.length <= 18 ? text : '${text.substring(0, 18)}…';

  // ==================== 小组件 ====================

  Widget _sectionTitle(String title, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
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
            showCheckmark: true,
            checkmarkColor: color,
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: selected.contains(tag)
                  ? FontWeight.w600
                  : FontWeight.w500,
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

  void _addSolution() {
    setState(() => _solutions.add(_SolutionDraft()));
  }

  Future<void> _addCustomTag({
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
          decoration: const InputDecoration(hintText: '输入标签名称'),
          onSubmitted: (v) => Navigator.of(context).pop(v),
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
    onAdd(trimmed);
  }

  Widget _buildProgressMask() {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.35),
        child: Center(
          child: Container(
            width: 220,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(height: 16),
                Text(
                  _progress,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: AppColors.inkSoft),
                ),
                const SizedBox(height: 6),
                const Text(
                  '端上识别，无需联网',
                  style: TextStyle(fontSize: 10.5, color: AppColors.inkFaint),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ==================== 复用组件 ====================

class _Stepper extends StatelessWidget {
  const _Stepper({required this.current});
  final int current;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _step(0, '拍题'),
        Expanded(
          child: Container(
            height: 2,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: current >= 1 ? AppColors.primary : AppColors.line,
          ),
        ),
        _step(1, '校对入库'),
      ],
    );
  }

  Widget _step(int index, String label) {
    final active = current >= index;
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : AppColors.line,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            '${index + 1}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : AppColors.inkFaint,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? AppColors.ink : AppColors.inkFaint,
          ),
        ),
      ],
    );
  }
}

class _CaptureCard extends StatelessWidget {
  const _CaptureCard({
    required this.title,
    required this.required,
    required this.hint,
    required this.image,
    required this.icon,
    required this.onCamera,
    required this.onGallery,
    required this.onRemove,
    required this.onPreview,
  });

  final String title;
  final bool required;
  final String hint;
  final String? image;
  final IconData icon;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onRemove;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: AppColors.primary),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: required ? AppColors.coralSoft : AppColors.lineSoft,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  required ? '必填' : '可选',
                  style: TextStyle(
                    fontSize: 9.5,
                    color: required ? AppColors.coral : AppColors.inkFaint,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 36),
            child: Text(
              hint,
              style: const TextStyle(fontSize: 11, color: AppColors.inkFaint),
            ),
          ),
          const SizedBox(height: 12),
          if (image == null)
            Row(
              children: [
                Expanded(
                  child: _captureButton(
                    icon: Icons.photo_camera_outlined,
                    label: '拍照',
                    primary: true,
                    onTap: onCamera,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _captureButton(
                    icon: Icons.photo_library_outlined,
                    label: '从相册选择',
                    onTap: onGallery,
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                GestureDetector(
                  onTap: onPreview,
                  child: AppImage(
                    path: image,
                    width: 118,
                    height: 88,
                    borderRadius: BorderRadius.circular(12),
                    iconSize: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.check_circle,
                              size: 14, color: AppColors.green),
                          SizedBox(width: 4),
                          Text(
                            '已添加',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.green,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: onCamera,
                        icon: const Icon(Icons.replay, size: 14),
                        label: const Text('重拍', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '移除',
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  color: AppColors.inkFaint,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _captureButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    return Material(
      color: primary ? AppColors.primarySoft : AppColors.paper,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 46,
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 17,
                  color: primary ? AppColors.primary : AppColors.inkSoft),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: primary ? AppColors.primary : AppColors.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OcrRawPanel extends StatelessWidget {
  const _OcrRawPanel({
    required this.raw,
    required this.edited,
    this.engine,
    this.elapsedMs,
  });

  final String raw;
  final bool edited;
  final String? engine;
  final int? elapsedMs;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Row(
            children: [
              const Icon(Icons.raw_on, size: 14, color: AppColors.inkFaint),
              const SizedBox(width: 6),
              const Text(
                'OCR 识别原文',
                style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
              const SizedBox(width: 6),
              if (edited)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.greenSoft,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    '已人工校对',
                    style: TextStyle(fontSize: 9, color: AppColors.green),
                  ),
                ),
            ],
          ),
          subtitle: Text(
            [
              if (engine != null) engine!,
              if (elapsedMs != null) '$elapsedMs ms',
              '原始识别保留，可随时对照',
            ].join(' · '),
            style: const TextStyle(fontSize: 10, color: AppColors.inkFaint),
          ),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                raw,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: AppColors.inkSoft,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SolutionDraft {
  _SolutionDraft({String? title, String? content})
      : id = const Uuid().v4(),
        titleCtrl = TextEditingController(text: title ?? ''),
        contentCtrl = TextEditingController(text: content ?? '');

  final String id;
  final TextEditingController titleCtrl;
  final TextEditingController contentCtrl;

  void dispose() {
    titleCtrl.dispose();
    contentCtrl.dispose();
  }
}

class _SolutionDraftCard extends StatelessWidget {
  const _SolutionDraftCard({
    required this.draft,
    required this.index,
    required this.onRemove,
  });

  final _SolutionDraft draft;
  final int index;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  '解法 ${index + 1}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: onRemove,
                icon: const Icon(Icons.close, size: 16),
                color: AppColors.inkFaint,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              ),
            ],
          ),
          TextField(
            controller: draft.titleCtrl,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            decoration: const InputDecoration(
              hintText: '解法名称，如：求根公式法',
              isDense: true,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              fillColor: AppColors.paper,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: draft.contentCtrl,
            maxLines: null,
            minLines: 3,
            style: const TextStyle(fontSize: 13, height: 1.55),
            decoration: const InputDecoration(
              hintText: '分步写出思路与计算过程',
              fillColor: AppColors.paper,
            ),
          ),
        ],
      ),
    );
  }
}
