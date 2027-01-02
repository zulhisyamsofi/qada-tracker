import 'localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'controller.dart';
import 'prayer_times_controller.dart';
import 'prayer_times_models.dart';
import 'reminders.dart';
import 'ui/app_theme.dart';

/// Replacement copy where the mint themes work differently from Original.
const _mintCopy = {
  2: (
    'Each date shows its five prayers. Filled marks are performed or made up, and red marks are missed. The History badge counts missed prayers awaiting qada. Unrecorded prayers do not add a badge.',
    'Select a date to edit its prayers using Done and Missed. Weekly and monthly progress is below. Tap today’s calendar date to return to Today.',
  ),
  1: (
    'Choose a prayer to see its missed dates, newest first. Tap Made up after completing its qada.',
    'Owe prayers from before you started? Enter them with Add older qada. Qada also shows what you made up, and unrecorded prayers never add to it.',
  ),
};

class WalkthroughStep {
  const WalkthroughStep(
    this.tab,
    this.target,
    this.icon,
    this.title,
    this.body,
    this.hint, {
    this.notificationSetup = false,
  });
  final int tab;
  final String target;
  final IconData icon;
  final String title;
  final String body;
  final String hint;
  final bool notificationSetup;
}

const walkthroughSteps = [
  WalkthroughStep(
    0,
    'nav-0',
    Icons.waving_hand_outlined,
    'Welcome to your prayer journal',
    'Record your daily prayers, revisit earlier dates in History, and track replacements and progress in Qada.',
    'Use Today, Qada, History, and Settings at the bottom. The tour never changes your prayer records.',
  ),
  WalkthroughStep(
    0,
    'prayer',
    Icons.task_alt,
    'Record a prayer on Today',
    'Choose Done after praying, or Missed if you missed a prayer. Tap the selected button again to leave it Unrecorded. Done on a missed prayer records its qada completion.',
    'Missed saves immediately. Today’s Done action is available after the prayer time starts. Exempt dates and tracking pauses are managed in Settings.',
  ),
  WalkthroughStep(
    3,
    'nav-3',
    Icons.schedule_rounded,
    'Choose your prayer-time location',
    'Open Settings → Prayer times & location to choose a Malaysian place or use your device location. Prayer times appear on Today.',
    'Language, theme, dark mode, prayer tracking, reminders, backups, and help are grouped in Settings.',
  ),
  WalkthroughStep(
    0,
    'nav-0',
    Icons.notifications_active_outlined,
    'Prayer-time reminders',
    'Get an alert at each of the five prayer times, and a question 15 minutes before a prayer’s time ends if you haven’t marked it. Choose the place whose timetable you want to follow.',
    'Reminders are selected for first-time setup. Enable & continue asks Android for notification permission. Skipping leaves your existing settings unchanged. You can disable reminders anytime in Settings → Notifications.',
    notificationSetup: true,
  ),
  WalkthroughStep(
    2,
    'nav-2',
    Icons.calendar_month_outlined,
    'Review your History',
    'Past dates show a red badge counting missed prayers awaiting qada. The History badge adds these counts together. Unrecorded prayers do not add a badge. A checkmark means all five prayers are performed or qada completed.',
    'Select a date to edit its prayers using Done and Missed. Completed qada is excluded from pending counts. Tap today’s calendar date to return to Today.',
  ),
  WalkthroughStep(
    1,
    'nav-1',
    Icons.restart_alt_rounded,
    'Qada & Progress',
    'Tap a prayer’s outstanding balance to see its missed dates, newest first. Open a date in History and choose Done after completing its qada.',
    'Owe prayers from before you started? Enter them with Add older qada. Qada also shows what you made up, and unrecorded prayers never add to it.',
  ),
  WalkthroughStep(
    3,
    'nav-3',
    Icons.settings_outlined,
    'Your journal, your way',
    'Settings contains language, theme, dark mode, location, menstrual-period dates, reminder controls, manual backups, and the app walkthrough.',
    'Backups include your records and settings. Restore asks before replacing the current journal. You can replay this tour from Settings.',
  ),
];

/// A tour over the real screens, with an explicit notification consent step. The modal route blocks all taps
/// through the spotlight, so exploring the guide cannot alter prayer records.
class AppWalkthrough extends ConsumerStatefulWidget {
  const AppWalkthrough({
    required this.prepare,
    required this.finish,
    super.key,
  });
  final Future<Rect?> Function(WalkthroughStep) prepare;
  final Future<void> Function() finish;
  @override
  ConsumerState<AppWalkthrough> createState() => _AppWalkthroughState();
}

class _AppWalkthroughState extends ConsumerState<AppWalkthrough> {
  int index = 0;
  late bool wantNotifications;
  late PrayerPlace notificationPlace;

  @override
  void initState() {
    super.initState();
    final journal = ref.read(journalProvider).requireValue;
    wantNotifications =
        ref.read(reminderServiceProvider).supported &&
        (!journal.walkthroughSeen || journal.prayerTimes.notifications);
    notificationPlace = journal.prayerTimes.place;
  }

  Future<void> next() async {
    if (saving || preparing) return;
    if (!walkthroughSteps[index].notificationSetup) {
      await loadStep(index + 1);
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await updatePrayerNotifications(
        ref,
        enabled: wantNotifications,
        place: notificationPlace,
        withChecks: true,
      );
      if (!mounted) return;
      setState(() => saving = false);
      await loadStep(index + 1);
    } on FormatException catch (failure) {
      if (mounted) {
        setState(() {
          saving = false;
          wantNotifications = false;
          error = failure.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Could not save reminder settings. Please try again.';
        });
      }
    }
  }

  Widget notificationControls() {
    final service = ref.watch(reminderServiceProvider);
    final access = ref.watch(reminderAccessProvider).asData?.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          key: const ValueKey('walkthrough-place'),
          initialValue: notificationPlace.id,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: tr(context, 'Prayer-time place'),
          ),
          items: [
            if (!malaysiaPlaces.any((p) => p.id == notificationPlace.id))
              DropdownMenuItem(
                value: notificationPlace.id,
                child: Text(tr(context, notificationPlace.label)),
              ),
            for (final place in malaysiaPlaces)
              DropdownMenuItem(
                value: place.id,
                child: Text(tr(context, place.label)),
              ),
          ],
          onChanged: saving
              ? null
              : (id) {
                  if (id != null && id != notificationPlace.id) {
                    setState(() {
                      notificationPlace = malaysiaPlaces.firstWhere(
                        (p) => p.id == id,
                      );
                    });
                  }
                },
        ),
        SwitchListTile(
          key: const ValueKey('walkthrough-prayer-alerts'),
          contentPadding: EdgeInsets.zero,
          title: Text(tr(context, 'Prayer-time notifications')),
          subtitle: Text(
            tr(
              context,
              service.supported
                  ? 'Five daily alerts. Turn off anytime in Settings.'
                  : 'Available on Android.',
            ),
          ),
          value: wantNotifications,
          onChanged: saving || !service.supported
              ? null
              : (value) => setState(() {
                  wantNotifications = value;
                  error = null;
                }),
        ),
        if (service.supported && access?.exactAlarms == false) ...[
          Text(
            tr(
              context,
              'For precise timing, also allow alarms & reminders. Android may delay alerts without this access.',
            ),
          ),
          TextButton(
            onPressed: saving
                ? null
                : () async {
                    try {
                      await service.openAlarmSettings();
                    } catch (_) {
                      if (mounted) {
                        setState(
                          () => error =
                              'Could not open Android alarm settings. You can try later in Settings.',
                        );
                      }
                    }
                    if (mounted) ref.invalidate(reminderAccessProvider);
                  },
            child: Text(tr(context, 'Allow alarms & reminders')),
          ),
        ],
        if (error != null && service.supported)
          TextButton(
            onPressed: saving
                ? null
                : () async {
                    try {
                      await service.openNotificationSettings();
                    } catch (_) {
                      if (mounted) {
                        setState(
                          () => error =
                              'Could not open Android notification settings. You can try later in Settings.',
                        );
                      }
                    }
                    if (mounted) ref.invalidate(reminderAccessProvider);
                  },
            child: Text(tr(context, 'Android notification settings')),
          ),
      ],
    );
  }

  Rect? focus;
  bool preparing = true;
  bool saving = false;
  String? error;
  Size? viewport;
  double? scale;
  int preparation = 0;
  final contentScroll = ScrollController();

  @override
  void dispose() {
    contentScroll.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(16);
    if (size != viewport || textScale != scale) {
      viewport = size;
      scale = textScale;
      WidgetsBinding.instance.addPostFrameCallback((_) => loadStep(index));
    }
  }

  Future<void> loadStep(int next) async {
    if (!mounted) return;
    final request = ++preparation;
    if (contentScroll.hasClients) contentScroll.jumpTo(0);
    setState(() {
      index = next;
      preparing = true;
      focus = null;
    });
    final target = await widget.prepare(walkthroughSteps[next]);
    if (!mounted || request != preparation) return;
    setState(() {
      focus = target;
      preparing = false;
    });
  }

  Future<void> finish() async {
    if (saving || preparing) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.finish();
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Could not save your tour preference. Please try again.';
        });
      }
    }
  }

  Widget navigationButtons(WalkthroughStep step) {
    final primary = FilledButton(
      onPressed: saving || preparing
          ? null
          : index == walkthroughSteps.length - 1
          ? finish
          : next,
      child: Text(
        tr(
          context,
          saving
              ? 'Saving…'
              : index == walkthroughSteps.length - 1
              ? 'Get started'
              : step.notificationSetup && wantNotifications
              ? 'Enable & continue'
              : 'Next',
        ),
      ),
    );
    final back = OutlinedButton(
      onPressed: saving || preparing ? null : () => loadStep(index - 1),
      child: Text(tr(context, 'Back')),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            (constraints.maxWidth < 360 &&
                MediaQuery.textScalerOf(context).scale(16) > 20) ||
            (step.notificationSetup && constraints.maxWidth < 300);
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              primary,
              if (index > 0) ...[const SizedBox(height: 8), back],
            ],
          );
        }
        return Row(
          children: [
            if (index > 0) ...[
              Expanded(child: back),
              const SizedBox(width: 12),
            ],
            Expanded(child: primary),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final step = walkthroughSteps[index];
    final (body, hint) =
        (MintPalette.of(context) == null ? null : _mintCopy[step.tab]) ??
        (step.body, step.hint);
    final theme = Theme.of(context);
    final roomy = MediaQuery.sizeOf(context).height >= 600;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) finish();
      },
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _Spotlight(
                    focus,
                    theme.colorScheme.primaryContainer,
                  ),
                ),
              ),
            ),
            // Absorb input even inside the visually transparent spotlight.
            const Positioned.fill(
              child: ModalBarrier(
                dismissible: false,
                color: Colors.transparent,
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.center,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 560,
                      maxHeight:
                          (MediaQuery.sizeOf(context).height -
                                  MediaQuery.paddingOf(context).vertical -
                                  32)
                              .clamp(0.0, 760.0),
                    ),
                    child: Material(
                      color: theme.colorScheme.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                        side: BorderSide(color: theme.colorScheme.outline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        key: const ValueKey('walkthrough-panel'),
                        padding: EdgeInsets.all(roomy ? 24 : 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    tr(
                                      context,
                                      'Step ${index + 1} of ${walkthroughSteps.length}',
                                    ),
                                    style: theme.textTheme.labelLarge,
                                  ),
                                ),
                                TextButton(
                                  onPressed: saving || preparing
                                      ? null
                                      : finish,
                                  child: Text(tr(context, 'Skip tour')),
                                ),
                              ],
                            ),
                            LinearProgressIndicator(
                              value: (index + 1) / walkthroughSteps.length,
                              borderRadius: BorderRadius.circular(8),
                              minHeight: 4,
                            ),
                            SizedBox(height: roomy ? 24 : 12),
                            Flexible(
                              flex: 3,
                              child: Scrollbar(
                                key: const ValueKey('walkthrough-scrollbar'),
                                controller: contentScroll,
                                thumbVisibility: true,
                                thickness: 6,
                                child: SingleChildScrollView(
                                  controller: contentScroll,
                                  key: ValueKey(index),
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 20,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Align(
                                        alignment: Alignment.center,
                                        child: Icon(
                                          step.icon,
                                          size: roomy ? 40 : 28,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                      SizedBox(height: roomy ? 16 : 8),
                                      Semantics(
                                        liveRegion: true,
                                        header: true,
                                        child: Text(
                                          tr(context, step.title),
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        tr(context, body),
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(height: 1.5),
                                      ),
                                      if (step.notificationSetup)
                                        notificationControls(),
                                      const SizedBox(height: 12),
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: theme
                                              .colorScheme
                                              .primaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Text(
                                            tr(context, hint),
                                            style: TextStyle(
                                              color: theme
                                                  .colorScheme
                                                  .onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (error != null)
                              Flexible(
                                child: SingleChildScrollView(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text(
                                      tr(context, error!),
                                      style: TextStyle(
                                        color: theme.colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            SizedBox(height: roomy ? 24 : 12),
                            navigationButtons(step),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Spotlight extends CustomPainter {
  _Spotlight(this.focus, this.color);
  final Rect? focus;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final hole = focus?.inflate(5).intersect(Offset.zero & size);
    final path = Path()..addRect(Offset.zero & size);
    if (hole != null && !hole.isEmpty) {
      path.addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(20)));
      path.fillType = PathFillType.evenOdd;
    }
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: .72));
    if (hole != null && !hole.isEmpty) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(hole, const Radius.circular(20)),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_Spotlight oldDelegate) =>
      oldDelegate.focus != focus || oldDelegate.color != color;
}
