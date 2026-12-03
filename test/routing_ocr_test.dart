import 'package:cuotixing/models/ai_config.dart';
import 'package:cuotixing/services/ai/ai_client.dart';
import 'package:cuotixing/services/ai/ai_exception.dart';
import 'package:cuotixing/services/ai/ai_service.dart';
import 'package:cuotixing/services/ocr_service.dart';
import 'package:cuotixing/services/routing_ocr_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeClient extends AiClient {
  _FakeClient({this.reply = '', this.error})
      : super(baseUrl: 'https://fake.local/v1', apiKey: 'sk-fake');

  final String reply;
  final AiException? error;

  @override
  Future<String> vision(
    String prompt,
    String imagePath, {
    required String model,
    double temperature = 0.2,
    String detail = 'auto',
  }) async {
    if (error != null) throw error!;
    return reply;
  }

  @override
  Future<String> chat(
    List<AiMessage> messages, {
    required String model,
    double temperature = 0.3,
  }) async =>
      reply;
}

class _LocalOcr implements OcrService {
  @override
  Future<OcrOutcome> recognize(String imagePath) async => const OcrOutcome(
        text: '端上结果',
        engine: 'ML Kit 中文识别（端上）',
        elapsedMs: 7,
      );

  @override
  Future<void> dispose() async {}
}

final AiProfile _profile = AiProfile(
  id: 'p1',
  name: '云端模型',
  providerId: 'dashscope',
  baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
  model: 'qwen-plus',
  visionModel: 'qwen-vl-max',
  createdAt: DateTime(2026, 1, 1),
);

AiService _ai({String reply = '', AiException? error}) =>
    AiService(clientBuilder: (p, k) => _FakeClient(reply: reply, error: error));

RoutingOcrService _routing(OcrRoutingConfig config, AiService ai) =>
    RoutingOcrService(
      local: _LocalOcr(),
      ai: ai,
      resolveConfig: () async => config,
    );

void main() {
  test('未开启云端 → 使用端上 ML Kit', () async {
    final outcome = await _routing(
      const OcrRoutingConfig(useRemote: false, profile: null, apiKey: null),
      _ai(),
    ).recognize('/tmp/x.png');
    expect(outcome.engine, 'ML Kit 中文识别（端上）');
    expect(outcome.text, '端上结果');
  });

  test('开启云端但缺少 Key → 回退端上', () async {
    final outcome = await _routing(
      OcrRoutingConfig(useRemote: true, profile: _profile, apiKey: '  '),
      _ai(reply: '不该被调用'),
    ).recognize('/tmp/x.png');
    expect(outcome.engine, 'ML Kit 中文识别（端上）');
  });

  test('云端成功 → engine 标注云端识别', () async {
    final outcome = await _routing(
      OcrRoutingConfig(useRemote: true, profile: _profile, apiKey: 'sk-123'),
      _ai(reply: '2x + 3 = 7'),
    ).recognize('/tmp/x.png');
    expect(outcome.engine, '云端识别（云端模型）');
    expect(outcome.text, '2x + 3 = 7');
  });

  test('云端抛错 → 自动回退端上并在 engine 标注', () async {
    final outcome = await _routing(
      OcrRoutingConfig(useRemote: true, profile: _profile, apiKey: 'sk-123'),
      _ai(error: const AiException(AiErrorKind.auth)),
    ).recognize('/tmp/x.png');
    expect(outcome.text, '端上结果');
    expect(outcome.engine, contains('云端失败，已回退'));
  });
}
