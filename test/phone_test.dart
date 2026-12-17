import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mealbox/core/providers.dart';
import 'package:mealbox/core/result.dart';
import 'package:mealbox/features/auth/phone_login_screen.dart';
import 'package:mealbox/features/auth/phone_test_screen.dart';
import 'package:mealbox/services/auth_service.dart';

class _Customer extends Fake implements User {
  @override
  final String phoneNumber;
  _Customer(this.phoneNumber);
}

class _Auth extends Fake implements AuthService {
  final users = StreamController<User?>();
  String? requested;

  @override
  Stream<User?> get authStateChanges => users.stream;

  @override
  Future<Result<void>> sendOtp({
    required String phoneNumber,
    required void Function(String) onCodeSent,
    required void Function() onAutoVerified,
    required void Function(AppFailure) onFailed,
  }) async {
    requested = phoneNumber;
    onCodeSent('widget-test-session');
    return const Result.success(null);
  }

  @override
  Future<Result<User>> verifyOtp({required String verificationId, required String smsCode}) async {
    expect(verificationId, 'widget-test-session');
    final customer = _Customer(requested!);
    users.add(customer);
    return Result.success(customer);
  }

  @override
  Future<void> signOut() async => users.add(null);
}

void main() {
  Future<void> tap(WidgetTester tester, String button) async {
    await tester.ensureVisible(find.text(button));
    await tester.pumpAndSettle();
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
  }

  Future<_Auth> start(WidgetTester tester, Widget screen, {User? initial}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _Auth();
    await tester.pumpWidget(ProviderScope(
        overrides: [authServiceProvider.overrideWithValue(service)],
        child: MaterialApp(home: screen)));
    service.users.add(initial);
    await tester.pumpAndSettle();
    return service;
  }

  testWidgets('Debug phone test blocks ordinary numbers and signs out after verification', (tester) async {
    final service = await start(tester, const PhoneTestScreen());
    await tester.enterText(find.byType(TextFormField), '9999999999');
    await tap(tester, 'Start phone test');
    expect(service.requested, isNull);
    await tester.enterText(find.byType(TextFormField), '6505550128');
    await tap(tester, 'Start phone test');
    expect(service.requested, '+16505550128');
    expect(find.textContaining('configured in Firebase'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '000000');
    await tap(tester, 'Verify');
    expect(find.text('Firebase sign-in verified'), findsOneWidget);
    await tap(tester, 'Sign out');
    expect(find.text('Start phone test'), findsOneWidget);
  });

  testWidgets('A previous session does not count as a new test', (tester) async {
    await start(tester, const PhoneTestScreen(), initial: _Customer('+16505550128'));
    expect(find.text('Existing Firebase session'), findsOneWidget);
    expect(find.text('Firebase sign-in verified'), findsNothing);
    await tap(tester, 'Sign out');
    expect(find.text('Start phone test'), findsOneWidget);
  });

  testWidgets('The normal login still uses the India country code', (tester) async {
    final service = await start(tester, const PhoneLoginScreen());
    await tester.enterText(find.byType(TextFormField), '9999999999');
    await tap(tester, 'Send OTP');
    expect(service.requested, '+919999999999');
  });
}
