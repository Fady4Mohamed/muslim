import 'package:flutter/material.dart';
import 'package:muslim/app/shared/design.dart';
import '../journal.dart';
import 'azkar_name_button.dart';
import 'adhkar_reminders.dart';
import 'reading_progress.dart';
import 'tasbih_view.dart';

class AzkarView extends StatefulWidget {
  const AzkarView({super.key});
  @override
  State<AzkarView> createState() => _AzkarViewState();
}

class _AzkarViewState extends State<AzkarView> {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: PageHeader(
          title: context.tr('الأذكار', 'Adhkar'),
          actions: const [AdhkarRemindersButton()]),
      body: SafeArea(
          bottom: false,
          top: false,
          child: Today(
              showStreaks: true,
              builder: (journal) => FutureBuilder(
                    future: Library.names,
                    builder: (context, result) {
                      if (result.hasError) {
                        return Center(
                            child: Text(context.tr('تعذّر تحميل الأذكار',
                                'Couldn’t load adhkar')));
                      }
                      if (!result.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final models = result.requireData;
                      return ListView(
                        padding: EdgeInsets.fromLTRB(20, 8, 20,
                            MediaQuery.paddingOf(context).bottom + 24),
                        children: [
                          Material(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(22),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) => const TasbihView())),
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Row(children: [
                                  Icon(Icons.filter_vintage_outlined,
                                      size: 36, color: colors.onPrimary),
                                  const SizedBox(width: 14),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(context.tr('السُّبحة', 'Tasbih'),
                                            style: TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w600,
                                                color: colors.onPrimary)),
                                        const SizedBox(height: 4),
                                        Text(
                                            context.tr(
                                                'مع كل تسبيحة تتفتّح زهرتك',
                                                'Grow a flower as you count'),
                                            style: TextStyle(
                                                fontSize: 13,
                                                color: colors.onPrimary,
                                                height: 1.5)),
                                      ])),
                                  const SizedBox(width: 8),
                                  Icon(Icons.arrow_forward_rounded,
                                      color: colors.onPrimary),
                                ]),
                              ),
                            ),
                          ),
                          for (final model in models) ...[
                            if (model.id == 1 || model.id == 3)
                              Padding(
                                  padding:
                                      const EdgeInsets.only(top: 24, bottom: 8),
                                  child: model.id == 1
                                      ? DailyPracticeHeader(journal)
                                      : Text(
                                          context.tr('أذكار المناسبات',
                                              'Throughout the day'),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                  fontWeight:
                                                      FontWeight.w600))),
                            if (model.id! > 3)
                              Divider(
                                  height: 1,
                                  indent: 58,
                                  color: colors.outlineVariant),
                            AzkarNameButton(
                                model: model,
                                journal: journal,
                                onReturn: () {
                                  if (mounted) setState(() {});
                                }),
                          ],
                        ],
                      );
                    },
                  ))),
    );
  }
}
