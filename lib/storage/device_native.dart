import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

// Kept beside the journal but left out of Android's automatic backup, so a new
// phone never claims an export that this installation did not make.
Future<File> _file() async => File(
  path.join(
    (await getApplicationSupportDirectory()).path,
    'backup-status.json',
  ),
);

Future<String?> readBackupStatus() async {
  final file = await _file();
  return await file.exists() ? file.readAsString() : null;
}

Future<void> writeBackupStatus(String value) async =>
    (await _file()).writeAsString(value, flush: true);

/// Null means the platform does not evict app storage.
Future<bool?> keepBrowserStorage() async => null;
