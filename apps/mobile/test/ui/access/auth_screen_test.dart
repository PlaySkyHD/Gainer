import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/api_models.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/ui/core/privacy/ai_consent_prompt.dart';
import 'package:gainer_mobile/ui/features/access/auth_screen.dart';

void main() {
  group('locked and deleted accounts', _accountSignalTests);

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
    expect(find.text(_invalidInvitationMessage), findsOneWidget);

    await tester.tap(find.text('Anmelden'));
    await tester.pumpAndSettle();

    expect(find.text(_invalidInvitationMessage), findsNothing);
    expect(controller.errorMessage, isNull);
    expect(
      tester
          .widget<CupertinoTextField>(find.byType(CupertinoTextField).last)
          .controller
          ?.text,
      isEmpty,
    );
  });

  group('invitation password rules and errors', _passwordRuleTests);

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

const _weakPassword = 'abcdef';
const _rules =
    'Mindestens 6 Zeichen, ein Großbuchstabe (A–Z), ein Kleinbuchstabe (a–z), eine Ziffer (0–9) und ein Sonderzeichen.';
const _passwordInvalidMessage =
    'Das Passwort erfüllt die Anforderungen nicht. $_rules';
const _invalidInvitationMessage =
    'Diese Einladung ist ungültig, abgelaufen oder wurde bereits benutzt. Bitte die einladende Person um eine neue Einladung. Falls dein Konto bereits aktiviert ist, melde dich an.';
const _acceptedMessage =
    'Einladung angenommen. Melde dich jetzt mit deinem neuen Konto an.';
const _rulesKey = ValueKey('auth-password-rules');
const _passwordErrorKey = ValueKey('auth-password-error');
const _formErrorKey = ValueKey('auth-error');

void _passwordRuleTests() {
  Future<(MobileAuthController, List<_InviteApi>)> pumpInvitation(
    WidgetTester tester, {
    double textScale = 1,
    Size size = const Size(390, 844),
    Brightness brightness = Brightness.light,
  }) async {
    // Jede Annahme öffnet einen neuen Client.
    final apis = <_InviteApi>[];
    final controller = MobileAuthController(
      configuration: MobileAppConfiguration(
        api: Uri.parse('https://api.example.test'),
      ),
      apiFactory: (configuration) {
        final api = _InviteApi(configuration);
        apis.add(api);
        return api;
      },
    );
    addTearDown(controller.dispose);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CupertinoApp(
        theme: CupertinoThemeData(brightness: brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            platformBrightness: brightness,
          ),
          child: child!,
        ),
        home: AuthScreen(controller: controller),
      ),
    );
    await tester.tap(find.text('Einladung annehmen'));
    await tester.pumpAndSettle();
    return (controller, apis);
  }

  Finder tokenField() => find.byType(CupertinoTextField).first;
  Finder passwordField() => find.byType(CupertinoTextField).last;
  String fieldText(WidgetTester tester, Finder field) =>
      tester.widget<CupertinoTextField>(field).controller!.text;

  Future<void> confirm(WidgetTester tester) async {
    final button = find.text('Einladung bestätigen');
    await tester.scrollUntilVisible(
      button,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> submitWeak(WidgetTester tester) async {
    await tester.enterText(tokenField(), 'abc123');
    await tester.enterText(passwordField(), _weakPassword);
    await confirm(tester);
  }

  testWidgets('rules stand under the password before any submit', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpInvitation(tester);

    expect(find.text(_rules), findsOneWidget);
    final rules = tester.getRect(find.byKey(_rulesKey));
    final field = tester.getRect(passwordField());
    expect(rules.top, greaterThanOrEqualTo(field.bottom));
    expect(rules.top - field.bottom, lessThan(8));
    // VoiceOver liest die Regeln am Feld, nicht ein zweites Mal daneben.
    expect(
      tester.getSemantics(passwordField()),
      matchesSemantics(
        hint: _rules,
        isTextField: true,
        isObscured: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
        hasEnabledState: true,
        isEnabled: true,
      ),
    );

    await tester.tap(find.text('Anmelden'));
    await tester.pumpAndSettle();
    expect(find.text(_rules), findsNothing);
    handle.dispose();
  });

  testWidgets('a weak password shows the error at the field only', (
    tester,
  ) async {
    await pumpInvitation(tester);
    await submitWeak(tester);

    expect(find.text(_passwordInvalidMessage), findsOneWidget);
    expect(find.byKey(_passwordErrorKey), findsOneWidget);
    expect(find.byKey(_formErrorKey), findsNothing);
    expect(find.text('Server-Text, den die App nicht zeigt'), findsNothing);
    final rules = tester.getRect(find.byKey(_rulesKey));
    final error = tester.getRect(find.byKey(_passwordErrorKey));
    expect(error.top, greaterThanOrEqualTo(rules.bottom));
    expect(
      error.bottom,
      lessThan(tester.getRect(find.text('Einladung bestätigen')).top),
    );
    // Einladungsmodus, Werte und Fokus bleiben für die Korrektur.
    expect(find.text('Einladung bestätigen'), findsOneWidget);
    expect(fieldText(tester, tokenField()), 'abc123');
    expect(fieldText(tester, passwordField()), _weakPassword);
    expect(
      tester.widget<CupertinoTextField>(passwordField()).focusNode?.hasFocus,
      isTrue,
    );
  });

  testWidgets('editing the password clears its error; a retry succeeds', (
    tester,
  ) async {
    final (controller, apis) = await pumpInvitation(tester);
    await submitWeak(tester);

    await tester.enterText(passwordField(), 'Abc1!x');
    await tester.pump();
    expect(find.byKey(_passwordErrorKey), findsNothing);
    expect(controller.errorMessage, isNull);
    expect(find.text(_rules), findsOneWidget);

    await confirm(tester);

    expect(apis.map((api) => api.acceptCalls), [1, 1]);
    expect(apis.last.acceptedToken, 'abc123');
    expect(find.text(_acceptedMessage), findsOneWidget);
    expect(find.text('Einladung bestätigen'), findsNothing);
    expect(fieldText(tester, passwordField()), isEmpty);
  });

  testWidgets('each failed attempt is announced once', (tester) async {
    await pumpInvitation(tester);
    await submitWeak(tester);
    expect(tester.takeAnnouncements().map((a) => a.message), [
      _passwordInvalidMessage,
    ]);

    await confirm(tester);
    expect(tester.takeAnnouncements().map((a) => a.message), [
      _passwordInvalidMessage,
    ]);
    expect(find.text(_passwordInvalidMessage), findsOneWidget);
  });

  testWidgets('switching to sign-in clears a password error', (tester) async {
    final (controller, _) = await pumpInvitation(tester);
    await submitWeak(tester);

    await tester.tap(find.text('Anmelden'));
    await tester.pumpAndSettle();

    expect(find.text(_passwordInvalidMessage), findsNothing);
    expect(controller.errorMessage, isNull);
    expect(controller.errorTarget, AuthErrorTarget.form);
    expect(find.text('E-Mail-Adresse'), findsOneWidget);
  });

  testWidgets('a new link replaces the token and clears old errors', (
    tester,
  ) async {
    final (controller, _) = await pumpInvitation(tester);
    await submitWeak(tester);

    controller.receiveInvitation('fresh-token');
    await tester.pumpAndSettle();

    expect(find.text(_passwordInvalidMessage), findsNothing);
    expect(controller.errorMessage, isNull);
    expect(fieldText(tester, tokenField()), 'fresh-token');
    expect(fieldText(tester, passwordField()), isEmpty);
    expect(find.text(_rules), findsOneWidget);
  });

  // Tastaturhöhe wie beim Datenschutz-Link; 0 = keine Tastatur.
  for (final (name, scale, size, brightness, keyboard) in [
    ('text size 2', 2.0, const Size(390, 844), Brightness.light, 0.0),
    (
      'narrow, dark, text size 2',
      2.0,
      const Size(320, 568),
      Brightness.dark,
      0.0,
    ),
    ('narrow below stacking', 1.3, const Size(320, 568), Brightness.dark, 0.0),
    (
      'keyboard, text size 2',
      2.0,
      const Size(390, 844),
      Brightness.dark,
      336.0,
    ),
  ]) {
    testWidgets('rules and error fit without overflow: $name', (tester) async {
      await pumpInvitation(
        tester,
        textScale: scale,
        size: size,
        brightness: brightness,
      );
      if (keyboard > 0) {
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.showKeyboard(passwordField());
        await tester.pumpAndSettle();
      }
      await submitWeak(tester);
      expect(tester.takeException(), isNull);

      final scrollable = find.byType(Scrollable).first;
      for (final target in [
        passwordField(),
        find.byKey(_rulesKey),
        find.byKey(_passwordErrorKey),
      ]) {
        await tester.scrollUntilVisible(target, 100, scrollable: scrollable);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        final visibleBottom = size.height - keyboard;
        final rect = tester.getRect(target);
        expect(rect.top, greaterThanOrEqualTo(0), reason: '$target');
        // Höher als der sichtbare Bereich (schmal und doppelte Schrift):
        // Auch das Ende muss sich ins Bild scrollen lassen.
        if (rect.bottom > visibleBottom) {
          final position = tester.state<ScrollableState>(scrollable).position;
          final delta = rect.bottom - visibleBottom;
          expect(
            position.pixels + delta,
            lessThanOrEqualTo(position.maxScrollExtent),
            reason: '$target',
          );
          position.jumpTo(position.pixels + delta);
          await tester.pumpAndSettle();
        }
        expect(
          tester.getRect(target).bottom,
          lessThanOrEqualTo(visibleBottom),
          reason: '$target',
        );
      }
      await tester.scrollUntilVisible(
        find.text('Einladung bestätigen'),
        100,
        scrollable: scrollable,
      );
      expect(tester.takeException(), isNull);
    });
  }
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
    // Wie die Identity-Standards des Servers: zu schwach.
    if (request.password == _weakPassword) {
      throw const ApiException(
        statusCode: 400,
        code: 'password_invalid',
        message: 'Server-Text, den die App nicht zeigt',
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

const _storedAccountId = '11111111-1111-4111-8111-111111111111';

void _accountSignalTests() {
  for (final (reason, message) in [
    (SessionRejection.accountDeactivated, 'Dieses Konto ist gesperrt.'),
    (
      SessionRejection.accountDeleted,
      'Dieses Konto wurde gelöscht. Die Daten auf diesem Gerät wurden entfernt.',
    ),
  ]) {
    testWidgets('the sign-in shows the hint for ${reason.name}', (
      tester,
    ) async {
      final deleted = <String>[];
      final controller = MobileAuthController(
        configuration: MobileAppConfiguration(
          api: Uri.parse('https://api.example.test'),
        ),
        apiFactory: (configuration) =>
            _RejectedRefreshApi(configuration, reason),
        secureSessions: _StoredSession(),
        accountDatabaseFactory: (_) async =>
            LocalDatabase(NativeDatabase.memory()),
        installationDatabaseFactory: () async =>
            LocalDatabase(NativeDatabase.memory()),
        accountDatabaseDeleter: (accountId) async => deleted.add(accountId),
      );
      addTearDown(controller.dispose);
      await tester.runAsync(controller.initialize);

      await tester.pumpWidget(
        CupertinoApp(home: AuthScreen(controller: controller)),
      );
      await tester.pumpAndSettle();

      expect(controller.state, MobileAuthState.signedOut);
      expect(find.text(message), findsOneWidget);
      expect(
        deleted,
        reason == SessionRejection.accountDeleted
            ? [_storedAccountId]
            : isEmpty,
      );
      expect(tester.takeException(), isNull);
    });
  }
}

/// Keychain mit dem Checkpoint eines früher angemeldeten Kontos.
class _StoredSession implements SecureSessionPlatform {
  Uint8List? value = Uint8List.fromList(_storedAccountId.codeUnits);

  @override
  Future<void> clearCheckpoint(String apiOrigin) async => value = null;

  @override
  Future<Uint8List?> readCheckpoint(String apiOrigin) async => value;

  @override
  Future<void> writeCheckpoint(String apiOrigin, Uint8List checkpoint) async =>
      value = checkpoint;
}

/// Der Server lehnt den Refresh mit einem Kontosignal ab.
class _RejectedRefreshApi extends ApiClient {
  _RejectedRefreshApi(ApiConfiguration configuration, this.reason)
    : super(configuration: configuration);

  final SessionRejection reason;

  @override
  ApiSessionCheckpoint restoreSecureCheckpoint(Uint8List bytes) =>
      ApiSessionCheckpoint(
        userId: String.fromCharCodes(bytes),
        email: 'member@example.test',
      );

  @override
  Future<ApiSession?> getSession() async => null;

  @override
  SessionRejection? get sessionRejection => reason;
}
