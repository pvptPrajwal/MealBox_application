import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'config/app_router.dart';
import 'features/auth/phone_test_screen.dart';
import 'features/market/design.dart';
import 'features/market/market.dart';
import 'repositories/demo_repository.dart';
import 'repositories/market_repository.dart';

const mode = String.fromEnvironment('MEALBOX_MODE', defaultValue: 'demo');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (mode == 'demo') {
    final demo = DemoRepository();
    runApp(ProviderScope(
        overrides: [marketProvider.overrideWithValue(demo)], child: const MealBoxApp(demo: true)));
    return;
  }
  try {
    const phoneTest = mode == 'phoneTest' && kDebugMode;
    if (mode != 'live' && !phoneTest) throw StateError('Unknown mode');
    // Native Android/iOS configuration is provisioned outside source control.
    await Firebase.initializeApp();
    await FirebaseAppCheck.instance.activate(
      androidProvider: AndroidProvider.playIntegrity,
      appleProvider: AppleProvider.appAttestWithDeviceCheckFallback,
    );
    if (phoneTest) {
      runApp(ProviderScope(
          child: MaterialApp(
              title: 'MealBox • Phone test',
              theme: mealTheme,
              debugShowCheckedModeBanner: false,
              home: const PhoneTestScreen())));
      return;
    }
    FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
    runApp(const ProviderScope(child: MealBoxApp()));
  } catch (_) {
    runApp(const MaterialApp(
        home: Scaffold(
            body: Center(
                child: Padding(
      padding: EdgeInsets.all(28),
      child: Text('MealBox could not start. Check the Firebase configuration and try again.'),
    )))));
  }
}

class MealBoxApp extends ConsumerWidget {
  final bool demo;
  const MealBoxApp({super.key, this.demo = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (demo) {
      return MaterialApp(
          title: 'MealBox • Demo',
          theme: mealTheme,
          debugShowCheckedModeBanner: false,
          home: const MarketScreen());
    }
    return MaterialApp.router(
        title: 'MealBox',
        theme: mealTheme,
        debugShowCheckedModeBanner: false,
        routerConfig: ref.watch(routerProvider));
  }
}
