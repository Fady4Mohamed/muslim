import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:muslim/app/shared/design.dart';
import '../journal.dart';

// The four phrases in Sahih Muslim 2695. Targets are personal preferences.
const phrases = ['سبحان الله', 'الحمد لله', 'لا إله إلا الله', 'الله أكبر'];

const phraseMeanings = [
  'Glory be to Allah',
  'All praise is due to Allah',
  'There is no god but Allah',
  'Allah is the Greatest'
];
const _transliterations = [
  'Subhan Allah',
  'Alhamdulillah',
  'La ilaha illa Allah',
  'Allahu Akbar'
];

class TasbihView extends StatelessWidget {
  const TasbihView({super.key, this.initialPhrase});
  final int? initialPhrase;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: PageHeader(title: context.tr('السُّبحة', 'Tasbih')),
        body: SafeArea(
            child: Today(
                builder: (journal) =>
                    _Counter(journal: journal, initialPhrase: initialPhrase))),
      );
}

class _Counter extends StatefulWidget {
  const _Counter({required this.journal, required this.initialPhrase});
  final Journal journal;
  final int? initialPhrase;
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, value: 1);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Journal get journal => widget.journal;
  late int phrase = widget.initialPhrase ?? journal.progress('tasbih.phrase');
  late int target = journal.store.getInt('tasbih.target') ?? 33;
  late bool tactile = journal.store.getBool('tasbih.tactile') ?? true;
  String get key => 'tasbih.count.$phrase';
  int get count => journal.progress(key);

  void adjust(int delta) {
    final next = count + delta;
    if (next < 0) return;
    setState(() {
      journal.save(key, next);
    });
    // A tap always updates the count immediately, even during a previous bloom.
    if (delta > 0 && !MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..duration = Duration(milliseconds: next % target == 0 ? 560 : 220)
        ..forward(from: 0);
    } else {
      _pulse.value = 1;
    }
    if (tactile && delta > 0) {
      if (next % target == 0) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    }
  }

  Future<void> reset() async {
    final countKey = key;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('تصفير العدّاد؟', 'Reset counter?')),
        content: Text(context.tr(
          'سيُصفّر عدّاد اليوم لهذا الذكر فقط.',
          'This clears today’s count for the selected dhikr.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.tr('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.tr('تصفير', 'Reset')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || key != countKey) return;
    _pulse.value = 1;
    final saved = journal.save(countKey, 0);
    setState(() {});
    await saved;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final flowers = count ~/ target;
    final complete = count > 0 && count % target == 0;
    final bead = complete ? target : count % target;
    return ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            for (var i = 0; i < phrases.length; i++)
              ChoiceChip(
                  showCheckmark: false,
                  label: Text(context.tr(phrases[i], _transliterations[i])),
                  selected: phrase == i,
                  onSelected: (_) {
                    _pulse.value = 1;
                    setState(() => phrase = i);
                    journal.save('tasbih.phrase', i);
                  }),
          ]),
          const SizedBox(height: 12),
          Center(
              child: Text(phrases[phrase],
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: context.readingSize + 6,
                      height: 1.9))),
          if (context.english)
            Center(
                child: Text(phraseMeanings[phrase],
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium)),
          const SizedBox(height: 10),
          Center(
              child: AnimatedSwitcher(
                  duration: duration,
                  child: Text(
                    complete
                        ? context.tr('تفتّحت زهرتك • اضغط لبدء زهرة جديدة',
                            'Full bloom • Tap to start another flower')
                        : context.tr(
                            'بقي ${target - count % target} لتتفتّح الزهرة',
                            '${target - count % target} more until your flower blooms'),
                    key: ValueKey(complete),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.primary),
                  ))),
          const SizedBox(height: 14),
          Center(
              child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: (MediaQuery.sizeOf(context).height * .36)
                          .clamp(240.0, 310.0)),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Semantics(
                      label: context.tr('تسبيحة', 'Add one'),
                      value: context.tr('$count، $bead من $target في الجولة',
                          '$count, $bead of $target this round'),
                      button: true,
                      child: Material(
                        type: MaterialType.transparency,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          enableFeedback: false,
                          onTap: () => adjust(1),
                          splashFactory: NoSplash.splashFactory,
                          highlightColor: Colors.transparent,
                          child: ExcludeSemantics(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _Flower(
                                  colors,
                                  bead,
                                  target,
                                  _pulse,
                                  rtl: Directionality.of(context) ==
                                      TextDirection.rtl,
                                ),
                                child: FractionallySizedBox(
                                  widthFactor: .58,
                                  heightFactor: .58,
                                  child: AnimatedBuilder(
                                    animation: _pulse,
                                    builder: (_, child) => Transform.scale(
                                      scale: 1 -
                                          .04 *
                                              math.sin(math.pi * _pulse.value),
                                      child: child,
                                    ),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: colors.primary,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(20),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text('$count',
                                                  style: TextStyle(
                                                      fontSize: 60,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: colors.onPrimary)),
                                              Text(
                                                  context.tr('اضغط للتسبيح',
                                                      'Tap to count'),
                                                  style: TextStyle(
                                                      color: colors.onPrimary)),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ))),
          const SizedBox(height: 12),
          Center(
              child: Text(
                  context.tr('زهور اليوم لهذا الذِّكر  •  $flowers',
                      'Flowers for this dhikr today  •  $flowers'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium)),
          const SizedBox(height: 12),
          Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(context.tr('حجم الجولة', 'Round size')),
                for (final goal in [10, 33, 100])
                  ChoiceChip(
                      selected: goal == target,
                      label: Text('$goal'),
                      onSelected: (_) {
                        _pulse.value = 1;
                        setState(() => target = goal);
                        journal.store.setInt('tasbih.target', goal);
                      }),
              ]),
          Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
            TextButton.icon(
                onPressed: count == 0 ? null : () => adjust(-1),
                icon: const Icon(Icons.undo),
                label: Text(context.tr('تراجع', 'Undo'))),
            TextButton.icon(
                onPressed: count == 0 ? null : reset,
                icon: const Icon(Icons.restart_alt_rounded),
                label: Text(context.tr('تصفير', 'Reset'))),
            TextButton.icon(
                onPressed: () {
                  setState(() => tactile = !tactile);
                  journal.store.setBool('tasbih.tactile', tactile);
                },
                icon: Icon(tactile ? Icons.vibration : Icons.phone_android),
                label: Text(tactile
                    ? context.tr('الاهتزاز مفعّل', 'Haptics on')
                    : context.tr('الاهتزاز متوقّف', 'Haptics off'))),
          ]),
        ]);
  }
}

class _Flower extends CustomPainter {
  _Flower(this.colors, this.bead, this.target, this.pulse, {required this.rtl})
      : super(repaint: pulse);
  final ColorScheme colors;
  final int bead, target;
  final Animation<double> pulse;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const petals = 12;
    final r = size.shortestSide / 2;
    final paint = Paint();
    final t = pulse.value;
    final lift = math.sin(math.pi * t);
    final gold = colors.brightness == Brightness.dark
        ? const Color(0xffffd78c)
        : const Color(0xffa36911);
    final full = bead == target;
    final active = full ? gold : colors.primary;
    final progress =
        (bead - (bead == 0 ? 0 : 1 - Curves.easeOut.transform(t))) / target;

    canvas.save();
    canvas.translate(r, r);
    if (rtl) canvas.scale(-1, 1);
    canvas.save();
    for (var i = 0; i < petals; i++) {
      final growth = (progress * petals - i).clamp(0.0, 1.0);
      final tip = r * (.72 + .09 * growth + (full ? .035 * lift : 0));
      final base = .60 * r;
      final middle = (base + tip) / 2;
      final width = r * (.09 + .06 * growth);
      final petal = Path()
        ..moveTo(0, -base)
        ..quadraticBezierTo(-width, -middle, 0, -tip)
        ..quadraticBezierTo(width, -middle, 0, -base)
        ..close();
      paint.color = Color.lerp(colors.primaryContainer, active, growth)!;
      canvas.drawPath(petal, paint);
      canvas.rotate(math.pi * 2 / petals);
    }
    canvas.restore();

    // One bead per tap, including the 100-count strand on narrow phones.
    final strand = .92 * r;
    final radius = math.min(.057 * r, .74 * math.pi * strand / target);
    canvas.drawCircle(
        Offset.zero,
        strand,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = colors.outlineVariant);
    paint.style = PaintingStyle.fill;
    for (var i = 0; i < target; i++) {
      final last = i == bead - 1;
      final center = Offset(0, -strand);
      final size = radius *
          (last
              ? 1.1 + .24 * lift
              : i < bead
                  ? 1.0
                  : .8);
      paint.color = last
          ? gold
          : i < bead
              ? active
              : colors.outlineVariant;
      canvas.drawCircle(center, size, paint);
      if (i < bead && size > 4) {
        canvas.drawCircle(center + Offset(-.28 * size, -.3 * size), .22 * size,
            paint..color = Colors.white.withValues(alpha: .5));
      }
      canvas.rotate(math.pi * 2 / target);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Flower old) =>
      colors != old.colors ||
      bead != old.bead ||
      target != old.target ||
      rtl != old.rtl ||
      pulse != old.pulse;
}
