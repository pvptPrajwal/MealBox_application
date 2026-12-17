import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/result.dart';
import '../../models/user_model.dart';
import '../../repositories/market_repository.dart';
import '../../repositories/firebase_market_repository.dart';
import '../market/market.dart';

final _session = FutureProvider.autoDispose<FirebaseMarketRepository>((ref) async {
  final user = ref.watch(authStateProvider).requireValue!;
  final profiles = ref.watch(userRepositoryProvider);
  final init = await profiles.createUserIfNotExists(uid: user.uid, phone: user.phoneNumber ?? '');
  if (init is Failure<void>) throw StateError('Profile unavailable');
  final profile = await profiles.getUser(user.uid);
  if (profile is! Success<UserModel?> || profile.data?.status != 'active')
    throw StateError('Account unavailable');
  final claims = (await user.getIdTokenResult(true)).claims;
  return FirebaseMarketRepository(Session(user.uid, claims?['role'] ?? 'customer',
      claims?['providerId'] ?? '', profile.data!.name, profile.data!.address));
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(_session).when(
          data: (market) => ProviderScope(
              key: ValueKey(market.session.uid),
              overrides: [marketProvider.overrideWithValue(market)],
              child: const MarketScreen()),
          loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, __) => Scaffold(
              body: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Your account is unavailable.'),
            TextButton(onPressed: () => ref.invalidate(_session), child: const Text('Retry')),
            TextButton(
                onPressed: () => ref.read(authServiceProvider).signOut(),
                child: const Text('Sign out')),
          ]))),
        );
  }
}
