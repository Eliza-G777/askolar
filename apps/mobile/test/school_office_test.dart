import 'dart:convert';
import 'dart:typed_data';

import 'package:supademy_mobile/brand.dart' show Register;
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/models.dart';
import 'package:supademy_mobile/school_office.dart';
import 'package:supademy_mobile/schools.dart';
import 'package:supademy_mobile/screens/photos.dart' show pickCover;
import 'package:supademy_mobile/screens/school_office.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/share.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _admin = Profile(id: 'p1', username: 'demo.almaz', fullName: 'Almaz Girma', role: 'teacher', schoolId: 'demo-school', schoolAdmin: true);
const _teacher = Profile(id: 'p2', username: 'demo.bekele', fullName: 'Bekele Hailu', role: 'teacher', schoolId: 'demo-school');
const _student = Profile(id: 'p3', username: 'demo.liya', fullName: 'Liya Tesfaye', role: 'student', schoolId: 'demo-school');
final _now = DateTime(2026, 12, 27);

class _Sharer implements ShareTool {
  final sent = <(String, Rect?)>[];
  @override
  Future<void> share(String text, {String? subject, Rect? origin}) async => sent.add((text, origin));
  @override
  Future<void> shareFile(String path, {required String type, Rect? origin}) async {}
  @override
  Future<void> shareText(String text, {required String name, required String type, Rect? origin}) async {}
}

class _Fails extends DemoOffice {
  _Fails() : super(now: _now);
  @override
  Future<void> moveStudents(String sectionId, {required Set<String> into, required Set<String> out}) async => throw const NoNetwork();
  @override
  Future<void> saveTerm(String schoolId, Term t) async => throw const ActionFailure('That did not work');
}

void main() {
  late List<String> opened;
  late DemoOffice office;

  Future<SchoolDoors> show(WidgetTester t, Profile who, Widget Function(SchoolDoors) page, {DemoOffice? from, Lang lang = Lang.en, Size size = const Size(400, 900), double text = 1, bool dark = false}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final prefs = await SharedPreferences.getInstance(), s = AppState(DemoAuth(prefs), prefs)..user = who;
    await s.setLang(lang);
    opened = [];
    office = from ?? DemoOffice(now: _now);
    final d = SchoolDoors(state: s, office: office, schoolId: 'demo-school', board: DemoNoticeBoard(), openLink: opened.add, openPublic: (x) => opened.add('public:$x'), openRoll: () => opened.add('roll'));
    await t.pumpWidget(MaterialApp(
      theme: supademyTheme(dark ? Brightness.dark : Brightness.light),
      home: MediaQuery(data: MediaQueryData(size: size, textScaler: TextScaler.linear(text)), child: page(d)),
    ));
    await t.pumpAndSettle();
    return d;
  }

  Future<void> tapOn(WidgetTester t, Finder f) async {
    if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  group('the parts', () {
    test('the term to show first: the current one, else the one today is in, else the newest', () {
      final a = Term(id: 'a', name: 'A', from: DateTime(2026, 9, 1), to: DateTime(2027, 1, 20)), b = Term(id: 'b', name: 'B', from: DateTime(2027, 2, 1), to: DateTime(2027, 6, 1));
      expect(Term.pick([b, a], _now)!.id, 'a');
      expect(Term.pick([b, a], DateTime(2028))!.id, 'b');
      expect(Term.pick([Term(id: 'c', name: 'C', from: b.from, to: b.to, current: true), a], _now)!.id, 'c');
      expect(Term.pick(const [], _now), isNull);
    });
    test('a page address comes from its title, never a taken or a reserved one', () {
      final ok = RegExp(r'^[a-z0-9][a-z0-9-]{0,38}[a-z0-9]$');
      expect(pageSlug('Admissions 2027!', const []), 'admissions-2027');
      expect(pageSlug('Admissions', const ['admissions']), 'admissions-2');
      expect(pageSlug('News', const []), isNot('news'));
      for (final t in ['ምዝገባ', 'x', 'a' * 90, '--']) { expect(pageSlug(t, const []), matches(ok), reason: t); }
      expect(pageSlug('ምዝገባ', ['page-1']), 'page-2');
    });
    test('a day is written the way the database keeps it', () => expect(dayText(DateTime(2026, 3, 7)), '2026-03-07'));
    test('a school belongs to the account; a parent and a tutor have none', () {
      expect(schoolOf(_teacher), 'demo-school');
      expect(schoolOf(null), '');
      expect(schoolOf(const Profile(id: 'x', username: 'x', fullName: 'X', role: 'parent')), '');
      expect(schoolOf(const Profile(id: 'x', username: 'x', fullName: 'X', role: 'tutor')), '');
    });
  });

  testWidgets('a student sees what is coming, the notices and their own things, and none of the staff doors', (t) async {
    await show(t, _student, (d) => MySchoolPage(doors: d, now: _now));
    expect(find.text('Tana Demo Secondary School'), findsOneWidget);
    expect(find.text('Student portal'), findsOneWidget);
    expect(find.byType(Register), findsNothing); // the numbers are the admins'
    for (final k in ['so-soTodo', 'so-soLectures', 'so-soExams', 'so-soMarks', 'so-attendance', 'so-calendar']) { expect(find.byKey(Key(k)), findsOneWidget, reason: k); }
    await t.scrollUntilVisible(find.text('Science fair'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('First day of school'), findsNothing); // over
    for (final k in ['so-soTerms', 'so-soJoin', 'so-soFamilies', 'so-barPeople', 'so-soDetails']) { expect(find.byKey(Key(k)), findsNothing, reason: k); }
    await tapOn(t, find.byKey(const Key('so-reportCards')));
    expect(opened, ['#my/academy/reportcards']);
    await tapOn(t, find.byKey(const Key('so-soLinkFamily')));
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('family-code')), findsOneWidget);
  });

  testWidgets('a teacher has the year and the register, but not the setting up; a link to a page that is not theirs opens the hub', (t) async {
    final d = await show(t, _teacher, (d) => MySchoolPage(doors: d, now: _now));
    expect(find.text('Teacher portal'), findsOneWidget);
    expect(find.byType(Register), findsNothing);
    await tapOn(t, find.byKey(const Key('so-soRegister')));
    await tapOn(t, find.byKey(const Key('so-barMarking')));
    await tapOn(t, find.byKey(const Key('so-barNotices')));
    expect(opened, ['roll', '#my/academy/marking', '#my/school/notices']);
    await t.scrollUntilVisible(find.byKey(const Key('so-classes')), 200, scrollable: find.byType(Scrollable).first);
    for (final k in ['so-soJoin', 'so-barPeople', 'so-soDetails', 'so-soLook']) { expect(find.byKey(Key(k)), findsNothing, reason: k); }
    for (final p in ['join', 'settings', 'pages', 'nonsense']) { expect(d.page(p), isA<MySchoolPage>(), reason: p); }
    expect(d.page('sections'), isA<SectionsPage>());
  });

  testWidgets('a school admin opens every part, and all of it is in the app', (t) async {
    final d = await show(t, _admin, (d) => MySchoolPage(doors: d, now: _now));
    expect(find.text('School admin portal'), findsOneWidget);
    final n = await office.counts('demo-school');
    expect(n.students, greaterThan(0));
    final numbers = t.widget<Register>(find.byType(Register));
    expect([for (final f in numbers.figures) f.value], [n.students, n.teachers, n.sections, n.here, n.absent, n.waiting]);
    await tapOn(t, find.byKey(const Key('so-barPeople')));
    expect(opened, ['#my/school/people']);
    for (final p in ['calendar', 'year', 'sections', 'reportcards', 'families', 'classes', 'join', 'settings', 'pages', 'site']) { expect(d.page(p), isNot(isA<MySchoolPage>()), reason: p); }
  });

  testWidgets('the squares of a portal never leave one alone on its row when they can stand two by two', (t) async {
    Future<List<int>> rows(int count, double width) async {
      await show(t, _student, (d) => Scaffold(body: Center(child: SizedBox(width: width, child: PortalGrid(state: d.state, tiles: [for (var i = 0; i < count; i++) portalTile('x$i', Icons.star, () {})])))));
      final tops = <double, int>{};
      for (var i = 0; i < count; i++) { tops.update(t.getTopLeft(find.byKey(Key('so-x$i'))).dy, (v) => v + 1, ifAbsent: () => 1); }
      return tops.values.toList();
    }
    expect(await rows(3, 348), [3]);
    expect(await rows(4, 348), [2, 2]);
    expect(await rows(6, 348), [3, 3]);
    expect(await rows(7, 348), [3, 2, 2]);
    expect(await rows(4, 390), [2, 2]);
    expect(await rows(5, 348), [3, 2]);
  });

  testWidgets('the look of the school: colour, logo, cover, what visitors see, and whether it is listed', (t) async {
    final real = pickCover;
    addTearDown(() => pickCover = real);
    final asked = <(double, double)>[];
    final dot = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    var bytes = Uint8List(230000);
    pickCover = ({double width = 900, double height = 900}) async { asked.add((width, height)); return HandInPhoto(bytes, 'png'); };
    await show(t, _admin, (d) => SchoolLookPage(doors: d));
    await tapOn(t, find.byKey(const Key('look-logo')));
    expect(find.text('This picture is too large. Choose a smaller one.'), findsOneWidget);   // a logo has the smaller limit
    bytes = dot;
    await tapOn(t, find.byKey(const Key('look-logo')));
    expect(find.byKey(const Key('look-error')), findsNothing);
    await tapOn(t, find.byKey(const Key('look-cover')));
    await tapOn(t, find.byKey(const Key('look-nocover')));
    await tapOn(t, find.byKey(const Key('look-cover')));
    expect(asked.toSet(), {(320.0, 320.0), (1400.0, 900.0)});
    await tapOn(t, find.byKey(const Key('look-colour-2')));
    await tapOn(t, find.byKey(const Key('look-news')));
    await tapOn(t, find.byKey(const Key('look-listed')));
    await tapOn(t, find.byKey(const Key('look-save')));
    final x = (await office.school(''))!;
    expect([x.color, x.hides, x.listed, x.logo.startsWith('data:image/png;base64,'), x.cover.isNotEmpty], [schoolColours[2], {'news'}, false, true, true]);
    // the details form keeps the look, and the other way round
    await office.saveDetails(School(id: x.id, slug: x.slug, name: 'New name', color: x.color, logo: x.logo, cover: x.cover, hides: x.hides, listed: x.listed));
    expect((await office.school(''))!.logo, x.logo);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a term needs a name and both days; the new current one takes over', (t) async {
    await show(t, _admin, (d) => TermsPage(doors: d));
    await tapOn(t, find.byKey(const Key('soAddTerm')));
    await tapOn(t, find.byKey(const Key('form-save')));
    expect(find.text('Write a name first.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('f-soName')), 'Summer');
    await tapOn(t, find.byKey(const Key('form-save')));
    expect(find.text('Choose the first and the last day.'), findsOneWidget);
    for (final k in ['f-soStarts', 'f-soEnds']) {
      await tapOn(t, find.byKey(Key(k)));
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
    }
    await tapOn(t, find.byKey(const Key('f-current')));
    await tapOn(t, find.byKey(const Key('form-save')));
    final all = await office.terms('');
    expect(all.where((x) => x.current).map((x) => x.name), ['Summer']);
    expect(find.text('Summer'), findsOneWidget);
  });

  testWidgets('a refusal keeps the form open with what was typed; a teacher cannot edit', (t) async {
    await show(t, _admin, (d) => TermsPage(doors: d), from: _Fails());
    await tapOn(t, find.byKey(const Key('term-t1')));
    await t.enterText(find.byKey(const Key('f-soName')), 'Changed');
    await tapOn(t, find.byKey(const Key('form-save')));
    expect(find.text('That did not work'), findsOneWidget);
    expect(find.text('Changed'), findsOneWidget);
    await show(t, _teacher, (d) => TermsPage(key: UniqueKey(), doors: d));
    expect(find.byKey(const Key('soAddTerm')), findsNothing);
    await tapOn(t, find.byKey(const Key('term-t1')));
    expect(find.byKey(const Key('form-save')), findsNothing);
  });

  testWidgets('ticking a student of another section moves them; nobody is in two', (t) async {
    await show(t, _admin, (d) => SectionsPage(doors: d));
    expect(find.text('Students in no section: 1'), findsOneWidget);
    await tapOn(t, find.byKey(const Key('section-s11b')));
    expect(find.byKey(const Key('section-save')), findsNothing);
    expect(find.byKey(const Key('in-p3')), findsNothing);
    await tapOn(t, find.byKey(const Key('section-all')));
    expect(find.textContaining('now in 11A'), findsNWidgets(2));
    await tapOn(t, find.byKey(const Key('in-p3')));
    await tapOn(t, find.byKey(const Key('in-p6')));
    await tapOn(t, find.byKey(const Key('section-save')));
    final by = {for (final x in await office.sections('')) x.id: x.members};
    expect(by['s11b'], {'p3', 'p5', 'p6'});
    expect(by['s11a'], {'p4'});
    expect(find.textContaining('Students in no section'), findsNothing); // read again
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('without a connection the ticks stay, and leaving asks first', (t) async {
    await show(t, _admin, (d) => SectionsPage(doors: d), from: _Fails());
    await tapOn(t, find.byKey(const Key('section-s11b')));
    await tapOn(t, find.byKey(const Key('in-p5')));
    await tapOn(t, find.byKey(const Key('section-save')));
    expect(find.text('No connection. Try again when you are online.'), findsOneWidget);
    expect(find.byKey(const Key('section-save')), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Your changes are not saved.'), findsOneWidget);
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.byType(SectionStudentsPage), findsNothing);
  });

  testWidgets('the calendar: a new day, one only the school sees, and what is over folded away', (t) async {
    await show(t, _admin, (d) => CalendarPage(doors: d, now: _now));
    expect(find.text('Only the school sees this'), findsOneWidget);
    expect(find.text('First day of school'), findsNothing);
    await tapOn(t, find.byKey(const Key('soAddDay')));
    await t.enterText(find.byKey(const Key('f-soTitle')), 'Meskel');
    await tapOn(t, find.byKey(const Key('kind-holiday')));
    await tapOn(t, find.byKey(const Key('form-save')));
    expect(find.text('Choose the day first.'), findsOneWidget);
    await tapOn(t, find.byKey(const Key('f-soFirstDay')));
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await tapOn(t, find.byKey(const Key('form-save')));
    final made = (await office.calendar('')).firstWhere((d) => d.event.title == 'Meskel');
    expect((made.event.kind, made.public), ('holiday', true));
    await tapOn(t, find.byKey(const Key('day-d2')));
    await tapOn(t, find.byKey(const Key('form-delete')));
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect((await office.calendar('')).any((d) => d.event.id == 'd2'), isFalse);
  });

  testWidgets('report cards: a comment, publishing after a question, and taking back', (t) async {
    await show(t, _admin, (d) => CardsPage(doors: d, now: _now));
    expect(find.text('Published: 0 of 1'), findsOneWidget); // the admin is homeroom teacher of 11B
    await tapOn(t, find.byKey(const Key('comment-p5')));
    await t.enterText(find.byKey(const Key('f-soHomeComment')), 'Good work');
    await t.enterText(find.byKey(const Key('f-soHeadComment')), 'Well done');
    await tapOn(t, find.byKey(const Key('form-save')));
    final x = (await office.sections('')).firstWhere((s) => s.id == 's11b');
    expect((await office.cards('t1', x))['p5']!.data.principal, 'Well done');
    await tapOn(t, find.byKey(const Key('publish')));
    expect(find.textContaining('1 students and their parents will see'), findsOneWidget);
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.text('Published: 1 of 1'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await tapOn(t, find.byKey(const Key('unpublish')));
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.text('Published: 0 of 1'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('a teacher starts on their own section, comments, and cannot publish or write for the principal', (t) async {
    await show(t, _teacher, (d) => CardsPage(doors: d, now: _now));
    expect(find.byKey(const Key('card-p3')), findsOneWidget);
    expect(find.byKey(const Key('publish')), findsNothing);
    await tapOn(t, find.byKey(const Key('comment-p3')));
    expect(find.byKey(const Key('f-soHeadComment')), findsNothing);
    expect(find.text('Liya works carefully and helps others.'), findsOneWidget);
  });

  testWidgets('a family code is made only after a question, and can be passed on', (t) async {
    final d = await show(t, _teacher, (d) => FamilyCodesPage(doors: d)), out = _Sharer();
    d.state.sharer = out;
    await t.enterText(find.byKey(const Key('family-search')), 'ruth');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('family-p3')), findsNothing);
    await tapOn(t, find.byKey(const Key('family-p5')));
    expect(find.byKey(const Key('family-code')), findsNothing);
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('family-code')), findsOneWidget);
    final code = t.widget<SelectableText>(find.byKey(const Key('family-code'))).data!;
    await t.tap(find.byKey(const Key('family-share')));
    await t.pumpAndSettle();
    expect(out.sent.single.$1, contains(code));
    expect(out.sent.single.$2, isNotNull); // an iPad cannot open its share sheet without knowing where the button is
  });

  testWidgets('how people join: a new code after a question, and whether teachers may ask', (t) async {
    await show(t, _admin, (d) => JoinPage(doors: d));
    expect(find.text('TANA-T7'), findsOneWidget);
    await tapOn(t, find.byKey(const Key('new-teacher-code')));
    await t.tap(find.byKey(const Key('ask-yes')));
    await t.pumpAndSettle();
    expect(find.text('TANA-T7'), findsNothing);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    await tapOn(t, find.byKey(const Key('let-ask')));
    expect((await office.school(''))!.teacherRequests, isFalse);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('what the school page says, and its pages', (t) async {
    await show(t, _admin, (d) => SchoolDetailsPage(doors: d));
    await t.enterText(find.byKey(const Key('f-soTagline')), 'Learning by the lake');
    await t.scrollUntilVisible(find.byKey(const Key('f-soWebsite')), 200, scrollable: find.byType(Scrollable).first);
    await t.enterText(find.byKey(const Key('f-soWebsite')), 'http://x.et');
    await tapOn(t, find.byKey(const Key('details-save')));
    expect((await office.school(''))!.tagline, 'A sample school');
    await t.enterText(find.byKey(const Key('f-soWebsite')), 'https://x.et');
    await tapOn(t, find.byKey(const Key('details-save')));
    expect((await office.school(''))!.tagline, 'Learning by the lake');
    await t.pump(const Duration(seconds: 6));
    await show(t, _admin, (d) => SitePagesPage(doors: d));
    await tapOn(t, find.byKey(const Key('soAddPage')));
    await t.enterText(find.byKey(const Key('f-soTitle')), 'Clubs');
    await tapOn(t, find.byKey(const Key('form-save')));
    expect((await office.pages('')).map((p) => p.title), ['Admissions', 'Clubs']);
    expect((await office.pages('')).last.slug, 'page-1'); // clubs is the site's own address
  });

  test('a school keeps at least one admin', () async {
    final o = DemoOffice(now: _now);
    await expectLater(o.changeMember('p1', 'unadmin'), throwsA(isA<ActionFailure>()));
    await o.changeMember('p2', 'admin');
    await o.changeMember('p1', 'unadmin');
    expect((await o.people('')).where((p) => p.admin).map((p) => p.id), ['p2']);
  });

  for (final lang in Lang.values) {
    testWidgets('every page fits a small phone with large text, in ${lang.name}', (t) async {
      for (final (who, place) in [(_student, ''), (_admin, ''), for (final p in ['calendar', 'year', 'sections', 'reportcards', 'families', 'classes', 'join', 'settings', 'pages']) (_admin, p)]) {
        await show(t, who, (d) => KeyedSubtree(key: UniqueKey(), child: d.page(place)), lang: lang, size: const Size(360, 700), text: 1.5, dark: place.length.isEven);
        expect(t.takeException(), isNull, reason: '$place ${lang.name}');
        await t.drag(find.byType(Scrollable).first, const Offset(0, -600));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$place ${lang.name} lower down');
      }
    });
  }
}
