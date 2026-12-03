import 'package:cuotixing/data/ai_settings_store.dart';
import 'package:cuotixing/data/secret_store.dart';
import 'package:cuotixing/models/ai_config.dart';
import 'package:cuotixing/state/settings_controller.dart';
import 'package:flutter_test/flutter_test.dart';

AiProfile _profile(String id, {String name = '默认'}) => AiProfile(
      id: id,
      name: name,
      providerId: 'deepseek',
      baseUrl: 'https://api.deepseek.com/v1',
      model: 'deepseek-chat',
      visionModel: 'qwen-vl-max',
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  late MemoryAiSettingsStore store;
  late MemorySecretStore secrets;

  setUp(() {
    store = MemoryAiSettingsStore();
    secrets = MemorySecretStore();
  });

  SettingsController newController() =>
      SettingsController(store: store, secrets: secrets);

  test('新增 / 编辑 / 删除配置，并持久化 active 与 Key', () async {
    final controller = newController();
    await controller.init();
    expect(controller.profiles, isEmpty);
    expect(controller.activeProfile, isNull);

    await controller.saveProfile(_profile('p1'), apiKey: 'sk-123');
    expect(controller.profiles.single.id, 'p1');
    expect(await controller.apiKeyOf('p1'), 'sk-123');
    expect(await controller.hasApiKey('p1'), isTrue);

    await controller.setActiveProfile('p1');
    expect(controller.activeProfile?.id, 'p1');
    expect(controller.profiles.single.isActive, isTrue);

    // 编辑：改名字，不传 apiKey 时密钥保持不变。
    await controller.saveProfile(
      controller.profiles.single.copyWith(name: '重命名'),
      apiKey: null,
    );
    expect(controller.profiles.single.name, '重命名');
    expect(await controller.apiKeyOf('p1'), 'sk-123');

    await controller.deleteProfile('p1');
    expect(controller.profiles, isEmpty);
    expect(controller.activeProfile, isNull);
    expect(await controller.apiKeyOf('p1'), isNull);
  });

  test('active 与开关在重新初始化后仍然保留', () async {
    final controller = newController();
    await controller.init();
    await controller.saveProfile(_profile('p1'));
    await controller.saveProfile(_profile('p2'));
    await controller.setActiveProfile('p2');
    await controller.setOcrUseRemote(true);
    await controller.setAiSolveEnabled(false);

    final reloaded = newController();
    await reloaded.init();
    expect(reloaded.activeProfile?.id, 'p2');
    expect(reloaded.ocrUseRemote, isTrue);
    expect(reloaded.aiSolveEnabled, isFalse);
    expect(reloaded.profiles.where((p) => p.isActive).single.id, 'p2');
  });

  test('清空密钥后 hasApiKey 为 false', () async {
    final controller = newController();
    await controller.init();
    await controller.saveProfile(_profile('p1'), apiKey: 'sk-123');
    expect(await controller.hasApiKey('p1'), isTrue);

    await controller.saveProfile(_profile('p1'), apiKey: '   ');
    expect(await controller.hasApiKey('p1'), isFalse);
  });
}
