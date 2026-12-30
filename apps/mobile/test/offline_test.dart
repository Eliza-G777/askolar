import 'dart:convert';
import 'dart:io';

import 'package:supademy_mobile/offline.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// A network that can be cut, and that counts what reached it.
class Net extends http.BaseClient {
  var down = false;
  var status = 200;
  var body = '[{"id":1}]';
  final seen = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) async {
    if (down) throw http.ClientException('no network');
    seen.add('${r.method} ${r.url.path}');
    return http.StreamedResponse(Stream.value(utf8.encode(body)), status, headers: {'content-type': 'application/json', 'content-range': '0-0/1'});
  }
}

Uri rest(String path) => Uri.parse('https://demo.supabase.co/rest/v1/$path');

void main() {
  late Net net;
  late MemoryStore store;
  var who = 'liya';
  late OfflineClient client;

  setUp(() {
    net = Net();
    store = MemoryStore();
    who = 'liya';
    client = OfflineClient(net, store, userId: () => who);
  });

  test('a read that worked is given back when the network is gone, and says so', () async {
    expect((await client.get(rest('courses?select=id'))).body, '[{"id":1}]');
    expect(client.offline.value, isFalse);
    net.down = true;
    final again = await client.get(rest('courses?select=id'));
    expect(again.statusCode, 200);
    expect(again.body, '[{"id":1}]');
    expect(again.headers['content-type'], 'application/json');
    expect(again.headers['content-range'], '0-0/1');
    expect(client.offline.value, isTrue);
    net.down = false;
    await client.get(rest('courses?select=id'));
    expect(client.offline.value, isFalse);
  });

  test('a read the database only answers is kept too, by its arguments', () async {
    await client.post(rest('rpc/next_up'), body: '{"p_limit":5}');
    net.down = true;
    expect((await client.post(rest('rpc/next_up'), body: '{"p_limit":5}')).body, '[{"id":1}]');
    await expectLater(client.post(rest('rpc/next_up'), body: '{"p_limit":9}'), throwsA(isA<http.ClientException>()));
  });

  test('one row and a list from the same address are not mistaken for each other', () async {
    await client.get(rest('profiles?select=full_name'), headers: {'Accept': 'application/vnd.pgrst.object+json'});
    net.down = true;
    await expectLater(client.get(rest('profiles?select=full_name')), throwsA(isA<http.ClientException>()));
    expect((await client.get(rest('profiles?select=full_name'), headers: {'accept': 'application/vnd.pgrst.object+json'})).statusCode, 200);
  });

  test('writes, sign-in, exam papers and answer keys are never kept', () async {
    Future<void> once() async {
      await client.post(rest('rpc/submit_exam'), body: '{}');
      await client.post(rest('rpc/get_exam_paper'), body: '{}');
      await client.post(rest('rpc/competition_my_questions'), body: '{}');
      await client.post(rest('submissions'), body: '{}');
      await client.get(rest('exam_questions?select=answer'));
      await client.post(Uri.parse('https://demo.supabase.co/auth/v1/token'), body: '{}');
      await client.get(Uri.parse('https://demo.supabase.co/storage/v1/object/x'));
    }

    await once();
    expect(store.map, isEmpty);
    net.down = true;
    for (final call in [
      () => client.post(rest('rpc/submit_exam'), body: '{}'),
      () => client.post(rest('rpc/get_exam_paper'), body: '{}'),
      () => client.get(rest('exam_questions?select=answer')),
    ]) {
      await expectLater(call(), throwsA(isA<http.ClientException>()));
    }
  });

  test('another person never gets it, and sign-out throws it away', () async {
    await client.get(rest('profiles?select=full_name'));
    net.down = true;
    who = 'natnael';
    await expectLater(client.get(rest('profiles?select=full_name')), throwsA(isA<http.ClientException>()));
    who = 'liya';
    expect((await client.get(rest('profiles?select=full_name'))).statusCode, 200);
    await client.forget();
    expect(client.offline.value, isFalse);
    await expectLater(client.get(rest('profiles?select=full_name')), throwsA(isA<http.ClientException>()));
  });

  test('a refusal is passed on and not kept', () async {
    net.status = 401;
    expect((await client.get(rest('courses?select=id'))).statusCode, 401);
    expect(store.map, isEmpty);
  });

  test('the phone keeps a limited number of answers in its own folder, and can empty it', () async {
    final tmp = await Directory.systemTemp.createTemp('askolar_offline');
    addTearDown(() async { if (await tmp.exists()) await tmp.delete(recursive: true); });
    final folder = FolderStore(folder: () async => tmp, most: 2);
    await folder.write('a.json', 'first');
    await File('${tmp.path}/saved_answers/a.json').setLastModified(DateTime(2020));
    await folder.write('b.json', 'second');
    await folder.write('c.json', 'third');
    expect(await folder.read('a.json'), isNull);
    expect(await folder.read('b.json'), 'second');
    expect(await folder.read('c.json'), 'third');
    await folder.clear();
    expect(await folder.read('c.json'), isNull);
  });
}
