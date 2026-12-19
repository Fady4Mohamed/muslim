import 'dart:async';
import 'package:flutter/material.dart';
import 'package:bloc/bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:muslim/app/core/location/location_access.dart';
import 'package:muslim/app/featuers/out/presentation/ui/outer_view.dart';
import 'package:muslim/app/featuers/notification/data/repositories/notification_repo_impl.dart';
import 'package:muslim/app/featuers/prayer/data/models/pray_entity_model.dart';
import 'package:muslim/app/featuers/prayer/data/repos/prayer_repo_impl.dart';

part 'prayer_details_state.dart';

typedef PrayerCity = ({String name, double lat, double lng});

Future<String?> placeName(double lat, double lng) async {
  try {
    final place = (await placemarkFromCoordinates(lat, lng)
            .timeout(const Duration(seconds: 5)))
        .first;
    final city = [
      place.locality,
      place.subAdministrativeArea,
      place.administrativeArea
    ].whereType<String>().where((s) => s.isNotEmpty).firstOrNull;
    if (city == null) return null;
    return {city, place.country}
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join('، ');
  } catch (_) {
    return null;
  }
}

class PrayerDetailsCubit extends Cubit<PrayerDetailsCubitState> {
  PrayerDetailsCubit(this.prayerRepoImpl, this.notificationRepo,
      {LocationAccess? access})
      : location = access ?? LocationAccess.shared,
        super(PrayerDetailsCubitLoading()) {
    _listener = AppLifecycleListener(onResume: recheck);
  }
  final PrayerRepoImpl prayerRepoImpl;
  final NotificationRepoImpl notificationRepo;
  final LocationAccess location;
  late final AppLifecycleListener _listener;
  Timer? _timer;
  DateTime? _last;
  bool _loading = false;
  PrayerCity? manual;
  String? place;
  bool _selectionLoaded = false;

  @override
  Future<void> close() {
    _timer?.cancel();
    _listener.dispose();
    return super.close();
  }

  Future<void> recheck() async {
    if (_loading || isClosed) return;
    if (manual == null) {
      final issue = await location.check();
      if (_loading || isClosed) return;
      if (issue != null) {
        emit(PrayerLocationNeeded(issue));
        return;
      }
    }
    if (state is PrayerLocationNeeded ||
        !DateUtils.isSameDay(_last, prayerRepoImpl.localNow)) {
      await fetchPrayerDetails();
    } else {
      await notificationRepo.sync();
    }
  }

  Future<void> fetchPrayerDetails(
      {bool useDevice = false, PrayerCity? city}) async {
    if (_loading || isClosed) return;
    _loading = true;
    emit(PrayerDetailsCubitLoading());
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_selectionLoaded) {
        final saved = prefs.getStringList('prayerCity');
        if (saved != null && saved.length == 3) {
          final lat = double.tryParse(saved[1]);
          final lng = double.tryParse(saved[2]);
          if (lat != null && lng != null) {
            manual = (name: saved[0], lat: lat, lng: lng);
          }
        }
        _selectionLoaded = true;
      }
      if (isClosed) return;
      if (city != null) {
        manual = city;
        await prefs.setStringList(
            'prayerCity', [city.name, '${city.lat}', '${city.lng}']);
      }
      final selected = useDevice ? null : manual;
      late double lat, lng;
      if (selected != null) {
        lat = selected.lat;
        lng = selected.lng;
        place = selected.name;
      } else {
        final issue = await location.check(ask: useDevice);
        if (isClosed) return;
        if (issue != null) {
          emit(PrayerLocationNeeded(issue));
          return;
        }
        final position = await location.position();
        lat = position.latitude;
        lng = position.longitude;
        if (useDevice) {
          manual = null;
          await prefs.remove('prayerCity');
        }
        place = null;
      }
      if (isClosed) return;
      final label = selected == null ? placeName(lat, lng) : null;
      final result =
          await prayerRepoImpl.fetchPrayerDrtails(lat: lat, long: lng);
      if (isClosed) return;
      await result.fold<Future<void>>(
        (_) async => emit(PrayerCalendarUnavailable()),
        (prayers) async {
          _last = prayerRepoImpl.localNow;
          _timer?.cancel();
          _timer = Timer(prayerRepoImpl.untilMidnight, fetchPrayerDetails);
          emit(PrayerDetailsCubitSuccess(prayers));
          if (label != null) {
            label.then((name) {
              if (!isClosed &&
                  state is PrayerDetailsCubitSuccess &&
                  identical(
                      (state as PrayerDetailsCubitSuccess).prayers, prayers) &&
                  name != null) {
                place = name;
                emit(PrayerDetailsCubitSuccess(prayers));
              }
            });
          }
          await Future.wait([
            updatePrayerTimes(prayers, prayerRepoImpl.date ?? '',
                schedule: prayerRepoImpl.schedule, zone: prayerRepoImpl.zone),
            notificationRepo.refresh(
                prayerRepoImpl.schedule, prayerRepoImpl.zone),
          ]);
        },
      );
    } on LocationServiceDisabledException {
      if (!isClosed) {
        emit(const PrayerLocationNeeded(LocationIssue.servicesOff));
      }
    } catch (_) {
      final issue = await location.check();
      if (!isClosed) {
        emit(PrayerLocationNeeded(issue ?? LocationIssue.unavailable));
      }
    } finally {
      _loading = false;
    }
  }
}
