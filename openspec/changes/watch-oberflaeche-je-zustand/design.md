# Design

## Kontext

Die Watch-App spiegelt den Zustand der laufenden iPhone-Einheit (`GainerWatchState`, Schema 1) und sendet Puls, Messwerte (#831) und Befehle (`GainerWatchMessage`). `WatchViews.swift` legt heute je Art alles in einen `ScrollView`/`VStack` mit dauerhaftem „Beenden“. Das iPhone baut den Zustand im `WatchSessionCoordinator` (Dart) und reicht ihn über Pigeon `PlatformWatchState` an `NativeWatchConnectivity`. Für die Uhr-Oberfläche gibt es keine UI-Tests; geteilter Swift-Code unter `ios/Shared/` läuft in `RunnerTests`.

Grundlage ist der vom Nutzer am 2026-12-10 bestätigte Entwurf mit 13 Zuständen, vollständig beschrieben in Issue #821.

## Entscheidungen

### 1. Reine Zustandslogik im geteilten Code

`GainerWatchScreen.make(state:phoneReachable:workoutRunning:heartRate:now:)` in `ios/Shared/GainerWatchScreen.swift` liefert für einen Nicht-Leerlauf-Zustand: Seitenkennung (`id` aus Art und Session-ID), Titel bzw. Statuszeile, Hauptinhalt, Hauptaktion, ±15-s-Tasten, Steuerseite mit Hinweis, Fußzeile, Barrierefreiheitstexte und den nächsten Zeitpunkt, zu dem sich die Anzeige von selbst ändert (Ende der Pause). Für `idle` liefert sie nil; der Leerlauf bleibt die bisherige `WatchIdleView`.

Gegenüber der Skizze im Issue kommt `heartRate` hinzu: Zone, „Kein Signal“, Fußzeile und VoiceOver-Texte („Zone 3, Puls 142“) hängen vom Puls der Uhr ab, der nicht im Zustand des iPhones steht. Die Funktion importiert nur Foundation, damit sie in `WatchTests` und unter Linux (`swift:6.1`-Container) prüfbar ist. Views zeichnen nur, was sie liefert.

Verworfen: Logik in den Views (nicht testbar, es gibt keine Watch-UI-Tests) und ein eigenes Testtarget für die Uhr (neues Signier- und CI-Setup ohne Mehrwert).

### 2. Zustände und Vorrang im Krafttraining

1. `hasSets == false` → „Noch keine Übung“, Hinweis „Übung am iPhone hinzufügen“, keine Hauptaktion.
2. `allSetsDone == true` → „Alle Sätze erledigt“ mit Dauer seit Start, Hauptaktion „Training beenden“. Vorrang vor einem laufenden Pausentimer: Es gibt keinen nächsten Satz mehr, auf den die Pause wartet.
3. Pausentimer läuft (`restEndsAtMs > now`) oder steht (`restRemainingSeconds`) → Restzeit groß (stehend in Sekundärfarbe mit „Angehalten“), darunter „Nächster Satz“ mit Ziel bzw. „Satz n/m“ oder bei `nextIsNewExercise` „Nächste Übung“ mit Name und Ziel. Hauptseite „−15 s“/„+15 s“, Steuerseite „Pause beenden“. Kein „Satz erledigt“.
4. Offener Satz → Kopf Übung, Satzpunkte mit „Satz n/m“ bzw. „Aufwärmen“; mit Vorwert groß „Ziel“ + Wert und, wenn die Vorwerte ihn vollständig machen, „Satz erledigt“; ohne Vorwert groß „Satz n“ mit „Werte am iPhone eintragen“.
5. Sonst (altes iPhone ohne neue Felder und ohne Satz) → groß der Puls, wie heute.

Steuerseite im Krafttraining: „Pause beenden“ (nur während einer Pause) über „Training beenden“ (destruktiv).

### 3. Cardio, Erholung, Ruhemessung

- Cardio laufend: Dauer groß (`Text(timerInterval:)` ab `timerStart`), Zonenband aus `zones` mit aktueller Zone höher und umrandet, daneben „Zone n“ und Puls; ohne Puls Band ohne Markierung mit „Kein Signal“; Puls unter Zone 1 ohne Markierung und ohne Zonenwort. Keine Hauptaktion. Pausiert: „Pausiert“ mit Symbol, stehende Dauer in Sekundärfarbe, Hauptaktion „Fortsetzen“. Steuerseite „Pause“/„Fortsetzen“ über „Beenden“, Hinweis „Ab 1 Minute wird gespeichert.“.
- Erholung: groß Puls, „Ruhig bleiben · noch m:ss“ bis `startedAt + 60 s` (Dauer wie `CardioRecovery.duration`), keine Fußzeile.
- Ruhemessung: groß Puls, „Ruhig sitzen bleiben.“, keine Fußzeile.

### 4. Erreichbarkeit

Ohne erreichbares iPhone ersetzt „iPhone nicht erreichbar“ den Titel; der ersetzte Titel (Übung, Sportart oder Zustand) steht als Unterzeile auf der Hauptseite (`subtitle`), damit der letzte Stand erkennbar bleibt. Alle iPhone-Aktionen bleiben deaktiviert an ihrem Platz. Läuft die Workout-Sitzung der Uhr (`offersLocalClose`), steht darunter auf der Steuerseite „Auf der Uhr beenden“ mit dem bisherigen Hinweis „Beendet nur die Pulsmessung der Uhr. Die Einheit auf dem iPhone läuft weiter.“. Erholung und Ruhemessung haben ohne iPhone-Aktionen nur dann eine Steuerseite.

### 5. Fußzeile und Zahlenformat

Krafttraining: Puls und, falls vorhanden, „N kcal“. Cardio: Distanz „X,XX km“ (bis zwei Nachkommastellen, ohne überflüssige Nullen) statt des Pulses, falls vorhanden, sonst Puls; dazu „N kcal“. Ohne Uhrwerte nur der Puls, nie eine Schätzung. Zahlen deutsch formatiert (`de_DE`).

### 6. Vertrag (Schema 1, nur optionale Felder)

`GainerWatchState`: `setPosition`, `setCount`, `setsDone: [Bool]` (Sätze der aktuellen Übung in Satzreihenfolge), `isWarmup`, `nextIsNewExercise`, `allSetsDone`, `hasSets`, `activeEnergyKcal`, `distanceMeters`. Alle optional: der synthetisierte `Codable` dekodiert fehlende Schlüssel als nil und lässt nil-Werte beim Kodieren weg; unbekannte Schlüssel ignoriert `JSONDecoder`. `setLabel` bleibt für alte Uhren.

`GainerWatchCommandType` erhält `adjustRest` und `endRest`, `GainerWatchMessage` `deltaSeconds`. Ein altes iPhone kann den neuen Befehl nicht dekodieren und verwirft die Nachricht. Damit eine neue Uhr mit altem iPhone keine wirkungslosen Tasten zeigt, bietet sie die Pausenaktionen nur an, wenn der Zustand `hasSets` trägt (neues iPhone).

`NativeWatchConnectivity.watchState(from:)` übernimmt Satzpunkte nur konsistent (1 ≤ Position ≤ Anzahl ≤ 100, `setsDone.count == setCount`), sonst ohne Satzpunkte; Energie und Distanz nur plausibel (`GainerWatchMetrics.plausible`) und nur für Cardio und Krafttraining. Befehle reichen `deltaSeconds` durch; Dart nimmt `adjustRest` nur mit genau −15 oder +15 an.

### 7. Zustandsbau am iPhone (Dart)

- `WatchSetState` erhält `position`, `count`, `done`, `isWarmup`, `nextIsNewExercise`; `WatchState` `hasSets`, `allSetsDone`, `activeEnergyKcal`, `distanceMeters`. Pigeon `PlatformWatchState` und `PlatformWatchCommand` (`deltaSeconds`) entsprechend.
- `done` nutzt `countsAsRecorded` mit derselben `pendingSetId` wie `nextOpenSet`, damit Punkte und offener Satz übereinstimmen.
- Neue Domänenregel `lastRecordedBlockId(workout, pendingSetId:)`: Block des zuletzt erledigten Satzes nach `completedAtUtc`, bei Satzen ohne Zeit der letzte erfasste in Trainingsreihenfolge. `nextIsNewExercise` ist wahr, wenn er existiert und nicht der Block des offenen Satzes ist.
- Energie im Krafttraining aus `ActiveWorkoutController.watchEnergyFor(workoutId)` (der Coordinator hört auf den `ValueListenable` wie auf den Pausentimer). Cardio: Energie aus `liveWatchMetrics`, Distanz aus dem neuen Getter `CardioSessionController.liveMeasuredDistanceMeters`, der dieselbe Rangfolge `_measuredDistanceKm` wie das Speichern nutzt. So ordnet #823 eine GPS-Strecke ohne Umbau davor ein.
- `WatchValueThrottle` rundet Energie auf ganze kcal und Distanz auf ganze Meter und gibt neue Werte höchstens alle 10 s frei; ein zurückgehaltener Wert wird per Timer am Ende des Fensters nachgereicht. Neue Session-ID setzt die Drosselung zurück.
- Befehle `adjustRest`/`endRest` gelten nur für das aktive Training mit passender Session-ID und einen laufenden oder stehenden Pausentimer dieses Trainings; sie rufen `RestTimerController.adjust(delta)` bzw. `close()` wie die Tasten in `rest_timer_bar.dart`.

### 8. Watch-Views

- `WatchRootView`: Leerlauf wie bisher; sonst `WatchSessionView` mit `NavigationStack` (Titel bzw. Statuszeile als `navigationTitle`, Uhrzeit vom System) und `TabView(selection:)` im Seitenstil: Steuerseite links, Hauptseite rechts und gewählt. Ohne Steueraktionen nur die Hauptseite. `onChange(of: screen.id)` und jede Aktion der Steuerseite setzen die Auswahl auf die Hauptseite.
- Ende der Pause: `.task(id: refreshAt)` schläft bis dahin und löst eine neue Berechnung aus, damit „Satz erledigt“ auch ohne neuen iPhone-Zustand erscheint.
- Hauptwert in SF Rounded mit `@ScaledMetric`, `monospacedDigit`, `lineLimit(1)` und `minimumScaleFactor(0.7)`. In Bedienungshilfen-Größen (`dynamicTypeSize.isAccessibilitySize`) steht die Hauptseite in einem `ScrollView`, sonst in einem festen `VStack` mit Fußzeile unten.
- `isLuminanceReduced`: Hauptwert und Fußzeile gedimmt, keine Knöpfe, `indexDisplayMode(.never)`, Zonenband nur als Kontur, Satzpunkte grau.
- VoiceOver: Satzpunkte, Zonenband und Fußzeile je ein Element mit den Texten aus `GainerWatchScreen`.
- `WatchPhoneLink.perform(_:)` sendet die Aktion; `pendingCommand` sperrt Knöpfe wie bisher bis zur Antwort oder 5 s.

## Risiken

- Swift für watchOS baut nur in der CI; die geteilte Logik prüft lokal ein `swift:6.1`-Container (`swiftc -typecheck` und ein Skript mit den Testfällen), die Views ein zeilenweises Review und der CI-Build.
- Darstellung auf 41/45 mm, größte Schrift, VoiceOver und abgedunkelt belegen erst Gerät oder Simulator; dieser Nachweis bleibt nach dem Merge offen (Bildschirmfotos der Zustände 1–13).
