import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../shared/design.dart';
import '../../../../shared/location_prompt.dart';
import '../../../home/logic/next_pray.dart';
import '../../../notification/presentation/prayer_alerts_tile.dart';
import '../manger/prayer_details_cubit/prayer_details_cubit.dart';
import '../../data/models/pray_entity_model.dart';
import 'city_sheet.dart';

class PrayerView extends StatelessWidget {
  const PrayerView({super.key});
  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<PrayerDetailsCubit>();
    return Scaffold(
      appBar: PageHeader(title: context.tr('مواقيت الصلاة', 'Prayer times')),
      body: SafeArea(
          bottom: false,
          top: false,
          child: RefreshIndicator(
            onRefresh: cubit.fetchPrayerDetails,
            child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                    20, 8, 20, MediaQuery.paddingOf(context).bottom + 24),
                children: const [
                  PrayerPanel(expanded: true),
                  SizedBox(height: 20),
                  PrayerAlertsTile(),
                ]),
          )),
    );
  }
}

class PrayerPanel extends StatelessWidget {
  const PrayerPanel({super.key, this.expanded = false, this.onTap});
  final bool expanded;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<PrayerDetailsCubit>();
    final state = cubit.state;
    final Widget body;
    if (state is PrayerLocationNeeded) {
      body = LocationPrompt(
          issue: state.issue,
          retry: () => cubit.fetchPrayerDetails(useDevice: true),
          chooseCity: () => chooseCity(context));
    } else if (state is PrayerCalendarUnavailable) {
      body = Card(
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.cloud_off_outlined,
                        color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(context.tr(
                        'تعذّر تحميل المواقيت. تحقق من اتصالك بالإنترنت.',
                        'Couldn’t load prayer times. Check your connection.')),
                    const SizedBox(height: 12),
                    Wrap(spacing: 12, children: [
                      FilledButton(
                          onPressed: cubit.fetchPrayerDetails,
                          child:
                              Text(context.tr('إعادة المحاولة', 'Try again'))),
                      TextButton(
                          onPressed: () => chooseCity(context),
                          child:
                              Text(context.tr('اختيار مدينة', 'Choose city'))),
                    ]),
                  ])));
    } else if (state is PrayerDetailsCubitSuccess) {
      body = _Schedule(
          prayers: state.prayers,
          city: cubit.place,
          onTap: onTap,
          expanded: expanded);
    } else {
      body = Card(
          child: SizedBox(
              height: 180,
              child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(height: 16),
                Text(context.tr('جارٍ تحميل المواقيت', 'Loading prayer times')),
              ]))));
    }
    return ContentEntrance(
        key: ValueKey(state.runtimeType),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240),
        child: body);
  }
}

const _icons = [
  Icons.wb_twilight_outlined,
  Icons.wb_sunny_outlined,
  Icons.wb_cloudy_outlined,
  Icons.wb_twilight_rounded,
  Icons.nightlight_outlined
];
const _gold = Color(0xffffdfa3);
const _digits = [FontFeature.tabularFigures()];

class _Schedule extends StatefulWidget {
  const _Schedule(
      {required this.prayers,
      required this.city,
      required this.onTap,
      required this.expanded});
  final List<PrayEntityModel> prayers;
  final String? city;
  final VoidCallback? onTap;
  final bool expanded;
  @override
  State<_Schedule> createState() => _ScheduleState();
}

class _ScheduleState extends State<_Schedule> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PrayerDetailsCubit>();
    final repo = cubit.prayerRepoImpl;
    final moment = nextPrayer(widget.prayers, repo.localNow,
        tomorrowFajr: repo.tomorrowFajr);
    final names = context.english
        ? const ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']
        : prayerNames;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final city = widget.city ?? context.tr('الموقع الحالي', 'Current location');
    final hijri = repo.hijri?.split('-').join('/');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Material(
        color: const Color(0xff06493e),
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xff0b6855), Color(0xff053c35)])),
          child: InkWell(
              onTap: widget.onTap ?? () => chooseCity(context),
              child: CustomPaint(
                painter: _Arc(context.english),
                child: DefaultTextStyle(
                  style: const TextStyle(
                      fontFamily: 'Alexandria',
                      fontSize: 13,
                      height: 1.5,
                      color: Colors.white),
                  child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(children: [
                              const Icon(Icons.location_on_outlined,
                                  color: Colors.white, size: 18),
                              const SizedBox(width: 5),
                              Expanded(
                                  child: Text(
                                      city.replaceAll(
                                          '، ', context.english ? ', ' : '، '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis)),
                              const SizedBox(width: 8),
                              if (hijri != null)
                                Text(context.tr('$hijri هـ', '$hijri AH'),
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xffd1ece1))),
                            ]),
                            const SizedBox(height: 22),
                            Text(
                                moment.tomorrow
                                    ? context.tr('الصلاة القادمة غدًا',
                                        'Next prayer tomorrow')
                                    : context.tr(
                                        'الصلاة القادمة', 'Next prayer'),
                                style: const TextStyle(
                                    color: _gold, fontWeight: FontWeight.w500)),
                            const SizedBox(height: 4),
                            Row(children: [
                              Expanded(
                                  child: Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: ContentEntrance(
                                              key: ValueKey(moment.index),
                                              duration: const Duration(
                                                  milliseconds: 260),
                                              child: Text(names[moment.index],
                                                  style: const TextStyle(
                                                      fontSize: 31,
                                                      fontWeight:
                                                          FontWeight.w600)))))),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Align(
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(moment.time,
                                              textDirection: TextDirection.ltr,
                                              style: const TextStyle(
                                                  fontSize: 32,
                                                  fontWeight: FontWeight.w500,
                                                  fontFeatures: _digits))))),
                            ]),
                            const SizedBox(height: 12),
                            Row(children: [
                              const Icon(Icons.timer_outlined,
                                  color: _gold, size: 17),
                              const SizedBox(width: 6),
                              Text(moment.countdown,
                                  textDirection: TextDirection.ltr,
                                  style:
                                      const TextStyle(fontFeatures: _digits)),
                              const SizedBox(width: 16),
                              Expanded(
                                  child: TweenAnimationBuilder<double>(
                                      duration: MediaQuery.disableAnimationsOf(
                                              context)
                                          ? Duration.zero
                                          : const Duration(milliseconds: 650),
                                      tween:
                                          Tween(begin: 0, end: moment.progress),
                                      curve: Curves.easeOut,
                                      builder: (_, progress, __) =>
                                          LinearProgressIndicator(
                                              value: progress,
                                              color: _gold,
                                              backgroundColor: Colors.white24,
                                              minHeight: 4,
                                              borderRadius:
                                                  BorderRadius.circular(3)))),
                            ]),
                            if (!widget.expanded) ...[
                              const Divider(height: 34, color: Colors.white24),
                              Row(children: [
                                for (var i = 0; i < 5; i++)
                                  Expanded(
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Column(children: [
                                            Text(names[i],
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: moment.index == i
                                                        ? _gold
                                                        : const Color(
                                                            0xffd1ece1))),
                                            const SizedBox(height: 6),
                                            Text(widget.prayers[i].time,
                                                textDirection:
                                                    TextDirection.ltr,
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w500,
                                                    color: moment.index == i
                                                        ? _gold
                                                        : Colors.white,
                                                    fontFeatures: _digits)),
                                          ]))),
                              ]),
                            ],
                          ])),
                ),
              )),
        ),
      ),
      if (widget.expanded) ...[
        const SizedBox(height: 24),
        Row(children: [
          Expanded(
              child: Text(context.tr('صلوات اليوم', 'Today’s prayers'),
                  style: theme.textTheme.titleMedium)),
          Text(
              MaterialLocalizations.of(context).formatMediumDate(repo.localNow),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant)),
        ]),
        const SizedBox(height: 12),
        Card(
            child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(children: [
                  for (var i = 0; i < 5; i++)
                    AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        decoration: BoxDecoration(
                            color: moment.index == i && !moment.tomorrow
                                ? colors.primaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(15)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 15),
                        child: Row(children: [
                          Icon(_icons[i], size: 22, color: colors.primary),
                          const SizedBox(width: 14),
                          Expanded(
                              child: Text(names[i],
                                  style: theme.textTheme.bodyLarge)),
                          Text(widget.prayers[i].time,
                              textDirection: TextDirection.ltr,
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontFeatures: _digits)),
                        ])),
                ]))),
      ],
    ]);
  }
}

// A pair of eightfold stars in the corner of the prayer panel.
class _Arc extends CustomPainter {
  const _Arc(this.ltr);
  final bool ltr;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(ltr ? size.width - 26 : 26, 24);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withAlpha(18);
    for (var ring = 1; ring <= 4; ring++) {
      final path = Path();
      for (int i = 0; i < 16; i++) {
        final theta = math.pi * i / 8;
        final radius = (i.isEven ? 32 : 23) * ring;
        final x = radius * math.cos(theta), y = radius * math.sin(theta);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path..close(), pen);
      canvas.rotate(math.pi / 8);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Arc oldDelegate) => ltr != oldDelegate.ltr;
}
