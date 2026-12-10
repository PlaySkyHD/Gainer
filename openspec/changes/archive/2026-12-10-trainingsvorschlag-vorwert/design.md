# Design

## Context

Die Analyse liegt doppelt vor: `TrainingAnalysis.compute` in der App (`training_analysis.dart`) und `TrainingAnalysis.Compute` im Server (`TrainingAnalysis.cs`). Beide prüfen gegen `contracts/fixtures/training-analysis.json`. Die App-Funktion erhält schon die vollständigen Check-ins (`DailyCheckIn` mit `sleepMinutes`). Der Server bekommt nur `CheckInWeight` (Tag und Gewicht), und `Compute` hat bereits sieben Parameter (Sonar S107).

Im laufenden Training liefert `previousValuesFor` je Block und Satz den Vorwert. `SetRow` nutzt ihn für die Platzhalter und die Fußzeile „zuletzt …“. Das Satzlabel und das Öffnen eines erfassten Satzes vergleichen gegen ihn, `WorkoutViewModel.applyPreviousValues` übernimmt ihn. „Mit Vorwerten beenden“ rechnet im Repository (`finishWorkout(applyPreviousValues:)`) eigenständig aus dem Verlauf.

`TrainingRestSettings` ist ein synchronisiertes Konto-Singleton mit Teil-Update. Die App sendet nur geänderte Felder (`trainingRestSettingsServerPayload`), und ein fehlendes Feld heißt auf dem Server „unverändert“. Ältere Apps normalisieren den Server-Snapshot über `TrainingRestSettings.fromJson(...).toJson()` und verwerfen dabei unbekannte Felder.

## Goals / Non-Goals

**Goals:**
- Deload-Abrundung, Schlafbremse und Version identisch in App und Server, gesichert durch die Fixture.
- Vorschlag als Platzhalter und Hinweiszeile im laufenden Training, abschaltbar über zwei synchronisierte Kontoschalter.
- MCP-Parität für Version, Schlafdauer und Schalter.

**Non-Goals:** siehe Proposal. Der Aufwärmhinweis rechnet weiter vom Vorwert-Gewicht, nicht vom Vorschlag.

## Decisions

1. **Deload-Abrundung:** `floor(Cent × 9 / (10 × Stufe)) × Stufe` in ganzen Cent: in C# mit `long`-Division, in Dart mit `~/`. Ein Ergebnis von 0 ergibt weiter `null`.
2. **Schlafbremse als eigener Schritt.** Server: Die öffentliche Funktion `TrainingAnalysis.WithSleepBrake(snapshot, int? sleepMinutes)` wendet die Bremse auf ein fertiges Ergebnis an. Damit bleibt `Compute` bei sieben Parametern. `TrainingAnalysisQueries` lädt den Schlaf des Check-ins von `today` und ruft `Compute` und `WithSleepBrake` gemeinsam in `AnalysisInputs.Compute` auf; so gilt die Bremse auch für `get_exercise_context`. Die App liest den Schlaf in `compute` aus den übergebenen Check-ins (Tag `today`). Die Fixture nennt `sleepMinutes` je Check-in; der C#-Test übergibt den Wert von `today`.
   - **Inhalt:** Gewicht = `TopLoggedWeightKg` bzw. `topLoggedWeightKg` der letzten Einheit, Wiederholungen = `TopSetMinRepetitions`, also die Wiederholungen, die alle Topsätze erreicht haben. Bereich und Stufe bleiben. `SleepMinutes` wird gesetzt, `WeightChangePercent` bleibt leer.
   - **Text:** „Gewicht halten: letzte Nacht 5 h 40 min Schlaf (6 h oder weniger).“ Die Dauer wird als „H h M min“ geschrieben, bei vollen Stunden als „H h“, unter einer Stunde als „M min“.
   - **Alternative verworfen:** Einen achten Parameter oder einen neuen Check-in-Typ für alle Statistiken einzuführen hätte S107 verletzt oder Trends und Statistik mitgeändert.
3. **Version:** Die Konstante `InsightAlgorithmVersions.TrainingAnalysis = "training-analysis-v2"` wird am Snapshot (`AlgorithmVersion`) und in der Dart-Klasse (`algorithmVersion`) geführt. Die Fixture prüft sie je Fall.
4. **Hinweiszeile aus Art und Feldern, nicht aus `Text`:**
   - IncreaseWeight: „Oberes Ende von 6–12 Wdh. in allen Sätzen erreicht.“
   - IncreaseReps: „Im Bereich 6–12 Wdh.: Wiederholungen steigern.“
   - KeepWeight: „Unter 6 Wdh. im Bereich 6–12 Wdh.: Gewicht halten.“, durch die Schlafbremse der Schlaftext.
   - Deload: „Ermüdung oder Leistungsabfall: −11,11 % und nicht bis zum Muskelversagen.“
   - ChangeStimulus: `text()`.
   - Davor steht „Vorschlag: <Gewicht in Nutzereinheit> × <Wdh.>“, nur „<Gewicht>“ oder nur „<n> Wdh.“. Ohne vorgeschlagenes Gewicht und ohne Wiederholungen (Deload einer Übung ohne Gewicht) entfällt der Vorschlag, und es steht nur `text()` da.
   - VoiceOver liest ein Label mit ausgeschriebener Einheit („Kilogramm“/„Pfund“, „mal“).
5. **Platzhalterquelle als Überlagerung:** Eine reine Funktion `suggestedPlaceholders(block, previous, recommendation)` liefert je Satz den angezeigten Platzhalter. Arbeitssätze (nicht Aufwärmen) ohne Vorwert oder mit Vorwert-Gewicht gleich dem höchsten Vorwert-Gewicht der Arbeitssätze des Blocks bekommen Vorschlagsgewicht und -Wdh. (fehlende Teile vom Vorwert). Alle anderen behalten den Vorwert. Bei ChangeStimulus oder ohne Empfehlung ist die Überlagerung gleich den Vorwerten.
   - Die Überlagerung gilt unabhängig davon, ob der Satz gefüllt ist: Platzhalter erscheinen ohnehin nur in leeren Feldern, und das Wiederöffnen vergleicht so gegen den übernommenen Vorschlag.
   - `SetRow` erhält getrennt `placeholder` (Felder, Satzlabel) und `previous` (Fußzeile „zuletzt …“).
   - `applyPreviousValues` im View-Model übernimmt den Platzhalter.
   - `finishWorkout(applyPreviousValues:)` bleibt unverändert und nutzt die Werte vom letzten Mal.
6. **Berechnung im View-Model:**
   - `WorkoutViewModel` lädt zusätzlich die Check-ins und hält den Katalog. Daraus rechnet es die Analyse mit `threeMonths` und `today` = lokaler Starttag des Trainings.
   - Gezählt werden nur abgeschlossene Trainings (`isCountedWorkout`); das laufende fällt damit heraus.
   - Das Ergebnis wird je Verlauf, Check-ins und Starttag zwischengespeichert. Blockänderungen fragen nur die Empfehlung je `sourceExerciseId` neu ab, sodass eine hinzugefügte Übung sofort ihren Vorschlag bekommt.
   - Nur im aktiven Training.
7. **Schalter im View-Model:** `ActiveWorkoutController` erhält die Quelle der Pausenvorgaben (`TrainingRestSettingsSource`, dieselbe Instanz wie der Timer). Das View-Model beobachtet `watch()` und speichert Umschaltungen über `save(...)`. Ohne Quelle (Tests) gelten die Standardwerte, beide an.
8a. **Eine Wahrheit je Anzeige:** Abhaken, Satzlabel und „Als Nächstes“ in der Pausenleiste nutzen dieselben angezeigten Platzhalter (`placeholderValues`). Die Uhr zeigt keine Vorschläge; „Satz erledigt“ übernimmt deshalb die Werte vom letzten Mal (`applyPreviousValues(lastTime: true)`), damit nie ein Gewicht gespeichert wird, das der Nutzer nicht gesehen hat.
8. **Sync ohne Protokollsprung:** `TrainingRestSettingsField` erhält `suggestionsAsPreviousValues` und `showSuggestionHint`; die Werte sind je Feld int oder bool.
   - Payload, Merge und Ersatz-Body nennen weiterhin nur geänderte Felder.
   - Der Server nimmt beide als optionale bool im Payload an. Fehlen sie, bleiben sie unverändert.
   - Fehlen sie im Snapshot eines Servers, nimmt die App `true` an.
   - `SyncProtocol.CurrentVersion`, `nativeSyncProtocolVersion` und das Mindestprotokoll 12 bleiben.
9. **Migration:** Zwei `boolean`-Spalten `NOT NULL DEFAULT true`, damit bestehende Zeilen beide Schalter an haben.
10. **MCP:**
    - `TrainingRestSettingsResult` erhält beide Schalter, und `set_training_rest_settings` nimmt beide optional an.
    - Die Bestätigung nennt alte und neue Werte.
    - `get_training_analysis` liefert `AlgorithmVersion` und `SleepMinutes`.
    - Nutzer und Schreibrecht kommen weiter aus der Sitzung.

## Risks / Trade-offs

- **Dauerhafte Bremse:** Wer regelmäßig 6 h oder weniger schläft, bekommt im Training keine Steigerung vorgeschlagen. Das ist bewusst entschieden und wird jedes Mal begründet.
- **Halbe Stufe leichter beim Deload:** gewollt (Spec).
- **Rechenzeit:** Die Analyse über drei Monate läuft einmal je geladenem Verlauf, nicht bei jedem Aufbau.
- **Großer Text auf kleinen Geräten:** Die Hinweiszeile bricht laut Issue (AK 12) um und wird nie gekürzt. Bei Textgröße 2,0 auf 320 pt schiebt sie den ersten Satz unter den sichtbaren Bereich. Die Anforderung „Erster Satz früh im Bild bei großer Schrift“ gilt deshalb nur ohne Hinweiszeile; die Zeile wächst wie die Satzzeilen höchstens 1,5-fach. Wer mehr Platz will, schaltet den Hinweis aus.
- **Bestehende Widget-Tests:** Mit den Standardschaltern an zeigen Trainings mit ausreichendem Verlauf künftig Vorschläge. Betroffene Tests werden auf die neue Spec angepasst oder schalten die Vorschläge aus.
- **Ältere Server:** Eine neue App gegen einen alten Server sendet bei einer Umschaltung die neuen Felder, und der alte Server lehnt sie als unbekannte Eigenschaft ab. Der Server wird vor der App ausgerollt (Release-Weg); das gilt für alle Felderweiterungen.
