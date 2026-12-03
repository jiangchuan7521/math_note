import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_theme.dart';
import '../../models/paper.dart';
import '../../services/pdf_service.dart';
import '../../state/app_state.dart';

/// 试卷预览：查看题目与答案，并可导出 / 下载 PDF。
class PaperPreviewScreen extends StatefulWidget {
  const PaperPreviewScreen({super.key, required this.paper});

  final Paper paper;

  @override
  State<PaperPreviewScreen> createState() => _PaperPreviewScreenState();
}

class _PaperPreviewScreenState extends State<PaperPreviewScreen> {
  bool _showAnswers = false;
  bool _exporting = false;

  Future<void> _exportPdf() async {
    setState(() => _exporting = true);
    final media = context.read<AppState>().media;
    try {
      // 中文必须内嵌字体，否则 PDF 会乱码。
      final fontData = await rootBundle.load('assets/fonts/NotoSansSC-VF.ttf');
      final bytes = await PdfService(fontData)
          .build(widget.paper, withAnswers: _showAnswers);
      final path = await media.newExportPath('${widget.paper.title}.pdf');
      await File(path).writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        [XFile(path, mimeType: 'application/pdf')],
        text: widget.paper.title,
      );
    } catch (e) {
      if (mounted) _toast('导出失败：$e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final paper = widget.paper;
    final date = paper.createdAt;

    return Scaffold(
      appBar: AppBar(
        title: Text(paper.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: '导出 PDF',
            onPressed: _exporting ? null : _exportPdf,
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.lineSoft),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${paper.source.label} · ${paper.items.length} 题 · '
                        '${date.year}-${_two(date.month)}-${_two(date.day)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkFaint,
                        ),
                      ),
                    ),
                    const Text(
                      '显示答案',
                      style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
                    ),
                    Switch.adaptive(
                      value: _showAnswers,
                      activeColor: AppColors.primary,
                      onChanged: (value) =>
                          setState(() => _showAnswers = value),
                    ),
                  ],
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _exporting ? null : _exportPdf,
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: Text(_exporting ? '生成中…' : '导出 / 下载 PDF'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < paper.items.length; i++)
            _QuestionCard(
              index: i,
              item: paper.items[i],
              showAnswers: _showAnswers,
            ),
        ],
      ),
    );
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.item,
    required this.showAnswers,
  });

  final int index;
  final PaperItem item;
  final bool showAnswers;

  @override
  Widget build(BuildContext context) {
    final solutions =
        item.solutions.where((s) => s.content.trim().isNotEmpty).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            '${index + 1}. ${item.problemText}',
            style: const TextStyle(
              fontSize: 14,
              height: 1.6,
              color: AppColors.ink,
            ),
          ),
          if (showAnswers) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Text(
              item.correctAnswer.trim().isEmpty
                  ? '答案：（未提供）'
                  : '答案：${item.correctAnswer}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            for (final solution in solutions)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  solution.title.isEmpty
                      ? solution.content
                      : '【${solution.title}】${solution.content}',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
