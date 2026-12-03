import '../../models/ai_config.dart';
import '../ai/ai_service.dart';
import '../ocr_service.dart';

/// 云端识图：调用 OpenAI 兼容的视觉模型识别题目图片。
///
/// 失败时由上层（[RoutingOcrService]）捕获 [AiException] 并回退端上识别。
class RemoteVisionOcrService implements OcrService {
  RemoteVisionOcrService({
    required this.ai,
    required this.profile,
    required this.apiKey,
  });

  final AiService ai;
  final AiProfile profile;
  final String apiKey;

  @override
  Future<OcrOutcome> recognize(String imagePath) async {
    final stopwatch = Stopwatch()..start();
    final text = await ai.recognizeImage(
      profile: profile,
      apiKey: apiKey,
      imagePath: imagePath,
    );
    stopwatch.stop();
    return OcrOutcome(
      text: text,
      engine: '云端识别（${profile.name}）',
      elapsedMs: stopwatch.elapsedMilliseconds,
      blockCount: text.trim().isEmpty ? 0 : 1,
    );
  }

  @override
  Future<void> dispose() async {}
}
