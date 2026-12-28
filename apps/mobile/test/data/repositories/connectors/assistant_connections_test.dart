import 'dart:async';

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
    final second = assistants.refresh();
    expect(api.requests, hasLength(1));

    api.requests.single.complete([]);
    await Future.wait([first, second]);
    api.answer([]);
    await assistants.refresh();
    expect(api.requests, hasLength(2));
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
