import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../levels.dart';
import '../models.dart';
import '../services.dart';
import '../share.dart';
import '../state.dart';
import 'parts.dart';
import 'sessions.dart' show shortDate;
import 'tutors.dart' show subjectLabel;

String certificateName(AppState s, Certificate c) {
  if (c.isCompetition) return c.title.isEmpty ? s.t('compete') : c.title;
  if (c.subjectId == 'all') return s.t('certScholar');
  return '${s.t('certLevel${c.level.clamp(1, 3)}')} · ${subjectLabel(s, c.subjectId)}';
}

/// My certificates: the level in each subject and what the next one asks, certificates to collect, and the ones I have.
class LevelsPage extends StatefulWidget {
  const LevelsPage({super.key, required this.state, required this.source, required this.openLabs, required this.openExams});
  final AppState state;
  final LevelSource source;
  final VoidCallback openLabs, openExams;
  @override
  State<LevelsPage> createState() => _LevelsPageState();
}

class _LevelsPageState extends State<LevelsPage> {
  late Future<(List<SubjectLevel>, List<Certificate>)> _data = _read();
  bool _busy = false;
  AppState get _s => widget.state;

  Future<(List<SubjectLevel>, List<Certificate>)> _read() async {
    final both = await Future.wait([widget.source.levels(), widget.source.mine()]);
    return (both[0] as List<SubjectLevel>, both[1] as List<Certificate>);
  }

  Future<void> _reload() async {
    final next = _read();
    setState(() { _data = next; });
    try { await next; } catch (_) {}
  }

  Future<void> _collect() async {
    setState(() => _busy = true);
    var said = _s.t('certCollected');
    try {
      await widget.source.collect();
      await _reload();
    } catch (e) {
      said = _s.t(isNetworkProblem(e) ? 'certNoNet' : 'certFailed');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said)));
  }

  String _next(SubjectLevel l) => switch (l.level) {
        0 => _s.t('lvNext1').replaceFirst('{n}', '${l.opened}').replaceFirst('{m}', '${l.labs}'),
        1 => _s.t('lvNext2').replaceFirst('{n}', '${l.done}').replaceFirst('{m}', '${l.labs}').replaceFirst('{p}', '${l.passed.clamp(0, 1)}'),
        2 => _s.t('lvNext3').replaceFirst('{p}', '${l.passed.clamp(0, 2)}').replaceFirst('{a}', '${l.best.round()}'),
        _ => _s.t('lvTop'),
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, bold = tt.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    return Scaffold(
      appBar: AppBar(title: Text(_s.t('compCerts'))),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder(
          future: _data,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done && !snap.hasData) return const Loading();
            if (snap.hasError) return ListView(children: [LoadError(text: _s.t('loadError'), again: _s.t('retry'), onRetry: _reload)]);
            final (levels, mine) = snap.data!;
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
              Text(_s.t('lvIntro'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              if (levels.any((l) => l.waiting(mine))) ...[
                const SizedBox(height: 12),
                Card(
                  color: cs.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Icon(Icons.workspace_premium, color: cs.onPrimaryContainer),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_s.t('certReady'), style: bold?.copyWith(color: cs.onPrimaryContainer))),
                      ]),
                      const SizedBox(height: 10),
                      FilledButton(key: const Key('collect-certificate'), onPressed: _busy ? null : _collect, child: Text(_s.t('certCollect'))),
                    ]),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(_s.t('lvBySubject'), style: bold),
              const SizedBox(height: 8),
              for (final l in levels)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(subjectLabel(_s, l.subject), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                        Text(l.level == 0 ? _s.t('lvNone') : _s.t('certLevel${l.level.clamp(1, 3)}'), style: tt.labelLarge?.copyWith(color: l.level == 0 ? cs.onSurfaceVariant : cs.primary)),
                      ]),
                      const SizedBox(height: 8),
                      ExcludeSemantics(child: LinearProgressIndicator(value: l.toNext, minHeight: 8, borderRadius: BorderRadius.circular(4))),
                      const SizedBox(height: 8),
                      Text(_next(l), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    ]),
                  ),
                ),
              Wrap(spacing: 8, runSpacing: 4, children: [
                OutlinedButton.icon(onPressed: widget.openLabs, icon: const Icon(Icons.science_outlined), label: Text(_s.t('openLabs'))),
                OutlinedButton.icon(onPressed: widget.openExams, icon: const Icon(Icons.edit_outlined), label: Text(_s.t('exams'))),
              ]),
              const SizedBox(height: 20),
              Text(_s.t('certEarned'), style: bold),
              if (mine.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_s.t('compNoCerts'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
              for (final c in mine)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.workspace_premium_outlined, color: cs.primary),
                  title: Text(certificateName(_s, c), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(c.code),
                  trailing: shareUrlForCertificate(c.code) == null ? null : Builder(builder: (at) => IconButton(
                        tooltip: _s.t('shareLabel'),
                        icon: const Icon(Icons.ios_share),
                        onPressed: () {
                          final box = at.findRenderObject() as RenderBox?;
                          _s.sharer.share('${certificateName(_s, c)}\n${shareUrlForCertificate(c.code)}', subject: certificateName(_s, c), origin: box == null ? null : box.localToGlobal(Offset.zero) & box.size);
                        },
                      )),
                ),
            ]);
          },
        ),
      ),
    );
  }
}

/// Is this certificate real? Anybody with its code can ask.
class CertificateCheckPage extends StatefulWidget {
  const CertificateCheckPage({super.key, required this.state, required this.source, this.code = ''});
  final AppState state;
  final LevelSource source;
  /// From a certificate's link: it is checked straight away.
  final String code;
  @override
  State<CertificateCheckPage> createState() => _CertificateCheckPageState();
}

class _CertificateCheckPageState extends State<CertificateCheckPage> {
  late final _code = TextEditingController(text: widget.code);
  bool _busy = false, _asked = false;
  String _error = '';
  CheckedCertificate? _found;
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    if (widget.code.isNotEmpty) _check();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_code.text.trim().isEmpty) return;
    setState(() { _busy = true; _asked = false; _error = ''; });
    CheckedCertificate? found;
    var error = '';
    try {
      found = await widget.source.check(_code.text);
    } catch (e) {
      error = failText(_s, e);
    }
    if (!mounted) return;
    setState(() { _busy = false; _asked = error.isEmpty; _error = error; _found = found; });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, x = _found, c = x?.certificate;
    return Scaffold(
      appBar: AppBar(title: Text(_s.t('ccTitle'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
        Text(_s.t('ccIntro'), style: TextStyle(color: cs.onSurfaceVariant)),
        const SizedBox(height: 14),
        TextField(
          key: const Key('cc-code'), controller: _code, textCapitalization: TextCapitalization.characters, autocorrect: false, enableSuggestions: false, maxLength: 40,
          onSubmitted: (_) => _check(), decoration: InputDecoration(labelText: _s.t('ccCode'), hintText: 'BRS-CHEM-2-AB12CD', counterText: '')),
        const SizedBox(height: 12),
        FilledButton(key: const Key('cc-check'), onPressed: _busy ? null : _check, child: Text(_s.t('ccCheck'))),
        const SizedBox(height: 16),
        if (_error.isNotEmpty) Semantics(liveRegion: true, child: Text(_error, style: TextStyle(color: cs.error))),
        if (_asked && c == null) Semantics(liveRegion: true, child: InfoBox(key: const Key('cc-none'), title: _s.t('ccNone'), icon: Icons.help_outline, child: Text(_s.t('ccNoneText')))),
        if (_asked && c != null) Semantics(
          liveRegion: true,
          child: InfoBox(
            key: const Key('cc-found'), title: _s.t('ccReal'), icon: Icons.verified_outlined,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x!.name, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(certificateName(_s, c), style: tt.titleSmall),
              const SizedBox(height: 6),
              Text([
                if (c.place > 0) _s.t('ccPlace').replaceFirst('{n}', '${c.place}'),
                if (c.team.isNotEmpty) c.team,
                if (c.issuedAt != null) shortDate(c.issuedAt!.toLocal()),
                c.code,
              ].join(' · '), style: TextStyle(color: cs.onSurfaceVariant)),
            ]),
          ),
        ),
      ]),
    );
  }
}
