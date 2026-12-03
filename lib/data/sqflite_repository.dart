import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/wrong_question.dart';
import 'wrong_question_repository.dart';

/// SQLite 实现：单表 + JSON 载荷，结构简单、迁移方便。
class SqfliteRepository implements WrongQuestionRepository {
  SqfliteRepository(this._db);

  final Database _db;

  static const _table = 'wrong_questions';

  static Future<Database> open(String path, {List<WrongQuestion> seed = const []}) {
    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_table (
            id TEXT PRIMARY KEY,
            problem_text TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            payload TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_wq_created ON $_table(created_at DESC)',
        );
        final batch = db.batch();
        for (final q in seed) {
          batch.insert(_table, _toRow(q));
        }
        await batch.commit(noResult: true);
      },
    );
  }

  static Map<String, Object?> _toRow(WrongQuestion q) => {
        'id': q.id,
        'problem_text': q.problemText,
        'created_at': q.createdAt.toIso8601String(),
        'updated_at': q.updatedAt.toIso8601String(),
        'payload': _encode(q),
      };

  static String _encode(WrongQuestion q) => jsonEncode(q.toJson());

  @override
  Future<List<WrongQuestion>> getAll() async {
    final rows = await _db.query(_table, orderBy: 'created_at DESC');
    return rows.map(_fromRow).toList();
  }

  @override
  Future<WrongQuestion?> getById(String id) async {
    final rows = await _db.query(_table, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  @override
  Future<void> add(WrongQuestion question) async {
    await _db.insert(
      _table,
      _toRow(question),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> update(WrongQuestion question) async {
    await _db.update(
      _table,
      _toRow(question),
      where: 'id = ?',
      whereArgs: [question.id],
    );
  }

  @override
  Future<void> delete(String id) async {
    await _db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  WrongQuestion _fromRow(Map<String, Object?> row) {
    final payload = row['payload'] as String;
    return WrongQuestion.fromJson(
      jsonDecode(payload) as Map<String, dynamic>,
    );
  }
}
