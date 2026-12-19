import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geocoding/geocoding.dart';
import '../../../../shared/design.dart';
import '../manger/prayer_details_cubit/prayer_details_cubit.dart';

Future<void> chooseCity(BuildContext context) async {
  final cubit = context.read<PrayerDetailsCubit>();
  final result = await showModalBottomSheet<PrayerCity>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => _CitySheet(current: cubit.manual),
  );
  if (result != null && context.mounted) {
    if (result.name.isEmpty) {
      await cubit.fetchPrayerDetails(useDevice: true);
    } else {
      await cubit.fetchPrayerDetails(city: result);
    }
  }
}

class _CitySheet extends StatefulWidget {
  const _CitySheet({this.current});
  final PrayerCity? current;
  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  final controller = TextEditingController();
  PrayerCity? found;
  bool loading = false, failed = false;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> search() async {
    final query = controller.text.trim();
    if (loading || query.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      loading = true;
      found = null;
      failed = false;
    });
    try {
      final result = (await locationFromAddress(query)
              .timeout(const Duration(seconds: 10)))
          .first;
      final lat = result.latitude, lng = result.longitude;
      final name = await placeName(lat, lng);
      if (mounted) found = (name: name ?? query, lat: lat, lng: lng);
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
          top: false,
          child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                        child: Text(
                            context.tr('مدينة الصلاة', 'Prayer location'),
                            style: theme.textTheme.titleLarge)),
                    IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                        tooltip: MaterialLocalizations.of(context)
                            .closeButtonTooltip),
                  ]),
                  const SizedBox(height: 16),
                  TextField(
                      controller: controller,
                      enabled: !loading,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => search(),
                      onChanged: (_) {
                        if (found != null || failed) {
                          setState(() {
                            found = null;
                            failed = false;
                          });
                        }
                      },
                      decoration: InputDecoration(
                        labelText:
                            context.tr('المدينة والدولة', 'City and country'),
                        hintText:
                            context.tr('مثل القاهرة، مصر', 'Cairo, Egypt'),
                        suffixIcon: IconButton(
                            onPressed: loading ? null : search,
                            tooltip: context.tr('بحث', 'Search'),
                            icon: const Icon(Icons.search_rounded)),
                      )),
                  const SizedBox(height: 12),
                  if (loading) const LinearProgressIndicator(),
                  if (failed)
                    Text(
                        context.tr(
                            'لم نجد المدينة. تحقق من الاسم والاتصال بالإنترنت.',
                            'City not found. Check the spelling and your connection.'),
                        style: TextStyle(color: theme.colorScheme.error)),
                  if (found != null) ...[
                    ListTile(
                        leading: const Icon(Icons.location_city_outlined),
                        title: Text(found!.name),
                        subtitle: Text(context.tr(
                            'ستُحسب المواقيت بتوقيت هذه المدينة',
                            'Prayer times will use this city’s time zone.'))),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, found),
                        child: Text(
                            context.tr('اعتماد المدينة', 'Use this city'))),
                  ],
                  if (widget.current != null) ...[
                    ListTile(
                        leading: const Icon(Icons.check_rounded),
                        title: Text(widget.current!.name),
                        onTap: () => Navigator.pop(context, widget.current)),
                    TextButton.icon(
                        onPressed: () => Navigator.pop(
                            context, (name: '', lat: 0.0, lng: 0.0)),
                        icon: const Icon(Icons.my_location_rounded),
                        label: Text(
                            context.tr('استخدام موقعي', 'Use my location'))),
                  ],
                ],
              ))),
    );
  }
}
