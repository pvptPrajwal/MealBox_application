import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/market_repository.dart';
import '../provider/provider_list_screen.dart';
import 'account.dart';
import 'design.dart';
import 'orders.dart';

class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({super.key});
  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  int tab = 0;
  void select(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketProvider);
    final unread =
        ref.watch(feedProvider(Feed.notices)).valueOrNull?.any((n) => !n.flag('isRead')) ?? false;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: Row(children: [
          if (tab == 0) ...[
            const Icon(Icons.ramen_dining_rounded, color: orange, size: 30),
            const SizedBox(width: 7),
            const Text.rich(
                TextSpan(
                    text: 'Meal',
                    children: [TextSpan(text: 'Box', style: TextStyle(color: orange))]),
                style: TextStyle(fontSize: 25, fontWeight: bold, letterSpacing: -1.2)),
          ] else
            Flexible(
                child: Text(['Explore', 'Saved meals', 'My orders', 'Account'][tab], style: title)),
          if (market.demo) ...[
            const SizedBox(width: 8),
            Container(
                decoration: BoxDecoration(color: sand, borderRadius: BorderRadius.circular(7)),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                child: const Text('DEMO',
                    style: TextStyle(
                        color: orange, fontSize: 10, letterSpacing: 1, fontWeight: bold))),
          ],
        ]),
        actions: [
          IconButton(
              tooltip: 'Notifications',
              onPressed: () => openPage<void>(context, const Notices()),
              icon: Badge(
                  isLabelVisible: unread,
                  backgroundColor: orange,
                  child: const Icon(Icons.notifications_none_rounded))),
          const SizedBox(width: 10),
        ],
      ),
      body: SafeArea(
          top: false,
          child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: switch (tab) {
                    0 || 1 => ProviderListScreen(
                        key: ValueKey(tab),
                        savedOnly: tab == 1,
                        onExplore: () => select(0),
                        onOrdered: () => select(2)),
                    2 => Orders(onExplore: () => select(0)),
                    _ => const Account(),
                  }))),
      bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: line))),
          child:
              NavigationBar(selectedIndex: tab, onDestinationSelected: select, destinations: const [
            NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                selectedIcon: Icon(Icons.explore, color: orange),
                label: 'Explore'),
            NavigationDestination(
                icon: Icon(Icons.favorite_border),
                selectedIcon: Icon(Icons.favorite, color: orange),
                label: 'Saved'),
            NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long, color: orange),
                label: 'Orders'),
            NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person, color: orange),
                label: 'Account'),
          ])),
    );
  }
}
