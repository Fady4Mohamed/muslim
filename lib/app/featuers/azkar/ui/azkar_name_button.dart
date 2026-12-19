import 'package:flutter/material.dart';
import 'package:muslim/app/shared/design.dart';
import '../journal.dart';
import '../models/azkar_names_model.dart';
import 'azkar_page.dart';
import 'labels.dart';
import 'reading_progress.dart';

class AzkarNameButton extends StatelessWidget {
  const AzkarNameButton(
      {super.key,
      required this.model,
      required this.journal,
      required this.onReturn});
  final AzkarNamesModel model;
  final Journal journal;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final id = model.id!;
    final daily = id == 1 || id == 2;
    final position = journal.progress('reader.$id');
    final days = journal.streak(id);
    final done = journal.done(id);
    final status = [
      if (days > 0) streakLabel(context, days),
      if (done)
        context.tr('تمّ اليوم', 'Done today')
      else if (position > 0)
        context.tr('متابعة القراءة', 'Resume')
      else if (daily)
        context.tr('ابدأ القراءة', 'Start reading'),
    ].join('  ·  ');
    return TweenAnimationBuilder<double>(
      duration: Duration(
          milliseconds:
              MediaQuery.disableAnimationsOf(context) ? 0 : 200 + id * 26),
      tween: Tween(begin: 0, end: 1),
      builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
              offset: Offset(0, 12 * (1 - t)), child: child)),
      child: Padding(
        padding: EdgeInsets.only(bottom: daily ? 8 : 0),
        child: Material(
          color: daily ? colors.surfaceContainerLow : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => AzkarPage(id: id, title: model.name!)));
              onReturn();
            },
            child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: daily ? 14 : 2, vertical: daily ? 14 : 12),
                child: Column(children: [
                  Row(children: [
                    CircleAvatar(
                        radius: 21,
                        backgroundColor: id == 1
                            ? colors.tertiaryContainer
                            : colors.secondaryContainer,
                        child: Icon(
                            switch (id) {
                              1 => Icons.wb_sunny_outlined,
                              2 => Icons.nights_stay_outlined,
                              3 => Icons.alarm_rounded,
                              4 => Icons.water_drop_outlined,
                              5 => Icons.campaign_outlined,
                              6 => Icons.bedtime_outlined,
                              7 => Icons.restaurant_rounded,
                              8 => Icons.mosque_outlined,
                              9 => Icons.login_rounded,
                              10 => Icons.logout_rounded,
                              11 => Icons.wash_outlined,
                              _ => Icons.menu_book_outlined,
                            },
                            size: 22,
                            color: id == 1
                                ? colors.onTertiaryContainer
                                : colors.onSecondaryContainer)),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(sectionTitle(context, id, model.name!),
                              style: TextStyle(
                                  fontSize: daily ? 16 : 15,
                                  fontWeight: daily
                                      ? FontWeight.w600
                                      : FontWeight.w500)),
                          if (status.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(status,
                                style: TextStyle(
                                    fontSize: 13,
                                    height: 1.5,
                                    color: colors.onSurfaceVariant)),
                          ],
                          if (daily && !done)
                            ReadingWindowHint(id, hasStreak: days > 0)
                        ])),
                    const SizedBox(width: 8),
                    Icon(
                        done
                            ? Icons.check_circle_rounded
                            : Icons.arrow_forward_ios_rounded,
                        size: done ? 22 : 15,
                        color: done ? colors.primary : colors.onSurfaceVariant),
                  ]),
                  if (daily) ...[
                    const SizedBox(height: 12),
                    ReadingWeek(journal, id),
                  ]
                ])),
          ),
        ),
      ),
    );
  }
}
