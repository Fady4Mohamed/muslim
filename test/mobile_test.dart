import 'dart:io';
import 'package:muslim/app/featuers/azkar/journal.dart';
import 'package:muslim/app/featuers/azkar/ui/reading_notice.dart';
import 'package:muslim/app/featuers/azkar/ui/azkar_view.dart';
import 'package:muslim/app/featuers/notification/presentation/prayer_alerts_tile.dart';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim/app/core/api/api_service.dart';
import 'package:muslim/app/core/routing/app_router.dart';
import 'package:muslim/app/featuers/azkar/ui/azkar_page.dart';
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
import 'support/test_location.dart';

class _SampleTimes extends PrayerDetailsCubit {
  _SampleTimes(NotificationRepoImpl notifications, {TestLocation? location})
      : super(PrayerRepoImpl(ApiServices(Dio())), notifications,
            access: location) {
    prayerRepoImpl.date = '19 Dec 2026';
    prayerRepoImpl.hijri = '09-07-1448';
    emit(PrayerDetailsCubitSuccess([
      for (final time in ['05:02', '12:01', '15:13', '17:22', '18:42'])
        PrayEntityModel(time: time, name: '', sun: '', image: '')
    ]));
  }
}

class _TestAlerts extends NotificationRepoImpl {
  @override
  Future<void> completedAzkar(int id, int day) async {}

  _TestAlerts() {
    isInitialized = true;
    until = DateTime(2026, 12, 25);
  }

  @override
  Future<void> setAzkarReminder(int id, bool enabled) async {
    if (id == 1) {
      morning = enabled;
    } else {
      evening = enabled;
    }
    updates.value++;
  }

  @override
  Future<void> sync({bool? sound, bool? early}) async {
    busy = true;
    updates.value++;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (sound != null) athan = sound;
    if (early != null) reminder = early;
    busy = false;
    updates.value++;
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
  testWidgets(
      'Both prayer switches can change before the status animation finishes',
      (tester) async {
    final alerts = _TestAlerts();
    await tester.pumpWidget(RepositoryProvider<NotificationRepoImpl>.value(
        value: alerts,
        child: const MaterialApp(home: Scaffold(body: PrayerAlertsTile()))));
    await tester.pumpAndSettle();
    for (final icon in [
      Icons.volume_up_rounded,
      Icons.notifications_none_rounded,
      Icons.volume_up_rounded,
      Icons.notifications_none_rounded
    ]) {
      await tester.tap(find.byIcon(icon));
      await tester.pump();
      expect(alerts.busy, isTrue);
      await tester.pump(const Duration(milliseconds: 25));
      expect(alerts.busy, isFalse);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    expect(alerts.athan && alerts.reminder, isTrue);
  });

  testWidgets('Morning and evening alert taps open the matching reader',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final alerts = _TestAlerts();
    AppRouter.openAzkar(1);
    await tester.pumpWidget(RepositoryProvider<NotificationRepoImpl>.value(
        value: alerts,
        child: BlocProvider<PrayerDetailsCubit>(
            create: (_) => _SampleTimes(alerts),
            child: MaterialApp.router(routerConfig: AppRouter.router))));
    await tester.pumpAndSettle();
    expect(tester.widget<AzkarPage>(find.byType(AzkarPage)).id, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    AppRouter.openAzkar(2);
    await tester.pumpAndSettle();
    expect(tester.widget<AzkarPage>(find.byType(AzkarPage)).id, 2);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(CustomPageNavigationBar), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Qibla returns on the first frame without another GPS lookup',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final alerts = _TestAlerts();
    final location = TestLocation();
    await tester.pumpWidget(RepositoryProvider<NotificationRepoImpl>.value(
        value: alerts,
        child: BlocProvider<PrayerDetailsCubit>(
            create: (_) => _SampleTimes(alerts, location: location),
            child: const MaterialApp(home: CustomPageNavigationBar()))));
    await tester.pumpAndSettle();
    expect(location.requests, 0);
    await tester.tap(find.byKey(const ValueKey('tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('136°'), findsOneWidget);
    location.fail = true;
    for (final tab in [0, 1, 2, 3, 2, 0, 3, 1, 0, 3]) {
      await tester.tap(find.byKey(ValueKey('tab-$tab')));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('136°'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    expect(location.requests, 1);
    expect(find.text('136°'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Rapid tab changes and Adhkar back navigation dispose outgoing pages',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final alerts = _TestAlerts();
    await tester.pumpWidget(RepositoryProvider<NotificationRepoImpl>.value(
        value: alerts,
        child: BlocProvider<PrayerDetailsCubit>(
            create: (_) => _SampleTimes(alerts),
            child: const MaterialApp(home: CustomPageNavigationBar()))));
    await tester.pumpAndSettle();
    for (final i in [1, 3, 1, 3, 2, 3, 0, 3]) {
      await tester.tap(find.byKey(ValueKey('tab-$i')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(find.byType(AzkarView), i == 3 ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('أذكار الصباح'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.done_rounded));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byType(SelectableText), findsOneWidget);
    }
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AzkarView), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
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
        SharedPreferences.setMockInitialValues(
            {'language': language, 'continuous': false});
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
          if (i == 2) {
            await tester.tap(find.byIcon(Icons.notifications_active_outlined));
            await settle();
            await _capture(tester, '$key-reminders');
            final morning = find.byKey(const ValueKey('adhkar-reminder-1'));
            final evening = find.byKey(const ValueKey('adhkar-reminder-2'));
            await tester.ensureVisible(morning);
            await tester.tap(morning);
            await settle();
            expect(tester.widget<SwitchListTile>(morning).value, isFalse);
            expect(tester.widget<SwitchListTile>(evening).value, isTrue);
            await tester.tap(morning);
            await tester.ensureVisible(find.byType(CloseButton));
            await tester.tap(find.byType(CloseButton));
            await settle();
            final store = await SharedPreferences.getInstance();
            final day = civilDay(DateTime.now());
            await store.setStringList('streak.1', ['${day - 1}', '6']);
            await store.setStringList('streak.2', ['${day - 1}', '3']);
            await Journal(store, day).complete(1);
            await settle();
            expect(find.text('1/2'), findsOneWidget);
            await _capture(tester, '$key-streaks');
            final journal = Journal(store, day);
            final entries = await Library.entries;
            final last = entries.where((e) => e.sectionId == 2).length - 1;
            for (final first in [true, false]) {
              await journal.save('reader.2', last);
              final card =
                  find.text(english ? 'Evening adhkar' : 'أذكار المساء');
              if (card.hitTestable().evaluate().isEmpty) {
                await tester.ensureVisible(card);
              }
              await tester.tap(card);
              await settle();
              await tester.tap(find.byIcon(Icons.done_all_rounded));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 420));
              await tester.pump(const Duration(milliseconds: 500));
              expect(journal.streak(2), 4);
              expect(find.byType(StreakFlame),
                  first ? findsOneWidget : findsNothing);
              expect(find.byType(SnackBar), findsOneWidget);
              await tester.pump(const Duration(milliseconds: 780));
              if (first) await _capture(tester, '$key-flame');
              await tester.pump(const Duration(seconds: 6));
              await settle();
            }
          }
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
