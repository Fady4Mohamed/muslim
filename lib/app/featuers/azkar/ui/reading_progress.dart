import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:muslim/app/shared/design.dart';
import '../../notification/data/repositories/notification_repo_impl.dart';
import '../journal.dart';
import 'labels.dart';

class StreakBadge extends StatelessWidget {
  const StreakBadge(this.days, {super.key});
  final int days;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final gold = colors.brightness == Brightness.dark
        ? const Color(0xffffd47d)
        : const Color(0xff855100);
    final label = streakLabel(context, days);
    return Semantics(
        label: label,
        excludeSemantics: true,
        child: DecoratedBox(
            decoration: BoxDecoration(
                color: gold.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(16)),
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                      days % 7 == 0
                          ? Icons.emoji_events_rounded
                          : Icons.local_fire_department_rounded,
                      size: 16,
                      color: gold),
                  const SizedBox(width: 3),
                  Text('$days',
                      style: TextStyle(
                          color: gold,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ]))));
  }
}

class DailyPracticeHeader extends StatelessWidget {
  const DailyPracticeHeader(this.journal, {super.key});
  final Journal journal;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = journal.dailyCount;
    return Row(children: [
      Expanded(
        child: Text(
            count == 2
                ? context.tr('اكتمل وِرد اليوم', 'Both readings complete')
                : context.tr('وِرد اليوم', 'Daily practice'),
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600)),
      ),
      const SizedBox(width: 8),
      ContentEntrance(
        key: ValueKey(count),
        distance: 3,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox.square(
              dimension: 26,
              child: Stack(alignment: Alignment.center, children: [
                TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: count / 2),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 460),
                    curve: Curves.easeOutCubic,
                    builder: (_, progress, __) => CircularProgressIndicator(
                        strokeWidth: 2.5,
                        value: progress,
                        strokeCap: StrokeCap.round,
                        backgroundColor: theme.colorScheme.outlineVariant)),
                Icon(
                    count == 2
                        ? Icons.emoji_events_rounded
                        : Icons.star_rounded,
                    size: 16,
                    color: theme.colorScheme.primary),
              ])),
          const SizedBox(width: 9),
          Text('$count/2',
              textDirection: TextDirection.ltr,
              style: theme.textTheme.labelLarge
                  ?.copyWith(color: theme.colorScheme.primary)),
        ]),
      ),
    ]);
  }
}

/// Each circle is a local calendar day, ending with today in reading order.
class ReadingWeek extends StatelessWidget {
  const ReadingWeek(this.journal, this.id, {super.key});
  final Journal journal;
  final int id;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final locale = MaterialLocalizations.of(context);
    final read = journal.readingWeek(id);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    Widget slot(int day) {
      final date = DateTime.fromMillisecondsSinceEpoch(
          day * Duration.millisecondsPerDay,
          isUtc: true);
      final filled = read.contains(day);
      final today = day == journal.day;
      return Semantics(
        label: locale.formatMediumDate(date),
        checked: filled,
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: duration,
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? colors.primary : colors.surfaceContainer,
              border:
                  today ? Border.all(color: colors.primary, width: 1.5) : null),
          child: filled
              ? Icon(Icons.check_rounded, size: 16, color: colors.onPrimary)
              : Text(locale.narrowWeekdays[date.weekday % 7],
                  style: TextStyle(
                      height: 1.15,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: today ? colors.primary : colors.onSurfaceVariant)),
        ),
      );
    }

    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      for (var day = journal.day - 6; day <= journal.day; day++)
        Flexible(child: slot(day)),
    ]);
  }
}

class ReadingWindowHint extends StatefulWidget {
  const ReadingWindowHint(this.id, {super.key, required this.hasStreak});
  final int id;
  final bool hasStreak;
  @override
  State<ReadingWindowHint> createState() => _ReadingWindowHintState();
}

class _ReadingWindowHintState extends State<ReadingWindowHint> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<NotificationRepoImpl?>();
    if (repo == null) return const SizedBox.shrink();
    return ListenableBuilder(
        listenable: repo.updates,
        builder: (context, _) {
          _timer?.cancel();
          final now = DateTime.now();
          final late = DateTime(now.year, now.month, now.day, 22);
          if (widget.hasStreak && !now.isBefore(late)) {
            return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    context.tr('أكمل القراءة قبل منتصف الليل للحفاظ على تتابعك',
                        'Finish before midnight to keep your streak'),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary)));
          }
          final start = repo.azkarWindowStart(widget.id);
          final end = repo.azkarWindowEnd(widget.id);
          if (start == null || end == null || !end.isAfter(now)) {
            if (widget.hasStreak) {
              _timer = Timer(late.difference(now), () => setState(() {}));
            }
            return const SizedBox.shrink();
          }
          final remaining = end.difference(now);
          final warning = end.subtract(const Duration(minutes: 15));
          final from = start.isAfter(warning) ? start : warning;
          final minutes = (remaining.inMilliseconds / 60000).ceil();
          final nextChange = now.isBefore(from)
              ? from
              : end.subtract(Duration(minutes: minutes - 1));
          final next =
              widget.hasStreak && late.isBefore(nextChange) ? late : nextChange;
          _timer = Timer(next.difference(now), () => setState(() {}));
          if (now.isBefore(from)) return const SizedBox.shrink();
          final label = widget.id == 1
              ? context.tr('الشروق بعد $minutes د', 'Sunrise in $minutes min')
              : context.tr('المغرب بعد $minutes د', 'Maghrib in $minutes min');
          return Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(label,
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.primary)),
          );
        });
  }
}
