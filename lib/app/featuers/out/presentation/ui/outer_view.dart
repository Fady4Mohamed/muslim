import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import '../../../prayer/data/models/pray_entity_model.dart';

Future<void> updatePrayerTimes(List<PrayEntityModel> prayers, String date,
    {Map<String, List<String>>? schedule, String? zone}) async {
  if (kIsWeb ||
      ![TargetPlatform.android, TargetPlatform.iOS]
          .contains(defaultTargetPlatform)) {
    return;
  }
  try {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await HomeWidget.setAppGroupId('group.com.example.muslim');
    }
    final days = {...?schedule};
    if (days.isEmpty) {
      days.putIfAbsent(DateFormat('yyyy-MM-dd', 'en').format(DateTime.now()),
          () => prayers.map((p) => p.time).toList());
    }
    await HomeWidget.saveWidgetData<String>("prayerZone", zone);
    await HomeWidget.saveWidgetData<String>('prayerSchedule', jsonEncode(days));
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
