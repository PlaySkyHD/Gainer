# Proposal

## Why

Beim Annehmen einer Einladung zeigt die iOS-App für jeden Fehler denselben Text „Die Einladung konnte nicht bestätigt werden. Prüfe den Link …“ (#660). Ein zu schwaches Passwort sieht damit wie ein ungültiger Link aus, obwohl das Token bei `password_invalid` unverbraucht bleibt. Die Passwortregeln erfährt die Person erst gar nicht. Rate-Limit und Verbindungsfehler sind ebenfalls nicht unterscheidbar.

## What Changes

- Die App ordnet Annahmefehler vor bestätigter Annahme nach HTTP-Status und stabilem Code zu: `password_invalid` als Feldfehler unter „Neues Passwort“, `invalid_invitation`, HTTP 429 (Vorrang, auch ohne Problem-Body), `network_error` und ein sicherer generischer Fallback mit festen deutschen Texten. Servertexte (`title`, `detail`, `message`) erscheinen nie.
- `MobileAuthController` erhält ein typisiertes Fehlerziel (Formular oder Passwortfeld) zusätzlich zu `errorMessage`; ein Feldfehler bleibt für `AuthScreen` ein Misserfolg.
- Im Einladungsmodus steht dauerhaft unter dem Passwortfeld der Regelhinweis; ein Passwortfehler erscheint dort statt im Formularbereich. Werte und Einladungsmodus bleiben nach Fehlern erhalten, Fehler werden beim erneuten Senden, Bearbeiten des Passworts, Moduswechsel und neuem Link zurückgesetzt.
- Neue Testfixture `contracts/fixtures/invitation-password-policy.json`; ein Backend-Test vergleicht sie mit den effektiven `IdentityOptions.Password`, ein Flutter-Test mit den Werten des angezeigten Regeltexts.
- Backend-Regressionstest: `password_invalid` verbraucht das Token nicht; ein zweiter Versuch mit gültigem Passwort gelingt, danach `invalid_invitation`.

Non-Goals: keine Änderung der Passwortpolitik, Token-Laufzeit oder Rate-Limits, keine neuen Endpunkte, Migrationen, Offline-Annahme, keine clientseitige vollständige Passwortvalidierung, keine neuen MCP-Funktionen (keine neuen Fachdaten, keine neue Schreiboperation). Keine Breaking Changes.

Security: Server bleibt maßgeblich für Annahme und Passwortprüfung. Token und Passwort bleiben nur in den Textcontrollern des Screens; keine Logs, keine Persistenz. Nach Netzwerk- oder Serverfehlern sichert die App weder Gültigkeit noch Nichtverbrauch des Tokens zu.

Einordnung: private Kernjourney (Konto erhalten).

## Capabilities

### New Capabilities

### Modified Capabilities
- `account-access`: neue Anforderungen an Fehlerrückmeldung der Einladungsannahme, sichtbare Passwortregeln und den gemeinsamen Passwortregel-Vertrag.

## Impact

- App: `apps/mobile/lib/data/services/auth/mobile_auth_controller.dart`, `apps/mobile/lib/ui/features/access/auth_screen.dart`, neue Regeldatei für den Hinweistext.
- Tests: `mobile_auth_controller_test.dart`, `auth_screen_test.dart`, neuer Flutter-Policy-Test, `InvitationApiTests.cs`, `IdentitySecurityTests.cs`.
- Vertrag: `contracts/fixtures/invitation-password-policy.json` (nur Prüfquelle).
- API, Datenmodell und Backend-Code unverändert.
