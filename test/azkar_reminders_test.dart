import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim/app/featuers/azkar/journal.dart';
import 'package:muslim/app/featuers/notification/data/repositories/notification_repo_impl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart';
import 'package:timezone/timezone.dart' as tz;

class _Plugin extends Fake implements FlutterLocalNotificationsPlugin {
  final pending = <int, PendingNotificationRequest>{};
  @override
  Future<List<PendingNotificationRequest>>
      pendingNotificationRequests() async => pending.values.toList();
  @override
  Future<void> cancel(int id, {String? tag}) async => pending.remove(id);
}

class _Alerts extends NotificationRepoImpl {
  _Alerts(DateTime now) : super(now: () => now);
  final _plugin = _Plugin();
  @override
  _Plugin get notificationPlugin => _plugin;
  @override
  Future<void> initialize() async => isInitialized = true;
  @override
  Future<void> checkAccess({bool prompt = false}) async {}
  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    String? body,
    required DateTime scheduledTime,
    int? collection,
    bool early = false,
  }) async {
    notificationPlugin.pending[id] = PendingNotificationRequest(id, title, body,
        collection == null ? null : azkarPayload(collection, scheduledTime));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeTimeZones);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const day = '2026-12-10';
  const times = ['05:00', '12:00', '15:00', '17:00', '19:00'];

  test('Prayer-zone alerts stay inside the two preferred windows', () {
    final zone = tz.getLocation('Africa/Cairo');
    final now = tz.TZDateTime(zone, 2026, 12, 10);
    final alerts = azkarAlerts({day: times}, {day: '06:30'}, zone, now,
        done: (_, __) => false, english: true);
    expect(alerts.map((a) => a.collection), [1, 1, 2, 2]);
    expect(alerts.map((a) => (a.time.hour, a.time.minute)),
        [(5, 15), (6, 15), (15, 15), (16, 45)]);
    expect(alerts.first.time.toUtc(), DateTime.utc(2026, 12, 10, 3, 15));
    expect(alerts[1].body, contains('Sunrise'));
    expect(alerts.last.body, contains('Sunset'));
    final remaining = azkarAlerts(
        {day: times}, {day: '06:30'}, zone, alerts[2].time,
        done: (id, _) => id == 1);
    expect(remaining.single.id, alerts.last.id);
    expect(parseAzkarPayload(azkarPayload(2, remaining.single.time))?.id, 2);
    expect(parseAzkarPayload('azkar:3:123'), isNull);
    expect(parseAzkarPayload('azkar:2:invalid'), isNull);
  });

  test(
      'Short windows collapse to one and missing sunrise does not guess a time',
      () {
    final now = DateTime.utc(2026, 12, 10);
    final short = azkarAlerts({day: times}, {day: '05:10'}, tz.UTC, now,
        evening: false, done: (_, __) => false);
    expect(short.single.time.minute, 5);
    expect(
        azkarAlerts({day: times}, {}, tz.UTC, now,
            evening: false, done: (_, __) => false),
        isEmpty);
  });

  test('The shared iOS queue keeps the next 60 alerts in time order', () {
    final days = {for (var i = 10; i <= 16; i++) '2026-12-$i': times};
    final now = DateTime.utc(2026, 12, 10);
    final all = upcomingAlerts(
        prayerAlerts(days, tz.UTC, now, limit: 70),
        azkarAlerts(
            days, {for (final key in days.keys) key: '06:30'}, tz.UTC, now,
            done: (_, __) => false),
        limit: 60);
    expect(all.length, 60);
    expect(all.map((a) => a.id).toSet().length, 60);
    expect(all.take(4).map((a) => a.collection), [null, null, 1, 1]);
    for (var i = 1; i < all.length; i++) {
      expect(all[i].time.isBefore(all[i - 1].time), isFalse);
    }
  });

  test('Only unfinished active streaks get one 10 PM alert per device day',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime(2026, 12, 10, 10);
    final today = civilDay(now);
    final yesterday = Journal(prefs, today - 1);
    expect(streakAlerts(prefs, now), isEmpty);
    await yesterday.complete(1);
    await yesterday.complete(2);
    final both = streakAlerts(prefs, now, english: true).single;
    expect(both.time.isAtSameMomentAs(DateTime(2026, 12, 10, 22)), isTrue);
    expect(both.body, contains('morning and evening'));
    expect(streakAlerts(prefs, now, morning: false).single.collection, 2);
    expect(streakAlerts(prefs, DateTime(2026, 12, 10, 22)), isEmpty);
    expect(streakAlerts(prefs, DateTime(2026, 12, 11)), isEmpty);
  });

  test(
      'Offline completion cancels only the finished reading and retargets the combined alert',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime(2026, 12, 10, 10);
    final today = civilDay(now);
    final yesterday = Journal(prefs, today - 1);
    await yesterday.complete(1);
    await yesterday.complete(2);
    final repo = _Alerts(now);
    final pending = repo.notificationPlugin.pending;
    pending[200000001] =
        const PendingNotificationRequest(200000001, 'Fajr', null, null);
    for (final id in [1, 2]) {
      pending[300000000 + id] = PendingNotificationRequest(
          300000000 + id, 'Reminder', null, azkarPayload(id, now));
    }
    await repo.sync();
    expect(repo.failed, isFalse);
    final warning = 400000000 + today;
    expect(pending.containsKey(warning), isTrue);
    final journal = Journal(prefs, today);
    await journal.complete(1);
    await repo.completedAzkar(1, today);
    expect(pending.containsKey(300000001), isFalse);
    expect(pending.containsKey(300000002), isTrue);
    expect(parseAzkarPayload(pending[warning]?.payload)?.id, 2);
    await journal.complete(2);
    await repo.completedAzkar(2, today);
    expect(pending.keys, unorderedEquals([200000001, warning + 1]));
    await repo.setAzkarReminder(1, false);
    expect(parseAzkarPayload(pending[warning + 1]?.payload)?.id, 2);
    await repo.setAzkarReminder(2, false);
    expect(pending.keys, [200000001]);
    expect(prefs.getBool('azkar.morning'), false);
    expect(prefs.getBool('azkar.evening'), false);
    expect(repo.failed, isFalse);
  });
}
