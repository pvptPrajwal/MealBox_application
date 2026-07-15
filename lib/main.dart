import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'config/app_router.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (kDebugMode) {
    // DEV ONLY: connects to local Firebase emulators instead of real
    // Firebase, so phone sign-in works instantly without SMS/reCAPTCHA.
    // Both Auth AND Firestore must point at the emulator together - a
    // real Firestore project will reject emulator-issued auth tokens.
    // Requires `firebase emulators:start` running alongside `flutter run`.
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8090);
  }

  // TODO: enable Firebase App Check before production (see SAD section 5):
  // await FirebaseAppCheck.instance.activate(
  //   androidProvider: AndroidProvider.playIntegrity,
  //   appleProvider: AppleProvider.appAttest,
  // );

  runApp(const ProviderScope(child: MealBoxApp()));
}

class MealBoxApp extends ConsumerWidget {
  const MealBoxApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'MealBox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFFF6B35), // placeholder brand color
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
