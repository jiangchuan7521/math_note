import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/demo_data.dart';
import 'data/memory_repository.dart';
import 'data/sqflite_repository.dart';
import 'data/wrong_question_repository.dart';
import 'services/media_store.dart';
import 'services/ocr_service.dart';
import 'state/app_state.dart';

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

  WrongQuestionRepository repository;
  try {
    final db = await SqfliteRepository.open(
      p.join(docs.path, 'cuotixing.db'),
      seed: DemoData.build(),
    );
    repository = SqfliteRepository(db);
  } catch (e) {
    // 数据库异常时降级到内存，保证 App 可启动、可演示。
    repository = InMemoryRepository(DemoData.build());
    debugPrint('SQLite 初始化失败，已降级到内存存储：$e');
  }

  final state = AppState(
    repository: repository,
    ocr: MlKitOcrService(),
    media: media,
  );
  await state.init();

  runApp(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: const CuotiApp(),
    ),
  );
}
