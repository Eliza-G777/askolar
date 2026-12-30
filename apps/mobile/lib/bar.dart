import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// What a place in the bottom bar opens.
enum BarKind {
  /// Everyone's home.
  home,
  /// A student's Learn (Today, Classes, Exams, Labs, Books as top tabs).
  learn,
  /// A parent's children.
  family,
  /// A parent's School: the children's schools' notices and events.
  school,
  /// A teacher's classes and what is waiting to be marked.
  classes,
  /// A teacher's marking: what waits for a mark.
  marking,
  /// The school board for its staff: notices and coming events.
  board,

  /// The schools on Supademy, for a teacher who is in none.
  schools,

  /// The school portal of a teacher.
  portal,
  /// A school admin's list of the school's people.
  roster,
  /// A school admin's reports: today's register by section.
  reports,
  /// A tutor's coming lectures.
  schedule,
  /// The competitions list.
  compete,
  /// Find a tutor, and a family's requests.
  tutors,
  /// A tutor's own requests from families.
  inbox,
  /// A tutor's conversations with families.
  chats,
  /// The labs, for a visitor who has no Learn.
  labs,
  /// Account and sign-in.
  account,
  /// A page of the website, shown inside the app until its own screen is built.
  site,
}

/// One of the five places at the bottom of the phone. The same set, in the same order, is used by the website's phone view
/// (assets/js/pwa.js, `STEM.tabSet`), so a person sees the same bar in the app and in the browser.
class BarItem {
  const BarItem(this.key, this.kind, this.icon, this.selectedIcon, {this.route = ''});

  /// A short name; the label's text key is `bar` plus this with a capital first letter.
  final String key;
  final BarKind kind;
  final IconData icon, selectedIcon;

  /// For a website place: the page it opens, like `#my/tutors/requests`.
  final String route;

  /// The text key of the one-word label (it exists in English, Amharic and Afaan Oromoo).
  String get label => 'bar${key[0].toUpperCase()}${key.substring(1)}';
}

const _home = BarItem('home', BarKind.home, Icons.home_outlined, Icons.home);
const _me = BarItem('me', BarKind.account, Icons.person_outline, Icons.person);

BarItem _site(String key, IconData i, IconData s, String route) => BarItem(key, BarKind.site, i, s, route: route);
// Its route is the public list of tutors: what the Share button hands out.
const _tutors = BarItem('tutors', BarKind.tutors, Icons.person_search_outlined, Icons.person_search, route: '#tutors');

/// Which set of five places a person gets.
enum BarRole { visitor, student, parent, teacher, tutor, schoolAdmin, team }

BarRole barRoleOf(Profile? u) {
  if (u == null) return BarRole.visitor;
  return switch (u.role) {
    'parent' => BarRole.parent,
    'tutor' => BarRole.tutor,
    'admin' => BarRole.team,
    'teacher' || 'educator' => u.schoolAdmin ? BarRole.schoolAdmin : BarRole.teacher,
    _ => BarRole.student,
  };
}

/// The five places: Home is always first and Me always last. Notifications are a bell in the top bar, and Labs and Books live
/// inside Learn. A place whose own screen is not built yet opens its page of the website.
List<BarItem> barFor(Profile? u) {
  switch (barRoleOf(u)) {
    case BarRole.visitor:
      return [
        _home,
        _tutors,
        const BarItem('compete', BarKind.compete, Icons.emoji_events_outlined, Icons.emoji_events),
        const BarItem('labs', BarKind.labs, Icons.science_outlined, Icons.science),
        const BarItem('signIn', BarKind.account, Icons.login, Icons.login),
      ];
    case BarRole.student:
      return [
        _home,
        const BarItem('learn', BarKind.learn, Icons.school_outlined, Icons.school),
        _tutors,
        const BarItem('compete', BarKind.compete, Icons.emoji_events_outlined, Icons.emoji_events),
        _me,
      ];
    case BarRole.parent:
      return [
        _home,
        const BarItem('family', BarKind.family, Icons.family_restroom_outlined, Icons.family_restroom),
        _tutors,
        const BarItem('school', BarKind.school, Icons.account_balance_outlined, Icons.account_balance, route: '#my/family'),
        _me,
      ];
    case BarRole.teacher:
      return [
        _home,
        const BarItem('classes', BarKind.classes, Icons.groups_outlined, Icons.groups),
        const BarItem('marking', BarKind.marking, Icons.fact_check_outlined, Icons.fact_check, route: '#my/academy/marking'),
        // a teacher at a school gets its portal; one without a school, the public list of schools
        u!.schoolId.isEmpty
            ? const BarItem('school', BarKind.schools, Icons.account_balance_outlined, Icons.account_balance, route: '#schools')
            : const BarItem('school', BarKind.portal, Icons.account_balance_outlined, Icons.account_balance, route: '#my/school'),
        _me,
      ];
    case BarRole.tutor:
      return [
        _home,
        const BarItem('requests', BarKind.inbox, Icons.inbox_outlined, Icons.inbox, route: '#my/tutors/requests'),
        const BarItem('schedule', BarKind.schedule, Icons.calendar_month_outlined, Icons.calendar_month, route: '#lectures'),
        const BarItem('messages', BarKind.chats, Icons.chat_bubble_outline, Icons.chat_bubble, route: '#my/tutors/requests'),
        _me,
      ];
    case BarRole.schoolAdmin:
      return [
        _home,
        const BarItem('people', BarKind.roster, Icons.people_outline, Icons.people, route: '#my/school/people'),
        const BarItem('notices', BarKind.board, Icons.campaign_outlined, Icons.campaign, route: '#my/school/notices'),
        const BarItem('reports', BarKind.reports, Icons.assessment_outlined, Icons.assessment, route: '#my/school/reportcards'),
        _me,
      ];
    case BarRole.team:
      return [
        _home,
        _site('people', Icons.people_outline, Icons.people, '#my/admin/users'),
        _site('notices', Icons.campaign_outlined, Icons.campaign, '#my/admin/news'),
        _site('reports', Icons.assessment_outlined, Icons.assessment, '#my/admin/reports'),
        _me,
      ];
  }
}

/// A fingerprint of a bar, so the shell can tell when a different person's set replaces the old one.
String barSignature(List<BarItem> items) => items.map((b) => b.key).join(',');
