import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import 'learn.dart' show EmptyNote;

const rollStatuses = ['present', 'late', 'absent', 'excused'];

/// yyyy-mm-dd, the way the database keeps a day.
String dayKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Take the register: a section, a day, and one of four marks for each student. Saving goes through the database's own function,
/// which checks that the person teaches at that school and that the day is not in the future or more than 60 days ago.
class RollPage extends StatefulWidget {
  const RollPage({super.key, required this.state, required this.source, this.now, this.initialSection});
  final AppState state;
  final TeacherSource source;

  /// The section to open on, when the person came from its line in a report.
  final String? initialSection;

  /// The clock, for tests.
  final DateTime? now;
  @override
  State<RollPage> createState() => _RollPageState();
}

class _RollPageState extends State<RollPage> {
  late final DateTime _today;
  late DateTime _day;
  List<RollSection>? _sections;
  String _section = '';
  List<RollEntry> _rows = const [];
  bool _loading = true, _failed = false, _taken = false, _dirty = false, _saving = false;
  int _asked = 0; // only the newest request may fill the screen

  AppState get s => widget.state;
  DateTime get _yesterday => DateTime(_today.year, _today.month, _today.day - 1);

  @override
  void initState() {
    super.initState();
    // the database's "today" is the UTC date, and the website uses it too
    final n = (widget.now ?? DateTime.now()).toUtc();
    _today = DateTime(n.year, n.month, n.day);
    _day = _today;
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final me = s.user ?? const Profile(id: '', username: '', fullName: '', role: 'teacher');
      final sections = await widget.source.sections(me);
      if (!mounted) return;
      _sections = sections;
      if (sections.isEmpty) {
        setState(() => _loading = false);
        return;
      }
      _section = sections.any((x) => x.id == widget.initialSection) ? widget.initialSection! : sections.first.id;
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _load() async {
    final n = ++_asked;
    setState(() {
      _loading = true;
      _failed = false;
      _dirty = false;
    });
    try {
      final rows = await widget.source.roll(_section, dayKey(_day));
      if (!mounted || n != _asked) return;
      setState(() {
        _taken = rows.any((r) => r.status.isNotEmpty);
        // like the website: everyone starts as present, and the teacher changes who was not
        _rows = [for (final r in rows) r.status.isEmpty ? r.mark('present') : r];
        _loading = false;
      });
    } catch (_) {
      if (mounted && n == _asked) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  /// Asks before throwing away marks that were not saved.
  Future<bool> _mayLeave() async {
    if (!_dirty) return true;
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: Text(s.t('rollDiscard')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(s.t('rollStay'))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(s.t('rollLeave'))),
        ],
      ),
    );
    return yes == true;
  }

  Future<void> _pick({String? section, DateTime? day}) async {
    if (!await _mayLeave() || !mounted) return;
    HapticFeedback.selectionClick();
    if (section != null) _section = section;
    if (day != null) _day = day;
    await _load();
  }

  Future<void> _otherDay() async {
    final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(_today.year, _today.month, _today.day - 60), lastDate: _today);
    if (d != null && mounted) await _pick(day: DateTime(d.year, d.month, d.day));
  }

  void _set(RollEntry who, String status) {
    HapticFeedback.selectionClick();
    setState(() {
      _rows = [for (final r in _rows) r.userId == who.userId ? r.mark(status) : r];
      _dirty = true;
    });
  }

  void _allPresent() {
    HapticFeedback.selectionClick();
    setState(() {
      _rows = [for (final r in _rows) r.mark('present')];
      _dirty = true;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final n = await widget.source.saveRoll(_section, dayKey(_day), _rows);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _saving = false;
        _dirty = false;
        _taken = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('rollSaved').replaceFirst('{n}', '$n'))));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ActionFailure ? e.message : s.t('rollSaveError'))));
    }
  }

  Color _color(ColorScheme cs, String status) => switch (status) {
        'present' => cs.primary,
        'late' => atNight(cs.brightness, const Color(0xFFB07A10)),
        'absent' => cs.error,
        _ => atNight(cs.brightness, const Color(0xFF0E7490)),
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final sections = _sections;
    final ready = !_loading && !_failed && _rows.isNotEmpty;
    final label = '${_day.day}/${_day.month}/${_day.year}';

    Widget body;
    if (sections != null && sections.isEmpty) {
      body = Center(child: Padding(padding: const EdgeInsets.all(24), child: EmptyNote(s.t('rollNoSections'))));
    } else if (_failed) {
      body = Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          EmptyNote(s.t('rollLoadError')),
          TextButton(onPressed: sections == null ? _start : _load, child: Text(s.t('retry'))),
        ]),
      );
    } else if (sections == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final other = _day != _today && _day != _yesterday;
      body = ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        if (sections.length > 1)
          Wrap(spacing: 8, children: [
            for (final sec in sections)
              ChoiceChip(key: Key('roll-section-${sec.id}'), label: Text(sec.name), selected: sec.id == _section, onSelected: _saving ? null : (_) => _pick(section: sec.id)),
          ]),
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ChoiceChip(key: const Key('roll-today'), label: Text(s.t('rollToday')), selected: _day == _today, onSelected: _saving ? null : (_) => _pick(day: _today)),
          ChoiceChip(key: const Key('roll-yesterday'), label: Text(s.t('rollYesterday')), selected: _day == _yesterday, onSelected: _saving ? null : (_) => _pick(day: _yesterday)),
          ChoiceChip(key: const Key('roll-other'), avatar: const Icon(Icons.calendar_month, size: 18), label: Text(other ? label : s.t('rollOtherDay')), selected: other, showCheckmark: false, onSelected: _saving ? null : (_) => _otherDay()),
        ]),
        const SizedBox(height: 6),
        if (_loading)
          const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
        else if (_rows.isEmpty)
          EmptyNote(s.t('rollNoStudents'))
        else ...[
          Row(children: [
            Icon(_taken ? Icons.check_circle : Icons.radio_button_unchecked, size: 18, color: _taken ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Expanded(child: Text('$label · ${s.t(_taken ? 'rollTaken' : 'rollNotTaken')}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
          ]),
          const SizedBox(height: 8),
          Wrap(key: const Key('roll-counts'), spacing: 8, runSpacing: 6, children: [
            for (final status in rollStatuses)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: _color(cs, status).withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
                child: Text('${s.t(status)}: ${_rows.where((r) => r.status == status).length}', style: tt.labelMedium?.copyWith(color: _color(cs, status), fontWeight: FontWeight.w700)),
              ),
          ]),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(key: const Key('roll-all'), onPressed: _saving ? null : _allPresent, icon: const Icon(Icons.done_all), label: Text(s.t('rollAll'))),
          ),
          for (final r in _rows)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.name, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  Wrap(spacing: 6, children: [
                    for (final status in rollStatuses)
                      ChoiceChip(
                        key: Key('roll-${r.userId}-$status'),
                        label: Text(s.t(status)),
                        selected: r.status == status,
                        showCheckmark: false,
                        selectedColor: _color(cs, status).withValues(alpha: .24),
                        onSelected: _saving ? null : (_) => _set(r, status),
                      ),
                  ]),
                ]),
              ),
            ),
        ],
      ]);
    }

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _mayLeave() && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(s.t('attendance'))),
        body: body,
        bottomNavigationBar: !ready
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: FilledButton.icon(key: const Key('roll-save'), onPressed: _saving ? null : _save, icon: const Icon(Icons.check), label: Text(s.t('rollSave'))),
                ),
              ),
      ),
    );
  }
}
