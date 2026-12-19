part of 'quran_view.dart';

/// One player per app. Readers only subscribe to their own surah, so leaving
/// a route never interrupts playback or starts a second native media session.
class RecitationSession extends BaseAudioHandler {
  RecitationSession({AudioPlayer Function()? createPlayer})
      : _createPlayer = createPlayer ?? AudioPlayer.new;

  final _changes = ValueNotifier<int>(0);
  final AudioPlayer Function() _createPlayer;
  AudioPlayer? _audio;
  // just_audio creates a periodic clock per call. Reuse one clock for the
  // slider and highlights, including after the reader is closed and reopened.
  late final Stream<Duration> _positions = _audio!.createPositionStream(
      minPeriod: const Duration(milliseconds: 80),
      maxPeriod: const Duration(milliseconds: 150));
  StreamSubscription<PlayerState>? _states;
  StreamSubscription<PlaybackEvent>? _events;
  StreamSubscription<PlayerException>? _errors;
  bool _english = false;
  int? _number;
  int? get number => _number;
  bool _loading = false;
  bool _failed = false;
  bool _toggling = false;
  int _generation = 0;
  Duration _length = Duration.zero;
  Duration get duration => _audio?.duration ?? _length;
  bool get playing =>
      _audio?.playing == true &&
      _audio?.processingState != ProcessingState.completed &&
      !_failed;

  AudioPlayer _initialize() {
    final audio = _createPlayer();
    _errors = audio.errorStream.listen((_) => _fail());
    _events = audio.playbackEventStream.listen((_) => _publish());
    _states = audio.playerStateStream.listen((state) {
      if (_number == null) return;
      if (state.processingState == ProcessingState.idle &&
          !_loading &&
          !_failed) {
        _number = null;
      }
      _publish();
      _changes.value++;
    });
    return audio;
  }

  void _publish() {
    final audio = _audio;
    if (audio == null || _number == null || _loading || _failed) return;
    final item = mediaItem.value;
    if (item != null && duration > Duration.zero && item.duration != duration) {
      mediaItem.add(item.copyWith(duration: duration));
    }
    playbackState.add(PlaybackState(
      controls: [
        MediaControl(
            androidIcon: 'drawable/ic_rewind_15',
            label: _english ? 'Back 15 seconds' : 'رجوع ١٥ ثانية',
            action: MediaAction.rewind),
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.fastForward,
        MediaControl.stop,
      ],
      androidCompactActionIndices: const [0, 1, 2],
      systemActions: const {MediaAction.seek},
      processingState: switch (audio.processingState) {
        ProcessingState.idle => AudioProcessingState.idle,
        ProcessingState.loading => AudioProcessingState.loading,
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        ProcessingState.completed => AudioProcessingState.completed,
      },
      playing: playing,
      updatePosition: audio.position,
      bufferedPosition: audio.bufferedPosition,
      speed: audio.speed,
    ));
  }

  @override
  Future<void> play() async {
    final current = _number;
    if (current != null && !playing && !_loading) {
      await toggle(current, english: _english);
    }
  }

  @override
  Future<void> pause() async {
    await _audio?.pause();
  }

  @override
  Future<void> rewind() =>
      seek((_audio?.position ?? Duration.zero) - backgroundRewind);

  @override
  Future<void> fastForward() =>
      seek((_audio?.position ?? Duration.zero) + backgroundForward);

  @override
  Future<void> seek(Duration position) async {
    final audio = _audio;
    if (audio == null || _number == null || _loading || _failed) return;
    if (position.isNegative) position = Duration.zero;
    if (duration > Duration.zero && position > duration) position = duration;
    await audio.seek(position);
    _publish();
  }

  void _fail() {
    if (_number == null || _failed) return;
    _failed = true;
    _loading = false;
    playbackState.add(PlaybackState());
    _changes.value++;
  }

  Future<void> toggle(int number, {required bool english}) async {
    if (_toggling && _number == number) return;
    final operation = ++_generation;
    _toggling = true;
    try {
      final changing = _number != number;
      _number = number;
      final p = _audio ??= _initialize();
      if (changing || _failed || p.processingState == ProcessingState.idle) {
        _loading = true;
        _failed = false;
        _length = Duration.zero;
        _changes.value++;
        await p.pause();
        if (operation != _generation) return;
        _english = english;
        final item = recitationItem(number, english: english);
        mediaItem.add(item);
        final length = await p
            .setUrl(item.id, tag: item)
            .timeout(const Duration(seconds: 25));
        if (operation != _generation || _failed) return;
        _length = length ?? p.duration ?? Duration.zero;
      } else if (p.processingState == ProcessingState.completed) {
        await p.seek(Duration.zero);
      } else if (p.playing) {
        await p.pause();
        return;
      }
      if (operation == _generation) {
        unawaited(p.play().catchError((Object _) {
          if (operation == _generation) _fail();
        }));
      }
    } catch (_) {
      if (operation == _generation) _fail();
    } finally {
      if (operation == _generation) {
        _toggling = false;
        _loading = false;
        _publish();
        _changes.value++;
      }
    }
  }

  @override
  Future<void> stop() async {
    _generation++;
    _number = null;
    _toggling = false;
    _loading = false;
    _failed = false;
    playbackState.add(PlaybackState());
    mediaItem.add(null);
    _changes.value++;
    await _audio?.stop();
  }

  void dispose() {
    _generation++;
    _number = null;
    _states?.cancel();
    _events?.cancel();
    _errors?.cancel();
    _audio?.dispose();
    _changes.dispose();
  }
}
