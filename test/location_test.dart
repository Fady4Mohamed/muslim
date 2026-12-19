import 'dart:async';
import 'package:dartz/dartz.dart' show Either, right;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:muslim/app/core/api/api_service.dart';
import 'package:muslim/app/core/error/failure.dart';
import 'package:muslim/app/core/location/location_access.dart';
import 'package:muslim/app/featuers/notification/data/repositories/notification_repo_impl.dart';
import 'package:muslim/app/featuers/prayer/data/models/pray_entity_model.dart';
import 'package:muslim/app/featuers/prayer/data/repos/prayer_repo_impl.dart';
import 'package:muslim/app/featuers/prayer/presentation/manger/prayer_details_cubit/prayer_details_cubit.dart';
import 'package:muslim/app/shared/location_prompt.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Location extends LocationAccess {
  bool service = false;
  int prompts = 0;
  LocationPermission status = LocationPermission.denied;
  Completer<LocationPermission>? decision;
  @override
  Future<bool> enabled() async => service;
  @override
  Future<LocationPermission> permission() async => status;
  @override
  Future<LocationPermission> request() async {
    prompts++;
    if (decision != null) status = await decision!.future;
    return status;
  }
}

class _RecoveringLocation extends _Location {
  int attempts = 0;

  @override
  Future<Position> readPosition() async {
    if (++attempts == 1) throw Exception('Provider starting');
    return Position(
        latitude: 30.04,
        longitude: 31.24,
        timestamp: DateTime.now(),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0);
  }
}

class _Calendar extends PrayerRepoImpl {
  _Calendar() : super(ApiServices(Dio()));
  bool fail = false;
  int requests = 0;
  @override
  Future<Either<Failure, List<PrayEntityModel>>> fetchPrayerDrtails(
      {required double lat, required double long}) async {
    requests++;
    if (fail) throw Exception('Calendar unavailable');
    return right(<PrayEntityModel>[]);
  }
}

class _Alerts extends NotificationRepoImpl {
  @override
  Future<void> refresh(Map<String, List<String>> days, String? zone,
      {Map<String, String> sunrises = const {}}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Resume waits for the permission dialog instead of observing denial',
      () async {
    final decision = Completer<LocationPermission>();
    final access = _Location()
      ..service = true
      ..decision = decision;
    final request = access.check(ask: true);
    await Future<void>.delayed(Duration.zero);
    final resume = access.check();
    expect(access.prompts, 1);
    decision.complete(LocationPermission.whileInUse);
    expect(await request, isNull);
    expect(await resume, isNull);
  });

  test('Prayer and Qibla share one retry for a transient provider failure',
      () async {
    final access = _RecoveringLocation()
      ..service = true
      ..status = LocationPermission.whileInUse;
    final fixes = await Future.wait([access.position(), access.position()]);
    expect(access.attempts, 2);
    expect(fixes.first, same(fixes.last));
    expect(access.prompts, 0);
  });

  test('Manual refresh keeps the schedule and distinguishes calendar errors',
      () async {
    SharedPreferences.setMockInitialValues({});
    final access = _Location();
    final calendar = _Calendar();
    final cubit = PrayerDetailsCubit(calendar, _Alerts(), access: access);
    addTearDown(cubit.close);
    await cubit
        .fetchPrayerDetails(city: (name: 'Cairo', lat: 30.04, lng: 31.24));
    expect(cubit.place, 'Cairo');
    final before = cubit.state;
    expect(before, isA<PrayerDetailsCubitSuccess>());
    final refresh = cubit.fetchPrayerDetails();
    expect(cubit.state, same(before));
    await Future.wait([refresh, cubit.fetchPrayerDetails()]);
    expect(calendar.requests, 2);
    calendar.fail = true;
    await cubit.fetchPrayerDetails();
    expect(cubit.state, isA<PrayerCalendarUnavailable>());
    expect(access.prompts, 0);
  });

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
