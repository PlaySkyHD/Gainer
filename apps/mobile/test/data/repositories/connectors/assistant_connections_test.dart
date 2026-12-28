import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/repositories/connectors/assistant_connections.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';

final _chatGpt = ApiConnectorSession(
  id: '20000000-0000-4000-8000-000000000001',
  name: 'ChatGPT',
  createdAt: DateTime.utc(2026, 11, 20),
  lastUsedAt: DateTime.utc(2026, 11, 26),
);

final _claude = ApiConnectorSession(
  id: '20000000-0000-4000-8000-000000000002',
  name: 'Claude',
  createdAt: DateTime.utc(2026, 11, 20),
  lastUsedAt: DateTime.utc(2026, 11, 26),
);

void main() {
  late _Api api;
  late AssistantConnections assistants;

  setUp(() {
    api = _Api();
    assistants = AssistantConnections(api: api, online: true);
  });
  tearDown(() => api.close());

  test('is unknown until the list has loaded once', () async {
    expect(assistants.connected.value, isNull);

    api.answer([_chatGpt]);
    expect(await assistants.list(), [_chatGpt]);
    expect(assistants.connected.value, isTrue);

    api.answer([]);
    await assistants.list();
    expect(assistants.connected.value, isFalse);
  });

  test('a failed refresh keeps the last state and stays silent', () async {
    api.answer([_chatGpt]);
    await assistants.refresh();
    api.fail();
    await assistants.refresh();

    expect(api.requests, hasLength(2));
    expect(assistants.connected.value, isTrue);
  });

  test('a failed list keeps the last state and reports the error', () async {
    api.fail();
    await expectLater(assistants.list(), throwsA(isA<ApiException>()));
    expect(assistants.connected.value, isNull);
  });

  test('refresh runs one request at a time', () async {
    final first = assistants.refresh();
    // Verbunden, während die erste Abfrage noch läuft.
    final second = assistants.refresh();
    expect(api.requests, hasLength(1));

    api.answer([_chatGpt]);
    api.requests.single.complete([]);
    await Future.wait([first, second]);
    expect(api.requests, hasLength(2));
    expect(assistants.connected.value, isTrue);
  });

  test('every short sequence ends with the state of the server', () async {
    for (var length = 1; length <= 4; length++) {
      final count = pow(_Step.values.length, length).toInt();
      for (var code = 0; code < count; code++) {
        await _play([
          for (var i = 0, rest = code; i < length; i++)
            _Step.values[(rest ~/ pow(_Step.values.length, i)) %
                _Step.values.length],
        ]);
      }
    }
  });

  test('an older answer never replaces a newer state', () async {
    final older = assistants.list();
    final newer = assistants.list();
    api.requests[1].complete([]);
    await newer;
    api.requests[0].complete([_chatGpt]);
    await older;

    expect(assistants.connected.value, isFalse);
  });

  test('an answer from before a removal does not count', () async {
    final before = assistants.list();
    await assistants.remove(_chatGpt.id);
    api.requests.single.complete([_chatGpt]);
    await before;

    expect(api.deleted, [_chatGpt.id]);
    expect(assistants.connected.value, isNull);
  });

  test('a removal updates the state without a reload', () async {
    api.answer([_chatGpt, _claude]);
    await assistants.list();
    await assistants.remove(_chatGpt.id);
    expect(assistants.connected.value, isTrue);

    // Schon auf einem anderen Gerät getrennt.
    api.deleteStatus = 404;
    await expectLater(
      assistants.remove(_claude.id),
      throwsA(isA<ApiException>()),
    );
    expect(assistants.connected.value, isFalse);
  });

  test('a failed removal keeps the state', () async {
    api.answer([_chatGpt]);
    await assistants.list();
    api.deleteStatus = 503;
    await expectLater(
      assistants.remove(_chatGpt.id),
      throwsA(isA<ApiException>()),
    );
    expect(assistants.connected.value, isTrue);
  });

  test('offline never calls the server', () async {
    final offline = AssistantConnections(api: api, online: false);

    await offline.refresh();
    await expectLater(offline.list(), throwsA(isA<ApiException>()));
    await expectLater(offline.remove('id'), throwsA(isA<ApiException>()));

    expect(api.requests, isEmpty);
    expect(api.deleted, isEmpty);
    expect(offline.connected.value, isNull);
  });
}

enum _Step { connect, disconnect, refresh, list, answerOldest, answerNewest }

/// Spielt [steps] und lädt zum Schluss nach. Soll: der Stand des Servers, und
/// der Merker ist gesetzt, sobald eine Antwort einen Assistenten enthielt.
Future<void> _play(List<_Step> steps) async {
  final server = _SnapshotApi();
  var marked = false;
  final assistants = AssistantConnections(
    api: server,
    online: true,
    onConnected: () async => marked = true,
  );
  for (final step in steps) {
    switch (step) {
      case _Step.connect:
        server.connected = true;
      case _Step.disconnect:
        await assistants.remove(_chatGpt.id);
        expect(assistants.connected.value, isNot(isTrue), reason: '$steps');
      case _Step.refresh:
        unawaited(assistants.refresh());
      case _Step.list:
        unawaited(assistants.list());
      case _Step.answerOldest:
        server.answerAt(0);
      case _Step.answerNewest:
        server.answerAt(server.pending.length - 1);
    }
    await pumpEventQueue(times: 5);
  }
  final last = assistants.refresh();
  while (server.pending.isNotEmpty) {
    server.answerAt(0);
    await pumpEventQueue(times: 5);
  }
  await last;
  expect(assistants.connected.value, server.connected, reason: '$steps');
  expect(marked, server.answeredConnected, reason: '$steps');
  server.close();
}

/// Jede Antwort zeigt den Stand vom Beginn ihrer Abfrage.
class _SnapshotApi extends _Api {
  bool connected = false;
  bool answeredConnected = false;
  final pending = <(bool, Completer<List<ApiConnectorSession>>)>[];

  void answerAt(int index) {
    if (pending.isEmpty) return;
    final (wasConnected, request) = pending.removeAt(index);
    answeredConnected |= wasConnected;
    request.complete([if (wasConnected) _chatGpt]);
  }

  @override
  Future<List<ApiConnectorSession>> listConnectors() {
    final request = Completer<List<ApiConnectorSession>>();
    pending.add((connected, request));
    return request.future;
  }

  @override
  Future<void> deleteConnector(String id) async => connected = false;
}

class _Api extends ApiClient {
  _Api()
    : super(
        configuration: ApiConfiguration(
          apiOrigin: Uri.parse('https://api.example.test'),
        ),
      );

  final requests = <Completer<List<ApiConnectorSession>>>[];
  final deleted = <String>[];
  int? deleteStatus;
  Completer<List<ApiConnectorSession>>? _next;

  void answer(List<ApiConnectorSession> connectors) =>
      _next = Completer()..complete(connectors);

  void fail() {
    final next = _next = Completer();
    next.future.ignore();
    next.completeError(
      const ApiException(
        statusCode: 503,
        code: 'http_503',
        message: 'unavailable',
      ),
    );
  }

  @override
  Future<List<ApiConnectorSession>> listConnectors() {
    final request = _next ?? Completer<List<ApiConnectorSession>>();
    _next = null;
    requests.add(request);
    return request.future;
  }

  @override
  Future<void> deleteConnector(String id) async {
    if (deleteStatus case final status?) {
      throw ApiException(
        statusCode: status,
        code: 'http_$status',
        message: 'failed',
      );
    }
    deleted.add(id);
  }
}
