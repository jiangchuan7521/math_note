import '../../models/ai_config.dart';

/// 预置大模型平台模板。
///
/// 全部走 **OpenAI 兼容** 接口（`{baseUrl}/chat/completions`），
/// 因此只需维护 baseUrl 与模型名；「自定义」让用户手填任意兼容平台。
class AiProviders {
  const AiProviders._();

  static const AiProviderTemplate custom = AiProviderTemplate(
    id: 'custom',
    label: '自定义（OpenAI 兼容）',
    baseUrl: '',
    model: '',
  );

  static const List<AiProviderTemplate> all = [
    AiProviderTemplate(
      id: 'deepseek',
      label: 'DeepSeek 深度求索',
      baseUrl: 'https://api.deepseek.com/v1',
      model: 'deepseek-chat',
      helpUrl: 'https://platform.deepseek.com/api_keys',
    ),
    AiProviderTemplate(
      id: 'dashscope',
      label: '通义千问（阿里云百炼）',
      baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
      model: 'qwen-plus',
      visionModel: 'qwen-vl-max',
      helpUrl: 'https://bailian.console.aliyun.com/',
    ),
    AiProviderTemplate(
      id: 'glm',
      label: '智谱 GLM',
      baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
      model: 'glm-4-plus',
      visionModel: 'glm-4v',
      helpUrl: 'https://open.bigmodel.cn/usercenter/apikeys',
    ),
    AiProviderTemplate(
      id: 'kimi',
      label: 'Kimi（月之暗面）',
      baseUrl: 'https://api.moonshot.cn/v1',
      model: 'moonshot-v1-8k',
      visionModel: 'moonshot-v1-8k-vision-preview',
      helpUrl: 'https://platform.moonshot.cn/console/api-keys',
    ),
    AiProviderTemplate(
      id: 'ark',
      label: '火山方舟（豆包）',
      baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
      model: 'doubao-1-5-pro-32k',
      visionModel: 'doubao-1-5-vision-pro',
      helpUrl: 'https://console.volcengine.com/ark',
    ),
    AiProviderTemplate(
      id: 'openai',
      label: 'OpenAI',
      baseUrl: 'https://api.openai.com/v1',
      model: 'gpt-4o-mini',
      visionModel: 'gpt-4o-mini',
      helpUrl: 'https://platform.openai.com/api-keys',
    ),
    custom,
  ];

  /// 全部非「自定义」的预置平台。
  static List<AiProviderTemplate> get presets =>
      all.where((t) => !t.isCustom).toList();

  static AiProviderTemplate byId(String? id) => all.firstWhere(
        (t) => t.id == id,
        orElse: () => custom,
      );
}
