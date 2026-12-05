import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';

Future<QueryExecutor> openExecutor({required bool demo}) async {
  if (demo) return _openDemo();

  final result = await WasmDatabase.open(
    databaseName: 'qada-tracker-personal',
    sqlite3Uri: Uri.base.resolve('sqlite3.wasm'),
    driftWorkerUri: Uri.base.resolve('drift_worker.dart.js'),
  );
  if (result.chosenImplementation == WasmStorageImplementation.inMemory) {
    await result.resolvedExecutor.executor.close();
    throw StateError('Allow browser storage and reload to open your journal.');
  }
  return result.resolvedExecutor;
}

Future<QueryExecutor> _openDemo() async {
  final sqlite = await WasmSqlite3.loadFromUrl(
    Uri.base.resolve('sqlite3.wasm'),
  );
  final files = await IndexedDbFileSystem.open(dbName: 'qada-portfolio-demo');
  sqlite.registerVirtualFileSystem(files, makeDefault: true);
  return WasmDatabase(sqlite3: sqlite, path: '/demo.sqlite', fileSystem: files);
}
