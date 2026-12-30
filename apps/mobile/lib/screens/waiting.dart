import 'package:material_ui/material_ui.dart';

import '../refusals.dart';
import '../models.dart';
import '../outbox.dart';
import '../services.dart';
import '../state.dart';

/// A refusal in words: ours are keys, the database's rules already speak plainly.
String refusalText(AppState s, String why) => switch (why) { 'locked' => s.t('answerLocked'), 'notOpen' => s.t('notOpen'), _ => nameNow(refusals[s.lang.name]?[why] ?? why) };

/// "25/12/2026 14:05", the same in every language.
String savedAtText(DateTime t) {
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
}

/// Why this is still on the phone.
String unsentStatus(AppState s, Unsent item) => switch (item.state) {
      UnsentState.waiting => s.t('unsentNet'),
      UnsentState.refused => s.t('unsentRefused').replaceAll('{r}', refusalText(s, item.reason)),
      UnsentState.newer => s.t('unsentNewer'),
      UnsentState.partly => s
          .t('unsentPart')
          .replaceAll('{n}', '${(item as UnsentRegister).rows.length - (int.tryParse(item.reason) ?? 0)}')
          .replaceAll('{m}', item.reason),
    };

/// A register in a few lines: how many were present, and who was not.
String marksText(AppState s, List<RollEntry> rows, Map<String, String> marks) {
  final by = <String, List<String>>{};
  for (final r in rows) {
    (by[marks[r.userId] ?? ''] ??= []).add(r.name);
  }
  return [
    for (final k in const ['present', 'late', 'absent', 'excused'])
      if (by[k] != null) k == 'present' ? '${s.t(k)}: ${by[k]!.length}' : '${s.t(k)}: ${by[k]!.join(', ')}',
  ].join('\n');
}

/// Asked before the account changes while something is unsent: it stays on the phone, for this account only. True to go on.
Future<bool> mayLeaveAccount(BuildContext context, AppState s) async {
  final n = s.outbox.items.length;
  if (n == 0) return true;
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      scrollable: true,
      title: Text(s.t('signOutUnsentTitle')),
      content: Text(s.t('signOutUnsent').replaceAll('{n}', '$n')),
      actions: [
        TextButton(key: const Key('signout-stay'), onPressed: () => Navigator.pop(c, false), child: Text(s.t('rollStay'))),
        TextButton(key: const Key('signout-go'), onPressed: () => Navigator.pop(c, true), child: Text(s.t('signOut'))),
      ],
    ),
  );
  return yes == true;
}

/// The strip under the top bar while something waits to be sent, or could not be.
class UnsentBanner extends StatelessWidget {
  const UnsentBanner({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([state, state.outbox]),
        builder: (context, _) {
          final held = state.outbox.held, waiting = state.outbox.waiting;
          if (held + waiting == 0) return const SizedBox.shrink();
          final cs = Theme.of(context).colorScheme;
          final back = held > 0 ? cs.errorContainer : cs.tertiaryContainer, ink = held > 0 ? cs.onErrorContainer : cs.onTertiaryContainer;
          final text = [
            if (held > 0) state.t('unsentHeld').replaceAll('{n}', '$held'),
            if (waiting > 0) state.t('unsentBanner').replaceAll('{n}', '$waiting'),
          ].join(' · ');
          return Material(
            color: back,
            child: InkWell(
              key: const Key('unsent-banner'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WaitingPage(state: state))),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(children: [
                  Icon(held > 0 ? Icons.error_outline : Icons.schedule_send_outlined, size: 18, color: ink),
                  const SizedBox(width: 10),
                  Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ink, fontWeight: FontWeight.w700))),
                  Icon(Icons.chevron_right, size: 20, color: ink),
                ]),
              ),
            ),
          );
        },
      );
}

/// What is kept on this phone for one hand-in or register: why, since when, and what can be done about it.
class UnsentNote extends StatefulWidget {
  const UnsentNote({super.key, required this.state, required this.item, this.onDone});
  final AppState state;
  final Unsent item;
  /// Told after the person replaced the server's version (true) or threw theirs away (false).
  final void Function(bool sent)? onDone;

  @override
  State<UnsentNote> createState() => _UnsentNoteState();
}

class _UnsentNoteState extends State<UnsentNote> {
  bool _busy = false;
  String? _failed;

  AppState get s => widget.state;

  Future<void> _replace() async {
    setState(() { _busy = true; _failed = null; });
    final done = widget.onDone;
    try {
      await s.outbox.replaceWithMine(widget.item);
      done?.call(true);
    } catch (e) {
      if (mounted) {
        _failed = isNetworkProblem(e)
            ? s.t('unsentNet')
            : e is NewerOnServer
                ? s.t('unsentNewer')
                : e is ActionFailure
                    ? refusalText(s, e.message)
                    : s.t('loadError');
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _discard() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(s.t('unsentDiscardAsk')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(s.t('cancel'))),
          TextButton(key: const Key('unsent-discard-yes'), onPressed: () => Navigator.pop(c, true), child: Text(s.t('unsentDiscard'))),
        ],
      ),
    );
    if (yes != true) return;
    final done = widget.onDone, item = widget.item;
    await s.outbox.discard(item);
    done?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final ink = item.held ? cs.error : cs.onSurface;
    final theirs = switch (item) {
      UnsentHandIn h when h.state == UnsentState.newer => h.theirs?.answer,
      UnsentRegister r when r.state == UnsentState.newer && r.theirs != null => marksText(s, r.rows, r.theirs!),
      _ => null,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: item.held ? cs.error : cs.outlineVariant), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(item.held ? Icons.error_outline : Icons.schedule_send_outlined, size: 18, color: ink),
          const SizedBox(width: 8),
          Expanded(child: Text(unsentStatus(s, item), style: tt.bodyMedium?.copyWith(color: ink, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 4),
        Text(s.t('unsentSavedAt').replaceAll('{t}', savedAtText(item.savedAt)), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        if (theirs != null) ...[
          const SizedBox(height: 8),
          Text(s.t('unsentServer'), style: tt.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(theirs, style: tt.bodySmall),
        ],
        if (_failed != null) ...[const SizedBox(height: 8), Text(_failed!, key: const Key('unsent-error'), style: tt.bodySmall?.copyWith(color: cs.error))],
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: [
          if (item.state == UnsentState.newer) TextButton(key: Key('unsent-replace-${item.id}'), onPressed: _busy ? null : _replace, child: Text(s.t('unsentReplace'))),
          TextButton(key: Key('unsent-discard-${item.id}'), onPressed: _busy ? null : _discard, child: Text(s.t('unsentDiscard'))),
        ]),
      ]),
    );
  }
}

/// Everything waiting to be sent from this phone for the person using it.
class WaitingPage extends StatefulWidget {
  const WaitingPage({super.key, required this.state});
  final AppState state;

  @override
  State<WaitingPage> createState() => _WaitingPageState();
}

class _WaitingPageState extends State<WaitingPage> {
  bool _sending = false;

  AppState get s => widget.state;

  Future<void> _send() async {
    setState(() => _sending = true);
    final before = s.outbox.items;
    await s.outbox.flush(again: true);
    if (!mounted) return;
    setState(() => _sending = false);
    final left = {for (final i in s.outbox.items) i.id};
    final sent = [for (final i in before) if (!left.contains(i.id)) _title(i)];
    final say = sent.isNotEmpty ? s.t('unsentSent').replaceAll('{t}', sent.join(', ')) : (s.outbox.waiting > 0 ? s.t('unsentNet') : null);
    if (say != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(say)));
  }

  String _title(Unsent i) => switch (i) { UnsentHandIn h => h.title, UnsentRegister r => s.t('unsentRegister').replaceAll('{s}', r.section) };

  Widget _card(BuildContext context, Unsent item) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return Card(
      key: Key('unsent-${item.id}'),
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_title(item), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(switch (item) { UnsentHandIn h => h.course, UnsentRegister r => r.day }, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 8),
          SelectableText(switch (item) { UnsentHandIn h => h.answer, UnsentRegister r => marksText(s, r.rows, r.marks) }),
          const SizedBox(height: 10),
          UnsentNote(state: s, item: item),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(s.t('unsentTitle'))),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([s, s.outbox]),
            builder: (context, _) {
              final items = s.outbox.items;
              if (items.isEmpty) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.t('unsentNone'), textAlign: TextAlign.center)));
              return ListView(padding: const EdgeInsets.all(16), children: [
                FilledButton.icon(
                  key: const Key('unsent-send'),
                  onPressed: _sending ? null : _send,
                  icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_outlined),
                  label: Text(s.t('unsentSendNow')),
                ),
                for (final i in items) _card(context, i),
              ]);
            },
          ),
        ),
      );
}
