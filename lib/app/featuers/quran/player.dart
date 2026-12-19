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
  AudioPlayer? player;
  StreamSubscription<PlayerException>? errors;
  bool loading = false, failed = false;
  bool _toggling = false;
  Duration _length = Duration.zero;
  Duration? _pendingSeek;
  bool _seeking = false;
  double? scrubbing;
  StreamSubscription<Duration>? positions;
  StreamSubscription<ProcessingState>? processing;
  RecitationTiming? timing;
  int? verse;

  void updateVerse(int? next) {
    if (!mounted || next == verse) return;
    verse = next;
    widget.onVerse(next);
  }

  Future<void> syncText(AudioPlayer audio) async {
    try {
      final data = await RecitationTiming.load(widget.number);
      if (!mounted) return;
      timing = data;
      positions = audio
          .createPositionStream(
              minPeriod: const Duration(milliseconds: 80),
              maxPeriod: const Duration(milliseconds: 150))
          .listen((position) {
        if (!failed &&
            !_seeking &&
            audio.processingState == ProcessingState.ready) {
          updateVerse(data.verseAt(position));
        }
      });
      processing = audio.processingStateStream.listen((state) {
        if (!_seeking && state == ProcessingState.completed) updateVerse(null);
      });
    } catch (error) {
      // Keep audio usable if the bundled timestamps cannot be read.
      debugPrint('Recitation timing unavailable: $error');
    }
  }

  @override
  void dispose() {
    positions?.cancel();
    processing?.cancel();
    errors?.cancel();
    player?.dispose();
    super.dispose();
  }

  void reportError() {
    if (mounted && !failed) {
      setState(() => failed = true);
      updateVerse(null);
      showNotice(
          context,
          context.tr('تعذّر تشغيل التلاوة. تحقق من الاتصال.',
              'Unable to stream. Check your connection.'),
          error: true);
    }
  }

  Future<void> toggle() async {
    if (_toggling) return;
    _toggling = true;
    try {
      final p = player ??= widget.createPlayer?.call() ?? AudioPlayer();
      if (errors == null) unawaited(syncText(p));
      errors ??= p.errorStream.listen((_) => reportError());
      if (failed || p.processingState == ProcessingState.idle) {
        setState(() {
          loading = true;
          failed = false;
        });
        await p.pause();
        if (!mounted) return;
        final length = await p
            .setUrl(recitationUrl(widget.number))
            .timeout(const Duration(seconds: 25));
        _length = length ?? p.duration ?? Duration.zero;
      }
      if (!mounted || failed) return;
      if (p.processingState == ProcessingState.completed) {
        await p.seek(Duration.zero);
      } else if (p.playing) {
        await p.pause();
        return;
      }
      if (mounted) unawaited(p.play().catchError((Object _) => reportError()));
    } catch (_) {
      reportError();
    } finally {
      _toggling = false;
      if (mounted) setState(() => loading = false);
    }
  }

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
        if (!mounted || failed) return;
        if (_pendingSeek != requested) continue;
        updateVerse(requested == duration ? null : timing?.verseAt(requested));
        break;
      }
    } catch (_) {
      reportError();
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
                child: StreamBuilder(
                    stream: p?.playerStateStream,
                    builder: (_, state) {
                      final playing = p != null &&
                          p.playing &&
                          p.processingState != ProcessingState.completed;
                      final buffering = loading ||
                          (!failed &&
                              playing &&
                              p.processingState == ProcessingState.buffering);
                      final duration = p?.duration ?? _length;
                      final ready =
                          duration > Duration.zero && !failed && !loading;
                      final label = failed
                          ? context.tr('إعادة المحاولة', 'Retry')
                          : playing
                              ? context.tr('إيقاف مؤقت', 'Pause')
                              : context.tr('تشغيل', 'Play');
                      return Column(mainAxisSize: MainAxisSize.min, children: [
                        Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(
                                    context.tr(
                                        'ياسر الدوسري', 'Yasser Al-Dosari'),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14)),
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
                                          ? context.tr('تعذّر البث',
                                              'Stream unavailable')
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
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (ready)
                                      IconButton(
                                          tooltip: context.tr('رجوع ١٠ ثوانٍ',
                                              'Back 10 seconds'),
                                          onPressed: () => seek(
                                              (_pendingSeek ?? p!.position) -
                                                  const Duration(seconds: 10),
                                              duration),
                                          icon: const Icon(
                                              Icons.replay_10_rounded)),
                                    _PlayControl(
                                      playing: playing,
                                      loading: loading,
                                      failed: failed,
                                      label: label,
                                      onTap: toggle,
                                    ),
                                    if (ready)
                                      IconButton(
                                          tooltip: context.tr('تقديم ١٠ ثوانٍ',
                                              'Forward 10 seconds'),
                                          onPressed: () => seek(
                                              (_pendingSeek ?? p!.position) +
                                                  const Duration(seconds: 10),
                                              duration),
                                          icon: const Icon(
                                              Icons.forward_10_rounded))
                                  ]))
                        ]),
                        if (widget.resumeFollowing != null)
                          TextButton.icon(
                              onPressed: widget.resumeFollowing,
                              icon: const Icon(
                                  Icons.vertical_align_center_rounded,
                                  size: 18),
                              label: Text(context.tr(
                                  'متابعة التلاوة', 'Follow recitation'))),
                        if (ready)
                          Directionality(
                              textDirection: TextDirection.ltr,
                              child: StreamBuilder(
                                  stream: p!.positionStream,
                                  builder: (_, __) {
                                    final fraction = scrubbing ??
                                        ((_pendingSeek ?? p.position)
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
                                              onChangeEnd: (v) => seek(
                                                  duration * v, duration))),
                                      Text(time(duration),
                                          style: const TextStyle(fontSize: 12))
                                    ]);
                                  }))
                      ]);
                    }))));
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
            icon: AnimatedSwitcher(
                duration: duration,
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                        scale: Tween(begin: .72, end: 1.0).animate(animation),
                        child: child)),
                child: loading
                    ? SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: ink,
                            strokeCap: StrokeCap.round))
                    : Transform.translate(
                        key: ValueKey(label),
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
