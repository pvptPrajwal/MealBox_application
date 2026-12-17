import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/market_repository.dart';
import 'design.dart';
import 'orders.dart';

class Account extends ConsumerWidget {
  const Account({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final user = market.session;
    return ListView(padding: const EdgeInsets.all(18), children: [
      Panel(
          background: sand,
          child: Row(children: [
            const CircleAvatar(
                radius: 28,
                backgroundColor: Colors.white,
                child: Icon(Icons.person_outline, color: orange, size: 32)),
            const SizedBox(width: 15),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user.name.isEmpty ? 'MealBox member' : user.name, style: title),
              Text(market.demo ? 'Demo • Data resets when you restart' : user.role, style: note),
            ])),
          ])),
      gap,
      ListTile(
          leading: const Icon(Icons.notifications_none),
          title: const Text('Notifications'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openPage<void>(context, const Notices())),
      if (user.role == 'customer')
        Records(
            Feed.application,
            (rows) => ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: const Text('List your kitchen'),
                subtitle: Text(rows.isEmpty
                    ? 'Apply for a provider account'
                    : 'Application: ${rows.first.str('status')}'),
                trailing: rows.isEmpty ? const Icon(Icons.chevron_right) : null,
                onTap: rows.isEmpty ? () => openPage<void>(context, const _KitchenForm()) : null)),
      if (user.provider || market.demo)
        ListTile(
            leading: const Icon(Icons.soup_kitchen_outlined),
            title: const Text('Kitchen dashboard'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openPage<void>(context, const _Kitchen())),
      if (user.admin || market.demo)
        ListTile(
            leading: const Icon(Icons.admin_panel_settings_outlined),
            title: const Text('Kitchen approvals'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openPage<void>(context, const _Approvals())),
      gap,
      if (market.demo)
        const Panel(
            child: Text(
                'Try both sides of a demo order. Open Kitchen dashboard to advance deliveries, or submit a sample kitchen and approve it here. Live accounts only see tools assigned to their role.',
                style: note))
      else
        OutlinedButton(
            onPressed: () => attempt(context, market.signOut), child: const Text('Sign out')),
    ]);
  }
}

class Notices extends ConsumerWidget {
  const Notices({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: Records(
          Feed.notices,
          (rows) => rows.isEmpty
              ? const Empty(Icons.notifications_none, 'You’re all caught up',
                  'Delivery and plan updates appear here.')
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => small,
                  itemBuilder: (_, i) {
                    final n = rows[i];
                    return ListTile(
                        leading: Icon(n.flag('isRead') ? Icons.done_all : Icons.circle,
                            size: 18, color: n.flag('isRead') ? muted : orange),
                        title: Text(n.str('message')),
                        subtitle: n.flag('isRead') ? null : const Text('Tap to mark as read'),
                        onTap: n.flag('isRead')
                            ? null
                            : () =>
                                attempt(context, () => ref.read(marketProvider).readNotice(n.id)));
                  })));
}

class _Kitchen extends StatelessWidget {
  const _Kitchen();
  @override
  Widget build(BuildContext context) => DefaultTabController(
      length: 2,
      child: Scaffold(
          appBar: AppBar(
              title: const Text('Kitchen dashboard'),
              bottom: const TabBar(tabs: [Tab(text: 'Deliveries'), Tab(text: 'Menu')])),
          body: const TabBarView(children: [Orders(kitchen: true), _MenuEditor()])));
}

class _MenuEditor extends ConsumerWidget {
  const _MenuEditor();
  @override
  Widget build(BuildContext context, WidgetRef ref) => Records(
      Feed.kitchenMeals,
      (rows) => ListView(padding: const EdgeInsets.all(18), children: [
            FilledButton.icon(
                onPressed: () => openPage<void>(context, const _KitchenForm(meal: true)),
                icon: const Icon(Icons.add),
                label: const Text('Add a meal')),
            gap,
            for (final p in rows)
              SwitchListTile(
                  title: Text(p.str('title')),
                  subtitle: Text('${money(p.number('price'))} • ${period(p.str('duration'))}'),
                  value: p.flag('available'),
                  onChanged: (on) => attempt(
                      context,
                      () => ref.read(marketProvider).manage(
                          {'action': 'availability', 'mealPlanId': p.id, 'available': on}))),
          ]));
}

class _KitchenForm extends ConsumerStatefulWidget {
  final bool meal;
  const _KitchenForm({this.meal = false});
  @override
  ConsumerState<_KitchenForm> createState() => _KitchenFormState();
}

class _KitchenFormState extends ConsumerState<_KitchenForm> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      details = TextEditingController(),
      price = TextEditingController();
  String type = 'veg', duration = 'daily';
  int image = 0;
  @override
  void dispose() {
    name.dispose();
    details.dispose();
    price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final meal = widget.meal;
    return Scaffold(
        appBar: AppBar(title: Text(meal ? 'Add a meal' : 'List your kitchen')),
        body: Form(
            key: form,
            child: ListView(padding: const EdgeInsets.all(18), children: [
              Text(
                  meal
                      ? 'Set the full plan price including delivery. All plans start the next day.'
                      : 'Use your public kitchen name and service area. Keep private addresses and identity documents out of this listing.',
                  style: note),
              gap,
              TextFormField(
                  controller: name,
                  maxLength: 60,
                  decoration: InputDecoration(labelText: meal ? 'Meal name' : 'Kitchen name'),
                  validator: (s) => (s?.trim().length ?? 0) < 2 ? 'Enter a name' : null),
              small,
              TextFormField(
                  controller: details,
                  maxLength: meal ? 300 : 100,
                  decoration: InputDecoration(
                      labelText: meal ? 'What’s included?' : 'Service area and city'),
                  validator: (s) => (s?.trim().length ?? 0) < 3 ? 'Add more details' : null),
              if (meal) ...[
                small,
                DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Diet'),
                    items: [
                      for (final name in ['veg', 'non_veg', 'jain', 'mixed'])
                        DropdownMenuItem(value: name, child: Text(name.replaceAll('_', ' ')))
                    ],
                    onChanged: (s) => setState(() => type = s!)),
                gap,
                DropdownButtonFormField<String>(
                    initialValue: duration,
                    decoration: const InputDecoration(labelText: 'Plan length'),
                    items: [
                      for (final d in ['daily', 'weekly', 'monthly'])
                        DropdownMenuItem(value: d, child: Text(period(d)))
                    ],
                    onChanged: (s) => setState(() => duration = s!)),
                gap,
                TextFormField(
                    controller: price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Total price in whole rupees', prefixText: '₹ '),
                    validator: (s) {
                      final n = int.tryParse(s ?? '') ?? 0;
                      return n < 1 || n > 100000 ? 'Enter ₹1 to ₹1,00,000' : null;
                    }),
                gap,
                const Text('Choose a representative photo', style: note),
                small,
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (int n = 0; n < 6; n++)
                    InkWell(
                        onTap: () => setState(() => image = n),
                        child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                                border: Border.all(color: n == image ? orange : line, width: 3)),
                            child: Image.asset(mealImage(n),
                                width: 86,
                                height: 60,
                                fit: BoxFit.cover,
                                semanticLabel: 'Photo ${n + 1}')))
                ]),
              ],
              gap,
              ActionButton(meal ? 'Publish meal' : 'Submit application', () async {
                if (!form.currentState!.validate()) return;
                await ref.read(marketProvider).manage(meal
                    ? {
                        'action': 'publish',
                        'title': name.text.trim(),
                        'description': details.text.trim(),
                        'mealType': type,
                        'duration': duration,
                        'price': int.parse(price.text),
                        'image': image,
                      }
                    : {
                        'action': 'apply',
                        'businessName': name.text.trim(),
                        'address': details.text.trim()
                      });
                if (context.mounted) Navigator.pop(context);
              }),
            ])));
  }
}

class _Approvals extends ConsumerWidget {
  const _Approvals();
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
      appBar: AppBar(title: const Text('Kitchen approvals')),
      body: Records(
          Feed.applications,
          (rows) => rows.isEmpty
              ? const Empty(Icons.task_alt, 'No pending applications',
                  'New kitchen applications appear here.')
              : ListView(padding: const EdgeInsets.all(18), children: [
                  for (final r in rows) ...[
                    Panel(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.str('businessName'), style: title),
                      small,
                      Text(r.str('address')),
                      small,
                      SelectableText('Applicant ID: ${r.id}', style: note),
                      gap,
                      ActionButton('Review application', () async {
                        final approved = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                                    title: const Text('Approve this kitchen?'),
                                    content: Text(
                                        'Confirm that you verified ${r.str('businessName')} independently. This grants provider access and publishes the listing.'),
                                    actions: [
                                      TextButton(
                                          onPressed: () => Navigator.pop(ctx, false),
                                          child: const Text('Back')),
                                      FilledButton(
                                          onPressed: () => Navigator.pop(ctx, true),
                                          child: const Text('Approve'))
                                    ]));
                        if (approved == true && context.mounted)
                          await ref.read(marketProvider).manage({'action': 'approve', 'uid': r.id});
                      }),
                    ])),
                    gap,
                  ]
                ])));
}
