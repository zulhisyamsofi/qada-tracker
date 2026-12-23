import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'controller.dart';
import 'model.dart';
import 'storage/device_native.dart'
    if (dart.library.js_interop) 'storage/device_web.dart'
    as device;

/// When this installation last exported a backup, and when to ask again.
/// Stored outside the journal: restoring an older backup must not change it.
class BackupStatus {
  const BackupStatus({this.lastExport, this.remindAfter});
  final DateTime? lastExport;
  final DateTime? remindAfter;

  static const firstReminder = 14;
  static const nextReminder = 30;
  static const snooze = 14;

  /// Days are counted between calendar dates, ignoring the time of day.
  static int _days(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  bool due(Journal journal, DateTime now) {
    if (journal.records.isEmpty) return false;
    final later = remindAfter;
    if (later != null && _days(now, later) > 0) return false;
    final exported = lastExport;
    return exported == null
        ? _days(journal.startDate, now) >= firstReminder
        : _days(exported, now) >= nextReminder;
  }

  String encode() => jsonEncode({
    if (lastExport != null) 'lastExport': lastExport!.toIso8601String(),
    if (remindAfter != null) 'remindAfter': remindAfter!.toIso8601String(),
  });

  static BackupStatus decode(String? source) {
    if (source == null) return const BackupStatus();
    try {
      final root = jsonDecode(source) as Map<String, dynamic>;
      DateTime? date(String key) =>
          root[key] is String ? DateTime.tryParse(root[key] as String) : null;
      return BackupStatus(
        lastExport: date('lastExport'),
        remindAfter: date('remindAfter'),
      );
    } catch (_) {
      return const BackupStatus();
    }
  }
}

/// Platform boundary, injectable so reminders can be tested.
class BackupStatusStore {
  const BackupStatusStore();
  Future<String?> read() => device.readBackupStatus();
  Future<void> write(String value) => device.writeBackupStatus(value);
}

final backupStatusStoreProvider = Provider<BackupStatusStore>(
  (ref) => const BackupStatusStore(),
);

final backupStatusProvider =
    AsyncNotifierProvider<BackupStatusController, BackupStatus>(
      BackupStatusController.new,
      // A missing status only hides the reminder; do not retry in the
      // background.
      retry: (_, _) => null,
    );

class BackupStatusController extends AsyncNotifier<BackupStatus> {
  @override
  Future<BackupStatus> build() async =>
      BackupStatus.decode(await ref.watch(backupStatusStoreProvider).read());

  Future<void> exported() =>
      _update((_) => BackupStatus(lastExport: ref.read(clockProvider)()));

  /// Used for Later, and after a restore, when the chosen file is a backup.
  Future<void> remindLater() => _update((current) {
    final now = ref.read(clockProvider)();
    return BackupStatus(
      lastExport: current.lastExport,
      remindAfter: DateTime(now.year, now.month, now.day + BackupStatus.snooze),
    );
  });

  // Callers do not wait: the export or restore itself has already succeeded.
  // If the date cannot be saved, at worst the reminder returns.
  Future<void> _update(BackupStatus Function(BackupStatus) change) async {
    BackupStatus current;
    try {
      current = await future;
    } catch (_) {
      current = const BackupStatus();
    }
    if (!ref.mounted) return;
    final next = change(current);
    state = AsyncData(next);
    try {
      await ref.read(backupStatusStoreProvider).write(next.encode());
    } catch (_) {}
  }
}

/// Null outside the browser. Read only once there are records to protect, so
/// a browser that asks for permission does not ask on the first visit.
final browserStorageKeptProvider = FutureProvider<bool?>(
  (ref) => device.keepBrowserStorage(),
  retry: (_, _) => null,
);
