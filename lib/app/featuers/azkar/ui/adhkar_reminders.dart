import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:muslim/app/shared/design.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../notification/data/repositories/notification_repo_impl.dart';

class AdhkarRemindersButton extends StatelessWidget {
  const AdhkarRemindersButton({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<NotificationRepoImpl?>();
    if (repo == null) return const SizedBox.shrink();
    return ListenableBuilder(
        listenable: repo.updates,
        builder: (context, _) => IconButton(
              tooltip: context.tr('تذكيرات الأذكار', 'Adhkar reminders'),
              icon: Icon(repo.morning || repo.evening
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined),
              onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => _Reminders(repo)),
            ));
  }
}

class _Reminders extends StatelessWidget {
  const _Reminders(this.repo);
  final NotificationRepoImpl repo;

  Future<void> _settings(BuildContext context) async {
    try {
      if (!repo.allowed || repo.azkarBlocked) {
        if (!await openAppSettings()) throw StateError('Settings unavailable');
      } else {
        await repo.android?.requestExactAlarmsPermission();
        await repo.sync();
      }
    } catch (_) {
      if (context.mounted) {
        showNotice(
            context,
            context.tr('افتح إعدادات التطبيق من الهاتف.',
                'Open app settings on your phone.'),
            error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: ListenableBuilder(
          listenable: repo.updates,
          builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                      child: Text(
                          context.tr('تذكيرات الأذكار', 'Adhkar reminders'),
                          style: theme.textTheme.titleLarge)),
                  const CloseButton(),
                ]),
                const SizedBox(height: 8),
                Text(context.tr(
                    'إذا لم تُتمّ القراءة، نذكّرك قبل الشروق أو المغرب بـ ١٥ دقيقة، وعند العاشرة مساءً إذا كانت سلسلتك على وشك الانقطاع.',
                    'If you haven’t finished, we’ll remind you 15 minutes before sunrise or Maghrib. You’ll get a final reminder at 10 PM if a streak is at risk.')),
                const SizedBox(height: 12),
                for (final id in [1, 2]) ...[
                  if (id == 2) const Divider(),
                  SwitchListTile.adaptive(
                    key: ValueKey('adhkar-reminder-$id'),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    activeTrackColor: theme.colorScheme.primary,
                    title: Text(id == 1
                        ? context.tr('أذكار الصباح', 'Morning adhkar')
                        : context.tr('أذكار المساء', 'Evening adhkar')),
                    subtitle: Text(id == 1
                        ? context.tr(
                            'بعد الفجر بـ ١٥ دقيقة', '15 minutes after Fajr')
                        : context.tr(
                            'بعد العصر بـ ١٥ دقيقة', '15 minutes after Asr')),
                    value: id == 1 ? repo.morning : repo.evening,
                    onChanged: repo.busy || !repo.isInitialized
                        ? null
                        : (on) => repo.setAzkarReminder(id, on),
                  )
                ],
                const SizedBox(height: 8),
                Text(
                    repo.busy
                        ? context.tr(
                            'جارٍ تحديث التذكيرات…', 'Updating reminders…')
                        : repo.azkarStatus(context.english),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                if ((repo.morning || repo.evening) &&
                    (!repo.allowed || repo.azkarBlocked || !repo.exact))
                  TextButton(
                      onPressed: repo.busy ? null : () => _settings(context),
                      child: Text(context.tr('فتح الإعدادات', 'Open settings')))
              ]),
        ),
      ),
    );
  }
}
