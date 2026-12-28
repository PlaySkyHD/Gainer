import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_native_features_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/german_date_time.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/access/connected_apps_screen.dart';
import 'package:gainer_mobile/ui/features/access/connector_guide_screen.dart';
import 'package:gainer_mobile/ui/features/access/passkeys_screen.dart';

import '../core/kennung_finder.dart';

const _userId = '10000000-0000-4000-8000-000000000001';
const _chatGptId = '20000000-0000-4000-8000-000000000001';
const _claudeId = '20000000-0000-4000-8000-000000000002';

const _mcpUrl = 'https://api.example.test/api/v1/mcp';

final _configuration = MobileAppConfiguration(
  api: Uri.parse('https://api.example.test'),
);

final _passkey = ApiPasskey(
  id: 'key',
  name: 'iPhone',
  createdAt: DateTime.utc(2026, 11),
);

ApiConnectorSession _chatGpt() => ApiConnectorSession(
  id: _chatGptId,
  name: 'ChatGPT',
  createdAt: DateTime.utc(2026, 11, 20, 12),
  lastUsedAt: DateTime.utc(2026, 11, 26, 12),
);

ApiConnectorSession _claude() => ApiConnectorSession(
  id: _claudeId,
  name: 'Claude',
  createdAt: DateTime.utc(2026, 11, 1, 12),
  lastUsedAt: DateTime.utc(2026, 11, 2, 12),
  canWrite: true,
);

/// Untertitel nach der Datumsregel, z. B. „Verbunden am 1. Nov. · zuletzt
/// genutzt 2. Nov. · darf eintragen“ (Jahr nur außerhalb des laufenden).
String _subtitle(ApiConnectorSession connector) =>
    'Verbunden am ${formatGermanDate(connector.createdAt)} · '
    'zuletzt genutzt ${formatGermanDate(connector.lastUsedAt)}'
    '${connector.canWrite ? ' · darf eintragen' : ''}';

final _claudeSubtitle = _subtitle(_claude());
final _chatGptSubtitle = _subtitle(_chatGpt());

void main() {
  testWidgets('marks apps that may enter data', (tester) async {
    final server = _ConnectorServer()
      ..connectors.addAll([_chatGpt(), _claude()]);
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller);

    expect(find.text(_claudeSubtitle), findsOneWidget);
    expect(find.text(_chatGptSubtitle), findsOneWidget);
    expect(find.textContaining('darf eintragen'), findsOneWidget);
  });

  testWidgets('empty state explains the setup and copies the MCP address', (
    tester,
  ) async {
    final server = _ConnectorServer();
    final controller = await _signedIn(tester, server);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpScreen(tester, controller);

    expect(find.text('Kein Assistent verbunden'), findsOneWidget);
    expect(find.textContaining('ChatGPT oder Claude'), findsOneWidget);
    expect(find.text('https://api.example.test/api/v1/mcp'), findsOneWidget);
    expect(find.text('KI-Assistent verbinden'), findsOneWidget);

    await tester.tap(find.text('https://api.example.test/api/v1/mcp'));
    await tester.pumpAndSettle();

    expect(copied, 'https://api.example.test/api/v1/mcp');
    expect(find.text('Kopiert'), findsOneWidget);
  });

  testWidgets('guide copies the MCP address', (tester) async {
    final server = _ConnectorServer()..connectors.add(_chatGpt());
    final controller = await _signedIn(tester, server);
    final copied = _captureClipboard(tester);

    await _pumpScreen(tester, controller);
    await tester.tap(find.text('KI-Assistent verbinden'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(_mcpUrl));
    await tester.pumpAndSettle();
    expect(copied(), _mcpUrl);
    expect(find.text('Kopiert'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Kopiert'), findsNothing);
    expect(find.text('Tippen zum Kopieren'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guide copies the text for the assistant', (tester) async {
    final controller = await _signedIn(tester, _ConnectorServer());
    final copied = _captureClipboard(tester);
    await _openGuide(tester, controller);

    await tester.tap(find.byKey(const ValueKey('connector-guide-import-text')));
    await tester.pumpAndSettle();

    expect(copied(), assistantImportText);
    expect(find.text('Kopiert'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Kopiert'), findsNothing);
  });

  testWidgets('guide leads to the passkeys first; the step goes once one '
      'exists', (tester) async {
    final server = _ConnectorServer();
    final controller = await _signedIn(tester, server);
    await _openGuide(tester, controller);
    final step = find.byKey(const ValueKey('connector-guide-add-passkey'));
    expect(step, findsOneWidget);

    await tester.tap(step);
    await tester.pumpAndSettle();
    expect(find.byType(PasskeysScreen), findsOneWidget);
    server.passkeys.add(_passkey);
    Navigator.of(tester.element(find.byType(PasskeysScreen))).pop();
    await tester.pumpAndSettle();

    expect(find.byType(ConnectorGuideScreen), findsOneWidget);
    expect(step, findsNothing);
  });

  for (final (name, prepare) in <(String, void Function(_ConnectorServer))>[
    ('with a passkey', (server) => server.passkeys.add(_passkey)),
    (
      'when the passkeys cannot be loaded',
      (server) => server.failPasskeys = true,
    ),
  ]) {
    testWidgets('guide has no passkey step $name', (tester) async {
      final server = _ConnectorServer();
      prepare(server);
      final controller = await _signedIn(tester, server);
      await _openGuide(tester, controller);

      expect(
        find.byKey(const ValueKey('connector-guide-add-passkey')),
        findsNothing,
      );
      expect(find.text(_mcpUrl), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('guide offline asks for nothing and still shows the steps', (
    tester,
  ) async {
    final server = _ConnectorServer()..offline = true;
    final controller = await _offline(tester, server);
    await _pumpScreen(
      tester,
      controller,
      home: ConnectorGuideScreen(controller: controller),
    );

    expect(server.passkeyCalls, 0);
    expect(
      find.byKey(const ValueKey('connector-guide-add-passkey')),
      findsNothing,
    );
    expect(find.text(_mcpUrl), findsOneWidget);
  });

  testWidgets('a failed copy reports it instead of "Kopiert"', (tester) async {
    final controller = await _signedIn(
      tester,
      _ConnectorServer()..connectors.add(_chatGpt()),
    );
    // Antwortet wie eine Plattform, die nur das Kopieren ablehnt.
    const codec = JSONMethodCodec();
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      SystemChannels.platform.name,
      (message) async {
        final call = codec.decodeMethodCall(message);
        return call.method == 'Clipboard.setData'
            ? codec.encodeErrorEnvelope(code: 'clipboard')
            : codec.encodeSuccessEnvelope(null);
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        SystemChannels.platform.name,
        null,
      ),
    );

    await _pumpScreen(tester, controller);
    await tester.tap(find.text(_mcpUrl));
    await tester.pump();

    expect(find.text('Kopiert'), findsNothing);
    expect(find.text('Kopieren fehlgeschlagen'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Tippen zum Kopieren'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('returning from the guide reloads the list', (tester) async {
    final server = _ConnectorServer()..connectors.add(_chatGpt());
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller);
    expect(server.listCalls, 1);
    await tester.tap(find.text('KI-Assistent verbinden'));
    await tester.pumpAndSettle();
    server.connectors.add(_claude());
    Navigator.of(tester.element(find.byType(ConnectorGuideScreen))).pop();
    await tester.pumpAndSettle();

    expect(server.listCalls, 2);
    expect(find.text('Claude'), findsOneWidget);
  });

  testWidgets('add section waits until the list has loaded', (tester) async {
    final server = _ConnectorServer()
      ..connectors.add(_chatGpt())
      ..holdList = true;
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller, settle: false);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(findKennung('Assistent hinzufügen'), findsNothing);
    expect(find.text(_mcpUrl), findsNothing);

    server.releaseList();
    await tester.pumpAndSettle();
    expect(findKennung('Assistent hinzufügen'), findsOneWidget);
  });

  testWidgets('tap and "Trennen" disconnects and reloads the list', (
    tester,
  ) async {
    final server = _ConnectorServer()
      ..connectors.addAll([_chatGpt(), _claude()]);
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller);
    expect(server.listCalls, 1);
    await tester.tap(find.text('ChatGPT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trennen'));
    await tester.pumpAndSettle();

    expect(server.deleted, [_chatGptId]);
    expect(server.listCalls, 2);
    expect(find.text('ChatGPT'), findsNothing);
    expect(find.text('Claude'), findsOneWidget);
    // Trennen bestätigt sich, statt still zu verschwinden.
    expect(tester.takeAnnouncements().single.message, 'ChatGPT getrennt');
    expect(tester.takeException(), isNull);
  });

  testWidgets('swipe and confirm disconnects and shows the empty state', (
    tester,
  ) async {
    final server = _ConnectorServer()..connectors.add(_chatGpt());
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller);
    await tester.drag(find.text('ChatGPT'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('ChatGPT trennen?'), findsOneWidget);
    await tester.tap(find.text('Trennen').last);
    await tester.pumpAndSettle();

    expect(server.deleted, [_chatGptId]);
    expect(server.listCalls, 2);
    expect(find.text('Kein Assistent verbunden'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('offers no second disconnect while one is running', (
    tester,
  ) async {
    final server = _ConnectorServer()
      ..connectors.addAll([_chatGpt(), _claude()])
      ..holdDelete = true;
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller);
    await tester.tap(find.text('ChatGPT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trennen'));
    await tester.pump();

    await tester.tap(find.text('Claude'));
    await tester.pumpAndSettle();
    expect(find.text('Trennen'), findsNothing);
    await tester.drag(find.text('Claude'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Claude trennen?'), findsNothing);

    server.release();
    await tester.pumpAndSettle();
    expect(server.deleted, [_chatGptId]);
    expect(find.text('Claude'), findsOneWidget);
  });

  testWidgets('a connection already gone counts as disconnected', (
    tester,
  ) async {
    final server = _ConnectorServer()
      ..connectors.add(_chatGpt())
      ..deleteError = const ApiException(
        statusCode: 404,
        code: 'connector_not_found',
        message: 'Not found.',
      );
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller);
    await tester.tap(find.text('ChatGPT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trennen'));
    await tester.pumpAndSettle();

    expect(
      find.text('Die Verbindung konnte nicht getrennt werden.'),
      findsNothing,
    );
    expect(server.listCalls, 2);
  });

  testWidgets('a failed disconnect is reported and the list reloaded', (
    tester,
  ) async {
    final server = _ConnectorServer()
      ..connectors.add(_chatGpt())
      ..deleteError = const ApiException(
        statusCode: 503,
        code: 'http_503',
        message: 'unavailable',
      );
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller);
    await tester.tap(find.text('ChatGPT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trennen'));
    await tester.pumpAndSettle();

    expect(
      find.text('Die Verbindung konnte nicht getrennt werden.'),
      findsOneWidget,
    );
    expect(find.text('ChatGPT'), findsOneWidget);
    expect(server.listCalls, 2);
  });

  testWidgets('a failed load shows the error and retries', (tester) async {
    final server = _ConnectorServer()
      ..connectors.add(_chatGpt())
      ..failList = true;
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller);
    expect(
      find.text(
        'KI-Assistenten konnten nicht geladen werden. Prüfe deine Verbindung.',
      ),
      findsOneWidget,
    );
    expect(find.text('ChatGPT'), findsNothing);
    expect(find.text('Kein Assistent verbunden'), findsNothing);
    expect(findKennung('Assistent hinzufügen'), findsNothing);
    expect(find.text(_mcpUrl), findsNothing);

    server.failList = false;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pumpAndSettle();

    expect(find.text('ChatGPT'), findsOneWidget);
    expect(find.text('Erneut versuchen'), findsNothing);
    expect(findKennung('Assistent hinzufügen'), findsOneWidget);
  });

  testWidgets('reloads by itself once the account is online again', (
    tester,
  ) async {
    final server = _ConnectorServer()
      ..connectors.add(_chatGpt())
      ..offline = true;
    final controller = await _offline(tester, server);

    await _pumpScreen(tester, controller);
    expect(server.listCalls, 0);
    expect(
      tester.getSemantics(find.text('Erneut versuchen')),
      isSemantics(hasEnabledState: true, isEnabled: false),
    );

    // Das Konto öffnet sich mit Verbindung neu, der Screen lädt selbst nach.
    server.offline = false;
    // Das alte Konto schließt während des Anmeldens; dafür Frames pumpen.
    var done = false;
    unawaited(
      controller
          .login('athlete@example.test', 'password')
          .whenComplete(() => done = true),
    );
    for (var i = 0; i < 50 && !done; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(done, isTrue);
    await tester.pumpAndSettle();

    expect(controller.account?.online, isTrue);
    expect(server.listCalls, 1);
    expect(find.text('ChatGPT'), findsOneWidget);
  });

  testWidgets('offline shows the error state without calling the server', (
    tester,
  ) async {
    final server = _ConnectorServer()
      ..connectors.add(_chatGpt())
      ..offline = true;
    final controller = await _offline(tester, server);

    await _pumpScreen(tester, controller);

    expect(
      find.text('KI-Assistenten lassen sich nur mit Verbindung verwalten.'),
      findsOneWidget,
    );
    expect(find.text('Erneut versuchen'), findsOneWidget);
    expect(find.text('ChatGPT'), findsNothing);
    expect(findKennung('Assistent hinzufügen'), findsNothing);
    expect(find.text('KI-Assistent verbinden'), findsNothing);
    expect(server.listCalls, 0);
  });

  const scale = 2.0;
  testWidgets('no overflow at text scale $scale', (tester) async {
    final server = _ConnectorServer()
      ..connectors.addAll([_chatGpt(), _claude()]);
    final controller = await _signedIn(tester, server);

    await _pumpScreen(tester, controller, textScale: scale, width: 375);
    for (final name in ['ChatGPT', 'Claude', _claudeSubtitle]) {
      await tester.scrollUntilVisible(
        find.text(name),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(name), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('guide has no overflow at text scale $scale', (tester) async {
    final controller = await _signedIn(
      tester,
      _ConnectorServer()..connectors.add(_chatGpt()),
    );

    await _pumpScreen(tester, controller, textScale: scale, width: 375);
    await tester.scrollUntilVisible(
      find.text('KI-Assistent verbinden'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('KI-Assistent verbinden'));
    await tester.pumpAndSettle();
    final scrollable = _guideScrollable();
    for (final finder in [
      find.byKey(const ValueKey('connector-guide-add-passkey')),
      find.text(_mcpUrl),
      find.text('Bestätige und tippe auf „Verbinden“.'),
      // Abschnittskopf: Kennung „CLAUDE“.
      findKennung('Claude'),
      find.text('Tippe beim neuen Konnektor auf „Verbinden“.'),
      find.byKey(const ValueKey('connector-guide-import-text')),
      find.text('Eintragen nur mit Freigabe'),
      find.text('Passkey nötig'),
      find.text('Jederzeit trennen'),
    ]) {
      await tester.scrollUntilVisible(finder, 100, scrollable: scrollable);
      expect(finder, findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty state has no overflow at text scale $scale', (
    tester,
  ) async {
    final controller = await _signedIn(tester, _ConnectorServer());

    await _pumpScreen(tester, controller, textScale: scale, width: 375);
    const url = 'https://api.example.test/api/v1/mcp';
    await tester.scrollUntilVisible(
      find.text(url),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(url), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _openGuide(
  WidgetTester tester,
  MobileAuthController controller,
) async {
  await _pumpScreen(tester, controller);
  await tester.tap(find.text('KI-Assistent verbinden'));
  await tester.pumpAndSettle();
}

Finder _guideScrollable() => find
    .descendant(
      of: find.byType(ConnectorGuideScreen),
      matching: find.byType(Scrollable),
    )
    .first;

/// Merkt sich, was in die Zwischenablage kopiert wird.
String? Function() _captureClipboard(WidgetTester tester) {
  String? copied;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return () => copied;
}

Future<void> _pumpScreen(
  WidgetTester tester,
  MobileAuthController controller, {
  double textScale = 1,
  double width = 800,
  bool settle = true,
  Widget? home,
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home ?? ConnectedAppsScreen(controller: controller),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

MobileAuthController _controller(
  _ConnectorServer server,
  _MemorySecureSession secure,
) {
  final controller = MobileAuthController(
    configuration: _configuration,
    apiFactory: (configuration) => _ConnectorApi(configuration, server),
    secureSessions: secure,
    passkeys: _NoPasskeys(),
    nativeFeatures: _QuietNativeFeatures(),
    accountDatabaseFactory: (_) async => LocalDatabase(NativeDatabase.memory()),
    installationDatabaseFactory: () async =>
        LocalDatabase(NativeDatabase.memory()),
  );
  addTearDown(controller.dispose);
  return controller;
}

Future<MobileAuthController> _signedIn(
  WidgetTester tester,
  _ConnectorServer server,
) async {
  final controller = _controller(server, _MemorySecureSession());
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await controller.initialize();
  await controller.login('athlete@example.test', 'password');
  expect(controller.state, MobileAuthState.signedIn);
  return controller;
}

/// Öffnet das bekannte Konto aus dem gespeicherten Checkpoint, weil der Server
/// nicht erreichbar ist.
Future<MobileAuthController> _offline(
  WidgetTester tester,
  _ConnectorServer server,
) async {
  final secure = _MemorySecureSession()
    ..value = Uint8List.fromList(_userId.codeUnits);
  final controller = _controller(server, secure);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await controller.initialize();
  expect(controller.account?.online, isFalse);
  return controller;
}

class _ConnectorServer {
  final connectors = <ApiConnectorSession>[];
  final deleted = <String>[];
  final passkeys = <ApiPasskey>[];
  var passkeyCalls = 0;
  bool failPasskeys = false;
  var listCalls = 0;
  bool failList = false;
  bool offline = false;
  bool holdDelete = false;
  bool holdList = false;
  final _listHold = Completer<void>();
  ApiException? deleteError;
  final _hold = Completer<void>();

  /// Hält das Löschen an, bis der Test es mit [release] freigibt.
  Future<void> waitIfHeld() => holdDelete ? _hold.future : Future.value();

  void release() => _hold.complete();

  /// Hält das Laden der Liste an, bis der Test es mit [releaseList] freigibt.
  Future<void> waitIfListHeld() => holdList ? _listHold.future : Future.value();

  void releaseList() => _listHold.complete();
}

class _ConnectorApi extends ApiClient {
  _ConnectorApi(ApiConfiguration configuration, this.server)
    : super(configuration: configuration);

  final _ConnectorServer server;

  @override
  void clearTokens() {}

  @override
  Future<ApiTokenResponse> login(ApiLoginRequest request) async =>
      const ApiTokenResponse(
        accessToken: 'access',
        expiresIn: 900,
        refreshToken: 'refresh',
      );

  @override
  Future<ApiSession?> getSession() async {
    if (server.offline) {
      throw const ApiException(
        statusCode: 503,
        code: 'http_503',
        message: 'unavailable',
      );
    }
    return const ApiSession(
      userId: _userId,
      email: 'athlete@example.test',
      isAccountOperator: false,
    );
  }

  @override
  Uint8List createSecureCheckpoint(ApiSession session) =>
      Uint8List.fromList(session.userId.codeUnits);

  @override
  ApiSessionCheckpoint restoreSecureCheckpoint(Uint8List bytes) =>
      ApiSessionCheckpoint(
        userId: String.fromCharCodes(bytes),
        email: 'athlete@example.test',
      );

  @override
  Future<List<ApiPasskey>> listPasskeys() async {
    server.passkeyCalls++;
    if (server.failPasskeys) {
      throw const ApiException(
        statusCode: 503,
        code: 'http_503',
        message: 'unavailable',
      );
    }
    return List.unmodifiable(server.passkeys);
  }

  @override
  Future<List<ApiConnectorSession>> listConnectors() async {
    server.listCalls++;
    await server.waitIfListHeld();
    if (server.failList) {
      throw const ApiException(
        statusCode: null,
        code: 'network_error',
        message: 'offline',
      );
    }
    return List.unmodifiable(server.connectors);
  }

  @override
  Future<void> deleteConnector(String id) async {
    await server.waitIfHeld();
    server.deleted.add(id);
    if (server.deleteError case final error?) throw error;
    server.connectors.removeWhere((connector) => connector.id == id);
  }
}

class _NoPasskeys implements PasskeyPlatform {
  @override
  Future<PlatformPasskeyRegistration?> createPasskey({
    required String relyingPartyId,
    required Uint8List challenge,
    required Uint8List userId,
    required String userName,
  }) async => null;

  @override
  Future<PlatformPasskeyAssertion?> assertPasskey({
    required String relyingPartyId,
    required Uint8List challenge,
  }) async => null;
}

class _MemorySecureSession implements SecureSessionPlatform {
  Uint8List? value;

  @override
  Future<void> clearCheckpoint(String apiOrigin) async => value = null;

  @override
  Future<Uint8List?> readCheckpoint(String apiOrigin) async => value;

  @override
  Future<void> writeCheckpoint(String apiOrigin, Uint8List checkpoint) async =>
      value = Uint8List.fromList(checkpoint);
}

class _QuietNativeFeatures extends PigeonNativeFeaturesPlatform {
  @override
  Future<void> publish(NeutralExtensionSnapshot snapshot) async {}

  @override
  Future<void> clear({required int minimumGeneration}) async {}

  @override
  Future<void> endAll() async {}
}
