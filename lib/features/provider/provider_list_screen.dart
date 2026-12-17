import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/market_repository.dart';
import '../market/design.dart';
import 'provider_detail_screen.dart';

class ProviderListScreen extends ConsumerStatefulWidget {
  final bool savedOnly;
  final VoidCallback onExplore, onOrdered;
  const ProviderListScreen(
      {super.key, required this.savedOnly, required this.onExplore, required this.onOrdered});
  @override
  ConsumerState<ProviderListScreen> createState() => _MenuState();
}

class _MenuState extends ConsumerState<ProviderListScreen> {
  final search = TextEditingController();
  String filter = 'All';
  String? kitchen;
  bool cheapFirst = false;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void reset() => setState(() {
        filter = 'All';
        kitchen = null;
        search.clear();
        cheapFirst = false;
      });

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(marketProvider).demo;
    return Records(
        Feed.kitchens,
        (kitchens) => Records(
            Feed.meals,
            (plans) => Records(Feed.saved, (favorites) {
                  final saved = favorites.map((e) => e.id).toSet();
                  final menu = joinMenu(kitchens, plans);
                  final dishes = menu
                      .where((dish) =>
                          (!widget.savedOnly || saved.contains(dish.id)) &&
                          (kitchen == null || kitchen == dish.kitchen.providerId) &&
                          dish.matches(search.text, filter))
                      .toList();
                  if (cheapFirst) {
                    dishes
                        .sort((a, b) => (a.plan.price / a.count).compareTo(b.plan.price / b.count));
                  }
                  return RefreshIndicator(
                      onRefresh: () async {
                        for (final feed in [Feed.kitchens, Feed.meals, Feed.saved]) {
                          ref.invalidate(feedProvider(feed));
                        }
                      },
                      child: CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            SliverPadding(
                                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                                sliver: SliverList.list(children: [
                                  if (!widget.savedOnly) ...[
                                    TextField(
                                        controller: search,
                                        onChanged: (_) => setState(() {}),
                                        decoration: InputDecoration(
                                            hintText: 'Search meals, kitchens or areas',
                                            hintStyle: note.copyWith(fontSize: 14),
                                            prefixIcon:
                                                const Icon(Icons.search_rounded, color: muted),
                                            suffixIcon: search.text.isEmpty
                                                ? null
                                                : IconButton(
                                                    tooltip: 'Clear search',
                                                    icon: const Icon(Icons.close),
                                                    onPressed: () => setState(search.clear)))),
                                    gap,
                                    if (search.text.isEmpty &&
                                        kitchen == null &&
                                        filter == 'All') ...[
                                      _Banner(onTap: () => setState(() => filter = 'Weekly')),
                                      const SizedBox(height: 22),
                                    ],
                                    Row(children: [
                                      Expanded(
                                          child: Text(demo ? 'Meals near you' : 'Explore meals',
                                              style: title)),
                                      PopupMenuButton<String>(
                                          tooltip: 'Filter kitchens',
                                          onSelected: (id) =>
                                              setState(() => kitchen = id.isEmpty ? null : id),
                                          itemBuilder: (_) => [
                                                const PopupMenuItem(
                                                    value: '', child: Text('All kitchens')),
                                                for (final k in kitchens)
                                                  PopupMenuItem(
                                                      value: k.id,
                                                      child: Text(k.str('businessName')))
                                              ],
                                          child: const Padding(
                                              padding: EdgeInsets.symmetric(vertical: 12),
                                              child: Row(children: [
                                                Icon(Icons.storefront_outlined,
                                                    size: 18, color: orange),
                                                SizedBox(width: 4),
                                                Text('Kitchens',
                                                    style:
                                                        TextStyle(color: orange, fontWeight: bold)),
                                                Icon(Icons.keyboard_arrow_down,
                                                    size: 16, color: orange)
                                              ]))),
                                    ]),
                                    if (kitchen != null)
                                      Align(
                                          alignment: Alignment.centerLeft,
                                          child: InputChip(
                                              label: Text(kitchens
                                                      .where((k) => k.id == kitchen)
                                                      .firstOrNull
                                                      ?.str('businessName') ??
                                                  'Kitchen'),
                                              onDeleted: () => setState(() => kitchen = null))),
                                    small,
                                    SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: Row(children: [
                                          for (final option in [
                                            'All',
                                            'Veg',
                                            'Non-veg',
                                            'One-time',
                                            'Weekly',
                                            'Monthly'
                                          ])
                                            Padding(
                                                padding: const EdgeInsets.only(right: 8),
                                                child: ChoiceChip(
                                                    selected: filter == option,
                                                    showCheckmark: false,
                                                    label: Text(option),
                                                    avatar: option == 'Veg'
                                                        ? const Icon(Icons.eco_outlined,
                                                            size: 16, color: green)
                                                        : null,
                                                    selectedColor: ink,
                                                    backgroundColor: Colors.white,
                                                    labelStyle: TextStyle(
                                                        fontWeight: bold,
                                                        color:
                                                            filter == option ? Colors.white : ink),
                                                    shape: const StadiumBorder(),
                                                    side: BorderSide(
                                                        color: filter == option ? ink : line),
                                                    onSelected: (_) =>
                                                        setState(() => filter = option))),
                                          FilterChip(
                                              label: const Text('Lowest price'),
                                              selected: cheapFirst,
                                              onSelected: (value) =>
                                                  setState(() => cheapFirst = value)),
                                        ])),
                                    gap,
                                  ],
                                  if (dishes.isEmpty)
                                    Empty(
                                        widget.savedOnly
                                            ? Icons.favorite_border
                                            : Icons.restaurant_menu,
                                        widget.savedOnly
                                            ? 'Save your favourites'
                                            : menu.isEmpty
                                                ? 'No meals available'
                                                : 'No matching meals',
                                        widget.savedOnly
                                            ? 'Tap the heart on any meal to find it here.'
                                            : menu.isEmpty
                                                ? 'Meals appear when a verified kitchen publishes a plan.'
                                                : 'Try a different area, kitchen or meal type.',
                                        action: TextButton(
                                            onPressed: widget.savedOnly ? widget.onExplore : reset,
                                            child: Text(widget.savedOnly
                                                ? 'Explore meals'
                                                : 'Clear filters'))),
                                ])),
                            SliverLayoutBuilder(builder: (context, c) {
                              final columns = c.crossAxisExtent >= 970
                                  ? 3
                                  : c.crossAxisExtent >= 650
                                      ? 2
                                      : 1;
                              final height = MediaQuery.textScalerOf(context).scale(18);
                              return SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                                  sliver: SliverGrid.builder(
                                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: columns,
                                          mainAxisSpacing: 18,
                                          crossAxisSpacing: 18,
                                          mainAxisExtent: 284 + height * 2.7),
                                      itemCount: dishes.length,
                                      itemBuilder: (context, i) {
                                        final dish = dishes[i];
                                        return _MealCard(dish, saved.contains(dish.id), () async {
                                          final ordered = await openPage<bool>(
                                              context, ProviderDetailScreen(dish: dish));
                                          if (mounted && ordered == true) widget.onOrdered();
                                        });
                                      }));
                            }),
                          ]));
                })));
  }
}

class _Banner extends StatelessWidget {
  final VoidCallback onTap;
  const _Banner({required this.onTap});
  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(23),
      child: ColoredBox(
          color: const Color(0xFFFFEDD6),
          child: LayoutBuilder(builder: (context, c) {
            final size = c.maxWidth.clamp(280.0, 630.0).toDouble() * .58;
            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                  right: -size * .21,
                  top: 12,
                  child: Container(
                      width: size,
                      height: size,
                      decoration:
                          const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFCE89)))),
              Positioned(
                  right: -size * .16,
                  top: -5,
                  child: Image.asset('assets/images/thali.webp',
                      width: size, excludeFromSemantics: true)),
              Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 10, 16),
                  child: SizedBox(
                      width: c.maxWidth * .51,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Ghar ka khana,',
                            style: TextStyle(
                                color: ink,
                                fontWeight: bold,
                                fontSize: 22,
                                letterSpacing: -.9,
                                height: 1.08)),
                        const Text('every day.',
                            style: TextStyle(
                                color: orange,
                                fontWeight: bold,
                                fontSize: 23,
                                letterSpacing: -.9,
                                height: 1.15)),
                        small,
                        const Text('Fresh from local kitchens',
                            style: TextStyle(fontSize: 12, color: ink)),
                        gap,
                        FilledButton(
                            onPressed: onTap,
                            style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                                minimumSize: const Size(0, 40)),
                            child: const Text('Weekly plans  →', style: TextStyle(fontSize: 13))),
                      ]))),
            ]);
          })));
}

class _MealCard extends ConsumerWidget {
  final Dish dish;
  final bool saved;
  final VoidCallback open;
  const _MealCard(this.dish, this.saved, this.open);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = dish.kitchen;
    final p = dish.plan;
    final veg = ['veg', 'jain'].contains(p.mealType);
    return Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            side: const BorderSide(color: line), borderRadius: BorderRadius.circular(22)),
        child: InkWell(
            onTap: open,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: Stack(fit: StackFit.expand, children: [
                Image.asset(dish.image, fit: BoxFit.cover, excludeFromSemantics: true),
                Positioned(
                    right: 12,
                    top: 12,
                    child: IconButton.filled(
                        tooltip: saved ? 'Remove from saved' : 'Save meal',
                        style: IconButton.styleFrom(backgroundColor: Colors.white),
                        icon: Icon(saved ? Icons.favorite : Icons.favorite_border,
                            color: saved ? orange : ink, size: 21),
                        onPressed: () => attempt(
                            context, () => ref.read(marketProvider).save(dish.id, !saved)))),
                Positioned(
                    left: 12,
                    bottom: 12,
                    child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                            color: Colors.white, borderRadius: BorderRadius.circular(9)),
                        child: Text(period(p.duration),
                            style: const TextStyle(fontWeight: bold, fontSize: 12)))),
              ])),
              Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.circle,
                          size: 12, color: veg ? green : orange, semanticLabel: p.mealType),
                      const SizedBox(width: 7),
                      Expanded(
                          child: Text(p.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: title.copyWith(fontSize: 19))),
                      const SizedBox(width: 5),
                      const Icon(Icons.star_rounded, color: Color(0xFFF5A623), size: 19),
                      Text(k.totalReviews == 0 ? 'New' : k.rating.toStringAsFixed(1),
                          style: const TextStyle(fontWeight: bold)),
                    ]),
                    const SizedBox(height: 4),
                    Text('${k.businessName}  •  ${k.address}',
                        style: note, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                          child: Text.rich(
                              TextSpan(
                                  text: money(p.price / dish.count),
                                  style: title.copyWith(fontSize: 20),
                                  children: const [TextSpan(text: ' / meal', style: note)]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis)),
                      TextButton(
                          onPressed: open,
                          style: TextButton.styleFrom(
                              backgroundColor: sand,
                              shape:
                                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(horizontal: 14)),
                          child: const Text('View meal  →', style: TextStyle(fontWeight: bold))),
                    ]),
                  ])),
            ])));
  }
}
