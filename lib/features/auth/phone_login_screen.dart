import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../market/design.dart';
import 'auth_controller.dart';

class PhoneLoginScreen extends ConsumerStatefulWidget {
  final bool testNumber;
  const PhoneLoginScreen({super.key, this.testNumber = false});
  @override
  ConsumerState<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends ConsumerState<PhoneLoginScreen> {
  final form = GlobalKey<FormState>();
  final phone = TextEditingController();
  @override
  void dispose() {
    phone.dispose();
    super.dispose();
  }

  void submit() {
    if (!form.currentState!.validate() || ref.read(authControllerProvider).isLoading) return;
    final prefix = widget.testNumber ? '+1' : '+91';
    ref.read(authControllerProvider.notifier).submitPhoneNumber('$prefix${phone.text}');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final testing = widget.testNumber;
    final pattern = testing ? RegExp(r'^[2-9]\d{2}55501\d{2}$') : RegExp(r'^[6-9]\d{9}$');
    return Scaffold(
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(
                  child: Image.asset('assets/images/thali.webp',
                      height: 195, excludeFromSemantics: true)),
              const SizedBox(height: 30),
              Text(testing ? 'Firebase phone test' : 'Welcome to MealBox', style: title),
              small,
              Text(
                  testing
                      ? 'Use the fictional number you registered in Firebase. Keep the six-digit test code private.'
                      : 'Sign in with your mobile number to find home-cooked meals.',
                  style: note),
              const SizedBox(height: 24),
              TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10)
                  ],
                  autofillHints: testing ? null : const [AutofillHints.telephoneNumberNational],
                  decoration: InputDecoration(
                      prefixText: testing ? '+1  ' : '+91  ',
                      labelText: testing ? 'Fictional number' : 'Mobile number'),
                  validator: (s) => pattern.hasMatch(s ?? '')
                      ? null
                      : testing
                          ? 'Use a US test number ending in 555-0100 to 555-0199'
                          : 'Enter a valid 10-digit Indian mobile number',
                  onFieldSubmitted: (_) => submit()),
              if (state.error != null) ...[
                small,
                Text(state.error!.message, style: const TextStyle(color: orange))
              ],
              gap,
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: state.isLoading ? null : submit,
                      child: Text(state.isLoading
                          ? 'Please wait…'
                          : testing
                              ? 'Start phone test'
                              : 'Send OTP'))),
              gap,
              Text(
                  testing
                      ? 'This connects to Firebase Authentication. Configured test numbers receive no SMS. Orders and payments are disabled.'
                      : 'Your phone number is sent to Google Firebase for verification and abuse prevention. SMS charges may apply.',
                  style: note),
            ]),
          )),
    ))));
  }
}
