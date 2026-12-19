import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:muslim/app/core/location/location_access.dart';
import 'package:muslim/app/featuers/qibla/logic/cubit/qiblah_cubit.dart';

class _Location extends LocationAccess {
  int requests = 0;
  LocationIssue? issue;
  bool fail = false;

  @override
  Future<LocationIssue?> check({bool ask = false}) async => issue;

  @override
  Future<Position> readPosition() async {
    requests++;
    if (fail) throw TimeoutException('no fix');
    return Position(
        latitude: 30.0444,
        longitude: 31.2357,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const compass = MethodChannel('muslim/compass');

  test('Qibla bearings use true north and wrap westward directions', () {
    expect(qiblaBearing(30.0444, 31.2357), closeTo(136.14, .01));
    expect(qiblaBearing(40.7128, -74.006), closeTo(58.48, .01));
    expect(qiblaBearing(25.2048, 55.2708), inInclusiveRange(258, 259));
  });

  test('Concurrent screens share one fix and refresh reads again', () async {
    final location = _Location();
    await Future.wait([location.position(), location.position()]);
    expect(location.requests, 1);
    await location.position();
    expect(location.requests, 2);
  });

  test('iOS without a compass uses location, handles denial and recovers',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(compass, (_) async => false);
    final location = _Location()..issue = LocationIssue.needsPermission;
    final cubit = QiblahCubit(access: location);
    addTearDown(() async {
      await cubit.close();
      messenger.setMockMethodCallHandler(compass, null);
      debugDefaultTargetPlatformOverride = null;
    });
    await cubit.getQiblaDirection();
    expect(cubit.state, isA<QiblahNeedsLocation>());
    expect(location.requests, 0);
    location.issue = null;
    location.fail = true;
    await cubit.getQiblaDirection();
    expect(
        (cubit.state as QiblahNeedsLocation).issue, LocationIssue.unavailable);
    location.fail = false;
    await cubit.getQiblaDirection();
    expect((cubit.state as QiblahNorth).bearing, closeTo(136.14, .01));
    location.issue = LocationIssue.blocked;
    await cubit.getQiblaDirection();
    expect((cubit.state as QiblahNeedsLocation).issue, LocationIssue.blocked);
  });
}
