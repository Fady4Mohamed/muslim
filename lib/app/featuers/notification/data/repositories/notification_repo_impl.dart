import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

typedef Alert = ({int id, String title, tz.TZDateTime time, bool early});

List<Alert> prayerAlerts(
    Map<String, List<String>> days, tz.Location zone, DateTime now,
    {bool athan = true, bool reminder = true, bool english = false}) {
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
          early: true
        ));
      }
      if (athan && time.isAfter(now)) {
        result.add((
          id: id + 1,
          time: time,
          title: english
              ? 'Time for ${names[i]} prayer'
              : 'حان موعد أذان ${names[i]}',
          early: false
        ));
      }
    }
  }
  return result.take(60).toList();
}

enum AlertIssue { notifications, muted, customTone, exactAlarm }

AlertIssue? checkAthanChannel(AndroidNotificationChannel channel) {
  if (channel.importance == Importance.none) return AlertIssue.notifications;
  if (!channel.playSound ||
      channel.sound == null ||
      channel.importance.value < Importance.defaultImportance.value) {
    return AlertIssue.muted;
  }
  if (channel.sound is! RawResourceAndroidNotificationSound ||
      channel.sound!.sound != 'athan') {
    return AlertIssue.customTone;
  }
  return null;
}

class NotificationRepoImpl {
  static const _athanId = 'prayer_athan_v2';
  static const _beforeId = 'prayer_before_v2';
  static const _retiredTestId = 101;
  static const _sound = RawResourceAndroidNotificationSound('athan');
  bool _english = false;
  String get _athanName => _english ? 'Athan' : 'الأذان';
  String get _beforeName => _english ? 'Prayer reminder' : 'تذكير قبل الصلاة';
  AlertIssue? soundIssue;
  bool reminderBlocked = false;
  bool failed = false;
  DateTime? until;
  Future<void> _queue = Future.value();
  final updates = ValueNotifier<int>(0);
  final notificationPlugin = FlutterLocalNotificationsPlugin();
  AndroidFlutterLocalNotificationsPlugin? get android =>
      notificationPlugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
  Future<void>? _setup;
  bool isInitialized = false,
      athan = true,
      reminder = true,
      exact = true,
      allowed = true,
      busy = false;
  String get status => statusText(_english);
  String statusText(bool english) {
    if (failed) {
      return english
          ? 'Update failed. Tap refresh to retry.'
          : 'تعذر التحديث، اضغط على زر التحديث للمحاولة مجددًا';
    }
    if (!athan && !reminder) {
      return english ? 'Alerts are off' : 'التنبيهات متوقفة';
    }
    if (!allowed) {
      return english
          ? 'Allow notifications to get prayer alerts'
          : 'اسمح بالإشعارات لتلقي تنبيهات الصلاة';
    }
    final end = until;
    if (end == null) {
      return english ? 'Waiting for prayer times' : 'بانتظار مواقيت الصلاة';
    }
    final date = '${end.day}/${end.month}';
    return english
        ? 'Scheduled through $date • Reopen to renew'
        : 'التنبيهات حتى $date • افتح التطبيق للتجديد';
  }

  Map<String, List<String>> _days = {};
  String? _zone;

  Future<void> initialize() => _setup ??= _init();
  Future<void> _init() async {
    tz_data.initializeTimeZones();
    final prefs = await SharedPreferences.getInstance();
    athan = prefs.getBool('athan') ?? true;
    reminder = prefs.getBool('reminder') ?? true;
    await notificationPlugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('ic_prayer'),
        iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false)));
    isInitialized = true;
    updates.value++;
  }

  Future<void> refresh(Map<String, List<String>> days, String? zone) async {
    _days = days;
    _zone = zone;
    await sync();
  }

  Future<void> _checkAccess({bool prompt = false}) async {
    await initialize();
    final prefs = await SharedPreferences.getInstance();
    _english = prefs.getString('language') == 'en';
    final canAsk =
        prompt && !(prefs.getBool('askedForPrayerNotifications') ?? false);
    soundIssue = null;
    reminderBlocked = false;
    if (Platform.isAndroid) {
      final service = android!;
      allowed = await service.areNotificationsEnabled() ?? false;
      if (!allowed && canAsk) {
        await service.requestNotificationsPermission();
        await prefs.setBool('askedForPrayerNotifications', true);
        allowed = await service.areNotificationsEnabled() ?? false;
      }
      exact = await service.canScheduleExactNotifications() ?? false;
      // Reuse stable IDs so system overrides survive updates and language changes.
      await service.createNotificationChannel(AndroidNotificationChannel(
          _athanId, _athanName,
          importance: Importance.max, sound: _sound));
      await service.createNotificationChannel(AndroidNotificationChannel(
          _beforeId, _beforeName,
          importance: Importance.high));
      final channels = await service.getNotificationChannels();
      if (channels == null) {
        throw StateError('Could not read notification channels');
      }
      // Before Android O, channel APIs return an empty list.
      for (final channel in channels) {
        if (channel.id == _athanId) soundIssue = checkAthanChannel(channel);
        if (channel.id == _beforeId) {
          reminderBlocked = channel.importance == Importance.none;
        }
      }
    } else if (Platform.isIOS) {
      final service = notificationPlugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()!;
      var settings = await service.checkPermissions();
      if (settings?.isEnabled != true && canAsk) {
        await service.requestPermissions(alert: true, sound: true);
        await prefs.setBool('askedForPrayerNotifications', true);
        settings = await service.checkPermissions();
      }
      allowed = settings?.isEnabled == true && settings?.isAlertEnabled == true;
      if (settings?.isSoundEnabled != true) soundIssue = AlertIssue.muted;
    } else {
      throw UnsupportedError('Mobile notification support required');
    }
  }

  Future<void> sync({bool? sound, bool? early}) {
    // Settings, resume and calendar refresh can overlap. Serialize instead
    // of dropping updates while the permissions dialog is open.
    return _queue = _queue.then((_) => _sync(sound, early));
  }

  Future<void> _sync(bool? sound, bool? early) async {
    busy = true;
    updates.value++;
    try {
      await initialize();
      final prefs = await SharedPreferences.getInstance();
      if (sound != null) await prefs.setBool('athan', athan = sound);
      if (early != null) await prefs.setBool('reminder', reminder = early);
      await _checkAccess(
          prompt: sound == true ||
              early == true ||
              (_days.isNotEmpty && (athan || reminder)));
      failed = false;
      until = null;
      final alerts = _days.isEmpty
          ? <Alert>[]
          : prayerAlerts(_days, tz.getLocation(_zone!), DateTime.now(),
              athan: athan, reminder: reminder, english: _english);
      final ids = alerts.map((a) => a.id).toSet();
      for (final old
          in await notificationPlugin.pendingNotificationRequests()) {
        final prayer = old.id >= 200000000 && old.id < 300000000;
        final legacy = (old.id >= 0 && old.id < 5) || old.id == _retiredTestId;
        final disabled = old.id.isEven ? !reminder : !athan;
        if (legacy ||
            prayer && (disabled || _days.isNotEmpty && !ids.contains(old.id))) {
          await cancelNotification(old.id);
        }
      }
      if (!allowed) return;
      for (final a in alerts) {
        if (a.time.isAfter(DateTime.now())) {
          await scheduleNotification(
              id: a.id, title: a.title, scheduledTime: a.time, early: a.early);
          until = a.time;
        }
      }
    } catch (e) {
      if (!isInitialized) _setup = null;
      debugPrint('Prayer alerts: $e');
      failed = true;
    } finally {
      busy = false;
      updates.value++;
    }
  }

  Future<void> scheduleNotification(
      {required int id,
      required String title,
      String? body,
      required DateTime scheduledTime,
      bool early = false}) async {
    await initialize();
    final details = NotificationDetails(
        android: AndroidNotificationDetails(
            early ? _beforeId : _athanId, early ? _beforeName : _athanName,
            importance: early ? Importance.high : Importance.max,
            priority: early ? Priority.high : Priority.max,
            sound: early ? null : _sound),
        iOS: DarwinNotificationDetails(
            presentSound: true, sound: early ? null : 'athan.wav'));
    await notificationPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledTime is tz.TZDateTime
            ? scheduledTime
            : tz.TZDateTime.from(scheduledTime, tz.UTC),
        details,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle);
  }

  Future<void> cancelNotification(int id) => notificationPlugin.cancel(id);
  Future<void> cancelAllNotifications() => notificationPlugin.cancelAll();
}
