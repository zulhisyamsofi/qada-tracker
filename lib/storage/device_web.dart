import 'dart:js_interop';

const _statusKey = 'qada-tracker-personal-backup-status';

@JS('localStorage')
external _LocalStorage get _localStorage;

extension type _LocalStorage(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
}

@JS('navigator.storage')
external _StorageManager? get _storageManager;

extension type _StorageManager(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> persisted();
  external JSPromise<JSBoolean> persist();
}

Future<String?> readBackupStatus() async =>
    _localStorage.getItem(_statusKey.toJS)?.toDart;

Future<void> writeBackupStatus(String value) async =>
    _localStorage.setItem(_statusKey.toJS, value.toJS);

/// Asks the browser not to evict this site's records. Some browsers ask the
/// person; others decide from how the site is used and may answer differently
/// on a later visit.
Future<bool?> keepBrowserStorage() async {
  final storage = _storageManager;
  if (storage == null) return false;
  if ((await storage.persisted().toDart).toDart) return true;
  return (await storage.persist().toDart).toDart;
}
