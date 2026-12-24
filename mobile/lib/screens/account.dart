import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';

import '../brand.dart';
import '../config.dart';
import '../i18n.dart';
import '../services.dart';
import '../state.dart';

class AccountTab extends StatelessWidget {
  const AccountTab({super.key, required this.state, this.onSignedIn});
  final AppState state;
  /// Called after a successful log in, so the app can take the person Home.
  final VoidCallback? onSignedIn;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final u = state.user;
          return ListView(padding: const EdgeInsets.all(16), children: [
            if (u == null) Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [const AskolarMark(size: 34), const SizedBox(width: 10), Text(state.t('signIn'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))]),
              const SizedBox(height: 6),
              Text(state.t('signInHint'), style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 14),
              SignInForm(state: state, onDone: onSignedIn),
            ]))) else Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(u.fullName.isEmpty ? u.username : u.fullName),
                subtitle: Text('${state.t('signedInAs')} ${u.username} · ${u.role}'),
                trailing: TextButton(onPressed: state.signOut, child: Text(state.t('signOut'))),
              ),
            ),
            const SizedBox(height: 14),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(state.t('language'), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            SegmentedButton<Lang>(
              showSelectedIcon: false,
              segments: [for (final l in Lang.values) ButtonSegment(value: l, label: Text(l.shortLabel, maxLines: 1, overflow: TextOverflow.ellipsis))],
              selected: {state.lang},
              onSelectionChanged: (v) => state.setLang(v.first),
            ),
            ]))),
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(state.t('theme'), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: ThemeMode.system, label: Text(state.t('themeSystem'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ButtonSegment(value: ThemeMode.light, label: Text(state.t('themeLight'))),
                ButtonSegment(value: ThemeMode.dark, label: Text(state.t('themeDark'))),
              ],
              selected: {state.themeMode},
              onSelectionChanged: (v) => state.setTheme(v.first),
            ),
            ]))),
          ]);
        },
      );
}

class SignInForm extends StatefulWidget {
  const SignInForm({super.key, required this.state, this.onDone});
  final AppState state;
  final VoidCallback? onDone;
  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  final _user = TextEditingController(), _pass = TextEditingController();
  String _error = '';
  bool _busy = false, _showPass = false;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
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
      TextField(controller: _user, autocorrect: false, enableSuggestions: false, textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.username], decoration: InputDecoration(labelText: s.t('username'))),
      const SizedBox(height: 12),
      TextField(controller: _pass, obscureText: !_showPass, textInputAction: TextInputAction.done, onSubmitted: (_) => _submit(), autofillHints: const [AutofillHints.password], decoration: InputDecoration(labelText: s.t('password'), suffixIcon: IconButton(tooltip: s.t(_showPass ? 'hidePassword' : 'showPassword'), icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _showPass = !_showPass)))),
      const SizedBox(height: 12),
      FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.t('signIn'))),
      if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error, key: const Key('signInError'), style: TextStyle(color: Theme.of(context).colorScheme.error), semanticsLabel: _error)),
    ]);
  }
}
