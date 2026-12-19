import 'dart:async';
import 'package:geolocator/geolocator.dart';

enum LocationIssue { servicesOff, needsPermission, blocked, unavailable }

/// Sharing the in-flight request keeps Prayer and Qibla from presenting
/// overlapping permission dialogs. Passive checks never present a dialog.
class LocationAccess {
  static final shared = LocationAccess();
  Future<LocationIssue?>? _pending;
  bool _blocked = false;

  Future<bool> enabled() => Geolocator.isLocationServiceEnabled();
  Future<LocationPermission> permission() => Geolocator.checkPermission();
  Future<LocationPermission> request() => Geolocator.requestPermission();

  Future<LocationIssue?> check({bool ask = false}) {
    // Closing a permission sheet can send onResume before the platform
    // delivers its result. Both pages must wait for the same decision.
    final pending = _pending;
    if (pending != null) return pending;
    if (!ask) return _passiveCheck();
    return _pending = _inspect(true).whenComplete(() => _pending = null);
  }

  Future<LocationIssue?> _passiveCheck() async {
    var issue = await _inspect(false);
    if (issue == LocationIssue.unavailable) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      issue = await _inspect(false);
    }
    return _pending == null ? issue : await _pending;
  }

  Future<LocationIssue?> _inspect(bool ask) async {
    try {
      if (!await enabled()) return LocationIssue.servicesOff;
      var access = await permission();
      if (access == LocationPermission.denied && ask && !_blocked) {
        access = await request();
      }
      if (access == LocationPermission.deniedForever) _blocked = true;
      if (access == LocationPermission.whileInUse ||
          access == LocationPermission.always) {
        _blocked = false;
        return null;
      }
      return _blocked ? LocationIssue.blocked : LocationIssue.needsPermission;
    } catch (_) {
      return LocationIssue.unavailable;
    }
  }

  // Prayer and Qibla can open in quick succession. Share only the pending
  // fix so a later refresh still reads the new location.
  Future<Position>? _fix;
  Future<Position> position() =>
      _fix ??= _acquire().whenComplete(() => _fix = null);

  Future<Position> _acquire() async {
    try {
      return await readPosition();
    } on LocationServiceDisabledException {
      rethrow;
    } on PermissionDeniedException {
      rethrow;
    } on TimeoutException {
      // The provider has already had the full time limit.
      rethrow;
    } on Exception {
      // A provider can be temporarily unavailable on foregrounding. Retry
      // once, with permissions checked again, before showing an error.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (await check() != null) rethrow;
      return readPosition();
    }
  }

  Future<Position> readPosition() => Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 15),
      ));
}
