## Context

Das Issue #654 legt Produktentscheidungen und technisches Design fest. Vorbild ist die Profil-Ressource (`UserProfile`, Commit 8cbfc6d2): Singleton je Konto unter fester UUID-v8-ID, Versionierung, Change Feed, Connector-Writer und MCP-Bestätigung. Protokoll ist auf `origin/main` 11.

## Goals / Non-Goals

**Goals:** zwei synchronisierte globale Pausenvorgaben, App-Bedienung offline, Konflikte je Feld, MCP lesen und ändern.

**Non-Goals:** gemessene Pausen protokollieren, Vorgaben je Übung/Plan, dritte Satzart-Vorgabe, neue Automatik, laufenden Countdown synchronisieren.

## Decisions

### Ressource und Vertrag

- `ResourceKind.TrainingRestSettings = 17`, Mindestprotokoll 12 (`SyncProtocol.TrainingRestSettingsVersion`, `SyncResourceProtocol.ProtocolTwelve`, App `nativeSyncProtocolVersion = 12`).
- ID: UUID v8 wie `UserProfileIdentity`, eigener Namensraum `6f2c9a41-3d7e-4b85-a1c6-0e94d2b7f358`; gemeinsame Fixture `contracts/fixtures/training-rest-settings-id.json`.
- Snapshot: `trainingRestSettingsId`, `warmupRestSeconds`, `normalRestSeconds`, `createdAtUtc`, `updatedAtUtc`, `version`.
- Mutation `saveTrainingRestSettings`, Payload `{trainingRestSettingsId, baseVersion, warmupRestSeconds?, normalRestSeconds?}`. Fehlende Eigenschaft heißt unverändert; `null`, falscher Typ, unbekannte Eigenschaft, kein Feld oder Wert außerhalb 5–1800 ergeben `invalid_payload`. Der Executor liest das Payload als JSON-Element, damit „fehlt“ und „null“ unterscheidbar sind.
- Handler: Fehlt die Ressource, legt Basis 0 sie mit den Standardwerten an und setzt die genannten Felder (Version 1); Basis > 0 ohne Ressource ist `resource_not_found`. Vorhanden mit anderer Basis ist ein Konflikt. Jede angewandte Mutation erhöht die Version, auch bei gleichen Werten (`SyncChangeFeedWriter` verlangt eine Änderung je Batch; die App entfernt den Eintrag erst beim Pull). Wiederholte Mutations-ID nutzt das bestehende Ergebnis.
- Tabelle `training.training_rest_settings` mit Check-Constraints 5–1800, eindeutigem `UserId`, Cascade auf den Nutzer, Concurrency-Token `Version`. Export läuft generisch über den Change Feed.

### App

- Aggregattyp `training-rest-settings`; Arbeitskopie hält beide Werte. Body einer Änderung enthält nur die geänderten Felder; der Codec sendet sie mit ID und Basis.
- Nie gezogen: Basis sind die Standardwerte in Version 0.
- Merge: generischer Feld-Merge über `_MergeSpec`; eigene Seite sind nur die in wartenden Bodies genannten Felder; der Ersatz-Body nennt genau diese Felder. Verschiedene Werte desselben Felds ergeben die bestehende Konfliktliste.
- `TrainingRestSettingsRepository` mit `read`, `watch` und `save(warmup:, normal:)`; Änderung ohne Unterschied zur Arbeitskopie erzeugt keine Mutation. Status `pending`, solange der Server die Änderung nicht bestätigt hat.

### Timer

- `RestKind { warmup, normal }`; `RestTimerState.nextKind` wird gespeichert, alte Zustände ohne Feld laden als `normal`.
- Bereit-Dauer = Vorgabe von `nextKind`. Nach Schließen oder Quittieren steht wieder die Vorgabe bereit. ±15 s und Shortcuts gelten nur für diese Pause.
- Neuer Sync-Wert ersetzt nur im Bereit-Zustand die Bereit-Dauer; laufende/angehaltene/abgelaufene Pausen und Benachrichtigungen bleiben.
- Erstmals vollständig erfasster Satz setzt `nextKind` (Aufwärmsatz → warmup, sonst normal; Dropsatz → normal); im Bereit-Zustand wechselt die Bereit-Dauer mit. Korrekturen fertiger Sätze ändern nichts. „Als Aufwärmsätze eintragen“ meldet höchstens einmal warmup.
- Schnellstarts in eigener Gruppe über den Shortcuts; nur sichtbar, wenn keine Pause läuft; angehalten ersetzen sie die Pause wie Shortcuts.
- Editor „Pausenzeiten“ im Sheet „Timer bearbeiten“ vor den Shortcuts, mit Speichern/Abbrechen und Hinweis „Gilt auf allen Geräten. Änderungen am laufenden Timer gelten nur für diese Pause.“

### MCP

- `get_training_rest_settings`: `warmupRestSeconds`, `normalRestSeconds`, `saved`, `version`; ohne Ressource `saved=false`, Version 0.
- `set_training_rest_settings(warmupRestSeconds?, normalRestSeconds?)`: mindestens eines, Grenzen vor der Rückfrage prüfen, gleiche Werte → „unverändert“ ohne Schreiben; sonst Bestätigung (MRTR oder Token, gebunden an Version und Werte) und `writer.WriteAsync(ProtocolTwelve, …)` mit Recheck der Version.

## Risks / Trade-offs

- Verhaltensänderung „Schließen setzt auf Vorgabe zurück“ statt auf zuletzt gestartete Dauer → vom Issue ausdrücklich verlangt; Spec-Szenarien angepasst.
- Protokoll 12 sperrt ältere Apps erst, wenn das Konto die Ressource besitzt → wie bei früheren Ressourcen.

## Migration Plan

EF-Migration `AddTrainingRestSettings` legt nur eine neue Tabelle an; Rollback per Down-Migration.
