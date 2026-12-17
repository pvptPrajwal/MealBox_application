import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/market_repository.dart';
import '../market/design.dart';

class ProviderDetailScreen extends ConsumerStatefulWidget {
  final Dish dish;
  const ProviderDetailScreen({super.key, required this.dish});
  @override
  ConsumerState<ProviderDetailScreen> createState() => _Details();
}

class _Details extends ConsumerState<ProviderDetailScreen> {
  late final address = TextEditingController(text: ref.read(marketProvider).session.address);
  final form = GlobalKey<FormState>();
  bool busy = false;
  String? requestId, previousAddress;

  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate() || busy) return;
    final market = ref.read(marketProvider);
    final location = address.text.trim();
    if (location != previousAddress) {
      final rng = Random.secure();
      requestId =
          List.generate(16, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      previousAddress = location;
    }
    setState(() => busy = true);
    final ok = await attempt(context, () => market.checkout(widget.dish, location, requestId!),
        failure:
            'Payment not confirmed. Check Orders before paying again. If debited, wait for the payment update.');
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) {
      message(
          context,
          market.demo
              ? 'Demo order placed. No money charged.'
              : 'Payment verified. Your order is confirmed.');
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final dish = widget.dish;
    final p = dish.plan;
    final k = dish.kitchen;
    return PopScope(
        canPop: !busy,
        child: Scaffold(
          appBar: AppBar(title: const Text('Meal details')),
          body: SafeArea(
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Form(
                          key: form,
                          child: ListView(
                              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                              children: [
                                ClipRRect(
                                    borderRadius: BorderRadius.circular(22),
                                    child: Image.asset(dish.image, height: 220, fit: BoxFit.cover)),
                                gap,
                                Text(p.title, style: title.copyWith(fontSize: 26)),
                                small,
                                Text('${k.businessName}  •  ${k.address}',
                                    style: const TextStyle(fontWeight: bold)),
                                Text(
                                    k.totalReviews == 0
                                        ? 'New kitchen'
                                        : '★ ${k.rating.toStringAsFixed(1)} from ${k.totalReviews} reviews',
                                    style: note),
                                gap,
                                Text(p.description),
                                small,
                                Text(
                                    '${p.mealType.replaceAll('_', ' ')}  •  ${period(p.duration)}  •  Delivery included',
                                    style: note),
                                gap,
                                Panel(
                                    background: sand,
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(children: [
                                            Expanded(
                                                child: Text(
                                                    dish.count == 1
                                                        ? 'One-time order'
                                                        : '${dish.count} daily meals',
                                                    style: const TextStyle(fontWeight: bold))),
                                            Text(money(p.price), style: title)
                                          ]),
                                          small,
                                          Text(
                                              dish.count == 1
                                                  ? 'One meal tomorrow.'
                                                  : 'Starts tomorrow. One meal a day, no auto-renewal. Pause between deliveries.',
                                              style: note),
                                        ])),
                                const SizedBox(height: 22),
                                Text('Delivery address', style: title.copyWith(fontSize: 18)),
                                small,
                                TextFormField(
                                    controller: address,
                                    enabled: !busy,
                                    minLines: 2,
                                    maxLines: 3,
                                    maxLength: 240,
                                    decoration: InputDecoration(
                                        hintText: market.demo
                                            ? 'Use a sample address for this demo'
                                            : 'Flat, street, area, city and PIN code'),
                                    validator: (s) => s == null ||
                                            s.trim().length < 10 ||
                                            RegExp(r'[\x00-\x1f]').hasMatch(s.trim())
                                        ? 'Enter a full address on one line.'
                                        : null),
                                if (market.demo)
                                  const Text('Sample kitchen • Simulated checkout • No charge',
                                      style: note)
                                else
                                  const Text(
                                      'Your kitchen receives your delivery address after payment. Checkout is handled by Razorpay.',
                                      style: note),
                                gap,
                                FilledButton(
                                    onPressed: busy ? null : submit,
                                    child: Text(busy
                                        ? 'Confirming…'
                                        : market.demo
                                            ? 'Place demo order'
                                            : 'Pay ${money(p.price)}')),
                              ]))))),
        ));
  }
}
