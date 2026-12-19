import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../core/location/location_access.dart';
import 'design.dart';

class LocationPrompt extends StatelessWidget {
  const LocationPrompt(
      {super.key, required this.issue, required this.retry, this.chooseCity});
  final LocationIssue issue;
  final VoidCallback retry;
  final VoidCallback? chooseCity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final prayers = chooseCity != null;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final (icon, title, message, button) = switch (issue) {
      LocationIssue.servicesOff => (
          Icons.location_disabled_rounded,
          context.tr('خدمات الموقع متوقفة', 'Location services are off'),
          ios
              ? context.tr(
                  'افتح الإعدادات، ثم الخصوصية والأمان، ثم خدمات الموقع. شغّلها وعد إلى التطبيق.',
                  'On iPhone, go to Settings › Privacy & Security › Location Services. Turn it on, then return here.')
              : context.tr('شغّل خدمات الموقع من إعدادات الهاتف.',
                  'Turn on Location Services in your phone settings.'),
          ios
              ? context.tr('إعادة التحقق', 'Check again')
              : context.tr('إعدادات الموقع', 'Location settings')
        ),
      LocationIssue.blocked => (
          Icons.location_off_outlined,
          context.tr('الوصول للموقع محظور', 'Location access is blocked'),
          context.tr('اختر «أثناء استخدام التطبيق» في أذونات الموقع.',
              'In app settings, allow location while using the app.'),
          context.tr('إعدادات التطبيق', 'App settings')
        ),
      LocationIssue.needsPermission => (
          Icons.near_me_outlined,
          prayers
              ? context.tr('مواقيت الصلاة في مدينتك', 'Local prayer times')
              : context.tr('تحديد اتجاه القبلة', 'Find the Qibla'),
          prayers
              ? context.tr(
                  'نستخدم موقعك لحساب المواقيت. يمكنك أيضًا اختيار مدينتك يدويًا.',
                  'Use your location to calculate prayer times or choose a city yourself.')
              : context.tr(
                  'لتحديد اتجاه الكعبة، اسمح بالوصول إلى موقعك أثناء استخدام التطبيق.',
                  'Allow location while using the app to point the compass toward the Kaaba.'),
          context.tr('استخدام موقعي', 'Use my location')
        ),
      LocationIssue.unavailable => (
          Icons.gps_not_fixed_rounded,
          context.tr('تعذّر تحديد موقعك', 'Location unavailable'),
          context.tr('اقترب من نافذة أو انتقل لمكان مفتوح ثم حاول مجددًا.',
              'Move near a window or outdoors and try again.'),
          context.tr('إعادة المحاولة', 'Try again')
        ),
    };
    Future<void> action() async {
      if (issue == LocationIssue.needsPermission ||
          issue == LocationIssue.unavailable ||
          (ios && issue == LocationIssue.servicesOff)) {
        retry();
        return;
      }
      try {
        if (await (issue == LocationIssue.servicesOff
            ? Geolocator.openLocationSettings()
            : Geolocator.openAppSettings())) {
          return;
        }
      } catch (_) {}
      if (context.mounted) {
        showNotice(
            context,
            context.tr('افتح الإعدادات من هاتفك ثم عد إلى التطبيق.',
                'Open settings on your phone, then return here.'),
            error: true);
      }
    }

    return Card(
        child: Padding(
            padding: const EdgeInsets.all(20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 28, color: colors.primary),
              const SizedBox(height: 14),
              Text(title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(message,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: colors.onSurfaceVariant, height: 1.65)),
              const SizedBox(height: 18),
              Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton(onPressed: action, child: Text(button)),
                    if (prayers)
                      TextButton(
                          onPressed: chooseCity,
                          child:
                              Text(context.tr('اختيار مدينة', 'Choose city'))),
                  ]),
            ])));
  }
}
