import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../models/paper.dart';
import '../../state/app_state.dart';
import '../widgets/empty_state.dart';
import 'paper_builder_screen.dart';
import 'paper_preview_screen.dart';

/// 试卷列表：查看已保存的试卷、新建组卷、进入预览导出 PDF。
class PapersScreen extends StatefulWidget {
  const PapersScreen({super.key});

  @override
  State<PapersScreen> createState() => _PapersScreenState();
}

class _PapersScreenState extends State<PapersScreen> {
  List<Paper> _papers = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final papers = await context.read<AppState>().loadPapers();
    if (!mounted) return;
    setState(() {
      _papers = papers;
      _loading = false;
    });
  }

  Future<void> _create(PaperBuildMode mode) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PaperBuilderScreen(mode: mode)),
    );
    await _reload();
  }

  Future<void> _open(Paper paper) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PaperPreviewScreen(paper: paper)),
    );
  }

  Future<void> _delete(Paper paper) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除试卷'),
        content: Text('确定删除「${paper.title}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      if (!mounted) return;
      final appState = context.read<AppState>();
      await appState.deletePaper(paper.id);
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('试卷'),
        actions: [
          PopupMenuButton<PaperBuildMode>(
            icon: const Icon(Icons.add_rounded),
            tooltip: '新建试卷',
            onSelected: _create,
            itemBuilder: (_) => [
              for (final mode in PaperBuildMode.values)
                PopupMenuItem(value: mode, child: Text(mode.label)),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _papers.isEmpty
              ? EmptyState(
                  title: '还没有试卷',
                  message: '可把历史错题合并成一套重练卷，\n或让 AI 按题型自动出一套新题。',
                  icon: Icons.description_outlined,
                  actionLabel: '从错题本组卷',
                  onAction: () => _create(PaperBuildMode.history),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  itemCount: _papers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final paper = _papers[index];
                    return _PaperTile(
                      paper: paper,
                      onTap: () => _open(paper),
                      onDelete: () => _delete(paper),
                    );
                  },
                ),
    );
  }
}

class _PaperTile extends StatelessWidget {
  const _PaperTile({
    required this.paper,
    required this.onTap,
    required this.onDelete,
  });

  final Paper paper;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final date = paper.createdAt;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.lineSoft),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paper.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${paper.source.label} · ${paper.items.length} 题 · '
                      '${date.year}-${_two(date.month)}-${_two(date.day)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '删除',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppColors.coral,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}
