import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../shared/design.dart';
import '../../../shared/location_prompt.dart';
import '../../prayer/presentation/manger/prayer_details_cubit/prayer_details_cubit.dart';
import '../logic/cubit/qiblah_cubit.dart';

double turnToQibla(double reading) => (180 - reading) % 360 - 180;

class QiblahView extends StatefulWidget {
  const QiblahView({super.key});
  @override
  State<QiblahView> createState() => _QiblahViewState();
}

class _QiblahViewState extends State<QiblahView> {
  late final QiblahCubit cubit;

  @override
  void initState() {
    super.initState();
    cubit = context.read<QiblahCubit>()..show();
  }

  @override
  void dispose() {
    cubit.hide();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: PageHeader(title: context.tr('اتجاه القبلة', 'Qibla')),
        body: SafeArea(
            top: false,
            child: Center(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: BlocBuilder<QiblahCubit, QiblahState>(
                        builder: (context, state) {
                      if (state is QiblahNeedsLocation) {
                        return LocationPrompt(
                            issue: state.issue,
                            retry: () async {
                              await cubit.getQiblaDirection(ask: true);
                              if (context.mounted) {
                                await context
                                    .read<PrayerDetailsCubit>()
                                    .recheck();
                              }
                            });
                      }
                      if (state is QiblahNorth) {
                        return _NorthDial(state, cubit.getQiblaDirection);
                      }
                      if (state is! QiblahLoaded) {
                        return const CircularProgressIndicator();
                      }
                      return _Compass(turnToQibla(state.qiblahDirection));
                    })))),
      );
}

class _Compass extends StatefulWidget {
  const _Compass(this.angle);
  final double angle;
  @override
  State<_Compass> createState() => _CompassState();
}

class _CompassState extends State<_Compass> {
  late double rotation = widget.angle;
  late bool aligned = widget.angle.abs() <= 3;
  @override
  void didUpdateWidget(_Compass oldWidget) {
    super.didUpdateWidget(oldWidget);
    rotation += (widget.angle - rotation + 180) % 360 - 180;
    if (!aligned && widget.angle.abs() <= 3) {
      HapticFeedback.mediumImpact();
      aligned = true;
    } else if (widget.angle.abs() > 6) {
      aligned = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(children: [
      Text(
          aligned
              ? context.tr('أنت باتجاه القبلة', 'Facing the Qibla')
              : widget.angle > 0
                  ? context.tr('استدر يمينًا', 'Turn right')
                  : context.tr('استدر يسارًا', 'Turn left'),
          style: theme.textTheme.headlineSmall),
      const SizedBox(height: 8),
      Text('${widget.angle.abs().round()}°',
          style: theme.textTheme.displaySmall?.copyWith(color: colors.primary)),
      const SizedBox(height: 22),
      _Dial(rotation: rotation, aligned: aligned),
      const SizedBox(height: 26),
      Text(
          context.tr(
              'أمسك الهاتف أفقيًا بعيدًا عن المعادن. حرّكه على شكل 8 لمعايرة البوصلة.',
              'Hold your phone flat, away from metal. Move it in a figure eight to calibrate.'),
          style: theme.textTheme.bodyMedium
              ?.copyWith(height: 1.7, color: colors.onSurfaceVariant),
          textAlign: TextAlign.center),
    ]);
  }
}

class _NorthDial extends StatelessWidget {
  const _NorthDial(this.direction, this.refresh);
  final QiblahNorth direction;
  final VoidCallback refresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bearing = direction.bearing;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (direction.lastKnown)
        Text(context.tr('حسب آخر موقع معروف', 'Using last known location'),
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.primary)),
      Text(context.tr('من الشمال الحقيقي', 'From true north'),
          style: theme.textTheme.titleMedium),
      const SizedBox(height: 6),
      Text('${bearing.round() % 360}°',
          textDirection: TextDirection.ltr,
          style: theme.textTheme.displaySmall?.copyWith(color: colors.primary)),
      const SizedBox(height: 22),
      _Dial(rotation: bearing, northUp: true),
      const SizedBox(height: 24),
      Text(
          context.tr(
              'الاتجاه ثابت. وجّه أعلى الشاشة نحو الشمال الحقيقي، ثم اتّبع السهم باتجاه القبلة.',
              'This dial is fixed. Point the top of the screen toward true north, then follow the arrow to the Qibla.'),
          style: theme.textTheme.bodyMedium
              ?.copyWith(height: 1.65, color: colors.onSurfaceVariant),
          textAlign: TextAlign.center),
      const SizedBox(height: 10),
      TextButton.icon(
          onPressed: refresh,
          icon: const Icon(Icons.my_location_outlined),
          label: Text(context.tr('تحديث الموقع', 'Refresh location'))),
    ]);
  }
}

class _Dial extends StatelessWidget {
  const _Dial(
      {required this.rotation, this.aligned = false, this.northUp = false});
  final double rotation;
  final bool aligned, northUp;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: AspectRatio(
            aspectRatio: 1,
            child: AnimatedContainer(
              duration: duration,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: aligned
                      ? colors.primaryContainer
                      : colors.surfaceContainerLow),
              child: Stack(alignment: Alignment.center, children: [
                CustomPaint(
                    size: Size.infinite, painter: _Ticks(colors.primary)),
                AnimatedRotation(
                    turns: rotation / 360,
                    duration: duration,
                    child: FractionallySizedBox(
                        widthFactor: .50,
                        heightFactor: .50,
                        child: FittedBox(
                            child: CustomPaint(
                                size: const Size.square(100),
                                painter: _Needle(colors.primary,
                                    colors.surfaceContainerLow))))),
                if (northUp)
                  for (final (direction, label) in [
                    (const Alignment(0, -.74), context.tr('ش', 'N')),
                    (const Alignment(.74, 0), context.tr('ق', 'E')),
                    (const Alignment(0, .74), context.tr('ج', 'S')),
                    (const Alignment(-.74, 0), context.tr('غ', 'W')),
                  ])
                    Align(
                        alignment: direction,
                        child: Text(label,
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: direction.y < 0
                                    ? colors.primary
                                    : colors.onSurfaceVariant)))
                else
                  Align(
                      alignment: const Alignment(0, -.76),
                      child: Icon(
                          aligned ? Icons.check_circle : Icons.mosque_outlined,
                          color: colors.primary)),
              ]),
            )));
  }
}

class _Ticks extends CustomPainter {
  const _Ticks(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2 - 8;
    canvas.translate(size.width / 2, size.height / 2);
    for (int i = 0; i < 72; i++) {
      final major = i % 6 == 0;
      canvas.drawLine(
          Offset(0, -radius),
          Offset(0, -radius + (major ? 14 : 6)),
          Paint()
            ..strokeWidth = major ? 3 : 1
            ..color = major ? color : color.withAlpha(90));
      canvas.rotate(pi / 36);
    }
  }

  @override
  bool shouldRepaint(_Ticks oldDelegate) => color != oldDelegate.color;
}

class _Needle extends CustomPainter {
  const _Needle(this.color, this.center);
  final Color color, center;
  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()..color = color;
    canvas.drawPath(
        Path()
          ..moveTo(50, 0)
          ..lineTo(63, 53)
          ..lineTo(50, 48)
          ..lineTo(37, 53)
          ..close(),
        brush);
    brush.color = color.withAlpha(92);
    canvas.drawPath(
        Path()
          ..moveTo(50, 98)
          ..lineTo(63, 53)
          ..lineTo(50, 48)
          ..lineTo(37, 53)
          ..close(),
        brush);
    canvas.drawCircle(const Offset(50, 50), 7, brush..color = color);
    canvas.drawCircle(const Offset(50, 50), 4, brush..color = center);
  }

  @override
  bool shouldRepaint(_Needle old) => old.color != color || old.center != center;
}
