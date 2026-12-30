import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../theme.dart';
import '../config.dart';
import '../fund.dart';
import '../models.dart';
import '../services.dart';
import '../share.dart';
import '../state.dart';
import 'comp_entry.dart';
import 'comp_quiz.dart';
import 'parts.dart' show askFirst;
import 'sponsor.dart' show FundBox;

/// Which source applies: the person's own when connected, labelled samples when not.
CompeteSource competeSourceFor(CompeteSource live, CompeteSource demo) => AppConfig.live ? live : demo;

enum _CView { open, soon, past, mine }

String _day(DateTime? d) {
  if (d == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]}';
}

/// Competitions in the app: browse, join alone or with a team, for oneself, a school or a club; take the quiz, send in the lab result or the project; and see my prizes.
class CompetePage extends StatefulWidget {
  const CompetePage({super.key, required this.state, required this.source, required this.openSite, this.now, this.initialId, this.initialTab, this.onSponsor});
  final AppState state;
  final CompeteSource source;
  final void Function(String route, String title) openSite;
  final DateTime? now;

  /// A link can open the page straight on one competition, or on the Coming soon or Results tab.
  final String? initialId, initialTab;

  /// Opens the page for sponsors; null hides its doors.
  final VoidCallback? onSponsor;
  @override
  State<CompetePage> createState() => _CompetePageState();
}

class _CompetePageState extends State<CompetePage> {
  _CView _view = _CView.open;
  /// The subject to show; empty for all.
  String _subject = '';
  List<Competition> _all = const [];
  List<CompAward> _awards = const [];
  List<Certificate> _certs = const [];
  bool _loading = true, _failed = false;
  final _text = TextEditingController();

  AppState get _s => widget.state;
  DateTime get _now => widget.now ?? DateTime.now();

  bool _shownInitial = false;

  @override
  void initState() {
    super.initState();
    _view = widget.initialTab == 'soon' ? _CView.soon : widget.initialTab == 'past' ? _CView.past : _CView.open;
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _failed = false; });
    try {
      final all = await widget.source.list();
      List<CompAward> aw = const [];
      try { aw = await widget.source.awards(); } catch (_) {}
      List<Certificate> certs = const [];
      try { certs = await widget.source.certificates(); } catch (_) {}
      if (mounted) setState(() { _all = all; _awards = aw; _certs = certs; _loading = false; });
      final want = widget.initialId;
      if (mounted && want != null && !_shownInitial) {
        _shownInitial = true;
        final hit = all.where((c) => c.id == want);
        if (hit.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _detail(hit.first); });
      }
    } catch (_) {
      if (mounted) setState(() { _loading = false; _failed = true; });
    }
  }

  String _fail(Object e) => e is ActionFailure ? e.message : _s.t('loadError');
  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// Asks for one line of text (a team name or a team code) and runs [go] with it; shows the database's own reason when it says no.
  Future<void> _ask({required String title, required String label, required String button, required Future<void> Function(String) go, required String done, VoidCallback? then}) async {
    final c = _text..clear();
    String? error;
    bool busy = false;
    await showDialog<void>(
      context: context,
      builder: (dctx) => StatefulBuilder(
        builder: (dctx, setD) => AlertDialog(
          title: Text(title),
          content: TextField(controller: c, autofocus: true, decoration: InputDecoration(labelText: label, errorText: error)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dctx), child: Text(_s.t('cancel'))),
            FilledButton(
              onPressed: busy ? null : () async {
                if (c.text.trim().isEmpty) { setD(() => error = label); return; }
                setD(() { busy = true; error = null; });
                try {
                  await go(c.text.trim());
                  if (dctx.mounted) Navigator.pop(dctx);
                  if (mounted) { HapticFeedback.mediumImpact(); _toast(done); await _load(); then?.call(); }
                } catch (e) {
                  setD(() { busy = false; error = _fail(e); });
                }
              },
              child: Text(button),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _enter(Competition c) async {
    final side = await pickSide(context, _s, widget.source, c);
    if (side == null) return;
    try {
      await widget.source.enter(c.id, side);
      HapticFeedback.mediumImpact();
      if (mounted) { Navigator.of(context).maybePop(); _toast(_s.t('compEntered')); await _load(); }
    } catch (e) {
      if (mounted) _toast(_fail(e));
    }
  }

  /// Leaving asks first; the database refuses when I have already started.
  Future<void> _leave(BuildContext sheet, Competition c) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        content: Text(_s.t('compLeaveAsk')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dctx, false), child: Text(_s.t('cancel'))),
          FilledButton(key: const Key('leave-confirm'), onPressed: () => Navigator.pop(dctx, true), child: Text(_s.t('compLeave'))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await widget.source.leave(c.id);
      if (sheet.mounted) Navigator.of(sheet).pop();
      if (mounted) { ScaffoldMessenger.of(context).clearSnackBars(); _toast(_s.t('compLeft')); await _load(); }   // "You are in." may still be up
    } catch (e) {
      if (mounted) _toast(_fail(e));
    }
  }

  /// My quiz. In a team only the captain hands in; the database enforces that, and this only saves a wasted tap.
  Future<void> _openQuiz(Competition c) async {
    var captain = true;
    if (c.isTeam) {
      try {
        final team = await widget.source.myTeam(c.id);
        if (team != null) captain = team.members.any((m) => m.me && m.captain);
      } catch (_) {}
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();   // "You are in." would sit over the quiz's buttons
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CompQuizPage(state: _s, source: widget.source, comp: c, canHandIn: captain)));
    if (mounted) await _load();
  }

  /// My lab challenge or project: to send it in, or to see what came of it.
  Future<void> _openEntry(Competition c) async {
    if (c.kind == 'lab' && c.mine == 'joined' && c.minutes > 0 && !await askFirst(context, _s, title: c.title, text: _s.t('entClock').replaceFirst('{n}', '${c.minutes}'), yes: _s.t('entStart'))) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CompEntryPage(state: _s, source: widget.source, comp: c, openSite: widget.openSite, now: widget.now)));
    if (mounted) await _load();
  }

  /// A team is made for somebody too: that is asked first, then its name.
  Future<void> _makeTeam(Competition c) async {
    final side = await pickSide(context, _s, widget.source, c);
    if (side == null || !mounted) return;
    await _ask(title: _s.t('compMakeTeam'), label: _s.t('compTeamName'), button: _s.t('compMakeTeam'), go: (v) => widget.source.makeTeam(c.id, v, side), done: _s.t('compEntered'),
        // once made, the sheet opens again so the invite code is right there to send
        then: () { final again = _all.where((x) => x.id == c.id).firstOrNull; if (again != null) _detail(again); });
  }

  /// Hands [text] to the phone's share sheet, anchored on the button that asked (an iPad needs that).
  Future<void> _shareText(BuildContext btn, String text, String subject) async {
    HapticFeedback.selectionClick();
    Rect? origin;
    final box = btn.findRenderObject();
    if (box is RenderBox && box.hasSize) origin = box.localToGlobal(Offset.zero) & box.size;
    try {
      await _s.sharer.share(text, subject: subject, origin: origin);
    } catch (_) {
      if (mounted) _toast(_s.t('shareFailed'));
    }
  }

  /// A certificate's name: the competition's, or the level and subject earned in the labs.
  String _certName(Certificate c) {
    if (c.isCompetition) return c.title.isEmpty ? _s.t('compete') : c.title;
    if (c.subjectId == 'all') return _s.t('certScholar');
    final subject = c.subjectId.isEmpty ? '' : '${c.subjectId[0].toUpperCase()}${c.subjectId.substring(1)}';
    return '${_s.t('certLevel${c.level.clamp(1, 3)}')} · $subject';
  }

  /// "Share": the competition's page on the website, through the phone's share sheet.
  Future<void> _share(BuildContext btn, Competition c) async {
    HapticFeedback.selectionClick();
    final url = shareUrlForCompetition(c.id);
    if (url == null) return;
    Rect? origin;
    final box = btn.findRenderObject();
    if (box is RenderBox && box.hasSize) origin = box.localToGlobal(Offset.zero) & box.size;
    try {
      await _s.sharer.share('${c.title}\n$url', subject: c.title, origin: origin);
    } catch (_) {
      if (mounted) _toast(_s.t('shareFailed'));
    }
  }

  void _detail(Competition c) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final ph = c.phase(_now);
    final signedIn = !AppConfig.live || _s.user != null;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      // a strip of the list stays in sight, to tap beside a long sheet
      constraints: BoxConstraints(maxWidth: 640, maxHeight: MediaQuery.sizeOf(context).height * .92),
      builder: (sctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SheetHeader(
              icon: c.isTeam ? Icons.groups : Icons.emoji_events,
              color: switch (ph) { CompPhase.open => kTutors, CompPhase.soon => const Color(0xFFB07A10), CompPhase.past => const Color(0xFF6B6B6B) },
              title: c.title,
              subtitle: [if (c.subject.isNotEmpty) c.subject, c.isTeam ? _s.t('compTeamsOf').replaceFirst('{n}', '${c.teamMax}') : _s.t('compAlone'), if (c.schoolName.isNotEmpty) c.schoolName].join(' · '),
            ),
            const SizedBox(height: 14),
            if (c.summary.isNotEmpty) Text(c.summary, style: tt.bodyMedium),
            const SizedBox(height: 12),
            _Fact(icon: Icons.event, text: '${_day(c.startsAt)} – ${_day(c.endsAt)}'),
            if (c.minutes > 0) _Fact(icon: Icons.timer_outlined, text: _s.t('compMinutes').replaceFirst('{n}', '${c.minutes}')),
            if (c.prize.isNotEmpty) _Fact(icon: Icons.workspace_premium_outlined, text: c.prize),
            _Fact(icon: Icons.groups_outlined, text: _s.t('compEntrants').replaceFirst('{n}', '${c.entrants}')),
            Builder(builder: (bc) => Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('share-competition'),
                onPressed: () => _share(bc, c),
                icon: const Icon(Icons.ios_share, size: 18),
                label: Text(_s.t('shareLabel')),
              ),
            )),
            const SizedBox(height: 16),
            if (c.joined) Chip(avatar: const Icon(Icons.check_circle, size: 18), label: Text(_s.t(c.mine == 'joined' ? 'compJoined' : 'quizHandedIn'))),
            if (c.kind == 'quiz' && c.mine == 'joined' && ph == CompPhase.open) Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(width: double.infinity, child: FilledButton.icon(key: const Key('start-quiz'), onPressed: () { Navigator.pop(sctx); _openQuiz(c); }, icon: const Icon(Icons.play_arrow), label: Text(_s.t('quizStart')))),
            ),
            if (c.kind != 'quiz' && c.joined && ph != CompPhase.soon) Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(width: double.infinity, child: FilledButton.icon(key: const Key('open-entry'), onPressed: () { Navigator.pop(sctx); _openEntry(c); },
                  icon: Icon(c.kind == 'lab' ? Icons.science_outlined : Icons.upload_outlined),
                  label: Text(_s.t(ph != CompPhase.open || (c.kind == 'project' && c.mine != 'joined') ? 'entSee' : c.kind == 'lab' ? 'entOpenLab' : 'entSendProject')))),
            ),
            if (c.joined && c.isTeam) _TeamBox(state: _s, source: widget.source, comp: c, share: _shareText),
            if (c.mine == 'joined' && ph != CompPhase.past) Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(key: const Key('leave-competition'), onPressed: () => _leave(sctx, c), icon: const Icon(Icons.logout, size: 18), label: Text(_s.t('compLeave'))),
            ),
            if (!c.joined && ph == CompPhase.open && !signedIn) Text(_s.t('signInToSee'), style: tt.bodyMedium),
            if (!c.joined && ph == CompPhase.open && signedIn) ...[
              if (!c.isTeam) SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () => _enter(c), icon: const Icon(Icons.flag), label: Text(_s.t('compEnter')))),
              if (c.isTeam) SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: () { Navigator.pop(sctx); _makeTeam(c); },
                icon: const Icon(Icons.group_add),
                label: Text(_s.t('compMakeTeam')),
              )),
            ],
            const SizedBox(height: 8),
            if (ph == CompPhase.soon) Text(_s.t('compSoonNote'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            if (ph != CompPhase.soon) Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(width: double.infinity, child: OutlinedButton.icon(
                onPressed: () { Navigator.pop(sctx); Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BoardPage(state: _s, source: widget.source, comp: c))); },
                icon: const Icon(Icons.leaderboard_outlined),
                label: Text(_s.t('compBoard')),
              )),
            ),
            // the details and the sponsors come after what a student came for
            CompMore(state: _s, source: widget.source, comp: c),
            FundBox(state: _s, desk: fundDesk(), competition: c.id, title: c.title, organizer: c.organizer, onSponsor: widget.onSponsor == null ? null : () { if (sctx.mounted) Navigator.pop(sctx); widget.onSponsor!(); }),
            const SizedBox(height: 8),
            // running a competition (its questions, judges, rounds and results) is big-screen work
            if (c.organizer) SizedBox(width: double.infinity, child: OutlinedButton.icon(
              key: const Key('comp-run'),
              onPressed: () { Navigator.pop(sctx); widget.openSite('#my/challenges', c.title); },
              icon: const Icon(Icons.tune),
              label: Text(_s.t('compRun')),
            )),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    int count(CompPhase p) => inPhase(_all, p, _now).length;
    final subjects = {for (final c in _all) if (c.subject.isNotEmpty) c.subject}.toList()..sort();
    final shown = _view == _CView.mine ? <Competition>[] : inPhase([for (final c in _all) if (_subject.isEmpty || c.subject == _subject) c], {_CView.open: CompPhase.open, _CView.soon: CompPhase.soon, _CView.past: CompPhase.past}[_view]!, _now);
    final mine = _all.where((c) => c.joined).toList();
    final List<Widget> body;
    if (_loading) {
      body = const [Loading()];
    } else if (_failed) {
      body = [LoadError(text: _s.t('compLoadError'), again: _s.t('retry'), onRetry: _load)];
    } else if (_view == _CView.mine) {
      body = [
        Text(_s.t('compMyEntries'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (mine.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_s.t('compNoEntries'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
        for (final c in mine) _CompCard(state: _s, comp: c, phase: c.phase(_now), now: _now, onTap: () => _detail(c)),
        const SizedBox(height: 14),
        Text(_s.t('compMyPrizes'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (_awards.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_s.t('compNoPrizes'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
        for (final a in _awards)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Icon(Icons.workspace_premium, color: cs.primary),
              title: Text(a.competition, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([if (a.place > 0) _s.t('compPlace').replaceFirst('{n}', '${a.place}'), if (a.prize.isNotEmpty) a.prize].join(' · ')),
            ),
          ),
        const SizedBox(height: 14),
        Text(_s.t('compCerts'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (_certs.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_s.t('compNoCerts'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
        for (final c in _certs)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Icon(c.isCompetition ? Icons.emoji_events : Icons.school, color: cs.primary),
              title: Text(_certName(c), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([if (c.place > 0) _s.t('compPlace').replaceFirst('{n}', '${c.place}'), if (c.team.isNotEmpty) c.team, if (c.issuedAt != null) _day(c.issuedAt), c.code].join(' · ')),
              trailing: shareUrlForCertificate(c.code) == null ? null : Builder(builder: (bc) => IconButton(
                key: Key('share-cert-${c.code}'),
                tooltip: _s.t('shareLabel'),
                icon: const Icon(Icons.ios_share),
                onPressed: () => _shareText(bc, '${_certName(c)}\n${shareUrlForCertificate(c.code)}', _certName(c)),
              )),
            ),
          ),
      ];
    } else if (shown.isEmpty) {
      body = [Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_s.t('compNone'), textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))))];
    } else {
      body = [for (final c in shown) _CompCard(state: _s, comp: c, phase: c.phase(_now), now: _now, onTap: () => _detail(c))];
    }
    void ask() => _ask(title: _s.t('compJoinTeam'), label: _s.t('compTeamCode'), button: _s.t('join'), go: widget.source.joinTeam, done: _s.t('compEntered'));
    final joinTeam = IconButton(key: const Key('join-team'), tooltip: _s.t('compJoinTeam'), icon: const Icon(Icons.group_add_outlined), onPressed: ask);
    return Scaffold(
      appBar: AppBar(title: Text(_s.t('compete')), actions: [joinTeam]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
          PageHero(
            icon: Icons.emoji_events_outlined, name: widget.source.isDemo ? '${_s.t('compete')} · ${_s.t('sample')}' : _s.t('compete'), title: _s.t('phCompete'), text: _s.t('phCompeteText'),
            actions: [if (widget.onSponsor != null) OutlinedButton.icon(key: const Key('open-sponsor'), onPressed: widget.onSponsor, icon: const Icon(Icons.volunteer_activism_outlined, size: 20), label: Text(_s.t('spTitle')))],
            figures: _loading || _failed ? const [] : [(count(CompPhase.open), _s.t('phOpenNow')), (_all.fold(0, (t, c) => t + c.entrants), _s.t('phEntries')), (subjects.length, _s.t('phSubjects'))],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final v in _CView.values)
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
                label: Text(_s.t({_CView.open: 'compOpen', _CView.soon: 'compSoon', _CView.past: 'compPast', _CView.mine: 'compMine'}[v]!)),
                selected: _view == v, onSelected: (_) { HapticFeedback.selectionClick(); setState(() => _view = v); })),
          ])),
          if (_view != _CView.mine && subjects.length > 1) SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final x in ['', ...subjects]) Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
              key: Key('comp-subject-$x'), label: Text(x.isEmpty ? _s.t('allSubjects') : x), selected: _subject == x, onSelected: (_) => setState(() => _subject = x))),
          ])),
          const SizedBox(height: 10),
          ...body,
        ]),
      ),
    );
  }
}

/// My team for one competition: its members (first name and initial), whether a coach has confirmed it, and the code that invites a friend.
class _TeamBox extends StatefulWidget {
  const _TeamBox({required this.state, required this.source, required this.comp, required this.share});
  final AppState state;
  final CompeteSource source;
  final Competition comp;
  final Future<void> Function(BuildContext, String, String) share;
  @override
  State<_TeamBox> createState() => _TeamBoxState();
}

class _TeamBoxState extends State<_TeamBox> {
  late final Future<CompTeam?> _team = widget.source.myTeam(widget.comp.id);

  @override
  Widget build(BuildContext context) {
    final s = widget.state, cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return FutureBuilder<CompTeam?>(
      future: _team,
      builder: (context, snap) {
        final team = snap.data;
        if (team == null) return const SizedBox.shrink();   // loading, alone, or it could not be read: the rest of the sheet still works
        final invite = s.t('compInviteText').replaceFirst('{team}', team.name).replaceFirst('{comp}', widget.comp.title).replaceFirst('{code}', team.code);
        return Card(
          key: const Key('team-box'),
          margin: const EdgeInsets.only(top: 8, bottom: 4),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s.t('compMyTeam')}: ${team.name}', style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(s.t('compMembers').replaceFirst('{n}', '${team.members.length}').replaceFirst('{m}', '${team.max}'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: 8),
              for (final m in team.members)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Icon(m.captain ? Icons.star : Icons.person_outline, size: 18, color: cs.primary),
                    const SizedBox(width: 8),
                    Flexible(child: Text(m.me ? '${m.name} (${s.t('compYou')})' : m.name)),
                    if (m.captain) Padding(padding: const EdgeInsets.only(left: 8), child: Text(s.t('compCaptain'), style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant))),
                  ]),
                ),
              if (team.needsConfirming) Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(s.t(team.confirmed ? 'compTeamConfirmed' : 'compTeamWaiting'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ),
              if (team.code.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Text('${s.t('compInviteCode')}: ${team.code}', style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
                  IconButton(
                    key: const Key('copy-team-code'),
                    tooltip: s.t('copyCode'),
                    icon: const Icon(Icons.copy, size: 20),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: team.code));
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('copied'))));
                    },
                  ),
                ]),
                Builder(builder: (bc) => FilledButton.tonalIcon(
                  key: const Key('invite-team'),
                  onPressed: () => widget.share(bc, invite, widget.comp.title),
                  icon: const Icon(Icons.ios_share, size: 18),
                  label: Text(s.t('compInvite')),
                )),
              ],
            ]),
          ),
        );
      },
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 8), Expanded(child: Text(text))]),
      );
}

class _CompCard extends StatelessWidget {
  const _CompCard({required this.state, required this.comp, required this.phase, required this.onTap, required this.now});
  final AppState state;
  final Competition comp;
  final CompPhase phase;
  final VoidCallback onTap;
  final DateTime now;

  /// "Ends in 3 days", "Opens tomorrow" or "Finished", so the page answers "how long do I have" at a glance.
  String _timeText() {
    String days(int d) => state.t(d <= 0 ? 'compToday' : d == 1 ? 'compTomorrow' : 'compInDays').replaceFirst('{n}', '$d');
    if (phase == CompPhase.past) return state.t('compFinished');
    if (phase == CompPhase.soon) return '${state.t('compOpensIn')} ${days(comp.startsAt!.difference(now).inDays)}';
    if (comp.endsAt == null) return '';
    return '${state.t('compEndsIn')} ${days(comp.endsAt!.difference(now).inDays)}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final accent = switch (phase) { CompPhase.open => kTutors, CompPhase.soon => const Color(0xFFB07A10), CompPhase.past => const Color(0xFF6B6B6B) };
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = Color.lerp(accent, dark ? Colors.white : Colors.black, dark ? .4 : .1)!;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(height: 4, color: accent),
            Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 46, height: 46,
                      decoration: BoxDecoration(color: accent.withValues(alpha: .14), borderRadius: BorderRadius.circular(14)),
                      child: Icon(comp.isTeam ? Icons.groups : Icons.emoji_events, color: ink, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(comp.title, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.25)),
                        const SizedBox(height: 3),
                        Text([if (comp.subject.isNotEmpty) comp.subject, '${_day(comp.startsAt)} – ${_day(comp.endsAt)}'].join(' · '), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      ]),
                    ),
                    if (comp.joined) Icon(Icons.check_circle, color: ink, semanticLabel: state.t('compJoined')),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Icon(phase == CompPhase.past ? Icons.flag_outlined : Icons.schedule, size: 16, color: ink),
                    const SizedBox(width: 6),
                    Expanded(child: Text(_timeText(), style: tt.labelLarge?.copyWith(color: ink, fontWeight: FontWeight.w700))),
                    Icon(Icons.groups_outlined, size: 16, color: cs.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text('${comp.entrants}', style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
                  ]),
                ]),
              ),
          ]),
      ),
    );
  }
}

enum _BView { people, teams, schools }

/// The public leaderboard of a competition. Names come shortened from the database, so a student shows as first name and initial.
class BoardPage extends StatefulWidget {
  const BoardPage({super.key, required this.state, required this.source, required this.comp});
  final AppState state;
  final CompeteSource source;
  final Competition comp;
  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  late Future<CompBoard> _f = widget.source.board(widget.comp.id);
  _BView _v = _BView.people;
  AppState get _s => widget.state;

  Color _medal(int rank, ColorScheme cs) => switch (rank) { 1 => const Color(0xFFD4A017), 2 => const Color(0xFF8E9AA6), 3 => const Color(0xFFB0703A), _ => cs.onSurfaceVariant };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.comp.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: FutureBuilder<CompBoard>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Loading();
          if (snap.hasError || snap.data == null) {
            return LoadError(text: _s.t('compLoadError'), again: _s.t('retry'), onRetry: () => setState(() => _f = widget.source.board(widget.comp.id)));
          }
          final b = snap.data!;
          final rows = switch (_v) { _BView.people => b.people, _BView.teams => b.teams, _BView.schools => b.schools };
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Wrap(spacing: 8, children: [
                for (final v in _BView.values)
                  ChoiceChip(label: Text(_s.t(switch (v) { _BView.people => 'compPeople', _BView.teams => 'compTeams', _BView.schools => 'compSchools' })), selected: _v == v, onSelected: (_) { HapticFeedback.selectionClick(); setState(() => _v = v); }),
              ]),
            ),
            Expanded(
              child: rows.isEmpty
                  ? Center(child: Text(_s.t('compNoBoard'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)))
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                      for (final r in rows)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          color: r.isMe ? cs.primary.withValues(alpha: .12) : null,
                          child: ListTile(
                            leading: Container(
                              width: 40, height: 40, alignment: Alignment.center,
                              decoration: BoxDecoration(color: _medal(r.rank, cs).withValues(alpha: .16), shape: BoxShape.circle),
                              child: r.rank <= 3 ? Icon(Icons.emoji_events, color: _medal(r.rank, cs), size: 22) : Text('${r.rank}', style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                            ),
                            title: Text(r.isMe ? '${r.name} (${_s.t('compYou')})' : r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: r.sub.isEmpty ? null : Text(r.sub, maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: Text(r.scoreText, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)),
                          ),
                        ),
                    ]),
            ),
          ]);
        },
      ),
    );
  }
}
