# Tasks

## 1. Tests zuerst

- [x] 1.1 `ConnectorFlowTests.Cardio.cs` (neu) mit zwei Nutzern: `update_cardio_session` ohne Token liefert eine Vorschau mit Sportart, Datum, Startzeit und alt → neu und ändert nichts; mit Token ändert es genau die genannten Werte, Pulsreihe, RR, Phasen, Herkunft und Pausen bleiben; `clear` leert Notiz und Distanz, eine leere Notiz leert ebenfalls; gleiche Werte ergeben `Unchanged`; `averagePowerWatts` bei Laufen ergibt „Diese Sportart hat keine Ø-Leistung.“, `distanceKm` 1001 einen Fehler mit 1000; unbekanntes `clear`-Feld, gesetzt und geleert und ein Aufruf ohne Werte sind Tool-Fehler. Nutzer B erhält für die Einheit von A auch mit A's Tokens „nicht gefunden“; die Einheit von A bleibt bei Version und Werten. Beobachtetes Rot vor der Umsetzung. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~ConnectorFlowTests.AssistantChangesOwnCardioSessions`.
- [x] 1.2 Energie im selben Testteil: `energyKcal` 300 ergibt `manual`; `clear` mit `energyKcal` stellt 332 kcal `met` her (30 min Laufen, Check-in 80 kg, ohne Profil); danach `distanceKm` 6 ergibt 482 kcal `speed`; eine Energie mit Methode `watch` bleibt bei neuer Distanz; ohne Check-in-Gewicht ist die Energie danach null, und nach einem nachgetragenen Check-in stellt `clear` die Schätzung her. In einem zweiten Test (dort auch: erneutes `clear` auf eine gleich bleibende Schätzung ist `Unchanged`): Rad-Ergometer 180 W mit einer Minute Pause ergibt 330 kcal `power` aus der aktiven Dauer (Löschfrage „(29 min)“, 3001 W ergibt einen Fehler mit 3000), Rudern mit Pulsreihe und Profil 370 kcal `heartRate`, `imported` bleibt bei neuer Distanz; ein Token wird ungültig, wenn ein neues Gewicht die gezeigte Schätzung ändert oder das Telefon die Einheit ändert. Prüfung: `--filter FullyQualifiedName~ConnectorFlowTests.AssistantCorrectsCardioEnergyLikeTheApp` und `~ConnectorFlowTests.AssistantRecalculatesCardioEnergyFromPowerHeartRateAndWeight`.
- [x] 1.3 Löschen im selben Testteil: `delete_cardio_session` ohne Token ändert nichts und nennt Sportart, Datum, Startzeit, Dauer und die Folgen (aufgezeichnet: Apple Health und Strava; importiert: kein erneuter Import, Workout in Apple Health bleibt, Strava); mit Token ist die Einheit weg, `list_cardio_sessions` enthält sie nicht mehr und der Änderungsfeed hat einen Tombstone `CardioSession` in einem Batch ohne Ursprungsmutation; ohne Schreibrecht fehlen beide Tools. Prüfung: `--filter FullyQualifiedName~ConnectorFlowTests.AssistantDeletesOwnCardioSessionsOnlyAfterConfirmation`.
- [x] 1.4 `ConnectorFlowTests.Parity`: `CardioSession` mit `update_cardio_session` und `delete_cardio_session` statt bekannter Lücke; `ExpectedWriteTools` in `ConnectorFlowTests.Writes.cs` um beide Tools ergänzen. Ein eigener Test hält fest, dass eine bekannte Lücke mit gültiger Issue-URL kein Problem ist. Prüfung: `--filter FullyQualifiedName~ConnectorFlowTests.EverySynchronisedDataTypeHasWriteToolsOrAListedReason`, `~ConnectorFlowTests.KnownGapWithIssueUrlIsNoProblem` und der Test der Werkzeugliste.

## 2. Umsetzung

- [x] 2.1 `IConnectorWriteSession.UpdateCardioSessionAsync` (positive Basisversion) und `DeleteCardioSessionAsync` in `ConnectorWrites.cs` und `ConnectorWriter.Training.cs` über `CardioSessionMutationHandler` umsetzen. Prüfung: Tests aus 1.1 und 1.3.
- [x] 2.2 `WorkoutEnergy`: gemeinsame Personenermittlung und `ResolveCardioAsync` (Sportart, aktive Dauer ohne Pausen, Distanz, Ø-Leistung, Puls, Intervall, Pausen; gespeicherte Energie als aktuelle). Prüfung: Test aus 1.2.
- [x] 2.3 `GainerCardioTools`: Abbildung auf `CardioSessionResult` als `internal static` Methode freigeben, `get_cardio_session` nutzt sie. Prüfung: bestehende Cardio-Lesetests grün.
- [x] 2.4 `GainerCardioWriteTools` mit `update_cardio_session` und `delete_cardio_session` (Beschreibungen, `clear`, Rundung, Prüfungen vor der Bestätigung, Energie wie in der App, Unverändert-Prüfung, Bestätigungsfragen, Versionsprüfung im Schreibvorgang, Übersetzung der Cardio-Fehler) anlegen und in `GainerConnectorExtensions` registrieren. Prüfung: Tests aus 1.1 bis 1.4.
- [x] 2.5 `GainerMcpGuidance.Instructions` und `Skills/fitness-data-principles/SKILL.md` (Aufzählung, Cardio-Absatz, Energie-Absatz, Tabellenzeile) anpassen; übrige Treffer von `git grep -n -i -E "no tool|cardio" -- src/Gainer.Api/Mcp` durchsehen. Prüfung: Skill-Test in `ConnectorFlowTests` (Tool-Namen existieren) grün.
- [x] 2.6 Kommentar in `apps/mobile/lib/data/repositories/sync/three_way_merge.dart` korrigieren. Prüfung: `dart format --set-exit-if-changed` und `flutter analyze` für die Datei.

## 3. Abschluss

- [x] 3.1 `dotnet build` mit Analyzern ohne Warnungen, `dotnet format --verify-no-changes`, `contracts/openapi/Gainer.Api.json` unverändert.
- [x] 3.2 `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~ConnectorFlowTests` grün und `openspec validate mcp-cardio-aendern-loeschen --strict` ohne Fehler.

## Workflow follow-up

- Change nach Abgleich archivieren (`openspec archive mcp-cardio-aendern-loeschen -y`) und `openspec validate --specs --strict` ausführen.
