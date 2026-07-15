import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repositories/meal_plan_repository.dart';
import '../repositories/provider_repository.dart';
import '../repositories/user_repository.dart';
import '../services/auth_service.dart';
import '../models/user_model.dart';
import '../models/provider_model.dart';
import '../models/meal_plan_model.dart';

// --- Services ---
final authServiceProvider = Provider<AuthService>((ref) => AuthService());

// --- Repositories ---
final userRepositoryProvider = Provider<UserRepository>((ref) => UserRepository());
final providerRepositoryProvider = Provider<ProviderRepository>((ref) => ProviderRepository());
final mealPlanRepositoryProvider = Provider<MealPlanRepository>((ref) => MealPlanRepository());

// --- Auth state stream (raw Firebase user) ---
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

// --- Current app user profile (Firestore document), reactive to auth state ---
final currentUserProvider = StreamProvider<UserModel?>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.when(
    data: (user) {
      if (user == null) return Stream.value(null);
      return ref.watch(userRepositoryProvider).watchUser(user.uid);
    },
    loading: () => Stream.value(null),
    error: (_, __) => Stream.value(null),
  );
});

// --- Provider discovery ---
final providersListProvider = StreamProvider<List<ProviderModel>>((ref) {
  return ref.watch(providerRepositoryProvider).watchProviders();
});

final mealPlansForProviderProvider = StreamProvider.family<List<MealPlanModel>, String>((ref, providerId) {
  return ref.watch(mealPlanRepositoryProvider).watchMealPlansForProvider(providerId);
});
