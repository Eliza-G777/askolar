/// Making a new account. The website's sign-up service (netlify/functions/signup.mjs) checks every rule again, gives the role and never
/// makes an admin; the app only fills the same form.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';
import 'services.dart';

/// Who may ask for an account, in the order they are offered.
const signUpKinds = ['student', 'parent', 'teacher', 'educator', 'tutor', 'school'];

class SignUpDraft {
  const SignUpDraft({required this.kind, this.fullName = '', this.username = '', this.password = '', this.again = '', this.alone = false, this.code = '', this.grade = '', this.subject = '',
      this.school = '', this.schoolName = '', this.city = '', this.region = '', this.country = '', this.students = '', this.job = '', this.phone = '', this.email = '', this.message = ''});
  /// [alone]: a student who learns without a class. [school]: the address of the school a teacher works at.
  final String kind, fullName, username, password, again, code, grade, subject, school, schoolName, city, region, country, students, job, phone, email, message;
  final bool alone;

  static int shortest(String kind) => kind == 'student' ? 6 : 8;
  static String cleanName(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9._-]'), '');
  /// "Liya Tesfaye" as "liya.t"; empty when the name has no Latin letters.
  static String suggest(String fullName) {
    final w = [for (final x in fullName.trim().split(RegExp(r'\s+'))) cleanName(x)].where((x) => x.isNotEmpty).toList();
    return w.isEmpty ? '' : w.length == 1 ? w.first : '${w.first}.${w[1][0]}';
  }

  /// The word key of the first thing still wrong, or null when it can be sent.
  String? get problem {
    if (kind == 'student' && !alone && code.trim().isEmpty) return 'suNeedCode';
    if (kind == 'teacher' && school.isEmpty) return 'suNeedSchool';
    if (kind == 'school' && schoolName.trim().length < 2) return 'suNeedSchoolName';
    if (kind == 'school' && phone.trim().isEmpty && email.trim().isEmpty) return 'suNeedReach';
    if (fullName.trim().length < 2) return 'suNeedName';
    if (cleanName(username).length < 3) return 'suNeedUser';
    if (password.length < shortest(kind)) return kind == 'student' ? 'suNeedPass6' : 'suNeedPass8';
    if (password != again) return 'suNotSame';
    return null;
  }

  Map<String, Object?> get body => {
        'as': kind, 'full_name': fullName.trim(), 'username': cleanName(username), 'password': password,
        if (kind == 'student') ...{'independent': alone, 'code': alone ? '' : code.trim(), 'grade': grade.trim()}
        else if (kind == 'school') 'school': {'name': schoolName.trim(), 'city': city.trim(), 'region': region.trim(), 'country': country.trim(), 'students': students.trim(), 'role': job.trim(), 'phone': phone.trim(), 'email': email.trim(), 'message': message.trim()}
        else ...{'code': kind == 'teacher' ? code.trim() : '', 'subject': subject.trim(), if (kind == 'teacher') 'school': school},
      };
}

/// What the service made: the username to sign in with, the role it gave, and the class joined.
typedef SignedUp = ({String username, String role, String className});

/// The service said no. [word] is set when the app knows the reason in the person's own language.
class SignUpRefused extends ActionFailure {
  const SignUpRefused(super.message, [this.word]);
  final String? word;

  factory SignUpRefused.of(int status, String text, String kind) => SignUpRefused(text, switch (status) {
        409 => 'suTaken',
        _ when RegExp('already taken').hasMatch(text) => 'suTaken',
        404 when kind == 'student' => 'suNoClass',
        400 when RegExp('teacher code is not right').hasMatch(text) => 'suBadTeacherCode',
        403 when RegExp('with its teacher code only').hasMatch(text) => 'suCodeOnly',
        403 => 'suClosed',
        _ => null,
      });
}

abstract class SignUpService {
  Future<SignedUp> create(SignUpDraft d);
}

class LiveSignUp implements SignUpService {
  LiveSignUp({http.Client? client}) : _http = client;
  final http.Client? _http;

  @override
  Future<SignedUp> create(SignUpDraft d) async {
    final client = _http ?? http.Client();
    try {
      final r = await client.post(Uri.parse('${AppConfig.siteUrl}/api/signup'), headers: const {'Content-Type': 'application/json'}, body: jsonEncode(d.body)).timeout(const Duration(seconds: 45));
      Object? out;
      try { out = jsonDecode(utf8.decode(r.bodyBytes)); } catch (_) {}
      if (out is! Map) throw const SignUpRefused('', 'suTrouble');
      if (r.statusCode >= 300 || out['error'] != null) throw SignUpRefused.of(r.statusCode, '${out['error'] ?? ''}', d.kind);
      return (username: '${out['username'] ?? SignUpDraft.cleanName(d.username)}', role: '${out['role'] ?? d.kind}', className: '${out['class_name'] ?? ''}');
    } on TimeoutException {
      // it may have been made all the same, so the person is told to try signing in first
      throw const SignUpRefused('', 'suSlow');
    } on http.ClientException {
      throw const NoNetwork();
    } finally {
      if (_http == null) client.close();
    }
  }
}

/// The preview: the same rules with the sample school (its teacher code) and class (its code). Nothing is sent or kept.
class DemoSignUp implements SignUpService {
  DemoSignUp(this.auth);
  final DemoAuth auth;

  @override
  Future<SignedUp> create(SignUpDraft d) async {
    final code = d.code.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), ''), name = SignUpDraft.cleanName(d.username);
    if (d.kind == 'student' && !d.alone && !const {'DEMO11', 'TANA11'}.contains(code)) throw SignUpRefused.of(404, 'No class has that code. Check it with your teacher.', d.kind);
    if (d.kind == 'teacher' && code.isNotEmpty && code != 'TANAT7') throw SignUpRefused.of(400, 'That teacher code is not right.', d.kind);
    if (auth.knows(name)) throw SignUpRefused.of(409, 'The username “$name” is already taken.', d.kind);
    final role = switch (d.kind) { 'school' => 'pending', 'teacher' => code.isEmpty ? 'pending' : 'teacher', final k => k };
    final joined = d.kind == 'student' && !d.alone;
    auth.add(Profile(id: 'new-$name', username: name, fullName: d.fullName.trim(), role: role, grade: d.kind == 'student' ? d.grade : '', schoolId: joined || role == 'teacher' ? 'demo-school' : ''), d.password);
    return (username: name, role: role, className: joined ? 'Grade 11 chemistry club' : '');
  }
}
