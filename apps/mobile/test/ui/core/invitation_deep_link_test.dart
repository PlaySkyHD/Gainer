import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/app.dart';

final _configuration = MobileAppConfiguration(
  api: Uri.parse('https://gainer.example.test'),
);

/// Die echte App ohne gespeicherte Sitzung, mit Speicher im Arbeitsspeicher.
GainerMobileApp _signedOutApp() => GainerMobileApp(
  configuration: _configuration,
  authControllerFactory: (configuration) => MobileAuthController(
    configuration: configuration,
    secureSessions: _NoStoredSession(),
    accountDatabaseFactory: (_) async => LocalDatabase(NativeDatabase.memory()),
    installationDatabaseFactory: () async =>
        LocalDatabase(NativeDatabase.memory()),
  ),
);

/// Schickt einen Link so, wie iOS ihn für einen Universal Link an Flutter
/// reicht, und liefert, ob die App ihn behandelt hat. Unbehandelt gäbe iOS
/// ihn an Safari zurück.
Future<bool> _pushLink(WidgetTester tester, String location) async {
  const codec = JSONMethodCodec();
  bool? handled;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': location}),
    ),
    (reply) =>
        handled = reply == null ? null : codec.decodeEnvelope(reply) as bool?,
  );
  await tester.pumpAndSettle();
  return handled ?? false;
}

String _invitationField(WidgetTester tester) => tester
    .widget<CupertinoTextField>(find.byType(CupertinoTextField).first)
    .controller!
    .text;

void main() {
  for (final location in [
    'https://gainer.example.test/accept-invitation#token=warm%2B1',
    '/accept-invitation#token=warm%2B1',
  ]) {
    testWidgets('a link opens the invitation with its token: $location', (
      tester,
    ) async {
      await tester.pumpWidget(_signedOutApp());
      await tester.pumpAndSettle();
      expect(find.text('Mit Passkey anmelden'), findsOneWidget);

      expect(await _pushLink(tester, location), isTrue);

      expect(_invitationField(tester), 'warm+1');
      expect(
        find.text('Einladungslink erkannt. Lege dein Passwort fest.'),
        findsOneWidget,
      );
      expect(find.text('Mit Passkey anmelden'), findsNothing);
      // No navigation error that would name the route and its token.
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a link from another host opens nothing and logs nothing', (
    tester,
  ) async {
    await tester.pumpWidget(_signedOutApp());
    await tester.pumpAndSettle();

    expect(
      await _pushLink(
        tester,
        'https://attacker.example/accept-invitation#token=evil',
      ),
      isTrue,
    );

    expect(find.text('Mit Passkey anmelden'), findsOneWidget);
    expect(find.textContaining('evil'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a trusted link without a token opens nothing', (tester) async {
    await tester.pumpWidget(_signedOutApp());
    await tester.pumpAndSettle();

    expect(
      await _pushLink(tester, 'https://gainer.example.test/accept-invitation'),
      isTrue,
    );

    expect(find.text('Mit Passkey anmelden'), findsOneWidget);
    expect(
      find.text('Einladungslink erkannt. Lege dein Passwort fest.'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('returning to the foreground reloads the admin role', (
    tester,
  ) async {
    late _CountingController controller;
    await tester.pumpWidget(
      GainerMobileApp(
        configuration: _configuration,
        authControllerFactory: (configuration) =>
            controller = _CountingController(configuration),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.roleRefreshes, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(controller.roleRefreshes, 1);
  });

  testWidgets('a cold start through the initial route opens the invitation', (
    tester,
  ) async {
    tester.platformDispatcher.defaultRouteNameTestValue =
        '/accept-invitation#token=cold';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);

    await tester.pumpWidget(_signedOutApp());
    await tester.pumpAndSettle();

    expect(_invitationField(tester), 'cold');
    expect(
      find.text('Einladungslink erkannt. Lege dein Passwort fest.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('an invitation link without configuration is still swallowed', (
    tester,
  ) async {
    await tester.pumpWidget(const GainerMobileApp(configuration: null));
    await tester.pumpAndSettle();

    expect(await _pushLink(tester, '/accept-invitation#token=x'), isTrue);

    expect(find.text('Gainer kann noch nicht starten'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _CountingController extends MobileAuthController {
  _CountingController(MobileAppConfiguration configuration)
    : super(
        configuration: configuration,
        secureSessions: _NoStoredSession(),
        accountDatabaseFactory: (_) async =>
            LocalDatabase(NativeDatabase.memory()),
        installationDatabaseFactory: () async =>
            LocalDatabase(NativeDatabase.memory()),
      );

  int roleRefreshes = 0;

  @override
  Future<void> refreshAccountRole() async => roleRefreshes++;
}

class _NoStoredSession implements SecureSessionPlatform {
  @override
  Future<void> clearCheckpoint(String apiOrigin) async {}

  @override
  Future<Uint8List?> readCheckpoint(String apiOrigin) async => null;

  @override
  Future<void> writeCheckpoint(String apiOrigin, Uint8List checkpoint) async {}
}
