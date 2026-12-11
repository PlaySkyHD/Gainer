import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sharing/share_link_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/domain/models/sharing/share_link.dart';

const _workoutId = '10000000-0000-4000-8000-000000000001';
const _linkId = '20000000-0000-4000-8000-000000000002';
const _otherLinkId = '20000000-0000-4000-8000-000000000003';
const _cardioLinkId = '20000000-0000-4000-8000-000000000004';
const _path = '/s/abcdefghijklmnopqrstuv';
const _cardioSessionId = '40000000-0000-4000-8000-000000000004';

void main() {
  late _Server server;
  late ApiClient api;

  setUp(() async {
    server = await _Server.start();
    api = ApiClient(
      configuration: ApiConfiguration(
        apiOrigin: server.origin,
        allowInsecureLoopbackForDevelopment: true,
      ),
    );
  });

  tearDown(() async {
    api.close();
    await server.close();
  });

  ApiShareLinkRepository repository({bool online = true}) =>
      ApiShareLinkRepository(api: api, online: online);

  group('create', () {
    test(
      'sends the workout contract and builds the link from origin and path',
      () async {
        server.respond(201, {
          'id': _linkId,
          'path': _path,
          'title': 'Push A',
          'expiresAt': '2027-01-09T12:00:00Z',
        });

        final created = await repository().create(
          const ShareLinkDraft(target: ShareLinkTarget.workout(_workoutId)),
        );

        final request = server.requests.single;
        expect(request.method, 'POST');
        expect(request.path, '/api/v1/share-links');
        // Ein Training sendet keine Mahlzeiten, auch wenn der Standard an ist;
        // Puls geht immer mit, damit ein fehlendes Feld nie „an“ heißt.
        expect(request.body, {
          'kind': 'workout',
          'workoutId': _workoutId,
          'localDate': null,
          'expiresInDays': 30,
          'includeNotes': false,
          'includeBodyWeight': false,
          'includeMeals': false,
          'includeHeartRate': true,
          'displayName': null,
        });
        expect(created.id, _linkId);
        expect(created.url.toString(), '${server.origin}$_path');
        expect(created.title, 'Push A');
        expect(created.expiresAt, DateTime.utc(2027, 1, 9, 12));
      },
    );

    test('sends the day contract with trimmed name and no expiry', () async {
      server.respond(201, {
        'id': _linkId,
        'path': _path,
        'title': 'Tag · Di., 8. Dez.',
        'expiresAt': null,
      });

      final created = await repository().create(
        const ShareLinkDraft(
          target: ShareLinkTarget.day('2026-12-08'),
          expiry: ShareLinkExpiry.untilRevoked,
          contents: ShareLinkContents(
            notes: true,
            bodyWeight: true,
            heartRate: false,
          ),
          displayName: '  Testname ',
        ),
      );

      expect(server.requests.single.body, {
        'kind': 'day',
        'workoutId': null,
        'localDate': '2026-12-08',
        'expiresInDays': null,
        'includeNotes': true,
        'includeBodyWeight': true,
        'includeMeals': true,
        'includeHeartRate': false,
        'displayName': 'Testname',
      });
      expect(created.expiresAt, isNull);
    });

    test(
      'sends a week and a month with their date and without notes',
      () async {
        for (final (target, wire, date) in const [
          (ShareLinkTarget.week('2026-11-30'), 'week', '2026-11-30'),
          (ShareLinkTarget.month('2026-11-01'), 'month', '2026-11-01'),
        ]) {
          server.respond(201, {
            'id': _linkId,
            'path': _path,
            'title': 'KW 49',
            'expiresAt': null,
          });

          await repository().create(
            ShareLinkDraft(
              target: target,
              contents: const ShareLinkContents(notes: true, bodyWeight: true),
            ),
          );

          // Woche und Monat zeigen weder Notizen noch Puls; der
          // Mahlzeitenschalter steht für die Eiweißquellen.
          expect(server.requests.last.body, {
            'kind': wire,
            'workoutId': null,
            'localDate': date,
            'expiresInDays': 30,
            'includeNotes': false,
            'includeBodyWeight': true,
            'includeMeals': true,
            'includeHeartRate': false,
            'displayName': null,
          });
        }
      },
    );

    test('sends a cardio session with its id and heart rate off', () async {
      server.respond(201, {
        'id': _linkId,
        'path': _path,
        'title': 'Laufen über 5,2 km in 26:00 min',
        'expiresAt': '2027-01-09T12:00:00Z',
      });

      await repository().create(
        ShareLinkDraft(
          target: const ShareLinkTarget.cardio(_cardioSessionId),
          contents: ShareLinkKind.cardio.defaultContents.copyWith(
            bodyWeight: true,
          ),
        ),
      );

      // Cardio kennt weder Körpergewicht noch Mahlzeiten; Puls ist aus, bis
      // der Nutzer ihn einschaltet.
      expect(server.requests.single.body, {
        'kind': 'cardio',
        'workoutId': null,
        'localDate': null,
        'cardioSessionId': _cardioSessionId,
        'expiresInDays': 30,
        'includeNotes': false,
        'includeBodyWeight': false,
        'includeMeals': false,
        'includeHeartRate': false,
        'displayName': null,
      });
    });

    test('sends seven days and null for a blank name', () async {
      server.respond(201, {
        'id': _linkId,
        'path': _path,
        'title': 'Tag',
        'expiresAt': '2026-12-17T12:00:00Z',
      });

      await repository().create(
        const ShareLinkDraft(
          target: ShareLinkTarget.day('2026-12-08'),
          expiry: ShareLinkExpiry.sevenDays,
          contents: ShareLinkContents(meals: false),
          displayName: '   ',
        ),
      );

      final body = server.requests.single.body! as Map<String, Object?>;
      expect(body['expiresInDays'], 7);
      expect(body['includeMeals'], false);
      expect(body['displayName'], isNull);
    });

    test('rejects a path that would leave the configured origin', () async {
      for (final path in [
        '//evil.example/s/abcdefghijklmnopqrstuv',
        'https://evil.example/s/abcdefghijklmnopqrstuv',
        '/s/abc',
        '/s/abcdefghijklmnopqrstuv?x=1',
      ]) {
        server.respond(201, {
          'id': _linkId,
          'path': path,
          'title': 'Push A',
          'expiresAt': null,
        });
        await expectLater(
          repository().create(
            const ShareLinkDraft(target: ShareLinkTarget.workout(_workoutId)),
          ),
          throwsA(_failure(ShareLinkFailure.failed)),
          reason: path,
        );
      }
    });

    test('maps problem codes to failures', () async {
      final cases = {
        (400, 'share_link_invalid'): ShareLinkFailure.invalid,
        (400, 'share_link_too_large'): ShareLinkFailure.tooLarge,
        (404, 'share_link_not_found'): ShareLinkFailure.notFound,
        (404, 'share_link_day_empty'): ShareLinkFailure.emptyDay,
        (404, 'share_link_period_empty'): ShareLinkFailure.emptyPeriod,
        (409, 'share_link_limit_reached'): ShareLinkFailure.limitReached,
        (429, 'rate_limited'): ShareLinkFailure.rateLimited,
        (429, null): ShareLinkFailure.rateLimited,
        (500, null): ShareLinkFailure.failed,
      };
      for (final MapEntry(key: (status, code), value: failure)
          in cases.entries) {
        server.respond(status, {'title': 'Problem', 'code': ?code});
        await expectLater(
          repository().create(
            const ShareLinkDraft(target: ShareLinkTarget.workout(_workoutId)),
          ),
          throwsA(_failure(failure)),
          reason: '$status $code',
        );
      }
    });

    test('a network error counts as offline', () async {
      await server.close();

      await expectLater(
        repository().create(
          const ShareLinkDraft(target: ShareLinkTarget.workout(_workoutId)),
        ),
        throwsA(_failure(ShareLinkFailure.offline)),
      );
    });

    test('an offline account sends nothing', () async {
      final offline = repository(online: false);

      await expectLater(
        offline.create(
          const ShareLinkDraft(target: ShareLinkTarget.workout(_workoutId)),
        ),
        throwsA(_failure(ShareLinkFailure.offline)),
      );
      await expectLater(
        offline.list(),
        throwsA(_failure(ShareLinkFailure.offline)),
      );
      await expectLater(
        offline.revoke(_linkId),
        throwsA(_failure(ShareLinkFailure.offline)),
      );
      expect(server.requests, isEmpty);
    });
  });

  test('the link is always the app origin plus the path', () {
    final client = ApiClient(
      configuration: ApiConfiguration(
        apiOrigin: Uri.parse('https://api.gainer.example'),
      ),
    );
    addTearDown(client.close);

    expect(
      ApiShareLinkRepository(api: client, online: true).linkFor(_path),
      Uri.parse('https://api.gainer.example/s/abcdefghijklmnopqrstuv'),
    );
  });

  test('lists active links newest first and counts them', () async {
    server.respond(200, {
      'items': [
        {
          'id': _linkId,
          'kind': 'workout',
          'workoutId': _workoutId,
          'localDate': null,
          'title': 'Push A',
          'includeNotes': true,
          'includeBodyWeight': false,
          'includeMeals': false,
          'includeHeartRate': true,
          'displayName': 'Testname',
          'createdAt': '2026-12-08T18:00:00Z',
          'expiresAt': '2027-01-07T18:00:00Z',
        },
        {
          'id': _cardioLinkId,
          'kind': 'cardio',
          'workoutId': null,
          'localDate': null,
          'cardioSessionId': _cardioSessionId,
          'title': 'Laufen über 5,2 km in 26:00 min',
          'includeNotes': false,
          'includeBodyWeight': false,
          'includeMeals': false,
          'includeHeartRate': true,
          'displayName': null,
          'createdAt': '2026-12-08T12:00:00Z',
          'expiresAt': '2027-01-07T12:00:00Z',
        },
        {
          'id': _otherLinkId,
          'kind': 'day',
          'workoutId': null,
          'localDate': '2026-12-01',
          'title': 'Tag · Di., 1. Dez.',
          'includeNotes': false,
          'includeBodyWeight': true,
          'includeMeals': true,
          'displayName': null,
          'createdAt': '2026-12-01T20:00:00Z',
          'expiresAt': null,
        },
      ],
    });
    final links = repository();
    expect(links.activeCount.value, isNull);

    final items = await links.list();

    expect(server.requests.single.method, 'GET');
    expect(server.requests.single.path, '/api/v1/share-links');
    expect(items.map((link) => link.id), [
      _linkId,
      _cardioLinkId,
      _otherLinkId,
    ]);
    final workout = items.first;
    expect(workout.kind, ShareLinkKind.workout);
    expect(workout.target.workoutId, _workoutId);
    expect(workout.contents.notes, isTrue);
    expect(workout.contents.heartRate, isTrue);
    expect(workout.displayName, 'Testname');
    expect(workout.createdAt, DateTime.utc(2026, 12, 8, 18));
    expect(workout.expiresAt, DateTime.utc(2027, 1, 7, 18));
    final cardio = items[1];
    expect(cardio.kind, ShareLinkKind.cardio);
    expect(cardio.kind.label, 'Cardio');
    expect(cardio.target.cardioSessionId, _cardioSessionId);
    expect(
      cardio.contents.describe(cardio.kind),
      'Distanz, Tempo, Energie, Puls',
    );
    final day = items.last;
    expect(day.kind, ShareLinkKind.day);
    expect(day.target.localDate, '2026-12-01');
    expect(day.contents.bodyWeight, isTrue);
    expect(day.contents.meals, isTrue);
    expect(
      day.contents.heartRate,
      isFalse,
      reason: 'ein älterer Server ohne Feld zeigt keinen Puls',
    );
    expect(day.expiresAt, isNull);
    expect(links.activeCount.value, 3);
  });

  test('an invalid list response fails', () async {
    server.respond(200, {
      'items': [
        {'id': _linkId, 'kind': 'week'},
      ],
    });

    await expectLater(
      repository().list(),
      throwsA(_failure(ShareLinkFailure.failed)),
    );
  });

  test('revokes with DELETE and keeps the count current', () async {
    server.respond(200, {'items': <Object?>[]});
    final links = repository();
    await links.list();
    server.respond(201, {
      'id': _linkId,
      'path': _path,
      'title': 'Push A',
      'expiresAt': null,
    });
    await links.create(
      const ShareLinkDraft(target: ShareLinkTarget.workout(_workoutId)),
    );
    expect(links.activeCount.value, 1);

    server.respond(204, null);
    await links.revoke(_linkId);

    final request = server.requests.last;
    expect(request.method, 'DELETE');
    expect(request.path, '/api/v1/share-links/$_linkId');
    expect(links.activeCount.value, 0);
  });

  test('a link that is already gone counts as ended', () async {
    server.respond(404, {'code': 'share_link_not_found'});

    await repository().revoke(_linkId);

    expect(server.requests.single.method, 'DELETE');
  });

  test('other revoke failures surface', () async {
    server.respond(500, {'title': 'Fehler'});

    await expectLater(
      repository().revoke(_linkId),
      throwsA(_failure(ShareLinkFailure.failed)),
    );
  });
}

Matcher _failure(ShareLinkFailure failure) => isA<ShareLinkException>().having(
  (error) => error.failure,
  'failure',
  failure,
);

class _Request {
  _Request(this.method, this.path, this.body);

  final String method;
  final String path;
  final Object? body;
}

/// Lokaler Server, der jede Anfrage mit der zuletzt gesetzten Antwort
/// beantwortet und Methode, Pfad und JSON-Body festhält.
class _Server {
  _Server(this._server) {
    _subscription = _server.listen((request) => unawaited(_handle(request)));
  }

  final HttpServer _server;
  late final StreamSubscription<HttpRequest> _subscription;
  final requests = <_Request>[];
  int _status = 200;
  Object? _body;
  bool _closed = false;

  Uri get origin =>
      Uri(scheme: 'http', host: _server.address.address, port: _server.port);

  static Future<_Server> start() async =>
      _Server(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  void respond(int status, Object? body) {
    _status = status;
    _body = body;
  }

  Future<void> _handle(HttpRequest request) async {
    final text = await utf8.decoder.bind(request).join();
    requests.add(
      _Request(
        request.method,
        request.uri.path,
        text.isEmpty ? null : jsonDecode(text),
      ),
    );
    request.response.statusCode = _status;
    if (_body != null) {
      request.response.headers.contentType = _status >= 400
          ? ContentType('application', 'problem+json', charset: 'utf-8')
          : ContentType.json;
      request.response.write(jsonEncode(_body));
    }
    await request.response.close();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _subscription.cancel();
    await _server.close(force: true);
  }
}
