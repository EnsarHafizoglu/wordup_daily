import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wordup_daily/data/repositories/auth_repository.dart';

void main() {
  const userId = '11111111-1111-4111-8111-111111111111';

  test('profile updates return the updated row without a second upsert',
      () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      httpClient: MockClient((request) async {
        requests.add(request);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(_profile(userId, body['display_name'] as String)),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = AuthRepository(client);

    final profile = await repository.updateProfile(
      userId: userId,
      displayName: '  İpek   Çelik ',
    );

    expect(profile.displayName, 'İpek Çelik');
    expect(requests, hasLength(1));
    expect(requests.single.method, 'PATCH');
    expect(requests.single.url.path, '/rest/v1/profiles');
  });

  test('identical concurrent profile updates share one Supabase request',
      () async {
    final gate = Completer<void>();
    var requestCount = 0;
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      httpClient: MockClient((request) async {
        requestCount++;
        await gate.future;
        return http.Response(
          jsonEncode(_profile(userId, 'Ada Lovelace')),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = AuthRepository(client);

    final first = repository.updateProfile(
      userId: userId,
      displayName: 'Ada Lovelace',
    );
    final second = repository.updateProfile(
      userId: userId,
      displayName: 'Ada Lovelace',
    );
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    final results = await Future.wait([first, second]);

    expect(requestCount, 1);
    expect(results.map((profile) => profile.displayName),
        ['Ada Lovelace', 'Ada Lovelace']);
  });

  test('invalid names fail before a network request', () async {
    var requestCount = 0;
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      httpClient: MockClient((request) async {
        requestCount++;
        return http.Response('{}', 200, request: request);
      }),
    );
    addTearDown(client.dispose);
    final repository = AuthRepository(client);

    expect(
      () => repository.updateProfile(userId: userId, displayName: '   '),
      throwsFormatException,
    );
    expect(requestCount, 0);
  });

  test(
      'server failures are propagated without retrying the update as an upsert',
      () async {
    var requestCount = 0;
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      httpClient: MockClient((request) async {
        requestCount++;
        expect(request.method, 'PATCH');
        return http.Response(
          jsonEncode({'message': 'server unavailable', 'code': '503'}),
          503,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = AuthRepository(client);

    await expectLater(
      repository.updateProfile(userId: userId, displayName: 'Ada Lovelace'),
      throwsA(isA<PostgrestException>()),
    );
    expect(requestCount, 1);
  });
}

Map<String, dynamic> _profile(String id, String displayName) => {
      'id': id,
      'display_name': displayName,
      'level': 'A1',
      'daily_goal': 10,
      'created_at': '2026-10-19T00:00:00.000Z',
      'updated_at': '2026-10-19T00:01:00.000Z',
    };
