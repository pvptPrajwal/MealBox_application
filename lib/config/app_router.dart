import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/otp_verification_screen.dart';
import '../features/auth/phone_login_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/home/home_screen.dart';
import '../features/provider/provider_detail_screen.dart';
import '../features/provider/provider_list_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);
  final authFlowStep = ref.watch(authControllerProvider).step;

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _RouterRefreshNotifier(ref),
    redirect: (context, state) {
      final isLoggedIn = authState.valueOrNull != null;
      final isLoading = authState.isLoading;
      final currentPath = state.matchedLocation;

      if (isLoading) return '/splash';

      if (!isLoggedIn) {
        // Not logged in: move between /login and /otp based on OTP flow step.
        final target = authFlowStep == AuthStep.enterOtp ? '/otp' : '/login';
        if (currentPath == target) return null;
        return target;
      }

      // Logged in: don't let them sit on splash/login/otp.
      if (currentPath == '/splash' || currentPath == '/login' || currentPath == '/otp') {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const PhoneLoginScreen()),
      GoRoute(path: '/otp', builder: (context, state) => const OtpVerificationScreen()),
      GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
      GoRoute(path: '/providers', builder: (context, state) => const ProviderListScreen()),
      GoRoute(
        path: '/providers/:id',
        builder: (context, state) => ProviderDetailScreen(providerId: state.pathParameters['id']!),
      ),
    ],
  );
});

/// Bridges Riverpod state changes into something go_router's `refreshListenable`
/// can listen to, so navigation reacts automatically to auth + OTP step changes.
class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen(authStateProvider, (_, __) => notifyListeners());
    ref.listen(authControllerProvider, (_, __) => notifyListeners());
  }
}
