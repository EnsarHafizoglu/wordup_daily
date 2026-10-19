import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wordup_daily/data/repositories/word_repository.dart';

void main() {
  const userId = '11111111-1111-4111-8111-111111111111';

  test('daily goal count reads unique learned words, not legacy counters',
      () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode([
            {'word_id': '22222222-2222-4222-8222-222222222222'},
            {'word_id': '33333333-3333-4333-8333-333333333333'},
          ]),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = WordRepository(client);

    expect(await repository.fetchTodayNewWordCount(userId), 2);

    expect(requests, hasLength(1));
    expect(requests.single.url.path, '/rest/v1/daily_word_activity');
    expect(requests.single.url.queryParameters['user_id'], 'eq.$userId');
    expect(
      requests.single.url.queryParameters['activity_date'],
      'eq.${DateTime.now().toIso8601String().substring(0, 10)}',
    );
    expect(requests.single.url.queryParameters['is_new'], 'eq.true');
  });

  test('today study count includes new and review words', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode([
            {'word_id': '22222222-2222-4222-8222-222222222222'},
            {'word_id': '33333333-3333-4333-8333-333333333333'},
          ]),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = WordRepository(client);

    expect(await repository.fetchTodayStudyWordCount(userId), 2);

    expect(requests, hasLength(1));
    expect(requests.single.url.path, '/rest/v1/daily_word_activity');
    expect(requests.single.url.queryParameters['user_id'], 'eq.$userId');
    expect(requests.single.url.queryParameters['is_new'], isNull);
  });

  test('today study words include remote word IDs for the signed-in user',
      () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode([
            {'word_id': 'remote-word-a'},
            {'word_id': 'remote-word-b'},
          ]),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = WordRepository(client);

    expect(await repository.fetchTodayStudyWordIds(userId), {
      'remote-word-a',
      'remote-word-b',
    });

    expect(requests, hasLength(1));
    expect(requests.single.url.path, '/rest/v1/daily_word_activity');
    expect(requests.single.url.queryParameters['user_id'], 'eq.$userId');
    expect(
      requests.single.url.queryParameters['activity_date'],
      'eq.${DateTime.now().toIso8601String().substring(0, 10)}',
    );
  });

  test('daily goal completion uses all studied words', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode([
            {
              'activity_date': '2026-10-19',
              'studied_count': 15,
              'daily_goal': 15,
            },
            {
              'activity_date': '2026-10-18',
              'studied_count': 14,
              'daily_goal': 15,
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repository = WordRepository(client);

    expect(await repository.fetchGoalCompletedStudyDateKeys(userId), {
      '2026-10-19',
    });
    expect(
      requests.single.url.queryParameters['select'],
      'activity_date,studied_count,daily_goal',
    );
  });
}
