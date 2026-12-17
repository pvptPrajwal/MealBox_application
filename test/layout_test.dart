import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mealbox/main.dart';
import 'package:mealbox/repositories/demo_repository.dart';
import 'package:mealbox/repositories/market_repository.dart';

void main() {
  testWidgets('Explore renders on narrow mobile and tablet displays', (tester) async {
    await tester.runAsync(() async {
      final font = FontLoader('DM Sans')
        ..addFont(rootBundle.load('assets/fonts/DMSans_400Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/DMSans_700Bold.ttf'));
      await font.load();
      final sdk = Platform.environment['FLUTTER_ROOT'];
      final icons = File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      if (sdk != null && icons.existsSync()) {
        final material = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
        await material.load();
      }
    });
    if (Platform.environment['MEALBOX_PREVIEW'] == '1') {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('Loading preview'))));
      await tester.runAsync(() async {
        final context = tester.element(find.text('Loading preview'));
        await Future.wait([
          for (final name in ['thali', '0', '1', '2', '3', '4', '5'])
            precacheImage(AssetImage('assets/images/$name.webp'), context),
        ]).timeout(const Duration(seconds: 15));
      });
    }
    final boundaryKey = GlobalKey();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(320, 680);
    await tester.pumpWidget(RepaintBoundary(key: boundaryKey, child: ProviderScope(
      overrides: [marketProvider.overrideWithValue(DemoRepository())],
      child: const MealBoxApp(demo: true),
    )));
    await tester.pumpAndSettle();
    for (final width in [320, 390, 1024]) {
      tester.view.physicalSize = Size(width.toDouble(), 860);
      await tester.pumpAndSettle();
      expect(find.text('Homestyle Veg Thali'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (Platform.environment['MEALBOX_PREVIEW'] == '1') {
        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory('build/previews').create(recursive: true);
          await File('build/previews/explore-$width.png').writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    }
  });
}
