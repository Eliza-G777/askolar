import 'dart:convert';
import 'rules.dart';

/// One sign-in: the person logs in once, in the app, and the Supademy website pages inside the app know who they are.
///
/// How (option A in docs/session-handoff.md): the app writes the login into the page's own storage, under the key the
/// website's login library reads. Three rules keep it safe:
///   1. only for our own address (https, our host, no user name in the address), checked here before any script is made;
///   2. nothing goes in an address: the token is in a script the app runs inside the page;
///   3. the page gets the access token only, never the refresh token. Two copies of one refresh token would revoke each other
///      (a refresh token can be used once), which can sign the person out everywhere. So only the app refreshes, and it pushes
///      a fresh access token into the page before the old one runs out. A page is never given an expired token, because the
///      website's login library raises errors inside itself when it finds one it cannot renew.

/// The key the website's login library (supabase-js) keeps its session under: `sb-<project>-auth-token`.
String pageStorageKey(String supabaseUrl) => 'sb-${Uri.parse(supabaseUrl).host.split('.').first}-auth-token';

/// Our own pages only.
bool isOurPage(Uri page, String siteHost) => page.scheme == 'https' && page.host == siteHost && page.userInfo.isEmpty && (!page.hasPort || page.port == 443);

/// The login as the page stores it: the access token and who it is for, with an empty refresh token.
Map<String, Object?> sessionForPage({required String accessToken, required int expiresAt, required Map<String, dynamic> user, required int nowSeconds}) => {
      'access_token': accessToken,
      'refresh_token': '',
      'token_type': 'bearer',
      'expires_in': expiresAt - nowSeconds,
      'expires_at': expiresAt,
      'user': user,
    };


/// The page address ("#my/learn/work") to send to the person's computer, from the address of the page open in the app.
/// Only the part after the # is kept, without a query; anything unusual becomes the home page, so a note to oneself can never hold a script or another site.
String handoffLinkFor(String? pageUrl) {
  final u = pageUrl == null ? null : Uri.tryParse(pageUrl);
  final h = u == null || u.fragment.isEmpty ? '' : '#${u.fragment.split('?').first}';
  return appLink.hasMatch(h) ? h : '#dashboard';
}

String _js(Object? v) => jsonEncode(v).replaceAll('\u2028', r'\u2028').replaceAll('\u2029', r'\u2029');

/// The script that puts [session] into the page's storage. It answers 'changed', 'same' (that access token is already there) or 'error'.
/// Null when the page is not ours, the address is not a Supabase project, or the token has under a minute left.
String? handoffScript(Uri page, {required String siteHost, required String supabaseUrl, required Map<String, Object?> session, required int nowSeconds}) {
  if (!isOurPage(page, siteHost)) return null;
  final host = Uri.tryParse(supabaseUrl)?.host ?? '';
  if (!host.endsWith('.supabase.co')) return null;
  final exp = session['expires_at'];
  if (exp is! int || exp - nowSeconds < 60) return null;
  if (session['refresh_token'] != '' || '${session['access_token'] ?? ''}'.isEmpty) return null;
  return "(function(){try{var k=${_js(pageStorageKey(supabaseUrl))},s=${_js(session)};"
      "var c=localStorage.getItem(k);"
      "if(c){try{if(JSON.parse(c).access_token===s.access_token)return 'same';}catch(e){}}"
      "localStorage.setItem(k,JSON.stringify(s));return 'changed';}catch(e){return 'error';}})()";
}

/// The script that removes the page's login (used when the person signs out of the app). Null for a page that is not ours.
String? signOutScript(Uri page, {required String siteHost, required String supabaseUrl}) {
  if (!isOurPage(page, siteHost)) return null;
  return "(function(){try{localStorage.removeItem(${_js(pageStorageKey(supabaseUrl))});return 'cleared';}catch(e){return 'error';}})()";
}

/// The script that gives a page of ours the language, theme and data saving chosen in the app, so that nobody goes from Amharic to
/// English, or from a dark screen to a white one, by opening a page. Before the page has started it only leaves the choices in its
/// storage; afterwards it changes what is on screen, and only what differs. Null for a page that is not ours.
String? lookScript(Uri page, {required String siteHost, required String lang, required String theme, required bool lowData}) {
  if (!isOurPage(page, siteHost)) return null;
  return "(function(){try{var L=${_js(lang)},T=${_js(theme)},D=$lowData,s=localStorage,S=window.STEM||{};"
      "if(S.i18n&&S.i18n.set){if(S.i18n.lang!==L)S.i18n.set(L);}else s.setItem('dscLang',L);"
      "if(S.theme&&S.theme.set){if(S.theme.mode!==T)S.theme.set(T);}else s.setItem('dscTheme',T);"
      "if(D)s.setItem('askolar_lowdata','on');else if(s.getItem('askolar_lowdata')==='on')s.removeItem('askolar_lowdata');"
      "if(S.lowData&&S.lowData.mark)S.lowData.mark();}catch(e){}})()";
}

/// How soon before a token runs out the app renews it, and how often it checks while a page is open.
const handoffRenewBeforeSeconds = 600;
const handoffCheckEvery = Duration(minutes: 20);
