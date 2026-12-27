/// Calls to the website's own server functions (/api/...): the AI and the accounts a school makes. They get the person's login
/// in a header, never in an address, and only at our own address.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'services.dart';

typedef SiteCall = Future<Map<String, dynamic>> Function(String path, Map<String, dynamic> body);

/// Sends [body] and returns the answer. A refusal is an [ActionFailure] in the server's words, no connection is [NoNetwork].
Future<Map<String, dynamic>> callSite(String path, Map<String, dynamic> body, {http.Client? client, String? token}) async {
  final c = client ?? http.Client(), login = token ?? Supabase.instance.client.auth.currentSession?.accessToken ?? '';
  try {
    final r = await c
        .post(Uri.parse('${AppConfig.siteUrl}$path'), headers: {'Content-Type': 'application/json', if (login.isNotEmpty) 'X-Brana-Auth': login}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 60));
    Object? out;
    try { out = jsonDecode(utf8.decode(r.bodyBytes)); } catch (_) {}
    if (out is Map && out['error'] != null) throw ActionFailure('${out['error']}');
    if (out is! Map || r.statusCode >= 300) throw const NoNetwork();   // a page instead of an answer: the site is down or being changed
    return out.cast<String, dynamic>();
  } on TimeoutException {
    throw const NoNetwork();
  } on http.ClientException {
    throw const NoNetwork();
  } finally {
    if (client == null) c.close();
  }
}
