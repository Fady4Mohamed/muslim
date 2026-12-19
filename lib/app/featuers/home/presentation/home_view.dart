import 'package:flutter/material.dart';
import '../../../shared/design.dart';
import '../../azkar/journal.dart';
import '../../azkar/ui/azkar_page.dart';
import '../../azkar/ui/daily_zikr_card.dart';
import '../../azkar/ui/reading_progress.dart';
import '../../azkar/ui/tasbih_view.dart';
import '../../prayer/presentation/view/prayer_view.dart';
import '../../quran/quran_view.dart';

class HomeView extends StatelessWidget {
  const HomeView({super.key, this.onPrayers});
  final VoidCallback? onPrayers;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
          toolbarHeight: 78,
          titleSpacing: 20,
          title: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset('assets/icons/muslim_mark.png',
                  width: 38, height: 38, excludeFromSemantics: true),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(context.tr('مُسْلِم', 'Muslim'),
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  Today(
                      builder: (_) => Text(
                          MaterialLocalizations.of(context)
                              .formatFullDate(DateTime.now()),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant))),
                ])),
          ]),
          actions: const [
            HeaderButtons(child: SettingsButton()),
            SizedBox(width: 10)
          ]),
      body: SafeArea(
          bottom: false,
          top: false,
          child: ListView(
            key: const PageStorageKey('home'),
            padding: EdgeInsets.fromLTRB(
                20, 8, 20, MediaQuery.paddingOf(context).bottom + 24),
            children: [
              PrayerPanel(
                  onTap: onPrayers ??
                      () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const PrayerView()))),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(
                    child: Text(context.tr('وِرد اليوم', 'Daily reading'),
                        style: theme.textTheme.titleLarge)),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const TasbihView())),
                  icon: const Icon(Icons.filter_vintage_outlined, size: 20),
                  label: Text(context.tr('السبحة', 'Tasbih')),
                ),
              ]),
              const SizedBox(height: 8),
              const DailySurahCard(),
              const SizedBox(height: 12),
              const DailyZikrCard(),
              const SizedBox(height: 12),
              const _DailyAdhkar(),
            ],
          )),
    );
  }
}

class _DailyAdhkar extends StatefulWidget {
  const _DailyAdhkar();
  @override
  State<_DailyAdhkar> createState() => _DailyAdhkarState();
}

class _DailyAdhkarState extends State<_DailyAdhkar> {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Today(
        showStreaks: true,
        builder: (journal) => Card(
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
                child: Row(children: [
              for (final id in [1, 2]) ...[
                if (id == 2)
                  const VerticalDivider(indent: 18, endIndent: 18, width: 1),
                Expanded(
                    child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () async {
                          await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => AzkarPage(
                                      id: id,
                                      title: id == 1
                                          ? 'أذكار الصباح'
                                          : 'أذكار المساء')));
                          if (mounted) setState(() {});
                        },
                        child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Icon(
                                        journal.done(id)
                                            ? Icons.check_circle_rounded
                                            : id == 1
                                                ? Icons.wb_sunny_outlined
                                                : Icons.nights_stay_outlined,
                                        color: colors.primary,
                                        size: 23),
                                    if (journal.streak(id) > 0) ...[
                                      const SizedBox(width: 8),
                                      Flexible(
                                          child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: StreakBadge(
                                                  journal.streak(id)))),
                                    ]
                                  ]),
                                  const SizedBox(height: 10),
                                  Text(
                                      id == 1
                                          ? context.tr(
                                              'أذكار الصباح', 'Morning adhkar')
                                          : context.tr(
                                              'أذكار المساء', 'Evening adhkar'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge),
                                  const SizedBox(height: 4),
                                  Text(
                                      journal.done(id)
                                          ? context.tr(
                                              'تمّ اليوم', 'Done today')
                                          : journal.progress('reader.$id') > 0
                                              ? context.tr('متابعة', 'Continue')
                                              : context.tr('ابدأ القراءة',
                                                  'Start reading'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                              color: colors.onSurfaceVariant)),
                                ])))),
              ],
            ]))));
  }
}
