import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:audio_service/audio_service.dart';
import 'package:quran/quran.dart' as q;
import 'support/test_audio.dart';
import 'package:muslim/app/core/utils/appearance.dart';
import 'package:muslim/app/featuers/quran/quran_view.dart';
import 'package:muslim/app/featuers/quran/recitation_timing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Continuous reading defaults on and respects a saved opt-out', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final prefs = AppPreferences(store);
    expect(prefs.continuous, isTrue);
    await prefs.setContinuous(false);
    expect(AppPreferences(store).continuous, isFalse);
  });

  late RecitationTiming data;
  setUpAll(() async {
    data = await RecitationTiming.load(26);
  });

  testWidgets(
      'Leaving the reader keeps one player and reopening follows native controls',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'language': 'en', 'quran.bookmark': 26001, 'continuous': false});
    final prefs = AppPreferences(await SharedPreferences.getInstance());
    final audio = TestAudio();
    var created = 0;
    final session = RecitationSession(createPlayer: () {
      created++;
      return audio;
    });
    addTearDown(session.dispose);
    await tester.binding.setSurfaceSize(const Size(350, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(RepositoryProvider.value(
        value: session,
        child: PreferencesScope(
            settings: prefs, child: const MaterialApp(home: QuranView()))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue reading'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    final media = audio.tag as MediaItem;
    expect(media.id, recitationUrl(26));
    expect(media.title, 'Surah ${q.getSurahName(26)}');
    expect(media.artist, 'Yasser Al-Dosari');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(audio.playing, isTrue);
    expect(audio.hasListener, isFalse);
    expect(find.byTooltip('Pause'), findsOneWidget);

    // The OS can pause or seek while the reader has no listeners.
    await session.pause();
    final verseStart = Duration(
        milliseconds: data.entries.firstWhere((e) => e.verse == 171).start);
    await session.seek(verseStart + const Duration(seconds: 15));
    await session.rewind();
    expect(audio.position, verseStart);
    expect(audio.playing, isFalse);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play'), findsOneWidget);
    await tester.tap(find.text('Yasser Al-Dosari'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('Verse 171').hitTestable(), findsNWidgets(2));
    await tester.tap(find.byTooltip('Play'));
    await tester.pumpAndSettle();
    expect(audio.playing, isTrue);
    expect(created, 1);
    expect(audio.clocks, 1);
    expect(audio.loads, 1);
    expect(find.byIcon(Icons.stop_rounded), findsNothing);
    await session.stop();
    await tester.pumpAndSettle();
    expect(audio.playing, isFalse);
    expect(find.byType(Slider), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Stop recitation'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('Background rewind is exposed, keeps playing and stops at zero',
      () async {
    final audio = TestAudio();
    final session = RecitationSession(createPlayer: () => audio);
    addTearDown(session.dispose);
    await session.toggle(18, english: false);
    final state = session.playbackState.value;
    expect(
        state.controls.map((c) => c.action), isNot(contains(MediaAction.stop)));
    expect(state.controls.first.action, MediaAction.rewind);
    expect(state.androidCompactActionIndices, contains(0));
    expect(session.mediaItem.value!.duration, audio.duration);
    await session.seek(const Duration(seconds: 22));
    await session.rewind();
    expect(
        session.playbackState.value.updatePosition, const Duration(seconds: 7));
    await session.rewind();
    expect(audio.position, Duration.zero);
    expect(audio.playing, isTrue);
    await session.stop();
    expect(session.playbackState.value.controls, isEmpty);
    expect(session.mediaItem.value, isNull);
  });

  test(
      'A stop during loading prevents a late start, then another surah can play',
      () async {
    final audio = TestAudio()..loadGate = Completer<void>();
    final session = RecitationSession(createPlayer: () => audio);
    addTearDown(session.dispose);
    final pending = session.toggle(26, english: false);
    await Future<void>.delayed(Duration.zero);
    expect(audio.loads, 1);
    final media = audio.tag as MediaItem;
    expect(media.title, 'سورة ${q.getSurahNameArabic(26)}');
    expect(media.artist, 'ياسر الدوسري');
    await session.stop();
    audio.loadGate!.complete();
    await pending;
    expect(session.number, isNull);
    expect(audio.playing, isFalse);
    await session.toggle(18, english: true);
    expect(session.number, 18);
    expect(audio.playing, isTrue);
    await session.toggle(26, english: true);
    expect(session.number, 26);
    expect(audio.loads, 3);
    expect(audio.playing, isTrue);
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
    SharedPreferences.setMockInitialValues(
        {'language': 'en', 'continuous': false});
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
