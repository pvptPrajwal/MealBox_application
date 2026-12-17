import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/meal_plan_model.dart';
import '../models/provider_model.dart';

typedef Json = Map<String, dynamic>;

enum Feed {
  kitchens,
  meals,
  saved,
  orders,
  notices,
  applications,
  kitchenOrders,
  kitchenMeals,
  application
}

class Entry {
  final String id;
  final Json data;
  const Entry(this.id, this.data);
  String str(String key) => data[key]?.toString() ?? '';
  bool flag(String key) => data[key] == true;
  int number(String key) => (data[key] as num?)?.toInt() ?? 0;
}

class Session {
  final String uid, role, kitchen, name, address;
  const Session(this.uid, this.role, this.kitchen, this.name, this.address);
  bool get admin => role == 'admin' || role == 'superAdmin';
  bool get provider => role == 'provider' && kitchen.isNotEmpty;
}

class Dish {
  final MealPlanModel plan;
  final ProviderModel kitchen;
  const Dish(this.plan, this.kitchen);
  String get id => plan.mealPlanId;
  int get count => mealsIn(plan.duration);
  String get image => mealImage(plan.image);
  bool matches(String query, String type) {
    final content = [plan.title, plan.description, kitchen.address, kitchen.businessName]
        .join(' ')
        .toLowerCase();
    if (!content.contains(query.trim().toLowerCase())) return false;
    return switch (type) {
      'Veg' => ['veg', 'jain'].contains(plan.mealType),
      'Non-veg' => plan.mealType == 'non_veg',
      'Weekly' => plan.duration == 'weekly',
      'Monthly' => plan.duration == 'monthly',
      'One-time' => plan.duration == 'daily',
      _ => true,
    };
  }
}

String mealImage(int n) => 'assets/images/${n.clamp(0, 5)}.webp';
int mealsIn(String duration) => switch (duration) { 'weekly' => 7, 'monthly' => 30, _ => 1 };
String period(String d) =>
    switch (d) { 'weekly' => '7 days', 'monthly' => '30 days', _ => '1 meal' };
String money(num value) => '₹${value.toStringAsFixed(0)}';

abstract class MarketRepository {
  Session get session;
  bool get demo;
  Stream<List<Entry>> watch(Feed feed);
  Future<void> save(String id, bool selected);
  Future<void> readNotice(String id);
  Future<void> checkout(Dish dish, String address, String requestId);
  Future<void> orderAction(String order, String action, [Json extra = const {}]);
  Future<void> manage(Json data);
  Future<void> signOut();
}

final marketProvider = Provider<MarketRepository>((_) => throw StateError('Missing session'));
final feedProvider = StreamProvider.autoDispose.family<List<Entry>, Feed>((ref, feed) {
  return ref.watch(marketProvider).watch(feed);
}, dependencies: [marketProvider]);

List<Dish> joinMenu(List<Entry> kitchens, List<Entry> plans) {
  final byId = {for (final k in kitchens) k.id: ProviderModel.fromMap(k.data, k.id)};
  return plans
      .map((e) => MealPlanModel.fromMap(e.data, e.id))
      .where((p) => p.available && p.deliveryIncluded && byId[p.providerId]?.status == 'verified')
      .map((p) => Dish(p, byId[p.providerId]!))
      .toList();
}
