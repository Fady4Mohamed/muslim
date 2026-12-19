import 'package:dartz/dartz.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:muslim/app/core/api/api_service.dart';
import 'package:muslim/app/core/error/failure.dart';
import '../models/pray_entity_model.dart';
import 'prayer_repo.dart';

class PrayerRepoImpl implements PrayerRepo {
  PrayerRepoImpl(this.apiServices);
  final ApiServices apiServices;
  String? date, hijri, tomorrowFajr, zone;
  Map<String, List<String>> schedule = {};
  Map<String, String> sunrises = {};
  tz.Location? _location;
  DateTime get localNow =>
      _location == null ? DateTime.now() : tz.TZDateTime.now(_location!);
  Duration get untilMidnight {
    final now = localNow;
    final midnight = now is tz.TZDateTime
        ? tz.TZDateTime(now.location, now.year, now.month, now.day + 1)
        : DateTime(now.year, now.month, now.day + 1);
    return midnight.difference(now);
  }

  static const names = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

  @override
  Future<Either<Failure, List<PrayEntityModel>>> fetchPrayerDrtails(
      {required double lat, required double long}) async {
    var now = DateTime.now();
    late tz.Location location;
    String? calendarDate, calendarHijri, calendarZone;
    final fmt = DateFormat('yyyy-MM-dd', 'en');
    String key(int i) =>
        fmt.format(DateTime.utc(now.year, now.month, now.day + i));
    final days = <String, List<String>>{};
    final sunriseTimes = <String, String>{};
    final validClock = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    Future<void> load(DateTime first) async {
      final response = await apiServices.get(
          endPoint: 'calendar/${first.year}/${first.month}',
          queryParameters: {
            'latitude': lat,
            'longitude': long
          }).timeout(const Duration(seconds: 12));
      final calendar = response['data'] as List;
      if (days.isEmpty) {
        location = tz.getLocation(calendar.first['meta']['timezone']);
        now = tz.TZDateTime.now(location);
      }
      for (final day in calendar) {
        final dayKey = (day['date']['gregorian']['date'] as String)
            .split('-')
            .reversed
            .join('-');
        if (dayKey.compareTo(key(0)) < 0 || dayKey.compareTo(key(6)) > 0) {
          continue;
        }
        final times = [
          for (final name in names)
            (day['timings'][name] as String).split(' ').first
        ];
        if (!times.every(validClock.hasMatch)) continue;
        days[dayKey] = times;
        // Sunrise ends the morning adhkar window. It is not a sixth prayer.
        final sunrise = day['timings']['Sunrise']?.toString().split(' ').first;
        if (sunrise != null && validClock.hasMatch(sunrise)) {
          sunriseTimes[dayKey] = sunrise;
        }
        if (dayKey == key(0)) {
          calendarDate = day['date']['readable'];
          calendarHijri = day['date']['hijri']['date'];
          calendarZone = day['meta']['timezone'];
        }
      }
    }

    try {
      final deviceMonth = now;
      await load(deviceMonth);
      if (deviceMonth.month != now.month) {
        await load(now);
      }
      final today = days[key(0)]!;
      if (!days.containsKey(key(6))) {
        try {
          await load(DateTime.utc(now.year, now.month + 1));
        } on Exception {/* Keep this month's times available offline. */}
      }
      // Publish the clock and calendar together. While a refresh is pending,
      // the existing countdown must still use its original time zone.
      _location = location;
      date = calendarDate;
      hijri = calendarHijri;
      zone = calendarZone;
      schedule = days;
      sunrises = sunriseTimes;
      tomorrowFajr = days[key(1)]?.first;
      return right([
        for (var i = 0; i < names.length; i++)
          PrayEntityModel(time: today[i], name: names[i], sun: '', image: '')
      ]);
    } catch (_) {
      return left(ServerFailure('تعذر تحميل المواقيت، تحقق من اتصال الإنترنت'));
    }
  }
}
