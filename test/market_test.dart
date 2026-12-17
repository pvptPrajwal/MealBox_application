import 'package:flutter_test/flutter_test.dart';
import 'package:mealbox/repositories/demo_repository.dart';
import 'package:mealbox/repositories/market_repository.dart';

void main() {
  test('Demo role changes, one-time delivery and review update the right listing', () async {
    final demo = DemoRepository();
    final kitchens = await demo.watch(Feed.kitchens).first;
    final menu = joinMenu(kitchens, await demo.watch(Feed.meals).first);
    final meal = menu.singleWhere((d) => d.matches('dum', 'One-time'));
    expect(meal.matches('dum', 'Veg'), isFalse);
    expect(meal.count, 1);
    await demo.checkout(meal, '12 Fictional Street', 'order');
    await demo.checkout(meal, '12 Fictional Street', 'order');
    expect(await demo.watch(Feed.orders).first, hasLength(1));
    for (final stage in ['accepted', 'preparing', 'outForDelivery', 'delivered']) {
      await demo.orderAction('order', stage);
    }
    expect((await demo.watch(Feed.orders).first).single.number('remainingMeals'), 0);
    await demo.orderAction('order', 'review', {'stars': 5, 'comment': 'Good'});
    final updated = (await demo.watch(Feed.kitchens).first)
        .singleWhere((k) => k.id == meal.kitchen.providerId);
    expect(updated.number('totalReviews'), meal.kitchen.totalReviews + 1);
    final notice = (await demo.watch(Feed.notices).first).first;
    await demo.readNotice(notice.id);
    expect((await demo.watch(Feed.notices).first).first.flag('isRead'), isTrue);
  });

  test('Approved demo kitchen can publish and hide a plan', () async {
    final demo = DemoRepository();
    await demo.manage({'action': 'apply', 'businessName': 'Test', 'address': 'Test area'});
    expect(await demo.watch(Feed.applications).first, hasLength(1));
    await demo.manage({'action': 'approve', 'uid': 'visitor'});
    expect(await demo.watch(Feed.applications).first, isEmpty);
    await demo.manage({'action': 'publish', 'title': 'Special meal', 'description': 'Rice',
      'duration': 'monthly', 'mealType': 'veg', 'price': 2500, 'image': 0});
    final menu = joinMenu(await demo.watch(Feed.kitchens).first, await demo.watch(Feed.meals).first);
    final meal = menu.singleWhere((d) => d.matches('special', 'Monthly'));
    expect(meal.kitchen.businessName, 'Test');
    await demo.manage({'action': 'availability', 'mealPlanId': meal.id, 'available': false});
    expect((await demo.watch(Feed.meals).first).any((p) => p.id == meal.id), isFalse);
  });
}
