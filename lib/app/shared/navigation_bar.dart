import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'design.dart';
import '../featuers/azkar/ui/azkar_view.dart';
import '../featuers/home/presentation/home_view.dart';
import '../featuers/prayer/presentation/view/prayer_view.dart';
import '../featuers/prayer/presentation/manger/prayer_details_cubit/prayer_details_cubit.dart';
import '../featuers/qibla/logic/cubit/qiblah_cubit.dart';
import '../featuers/quran/quran_view.dart';
import '../featuers/qibla/presentation/qiblah_view.dart';

class CustomPageNavigationBar extends StatefulWidget {
  const CustomPageNavigationBar({super.key});
  @override
  State<CustomPageNavigationBar> createState() => _NavigationState();
}

class _NavigationState extends State<CustomPageNavigationBar> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeView(onPrayers: () => setState(() => index = 1)),
      const PrayerView(),
      const QuranView(),
      const AzkarView(),
      const QiblahView()
    ];
    return PopScope(
        canPop: index == 0,
        onPopInvokedWithResult: (popped, result) {
          if (!popped && index != 0) setState(() => index = 0);
        },
        child: Scaffold(
          extendBody: true,
          // The page animation replaces its child on each selection. Keep the
          // lazy Qibla controller above that boundary, including pending fixes.
          body: BlocProvider(
              create: (context) => QiblahCubit(
                  access: context.read<PrayerDetailsCubit>().location),
              child: ContentEntrance(
                  key: ValueKey(index),
                  distance: 9,
                  duration: const Duration(milliseconds: 270),
                  child: pages[index])),
          bottomNavigationBar: _GlassTabs(
              index: index, onChanged: (i) => setState(() => index = i)),
        ));
  }
}

class _GlassTabs extends StatelessWidget {
  const _GlassTabs({required this.index, required this.onChanged});
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final contrast = MediaQuery.highContrastOf(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 380);
    const radius = BorderRadius.all(Radius.circular(38));
    final destinations = [
      (context.tr('الرئيسية', 'Home'), Icons.home_outlined, Icons.home),
      (context.tr('الصلاة', 'Prayer'), Icons.mosque_outlined, Icons.mosque),
      (
        context.tr('القرآن', 'Quran'),
        Icons.menu_book_rounded,
        Icons.menu_book_rounded
      ),
      (context.tr('الأذكار', 'Adhkar'), Icons.spa_outlined, Icons.spa),
      (context.tr('القبلة', 'Qibla'), Icons.explore_outlined, Icons.explore),
    ];
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Center(
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 550),
            decoration: BoxDecoration(borderRadius: radius, boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? .23 : .09),
                  offset: const Offset(0, 5),
                  blurRadius: 20),
            ]),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                enabled: !contrast,
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      borderRadius: radius,
                      color: colors.surfaceContainerLow
                          .withValues(alpha: contrast ? 1 : .87),
                      border: Border.all(
                          color: dark
                              ? Colors.white.withAlpha(36)
                              : Colors.white)),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Stack(children: [
                      Positioned.fill(
                          child: AnimatedAlign(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        alignment: AlignmentDirectional(
                            2 * index / (destinations.length - 1) - 1, 0),
                        child: FractionallySizedBox(
                            widthFactor: 1 / destinations.length,
                            heightFactor: 1,
                            child: Center(
                                child: AspectRatio(
                                    aspectRatio: 1,
                                    child: DecoratedBox(
                                      key: const ValueKey(
                                          'selected-tab-background'),
                                      decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [
                                                Color.alphaBlend(
                                                    colors.primary
                                                        .withAlpha(25),
                                                    colors.primaryContainer),
                                                colors.primaryContainer
                                              ]),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                              color: colors.primary
                                                  .withAlpha(35))),
                                    )))),
                      )),
                      NavigationBar(
                        backgroundColor: Colors.transparent,
                        indicatorColor: Colors.transparent,
                        height: 60,
                        animationDuration: duration,
                        selectedIndex: index,
                        destinations: [
                          for (final (i, destination) in destinations.indexed)
                            _TabButton(
                                index: i,
                                label: destination.$1,
                                icon: i == index
                                    ? destination.$3
                                    : destination.$2,
                                selected: i == index,
                                onTap: () => onChanged(i)),
                        ],
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          )),
    );
  }
}

// Keep the hit target rectangular. Only the pressed ink is inset from the
// circle drawn behind the selected tab.
class _PressCircle extends CircleBorder {
  const _PressCircle();

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      super.getOuterPath(rect.deflate(2), textDirection: textDirection);
}

class _TabButton extends StatelessWidget {
  const _TabButton(
      {required this.index,
      required this.label,
      required this.icon,
      required this.selected,
      required this.onTap});
  final int index;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = NavigationBarTheme.of(context);
    final states = <WidgetState>{if (selected) WidgetState.selected};
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return InkWell(
      key: ValueKey('tab-$index'),
      onTap: onTap,
      customBorder: const _PressCircle(),
      highlightColor: Theme.of(context).colorScheme.primary.withAlpha(40),
      splashFactory: NoSplash.splashFactory,
      child: SizedBox.expand(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          AnimatedScale(
              scale: selected ? 1.06 : .96,
              duration: duration,
              child: IconTheme(
                  data: theme.iconTheme?.resolve(states) ??
                      const IconThemeData(size: 24),
                  child: Icon(icon))),
          const SizedBox(height: 2),
          ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 48, maxHeight: 18),
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label,
                      maxLines: 1,
                      style: theme.labelTextStyle?.resolve(states)))),
        ]),
      ),
    );
  }
}
