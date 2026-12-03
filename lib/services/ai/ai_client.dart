import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'ai_exception.dart';

/// 一条对话消息（OpenAI 兼容格式）。
class AiMessage {
  const AiMessage(this.role, this.content);

  final String role;
  final String content;

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

/// OpenAI 兼容的模型客户端：统一走 `{baseUrl}/chat/completions`。
///
/// - `http.Client` 构造注入，便于测试用 `MockClient`，且天然禁网护栏；
/// - 所有错误统一映射为 [AiException]，不向外抛出底层异常。
class AiClient {
  AiClient({
    required this.baseUrl,
    required this.apiKey,
    http.Client? client,
    this.timeout = const Duration(seconds: 60),
  }) : _http = client ?? http.Client();

  final String baseUrl;
  final String apiKey;
  final Duration timeout;
  final http.Client _http;

  Uri get endpoint {
    final trimmed = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$trimmed/chat/completions');
  }

  /// 纯文本对话，返回助手回复内容。
  Future<String> chat(
    List<AiMessage> messages, {
    required String model,
    double temperature = 0.3,
  }) =>
      _post({
        'model': model,
        'temperature': temperature,
        'messages': messages.map((m) => m.toJson()).toList(),
      });

  /// 视觉对话：把本地图片编码为 base64 data-url 一并提交，返回助手回复内容。
  Future<String> vision(
    String prompt,
    String imagePath, {
    required String model,
    double temperature = 0.2,
    String detail = 'auto',
  }) async {
    final file = File(imagePath);
    if (!await file.exists()) {
      throw const AiException(AiErrorKind.badResponse, detail: '图片文件不存在');
    }
    final dataUrl =
        'data:${_mimeOf(imagePath)};base64,${base64Encode(await file.readAsBytes())}';
    return _post({
      'model': model,
      'temperature': temperature,
      'messages': [
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': prompt},
            {
              'type': 'image_url',
              'image_url': {'url': dataUrl, 'detail': detail},
            },
          ],
        },
      ],
    });
  }

  Future<String> _post(Map<String, dynamic> body) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiException(AiErrorKind.noKey);
    }

    http.Response response;
    try {
      response = await _http
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $key',
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const AiException(AiErrorKind.timeout);
    } on SocketException catch (e) {
      throw AiException(AiErrorKind.network, detail: e.message);
    } on http.ClientException catch (e) {
      throw AiException(AiErrorKind.network, detail: e.message);
    }

    // 显式按 UTF-8 解码，避免中文回复乱码。
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    final status = response.statusCode;
    if (status == 401 || status == 403) {
      throw AiException(AiErrorKind.auth, detail: _snippet(text));
    }
    if (status == 429) {
      throw AiException(AiErrorKind.rateLimit, detail: _snippet(text));
    }
    if (status >= 500) {
      throw AiException(AiErrorKind.server, detail: _snippet(text));
    }
    if (status != 200) {
      throw AiException(
        AiErrorKind.badResponse,
        detail: 'HTTP $status ${_snippet(text)}',
      );
    }

    return _extractContent(text);
  }

  static String _extractContent(String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      throw AiException(AiErrorKind.badResponse, detail: _snippet(body));
    }
    if (decoded is Map<String, dynamic>) {
      final choices = decoded['choices'];
      if (choices is List && choices.isNotEmpty) {
        final first = choices.first;
        if (first is Map<String, dynamic>) {
          final message = first['message'];
          if (message is Map<String, dynamic>) {
            final content = message['content'];
            if (content is String && content.trim().isNotEmpty) {
              return content;
            }
            if (content is List) {
              final buffer = StringBuffer();
              for (final part in content) {
                if (part is Map<String, dynamic> && part['text'] is String) {
                  buffer.write(part['text'] as String);
                }
              }
              if (buffer.toString().trim().isNotEmpty) {
                return buffer.toString();
              }
            }
          }
        }
      }
    }
    throw AiException(AiErrorKind.badResponse, detail: _snippet(body));
  }

  static String _snippet(String value) {
    final flat = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= 200 ? flat : '${flat.substring(0, 200)}…';
  }

  static String _mimeOf(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    return 'image/jpeg';
  }

  void close() => _http.close();
}
