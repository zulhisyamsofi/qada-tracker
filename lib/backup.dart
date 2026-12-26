import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Platform boundary, injectable so cancellation and restore prompts can be tested.
abstract interface class BackupFiles {
  Future<String?> read();
  Future<bool> write(String filename, String contents);
}

const maxBackupBytes = 10 * 1024 * 1024;

/// Reads a chosen backup without ever holding more than [maxBackupBytes].
Future<String> readBackup(int size, Stream<List<int>>? content) async {
  const unreadable = FormatException(
    'Choose a readable backup smaller than 10 MB.',
  );
  if (size > maxBackupBytes || content == null) throw unreadable;
  final bytes = BytesBuilder(copy: false);
  await for (final part in content) {
    bytes.add(part);
    // The reported size comes from another app and may be wrong.
    if (bytes.length > maxBackupBytes) throw unreadable;
  }
  try {
    return utf8.decode(bytes.takeBytes());
  } on FormatException {
    throw unreadable;
  }
}

class DocumentBackupFiles implements BackupFiles {
  @override
  Future<String?> read() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: 'Choose prayer journal backup',
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: false,
        withReadStream: true,
      );
      if (result == null) return null;
      final file = result.files.single;
      return await readBackup(file.size, file.readStream);
    } finally {
      await _deletePickedCopy();
    }
  }

  /// Android's picker first copies the chosen file into the app's cache, where
  /// it would stay as an extra copy of the records.
  Future<void> _deletePickedCopy() async {
    if (kIsWeb) return;
    try {
      await FilePicker.platform.clearTemporaryFiles();
    } catch (_) {
      // The restore does not depend on this. The next one tries again.
    }
  }

  @override
  Future<bool> write(String filename, String contents) async {
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save prayer journal backup',
      fileName: filename,
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: Uint8List.fromList(utf8.encode(contents)),
    );
    // The web picker starts a browser download and has no local path to return.
    return kIsWeb || path != null;
  }
}

final backupFilesProvider = Provider<BackupFiles>(
  (ref) => DocumentBackupFiles(),
);
