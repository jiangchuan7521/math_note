import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_theme.dart';
import '../../data/paper_repository.dart';
import '../../models/ai_config.dart';
import '../../services/ai/ai_providers.dart';
import '../../services/export_service.dart';
import '../../state/app_state.dart';
import '../../state/settings_controller.dart';
import '../papers/papers_screen.dart';
import '../widgets/section_card.dart';
import 'ai_profile_edit_screen.dart';

/// 设置页：识图引擎、AI 模型配置、AI 解答开关与关于信息。
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SettingsController>();

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: controller.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _buildEngineCard(context, controller),
                const SizedBox(height: 14),
                _buildProfilesCard(context, controller),
                const SizedBox(height: 14),
                _buildDataCard(context),
                const SizedBox(height: 14),
                _buildAboutCard(),
              ],
            ),
    );
  }

  // ---------- 识图引擎 ----------

  Widget _buildEngineCard(BuildContext context, SettingsController controller) {
    final active = controller.activeProfile;
    final cloudReady = active != null && active.supportsVision;

    return SectionCard(
      title: '拍照识图',
      subtitle: '默认使用手机自带识图；开启后可改用第三方 AI 大模型识别。',
      icon: Icons.document_scanner_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: controller.ocrUseRemote,
            title: const Text(
              '使用云端 AI 识图',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              cloudReady
                  ? '当前识别模型：${active.visionModel}'
                  : '尚无支持识图的模型，请先在下方添加并选择。',
              style: const TextStyle(fontSize: 12, color: AppColors.inkFaint),
            ),
            onChanged: (value) async {
              await controller.setOcrUseRemote(value);
              if (value && !cloudReady && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('已开启云端识图，但未配置视觉模型，将自动使用手机识图。'),
                  ),
                );
              }
            },
          ),
          const Divider(height: 18),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: controller.aiSolveEnabled,
            title: const Text(
              'AI 解答题目',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              '在错题详情页显示「AI 解答」入口。',
              style: TextStyle(fontSize: 12, color: AppColors.inkFaint),
            ),
            onChanged: controller.setAiSolveEnabled,
          ),
        ],
      ),
    );
  }

  // ---------- 模型配置 ----------

  Widget _buildProfilesCard(BuildContext context, SettingsController controller) {
    final profiles = controller.profiles;

    return SectionCard(
      title: 'AI 模型',
      subtitle: '选择平台并填写 API Key。Key 只保存在本机安全存储，不会上传或导出。',
      icon: Icons.hub_outlined,
      trailing: TextButton.icon(
        onPressed: () => _openEditor(context, null),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('新增'),
      ),
      child: profiles.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text(
                '还没有配置模型。点右上角「新增」添加 DeepSeek、通义千问等平台的 API Key。',
                style: TextStyle(fontSize: 12.5, color: AppColors.inkFaint),
              ),
            )
          : Column(
              children: [
                for (final p in profiles)
                  _ProfileTile(
                    profile: p,
                    selected: p.id == controller.settings.activeProfileId,
                    onSelect: () => controller.setActiveProfile(p.id),
                    onEdit: () => _openEditor(context, p),
                    onDelete: () => _confirmDelete(context, controller, p),
                  ),
              ],
            ),
    );
  }

  // ---------- 试卷与数据 ----------

  Widget _buildDataCard(BuildContext context) {
    return SectionCard(
      title: '试卷与数据',
      subtitle: '把错题合并组卷，或导出结构化数据做迁移 / 分析。',
      icon: Icons.folder_open_outlined,
      child: Column(
        children: [
          _DataAction(
            icon: Icons.description_outlined,
            title: '试卷管理',
            subtitle: '查看试卷、导出 PDF',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PapersScreen()),
            ),
          ),
          const Divider(height: 22),
          _DataAction(
            icon: Icons.ios_share_rounded,
            title: '导出结构化数据',
            subtitle: '生成 JSON，可迁移平台或交给 AI agent 分析',
            onTap: () => _exportData(context),
          ),
        ],
      ),
    );
  }

  Future<void> _exportData(BuildContext context) async {
    final appState = context.read<AppState>();
    final repository = appState.repository;
    if (repository is! ExportRepository) {
      _toast(context, '当前数据源不支持导出');
      return;
    }
    try {
      final path = await const ExportService()
          .writeBundle(repository as ExportRepository, appState.media);
      await Share.shareXFiles(
        [XFile(path, mimeType: 'application/json')],
        text: '错题星结构化数据导出',
      );
    } catch (e) {
      if (context.mounted) _toast(context, '导出失败：$e');
    }
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------- 关于 ----------

  Widget _buildAboutCard() {
    return const SectionCard(
      title: '关于',
      icon: Icons.info_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '错题星 · 数学错题本',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 6),
          Text(
            '题目与标签均结构化存储，可一键导出 JSON 供迁移或交给 AI agent 分析。'
            'API Key 使用系统安全存储（Android Keystore / iOS Keychain）保存。',
            style: TextStyle(
              fontSize: 12,
              height: 1.6,
              color: AppColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }

  // ---------- 交互 ----------

  Future<void> _openEditor(BuildContext context, AiProfile? profile) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AiProfileEditScreen(profile: profile)),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    SettingsController controller,
    AiProfile profile,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除模型'),
        content: Text('确定删除「${profile.name}」及其 API Key 吗？'),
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
      await controller.deleteProfile(profile.id);
    }
  }
}

/// 单个模型配置行：左侧选择、中间信息、右侧编辑与删除。
class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.profile,
    required this.selected,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final AiProfile profile;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<SettingsController>();
    final provider = AiProviders.byId(profile.providerId);

    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: selected ? AppColors.primary : AppColors.inkFaint,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          profile.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _KeyBadge(controller: controller, profileId: profile.id),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${provider.label} · ${profile.model}'
                    '${profile.supportsVision ? ' · 可识图' : ''}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '编辑',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 19),
              color: AppColors.inkSoft,
            ),
            IconButton(
              tooltip: '删除',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded, size: 19),
              color: AppColors.coral,
            ),
          ],
        ),
      ),
    );
  }
}

/// 是否已配置 Key 的小徽标。
class _KeyBadge extends StatelessWidget {
  const _KeyBadge({required this.controller, required this.profileId});

  final SettingsController controller;
  final String profileId;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: controller.hasApiKey(profileId),
      builder: (context, snapshot) {
        final has = snapshot.data ?? false;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: has ? AppColors.greenSoft : AppColors.coralSoft,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            has ? '已配置 Key' : '缺 Key',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: has ? AppColors.green : AppColors.coral,
            ),
          ),
        );
      },
    );
  }
}

/// 数据卡片里的一行可点击操作。
class _DataAction extends StatelessWidget {
  const _DataAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.inkFaint),
          ],
        ),
      ),
    );
  }
}
