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
  static const _freshFor = Duration(minutes: 5);
  static const _fallbackLimit = Duration(minutes: 30);

  QiblahCubit({LocationAccess? access})
      : location = access ?? LocationAccess.shared,
        super(QiblahInitial()) {
    _listener = AppLifecycleListener(onPause: _pause, onResume: _resume);
  }

  final LocationAccess location;
  late final AppLifecycleListener _listener;
  StreamSubscription<CompassEvent>? _subscription;
  Timer? _stopTimer;
  Timer? _signalLoss;
  Timer? _reconnect;
  bool _retried = false;
  Future<void>? _pending;
  bool _visible = false;
  bool _paused = false;
  bool? _supported;
  QiblahNorth? _north;
  DateTime? _fixedAt;
  DateTime? _retryAfter;

  bool get _active => _visible && !_paused && !isClosed;
  Duration get _age => DateTime.now().difference(_fixedAt!).abs();

  Future<void> show() async {
    if (!_visible) _retried = false;
    _visible = true;
    _stopTimer?.cancel();
    if (_active) await getQiblaDirection(refresh: false);
  }

  void hide() {
    _visible = false;
    // Avoid tearing down and reopening the native event channel for a
    // momentary tab switch. A real app pause always stops it immediately.
    if (_subscription != null) {
      _stopTimer?.cancel();
      _stopTimer = Timer(const Duration(milliseconds: 350), _stopReading);
    }
  }

  void _pause() {
    _paused = true;
    _stopReading();
  }

  void _resume() {
    _paused = false;
    if (_visible) show();
  }

  void _stopReading() {
    _stopTimer?.cancel();
    _signalLoss?.cancel();
    _signalLoss = null;
    _reconnect?.cancel();
    _retried = false;
    final old = _subscription;
    _subscription = null;
    unawaited(old?.cancel());
    // A heading from before a pause is no longer a reliable turn direction.
    if (!isClosed && state is QiblahLoaded) emit(_north!);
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

  Future<void> getQiblaDirection({bool ask = false, bool refresh = true}) {
    if (isClosed) return Future.value();
    return _pending ??=
        _resolve(ask, refresh).whenComplete(() => _pending = null);
  }

  void _locationIssue(LocationIssue issue) {
    _stopReading();
    _retryAfter = issue == LocationIssue.unavailable
        ? DateTime.now().add(const Duration(seconds: 10))
        : null;
    if (issue == LocationIssue.unavailable &&
        _north != null &&
        _age < _fallbackLimit) {
      final fallback = QiblahNorth(_north!.bearing, lastKnown: true);
      _north = fallback;
      emit(fallback);
      return;
    }
    _north = null;
    _fixedAt = null;
    emit(QiblahNeedsLocation(issue));
  }

  Future<void> _resolve(bool ask, bool refresh) async {
    final stale = _north != null && _age >= _freshFor;
    if (stale) {
      _stopReading();
      if (_age >= _fallbackLimit) {
        _north = null;
        emit(QiblahLoading());
      } else {
        emit(QiblahNorth(_north!.bearing, lastKnown: true));
      }
    }
    if (_north == null && (state is QiblahInitial || ask || refresh)) {
      emit(QiblahLoading());
    }
    final issue = await location.check(ask: ask);
    if (isClosed) return;
    if (issue != null) {
      _locationIssue(issue);
      return;
    }

    // Recheck access every visit, but only acquire GPS on first use, expiry
    // or an explicit refresh. A fix already started can finish off-screen.
    if (!refresh &&
        !ask &&
        _retryAfter?.isAfter(DateTime.now()) == true &&
        state is! QiblahLoading) {
      return;
    }
    if (refresh || _north == null || _north!.lastKnown || stale) {
      late final Position fix;
      try {
        fix = await location.position();
      } catch (_) {
        if (isClosed) return;
        final problem = await location.check();
        if (!isClosed) _locationIssue(problem ?? LocationIssue.unavailable);
        return;
      }
      if (isClosed) return;
      final bearing = qiblaBearing(fix.latitude, fix.longitude);
      if (!bearing.isFinite) {
        _locationIssue(LocationIssue.unavailable);
        return;
      }
      _fixedAt = DateTime.now();
      _retryAfter = null;
      final north = QiblahNorth(bearing);
      _north = north;
      emit(north);
    }
    await _startReading();
  }

  // Ignore isolated bad samples without keeping stale guidance indefinitely.
  void _lostHeading() {
    if (!_active || state is! QiblahLoaded) return;
    _signalLoss ??= Timer(const Duration(milliseconds: 800), () {
      _signalLoss = null;
      if (_active && _north != null) emit(_north!);
    });
  }

  Future<void> _startReading() async {
    if (!_active || _subscription != null) return;
    try {
      _supported ??= await _headingAvailable();
      if (_supported != true || !_active) return;
      _subscription = FlutterCompass.events?.listen((event) {
        if (!_active) return;
        final heading = event.heading;
        final north = _north!;
        if (heading == null || !heading.isFinite) {
          _lostHeading();
          return;
        }
        _signalLoss?.cancel();
        _signalLoss = null;
        _retried = false;
        emit(QiblahLoaded(heading - north.bearing));
      }, onError: (Object error) {
        _lostHeading();
      }, onDone: () {
        _subscription = null;
        _signalLoss?.cancel();
        _signalLoss = null;
        if (!isClosed && _north != null) emit(_north!);
        if (!_active || _retried) return;
        _retried = true;
        _reconnect = Timer(const Duration(seconds: 1), () {
          if (_active && _north != null) unawaited(_startReading());
        });
      });
    } on PlatformException catch (_) {
      // Keep the calculated bearing if sensor access fails.
    } on MissingPluginException catch (_) {
      // The platform exposes no compass channel.
    }
  }

  @override
  Future<void> close() {
    _visible = false;
    _listener.dispose();
    _stopReading();
    return super.close();
  }
}
