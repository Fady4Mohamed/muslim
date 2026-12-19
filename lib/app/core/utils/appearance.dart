import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences extends ChangeNotifier {
  AppPreferences(this._store);
  final SharedPreferences _store;
  ThemeMode get mode =>
      ThemeMode.values
          .where((e) => e.name == _store.getString('appearance'))
          .firstOrNull ??
      ThemeMode.system;
  String get language => _store.getString('language') == 'en' ? 'en' : 'ar';
  bool get continuous => _store.getBool('continuous') ?? true;
  Future<void> setContinuous(bool value) =>
      _save(_store.setBool('continuous', value));
  double get readingSize =>
      (_store.getDouble('readingSize') ?? 26).clamp(20, 36).toDouble();
  double get textScale =>
      (_store.getDouble('textScale') ?? 1).clamp(.9, 1.2).toDouble();

  Future<void> _save(Future<bool> change) async {
    // SharedPreferences updates the memory cache immediately.
    notifyListeners();
    await change;
  }

  Future<void> setLanguage(String code) =>
      _save(_store.setString('language', code));
  Future<void> setTheme(ThemeMode mode) =>
      _save(_store.setString('appearance', mode.name));
  Future<void> setReadingSize(double size) =>
      _save(_store.setDouble('readingSize', size));
  Future<void> setTextScale(double scale) =>
      _save(_store.setDouble('textScale', scale));
}

class PreferencesScope extends InheritedNotifier<AppPreferences> {
  const PreferencesScope(
      {super.key, required AppPreferences settings, required super.child})
      : super(notifier: settings);
  static AppPreferences? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PreferencesScope>()?.notifier;
}

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme.fromSeed(
          seedColor: const Color(0xff00644c), brightness: brightness)
      .copyWith(
    primary: dark ? const Color(0xff88e2be) : const Color(0xff00644e),
    onPrimary: dark ? const Color(0xff00382c) : Colors.white,
    primaryContainer: dark ? const Color(0xff16483c) : const Color(0xffd9f2e7),
    onPrimaryContainer:
        dark ? const Color(0xffb2f5d8) : const Color(0xff004c3c),
    surface: dark ? const Color(0xff0b1b19) : const Color(0xfff7f9f6),
    surfaceContainerLow: dark ? const Color(0xff142925) : Colors.white,
    surfaceContainer: dark ? const Color(0xff1a332d) : const Color(0xffedf2ee),
    outlineVariant: dark ? const Color(0xff2c4640) : const Color(0xffdde6e0),
    onSurface: dark ? const Color(0xfff1f6f2) : const Color(0xff142f29),
    onSurfaceVariant: dark ? const Color(0xffb4c8c1) : const Color(0xff526860),
  );
  const family = 'Alexandria';
  const rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(20)));
  final base =
      ThemeData(colorScheme: colors, useMaterial3: true, fontFamily: family);
  final type = base.textTheme;
  TextStyle label(double size, FontWeight weight) => TextStyle(
      fontFamily: family,
      fontWeight: weight,
      fontSize: size,
      letterSpacing: 0,
      height: 1.5);
  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    textTheme: type.copyWith(
      headlineSmall: type.headlineSmall?.merge(label(23, FontWeight.w600)),
      titleLarge: type.titleLarge?.merge(label(20, FontWeight.w600)),
      titleMedium: type.titleMedium?.merge(label(16, FontWeight.w500)),
      bodyLarge: type.bodyLarge?.merge(label(15, FontWeight.w400)),
      bodyMedium: type.bodyMedium?.merge(label(14, FontWeight.w400)),
      bodySmall: type.bodySmall?.merge(label(12, FontWeight.w400)),
      labelLarge: type.labelLarge?.merge(label(14, FontWeight.w500)),
    ),
    appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent),
    cardTheme: CardThemeData(
        clipBehavior: Clip.antiAlias,
        color: colors.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: rounded),
    bottomSheetTheme: BottomSheetThemeData(
        clipBehavior: Clip.antiAlias,
        dragHandleColor: colors.onSurfaceVariant,
        backgroundColor: colors.surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
    dividerTheme:
        DividerThemeData(color: colors.outlineVariant, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16))),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        iconColor: colors.primary,
        horizontalTitleGap: 12,
        minLeadingWidth: 24,
        subtitleTextStyle:
            label(13, FontWeight.w400).copyWith(color: colors.onSurfaceVariant),
        titleTextStyle:
            label(15, FontWeight.w500).copyWith(color: colors.onSurface)),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)))),
    inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainer,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
            borderSide: BorderSide.none,
            borderRadius: BorderRadius.circular(14)),
        focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: colors.primary, width: 1.5),
            borderRadius: BorderRadius.circular(14))),
    snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.inverseSurface,
        contentTextStyle:
            label(14, FontWeight.w500).copyWith(color: colors.onInverseSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 3),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: colors.surfaceContainerLow,
      indicatorColor: colors.primaryContainer,
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          size: 24,
          color: states.contains(WidgetState.selected)
              ? colors.primary
              : colors.onSurfaceVariant)),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return label(11, active ? FontWeight.w600 : FontWeight.w400)
            .copyWith(color: active ? colors.primary : colors.onSurfaceVariant);
      }),
    ),
  );
}
