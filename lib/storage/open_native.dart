import 'package:drift/backends.dart';
import 'package:flutter/services.dart';

/// Android's own SQLite, shared with the home-screen widget and alarms. Do not
/// add a bundled SQLite: two copies in one process drop each other's file locks
/// (https://sqlite.org/howtocorrupt.html). JournalChannel.kt runs the SQL.
Future<QueryExecutor> openExecutor({bool demo = false}) async =>
    DelegatedDatabase(AndroidJournalDelegate(), isSequential: true);

class AndroidJournalDelegate extends DatabaseDelegate {
  static const channel = MethodChannel('qada_tracker/journal');
  int? _db;

  @override
  bool get isOpen => _db != null;
  @override
  late final DbVersionDelegate versionDelegate = _AndroidVersion(this);
  @override
  TransactionDelegate get transactionDelegate => const NoTransactionDelegate();

  @override
  Future<void> open(QueryExecutorUser db) async {
    _db = await channel.invokeMethod<int>('open');
  }

  @override
  Future<void> close() async {
    final db = _db;
    _db = null;
    if (db != null) await channel.invokeMethod<void>('close', {'db': db});
  }

  Map<String, Object?> _call(String sql, List<Object?> args) => {
    'db': _db,
    'sql': sql,
    'args': args,
  };

  @override
  Future<QueryResult> runSelect(String statement, List<Object?> args) async {
    final result = await channel.invokeMapMethod<String, Object?>(
      'select',
      _call(statement, args),
    );
    return QueryResult((result!['columns'] as List).cast<String>(), [
      for (final row in result['rows'] as List) (row as List).cast<Object?>(),
    ]);
  }

  @override
  Future<int> runUpdate(String statement, List<Object?> args) async =>
      (await channel.invokeMethod<int>('update', _call(statement, args)))!;

  @override
  Future<int> runInsert(String statement, List<Object?> args) async =>
      (await channel.invokeMethod<int>('insert', _call(statement, args)))!;

  @override
  Future<void> runCustom(String statement, List<Object?> args) =>
      channel.invokeMethod<void>('execute', _call(statement, args));
}

class _AndroidVersion extends DynamicVersionDelegate {
  _AndroidVersion(this.delegate);
  final AndroidJournalDelegate delegate;

  @override
  Future<int> get schemaVersion async =>
      (await delegate.runSelect('PRAGMA user_version', const [])).rows.single[0]
          as int;

  @override
  Future<void> setSchemaVersion(int version) =>
      delegate.runCustom('PRAGMA user_version = $version', const []);
}
