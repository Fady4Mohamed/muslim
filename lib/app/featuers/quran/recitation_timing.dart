import 'dart:convert';
import 'package:flutter/services.dart';

/// Millisecond starts for the original server11 /yasser/ recordings from
/// https://api.mp3quran.net/v4/recitations/yasser-dosari/r1/surahs/{n}/ayah-timings
/// Entries stay in audio order, including repeated ayahs and the basmalah (0).
class RecitationTiming {
  RecitationTiming._(this.entries);
  final List<({int verse, int start})> entries;

  static final _data = rootBundle
      .loadString('assets/database/dosari_ayah_starts.json')
      .then((text) => jsonDecode(text) as List);

  static Future<RecitationTiming> load(int number) async {
    final rows = (await _data)[number - 1] as List;
    return RecitationTiming._(
        [for (final row in rows) (verse: row[0] as int, start: row[1] as int)]);
  }

  int? verseAt(Duration time) {
    var low = 0, high = entries.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (entries[mid].start <= time.inMilliseconds) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low == 0 ? null : entries[low - 1].verse;
  }
}
