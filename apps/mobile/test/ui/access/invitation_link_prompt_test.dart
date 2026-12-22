import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/pigeon_native_features_platform.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/widget/today_widget_snapshot.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/access/auth_screen.dart';
import 'package:gainer_mobile/ui/features/access/invitation_link_prompt.dart';

const _memberId = '20000000-0000-4000-8000-000000000002';

void main() {
  testWidgets('a link while signed in asks first; logging out opens it', (
    tester,
  ) async {
    final controller = await _signedIn(tester);
    await _pumpHome(tester, controller);

    controller.receiveInvitation('link-token');
    await tester.pumpAndSettle();

    expect(find.text('Einladung annehmen?'), findsOneWidget);
    expect(find.textContaining('member@example.test'), findsOneWidget);
    // Nothing changed yet: still the same account.
    expect(controller.state, MobileAuthState.signedIn);

    await tester.tap(find.text('Abmelden'));
    await _settleLogout(tester, controller);

    expect(controller.state, MobileAuthState.signedOut);
    expect(controller.account, isNull);
    expect(find.text('Signed-in home'), findsNothing);
    expect(
      tester
          .widget<CupertinoTextField>(find.byType(CupertinoTextField).first)
          .controller!
          .text,
      'link-token',
    );
    expect(
      find.text('Einladungslink erkannt. Lege dein Passwort fest.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelling keeps the account and drops the link', (
    tester,
  ) async {
    final controller = await _signedIn(tester);
    await _pumpHome(tester, controller);

    controller.receiveInvitation('link-token');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    expect(controller.state, MobileAuthState.signedIn);
    expect(controller.pendingInvitationToken, isNull);
    expect(find.text('Signed-in home'), findsOneWidget);
    expect(find.text('Einladung annehmen?'), findsNothing);
  });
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

/// Like the app: the prompt wraps the signed-in home, the sign-in screen
/// replaces both after logout.
Future<void> _pumpHome(
  WidgetTester tester,
  MobileAuthController controller,
) async {
  await tester.pumpWidget(
    CupertinoApp(
      theme: GainerTheme.light,
      home: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => controller.account == null
            ? AuthScreen(controller: controller)
            : InvitationLinkPrompt(
                controller: controller,
                child: const CupertinoPageScaffold(
                  child: Center(child: Text('Signed-in home')),
                ),
              ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<MobileAuthController> _signedIn(WidgetTester tester) async {
  final controller = MobileAuthController(
    configuration: MobileAppConfiguration(
      api: Uri.parse('https://api.example.test'),
    ),
    apiFactory: _SignInApi.new,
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
  await controller.login('member@example.test', 'password');
  expect(controller.state, MobileAuthState.signedIn);
  return controller;
}

class _SignInApi extends ApiClient {
  _SignInApi(ApiConfiguration configuration)
    : super(configuration: configuration);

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
  Future<ApiSession?> getSession() async => const ApiSession(
    userId: _memberId,
    email: 'member@example.test',
    isAccountOperator: false,
  );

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
