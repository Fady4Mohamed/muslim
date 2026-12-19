import 'package:flutter/material.dart';
import 'package:muslim/app/shared/design.dart';
import '../journal.dart';
import 'labels.dart';
import 'azkar_details_card.dart';

class AzkarPage extends StatelessWidget {
  const AzkarPage({super.key, required this.id, required this.title});
  final int id;
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: PageHeader(title: sectionTitle(context, id, title)),
        body: SafeArea(
            child: Today(
                builder: (journal) => FutureBuilder(
                      future: Library.entries,
                      builder: (context, result) {
                        if (result.hasError) {
                          return Center(
                              child: Text(context.tr('تعذّر تحميل الأذكار',
                                  'Couldn’t load adhkar')));
                        }
                        if (!result.hasData) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        final details = result.requireData
                            .where((entry) => entry.sectionId == id)
                            .toList();
                        if (details.isEmpty) {
                          return Center(
                              child: Text(context.tr(
                                  'لا توجد أذكار', 'No adhkar available')));
                        }
                        return AzkarDetailsCard(
                            journal: journal, id: id, details: details);
                      },
                    ))),
      );
}
