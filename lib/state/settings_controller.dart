import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/ai_settings_store.dart';
import '../data/secret_store.dart';
import '../models/ai_config.dart';
import '../services/ai/ai_service.dart';

/// 设置中心：AI 模型配置、API Key、识图引擎与出题开关。
///
/// 配置（非密文）走 [AiSettingsStore]，API Key 走 [SecretStore]，
/// 二者分离，保证密钥永远不会进入 SQLite 或结构化导出。
class SettingsController extends ChangeNotifier {
  SettingsController({
    required this.store,
    required this.secrets,
    AiService? aiService,
  }) : ai = aiService ?? AiService();

  final AiSettingsStore store;
  final SecretStore secrets;
  final AiService ai;

  /// 安全存储中的键前缀：`ai_key_<profileId>`。
  static const String _keyPrefix = 'ai_key_';

  List<AiProfile> _profiles = const [];
  AiSettings _settings = const AiSettings();
  bool _loading = true;
  String? _error;

  bool get loading => _loading;
  String? get error => _error;
  List<AiProfile> get profiles => List.unmodifiable(_profiles);
  AiSettings get settings => _settings;
  bool get ocrUseRemote => _settings.ocrUseRemote;
  bool get aiSolveEnabled => _settings.aiSolveEnabled;

  AiProfile? get activeProfile {
    final id = _settings.activeProfileId;
    if (id == null) return null;
    for (final p in _profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> init() async {
    _loading = true;
    notifyListeners();
    try {
      _profiles = await store.loadProfiles();
      _settings = await store.loadSettings();
      _error = null;
    } catch (e) {
      _error = '读取 AI 设置失败：$e';
    }
    _loading = false;
    notifyListeners();
  }

  // ---------- 模型配置 ----------

  /// 新增或更新一个模型配置；[apiKey] 为 null 时保持原密钥不变。
  Future<void> saveProfile(AiProfile profile, {String? apiKey}) async {
    // is_active 始终由 activeProfileId 决定，避免两个来源不一致。
    final normalized = profile.copyWith(
      isActive: profile.id == _settings.activeProfileId,
    );
    await store.saveProfile(normalized);
    if (apiKey != null) {
      final trimmed = apiKey.trim();
      if (trimmed.isEmpty) {
        await secrets.delete(_secretKey(profile.id));
      } else {
        await secrets.write(_secretKey(profile.id), trimmed);
      }
    }
    _profiles = await store.loadProfiles();
    notifyListeners();
  }

  Future<void> deleteProfile(String id) async {
    await store.deleteProfile(id);
    await secrets.delete(_secretKey(id));
    _profiles = await store.loadProfiles();
    if (_settings.activeProfileId == id) {
      _settings = _settings.copyWith(clearActiveProfileId: true);
      await store.saveSettings(_settings);
      _profiles = await store.loadProfiles();
    }
    notifyListeners();
  }

  /// 选择当前启用的配置；传 null 表示取消选择。
  Future<void> setActiveProfile(String? id) async {
    _settings = _settings.copyWith(
      activeProfileId: id,
      clearActiveProfileId: id == null,
    );
    await store.saveSettings(_settings);
    _profiles = await store.loadProfiles();
    notifyListeners();
  }

  Future<void> setOcrUseRemote(bool value) async {
    _settings = _settings.copyWith(ocrUseRemote: value);
    await store.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> setAiSolveEnabled(bool value) async {
    _settings = _settings.copyWith(aiSolveEnabled: value);
    await store.saveSettings(_settings);
    notifyListeners();
  }

  // ---------- 密钥 ----------

  Future<String?> apiKeyOf(String profileId) => secrets.read(_secretKey(profileId));

  Future<bool> hasApiKey(String profileId) async {
    final key = await apiKeyOf(profileId);
    return key != null && key.trim().isNotEmpty;
  }

  /// 测试连接：成功返回模型回复；失败抛出 [AiException] 由调用方提示。
  Future<String> testConnection(AiProfile profile, String? apiKey) =>
      ai.testConnection(profile: profile, apiKey: (apiKey ?? '').trim());

  String newProfileId() => const Uuid().v4();

  static String _secretKey(String profileId) => '$_keyPrefix$profileId';
}
