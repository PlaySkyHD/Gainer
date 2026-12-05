# Design

## Context

`AccountInvitationService.AcceptAsync` rollt bei ungültigem Passwort zurück; `InvitationAcceptanceController` liefert 400 `password_invalid` bzw. `invalid_invitation`. Rate-Limit `invitation-accept` liefert 429 `rate_limited`, der Transport `network_error`. `ApiClient` übergibt Status und Code als `ApiException`. Die Identity-Passwortoptionen sind die ASP.NET-Core-10-Standards (6 Zeichen, 1 eindeutiges Zeichen, Ziffer, Klein-, Großbuchstabe, Sonderzeichen); `AddGainerIdentity` setzt keine eigenen.

## Goals / Non-Goals

**Goals:** eindeutige, sichere Fehlertexte vor bestätigter Annahme; Passwortregeln vor der Eingabe; Schutz gegen auseinanderlaufende Regeln von Server und App.

**Non-Goals:** siehe Proposal.

## Decisions

- **Fehlerziel:** `enum AuthErrorTarget { form, password }` und Feld `errorTarget` im Controller. `errorMessage` bleibt bei jedem Fehler gesetzt, damit `_login` den Misserfolg weiter an `errorMessage != null` erkennt. Alternative „nur separater Feldtext“ verworfen, weil `_login` dann fälschlich den Einladungsmodus verließe.
- **Zuordnung:** reine Funktion über `ApiException`: 429 zuerst (Status, unabhängig vom Code), dann `network_error`, dann 400 + `password_invalid`, 400 + `invalid_invitation`, sonst generisch. Andere Ausnahmen vor Annahme → generisch. Nach bestätigter Annahme bleibt das bisherige Verhalten (Erfolg mit Anmeldehinweis).
- **Regelquelle in der App:** Konstante `invitationPasswordPolicy` (Länge, eindeutige Zeichen, vier Pflichtklassen) und daraus erzeugter Hinweistext. Der Flutter-Test vergleicht die Konstante mit der Fixture und den gerenderten Text mit dem aus der Fixture erzeugten Text. Kein Laufzeit-Loader.
- **Darstellung:** Passwortzeile im Einladungsmodus als Spalte aus Textfeld, Regelhinweis (Footnote, sekundäre Farbe) und optional `GainerErrorText`. Das Textfeld trägt den Regeltext als Semantics-Hint, der sichtbare Hinweis ist von der Semantik ausgeschlossen, damit VoiceOver ihn genau einmal am Feld liest. `GainerErrorText.occurrence` zählt Absendeversuche, damit wiederholte Fehler je Versuch einmal angesagt werden.
- **Reset:** Absenden setzt Controller- und lokale Fehler zurück; Bearbeiten des Passworts entfernt nur einen Passwort-Feldfehler (`clearPasswordError`); Moduswechsel und neuer Link rufen `clearError`, das auch das Ziel zurücksetzt.
- **Backend-Vertrag:** `IdentitySecurityTests` baut die App ohne Datenbank wie bestehend und vergleicht `IOptions<IdentityOptions>.Value.Password` mit allen Fixture-Feldern; fehlende Felder lassen den Test scheitern.

## Risks / Trade-offs

- Nach einem Netzwerk- oder 5xx-Fehler kann die Annahme serverseitig erfolgt sein; die Texte nennen deshalb die Anmeldung als Ausweg, ohne Tokenzustand zu behaupten.
- Die Regeln werden nur getestet, nicht zur Laufzeit geteilt; eine Politikänderung muss Fixture, Backend-Test und App-Konstante gemeinsam anpassen.
