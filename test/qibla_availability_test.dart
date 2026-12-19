import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim/app/core/location/location_access.dart';
import 'package:muslim/app/featuers/qibla/logic/cubit/qiblah_cubit.dart';
import 'support/test_location.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const compass = MethodChannel('muslim/compass');

  test('Qibla bearings use true north and wrap westward directions', () {
    expect(qiblaBearing(30.0444, 31.2357), closeTo(136.14, .01));
    expect(qiblaBearing(40.7128, -74.006), closeTo(58.48, .01));
    expect(qiblaBearing(25.2048, 55.2708), inInclusiveRange(258, 259));
  });

  test('Concurrent screens share one fix and refresh reads again', () async {
    final location = TestLocation();
    await Future.wait([location.position(), location.position()]);
    expect(location.requests, 1);
    await location.position();
    expect(location.requests, 2);
  });

  test('Reopening while GPS is pending shares a single request', () async {
    final location = TestLocation()..gate = Completer<void>();
    final cubit = QiblahCubit(access: location);
    addTearDown(cubit.close);
    final initial = cubit.show();
    await Future<void>.delayed(Duration.zero);
    expect(location.requests, 1);
    for (var i = 0; i < 20; i++) {
      cubit.hide();
      unawaited(cubit.show());
    }
    cubit.hide();
    location.gate!.complete();
    await initial;
    final north = cubit.state as QiblahNorth;
    await cubit.show();
    expect(cubit.state, same(north));
    expect(location.requests, 1);
  });

  test(
      'A temporary loss retains a labelled bearing but revoked access clears it',
      () async {
    final location = TestLocation();
    final cubit = QiblahCubit(access: location);
    addTearDown(cubit.close);
    await cubit.show();
    location.fail = true;
    await cubit.getQiblaDirection();
    expect((cubit.state as QiblahNorth).lastKnown, isTrue);
    cubit.hide();
    await cubit.show();
    expect(location.requests, 2);
    location.fail = false;
    await cubit.getQiblaDirection();
    expect((cubit.state as QiblahNorth).lastKnown, isFalse);
    cubit.hide();
    location.issue = LocationIssue.blocked;
    await cubit.show();
    expect((cubit.state as QiblahNeedsLocation).issue, LocationIssue.blocked);
    location.issue = null;
    await cubit.show();
    expect(location.requests, 4);
  });

  testWidgets('Live compass survives quick switches, stops hidden and resumes',
      (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const events = MethodChannel('hemanthraj/flutter_compass');
    final commands = <String>[];
    messenger.setMockMethodCallHandler(compass, (_) async => true);
    messenger.setMockMethodCallHandler(events, (call) async {
      commands.add(call.method);
      return null;
    });
    final location = TestLocation();
    final cubit = QiblahCubit(access: location);
    addTearDown(() async {
      if (!cubit.isClosed) await cubit.close();
      messenger.setMockMethodCallHandler(compass, null);
      messenger.setMockMethodCallHandler(events, null);
    });
    void pause() {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    }

    void resume() {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }

    await cubit.show();
    await tester.pump();
    expect(commands, ['listen']);
    await messenger.handlePlatformMessage(events.name,
        events.codec.encodeSuccessEnvelope([90.0, 90.0, 5.0]), null);
    await tester.pump();
    expect((cubit.state as QiblahLoaded).qiblahDirection, closeTo(-46.14, .01));
    Future<void> sample(double heading) async {
      await messenger.handlePlatformMessage(events.name,
          events.codec.encodeSuccessEnvelope([heading, heading, 5.0]), null);
      await tester.pump();
    }

    await sample(double.nan);
    await tester.pump(const Duration(milliseconds: 250));
    expect(cubit.state, isA<QiblahLoaded>());
    await sample(91);
    await tester.pump(const Duration(seconds: 1));
    expect(cubit.state, isA<QiblahLoaded>());
    await sample(double.nan);
    await tester.pump(const Duration(seconds: 1));
    expect(cubit.state, isA<QiblahNorth>());
    await sample(90);
    for (var i = 0; i < 10; i++) {
      cubit.hide();
      await tester.pump(const Duration(milliseconds: 30));
      await cubit.show();
      expect(cubit.state, isA<QiblahLoaded>());
    }
    expect(commands, ['listen']);
    cubit.hide();
    await tester.pump(const Duration(milliseconds: 400));
    expect(commands, ['listen', 'cancel']);
    expect(cubit.state, isA<QiblahNorth>());
    pause();
    resume();
    await tester.pump();
    expect(commands.length, 2);
    await cubit.show();
    await tester.pump();
    pause();
    await tester.pump();
    expect(commands, ['listen', 'cancel', 'listen', 'cancel']);
    resume();
    await tester.pump();
    expect(commands.last, 'listen');
    expect(location.requests, 1);
    await cubit.close();
    await tester.pump();
    expect(commands.last, 'cancel');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  test('iOS without a compass uses location, handles denial and recovers',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(compass, (_) async => false);
    final location = TestLocation()..issue = LocationIssue.needsPermission;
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
