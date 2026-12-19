import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:quran/quran.dart' as q;

const backgroundRewind = Duration(seconds: 15);
const backgroundForward = Duration(seconds: 10);
Uri? _artwork;

Future<void> initializeRecitation(AudioHandler handler,
    {required bool english}) async {
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
  await AudioService.init(
    builder: () => handler,
    config: AudioServiceConfig(
      androidNotificationChannelId: 'com.example.muslim.recitation',
      androidNotificationChannelName:
          english ? 'Quran recitation' : 'تلاوة القرآن',
      androidNotificationIcon: 'drawable/ic_prayer',
      androidNotificationOngoing: true,
      fastForwardInterval: backgroundForward,
      rewindInterval: backgroundRewind,
    ),
  );
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.speech());
  // Both native media clients can read a file URI for the cover.
  try {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/muslim_recitation.png');
    final data = await rootBundle.load('assets/icons/muslim_mark.png');
    await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    _artwork = file.uri;
  } catch (error) {
    debugPrint('Recitation artwork unavailable: $error');
  }
}

String recitationUrl(int number) =>
    'https://server11.mp3quran.net/yasser/${number.toString().padLeft(3, '0')}.mp3';

MediaItem recitationItem(int number, {required bool english}) => MediaItem(
      id: recitationUrl(number),
      title: english
          ? 'Surah ${q.getSurahName(number)}'
          : 'سورة ${q.getSurahNameArabic(number)}',
      artist: english ? 'Yasser Al-Dosari' : 'ياسر الدوسري',
      album: english ? 'The Holy Quran' : 'القرآن الكريم',
      artUri: _artwork,
    );
