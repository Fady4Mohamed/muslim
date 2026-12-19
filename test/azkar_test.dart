import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim/app/featuers/azkar/journal.dart';
import 'package:muslim/app/featuers/azkar/models/azkar_details_model.dart';
import 'package:muslim/app/featuers/azkar/ui/azkar_details_card.dart';
import 'package:muslim/app/featuers/azkar/ui/tasbih_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Weekly history preserves gaps, migrations and individual readings',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('streak.1', ['98', '8']);
    final today = Journal(prefs, 100);
    expect(today.readingWeek(1), {94, 95, 96, 97, 98});
    await today.save('reader.1', 3);
    await today.complete(3);
    expect(today.dailyCount, 0);
    await today.complete(1);
    await today.complete(1);
    expect(today.dailyCount, 1);
    expect(today.streak(1), 1);
    expect(today.readingWeek(1), {94, 95, 96, 97, 98, 100});
    await today.complete(2);
    expect(today.dailyCount, 2);
    expect(today.readingWeek(2), {100});
    expect(Journal(prefs, 101).readingWeek(1), {95, 96, 97, 98, 100});
  });

  test('morning and evening have independent, once-per-day streaks', () async {
    final prefs = await SharedPreferences.getInstance();
    final start = civilDay(DateTime(2026, 12, 31, 23, 59));
    final today = Journal(prefs, start);
    await today.complete(1);
    await today.complete(1);
    expect(today.streak(1), 1);
    expect(today.streak(2), 0);
    final tomorrow = Journal(prefs, civilDay(DateTime(2027, 1, 1)));
    expect(tomorrow.done(1), isFalse);
    expect(tomorrow.streak(1), 1);
    await tomorrow.complete(1);
    await tomorrow.complete(2);
    expect(tomorrow.streak(1), 2);
    expect(tomorrow.streak(2), 1);
    final afterGap = Journal(prefs, start + 3);
    expect(afterGap.streak(1), 0);
    await afterGap.complete(1);
    expect(afterGap.streak(1), 1);
  });

  test('resume only on the same day until a collection is finished', () async {
    final prefs = await SharedPreferences.getInstance();
    final today = Journal(prefs, 50);
    await today.save('reader.2', 9);
    expect(Journal(prefs, 50).progress('reader.2'), 9);
    expect(Journal(prefs, 51).progress('reader.2'), 0);
    expect(today.done(2), isFalse);
    await today.complete(2);
    expect(today.progress('reader.2'), 0);
    expect(today.done(2), isTrue);
  });

  testWidgets('compact reader keeps Arabic RTL and persists navigation',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final journal = Journal(prefs, 20);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
      width: 320,
      height: 480,
      child: AzkarDetailsCard(id: 1, journal: journal, details: [
        AzkarDetailsModel(1, 'سبحان الله', 'مسلم'),
        AzkarDetailsModel(1, 'الحمد لله', 'البخاري'),
      ]),
    ))));
    expect(Directionality.of(tester.element(find.byType(SelectableText))),
        TextDirection.rtl);
    expect(
        tester
            .widget<SelectableText>(find.byType(SelectableText))
            .style
            ?.fontFamily,
        'AmiriQuran');
    await tester.tap(find.byIcon(Icons.done_rounded));
    await tester.pumpAndSettle();
    expect(journal.progress('reader.1'), 1);
    expect(journal.done(1), isFalse);
    expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(journal.progress('reader.1'), 0);
  });

  testWidgets('tasbih stores each phrase separately and supports undo',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TasbihView()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اضغط للتسبيح'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.text(phrases[1]));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.text(phrases[0]));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('تراجع'), 100);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('tasbih reset clears only the confirmed phrase', (tester) async {
    final journal = Journal(
        await SharedPreferences.getInstance(), civilDay(DateTime.now()));
    await journal.save('tasbih.count.0', 34);
    await journal.save('tasbih.count.1', 9);
    await tester.pumpWidget(const MaterialApp(home: TasbihView()));
    await tester.pumpAndSettle();
    final resetButton = find.byIcon(Icons.restart_alt_rounded);
    await tester.scrollUntilVisible(resetButton, 100);
    await tester.tap(resetButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(journal.progress('tasbih.count.0'), 34);
    await tester.tap(resetButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'تصفير'));
    await tester.pumpAndSettle();
    expect(journal.progress('tasbih.count.0'), 0);
    expect(journal.progress('tasbih.count.1'), 9);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
