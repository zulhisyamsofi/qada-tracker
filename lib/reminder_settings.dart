import 'localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'controller.dart';
import 'model.dart';
import 'prayer_times_controller.dart';
import 'reminders.dart';
import 'ui/settings_group.dart';

/// The three reminder preferences and their shared Android access controls.
class ReminderSettings extends ConsumerStatefulWidget {
  const ReminderSettings({super.key});
  @override
  ConsumerState<ReminderSettings> createState() => _ReminderSettingsState();
}

class _ReminderSettingsState extends ConsumerState<ReminderSettings> {
  bool busy = false;
  Future<void> action(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              persist: false,
              duration: const Duration(seconds: 4),
              content: Text(
                tr(
                  context,
                  error is FormatException
                      ? error.message
                      : 'Unable to update notification settings. Please try again.',
                ),
              ),
            ),
          );
      }
    } finally {
      if (mounted) {
        ref.invalidate(reminderAccessProvider);
        setState(() => busy = false);
      }
    }
  }

  Future<void> daily(bool enabled) => action(() async {
    final service = ref.read(reminderServiceProvider);
    if (enabled && !await service.requestNotifications()) {
      throw const FormatException(
        'Notifications are blocked. Enable them in Android notification settings.',
      );
    }
    if (!mounted) return;
    await ref
        .read(journalProvider.notifier)
        .change((j) => j.copy(reminderEnabled: enabled));
  });

  Future<void> checks(bool enabled) => action(() async {
    final service = ref.read(reminderServiceProvider);
    if (enabled && !await service.requestNotifications()) {
      throw const FormatException(
        'Notifications are blocked. Enable them in Android notification settings.',
      );
    }
    if (!mounted) return;
    await ref
        .read(journalProvider.notifier)
        .change(
          (j) => j.copy(prayerTimes: j.prayerTimes.copy(checks: enabled)),
        );
  });

  Future<void> chooseDailyTime() async {
    final minutes = ref.read(journalProvider).requireValue.reminderMinutes;
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      helpText: tr(context, 'Daily check-in time'),
    );
    if (selected == null || !mounted) return;
    await action(
      () => ref
          .read(journalProvider.notifier)
          .change(
            (j) =>
                j.copy(reminderMinutes: selected.hour * 60 + selected.minute),
          ),
    );
  }

  Future<void> prayer(Prayer p, bool enabled) => action(() async {
    await ref.read(journalProvider.notifier).change((j) {
      final bit = 1 << p.index;
      final mask = enabled
          ? j.prayerTimes.notificationMask | bit
          : j.prayerTimes.notificationMask & ~bit;
      return j.copy(prayerTimes: j.prayerTimes.copy(notificationMask: mask));
    });
    await ref.read(reminderServiceProvider).syncPrayerTimes();
  });

  @override
  Widget build(BuildContext context) {
    final j = ref.watch(journalProvider).requireValue;
    final service = ref.watch(reminderServiceProvider);
    final access = ref.watch(reminderAccessProvider).asData?.value;
    final enabled =
        j.reminderEnabled ||
        j.prayerTimes.notifications ||
        j.prayerTimes.checks;
    final dailyTime = TimeOfDay(
      hour: j.reminderMinutes ~/ 60,
      minute: j.reminderMinutes % 60,
    ).format(context);
    final notificationBlocked =
        service.supported &&
        enabled &&
        access != null &&
        (!(access.appNotifications ?? access.notifications) ||
            (j.prayerTimes.notifications &&
                access.prayerTimesNotifications == false) ||
            (j.prayerTimes.checks && access.checkNotifications == false) ||
            (j.reminderEnabled && !access.notifications));
    final statusMessages = <String>[
      if (j.prayerTimes.notifications && j.prayerTimes.notificationMask == 0)
        'No prayer alerts selected.',
      if (!service.supported) 'Reminders are available on Android.',
      if (!enabled) 'All reminders are off.',
      if (access?.error != null) access!.error!,
      if (enabled &&
          access != null &&
          !(access.appNotifications ?? access.notifications))
        'Android notification permission is blocked.',
      if (j.prayerTimes.notifications &&
          access?.prayerTimesNotifications == false)
        'The Prayer times notification channel is blocked.',
      if (j.prayerTimes.checks && access?.checkNotifications == false)
        'Unmarked prayer reminders are blocked in Android settings.',
      if (j.reminderEnabled && access != null && !access.notifications)
        'Daily check-in notifications are blocked in Android settings.',
      if (enabled && access != null && !access.exactAlarms)
        'Allow alarms & reminders for on-time delivery. Android may delay or skip inexact alerts.',
    ];
    return SettingsGroup(
      key: const ValueKey('notification-settings-group'),
      title: 'Notifications',
      icon: Icons.notifications_outlined,
      children: [
        SwitchListTile(
          key: const ValueKey('prayer-notifications-toggle'),
          secondary: const SettingsIcon(Icons.notifications_active_outlined),
          title: Text(tr(context, 'Prayer-time notifications')),
          subtitle: Text(tr(context, 'Alerts for your selected prayers.')),
          value: j.prayerTimes.notifications,
          onChanged: busy || !service.supported
              ? null
              : (value) => action(
                  () => updatePrayerNotifications(ref, enabled: value),
                ),
        ),
        SwitchListTile(
          key: const ValueKey('prayer-check-toggle'),
          secondary: const SettingsIcon(Icons.help_outline_rounded),
          title: Text(tr(context, 'Unmarked prayer reminder')),
          subtitle: Text(
            tr(
              context,
              '15 minutes before a prayer’s time ends, or before midnight for Isyak, if you haven’t marked it.',
            ),
          ),
          value: j.prayerTimes.checks,
          onChanged: busy || !service.supported ? null : checks,
        ),
        SwitchListTile(
          key: const ValueKey('daily-check-in-toggle'),
          secondary: const SettingsIcon(Icons.notification_important_outlined),
          title: Text(tr(context, 'Daily check-in reminder')),
          subtitle: Text(
            tr(
              context,
              '$dailyTime · if any of today’s prayers are still unrecorded.',
            ),
          ),
          value: j.reminderEnabled,
          onChanged: busy || !service.supported ? null : daily,
        ),
        ListTile(
          key: const ValueKey('daily-reminder-time'),
          leading: const SettingsIcon(Icons.schedule_outlined),
          title: Text(tr(context, 'Daily check-in time')),
          subtitle: Text(tr(context, '$dailyTime · phone local time')),
          trailing: const Icon(Icons.chevron_right),
          onTap: busy || !service.supported ? null : chooseDailyTime,
        ),
        if (j.prayerTimes.notifications) ...[
          SettingsItem(
            title: 'Notify me for',
            icon: Icons.checklist_rounded,
            control: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in Prayer.values)
                    FilterChip(
                      key: ValueKey('prayer-alert-${p.name}'),
                      label: Text(tr(context, p.label)),
                      selected:
                          (j.prayerTimes.notificationMask & (1 << p.index)) !=
                          0,
                      onSelected: busy || !service.supported
                          ? null
                          : (enabled) => prayer(p, enabled),
                    ),
                ],
              ),
            ),
          ),
        ],
        if (statusMessages.isNotEmpty)
          SettingsItem(
            title: 'Notification status',
            icon: Icons.info_outline_rounded,
            control: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final message in statusMessages)
                  Text(tr(context, message)),
              ],
            ),
          ),
        if (notificationBlocked)
          SettingsItem(
            title: 'Android notification settings',
            icon: Icons.settings_outlined,
            onTap: busy ? null : () => action(service.openNotificationSettings),
          ),
        if (service.supported && enabled && access?.exactAlarms == false)
          SettingsItem(
            title: 'Allow alarms & reminders',
            icon: Icons.alarm_rounded,
            onTap: busy ? null : () => action(service.openAlarmSettings),
          ),
      ],
    );
  }
}
