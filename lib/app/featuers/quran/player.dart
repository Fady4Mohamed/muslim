part of 'quran_view.dart';

class _Player extends StatefulWidget {
  final int number;
  final AudioPlayer Function()? createPlayer;
  final ValueChanged<int?> onVerse;
  final VoidCallback? resumeFollowing;
  const _Player(this.number,
      {required this.onVerse, this.resumeFollowing, this.createPlayer});
  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  late final RecitationSession session;
  late final bool _ownsSession;
  bool get selected => session.number == widget.number;
  AudioPlayer? get player => selected ? session._audio : null;
  bool get loading => selected && session._loading;
  bool get failed => selected && session._failed;
  bool _reportedFailure = false;
  Duration? _pendingSeek;
  bool _seeking = false;
  double? scrubbing;
  StreamSubscription<Duration>? positions;
  RecitationTiming? timing;
  int? verse;

  @override
  void initState() {
    super.initState();
    final shared =
        widget.createPlayer == null ? context.read<RecitationSession?>() : null;
    _ownsSession = shared == null;
    session = shared ?? RecitationSession(createPlayer: widget.createPlayer);
    session._changes.addListener(_onChanged);
    if (player != null) _listen(player!);
  }

  void updateVerse(int? next) {
    if (!mounted || next == verse) return;
    verse = next;
    widget.onVerse(next);
  }

  void _syncPosition(Duration position) {
    if (!failed &&
        !loading &&
        !_seeking &&
        player?.processingState == ProcessingState.ready) {
      updateVerse(timing?.verseAt(position));
    }
  }

  void _listen(AudioPlayer audio) {
    positions = session._positions.listen(_syncPosition);
    // A paused player might never send a new tick when the reader reopens.
    RecitationTiming.load(widget.number).then((data) {
      if (!mounted || !selected) return;
      timing = data;
      _syncPosition(audio.position);
    }).catchError((Object error) {
      debugPrint('Recitation timing unavailable: $error');
    });
  }

  void _onChanged() {
    final audio = player;
    if (audio == null) {
      positions?.cancel();
      positions = null;
      scrubbing = null;
      _pendingSeek = null;
    } else if (positions == null) {
      _listen(audio);
    }
    if (failed && !_reportedFailure) reportError();
    _reportedFailure = failed;
    if (audio == null ||
        failed ||
        loading ||
        audio.processingState == ProcessingState.completed) {
      updateVerse(null);
    } else {
      _syncPosition(audio.position);
    }
    setState(() {});
  }

  @override
  void dispose() {
    positions?.cancel();
    session._changes.removeListener(_onChanged);
    if (_ownsSession) session.dispose();
    super.dispose();
  }

  void reportError() {
    showNotice(
        context,
        context.tr('تعذّر تشغيل التلاوة. تحقق من الاتصال.',
            'Unable to stream. Check your connection.'),
        error: true);
  }

  void toggle() => session.toggle(widget.number, english: context.english);

  // Keep the latest tap visible while the native player finishes a seek.
  // Serializing requests prevents a slower first seek overriding a second tap.
  Future<void> seek(Duration target, Duration duration) async {
    final p = player;
    if (p == null || duration <= Duration.zero) return;
    final destination = target.isNegative
        ? Duration.zero
        : target > duration
            ? duration
            : target;
    setState(() {
      scrubbing = null;
      _pendingSeek = destination;
    });
    if (_seeking) return;
    _seeking = true;
    try {
      while (mounted && _pendingSeek != null) {
        final requested = _pendingSeek!;
        await p.seek(requested);
        if (!mounted || failed || !selected) return;
        if (_pendingSeek != requested) continue;
        updateVerse(requested == duration ? null : timing?.verseAt(requested));
        break;
      }
    } catch (_) {
      if (mounted && selected) reportError();
    } finally {
      _seeking = false;
      if (mounted) setState(() => _pendingSeek = null);
    }
  }

  String time(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) {
    final p = player;
    final colors = Theme.of(context).colorScheme;
    final playing = selected && session.playing;
    final buffering = loading ||
        (!failed && playing && p?.processingState == ProcessingState.buffering);
    final duration = selected ? session.duration : Duration.zero;
    final ready = duration > Duration.zero && !failed && !loading;
    final label = failed
        ? context.tr('إعادة المحاولة', 'Retry')
        : playing
            ? context.tr('إيقاف مؤقت', 'Pause')
            : context.tr('تشغيل', 'Play');
    final stop = IconButton(
        tooltip: context.tr('إيقاف التلاوة', 'Stop recitation'),
        onPressed: session.stop,
        icon: const Icon(Icons.stop_rounded));
    return Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.outlineVariant.withAlpha(155)),
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(26))),
        child: SafeArea(
            top: false,
            child: Padding(
                padding: EdgeInsets.fromLTRB(20, 10, 20,
                    MediaQuery.paddingOf(context).bottom > 0 ? 2 : 10),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(context.tr('ياسر الدوسري', 'Yasser Al-Dosari'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 14)),
                          const SizedBox(height: 4),
                          if (!failed &&
                              !buffering &&
                              verse != null &&
                              verse! > 0)
                            Text(context.tr('آية $verse', 'Verse $verse'),
                                style: TextStyle(
                                    color: colors.primary, fontSize: 13))
                          else
                            Text(
                                failed
                                    ? context.tr(
                                        'تعذّر البث', 'Stream unavailable')
                                    : buffering
                                        ? context.tr(
                                            'جارٍ التحميل…', 'Loading…')
                                        : context.tr(
                                            'تلاوة السورة', 'Full surah'),
                                style: TextStyle(
                                    color: failed
                                        ? colors.error
                                        : colors.onSurfaceVariant,
                                    fontSize: 12))
                        ])),
                    Directionality(
                        textDirection: TextDirection.ltr,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (selected && !ready) stop,
                          if (ready)
                            IconButton(
                                tooltip: context.tr(
                                    'رجوع ١٠ ثوانٍ', 'Back 10 seconds'),
                                onPressed: () => seek(
                                    (_pendingSeek ?? p!.position) -
                                        const Duration(seconds: 10),
                                    duration),
                                icon: const Icon(Icons.replay_10_rounded)),
                          _PlayControl(
                            playing: playing,
                            loading: loading,
                            failed: failed,
                            label: label,
                            onTap: toggle,
                          ),
                          if (ready)
                            IconButton(
                                tooltip: context.tr(
                                    'تقديم ١٠ ثوانٍ', 'Forward 10 seconds'),
                                onPressed: () => seek(
                                    (_pendingSeek ?? p!.position) +
                                        const Duration(seconds: 10),
                                    duration),
                                icon: const Icon(Icons.forward_10_rounded))
                        ]))
                  ]),
                  if (widget.resumeFollowing != null)
                    TextButton.icon(
                        onPressed: widget.resumeFollowing,
                        icon: const Icon(Icons.vertical_align_center_rounded,
                            size: 18),
                        label: Text(
                            context.tr('متابعة التلاوة', 'Follow recitation'))),
                  if (ready)
                    Directionality(
                        textDirection: TextDirection.ltr,
                        child: StreamBuilder(
                            stream: session._positions,
                            builder: (_, __) {
                              final fraction = scrubbing ??
                                  ((_pendingSeek ?? p!.position)
                                              .inMicroseconds /
                                          duration.inMicroseconds)
                                      .clamp(0.0, 1.0);
                              return Row(children: [
                                Text(time(duration * fraction),
                                    style: const TextStyle(fontSize: 12)),
                                Expanded(
                                    child: Slider(
                                        value: fraction,
                                        onChanged: (v) =>
                                            setState(() => scrubbing = v),
                                        onChangeEnd: (v) =>
                                            seek(duration * v, duration))),
                                Text(time(duration),
                                    style: const TextStyle(fontSize: 12)),
                                stop
                              ]);
                            }))
                ]))));
  }
}

class _PlayControl extends StatelessWidget {
  const _PlayControl(
      {required this.playing,
      required this.loading,
      required this.failed,
      required this.label,
      required this.onTap});
  final bool playing, loading, failed;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = failed ? colors.error : colors.primary;
    final ink = failed ? colors.onError : colors.onPrimary;
    final motion = !MediaQuery.disableAnimationsOf(context);
    final duration = motion ? const Duration(milliseconds: 220) : Duration.zero;
    return AnimatedContainer(
      duration: duration,
      width: 60,
      height: 60,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: accent.withValues(alpha: playing ? .18 : .08),
        border:
            Border.all(color: accent.withValues(alpha: playing ? .48 : .22)),
      ),
      child: Material(
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        color: accent,
        child: Ink(
          decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                Colors.white.withAlpha(38),
                Colors.transparent,
                Colors.black.withAlpha(16)
              ])),
          child: IconButton(
            tooltip: label,
            onPressed: loading ? null : onTap,
            color: ink,
            padding: EdgeInsets.zero,
            icon: ContentEntrance(
                key: ValueKey((loading, playing, failed)),
                duration: duration,
                child: loading
                    ? SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: ink,
                            strokeCap: StrokeCap.round))
                    : Transform.translate(
                        offset: !failed && !playing
                            ? const Offset(1, 0)
                            : Offset.zero,
                        child: Icon(
                            failed
                                ? Icons.refresh_rounded
                                : playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                            size: failed || playing ? 29 : 35))),
          ),
        ),
      ),
    );
  }
}
