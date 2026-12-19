import 'dart:io';
import 'package:muslim/app/featuers/azkar/journal.dart';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim/app/core/api/api_service.dart';
import 'package:muslim/app/core/utils/appearance.dart';
import 'package:muslim/app/featuers/notification/data/repositories/notification_repo_impl.dart';
import 'package:muslim/app/featuers/prayer/data/models/pray_entity_model.dart';
import 'package:muslim/app/featuers/prayer/data/repos/prayer_repo_impl.dart';
import 'package:muslim/app/featuers/prayer/presentation/manger/prayer_details_cubit/prayer_details_cubit.dart';
import 'package:muslim/app/shared/navigation_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:muslim/app/featuers/quran/quran_view.dart';
import 'package:muslim/app/featuers/quran/recitation_timing.dart';
import 'package:quran/quran.dart' as q;
import 'support/test_audio.dart';

class _SampleTimes extends PrayerDetailsCubit {
  _SampleTimes(NotificationRepoImpl notifications)
      : super(PrayerRepoImpl(ApiServices(Dio())), notifications) {
    prayerRepoImpl.date = '19 Dec 2026';
    prayerRepoImpl.hijri = '09-07-1448';
    emit(PrayerDetailsCubitSuccess([
      for (final time in ['05:02', '12:01', '15:13', '17:22', '18:42'])
        PrayEntityModel(time: time, name: '', sun: '', image: '')
    ]));
  }
}

class _TestAlerts extends NotificationRepoImpl {
  _TestAlerts() {
    isInitialized = true;
    until = DateTime(2026, 12, 25);
  }
}

const previews = bool.fromEnvironment('PREVIEWS');

Future<void> _capture(WidgetTester tester, String name) async {
  if (!previews) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('screen')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await Directory('build/previews').create(recursive: true);
    await File('build/previews/$name.png')
        .writeAsBytes(data!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await Library.names;
    await Library.entries;
    for (final font in [
      'Alexandria',
      'ScheherazadeNew',
      'AmiriQuran',
      'MaterialIcons'
    ]) {
      final loader = FontLoader(font)
        ..addFont(rootBundle.load(font == 'MaterialIcons'
            ? 'fonts/MaterialIcons-Regular.otf'
            : 'assets/fonts/$font.ttf'));
      await loader.load();
    }
  });
  for (final brightness in Brightness.values) {
    testWidgets(
        'Continuous reading toggles a bookmark without reflow in ${brightness.name}',
        (tester) async {
      SharedPreferences.setMockInitialValues({'continuous': true});
      final store = await SharedPreferences.getInstance();
      final prefs = AppPreferences(store);
      final audio = TestAudio();
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(RepaintBoundary(
          key: const ValueKey('screen'),
          child: PreferencesScope(
              settings: prefs,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: appTheme(brightness),
                  locale: const Locale('ar'),
                  supportedLocales: const [Locale('ar'), Locale('en')],
                  localizationsDelegates: GlobalMaterialLocalizations.delegates,
                  home: SurahReader(26, 1, createPlayer: () => audio)))));
      await tester.pumpAndSettle();
      final data = (await tester.runAsync(() => RecitationTiming.load(26)))!;
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pumpAndSettle();
      await tester.runAsync(() async => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await audio.seek(Duration(
          milliseconds: data.entries.firstWhere((e) => e.verse == 4).start));
      await tester.pumpAndSettle();

      Offset marker(int verse) {
        final symbol = q.getVerseEndSymbol(verse);
        final finder = find.byWidgetPredicate((widget) =>
            widget is RichText &&
            widget.text
                .toPlainText(includeSemanticsLabels: false)
                .contains(symbol));
        final paragraph = tester.renderObject<RenderParagraph>(finder.first);
        final index = paragraph.text
            .toPlainText(includeSemanticsLabels: false)
            .indexOf(symbol);
        final box = paragraph
            .getBoxesForSelection(TextSelection(
                baseOffset: index, extentOffset: index + symbol.length))
            .first;
        return paragraph.localToGlobal(box.toRect().center);
      }

      final spot = marker(3);
      await tester.tapAt(spot);
      await tester.pumpAndSettle();
      expect(store.getInt('quran.bookmark'), 26003);
      expect(marker(3), spot);
      await _capture(tester, 'ar-${brightness.name}-bookmarked');
      await tester.tapAt(spot);
      await tester.pumpAndSettle();
      expect(store.containsKey('quran.bookmark'), isFalse);
      await tester.tapAt(marker(4));
      await tester.pumpAndSettle();
      expect(store.getInt('quran.bookmark'), 26004);
      await tester.tapAt(marker(4));
      await tester.pumpAndSettle();
      expect(store.containsKey('quran.bookmark'), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  for (final english in [false, true]) {
    for (final brightness in Brightness.values) {
      final language = english ? 'en' : 'ar';
      final key = '$language-${brightness.name}';
      testWidgets('Mobile navigation and reading $key', (tester) async {
        SharedPreferences.setMockInitialValues({'language': language});
        final prefs = AppPreferences(await SharedPreferences.getInstance());
        await tester.binding.setSurfaceSize(
            previews ? const Size(390, 844) : const Size(320, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(RepaintBoundary(
            key: const ValueKey('screen'),
            child: PreferencesScope(
                settings: prefs,
                child: RepositoryProvider<NotificationRepoImpl>(
                  create: (_) => _TestAlerts(),
                  child: BlocProvider<PrayerDetailsCubit>(
                    create: (context) =>
                        _SampleTimes(context.read<NotificationRepoImpl>()),
                    child: MaterialApp(
                      debugShowCheckedModeBanner: false,
                      theme: appTheme(brightness),
                      locale: Locale(language),
                      supportedLocales: const [Locale('ar'), Locale('en')],
                      localizationsDelegates:
                          GlobalMaterialLocalizations.delegates,
                      builder: (context, child) => MediaQuery(
                          data: MediaQuery.of(context).copyWith(
                              textScaler:
                                  const TextScaler.linear(previews ? 1 : 1.2)),
                          child: child!),
                      home: const CustomPageNavigationBar(),
                    ),
                  ),
                ))));
        Future<void> settle() async {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pump(const Duration(milliseconds: 450));
          expect(tester.takeException(), isNull);
        }

        await settle();
        expect(find.text(english ? 'Daily reading' : 'وِرد اليوم'),
            findsOneWidget);
        await _capture(tester, '$key-home');
        await tester.tap(find.byIcon(Icons.settings_outlined));
        await settle();
        await _capture(tester, '$key-settings');
        await tester.tap(find.byIcon(Icons.close_rounded));
        await settle();
        final labels = english
            ? ['Prayer', 'Quran', 'Adhkar', 'Home']
            : ['الصلاة', 'القرآن', 'الأذكار', 'الرئيسية'];
        for (var i = 0; i < labels.length; i++) {
          await tester.tap(find
              .descendant(
                  of: find.byType(NavigationBar),
                  matching: find.text(labels[i]))
              .last);
          await settle();
          final tab = find.byKey(ValueKey('tab-${(i + 1) % 4}'));
          final indicator =
              find.byKey(const ValueKey('selected-tab-background'));
          final bounds = tester.getRect(tab);
          final selected = tester.getRect(indicator);
          final pressed = tester
              .widget<InkWell>(tab)
              .customBorder!
              .getOuterPath(bounds)
              .getBounds();
          expect((bounds.center - selected.center).distance, lessThan(.01));
          expect(selected.width, closeTo(selected.height, .01));
          expect(pressed.width, closeTo(pressed.height, .01));
          expect(pressed.width, closeTo(selected.width - 4, .01));
          expect((pressed.center - selected.center).distance, lessThan(.01));
          expect(bounds.shortestSide, greaterThanOrEqualTo(48));
          await _capture(tester, '$key-tab$i');
          if (i == 1 || i == 2) {
            final target = i == 1
                ? (english ? 'Surah of the day' : 'سورة اليوم')
                : (english ? 'Morning adhkar' : 'أذكار الصباح');
            final friday = i == 1 && DateTime.now().weekday == DateTime.friday;
            final item = find.text(
                friday ? (english ? 'Friday reading' : 'ورد الجمعة') : target);
            await tester.ensureVisible(item.first);
            await tester.tap(item.first);
            await settle();
            expect(find.byIcon(Icons.text_fields_rounded), findsNothing);
            await _capture(tester, '$key-reader$i');
            if (i == 1) {
              await prefs.setContinuous(true);
              await settle();
              expect(find.byIcon(Icons.bookmark_border_rounded), findsNothing);
              await _capture(tester, '$key-continuous');
              await tester.tap(find.byIcon(Icons.translate_outlined));
              await settle();
              expect(find.byIcon(Icons.bookmark_border_rounded), findsWidgets);
              await _capture(tester, '$key-translation');
            }
            await tester.tap(find.byType(BackButton));
            await settle();
          }
        }
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
