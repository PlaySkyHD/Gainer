import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/auth/mobile_auth_controller.dart';
import 'package:gainer_mobile/domain/models/access/invitation_password_policy.dart';
import 'package:gainer_mobile/ui/features/access/auth_screen.dart';

/// Gemeinsamer Testvertrag `contracts/fixtures/invitation-password-policy.json`.
/// Ein JSON-Objekt mit den Pflichtfeldern `requiredLength`,
/// `requiredUniqueChars` (Zahlen) sowie `requireDigit`, `requireLowercase`,
/// `requireUppercase` und `requireNonAlphanumeric` (Wahrheitswerte). Das
/// Backend prüft dieselbe Datei gegen seine Identity-Optionen
/// (`IdentitySecurityTests`); ändert sich nur eine Seite, scheitert ihr Test.
PasswordPolicy _fixturePolicy() {
  final json = jsonDecode(
    File('../../contracts/fixtures/invitation-password-policy.json')
        .readAsStringSync(),
  ) as Map<String, Object?>;
  // Kein stiller Standardwert: Fehlt ein Feld, scheitert der Cast.
  return PasswordPolicy(
    requiredLength: json['requiredLength']! as int,
    requiredUniqueChars: json['requiredUniqueChars']! as int,
    requireDigit: json['requireDigit']! as bool,
    requireLowercase: json['requireLowercase']! as bool,
    requireUppercase: json['requireUppercase']! as bool,
    requireNonAlphanumeric: json['requireNonAlphanumeric']! as bool,
  );
}

void main() {
  test('the app policy matches the shared contract', () {
    final fixture = _fixturePolicy();

    expect(invitationPasswordPolicy.requiredLength, fixture.requiredLength);
    expect(
      invitationPasswordPolicy.requiredUniqueChars,
      fixture.requiredUniqueChars,
    );
    expect(invitationPasswordPolicy.requireDigit, fixture.requireDigit);
    expect(invitationPasswordPolicy.requireLowercase, fixture.requireLowercase);
    expect(invitationPasswordPolicy.requireUppercase, fixture.requireUppercase);
    expect(
      invitationPasswordPolicy.requireNonAlphanumeric,
      fixture.requireNonAlphanumeric,
    );
    expect(invitationPasswordPolicy, fixture);
  });

  test('the contract reads as the agreed rule text', () {
    expect(
      _fixturePolicy().rules,
      'Mindestens 6 Zeichen, ein Großbuchstabe (A–Z), ein Kleinbuchstabe '
      '(a–z), eine Ziffer (0–9) und ein Sonderzeichen.',
    );
  });

  test('a stricter policy changes the rule text', () {
    const stricter = PasswordPolicy(
      requiredLength: 8,
      requiredUniqueChars: 3,
      requireDigit: true,
      requireLowercase: false,
      requireUppercase: false,
      requireNonAlphanumeric: false,
    );

    expect(
      stricter.rules,
      'Mindestens 8 Zeichen, mindestens 3 verschiedene Zeichen und eine '
      'Ziffer (0–9).',
    );
  });

  testWidgets('the invitation form shows the contract rules', (tester) async {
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

    expect(find.text(_fixturePolicy().rules), findsOneWidget);
  });
}
