import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/paper.dart';
import '../models/wrong_question.dart';
import 'paper_repository.dart';
import 'question_mapper.dart';
import 'wrong_question_repository.dart';

/// SQLite 实现：v2 拆表结构化存储。
///
/// - `questions` 主表 + `ocr_revisions` / `solutions` / `notes` / `question_tags` 子表；
/// - 标签次数 = `question_tags.weight` 之和；
/// - v1（单表 JSON）在 `onUpgrade` 中自动迁移，sqflite 已把升级包在单事务里，抛错回滚保持 v1。
class SqfliteRepository
    implements
        WrongQuestionRepository,
        TagStatsRepository,
        PaperRepository,
        ExportRepository {
  SqfliteRepository(this._db);

  final Database _db;

  static const _tQuestions = 'questions';
  static const _tOcr = 'ocr_revisions';
  static const _tSolutions = 'solutions';
  static const _tNotes = 'notes';
  static const _tTags = 'question_tags';
  static const _tPapers = 'papers';
  static const _tPaperItems = 'paper_items';
  static const _tAiProfiles = 'ai_profiles';
  static const _tSettings = 'app_settings';

  /// v1 遗留单表。
  static const _legacyTable = 'wrong_questions';

  static const int schemaVersion = 2;

  static Future<Database> open(
    String path, {
    List<WrongQuestion> seed = const [],
  }) {
    return openDatabase(
      path,
      version: schemaVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await _createSchema(db);
        final batch = db.batch();
        for (final q in seed) {
          _stageStructure(batch, QuestionMapper.encode(q));
        }
        await batch.commit(noResult: true);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _migrateV1toV2(db);
        }
      },
    );
  }

  // ---------- 建表 ----------

  static Future<void> _createSchema(Database db) async {
    const statements = <String>[
      '''
      CREATE TABLE IF NOT EXISTS $_tQuestions (
        id TEXT PRIMARY KEY,
        problem_text TEXT NOT NULL,
        correct_answer TEXT NOT NULL DEFAULT '',
        problem_image TEXT,
        working_image TEXT,
        raw_problem_ocr TEXT NOT NULL DEFAULT '',
        raw_working_ocr TEXT NOT NULL DEFAULT '',
        mastery TEXT NOT NULL DEFAULT 'unmastered',
        mistake_count INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
      ''',
      'CREATE INDEX IF NOT EXISTS idx_questions_created ON $_tQuestions(created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_questions_mastery ON $_tQuestions(mastery)',
      'CREATE INDEX IF NOT EXISTS idx_questions_mistake ON $_tQuestions(mistake_count DESC)',
      '''
      CREATE TABLE IF NOT EXISTS $_tOcr (
        id TEXT PRIMARY KEY,
        question_id TEXT NOT NULL REFERENCES $_tQuestions(id) ON DELETE CASCADE,
        target TEXT NOT NULL,
        text TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL DEFAULT 'ocr',
        engine TEXT,
        elapsed_ms INTEGER,
        created_at TEXT NOT NULL
      )
      ''',
      'CREATE INDEX IF NOT EXISTS idx_ocr_q ON $_tOcr(question_id, target, created_at)',
      '''
      CREATE TABLE IF NOT EXISTS $_tSolutions (
        id TEXT PRIMARY KEY,
        question_id TEXT NOT NULL REFERENCES $_tQuestions(id) ON DELETE CASCADE,
        title TEXT NOT NULL DEFAULT '',
        content TEXT NOT NULL DEFAULT '',
        order_index INTEGER NOT NULL DEFAULT 0
      )
      ''',
      'CREATE INDEX IF NOT EXISTS idx_sol_q ON $_tSolutions(question_id, order_index)',
      '''
      CREATE TABLE IF NOT EXISTS $_tNotes (
        id TEXT PRIMARY KEY,
        question_id TEXT NOT NULL REFERENCES $_tQuestions(id) ON DELETE CASCADE,
        kind TEXT NOT NULL DEFAULT 'text',
        text TEXT,
        path TEXT,
        duration_ms INTEGER,
        created_at TEXT NOT NULL
      )
      ''',
      'CREATE INDEX IF NOT EXISTS idx_note_q ON $_tNotes(question_id, created_at)',
      '''
      CREATE TABLE IF NOT EXISTS $_tTags (
        question_id TEXT NOT NULL REFERENCES $_tQuestions(id) ON DELETE CASCADE,
        tag_name TEXT NOT NULL,
        kind TEXT NOT NULL,
        weight INTEGER NOT NULL DEFAULT 1,
        PRIMARY KEY (question_id, tag_name, kind)
      )
      ''',
      'CREATE INDEX IF NOT EXISTS idx_qtag_name ON $_tTags(tag_name, kind)',
      '''
      CREATE TABLE IF NOT EXISTS $_tPapers (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        source TEXT NOT NULL DEFAULT 'history',
        type_tag TEXT,
        created_at TEXT NOT NULL,
        meta TEXT
      )
      ''',
      '''
      CREATE TABLE IF NOT EXISTS $_tPaperItems (
        id TEXT PRIMARY KEY,
        paper_id TEXT NOT NULL REFERENCES $_tPapers(id) ON DELETE CASCADE,
        question_id TEXT REFERENCES $_tQuestions(id) ON DELETE SET NULL,
        order_index INTEGER NOT NULL DEFAULT 0,
        problem_text TEXT NOT NULL,
        correct_answer TEXT NOT NULL DEFAULT '',
        solutions_json TEXT NOT NULL DEFAULT '[]',
        type_tags_json TEXT NOT NULL DEFAULT '[]'
      )
      ''',
      'CREATE INDEX IF NOT EXISTS idx_paper_items ON $_tPaperItems(paper_id, order_index)',
      '''
      CREATE TABLE IF NOT EXISTS $_tAiProfiles (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        provider_id TEXT NOT NULL DEFAULT 'custom',
        base_url TEXT NOT NULL,
        model TEXT NOT NULL,
        vision_model TEXT,
        is_active INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
      ''',
      '''
      CREATE TABLE IF NOT EXISTS $_tSettings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
      ''',
    ];
    for (final sql in statements) {
      await db.execute(sql);
    }
  }

  // ---------- v1 → v2 迁移 ----------

  static Future<void> _migrateV1toV2(Database db) async {
    await _createSchema(db);
    final rows = await db.query(_legacyTable, columns: ['id', 'payload']);
    final batch = db.batch();
    for (final row in rows) {
      final raw = row['payload'] as String?;
      if (raw == null || raw.isEmpty) continue;
      final payload = jsonDecode(raw) as Map<String, dynamic>;
      _stageStructure(batch, LegacyConversion.toStructured(payload));
    }
    await batch.commit(noResult: true);
    await db.execute('DROP TABLE IF EXISTS $_legacyTable');
  }

  /// 把结构化行集合排入批次（主表 + 四张子表）。
  static void _stageStructure(Batch batch, StructuredQuestion s) {
    batch.insert(
      _tQuestions,
      s.question,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    for (final row in s.ocrRevisions) {
      batch.insert(_tOcr, row, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    for (final row in s.solutions) {
      batch.insert(
        _tSolutions,
        row,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    for (final row in s.notes) {
      batch.insert(_tNotes, row, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    for (final row in s.tags) {
      batch.insert(_tTags, row, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  static void _deleteChildren(Batch batch, String questionId) {
    for (final table in [_tOcr, _tSolutions, _tNotes, _tTags]) {
      batch.delete(table, where: 'question_id = ?', whereArgs: [questionId]);
    }
  }

  // ---------- WrongQuestionRepository ----------

  @override
  Future<List<WrongQuestion>> getAll() async {
    final questions = await _db.query(_tQuestions, orderBy: 'created_at DESC');
    if (questions.isEmpty) return const [];
    return _assemble(
      questions,
      await _db.query(_tOcr, orderBy: 'created_at ASC'),
      await _db.query(_tSolutions, orderBy: 'order_index ASC'),
      await _db.query(_tNotes, orderBy: 'created_at ASC'),
      await _db.query(_tTags),
    );
  }

  @override
  Future<WrongQuestion?> getById(String id) async {
    final questions = await _db.query(
      _tQuestions,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (questions.isEmpty) return null;
    final list = _assemble(
      questions,
      await _db.query(
        _tOcr,
        where: 'question_id = ?',
        whereArgs: [id],
        orderBy: 'created_at ASC',
      ),
      await _db.query(
        _tSolutions,
        where: 'question_id = ?',
        whereArgs: [id],
        orderBy: 'order_index ASC',
      ),
      await _db.query(
        _tNotes,
        where: 'question_id = ?',
        whereArgs: [id],
        orderBy: 'created_at ASC',
      ),
      await _db.query(_tTags, where: 'question_id = ?', whereArgs: [id]),
    );
    return list.isEmpty ? null : list.first;
  }

  @override
  Future<void> add(WrongQuestion question) async {
    final batch = _db.batch();
    _stageStructure(batch, QuestionMapper.encode(question));
    await batch.commit(noResult: true);
  }

  @override
  Future<void> update(WrongQuestion question) async {
    final batch = _db.batch();
    _deleteChildren(batch, question.id);
    _stageStructure(batch, QuestionMapper.encode(question));
    await batch.commit(noResult: true);
  }

  @override
  Future<void> delete(String id) async {
    final batch = _db.batch();
    _deleteChildren(batch, id);
    batch.delete(_tQuestions, where: 'id = ?', whereArgs: [id]);
    await batch.commit(noResult: true);
  }

  /// 按 `question_id` 把子表行分组后重组。
  static List<WrongQuestion> _assemble(
    List<Map<String, Object?>> questions,
    List<Map<String, Object?>> ocr,
    List<Map<String, Object?>> solutions,
    List<Map<String, Object?>> notes,
    List<Map<String, Object?>> tags,
  ) {
    final ocrBy = _group(ocr);
    final solBy = _group(solutions);
    final noteBy = _group(notes);
    final tagBy = _group(tags);
    return [
      for (final q in questions)
        QuestionMapper.assemble(
          questionRow: q,
          ocrRows: ocrBy[q['id']] ?? const [],
          solutionRows: solBy[q['id']] ?? const [],
          noteRows: noteBy[q['id']] ?? const [],
          tagRows: tagBy[q['id']] ?? const [],
        ),
    ];
  }

  static Map<Object?, List<Map<String, Object?>>> _group(
    List<Map<String, Object?>> rows,
  ) {
    final map = <Object?, List<Map<String, Object?>>>{};
    for (final row in rows) {
      map.putIfAbsent(row['question_id'], () => []).add(row);
    }
    return map;
  }

  // ---------- TagStatsRepository ----------

  @override
  Future<Map<String, int>> tagCounts(String kind) async {
    final rows = await _db.rawQuery(
      'SELECT tag_name, SUM(weight) AS c FROM $_tTags '
      'WHERE kind = ? GROUP BY tag_name',
      [kind],
    );
    return {
      for (final r in rows)
        (r['tag_name'] as String? ?? ''): _asInt(r['c']),
    }..removeWhere((key, _) => key.isEmpty);
  }

  // ---------- PaperRepository ----------

  @override
  Future<List<Paper>> getPapers() async {
    final papers = await _db.query(_tPapers, orderBy: 'created_at DESC');
    if (papers.isEmpty) return const [];
    final items = await _db.query(_tPaperItems, orderBy: 'order_index ASC');
    final byPaper = <Object?, List<Map<String, Object?>>>{};
    for (final item in items) {
      byPaper.putIfAbsent(item['paper_id'], () => []).add(item);
    }
    return [
      for (final p in papers)
        _paperFromRows(p, byPaper[p['id']] ?? const []),
    ];
  }

  @override
  Future<Paper?> getPaper(String id) async {
    final papers = await _db.query(
      _tPapers,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (papers.isEmpty) return null;
    final items = await _db.query(
      _tPaperItems,
      where: 'paper_id = ?',
      whereArgs: [id],
      orderBy: 'order_index ASC',
    );
    return _paperFromRows(papers.first, items);
  }

  @override
  Future<void> savePaper(Paper paper) async {
    final batch = _db.batch();
    batch.delete(_tPaperItems, where: 'paper_id = ?', whereArgs: [paper.id]);
    batch.delete(_tPapers, where: 'id = ?', whereArgs: [paper.id]);
    batch.insert(_tPapers, {
      'id': paper.id,
      'title': paper.title,
      'source': paper.source.name,
      'type_tag': paper.typeTag,
      'created_at': paper.createdAt.toIso8601String(),
      'meta': paper.meta == null ? null : jsonEncode(paper.meta),
    });
    for (var i = 0; i < paper.items.length; i++) {
      final item = paper.items[i];
      batch.insert(_tPaperItems, {
        'id': item.id,
        'paper_id': paper.id,
        'question_id': item.questionId,
        'order_index': item.orderIndex == 0 ? i : item.orderIndex,
        'problem_text': item.problemText,
        'correct_answer': item.correctAnswer,
        'solutions_json': jsonEncode(item.solutions.map((e) => e.toJson()).toList()),
        'type_tags_json': jsonEncode(item.typeTags),
      });
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<void> deletePaper(String id) async {
    final batch = _db.batch();
    batch.delete(_tPaperItems, where: 'paper_id = ?', whereArgs: [id]);
    batch.delete(_tPapers, where: 'id = ?', whereArgs: [id]);
    await batch.commit(noResult: true);
  }

  static Paper _paperFromRows(
    Map<String, Object?> row,
    List<Map<String, Object?>> items,
  ) {
    final meta = row['meta'] as String?;
    return Paper(
      id: row['id'] as String? ?? '',
      title: row['title'] as String? ?? '',
      source: PaperSource.fromName(row['source'] as String?),
      typeTag: row['type_tag'] as String?,
      createdAt: _parseDate(row['created_at']),
      meta: meta == null || meta.isEmpty
          ? null
          : jsonDecode(meta) as Map<String, dynamic>,
      items: [
        for (final it in items)
          PaperItem(
            id: it['id'] as String? ?? '',
            questionId: it['question_id'] as String?,
            orderIndex: _asInt(it['order_index']),
            problemText: it['problem_text'] as String? ?? '',
            correctAnswer: it['correct_answer'] as String? ?? '',
            solutions: (jsonDecode(it['solutions_json'] as String? ?? '[]')
                    as List<dynamic>)
                .whereType<Map<String, dynamic>>()
                .map(Solution.fromJson)
                .toList(),
            typeTags: (jsonDecode(it['type_tags_json'] as String? ?? '[]')
                    as List<dynamic>)
                .whereType<String>()
                .toList(),
          ),
      ],
    );
  }

  // ---------- ExportRepository ----------

  @override
  Future<Map<String, dynamic>> exportBundle() async {
    final questions = await getAll();
    final papers = await getPapers();
    final typeCounts = await tagCounts('type');
    final errorCounts = await tagCounts('error');

    // 直接读主表的 mistake_count，保证导出与存储一致。
    final countRows = await _db.query(_tQuestions, columns: ['id', 'mistake_count']);
    final mistakeById = {
      for (final r in countRows)
        (r['id'] as String? ?? ''): _asInt(r['mistake_count']),
    };

    final mastery = <String, int>{};
    var totalMistakes = 0;
    for (final q in questions) {
      mastery[q.mastery.name] = (mastery[q.mastery.name] ?? 0) + 1;
      totalMistakes += mistakeById[q.id] ?? 0;
    }

    return {
      'schema': 'cuotixing.export',
      'schemaVersion': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'app': {'name': '错题星', 'version': '0.1.0', 'dbVersion': schemaVersion},
      'totals': {
        'questions': questions.length,
        'mistakes': totalMistakes,
        'mastery': mastery,
      },
      'tags': [
        for (final e in typeCounts.entries)
          {'name': e.key, 'kind': 'type', 'count': e.value},
        for (final e in errorCounts.entries)
          {'name': e.key, 'kind': 'error', 'count': e.value},
      ],
      'papers': papers.map((e) => e.toJson()).toList(),
      'questions': [
        for (final q in questions)
          {
            ...q.toJson(),
            'mistakeCount': mistakeById[q.id] ?? 0,
            'problemImage': _relativeMediaPath(q.problemImage),
            'workingImage': _relativeMediaPath(q.workingImage),
            'notes': [
              for (final n in q.notes)
                {
                  ...n.toJson(),
                  'path': _relativeMediaPath(n.path),
                },
            ],
          },
      ],
    };
  }

  /// 把 `<docs>/media/images/x.jpg` 归一为 `media/images/x.jpg`，便于跨平台迁移。
  static String? _relativeMediaPath(String? path) {
    if (path == null || path.isEmpty || path.startsWith('asset:')) return path;
    final normalized = path.replaceAll('\\', '/');
    final index = normalized.lastIndexOf('/media/');
    if (index >= 0) return normalized.substring(index + 1);
    return path;
  }

  static int _asInt(Object? value) =>
      value is int ? value : int.tryParse('${value ?? ''}') ?? 0;

  static DateTime _parseDate(Object? value) =>
      DateTime.tryParse('${value ?? ''}') ?? DateTime.now();
}
