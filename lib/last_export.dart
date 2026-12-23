import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'controller.dart';
import 'storage/device_native.dart'
    if (dart.library.js_interop) 'storage/device_web.dart'
    as device;

/// Platform boundary, injectable for tests and the demo.
class LastExportStore {
  const LastExportStore();
  Future<String?> read() => device.readLastExport();
  Future<void> write(String value) => device.writeLastExport(value);
}

final lastExportStoreProvider = Provider<LastExportStore>(
  (ref) => const LastExportStore(),
);

/// When this installation last exported a backup, shown in Settings. Stored
/// outside the journal: restoring an older backup must not change it.
final lastExportProvider = AsyncNotifierProvider<LastExport, DateTime?>(
  LastExport.new,
  // A missing date only hides it in Settings; do not retry in the background.
  retry: (_, _) => null,
);

class LastExport extends AsyncNotifier<DateTime?> {
  @override
  Future<DateTime?> build() async =>
      DateTime.tryParse(await ref.watch(lastExportStoreProvider).read() ?? '');

  /// Callers do not wait: the export itself has already succeeded.
  Future<void> exported() async {
    final now = ref.read(clockProvider)();
    try {
      await future;
    } catch (_) {}
    if (!ref.mounted) return;
    state = AsyncData(now);
    try {
      await ref.read(lastExportStoreProvider).write(now.toIso8601String());
    } catch (_) {}
  }
}

/// Null outside the browser. Read only once there are records to protect, so
/// a browser that asks for permission does not ask on the first visit.
final browserStorageKeptProvider = FutureProvider<bool?>(
  (ref) => device.keepBrowserStorage(),
  retry: (_, _) => null,
);
