import 'dart:async';
import 'market_repository.dart';

/// Ephemeral, isolated preview. This repository never creates a Firebase client.
class DemoRepository implements MarketRepository {
  @override
  bool get demo => true;
  @override
  Session get session => const Session('visitor', 'customer', '', 'Guest', '');
  final _changes = StreamController<void>.broadcast();
  final _kitchens = [
    for (final k in [
      ('a', 'Aai’s Kitchen', 'Osmanpura', 4.9, 82),
      ('b', 'Dum & Spice', 'CIDCO', 4.8, 46),
      ('c', 'Green Bowl', 'Garkheda', 4.7, 31),
      ('d', 'Udupi House', 'Kranti Chowk', 4.8, 58),
    ])
      Entry(k.$1, {
        'businessName': k.$2,
        'address': k.$3,
        'rating': k.$4,
        'totalReviews': k.$5,
        'status': 'verified'
      }),
  ];
  final _plans = [
    for (final p in [
      (
        'a',
        0,
        'Homestyle Veg Thali',
        'Paneer curry, seasonal sabzi, dal, two rotis, rice and salad.',
        'veg',
        'weekly',
        630
      ),
      (
        'b',
        1,
        'Chicken Dum Biryani',
        'Slow-cooked chicken, fragrant basmati rice and onion raita.',
        'non_veg',
        'daily',
        169
      ),
      (
        'c',
        2,
        'Paneer Power Bowl',
        'Grilled paneer, chickpeas, quinoa, corn and crunchy vegetables.',
        'veg',
        'monthly',
        3300
      ),
      (
        'd',
        3,
        'Dosa & Idli Box',
        'Masala dosa, two idlis, coconut chutney and sambar.',
        'veg',
        'daily',
        95
      ),
      (
        'a',
        4,
        'Pithla Bhakri',
        'Jowar bhakri, fresh pithla, chilli chutney and onions.',
        'veg',
        'monthly',
        2400
      ),
      (
        'b',
        5,
        'Chicken Curry Box',
        'Chicken masala, tandoori roti and steamed rice.',
        'non_veg',
        'weekly',
        1050
      ),
    ])
      Entry('p${p.$2}', {
        'providerId': p.$1,
        'image': p.$2,
        'title': p.$3,
        'description': p.$4,
        'mealType': p.$5,
        'duration': p.$6,
        'price': p.$7,
        'available': true,
        'deliveryIncluded': true
      }),
  ];
  final _saved = <String>{};
  final _orders = <Entry>[];
  final _notices = <Entry>[];
  final _requests = <Entry>[];

  List<Entry> _list(Feed feed) => switch (feed) {
        Feed.kitchens => _kitchens,
        Feed.meals => _plans.where((p) => p.flag('available')).toList(),
        Feed.kitchenMeals => _plans,
        Feed.saved => [for (final id in _saved) Entry(id, {})],
        Feed.orders || Feed.kitchenOrders => _orders,
        Feed.notices => _notices,
        Feed.applications => _requests.where((r) => r.str('status') == 'pending').toList(),
        Feed.application => _requests,
      };

  @override
  Stream<List<Entry>> watch(Feed feed) async* {
    yield List.of(_list(feed));
    await for (final _ in _changes.stream) {
      yield List.of(_list(feed));
    }
  }

  void _notify(String message) {
    _notices.insert(0, Entry('n${_notices.length}', {'message': message, 'isRead': false}));
    _changes.add(null);
  }

  @override
  Future<void> save(String id, bool selected) async {
    selected ? _saved.add(id) : _saved.remove(id);
    _changes.add(null);
  }

  @override
  Future<void> readNotice(String id) async {
    _notices.firstWhere((e) => e.id == id).data['isRead'] = true;
    _changes.add(null);
  }

  @override
  Future<void> checkout(Dish dish, String address, String requestId) async {
    if (_orders.any((o) => o.id == requestId)) return;
    _orders.insert(
        0,
        Entry(requestId, {
          ...dish.plan.toMap(),
          'businessName': dish.kitchen.businessName,
          'status': 'pending',
          'paid': true,
          'paused': false,
          'amount': dish.plan.price,
          'deliveryAddress': address,
          'remainingMeals': dish.count,
          'count': dish.count,
          'nextDay': 'Tomorrow'
        }));
    _notify('${dish.plan.title} confirmed in demo mode.');
  }

  @override
  Future<void> orderAction(String order, String action, [Json extra = const {}]) async {
    final item = _orders.firstWhere((o) => o.id == order);
    if (action == 'pause' || action == 'resume') {
      item.data['paused'] = action == 'pause';
    } else if (action == 'review') {
      item.data['reviewed'] = true;
      final kitchen = _kitchens.firstWhere((k) => k.id == item.str('providerId'));
      final n = kitchen.number('totalReviews');
      kitchen.data['rating'] = ((kitchen.data['rating'] as num) * n + extra['stars']) / (n + 1);
      kitchen.data['totalReviews'] = n + 1;
    } else if (action == 'delivered') {
      final count = item.number('remainingMeals') - 1;
      item.data['remainingMeals'] = count;
      item.data['status'] = count == 0 ? 'delivered' : 'pending';
    } else {
      item.data['status'] = action;
    }
    _notify('${item.str('title')} • $action');
  }

  @override
  Future<void> manage(Json data) async {
    switch (data['action']) {
      case 'apply':
        _requests.add(Entry('visitor', {...data, 'status': 'pending'}));
      case 'approve':
        _requests.first.data['status'] = 'approved';
        _kitchens.add(Entry('mine', {..._requests.first.data, 'status': 'verified'}));
      case 'publish':
        _plans.insert(
            0,
            Entry('p${_plans.length}', {
              ...data,
              'providerId': _kitchens.last.id,
              'deliveryIncluded': true,
              'available': true
            }));
      case 'availability':
        _plans.firstWhere((p) => p.id == data['mealPlanId']).data['available'] = data['available'];
    }
    _changes.add(null);
  }

  @override
  Future<void> signOut() async {}
}
