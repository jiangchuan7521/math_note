import 'dart:convert';
import 'dart:io';

import 'package:cuotixing/services/ai/ai_client.dart';
import 'package:cuotixing/services/ai/ai_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// 构造带 UTF-8 的 JSON 响应，避免中文在默认 latin1 编码下丢失。
http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

AiClient _client(
  MockClient mock, {
  String apiKey = 'sk-test',
  Duration timeout = const Duration(seconds: 60),
}) =>
    AiClient(
      baseUrl: 'https://api.example.com/v1/',
      apiKey: apiKey,
      client: mock,
      timeout: timeout,
    );

void main() {
  group('AiClient', () {
    test('URL 拼接去掉尾部斜杠并补 /chat/completions，正常解析中文回复', () async {
      late Uri captured;
      final mock = MockClient((req) async {
        captured = req.url;
        return _json({
          'choices': [
            {
              'message': {'content': '连接成功'},
            },
          ],
        });
      });

      final reply = await _client(mock)
          .chat(const [AiMessage('user', 'hi')], model: 'deepseek-chat');

      expect(reply, '连接成功');
      expect(captured.toString(), 'https://api.example.com/v1/chat/completions');
      expect(captured.scheme, 'https');
      expect(captured.host, 'api.example.com');
    });

    test('缺少 Key 直接抛 noKey，且不发起请求', () async {
      var called = false;
      final mock = MockClient((req) async {
        called = true;
        return _json(const {});
      });

      await expectLater(
        _client(mock, apiKey: '  ').chat(const [AiMessage('user', 'hi')], model: 'm'),
        throwsA(
          isA<AiException>().having((e) => e.kind, 'kind', AiErrorKind.noKey),
        ),
      );
      expect(called, isFalse);
    });

    test('401/403 → auth，429 → rateLimit，>=500 → server，其它非 200 → badResponse',
        () async {
      Future<AiErrorKind> kindFor(int status) async {
        final mock = MockClient((req) async => _json({'error': 'x'}, status));
        try {
          await _client(mock).chat(const [AiMessage('user', 'hi')], model: 'm');
          fail('应当抛出异常');
        } on AiException catch (e) {
          return e.kind;
        }
      }

      expect(await kindFor(401), AiErrorKind.auth);
      expect(await kindFor(403), AiErrorKind.auth);
      expect(await kindFor(429), AiErrorKind.rateLimit);
      expect(await kindFor(500), AiErrorKind.server);
      expect(await kindFor(400), AiErrorKind.badResponse);
    });

    test('请求超时 → timeout', () async {
      final mock = MockClient((req) async {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return _json(const {});
      });

      await expectLater(
        _client(mock, timeout: const Duration(milliseconds: 5))
            .chat(const [AiMessage('user', 'hi')], model: 'm'),
        throwsA(
          isA<AiException>().having((e) => e.kind, 'kind', AiErrorKind.timeout),
        ),
      );
    });

    test('vision 请求体包含 base64 data-url 图片', () async {
      final dir = await Directory.systemTemp.createTemp('cuotixing_ai_img_');
      final file = File('${dir.path}/shot.png')..writeAsBytesSync([1, 2, 3, 4]);
      late Map<String, dynamic> body;

      final mock = MockClient((req) async {
        body = jsonDecode(req.body) as Map<String, dynamic>;
        return _json({
          'choices': [
            {
              'message': {'content': '识别完成'},
            },
          ],
        });
      });

      final reply = await _client(mock).vision('识别', file.path, model: 'qwen-vl-max');
      expect(reply, '识别完成');

      final messages = body['messages'] as List<dynamic>;
      final content = (messages.first as Map<String, dynamic>)['content'] as List<dynamic>;
      final image = content.firstWhere(
        (e) => (e as Map<String, dynamic>)['type'] == 'image_url',
      ) as Map<String, dynamic>;
      final url = (image['image_url'] as Map<String, dynamic>)['url'] as String;
      expect(url, startsWith('data:image/png;base64,'));
      expect(url, endsWith(base64Encode([1, 2, 3, 4])));
    });
  });
}
