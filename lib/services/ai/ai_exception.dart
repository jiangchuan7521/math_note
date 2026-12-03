/// AI 调用的错误类型，便于上层给出可读中文提示并决定是否回退端上识别。
library;

enum AiErrorKind {
  /// 尚未配置 API Key。
  noKey,

  /// 网络不可达 / 连接失败。
  network,

  /// 请求超时。
  timeout,

  /// 鉴权失败（401 / 403），通常是 Key 无效或无权限。
  auth,

  /// 触发限流或额度不足（429）。
  rateLimit,

  /// 服务端错误（HTTP ≥ 500）。
  server,

  /// 响应格式异常或无法解析。
  badResponse,
}

/// 统一的 AI 调用异常。`userMessage` 为面向用户的中文提示。
class AiException implements Exception {
  const AiException(this.kind, {this.detail});

  final AiErrorKind kind;

  /// 原始错误细节，仅用于日志排查，不直接展示给用户。
  final String? detail;

  String get userMessage => switch (kind) {
        AiErrorKind.noKey => '尚未配置 API Key，请到「设置 → AI 模型」中填写。',
        AiErrorKind.network => '网络连接失败，请检查网络后重试。',
        AiErrorKind.timeout => '请求超时，请检查网络或稍后重试。',
        AiErrorKind.auth => 'API Key 无效或无权限，请检查后重试。',
        AiErrorKind.rateLimit => '请求过于频繁或额度不足，请稍后重试。',
        AiErrorKind.server => 'AI 服务暂时不可用，请稍后重试。',
        AiErrorKind.badResponse => 'AI 返回内容无法解析，请重试。',
      };

  @override
  String toString() =>
      'AiException(${kind.name})${detail == null ? '' : ': $detail'}';
}
