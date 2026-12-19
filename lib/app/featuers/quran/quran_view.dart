import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'recitation_service.dart';
import 'recitation_timing.dart';
import 'package:muslim/app/shared/design.dart';
import '../azkar/journal.dart' show Today;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran/quran.dart' as q;
import 'package:shared_preferences/shared_preferences.dart';

export 'recitation_service.dart' show recitationUrl;

part 'reader.dart';
part 'player.dart';
part 'recitation_session.dart';

int dailySurah(DateTime day) {
  if (day.weekday == DateTime.friday) return 18;
  final days = DateTime.utc(day.year, day.month, day.day)
      .difference(DateTime.utc(2024))
      .inDays;
  final index = (days - days ~/ 7 - (day.weekday > 5 ? 1 : 0)) % 113 + 1;
  return index >= 18 ? index + 1 : index;
}

void _open(BuildContext context, int number, [int verse = 1]) {
  Navigator.push(context,
      MaterialPageRoute<void>(builder: (_) => SurahReader(number, verse)));
}

String _name(BuildContext context, int n) =>
    context.tr(q.getSurahNameArabic(n), q.getSurahName(n));

String _details(BuildContext context, int n) {
  final count = q.getVerseCount(n);
  final place = q.getPlaceOfRevelation(n) == 'Makkah'
      ? context.tr('مكية', 'Meccan')
      : context.tr('مدنية', 'Medinan');
  return context.tr('$place  ·  $count آية', '$place  ·  $count verses');
}

class DailySurahCard extends StatelessWidget {
  const DailySurahCard({super.key});
  @override
  Widget build(BuildContext context) => Today(builder: (_) {
        final n = dailySurah(DateTime.now());
        final colors = Theme.of(context).colorScheme;
        return Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                leading: CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: const Icon(Icons.auto_stories_outlined)),
                title: Text(
                    context.tr('سورة ${_name(context, n)}', _name(context, n)),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(n == 18
                    ? context.tr('ورد الجمعة', 'Friday reading')
                    : context.tr('سورة اليوم', 'Surah of the day')),
                trailing:
                    Icon(Icons.arrow_forward_rounded, color: colors.primary),
                onTap: () => _open(context, n)));
      });
}

const _key = 'quran.bookmark';
final _saved = ValueNotifier<(int, int)?>(null);

Future<void> _restoreBookmark() async {
  final prefs = await SharedPreferences.getInstance();
  final value = prefs.getInt(_key) ?? 0;
  final surah = value ~/ 1000;
  final verse = value % 1000;
  _saved.value = surah >= 1 &&
          surah <= 114 &&
          verse >= 1 &&
          verse <= q.getVerseCount(surah)
      ? (surah, verse)
      : null;
}

class QuranView extends StatefulWidget {
  const QuranView({super.key});
  @override
  State<QuranView> createState() => _QuranState();
}

class _QuranState extends State<QuranView> {
  String query = '';
  @override
  void initState() {
    super.initState();
    _restoreBookmark();
  }

  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String normalize(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll(RegExp(r"[ً-ٟ\s'’ـ-]"), '')
      .replaceAllMapped(RegExp('[٠-٩]'),
          (digit) => (digit[0]!.codeUnitAt(0) - 0x660).toString());
  bool matches(int i) =>
      query.isEmpty ||
      i == int.tryParse(query) ||
      [q.getSurahNameArabic(i), q.getSurahName(i), q.getSurahNameEnglish(i)]
          .any((s) => normalize(s).contains(query));

  @override
  Widget build(BuildContext context) {
    final numbers = [
      for (int i = 1; i <= 114; i++)
        if (matches(i)) i
    ];
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
        appBar: PageHeader(title: context.tr('القرآن الكريم', 'Quran')),
        body: _QuranBody(
            child: ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                    20, 8, 20, MediaQuery.paddingOf(context).bottom + 24),
                itemCount: numbers.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                              controller: search,
                              onChanged: (s) =>
                                  setState(() => query = normalize(s)),
                              decoration: InputDecoration(
                                  prefixIcon: const Icon(Icons.search_rounded),
                                  hintText: context.tr('اسم السورة أو رقمها',
                                      'Surah name or number'),
                                  suffixIcon: search.text.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: context.tr('مسح', 'Clear'),
                                          onPressed: () {
                                            search.clear();
                                            setState(() => query = '');
                                          },
                                          icon: const Icon(Icons.close)),
                                  filled: true,
                                  fillColor: colors.surfaceContainerLow,
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      borderSide: BorderSide.none))),
                          if (query.isEmpty) ...[
                            const SizedBox(height: 16),
                            const DailySurahCard(),
                            ValueListenableBuilder(
                                valueListenable: _saved,
                                builder: (context, mark, _) => AnimatedSize(
                                    duration: const Duration(milliseconds: 250),
                                    child: mark == null
                                        ? const SizedBox.shrink()
                                        : ListTile(
                                            leading: Icon(
                                                Icons.bookmark_rounded,
                                                color: colors.primary),
                                            title: Text(context.tr(
                                                'متابعة القراءة',
                                                'Continue reading')),
                                            subtitle: Text(
                                                '${_name(context, mark.$1)}  ·  ${context.tr("آية", "Verse")} ${mark.$2}'),
                                            trailing: const Icon(
                                                Icons.arrow_forward_rounded),
                                            onTap: () => _open(
                                                context, mark.$1, mark.$2))))
                          ],
                          Padding(
                              padding:
                                  const EdgeInsets.only(top: 22, bottom: 10),
                              child: Text(
                                  query.isEmpty
                                      ? context.tr('فهرس السور', 'All surahs')
                                      : numbers.isEmpty
                                          ? context.tr('لا توجد نتائج',
                                              'No matching surahs')
                                          : context.tr(
                                              'نتائج البحث', 'Search results'),
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w600)))
                        ]);
                  }
                  final n = numbers[i - 1];
                  return TweenAnimationBuilder<double>(
                      key: ValueKey(n),
                      duration: const Duration(milliseconds: 220),
                      tween: Tween(begin: 0, end: 1),
                      builder: (_, v, child) => Opacity(
                          opacity: v,
                          child: Transform.translate(
                              offset: Offset(0, 8 * (1 - v)), child: child)),
                      child: Column(children: [
                        ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            leading: Container(
                                width: 40,
                                height: 40,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                    color:
                                        colors.primary.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(14)),
                                child: Text('$n',
                                    style: TextStyle(
                                        color: colors.primary,
                                        fontWeight: FontWeight.w600))),
                            title: Text(_name(context, n),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            subtitle: Text(_details(context, n),
                                style: theme.textTheme.bodySmall),
                            trailing: context.english
                                ? Text(q.getSurahNameArabic(n),
                                    style: TextStyle(
                                        color: colors.primary, fontSize: 16))
                                : const Icon(Icons.chevron_right_rounded),
                            onTap: () => _open(context, n)),
                        Divider(
                            height: 1,
                            color:
                                colors.outlineVariant.withValues(alpha: 0.55))
                      ]));
                })));
  }
}

class _QuranBody extends StatelessWidget {
  const _QuranBody({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final session = context.read<RecitationSession?>();
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        if (session != null)
          ListenableBuilder(
            listenable: session._changes,
            builder: (context, _) {
              final number = session.number;
              if (number == null) return const SizedBox.shrink();
              final playing = session.playing;
              final label = session._failed
                  ? context.tr('إعادة المحاولة', 'Retry')
                  : playing
                      ? context.tr('إيقاف مؤقت', 'Pause')
                      : context.tr('تشغيل', 'Play');
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Material(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: IconButton.filled(
                      tooltip: label,
                      onPressed: session._loading
                          ? null
                          : () =>
                              session.toggle(number, english: context.english),
                      icon: Icon(
                          session._failed
                              ? Icons.refresh_rounded
                              : playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                          color: colors.onPrimary),
                    ),
                    title: Text(_name(context, number),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        session._failed
                            ? context.tr('تعذّر البث', 'Stream unavailable')
                            : session._loading
                                ? context.tr('جارٍ التحميل…', 'Loading…')
                                : context.tr(
                                    'ياسر الدوسري', 'Yasser Al-Dosari'),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1),
                    onTap: () => _open(context, number),
                    trailing: IconButton(
                      tooltip: context.tr('إيقاف التلاوة', 'Stop recitation'),
                      onPressed: session.stop,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                ),
              );
            },
          ),
        Expanded(child: child),
      ]),
    );
  }
}
