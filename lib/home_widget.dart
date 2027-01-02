import 'storage/platform_native.dart'
    if (dart.library.js_interop) 'storage/platform_web.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The same names as `WidgetKind` in `PrayerHomeWidget.kt`.
enum HomeWidgetKind {
  tiles(
    'Tiles',
    'All five prayers and their times. Tap a prayer to mark it done.',
  ),
  bar('Bar', 'A slim bar. The current prayer opens wider.'),
  ring('Ring', 'The smallest. Tap to mark the current prayer done.'),
  now('Now', 'The current prayer large, with the other four below.'),
  rows('Rows', 'A small Today screen, with Done and Missed for each prayer.');

  const HomeWidgetKind(this.label, this.description);
  final String label;
  final String description;
}

/// The launcher renders native RemoteViews and writes the same SQLite journal.
class HomeWidgetService {
  HomeWidgetService({MethodChannel? channel, bool? supported})
    : channel = channel ?? const MethodChannel('qada_tracker/home_widget'),
      supported = supported ?? androidSupported {
    if (this.supported) {
      this.channel.setMethodCallHandler((call) async {
        if (call.method == 'journalChanged') await onJournalChanged?.call();
      });
    }
  }
  final MethodChannel channel;
  final bool supported;
  Future<void> Function()? onJournalChanged;

  Future<void> sync() async {
    if (!supported) return;
    try {
      await channel.invokeMethod<void>('sync');
    } on PlatformException {
      // The journal is already saved. A launcher refresh may be retried on
      // resume, periodic update, or the next tap; never undo a saved record.
    } on MissingPluginException {
      // Widget support is Android-only and optional on older installations.
    }
  }

  Future<bool> requestPin(HomeWidgetKind kind) async {
    if (!supported) return false;
    try {
      return await channel.invokeMethod<bool>('requestPin', kind.name) == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

final homeWidgetServiceProvider = Provider<HomeWidgetService>(
  (ref) => HomeWidgetService(),
);
