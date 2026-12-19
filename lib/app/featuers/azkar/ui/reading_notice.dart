import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../shared/design.dart';
import 'labels.dart';

void showReadingNotice(BuildContext context,
    {required int id,
    required int days,
    required bool increased,
    required bool both}) {
  final title = increased && both
      ? context.tr('أتممت أذكار الصباح والمساء', 'Both readings complete')
      : switch (id) {
          1 => context.tr('أتممت أذكار الصباح', 'Morning adhkar complete'),
          2 => context.tr('أتممت أذكار المساء', 'Evening adhkar complete'),
          _ => context.tr('أتممت القراءة', 'Reading complete'),
        };
  final period = id == 1
      ? context.tr('الصباح', 'Morning')
      : context.tr('المساء', 'Evening');
  final detail = increased && both
      ? '$period · ${streakLabel(context, days)}'
      : increased
          ? days == 1
              ? context.tr('أول يوم في تتابعك', 'Day 1 of your streak')
              : streakLabel(context, days)
          : context.tr('تقبّل الله منك', 'May Allah accept your worship');
  final style = Theme.of(context).textTheme;
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      elevation: 1,
      backgroundColor: const Color(0xff093b33),
      showCloseIcon: true,
      closeIconColor: Colors.white,
      duration: const Duration(seconds: 5),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xff358373))),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 2, 12),
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      content: Row(children: [
        if (increased)
          const StreakFlame()
        else
          const Icon(Icons.check_circle_rounded,
              size: 32, color: Color(0xff97f2ce)),
        const SizedBox(width: 10),
        Expanded(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Text(title,
                  style: style.titleMedium?.copyWith(
                      color: Colors.white,
                      height: 1.5,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(detail,
                  style: style.bodyMedium?.copyWith(
                      color: increased
                          ? const Color(0xffffdc8e)
                          : const Color(0xffc5f6e4),
                      fontWeight: FontWeight.w600,
                      height: 1.5)),
            ])),
      ]),
    ));
}

class StreakFlame extends StatelessWidget {
  const StreakFlame({super.key});

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: still ? Duration.zero : const Duration(milliseconds: 1650),
        builder: (_, t, __) =>
            CustomPaint(size: const Size.square(60), painter: _FlamePainter(t)),
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  const _FlamePainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final burst = ((t - .18) / .68).clamp(0.0, 1.0);
    final glow = Paint()
      ..shader = RadialGradient(colors: [
        const Color(0xffff9925)
            .withValues(alpha: .22 + .24 * math.sin(math.pi * burst)),
        const Color(0x00ff9925),
      ]).createShader(const Rect.fromLTWH(-30, -30, 60, 60));
    canvas.drawCircle(Offset.zero, 30, glow);
    final ember = Paint()..color = const Color(0xffffdb75);
    for (var i = 0; i < 9; i++) {
      final angle = i * 2 * math.pi / 9;
      final radius = 13 + burst * (14 + i % 3);
      final p = Offset.fromDirection(angle, radius) - Offset(0, 5 * burst);
      canvas.drawCircle(p, (1.2 + i % 2) * math.sin(math.pi * burst), ember);
    }
    final pop = Curves.easeOutBack.transform(((t - .10) / .35).clamp(0.0, 1.0));
    final wave = math.sin(t * math.pi * 7) * (1 - t);
    canvas.translate(0, 20);
    canvas.scale(.25 + .75 * pop, .25 + .75 * pop + wave * .08);
    final outline = Path()
      ..moveTo(0, 0)
      ..cubicTo(-17, 0, -22, -16, -12, -29)
      ..quadraticBezierTo(-12, -22, -8, -21)
      ..cubicTo(-9, -31, 3 + 5 * wave, -33, -1 + 6 * wave, -44)
      ..cubicTo(12, -37, 7, -26, 12, -24)
      ..lineTo(14, -29)
      ..cubicTo(25, -12, 13, 0, 0, 0);
    canvas.drawPath(
        outline,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xffffc23d), Color(0xffff5727)])
              .createShader(const Rect.fromLTWH(-18, -44, 36, 44)));
    final heart = Path()
      ..moveTo(0, -2)
      ..cubicTo(-13, -3, -6, -15, 1 + 3 * wave, -23)
      ..cubicTo(1, -15, 10, -15, 7, -7)
      ..quadraticBezierTo(5, -2, 0, -2);
    canvas.drawPath(heart, ember);
  }

  @override
  bool shouldRepaint(_FlamePainter oldDelegate) => oldDelegate.t != t;
}
