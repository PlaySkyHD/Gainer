# Design

## Context

Siehe proposal.md und Issue #937 (Entscheidungstabelle, Bestand, Soll). Vorbild für eine neue Sportart mit Protokollwechsel ist `openspec/changes/archive/2026-12-01-add-cardio-activity-types`. Die Ø-Leistung (`averagePowerWatts`) ist das Vorbild für ein optionales, sportartabhängiges Cardio-Feld durch alle Schichten.

## Goals / Non-Goals

**Goals:** Laufband als eigene Sportart mit Indoor-Kennzeichen; Ø-Steigung erfassen, synchronisieren, über MCP lesen/schreiben und in die `speed`-Schätzung einrechnen; App und Server rechnen gleich.

**Non-Goals:** siehe proposal.md.

## Decisions

1. **Sportart.** `CardioActivityTypes.Treadmill = "Treadmill"`, `Kinds`: Label „Laufband“, `ShowsPower: false`, `Stationary: true`, `Gps: false`; in `Known` am Ende. App: `CardioActivityType.treadmill` (Wire `Treadmill`, `supportsGps: false`, `isIndoor: true`, `hasPower: false`), Symbol `CupertinoIcons.arrow_right_arrow_left_square`. Keine Bestzeiten (`BestEffortDistances` leer).
2. **Steigung im Datenmodell.** Server: `CardioSession.InclinePercent decimal?`, Spalte `numeric(3,1)`, Check-Constraint `"InclinePercent" IS NULL OR ("ActivityType" = 'Treadmill' AND "InclinePercent" >= 0 AND "InclinePercent" <= 30)`; Sportarten-Constraint um `Treadmill` erweitert. Eine Migration `AddTreadmillActivityType`. Validierung in `CardioSessionValidation` wie die Ø-Leistung: Bereich 0–30, höchstens eine Nachkommastelle, nur bei `Treadmill` (Fehlerschlüssel `InclinePercent`). Mutationswerte, Handler, Queries und Sync-Snapshot tragen `inclinePercent` wie `averagePowerWatts`.
3. **Energie.** `UnitEnergyCardio` erhält `InclinePercent`. `SpeedPerHour` gilt für `Walking`, `Running` und `Treadmill`; G = `InclinePercent / 100` nur bei `Treadmill`, sonst 0. Formeln aus der Spec. MET `Treadmill` 3,8 / 4,8 / 8,5 in `EnergyActivityKinds.Met` und `energy_calculator.dart`. `AlgorithmVersion` bleibt: bestehende Arten rechnen unverändert, Laufband ist neu.
4. **Sync-Protokoll 20.** `SyncResourceProtocol.ProtocolTwenty` mit Kommentar, `CurrentVersion = ProtocolTwenty`, `SyncProtocol.TreadmillVersion = 20` und `SyncProtocol.CurrentVersion = 20` (`SyncContracts.cs`), `MinimumVersions`: `CardioSession`, `TrainingPlan`, `Workout` = 20. App `nativeSyncProtocolVersion = 20`. Beim Merge die nächste freie Nummer erneut prüfen.
5. **MCP.** `log_cardio_session` und `update_cardio_session` erhalten `inclinePercent` (bei `update` auch in `clear`); Lese-Records liefern `inclinePercent`. Beschreibungen der Sportart-Parameter nennen `Treadmill (Laufband)`, ebenso `TrainingWriteSupport` (Blöcke) und `CalculatedTargetPlanner`. Die Mindestprotokolle der Connector-Schreibwege bleiben unverändert: ein Gerät unter 20 bekommt nach dem Wechsel ohnehin `upgrade_required`, bevor es einen fremden Stand zusammenführt; so hielt es auch #823. Die MCP-Skills nennen keine Sportartenliste (geprüft im Issue), daher unverändert.
6. **App-UI.** Sheet „Werte“ im Cardio-Detail: Zeile „Ø-Steigung“ nach „Distanz“ nur für `treadmill`, Einheit „%“, Dezimaltastatur, Fehler am Feld wie bei Distanz. Detail-Kennzahl „Ø-Steigung 2,0 %“ bei gesetztem Wert. Fußnote im Start-Sheet für GPS-Arten: „Auf dem Laufband die Sportart „Laufband“ wählen.“
7. **Health.** Export: `Treadmill` → `.running`, indoor, `distanceWalkingRunning`, keine Route. Uhr: `cardioActivityType("Treadmill")` → `.running` (Standort `.indoor` wie bisher). Import: `running`/`walking` mit `isIndoor` → `treadmill`; die UUID-Erkennung lässt alte Einheiten unberührt.
8. **Strava.** `TcxSport` „Running“, `CardioSportType` „Run“, `trainer` über `IsIndoor`.
9. **Datenschutz.** `deploy/Caddyfile` „aus Leistung, Puls, Tempo und Steigung bzw. Dauer und Körpergewicht“. Keine ios-app-Anforderung enthält diesen Wortlaut (`git grep 'Tempo bzw. Dauer' -- openspec/specs` ohne Treffer); „Datenschutzerklärung am Edge“ verlangt allgemein, dass jede Aussage dem Code entspricht, daher kein Delta in `ios-app`.

10. **Schritte in den Aktivitätsvorschlägen.** Der Schrittabzug (`ActivitySuggestions`, Walking × 110, Running × 160 je Minute) zieht Laufband-Minuten wie Gehen mit × 110 ab. Grund: Uhr und Telefon zählen Schritte auf dem Laufband mit; ohne Abzug zählte die Einheit doppelt. 110 statt 160, weil ohne Tempo offen ist, ob gelaufen wurde (konservativ wie der MET-Rückfall 4,8). Das Issue regelt nur die Texte („Laufband-Einheit“, „Laufband-Einheiten“); die Fixture `activity-suggestions.json` hält Regel und Fall fest.
11. **Fixtures.** `unit-energy.json` erhält das optionale Eingabefeld `inclinePercent` (fehlt = null) und Laufband-Fälle an den Grenzen 100 und 134 m/min, bei 30 % und zwischen Gehen und Laufen; `energy-calculator.json` die MET-Zeile `Treadmill`.

## Risks / Trade-offs

- Ein Gerät mit Protokoll 19 muss aktualisieren, sobald das Konto Cardio-Einheiten, Pläne oder Trainings hat (wie bei Protokoll 9/18).
- Ohne Distanz und Puls schätzt der MET-Rückfall 4,8 (zügiges Gehen); ein Lauf wird dann unterschätzt (bewusst konservativ, siehe Issue).
- Paralleler Change #918 berührt `cardio_block_sheet.dart` und `components.dart`; Konflikte beim Merge integrieren.
