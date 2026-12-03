import 'package:flutter/foundation.dart';

import '../models/ai_config.dart';
import '../state/settings_controller.dart';
import 'ai/ai_exception.dart';
import 'ai/ai_service.dart';
import 'ai/remote_vision_ocr_service.dart';
import 'ocr_service.dart';

/// 一次识别所需的云端配置快照。
class OcrRoutingConfig {
  const OcrRoutingConfig({
    this.useRemote = false,
    this.profile,
    this.apiKey,
  });

  /// 用户是否开启了云端识别。
  final bool useRemote;
  final AiProfile? profile;
  final String? apiKey;

  /// 是否真正具备走云端的条件（开关 + 支持视觉的配置 + 非空 Key）。
  bool get usable =>
      useRemote &&
      profile != null &&
      profile!.supportsVision &&
      (apiKey?.trim().isNotEmpty ?? false);
}

/// 可插拔识图路由：默认识图用手机自带（端上 ML Kit）；
/// 开启云端且配置齐全时走 AI 视觉模型，**云端失败自动回退端上**。
///
/// 每次识别都实时读取配置（经由 [resolveConfig]），
/// 因此设置页里切换开关后立即生效，无需重建 [AppState]。
class RoutingOcrService implements OcrService {
  RoutingOcrService({
    required this.local,
    required this.ai,
    required this.resolveConfig,
  });

  /// 依据当前 [SettingsController] 实时解析云端配置。
  factory RoutingOcrService.fromSettings({
    required SettingsController settings,
    required OcrService local,
    required AiService ai,
  }) =>
      RoutingOcrService(
        local: local,
        ai: ai,
        resolveConfig: () async {
          final profile = settings.activeProfile;
          final key = profile == null ? null : await settings.apiKeyOf(profile.id);
          return OcrRoutingConfig(
            useRemote: settings.ocrUseRemote,
            profile: profile,
            apiKey: key,
          );
        },
      );

  /// 端上实现（ML Kit）。
  final OcrService local;
  final AiService ai;
  final Future<OcrRoutingConfig> Function() resolveConfig;

  @override
  Future<OcrOutcome> recognize(String imagePath) async {
    final config = await resolveConfig();
    if (!config.usable) {
      return local.recognize(imagePath);
    }
    final profile = config.profile!;
    try {
      final remote = RemoteVisionOcrService(
        ai: ai,
        profile: profile,
        apiKey: config.apiKey!,
      );
      return await remote.recognize(imagePath);
    } on AiException catch (e) {
      debugPrint('云端识图失败，自动回退端上：${e.userMessage}');
      final fallback = await local.recognize(imagePath);
      return OcrOutcome(
        text: fallback.text,
        engine: '${fallback.engine}（云端失败，已回退）',
        elapsedMs: fallback.elapsedMs,
        blockCount: fallback.blockCount,
      );
    }
  }

  @override
  Future<void> dispose() => local.dispose();
}
