part of 'design.dart';

void openSettings(BuildContext context) {
  showModalBottomSheet<void>(
    // Avoid capturing the launching app bar's local icon and text themes.
    context: Navigator.of(context).overlay!.context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => const SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: _Settings(),
        )),
  );
}

class _Settings extends StatelessWidget {
  const _Settings();
  @override
  Widget build(BuildContext context) {
    final prefs = PreferencesScope.maybeOf(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(text, style: theme.textTheme.titleMedium));
    Widget sizeControl(double value, double min, double max, int divisions,
        ValueChanged<double> change, String units) {
      return Row(textDirection: TextDirection.ltr, children: [
        const Icon(Icons.text_decrease_rounded, size: 20),
        Expanded(
            child: Directionality(
                textDirection: TextDirection.ltr,
                child: Slider(
                  value: value,
                  min: min,
                  max: max,
                  divisions: divisions,
                  label: units,
                  onChanged: change,
                  semanticFormatterCallback: (_) => units,
                ))),
        const Icon(Icons.text_increase_rounded, size: 24),
      ]);
    }

    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Expanded(
                child: Text(context.tr('الإعدادات', 'Settings'),
                    style: theme.textTheme.titleLarge)),
            IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded)),
          ]),
          heading(context.tr('اللغة', 'Language')),
          Directionality(
              textDirection: TextDirection.ltr,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'en', label: Text('English')),
                  ButtonSegment(value: 'ar', label: Text('العربية')),
                ],
                selected: {prefs.language},
                onSelectionChanged: (v) => prefs.setLanguage(v.single),
              )),
          heading(context.tr('المظهر', 'Appearance')),
          Row(children: [
            for (final mode in ThemeMode.values)
              Expanded(
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Material(
                        color: prefs.mode == mode
                            ? colors.primaryContainer
                            : colors.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                                color: prefs.mode == mode
                                    ? colors.primary
                                    : colors.outlineVariant)),
                        clipBehavior: Clip.antiAlias,
                        child: Semantics(
                            selected: prefs.mode == mode,
                            button: true,
                            child: InkWell(
                                onTap: () => prefs.setTheme(mode),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 14, horizontal: 4),
                                  child: Column(children: [
                                    Icon(
                                        [
                                          Icons.brightness_auto_outlined,
                                          Icons.light_mode_outlined,
                                          Icons.dark_mode_outlined
                                        ][mode.index],
                                        size: 22,
                                        color: prefs.mode == mode
                                            ? colors.primary
                                            : colors.onSurfaceVariant),
                                    const SizedBox(height: 8),
                                    Text(
                                        [
                                          context.tr('النظام', 'System'),
                                          context.tr('فاتح', 'Light'),
                                          context.tr('داكن', 'Dark')
                                        ][mode.index],
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.labelMedium),
                                  ]),
                                ))),
                      ))),
          ]),
          heading(context.tr('حجم نص التطبيق', 'App text size')),
          sizeControl(prefs.textScale, .9, 1.2, 3, prefs.setTextScale,
              '${(100 * prefs.textScale).round()}%'),
          SwitchListTile.adaptive(
              activeTrackColor: colors.primary,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              title:
                  Text(context.tr('قراءة متصلة', 'Continuous Quran reading')),
              subtitle: Text(context.tr(
                  'تظهر الآيات متتابعة عند إخفاء الترجمة. اضغط على رقم الآية لحفظها.',
                  'With translation hidden, verses flow together. Tap a verse number to bookmark it.')),
              value: prefs.continuous,
              onChanged: prefs.setContinuous),
          heading(context.tr('خط القرآن والأذكار', 'Quran and adhkar text')),
          Card(
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(children: [
                    Text('وَقُل رَّبِّ زِدْنِي عِلْمًا',
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                            fontFamily: 'ScheherazadeNew',
                            fontSize: prefs.readingSize,
                            height: 2)),
                    sizeControl(prefs.readingSize, 20, 36, 8,
                        prefs.setReadingSize, '${prefs.readingSize.round()}'),
                  ]))),
          const SizedBox(height: 16),
          TextButton(
              onPressed: () {
                prefs.setReadingSize(26);
                prefs.setTextScale(1);
              },
              child: Text(
                  context.tr('استعادة حجم الخط الأصلي', 'Reset text size'))),
        ]);
  }
}
