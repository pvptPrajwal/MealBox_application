import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/result.dart';

enum AuthStep { enterPhone, enterOtp, verifying, done }

class AuthState {
  final AuthStep step;
  final String phoneNumber;
  final String? verificationId;
  final AppFailure? error;
  final bool isLoading;

  const AuthState({
    this.step = AuthStep.enterPhone,
    this.phoneNumber = '',
    this.verificationId,
    this.error,
    this.isLoading = false,
  });

  AuthState copyWith({
    AuthStep? step,
    String? phoneNumber,
    String? verificationId,
    AppFailure? error,
    bool? isLoading,
    bool clearError = false,
  }) {
    return AuthState(
      step: step ?? this.step,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      verificationId: verificationId ?? this.verificationId,
      error: clearError ? null : (error ?? this.error),
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class AuthController extends StateNotifier<AuthState> {
  final Ref ref;

  AuthController(this.ref) : super(const AuthState());

  Future<void> submitPhoneNumber(String phoneNumber) async {
    state = state.copyWith(isLoading: true, clearError: true, phoneNumber: phoneNumber);

    final authService = ref.read(authServiceProvider);
    await authService.sendOtp(
      phoneNumber: phoneNumber,
      onCodeSent: (verificationId) {
        state = state.copyWith(
          step: AuthStep.enterOtp,
          verificationId: verificationId,
          isLoading: false,
        );
      },
      onAutoVerified: (_) {
        // Android auto-retrieval; the OTP screen will move forward once
        // signInWithCredential resolves via authStateChanges.
      },
      onFailed: (failure) {
        state = state.copyWith(isLoading: false, error: failure);
      },
    );
  }

  Future<void> submitOtp(String smsCode) async {
    if (state.verificationId == null) return;
    state = state.copyWith(isLoading: true, clearError: true, step: AuthStep.verifying);

    final authService = ref.read(authServiceProvider);
    final result = await authService.verifyOtp(
      verificationId: state.verificationId!,
      smsCode: smsCode,
    );

    await result.when(
      success: (user) async {
        // Ensure a Firestore profile exists for this user.
        await ref.read(userRepositoryProvider).createUserIfNotExists(
              uid: user.uid,
              phone: user.phoneNumber ?? state.phoneNumber,
            );
        state = state.copyWith(step: AuthStep.done, isLoading: false);
      },
      failure: (failure) async {
        state = state.copyWith(step: AuthStep.enterOtp, isLoading: false, error: failure);
      },
    );
  }

  void resetToPhoneEntry() {
    state = const AuthState();
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>((ref) {
  return AuthController(ref);
});
