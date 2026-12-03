import 'package:cuotixing/models/ai_config.dart';
import 'package:cuotixing/services/ai/ai_client.dart';
import 'package:cuotixing/services/ai/ai_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// 用固定回复替换真实网络调用的假客户端。
class _FakeClient extends AiClient {
  _FakeClient(this.reply)
      : super(baseUrl: 'https://fake.local/v1', apiKey: 'sk-fake');

  final String reply;

  @override
  Future<String> chat(
    List<AiMessage> messages, {
    required String model,
    double temperature = 0.3,
  }) async =>
      reply;

  @override
  Future<String> vision(
    String prompt,
    String imagePath, {
    required String model,
    double temperature = 0.2,
    String detail = 'auto',
  }) async =>
      reply;
}

AiService _service(String reply) =>
    AiService(clientBuilder: (profile, key) => _FakeClient(reply));

final AiProfile _profile = AiProfile(
  id: 'p1',
  name: '测试',
  providerId: 'deepseek',
  baseUrl: 'https://api.deepseek.com/v1',
  model: 'deepseek-chat',
  visionModel: 'qwen-vl-max',
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  group('AiService.solve', () {
    test('剥离 ```json 围栏并解析 answer/steps', () async {
      const reply = '```json\n{"answer":"x=1","steps":["移项","求解"]}\n```';
      final result = await _service(reply).solve(
        profile: _profile,
        apiKey: 'sk',
        problemText: '解方程 x+1=2',
      );
      expect(result.parsed, isTrue);
      expect(result.answer, 'x=1');
      expect(result.steps, ['移项', '求解']);
    });

    test('解析失败时走纯文本兜底，不抛异常且保留原文', () async {
      const reply = '这道题的答案是 x=1，先移项再求解。';
      final result = await _service(reply).solve(
        profile: _profile,
        apiKey: 'sk',
        problemText: '解方程 x+1=2',
      );
      expect(result.parsed, isFalse);
      expect(result.isFallback, isTrue);
      expect(result.raw, reply);
      expect(result.answer, isEmpty);
    });
  });

  group('AiService.generatePaper', () {
    test('解析 questions 列表', () async {
      const reply =
          '{"questions":[{"problem":"1+1=?","answer":"2","solution":"相加"},'
          '{"problem":"2+2=?","answer":"4","solution":"相加"}]}';
      final list = await _service(reply).generatePaper(
        profile: _profile,
        apiKey: 'sk',
        typeTag: '有理数与实数',
        count: 2,
      );
      expect(list.length, 2);
      expect(list.first.problemText, '1+1=?');
      expect(list.first.correctAnswer, '2');
      expect(list.last.solution, '相加');
    });

    test('解析失败时兜底为一道纯文本题目', () async {
      const reply = '抱歉，我暂时无法出题。';
      final list = await _service(reply).generatePaper(
        profile: _profile,
        apiKey: 'sk',
        typeTag: '分式',
      );
      expect(list.length, 1);
      expect(list.single.problemText, reply);
    });
  });

  test('recognizeImage 返回去围栏后的文本', () async {
    final text = await _service('```\n2x + 3 = 7\n```').recognizeImage(
      profile: _profile,
      apiKey: 'sk',
      imagePath: '/tmp/not-used.png',
    );
    expect(text, '2x + 3 = 7');
  });

  test('testConnection 返回模型回复', () async {
    final reply = await _service('连接成功').testConnection(
      profile: _profile,
      apiKey: 'sk',
    );
    expect(reply, '连接成功');
  });
}
