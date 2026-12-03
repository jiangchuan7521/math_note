import 'package:sqflite/sqflite.dart';

import '../models/ai_config.dart';

/// AI 模型配置与开关的持久化抽象。
abstract class AiSettingsStore {
  Future<List<AiProfile>> loadProfiles();
  Future<void> saveProfile(AiProfile profile);
  Future<void> deleteProfile(String id);
  Future<AiSettings> loadSettings();
  Future<void> saveSettings(AiSettings settings);
}

/// SQLite 实现：`ai_profiles` 表 + `app_settings` 键值表。
///
/// 两张表由 `SqfliteRepository._createSchema` 创建；这里只负责读写。
/// 注意：**API Key 不落库**，统一放系统安全存储。
class SqfliteAiSettingsStore implements AiSettingsStore {
  SqfliteAiSettingsStore(this._db);

  final Database _db;

  static const _tProfiles = 'ai_profiles';
  static const _tSettings = 'app_settings';

  static const _kOcrUseRemote = 'ai_ocr_use_remote';
  static const _kAiSolveEnabled = 'ai_solve_enabled';
  static const _kActiveProfile = 'ai_active_profile';

  @override
  Future<List<AiProfile>> loadProfiles() async {
    final rows = await _db.query(_tProfiles, orderBy: 'created_at ASC');
    return rows.map(_fromRow).toList();
  }

  @override
  Future<void> saveProfile(AiProfile profile) async {
    await _db.insert(
      _tProfiles,
      _toRow(profile),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteProfile(String id) async {
    await _db.delete(_tProfiles, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<AiSettings> loadSettings() async {
    final rows = await _db.query(_tSettings);
    final map = {
      for (final r in rows) r['key'] as String? ?? '': r['value'] as String? ?? '',
    };
    final active = map[_kActiveProfile];
    return AiSettings(
      ocrUseRemote: map[_kOcrUseRemote] == '1',
      aiSolveEnabled: map[_kAiSolveEnabled] != '0',
      activeProfileId: (active == null || active.isEmpty) ? null : active,
    );
  }

  @override
  Future<void> saveSettings(AiSettings settings) async {
    final batch = _db.batch();
    void put(String key, String value) => batch.insert(
          _tSettings,
          {'key': key, 'value': value},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
    put(_kOcrUseRemote, settings.ocrUseRemote ? '1' : '0');
    put(_kAiSolveEnabled, settings.aiSolveEnabled ? '1' : '0');
    put(_kActiveProfile, settings.activeProfileId ?? '');

    // 同步 ai_profiles.is_active，便于外部 agent 直接读表判断当前配置。
    batch.update(_tProfiles, {'is_active': 0});
    if (settings.activeProfileId != null) {
      batch.update(
        _tProfiles,
        {'is_active': 1},
        where: 'id = ?',
        whereArgs: [settings.activeProfileId],
      );
    }
    await batch.commit(noResult: true);
  }

  static Map<String, Object?> _toRow(AiProfile p) => {
        'id': p.id,
        'name': p.name,
        'provider_id': p.providerId,
        'base_url': p.baseUrl,
        'model': p.model,
        'vision_model': p.visionModel,
        'is_active': p.isActive ? 1 : 0,
        'created_at': p.createdAt.toIso8601String(),
      };

  static AiProfile _fromRow(Map<String, Object?> row) => AiProfile(
        id: row['id'] as String? ?? '',
        name: row['name'] as String? ?? '',
        providerId: row['provider_id'] as String? ?? 'custom',
        baseUrl: row['base_url'] as String? ?? '',
        model: row['model'] as String? ?? '',
        visionModel: row['vision_model'] as String?,
        isActive: (row['is_active'] as int? ?? 0) == 1,
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.now(),
      );
}

/// 内存实现：单元测试与预览使用。
class MemoryAiSettingsStore implements AiSettingsStore {
  final Map<String, AiProfile> _profiles = {};
  AiSettings _settings = const AiSettings();

  @override
  Future<List<AiProfile>> loadProfiles() async =>
      _profiles.values.toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Future<void> saveProfile(AiProfile profile) async {
    _profiles[profile.id] = profile;
  }

  @override
  Future<void> deleteProfile(String id) async {
    _profiles.remove(id);
  }

  @override
  Future<AiSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(AiSettings settings) async {
    _settings = settings;
    for (final entry in _profiles.entries.toList()) {
      _profiles[entry.key] = entry.value.copyWith(
        isActive: entry.key == settings.activeProfileId,
      );
    }
  }
}
