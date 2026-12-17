import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../config/firestore_paths.dart' as paths;
import 'market_repository.dart';

typedef P = paths.FirestorePaths;

class FirebaseMarketRepository implements MarketRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseFunctions _api = FirebaseFunctions.instanceFor(region: 'asia-south1');
  @override
  final Session session;
  @override
  bool get demo => false;
  FirebaseMarketRepository(this.session);

  CollectionReference<Json> get _saved =>
      _db.collection(P.users).doc(session.uid).collection(P.saved);

  @override
  Stream<List<Entry>> watch(Feed feed) {
    if (feed == Feed.application) {
      return _db
          .collection(P.applications)
          .doc(session.uid)
          .snapshots()
          .map((doc) => [if (doc.exists) Entry(doc.id, doc.data()!)]);
    }
    final Query<Json> query = switch (feed) {
      Feed.kitchens => _db
          .collection(P.providers)
          .where('status', isEqualTo: 'verified')
          .where('publicListing', isEqualTo: true),
      Feed.meals => _db.collection(P.mealPlans).where('available', isEqualTo: true),
      Feed.saved => _saved,
      Feed.orders => _db
          .collection(P.orders)
          .where('customerId', isEqualTo: session.uid)
          .orderBy('createdAt', descending: true),
      Feed.notices => _db
          .collection(P.notifications)
          .where('userId', isEqualTo: session.uid)
          .orderBy('createdAt', descending: true)
          .limit(50),
      Feed.kitchenOrders => _db
          .collection(P.orders)
          .where('providerId', isEqualTo: session.kitchen)
          .where('paid', isEqualTo: true)
          .orderBy('createdAt', descending: true),
      Feed.kitchenMeals =>
        _db.collection(P.mealPlans).where('providerId', isEqualTo: session.kitchen),
      Feed.applications =>
        _db.collection(P.applications).where('status', whereIn: ['pending', 'provisioning']),
      Feed.application => throw StateError('Single document'),
    };
    return query
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => Entry(doc.id, doc.data())).toList());
  }

  @override
  Future<void> save(String id, bool selected) => selected
      ? _saved.doc(id).set({'savedAt': FieldValue.serverTimestamp()})
      : _saved.doc(id).delete();

  @override
  Future<void> readNotice(String id) =>
      _db.collection(P.notifications).doc(id).update({'isRead': true});

  Future<Json> _call(String name, Json data) async {
    final response = await _api.httpsCallable(name).call(data);
    return Map<String, dynamic>.from(response.data as Map);
  }

  @override
  Future<void> checkout(Dish dish, String address, String requestId) async {
    final order = await _call('startCheckout', {
      'mealPlanId': dish.id,
      'address': address,
      'requestId': requestId,
      'expectedPrice': dish.plan.price.round()
    });
    if (order['paise'] != (dish.plan.price * 100).round()) throw StateError('Price changed');
    final checkout = Razorpay();
    final result = Completer<PaymentSuccessResponse?>();
    void complete(PaymentSuccessResponse? response) {
      if (!result.isCompleted) result.complete(response);
    }

    try {
      checkout.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) => complete(r));
      checkout.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse _) => complete(null));
      checkout.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse _) => complete(null));
      checkout.open({
        'name': 'MealBox',
        'description': dish.plan.title,
        'currency': 'INR',
        'key': order['key'],
        'amount': order['paise'],
        'order_id': order['gatewayOrderId'],
        'theme': {'color': '#DD491C'}
      });
      final r = await result.future.timeout(const Duration(minutes: 12));
      if (r == null ||
          r.orderId != order['gatewayOrderId'] ||
          r.signature == null ||
          r.paymentId == null) {
        throw StateError('Unconfirmed checkout');
      }
      final confirmation = await _call('verifyCheckout',
          {'orderId': order['orderId'], 'signature': r.signature, 'paymentId': r.paymentId});
      if (confirmation['paid'] != true) throw StateError('Unconfirmed checkout');
    } finally {
      checkout.clear();
    }
  }

  @override
  Future<void> orderAction(String order, String action, [Json extra = const {}]) async {
    await _call('updateOrder', {'orderId': order, 'action': action, ...extra});
  }

  @override
  Future<void> manage(Json data) async {
    await _call('manageKitchen', data);
  }

  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();
}
