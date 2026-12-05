# Tasks

## 1. Vertrag und Backend

- [x] 1.1 `contracts/fixtures/invitation-password-policy.json` anlegen und in `Gainer.IntegrationTests` ins Ausgabeverzeichnis kopieren
- [x] 1.2 `IdentitySecurityTests`: effektive `IdentityOptions.Password` mit allen Fixture-Feldern vergleichen; fehlende Felder scheitern (Test: `IdentitySecurityTests`)
- [x] 1.3 `InvitationApiTests`: gültiges Token + `abcdef` → 400 `password_invalid`, derselbe Token + `Abc1!x` → Erfolg, erneute Verwendung → `invalid_invitation` (Test: `InvitationApiTests`)

## 2. App-Controller

- [x] 2.1 `AuthErrorTarget` und `errorTarget` im `MobileAuthController`; Zuordnung 429/`network_error`/`password_invalid`/`invalid_invitation`/generisch vor bestätigter Annahme, bisheriges Verhalten nach Annahme erhalten; `clearError` und `clearPasswordError` (Test: `mobile_auth_controller_test.dart`)

## 3. App-Oberfläche

- [x] 3.1 Regelkonstante und Hinweistext; Flutter-Vertragstest gegen die Fixture (Test: `test/ui/access/invitation_password_policy_test.dart`)
- [x] 3.2 `AuthScreen`: Regelhinweis unter dem Passwortfeld im Einladungsmodus, Feldfehler dort ohne Formulardoppel, Fokus zurück aufs Passwort, Reset beim Bearbeiten/Moduswechsel/neuem Link, Ansage je Versuch (Test: `auth_screen_test.dart`)
- [x] 3.3 Layout bei 200 % Text, schmalem Viewport, Tastatur-Inset, hell und dunkel ohne Overflow (Test: `auth_screen_test.dart`)

## 4. Abschluss

- [x] 4.1 `flutter analyze`, `dart format`, betroffene Flutter-Tests, `dotnet test` gefiltert auf `InvitationApiTests|IdentitySecurityTests`, `openspec validate --strict`
