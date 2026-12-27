import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'parts.dart';

/// "Change my password": the one you have now, then the new one twice. The same lengths as when an account is made.
class PasswordPage extends StatefulWidget {
  const PasswordPage({super.key, required this.state, required this.user});
  final AppState state;
  final Profile user;
  @override
  State<PasswordPage> createState() => _PasswordPageState();
}

class _PasswordPageState extends State<PasswordPage> {
  final _now = TextEditingController(), _next = TextEditingController(), _again = TextEditingController();
  bool _show = false, _busy = false;
  String _error = '';
  AppState get s => widget.state;
  int get _least => widget.user.role == 'student' ? 6 : 8;

  @override
  void dispose() {
    for (final c in [_now, _next, _again]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _save() async {
    final wrong = _now.text.isEmpty ? 'pwNeedNow' : _next.text.length < _least ? (_least == 6 ? 'suNeedPass6' : 'suNeedPass8') : _next.text != _again.text ? 'suNotSame' : _next.text == _now.text ? 'pwSame' : null;
    if (wrong != null) return setState(() => _error = s.t(wrong));
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = ''; });
    try {
      await s.auth.changePassword(_now.text, _next.text);
      TextInput.finishAutofillContext();
      if (!mounted) return;
      toast(context, s.t('pwDone'));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (e) {
          AuthFailure(problem: AuthProblem.wrongLogin) => s.t('pwWrongNow'),
          AuthFailure(problem: AuthProblem.samePassword) => s.t('pwSame'),
          AuthFailure(problem: AuthProblem.notConnected) => s.t('notConnected'),
          _ => failText(s, e),
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget field(String k, TextEditingController c, String word, {String? help, String fill = AutofillHints.newPassword, bool last = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            key: Key('pw-$k'), controller: c, enabled: !_busy, obscureText: !_show, maxLength: 72, autocorrect: false, enableSuggestions: false, autofillHints: [fill],
            textInputAction: last ? TextInputAction.done : TextInputAction.next,
            onSubmitted: last ? (_) => _save() : null,
            decoration: InputDecoration(labelText: s.t(word), helperText: help, counterText: ''),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(s.t('pwChange'))),
      body: AutofillGroup(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
          field('now', _now, 'pwNow', fill: AutofillHints.password),
          field('next', _next, 'pwNext', help: s.t(_least == 6 ? 'suNeedPass6' : 'suNeedPass8')),
          field('again', _again, 'suAgain', last: true),
          CheckboxListTile(key: const Key('pw-show'), contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, value: _show, onChanged: _busy ? null : (v) => setState(() => _show = v ?? false), title: Text(s.t('pwShow'))),
          Text(s.t('pwOthers'), style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Semantics(liveRegion: true, child: Text(_error, key: const Key('pw-error'), style: TextStyle(color: cs.error, fontWeight: FontWeight.w600)))),
          const SizedBox(height: 16),
          FilledButton(key: const Key('pw-save'), onPressed: _busy ? null : _save, child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.t('pwChange'))),
        ]),
      ),
    );
  }
}
