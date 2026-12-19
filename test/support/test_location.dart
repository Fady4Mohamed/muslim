import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:muslim/app/core/location/location_access.dart';

class TestLocation extends LocationAccess {
  int requests = 0;
  LocationIssue? issue;
  bool fail = false;
  Completer<void>? gate;

  @override
  Future<LocationIssue?> check({bool ask = false}) async => issue;

  @override
  Future<Position> readPosition() async {
    requests++;
    await gate?.future;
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
