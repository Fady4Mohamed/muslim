import 'package:timezone/timezone.dart' as tz;
import '../../prayer/data/models/pray_entity_model.dart';

const prayerNames = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

class PrayerMoment {
  final int index;
  final String time;
  final Duration remaining;
  final double progress;
  final bool tomorrow;
  PrayerMoment(
      this.index, this.time, this.remaining, this.progress, this.tomorrow);

  String get countdown {
    final seconds = (remaining.inMilliseconds / 1000).ceil();
    String pair(int n) => n.toString().padLeft(2, '0');
    return '${pair(seconds ~/ 3600)}:${pair(seconds ~/ 60 % 60)}:${pair(seconds % 60)}';
  }
}

PrayerMoment nextPrayer(List<PrayEntityModel> prayers, DateTime now,
    {String? tomorrowFajr}) {
  DateTime at(String time, int day) {
    final parts = time.split(':');
    if (now is tz.TZDateTime) {
      return tz.TZDateTime(now.location, now.year, now.month, now.day + day,
          int.parse(parts.first), int.parse(parts[1]));
    }
    return DateTime(now.year, now.month, now.day + day, int.parse(parts.first),
        int.parse(parts[1]));
  }

  var previous = at(prayers.last.time, -1);
  for (var i = 0; i <= prayers.length; i++) {
    final tomorrow = i == prayers.length;
    final time =
        tomorrow ? tomorrowFajr ?? prayers.first.time : prayers[i].time;
    final target = at(time, tomorrow ? 1 : 0);
    if (target.isAfter(now)) {
      final progress = now.difference(previous).inMilliseconds /
          target.difference(previous).inMilliseconds;
      return PrayerMoment(i % prayers.length, time, target.difference(now),
          progress.clamp(0, 1), tomorrow);
    }
    previous = target;
  }
  throw StateError('Missing next prayer');
}
