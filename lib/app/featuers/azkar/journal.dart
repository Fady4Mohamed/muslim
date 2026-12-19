import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:muslim/app/shared/design.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/azkar_details_model.dart';
import 'models/azkar_names_model.dart';

// Preserve civil dates across DST transitions, including 23-hour days.
int civilDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

class Journal {
  Journal(this.store, this.day);
  final SharedPreferences store;
  final int day;
  // A reader can also open directly from a notification, above either tab.
  static final completions = ValueNotifier<int>(0);

  List<String> _read(String key) => store.getStringList(key) ?? [];
  int progress(String key) {
    final data = _read(key);
    return data.length == 2 && data.first == '$day'
        ? int.tryParse(data.last) ?? 0
        : 0;
  }

  Future<bool> save(String key, int value) =>
      store.setStringList(key, ['$day', '$value']);

  bool done(int id) => progress('streak.$id') > 0;
  int get dailyCount => (done(1) ? 1 : 0) + (done(2) ? 1 : 0);

  /// Seven civil days ending today. Include the consecutive run from older
  /// installations, which stored its length and final day but no history.
  Set<int> readingWeek(int id) {
    final days = _read('week.$id').map(int.tryParse).whereType<int>().toSet();
    final record = _read('streak.$id');
    if (record.length == 2) {
      final end = int.tryParse(record.first);
      final length = (int.tryParse(record.last) ?? 0).clamp(0, 7);
      if (end != null) {
        for (var i = 0; i < length; i++) {
          days.add(end - i);
        }
      }
    }
    return days..removeWhere((d) => d < day - 6 || d > day);
  }

  int streak(int id) {
    final record = _read('streak.$id');
    if (record.length != 2 || !{'$day', '${day - 1}'}.contains(record.first)) {
      return 0;
    }
    return int.tryParse(record.last) ?? 0;
  }

  Future<void> complete(int id) async {
    if ((id == 1 || id == 2) && !done(id)) {
      final days = readingWeek(id)..add(day);
      await save('streak.$id', streak(id) + 1);
      await store.setStringList('week.$id', [for (final d in days) '$d']);
    }
    await save('reader.$id', 0);
    if (id == 1 || id == 2) completions.value++;
  }
}

class Library {
  static Future<List<AzkarNamesModel>>? _names;
  static Future<List<AzkarDetailsModel>>? _entries;

  // Returning to a loaded collection shouldn't flash a spinner.
  static Future<List<AzkarNamesModel>> get names =>
      _names ??= _load('names', AzkarNamesModel.fromJson).then((data) {
        _names = SynchronousFuture(data);
        return data;
      });
  static Future<List<AzkarDetailsModel>> get entries =>
      _entries ??= _load('details', AzkarDetailsModel.fromJson).then((data) {
        _entries = SynchronousFuture(data);
        return data;
      });
  static Future<List<T>> _load<T>(
      String file, T Function(Map<String, dynamic>) parse) async {
    final json =
        await rootBundle.loadString('assets/database/azkar_$file.json');
    return (jsonDecode(json) as List)
        .cast<Map<String, dynamic>>()
        .map(parse)
        .toList();
  }
}

class Today extends StatefulWidget {
  const Today({super.key, required this.builder, this.showStreaks = false});
  final Widget Function(Journal journal) builder;
  final bool showStreaks;
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  final _store = SharedPreferences.getInstance();
  late final AppLifecycleListener _listener;
  Timer? _timer;
  late int _day;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _refresh);
    _schedule();
  }

  void _refresh() => setState(_schedule);

  void _schedule() {
    final now = DateTime.now();
    _day = civilDay(now);
    _timer?.cancel();
    _timer = Timer(
        DateTime(now.year, now.month, now.day + 1).difference(now), _refresh);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _store,
        builder: (context, result) {
          if (result.hasError) {
            return Center(
                child: Text(context.tr(
                    'تعذّر فتح سجلّ اليوم', 'Couldn’t open today’s progress')));
          }
          if (!result.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final journal = Journal(result.requireData, _day);
          return KeyedSubtree(
              key: ValueKey(_day),
              child: widget.showStreaks
                  ? ListenableBuilder(
                      listenable: Journal.completions,
                      builder: (_, __) => widget.builder(journal))
                  : widget.builder(journal));
        },
      );
}
