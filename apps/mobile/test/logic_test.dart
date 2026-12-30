import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:supademy_mobile/bar.dart';
import 'package:supademy_mobile/handoff.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/remote_config.dart';
import 'package:supademy_mobile/routes.dart';
import 'package:supademy_mobile/screens/learn.dart' show learnViewNames;
import 'package:supademy_mobile/sims.dart';
import 'package:supademy_mobile/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Book b(String id, {String kind = 'textbook', String subject = 'physics', String grade = '11', String country = 'ET', String url = 'https://x.org/a', String title = 'T', String note = ''}) =>
    Book(id: id, kind: kind, subject: subject, grade: grade, title: title, url: url, country: country, note: note);

void moreLabTests() {
  group('more labs', () {
    test('every simulation that runs in the app is in the catalogue', () {
      final ids = {for (final x in parseSims(File('assets/sims.json').readAsStringSync())) x.id};
      expect(Sim.nativeIds.length, 11);
      expect(ids.containsAll(Sim.nativeIds), isTrue);
    });
    test('Ohm: V = I x R and P = V x I', () {
      const m = OhmModel(volts: 12, ohms: 4);
      expect(m.amps, 3);
      expect(m.watts, 36);
      expect(m.brightness, 1);
      expect(const OhmModel(volts: 1, ohms: 100).brightness, lessThan(.01));
    });
    test('forces: friction must be beaten, and friction never pushes backwards', () {
      const stuck = ForceModel(mass: 10, push: 20, friction: .5);
      expect(stuck.net, lessThan(0));
      expect(stuck.nextSpeed(0, .1), 0);
      const go = ForceModel(mass: 2, push: 10, friction: 0);
      expect(go.acceleration, 5);
      expect(go.nextSpeed(1, .2), closeTo(2, 1e-9));
      expect(stuck.nextSpeed(.5, 10), 0);
    });
    test('unit circle values and the missing tangent', () {
      expect(const AngleModel(30).sine, closeTo(.5, 1e-9));
      expect(const AngleModel(60).cosine, closeTo(.5, 1e-9));
      expect(const AngleModel(45).tangent, closeTo(1, 1e-9));
      expect(const AngleModel(90).tangent, isNull);
    });
    test('dice: chances add up, and a seeded roll tallies', () {
      var sum = 0.0;
      for (var s = 2; s <= 12; s++) { sum += DiceModel.chanceOf(s); }
      expect(sum, closeTo(1, 1e-9));
      expect(DiceModel.chanceOf(7), closeTo(6 / 36, 1e-9));
      expect(DiceModel.chanceOf(2), closeTo(1 / 36, 1e-9));
      final d = DiceModel(Random(3))..roll(500);
      expect(d.rolls, 500);
      expect(d.tally.fold<int>(0, (a, b) => a + b), 500);
      expect(d.seen(7), greaterThan(.1));
      d.clear();
      expect(d.rolls, 0);
    });
    test('pH: acid, neutral and base, and ten times less hydrogen per step', () {
      expect(const PhModel(2).kind, 'acid');
      expect(const PhModel(7).kind, 'neutral');
      expect(const PhModel(12).kind, 'base');
      expect(const PhModel(3).hydrogen / const PhModel(4).hydrogen, closeTo(10, 1e-6));
      expect(const PhModel(3).litmus, 'red');
      expect(const PhModel(9).litmus, 'blue');
      expect(const PhModel(0).indicator, 0xE53935);
    });
    test('graph transformer moves, stretches and flips', () {
      const base = CurveModel();
      expect(base.y(3), 9);
      expect(const CurveModel(a: -2).y(3), -18);
      expect(const CurveModel(h: 1, k: 2).y(3), 6);
      expect(const CurveModel(base: BaseCurve.absolute, b: 2).y(-1.5), 3);
    });
    test('predators and prey: both stay positive and the history is capped', () {
      final m = PredatorPreyModel();
      var lowest = m.prey;
      for (var i = 0; i < 2000; i++) {
        m.step(.03);
        if (m.prey < lowest) lowest = m.prey;
      }
      expect(lowest, greaterThan(15), reason: 'a gentle cycle, not a crash');
      expect(m.prey, greaterThan(0));
      expect(m.predators, greaterThan(0));
      expect(m.history.length, lessThanOrEqualTo(400));
      m.reset();
      expect(m.history.length, 1);
    });
    test('titration: strong acid with strong base', () {
      expect(const TitrationModel(0).ph, closeTo(1, 1e-9));
      expect(const TitrationModel(25).ph, 7);
      expect(const TitrationModel(25).atEndpoint, isTrue);
      expect(const TitrationModel(50).ph, closeTo(12.52, .01));
      expect(const TitrationModel(30).pink, isTrue);
      expect(const TitrationModel(10).pink, isFalse);
    });
    test('equations: 2 H2 + O2 -> 2 H2O is balanced, 1 1 1 is not; every puzzle can be solved', () {
      final p = EquationPuzzle.all().first;
      expect(p.balanced, isFalse);
      p.bump(0, 1);
      p.bump(2, 1);
      expect(p.balanced, isTrue);
      expect(p.count(true)['H'], 4);
      p.bump(0, -5);
      expect(p.coeff[0], 1);
      for (final q in EquationPuzzle.all()) {
        var found = false;
        for (var a = 1; a <= 9 && !found; a++) {
          for (var b = 1; b <= 9 && !found; b++) {
            for (var c = 1; c <= 9 && !found; c++) {
              for (var d = 1; d <= (q.species.length > 3 ? 9 : 1) && !found; d++) {
                final v = [a, b, c, d];
                for (var i = 0; i < q.species.length; i++) { q.coeff[i] = v[i]; }
                found = q.balanced;
              }
            }
          }
        }
        expect(found, isTrue, reason: q.species.map((x) => x.formula).join(' '));
      }
    });
  });
}

void familyTests() {
  group('family', () {
    test('a child line skips empty parts', () {
      const c = Child(id: '1', name: 'Liya Tesfaye', grade: '11', school: 'Tana', section: '');
      expect(c.line('Grade'), 'Grade 11 · Tana');
      expect(c.initial, 'L');
      expect(c.firstName, 'Liya');
    });
    test('child_overview JSON becomes an overview', () {
      final o = ChildOverview.fromJson({
        'attendance': {'present': 18, 'late': 2, 'absent': 1, 'excused': 1},
        'absences': [{'day': '2026-12-01', 'status': 'absent', 'note': 'Sick'}],
        'report_cards': [{'term_id': 't1', 'term': 'Term 1', 'published_at': '2026-11-20T10:00:00Z'}],
        'classes': [{'name': 'Physics', 'percent': 87.6}, {'name': 'Chemistry', 'percent': null}],
        'labs_completed': 7,
        'certificates': 1,
        'exams': [{'title': 'Unit test', 'percent': 70, 'passed': true, 'at': '2026-11-02T08:00:00Z'}],
      });
      expect(o.attendance.ratePercent, 91);
      expect(o.absences.single.note, 'Sick');
      expect(o.reports.single.name, 'Term 1');
      expect(o.classes.first.percent, 88);
      expect(o.classes.last.percent, isNull);
      expect(o.labs, 7);
      expect(o.exams.single.passed, isTrue);
    });
    test('an empty overview is safe', () {
      final o = ChildOverview.fromJson(const {});
      expect(o.attendance.total, 0);
      expect(o.reports, isEmpty);
    });
  });
}

const _site = 'https://supademy.netlify.app';
RouteTable _table() => RouteTable.parse(File('assets/routes.json').readAsStringSync(), siteUrl: _site);

Profile who(String role, {bool admin = false, String school = ''}) => Profile(id: role, username: role, fullName: role, role: role, schoolId: school, schoolAdmin: admin);

void barTests() {
  group('the role-based bar', () {
    List<String> keys(Profile? u) => [for (final b in barFor(u)) b.key];
    test('each kind of person gets five places, Home first and Me last', () {
      expect(keys(null), ['home', 'learn', 'labs', 'tutors', 'signIn']);
      expect(keys(who('student')), ['home', 'learn', 'labs', 'tutors', 'me']);
      expect(keys(who('parent')), ['home', 'family', 'tutors', 'school', 'me']);
      expect(keys(who('teacher', school: 's1')), ['home', 'classes', 'marking', 'school', 'me']);
      expect(keys(who('tutor')), ['home', 'requests', 'schedule', 'messages', 'me']);
      expect(keys(who('teacher', admin: true, school: 's1')), ['home', 'people', 'notices', 'reports', 'me']);
      expect(keys(who('admin')), ['home', 'people', 'notices', 'reports', 'me']);
    });
    test('a teacher with no school, a pending account and an educator still get a bar', () {
      expect(keys(who('educator')), ['home', 'classes', 'marking', 'school', 'me']);
      expect(keys(who('pending')), ['home', 'learn', 'labs', 'tutors', 'me']);
      expect(barFor(who('teacher')).last.kind, BarKind.account);
      expect(barFor(who('teacher'))[3].route, '#schools');
      expect(barFor(who('teacher', school: 's1'))[3].route, '#my/school');
    });
    test('the places that are not built yet open their page of the website', () {
      final routes = {for (final role in ['tutor', 'parent']) for (final b in barFor(who(role)) .where((b) => b.kind == BarKind.site)) b.key: b.route};
      expect(routes.containsKey('requests'), isFalse);   // the app has its own requests and messages screens
      expect(routes.containsKey('messages'), isFalse);
      expect(barFor(who('tutor'))[1].kind, BarKind.inbox);
      expect(barFor(who('tutor'))[3].kind, BarKind.chats);
      expect(routes.containsKey('schedule'), isFalse);   // and its own Schedule
      expect(barFor(who('tutor'))[2].kind, BarKind.schedule);
      expect(routes.containsKey('tutors'), isFalse);   // the app has its own Tutors screens
      for (final u in [null, who('student'), who('parent')]) {
        final b = barFor(u).firstWhere((b) => b.key == 'tutors');
        expect(b.kind, BarKind.tutors);
        expect(b.route, '#tutors');   // what Share hands out
      }
      for (final u in [null, who('student'), who('parent'), who('teacher'), who('tutor'), who('teacher', admin: true), who('admin')]) {
        for (final b in barFor(u).where((b) => b.kind == BarKind.site)) {
          expect(b.route, startsWith('#'), reason: b.key);
        }
      }
    });
    test('every label is one short word in English, Amharic and Afaan Oromoo', () {
      final seen = <String>{};
      for (final u in [null, who('student'), who('parent'), who('teacher', school: 's'), who('tutor'), who('teacher', admin: true), who('admin')]) {
        for (final b in barFor(u)) {
          seen.add(b.label);
          expect(hasAllLanguages(b.label), isTrue, reason: b.label);
          for (final l in Lang.values) {
            final t = tr(l, b.label);
            expect(t.trim(), isNotEmpty);
            // 'Sign in' is two words in English only; every other label is one.
            if (!(b.key == 'signIn' && l == Lang.en)) expect(t.contains(RegExp(r'\s')), isFalse, reason: '${b.label} in ${l.name}: $t');
            expect(t.length, lessThanOrEqualTo(12), reason: '${b.label} in ${l.name}: $t');
          }
        }
      }
      expect(seen.length, 16);
    });
    test('the same place is never listed twice in one bar, and the signature tells bars apart', () {
      for (final u in [null, who('student'), who('parent'), who('teacher'), who('tutor'), who('teacher', admin: true)]) {
        final k = keys(u);
        expect(k.toSet().length, k.length);
      }
      expect(barSignature(barFor(null)) == barSignature(barFor(who('student'))), isFalse);
      expect(barSignature(barFor(who('student'))) == barSignature(barFor(who('pending'))), isTrue);
    });
  });
}

void routeTests() {
  group('the shared route table', () {
    final t = _table();
    final raw = jsonDecode(File('assets/routes.json').readAsStringSync()) as Map<String, dynamic>;

    test('is the website\'s own table, and every sample opens its own line first', () {
      expect(t.entries.length, greaterThan(60));
      for (var i = 0; i < t.entries.length; i++) {
        final e = t.entries[i];
        final l = t.resolve(e.sample);
        expect(l, isNotNull, reason: e.sample);
        expect(identical(l!.entry, e), isTrue, reason: '${e.sample} should open ${e.page}, not ${l.entry?.page}');
      }
      expect(t.entries.last.page, 'subject');
    });

    test('names only screens and views that the app has', () {
      const apps = {'look', 'sponsor', 'course-edit', 'read', 'public-profile', 'project', 'lab-report', 'person-stories', 'story-form', 'ai-studio', 'help', 'tutoring-steps', 'exam-edit', 'exam-results', 'students', 'student', 'portfolio', 'earnings', 'class-room', 'gradebook', 'certificate-check', 'join-class', 'tutor-chats', 'sign-up', 'my-school', 'explore', 'club', 'story', 'home', 'labs', 'learn', 'books', 'account', 'compete', 'competition', 'notifications', 'tutors', 'tutor', 'tutor-courses', 'tutor-course', 'course-places', 'course', 'certificates', 'schools', 'school-site', 'teaching-courses', 'tutor-requests', 'tutor-inbox', 'family-school', 'marking', 'school-notices', 'school-people', 'school-reports'};
      expect((raw['native'] as List).toSet(), apps);
      for (final e in t.entries) { if (e.app != null) expect(apps, contains(e.app), reason: e.page); }
      expect((raw['views'] as List).cast<String>(), learnViewNames);
      for (final e in t.entries) { if (e.view != null) expect(learnViewNames, contains(e.view), reason: e.page); }
    });

    test('a school\'s old address, Explore and a class open app screens', () {
      expect((t.resolve('#academy/tana-demo')?.app, t.resolve('#academy/tana-demo')?.args['slug']), ('school-site', 'tana-demo'));
      expect(t.resolve('#explore')?.app, 'explore');
      expect((t.resolve('#class-c1')?.app, t.resolve('#class-c1')?.args['id']), ('class-room', 'c1'));
    });

    test('reads every way of writing the same address', () {
      for (final a in ['#competition/cup-2026-r1', '/#competition/cup-2026-r1', 'competition/cup-2026-r1', '$_site/#competition/cup-2026-r1', 'https://SupaDemy.netlify.app/#competition/cup-2026-r1', 'askolar://competition/cup-2026-r1', 'askolar:///competition/cup-2026-r1']) {
        final l = t.resolve(a);
        expect(l?.route, 'competition/cup-2026-r1', reason: a);
        expect(l?.app, 'competition', reason: a);
        expect(l?.args['id'], 'cup-2026-r1', reason: a);
      }
      expect(t.resolve('$_site/')?.app, 'home');
      expect(t.resolve('#')?.route, 'home');
      expect(t.resolve('supademy://home')?.app, 'home');
      expect(t.resolve('askolar://home')?.app, 'home');
      expect(t.resolve('askolar://verify-ABC')?.route, 'verify-ABC');   // capitals survive
      expect(t.resolve('ASKOLAR://#help')?.route, 'help');
    });

    test('refuses anything that is not a safe address of ours', () {
      for (final a in ['', '   ', 'https://evil.example/#competition/cup-2026-r1', 'http://supademy.netlify.app.evil.example/#help', 'https://supademy.netlify.app@evil.example/#help', 'javascript:alert(1)', 'file:///etc/passwd', 'intent://x#Intent;end', '#a b', '#a?b=c', '#<script>', '#${'a' * 300}', 'tel:+251911000000']) {
        expect(t.resolve(a), isNull, reason: a);
      }
    });

    test('sends each kind of address to the right place', () {
      AppLink l(String r) => t.resolve(r)!;
      expect(l('#my/home/notifications').app, 'notifications');
      expect(l('#my/home/settings').app, 'account');
      expect(l('#my/family/child').app, 'learn');
      expect(l('#my/family/school').app, 'family-school');
      expect(l('#my/academy/marking').app, 'marking');
      expect(l('#my/school/notices').app, 'school-notices');
      expect(l('#my/school/people').app, 'school-people');
      expect(l('#my/school/reportcards').app, 'school-reports');
      expect(l('#my/academy/calendar').view, 'calendar');
      expect(l('#my/academy/reportcards').view, 'reports');
      expect(l('#my/tutors/places').app, 'course-places');
      expect(l('#tutor-course/0b9f6a52-1111-4222-8333-444455556666').args['id'], '0b9f6a52-1111-4222-8333-444455556666');
      expect(l('#my/tutors/courses').app, 'teaching-courses');
      expect(l('#my/tutors/studio').app, isNull);
      expect(l('#my/tutors/places').entry?.page, 'my');
      expect(l('#exams').view, 'exams');
      expect(l('#exam-abc').args['id'], 'abc');
      expect(l('#exam-builder').entry?.page, 'subject');   // not an exam id
      expect(l('#lectures/2026-01-05').args['from'], '2026-01-05');
      expect(l('#competitions/soon').args['tab'], 'soon');
      expect(l('#competition/cup-2026-r1/play').app, 'competition');
      expect(l('#tutor/meseret').app, 'tutor');
      expect(l('#tutor/meseret').args['username'], 'meseret');
      expect(l('#tutors').app, 'tutors');
      expect(l('#my/tutors').app, 'tutors');
      expect(l('#my/tutors/mine').app, 'tutor-requests');
      expect(l('#my/tutors/requests').app, 'tutor-inbox');
      expect(l('#my/tutors/profile').app, isNull);   // the rest of a tutor's pages stay on the website
      expect(l('#tutor-course/0b9f6a52-1111-4222-8333-444455556666').args['id'], '0b9f6a52-1111-4222-8333-444455556666');
      expect(l('#lesson-0b9f6a52-1111-4222-8333-444455556666-0b9f6a52-1111-4222-8333-444455556666').args['lesson'], '0b9f6a52-1111-4222-8333-444455556666');
      expect(l('#titration-lab').entry?.page, 'subject');
      expect(l('#library').app, 'books');
      expect(l('#some/unknown/place').entry, isNull);   // unknown: the website decides
    });
  });
}


void oneSignInTests() {
  const site = 'supademy.netlify.app';
  const project = 'https://abc123.supabase.co';
  Map<String, Object?> session({int exp = 5000, String token = 'tok.en.value', String refresh = ''}) =>
      sessionForPage(accessToken: token, expiresAt: exp, user: {'id': 'u1'}, nowSeconds: 1000)..['refresh_token'] = refresh;

  group('one sign-in', () {
    test('the page keeps its login under the key the website\'s login library reads', () {
      expect(pageStorageKey(project), 'sb-abc123-auth-token');
    });
    test('only our own https pages may be given the login', () {
      expect(isOurPage(Uri.parse('https://supademy.netlify.app/#my/learn'), site), isTrue);
      expect(isOurPage(Uri.parse('https://supademy.netlify.app:443/x'), site), isTrue);
      expect(isOurPage(Uri.parse('http://supademy.netlify.app/'), site), isFalse);
      expect(isOurPage(Uri.parse('https://evil.example/'), site), isFalse);
      expect(isOurPage(Uri.parse('https://supademy.netlify.app.evil.example/'), site), isFalse);
      expect(isOurPage(Uri.parse('https://supademy.netlify.app@evil.example/'), site), isFalse);
      expect(isOurPage(Uri.parse('https://user@supademy.netlify.app/'), site), isFalse);
      expect(isOurPage(Uri.parse('https://supademy.netlify.app:8443/'), site), isFalse);
      expect(isOurPage(Uri.parse('file:///supademy.netlify.app/'), site), isFalse);
    });
    test('the page gets the access token and an empty refresh token, never the refresh token', () {
      final s = session();
      expect(s['refresh_token'], '');
      expect(s['access_token'], 'tok.en.value');
      expect(s['expires_in'], 4000);
      expect(s['expires_at'], 5000);
    });
    test('the script is made only for our pages, a Supabase address and a token with time left', () {
      final page = Uri.parse('https://supademy.netlify.app/');
      String? make(Uri p, {String url = project, Map<String, Object?>? s, int now = 1000}) =>
          handoffScript(p, siteHost: site, supabaseUrl: url, session: s ?? session(), nowSeconds: now);
      final js = make(page)!;
      expect(js, contains('"sb-abc123-auth-token"'));
      expect(js, contains('tok.en.value'));
      expect(js, contains('localStorage.setItem'));
      expect(make(Uri.parse('https://evil.example/')), isNull);
      expect(make(Uri.parse('http://supademy.netlify.app/')), isNull);
      expect(make(page, url: 'https://evil.example'), isNull);
      expect(make(page, url: ''), isNull);
      expect(make(page, now: 4990), isNull, reason: 'under a minute left');
      expect(make(page, now: 6000), isNull, reason: 'already expired');
      expect(make(page, s: session(refresh: 'r1')), isNull, reason: 'a refresh token must never reach a page');
      expect(make(page, s: session(token: '')), isNull);
    });
    test('a token with quotes, backslashes and script tags stays inside its string', () {
      const nasty = 'a"b\\c</script><b>\u2028';
      final js = handoffScript(Uri.parse('https://supademy.netlify.app/'), siteHost: site, supabaseUrl: project, session: session(token: nasty), nowSeconds: 1000)!;
      expect(js.contains('\u2028'), isFalse, reason: 'the line separator is escaped');
      expect(js, contains(r'a\"b\\c</script><b>\u2028'));
      expect(js.indexOf('"access_token":"a\\"b'), greaterThan(0));
    });
    test('a page of ours gets the language, theme and data saving of the app; no other page does', () {
      final js = lookScript(Uri.parse('https://supademy.netlify.app/#learn'), siteHost: site, lang: 'am', theme: 'dark', lowData: true)!;
      expect(js, contains('L="am",T="dark",D=true'));
      expect(lookScript(Uri.parse('https://evil.example/'), siteHost: site, lang: 'am', theme: 'dark', lowData: true), isNull);
    });
    test('the sign-out script removes the key, and only for our pages', () {
      final js = signOutScript(Uri.parse('https://supademy.netlify.app/x'), siteHost: site, supabaseUrl: project)!;
      expect(js, contains('removeItem("sb-abc123-auth-token")'));
      expect(signOutScript(Uri.parse('https://evil.example/'), siteHost: site, supabaseUrl: project), isNull);
    });
    test('the app renews well before expiry and checks more often than that', () {
      expect(handoffCheckEvery.inSeconds, lessThan(handoffRenewBeforeSeconds * 3));
      expect(handoffRenewBeforeSeconds, greaterThanOrEqualTo(300));
    });
  });

  group('settings from the website', () {
    const good = '{"supabaseUrl":"https://abc123.supabase.co","supabaseAnonKey":"eyJ.public.key","loginDomain":"askolar.example","errorReporting":"off"}';
    test('a good answer is read', () {
      final c = RemoteConfig.parse(good)!;
      expect(c.supabaseUrl, 'https://abc123.supabase.co');
      expect(c.supabaseAnonKey, 'eyJ.public.key');
      expect(c.loginDomain, 'askolar.example');
    });
    test('anything that does not look right is refused', () {
      String bad(String k, String v) => jsonEncode({...(jsonDecode(good) as Map), k: v});
      expect(RemoteConfig.parse('not json'), isNull);
      expect(RemoteConfig.parse('[]'), isNull);
      expect(RemoteConfig.parse(bad('supabaseUrl', 'https://evil.example')), isNull);
      expect(RemoteConfig.parse(bad('supabaseUrl', 'http://abc123.supabase.co')), isNull);
      expect(RemoteConfig.parse(bad('supabaseUrl', 'https://abc123.supabase.co.evil.example')), isNull);
      expect(RemoteConfig.parse(bad('supabaseUrl', '')), isNull);
      expect(RemoteConfig.parse(bad('supabaseAnonKey', '')), isNull);
      expect(RemoteConfig.parse(bad('supabaseAnonKey', 'has space')), isNull);
      expect(RemoteConfig.parse(bad('loginDomain', 'bad domain!')), isNull);
      expect(RemoteConfig.parse(jsonEncode({'error': 'Server error'})), isNull);
    });
    test('a fresh answer is used and kept; with no network the kept one is used; with neither the app opens not connected', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(await loadRemoteConfig(prefs, siteUrl: 'https://supademy.netlify.app', fetch: (_) async => throw Exception('offline')), isNull);
      final fresh = await loadRemoteConfig(prefs, siteUrl: 'https://supademy.netlify.app', fetch: (u) async {
        expect(u.toString(), 'https://supademy.netlify.app/api/config');
        return good;
      });
      expect(fresh!.supabaseUrl, 'https://abc123.supabase.co');
      final kept = await loadRemoteConfig(prefs, siteUrl: 'https://supademy.netlify.app', fetch: (_) async => throw Exception('offline'));
      expect(kept!.supabaseAnonKey, 'eyJ.public.key');
      final junk = await loadRemoteConfig(prefs, siteUrl: 'https://supademy.netlify.app', fetch: (_) async => '{"error":"x"}');
      expect(junk!.supabaseUrl, 'https://abc123.supabase.co', reason: 'a bad answer never replaces a good one');
    });
    test('a site address that is not https is never asked', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var asked = false;
      expect(await loadRemoteConfig(prefs, siteUrl: 'http://localhost:8901', fetch: (_) async { asked = true; return good; }), isNull);
      expect(asked, isFalse);
    });
  });
}

void accountToolTests() {
  group('notification settings and open on my computer', () {
    test('the page address to send keeps only a safe "#page" and falls back to the home page', () {
      expect(handoffLinkFor('https://supademy.netlify.app/#my/learn/work'), '#my/learn/work');
      expect(handoffLinkFor('https://supademy.netlify.app/#my/x?y=1'), '#my/x');
      expect(handoffLinkFor('https://supademy.netlify.app/'), '#dashboard');
      expect(handoffLinkFor('https://supademy.netlify.app/#'), '#dashboard');
      expect(handoffLinkFor(null), '#dashboard');
      expect(handoffLinkFor('not a url at all %%%'), '#dashboard');
      expect(handoffLinkFor('https://supademy.netlify.app/#a b'), '#dashboard');
      expect(handoffLinkFor('https://supademy.netlify.app/#${'a' * 201}'), '#dashboard');
      expect(handoffLinkFor('javascript:alert(1)'), '#dashboard');
    });
    test('every kind of notification starts on, and a missing table is told apart', () {
      final p = NotifyPrefs({'school': const NotifyPref(inApp: false)});
      expect(p.groups.keys.toList(), notifyGroups);
      expect(p.groups['school'], const NotifyPref(inApp: false));
      expect(p.groups['tutors'], const NotifyPref());
      expect(p.missing, isFalse);
      expect(NotifyPrefs(null, true).missing, isTrue);
      expect(const NotifyPref().copyWith(push: false), const NotifyPref(push: false));
      expect(notifyGroups, ['school', 'tutors', 'compete', 'family']);
    });
    test('the demo tools keep settings in memory and record what was sent', () async {
      final d = DemoAccountTools();
      const who = Profile(id: 'x', username: 'x', fullName: 'X', role: 'student');
      await d.savePref(who, 'compete', const NotifyPref(push: false));
      expect((await d.loadPrefs(who)).groups['compete'], const NotifyPref(push: false));
      expect((await d.loadPrefs(who)).groups['school'], const NotifyPref());
      await d.sendToMyComputer('#my/learn');
      expect(d.sent, ['#my/learn']);
      expect(d.isDemo, isTrue);
    });
  });
}

void nextUpTests() {
  group('next up', () {
    test('a row from the database reads, with a missing count meaning one and a missing weight meaning the middle', () {
      final n = NextUp.fromJson({'kind': 'handin', 'ref': 'a', 'title': 'T', 'detail': 'D', 'due': '2026-01-05T09:00:00+00:00', 'link': '#assignment-a'});
      expect([n.kind, n.ref, n.title, n.detail, n.link, n.n, n.weight], ['handin', 'a', 'T', 'D', '#assignment-a', 1, 50]);
      expect(n.due, isNotNull);
      final m = NextUp.fromJson({'kind': 'mark', 'n': 7, 'weight': 15, 'due': null});
      expect([m.n, m.weight, m.due], [7, 15, null]);
      expect(NextUp.fromJson(const {}).kind, '');
    });
    test('only the website\'s own links are opened', () {
      for (final ok in ['#assignment-3', '#lectures/2026-01-05', '#my/family', '#my/tutors/requests']) { expect(NextUp(kind: 'x', link: ok).hasLink, isTrue, reason: ok); }
      for (final bad in ['', 'https://evil.example', 'javascript:alert(1)', '//evil.example', '#a b', '#<script>', 'askolar://x']) { expect(NextUp(kind: 'x', link: bad).hasLink, isFalse, reason: bad); }
    });
    test('the samples are labelled, per role, and a visitor has none', () async {
      final d = DemoNextUp(DateTime(2026, 1, 5, 14));
      expect(d.isDemo, isTrue);
      Profile as(String r) => Profile(id: r, username: r, fullName: r, role: r);
      final student = await d.load(as('student'));
      expect(student.map((x) => x.kind), ['handin', 'handin', 'lecture']);
      expect(student.first.due!.isBefore(DateTime(2026, 1, 5)), isTrue);   // the first sample is late
      expect((await d.load(as('teacher'))).single.kind, 'mark');
      expect((await d.load(as('educator'))).single.kind, 'mark');
      expect((await d.load(as('tutor'))).single.kind, 'request');
      // a parent: a child's request to approve comes first, then an absence
      expect((await d.load(as('parent'))).map((x) => x.kind).toList(), ['approve', 'absent']);
      expect(await d.load(as('visitor')), isEmpty);
      // a school admin sees who waits to join, not a teacher's marking; the sample numbers match the sample lists
      final admin = (await d.load(const Profile(id: 'a', username: 'a', fullName: 'A', role: 'educator', schoolAdmin: true))).single;
      expect((admin.kind, admin.n, admin.link), ('join', 1, '#my/school/people'));
      expect((await d.load(as('teacher'))).single.n, (await DemoTeacher().load()).toMark.length);
      for (final r in ['student', 'teacher', 'tutor', 'parent']) { for (final x in await d.load(as(r))) { expect(x.hasLink, isTrue, reason: '$r ${x.kind}'); } }
    });
    test('every phrase it uses is in all three languages', () {
      for (final k in ['nextUp', 'nuHandin', 'nuLecture', 'nuMarkOne', 'nuMarkMany', 'nuJoinOne', 'nuJoinMany', 'nuRequestOne', 'nuRequestMany', 'nuAbsent', 'nuYourChild', 'nuOverdue', 'nuToday', 'nuTomorrow', 'nuDue', 'sample']) {
        for (final l in Lang.values) { expect(tr(l, k).isNotEmpty && tr(l, k) != k, isTrue, reason: '$k in ${l.name}'); }
      }
    });
  });
}

void main() {
  test('a course fee reads what the database sends, with and without a payment', () {
    final plain = CourseFee.fromJson({'course_id': 'c1', 'student_id': 's1', 'title': 'Algebra', 'student': '', 'mine': true, 'amount_minor': 25000, 'currency': 'ETB', 'how_to_pay': 'Telebirr', 'payment': null, 'providers': ['manual']});
    expect([plain.mine, plain.amount, plain.payStatus, plain.manualWaiting, plain.online], [true, 'ETB 250', '', false, false]);
    final claimed = CourseFee.fromJson({'course_id': 'c1', 'student_id': 's2', 'student': 'Sam A.', 'amount_minor': 100, 'providers': ['manual', 'chapa'],
      'payment': {'id': 'p1', 'status': 'pending', 'provider': 'manual', 'claimed_at': '2026-12-01T10:00:00Z'}});
    expect([claimed.paymentId, claimed.manualWaiting, claimed.claimed, claimed.online], ['p1', true, true, true]);
  });

  test('lab results keep the database\'s limits and read a saved row', () {
    final clean = LabReading.clean([const LabReading(' Range ', ' 40.8 m '), const LabReading('', 'x'), const LabReading('x', ' '),
      LabReading('a' * 100, '1'), for (var i = 0; i < 30; i++) LabReading('r$i', '$i')]);
    expect(clean.length, 20);
    expect(clean.first.label, 'Range');
    expect(clean.first.value, '40.8 m');
    expect(clean[1].label.length, 80);
    final r = LabResult.fromRow({'note': 'n', 'readings': [{'label': 'T', 'value': '2 s'}, 'junk'], 'saved_at': '2026-12-25T10:00:00Z'});
    expect(r.readings.single.value, '2 s');
    expect(r.savedAt, isNotNull);
    expect(Lecture.fromRow({'id': 'l', 'course_id': 'c', 'lab_id': 'forces-motion'}).labId, 'forces-motion');
    expect(Lecture.fromRow({'id': 'l', 'course_id': 'c'}).labId, '');
  });


  accountToolTests();
  nextUpTests();
  oneSignInTests();
  schoolWorkTests();
  noticeTests();
  lectureTests();
  calendarTests();
  competeTests();
  labTests();
  familyTests();
  moreLabTests();
  examTests();
  routeTests();
  barTests();
  test('a username becomes name@domain like the website', () {
    expect(emailFor('  Liya ', 'askolar.app'), 'liya@askolar.app');
    expect(emailFor('liya@school.org', 'askolar.app'), 'liya@school.org');
    expect(emailFor('liya', ''), 'liya');
  });

  test('grades: all, one grade and ranges', () {
    expect(gradeFits('all', '9'), isTrue);
    expect(gradeFits('9', '9'), isTrue);
    expect(gradeFits('9', '10'), isFalse);
    expect(gradeFits('9-12', '11'), isTrue);
    expect(gradeFits('9-12', '8'), isFalse);
    expect(gradeFits('9-12', ''), isTrue);
  });

  final all = [
    b('1', subject: 'physics', grade: '11', title: 'Physics, Grade 11'),
    b('2', subject: 'chemistry', grade: '11', title: 'Chemistry, Grade 11'),
    b('3', subject: 'physics', grade: '9-12', kind: 'guide', title: 'Khan Academy', country: 'ALL'),
    b('4', country: 'KE', title: 'Other country'),
    b('5', url: 'http://insecure.example', title: 'Insecure'),
    b('6', subject: 'all', kind: 'exam', grade: '12', title: 'Grade 12 national exam'),
  ];

  test('filtering follows the website: a country plus free guides, https links only, subjects in STEM order', () {
    // physics (the 9-12 guide sorts by its first grade, so before Grade 11), chemistry, then books for every subject
    expect(filterBooks(all).map((x) => x.id).toList(), ['3', '1', '2', '6']);
    expect(filterBooks(all, country: '').map((x) => x.id), contains('4'));
    expect(filterBooks(all, country: 'KE').map((x) => x.id).toList(), ['3', '4']);
  });

  test('filtering by subject, grade, kind and a search word', () {
    expect(filterBooks(all, subject: 'physics', grade: '11').map((x) => x.id).toList(), ['3', '1']);
    expect(filterBooks(all, subject: 'physics', grade: '12').map((x) => x.id).toList(), ['3', '6'], reason: 'the exam is for every subject and is Grade 12');
    expect(filterBooks(all, kind: 'exam').map((x) => x.id).toList(), ['6']);
    expect(filterBooks(all, query: 'khan').map((x) => x.id).toList(), ['3']);
    expect(filterBooks(all, query: 'zzzz'), isEmpty);
  });

  test('shelves keep the library order and skip empty shelves', () {
    final s = shelves(filterBooks(all));
    expect(s.keys.toList(), ['textbook', 'exam', 'guide']);
  });

  test('every phrase has English, Amharic and Afaan Oromoo, and an unknown key falls back safely', () {
    for (final k in translationKeys) {
      expect(hasAllLanguages(k), isTrue, reason: 'missing a language for $k');
    }
    expect(tr(Lang.am, 'no-such-key'), 'no-such-key');
  });

  test('the bundled book list parses and every entry opens over https', () async {
    final list = await BundledBooks(() async => '[{"id":"a","kind":"textbook","subject":"physics","grade":"10","title":"X","url":"https://a.org"}]').load();
    expect(list.single.openable, isTrue);
    expect(list.single.gradeNo, 10);
  });
}

void schoolWorkTests() {
  group('school work', () {
    final now = DateTime(2026, 12, 24, 15, 30);
    test('days until a due date count calendar days, not 24-hour blocks', () {
      expect(daysUntil(DateTime(2026, 12, 24, 1), now), 0);
      expect(daysUntil(DateTime(2026, 12, 25), now), 1);
      expect(daysUntil(DateTime(2026, 12, 23), now), -1);
      expect(daysUntil(DateTime(2027, 1, 3), now), 10);
    });

    test('a piece of work is overdue, due soon, open, handed in or marked', () {
      Work w({DateTime? due, bool submitted = false, int? grade}) => Work(id: 'a', title: 't', course: 'c', due: due, submitted: submitted, grade: grade);
      expect(w(due: DateTime(2026, 12, 23)).state(now), WorkState.overdue);
      expect(w(due: DateTime(2026, 12, 26)).state(now), WorkState.dueSoon);
      expect(w(due: DateTime(2027, 1, 3)).state(now), WorkState.open);
      expect(w().state(now), WorkState.open);
      expect(w(due: DateTime(2026, 12, 20), submitted: true).state(now), WorkState.submitted);
      expect(w(submitted: true, grade: 8).state(now), WorkState.marked);
    });

    test('rows from the database become work with the person\'s own hand-in only', () {
      final a = {'id': 'x1', 'title': 'Lab report', 'instructions': 'Write it up', 'due_date': '2027-01-04', 'points': 30, 'courses': {'title': 'Physics'}};
      final plain = Work.fromRows(a, null);
      expect(plain.course, 'Physics');
      expect(plain.points, 30);
      expect(plain.submitted, isFalse);
      final marked = Work.fromRows(a, {'grade': 27, 'feedback': 'Good'});
      expect(marked.grade, 27);
      expect(marked.feedback, 'Good');
      expect(Work.fromRows({'id': 'x2', 'title': 'No course'}, null).course, '');
    });

    test('the to-do list is soonest first with undated work last, and handed-in work moves out of it', () {
      final w = SchoolWork(work: [
        Work(id: '1', title: 'late', course: '', due: DateTime(2027, 2, 1)),
        Work(id: '2', title: 'undated', course: ''),
        Work(id: '3', title: 'soon', course: '', due: DateTime(2026, 12, 25)),
        Work(id: '4', title: 'done', course: '', submitted: true),
        Work(id: '5', title: 'marked', course: '', submitted: true, grade: 7),
      ]);
      expect(w.todo(now).map((x) => x.title), ['soon', 'late', 'undated']);
      expect(w.waiting().map((x) => x.title), ['done']);
      expect(w.marked().map((x) => x.title), ['marked']);
    });

    test('lessons group into their weeks, in order; lessons outside a week come first', () {
      Map<String, dynamic> row(String id, int pos, [int? week, String title = '']) => {
            'id': id, 'course_id': 'c', 'title': id, 'position': pos, if (week != null) 'course_units': {'position': week, 'title': title}};
      final weeks = CourseWeek.fromRows([row('b2', 2, 2, 'Week 2'), row('a2', 2, 1, 'Week 1'), row('b1', 1, 2, 'Week 2'), row('x', 1), row('a1', 1, 1, 'Week 1')]);
      expect([for (final w in weeks) '${w.title}:${w.lessons.map((l) => l.id).join(',')}'], [':x', 'Week 1:a1,a2', 'Week 2:b1,b2']);
      expect(CourseWeek.fromRows(const []), isEmpty);
    });

    test('the sample data always has something to do, something waiting and something marked', () async {
      final w = await DemoSchoolWork(now).load(const Profile(id: 'd', username: 'd', fullName: 'D', role: 'student'));
      expect(w.todo(now), isNotEmpty);
      expect(w.waiting(), isNotEmpty);
      expect(w.marked(), isNotEmpty);
      expect(w.classes, isNotEmpty);
    });
  });
}

void noticeTests() {
  group('notifications and hand-ins', () {
    test('only the website\'s own in-app links are opened', () {
      AppNotice n(String link) => AppNotice(id: '1', title: 't', link: link);
      expect(n('#assignment-3').hasLink, isTrue);
      expect(n('#my/academy/assignments').hasLink, isTrue);
      expect(n('').hasLink, isFalse);
      expect(n('https://evil.example/x').hasLink, isFalse);
      expect(n('javascript:alert(1)').hasLink, isFalse);
    });

    test('a notice row becomes read when it has a read time', () {
      expect(AppNotice.fromJson({'id': 'a', 'title': 'x', 'read_at': null}).read, isFalse);
      expect(AppNotice.fromJson({'id': 'a', 'title': 'x', 'read_at': '2026-12-24T10:00:00Z'}).read, isTrue);
    });

    test('marked work is locked, and handing in keeps the answer', () {
      const w = Work(id: '1', title: 't', course: 'c');
      expect(w.locked, isFalse);
      final h = w.withAnswer('my answer');
      expect(h.submitted, isTrue);
      expect(h.answer, 'my answer');
      expect(const Work(id: '2', title: 't', course: 'c', submitted: true, grade: 5).locked, isTrue);
    });

    test('the sample source keeps hand-ins, refuses marked work and wrong class codes', () async {
      const me = Profile(id: 'd', username: 'd', fullName: 'D', role: 'student');
      final src = DemoSchoolWork(DateTime(2026, 12, 24));
      var w = await src.load(me);
      final open = w.todo(DateTime(2026, 12, 24)).first;
      await src.submit(me, open, 'done');
      w = await src.load(me);
      expect(w.work.firstWhere((x) => x.id == open.id).answer, 'done');
      expect(w.work.firstWhere((x) => x.id == open.id).submitted, isTrue);
      final marked = w.marked().first;
      expect(() => src.submit(me, marked, 'change'), throwsA(isA<ActionFailure>()));
      expect(() => src.joinClass('WRONG'), throwsA(isA<ActionFailure>()));
      final c = await src.joinClass(' demo11 ');
      expect(c.name, contains('chemistry'));
      expect((await src.load(me)).classes.where((x) => x.id == c.id).length, 1);
      await src.joinClass('DEMO11');
      expect((await src.load(me)).classes.where((x) => x.id == c.id).length, 1);
    });

    test('the sample notifications can be marked read one at a time or all at once', () async {
      const me = Profile(id: 'd', username: 'd', fullName: 'D', role: 'student');
      final src = DemoNotices();
      expect((await src.load(me)).where((n) => !n.read).length, 2);
      await src.markRead(me, ['n1']);
      expect((await src.load(me)).where((n) => !n.read).length, 1);
      await src.markRead(me);
      expect((await src.load(me)).where((n) => !n.read).length, 0);
    });

    test('a parent gets notices about the child, not a student\'s own', () async {
      const mum = Profile(id: 'demo-parent', username: 'demo.tigist', fullName: 'Tigist Alemu', role: 'parent');
      const me = Profile(id: 'd', username: 'd', fullName: 'D', role: 'student');
      final src = DemoNotices();
      final got = await src.load(mum);
      expect(got.map((n) => n.title), contains('Liya: an assignment was marked'));
      expect(got.map((n) => n.title), isNot(contains('Your assignment was marked')));
      expect(got.where((n) => !n.read).map((n) => n.link).toSet(), {'#my/family', '#my/family/school'});
      await src.markRead(mum);
      expect((await src.load(mum)).where((n) => !n.read), isEmpty);
      expect((await src.load(me)).where((n) => !n.read).length, 2);   // the student's are untouched
    });
  });
}

void lectureTests() {
  group('lectures', () {
    final now = DateTime(2026, 12, 24, 15, 30);
    Lecture at(String id, DateTime t) => Lecture(id: id, courseId: 'c', title: id, course: 'C', at: t);
    final all = SchoolWork(lectures: [
      at('today-early', DateTime(2026, 12, 24, 8)),
      at('in-3', DateTime(2026, 12, 27, 9)),
      at('in-9', DateTime(2027, 1, 2, 9)),
      at('back-2', DateTime(2026, 12, 22, 9)),
      at('back-9', DateTime(2026, 12, 15, 9)),
      const Lecture(id: 'undated', courseId: 'c', title: 'u', course: 'C'),
    ]);

    test('this week is today and the next seven days, soonest first; today counts even if it already started', () {
      expect(all.upcoming(now).map((l) => l.id), ['today-early', 'in-3']);
    });

    test('earlier is the last seven days, newest first; older and undated lectures are left out', () {
      expect(all.earlier(now).map((l) => l.id), ['back-2']);
    });

    test('a lecture row from the database keeps its course, room and links, and only https links open', () {
      final l = Lecture.fromRow({'id': 'x', 'course_id': 'k', 'title': 'T', 'scheduled_at': '2026-12-24T10:00:00Z', 'room': 'R1', 'minutes': 45,
          'slides_url': 'https://a.org/s', 'video_url': 'http://insecure.org/v', 'courses': {'title': 'Physics'}});
      expect(l.course, 'Physics');
      expect(l.room, 'R1');
      expect(l.minutes, 45);
      expect(Lecture.openable(l.slidesUrl), isTrue);
      expect(Lecture.openable(l.videoUrl), isFalse);
      expect(Lecture.openable('javascript:alert(1)'), isFalse);
    });

    test('the sample source keeps asked questions and refuses an empty one', () async {
      final src = DemoSchoolWork(now);
      final w = await src.load(const Profile(id: 'd', username: 'd', fullName: 'D', role: 'student'));
      await src.askLecture(w.lectures.first, '  Why?  ');
      expect(src.questions, ['Why?']);
      expect(() => src.askLecture(w.lectures.first, '   '), throwsA(isA<ActionFailure>()));
    });
  });
}

void calendarTests() {
  group('calendar and attendance', () {
    final now = DateTime(2026, 12, 24, 15, 30);
    SchoolEvent e(String id, DateTime s, [DateTime? end]) => SchoolEvent(id: id, title: id, kind: 'event', startsOn: s, endsOn: end);

    test('today\'s events, events still running and later ones are coming; finished ones are not, and the list is in date order', () {
      final w = SchoolWork(events: [
        e('later', DateTime(2027, 1, 10)),
        e('finished', DateTime(2026, 12, 20), DateTime(2026, 12, 23)),
        e('running', DateTime(2026, 12, 22), DateTime(2026, 12, 26)),
        e('today', DateTime(2026, 12, 24)),
      ]);
      expect(w.coming(now).map((x) => x.id), ['running', 'today', 'later']);
    });

    test('attendance counts each status, and the rate is the share of marked days the pupil was there (present or late)', () {
      AttendanceDay d(String s) => AttendanceDay(day: DateTime(2026, 12, 1), status: s);
      final sum = AttendanceSummary.of([d('present'), d('present'), d('late'), d('absent'), d('excused')]);
      expect(sum.present, 2);
      expect(sum.late, 1);
      expect(sum.absent, 1);
      expect(sum.excused, 1);
      expect(sum.total, 5);
      expect(sum.ratePercent, 60);
      expect(const AttendanceSummary().ratePercent, isNull);
      expect(AttendanceSummary.of([d('excused')]).ratePercent, 0);
    });

    test('rows from the database become events and attendance days, and a profile keeps its school', () {
      final ev = SchoolEvent.fromRow({'id': '1', 'title': 'Fair', 'kind': 'exam', 'starts_on': '2027-01-08', 'ends_on': '2027-01-10', 'details': 'Hall'});
      expect(ev.kind, 'exam');
      expect(ev.endsOn, DateTime(2027, 1, 10));
      final a = AttendanceDay.fromRow({'day': '2026-12-01', 'status': 'late', 'note': 'Bus'});
      expect(a.status, 'late');
      expect(a.note, 'Bus');
      expect(Profile.fromJson({'id': 'u', 'school_id': 's1'}).schoolId, 's1');
      expect(Profile.fromJson({'id': 'u'}).schoolId, '');
    });
  });
}

void competeTests() {
  final now = DateTime(2026, 12, 24, 12);
  Competition c(String id, {int from = -2, int to = 5, String status = 'published', int teamMax = 1, String? mine}) =>
      Competition(id: id, title: id, startsAt: now.add(Duration(days: from)), endsAt: now.add(Duration(days: to)), status: status, teamMax: teamMax, mine: mine);
  test('a competition is open, coming soon or past, like on the website', () {
    expect(c('a').phase(now), CompPhase.open);
    expect(c('b', from: 3, to: 9).phase(now), CompPhase.soon);
    expect(c('c', from: -9, to: -1).phase(now), CompPhase.past);
    expect(c('d', status: 'closed').phase(now), CompPhase.past);
  });
  test('inPhase keeps one phase and puts the soonest end first; results newest first', () {
    final all = [c('late', to: 9), c('soon', to: 2), c('old', from: -30, to: -20), c('older', from: -60, to: -50)];
    expect([for (final x in inPhase(all, CompPhase.open, now)) x.id], ['soon', 'late']);
    expect([for (final x in inPhase(all, CompPhase.past, now)) x.id], ['old', 'older']);
  });
  test('team size and my entry come from the row', () {
    final x = Competition.fromJson({'id': 'x', 'title': 'T', 'team_max': 3, 'mine': 'joined', 'entrants': 4, 'starts_at': '2026-12-20T00:00:00Z', 'ends_at': '2026-12-30T00:00:00Z'});
    expect(x.isTeam, isTrue);
    expect(x.joined, isTrue);
    expect(Competition.fromJson({'id': 'y', 'title': 'U'}).isTeam, isFalse);
    expect(Competition.fromJson({'id': 'y', 'title': 'U'}).joined, isFalse);
  });
  test('a leaderboard row reads score and rank, and a board can be empty', () {
    final b = CompBoard.fromJson({'people': [{'rank': 1, 'name': 'Hanna T.', 'school': 'Entoto', 'score': 48, 'max_score': 50, 'is_me': true}], 'teams': [], 'schools': [{'rank': 1, 'name': 'Tana', 'points': 130}]});
    expect(b.people.single.scoreText, '48 / 50');
    expect(b.people.single.isMe, isTrue);
    expect(b.schools.single.scoreText, '130');
    expect(b.teams, isEmpty);
    expect(const CompBoard().isEmpty, isTrue);
  });
  test('a report card averages only the subjects that have a percentage', () {
    final r = ReportCardData.fromJson({
      'student': {'full_name': 'Liya T.', 'grade': '11', 'section': null}, 'school': {'name': 'Tana'}, 'term': {'name': 'Term 1'},
      'subjects': [{'class': 'Physics', 'percent': 90, 'marked': 2, 'total': 2}, {'class': 'Maths', 'percent': 70}, {'class': 'Art', 'percent': null}],
      'attendance': {'present': 10, 'late': 1, 'absent': 0, 'excused': 0}, 'homeroom_comment': 'Good'});
    expect(r.average, 80);
    expect(r.section, '');
    expect(r.present, 10);
    expect(const ReportCardData(student: 'x', term: 't').average, isNull);
  });
  test('the demo source enters once and refuses a wrong team code', () async {
    final src = DemoCompete(now);
    await src.enter('demo-cup-2026');
    expect((await src.list()).firstWhere((x) => x.id == 'demo-cup-2026').joined, isTrue);
    await expectLater(src.joinTeam('NOPE'), throwsA(isA<ActionFailure>()));
    await expectLater(src.enter('demo-lab-round'), throwsA(isA<ActionFailure>()));
  });
}

void labTests() {
  test('a pendulum keeps its energy and a longer one swings slower', () {
    final m = PendulumModel(length: 1, gravity: 9.81, startDeg: 30);
    for (var i = 0; i < 600; i++) {
      m.step(1 / 60);
      expect(m.kineticFraction + m.potentialFraction, closeTo(1, 1e-9));
      expect(m.angle.abs(), lessThanOrEqualTo(m.startRad * 1.02));
    }
    expect(PendulumModel(length: 2, gravity: 9.81).smallAnglePeriod, greaterThan(PendulumModel(length: 1, gravity: 9.81).smallAnglePeriod));
    expect(PendulumModel(length: 1, gravity: gravityOf(Planet.moon)).smallAnglePeriod, greaterThan(PendulumModel(length: 1, gravity: gravityOf(Planet.earth)).smallAnglePeriod));
  });
  test('a pendulum released at rest takes about one period to come back', () {
    final m = PendulumModel(length: 1, gravity: 9.81, startDeg: 5);
    m.step(m.smallAnglePeriod);
    expect(m.angle, closeTo(m.startRad, 0.02));
  });
  test('a projectile lands where the formula says and is highest at 45 degrees', () {
    const a = ProjectileModel(speed: 20, angleDeg: 45, gravity: 9.81);
    expect(a.range, closeTo(40.77, .01));
    final (x, y) = a.at(a.flightTime);
    expect(x, closeTo(a.range, 1e-6));
    expect(y, closeTo(0, 1e-9));
    expect(a.at(a.flightTime * 10).$2, 0);
    for (final deg in [15.0, 30.0, 60.0, 75.0]) {
      expect(ProjectileModel(speed: 20, angleDeg: deg, gravity: 9.81).range, lessThan(a.range));
    }
    expect(const ProjectileModel(speed: 20, angleDeg: 45, gravity: 1.62).range, greaterThan(a.range * 5));
  });
  test('the simulation catalogue parses and marks the two native labs', () {
    final sims = parseSims('[{"id":"pendulum-energy","subject":"physics","title":"P","level":"G10","blurb":"b"},{"id":"x","subject":"math","title":"X"}]');
    expect(sims.length, 2);
    expect(sims.first.native, isTrue);
    expect(sims.last.native, isFalse);
  });
}

const _stu = Profile(id: 'd', username: 'd', fullName: 'D', role: 'student');

void examTests() {
  group('exams', () {
    test('the list row shows tries used, the best score and whether it was ever passed', () {
      final e = ExamInfo.fromRows({'id': 'e', 'title': 'T', 'time_limit': 10, 'pass_mark': 60, 'max_attempts': 3}, [
        {'percent': 40, 'passed': false}, {'percent': 72.5, 'passed': true}
      ]);
      expect(e.attemptsUsed, 2);
      expect(e.bestPercent, 72.5);
      expect(e.attemptsLeft, 1);
      expect(e.canStart, isTrue);
      expect(e.everPassed, isTrue);
    });
    test('no tries left, and 0 means unlimited practice', () {
      final used = ExamInfo.fromRows({'id': 'e', 'title': 'T', 'max_attempts': 1}, [{'percent': 10, 'passed': false}]);
      expect(used.canStart, isFalse);
      expect(used.attemptsLeft, 0);
      final free = ExamInfo.fromRows({'id': 'p', 'title': 'P', 'max_attempts': 0}, List.generate(9, (_) => {'percent': 5, 'passed': false}));
      expect(free.unlimited, isTrue);
      expect(free.canStart, isTrue);
    });
    test('get_exam_paper JSON becomes a paper without any answers', () {
      final p = ExamPaper.fromJson({
        'exam': {'id': 'e', 'title': 'T', 'time_limit': 5, 'pass_mark': 50, 'max_attempts': 2},
        'attempts_used': 1,
        'questions': [{'id': 'q1', 'question': 'Q?', 'options': ['a', 'b'], 'points': 3}, {'id': 'q2', 'question': 'R?', 'options': ['c', 'd']}],
      });
      expect(p.questions.length, 2);
      expect(p.totalPoints, 4);
      expect(p.exam.attemptsUsed, 1);
      expect(p.exam.canStart, isTrue);
    });
    test('submit_exam JSON: chosen, right or wrong, and the key only when sent', () {
      final r = ExamResult.fromJson({
        'score': 2, 'max_score': 4, 'percent': 50.0, 'passed': false,
        'detail': [{'id': 'q1', 'chosen': 1, 'correct': true}, {'id': 'q2', 'chosen': null, 'correct': false}],
        'answers_key': {},
      });
      expect(r.rightCount, 1);
      expect(r.chosen['q2'], isNull);
      expect(r.showsAnswers, isFalse);
      final k = ExamResult.fromJson({'score': 4, 'max_score': 4, 'percent': 100, 'passed': true, 'detail': [], 'answers_key': {'q1': 1, 'q2': 0}});
      expect(k.showsAnswers, isTrue);
      expect(k.key['q2'], 0);
    });
    test('sample exams: grading, tries, and answers shown only after the last try', () async {
      final src = DemoSchoolWork(DateTime(2026, 12, 24));
      var w = await src.load(_stu);
      expect(w.exams.length, 2);
      final paper = await src.examPaper('e1');
      expect(paper.questions.length, 3);
      // 3 questions worth 2 + 2 + 1: answer the first two right, the last wrong
      final first = await src.submitExam('e1', {'q0': 1, 'q1': 2, 'q2': 0}, DateTime.now());
      expect(first.score, 4);
      expect(first.max, 5);
      expect(first.percent, 80.0);
      expect(first.passed, isTrue);
      expect(first.showsAnswers, isFalse);   // 2 tries allowed: the key waits for the last one
      final second = await src.submitExam('e1', {}, DateTime.now());
      expect(second.percent, 0);
      expect(second.passed, isFalse);
      expect(second.showsAnswers, isTrue);
      await expectLater(src.submitExam('e1', {}, DateTime.now()), throwsA(isA<ActionFailure>()));
      w = await src.load(_stu);
      final e1 = w.exams.firstWhere((e) => e.id == 'e1');
      expect(e1.attemptsUsed, 2);
      expect(e1.bestPercent, 80.0);
      expect(e1.canStart, isFalse);
    });
    test('an unlimited practice exam always shows the answers', () async {
      final src = DemoSchoolWork(DateTime(2026, 12, 24));
      final r = await src.submitExam('e2', {'q0': 1}, DateTime.now());
      expect(r.showsAnswers, isTrue);
      expect(r.percent, 50.0);
      expect(r.passed, isTrue);   // pass mark 50
      expect((await src.load(_stu)).exams.firstWhere((e) => e.id == 'e2').canStart, isTrue);
    });
  });

  // The Dart client sorts newest or Z-to-A first unless told otherwise (the website's JavaScript client does the opposite), and the
  // demo sources never touch it, so a missing direction only shows against a real database. Every sort must say which way.
  test('every database sort in the app says its direction', () {
    final missing = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final code = f.readAsStringSync();
      for (final m in RegExp(r'\.order\(([^()]*)\)').allMatches(code)) {
        if (!m.group(1)!.contains('ascending:')) missing.add('${f.path}: ${m.group(0)}');
      }
    }
    expect(missing, isEmpty);
  });
}
