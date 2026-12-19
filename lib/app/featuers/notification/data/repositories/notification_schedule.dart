import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../azkar/journal.dart' show civilDay, Journal;

typedef Alert = ({
  int id,
  String title,
  tz.TZDateTime time,
  bool early,
  int? collection,
  String? body
});

List<Alert> prayerAlerts(
    Map<String, List<String>> days, tz.Location zone, DateTime now,
    {bool athan = true,
    bool reminder = true,
    bool english = false,
    int limit = 60}) {
  final names = english
      ? const ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']
      : const ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
  final result = <Alert>[];
  for (final key in days.keys.toList()..sort()) {
    final date = DateTime.parse(key);
    for (var i = 0; i < 5; i++) {
      final clock = days[key]![i].split(':').map(int.parse).toList();
      final time = tz.TZDateTime(
          zone, date.year, date.month, date.day, clock.first, clock.last);
      final id = int.parse(key.replaceAll('-', '')) * 10 + i * 2;
      final before = time.subtract(const Duration(minutes: 5));
      if (reminder && before.isAfter(now)) {
        result.add((
          id: id,
          time: before,
          title: english
              ? 'Five minutes until ${names[i]}'
              : 'بقيت خمس دقائق على أذان ${names[i]}',
          early: true,
          collection: null,
          body: null
        ));
      }
      if (athan && time.isAfter(now)) {
        result.add((
          id: id + 1,
          time: time,
          title: english
              ? 'Time for ${names[i]} prayer'
              : 'حان موعد أذان ${names[i]}',
          early: false,
          collection: null,
          body: null
        ));
      }
    }
  }
  return result.take(limit).toList();
}

typedef AzkarWindow = ({tz.TZDateTime start, tz.TZDateTime end});

AzkarWindow? azkarWindow(String key, int id, Map<String, List<String>> days,
    Map<String, String> sunrises, tz.Location zone) {
  final day = days[key];
  if (day == null || day.length != 5 || (id != 1 && id != 2)) return null;
  final endClock = id == 1 ? sunrises[key] : day[3];
  if (endClock == null) return null;
  final date = DateTime.parse(key);
  tz.TZDateTime at(String clock) {
    final parts = clock.split(':').map(int.parse);
    return tz.TZDateTime(
        zone, date.year, date.month, date.day, parts.first, parts.last);
  }

  final start = at(day[id == 1 ? 0 : 2]);
  final end = at(endClock);
  return end.isAfter(start) ? (start: start, end: end) : null;
}

int journalDay(DateTime instant) => civilDay(
    DateTime.fromMillisecondsSinceEpoch(instant.millisecondsSinceEpoch));

List<Alert> azkarAlerts(Map<String, List<String>> days,
    Map<String, String> sunrises, tz.Location zone, DateTime now,
    {required bool Function(int id, int day) done,
    bool morning = true,
    bool evening = true,
    bool english = false}) {
  final alerts = <Alert>[];
  for (final key in days.keys.toList()..sort()) {
    for (final id in [if (morning) 1, if (evening) 2]) {
      final window = azkarWindow(key, id, days, sunrises, zone);
      if (window == null) continue;
      final length = window.end.difference(window.start);
      // Keep both nudges inside short windows. Collapse to one when the
      // window cannot accommodate two notifications five minutes apart.
      const margin = Duration(minutes: 15);
      final offset = length < const Duration(minutes: 15)
          ? length ~/ 2
          : length < const Duration(minutes: 45)
              ? length ~/ 3
              : margin;
      final first = window.start.add(offset);
      final last = window.end.subtract(offset);
      final base = 300000000 +
          int.parse(key.replaceAll('-', '')) * 10 +
          (id == 1 ? 0 : 2);
      final title = id == 1
          ? (english ? 'Morning adhkar' : 'أذكار الصباح')
          : (english ? 'Evening adhkar' : 'أذكار المساء');
      final prompt =
          english ? 'Tap to read today’s adhkar.' : 'اضغط لقراءة أذكار اليوم.';
      final warning = id == 1
          ? (english
              ? 'Sunrise is near. Finish your morning adhkar.'
              : 'اقترب الشروق. أتمم أذكار الصباح.')
          : (english
              ? 'Sunset is near. Finish your evening adhkar.'
              : 'اقترب الغروب. أتمم أذكار المساء.');
      for (final time in [
        first,
        if (last.difference(first).inMinutes >= 5) last
      ]) {
        if (!time.isAfter(now) || done(id, journalDay(time))) continue;
        final ending = time == last && last != first;
        alerts.add((
          id: base + (ending ? 1 : 0),
          title: title,
          time: time,
          early: false,
          collection: id,
          body: ending ? warning : prompt
        ));
      }
    }
  }
  return alerts;
}

bool isStreakAlert(int id) => id >= 400000000 && id < 500000000;

// The journal resets at device midnight, even for a manually selected city.
// A streak recorded today can only be at risk tomorrow, never further ahead.
List<Alert> streakAlerts(SharedPreferences prefs, DateTime now,
    {bool morning = true, bool evening = true, bool english = false}) {
  final local = DateTime.fromMillisecondsSinceEpoch(now.millisecondsSinceEpoch);
  final alerts = <Alert>[];
  for (final offset in [0, 1]) {
    final time = DateTime(local.year, local.month, local.day + offset, 22);
    if (!time.isAfter(now)) continue;
    final journal = Journal(prefs, civilDay(time));
    bool atRisk(int id) => !journal.done(id) && journal.streak(id) > 0;
    final first = morning && atRisk(1);
    final second = evening && atRisk(2);
    if (!first && !second) continue;
    final body = first && second
        ? (english
            ? 'Read your morning and evening adhkar before midnight.'
            : 'اقرأ أذكار الصباح والمساء قبل منتصف الليل.')
        : first
            ? (english
                ? 'Read your morning adhkar before midnight.'
                : 'اقرأ أذكار الصباح قبل منتصف الليل.')
            : (english
                ? 'Read your evening adhkar before midnight.'
                : 'اقرأ أذكار المساء قبل منتصف الليل.');
    alerts.add((
      id: 400000000 + journal.day,
      time: tz.TZDateTime.from(time, tz.UTC),
      collection: first ? 1 : 2,
      title: english ? 'Keep your reading streak' : 'حافظ على تتابع قراءتك',
      body: body,
      early: false,
    ));
  }
  return alerts;
}

// The same pending-notification budget is shared by prayer and adhkar.
// Preserve chronological order so the next immediate event always fits.
List<Alert> upcomingAlerts(List<Alert> prayers, List<Alert> adhkar,
    {required int limit}) {
  final all = [...prayers, ...adhkar]..sort((a, b) => a.time.compareTo(b.time));
  return all.take(limit).toList();
}

String azkarPayload(int id, DateTime instant) =>
    'azkar:$id:${instant.millisecondsSinceEpoch}';

({int id, int day})? parseAzkarPayload(String? value) {
  final parts = value?.split(':');
  if (parts == null || parts.length != 3 || parts.first != 'azkar') return null;
  final id = int.tryParse(parts[1]);
  final epoch = int.tryParse(parts[2]);
  if ((id != 1 && id != 2) ||
      epoch == null ||
      epoch <= 0 ||
      epoch > 8640000000000000) {
    return null;
  }
  return (id: id!, day: civilDay(DateTime.fromMillisecondsSinceEpoch(epoch)));
}
