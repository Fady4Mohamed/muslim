import 'package:muslim/app/core/utils/appearance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim/app/featuers/quran/quran_view.dart';
import 'package:quran/quran.dart' as q;
import 'package:muslim/app/featuers/quran/recitation_timing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Yasser timing data covers every ayah in each recording', () async {
    for (var n = 1; n <= 114; n++) {
      final data = await RecitationTiming.load(n);
      final verses = <int>{};
      var last = -1;
      for (final entry in data.entries) {
        expect(entry.start, greaterThan(last));
        last = entry.start;
        expect(data.verseAt(Duration(milliseconds: last)), entry.verse);
        if (entry.verse > 0) verses.add(entry.verse);
      }
      expect(verses, {for (var i = 1; i <= q.getVerseCount(n); i++) i},
          reason: 'Surah $n');
    }
  });

  test('Intro, basmalah, backward seek and repeated ayahs', () async {
    final data = await RecitationTiming.load(26);
    expect(data.verseAt(Duration.zero), isNull);
    expect(data.verseAt(const Duration(seconds: 1)), 0);
    expect(data.verseAt(const Duration(milliseconds: 11420)), 2);
    expect(data.verseAt(const Duration(milliseconds: 11419)), 1);
    final repeated = await RecitationTiming.load(92);
    expect(repeated.verseAt(const Duration(seconds: 50)), 15);
    expect(repeated.verseAt(const Duration(seconds: 55)), 14);
  });

  test('Friday is reserved for al-Kahf and every surah rotates in', () {
    final days = List.generate(140, (i) => DateTime(2026, 1, i + 1));
    for (final day in days) {
      expect(dailySurah(day) == 18, day.weekday == DateTime.friday);
    }
    expect(days.map(dailySurah).toSet().length, 114);
    expect(recitationUrl(18), endsWith('/yasser/018.mp3'));
  });
  testWidgets('saved ayah opens at the top with earlier verses accessible',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'quran.bookmark': 2015, 'continuous': false});
    await tester.pumpWidget(PreferencesScope(
        settings: AppPreferences(await SharedPreferences.getInstance()),
        child: MaterialApp(
            theme: ThemeData(
                snackBarTheme: const SnackBarThemeData(
                    behavior: SnackBarBehavior.floating)),
            home: const QuranView())));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('متابعة'));
    await tester.pumpAndSettle();
    expect(find.text('آية 15').hitTestable(), findsOneWidget);
    expect(find.text('ياسر الدوسري'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 160));
    await tester.pumpAndSettle();
    expect(find.text('آية 14').hitTestable(), findsOneWidget);
  });

  testWidgets('search accepts Arabic, English meanings and transliterations',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData(
            snackBarTheme:
                const SnackBarThemeData(behavior: SnackBarBehavior.floating)),
        home: const QuranView()));
    await tester.pumpAndSettle();
    for (final query in ['Al-Kahf', 'the cave', '١٨', 'الكهف']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, q.getSurahNameArabic(18)),
          findsOneWidget);
    }
    await tester.tap(find.widgetWithText(ListTile, q.getSurahNameArabic(18)));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.byIcon(Icons.text_fields_rounded), findsNothing);
    expect(find.text(q.getVerseTranslation(18, 1)), findsNothing);
    await tester.tap(find.byIcon(Icons.translate_outlined));
    await tester.pumpAndSettle();
    expect(find.text(q.getVerseTranslation(18, 1)), findsOneWidget);
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded).first);
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getInt('quran.bookmark'),
        18001);
    await tester.tap(find.byTooltip('إزالة العلامة'));
    await tester.pumpAndSettle();
    expect(
        (await SharedPreferences.getInstance()).containsKey('quran.bookmark'),
        isFalse);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
