import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:muslim/app/shared/design.dart';
import '../data/repositories/notification_repo_impl.dart';

class PrayerAlertsTile extends StatefulWidget {
  const PrayerAlertsTile({super.key});
  @override
  State<PrayerAlertsTile> createState() => _PrayerAlertsTileState();
}

class _PrayerAlertsTileState extends State<PrayerAlertsTile> {
  late final repo = context.read<NotificationRepoImpl>();
  late final AppLifecycleListener listener;
  bool awaitingSettings = false;

  @override
  void initState() {
    super.initState();
    listener = AppLifecycleListener(onResume: () {
      if (awaitingSettings) {
        awaitingSettings = false;
        repo.sync();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !repo.busy && !repo.isInitialized) repo.sync();
    });
  }

  @override
  void dispose() {
    listener.dispose();
    super.dispose();
  }

  String message(AlertIssue issue) => switch (issue) {
        AlertIssue.notifications => context.tr(
            'فعّل إشعارات التطبيق وتنبيهات الأذان في إعدادات الهاتف.',
            'Allow app notifications and Athan alerts in phone settings.'),
        AlertIssue.muted => context.tr(
            'فعّل الصوت لإشعارات الأذان في إعدادات الهاتف.',
            'Turn on sound for Athan notifications in phone settings.'),
        AlertIssue.customTone => context.tr(
            'نغمة الأذان تغيّرت. استعد الصوت الأصلي من إعدادات الإشعارات.',
            'The Athan channel uses a different tone. Restore its original sound in notification settings.'),
        AlertIssue.exactAlarm => context.tr(
            'اسمح بالمنبهات الدقيقة لتلقي التنبيهات في موعدها.',
            'Allow exact alarms to receive prayer alerts on time.'),
      };

  Future<void> resolve(AlertIssue issue) async {
    try {
      if (issue == AlertIssue.exactAlarm) {
        await repo.android?.requestExactAlarmsPermission();
        await repo.sync();
        if (mounted && !repo.exact) {
          showNotice(context, message(issue), error: true);
        }
      } else {
        awaitingSettings = true;
        if (!await openAppSettings()) throw StateError('Settings unavailable');
      }
    } catch (_) {
      awaitingSettings = false;
      if (mounted) {
        showNotice(
            context,
            context.tr('افتح إعدادات التطبيق من الهاتف.',
                'Open app settings on your phone.'),
            error: true);
      }
    }
  }

  String action(AlertIssue issue) => switch (issue) {
        AlertIssue.exactAlarm => context.tr('المنبهات الدقيقة', 'Exact alarms'),
        _ => context.tr('فتح الإعدادات', 'Open settings'),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListenableBuilder(
        listenable: repo.updates,
        builder: (context, _) {
          final busy = repo.busy;
          final issue = !repo.allowed
              ? AlertIssue.notifications
              : (repo.athan ? repo.soundIssue : null) ??
                  (repo.reminder && repo.reminderBlocked
                      ? AlertIssue.notifications
                      : !repo.exact
                          ? AlertIssue.exactAlarm
                          : null);
          return Card(
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(context.tr('تنبيهات الصلاة', 'Prayer alerts'),
                            style: theme.textTheme.titleMedium),
                        const SizedBox(height: 6),
                        AnimatedSize(
                            alignment: AlignmentDirectional.topStart,
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            child: Text(
                                busy
                                    ? context.tr('جارٍ تحديث التنبيهات…',
                                        'Updating alerts…')
                                    : repo.statusText(context.english),
                                style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant))),
                        const SizedBox(height: 12),
                        SwitchListTile.adaptive(
                            activeTrackColor: colors.primary,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            secondary: Icon(Icons.volume_up_rounded,
                                color: colors.primary),
                            title: Text(context.tr('الأذان عند دخول الوقت',
                                'Athan at prayer time')),
                            value: repo.athan,
                            onChanged:
                                busy ? null : (v) => repo.sync(sound: v)),
                        const Divider(height: 1),
                        SwitchListTile.adaptive(
                            activeTrackColor: colors.primary,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            secondary: Icon(Icons.notifications_none_rounded,
                                color: colors.primary),
                            title: Text(context.tr(
                                'تذكير قبل الصلاة بخمس دقائق',
                                'Five-minute reminder')),
                            value: repo.reminder,
                            onChanged:
                                busy ? null : (v) => repo.sync(early: v)),
                        if (issue != null && (repo.athan || repo.reminder))
                          Container(
                              decoration: BoxDecoration(
                                  color: colors.secondaryContainer,
                                  borderRadius: BorderRadius.circular(16)),
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        repo.allowed &&
                                                repo.reminderBlocked &&
                                                issue ==
                                                    AlertIssue.notifications
                                            ? context.tr(
                                                'فعّل إشعارات التذكير قبل الصلاة.',
                                                'Enable prayer reminder notifications.')
                                            : message(issue),
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                                color: colors
                                                    .onSecondaryContainer)),
                                    TextButton(
                                        onPressed:
                                            busy ? null : () => resolve(issue),
                                        child: Text(action(issue))),
                                  ])),
                      ])));
        });
  }
}
