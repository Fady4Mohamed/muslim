import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim/app/featuers/notification/data/repositories/notification_repo_impl.dart';
import 'package:timezone/data/latest.dart';
import 'package:timezone/timezone.dart';

void main() {
  test(
      'alarms use city time, skip expired reminders and limit pending requests',
      () {
    initializeTimeZones();
    final zone = getLocation('Africa/Cairo');
    final days = {
      for (int d = 10; d < 17; d++)
        '2026-12-$d': ['05:00', '12:00', '15:00', '17:00', '19:00']
    };
    final now = TZDateTime(zone, 2026, 12, 10, 4, 56);
    final list = prayerAlerts(days, zone, now);
    expect(list.length, 60);
    expect(list.map((e) => e.id).toSet().length, 60);
    expect(list.first.time.toUtc(), DateTime.utc(2026, 12, 10, 3));
    expect(list[2].time.difference(list[1].time), const Duration(minutes: 5));
    expect(prayerAlerts(days, zone, now, reminder: false).length, 35);
  });

  test('English and Arabic use the same alarm IDs and times', () {
    initializeTimeZones();
    final days = {
      '2026-12-10': ['05:00', '12:00', '15:00', '17:00', '19:00']
    };
    final now = DateTime.utc(2026, 12, 10);
    final ar = prayerAlerts(days, UTC, now);
    final en = prayerAlerts(days, UTC, now, english: true);
    expect(en.first.title, 'Five minutes until Fajr');
    expect(en[1].title, 'Time for Fajr prayer');
    expect(ar[1].title, contains('الفجر'));
    expect(en.map((e) => (e.id, e.time)), ar.map((e) => (e.id, e.time)));
  });
  test('Athan status detects blocked, muted, quiet or replaced tones', () {
    const sound = RawResourceAndroidNotificationSound('athan');
    AndroidNotificationChannel channel(
            {Importance importance = Importance.high,
            bool play = true,
            AndroidNotificationSound? tone = sound}) =>
        AndroidNotificationChannel('id', 'Athan',
            importance: importance, playSound: play, sound: tone);
    expect(checkAthanChannel(channel()), isNull);
    expect(checkAthanChannel(channel(importance: Importance.none)),
        AlertIssue.notifications);
    expect(checkAthanChannel(channel(importance: Importance.low)),
        AlertIssue.muted);
    expect(checkAthanChannel(channel(play: false)), AlertIssue.muted);
    expect(checkAthanChannel(channel(tone: null)), AlertIssue.muted);
    expect(
        checkAthanChannel(
            channel(tone: const UriAndroidNotificationSound('other'))),
        AlertIssue.customTone);
  });
}
