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
    if (!ask) return _inspect(false);
    return _pending ??= _inspect(true).whenComplete(() => _pending = null);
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
      _fix ??= readPosition().whenComplete(() => _fix = null);

  Future<Position> readPosition() => Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 15),
      ));
}
