import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:muslim/app/core/utils/appearance.dart';
import 'package:muslim/app/featuers/quran/quran_view.dart';
import 'package:quran/quran.dart' as q;
import 'package:shared_preferences/shared_preferences.dart';

// Requires a connection to the MP3Quran audio server.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Audio follows verses, manual scroll, seek and layout changes',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    final prefs = AppPreferences(await SharedPreferences.getInstance());
    await tester.pumpWidget(PreferencesScope(
        settings: prefs,
        child: MaterialApp(
            theme: appTheme(Brightness.dark), home: const QuranView())));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '26');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, q.getSurahName(26)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    final playing = find.byIcon(Icons.pause_rounded);
    for (var i = 0; i < 120 && playing.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(playing, findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(playing);
    await tester.pumpAndSettle();
    expect(find.text('Verse 1'), findsNWidgets(2));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Follow recitation'));
    await tester.pumpAndSettle();
    expect(find.text('Verse 1').hitTestable(), findsNWidgets(2));
    await tester.tap(find.byIcon(Icons.forward_10_rounded));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final slider = find.byType(Slider);
    final control = tester.widget<Slider>(slider);
    expect(control.value, greaterThan(0));
    control.onChangeEnd!(.80);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    String verseLabel() => tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? '')
        .lastWhere((label) => label.startsWith('Verse '));
    final label = verseLabel();
    debugPrint('Seek to 80%: $label');
    expect(int.parse(label.split(' ').last), greaterThan(100));
    expect(find.text(label).hitTestable(), findsNWidgets(2));
    await prefs.setContinuous(true);
    await tester.pumpAndSettle();
    expect(find.text(label), findsOneWidget);
    tester.widget<Slider>(slider).onChangeEnd!(.20);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(verseLabel(), isNot(label));
    await tester.tap(find.byIcon(Icons.translate_outlined));
    await tester.pumpAndSettle();
    expect(find.text(verseLabel()).hitTestable(), findsNWidgets(2));
    await tester.pageBack();
    await tester.pumpAndSettle();
  });
}
