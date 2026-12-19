import 'package:flutter/material.dart';
import 'package:muslim/app/shared/design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim/app/core/utils/appearance.dart';
import 'package:muslim/app/featuers/prayer/data/models/pray_entity_model.dart';
import 'package:muslim/app/featuers/home/logic/next_pray.dart';
import 'package:muslim/app/featuers/qibla/presentation/qiblah_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final prayers = ['05:00', '12:00', '15:30', '18:00', '19:20']
      .map((time) => PrayEntityModel(time: time, name: '', image: '', sun: ''))
      .toList();

  test('Countdown advances at prayer time and rounds partial seconds up', () {
    expect(
        nextPrayer(prayers, DateTime(2026, 12, 19, 4, 59, 59, 500)).countdown,
        '00:00:01');
    final noon = nextPrayer(prayers, DateTime(2026, 12, 19, 5));
    expect(noon.index, 1);
    expect(noon.progress, 0);
    expect(noon.countdown, '07:00:00');
  });
  test('After Isha uses the following day schedule across year boundary', () {
    final fajr = nextPrayer(prayers, DateTime(2026, 12, 31, 23, 59),
        tomorrowFajr: '05:03');
    expect(fajr.index, 0);
    expect(fajr.time, '05:03');
    expect(fajr.countdown, '05:04:00');
  });
  test('Compass selects shortest turn across north', () {
    expect(turnToQibla(359), 1);
    expect(turnToQibla(361), -1);
    expect(turnToQibla(710), 10);
  });
  testWidgets('Open settings follows theme changes outside the header',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    final prefs = AppPreferences(await SharedPreferences.getInstance());
    await tester.pumpWidget(PreferencesScope(
        settings: prefs,
        child: Builder(
            builder: (context) => MaterialApp(
                theme: appTheme(Brightness.light),
                darkTheme: appTheme(Brightness.dark),
                themeMode: PreferencesScope.maybeOf(context)!.mode,
                home: Scaffold(
                    appBar: AppBar(actions: const [
                  HeaderButtons(child: SettingsButton())
                ]))))));
    await tester.tap(find.byType(SettingsButton));
    await tester.pumpAndSettle();
    final sheet = tester.element(find.byType(BottomSheet));
    for (final brightness in [Brightness.dark, Brightness.light]) {
      await tester
          .tap(find.text(brightness == Brightness.dark ? 'Dark' : 'Light'));
      await tester.pumpAndSettle();
      expect(tester.element(find.byType(BottomSheet)), same(sheet));
      final colors = appTheme(brightness).colorScheme;
      final icon = tester.element(find.byIcon(Icons.close_rounded));
      expect(Theme.of(icon).colorScheme.surface, colors.surface);
      expect(IconTheme.of(icon).color, colors.onSurfaceVariant);
      final tile = tester.widget<ListTile>(find.descendant(
          of: find.byType(SwitchListTile), matching: find.byType(ListTile)));
      expect(tile.contentPadding!.horizontal, greaterThan(0));
    }
  });
  testWidgets('Appearance follows system until a theme is chosen and saved',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final prefs = AppPreferences(store);
    expect(prefs.mode, ThemeMode.system);
    await tester.pumpWidget(PreferencesScope(
        settings: prefs,
        child: MaterialApp(
            theme: appTheme(Brightness.light),
            home: const Scaffold(body: SettingsButton()))));
    await tester.tap(find.byType(SettingsButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('داكن'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    await prefs.setReadingSize(32);
    await prefs.setTextScale(1.1);
    final restored = AppPreferences(store);
    expect(restored.mode, ThemeMode.dark);
    expect(restored.language, 'en');
    expect(restored.readingSize, 32);
    expect(restored.textScale, 1.1);
    await tester.pumpAndSettle();
  });
}
