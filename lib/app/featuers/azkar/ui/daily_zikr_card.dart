import 'package:flutter/material.dart';
import 'package:muslim/app/shared/design.dart';
import '../journal.dart';
import 'tasbih_view.dart';

class DailyZikrCard extends StatelessWidget {
  const DailyZikrCard({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Today(builder: (journal) {
      final i = journal.day % phrases.length;
      return Material(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => TasbihView(initialPhrase: i))),
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(children: [
                CircleAvatar(
                    backgroundColor: colors.secondaryContainer,
                    radius: 23,
                    child: Icon(Icons.filter_vintage_outlined,
                        color: colors.onSecondaryContainer)),
                const SizedBox(width: 14),
                Expanded(
                    child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
                  child: Align(
                      key: ValueKey(i),
                      alignment: AlignmentDirectional.centerStart,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.tr('ذِكر اليوم', 'Daily dhikr'),
                                style: TextStyle(
                                    fontSize: 13,
                                    color: colors.primary,
                                    fontWeight: FontWeight.w600)),
                            Text(phrases[i],
                                textDirection: TextDirection.rtl,
                                style: const TextStyle(
                                    fontFamily: 'AmiriQuran',
                                    fontSize: 26,
                                    height: 1.8)),
                            if (context.english)
                              Text(phraseMeanings[i],
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: colors.onSurfaceVariant)),
                          ])),
                )),
                const SizedBox(width: 10),
                Icon(Icons.arrow_forward_rounded, color: colors.primary),
              ])),
        ),
      );
    });
  }
}
