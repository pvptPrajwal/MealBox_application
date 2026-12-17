import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../market/design.dart';
import 'auth_controller.dart';
import 'otp_verification_screen.dart';
import 'phone_login_screen.dart';
import 'splash_screen.dart';

/// Auth-only debug path. Never opens a profile, Firestore or checkout.
class PhoneTestScreen extends ConsumerWidget {
  const PhoneTestScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authStateProvider);
    final state = ref.watch(authControllerProvider);
    if (session.isLoading) return const SplashScreen();
    if (session.hasError) {
      return const Scaffold(body: Center(child: Text('Unable to read the Firebase session.')));
    }
    final user = session.valueOrNull;
    if (user == null) {
      if (state.step == AuthStep.enterPhone) return const PhoneLoginScreen(testNumber: true);
      if (state.step == AuthStep.done) return const SplashScreen();
      return const OtpVerificationScreen(testNumber: true);
    }
    // A cached session must never count as a successful new test.
    final verified = state.step == AuthStep.done &&
        state.phoneNumber.isNotEmpty &&
        user.phoneNumber == state.phoneNumber;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(verified ? Icons.verified_user : Icons.account_circle, size: 52, color: green),
              gap,
              Text(verified ? 'Firebase sign-in verified' : 'Existing Firebase session', style: title),
              small,
              Text(
                  verified
                      ? 'The test number signed in. No SMS or payment was required.'
                      : 'Sign out before starting a fresh test.',
                  textAlign: TextAlign.center,
                  style: note),
              gap,
              FilledButton(
                  onPressed: () async {
                    try {
                      await ref.read(authServiceProvider).signOut();
                      if (context.mounted) ref.read(authControllerProvider.notifier).resetToPhoneEntry();
                    } catch (_) {
                      if (context.mounted) message(context, 'Sign-out failed. Please try again.');
                    }
                  },
                  child: const Text('Sign out')),
            ]),
          ),
        ),
      ),
    );
  }
}
