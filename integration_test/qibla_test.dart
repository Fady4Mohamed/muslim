import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:muslim/main.dart' as app;

// Use a fixed simulator location and allow location access before running.
// Default is Cairo. Override EXPECTED_BEARING for other locations.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('North-up Qibla from the simulator location', (tester) async {
    const bearing = int.fromEnvironment('EXPECTED_BEARING', defaultValue: 136);
    await app.main();
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.byIcon(Icons.explore_outlined));
    final result = find.text('$bearing°');
    for (var i = 0; i < 80 && result.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(result, findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data)
            .join(', '));
    expect(find.byIcon(Icons.my_location_outlined), findsOneWidget);
    final dial = tester.widget<AnimatedRotation>(find.byType(AnimatedRotation));
    expect(dial.turns * 360, closeTo(bearing, .5));
    debugPrint('North-up Qibla ${dial.turns * 360}°');
    for (final tab in [0, 1, 2, 3, 1, 0]) {
      await tester.tap(find.byKey(ValueKey('tab-$tab')));
      await tester.pump(const Duration(milliseconds: 25));
      await tester.tap(find.byKey(const ValueKey('tab-4')));
      await tester.pump(const Duration(milliseconds: 25));
      expect(result, findsOneWidget);
    }
    await tester.tap(find.byIcon(Icons.my_location_outlined));
    await tester.pump(const Duration(seconds: 1));
    expect(result, findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((w) => w.data)
            .join(', '));
  });
}
