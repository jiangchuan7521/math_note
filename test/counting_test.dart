import 'dart:io';

import 'package:cuotixing/data/memory_repository.dart';
import 'package:cuotixing/models/wrong_question.dart';
import 'package:cuotixing/services/media_store.dart';
import 'package:cuotixing/services/ocr_service.dart';
import 'package:cuotixing/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeOcr implements OcrService {
  @override
  Future<OcrOutcome> recognize(String imagePath) async =>
      const OcrOutcome(text: '', engine: 'fake', elapsedMs: 0);

  @override
  Future<void> dispose() async {}
}

WrongQuestion _q(
  String id, {
  List<String> types = const [],
  List<String> errors = const [],
  int mistakeCount = 0,
  Mastery mastery = Mastery.unmastered,
}) =>
    WrongQuestion(
      id: id,
      problemText: id,
      typeTags: types,
      errorTags: errors,
      mistakeCount: mistakeCount,
      mastery: mastery,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

void main() {
  late MediaStore media;

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('cuotixing_count_');
    media = MediaStore(dir);
  });

  AppState stateWith(List<WrongQuestion> seed) => AppState(
        repository: InMemoryRepository(seed),
        ocr: _FakeOcr(),
        media: media,
      );

  test('标签次数随新增 / 修改 / 删除刷新（聚合路径）', () async {
    final state = stateWith([]);
    await state.init();
    expect(state.typeCounts, isEmpty);
    expect(state.errorCounts, isEmpty);

    await state.addQuestion(_q('1', types: ['分式'], errors: ['忽略检验']));
    await state.addQuestion(
      _q('2', types: ['分式', '方程与不等式'], errors: ['忽略检验']),
    );
    expect(state.typeCounts, {'分式': 2, '方程与不等式': 1});
    expect(state.errorCounts, {'忽略检验': 2});

    await state.updateQuestion(
      state.findById('1')!.copyWith(typeTags: ['圆'], errorTags: ['计算失误']),
    );
    expect(state.typeCounts, {'圆': 1, '分式': 1, '方程与不等式': 1});
    expect(state.errorCounts, {'忽略检验': 1, '计算失误': 1});

    await state.deleteQuestion('2');
    expect(state.typeCounts, {'圆': 1});
    expect(state.errorCounts, {'计算失误': 1});
  });

  test('「又错一次」累加错误次数，撤销递减且不为负', () async {
    final state = stateWith([_q('a')]);
    await state.init();
    expect(state.findById('a')!.starred, isFalse);

    await state.star(state.findById('a')!);
    await state.star(state.findById('a')!);
    expect(state.findById('a')!.mistakeCount, 2);
    expect(state.findById('a')!.starred, isTrue);
    expect((await state.repository.getById('a'))!.mistakeCount, 2);

    await state.unstar(state.findById('a')!);
    expect(state.findById('a')!.mistakeCount, 1);

    await state.unstar(state.findById('a')!);
    await state.unstar(state.findById('a')!);
    expect(state.findById('a')!.mistakeCount, 0);
    expect(state.findById('a')!.starred, isFalse);
  });

  test('buildStats 汇总题目数、错误次数与掌握度', () async {
    final state = stateWith([
      _q('1', types: ['分式'], mastery: Mastery.mastered),
      _q('2', types: ['分式'], mistakeCount: 3),
    ]);
    await state.init();
    final stats = await state.buildStats();
    expect(stats.totalQuestions, 2);
    expect(stats.totalMistakes, 3);
    expect(stats.starredQuestions, 1);
    expect(stats.masteryCounts[Mastery.mastered], 1);
    expect(stats.typeCounts['分式'], 2);
    expect(stats.toJson()['totalMistakes'], 3);
  });
}
