import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:muslim/app/featuers/azkar/ui/azkar_view.dart';
import 'package:muslim/app/featuers/azkar/ui/azkar_page.dart';
import 'package:muslim/app/featuers/home/presentation/home_view.dart';
import 'package:muslim/app/featuers/qibla/logic/cubit/qiblah_cubit.dart';
import 'package:muslim/app/featuers/qibla/presentation/qiblah_view.dart';
import 'package:muslim/app/shared/navigation_bar.dart';

class AppRouter {
  static const pageNavBar = '/pageNavBar';
  static const homeView = '/homeView';
  static const qiblaView = '/qiblaView';
  static const azkarPage = '/azkarPage';

  // Notification responses may arrive before the first navigator frame.
  static void openAzkar(int id) {
    if (id != 1 && id != 2) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (router.state.uri.path == '$azkarPage/$id') return;
      router.push<void>('$azkarPage/$id');
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  static final router = GoRouter(
    initialLocation: pageNavBar,
    routes: [
      GoRoute(
        path: pageNavBar,
        builder: (context, state) => const CustomPageNavigationBar(),
      ),
      GoRoute(
        path: homeView,
        builder: (context, state) => const HomeView(),
      ),
      GoRoute(
        path: qiblaView,
        builder: (context, state) => BlocProvider(
            create: (_) => QiblahCubit(), child: const QiblahView()),
      ),
      GoRoute(
        path: azkarPage,
        builder: (context, state) => const AzkarView(),
      ),
      GoRoute(
        path: '$azkarPage/:id(1|2)',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return AzkarPage(
              id: id, title: id == 1 ? 'أذكار الصباح' : 'أذكار المساء');
        },
      ),
    ],
  );
}
