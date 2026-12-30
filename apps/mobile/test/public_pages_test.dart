import 'package:supademy_mobile/ai_studio.dart';
import 'package:supademy_mobile/explore_data.dart';
import 'package:supademy_mobile/i18n.dart';
import 'package:supademy_mobile/public_pages.dart';
import 'package:supademy_mobile/screens/ai_studio.dart';
import 'package:supademy_mobile/screens/explore.dart';
import 'package:supademy_mobile/screens/help.dart';
import 'package:supademy_mobile/screens/public_pages.dart';
import 'package:supademy_mobile/services.dart';
import 'package:supademy_mobile/state.dart';
import 'package:supademy_mobile/theme.dart';
import 'package:supademy_mobile/words_pages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Ai implements AiDesk {
  final asked = <(String, String, List<(String, String)>)>[];
  AiAnswer next = const AiAnswer(text: 'Because **blue** light scatters most.', model: 'Claude', used: 3, limit: 20);
  @override
  bool get sample => false;
  @override
  Future<List<AiModel>> models() async => const [(key: 'claude', label: 'Claude'), (key: 'gpt', label: 'ChatGPT')];
  @override
  Future<AiAnswer> ask({required String tool, required String model, required String text, String lang = 'en', List<(String, String)> talk = const []}) async { asked.add((tool, model, talk)); return next; }
}

void main() {
  late AppState state;
  setUp(() async { SharedPreferences.setMockInitialValues({}); final prefs = await SharedPreferences.getInstance(); state = AppState(DemoAuth(prefs), prefs); });
  Future<void> show(WidgetTester t, Widget page, {double scale = 1}) async {
    t.view.physicalSize = const Size(390, 1600); t.view.devicePixelRatio = 1; addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: supademyTheme(Brightness.light), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!), home: page));
    await t.pumpAndSettle();
  }
  final opened = <String>[];
  PublicDoors doors() => PublicDoors(state: state, source: DemoPublicPages(), openLink: (l, _) => opened.add(l), openSite: (l, _) => opened.add('site $l'),
      explore: ExploreDoors(state: state, source: exploreSource(() => null), openSite: (_, _) {}, onSignIn: () {}));

  group('what the database sends', () {
    test('a profile keeps only web links and survives missing lists', () {
      final p = PublicProfile.fromJson({'username': 'a', 'full_name': 'A B', 'linkedin': 'javascript:alert(1)', 'links': [{'label': '', 'url': 'https://x.et/a'}, {'label': 'bad', 'url': 'intent://x'}], 'labs_completed': 4, 'blog': 2});
      expect(p.links.map((l) => l.url), ['https://x.et/a']);
      expect((p.labs, p.stories, p.projects.length), (4, 2, 0));
    });
    test('a report reads tables with short rows, and pictures', () {
      final r = SharedReport.fromJson({'id': 'x', 'title': 'T', 'results': [{'type': 'table', 'cols': ['a', 'b'], 'rows': [[1]]}, {'type': 'image', 'src': 'data:', 'caption': 'c'}, 'junk']});
      expect(r.results.length, 2);
      expect(r.results.first.rows, [['1', '']]);
      expect(r.results.last.caption, 'c');
    });
    test('a project reads its instruments and pins', () {
      final p = SharedProject.fromJson({'id': 'x', 'title': 'T', 'data': {'read': [['V', 6], 'x'], 'pins': [{'title': 'P', 'eq': 'y=x', 'note': 'n'}]}});
      expect(p.readings, [('V', '6')]);
      expect(p.steps, [('P', 'y=x\nn')]);
    });
    test('an AI quiz drops questions whose answer is not one of the options', () {
      final a = AiAnswer.fromJson({'questions': [{'question': 'q', 'options': ['a', 'b'], 'answer': 1}, {'question': 'q', 'options': ['a'], 'answer': 4}]});
      expect(a.questions.length, 1);
    });
  });

  test('the live desk sends what the website sends', () async {
    final sent = <Map>[];
    final d = LiveAiDesk(call: (path, body) async { expect(path, '/api/tutor'); sent.add(body); return {'reply': 'r', 'used': 1, 'limit': 20}; });
    await d.ask(tool: 'ask', model: 'm', text: 'two', lang: 'am', talk: [('one', 'answer')]);
    expect((sent.single['mode'], sent.single['tool'], sent.single['model'], sent.single['lang']), ('studio', 'ask', 'm', 'am'));
    expect([for (final m in sent.single['messages'] as List) (m as Map)['role']], ['user', 'assistant', 'user']);
  });

  test('every word of these pages is there in three languages', () {
    for (final e in pageWords.entries) { for (final l in Lang.values) { expect(e.value[l], isNotEmpty, reason: '${e.key} ${l.name}'); } }
  });

  testWidgets('a profile shows the work and opens it', (t) async {
    opened.clear();
    await show(t, ProfilePage(doors: doors(), username: 'demo.liya'));
    expect(find.text('Liya Tesfaye'), findsOneWidget);
    await t.tap(find.text('Night light that turns itself on'));
    expect(opened, ['#project-pr1']);
  });
  testWidgets('a private profile says so', (t) async {
    await show(t, ProfilePage(doors: doors(), username: 'nobody'));
    expect(find.text(state.t('ppNone')), findsOneWidget);
  });
  testWidgets('a project opens in its lab', (t) async {
    opened.clear();
    await show(t, ProjectPage(doors: doors(), id: 'pr1'));
    expect(find.text('0.21 A'), findsOneWidget);
    await t.tap(find.byKey(const Key('project-lab')));
    expect(opened, ['site #project-pr1']);
  });
  testWidgets('a report shows its table', (t) async {
    await show(t, ReportPage(doors: doors(), id: 'rp1'));
    expect(find.text('Length (m)'), findsOneWidget);
    expect(find.textContaining('twice the time'), findsOneWidget);
  });
  testWidgets('large letters fit on every new page', (t) async {
    for (final w in <Widget>[ProfilePage(doors: doors(), username: 'demo.liya'), ProjectPage(doors: doors(), id: 'pr1'), ReportPage(doors: doors(), id: 'rp1'), HelpPage(state: state, openLink: (_, _) {}), TutoringStepsPage(state: state, onFind: () {}), AiStudioPage(state: state, desk: _Ai())]) {
      await show(t, w, scale: 1.6);
      expect(t.takeException(), isNull, reason: '${w.runtimeType}');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the AI studio answers, remembers the talk, and shows the day\'s count', (t) async {
    final ai = _Ai();
    await show(t, AiStudioPage(state: state, desk: ai));
    await t.enterText(find.byKey(const Key('ai-in')), 'Why is the sky blue?');
    await t.tap(find.byKey(const Key('ai-send')));
    await t.pumpAndSettle();
    expect(find.textContaining('scatters most', findRichText: true), findsOneWidget);
    expect(find.text('3 of 20 AI requests used today'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('ai-model-gpt')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ai-model-gpt')));
    await t.enterText(find.byKey(const Key('ai-in')), 'And red?');
    await t.tap(find.byKey(const Key('ai-send')));
    await t.pumpAndSettle();
    expect((ai.asked.last.$2, ai.asked.last.$3.length), ('gpt', 1));
  });
  testWidgets('a quiz is marked at the tap', (t) async {
    final ai = _Ai()..next = const AiAnswer(questions: [(question: 'Unit of current?', options: ['Volt', 'Ampere'], answer: 1, why: 'Named after Ampère.')]);
    await show(t, AiStudioPage(state: state, desk: ai));
    await t.tap(find.byKey(const Key('ai-tool-quiz')));
    await t.pump();
    await t.enterText(find.byKey(const Key('ai-in')), 'current');
    await t.tap(find.byKey(const Key('ai-send')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('quiz-0-0')));
    await t.pump();
    expect(find.text('Score: 0 of 1'), findsOneWidget);
    await t.tap(find.byKey(const Key('quiz-0-1')));
    await t.pump();
    expect(find.text('Score: 1 of 1'), findsOneWidget);
  });

  testWidgets('help finds an answer and opens its place', (t) async {
    opened.clear();
    await show(t, HelpPage(state: state, openLink: (l, _) => opened.add(l)));
    await t.enterText(find.byKey(const Key('help-search')), 'school code');
    await t.pumpAndSettle();
    await t.tap(find.text(state.t('he0_1q')));
    await t.pumpAndSettle();
    await t.tap(find.text(state.t('he0_1l')));
    expect(opened, ['#schools']);
    await t.enterText(find.byKey(const Key('help-search')), 'zzz');
    await t.pumpAndSettle();
    expect(find.text(state.t('heNone')), findsOneWidget);
  });
}
