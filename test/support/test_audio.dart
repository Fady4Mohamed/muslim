import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

class TestAudio extends Fake implements AudioPlayer {
  Completer<void>? pauseGate;
  Completer<void>? seekGate;
  int seekCount = 0;
  bool get hasListener => _clock.hasListener;
  final _clock = StreamController<Duration>.broadcast();
  @override
  ProcessingState processingState = ProcessingState.idle;
  @override
  bool playing = false;
  @override
  Duration position = Duration.zero;
  @override
  Duration get duration => const Duration(minutes: 30);
  @override
  Stream<Duration> createPositionStream(
          {int steps = 800,
          Duration minPeriod = Duration.zero,
          Duration maxPeriod = Duration.zero}) =>
      _clock.stream;
  @override
  Stream<Duration> get positionStream => _clock.stream;
  @override
  Stream<PlayerException> get errorStream => const Stream.empty();
  @override
  Stream<PlayerState> get playerStateStream => const Stream.empty();
  @override
  Stream<ProcessingState> get processingStateStream => const Stream.empty();
  @override
  Future<Duration?> setUrl(String url,
      {Map<String, String>? headers,
      Duration? initialPosition,
      bool preload = true,
      dynamic tag}) async {
    processingState = ProcessingState.ready;
    return duration;
  }

  @override
  Future<void> play() async => playing = true;
  @override
  Future<void> pause() async {
    if (pauseGate != null) await pauseGate!.future;
    playing = false;
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seekCount++;
    if (seekGate != null) await seekGate!.future;
    this.position = position!;
    _clock.add(position);
  }

  @override
  Future<void> dispose() async => _clock.close();
}
