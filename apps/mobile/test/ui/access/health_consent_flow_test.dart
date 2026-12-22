import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/models/api/health_consent_api_models.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_native_features_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/widget/today_widget_snapshot.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/access/auth_screen.dart';
import 'package:gainer_mobile/ui/features/privacy/health_consent_gate.dart';
import 'package:gainer_mobile/ui/features/privacy/health_consent_screen.dart';

const _memberId = '20000000-0000-4000-8000-000000000002';

void main() {
  testWidgets('a new account from an invitation sees the consent first', (
    tester,
  ) async {
    final (controller, server) = await _acceptedInvitation(tester);
    await _pumpHome(tester, controller);

    expect(server.consentReads, 1);
    expect(find.byType(HealthConsentScreen), findsOneWidget);
    expect(find.text('Signed-in home'), findsNothing);

    final grant = find.byKey(const ValueKey('health-consent-grant'));
    await _scrollTo(tester, grant);
    await tester.tap(grant);
    await tester.pumpAndSettle();

    expect(server.grants, [1]);
    expect(find.text('Signed-in home'), findsOneWidget);
    expect(find.byType(HealthConsentScreen), findsNothing);
  });

  testWidgets('„Ablehnen“ signs out and explains why', (tester) async {
    final (controller, _) = await _acceptedInvitation(tester);
    await _pumpHome(tester, controller);

    final decline = find.byKey(const ValueKey('health-consent-decline'));
    await _scrollTo(tester, decline);
    await tester.tap(decline);
    await _settleLogout(tester, controller);

    expect(controller.state, MobileAuthState.signedOut);
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text(healthConsentDeclinedMessage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

/// Closing the account's local databases finishes outside the fake clock.
Future<void> _settleLogout(
  WidgetTester tester,
  MobileAuthController controller,
) async {
  for (
    var i = 0;
    i < 50 && controller.state != MobileAuthState.signedOut;
    i++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Wie die App: Der Einwilligungsbildschirm steht vor dem Inhalt, die
/// Anmeldung ersetzt beides nach dem Abmelden.
Future<void> _pumpHome(
  WidgetTester tester,
  MobileAuthController controller,
) async {
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.light,
      home: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final account = controller.account;
          if (account == null) return AuthScreen(controller: controller);
          return HealthConsentGate(
            consent: account.healthConsent,
            decline: controller.declineHealthConsent,
            child: const CupertinoPageScaffold(
              child: Center(child: Text('Signed-in home')),
            ),
          );
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<(MobileAuthController, _InvitationApi)> _acceptedInvitation(
  WidgetTester tester,
) async {
  late _InvitationApi server;
  final controller = MobileAuthController(
    configuration: MobileAppConfiguration(
      api: Uri.parse('https://api.example.test'),
    ),
    apiFactory: (configuration) => server = _InvitationApi(configuration),
    secureSessions: _MemorySecureSession(),
    nativeFeatures: _QuietNativeFeatures(),
    accountDatabaseFactory: (_) async => LocalDatabase(NativeDatabase.memory()),
    installationDatabaseFactory: () async =>
        LocalDatabase(NativeDatabase.memory()),
  );
  addTearDown(controller.dispose);
  // Keeps the foreground sync scheduler from starting network requests.
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await controller.initialize();
  await controller.acceptInvitation('token', 'a-long-password-123');
  expect(controller.state, MobileAuthState.signedIn);
  return (controller, server);
}

class _InvitationApi extends ApiClient {
  _InvitationApi(ApiConfiguration configuration)
    : super(configuration: configuration);

  bool granted = false;
  int consentReads = 0;
  final grants = <int>[];

  @override
  void clearTokens() {}

  @override
  Future<ApiTokenResponse?> acceptInvitation(
    ApiAcceptInvitationRequest request,
  ) async => const ApiTokenResponse(
    accessToken: 'access',
    expiresIn: 900,
    refreshToken: 'refresh',
  );

  @override
  Future<ApiSession?> getSession() async => const ApiSession(
    userId: _memberId,
    email: 'member@example.test',
    isAccountOperator: false,
  );

  /// Ein neues Konto hat noch nicht eingewilligt.
  @override
  Future<ApiHealthConsent> getHealthConsent() async {
    consentReads++;
    return ApiHealthConsent(granted: granted, currentVersion: 1);
  }

  @override
  Future<ApiHealthConsent> grantHealthConsent(int version) async {
    grants.add(version);
    granted = true;
    return const ApiHealthConsent(granted: true, currentVersion: 1, version: 1);
  }

  @override
  Uint8List createSecureCheckpoint(ApiSession session) =>
      Uint8List.fromList(session.userId.codeUnits);

  @override
  Future<void> logout() async {}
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
  Future<void> publishToday(
    TodayWidgetSnapshot snapshot, {
    required int generation,
    required DateTime updatedAtUtc,
  }) async {}

  @override
  Future<void> publish(NeutralExtensionSnapshot snapshot) async {}

  @override
  Future<void> clear({required int minimumGeneration}) async {}

  @override
  Future<void> endAll() async {}
}
