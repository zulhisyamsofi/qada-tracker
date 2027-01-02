# Home-screen prayer widgets — v1.46

![Tiles](../assets/widgets/tiles.png)

![Bar](../assets/widgets/bar.png)

![Ring](../assets/widgets/ring.png)

![Now](../assets/widgets/now.png)

![Rows](../assets/widgets/rows.png)

These are the actual RemoteViews rendered with Robolectric's Android native graphics, using a sample day. They are not screenshots from a phone launcher. See the [user guide](../USER_GUIDE.md) for what each design does.

## Design

- `WidgetKind` lists the five designs. Each has its own provider class, layout, and `appwidget-provider` file. `PrayerHomeWidget` is Tiles, so widgets placed before v1.46 become Tiles. It also receives the boot, clock, and update broadcasts for all five.
- The layouts hold white rounded shapes and empty pictures. `PrayerHomeWidget.kt` colors the shapes with a color filter from `PrayerWidgetLook.kt`, which repeats `lib/ui/color_combinations.dart`. `test/colors_test.dart` compares the two.
- Launchers ignore an app's own fonts in RemoteViews. `PrayerWidgetArt.kt` therefore draws the text and marks in Host Grotesk as small pictures, and every button has a spoken description. Labels follow larger system text up to 125% and shrink when a widget is too narrow.
- Bar stays 76 dp high in the middle of a taller space.
- The pictures in Android's widget picker and in Settings come from the `pickerPictures` test. After a design change, run the capture command below and copy `widget_preview_*.png` to `android/app/src/main/res/drawable-nodpi/` and, without the prefix, to `assets/widgets/`.

## Data and lifecycle

- `PrayerHomeWidget` is a native `AppWidgetProvider`; the actions use distinct immutable, explicit broadcast PendingIntents, scoped by widget ID, local date, and prayer. Only currently placed widget IDs are accepted. The receiver is not exported.
- `PrayerWidgetStore` opens the existing `filesDir/journal.sqlite`; it never initializes a missing journal or replaces an unreadable/unsupported one. A SQLite write transaction reads the latest document, resolves the local day after taking the write lock, toggles performed/unrecorded for the selected prayer, and commits. Other records, starting balances, replacements, settings, and downloaded times are preserved.
- The matching dated timetable and selected source are checked inside the journal’s write transaction. New performed marks before start, or without a valid matching timetable, leave the journal unchanged. Clearing a performed record does not need a timetable. The widget never starts a network request for a tap.
- Rows can also mark a prayer missed. `PrayerWidgetPolicy.windowEnded` follows the app's rule: after the next prayer starts, or sunrise for Subuh, and never today for Isyak. A miss whose qada is made up cannot be cleared.
- Each accepted prayer tap toggles between performed and unrecorded. A confirmed missed record first changes to performed; its next tap changes to unrecorded, without restoring a previous miss. A confirmed miss may be corrected only if removing it leaves its qada balance nonnegative. No replacement entry is created or erased. Failed writes leave the old document unchanged and show a retry message.
- Flutter mutations now rebase on the disk journal and compare-and-swap the complete document, retrying conflicts. This protects widget changes made after the UI snapshot was loaded. A short SQLite busy timeout accommodates native writes. Restore intentionally replaces the complete validated journal and then refreshes widgets.
- An internal broadcast reloads an active Flutter app. App resume also reloads disk through the controller's mutation queue. Committed app writes/restore/theme changes refresh every widget. Native widget taps update all instances and cancel a displayed daily check-in once a prayer is recorded.
- Widget marks are included in normal JSON backups because they are ordinary journal records. The widget supports legacy version 1 and current version 2 journals. Exempt prayers show a dash and open Today; stale toggle intents refuse to change an exempt prayer. Invalid exemption metadata cannot be overwritten by a widget tap. No additional schema, service, account, network request, or permission is needed for this support.
- A single alarm, at the next prayer or the next local midnight, covers all instances; existing exact-alarm access is respected, with an inexact fallback. Periodic system widget updates run at a requested 30-minute interval. Boot, app update, and clock/timezone broadcasts also refresh and reschedule. Removing the final widget cancels its rollover alarm.
- Android may delay alarms/launcher refreshes, especially without exact-alarm access or during battery restrictions/force-stop. The pending action retains the local date of its view. An old-date tap only refreshes and requests a second tap; it does not write either day. Missed days remain unrecorded until reviewed in the app.

## Validation

The widget regression tests cover all five saved marks with Flutter absent, repeated toggles, offline clearing, failed-clear rollback, persistence through new SQLite connections, preservation of other journal fields, confirmed-miss correction with and without a qada conflict, transaction failure rollback, absent/unsupported data, invalid inputs, stale-date actions, multi-day gaps, local-midnight/DST scheduling, all-instance refresh and restore, unique action identities, every design in light, dark, exempt, no-timetable and no-journal states at small, normal and tall sizes and with 1.6× system text, the current prayer through the day, missed marks, padding/gap navigation separated from prayer toggles, and a real PendingIntent click through the provider that saves data, refreshes both instances, and dismisses a check-in notification.

Flutter tests cover rebasing a stale UI, a simulated compare-and-swap collision, failed-write UI behavior, platform events, resume reload, launcher synchronization, unavailable launcher/plugin behavior, and Settings fallback instructions. The full earlier prayer/qada/history/backup/reminder/API/theme suite is retained.

Native tests use Robolectric 4.16.1 on Android API 35 with native graphics and SQLite. Run:

```bash
source scripts/env.sh
flutter test test/home_widget_test.dart
(cd android && QADA_CAPTURE_WIDGET=1 ./gradlew :app:testDebugUnitTest --console=plain)
```

Captures go to ignored `build/widget-qa`. This simulated Android environment does not prove actual launcher placement, process eviction, Doze delivery, OEM battery behavior, or drag/resize interactions on a phone. No connected device or usable accelerated emulator is available in this cloud instance.

## Phone check

Resize or re-add an older instance so it uses one row. Add two instances, toggle prayers on and off from either one with the app closed, and reopen Today/History/Progress to confirm the same records. Correct a prayer in the app and confirm both widgets update. Export a backup and check the widget marks are present; restore only a disposable test journal if testing replacement. Check rollover over midnight, a clock/timezone change, reboot, and resize on your actual launcher. For a qada conflict, use disposable data rather than changing real prayer records.
