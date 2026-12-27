import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';

import '../brand.dart';
import '../theme.dart';
import '../config.dart';
import '../i18n.dart';
import '../lesson_record.dart' show canRecordLessons;
import '../models.dart';
import '../portfolio.dart' show hasPortfolio;
import '../services.dart';
import '../state.dart';
import '../explore_data.dart' show ExploreSource;
import 'blocked.dart';
import 'parts.dart' show failText, toast;
import 'notify_settings.dart';
import 'password.dart';
import 'preferences.dart';
import 'waiting.dart';

class AccountTab extends StatelessWidget {
  const AccountTab({super.key, required this.state, this.onSignedIn, this.openSite, this.openLink, this.people, this.onRecord});
  final VoidCallback? onRecord;
  final AppState state;
  /// Whom this person blocked; null hides that door.
  final ExploreSource? people;
  /// Opens a place of the app by its website address; null hides those doors.
  final void Function(String route)? openLink;
  /// Opens a website page inside the app (the privacy page); null hides the link.
  final void Function(String route, String title)? openSite;
  /// Called after a successful log in, so the app can take the person Home.
  final VoidCallback? onSignedIn;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final u = state.user;
          return ListView(padding: const EdgeInsets.all(16), children: [
            if (u == null)
              Card(
                clipBehavior: Clip.antiAlias,
                margin: EdgeInsets.zero,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    decoration: BoxDecoration(gradient: washOf(Theme.of(context).brightness)),
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const AskolarMark(size: 46),
                      const SizedBox(height: 14),
                      Text(state.t('signIn'), style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 6),
                      Text(state.t('signInHint'), style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.35)),
                      const SizedBox(height: 14),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        _WhoPill(icon: Icons.school_outlined, text: state.t('roleStudent')),
                        _WhoPill(icon: Icons.family_restroom_outlined, text: state.t('roleParent')),
                        _WhoPill(icon: Icons.fact_check_outlined, text: state.t('roleTeacher')),
                      ]),
                    ]),
                  ),
                  Padding(padding: const EdgeInsets.all(18), child: SignInForm(state: state, onDone: onSignedIn, openSite: openSite)),
                ]),
              )
            else
              _ProfileHeader(state: state, user: u),
            if (u != null) ...[const SizedBox(height: 12), _LinkedAccounts(state: state, me: u)],
            if (const {'student', 'pending'}.contains(u?.role) && openLink != null) ...[
              const SizedBox(height: 14),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(key: const Key('me-certificates'), leading: const Icon(Icons.workspace_premium_outlined), title: Text(state.t('compCerts')), trailing: const Icon(Icons.chevron_right), onTap: () => openLink!('#certificates')),
              ),
            ],
            if (openLink != null && (hasPortfolio(u) || canRecordLessons(u))) ...[
              const SizedBox(height: 14),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  if (u!.role == 'tutor') ListTile(key: const Key('me-earnings'), leading: const Icon(Icons.payments_outlined), title: Text(state.t('eaTitle')), trailing: const Icon(Icons.chevron_right), onTap: () => openLink!('#my/tutors/payments'))
                  else ListTile(key: const Key('me-portfolio'), leading: const Icon(Icons.badge_outlined), title: Text(state.t('poTitle')), trailing: const Icon(Icons.chevron_right), onTap: () => openLink!('#profile')),
                  if (onRecord != null && canRecordLessons(u)) ListTile(key: const Key('me-record'), leading: const Icon(Icons.videocam_outlined), title: Text(state.t('reTitle')), trailing: const Icon(Icons.chevron_right), onTap: onRecord),
                ]),
              ),
            ],
            const SizedBox(height: 14),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                key: const Key('me-preferences'),
                leading: const Icon(Icons.language),
                title: Text(state.t('langTheme')),
                subtitle: Text('${state.lang.label}, ${state.t(themeKey(state.themeMode))}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showPreferences(context, state),
              ),
            ),
            if (u != null || !AppConfig.live) ...[
              const SizedBox(height: 12),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  key: const Key('open-notify-settings'),
                  leading: const Icon(Icons.notifications_active_outlined),
                  title: Text(state.t('notifSettings')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotifySettingsPage(state: state))),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _PrivacyCard(key: ValueKey('privacy-${u?.id ?? ''}'), state: state, user: u, openSite: openSite, people: people),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(AppConfig.live ? Icons.cloud_done_outlined : Icons.cloud_off_outlined, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Flexible(child: Text(state.t(AppConfig.live ? 'connLive' : 'connDemo'), style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant))),
            ]),
          ]);
        },
      );
}

/// The privacy page, and asking for this account to be deleted: both app stores require that this can be started inside the app.
class _PrivacyCard extends StatefulWidget {
  const _PrivacyCard({super.key, required this.state, required this.user, this.openSite, this.people});
  final ExploreSource? people;
  final AppState state;
  final Profile? user;
  final void Function(String route, String title)? openSite;
  @override
  State<_PrivacyCard> createState() => _PrivacyCardState();
}

class _PrivacyCardState extends State<_PrivacyCard> {
  DateTime? _askedAt;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    if (widget.user != null) _load();
  }

  Future<void> _load() => _run(() async {});

  bool _making = false;
  /// Everything Askolar holds about this person, handed to the phone's own "save or send" sheet. The app keeps no copy.
  Future<void> _download(BuildContext row) async {
    final s = widget.state, who = widget.user!, box = row.findRenderObject();
    setState(() => _making = true);
    try {
      final text = await s.tools.myData(who);
      await s.sharer.shareText(text, name: 'askolar-${who.username}.json', type: 'application/json',
          origin: box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null);
    } catch (e) {
      if (mounted) toast(context, failText(s, e));
    } finally {
      if (mounted) setState(() => _making = false);
    }
  }

  /// Does [action], then reads again whether the request is open. A failure is shown in the card.
  Future<void> _run(Future<void> Function() action) async {
    final who = widget.user!;
    var problem = false;
    DateTime? asked = _askedAt;
    try {
      await action();
      asked = await widget.state.tools.deletionAskedAt(who);
    } catch (_) {
      problem = true;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _askedAt = asked;
      _problem = problem ? widget.state.t('deleteFailed') : null;
    });
  }

  Future<void> _ask() async {
    final note = await showDialog<String>(context: context, builder: (_) => _DeleteDialog(state: widget.state));
    if (note == null || !mounted) return;
    setState(() => _busy = true);
    await _run(() => widget.state.tools.askDeletion(widget.user!, note));
  }

  Future<void> _keep() async {
    setState(() => _busy = true);
    await _run(() => widget.state.tools.cancelDeletion(widget.user!));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.state.t;
    final asked = _askedAt;
    final cs = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.openSite != null)
          ListTile(
            key: const Key('check-certificate'),
            leading: const Icon(Icons.verified_outlined),
            title: Text(t('ccTitle')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => widget.openSite!('#verify', t('ccTitle')),
          ),
        if (widget.openSite != null)
          ListTile(
            key: const Key('open-help'),
            leading: const Icon(Icons.help_outline),
            title: Text(t('heTitle')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => widget.openSite!('#help', t('heTitle')),
          ),
        if (widget.openSite != null)
          ListTile(
            key: const Key('open-privacy'),
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(t('privacyPage')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => widget.openSite!('#privacy', t('privacyPage')),
          ),
        if (widget.user != null && widget.state.auth.hasPassword)
          ListTile(
            key: const Key('change-password'),
            leading: const Icon(Icons.password),
            title: Text(t('pwChange')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PasswordPage(state: widget.state, user: widget.user!))),
          ),
        if (widget.user != null && widget.people != null)
          ListTile(
            key: const Key('me-blocked'),
            leading: const Icon(Icons.block),
            title: Text(t('blTitle')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BlockedPage(state: widget.state, source: widget.people!))),
          ),
        if (widget.user != null)
          Builder(builder: (row) => ListTile(
                key: const Key('download-data'),
                leading: const Icon(Icons.download_outlined),
                title: Text(t('downloadData')),
                subtitle: _making ? Text(t('dataMaking')) : null,
                trailing: _making ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : null,
                enabled: !_making,
                onTap: () => _download(row),
              )),
        if (widget.user != null && asked == null)
          ListTile(key: const Key('ask-delete'), leading: const Icon(Icons.delete_outline), title: Text(t('askDelete')), enabled: !_busy, onTap: _ask),
        if (widget.user != null && asked != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('deleteAsked'), key: const Key('delete-asked')),
              const SizedBox(height: 4),
              Text('${t('askedOn')} ${MaterialLocalizations.of(context).formatMediumDate(asked.toLocal())}', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
              const SizedBox(height: 10),
              OutlinedButton(key: const Key('keep-account'), onPressed: _busy ? null : _keep, child: Text(t('keepAccount'))),
            ]),
          ),
        if (_problem != null)
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text(_problem!, style: TextStyle(color: cs.error))),
      ]),
    );
  }
}

/// Says what will happen before anything is sent; returns the note for the team (may be empty), or null on Cancel.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.state});
  final AppState state;
  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.state.t;
    return AlertDialog(
      title: Text(t('deleteMine')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t('deleteWarn')),
          const SizedBox(height: 14),
          TextField(key: const Key('delete-note'), controller: _note, maxLength: 500, minLines: 2, maxLines: 4, decoration: InputDecoration(labelText: t('deleteNote'), alignLabelWithHint: true)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('cancel'))),
        FilledButton(key: const Key('delete-send'), onPressed: () => Navigator.of(context).pop(_note.text.trim()), child: Text(t('sendRequest'))),
      ],
    );
  }
}

/// The accounts that signed in on this phone. Switching signs out and opens the sign-in form for that account, because nothing on the phone
/// holds a password or a login: only a username, a name and a role.
class _LinkedAccounts extends StatelessWidget {
  const _LinkedAccounts({required this.state, required this.me});
  final AppState state;
  final Profile me;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rows = state.linked.where((a) => a.username != me.username).toList();
    return Card(
      key: const Key('linked-accounts'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _SectionTitle(icon: Icons.switch_account_outlined, text: state.t('accountsHere')),
          const SizedBox(height: 6),
          for (final a in rows)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Row(children: [
                CircleAvatar(radius: 18, child: Text(a.initial, style: const TextStyle(fontWeight: FontWeight.w700))),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(a.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                ])),
                TextButton(key: Key('switch-${a.username}'), onPressed: () => _switch(context, a), child: Text(state.t('switchTo'))),
                IconButton(key: Key('forget-${a.username}'), tooltip: state.t('forgetAccount'), icon: const Icon(Icons.close), onPressed: () => _forget(context, a)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 2, bottom: 4),
            child: OutlinedButton.icon(key: const Key('add-account'), onPressed: () async { if (await mayLeaveAccount(context, state)) state.switchAccount(); }, icon: const Icon(Icons.person_add_alt_1_outlined), label: Text(state.t('addAccount'))),
          ),
          Padding(padding: const EdgeInsets.only(right: 8, bottom: 6), child: Text(state.t('accountsNote'), style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.35))),
        ]),
      ),
    );
  }

  Future<void> _switch(BuildContext context, LinkedAccount a) async {
    HapticFeedback.selectionClick();
    final m = ScaffoldMessenger.maybeOf(context);
    if (!await mayLeaveAccount(context, state)) return;
    state.switchAccount(a);
    m?.showSnackBar(SnackBar(content: Text('${state.t('enterPasswordFor')} ${a.label}')));
  }

  void _forget(BuildContext context, LinkedAccount a) {
    HapticFeedback.selectionClick();
    state.forgetAccount(a.username);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(state.t('forgotten'))));
  }
}

class _WhoPill extends StatelessWidget {
  const _WhoPill({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness, cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: cs.surface, border: Border.all(color: edgeOf(b)), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 16, color: cs.primary), const SizedBox(width: 6), Text(text, style: TextStyle(color: cs.onSurface, fontSize: 13, fontWeight: FontWeight.w600))]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(children: [
      Container(
        width: 32, height: 32,
        decoration: BoxDecoration(color: cs.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, size: 18, color: cs.primary),
      ),
      const SizedBox(width: 10),
      Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
    ]);
  }
}

/// Who is signed in, on the ink-blue block, with the role as a small badge and sign out one tap away.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.state, required this.user});
  final AppState state;
  final Profile user;
  @override
  Widget build(BuildContext context) {
    final name = user.fullName.isEmpty ? user.username : user.fullName;
    final role = roleLabel(state, user);
    return HeroCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 14, 16),
      child: Row(children: [
        CircleAvatar(radius: 28, backgroundColor: kYellow, child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: kInk))),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 19)),
          const SizedBox(height: 2),
          Text('${state.t('signedInAs')} ${user.username}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
          if (role.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: .1), borderRadius: BorderRadius.circular(20)),
              child: Text(role, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
        ])),
        TextButton(onPressed: () async { if (await mayLeaveAccount(context, state)) state.signOut(); }, child: Text(state.t('signOut'))),
      ]),
    );
  }
}

class SignInForm extends StatefulWidget {
  const SignInForm({super.key, required this.state, this.onDone, this.openSite});
  final AppState state;
  /// Opens the website's sign-up page inside the app; null hides that door.
  final void Function(String route, String title)? openSite;
  final VoidCallback? onDone;
  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  final _user = TextEditingController(), _pass = TextEditingController(), _passFocus = FocusNode();
  String _error = '';
  bool _busy = false, _showPass = false;

  @override
  void initState() {
    super.initState();
    final p = widget.state.takePrefill();   // from "Switch": that account's username, so only the password is left to type
    if (p != null && p.isNotEmpty) {
      _user.text = p;
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _passFocus.requestFocus(); });
    }
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = widget.state;
    if (_user.text.trim().isEmpty || _pass.text.isEmpty) return setState(() => _error = s.t('needBoth'));
    if (AppConfig.live && AppConfig.loginDomain.isEmpty && !_user.text.contains('@')) return setState(() => _error = s.t('noDomain'));
    setState(() { _busy = true; _error = ''; });
    try {
      await s.signIn(_user.text, _pass.text);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('${s.t('welcomeBack')}, ${s.user?.firstName ?? ''}!')));
      widget.onDone?.call();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = switch (e.problem) {
            AuthProblem.wrongLogin => s.t('wrongLogin'),
            AuthProblem.noProfile => s.t('noProfile'),
            AuthProblem.notConnected => s.t('notConnected'),
            AuthProblem.samePassword => s.t('pwSame'),
            AuthProblem.other => e.detail.isEmpty ? s.t('wrongLogin') : e.detail,
          });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (s.auth is DemoAuth) ...[
        Text(s.t('previewOpenAs'), style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final p in DemoAuth.people)
            ActionChip(
              key: Key('demo-${p.username}'),
              label: Text(s.t(p.schoolAdmin ? 'roleSchoolAdmin' : 'role${p.role[0].toUpperCase()}${p.role.substring(1)}')),
              onPressed: _busy ? null : () { _user.text = p.username; _pass.text = DemoAuth.password; _submit(); },
            ),
        ]),
        const SizedBox(height: 12),
      ],
      if (s.linked.isNotEmpty) ...[
        Text(s.t('accountsHere'), style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final a in s.linked)
            ActionChip(
              key: Key('recent-${a.username}'),
              avatar: CircleAvatar(child: Text(a.initial, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
              label: Text(a.label),
              onPressed: () { setState(() => _user.text = a.username); _passFocus.requestFocus(); },
            ),
        ]),
        const SizedBox(height: 12),
      ],
      TextField(controller: _user, autocorrect: false, enableSuggestions: false, textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.username], decoration: InputDecoration(labelText: s.t('username'))),
      const SizedBox(height: 12),
      TextField(controller: _pass, focusNode: _passFocus, obscureText: !_showPass, textInputAction: TextInputAction.done, onSubmitted: (_) => _submit(), autofillHints: const [AutofillHints.password], decoration: InputDecoration(labelText: s.t('password'), suffixIcon: IconButton(tooltip: s.t(_showPass ? 'hidePassword' : 'showPassword'), icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _showPass = !_showPass)))),
      const SizedBox(height: 12),
      FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.t('signIn'))),
      if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error, key: const Key('signInError'), style: TextStyle(color: Theme.of(context).colorScheme.error), semanticsLabel: _error)),
      const SizedBox(height: 4),
      TextButton(
        key: const Key('forgot'),
        onPressed: () => showDialog<void>(context: context, builder: (d) => AlertDialog(title: Text(s.t('forgotPassword')), content: SingleChildScrollView(child: Text(s.t('forgotText'))), actions: [TextButton(onPressed: () => Navigator.pop(d), child: Text(MaterialLocalizations.of(d).okButtonLabel))])),
        child: Text(s.t('forgotPassword')),
      ),
      if (widget.openSite != null) ...[
        const Divider(height: 20),
        Text(s.t('newHere'), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        OutlinedButton(key: const Key('sign-up'), onPressed: () => widget.openSite!('#signup', s.t('createAccount')), child: Text(s.t('createAccount'))),
      ],
    ]);
  }
}
