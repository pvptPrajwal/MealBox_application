import 'package:firebase_auth/firebase_auth.dart';
import '../core/result.dart';

/// Wraps Firebase Phone Auth. Per the SAD:
/// - Anonymous login is disabled (not used anywhere in this app).
/// - Every user must verify their phone number before proceeding.
/// - Tokens/session handled entirely by Firebase Auth (no custom session storage).
class AuthService {
  final FirebaseAuth _auth;

  AuthService({FirebaseAuth? firebaseAuth}) : _auth = firebaseAuth ?? FirebaseAuth.instance;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Step 1: Send OTP to the given phone number (E.164 format, e.g. +919999999999).
  Future<Result<void>> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function() onAutoVerified,
    required void Function(AppFailure failure) onFailed,
  }) async {
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (credential) async {
          try {
            await _auth.signInWithCredential(credential);
            onAutoVerified();
          } on FirebaseAuthException catch (e) {
            onFailed(_mapAuthException(e));
          } catch (_) {
            onFailed(AppFailure.server());
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          onFailed(_mapAuthException(e));
        },
        codeSent: (String verificationId, int? resendToken) {
          onCodeSent(verificationId);
        },
        codeAutoRetrievalTimeout: (String verificationId) {},
      );
      return const Result.success(null);
    } catch (e) {
      return Result.failure(AppFailure.network());
    }
  }

  /// Step 2: Verify the OTP code entered by the user.
  Future<Result<User>> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;
      if (user == null) {
        return Result.failure(AppFailure.authentication('Verification failed. Try again.'));
      }
      return Result.success(user);
    } on FirebaseAuthException catch (e) {
      return Result.failure(_mapAuthException(e));
    } catch (e) {
      return Result.failure(AppFailure.server());
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  AppFailure _mapAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-verification-code':
        return AppFailure.validation('Incorrect OTP. Please try again.');
      case 'invalid-phone-number':
        return AppFailure.validation('Please enter a valid phone number.');
      case 'too-many-requests':
        return AppFailure.validation('Too many attempts. Please try again later.');
      case 'network-request-failed':
        return AppFailure.network();
      default:
        return AppFailure.server();
    }
  }
}
