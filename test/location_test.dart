import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:muslim/app/core/api/api_service.dart';
import 'package:muslim/app/core/location/location_access.dart';
import 'package:muslim/app/featuers/notification/data/repositories/notification_repo_impl.dart';
import 'package:muslim/app/featuers/prayer/data/repos/prayer_repo_impl.dart';
import 'package:muslim/app/featuers/prayer/presentation/manger/prayer_details_cubit/prayer_details_cubit.dart';
import 'package:muslim/app/shared/location_prompt.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Location extends LocationAccess {
  bool service = false;
  int prompts = 0;
  LocationPermission status = LocationPermission.denied;
  @override
  Future<bool> enabled() async => service;
  @override
  Future<LocationPermission> permission() async => status;
  @override
  Future<LocationPermission> request() async {
    prompts++;
    return status;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Service off, denied, blocked and restored access stay distinct',
      () async {
    final access = _Location();
    expect(await access.check(ask: true), LocationIssue.servicesOff);
    access.service = true;
    expect(await access.check(), LocationIssue.needsPermission);
    expect(access.prompts, 0);
    await Future.wait([access.check(ask: true), access.check(ask: true)]);
    expect(access.prompts, 1);
    access.status = LocationPermission.deniedForever;
    expect(await access.check(ask: true), LocationIssue.blocked);
    expect(access.prompts, 1);
    access.status = LocationPermission.whileInUse;
    expect(await access.check(), isNull);
    access.status = LocationPermission.denied;
    expect(await access.check(), LocationIssue.needsPermission);
  });
  test('Opening and resuming do not request access after denial', () async {
    SharedPreferences.setMockInitialValues({});
    final access = _Location()..service = true;
    final cubit = PrayerDetailsCubit(
        PrayerRepoImpl(ApiServices(Dio())), NotificationRepoImpl(),
        access: access);
    addTearDown(cubit.close);
    await cubit.fetchPrayerDetails();
    await cubit.recheck();
    expect(access.prompts, 0);
    await cubit.fetchPrayerDetails(useDevice: true);
    await cubit.recheck();
    expect(access.prompts, 1);
    expect((cubit.state as PrayerLocationNeeded).issue,
        LocationIssue.needsPermission);
    access.service = false;
    await cubit.recheck();
    expect(
        (cubit.state as PrayerLocationNeeded).issue, LocationIssue.servicesOff);
  });
  testWidgets('Location off offers city choice, denied requests only on tap',
      (tester) async {
    int requests = 0;
    int picks = 0;
    Future<void> render(LocationIssue issue) => tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: LocationPrompt(
                issue: issue,
                retry: () => requests++,
                chooseCity: () => picks++))));
    await render(LocationIssue.servicesOff);
    expect(find.text('إعدادات الموقع'), findsOneWidget);
    await tester.tap(find.text('اختيار مدينة'));
    expect(picks, 1);
    await render(LocationIssue.blocked);
    expect(find.text('إعدادات التطبيق'), findsOneWidget);
    await render(LocationIssue.needsPermission);
    expect(requests, 0);
    await tester.tap(find.text('استخدام موقعي'));
    expect(requests, 1);
  });
}
