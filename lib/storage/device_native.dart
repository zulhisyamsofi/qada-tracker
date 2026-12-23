import 'package:flutter/services.dart';

// Kept outside the journal and left out of Android's automatic backup, so a new
// phone never claims an export that this installation did not make.
const _channel = MethodChannel('qada_tracker/backup_status');

Future<String?> readBackupStatus() => _channel.invokeMethod<String>('read');

Future<void> writeBackupStatus(String value) =>
    _channel.invokeMethod<void>('write', value);

/// Null means the platform does not evict app storage.
Future<bool?> keepBrowserStorage() async => null;
