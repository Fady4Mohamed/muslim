part of 'quran_view.dart';

class SurahReader extends StatefulWidget {
  final int number, start;
  final AudioPlayer Function()? createPlayer;
  const SurahReader(this.number, this.start, {super.key, this.createPlayer});
  @override
  State<SurahReader> createState() => _ReaderState();
}

class _ReaderState extends State<SurahReader> {
  final center = GlobalKey();
  final _viewport = GlobalKey();
  final _anchors = <int, GlobalKey>{};
  final _bookmarks = <int, TapGestureRecognizer>{};
  late int start = widget.start == 1 ? 0 : widget.start;
  late final pages = List.generate(q.getVerseCount(widget.number),
      (i) => q.getPageNumber(widget.number, i + 1));
  bool? _previousFlow;
  int? active;
  bool following = true;
  int _jump = 0;
  final _paragraph = GlobalKey();
  final _scroll = ScrollController(keepScrollOffset: false);
  int _verseOffset = 0;

  void onVerse(int? verse) {
    if (!mounted || active == verse) return;
    setState(() {
      active = verse;
      if (verse == null) following = true;
    });
    if (verse != null && following) reveal(verse);
  }

  void reveal(int verse, {bool allowJump = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || active != verse || !following || !_scroll.hasClients) {
        return;
      }
      final viewport =
          _viewport.currentContext?.findRenderObject() as RenderBox?;
      final flow = _previousFlow == true && verse > 0;
      final box = (flow ? _paragraph : _anchors[verse])
          ?.currentContext
          ?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) {
        // A seek can land outside the lazy slivers. Rebuild around that ayah
        // instead of estimating heights or building every preceding page.
        if (allowJump) {
          setState(() {
            start = verse;
            _jump++;
            _anchors.clear();
          });
          reveal(verse, allowJump: false);
        }
        return;
      }
      if (viewport == null || !viewport.hasSize) return;
      var top = box.localToGlobal(Offset.zero).dy -
          viewport.localToGlobal(Offset.zero).dy;
      var height = box.size.height;
      if (flow && box is RenderParagraph) {
        final bounds = box.getBoxesForSelection(TextSelection(
            baseOffset: _verseOffset,
            extentOffset:
                _verseOffset + q.getVerse(widget.number, verse).length));
        if (bounds.isNotEmpty) {
          top += bounds.first.top;
          height = bounds.last.bottom - bounds.first.top;
        }
      }
      final extent = viewport.size.height;
      if (top >= 0 && top + height <= extent) return;
      final position = _scroll.position;
      final offset =
          (position.pixels + top - (height > extent * .8 ? 0 : extent * .14))
              .clamp(position.minScrollExtent, position.maxScrollExtent)
              .toDouble();
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(offset);
      } else {
        _scroll.animateTo(offset,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic);
      }
    });
  }

  int _firstVisible() {
    final viewport = _viewport.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return start;
    final top = viewport.localToGlobal(Offset.zero).dy;
    int? first;
    for (final entry in _anchors.entries) {
      final box = entry.value.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final y = box.localToGlobal(Offset.zero).dy - top;
      if (y + box.size.height > 0 &&
          y < viewport.size.height &&
          (first == null || entry.key < first)) {
        first = entry.key;
      }
    }
    return first ?? start;
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final recognizer in _bookmarks.values) {
      recognizer.dispose();
    }
    super.dispose();
  }

  bool translated = false;
  @override
  void initState() {
    super.initState();
    // Daily readings can open directly from Home without visiting the index.
    _restoreBookmark();
  }

  Future<void> toggleBookmark(int verse) async {
    var ok = false;
    var removing = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = widget.number * 1000 + verse;
      removing = prefs.getInt(_key) == value;
      ok =
          removing ? await prefs.remove(_key) : await prefs.setInt(_key, value);
      if (ok) _saved.value = removing ? null : (widget.number, verse);
    } on Exception {
      ok = false;
    }
    if (!mounted) return;
    if (!ok) {
      showNotice(context,
          context.tr('تعذّر تحديث العلامة', 'Could not update bookmark'),
          error: true);
    } else if (_previousFlow != true) {
      showNotice(
          context,
          removing
              ? context.tr('أُزيلت العلامة من الآية $verse',
                  'Removed bookmark from verse $verse')
              : context.tr('تم حفظ الآية $verse', 'Saved verse $verse'),
          icon: removing
              ? Icons.bookmark_remove_rounded
              : Icons.bookmark_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.number;
    final colors = Theme.of(context).colorScheme;
    final style = TextStyle(
        fontFamily: 'ScheherazadeNew',
        fontSize: context.readingSize,
        height: 2.1,
        color: colors.onSurface);
    final activeInk = colors.brightness == Brightness.dark
        ? const Color(0xffa1efd3)
        : const Color(0xff00553e);
    final dark = colors.brightness == Brightness.dark;
    final bookmarkInk =
        dark ? const Color(0xffffd47d) : const Color(0xff854e00);
    final bookmarkTint =
        dark ? const Color(0x30ffc45b) : const Color(0x36ffb932);
    final count = q.getVerseCount(n);
    final flow = context.continuousReading && !translated;
    if (_previousFlow != null && _previousFlow != flow) {
      start = following && active != null ? active! : _firstVisible();
      _anchors.clear();
    }
    _previousFlow = flow;
    final starts = [
      0,
      for (int v = 1; v <= count; v++)
        if (!flow || v == 1 || v == start || pages[v - 1] != pages[v - 2]) v,
      count + 1,
    ];
    final origin = starts.indexOf(start);
    Widget content(int verse, int index) {
      if (verse == 0) {
        return Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 12),
            child: Column(children: [
              Text(_details(context, n),
                  style:
                      TextStyle(color: colors.onSurfaceVariant, fontSize: 13)),
              if (n != 1 && n != 9)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(q.getVerse(1, 1),
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.center,
                        style: style.copyWith(
                            color: colors.primary,
                            backgroundColor:
                                active == 0 ? colors.primaryContainer : null)))
            ]));
      }
      if (verse > count) {
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: n == 114
                ? TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(context.tr('فهرس السور', 'All surahs')))
                : FilledButton.tonalIcon(
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text(context.tr(
                        'السورة التالية • ${_name(context, n + 1)}',
                        'Next • ${_name(context, n + 1)}')),
                    onPressed: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => SurahReader(n + 1, 1)))));
      }
      if (flow) {
        final end = starts[index + 1];
        final current = active;
        final contains = current != null && current >= verse && current < end;
        Widget paragraph((int, int)? mark) {
          final spans = <TextSpan>[];
          _VerseTint? saved, recited;
          var offset = 0;
          for (var v = verse; v < end; v++) {
            final text = q.getVerse(n, v);
            final symbol = q.getVerseEndSymbol(v);
            final selected = mark == (n, v);
            final playing = current == v;
            final symbolStart = offset + text.length + 1;
            final symbolEnd = symbolStart + symbol.length;
            if (playing) {
              _verseOffset = offset;
              recited = (
                range: TextSelection(
                    baseOffset: offset,
                    extentOffset: selected ? offset + text.length : symbolEnd),
                color: colors.primary.withValues(alpha: .12)
              );
            }
            if (selected) {
              // Keep the gold medallion visible even during recitation.
              saved = (
                range: TextSelection(
                    baseOffset: playing ? symbolStart : offset,
                    extentOffset: symbolEnd),
                color: bookmarkTint
              );
            }
            spans.add(TextSpan(
                text: text,
                style: playing ? TextStyle(color: activeInk) : null));
            spans.add(TextSpan(
                text: '\u00a0$symbol ',
                style:
                    TextStyle(color: selected ? bookmarkInk : colors.primary),
                semanticsLabel: selected
                    ? context.tr(
                        'إزالة علامة الآية $v', 'Remove bookmark from verse $v')
                    : context.tr('حفظ الآية $v', 'Bookmark verse $v'),
                recognizer: _bookmarks.putIfAbsent(
                    v,
                    () => TapGestureRecognizer()
                      ..onTap = () => toggleBookmark(v))));
            offset = symbolEnd + 1;
          }
          return _VerseHighlights(
              saved: saved,
              recited: recited,
              child: RichText(
                key: contains ? _paragraph : null,
                text: TextSpan(style: style, children: spans),
                textScaler: MediaQuery.textScalerOf(context),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.justify,
              ));
        }

        return ValueListenableBuilder(
            valueListenable: _saved,
            builder: (_, mark, __) => Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                  child: Column(children: [
                    paragraph(mark),
                    if (end > count || pages[end - 1] != pages[verse - 1])
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                            context.tr('صفحة ${pages[verse - 1]}',
                                'Page ${pages[verse - 1]}'),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: colors.onSurfaceVariant)),
                      ),
                  ]),
                ));
      }
      return ValueListenableBuilder(
          valueListenable: _saved,
          builder: (_, mark, child) {
            final selected = mark == (n, verse);
            final current = active == verse;
            return AnimatedContainer(
                key: ValueKey('ayah-$verse'),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: const EdgeInsets.fromLTRB(12, 7, 12, 3),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: colors.primary.withValues(alpha: current ? .105 : 0),
                    border: Border.all(
                        color: colors.primary
                            .withValues(alpha: current ? .30 : 0))),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text.rich(
                          TextSpan(
                              text: q.getVerse(n, verse),
                              style:
                                  current ? TextStyle(color: activeInk) : null,
                              children: [
                                TextSpan(
                                    text: '\u00a0${q.getVerseEndSymbol(verse)}',
                                    style: TextStyle(color: colors.primary))
                              ]),
                          textDirection: TextDirection.rtl,
                          style: style),
                      if (translated)
                        Padding(
                            padding: const EdgeInsets.only(top: 12, bottom: 4),
                            child: Text(q.getVerseTranslation(n, verse),
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                    fontSize: context.readingSize * .62,
                                    height: 1.7,
                                    color: colors.onSurfaceVariant))),
                      Row(children: [
                        if (current) ...[
                          Icon(Icons.graphic_eq_rounded,
                              size: 18, color: colors.primary),
                          const SizedBox(width: 6),
                        ],
                        Text(context.tr('آية $verse', 'Verse $verse'),
                            style: TextStyle(
                                fontSize: 12,
                                color: colors.primary,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Divider(
                                color: current
                                    ? colors.primary.withAlpha(55)
                                    : colors.outlineVariant.withAlpha(155))),
                        IconButton(
                            tooltip: selected
                                ? context.tr('إزالة العلامة', 'Remove bookmark')
                                : context.tr('حفظ موضع القراءة',
                                    'Save reading position'),
                            onPressed: () => toggleBookmark(verse),
                            icon: Icon(
                                selected
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: selected
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                                size: 21))
                      ])
                    ]));
          });
    }

    Widget row(int index) {
      final verse = starts[index];
      return KeyedSubtree(
          key: _anchors.putIfAbsent(verse, GlobalKey.new),
          child: content(verse, index));
    }

    return Scaffold(
        appBar: PageHeader(
            title: context.tr('سورة ${_name(context, n)}', _name(context, n)),
            actions: [
              IconButton(
                  tooltip: translated
                      ? context.tr('إخفاء الترجمة', 'Hide translation')
                      : context.tr(
                          'عرض الترجمة الإنجليزية', 'Show English translation'),
                  isSelected: translated,
                  selectedIcon:
                      Icon(Icons.translate_rounded, color: colors.primary),
                  icon: const Icon(Icons.translate_outlined),
                  onPressed: () => setState(() => translated = !translated)),
            ]),
        body: Column(children: [
          Expanded(
              child: SafeArea(
                  bottom: false,
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: flow ? 14 : 8),
                              key: _viewport,
                              child:
                                  NotificationListener<ScrollStartNotification>(
                                      onNotification: (event) {
                                        if (event.dragDetails != null &&
                                            active != null &&
                                            following) {
                                          setState(() => following = false);
                                        }
                                        return false;
                                      },
                                      child: CustomScrollView(
                                          controller: _scroll,
                                          key: ValueKey((flow, _jump)),
                                          center: center,
                                          slivers: [
                                            SliverList.builder(
                                                itemCount: origin,
                                                itemBuilder: (_, i) =>
                                                    row(origin - i - 1)),
                                            SliverList.builder(
                                                key: center,
                                                itemCount:
                                                    starts.length - origin,
                                                itemBuilder: (_, i) =>
                                                    row(origin + i)),
                                          ]))))))),
          _Player(n,
              createPlayer: widget.createPlayer,
              onVerse: onVerse,
              resumeFollowing: following
                  ? null
                  : () {
                      setState(() => following = true);
                      if (active != null) reveal(active!);
                    }),
        ]));
  }
}

typedef _VerseTint = ({TextSelection range, Color color});

class _VerseHighlights extends SingleChildRenderObjectWidget {
  const _VerseHighlights(
      {required this.saved,
      required this.recited,
      required RichText super.child});
  final _VerseTint? saved, recited;

  @override
  _RenderHighlights createRenderObject(BuildContext context) =>
      _RenderHighlights(saved, recited);

  @override
  void updateRenderObject(
          BuildContext context, _RenderHighlights renderObject) =>
      renderObject.update(saved, recited);
}

class _RenderHighlights extends RenderProxyBox {
  _RenderHighlights(this._saved, this._recited);
  _VerseTint? _saved, _recited;

  void update(_VerseTint? saved, _VerseTint? recited) {
    if (_saved == saved && _recited == recited) return;
    _saved = saved;
    _recited = recited;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Use the actual Arabic line layout. A marker never changes wrapping,
    // character offsets or the tap targets on the ayah numbers.
    final paragraph = child! as RenderParagraph;
    void draw(_VerseTint? tint) {
      if (tint == null) return;
      final paint = Paint()..color = tint.color;
      // Justification, verse symbols and text spans can split a single
      // line into several runs. Draw one rounded band per line.
      final lines = <Rect>[];
      for (final box in paragraph.getBoxesForSelection(tint.range)) {
        final rect = box.toRect();
        if (rect.isEmpty) continue;
        if (lines.isNotEmpty && rect.center.dy < lines.last.bottom) {
          lines.last = lines.last.expandToInclude(rect);
        } else {
          lines.add(rect);
        }
      }
      for (final rect in lines) {
        // A justified line can include a trailing space outside its column.
        final band = Rect.fromLTRB(
            rect.left.clamp(0.0, size.width) - 4,
            rect.top + 2,
            rect.right.clamp(0.0, size.width) + 4,
            rect.bottom - 2);
        context.canvas.drawRRect(
            RRect.fromRectAndRadius(
                band.shift(offset), const Radius.circular(8)),
            paint);
      }
    }

    draw(_recited);
    draw(_saved);
    super.paint(context, offset);
  }
}
