# Proposal: Trainingspläne und letztes Training per Screenshot übernehmen

## Why

Wer von einer anderen Trainings-App kommt, muss Pläne und letzte Gewichte abtippen oder erst einen KI-Assistenten verbinden. Mit diesem Change liest Gainer beides aus Screenshots, ohne Export, Premium oder eigenen Assistenten (#1338).

## What Changes

- „Bisherige Trainings mitbringen“ empfiehlt „Aus Screenshots übernehmen“; „KI-Assistent verbinden“ steht unter „Weitere Möglichkeit“.
- Der Nutzer wählt 1 bis 10 Bilder, prüft den Entwurf und übernimmt Pläne samt letztem Training gemeinsam. Vorher wird nichts gespeichert.
- Neuer Endpunkt `POST /api/v1/training/screenshot-imports` mit KI-Zustimmung und eigenem Kontingent von 3 Importen je Tag und Konto.
- Datenschutzseite, `THIRD_PARTY_POLICY.md`, Runbook und Compose-Konfiguration nennen den Import.

**Non-Goals:** ganze Trainingshistorie, CSV, Anbindung an andere Apps, Kameraaufnahme; Cardio, Mobilität, RIR, Notizen und Wiederholungsziele aus Screenshots; Trainingsrhythmus; Speichern des Entwurfs über das Schließen der Seite hinaus; Zusammenführen mit gleichnamigen Plänen. Keine Breaking Changes.

## Capabilities

### New Capabilities

- `training-import`: Pläne und letztes Training aus Screenshots lesen, prüfen und übernehmen.

### Modified Capabilities

- `account-access`: Empfehlung in der Auswahl „Bisherige Trainings mitbringen“.
- `ai-meal-estimation`: Die KI-Zustimmung gilt auch für den Screenshot-Import.
- `ios-app`: Die Datenschutzseite nennt Trainingsscreenshots.

## Impact

- API: neuer Controller und additiver OpenAPI-Vertrag. `IOpenAiResponsesProvider` bekommt einen optionalen Höchstwert für Ausgabetoken.
- App: neuer Bereich `training_import`, `TrainingLogRepository.importTraining`, Pigeon-Methode `chooseImages`.
- Datenmodell, Sync-Protokoll und Migrationen: unverändert; der Import schreibt vorhandene Ressourcen.
- Sicherheit: Nutzer aus der Sitzung, Kontingent je Konto, Bilder und Antwort werden weder gespeichert noch protokolliert, Text in Bildern gilt als Daten.
- Datenschutz: neuer Zweck für den Empfänger OpenAI. `PrivacyInfo.xcprivacy` nennt Fotos und Fitness schon.
- MCP: kein neues Tool. Assistenten lesen Screenshots selbst und legen das Ergebnis mit `save_exercise`, `save_training_plan` und `log_workout` an.
- Einordnung: private Kernjourney.
