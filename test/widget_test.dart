import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mealbox/main.dart';
import 'package:mealbox/repositories/demo_repository.dart';
import 'package:mealbox/repositories/market_repository.dart';

void main() {
  testWidgets('Find, save and order a weekly meal, then pause it', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final demo = DemoRepository();
    await tester.pumpWidget(ProviderScope(
        overrides: [marketProvider.overrideWithValue(demo)], child: const MealBoxApp(demo: true)));
    await tester.pumpAndSettle();
    expect(find.text('Homestyle Veg Thali'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'biryani');
    await tester.pumpAndSettle();
    expect(find.text('Chicken Dum Biryani'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save meal').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View meal  →'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '12 College Road, Example City');
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
        find.text('Place demo order'), find.byType(ListView), const Offset(0, -200));
    await tester.ensureVisible(find.text('Place demo order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Place demo order'));
    await tester.pumpAndSettle();
    expect(find.text('7 of 7 meals remaining'), findsOneWidget);
    await tester.tap(find.text('Pause plan'));
    await tester.pumpAndSettle();
    expect(find.text('Plan paused'), findsOneWidget);
  });
}
