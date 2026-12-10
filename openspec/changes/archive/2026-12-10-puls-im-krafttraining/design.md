# Design

## Context

Motivation und Umfang: siehe proposal.md und Issue #804. Für den Ansatz relevant:

- Cardio speichert Puls schon als `SampleIntervalSeconds` + `HeartRateBpm` (`int[]`, 0 = kein Wert) und verdichtet Messwerte mit `CardioBucketer` aus `readStatus(afterSequence)`. Der native Monitor (`NativeHeartRateMonitor.swift`) hält genau eine Überwachung; ihr Puffer bleibt bis `stopMonitoring` erhalten und wird beim Lesen nicht verbraucht, mehrere Leser mit eigenem Cursor sind also möglich.
- Ein aktives Training lebt im `ActiveWorkoutController` (je Konto), der heute schon je Training einen Pausentimer über eine Fabrik hält. Beenden läuft über `WorkoutViewModel.requestFinish` → `TrainingLogRepository.finishWorkout` (eine Sync-Mutation).
- `WorkoutSet` hat keinen Zeitstempel; „erfasst“ heißt in der App `isSetRecorded` (alle Pflichtwerte gesetzt).
- Server: `WorkoutValues` mit `null` = „Gespeichertes behalten“ für Mobility und Cardio-Blöcke; MCP `update_workout` baut seine Werte aus dem aktuellen Snapshot.
- Sync-Protokoll heute 13 (gespeicherte Lebensmittel, #828), `Workout` verlangt Protokoll 3.

## Goals / Non-Goals

**Goals:**

- Eine Reihe je Training, ohne Sync-Last während des Trainings.
- Eine Berechnung der Satzwerte, auf Server und App mit derselben Fixture geprüft.
- Wiederverwendung von Bucketer, Chart, Ø/Max und Health-Fenstern aus Cardio.

**Non-Goals:**

- Live-Satzwerte während des laufenden Trainings (nur im beendeten Training).
- Ändern der Pulsreihe durch Nutzer oder Assistent.

## Decisions

### Datenmodell und Wire-Format

- Server `Workout`: `SampleIntervalSeconds` (int, Standard 5, CHECK 1–60), `HeartRateBpm` (`integer[]`, leer = keine Reihe), `HeartRateSensorName` (≤ 100). `WorkoutSet.CompletedAtUtc` (timestamptz, nullable). Eine Migration.
- Wire-Format: verschachteltes Objekt `heartRate: { sampleIntervalSeconds, heartRateBpm, sensorName }` am Workout, `null` ohne Reihe; `completedAtUtc` je Satz. In `WorkoutValues` ist `HeartRate` nullable mit Bedeutung „behalten“, wie `MobilityEntries`. So ändern MCP-Schreibvorgänge und alte Payloads die Reihe nie versehentlich. Alternative flache Felder: `null` wäre zwischen „keine Reihe“ und „nicht gesendet“ nicht unterscheidbar.
- `CompletedAtUtc` wird nicht „behalten“, sondern mit dem Satz gesendet: Der Satz ist die Einheit, die App sendet immer alle Sätze. MCP `update_workout` übernimmt die Satzzeit behaltener Sätze (gleiche `SetId`) aus dem Snapshot; neue Sätze bleiben null.
- Validierung wie Cardio: Intervall 1–60, Werte 0 oder 25–250, höchstens `24 h / Intervall + 1` Werte, Sensorname ≤ 100. Keine Bindung der Länge an die Trainingsdauer, weil Start und Ende eines beendeten Trainings nachträglich änderbar sind; die Analyse ignoriert Werte außerhalb.

### Protokoll 14

`SyncProtocol.CurrentVersion` und `nativeSyncProtocolVersion` werden 14, `Workout` verlangt Protokoll 14 (`SyncResourceProtocol.ProtocolFourteen` in `MinimumVersions`). Damit erhalten alte Apps für Konten mit Trainings `upgrade_required`, bevor sie Satzzeiten durch Speichern ohne das Feld verlieren könnten. MCP-Schreib-Tools für beendete Trainings (`log_workout`, `update_workout`, `delete_workout`) laufen auf Protokoll 14 (eigene Konstante neben `TrainingWrites.Protocol`), Pläne und Übungen bleiben auf 7. Geplant war 13; #828 (gespeicherte Lebensmittel) kam mit Protokoll 13 zuerst auf main, daher nimmt dieser Change die nächste freie Nummer 14. Bewegt sich main vor dem Merge erneut (#819, #820), gilt dasselbe.

### Satzzeit

Eine reine Domänenfunktion (`stampSetCompletionTimes`) stempelt beim Übergang eines vorhandenen Satzes offen → vollständig die aktuelle Zeit (sekundengenau), solange das Training aktiv ist, und leert sie bei vollständig → offen in jedem Training. Sie läuft zentral in `WorkoutViewModel.edit()`, über das alle Satzänderungen gehen, auch das Abhaken von der Uhr (`applyPreviousValues`). Alternative je Aufrufstelle stempeln: zu viele Pfade (Feld, Statusfeld, Uhr, Duplizieren, Satzart).

- Getippte Werte: Es zählt der Zeitpunkt, zu dem die Werte den Satz vollständig machen, nicht erst der Abschluss der Eingabe aus #816. Die Tastatur kann in der Pause offen bleiben; die Satzzeit läge dann bis zu Minuten hinter dem Satz und Spitze und Start fielen in falsche Fenster. Die Felder markieren beim Fokus ihren Inhalt, eine Korrektur ersetzt ihn also ohne leeren Zwischenstand und behält die Satzzeit.
- Neu angelegte, schon vollständige Sätze (Aufwärmsätze aus dem Hinweis) und beim Beenden mit Vorwerten gefüllte Sätze bekommen keine Satzzeit: Sie entstehen gleichzeitig und nicht beim Satz, gleiche Zeiten ergäben für alle dieselben Werte.

### Aufzeichnung

- Neuer `WorkoutHeartRateRecorder` je aktivem Training, über eine Fabrik im `ActiveWorkoutController` gehalten wie der Pausentimer. Er läuft nur mit eingeschaltetem Schalter und gemerkter Quelle (`HeartRateStatus.sensorId`).
- Er pollt `readStatus(cursor)` jede Sekunde im Vordergrund und beim Zurückkehren. Läuft keine Überwachung (`monitoringSessionId == null`), startet er eine eigene mit Session-ID = Workout-ID, ohne Alarme, Live Activity und Sprache. Hält eine andere Überwachung den Monitor (Cardio, Ruhemessung), liest er deren Puffer mit eigenem Cursor mit und startet nichts. Wechselt die Session-ID, beginnt sein Cursor bei 0; der Bucketer verwirft Proben vor dem Start oder für schon geschlossene Intervalle. Beendet wird nur die eigene Überwachung.
- Verdichtung: Der Kern von `CardioBucketer` (Intervalle, offenes Intervall, Abschluss) wandert in einen gemeinsamen `HeartRateBuckets`-Wert; Cardio behält RR-Werte und Pausen darüber. Der Entwurf des Trainings (Workout-ID, Buckets, Cursor-Session, Quelle) liegt in den kontogebundenen Sync-Metadaten des Geräts, wie der Cardio-Entwurf, und wird höchstens alle 15 s sowie beim Wechsel in den Hintergrund gesichert. Alternative: Zwischenstand im Workout speichern; das erzeugte während des Trainings laufend Sync-Mutationen und Merge-Konflikte mit Satzänderungen.
- Beenden: `requestFinish` liest den Recorder ein letztes Mal und übergibt `finishWorkout` eine Funktion, die zum Endzeitpunkt die geklemmte Reihe liefert; Training und Reihe gehen in einer Mutation. Danach endet der Recorder und löscht den Entwurf. Ohne Entwurf (Schalter aus) bleibt die gespeicherte Reihe des Trainings unverändert.
- Wird ein beendetes Training fortgesetzt, setzt der Recorder seine Buckets aus der gespeicherten Reihe fort; die Lücke bis zur Wiederaufnahme bleibt 0.
- Verschwindet das aktive Training (Verwerfen, Sync), endet der Recorder und löscht den Entwurf; ein Entwurf ohne aktives Training wird beim Laden verworfen.
- Schalter aus während des Trainings: Recorder endet, Entwurf weg. Schalter an: neuer Entwurf, Intervalle vor dem Einschalten bleiben 0.
- Abmelden oder Kontowechsel: Der Recorder sichert den Entwurf und beendet seine eigene Überwachung wie `CardioSessionController.close`, damit sie nicht unter einem anderen Konto weiterläuft. Meldet sich dasselbe Konto wieder an, startet er sie neu; die Werte dazwischen fehlen. Ein Schreibfehler beim Sichern hält die Aufzeichnung nicht an, der Entwurf bleibt für den nächsten Versuch offen.
- Der Schalter liegt in `CardioPreferences` unter eigenem Metadaten-Schlüssel statt in `CardioPreferenceValues`, damit dessen Konstruktor nicht weiter wächst (Sonar S107); ein fehlender oder unlesbarer Wert gilt als an.
- Ändert der Nutzer den Start eines laufenden Trainings, verschiebt der Entwurf die Reihe beim Beenden um ganze Intervalle (vorn kürzen oder mit 0 auffüllen), damit Index 0 wieder am gespeicherten Start liegt.
- Bei einem beendeten Training verschiebt `setStartedAt` die gespeicherte Reihe auf dieselbe Weise (`WorkoutHeartRate.withStartMovedBy`); bleibt kein Wert mit Signal, entfällt die Reihe.
- Live-Puls im Kopf: Die Uhr gilt mit ihrem Verbindungsstatus, weil ihre Werte bis zu 60 s spät ankommen. Ein Gurt bleibt ohne Hautkontakt per Bluetooth verbunden; sein Wert zählt deshalb nur 10 s.
- Einschalten während einer fremden Überwachung (Cardio) setzt den Cursor ans Ende ihres Puffers, damit Werte von vor dem Einschalten nicht zählen.
- Monitor-Belegung: Der Recorder startet keine eigene Überwachung, solange die Cardio-Einheit läuft, startet oder ihre Erholung misst (`CardioSessionController.isBusy`).
- Live-Anzeige: `WorkoutHeartRateText` zeigt den Wert, solange `connectionState == connected`. Für die Uhr entfällt die 10-s-Grenze gegen die Messzeit, weil das iPhone Uhrwerte bis 60 s alt annimmt (#803); für den Gurt bleibt sie (siehe oben).

### Auswertung

- Fachfunktion `WorkoutHeartRate` in Core (C#) und `workout_heart_rate_analysis.dart` in der Domain der App, beide gegen `contracts/fixtures/workout-heart-rate.json`.
- Intervallindex eines Zeitpunkts = ⌊(t − Start) / Intervall⌋ (Abrundung auch bei negativem Abstand). Ein Fenster [a, b] umfasst die Intervalle ⌊a⌋…⌊b⌋ innerhalb der Reihe; Werte 0 zählen nicht. Spitze = Maximum über [t−30 s, t+15 s], Start = Minimum über [max(t−120 s, vorige Satzzeit+15 s), t−10 s] (leer, wenn a > b), Erholung = Spitze − Wert im Intervall von t+60 s.
- „Vorige“ und „nächste“ Satzzeit: zeitlich, über alle Übungen, gleiche Zeitpunkte zählen nicht. `heartRateNote`: `noData`, wenn Reihe und Satzzeit vorliegen, aber weder Start noch Spitze; sonst `shortRest`, wenn die nächste Satzzeit vor t+60 s liegt; sonst null.
- Rundung der Mittelwerte wie `CardioHeartRate.Average` (ab ,5 vom Nullpunkt weg).
- MCP: `get_workout` rechnet aus dem Snapshot; `get_workout_summary` lädt dafür zusätzlich den Snapshot über `IWorkoutHistoryQueries`.

### Oberfläche

- Abschnitt „Puls“ im beendeten Training direkt unter den Metadaten: neues `WorkoutHeartRateChart`, das den `CardioChartPainter` ohne Zone zeichnet und darüber Satzmarken, darunter Übungsbalken legt; darunter drei Kennzahlen und die Quellzeile. `CardioHeartRateChart` und sein Painter bleiben unverändert, damit ihre Konstruktoren nicht über sieben Parameter wachsen (Sonar S107) und die Cardio-Goldens gleich bleiben. Überlappende Übungen (Supersätze) liegen in eigenen Balkenzeilen.
- Das Herz der Satzangabe ist wie im Live-Puls `CupertinoIcons.heart_fill`, weil die App-Schrift kein „♥“ enthält; Satz- und Übungszeilen sind eigene VoiceOver-Elemente.
- Kurzzeile im Kopf der Übungskarte; Pulsangabe je Satz als eigene Zeile unter der Satzzeile (wie die Notiz), weil die Satzzeile eines beendeten Trainings editierbare Felder trägt. Bei großer Schrift entspricht das dem Entwurf; bei normaler Schrift steht die Angabe unter statt rechts neben den Werten.
- Schalter in einem eigenen Abschnitt direkt unter „Puls“ der Cardio-Einstellungen, mit dem Fußtext aus dem Entwurf; der bestehende Fußtext zu den Herzdaten bleibt.

### Apple Health

- Pigeon: `exportCompletedWorkout` nimmt ein Exportobjekt (`PlatformCompletedWorkoutExport`) mit Pulsreihe statt fünf Einzelwerten.
- Swift: Pulsproben wie Cardio aus `heartRateWindows`, markiert mit Gainers Probenschlüssel (Kennung + Version; der Schlüsselname `GainerCardioSyncIdentifier` bleibt für vorhandene Proben); Speichern, Zuordnen und Aufräumen ersetzter Proben teilen sich Cardio und Krafttraining in einer Hilfsfunktion. `deleteExportedWorkout` räumt markierte Proben für beide Kennungsarten auf. Ein Lesefehler in `watchSamplesExist` zählt als „keine Uhrproben“: doppelter Puls ist besser als keiner.
- `watchSamplesExist(type:start:end:scope:)` fragt Proben im Intervall und prüft die Herkunft über eine statische, getestete Funktion: `.gainerWatchApp` = Bundle-ID der Watch-App (`<App-Bundle>.watchkitapp`), `.anyAppleWatch` zusätzlich `device.model == "Watch"`. Liegen Proben der Gainer-Watch-App vor, entfallen die eigenen Pulsproben.
- Die Exportversion bleibt die Server-Version; jede Änderung der Reihe erhöht sie.
- Der automatische Export wartet bei Krafttrainings mit Reihe wie bei Cardio, bis die gemeinsame Anfrage beantwortet ist.

## Risks / Trade-offs

- [Uhrproben erreichen das iPhone erst nach dem Export] → Puls steht doppelt in Health; Pulsproben summiert Health nicht. Der Nachweis nach Merge hält das Ausmaß fest.
- [App beendet während des Trainings] → Native Überwachung weg; der Recorder startet sie beim nächsten Öffnen neu, Proben der Zwischenzeit fehlen (0). Gleiches Verhalten wie Cardio.
- [Cardio startet während des Krafttrainings] → Cardio ersetzt die Überwachung; ungelesene Proben der letzten Sekunde gehen verloren.
- [Protokoll 14 sperrt alte Apps für alle Konten mit Trainings] → beabsichtigt; Backend vor TestFlight ausrollen.
- [Satzwerte hängen von Pausenlänge und Quelle ab] → Skill-Text nennt den Vorbehalt.

## Migration Plan

1. Migration fügt Spalten mit Standardwerten hinzu (leere Reihe, Intervall 5, keine Satzzeit); bestehende Trainings bleiben gültig.
2. Backend vor TestFlight deployen. Rollback des Backends nach dem App-Release ist nicht vorgesehen, weil Apps mit Protokoll 14 dann `upgrade_required` vom alten Server bekämen.
