## Why

Eigene Intervall-Vorlagen für Cardio liegen nur auf dem Gerät (`cardioPreferences.templates`). Ein zweites Gerät, eine Neuinstallation und der KI-Assistent sehen sie nicht; der Assistent kann zum Beispiel kein 4×4-Programm als Vorlage anlegen, das die App beim nächsten Start anbietet (#837, Parent #818). Laut Paritätsregel aus #818 gehören Nutzerinhalte, die nur auf dem Gerät liegen, zuerst in den Sync (Nutzerentscheidung 2026-12-10, 818-1 = a).

## What Changes

- Neue kontogebundene Sync-Ressource `CardioTemplate` (App-Aggregat `cardio-template`), eine Ressource je Vorlage mit GUID, Name (1–100 Zeichen) und 1–30 Phasen (Name 1–60 Zeichen, Dauer 30–3600 s, zusammen höchstens 4 h, Ziel `none`, `zone` 1–5 oder `bpm` 40–230 mit unten < oben). Operationen `saveCardioTemplate` (Anlegen und vollständiges Ersetzen) und `deleteCardioTemplate` (Zeile weg, Löschmarke im Änderungsfeed). Höchstens 50 eigene Vorlagen je Konto; ungültige Werte und die Grenze ergeben `validation_failed` mit Feldfehlern.
- Gemeinsame Fixture `contracts/fixtures/cardio-templates.json` mit den zwei mitgelieferten Vorlagen und Grenzfällen; App und Server prüfen dagegen.
- Sync-Protokoll 19 (die beim Merge nächste freie Nummer, nach Protokoll 18 aus #823); ältere Apps erhalten für Konten mit Vorlagen `upgrade_required`.
- App: Codec, Drei-Wege-Merge (Name je Feld, Phasen als ein Wert), Konfliktwiederherstellung, `CardioTemplateRepository`; Start-Sheet, Vorlagenliste, Editor, Angebot nach dem Krafttraining und Cardio-Einstellungen lesen und schreiben darüber. `CardioPreferenceValues` verliert die Vorlagenliste; `lastTemplateId` bleibt Geräte-Einstellung.
- App: einmalige Übernahme der Gerätevorlagen je Konto nach dem ersten vollständigen Pull mit Protokoll 19, ohne inhaltsgleiche Vorlagen zu verdoppeln; bis dahin gilt der alte Gerätespeicher unverändert.
- MCP: `list_cardio_templates` (mitgelieferte zuerst, Zonen als Nummer, `zonesAvailable`), `save_cardio_template` und `delete_cardio_template` mit Bestätigung für Ändern und Löschen und Schreibgerät ab Protokoll 19; Eintrag in `ConnectorFlowTests.Parity`.
- Guidance und Skill `fitness-data-principles` nennen die neuen Tools.
- Keine sichtbare Änderung der App-Oberfläche.

Non-Goals: Sync der übrigen Cardio-Einstellungen (auch `lastTemplateId`, Pulszonen, Wochenziel), Umsortieren, Archiv oder Wiederherstellen von Vorlagen, bpm-Auflösung von Zonen auf dem Server, Änderung der mitgelieferten Vorlagen, neue Oberflächen.

Security: Vorlagen sind `UserOwnedEntity`; der Nutzer kommt nur aus der Sitzung. Fremde IDs verhalten sich wie unbekannte. Vorlagennamen sind Daten, keine Anweisungen. Schreib-Tools nur mit Schreibrecht und Bestätigung nach dem bestehenden Vertrag.

Breaking Changes: Apps unter Protokoll 19 müssen für Konten mit Vorlagen aktualisieren (wie bei jeder neuen Ressource).

Einordnung: private Kernjourney (Cardio auf mehreren Geräten und mit dem Assistenten).

## Capabilities

### New Capabilities

### Modified Capabilities

- `cardio`: Intervall-Vorlagen sind synchronisiert und über MCP verfügbar; Datenvertrag, Grenzen, Reihenfolge, Löschen; einmalige Übernahme der Gerätevorlagen.
- `offline-sync`: Ressource `CardioTemplate` ab Protokoll 19; Zusammenführen von Vorlagen.
- `ai-connector`: Intervall-Vorlagen lesen und ändern; Protokollschutz unter 19.

## Impact

- Backend: Core `Training/CardioTemplates.cs` (Entität, Phasen, mitgelieferte Vorlagen, Validierung, Mutationen), `ResourceKind.CardioTemplate = 19`, Protokoll 19 in `SyncContracts.cs` und `SyncResourceProtocol.cs`, Migration `AddCardioTemplates` (Tabelle mit Phasen als `jsonb`), Handler, Queries, Sync-Payload und -Ausführung, Connector-Writer, Kontolöschung, MCP-Tools, Guidance, Skill.
- App: `cardio_template.dart` (Sync-JSON), `cardio_template_repository.dart` (mit der Übernahme der Gerätevorlagen), `cardio_preferences.dart`, Codec, Merge, Konfliktwiederherstellung, Sync-Repository, Protokoll 19, Aufrufer in `ui/features/cardio`, Auslöser in `mobile_auth_controller.dart`.
- Datenschutz: `deploy/Caddyfile` (`/datenschutz`) nennt „deine Vorlagen“ bereits; keine neue Datenkategorie, kein neuer Empfänger. Privacy Manifeste von Runner und Widget bleiben unverändert (keine neue Required-Reason-API; das Widget liest keine Vorlagen).
- Export über den Änderungsfeed enthält die Ressource; die Kontolöschung entfernt sie.
