import 'package:flutter/material.dart';
import '../core/utils/appearance.dart';
part 'settings.dart';

extension AppCopy on BuildContext {
  bool get english => PreferencesScope.maybeOf(this)?.language == 'en';
  String tr(String ar, String en) => english ? en : ar;
  bool get continuousReading =>
      PreferencesScope.maybeOf(this)?.continuous ?? false;
  double get readingSize => PreferencesScope.maybeOf(this)?.readingSize ?? 26;
}

class HeaderButtons extends StatelessWidget {
  const HeaderButtons({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => IconButtonTheme(
        data: IconButtonThemeData(
            style: IconButton.styleFrom(
          minimumSize: const Size.square(48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          splashFactory: NoSplash.splashFactory,
        ).copyWith(
                overlayColor: WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.pressed)
                        ? Theme.of(context).colorScheme.primary.withAlpha(38)
                        : null))),
        child: child,
      );
}

class PageHeader extends StatelessWidget implements PreferredSizeWidget {
  const PageHeader({super.key, required this.title, this.actions = const []});
  final String title;
  final List<Widget> actions;
  @override
  Size get preferredSize => const Size.fromHeight(68);
  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return HeaderButtons(
        child: AppBar(
      toolbarHeight: 68,
      titleSpacing: canPop ? 0 : 20,
      leadingWidth: canPop ? 60 : null,
      title: Text(title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge),
      actions: actions.isEmpty ? null : [...actions, const SizedBox(width: 10)],
    ));
  }
}

class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});
  @override
  Widget build(BuildContext context) => IconButton(
      icon: const Icon(Icons.settings_outlined),
      tooltip: context.tr('الإعدادات', 'Settings'),
      onPressed: () => openSettings(context));
}

void showNotice(BuildContext context, String text,
    {bool error = false, IconData? icon}) {
  final colors = Theme.of(context).colorScheme;
  final ink = error ? colors.onErrorContainer : colors.onInverseSurface;
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? colors.errorContainer : colors.inverseSurface,
      duration: Duration(seconds: error ? 6 : 4),
      showCloseIcon: true,
      closeIconColor: ink,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 4, 6),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      content: Row(children: [
        Icon(
            icon ??
                (error
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded),
            size: 22,
            color: error ? ink : colors.inversePrimary),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: TextStyle(color: ink))),
      ]),
    ));
}

/// Animate only the incoming content. Reversing a selection before the
/// animation finishes must never keep two copies of the same keyed page.
class ContentEntrance extends StatelessWidget {
  const ContentEntrance(
      {super.key,
      required this.child,
      this.duration = const Duration(milliseconds: 210),
      this.distance = 0});
  final Widget child;
  final Duration duration;
  final double distance;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
        duration: duration,
        tween: Tween(begin: 0, end: 1),
        curve: Curves.easeOutCubic,
        builder: (_, value, content) => Opacity(
            opacity: .55 + value * .45,
            child: Transform.translate(
                offset: Offset(0, distance * (1 - value)), child: content)),
        child: child);
  }
}
