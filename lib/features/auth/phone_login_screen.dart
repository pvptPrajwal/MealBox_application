import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../market/design.dart';
import 'auth_controller.dart';

class PhoneLoginScreen extends ConsumerStatefulWidget {
  const PhoneLoginScreen({super.key});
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
    ref.read(authControllerProvider.notifier).submitPhoneNumber('+91${phone.text}');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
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
              const Text('Welcome to MealBox', style: title),
              small,
              const Text('Sign in with your mobile number to find home-cooked meals.', style: note),
              const SizedBox(height: 24),
              TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10)
                  ],
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  decoration:
                      const InputDecoration(prefixText: '+91  ', labelText: 'Mobile number'),
                  validator: (s) => RegExp(r'^[6-9]\d{9}$').hasMatch(s ?? '')
                      ? null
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
                      child: Text(state.isLoading ? 'Sending…' : 'Send OTP'))),
              gap,
              const Text(
                  'Your phone number is sent to Google Firebase for verification and abuse prevention. SMS charges may apply.',
                  style: note),
            ]),
          )),
    ))));
  }
}
