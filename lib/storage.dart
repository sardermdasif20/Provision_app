import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'core/data.dart';
import 'finance.dart';

const _workspaceKey = 'provision.v1';

LocalData provisionStorage() {
  final usesSqlite = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (!usesSqlite) return LocalData(_workspaceKey, provisionSeed);

  final database = _ProvisionDatabase();
  return LocalData(
    _workspaceKey,
    provisionSeed,
    readSnapshot: database.read,
    writeSnapshot: database.write,
  );
}

class _ProvisionDatabase {
  static const _table = 'workspace';
  static const _row = 'portfolio';
  Future<Database>? _opening;

  Future<Database> _connection() async {
    final opening = _opening ??= _open();
    try {
      return await opening;
    } catch (_) {
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    final path = '${await getDatabasesPath()}/provision.sqlite';
    return openDatabase(
      path,
      version: 1,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE workspace (name TEXT PRIMARY KEY, payload TEXT NOT NULL)',
      ),
    );
  }

  Future<String?> read() async {
    final db = await _connection();
    final rows = await db.query(
      _table,
      columns: ['payload'],
      where: 'name = ?',
      whereArgs: [_row],
      limit: 1,
    );
    return rows.firstOrNull?['payload'] as String?;
  }

  Future<void> write(String payload) async {
    final db = await _connection();
    await db.insert(
      _table,
      {'name': _row, 'payload': payload},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
