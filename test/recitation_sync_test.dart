import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/test_audio.dart';
import 'package:muslim/app/core/utils/appearance.dart';
import 'package:muslim/app/featuers/quran/quran_view.dart';
import 'package:muslim/app/featuers/quran/recitation_timing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late RecitationTiming data;
  setUpAll(() async {
    data = await RecitationTiming.load(26);
  });

  testWidgets('Rapid pause and seek taps keep the timeline mounted and stable',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final audio = TestAudio();
    await tester.pumpWidget(
        MaterialApp(home: SurahReader(26, 1, createPlayer: () => audio)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    final slider = find.byType(Slider);
    final timeline = tester.element(slider);
    final bounds = tester.getRect(slider);
    final pause = tester.getCenter(find.byIcon(Icons.pause_rounded));
    audio.pauseGate = Completer<void>();
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(pause);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.element(slider), same(timeline));
      expect(tester.getRect(slider), bounds);
      expect(find.byIcon(Icons.forward_10_rounded), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    }
    audio.pauseGate!.complete();
    await tester.pumpAndSettle();

    audio.seekGate = Completer<void>();
    for (final fraction in [.25, .75]) {
      await tester.tapAt(
          Offset(bounds.left + bounds.width * fraction, bounds.center.dy));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.element(slider), same(timeline));
      expect(tester.widget<Slider>(slider).value, closeTo(fraction, .08));
    }
    final last = tester.widget<Slider>(slider).value;
    expect(audio.seekCount, 1);
    audio.seekGate!.complete();
    await tester.pumpAndSettle();
    expect(audio.seekCount, 2);
    expect(audio.position, audio.duration * last);
    expect(tester.widget<Slider>(slider).value, closeTo(last, .001));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Highlight follows the recording across the lazy reader in both layouts',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    final prefs = AppPreferences(await SharedPreferences.getInstance());
    final audio = TestAudio();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(PreferencesScope(
        settings: prefs,
        child: MaterialApp(
            theme: appTheme(Brightness.dark),
            home: SurahReader(26, 80, createPlayer: () => audio))));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    // The bundle was read outside the fake widget clock in setUpAll.
    await tester.runAsync(() async => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(audio.hasListener, isTrue);

    Future<void> tick(int verse) async {
      await audio.seek(Duration(
          milliseconds:
              data.entries.firstWhere((r) => r.verse == verse).start));
      await tester.pump();
      await tester.pumpAndSettle();
    }

    await tick(1);
    expect(find.text('Verse 1').hitTestable(), findsNWidgets(2));
    await tick(2);
    expect(find.byIcon(Icons.graphic_eq_rounded).hitTestable(), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -360));
    await tester.pumpAndSettle();
    await tick(171);
    expect(find.text('Follow recitation'), findsOneWidget);
    expect(find.text('Verse 171'), findsOneWidget);
    await tester.tap(find.text('Follow recitation'));
    await tester.pumpAndSettle();
    expect(find.text('Verse 171').hitTestable(), findsNWidgets(2));
    await prefs.setContinuous(true);
    await tester.pumpAndSettle();
    await tick(20);
    await tick(21);
    expect(find.text('Verse 21'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.translate_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Verse 21').hitTestable(), findsNWidgets(2));
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pumpAndSettle();
    expect(audio.playing, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
