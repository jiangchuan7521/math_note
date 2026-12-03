import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/taxonomy.dart';
import '../../models/wrong_question.dart';
import '../../state/app_state.dart';
import '../detail/detail_screen.dart';
import '../papers/papers_screen.dart';
import '../scan/scan_screen.dart';
import '../settings/settings_screen.dart';
import '../widgets/empty_state.dart';
import '../widgets/question_card.dart';
import '../widgets/tag_chip.dart';

enum GroupMode { list, byType, byError }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _search = TextEditingController();
  GroupMode _groupMode = GroupMode.list;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader(state)),
            SliverToBoxAdapter(child: _buildSearch(state)),
            SliverToBoxAdapter(child: _buildFilters(state)),
            SliverToBoxAdapter(child: _buildToolbar(state)),
            ..._buildContent(state),
            const SliverToBoxAdapter(child: SizedBox(height: 110)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openScanner(context),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.document_scanner_outlined),
        label: const Text(
          '扫错题',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  // ---------- 顶部 ----------

  Widget _buildHeader(AppState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.auto_stories_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '错题星',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Text(
                    '数学错题本 · 越错越会',
                    style: TextStyle(fontSize: 11, color: AppColors.inkFaint),
                  ),
                ],
              ),
              const Spacer(),
              IconButton(
                tooltip: '清除筛选',
                onPressed: state.hasActiveFilter
                    ? () {
                        state.clearFilters();
                        _search.clear();
                      }
                    : null,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 20),
                color: AppColors.inkSoft,
              ),
              IconButton(
                tooltip: '试卷',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PapersScreen()),
                ),
                icon: const Icon(Icons.description_outlined, size: 20),
                color: AppColors.inkSoft,
              ),
              IconButton(
                tooltip: '设置',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
                icon: const Icon(Icons.settings_outlined, size: 20),
                color: AppColors.inkSoft,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2C4F72), Color(0xFF1C3654)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.22),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '把每一次出错，变成下一次的得分',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xCCFFFFFF),
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _stat('${state.totalCount}', '总错题'),
                    _divider(),
                    _stat('${state.thisWeekCount}', '本周新增'),
                    _divider(),
                    _stat('${state.reviewCount}', '待复习'),
                    _divider(),
                    _stat('${state.masteredCount}', '已掌握'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: Color(0xB3FFFFFF)),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
        width: 1,
        height: 26,
        margin: const EdgeInsets.only(right: 12),
        color: Colors.white.withValues(alpha: 0.14),
      );

  // ---------- 搜索 ----------

  Widget _buildSearch(AppState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: TextField(
        controller: _search,
        onChanged: state.setQuery,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: '搜索题干、答案或标签',
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.inkFaint,
          ),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _search.clear();
                    state.setQuery('');
                  },
                ),
        ),
      ),
    );
  }

  // ---------- 筛选 ----------

  Widget _buildFilters(AppState state) {
    final typeCounts = state.typeCounts;
    final errorCounts = state.errorCounts;
    final types = [
      for (final t in Taxonomy.typeNames)
        if ((typeCounts[t] ?? 0) > 0) t,
      ...typeCounts.keys.where((t) => !Taxonomy.typeNames.contains(t)),
    ];
    final errors = [
      for (final t in Taxonomy.errorTypes)
        if ((errorCounts[t] ?? 0) > 0) t,
      ...errorCounts.keys.where((t) => !Taxonomy.errorTypes.contains(t)),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _filterRow(
            label: '题型',
            icon: Icons.category_outlined,
            allSelected: state.typeFilter.isEmpty,
            onAll: () {
              for (final t in state.typeFilter.toList()) {
                state.toggleType(t);
              }
            },
            tags: types,
            selected: state.typeFilter,
            counts: typeCounts,
            onToggle: state.toggleType,
            color: AppColors.primary,
            background: AppColors.primarySoft,
          ),
          const SizedBox(height: 8),
          _filterRow(
            label: '错因',
            icon: Icons.bolt_outlined,
            allSelected: state.errorFilter.isEmpty,
            onAll: () {
              for (final t in state.errorFilter.toList()) {
                state.toggleError(t);
              }
            },
            tags: errors,
            selected: state.errorFilter,
            counts: errorCounts,
            onToggle: state.toggleError,
            color: AppColors.coral,
            background: AppColors.coralSoft,
          ),
        ],
      ),
    );
  }

  Widget _filterRow({
    required String label,
    required IconData icon,
    required bool allSelected,
    required VoidCallback onAll,
    required List<String> tags,
    required Set<String> selected,
    required Map<String, int> counts,
    required void Function(String) onToggle,
    required Color color,
    required Color background,
  }) {
    return SizedBox(
      height: 34,
      child: Row(
        children: [
          const SizedBox(width: 20),
          SizedBox(
            width: 40,
            child: Row(
              children: [
                Icon(icon, size: 13, color: AppColors.inkFaint),
                const SizedBox(width: 2),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 20),
              children: [
                _chip(
                  label: '全部',
                  selected: allSelected,
                  color: color,
                  background: background,
                  onTap: onAll,
                ),
                if (tags.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Text(
                      '暂无',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.inkFaint,
                      ),
                    ),
                  ),
                for (final tag in tags)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: _chip(
                      label: '$tag ${counts[tag] ?? 0}',
                      selected: selected.contains(tag),
                      color: color,
                      background: background,
                      onTap: () => onToggle(tag),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required Color color,
    required Color background,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? background : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? color.withValues(alpha: 0.45) : AppColors.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? color : AppColors.inkSoft,
          ),
        ),
      ),
    );
  }

  // ---------- 工具条 ----------

  Widget _buildToolbar(AppState state) {
    final count = state.visibleQuestions.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      child: Row(
        children: [
          Text(
            '共 $count 道',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.inkFaint,
            ),
          ),
          const Spacer(),
          _groupButton('列表', GroupMode.list),
          const SizedBox(width: 6),
          _groupButton('按题型', GroupMode.byType),
          const SizedBox(width: 6),
          _groupButton('按错因', GroupMode.byError),
        ],
      ),
    );
  }

  Widget _groupButton(String label, GroupMode mode) {
    final selected = _groupMode == mode;
    return GestureDetector(
      onTap: () => setState(() => _groupMode = mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.inkFaint,
          ),
        ),
      ),
    );
  }

  // ---------- 列表内容 ----------

  List<Widget> _buildContent(AppState state) {
    if (state.loading) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (state.error != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.cloud_off_outlined,
            title: '本地数据读取失败',
            message: state.error!,
            actionLabel: '重试',
            onAction: state.init,
          ),
        ),
      ];
    }

    final visible = state.visibleQuestions;
    if (visible.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            title: state.hasActiveFilter ? '没有符合条件的错题' : '还没有错题',
            message: state.hasActiveFilter
                ? '换个筛选条件试试，或清除全部筛选。'
                : '拍下题目和当时的错误解法，OCR 识别后自动归类，\n再把正确思路和多解整理进来。',
            icon: Icons.auto_stories_outlined,
            actionLabel: state.hasActiveFilter ? '清除筛选' : '去扫第一道错题',
            onAction: state.hasActiveFilter
                ? () {
                    state.clearFilters();
                    _search.clear();
                  }
                : () => _openScanner(context),
          ),
        ),
      ];
    }

    if (_groupMode == GroupMode.list) {
      return [_questionSliver(visible)];
    }

    final counts = <String, int>{};
    for (final q in visible) {
      final tags =
          _groupMode == GroupMode.byType ? q.typeTags : q.errorTags;
      for (final tag in tags) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    final order =
        _groupMode == GroupMode.byType ? Taxonomy.typeNames : Taxonomy.errorTypes;
    final groups = [
      ...order.where((t) => (counts[t] ?? 0) > 0),
      ...counts.keys.where((t) => !order.contains(t)),
    ];
    if (groups.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Text(
              _groupMode == GroupMode.byType ? '这些错题还没有题型标签' : '这些错题还没有错因标签',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.inkFaint),
            ),
          ),
        ),
      ];
    }

    return [
      for (final group in groups) ...[
        SliverToBoxAdapter(
          child: _groupHeader(
            group,
            counts[group] ?? 0,
            isError: _groupMode == GroupMode.byError,
          ),
        ),
        _questionSliver(
          visible.where((q) => (_groupMode == GroupMode.byType
                  ? q.typeTags
                  : q.errorTags)
              .contains(group)).toList(),
        ),
      ],
    ];
  }

  Widget _groupHeader(String title, int count, {required bool isError}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: isError ? AppColors.coral : AppColors.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(width: 6),
          if (isError)
            ErrorTag('$count 题', dense: true)
          else
            TagChip(
              label: '$count 题',
              color: AppColors.primary,
              background: AppColors.primarySoft,
              dense: true,
            ),
        ],
      ),
    );
  }

  Widget _questionSliver(List<WrongQuestion> questions) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final q = questions[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: QuestionCard(
                question: q,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DetailScreen(questionId: q.id),
                  ),
                ),
              ),
            );
          },
          childCount: questions.length,
        ),
      ),
    );
  }

  Future<void> _openScanner(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ScanScreen()),
    );
  }
}
