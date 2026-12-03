import 'dart:io';

import 'package:cuotixing/data/memory_repository.dart';
import 'package:cuotixing/models/wrong_question.dart';
import 'package:cuotixing/services/media_store.dart';
import 'package:cuotixing/services/ocr_service.dart';
import 'package:cuotixing/state/app_state.dart';
import 'package:cuotixing/ui/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeOcr implements OcrService {
  @override
  Future<OcrOutcome> recognize(String imagePath) async => const OcrOutcome(
        text: '',
        engine: 'fake',
        elapsedMs: 0,
      );

  @override
  Future<void> dispose() async {}
}

WrongQuestion _question(
  String id,
  String text, {
  List<String> types = const [],
  List<String> errors = const [],
  Mastery mastery = Mastery.unmastered,
}) {
  return WrongQuestion(
    id: id,
    problemText: text,
    typeTags: types,
    errorTags: errors,
    mastery: mastery,
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );
}

AppState _state(MediaStore media, [List<WrongQuestion> seed = const []]) {
  return AppState(
    repository: InMemoryRepository(seed),
    ocr: _FakeOcr(),
    media: media,
  );
}

void main() {
  late MediaStore media;

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('cuotixing_test_');
    media = MediaStore(dir);
  });

  group('AppState', () {
    test('按题型 / 错因 / 关键词筛选，并支持清空', () async {
      final state = _state(media, [
        _question('1', '解分式方程 1/(x-2)+3=0', types: ['分式'], errors: ['忽略检验']),
        _question('2', '解方程 x²-5x+6=0', types: ['方程与不等式'], errors: ['计算失误']),
      ]);
      await state.init();
      expect(state.visibleQuestions.length, 2);

      state.toggleType('分式');
      expect(state.visibleQuestions.length, 1);
      expect(state.visibleQuestions.first.id, '1');

      state.clearFilters();
      state.toggleError('计算失误');
      expect(state.visibleQuestions.single.id, '2');

      state.clearFilters();
      state.setQuery('分式');
      expect(state.visibleQuestions.single.id, '1');
      expect(state.hasActiveFilter, isTrue);

      state.clearFilters();
      expect(state.visibleQuestions.length, 2);
      expect(state.hasActiveFilter, isFalse);
    });

    test('新增 / 更新 / 删除错题会同步仓库与内存列表', () async {
      final state = _state(media);
      await state.init();

      final q = _question('a', '解方程 x+1=2');
      await state.addQuestion(q);
      expect(state.questions.single.id, 'a');

      await state.setMastery(q, Mastery.mastered);
      expect(state.findById('a')!.mastery, Mastery.mastered);
      expect((await state.repository.getById('a'))!.mastery, Mastery.mastered);

      await state.star(state.findById('a')!);
      await state.star(state.findById('a')!);
      expect(state.findById('a')!.mistakeCount, 2);
      expect(state.findById('a')!.starred, isTrue);

      await state.unstar(state.findById('a')!);
      expect(state.findById('a')!.mistakeCount, 1);

      await state.deleteQuestion('a');
      expect(state.questions, isEmpty);
      expect(await state.repository.getById('a'), isNull);
    });

    test('统计本周新增、待复习与已掌握', () async {
      final state = _state(media, [
        _question('1', 'a', mastery: Mastery.mastered),
        _question('2', 'b', mastery: Mastery.reviewing),
        _question('3', 'c'),
      ]);
      await state.init();
      expect(state.totalCount, 3);
      expect(state.thisWeekCount, 3);
      expect(state.reviewCount, 2);
      expect(state.masteredCount, 1);
    });
  });

  testWidgets('首页可渲染品牌、统计与示例错题', (tester) async {
    final state = _state(media, [
      _question(
        'demo',
        '解方程：x² − 5x + 6 = 0',
        types: ['方程与不等式'],
        errors: ['思路错误'],
      ),
    ]);
    await state.init();

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('错题星'), findsOneWidget);
    expect(find.text('扫错题'), findsOneWidget);
    expect(find.textContaining('x² − 5x + 6'), findsOneWidget);
    expect(find.text('方程与不等式 1'), findsOneWidget);
  });
}
