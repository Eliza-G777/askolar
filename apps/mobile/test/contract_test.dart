// The rules the website and the app both apply, checked against the shared examples in packages/contracts/rules.json
// (the website's side: tests/contracts/check_rules.mjs).
import 'dart:convert';
import 'dart:io';

import 'package:supademy_mobile/bar.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rules = jsonDecode(File('../../packages/contracts/rules.json').readAsStringSync()) as Map<String, dynamic>;
  List<Map<String, dynamic>> list(String rule, String key) => (rules[rule][key] as List).cast<Map<String, dynamic>>();

  test('the attendance rate is worked out as the website does', () {
    for (final e in list('attendanceRate', 'examples')) {
      final s = AttendanceSummary(present: e['present'] as int, late: e['late'] as int, absent: e['absent'] as int, excused: e['excused'] as int);
      expect(s.ratePercent, e['percent'], reason: '$e');
    }
  });

  test('a tutoring session has the limits the database enforces', () {
    final r = rules['sessions'] as Map<String, dynamic>;
    expect([sessionMinMinutes, sessionMaxMinutes, sessionMaxFeeMinor, sessionMaxDaysAhead, sessionMaxNote],
        [r['minMinutes'], r['maxMinutes'], r['maxFeeMinor'], r['maxDaysAhead'], r['maxNote']]);
  });

  test('a competition is soon, open or past as on the website', () {
    final now = DateTime(2026, 6, 1, 12);
    for (final e in list('competitionPhase', 'examples')) {
      final c = Competition(id: 'c', title: 'C', status: e['status'] as String,
          startsAt: now.add(Duration(minutes: e['starts'] as int)), endsAt: now.add(Duration(minutes: e['ends'] as int)));
      expect(c.phase(now).name, e['phase'], reason: '$e');
    }
  });

  test('each kind of person has the same places as on the website, in the same words', () {
    for (final c in list('bars', 'cases')) {
      final role = c['role'] as String?;
      final u = role == null ? null : Profile(id: 'x', username: 'x', fullName: 'X', role: role, schoolId: 's1', schoolAdmin: c['schoolAdmin'] == true);
      expect([for (final b in barFor(u)) tr(Lang.en, b.label)], c['labels'], reason: '${c['who']}');
    }
  });
}
