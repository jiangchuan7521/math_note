import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../models/ai_config.dart';
import '../../services/ai/ai_exception.dart';
import '../../services/ai/ai_providers.dart';
import '../../state/settings_controller.dart';
import '../widgets/section_card.dart';

/// 新增 / 编辑一个 AI 模型配置。
///
/// 选择平台模板会**自动填充** baseUrl / model / visionModel；「自定义」需手填。
class AiProfileEditScreen extends StatefulWidget {
  const AiProfileEditScreen({super.key, this.profile});

  /// 为 null 表示新增。
  final AiProfile? profile;

  @override
  State<AiProfileEditScreen> createState() => _AiProfileEditScreenState();
}

class _AiProfileEditScreenState extends State<AiProfileEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  late final TextEditingController _visionModel;
  final TextEditingController _apiKey = TextEditingController();

  late String _providerId;
  bool _saving = false;
  bool _testing = false;

  /// 已保存的 Key（编辑态用于「测试连接」与占位提示），不展示明文。
  String? _storedKey;

  bool get _isEditing => widget.profile != null;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _name = TextEditingController(text: profile?.name ?? '');
    _baseUrl = TextEditingController(text: profile?.baseUrl ?? '');
    _model = TextEditingController(text: profile?.model ?? '');
    _visionModel = TextEditingController(text: profile?.visionModel ?? '');
    _providerId = profile?.providerId ?? AiProviders.presets.first.id;
    if (profile != null) {
      _loadStoredKey(profile.id);
    } else {
      _applyTemplate(AiProviders.presets.first);
    }
  }

  Future<void> _loadStoredKey(String id) async {
    final key = await context.read<SettingsController>().apiKeyOf(id);
    if (!mounted) return;
    setState(() => _storedKey = key);
  }

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _model.dispose();
    _visionModel.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  /// 选择平台模板后自动填充（自定义不清空已填内容）。
  void _applyTemplate(AiProviderTemplate template) {
    if (template.isCustom) return;
    _baseUrl.text = template.baseUrl;
    _model.text = template.model;
    _visionModel.text = template.visionModel ?? '';
    if (_name.text.trim().isEmpty) {
      _name.text = template.label;
    }
  }

  AiProfile _buildProfile() => AiProfile(
        id: widget.profile?.id ?? context.read<SettingsController>().newProfileId(),
        name: _name.text.trim().isEmpty ? '未命名模型' : _name.text.trim(),
        providerId: _providerId,
        baseUrl: _baseUrl.text.trim(),
        model: _model.text.trim(),
        visionModel: _visionModel.text.trim().isEmpty ? null : _visionModel.text.trim(),
        isActive: widget.profile?.isActive ?? false,
        createdAt: widget.profile?.createdAt ?? DateTime.now(),
      );

  Future<void> _save() async {
    if (_baseUrl.text.trim().isEmpty || _model.text.trim().isEmpty) {
      _toast('请填写接口地址与模型名称');
      return;
    }
    setState(() => _saving = true);
    final typedKey = _apiKey.text.trim();
    await context.read<SettingsController>().saveProfile(
          _buildProfile(),
          apiKey: typedKey.isEmpty ? null : typedKey,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).pop();
  }

  Future<void> _test() async {
    setState(() => _testing = true);
    final profile = _buildProfile();
    final typedKey = _apiKey.text.trim();
    final key = typedKey.isEmpty ? _storedKey : typedKey;
    try {
      final reply = await context
          .read<SettingsController>()
          .testConnection(profile, key);
      if (!mounted) return;
      _toast('连接成功：${reply.isEmpty ? '无回复' : reply}');
    } on AiException catch (e) {
      if (!mounted) return;
      _toast(e.userMessage);
    } catch (e) {
      if (!mounted) return;
      _toast('连接失败：$e');
    } finally {
      if (mounted) setState(() => _testing = false);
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
      appBar: AppBar(title: Text(_isEditing ? '编辑模型' : '新增模型')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          SectionCard(
            title: '平台与地址',
            icon: Icons.cloud_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _FieldLabel('平台模板'),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: DropdownButton<String>(
                    value: _providerId,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final t in AiProviders.all)
                        DropdownMenuItem(value: t.id, child: Text(t.label)),
                    ],
                    onChanged: (id) {
                      if (id == null) return;
                      setState(() => _providerId = id);
                      _applyTemplate(AiProviders.byId(id));
                    },
                  ),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('接口地址（Base URL）'),
                TextField(
                  controller: _baseUrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    hintText: 'https://api.deepseek.com/v1',
                  ),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('对话模型'),
                TextField(
                  controller: _model,
                  decoration: const InputDecoration(hintText: 'deepseek-chat'),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('识图模型（可选）'),
                TextField(
                  controller: _visionModel,
                  decoration: const InputDecoration(
                    hintText: '留空则云端识图不可用',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: '连接信息',
            icon: Icons.vpn_key_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _FieldLabel('名称'),
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(hintText: '例如：DeepSeek 日常'),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(child: _FieldLabel('API Key')),
                    if (_isEditing && (_storedKey?.isNotEmpty ?? false))
                      GestureDetector(
                        onTap: () async {
                          await context
                              .read<SettingsController>()
                              .saveProfile(_buildProfile(), apiKey: '  ');
                          if (!mounted) return;
                          setState(() => _storedKey = null);
                          _toast('已清除本机保存的 Key');
                        },
                        child: const Text(
                          '清除已保存的 Key',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.coral,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                TextField(
                  controller: _apiKey,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    hintText: _storedKey?.isNotEmpty ?? false
                        ? '已保存，留空则不修改'
                        : 'sk-...',
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Key 仅保存在本机系统安全存储中，不会上传或写入数据库。',
                  style: TextStyle(fontSize: 11.5, color: AppColors.inkFaint),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _testing ? null : _test,
            icon: _testing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.wifi_tethering_outlined, size: 18),
            label: Text(_testing ? '测试中…' : '测试连接'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? '保存中…' : '保存'),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.inkSoft,
        ),
      ),
    );
  }
}
