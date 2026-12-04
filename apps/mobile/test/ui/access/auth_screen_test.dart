import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/privacy/ai_consent_prompt.dart';
import 'package:gainer_mobile/ui/features/access/auth_screen.dart';

void main() {
  testWidgets(
    'invitation token entry validates empty input without a request',
    (tester) async {
      final controller = MobileAuthController(
        configuration: MobileAppConfiguration(
          api: Uri.parse('https://api.example.test'),
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        CupertinoApp(home: AuthScreen(controller: controller)),
      );
      await tester.tap(find.text('Einladung annehmen'));
      await tester.pumpAndSettle();
      expect(find.text('Einladungscode oder Einladungslink'), findsOneWidget);

      await tester.tap(find.text('Einladung bestätigen'));
      await tester.pumpAndSettle();
      expect(
        find.text('Gib einen gültigen Einladungscode oder Einladungslink ein.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('passkey button opens the system sheet for the domain', (
    tester,
  ) async {
    final passkeys = _CancellingPasskeys();
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
      apiFactory: _PasskeyOptionsApi.new,
      passkeys: passkeys,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    await tester.tap(find.text('Mit Passkey anmelden'));
    await tester.pumpAndSettle();

    expect(passkeys.relyingParties, ['gainer.markfort.xyz']);
    expect(controller.state, isNot(MobileAuthState.signedIn));
    expect(controller.errorMessage, isNull);

    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    expect(find.text('Mit Passkey anmelden'), findsNothing);
  });

  testWidgets('only the pressed passkey button shows the loading state', (
    tester,
  ) async {
    final passkeys = _CancellingPasskeys()..gate = Completer<void>();
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
      apiFactory: _PasskeyOptionsApi.new,
      passkeys: passkeys,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    await tester.tap(find.text('Mit Passkey anmelden'));
    await tester.pump();
    await tester.pump();

    expect(find.bySemanticsLabel('Mit Passkey anmelden, lädt'), findsOneWidget);
    expect(find.bySemanticsLabel('Anmelden, lädt'), findsNothing);

    passkeys.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Mit Passkey anmelden, lädt'), findsNothing);
  });

  testWidgets('footer matches the mode', (tester) async {
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    expect(
      find.text('Melde dich mit deinem bestehenden Konto an.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    expect(
      find.text('Melde dich mit deinem bestehenden Konto an.'),
      findsNothing,
    );
    expect(
      find.text(
        'Gib deinen Einladungscode oder -link ein und lege ein Passwort fest.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a local error is announced right away', (tester) async {
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Einladung bestätigen'));
    await tester.pumpAndSettle();

    final announcement = tester.takeAnnouncements().single;
    expect(
      announcement.message,
      'Gib einen gültigen Einladungscode oder Einladungslink ein.',
    );
    expect(announcement.assertiveness, Assertiveness.assertive);
  });

  testWidgets('invitation link extracts and submits only its token', (
    tester,
  ) async {
    _InviteApi? api;
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
      apiFactory: (configuration) => api = _InviteApi(configuration),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(CupertinoTextField).first,
      'https://app.example.test/accept-invitation?token=abc%2B123',
    );
    await tester.enterText(
      find.byType(CupertinoTextField).last,
      'new-password',
    );
    await tester.tap(find.text('Einladung bestätigen'));
    await tester.pumpAndSettle();

    expect(api?.acceptedToken, 'abc+123');
    expect(
      find.text(
        'Einladung angenommen. Melde dich jetzt mit deinem neuen Konto an.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a link that arrives during a failing sign-in opens afterwards', (
    tester,
  ) async {
    final gate = Completer<void>();
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
      apiFactory: (configuration) =>
          _InviteApi(configuration)..loginGate = gate,
      secureSessions: _MemorySecureSession(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    await tester.enterText(find.byType(CupertinoTextField).first, 'a@b.test');
    await tester.enterText(find.byType(CupertinoTextField).last, 'wrong');
    await tester.tap(find.widgetWithText(CupertinoButton, 'Anmelden'));
    await tester.pump();

    controller.receiveInvitation('late-token');
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<CupertinoTextField>(find.byType(CupertinoTextField).first)
          .controller
          ?.text,
      'late-token',
    );
    expect(
      find.text('Einladungslink erkannt. Lege dein Passwort fest.'),
      findsOneWidget,
    );
    expect(controller.pendingInvitationToken, isNull);
  });

  testWidgets('a double tap on confirm sends the invitation only once', (
    tester,
  ) async {
    _InviteApi? api;
    final gate = Completer<void>();
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
      apiFactory: (configuration) =>
          api = _InviteApi(configuration)..gate = gate,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).first, 'abc123');
    await tester.enterText(
      find.byType(CupertinoTextField).last,
      'new-password',
    );
    await tester.tap(find.text('Einladung bestätigen'));
    await tester.tap(find.text('Einladung bestätigen'), warnIfMissed: false);
    gate.complete();
    await tester.pumpAndSettle();

    expect(api?.acceptCalls, 1);
  });

  testWidgets('accepted invitation returns to sign-in with cleared secrets', (
    tester,
  ) async {
    _InviteApi? api;
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
      apiFactory: (configuration) => api = _InviteApi(configuration),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).first, 'abc123');
    await tester.enterText(
      find.byType(CupertinoTextField).last,
      'new-password',
    );
    await tester.tap(find.text('Einladung bestätigen'));
    await tester.pumpAndSettle();

    expect(find.text('Einladung bestätigen'), findsNothing);
    expect(find.text('Anmelden'), findsNWidgets(2));
    expect(find.text('E-Mail-Adresse'), findsOneWidget);
    expect(find.text('Mit Passkey anmelden'), findsOneWidget);
    expect(
      find.text(
        'Einladung angenommen. Melde dich jetzt mit deinem neuen Konto an.',
      ),
      findsOneWidget,
    );
    expect(find.text('new-password'), findsNothing);
    expect(
      tester
          .widget<CupertinoTextField>(find.byType(CupertinoTextField).last)
          .controller
          ?.text,
      isEmpty,
    );

    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CupertinoTextField>(find.byType(CupertinoTextField).first)
          .controller
          ?.text,
      isEmpty,
    );
    expect(api?.acceptCalls, 1);
  });

  testWidgets('local invitation error wins over an old sign-in error', (
    tester,
  ) async {
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
      apiFactory: _InviteApi.new,
      secureSessions: _MemorySecureSession(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    await tester.enterText(find.byType(CupertinoTextField).first, 'a@b.test');
    await tester.enterText(find.byType(CupertinoTextField).last, 'wrong');
    await tester.tap(find.widgetWithText(CupertinoButton, 'Anmelden'));
    await tester.pumpAndSettle();
    expect(
      find.text('E-Mail-Adresse oder Passwort stimmen nicht.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Einladung bestätigen'));
    await tester.pumpAndSettle();

    const local = 'Gib einen gültigen Einladungscode oder Einladungslink ein.';
    expect(find.text(local), findsOneWidget);
    expect(
      find.text('E-Mail-Adresse oder Passwort stimmen nicht.'),
      findsNothing,
    );
  });

  testWidgets('switching mode clears the password and the old error', (
    tester,
  ) async {
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
      apiFactory: _InviteApi.new,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      CupertinoApp(home: AuthScreen(controller: controller)),
    );
    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).first, 'bad');
    await tester.enterText(find.byType(CupertinoTextField).last, 'secret');
    await tester.tap(find.text('Einladung bestätigen'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Die Einladung konnte nicht bestätigt werden'),
      findsOneWidget,
    );

    await tester.tap(find.text('Anmelden'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Die Einladung konnte nicht bestätigt werden'),
      findsNothing,
    );
    expect(controller.errorMessage, isNull);
    expect(
      tester
          .widget<CupertinoTextField>(find.byType(CupertinoTextField).last)
          .controller
          ?.text,
      isEmpty,
    );
  });

  group('privacy policy link before sign-in', () {
    Future<_FakeExternalUrls> pumpAuth(
      WidgetTester tester, {
      Object? failure,
      double textScale = 1,
    }) async {
      final urls = _FakeExternalUrls(failure);
      final controller = MobileAuthController(
        configuration: MobileAppConfiguration(
          api: Uri.parse('https://api.gainer.example'),
        ),
        externalUrls: urls,
      );
      addTearDown(controller.dispose);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        CupertinoApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: AuthScreen(controller: controller),
        ),
      );
      return urls;
    }

    const link = ValueKey('auth-privacy-policy');

    testWidgets('opens the privacy policy from the sign-in mode', (
      tester,
    ) async {
      final urls = await pumpAuth(tester);
      expect(find.text('Datenschutz'), findsOneWidget);

      await tester.tap(find.byKey(link));
      await tester.pumpAndSettle();

      expect(urls.opened, [
        Uri.parse('https://api.gainer.example/datenschutz'),
      ]);
    });

    testWidgets('opens the privacy policy while accepting an invitation', (
      tester,
    ) async {
      final urls = await pumpAuth(tester);
      await tester.tap(find.text('Einladung annehmen'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(link));
      await tester.tap(find.byKey(link));
      await tester.pumpAndSettle();

      expect(urls.opened, [
        Uri.parse('https://api.gainer.example/datenschutz'),
      ]);
    });

    testWidgets('a failure shows a hint and the screen stays usable', (
      tester,
    ) async {
      final urls = await pumpAuth(
        tester,
        failure: PlatformException(code: 'unavailable'),
      );

      await tester.tap(find.byKey(link));
      await tester.pumpAndSettle();

      expect(urls.opened, hasLength(1));
      expect(find.text(privacyPolicyOpenFailed), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('stays reachable at text size 2 without covering fields', (
      tester,
    ) async {
      final urls = await pumpAuth(tester, textScale: 2);

      await tester.scrollUntilVisible(
        find.byKey(link),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(link));
      await tester.pumpAndSettle();
      final linkRect = tester.getRect(find.byKey(link));
      for (final field in tester.widgetList<CupertinoTextField>(
        find.byType(CupertinoTextField),
      )) {
        final fieldRect = tester.getRect(find.byWidget(field));
        expect(linkRect.overlaps(fieldRect), isFalse);
      }
      await tester.tap(find.byKey(link));
      await tester.pumpAndSettle();

      expect(urls.opened, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('stays reachable with the keyboard shown', (tester) async {
      final urls = await pumpAuth(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.showKeyboard(find.byType(CupertinoTextField).first);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(link),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(link));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(link)).bottom, lessThanOrEqualTo(508));

      await tester.tap(find.byKey(link));
      await tester.pumpAndSettle();
      expect(urls.opened, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  });
}

class _FakeExternalUrls implements ExternalUrlPlatform {
  _FakeExternalUrls(this.failure);

  final Object? failure;
  final opened = <Uri>[];

  @override
  Future<void> openExternalUrl(Uri url) async {
    opened.add(url);
    final error = failure;
    if (error != null) throw error;
  }
}

class _PasskeyOptionsApi extends ApiClient {
  _PasskeyOptionsApi(ApiConfiguration configuration)
    : super(configuration: configuration);

  @override
  Future<ApiPasskeyOptions> passkeyRequestOptions() async =>
      const ApiPasskeyOptions(
        optionsJson: '{"challenge":"AQID","rpId":"gainer.markfort.xyz"}',
        state: 'state',
      );
}

class _CancellingPasskeys implements PasskeyPlatform {
  final relyingParties = <String>[];

  /// Hält das System-Sheet offen, bis der Test es freigibt.
  Completer<void>? gate;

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
  }) async {
    relyingParties.add(relyingPartyId);
    await gate?.future;
    return null;
  }
}

class _InviteApi extends ApiClient {
  _InviteApi(ApiConfiguration configuration)
    : super(configuration: configuration);

  String? acceptedToken;
  int acceptCalls = 0;
  Completer<void>? gate;

  Completer<void>? loginGate;

  @override
  Future<ApiTokenResponse> login(ApiLoginRequest request) async {
    await loginGate?.future;
    throw const ApiException(
      statusCode: 401,
      code: 'invalid_credentials',
      message: 'invalid',
    );
  }

  /// Wie ein älterer Server: Annahme mit 204, ohne Session.
  @override
  Future<ApiTokenResponse?> acceptInvitation(
    ApiAcceptInvitationRequest request,
  ) async {
    acceptCalls++;
    await gate?.future;
    if (request.token == 'bad') {
      throw const ApiException(
        statusCode: 400,
        code: 'invalid_invitation',
        message: 'invalid',
      );
    }
    acceptedToken = request.token;
    return null;
  }
}

class _MemorySecureSession implements SecureSessionPlatform {
  @override
  Future<void> clearCheckpoint(String apiOrigin) async {}

  @override
  Future<Uint8List?> readCheckpoint(String apiOrigin) async => null;

  @override
  Future<void> writeCheckpoint(String apiOrigin, Uint8List checkpoint) async {}
}
