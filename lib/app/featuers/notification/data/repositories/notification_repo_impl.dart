import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

import '../../../azkar/journal.dart' show Journal;
import 'notification_schedule.dart';

export 'notification_schedule.dart';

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
  NotificationRepoImpl({DateTime Function()? now}) : _now = now ?? DateTime.now;
  final DateTime Function() _now;
  static const _athanId = 'prayer_athan_v2';
  static const _beforeId = 'prayer_before_v2';
  static const _azkarId = 'daily_azkar';
  static const _retiredTestId = 101;
  static const _sound = RawResourceAndroidNotificationSound('athan');
  bool _english = false;
  String get _athanName => _english ? 'Athan' : 'الأذان';
  String get _beforeName => _english ? 'Prayer reminder' : 'تذكير قبل الصلاة';
  String get _azkarName => _english ? 'Daily adhkar' : 'أذكار الصباح والمساء';
  ValueChanged<int>? onOpenAzkar;
  AlertIssue? soundIssue;
  bool reminderBlocked = false;
  bool morning = true, evening = true, azkarBlocked = false;
  DateTime? _azkarUntil;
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
          ? 'Update failed. Pull down on Prayer to retry.'
          : 'تعذّر التحديث. اسحب صفحة الصلاة لأسفل للمحاولة مجددًا.';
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
  Map<String, String> _sunrises = {};
  String? _zone;

  String azkarStatus(bool english) {
    if (failed) return statusText(english);
    if (!morning && !evening) {
      return english ? 'Reminders are off' : 'التذكيرات متوقفة';
    }
    if (!allowed || azkarBlocked) {
      return english
          ? 'Enable adhkar notifications in phone settings.'
          : 'فعّل إشعارات الأذكار في إعدادات الهاتف.';
    }
    if (!exact) {
      return english
          ? 'Allow exact alarms for on-time reminders.'
          : 'اسمح بالمنبهات الدقيقة لوصول التذكيرات في وقتها.';
    }
    final end = _azkarUntil;
    if (end == null) {
      return english ? 'Waiting for prayer times' : 'بانتظار مواقيت الصلاة';
    }
    final date = '${end.day}/${end.month}';
    return english
        ? 'Scheduled through $date • Reopen to renew'
        : 'التذكيرات حتى $date • افتح التطبيق للتجديد';
  }

  AzkarWindow? _window(int id) {
    if (_zone == null || _days.isEmpty) return null;
    final zone = tz.getLocation(_zone!);
    final key =
        tz.TZDateTime.from(_now(), zone).toIso8601String().split('T').first;
    return azkarWindow(key, id, _days, _sunrises, zone);
  }

  DateTime? azkarWindowStart(int id) => _window(id)?.start;
  DateTime? azkarWindowEnd(int id) => _window(id)?.end;

  void _onTap(NotificationResponse response) {
    final choice = parseAzkarPayload(response.payload);
    if (choice != null) onOpenAzkar?.call(choice.id);
  }

  Future<void> initialize() => _setup ??= _init();
  Future<void> _init() async {
    tz_data.initializeTimeZones();
    final prefs = await SharedPreferences.getInstance();
    athan = prefs.getBool('athan') ?? true;
    reminder = prefs.getBool('reminder') ?? true;
    morning = prefs.getBool('azkar.morning') ?? true;
    evening = prefs.getBool('azkar.evening') ?? true;
    await notificationPlugin.initialize(
        const InitializationSettings(
            android: AndroidInitializationSettings('ic_prayer'),
            iOS: DarwinInitializationSettings(
                requestAlertPermission: false,
                requestBadgePermission: false,
                requestSoundPermission: false)),
        onDidReceiveNotificationResponse: _onTap);
    final launch = await notificationPlugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true &&
        launch?.notificationResponse != null) {
      _onTap(launch!.notificationResponse!);
    }
    isInitialized = true;
    updates.value++;
  }

  Future<void> refresh(Map<String, List<String>> days, String? zone,
      {Map<String, String> sunrises = const {}}) async {
    _days = days;
    _sunrises = sunrises;
    _zone = zone;
    await sync();
  }

  @protected
  Future<void> checkAccess({bool prompt = false}) async {
    await initialize();
    final prefs = await SharedPreferences.getInstance();
    _english = prefs.getString('language') == 'en';
    final canAsk =
        prompt && !(prefs.getBool('askedForPrayerNotifications') ?? false);
    soundIssue = null;
    reminderBlocked = false;
    azkarBlocked = false;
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
      await service.createNotificationChannel(AndroidNotificationChannel(
          _azkarId, _azkarName,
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
        if (channel.id == _azkarId) {
          azkarBlocked = channel.importance == Importance.none;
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

  Future<void> setAzkarReminder(int id, bool enabled) {
    if (id != 1 && id != 2) throw ArgumentError.value(id);
    return _queue =
        _queue.then((_) => _sync(null, null, collection: id, enabled: enabled));
  }

  // A completion can happen before the calendar loads, including offline.
  // Only reconcile that reading and the combined end-of-day reminder.
  Future<void> completedAzkar(int id, int day) => _queue =
      _queue.then((_) => _sync(null, null, completed: (id: id, day: day)));

  Future<void> _sync(bool? sound, bool? early,
      {int? collection, bool? enabled, ({int id, int day})? completed}) async {
    busy = true;
    updates.value++;
    try {
      await initialize();
      final prefs = await SharedPreferences.getInstance();
      if (sound != null) await prefs.setBool('athan', athan = sound);
      if (early != null) await prefs.setBool('reminder', reminder = early);
      if (collection == 1) {
        await prefs.setBool('azkar.morning', morning = enabled!);
      }
      if (collection == 2) {
        await prefs.setBool('azkar.evening', evening = enabled!);
      }
      await checkAccess(
          prompt: completed == null &&
              (sound == true ||
                  early == true ||
                  enabled == true ||
                  (_days.isNotEmpty &&
                      (athan || reminder || morning || evening))));
      failed = false;
      if (completed == null) {
        until = null;
        _azkarUntil = null;
      }
      final zone = _zone == null ? tz.UTC : tz.getLocation(_zone!);
      final now = _now();
      bool done(int id, int day) => Journal(prefs, day).done(id);
      final prayers = completed != null
          ? <Alert>[]
          : prayerAlerts(_days, zone, now,
              athan: athan,
              reminder: reminder,
              english: _english,
              limit: _days.length * 10);
      final adhkar = [
        if (completed == null)
          ...azkarAlerts(_days, _sunrises, zone, now,
              done: done,
              morning: morning,
              evening: evening,
              english: _english),
        ...streakAlerts(prefs, now,
            morning: morning, evening: evening, english: _english)
      ];
      final alerts = upcomingAlerts(prayers, adhkar,
          limit: Platform.isIOS ? 60 : prayers.length + adhkar.length);
      final ids = alerts.map((a) => a.id).toSet();
      for (final old
          in await notificationPlugin.pendingNotificationRequests()) {
        if (isStreakAlert(old.id)) {
          // The same day's reminder can switch from both readings to one.
          if (!ids.contains(old.id)) await cancelNotification(old.id);
          continue;
        }
        final azkar = parseAzkarPayload(old.payload);
        if (completed != null) {
          if (azkar == completed) await cancelNotification(old.id);
          continue;
        }
        final prayer = old.id >= 200000000 && old.id < 300000000;
        final legacy = (old.id >= 0 && old.id < 5) || old.id == _retiredTestId;
        final disabled = old.id.isEven ? !reminder : !athan;
        final obsolete = _days.isNotEmpty && !ids.contains(old.id);
        if (legacy ||
            prayer && (disabled || obsolete) ||
            azkar != null &&
                (obsolete ||
                    !(azkar.id == 1 ? morning : evening) ||
                    done(azkar.id, azkar.day))) {
          await cancelNotification(old.id);
        }
      }
      if (!allowed) return;
      for (final a in alerts) {
        if (a.time.isAfter(_now())) {
          await scheduleNotification(
              id: a.id,
              title: a.title,
              scheduledTime: a.time,
              early: a.early,
              collection: a.collection,
              body: a.body);
          if (a.collection == null) {
            until = a.time;
          } else if (!isStreakAlert(a.id)) {
            _azkarUntil = a.time;
          }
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
      int? collection,
      bool early = false}) async {
    await initialize();
    final isAthan = collection == null && !early;
    final details = NotificationDetails(
        android: AndroidNotificationDetails(
            collection != null
                ? _azkarId
                : early
                    ? _beforeId
                    : _athanId,
            collection != null
                ? _azkarName
                : early
                    ? _beforeName
                    : _athanName,
            importance: isAthan ? Importance.max : Importance.high,
            priority: isAthan ? Priority.max : Priority.high,
            sound: isAthan ? _sound : null),
        iOS: DarwinNotificationDetails(
            presentSound: true, sound: isAthan ? 'athan.wav' : null));
    await notificationPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledTime is tz.TZDateTime
            ? scheduledTime
            : tz.TZDateTime.from(scheduledTime, tz.UTC),
        details,
        payload:
            collection == null ? null : azkarPayload(collection, scheduledTime),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle);
  }

  Future<void> cancelNotification(int id) => notificationPlugin.cancel(id);
  Future<void> cancelAllNotifications() => notificationPlugin.cancelAll();
}
