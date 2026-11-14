import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportify/features/venues/data/venue_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs the real [VenueRepository] against a fake HTTP layer, so the request it builds can be checked.
void main() {
  late List<http.Request> sent;
  late http.Response Function(http.Request) respond;
  late VenueRepository repo;

  http.Response json(Object body, {int status = 200}) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  Map<String, Object?> row({String slug = 'harborfield', String opens = '07:00:00', List<String>? amenities}) => {
    'slug': slug,
    'name': 'Harborfield Sports Complex',
    'address': 'Jl. Sudirman No. 12, Jakarta Pusat',
    'city': 'Jakarta',
    'area': 'Downtown',
    'description': 'Outdoor fields.',
    'opens_at': opens,
    'closes_at': '22:00:00',
    'rating': 4.8,
    'review_count': 4,
    'amenities': amenities ?? ['fields', 'lights'],
  };

  setUp(() {
    sent = [];
    respond = (_) => json([]);
    final client = SupabaseClient(
      'http://127.0.0.1:54321',
      'sb_publishable_test',
      httpClient: MockClient((request) async {
        sent.add(request);
        final reply = respond(request);
        return http.Response(reply.body, reply.statusCode, headers: reply.headers, request: request);
      }),
    );
    repo = VenueRepository(client);
  });

  test('asks for the venues table in the order meant for showing', () async {
    await repo.fetchVenues();

    expect(sent, hasLength(1));
    expect(sent.single.method, 'GET');
    expect(sent.single.url.path, '/rest/v1/venues');
    expect(sent.single.url.queryParameters['order'], startsWith('sort_order.asc'));
    expect(sent.single.url.queryParameters['select'], contains('review_count'));
  });

  test('turns a row into a venue with clock times without seconds', () async {
    respond = (_) => json([row()]);
    final v = (await repo.fetchVenues()).single;

    expect(v.slug, 'harborfield');
    expect(v.area, 'Downtown');
    expect(v.rating, 4.8);
    expect(v.reviewCount, 4);
    expect(v.opensAt, '07:00');
    expect(v.hours, '07:00 - 22:00');
    expect(v.imageAsset, 'assets/images/venues/harborfield.jpg');
    expect(v.amenities, ['fields', 'lights']);
  });

  test('a rating that arrives as a whole number is still a number', () async {
    respond = (_) => json([row()..['rating'] = 5]);
    expect((await repo.fetchVenues()).single.rating, 5.0);
  });

  test('an amenity this version does not know is kept, not dropped', () async {
    respond = (_) => json([
      row(amenities: ['fields', 'sauna']),
    ]);
    expect((await repo.fetchVenues()).single.amenities, ['fields', 'sauna']);
  });

  test('no venues is an empty list', () async {
    expect(await repo.fetchVenues(), isEmpty);
  });

  test('a refusal from the server is thrown, not hidden', () async {
    respond = (_) => json({'code': '42501', 'message': 'permission denied'}, status: 403);
    await expectLater(repo.fetchVenues(), throwsA(isA<PostgrestException>()));
  });
}
