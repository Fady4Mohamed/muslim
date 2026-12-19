import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_compass_v2/flutter_compass_v2.dart';
import 'package:flutter_qiblah/flutter_qiblah.dart';
import 'package:geolocator/geolocator.dart';
import '../../../../core/location/location_access.dart';

part 'qiblah_state.dart';

double qiblaBearing(double latitude, double longitude) =>
    Geolocator.bearingBetween(latitude, longitude, 21.422487, 39.826206) % 360;

class QiblahCubit extends Cubit<QiblahState> {
  QiblahCubit({LocationAccess? access})
      : location = access ?? LocationAccess.shared,
        super(QiblahInitial()) {
    _listener = AppLifecycleListener(
        onResume: () => getQiblaDirection(), onPause: _stopReading);
  }
  final LocationAccess location;
  late final AppLifecycleListener _listener;
  StreamSubscription<CompassEvent>? _subscription;
  int _generation = 0;

  Future<void> _stopReading() async {
    _generation++;
    final old = _subscription;
    _subscription = null;
    await old?.cancel();
  }

  Future<bool> _headingAvailable() async {
    if (kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await const MethodChannel('muslim/compass')
              .invokeMethod<bool>('headingAvailable') ??
          false;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await FlutterQiblah.androidDeviceSensorSupport() ?? false;
    }
    return false;
  }

  Future<void> getQiblaDirection({bool ask = false}) async {
    if (isClosed) return;
    final stopped = _stopReading();
    final generation = _generation;
    bool active() => !isClosed && generation == _generation;
    if (state is! QiblahNorth) emit(QiblahLoading());
    await stopped;
    if (!active()) return;
    final issue = await location.check(ask: ask);
    if (!active()) return;
    if (issue != null) {
      emit(QiblahNeedsLocation(issue));
      return;
    }

    late final Position fix;
    try {
      fix = await location.position();
    } catch (_) {
      if (!active()) return;
      final problem = await location.check();
      if (active()) {
        emit(QiblahNeedsLocation(problem ?? LocationIssue.unavailable));
      }
      return;
    }
    if (!active()) return;
    final bearing = qiblaBearing(fix.latitude, fix.longitude);
    if (!bearing.isFinite) {
      emit(QiblahNeedsLocation(LocationIssue.unavailable));
      return;
    }

    // A location alone is enough for a north-up dial. Only a real heading
    // can support relative turn instructions and alignment feedback.
    final north = QiblahNorth(bearing);
    emit(north);
    try {
      if (!await _headingAvailable() || !active()) return;
      _subscription = FlutterCompass.events?.listen((event) {
        if (!active()) return;
        final heading = event.heading;
        if (heading == null || !heading.isFinite) {
          emit(north);
          return;
        }
        emit(QiblahLoaded(heading - bearing));
      }, onError: (Object error) {
        if (active()) emit(north);
      }, onDone: () {
        if (active()) emit(north);
      });
    } on PlatformException catch (_) {
      // Keep the calculated bearing if sensor access fails.
    } on MissingPluginException catch (_) {
      // The platform exposes no compass channel.
    }
  }

  @override
  Future<void> close() async {
    _listener.dispose();
    await _stopReading();
    return super.close();
  }
}
