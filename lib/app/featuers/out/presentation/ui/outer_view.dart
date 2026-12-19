import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

Future<void> updatePrayerTimes(
    Map<String, List<String>> schedule, String? zone) async {
  if (schedule.isEmpty ||
      kIsWeb ||
      ![TargetPlatform.android, TargetPlatform.iOS]
          .contains(defaultTargetPlatform)) {
    return;
  }
  try {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await HomeWidget.setAppGroupId('group.com.example.muslim');
    }
    await HomeWidget.saveWidgetData<String>("prayerZone", zone);
    await HomeWidget.saveWidgetData<String>(
        'prayerSchedule', jsonEncode(schedule));
    await HomeWidget.updateWidget(
        name: 'MyHomeWidgetProvider', iOSName: 'PrayerWidget');
  } catch (e) {
    debugPrint('Widget update failed: $e');
  }
}

Future<void> updateWidgetLanguage(String code) async {
  if (kIsWeb ||
      ![TargetPlatform.android, TargetPlatform.iOS]
          .contains(defaultTargetPlatform)) {
    return;
  }
  try {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await HomeWidget.setAppGroupId('group.com.example.muslim');
    }
    await HomeWidget.saveWidgetData<String>('language', code);
    await HomeWidget.updateWidget(
        name: 'MyHomeWidgetProvider', iOSName: 'PrayerWidget');
  } catch (e) {
    debugPrint('Widget language: $e');
  }
}
