import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../config.dart';
import '../schools.dart';
import '../sign_up.dart';
import '../state.dart';
import 'parts.dart';

const _icons = {'student': Icons.school_outlined, 'parent': Icons.family_restroom, 'teacher': Icons.account_balance_outlined, 'educator': Icons.edit_note, 'tutor': Icons.person_search_outlined, 'school': Icons.add_business_outlined};

/// "Who are you?", then one short form for that kind of person. It ends signed in, on Home.
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key, required this.state, required this.service, required this.schools, required this.openSite, required this.onDone, this.kind = '', this.school = '', this.code = ''});
  final AppState state;
  final SignUpService service;
  final SchoolDirectory schools;
  final void Function(String route, String title) openSite;
  /// Signed in: the page has closed itself.
  final VoidCallback onDone;
  /// Known already from the link or the button ("Bring your school"); empty asks.
  final String kind;
  /// A teacher who came from a school's own page.
  final String school;
  /// A student who came from a class link: its code is filled in.
  final String code;
  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  late String _kind = signUpKinds.contains(widget.kind) ? widget.kind : '';
  late String _school = widget.school;
  Future<List<School>>? _list;
  final _f = {for (final k in ['name', 'user', 'pass', 'again', 'code', 'grade', 'subject', 'sname', 'city', 'region', 'country', 'students', 'job', 'phone', 'email', 'message']) k: TextEditingController()};
  bool _alone = false, _show = false, _busy = false, _ownUser = false;
  String _error = '';
  AppState get s => widget.state;
  String _v(String k) => _f[k]!.text;

  @override
  void initState() {
    super.initState();
    _f['country']!.text = 'Ethiopia';
    _f['code']!.text = widget.code;
    if (_kind == 'teacher') _list = widget.schools.all();
    _f['name']!.addListener(_suggest);
  }

  @override
  void dispose() {
    for (final c in _f.values) { c.dispose(); }
    super.dispose();
  }

  /// A username from the name, until the person types one of their own.
  void _suggest() {
    if (_ownUser) return;
    final u = SignUpDraft.suggest(_v('name'));
    if (u != _v('user')) _f['user']!.text = u;
  }

  void _pick(String k) => setState(() {
        _kind = k;
        _error = '';
        if (k == 'teacher') _list ??= widget.schools.all();
      });

  SignUpDraft get _draft => SignUpDraft(kind: _kind, fullName: _v('name'), username: _v('user'), password: _v('pass'), again: _v('again'), alone: _alone, code: _v('code'), grade: _v('grade'), subject: _v('subject'), school: _school,
      schoolName: _v('sname'), city: _v('city'), region: _v('region'), country: _v('country'), students: _v('students'), job: _v('job'), phone: _v('phone'), email: _v('email'), message: _v('message'));

  Future<void> _send() async {
    final d = _draft, wrong = d.problem;
    if (wrong != null) return setState(() => _error = s.t(wrong));
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = ''; });
    try {
      final made = await widget.service.create(d);
      TextInput.finishAutofillContext();
      final done = made.role == 'pending' ? (_kind == 'school' ? 'suDone_school' : 'suDone_pending') : made.className.isNotEmpty ? 'suDone_class' : 'suDone_${made.role}';
      final text = s.t(done).replaceAll('{class}', made.className);
      try {
        await s.signIn(made.username, d.password);
      } catch (_) {
        // the account is there; only signing in did not work
        if (!mounted) return;
        toast(context, s.t('suMadeSignIn'));
        return Navigator.of(context).pop();
      }
      if (!mounted) return;
      HapticFeedback.lightImpact();
      toast(context, text);
      Navigator.of(context).pop();
      widget.onDone();
    } on SignUpRefused catch (e) {
      if (mounted) setState(() => _error = e.word != null ? s.t(e.word!) : e.message.isEmpty ? s.t('suTrouble') : e.message);
    } catch (e) {
      if (mounted) setState(() => _error = failText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        // back from the form goes to "who are you?", unless the kind came with the link
        canPop: _kind.isEmpty || widget.kind.isNotEmpty,
        onPopInvokedWithResult: (popped, _) { if (!popped) setState(() { _kind = ''; _error = ''; }); },
        child: Scaffold(
          appBar: AppBar(title: Text(s.t('createAccount'))),
          body: SafeArea(child: _kind.isEmpty ? _choose(context) : _form(context)),
        ),
      );

  Widget _choose(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
      HeroCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(s.t('suWho'), style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
        const SizedBox(height: 4),
        Text(s.t('suWhoWhy'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
      ])),
      const SizedBox(height: 14),
      for (final k in signUpKinds)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('kind-$k'),
            onTap: () => _pick(k),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                IconTile(_icons[k]!, size: 48),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('suKind_$k'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(s.t('suLine_$k'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.35)),
                ])),
                Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
              ]),
            ),
          ),
        ),
    ]);
  }

  Widget _form(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    const gap = SizedBox(height: 12);
    Widget field(String k, String word, {String? help, TextInputType? type, bool secret = false, List<String>? fill, int max = 80, int lines = 1, TextCapitalization caps = TextCapitalization.none, TextInputAction? next, List<TextInputFormatter>? only, ValueChanged<String>? on}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            key: Key('su-$k'), controller: _f[k], enabled: !_busy, obscureText: secret && !_show, keyboardType: type, autofillHints: fill, maxLength: max, minLines: lines, maxLines: secret ? 1 : lines == 1 ? 1 : 6,
            textCapitalization: caps, autocorrect: !(secret || k == 'user' || k == 'code'), enableSuggestions: !(secret || k == 'user' || k == 'code'), textInputAction: next ?? (lines > 1 ? null : TextInputAction.next), inputFormatters: only, onChanged: on,
            onSubmitted: k == 'again' ? (_) => _send() : null,
            decoration: InputDecoration(labelText: s.t(word), helperText: help == null ? null : s.t(help), helperMaxLines: 4, counterText: '',
                suffixIcon: k == 'pass' ? IconButton(tooltip: s.t('showPassword'), icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => _show = !_show)) : null),
          ),
        );
    Widget name([String? help]) => field('name', 'suName', help: help, fill: const [AutofillHints.name], caps: TextCapitalization.words);
    Widget code(String word, String help) => field('code', word, help: help, max: 20, caps: TextCapitalization.characters);
    return AutofillGroup(
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconTile(_icons[_kind]!, size: 48),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(s.t('suKind_$_kind'), style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
            const SizedBox(height: 2),
            Text(s.t('suLine_$_kind'), style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          ])),
        ]),
        const SizedBox(height: 18),
        if (_kind == 'student') ...[
          for (final (alone, word, line) in const [(false, 'suWithClass', 'suWithClassWhy'), (true, 'suAlone', 'suAloneWhy')])
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: _alone == alone ? cs.primary.withValues(alpha: .08) : null,
              clipBehavior: Clip.antiAlias,
              child: Semantics(
                inMutuallyExclusiveGroup: true,
                checked: _alone == alone,
                child: ListTile(
                  key: Key(alone ? 'su-alone' : 'su-class'),
                  leading: Icon(_alone == alone ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: cs.primary),
                  title: Text(s.t(word), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(s.t(line)),
                  onTap: _busy ? null : () => setState(() => _alone = alone),
                ),
              ),
            ),
          const SizedBox(height: 6),
          if (!_alone) code('classCode', 'suCodeHelp'),
        ],
        if (_kind == 'teacher') ...[
          FutureBuilder<List<School>>(
            future: _list,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator());
              if (snap.hasError) return LoadError(text: failText(s, snap.error!), again: s.t('retry'), onRetry: () => setState(() => _list = widget.schools.all()));
              // a sample school takes no real teachers
              final list = [for (final x in snap.data!) if (!x.demo || !AppConfig.live) x];
              if (list.isEmpty) return Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.t('suNoSchools')));
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String>(
                  key: const Key('su-school'), isExpanded: true, initialValue: list.any((x) => x.slug == _school) ? _school : null,
                  decoration: InputDecoration(labelText: s.t('suYourSchool')),
                  items: [for (final x in list) DropdownMenuItem(value: x.slug, child: Text([x.name, if (x.city.isNotEmpty) x.city].join(' · '), overflow: TextOverflow.ellipsis))],
                  onChanged: _busy ? null : (v) => setState(() => _school = v ?? ''),
                ),
              );
            },
          ),
          code('suTeacherCode', 'suTeacherCodeHelp'),
        ],
        if (_kind == 'school') ...[
          field('sname', 'suSchoolName', max: 120, caps: TextCapitalization.words, fill: const [AutofillHints.organizationName]),
          field('city', 'suCity', caps: TextCapitalization.words, fill: const [AutofillHints.addressCity]),
          field('region', 'suRegion', caps: TextCapitalization.words, fill: const [AutofillHints.addressState]),
          field('country', 'suCountry', max: 60, caps: TextCapitalization.words, fill: const [AutofillHints.countryName]),
          field('students', 'suStudents', max: 6, type: TextInputType.number, only: [FilteringTextInputFormatter.digitsOnly]),
          field('job', 'suJob', caps: TextCapitalization.sentences, fill: const [AutofillHints.jobTitle]),
          field('phone', 'suPhone', max: 40, type: TextInputType.phone, fill: const [AutofillHints.telephoneNumber]),
          field('email', 'suEmail', max: 120, type: TextInputType.emailAddress, fill: const [AutofillHints.email]),
          field('message', 'suMessage', max: 2000, lines: 3, caps: TextCapitalization.sentences),
        ],
        name(_kind == 'tutor' ? 'suNameTutor' : null),
        if (_kind == 'student') field('grade', 'suGrade', max: 20),
        if (const {'teacher', 'educator', 'tutor'}.contains(_kind)) field('subject', 'suSubject', max: 40, caps: TextCapitalization.sentences),
        field('user', 'suUser', help: 'suUserHelp', max: 24, fill: const [AutofillHints.newUsername], only: [
          TextInputFormatter.withFunction((_, v) { final t = SignUpDraft.cleanName(v.text); return t == v.text ? v : TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length)); }),
        ], on: (_) => _ownUser = true),
        field('pass', 'suPass', help: _kind == 'student' ? 'suNeedPass6' : 'suNeedPass8', max: 72, secret: true, fill: const [AutofillHints.newPassword]),
        field('again', 'suAgain', max: 72, secret: true, fill: const [AutofillHints.newPassword], next: TextInputAction.done),
        if (const {'student', 'parent', 'educator', 'tutor', 'school'}.contains(_kind)) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.t(_kind == 'student' ? 'suNote_student' : 'suNote_$_kind'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
        if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('su-error'), style: TextStyle(color: cs.error, fontWeight: FontWeight.w600)))),
        FilledButton(
          key: const Key('su-send'),
          onPressed: _busy ? null : _send,
          child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.t(_kind == 'school' ? 'suSendSchool' : 'suSend')),
        ),
        gap,
        TextButton(onPressed: () => widget.openSite('#privacy', s.t('privacyPage')), child: Text(s.t('privacyPage'))),
      ]),
    );
  }
}
