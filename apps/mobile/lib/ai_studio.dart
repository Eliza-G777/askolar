/// The AI studio: one question to one or two models, through the website's own server function, which counts the day's questions.
library;

import 'config.dart';
import 'services.dart' show ActionFailure;
import 'site_calls.dart';

typedef AiModel = ({String key, String label});
typedef AiCard = ({String front, String back});
typedef AiQuestion = ({String question, List<String> options, int answer, String why});

class AiAnswer {
  const AiAnswer({this.text = '', this.cards = const [], this.questions = const [], this.model = '', this.used = 0, this.limit = 0});
  final String text, model;
  final List<AiCard> cards;
  final List<AiQuestion> questions;
  final int used, limit;
  bool get isEmpty => text.isEmpty && cards.isEmpty && questions.isEmpty;

  factory AiAnswer.fromJson(Map r) {
    List<Map> maps(Object? v) => [for (final x in v is List ? v : const []) if (x is Map) x];
    int n(Object? v) => v is num ? v.toInt() : 0;
    return AiAnswer(
      text: '${r['reply'] ?? ''}', model: '${r['model'] ?? ''}', used: n(r['used']), limit: n(r['limit']),
      cards: [for (final c in maps(r['cards'])) (front: '${c['front'] ?? ''}', back: '${c['back'] ?? ''}')],
      questions: [
        for (final q in maps(r['questions']))
          if (q['options'] is List && n(q['answer']) >= 0 && n(q['answer']) < (q['options'] as List).length)
            (question: '${q['question'] ?? ''}', options: [for (final o in q['options'] as List) '$o'], answer: n(q['answer']), why: '${q['why'] ?? ''}'),
      ],
    );
  }
}

/// The tools, in the website's order; [makes] ones give cards or questions and remember nothing said before.
const aiTools = <({String id, bool makes})>[
  (id: 'ask', makes: false), (id: 'simple', makes: false), (id: 'solve', makes: false), (id: 'translate', makes: false),
  (id: 'flashcards', makes: true), (id: 'quiz', makes: true), (id: 'feedback', makes: false),
];

/// Whom the server answers; a parent or a tutor has no AI studio on the website either.
const aiRoles = {'student', 'teacher', 'admin', 'educator'};

abstract class AiDesk {
  bool get sample;
  Future<List<AiModel>> models();
  /// [talk] is what was said before, oldest first: the person's words and the answer.
  Future<AiAnswer> ask({required String tool, required String model, required String text, String lang = 'en', List<(String, String)> talk = const []});
}

class LiveAiDesk implements AiDesk {
  LiveAiDesk({this.call = callSite});
  final SiteCall call;
  @override
  bool get sample => false;
  @override
  Future<List<AiModel>> models() async => [for (final m in ((await call('/api/tutor', {'mode': 'models'}))['models'] as List? ?? const []).whereType<Map>()) (key: '${m['key']}', label: '${m['label']}')];
  @override
  Future<AiAnswer> ask({required String tool, required String model, required String text, String lang = 'en', List<(String, String)> talk = const []}) async => AiAnswer.fromJson(await call('/api/tutor', {
        'mode': 'studio', 'tool': tool, 'model': model, 'lang': lang,
        'messages': [for (final (q, a) in talk) ...[{'role': 'user', 'content': q}, {'role': 'assistant', 'content': a}], {'role': 'user', 'content': text}],
      }));
}

/// The sample shows the tools; it has no AI behind it and says so.
class DemoAiDesk implements AiDesk {
  DemoAiDesk(this.words);
  final String Function() words;
  @override
  bool get sample => true;
  @override
  Future<List<AiModel>> models() async => const [(key: 'claude', label: 'Claude'), (key: 'gpt', label: 'ChatGPT'), (key: 'gemini', label: 'Gemini')];
  @override
  Future<AiAnswer> ask({required String tool, required String model, required String text, String lang = 'en', List<(String, String)> talk = const []}) => throw ActionFailure(words());
}

AiDesk aiDesk(String Function() demoWords) => AppConfig.live ? LiveAiDesk() : DemoAiDesk(demoWords);
