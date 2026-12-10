# Proposal

## Why

#824 teilt ein Krafttraining ohne Puls und ohne Energie, weil Gainer beides damals nicht speicherte. Seit #804 speichert Gainer den Puls über das Training und je Satz, seit #820 die Energie je Einheit mit ihrer Herkunft. Die geteilte Seite soll damit zeigen, wie hart die Sätze waren und wie viel Energie das Training gekostet hat (Issue #843). Die meisten trainieren ohne Pulsmesser: Puls ist ein Zusatz, die Energie erscheint immer, mit ehrlicher Herkunft.

## What Changes

- Neuer Schalter „Puls“ (`ShareLink.IncludeHeartRate`):
  - Migration mit Spalte und Prüfbedingung; Woche und Monat speichern `false`.
  - Gespeichert wird, was die Seite zeigt: an nur mit eingeschaltetem Schalter und Pulsdaten.
  - REST `includeHeartRate` in Anfrage, Liste und Export; fehlt das Feld (ältere App), gilt `false`.
  - MCP: `create_share_link` mit `includeHeartRate` (Standard an), `list_share_links` mit `include.heartRate`; die Zusammenfassung vor der Bestätigung nennt „Puls“.
- Momentaufnahme (`schemaVersion: 1`, neue optionale Felder) für `kind = workout` und den Trainingsteil von `kind = day`:
  - Energie mit Herkunft (`EnergyKcal`, `EnergyMethod` aus #820), auch bei ausgeblendetem Körpergewicht.
  - Satzabstand Ø je Übung aus `CompletedAtUtc` der Arbeitssätze, nur mit mindestens zwei Zeitpunkten.
  - Mit Schalter und Pulsdaten: Ø/Max-Puls, Quelle, Kurve über das Training, Pulswerte und Ausschnitt je Arbeitssatz, Mittelwerte je Übung, alles aus `WorkoutHeartRate.Analyze` (#804).
- Seite:
  - Kennzahlen „Energie“ (mit „≈“ bei Schätzungen) und „Puls Ø“ mit „max. …“.
  - Übungskarten mit „Satzabstand Ø m:ss“ und Spalte „Puls“ mit Mini-Kurve je Arbeitssatz.
  - Abschnitte „Puls über das ganze Training“, „Satz n in <Übung> trieb den Puls am höchsten“ und „Erholung je Übung“ als SVG ohne Skript.
  - Der Tag zeigt in jedem Trainingsteil dieselben Inhalte.
- App: Schalter „Puls“ im Teilen-Sheet von Training und Tag, nur wenn das Training bzw. ein Training des Tages Pulsdaten hat, Standard an. Ohne Schalter sendet die App `includeHeartRate: false`.
- Datenschutzerklärung: „Geteilte Seiten“ nennt Puls und Energie.

Non-Goals: Cardio-Puls (#844), Pulszonen im Krafttraining (#804 schließt sie aus), Puls bei Woche und Monat.

Keine Breaking Changes: neue optionale Felder in Vertrag und Momentaufnahme, kein Sync-Feld, keine Erhöhung der Sync-Protokollversion. Bestehende Momentaufnahmen bleiben gültig und zeigen weiter keinen Puls.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `sharing`: Schalter „Puls“, Energie, Satzabstand und Pulsabschnitte in Training und Tag, Fuß.
- `ai-connector`: `create_share_link` mit `includeHeartRate`, `list_share_links` mit `include.heartRate`.
- `ios-app`: Datenschutzseite nennt Puls und Energie auf geteilten Seiten.

## Impact

- Core: `ShareLink.cs` (`ShareLinkInclude.HeartRate`, Prüfung), `ShareSnapshot.cs` (neue Felder), `ShareWorkoutSnapshots.cs` (Energie, Satzabstand, Puls), Eingaben von `IShareTrainingSource`.
- Infrastructure: `ShareTrainingSource` (Pulsreihe, Satzzeiten, Energie), `ShareLinkStore`, `AccountDataExportQuery`, `AppDbContext`, Migration `ShareLinksHeartRate`.
- Api: `ShareSnapshotBuilder`, `ShareLinkService`, `SharePage`, `SharePageWorkout`, neu `SharePageHeartRate.cs`, `ShareLinksController`, `AccountExportController`, `GainerShareTools`.
- Contracts: `ShareLinkContracts.cs`, `contracts/openapi/Gainer.Api.json`.
- App: `share_link.dart`, `share_link_api_models.dart`, `share_link_sheet.dart`, `share_link_feature.dart`, `training_log_repository.dart`, `mobile_shell.dart`.
- Edge: `deploy/Caddyfile` (Datenschutz).
