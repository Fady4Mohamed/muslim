import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../notification/data/repositories/notification_repo_impl.dart';
import 'package:muslim/app/shared/design.dart';
import '../journal.dart';
import 'labels.dart';
import 'reading_notice.dart';
import '../models/azkar_details_model.dart';

class AzkarDetailsCard extends StatefulWidget {
  const AzkarDetailsCard(
      {super.key,
      required this.id,
      required this.journal,
      required this.details});
  final int id;
  final Journal journal;
  final List<AzkarDetailsModel> details;
  @override
  State<AzkarDetailsCard> createState() => _AzkarDetailsCardState();
}

class _AzkarDetailsCardState extends State<AzkarDetailsCard> {
  String get key => 'reader.${widget.id}';
  late int index =
      widget.journal.progress(key).clamp(0, widget.details.length - 1);
  bool saving = false;

  void move(int delta) {
    if (saving || index + delta < 0 || index + delta >= widget.details.length) {
      return;
    }
    setState(() => index += delta);
    widget.journal.save(key, index);
  }

  Future<void> finish() async {
    if (saving) return;
    setState(() => saving = true);
    final journal = widget.journal;
    final id = widget.id;
    final daily = id == 1 || id == 2;
    final alerts = context.read<NotificationRepoImpl?>();
    final alreadyDone = journal.done(id);
    await journal.complete(id);
    if (daily) unawaited(alerts?.completedAzkar(id, journal.day));
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    showReadingNotice(context,
        id: id,
        days: journal.streak(id),
        increased: daily && !alreadyDone,
        both: journal.dailyCount == 2);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final entry = widget.details[index];
    final last = index == widget.details.length - 1;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final source = referenceLabel(context, entry.reference ?? '');
    final size = widget.details.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(children: [
        Row(children: [
          Text(
              context.tr('الذِّكر ${index + 1} من $size',
                  'Dhikr ${index + 1} of $size'),
              style: TextStyle(
                  fontWeight: FontWeight.w500, color: colors.primary)),
          const SizedBox(width: 16),
          Expanded(
              child: TweenAnimationBuilder<double>(
                  duration: duration,
                  tween: Tween(begin: 0, end: (index + 1) / size),
                  builder: (_, t, __) => LinearProgressIndicator(
                      value: t,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(8)))),
        ]),
        const SizedBox(height: 16),
        Expanded(
            child: LayoutBuilder(
                builder: (context, constraints) => ContentEntrance(
                      key: ValueKey(index),
                      distance: 6,
                      duration: duration,
                      child: SingleChildScrollView(
                        primary: false,
                        child: ConstrainedBox(
                          constraints:
                              BoxConstraints(minHeight: constraints.maxHeight),
                          child: Center(
                              child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Directionality(
                                      textDirection: TextDirection.rtl,
                                      child: SelectableText(
                                        entry.content!,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            fontFamily: 'AmiriQuran',
                                            fontSize: context.readingSize,
                                            height: 2.1,
                                            color: colors.onSurface),
                                      )),
                                  if (source.isNotEmpty) ...[
                                    const SizedBox(height: 26),
                                    DecoratedBox(
                                        decoration: BoxDecoration(
                                            color: colors.secondaryContainer,
                                            borderRadius:
                                                BorderRadius.circular(16)),
                                        child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 14, vertical: 7),
                                            child: Text(source,
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                    fontSize: 13,
                                                    height: 1.5,
                                                    color: colors
                                                        .onSecondaryContainer)))),
                                  ],
                                ]),
                          )),
                        ),
                      ),
                    ))),
        const SizedBox(height: 14),
        Row(children: [
          IconButton.outlined(
              tooltip: context.tr('السابق', 'Previous'),
              style: IconButton.styleFrom(minimumSize: const Size.square(52)),
              onPressed: index == 0 || saving ? null : () => move(-1),
              icon: const Icon(Icons.arrow_back_rounded)),
          const SizedBox(width: 12),
          Expanded(
              child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                  onPressed: saving
                      ? null
                      : last
                          ? finish
                          : () => move(1),
                  icon:
                      Icon(last ? Icons.done_all_rounded : Icons.done_rounded),
                  label: Text(last
                      ? context.tr('أتممت القراءة', 'Finish reading')
                      : context.tr('قرأت • التالي', 'Read • Next')))),
        ]),
      ]),
    );
  }
}
