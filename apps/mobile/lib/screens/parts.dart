/// Small parts several screens share: the load, wait, retry and pull-to-refresh around a page, short messages, and asking first.
library;

import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../services.dart';
import '../state.dart';

/// Why something did not work, in words for the person.
String failText(AppState s, Object e) => switch (e) { ActionFailure() => e.message, _ when isNetworkProblem(e) => s.t('exNoNet'), _ => s.t('exLoadError') };

void toast(BuildContext c, String text) => ScaffoldMessenger.of(c)..clearSnackBars()..showSnackBar(SnackBar(content: Text(text)));

/// Asks once more before something that cannot simply be undone.
Future<bool> askFirst(BuildContext context, AppState s, {required String title, required String text, required String yes}) async =>
    await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(text)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(s.t('cancel'))),
          FilledButton(key: const Key('ask-yes'), onPressed: () => Navigator.pop(d, true), child: Text(yes)),
        ],
      ),
    ) == true;

/// Loads something, and shows waiting, trouble, "gone" or the page.
class Loaded<T> extends StatefulWidget {
  const Loaded({super.key, required this.state, required this.load, required this.builder, this.frame});
  final AppState state;
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() again) builder;

  /// For a page whose top bar needs what was loaded: it builds its own Scaffold, and this one stands around the waiting and the trouble.
  final Widget Function(Widget body)? frame;
  @override
  State<Loaded<T>> createState() => _LoadedState<T>();
}

class _LoadedState<T> extends State<Loaded<T>> {
  late Future<T> _data = widget.load();
  Future<void> _again() async {
    final next = widget.load();
    setState(() { _data = next; });
    try { await next; } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final frame = widget.frame ?? (Widget w) => w;
    final page = FutureBuilder<T>(
      future: _data,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done && !snap.hasData) return frame(const Loading());
        if (snap.hasError) return frame(ListView(children: [LoadError(text: failText(widget.state, snap.error!), again: widget.state.t('retry'), onRetry: _again)]));
        return widget.builder(context, snap.data as T, _again);
      },
    );
    return widget.frame != null ? page : RefreshIndicator(onRefresh: _again, child: page);
  }
}
