import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';

/// Opens a page of the Askolar website in the phone's browser (for example to hand in work).
Future<bool> openWebsite(String path) => launchUrl(Uri.parse('${AppConfig.siteUrl}/$path'), mode: LaunchMode.externalApplication);

String dueText(AppState s, DateTime? due, DateTime now) {
  if (due == null) return s.t('noDue');
  final d = daysUntil(due, now);
  if (d < 0) return s.t('overdueBy').replaceAll('{n}', '${-d}');
  if (d == 0) return s.t('dueToday');
  if (d == 1) return s.t('dueTomorrow');
  return s.t('dueIn').replaceAll('{n}', '$d');
}

enum _View { todo, marked, classes }

/// The native Learn tab: a student's classes, what is waiting to be done, and marks. Everything is read with the person's own login.
class LearnTab extends StatefulWidget {
  const LearnTab({super.key, required this.state, required this.live, required this.demo, this.now, this.onLogin});
  final AppState state;
  /// Used when the app is connected and a student is signed in.
  final SchoolWorkSource live;
  /// Used when the app is not connected, so the screens still show something real-looking (always labelled).
  final SchoolWorkSource demo;
  final DateTime? now;
  final VoidCallback? onLogin;
  @override
  State<LearnTab> createState() => _LearnTabState();
}

class _LearnTabState extends State<LearnTab> {
  Future<SchoolWork>? _load;
  bool _isDemo = false;
  _View _view = _View.todo;
  String? _forUser;

  AppState get s => widget.state;
  DateTime get _now => widget.now ?? DateTime.now();

  /// Work out which source applies to the current person, and (re)load when they change.
  void _plan() {
    final u = s.user;
    final key = u?.id ?? (AppConfig.live ? 'none' : 'demo');
    if (key == _forUser) return;
    _forUser = key;
    if (!AppConfig.live) {
      _isDemo = true;
      _load = widget.demo.load(u ?? const Profile(id: 'demo', username: 'demo', fullName: 'Liya', role: 'student'));
    } else if (u != null && u.role == 'student') {
      _isDemo = false;
      _load = widget.live.load(u);
    } else {
      _load = null;
    }
  }

  Future<void> _refresh() async {
    _forUser = null;
    setState(_plan);
    try { await _load; } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        _plan();
        final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
        final u = s.user;
        Widget body;
        if (AppConfig.live && u == null) {
          body = _Prompt(icon: Icons.lock_outline, text: s.t('signInToSee'), button: s.t('signIn'), onTap: widget.onLogin);
        } else if (AppConfig.live && u != null && u.role != 'student') {
          body = _Prompt(icon: Icons.school_outlined, text: s.t('teacherNote'), button: s.t('openSite'), onTap: () => openWebsite('#my/academy'));
        } else {
          body = FutureBuilder<SchoolWork>(
            future: _load,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              if (snap.hasError || snap.data == null) {
                return _Prompt(icon: Icons.cloud_off_outlined, text: s.t('loadError'), button: s.t('retry'), onTap: _refresh);
              }
              return _content(context, snap.data!, cs, tt);
            },
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(children: [
              const AskolarMark(size: 34),
              const SizedBox(width: 10),
              Expanded(child: Semantics(header: true, child: Text(s.t('schoolWork'), style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800)))),
              IconButton(tooltip: s.t('reload'), onPressed: _refresh, icon: const Icon(Icons.refresh)),
            ]),
          ),
          if (_isDemo && !AppConfig.live)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: cs.secondary.withValues(alpha: .2), borderRadius: BorderRadius.circular(12)),
              child: Text(s.t('demoNote'), style: tt.bodySmall),
            ),
          Expanded(child: body),
        ]);
      },
    );
  }

  Widget _content(BuildContext context, SchoolWork w, ColorScheme cs, TextTheme tt) {
    final now = _now, todo = w.todo(now), marked = w.marked(), waiting = w.waiting();
    final list = switch (_view) {
      _View.todo => [
          if (todo.isEmpty) _Empty(s.t('nothingTodo')),
          for (final x in todo) _WorkCard(state: s, work: x, now: now, onTap: () => _detail(x)),
          if (waiting.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text(s.t('waiting'), style: tt.titleSmall?.copyWith(color: cs.onSurfaceVariant))),
            for (final x in waiting) _WorkCard(state: s, work: x, now: now, onTap: () => _detail(x)),
          ],
        ],
      _View.marked => [
          if (marked.isEmpty) _Empty(s.t('nothingMarked')),
          for (final x in marked) _WorkCard(state: s, work: x, now: now, onTap: () => _detail(x)),
        ],
      _View.classes => [
          if (w.classes.isEmpty) _Empty(s.t('noClasses')),
          for (final c in w.classes) _ClassCard(info: c, state: s),
        ],
    };
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Row(children: [
          _Stat(icon: Icons.assignment_outlined, value: todo.length, label: s.t('todo'), color: cs.secondary),
          const SizedBox(width: 8),
          _Stat(icon: Icons.check_circle_outline, value: marked.length, label: s.t('marked'), color: cs.primary),
          const SizedBox(width: 8),
          _Stat(icon: Icons.groups_outlined, value: w.classes.length, label: s.t('classes'), color: cs.tertiary),
        ]),
        const SizedBox(height: 12),
        SegmentedButton<_View>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: _View.todo, label: Text(s.t('todo'))),
            ButtonSegment(value: _View.marked, label: Text(s.t('marked'))),
            ButtonSegment(value: _View.classes, label: Text(s.t('classes'))),
          ],
          selected: {_view},
          onSelectionChanged: (v) { HapticFeedback.selectionClick(); setState(() => _view = v.first); },
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(duration: const Duration(milliseconds: 180), child: Column(key: ValueKey(_view), crossAxisAlignment: CrossAxisAlignment.stretch, children: list)),
      ]),
    );
  }

  void _detail(Work x) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _WorkSheet(state: s, work: x, now: _now),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label, required this.color});
  final IconData icon;
  final int value;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 6),
              Text('$value', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
      );
}

Color stateColor(ColorScheme cs, WorkState st) => switch (st) {
      WorkState.overdue => cs.error,
      WorkState.dueSoon => const Color(0xFFB9831A),
      WorkState.open => cs.onSurfaceVariant,
      WorkState.submitted => cs.primary,
      WorkState.marked => cs.primary,
    };

String stateText(AppState s, Work w, DateTime now) {
  final st = w.state(now);
  if (st == WorkState.marked) return '${w.grade}${w.points > 0 ? ' / ${w.points}' : ''}';
  if (st == WorkState.submitted) return s.t('handedIn');
  return dueText(s, w.due, now);
}

class _WorkCard extends StatelessWidget {
  const _WorkCard({required this.state, required this.work, required this.now, required this.onTap});
  final AppState state;
  final Work work;
  final DateTime now;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, st = work.state(now), c = stateColor(cs, st);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              Container(width: 4, height: 40, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(work.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (work.course.isNotEmpty) Text(work.course, maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ]),
              ),
              const SizedBox(width: 8),
              Text(stateText(state, work, now), style: tt.labelMedium?.copyWith(color: c, fontWeight: FontWeight.w700)),
              Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.info, required this.state});
  final ClassInfo info;
  final AppState state;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final sub = [if (info.subject.isNotEmpty) subjectNames[info.subject] ?? info.subject, if (info.grade.isNotEmpty) '${state.t('grade')} ${info.grade}'].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(backgroundColor: cs.primary.withValues(alpha: .14), child: Icon(Icons.groups_outlined, color: cs.primary)),
        title: Text(info.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: sub.isEmpty ? null : Text(sub),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
        child: Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

class _Prompt extends StatelessWidget {
  const _Prompt({required this.icon, required this.text, required this.button, required this.onTap});
  final IconData icon;
  final String text, button;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 44, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 16),
            FilledButton(onPressed: onTap, child: Text(button)),
          ]),
        ),
      );
}

class _WorkSheet extends StatelessWidget {
  const _WorkSheet({required this.state, required this.work, required this.now});
  final AppState state;
  final Work work;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, st = work.state(now);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(work.title, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          if (work.course.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(work.course, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 6, children: [
            Chip(label: Text(stateText(state, work, now)), side: BorderSide(color: stateColor(cs, st))),
            if (work.points > 0) Chip(label: Text('${work.points} ${state.t('points')}')),
          ]),
          if (work.instructions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(state.t('instructions'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(work.instructions, style: tt.bodyMedium),
          ],
          if (work.grade != null) ...[
            const SizedBox(height: 14),
            Text('${state.t('yourMark')}: ${work.grade}${work.points > 0 ? ' / ${work.points}' : ''}', style: tt.titleMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w800)),
            if (work.feedback.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(state.t('feedback'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(work.feedback, style: tt.bodyMedium),
            ],
          ],
          if (!work.submitted) ...[
            const SizedBox(height: 18),
            SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => openWebsite('#assignment-${work.id}'), icon: const Icon(Icons.open_in_new), label: Text(state.t('handInWeb')))),
          ],
        ]),
      ),
    );
  }
}
