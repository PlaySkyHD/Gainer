## ADDED Requirements

### Requirement: Fehler der Einladungsannahme unterscheidbar

Vor bestätigter Annahme SHALL die App Fehler nach Status und stabilem Code zuordnen: HTTP 429 hat Vorrang, auch ohne Problem-Body; dann `network_error`, 400 `password_invalid` (Feldfehler am Passwort), 400 `invalid_invitation`, sonst ein generischer Text. Die App MUST feste deutsche Texte zeigen, nie Servertexte, und MUST nach Netzwerk- oder Serverfehlern die Anmeldung als Ausweg nennen.

#### Scenario: Zu schwaches Passwort
- **GIVEN** eine gültige Einladung ist eingefüllt
- **WHEN** der Server mit 400 `password_invalid` antwortet
- **THEN** steht unter „Neues Passwort“ „Das Passwort erfüllt die Anforderungen nicht. Mindestens 6 Zeichen, ein Großbuchstabe (A–Z), ein Kleinbuchstabe (a–z), eine Ziffer (0–9) und ein Sonderzeichen.“ und der Formularbereich zeigt keinen zweiten Fehler

#### Scenario: Ungültige Einladung
- **GIVEN** eine benutzte, abgelaufene oder ersetzte Einladung
- **WHEN** der Server mit 400 `invalid_invitation` antwortet
- **THEN** zeigt das Formular „Diese Einladung ist ungültig, abgelaufen oder wurde bereits benutzt. Bitte die einladende Person um eine neue Einladung. Falls dein Konto bereits aktiviert ist, melde dich an.“

#### Scenario: Rate-Limit ohne Problem-Body
- **GIVEN** zu viele Annahmeversuche
- **WHEN** der Server mit 429 ohne auswertbaren Body antwortet
- **THEN** zeigt die App „Zu viele Versuche. Bitte warte etwas und versuche es erneut.“ ohne Countdown und ohne automatischen Retry

#### Scenario: Verbindungsfehler
- **GIVEN** der Server ist nicht erreichbar
- **WHEN** die Annahme mit `network_error` scheitert
- **THEN** zeigt die App „Die Verbindung zum Server ist fehlgeschlagen. Prüfe deine Internetverbindung und versuche es erneut. Falls dein Konto bereits aktiviert wurde, melde dich an.“

#### Scenario: Unbekannter Fehler
- **GIVEN** der Server antwortet mit 500 und beliebigem `detail`
- **WHEN** die Annahme scheitert
- **THEN** zeigt die App „Die Einladung konnte derzeit nicht bestätigt werden. Versuche es später erneut. Falls dein Konto bereits aktiviert wurde, melde dich an.“ und nicht den Servertext

### Requirement: Passwortregeln bei der Einladungsannahme sichtbar

Im Einladungsmodus SHALL unter dem Passwortfeld dauerhaft und semantisch am Feld der Regelhinweis stehen, im Anmeldemodus nicht. Nach jedem Annahmefehler MUST der Einladungsmodus mit den eingegebenen Werten offen bleiben. Erneutes Senden setzt alte Fehler zurück, Bearbeiten des Passworts dessen Feldfehler, Moduswechsel oder neuer Link alle Einladungsfehler.

#### Scenario: Regeln vor dem Absenden
- **GIVEN** die Person öffnet „Einladung annehmen“
- **WHEN** sie noch nichts abgesendet hat
- **THEN** steht unter dem Passwortfeld „Mindestens 6 Zeichen, ein Großbuchstabe (A–Z), ein Kleinbuchstabe (a–z), eine Ziffer (0–9) und ein Sonderzeichen.“

#### Scenario: Korrektur nach Passwortfehler
- **GIVEN** der erste Versuch scheiterte mit `password_invalid`
- **WHEN** die Person das Passwort ändert und erneut bestätigt
- **THEN** verschwindet der Feldfehler beim Bearbeiten, Token und Einladungsmodus bleiben erhalten und der zweite Versuch öffnet das neue Konto

### Requirement: Gemeinsamer Passwortregel-Vertrag

`contracts/fixtures/invitation-password-policy.json` SHALL die Passwortregeln als Testvertrag enthalten (`requiredLength`, `requiredUniqueChars`, `requireDigit`, `requireLowercase`, `requireUppercase`, `requireNonAlphanumeric`, alle Pflicht). Ein Backend-Test MUST sie mit den effektiven Identity-Optionen, ein App-Test mit den Werten des angezeigten Regeltexts vergleichen.

#### Scenario: Einseitige Regeländerung
- **GIVEN** jemand ändert die Passwortregel nur im Backend oder nur in der App
- **WHEN** die Tests laufen
- **THEN** scheitert der Vertragstest der geänderten Seite
