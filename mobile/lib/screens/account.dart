import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../i18n.dart';
import '../services.dart';
import '../state.dart';

class AccountTab extends StatelessWidget {
  const AccountTab({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final u = state.user;
          return ListView(padding: const EdgeInsets.all(16), children: [
            if (u == null) SignInForm(state: state) else Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(u.fullName.isEmpty ? u.username : u.fullName),
                subtitle: Text('${state.t('signedInAs')} ${u.username} · ${u.role}'),
                trailing: TextButton(onPressed: state.signOut, child: Text(state.t('signOut'))),
              ),
            ),
            const SizedBox(height: 18),
            Text(state.t('language'), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            SegmentedButton<Lang>(
              showSelectedIcon: false,
              segments: [for (final l in Lang.values) ButtonSegment(value: l, label: Text(l.label, maxLines: 1, overflow: TextOverflow.ellipsis))],
              selected: {state.lang},
              onSelectionChanged: (v) => state.setLang(v.first),
            ),
            const SizedBox(height: 18),
            Text(state.t('theme'), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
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
          ]);
        },
      );
}

class SignInForm extends StatefulWidget {
  const SignInForm({super.key, required this.state});
  final AppState state;
  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  final _user = TextEditingController(), _pass = TextEditingController();
  String _error = '';
  bool _busy = false;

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
      TextField(controller: _pass, obscureText: true, textInputAction: TextInputAction.done, onSubmitted: (_) => _submit(), autofillHints: const [AutofillHints.password], decoration: InputDecoration(labelText: s.t('password'))),
      const SizedBox(height: 12),
      FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.t('signIn'))),
      if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error, key: const Key('signInError'), style: TextStyle(color: Theme.of(context).colorScheme.error), semanticsLabel: _error)),
    ]);
  }
}
