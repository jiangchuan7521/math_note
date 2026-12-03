/// AI 配置模型。
///
/// 注意：**API Key 不属于本文件任何对象**，它单独存放在系统安全存储里
/// （见 `lib/data/secret_store.dart`），避免密钥随配置被序列化或导出。
library;

/// 大模型平台预置模板：选定后自动填充 `baseUrl` / `model` / `visionModel`。
class AiProviderTemplate {
  const AiProviderTemplate({
    required this.id,
    required this.label,
    required this.baseUrl,
    required this.model,
    this.visionModel,
    this.helpUrl,
  });

  /// 平台标识，如 `deepseek` / `openai` / `custom`。
  final String id;
  final String label;
  final String baseUrl;
  final String model;

  /// 支持视觉识图的模型名；为 null 表示该平台不提供云端识图。
  final String? visionModel;

  /// 获取 API Key 的页面（帮助用户自助开通）。
  final String? helpUrl;

  bool get isCustom => id == 'custom';

  bool get supportsVision => visionModel != null && visionModel!.trim().isNotEmpty;
}

/// 一个已配置的 AI 模型（不含密钥）。
class AiProfile {
  const AiProfile({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.model,
    required this.createdAt,
    this.providerId = 'custom',
    this.visionModel,
    this.isActive = false,
  });

  final String id;

  /// 展示名，如「DeepSeek 日常」。
  final String name;

  /// 平台标识，对应 [AiProviderTemplate.id]。
  final String providerId;

  /// OpenAI 兼容接口根地址，如 `https://api.deepseek.com/v1`。
  final String baseUrl;

  /// 对话 / 解答使用的模型名。
  final String model;

  /// 云端识图使用的模型名；为空表示不支持。
  final String? visionModel;

  /// 是否为当前启用配置（与 `AiSettings.activeProfileId` 保持一致）。
  final bool isActive;

  final DateTime createdAt;

  bool get supportsVision => visionModel != null && visionModel!.trim().isNotEmpty;

  AiProfile copyWith({
    String? name,
    String? providerId,
    String? baseUrl,
    String? model,
    String? visionModel,
    bool clearVisionModel = false,
    bool? isActive,
  }) =>
      AiProfile(
        id: id,
        name: name ?? this.name,
        providerId: providerId ?? this.providerId,
        baseUrl: baseUrl ?? this.baseUrl,
        model: model ?? this.model,
        visionModel: clearVisionModel ? null : (visionModel ?? this.visionModel),
        isActive: isActive ?? this.isActive,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'providerId': providerId,
        'baseUrl': baseUrl,
        'model': model,
        'visionModel': visionModel,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AiProfile.fromJson(Map<String, dynamic> json) => AiProfile(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        providerId: json['providerId'] as String? ?? 'custom',
        baseUrl: json['baseUrl'] as String? ?? '',
        model: json['model'] as String? ?? '',
        visionModel: json['visionModel'] as String?,
        isActive: json['isActive'] as bool? ?? false,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

/// 全局 AI 开关（不含任何模型密钥）。
class AiSettings {
  const AiSettings({
    this.ocrUseRemote = false,
    this.aiSolveEnabled = true,
    this.activeProfileId,
  });

  /// 拍照识图是否优先走云端 AI（默认关闭，用手机自带识图）。
  final bool ocrUseRemote;

  /// 是否允许调用 AI 解答题目。
  final bool aiSolveEnabled;

  /// 当前启用的模型配置 id；为 null 表示尚未选择。
  final String? activeProfileId;

  AiSettings copyWith({
    bool? ocrUseRemote,
    bool? aiSolveEnabled,
    String? activeProfileId,
    bool clearActiveProfileId = false,
  }) =>
      AiSettings(
        ocrUseRemote: ocrUseRemote ?? this.ocrUseRemote,
        aiSolveEnabled: aiSolveEnabled ?? this.aiSolveEnabled,
        activeProfileId: clearActiveProfileId
            ? null
            : (activeProfileId ?? this.activeProfileId),
      );

  Map<String, dynamic> toJson() => {
        'ocrUseRemote': ocrUseRemote,
        'aiSolveEnabled': aiSolveEnabled,
        'activeProfileId': activeProfileId,
      };

  factory AiSettings.fromJson(Map<String, dynamic> json) => AiSettings(
        ocrUseRemote: json['ocrUseRemote'] as bool? ?? false,
        aiSolveEnabled: json['aiSolveEnabled'] as bool? ?? true,
        activeProfileId: json['activeProfileId'] as String?,
      );
}
