# Tasks

## 1. Tests zuerst

- [x] 1.1 In `ConnectorFlowTests.Mobility.cs` einen Schreibtest mit zwei Nutzern anlegen: `log_workout` mit zwei Einträgen (Dehnung mit „je Seite“, Mobilitätsübung ohne) zeigt Name, Dauer, „je Seite“ und Gesamtdauer im Ergebnis und in `get_workout`; `update_workout` nur mit Titel behält die Einträge samt IDs; ein behaltener Eintrag per `mobilityEntryId` mit neuer Dauer behält seine ID, ein neuer ohne Dauer bekommt den Katalog-Standard; die Bestätigungsfrage nennt Mobilitätsänderungen; gleiche Einträge nochmal sind „Unchanged“; Umsortieren von Übungen und Einträgen in einem Aufruf nennt beide Reihenfolgen; ein behaltener Eintrag mit anderer Übung behält ID und Dauer und nimmt „je Seite“ aus dem Katalog; `mobilityEntries: []` entfernt alle; unbekannte Katalog-ID (Fehler nennt die ID), 51 Einträge, Dauer 4 s und `mobilityEntryId` in `log_workout` sind Tool-Fehler ohne Änderung; das Training von Nutzer B bleibt unverändert. Beobachtetes Rot vor der Umsetzung. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~ConnectorFlowTests.AssistantWritesMobility`.
- [x] 1.2 In `ConnectorFlowTests.CardioBlocks.cs` einen Schreibtest mit zwei Nutzern anlegen: `log_workout` mit Plan „Push“ (Crosstrainer 5 min vorher, Rudergerät danach) und der Crosstrainer-Block-ID in `completedCardioBlockIds` ergibt beide Blöcke mit neuen IDs, Crosstrainer erledigt mit `manual`, Rudergerät offen; ohne Argument mit Crosstrainer-Einheit am Tag `cardioSession`; `update_workout` mit `cardioBlocks` setzt und nimmt den Haken nach Bestätigung (Frage nennt Sportart, Zieldauer, Lage und Art); `completed: false` für einen durch eine Einheit erledigten Block ist ein Tool-Fehler mit Tag und ändert auch einen mitgesendeten Titel nicht; unbekannte Block-ID, `completedCardioBlockIds` ohne Plan und mit fremder ID sind Tool-Fehler; das Training von Nutzer B ist nicht änderbar und bleibt bei Version 1. Beobachtetes Rot vor der Umsetzung. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~ConnectorFlowTests.AssistantTicksCardioBlocks`.

## 2. Umsetzung

- [x] 2.1 Eingabe-Records `MobilityEntryInput` und `CardioBlockCheckInput` mit Beschreibungen in `TrainingWriteSupport.cs` anlegen. Prüfung: `dotnet build` ohne Warnungen.
- [x] 2.2 `WorkoutMobilityEntries` (Auflösen gegen den Katalog mit Positionsfehlern, „je Seite“ aus dem Katalog, Behalten per ID, Beschreibung für Bindung und Schlüssel, deutscher Text) anlegen. Prüfung: Test aus 1.1.
- [x] 2.3 `WorkoutCardioBlocks` (Plan-Blöcke kopieren und abhaken, Haken setzen mit Sperre durch eine Cardio-Einheit, Beschreibung, deutscher Text) anlegen und `GainerMcpTools.CardioDaysAsync` um eine Variante mit Startzeit erweitern. Prüfung: Test aus 1.2.
- [x] 2.4 `log_workout` und `update_workout` in `GainerWorkoutWriteTools` um die Argumente, Beschreibungen, Bestätigungstext (`Changes`), Unverändert-Prüfung, Deduplizierungsschlüssel und das Ergebnis mit echten Namen und Cardio-Tagen erweitern; `NoMobilityNames` und `NoCardioDays` entfernen. Prüfung: Tests aus 1.1 und 1.2 sowie `--filter FullyQualifiedName~ConnectorFlowTests` (Training, Energie, Herzfrequenz unverändert grün).
- [x] 2.5 `GainerMcpGuidance.Instructions` („finished workouts“ mit Dehnen & Mobilität und Cardio-Haken, Satz zu Cardio-Blöcken um „and are ticked off with log_workout or update_workout“) und `Skills/fitness-data-principles/SKILL.md` (Lesezeile zu `get_workout`, Aufzählung der Schreibwünsche, Cardio-Block-Regel, Tabelle „Log and change data“ mit `mobilityEntries`, `completedCardioBlockIds` und `cardioBlocks`) anpassen; übrige Treffer von `git grep -n -i -E "mobility|cardio block" -- src/Gainer.Api/Mcp` durchsehen. Prüfung: Skill-Test in `ConnectorFlowTests` (Tool-Namen existieren) grün.

## 3. Abschluss

- [x] 3.1 `dotnet build` mit Analyzern, `dotnet format --verify-no-changes`, `contracts/openapi/Gainer.Api.json` unverändert. Prüfung: Build ohne Warnungen, Format ohne Abweichung.
- [x] 3.2 `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~ConnectorFlowTests` grün und `openspec validate mcp-mobilitaet-cardio-haken --strict` ohne Fehler.

## Workflow follow-up

- Change nach Abgleich archivieren (`openspec archive mcp-mobilitaet-cardio-haken -y`) und `openspec validate --specs --strict` ausführen.
