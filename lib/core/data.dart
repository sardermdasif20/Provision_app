import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Record = Map<String, String>;

String today() => isoDay(DateTime.now());
String isoDay(DateTime day) => day.toIso8601String().substring(0, 10);

String dayOffset(int days) {
  final now = DateTime.now();
  return isoDay(DateTime(now.year, now.month, now.day + days));
}

int _lastId = 0;

String recordId() {
  final now = DateTime.now().microsecondsSinceEpoch;
  _lastId = now > _lastId ? now : _lastId + 1;
  return _lastId.toString();
}

String s(Record record, String field) => record[field] ?? '';

double n(Record record, String field) {
  final value = double.tryParse(s(record, field));
  return value == null || !value.isFinite ? 0 : value;
}

double sum(Iterable<Record> records, String field) =>
    records.fold(0, (total, record) => total + n(record, field));

class LocalData extends ChangeNotifier {
  LocalData(
    this.key,
    this.seed, {
    SharedPreferencesAsync? preferences,
    this.encode,
    this.decode,
    this.readSnapshot,
    this.writeSnapshot,
  }) : preferences = preferences ?? SharedPreferencesAsync();

  final String key;
  final Map<String, List<Record>> Function() seed;
  final SharedPreferencesAsync preferences;
  final Future<String> Function(String)? encode, decode;
  final Future<String?> Function()? readSnapshot;
  final Future<void> Function(String)? writeSnapshot;

  Map<String, List<Record>> _tables = {};
  Future<void> _operations = Future.value();
  bool _disposed = false;

  List<Record> rows(String table) => _tables[table] ?? const <Record>[];

  String setting(String name, [String fallback = '']) =>
      _tables['settings']?.firstOrNull?[name] ?? fallback;

  Future<void> load() => _enqueue(() async {
    final raw = readSnapshot == null
        ? await preferences.getString(key)
        : await readSnapshot!();
    if (raw == null) {
      _publish(seed());
      return;
    }
    final snapshot = jsonDecode(decode == null ? raw : await decode!(raw));
    if (snapshot is! Map<String, dynamic> || snapshot['version'] != 1) {
      throw const FormatException('Unknown data version.');
    }
    final tables = snapshot['tables'];
    if (tables is! Map<String, dynamic>) {
      throw const FormatException('The local data is missing its tables.');
    }
    final restored = <String, List<Record>>{};
    for (final table in tables.entries) {
      final entries = table.value;
      if (entries is! List) {
        throw const FormatException('A local table could not be read.');
      }
      restored[table.key] = [
        for (final entry in entries) _readRecord(entry),
      ];
    }
    _publish(restored);
  });

  Record _readRecord(Object? value) {
    if (value is! Map ||
        value.entries.any((e) => e.key is! String || e.value is! String)) {
      throw const FormatException('A local record could not be read.');
    }
    return Map<String, String>.from(value);
  }

  void _publish(Map<String, List<Record>> tables) {
    _tables = tables.map(
      (table, rows) => MapEntry(
        table,
        identical(rows, _tables[table])
            ? rows
            : List<Record>.unmodifiable(
                rows.map(Map<String, String>.unmodifiable),
              ),
      ),
    );
    if (!_disposed) notifyListeners();
  }

  Future<void> _enqueue(Future<void> Function() task) {
    final operation = _operations.then((_) => task());
    _operations = operation.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return operation;
  }

  Future<void> _change(void Function(Map<String, List<Record>>) apply) =>
      _enqueue(() async {
        final next = Map<String, List<Record>>.of(_tables);
        apply(next);
        final raw = jsonEncode({'version': 1, 'tables': next});
        final payload = encode == null ? raw : await encode!(raw);
        if (writeSnapshot == null) {
          await preferences.setString(key, payload);
        } else {
          await writeSnapshot!(payload);
        }
        _publish(next);
      });

  Future<void> put(
    String table,
    Record record, {
    void Function(List<Record>)? validate,
  }) => _putAll(table, [record], validate);

  Future<void> putAll(String table, List<Record> records) =>
      _putAll(table, records, null);

  Future<void> _putAll(
    String table,
    List<Record> records,
    void Function(List<Record>)? validate,
  ) {
    final incoming = [for (final record in records) Map.of(record)];
    return _change((next) {
      validate?.call(rows(table));
      final indexed = <String, Record>{};
      final existing = next[table] ?? const <Record>[];
      for (final row in [...existing, ...incoming]) {
        final id = row['id'] ?? recordId();
        indexed[id] = {...row, 'id': id};
      }
      next[table] = indexed.values.toList();
    });
  }

  Future<void> remove(String table, String id) => _change((next) {
    next[table] = [...?next[table]?.where((row) => row['id'] != id)];
  });

  Future<void> set(String name, String value) => setAll({name: value});

  Future<void> setAll(Record settings) {
    final changes = Map.of(settings);
    return _change((next) {
      next['settings'] = [
        {...?next['settings']?.firstOrNull, ...changes},
      ];
    });
  }

  String export(String table) =>
      const JsonEncoder.withIndent('  ').convert(rows(table));

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
