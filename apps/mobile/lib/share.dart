import 'dart:ui' show Rect;

import 'package:share_plus/share_plus.dart';

import 'config.dart';
import 'handoff.dart';

/// Pages anybody can already open without signing in: one tutor, one tutor course, one competition, one school's page, the lists of them,
/// and the check page of one certificate (whoever holds it chooses to show it).
/// Nothing else is ever offered for sharing, so a link made here can never point at a private page (a person's own work, their requests, a lecture).
final _publicPage = RegExp(
    r'^(tutor/[a-z0-9._-]{2,40}|tutor-course/[0-9a-fA-F-]{36}|competition/[0-9a-z-]{8,40}'
    r'|s/[a-z0-9][a-z0-9-]{1,48}[a-z0-9](/[a-z0-9][a-z0-9-]{0,38}[a-z0-9])?|competitions(/(soon|past))?|tutors|schools|library|books'
    r'|verify-[A-Za-z0-9-]{6,60})$');

/// The address to share for the page open in the app: the website's own address with the page after the #, or null when the page is not
/// one of the public pages above, belongs to another site, or is not an address at all. A query or anything after it is dropped.
String? shareUrlFor(String? pageUrl, {String siteUrl = AppConfig.siteUrl}) {
  final u = pageUrl == null ? null : Uri.tryParse(pageUrl);
  if (u == null || !isOurPage(u, Uri.parse(siteUrl).host)) return null;
  final page = u.fragment.split('?').first;
  if (!_publicPage.hasMatch(page)) return null;
  return '${siteUrl.replaceFirst(RegExp(r'/+$'), '')}/#$page';
}

/// The same for a competition the app lists natively (it has only the competition's id).
String? shareUrlForCompetition(String id, {String siteUrl = AppConfig.siteUrl}) => shareUrlFor('${siteUrl.replaceFirst(RegExp(r'/+$'), '')}/#competition/$id', siteUrl: siteUrl);

/// The public check page of a certificate.
String? shareUrlForCertificate(String code, {String siteUrl = AppConfig.siteUrl}) => shareUrlFor('${siteUrl.replaceFirst(RegExp(r'/+$'), '')}/#verify-$code', siteUrl: siteUrl);

/// Opens the phone's share sheet. [origin] is where an iPad anchors the sheet (the share button's box).
abstract class ShareTool {
  Future<void> share(String text, {String? subject, Rect? origin});
}

class PlatformShare implements ShareTool {
  @override
  Future<void> share(String text, {String? subject, Rect? origin}) async {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject, sharePositionOrigin: origin));
  }
}
