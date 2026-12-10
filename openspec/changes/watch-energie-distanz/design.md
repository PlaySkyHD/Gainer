# Design

## Context

Die Uhr führt je iPhone-Einheit eine `HKWorkoutSession` mit `HKLiveWorkoutDataSource`, wertet bisher nur den Puls aus und verwirft ihr Workout (`WatchWorkoutManager.swift`). Pulswerte gehen als `GainerWatchMessage` über die gespiegelte Sitzung oder WatchConnectivity an `NativeWatchConnectivity`, von dort an `NativeHeartRateMonitor`, und Dart liest sie mit `readHeartRateStatus` im Sekundentakt (Cardio-Controller, Pulsaufzeichnung und Trainingskopf). Die Watch-App startet nur, wenn die Uhr die gemerkte Pulsquelle ist (`WatchSessionCoordinator._watchIsSource`). Den Energievertrag (`UnitEnergyValue`, Methode `watch`, Vorrang `manual` vor `watch`) und die Grenzen 20 000 kcal bzw. 1 000 km liefert #820. Der Cardio-Entwurf liegt als lokales Sync-Metadatum; das Krafttraining hat außer dem Pulsentwurf (#804, nur mit eingeschalteter Aufzeichnung) keinen lokalen Zwischenstand.

## Goals / Non-Goals

**Goals:**
- Ein kleiner, rückwärtskompatibler Zusatz am bestehenden Nachrichtenweg statt eines zweiten Kanals.
- Eine reine, testbare Dart-Zählregel für Cardio und Krafttraining.
- Speichern über den bestehenden Energievertrag ohne neue Sync-Felder.

**Non-Goals:**
- Anzeige auf der Uhr (#821) und GPS (#823).
- Eigene Probenschreibung der Uhr oder ein Workout der Uhr in Apple Health.
- Server, MCP und Health-Export (unverändert aus #820).

## Decisions

### Nachricht: optionale Felder, an Befehlen mitgeschickt

`GainerWatchMessage` erhält `activeEnergyKcal`, `distanceMeters` (beide `Double?`) und `metricsAtMs` (`Int64?`), Schema 1. `JSONDecoder` ignoriert unbekannte Schlüssel; eine alte Uhr sendet die Felder nicht. Die vorhandene `sessionId` trägt die Einheit. Die Uhr sendet einen eigenen Stand höchstens alle 5 s und hängt den aktuellen Stand an jeden Befehl (Pause, Fortsetzen, Satz, Beenden). Das iPhone verarbeitet die Messwerte einer Nachricht vor deren Befehl; dadurch kennt `finish()` nach „Beenden“ von der Uhr den Endstand, ohne von der Reihenfolge zweier Nachrichten abzuhängen. Beim Ende der Uhrsitzung (`finish`) sendet die Uhr einen letzten Stand.
Verworfen: ein eigener Nachrichtentyp mit neuem Schema (bräche alte Gegenstellen) und ein Rückkanal mit Bestätigung (mehr Zustand ohne Nutzen, weil Summen kumulativ sind).

### Uhr: Summen je Einheit

`WatchWorkoutManager` liest in `workoutBuilder(_:didCollectDataOf:)` `statistics(for:)?.sumQuantity()` für `activeEnergyBurned` (kcal) sowie `distanceWalkingRunning` und `distanceCycling` (m; Distanz ist die Summe der vorhandenen, nil ohne beide). Die Uhr sendet nur für `cardio` und `strength`. Ein Basisstand je Session-ID des iPhones zieht Summen ab, die vor dem Wechsel zu einer neuen Einheit in derselben Uhrsitzung entstanden sind (etwa Cardio während eines Trainings, danach Training ohne Zwischenstand `idle`); die erste Einheit einer neuen Uhrsitzung startet bei 0, auch nach `recover()`.

### iPhone nativ: prüfen und durchreichen

`GainerWatchMessage.validMetrics(for:)` (geteilt, XCTest ohne HealthKit) liefert die einzelnen Werte, die endlich, ≥ 0 und innerhalb der Grenzen sind, nur bei passender Session-ID und `metricsAtMs > 0`; ein ungültiger Wert fällt allein weg. `NativeWatchConnectivity` gleicht mit seinem Zustand ab (nur `cardio`/`strength`) und gibt den Stand an `NativeHeartRateMonitor`, der je Session den jüngsten Stand hält und ihn in `PlatformHeartRateStatus` (`watchActiveEnergyKcal`, `watchDistanceMeters`, `watchMetricsSessionId`, `watchMetricsAtUtcEpochMilliseconds`) meldet. Verworfen: eigene Pigeon-Abfrage (Dart liest den Status ohnehin jede Sekunde).

### Dart: reine Zählregel

`WatchMetrics` (`lib/domain/models/training/watch_metrics.dart`) hält gezählte Energie und Distanz sowie den letzten Stand (Zeit, Summen). `count(reading, activeShare:)` ignoriert Stände, die nicht neuer sind; je Wert ist der Zuwachs `Summe − letzte Summe`, bei fallender Summe die neue Summe selbst (neuer Abschnitt); er zählt mit dem Anteil aktiver Zeit zwischen letztem Stand (bzw. Start der Einheit) und neuem Stand. Cardio liefert den Anteil aus seinen Pausen (`CardioDraft.activeShare`, abgeschlossene Pausen und offene Pause), Krafttraining hat keine Pausen (Anteil 1). Verworfen: Zuwächse nur nach dem Pausenzustand beim Empfang zu verwerfen (zählt nach einer Lücke die ganze Pause mit) und eine Zählung auf der Uhr (kennt Pausen nur über das iPhone und verliert bei einem Neustart ihren Stand).

### Zwischenstand

Cardio: Feld `watchMetrics` im `CardioDraft`-JSON, gesichert mit dem bestehenden Entwurf (alle 5 s, beim Wechsel in den Hintergrund). Krafttraining: neuer `WorkoutWatchEnergyRecorder` je aktivem Training am `ActiveWorkoutController`, unabhängig vom Schalter „Puls im Krafttraining aufzeichnen“ (der regelt nur den Puls). Er liest im Vordergrund alle 5 s den Status ohne Messwerte, sichert höchstens alle 15 s und beim Wechsel in den Hintergrund unter dem Metadatum `workout-watch-metrics` und stellt die gezählte Energie als `ValueListenable` für den Kopf bereit. Den Beginn eines fortgesetzten Trainings sichert `TrainingLogRepository.resumeWorkout`, weil nur dort die Energie davor bekannt ist; ein aktives Training verliert seine Schätzung. Uhrenergie zählt ab ihrem Wert weiter. Stammt die Energie davor nicht von der Uhr (Schätzung oder `manual`), merkt der Zwischenstand `keepEnergy`: Die Uhr kennt nur den zweiten Abschnitt, also gibt der Recorder beim Beenden keine Energie ab, eine Schätzung gilt neu für die ganze Dauer, und der Kopf zeigt nur den Zuwachs der Uhr. Das iPhone meldet den letzten Stand der Uhr nach dem Ende weiter, und die Uhr kann ihre Sitzung weiterführen, wenn sie das Ende nicht erfahren hat. Deshalb gelten Stände bis zum Fortsetzen nur als Ausgangsstand, danach zählt der Zuwachs (bei fallender Summe ganz, neue Uhrsitzung); der erste Stand wird sofort gesichert. Fehlt der gesicherte Beginn, legt der Recorder ihn beim Laden aus dem aktiven Training an. Verworfen: den Stand nativ beim Ende löschen, weil dann der erste Stand einer weitergeführten Uhrsitzung samt erstem Abschnitt ganz zählen würde. Verworfen: Zählen im Pulsrecorder (#804), weil der nur mit eingeschalteter Aufzeichnung läuft.

### Speichern

Cardio `_finishNow` liest wie bisher einmal frisch und setzt bei Uhrenergie `UnitEnergyValue(energyKcal: gerundet, method: watch)`; `_withEnergy` behält gemessene Werte. Die Distanz kommt aus `_measuredDistanceKm`, einer Rangfolge gemessener Quellen, die heute nur die Uhr enthält; #823 setzt die aufgezeichnete Strecke davor (Kommentar im Issue). Eine auf den Meter gerundete Distanz von 0 gilt als nicht geliefert. Krafttraining: `finishWorkout(watchEnergy:)` übernimmt die Uhrenergie, außer die Methode ist `manual`. Nach dem Fortsetzen eines Trainings, dessen Energie nicht von der Uhr stammte, liefert der Recorder keine (`keepEnergy`, siehe Zwischenstand).

### Oberfläche

Cardio live: Abschnitt wie die Pulsschätzung aus #820 (`GainerGroupedSection` mit Zeilen „Energie“ und „Distanz“, Fußnote, Semantik je Zeile); er ersetzt die Pulsschätzung, sobald Uhrenergie vorliegt. `GainerListRow` stapelt bei großer Schrift. Trainingskopf: `WorkoutHeartRateText` zeigt „♥ N bpm · M kcal“, ohne verbundene Uhr nur „M kcal“; das Label für VoiceOver fasst beides zusammen.

### Keine Sync-Änderung

Entwurf und Zwischenstand sind lokale Metadaten; gespeichert wird über die vorhandenen Felder `energyKcal`, `energyMethod` und `distanceKm`. Keine Protokollerhöhung.

## Risks / Trade-offs

- [Hintergrund ohne Abfrage] → Summen sind kumulativ; nach der Rückkehr zählt der nächste Stand die Lücke mit dem Anteil aktiver Zeit.
- [Uhrzeit von Uhr und iPhone weicht ab] → Der Anteil aktiver Zeit nutzt die Zeit der Uhr; Abweichungen von Sekunden verschieben höchstens Bruchteile eines 5-s-Zuwachses.
- [App neu gestartet, Zustand noch nicht an der Uhr] → Stände ohne passende Session werden verworfen; der nächste passende Stand holt die Summe nach.
- [Distanz bei `indoor` nicht zugesichert] → Ohne Distanz fehlt nur deren Zeile; der Gerätenachweis nach dem Merge hält fest, was die Uhr liefert.
- [Neue Uhrsitzung, deren erster gesehener Stand den vorigen übersteigt] → Ein neuer Abschnitt ist nur an einer fallenden Summe erkennbar. Startet die Uhr nach einem App-Neustart eine neue Sitzung und liegt der erste im Vordergrund gelesene Stand schon über dem vorigen, zählt nur die Differenz (höchstens der kleinere der beiden Abschnitte fehlt). In derselben App-Sitzung startet die Uhr nach dem Fortsetzen nicht neu. Abhilfe wäre ein Abschnittsbeginn im Uhrvertrag; Folgearbeit.
- [Fortsetzen nach App-Neustart, Uhrsitzung hat das Ende nie erfahren] → Ohne gehaltenen Stand von vor dem Fortsetzen zählt der erste Stand ganz, also samt erstem Abschnitt. Setzt voraus, dass die Uhr beim Ende nicht erreichbar war und die App vor dem Fortsetzen neu gestartet ist; derselbe Abschnittsbeginn würde es beheben.
- [Health-Lesefreigabe abgelehnt] → Die Uhr liefert keine Summen; Anzeige und Speichern bleiben wie ohne Uhrwerte (Pulsschätzung bzw. Schätzung aus #820).

## Migration Plan

Keine Datenmigration: ältere Entwürfe ohne `watchMetrics` lesen sich als „keine Uhrwerte“. Die Watch-App kommt mit demselben App-Build; gemischte Versionen sind abgedeckt. Rücknahme durch Revert ohne Datenfolgen.
