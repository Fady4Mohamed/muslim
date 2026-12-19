import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app/core/api/api_service.dart';
import 'app/core/routing/app_router.dart';
import 'app/core/utils/appearance.dart';
import 'app/featuers/notification/data/repositories/notification_repo_impl.dart';
import 'app/featuers/notification/presentation/cubit/notification_cubit.dart';
import 'app/featuers/out/presentation/ui/outer_view.dart';
import 'app/featuers/prayer/data/repos/prayer_repo_impl.dart';
import 'app/featuers/prayer/presentation/manger/prayer_details_cubit/prayer_details_cubit.dart';
import 'app/featuers/quran/quran_view.dart';
import 'app/featuers/quran/recitation_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Alexandria', 'ScheherazadeNew', 'AmiriQuran']) {
      yield LicenseEntryWithLineBreaks(
          [font], await rootBundle.loadString('assets/fonts/$font-OFL.txt'));
    }
  });
  final settings = AppPreferences(await SharedPreferences.getInstance());
  final notifications = NotificationRepoImpl()
    ..onOpenAzkar = AppRouter.openAzkar;
  var language = settings.language;
  final recitation = RecitationSession();
  try {
    await initializeRecitation(recitation, english: language == 'en');
  } catch (error) {
    // OS media controls must not block reading or prayer times at startup.
    debugPrint('Background controls unavailable: $error');
  }
  settings.addListener(() {
    if (settings.language == language) return;
    language = settings.language;
    updateWidgetLanguage(language);
    notifications.sync();
  });
  updateWidgetLanguage(language);
  runApp(MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: notifications),
        RepositoryProvider.value(value: recitation),
      ],
      child: MultiBlocProvider(providers: [
        BlocProvider(
            create: (_) => PrayerDetailsCubit(
                PrayerRepoImpl(ApiServices(Dio())), notifications)
              ..fetchPrayerDetails()),
        BlocProvider(
            lazy: false,
            create: (_) =>
                NotificationCubit(notifications)..initializeNotifications()),
      ], child: PreferencesScope(settings: settings, child: const Muslim()))));
}

class Muslim extends StatelessWidget {
  const Muslim({super.key});
  @override
  Widget build(BuildContext context) {
    final settings = PreferencesScope.maybeOf(context)!;
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Muslim',
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      themeMode: settings.mode,
      locale: Locale(settings.language),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
            data: media.copyWith(
                textScaler: _TextScale(media.textScaler, settings.textScale)),
            child: child!);
      },
      routerConfig: AppRouter.router,
    );
  }
}

class _TextScale extends TextScaler {
  const _TextScale(this.system, this.factor);
  final TextScaler system;
  final double factor;
  @override
  double scale(double fontSize) => system.scale(fontSize) * factor;
  @override
  double get textScaleFactor => scale(14) / 14;
}
