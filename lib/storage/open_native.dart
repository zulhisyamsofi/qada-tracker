import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

Future<QueryExecutor> openExecutor({required bool demo}) async {
  final directory = await getApplicationSupportDirectory();
  return NativeDatabase.createInBackground(
    File(path.join(directory.path, demo ? 'demo.sqlite' : 'journal.sqlite')),
  );
}
