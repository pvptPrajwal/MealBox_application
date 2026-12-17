import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/otp_verification_screen.dart';
import '../features/auth/phone_login_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/home/home_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, next) {
    if (next.hasValue && next.valueOrNull == null) {
      ref.read(authControllerProvider.notifier).resetToPhoneEntry();
    }
    refresh.value++;
  });
  ref.listen(authControllerProvider.select((s) => s.step), (_, __) => refresh.value++);
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final step = ref.read(authControllerProvider).step;
      final otp = step == AuthStep.enterOtp || step == AuthStep.verifying;
      final target = auth.isLoading
          ? '/splash'
          : auth.valueOrNull != null
              ? '/home'
              : otp
                  ? '/otp'
                  : '/login';
      return state.matchedLocation == target ? null : target;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, __) => const PhoneLoginScreen()),
      GoRoute(path: '/otp', builder: (_, __) => const OtpVerificationScreen()),
      GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  ref.onDispose(refresh.dispose);
  return router;
});
