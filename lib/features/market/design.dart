import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/market_repository.dart';

const orange = Color(0xFFC84013);
const ink = Color(0xFF28211D);
const muted = Color(0xFF726861);
const sand = Color(0xFFFFF0DF);
const line = Color(0xFFECE5DE);
const green = Color(0xFF176945);
const bold = FontWeight.bold;
const title =
    TextStyle(fontSize: 22, height: 1.15, color: ink, fontWeight: bold, letterSpacing: -.75);
const note = TextStyle(fontSize: 13, color: muted, height: 1.4);
const gap = SizedBox(height: 16);
const small = SizedBox(height: 8);

final mealTheme = ThemeData(
  useMaterial3: true,
  fontFamily: 'DM Sans',
  colorScheme: ColorScheme.fromSeed(seedColor: orange).copyWith(
      primary: orange,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: ink,
      outlineVariant: line),
  scaffoldBackgroundColor: Colors.white,
  appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      centerTitle: false,
      titleTextStyle: TextStyle(color: ink, fontWeight: bold, fontFamily: 'DM Sans', fontSize: 20)),
  inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF8F6F4),
      border:
          OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none)),
  filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          textStyle: const TextStyle(fontFamily: 'DM Sans', fontSize: 15, fontWeight: bold))),
  navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      elevation: 0,
      indicatorColor: sand,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          color: states.contains(WidgetState.selected) ? orange : muted,
          fontSize: 12,
          fontWeight: bold))),
);

void message(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(text),
        duration: const Duration(seconds: 3)));
}

Future<bool> attempt(BuildContext context, Future<void> Function() action,
    {String? failure}) async {
  try {
    await action();
    return true;
  } catch (_) {
    if (context.mounted)
      message(context, failure ?? 'Could not complete that action. Refresh and try again.');
    return false;
  }
}

Future<T?> openPage<T>(BuildContext context, Widget page) {
  final container = ProviderScope.containerOf(context, listen: false);
  return Navigator.of(context).push<T>(MaterialPageRoute(
      builder: (_) => UncontrolledProviderScope(container: container, child: page)));
}

class Panel extends StatelessWidget {
  final Widget child;
  final Color background;
  const Panel({super.key, required this.child, this.background = Colors.white});
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: background,
          border: Border.all(color: line)),
      child: child);
}

class Empty extends StatelessWidget {
  final IconData icon;
  final String heading, body;
  final Widget? action;
  const Empty(this.icon, this.heading, this.body, {super.key, this.action});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: 30, backgroundColor: sand, child: Icon(icon, color: orange, size: 28)),
        gap,
        Text(heading, style: title, textAlign: TextAlign.center),
        small,
        Text(body, textAlign: TextAlign.center, style: note),
        if (action != null) ...[gap, action!],
      ]));
}

class Records extends ConsumerWidget {
  final Feed feed;
  final Widget Function(List<Entry> rows) builder;
  const Records(this.feed, this.builder, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(feedProvider(feed)).when(
      data: builder,
      loading: () => const Center(
          child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
      error: (_, __) => Empty(
          Icons.cloud_off, 'Couldn’t load this page', 'Check your connection and try again.',
          action: OutlinedButton(
              onPressed: () => ref.invalidate(feedProvider(feed)), child: const Text('Retry'))));
}

class ActionButton extends StatefulWidget {
  final String label;
  final Future<void> Function() action;
  const ActionButton(this.label, this.action, {super.key});
  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => FilledButton(
      onPressed: busy
          ? null
          : () async {
              setState(() => busy = true);
              await attempt(context, widget.action);
              if (mounted) setState(() => busy = false);
            },
      child: Text(busy ? 'Please wait…' : widget.label));
}
