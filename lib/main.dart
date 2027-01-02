import 'localization.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'about_page.dart';
import 'backup.dart';
import 'last_export.dart';
import 'controller.dart';
import 'model.dart';
import 'reminders.dart';
import 'reminder_settings.dart';
import 'tracking_settings.dart';
import 'older_qada.dart';
import 'prayer_times_page.dart';
import 'prayer_times_controller.dart';
import 'ui/app_theme.dart';
import 'ui/appearance.dart';
import 'ui/color_combinations.dart';
import 'ui/glass.dart';
import 'home_widget.dart';
import 'prayer_recording_policy.dart';
import 'prayer_time_format.dart';
import 'walkthrough.dart';
import 'ui/history_calendar.dart';
import 'ui/mint_views.dart';
import 'ui/motion.dart';
import 'ui/navigation_bar.dart';
import 'ui/settings_group.dart';
import 'ui/widget_picker.dart';
import 'web_privacy_stub.dart' if (dart.library.js_interop) 'web_privacy.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  addFontLicenses();
  runApp(const ProviderScope(child: QadaApp()));
}

class QadaApp extends ConsumerStatefulWidget {
  const QadaApp({this.frame, super.key});
  final Widget Function(BuildContext, Widget)? frame;
  @override
  ConsumerState<QadaApp> createState() => _QadaAppState();
}

class _QadaAppState extends ConsumerState<QadaApp> {
  bool loaded = false;
  @override
  Widget build(BuildContext context) {
    final frame = widget.frame;
    final journal = ref.watch(journalProvider).asData?.value;
    final style = journal?.style ?? AppStyle.mintGrid;
    final color = journal?.color ?? AppColor.mint;
    // The saved theme replaces the default at once. Only later changes fade.
    final fade = loaded;
    loaded = journal != null;

    return MaterialApp(
      title: 'Qada Tracker',
      locale: Locale(journal?.language.name ?? 'en'),
      supportedLocales: const [Locale('en'), Locale('ms')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: QadaTheme.build(Brightness.light, style: style, color: color),
      darkTheme: QadaTheme.build(Brightness.dark, style: style, color: color),
      highContrastTheme: QadaTheme.build(
        Brightness.light,
        highContrast: true,
        style: style,
        color: color,
      ),
      highContrastDarkTheme: QadaTheme.build(
        Brightness.dark,
        highContrast: true,
        style: style,
        color: color,
      ),
      themeAnimationDuration: fade ? Motion.ms(context, 300) : Duration.zero,
      builder: (context, child) =>
          GlassBackdrop(child: child ?? const SizedBox()),
      themeMode: switch (journal?.theme ?? AppTheme.system) {
        AppTheme.system => ThemeMode.system,
        AppTheme.light => ThemeMode.light,
        AppTheme.dark => ThemeMode.dark,
      },
      home: frame == null
          ? const JournalHome()
          : Builder(builder: (context) => frame(context, const JournalHome())),
    );
  }
}

class JournalHome extends ConsumerStatefulWidget {
  const JournalHome({super.key});
  @override
  ConsumerState<JournalHome> createState() => _JournalHomeState();
}

class _JournalHomeState extends ConsumerState<JournalHome>
    with WidgetsBindingObserver {
  int tab = 0;

  /// The tab shown before this one, or null until the first change.
  int? previousTab;
  int lastTab = 0;

  /// Today assembles itself once, when the app starts.
  bool opened = false;

  /// Missed prayers that have reached the Qada icon.
  int qadaArrivals = 0;
  void qadaArrived() {
    if (mounted) setState(() => qadaArrivals++);
  }

  late DateTime today;
  DateTime? selectedDay;
  Timer? midnight;
  Timer? prayerClock;
  bool fileBusy = false;
  final updatingPrayers = <String>{};
  final historyScroll = ScrollController();
  final todayScroll = ScrollController();
  final prayerKeys = List.generate(5, (_) => GlobalKey());
  final prayerFocus = List.generate(
    5,
    (i) => FocusNode(debugLabel: 'prayer-$i-done'),
  );
  ({String day, Prayer prayer})? focusedPrayer;
  final historyCalendarKey = GlobalKey();
  bool walkthroughChecked = false;
  bool walkthroughOpen = false;
  final walkthroughTargets = {
    for (final key in ['prayer']) key: GlobalKey(),
  };
  final navigationKeys = List.generate(4, (_) => GlobalKey());
  late final ReminderService reminders;
  late final HomeWidgetService homeWidget;
  final titles = const ['Today', 'Qada', 'History', 'Settings'];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    today = dayOnly(ref.read(clockProvider)());
    scheduleMidnight();
    prayerClock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && tab == 0) setState(() {});
    });
    reminders = ref.read(reminderServiceProvider);
    homeWidget = ref.read(homeWidgetServiceProvider);
    homeWidget.onJournalChanged = () => act(controller.reload);
    reminders.onOpenToday = () {
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        setState(() => tab = 0);
      }
    };
    reminders.onOpenPrayerTimes = () {
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        setState(() => tab = 0);
      }
    };
    unawaited(
      reminders.initialPrayerTimesTap().then((open) {
        if (mounted && open) setState(() => tab = 0);
      }),
    );
  }

  void scheduleMidnight() {
    midnight?.cancel();
    final now = ref.read(clockProvider)();
    midnight = Timer(
      nextDay(now).difference(now) + const Duration(milliseconds: 100),
      refreshDay,
    );
  }

  void refreshDay() {
    if (!mounted) return;
    setState(() {
      today = dayOnly(ref.read(clockProvider)());
    });
    scheduleMidnight();
    unawaited(act(controller.reload));
    ref.invalidate(prayerTimesProvider);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshDay();
  }

  @override
  void dispose() {
    midnight?.cancel();
    prayerClock?.cancel();
    historyScroll.dispose();
    todayScroll.dispose();
    for (final focus in prayerFocus) {
      focus.dispose();
    }
    reminders.onOpenToday = null;
    reminders.onOpenPrayerTimes = null;
    homeWidget.onJournalChanged = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  JournalController get controller => ref.read(journalProvider.notifier);

  Future<void> act(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            persist: false,
            duration: const Duration(seconds: 4),
            content: Text(
              tr(
                context,
                error is FormatException
                    ? error.message
                    : error.toString().replaceFirst('Bad state: ', ''),
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> toggleTheme() {
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return act(
      () => controller.change(
        (j) => j.copy(
          theme:
              j.theme == AppTheme.dark ||
                  (j.theme == AppTheme.system && platformDark)
              ? AppTheme.light
              : AppTheme.dark,
        ),
      ),
    );
  }

  Future<void> startWalkthrough() async {
    if (!mounted || walkthroughOpen) return;
    walkthroughOpen = true;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 160),
      pageBuilder: (context, _, _) => AppWalkthrough(
        prepare: (step) async {
          if (!mounted) return null;
          setState(() => tab = step.tab);
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return null;
          final key = step.target.startsWith('nav-')
              ? navigationKeys[step.tab]
              : walkthroughTargets[step.target]!;
          final target = key.currentContext;
          if (target == null || !target.mounted) return null;
          await Scrollable.ensureVisible(target, alignment: .12);
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return null;
          final box = key.currentContext?.findRenderObject();
          if (box is! RenderBox || !box.attached || !box.hasSize) return null;
          return box.localToGlobal(Offset.zero) & box.size;
        },
        finish: () => controller.change((j) => j.copy(walkthroughSeen: true)),
      ),
    );
    if (!mounted) return;
    setState(() {
      tab = 0;
      walkthroughOpen = false;
    });
  }

  Future<bool> confirm(
    String title,
    String message, {
    String label = 'Confirm',
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr(context, title)),
          content: Text(tr(context, message)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr(context, 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr(context, label)),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(journalProvider);
    final pendingCounts =
        data.asData?.value.pendingPrayerCounts(today) ?? <DateTime, int>{};
    // Ask the browser to keep the records as soon as there are some.
    if (data.asData?.value.records.isNotEmpty ?? false) {
      ref.watch(browserStorageKeptProvider);
    }
    if (data.hasValue && !walkthroughChecked) {
      walkthroughChecked = true;
      if (!data.requireValue.walkthroughSeen) {
        WidgetsBinding.instance.addPostFrameCallback((_) => startWalkthrough());
      }
    }
    if (tab != lastTab) {
      previousTab = lastTab;
      lastTab = tab;
    }
    final opening = data.hasValue && !opened;
    if (opening) opened = true;
    // The tour measures the controls it points at, so they must stand still.
    final still = walkthroughOpen || !(data.value?.walkthroughSeen ?? false);
    final mint = MintPalette.of(context);
    return Scaffold(
      appBar: mint != null
          ? mintAppBar(mint, data.asData?.value)
          : AppBar(
              toolbarHeight:
                  MediaQuery.textScalerOf(context).scale(44) + 20 < 72
                  ? 72
                  : MediaQuery.textScalerOf(context).scale(44) + 20,
              title: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(context, titles[tab]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.4,
                    ),
                  ),
                  if (tab == 0)
                    Text(
                      tr(
                        context,
                        DateFormat(
                          'EEE, d MMM yyyy',
                          Localizations.localeOf(context).languageCode,
                        ).format(today),
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: tr(
                    context,
                    Theme.of(context).brightness == Brightness.dark
                        ? 'Switch to light mode'
                        : 'Switch to dark mode',
                  ),
                  onPressed: data.hasValue ? toggleTheme : null,
                  icon: AnimatedSwitcher(
                    duration: Motion.ms(context, 300),
                    transitionBuilder: (child, animation) => RotationTransition(
                      turns: Tween(begin: .6, end: 1.0).animate(animation),
                      child: ScaleTransition(scale: animation, child: child),
                    ),
                    child: Icon(
                      Theme.of(context).brightness == Brightness.dark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_outlined,
                      key: ValueKey(Theme.of(context).brightness),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
              ],
            ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr(
                    context,
                    'Unable to open your journal. Your stored data has not been reset.',
                  ),
                ),
                const SizedBox(height: 16),
                Text(tr(context, '$error')),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () {
                        ref.invalidate(databaseProvider);
                        ref.invalidate(journalProvider);
                      },
                      child: Text(tr(context, 'Retry')),
                    ),
                    TextButton(
                      onPressed: fileBusy ? null : saveStoredCopy,
                      child: Text(tr(context, 'Save a copy')),
                    ),
                    TextButton(
                      onPressed: fileBusy ? null : importBackup,
                      child: Text(tr(context, 'Restore backup')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        data: (j) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Enter(
              key: ValueKey(tab),
              enabled: previousTab != null && !still,
              offset: Offset(tab < (previousTab ?? tab) ? -36 : 36, 0),
              child: switch (tab) {
                0 => todayPage(j, opening: opening && !still),
                1 => qadaPage(j),
                2 => historyPage(j, pendingCounts),
                _ => settingsPage(j),
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: AppNavigationBar(
          selectedIndex: tab,
          destinationKeys: navigationKeys,
          qadaArrivals: qadaArrivals,
          pendingPrayerCount: pendingCounts.values.fold(
            0,
            (sum, count) => sum + count,
          ),
          onSelected: (index) => setState(() {
            tab = index;
            focusedPrayer = null;
          }),
        ),
      ),
    );
  }

  PreferredSizeWidget mintAppBar(MintPalette mint, Journal? j) {
    final locale = Localizations.localeOf(context).languageCode;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final muted = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w400,
      color: mint.muted,
      letterSpacing: 0,
    );
    // Mint grid leads with the weekday; the other themes name the tab.
    final weekday = tab == 0 && mint.cards;
    final aside = switch (tab) {
      0 when !mint.cards => DateFormat('EEE, d MMM', locale).format(today),
      1 when j != null => tr(
        context,
        'Since ${DateFormat('d MMM y', locale).format(j.startDate)}',
      ),
      _ => null,
    };
    return AppBar(
      toolbarHeight: scaler.scale(mint.cards ? 56 : 40) + 28,
      titleSpacing: 20,
      title: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      weekday
                          ? DateFormat('EEEE', locale).format(today)
                          : tr(context, titles[tab]),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: mint.cards ? 34 : 28,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: mint.cards ? -1.3 : -.6,
                        color: mint.ink,
                      ),
                    ),
                  ),
                  if (weekday)
                    Text(
                      DateFormat('d MMMM', locale).format(today),
                      style: muted,
                    ),
                ],
              ),
            ),
            if (aside != null) ...[
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  alignment: AlignmentDirectional.centerEnd,
                  fit: BoxFit.scaleDown,
                  child: Text(aside, maxLines: 1, style: muted),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  PrayerItem prayerItem(Journal j, DateTime day, Prayer p) {
    final isToday = dateKey(day) == dateKey(today);
    final time = isToday
        ? PrayerRecordingPolicy.timeFor(
            ref.watch(prayerTimesProvider).asData?.value.calendar,
            j.prayerTimes.place.key,
            day,
            p,
          )
        : null;
    final busy = updatingPrayers.contains('${dateKey(day)}/${p.name}');
    return PrayerItem(
      prayer: p,
      day: day,
      status: j.status(day, p),
      replaced: j.replacementFor(day, p) != null,
      time: time == null ? null : formatPrayerTime(time.time),
      early: time != null && ref.read(clockProvider)().isBefore(time.at),
      onDone: busy ? null : () => choosePrayerAction(day, p, true),
      onMissed: busy ? null : () => choosePrayerAction(day, p, false),
      qadaTarget: navigationKeys[1],
      onQadaAdded: qadaArrived,
    );
  }

  Widget mintQada(Journal j) {
    final dates = {for (final p in Prayer.values) p: <DateTime>[]};
    for (final row in j.records.entries) {
      final day = parseDay(row.key);
      if (day.isAfter(today)) continue;
      for (final p in Prayer.values) {
        if (row.value[p] == PrayerStatus.missed &&
            j.replacementFor(day, p) == null) {
          dates[p]!.add(day);
        }
      }
    }
    for (final list in dates.values) {
      list.sort((a, b) => b.compareTo(a));
    }
    return MintQada(
      balances: {for (final p in Prayer.values) p: j.balance(p)},
      missedDates: dates,
      madeUp: {
        for (final p in Prayer.values)
          p: j.replacements
              .where((e) => e.prayer == p)
              .fold(0, (sum, e) => sum + e.quantity),
      },
      hasUnlinked: {
        for (final e in j.replacements)
          if (undated(e)) e.prayer,
      },
      onMadeUp: (day, p) =>
          updatingPrayers.contains('${dateKey(day)}/${p.name}')
          ? null
          : () => choosePrayerAction(day, p, true),
      startDate: j.startDate,
      olderLeft: {for (final p in Prayer.values) p: j.olderLeft(p)},
      onOlderMadeUp: (p) => olderAction(j, p),
      onEditOlder: olderQada,
    );
  }

  Widget heading(String title, String subtitle) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(context, title),
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          tr(context, subtitle),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
  Widget metric(
    String label,
    String value, {
    String? detail,
    Widget? labelAction,
  }) => GlassCard(
    child: SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (labelAction == null)
              Text(tr(context, label))
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: Text(tr(context, label))),
                  const SizedBox(width: 4),
                  labelAction,
                ],
              ),
            const SizedBox(height: 6),
            RollingText(
              tr(context, value),
              alignment: AlignmentDirectional.centerStart,
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (detail != null) Text(tr(context, detail)),
          ],
        ),
      ),
    ),
  );
  Widget todayPage(Journal j, {bool opening = false}) {
    final count = Prayer.values
        .where(
          (p) =>
              j.status(today, p) == PrayerStatus.performed ||
              j.replacementFor(today, p) != null,
        )
        .length;
    final required = j.requiredPrayers(today).length;
    final exempt = 5 - required;
    final data = ref.watch(prayerTimesProvider);
    final valid =
        PrayerRecordingPolicy.timeFor(
          data.asData?.value.calendar,
          j.prayerTimes.place.key,
          today,
          Prayer.subuh,
        ) !=
        null;
    final notices = [
      if (exempt > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                tr(
                  context,
                  '$exempt ${exempt == 1 ? 'prayer' : 'prayers'} exempt today',
                ),
              ),
              TextButton(
                onPressed: trackingSettings,
                child: Text(tr(context, 'Manage exemptions')),
              ),
            ],
          ),
        ),
      if (!valid && required > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: data.isLoading
              ? Text(
                  tr(context, 'Loading prayer times…'),
                  style: Theme.of(context).textTheme.bodySmall,
                )
              : Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(
                          context,
                          'Prayer times could not load. You can still mark your prayers.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('retry-prayer-times'),
                      onPressed: () =>
                          ref.read(prayerTimesProvider.notifier).refresh(),
                      child: Text(tr(context, 'Retry')),
                    ),
                  ],
                ),
        ),
    ];
    if (MintPalette.of(context) != null) {
      return MintToday(
        items: [for (final p in Prayer.values) prayerItem(j, today, p)],
        outstanding: j.outstanding,
        onOpenQada: () => setState(() => tab = 1),
        onRefresh: () => ref.read(prayerTimesProvider.notifier).refresh(),
        scroll: todayScroll,
        targetKey: walkthroughTargets['prayer']!,
        notices: notices,
        opening: opening,
      );
    }
    return RefreshIndicator(
      onRefresh: () => ref.read(prayerTimesProvider.notifier).refresh(),
      child: SingleChildScrollView(
        controller: todayScroll,
        key: const ValueKey('today-prayers'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassCard(
              frosted: true,
              color: Theme.of(context).colorScheme.primaryContainer,
              radius: 30,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(
                              context,
                              required == 0
                                  ? 'No prayers to record today'
                                  : '$count of $required prayers recorded today',
                            ),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr(
                              context,
                              required == 0
                                  ? 'Today is exempt. Your previous records are preserved.'
                                  : 'A small moment to reflect and keep track.',
                            ),
                            style: Theme.of(
                              context,
                            ).textTheme.bodyMedium?.copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Bump(
                      trigger: required > 0 && count == required,
                      when: required > 0 && count == required,
                      delay: 460,
                      scale: .2,
                      child: SizedBox(
                        width: 72,
                        height: 72,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox.expand(
                              child: TweenAnimationBuilder(
                                tween: Tween(
                                  begin: opening ? 0.0 : null,
                                  end: required == 0 ? 0.0 : count / required,
                                ),
                                duration: Motion.ms(context, 600),
                                curve: Curves.easeInOutCubic,
                                builder: (context, value, _) =>
                                    CircularProgressIndicator(
                                      value: value,
                                      strokeWidth: 7,
                                      strokeCap: StrokeCap.round,
                                      backgroundColor: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withValues(alpha: .14),
                                      semanticsLabel: tr(
                                        context,
                                        'Daily prayer progress',
                                      ),
                                      semanticsValue: tr(
                                        context,
                                        '$count of $required required prayers performed',
                                      ),
                                    ),
                              ),
                            ),
                            RollingText(
                              tr(
                                context,
                                required == 0 ? 'Exempt' : '$count/$required',
                              ),
                              style: TextStyle(
                                fontSize: required == 0 ? 14 : 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ...notices,
            for (final p in Prayer.values)
              Enter(
                enabled: opening,
                offset: const Offset(0, 26),
                delay: p.index * 55,
                duration: 360,
                child: prayerCard(j, today, p),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> trackingSettings() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .85,
        child: const TrackingSettings(),
      ),
    ),
  );

  Future<void> appearanceSettings() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Consumer(
        builder: (context, ref, _) {
          final j = ref.watch(journalProvider).value;
          if (j == null) return const SizedBox();
          return AppearancePicker(
            style: j.style,
            color: j.color,
            onStyle: (style) =>
                act(() => controller.change((j) => j.copy(style: style))),
            onColor: (color) =>
                act(() => controller.change((j) => j.copy(color: color))),
          );
        },
      ),
    ),
  );

  Future<void> prayerTimeSettings() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .82,
        child: const PrayerTimesSettings(),
      ),
    ),
  );

  Widget prayerCard(Journal j, DateTime date, Prayer p) {
    final status = j.status(date, p);
    final replacement = j.replacementFor(date, p);
    final replaced = replacement != null;
    final isToday = dateKey(date) == dateKey(today);
    final calendar = isToday
        ? ref.watch(prayerTimesProvider).asData?.value.calendar
        : null;
    final time = PrayerRecordingPolicy.timeFor(
      calendar,
      j.prayerTimes.place.key,
      date,
      p,
    );
    final early = time != null && ref.read(clockProvider)().isBefore(time.at);
    final (icon, label) = replaced
        ? (Icons.check_circle_outline, 'Qada completed')
        : switch (status) {
            PrayerStatus.performed => (Icons.check_circle_outline, 'Performed'),
            PrayerStatus.missed => (
              Icons.error_outline_rounded,
              'Missed · added to qada',
            ),
            PrayerStatus.exempt => (
              Icons.pause_circle_outline,
              'Exempt · no qada',
            ),
            PrayerStatus.unrecorded => (
              early ? Icons.schedule : Icons.radio_button_unchecked,
              'Unrecorded',
            ),
          };
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final performed = status == PrayerStatus.performed || replaced;
    final missed = status == PrayerStatus.missed && !replaced;
    final needsReview = !isToday && status == PrayerStatus.unrecorded;
    final shade = Tint.of(context);
    final green = dark
        ? shade.accent(const Color(0xff88e5b0))
        : shade.accent(const Color(0xff11633d));
    final red = dark ? const Color(0xffffc0b9) : const Color(0xff9a2f35);
    final amber = dark ? const Color(0xfff2c679) : const Color(0xff875510);
    final neutral = dark
        ? shade.accent(const Color(0xffb9c7bf))
        : shade.accent(const Color(0xff4f6259));
    final outline = dark
        ? shade.surface(const Color(0xff3b4a43))
        : shade.surface(const Color(0xffd9e3dd));
    final buttonOutline = dark
        ? shade.accent(const Color(0xff7f9489))
        : shade.accent(const Color(0xff8c9f95));
    final buttonText = dark
        ? shade.accent(const Color(0xffd6e5dd))
        : shade.accent(const Color(0xff32483e));
    final statusColor = missed
        ? red
        : needsReview
        ? amber
        : performed
        ? green
        : neutral;
    final titleColor = dark
        ? shade.accent(const Color(0xfff2f8f5))
        : shade.accent(const Color(0xff193329));
    final highlighted = focusedPrayer == (day: dateKey(date), prayer: p);
    final marker = Icon(
      needsReview ? Icons.pending_actions_rounded : icon,
      size: replaced || status == PrayerStatus.unrecorded ? 23 : 27,
      color: statusColor,
    );
    return KeyedSubtree(
      key: prayerKeys[p.index],
      child: GlassCard(
        key: ValueKey('prayer-card-${dateKey(date)}-${p.name}'),
        margin: const EdgeInsets.only(bottom: 10),
        radius: 15,
        solid: true,
        borderColor: highlighted
            ? statusColor
            : highContrast
            ? neutral
            : outline,
        borderWidth: highlighted ? 3 : 1,
        leadingBorderColor: performed || missed || needsReview
            ? statusColor
            : outline,
        color: performed
            ? (dark
                  ? shade.accent(const Color(0xff153d2e))
                  : shade.accent(const Color(0xffddf7e8)))
            : missed
            ? (dark ? const Color(0xff402629) : const Color(0xfffdeae8))
            : needsReview
            ? (dark ? const Color(0xff3b3020) : const Color(0xfffff2dc))
            : (dark
                  ? shade.surface(const Color(0xff202825))
                  : shade.surface(const Color(0xfff9fbfa))),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(15, 12, 13, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final details = Row(
                children: [
                  SizedBox.square(
                    dimension: 29,
                    child: replaced
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: statusColor),
                            ),
                            child: marker,
                          )
                        : marker,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: tr(context, p.label),
                            children: [
                              if (isToday)
                                TextSpan(
                                  text:
                                      ' (${time == null ? '--:--' : formatPrayerTime(time.time)})',
                                  style: TextStyle(
                                    color: neutral,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: titleColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tr(
                            context,
                            needsReview ? 'Unrecorded · needs review' : label,
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: statusColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
              Widget button(bool done) {
                final selected = done ? performed : missed;
                final tint = done ? green : red;
                final selectedText = dark
                    ? (done
                          ? shade.accent(const Color(0xff102b21))
                          : const Color(0xff412025))
                    : Colors.white;
                return MarkMotion(
                  selected: selected,
                  done: done,
                  color: tint,
                  onColor: selectedText,
                  target: navigationKeys[1],
                  onArrive: qadaArrived,
                  builder: (context, _) => Semantics(
                    selected: selected,
                    liveRegion: highlighted,
                    label: tr(
                      context,
                      '${p.label}: ${done ? 'Done' : 'Missed'}',
                    ),
                    child: OutlinedButton(
                      focusNode: done ? prayerFocus[p.index] : null,
                      key: ValueKey(
                        '${done ? 'done' : 'missed'}-${dateKey(date)}-${p.name}',
                      ),
                      onPressed:
                          updatingPrayers.contains('${dateKey(date)}/${p.name}')
                          ? null
                          : () => choosePrayerAction(date, p, done),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: selected ? selectedText : buttonText,
                        backgroundColor: selected ? tint : Colors.transparent,
                        side: BorderSide(
                          color: selected
                              ? tint
                              : highContrast
                              ? buttonText
                              : buttonOutline,
                        ),
                        minimumSize: const Size(60, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        textStyle: theme.textTheme.labelLarge?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      child: Text(tr(context, done ? 'Done' : 'Missed')),
                    ),
                  ),
                );
              }

              final stacked = MediaQuery.textScalerOf(context).scale(14) > 20;
              final buttons = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  button(true),
                  const SizedBox(width: 6),
                  button(false),
                ],
              );
              return Column(
                key: isToday && p == Prayer.subuh
                    ? walkthroughTargets['prayer']
                    : null,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (stacked) ...[
                    details,
                    const SizedBox(height: 12),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: buttons,
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(child: details),
                        const SizedBox(width: 10),
                        buttons,
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> choosePrayerAction(
    DateTime day,
    Prayer prayer,
    bool done,
  ) async {
    final key = '${dateKey(day)}/${prayer.name}';
    if (!updatingPrayers.add(key)) return;
    setState(() => focusedPrayer = null);
    try {
      final journal = ref.read(journalProvider).requireValue;
      if (done &&
          journal.status(day, prayer) == PrayerStatus.missed &&
          journal.replacementFor(day, prayer) == null) {
        await completeDatedPrayer(day, prayer);
      } else {
        await act(
          () => controller.change((current) {
            final linked = current.replacementFor(day, prayer);
            final status = current.status(day, prayer);
            final selected = done
                ? status == PrayerStatus.performed || linked != null
                : status == PrayerStatus.missed && linked == null;
            final updated = linked == null ? current : current.undo(linked.id);
            return updated.setStatuses(day, {
              prayer: selected
                  ? PrayerStatus.unrecorded
                  : done
                  ? PrayerStatus.performed
                  : PrayerStatus.missed,
            }, ref.read(clockProvider)());
          }),
        );
      }
    } finally {
      updatingPrayers.remove(key);
      if (mounted) setState(() {});
    }
  }

  Widget historyPage(Journal j, Map<DateTime, int> pendingCounts) {
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final hasSelection =
        selectedDay != null &&
        !selectedDay!.isBefore(earliestJournalDay) &&
        selectedDay!.isBefore(today);
    final selected = hasSelection ? selectedDay! : yesterday;
    final tracked = j.days(today).toSet();
    final firstDay =
        !hasSelection && !tracked.any((day) => day.isBefore(today));
    final mint = MintPalette.of(context);
    void openToday() => setState(() {
      tab = 0;
      selectedDay = null;
    });
    final calendar = HistoryCalendar(
      selectedDate: firstDay ? today : selected,
      showSelection: !firstDay,
      today: today,
      pendingPrayerCounts: pendingCounts,
      exemptDays: tracked.where(j.fullyExempt).toSet(),
      completedDays: tracked
          .where(
            (day) => Prayer.values.every(
              (p) =>
                  j.status(day, p) == PrayerStatus.performed ||
                  j.replacementFor(day, p) != null,
            ),
          )
          .toSet(),
      onDateChanged: (date) {
        if (date.isBefore(today)) {
          setState(() {
            selectedDay = date;
            focusedPrayer = null;
          });
        }
      },
      onTodaySelected: openToday,
      dayColors: mint == null
          ? null
          : (day) => tracked.contains(day)
                ? [
                    for (final p in Prayer.values)
                      prayerColor(
                        mint,
                        j.status(day, p),
                        j.replacementFor(day, p) != null,
                      ),
                  ]
                : null,
    );
    return SingleChildScrollView(
      key: const ValueKey('history-page'),
      controller: historyScroll,
      padding: pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (mint == null)
            heading(
              'Your prayer journal',
              'Tracking since ${DateFormat.yMMMd(Localizations.localeOf(context).languageCode).format(j.startDate)}',
            ),
          if (firstDay)
            GlassCard(
              key: const ValueKey('history-first-day'),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.history_rounded),
                    const SizedBox(height: 12),
                    Text(
                      tr(
                        context,
                        'Your prayer history will appear here tomorrow.',
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr(
                        context,
                        'Record today’s prayers on Today. You can select an earlier date to add older records.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: openToday,
                      child: Text(tr(context, 'Go to Today')),
                    ),
                  ],
                ),
              ),
            ),
          if (mint != null)
            KeyedSubtree(key: historyCalendarKey, child: calendar)
          else
            GlassCard(key: historyCalendarKey, child: calendar),
          if (!firstDay) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                tr(
                  context,
                  DateFormat(
                    'EEEE, d MMMM',
                    Localizations.localeOf(context).languageCode,
                  ).format(selected),
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (selected.isBefore(j.startDate))
              Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  tr(
                    context,
                    'Optional history before tracking began. Saving a prayer adds '
                    'this day only; other earlier dates stay outside your totals.',
                  ),
                  style: TextStyle(fontSize: 12),
                ),
              ),
            for (final p in Prayer.values)
              Enter(
                key: ValueKey((selected, p)),
                enabled: hasSelection && focusedPrayer == null,
                offset: const Offset(0, 16),
                delay: p.index * 35,
                child: mint == null
                    ? prayerCard(j, selected, p)
                    : MintDayRow(
                        key: ValueKey(
                          'prayer-card-${dateKey(selected)}-${p.name}',
                        ),
                        prayerItem(j, selected, p),
                      ),
              ),
          ],
          if (mint != null) progressContent(j),
        ],
      ),
    );
  }

  EdgeInsets get pagePadding {
    final mint = MintPalette.of(context);
    return mint == null
        ? const EdgeInsets.all(20)
        : EdgeInsets.fromLTRB(
            mint.cards ? 14 : 20,
            0,
            mint.cards ? 14 : 20,
            20,
          );
  }

  /// A replacement from before dates were kept, which may cover a dated miss.
  static bool undated(QadaEntry entry) =>
      entry.missedDate == null && !entry.older;

  /// Older qada being saved, so quick taps cannot pass the last one.
  final makingUpOlder = {for (final p in Prayer.values) p: 0};

  VoidCallback? olderAction(Journal j, Prayer p) =>
      j.olderLeft(p) <= makingUpOlder[p]! ? null : () => makeUpOlder(p);

  Future<void> makeUpOlder(Prayer p) async {
    // A second tap can arrive before the button is redrawn.
    if (olderAction(ref.read(journalProvider).requireValue, p) == null) return;
    setState(() => makingUpOlder[p] = makingUpOlder[p]! + 1);
    await act(() async {
      try {
        await controller.makeUpOlder(p);
      } finally {
        makingUpOlder[p] = makingUpOlder[p]! - 1;
        if (mounted) setState(() {});
      }
      if (!mounted) return;
      qadaCompleted(() => controller.change((j) => j.undoOlder(p)));
    });
  }

  void qadaCompleted(Future<void> Function() undo) =>
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: const Duration(seconds: 4),
            content: Text(tr(context, 'Qada completed')),
            action: SnackBarAction(
              label: tr(context, 'Undo'),
              onPressed: () => act(undo),
            ),
          ),
        );

  Future<void> olderQada() => Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (context) => const OlderQadaPage()));

  Widget qadaPage(Journal j) => ListView(
    key: const ValueKey('qada-page'),
    padding: pagePadding,
    children: [
      MintPalette.of(context) == null ? qadaSummary(j) : mintQada(j),
      if (j.replacements.any(undated))
        GlassCard(
          child: ExpansionTile(
            title: Text(tr(context, 'Earlier records')),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  tr(
                    context,
                    'These replacements do not say which missed prayer they were for. When you make up a missed date, you can use one of them so that it is not counted twice.',
                  ),
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      replacementHistory(j),
      if (MintPalette.of(context) == null) ...[
        const SizedBox(height: 24),
        progressContent(j),
      ],
    ],
  );

  Future<void> undoLinkedReplacement(QadaEntry entry) async {
    if (await confirm(
      'Undo qada?',
      'This will reopen the missed prayer and restore one outstanding qada.',
      label: 'Undo',
    )) {
      await act(() => controller.change((j) => j.undo(entry.id)));
    }
  }

  Future<void> completeDatedPrayer(DateTime day, Prayer prayer) async {
    final j = ref.read(journalProvider).requireValue;
    final previous = j.replacements
        .where(
          (e) =>
              undated(e) &&
              e.prayer == prayer &&
              !dayOnly(e.completedAt.toLocal()).isBefore(dayOnly(day)),
        )
        .toList();
    final choice = previous.isEmpty && j.balance(prayer) > 0
        ? 'new'
        : await showDialog<String>(
            context: context,
            builder: (context) => SimpleDialog(
              title: Text(tr(context, 'Complete qada')),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    tr(
                      context,
                      'Already recorded this replacement? Use an existing entry to avoid counting it twice.',
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    tr(
                      context,
                      '${prayer.label} · ${DateFormat.yMMMd(Localizations.localeOf(context).languageCode).format(day)}',
                    ),
                  ),
                ),
                if (j.balance(prayer) > 0)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, 'new'),
                    child: Text(tr(context, 'Record new completion')),
                  ),
                for (final entry in previous)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, entry.id),
                    child: Text(
                      tr(
                        context,
                        'Use existing replacement: ${entry.quantity} × ${DateFormat.yMMMd(Localizations.localeOf(context).languageCode).format(entry.completedAt.toLocal())}',
                      ),
                    ),
                  ),
                if (j.balance(prayer) == 0 && previous.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      tr(
                        context,
                        'No balance is available for a new completion. Review earlier replacement entries first.',
                      ),
                    ),
                  ),
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context),
                  child: Text(tr(context, 'Cancel')),
                ),
              ],
            ),
          );
    if (choice == null) return;
    await act(() async {
      if (choice == 'new') {
        final id = await controller.completeMiss(day, prayer);
        if (!mounted) return;
        qadaCompleted(() => controller.change((j) => j.undo(id)));
      } else {
        await controller.linkReplacement(day, prayer, choice);
      }
    });
  }

  Future<void> showMissedPrayers(Prayer prayer) async {
    final journal = ref.read(journalProvider).requireValue;
    final dates =
        journal.records.entries
            .where(
              (row) =>
                  row.value[prayer] == PrayerStatus.missed &&
                  journal.replacementFor(parseDay(row.key), prayer) == null,
            )
            .map((row) => parseDay(row.key))
            .where((day) => !day.isAfter(today))
            .toList()
          ..sort((a, b) => b.compareTo(a));
    final date = await showDialog<DateTime>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
        title: Text(tr(context, '${prayer.label} · outstanding qada')),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (journal.replacements.any(
                (e) => e.prayer == prayer && undated(e),
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    tr(
                      context,
                      'Earlier unlinked replacements may already cover some dates. Link an existing replacement when recording Done.',
                    ),
                  ),
                ),
              if (dates.isEmpty)
                Text(tr(context, 'No dated missed prayers for this prayer.'))
              else
                SizedBox(
                  height:
                      (dates.length *
                              72.0 *
                              MediaQuery.textScalerOf(context).scale(16) /
                              16)
                          .clamp(64.0, MediaQuery.sizeOf(context).height * .45),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: dates.length,
                    itemBuilder: (context, index) {
                      final day = dates[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final compact =
                                constraints.maxWidth < 300 ||
                                MediaQuery.textScalerOf(context).scale(16) > 21;
                            final label = Text(
                              (compact
                                      ? DateFormat(
                                          'd MMM yyyy',
                                          Localizations.localeOf(
                                            context,
                                          ).languageCode,
                                        )
                                      : DateFormat.yMMMd(
                                          Localizations.localeOf(
                                            context,
                                          ).languageCode,
                                        ))
                                  .format(day),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            );
                            final open = ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth * .48,
                              ),
                              child: TextButton(
                                key: ValueKey(
                                  'open-miss-${dateKey(day)}-${prayer.name}',
                                ),
                                onPressed: () => Navigator.pop(context, day),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  minimumSize: const Size(64, 48),
                                ),
                                child: Text(
                                  tr(context, 'Open date'),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            );
                            return Row(
                              children: [
                                Expanded(child: label),
                                const SizedBox(width: 8),
                                open,
                              ],
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr(context, 'Close')),
          ),
        ],
      ),
    );
    if (date == null || !mounted) return;
    setState(() {
      selectedDay = date == today ? null : date;
      tab = date == today ? 0 : 2;
      focusedPrayer = (day: dateKey(date), prayer: prayer);
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || focusedPrayer != (day: dateKey(date), prayer: prayer)) {
      return;
    }
    final target = prayerKeys[prayer.index].currentContext;
    if (target == null || !target.mounted) return;
    await Scrollable.ensureVisible(
      target,
      alignment: .18,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
    if (mounted && focusedPrayer == (day: dateKey(date), prayer: prayer)) {
      prayerFocus[prayer.index].requestFocus();
    }
  }

  Widget qadaSummary(Journal j) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: Text(
          tr(context, 'Outstanding qada'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      for (final p in Prayer.values)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  p.label,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              OutlinedButton(
                key: ValueKey('qada-balance-${p.name}'),
                onPressed: () => showMissedPrayers(p),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(56, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: .5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: RollingText(
                  formatCount(context, j.balance(p)),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 10),
      if (Prayer.values.any((p) => j.olderLeft(p) > 0))
        GlassCard(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  olderTitle(context, j.startDate),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                for (final p in Prayer.values)
                  if (j.olderLeft(p) > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.label,
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                                // Without dated misses, the balance says it.
                                if (j.olderLeft(p) != j.balance(p))
                                  RollingText(
                                    tr(
                                      context,
                                      '${formatCount(context, j.olderLeft(p))} left',
                                    ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            key: ValueKey('older-made-up-${p.name}'),
                            onPressed: olderAction(j, p),
                            child: Text(tr(context, 'Made up')),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
      OutlinedButton(
        key: const ValueKey('older-qada'),
        onPressed: olderQada,
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 54)),
        child: OlderQadaLabel(
          entered: Prayer.values.any((p) => j.olderLeft(p) > 0),
        ),
      ),
      const SizedBox(height: 8),
    ],
  );

  Widget replacementHistory(Journal j) => GlassCard(
    child: ExpansionTile(
      title: Text(tr(context, 'Replacement history')),
      children: [
        if (j.replacements.isEmpty)
          ListTile(title: Text(tr(context, 'No replacements recorded yet.'))),
        for (final entry in j.replacements.reversed)
          ListTile(
            title: Text('${entry.prayer.label} × ${entry.quantity}'),
            subtitle: Text(
              tr(
                context,
                entry.older
                    ? 'Older qada · ${DateFormat.yMMMd(Localizations.localeOf(context).languageCode).format(entry.completedAt.toLocal())}'
                    : entry.missedDate == null
                    ? 'Earlier replacement · date not linked'
                    : 'For ${DateFormat.yMMMd(Localizations.localeOf(context).languageCode).format(entry.missedDate!)}',
              ),
            ),
            trailing: TextButton(
              onPressed: () async {
                if (entry.missedDate != null) {
                  await undoLinkedReplacement(entry);
                } else if (await confirm(
                  'Undo replacement?',
                  'This restores the recorded quantity to your outstanding balance.',
                  label: 'Undo',
                )) {
                  await act(() => controller.change((j) => j.undo(entry.id)));
                }
              },
              child: Text(tr(context, 'Undo')),
            ),
          ),
      ],
    ),
  );

  Widget progressContent(Journal j) {
    final month = DateTime(today.year, today.month);
    final week = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + 1,
    );
    Widget section(String title, DateTime from) {
      final days = j.days(today).where((day) => !day.isBefore(from)).toList();
      final performed = days.fold(
        0,
        (sum, day) =>
            sum +
            Prayer.values
                .where((p) => j.status(day, p) == PrayerStatus.performed)
                .length,
      );
      final full = days.where(j.fullyPerformed).length;
      final unresolved = days.fold(
        0,
        (sum, day) =>
            sum +
            Prayer.values
                .where((p) => j.status(day, p) == PrayerStatus.unrecorded)
                .length,
      );
      final replacements = j.replacements
          .where(
            (e) =>
                !dayOnly(e.completedAt.toLocal()).isBefore(from) &&
                !dayOnly(e.completedAt.toLocal()).isAfter(today),
          )
          .fold(0, (sum, e) => sum + e.quantity);
      if (MintPalette.of(context) != null) {
        return MintProgress(
          title: title,
          performed: performed,
          required: days.fold<int>(
            0,
            (n, day) => n + j.requiredPrayers(day).length,
          ),
          madeUp: replacements,
          unrecorded: unresolved,
          fullDays: full,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, title),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          metric(
            'Prayers performed',
            '$performed / ${days.fold<int>(0, (n, day) => n + j.requiredPrayers(day).length)}',
            detail: '$full fully completed days',
          ),
          metric('Qada replacements completed', '$replacements'),
          metric(
            'Unrecorded prayers',
            '$unresolved',
            detail: 'Includes today. These are not counted as missed.',
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (MintPalette.of(context) == null)
          heading(
            'Progress',
            'Reflect on your records, without scores or penalties.',
          ),
        section('This week · Monday onwards', week),
        const SizedBox(height: 16),
        section(
          DateFormat(
            'MMMM yyyy',
            Localizations.localeOf(context).languageCode,
          ).format(today),
          month,
        ),
      ],
    );
  }

  Future<void> addHomeWidget() async {
    final kind = await showModalBottomSheet<HomeWidgetKind>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .85,
          ),
          child: WidgetPicker(onPick: (kind) => Navigator.pop(context, kind)),
        ),
      ),
    );
    if (kind == null || await homeWidget.requestPin(kind) || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr(context, 'Add your prayer widget')),
        content: Text(
          tr(
            context,
            'Touch and hold an empty space on your home screen, choose Widgets, '
            'then find Qada Tracker. Drag the design you want onto your home '
            'screen. Tap a prayer to mark it done, and tap it again to undo.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr(context, 'Done')),
          ),
        ],
      ),
    );
  }

  Widget settingsPage(Journal j) => ListView(
    key: const ValueKey('settings-page'),
    padding: pagePadding,
    children: [
      SettingsGroup(
        title: 'Preferences',
        icon: Icons.tune_rounded,
        children: [
          SettingsItem(
            key: ValueKey('language-setting-${j.language.name}'),
            title: 'Language / Bahasa',
            icon: Icons.language_rounded,
            control: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: DropdownButtonFormField<AppLanguage>(
                key: const ValueKey('app-language'),
                initialValue: j.language,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                isExpanded: true,
                itemHeight: null,
                borderRadius: BorderRadius.circular(22),
                dropdownColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHigh,
                icon: const Icon(Icons.expand_more_rounded),
                selectedItemBuilder: (context) => [
                  for (final language in AppLanguage.values)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        language == AppLanguage.en
                            ? 'English'
                            : 'Bahasa Melayu',
                      ),
                    ),
                ],
                items: [
                  for (final language in AppLanguage.values)
                    DropdownMenuItem(
                      value: language,
                      child: Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 58),
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: language == j.language
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                language == AppLanguage.en
                                    ? 'English'
                                    : 'Bahasa Melayu',
                              ),
                            ),
                            if (language == j.language)
                              const Icon(Icons.check_rounded, size: 20),
                          ],
                        ),
                      ),
                    ),
                ],
                onChanged: (language) {
                  if (language != null) {
                    act(
                      () =>
                          controller.change((j) => j.copy(language: language)),
                    );
                  }
                },
              ),
            ),
          ),
          SettingsItem(
            title: 'Appearance',
            icon: Icons.palette_outlined,
            description:
                '${tr(context, styleLabels[j.style]!)} · ${tr(context, combinations[j.color]!.label)}',
            onTap: appearanceSettings,
          ),
          SwitchListTile(
            key: const ValueKey('dark-mode-setting'),
            secondary: const SettingsIcon(Icons.dark_mode_outlined),
            title: Text(tr(context, 'Dark mode')),
            subtitle: Text(
              tr(context, 'Softer tones for your evening check-in.'),
            ),
            value: Theme.of(context).brightness == Brightness.dark,
            onChanged: (_) => toggleTheme(),
          ),
        ],
      ),
      SettingsGroup(
        title: 'Prayer & tracking',
        icon: Icons.mosque_outlined,
        children: [
          SettingsItem(
            title: 'Prayer times & location',
            icon: Icons.schedule_rounded,
            description: j.prayerTimes.place.label,
            onTap: prayerTimeSettings,
          ),
          SettingsItem(
            title: 'Menstrual period & tracking pause',
            icon: Icons.pause_circle_outline,
            description:
                'Set your menstrual period dates so prayers are excluded from tracking and qada.',
            onTap: trackingSettings,
          ),
        ],
      ),
      const ReminderSettings(),
      SettingsGroup(
        title: 'Backups',
        icon: Icons.backup_outlined,
        children: [
          SettingsItem(
            title: 'Export backup',
            icon: Icons.file_upload_outlined,
            description: switch (ref.watch(lastExportProvider).asData?.value) {
              final exported? =>
                'Last exported ${DateFormat('d MMM yyyy', Localizations.localeOf(context).languageCode).format(exported)}',
              null => 'Save a copy of your journal and settings.',
            },
            enabled: !fileBusy,
            onTap: exportBackup,
          ),
          SettingsItem(
            title: 'Restore backup',
            icon: Icons.file_download_outlined,
            description: 'Replace this journal with a saved backup.',
            enabled: !fileBusy,
            onTap: importBackup,
          ),
          if (ref.watch(safetyCopyProvider).asData?.value case final copy?)
            SettingsItem(
              title: 'Undo last restore',
              icon: Icons.history_rounded,
              description:
                  'Bring back the journal replaced on ${DateFormat.yMMMd(j.language.name).add_jm().format(copy.savedAt)}.',
              enabled: !fileBusy,
              onTap: () => undoRestore(copy.journal),
            ),
          if (homeWidget.supported)
            const SettingsItem(
              title: 'Automatic backup',
              icon: Icons.cloud_done_outlined,
              description:
                  'When phone backup is on, Android saves your records to your Google account and can restore them after a reinstall.',
            ),
          if (j.records.isNotEmpty)
            if (ref.watch(browserStorageKeptProvider).asData?.value
                case final kept?)
              SettingsItem(
                title: 'Records in this browser',
                icon: Icons.storage_rounded,
                description: kept
                    ? 'This browser keeps your records until you clear its data.'
                    : 'This browser may clear your records if you do not open the app for a while. Export a backup regularly.',
              ),
        ],
      ),
      SettingsGroup(
        title: 'Tools & help',
        icon: Icons.help_outline_rounded,
        children: [
          if (homeWidget.supported)
            SettingsItem(
              title: 'Home-screen widgets',
              icon: Icons.widgets_outlined,
              description:
                  'Five designs. Mark prayers without opening the app.',
              onTap: addHomeWidget,
            ),
          SettingsItem(
            title: 'App walkthrough',
            icon: Icons.explore_outlined,
            description: 'A guided tour of the screens and controls.',
            onTap: startWalkthrough,
          ),
          if (kIsWeb)
            SettingsItem(
              title: 'Privacy & data',
              icon: Icons.privacy_tip_outlined,
              description:
                  'Learn where records are stored and how to remove them.',
              onTap: () => openWebPrivacy(j.language == AppLanguage.ms),
            ),
          SettingsItem(
            title: 'About',
            icon: Icons.info_outline_rounded,
            description: 'Disclaimer, privacy, and licenses.',
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (context) => const AboutPage()),
            ),
          ),
        ],
      ),
    ],
  );

  Future<void> exportBackup() async {
    if (fileBusy) return;
    setState(() => fileBusy = true);
    await act(() async {
      // Include native widget marks even if its UI-change event is still queued.
      await controller.reload();
      if (!mounted) return;
      final saved = await ref
          .read(backupFilesProvider)
          .write(
            'qada-backup-${dateKey(today)}.json',
            ref.read(journalProvider).requireValue.export(),
          );
      if (saved) {
        unawaited(ref.read(lastExportProvider.notifier).exported());
        notify('Backup exported. Keep it somewhere safe.');
      }
    });
    if (mounted) setState(() => fileBusy = false);
  }

  void notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 4),
          content: Text(tr(context, message)),
        ),
      );
  }

  /// Saves the stored text as it is when the journal cannot be opened.
  Future<void> saveStoredCopy() async {
    if (fileBusy) return;
    setState(() => fileBusy = true);
    await act(() async {
      final stored = await (await ref.read(
        databaseProvider.future,
      )).rawJournal();
      if (stored == null) throw StateError('No stored journal was found.');
      final saved = await ref
          .read(backupFilesProvider)
          .write('qada-recovery-${dateKey(today)}.json', stored);
      if (saved) notify('Copy saved. Keep it somewhere safe.');
    });
    if (mounted) setState(() => fileBusy = false);
  }

  Future<void> undoRestore(Journal previous) async {
    if (fileBusy) return;
    setState(() => fileBusy = true);
    await act(() async {
      if (!await confirm(
        'Undo last restore?',
        'Bring back ${previous.records.length} recorded days and ${previous.replacements.length} replacement entries? The current journal is kept, so you can switch back.',
        label: 'Bring back',
      )) {
        return;
      }
      await controller.restore(previous);
      if (mounted) setState(() => selectedDay = null);
      notify('Previous journal is back.');
    });
    if (mounted) setState(() => fileBusy = false);
  }

  Future<void> importBackup() async {
    if (fileBusy) return;
    setState(() => fileBusy = true);
    await act(() async {
      final contents = await ref.read(backupFilesProvider).read();
      if (contents == null) return;
      final validated = Journal.decodeBackup(contents);
      if (!mounted ||
          !await confirm(
            'Replace your journal?',
            'Restore ${validated.records.length} recorded days and ${validated.replacements.length} replacement entries? All current records and settings will be replaced. You can undo this in Settings.',
            label: 'Replace and restore',
          )) {
        return;
      }
      await controller.restore(validated);
      if (mounted) setState(() => selectedDay = null);
      notify('Backup restored.');
    });
    if (mounted) setState(() => fileBusy = false);
  }
}
