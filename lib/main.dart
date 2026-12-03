import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'data/ai_settings_store.dart';
import 'data/demo_data.dart';
import 'data/memory_repository.dart';
import 'data/secret_store.dart';
import 'data/sqflite_repository.dart';
import 'data/wrong_question_repository.dart';
import 'services/ai/ai_service.dart';
import 'services/media_store.dart';
import 'services/ocr_service.dart';
import 'services/routing_ocr_service.dart';
import 'state/app_state.dart';
import 'state/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFFF6F2EA),
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  final docs = await getApplicationDocumentsDirectory();
  final media = await MediaStore.create();

  final dbPath = p.join(docs.path, 'cuotixing.db');
  await _backupBeforeUpgrade(dbPath);

  WrongQuestionRepository repository;
  Database? db;
  String? startupError;
  try {
    db = await SqfliteRepository.open(dbPath, seed: DemoData.build());
    repository = SqfliteRepository(db);
  } catch (e, st) {
    // 不再静默降级到演示数据：明确提示用户，本次运行使用临时存储。
    debugPrint('SQLite 初始化失败：$e\n$st');
    repository = InMemoryRepository();
    startupError = '本地数据库打开失败，本次运行使用临时存储，新数据不会保存。\n$e';
  }

  // AI 设置：库可用时持久化，否则退化为内存（临时模式）。
  final AiSettingsStore aiStore =
      db == null ? MemoryAiSettingsStore() : SqfliteAiSettingsStore(db);
  final settings = SettingsController(
    store: aiStore,
    secrets: SecureSecretStore(),
  );
  await settings.init();

  final aiService = AiService();
  final ocr = RoutingOcrService.fromSettings(
    settings: settings,
    local: MlKitOcrService(),
    ai: aiService,
  );

  final state = AppState(
    repository: repository,
    ocr: ocr,
    media: media,
    startupError: startupError,
  );
  await state.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: state),
        ChangeNotifierProvider<SettingsController>.value(value: settings),
      ],
      child: const CuotiApp(),
    ),
  );
}

/// 打开数据库前做一次性备份，降低 v1 → v2 升级失败导致的数据丢失风险。
/// 仅当库文件存在且尚未备份时创建 `<db>.bak-v1`；失败只记录日志，不阻断启动。
Future<void> _backupBeforeUpgrade(String dbPath) async {
  try {
    final db = File(dbPath);
    if (!await db.exists()) return;
    final backup = File('$dbPath.bak-v1');
    if (await backup.exists()) return;
    await db.copy(backup.path);
  } catch (e) {
    debugPrint('备份旧数据库失败（已忽略）：$e');
  }
}
