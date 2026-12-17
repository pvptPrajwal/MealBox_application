import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/market_repository.dart';
import 'design.dart';

const _status = {
  'creating': 'Starting checkout',
  'awaitingPayment': 'Payment unconfirmed',
  'failed': 'Checkout failed',
  'pending': 'Confirmed',
  'accepted': 'Accepted',
  'preparing': 'Preparing',
  'outForDelivery': 'Out for delivery',
  'delivered': 'Delivered'
};
const _actions = {
  'pending': 'accepted',
  'accepted': 'preparing',
  'preparing': 'outForDelivery',
  'outForDelivery': 'delivered'
};

class Orders extends StatelessWidget {
  final VoidCallback? onExplore;
  final bool kitchen;
  const Orders({super.key, this.onExplore, this.kitchen = false});
  @override
  Widget build(BuildContext context) => Records(kitchen ? Feed.kitchenOrders : Feed.orders, (rows) {
        if (rows.isEmpty) {
          return Empty(
              Icons.receipt_long_outlined,
              'No orders yet',
              kitchen
                  ? 'Confirmed orders will appear here.'
                  : 'Order a single meal or start a plan.',
              action: onExplore == null
                  ? null
                  : FilledButton(onPressed: onExplore, child: const Text('Find a meal')));
        }
        return ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: rows.length,
            separatorBuilder: (_, __) => gap,
            itemBuilder: (_, i) => _Ticket(rows[i], kitchen, key: ValueKey(rows[i].id)));
      });
}

class _Ticket extends ConsumerWidget {
  final Entry row;
  final bool kitchen;
  const _Ticket(this.row, this.kitchen, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final status = row.str('status');
    final next = _actions[status];
    final paused = row.flag('paused');
    final count = row.number('count');
    final remaining = row.number('remainingMeals');
    final paid = row.flag('paid');
    final today = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 5, minutes: 30))
        .toIso8601String()
        .substring(0, 10);
    final due = market.demo || row.str('nextDay').compareTo(today) <= 0;
    return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(mealImage(row.number('image')),
                height: 68, width: 74, fit: BoxFit.cover)),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(row.str('title'), style: title.copyWith(fontSize: 18)),
          Text(row.str('businessName'), style: note),
          Text('${money(row.number('amount'))}  •  ${period(row.str('duration'))}', style: note),
        ])),
      ]),
      gap,
      Text(paused ? 'Plan paused' : _status[status] ?? 'Checking status',
          style: TextStyle(color: paid && !paused ? green : orange, fontWeight: bold)),
      if (paid && remaining > 0 && !paused)
        Text('Next delivery • ${row.str('nextDay')}', style: note),
      if (paid && count > 1) ...[
        small,
        LinearProgressIndicator(value: (count - remaining) / count),
        small,
        Text('$remaining of $count meals remaining', style: note)
      ],
      if (kitchen) ...[small, Text(row.str('deliveryAddress'))],
      if (!paid && status != 'failed') ...[
        small,
        const Text('If you paid, wait for confirmation before placing another order.', style: note)
      ],
      small,
      SelectableText('Order #${row.id}', style: note.copyWith(fontSize: 11)),
      if (kitchen && paid && !paused && next != null && due) ...[
        gap,
        ActionButton(
            'Mark ${_status[next]!.toLowerCase()}', () => market.orderAction(row.id, next)),
      ],
      if (!kitchen && paid && count > 1 && status == 'pending') ...[
        gap,
        ActionButton(paused ? 'Resume tomorrow' : 'Pause plan',
            () => market.orderAction(row.id, paused ? 'resume' : 'pause')),
      ],
      if (!kitchen && status == 'delivered' && !row.flag('reviewed'))
        TextButton(
            onPressed: () => openPage<void>(context, _Review(row)),
            child: const Text('Rate this meal')),
      if (row.flag('reviewed')) const Text('Thanks for your review!', style: note),
    ]));
  }
}

class _Review extends ConsumerStatefulWidget {
  final Entry row;
  const _Review(this.row);
  @override
  ConsumerState<_Review> createState() => _ReviewState();
}

class _ReviewState extends ConsumerState<_Review> {
  int stars = 5;
  final comment = TextEditingController();
  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Rate this meal')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(widget.row.str('title'), style: title),
        gap,
        Wrap(children: [
          for (int n = 1; n <= 5; n++)
            IconButton(
                tooltip: '$n stars',
                onPressed: () => setState(() => stars = n),
                icon: Icon(n <= stars ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 33, color: orange))
        ]),
        gap,
        TextField(
            controller: comment,
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'Public comment (optional)')),
        gap,
        ActionButton('Submit review', () async {
          await ref.read(marketProvider).orderAction(
              widget.row.id, 'review', {'stars': stars, 'comment': comment.text.trim()});
          if (context.mounted) Navigator.pop(context);
        }),
      ]));
}
