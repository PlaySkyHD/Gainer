# Design

## Kontext

Quelle ist das refinete Issue #820 (Stand 2026-12-10, `origin/main` `3d916164`). #804 hat `watchSamplesExist` und die Pulsreihe im Krafttraining geliefert, #815 die gebündelte Health-Anfrage mit aktiver Energie in `phoneShare`/`phoneRead`. Die Uhr-Messwerte (Methode `watch`) liefert #831; dieser Change legt nur den Vertrag dafür an.

## Entscheidungen

### Datenvertrag

| Feld | Typ | Regel |
|---|---|---|
| `energyKcal` | decimal?, 0–20 000 | aktive Energie über dem Grundumsatz, in aktiver Zeit ohne Pausen |
| `energyMethod` | string? | `manual`, `watch`, `imported`, `power`, `heartRate`, `speed`, `met`; null = keine Energie |
| `energyAlgorithm` | string?, ≤ 32 Zeichen | nur bei Schätzungen (`power`, `heartRate`, `speed`, `met`), heute `unit-energy-v1` |

- Server: Spalten an `workouts` und `cardio_sessions` (`EnergyKcal` mit Präzision 8,2 wie Cardio heute), CHECK für Bereich, Methodenliste und „Energie und Methode zusammen gesetzt oder zusammen leer“.
- Validierung: Methode ohne Energie wird abgelehnt; Energie ohne Methode (nur ein vor dem Update gespeicherter Outbox-Eintrag kann das senden) bekommt die Migrationsregel (`imported` bei Cardio mit Quelle `healthKit`, sonst `manual`); der Algorithmus entfällt bei Nicht-Schätzungen. Der Server übernimmt Client-Werte sonst unverändert (`manual`/`watch`/`imported` ohnehin, Schätzungen der App ebenfalls, weil Profil und Gewicht auf dem Gerät maßgeblich sind).
- Migration: `EnergyMethod = 'imported'` für Cardio mit Energie und Quelle `healthKit`, sonst `manual`; Krafttrainings bleiben leer. Keine Rückrechnung (820-5 = A).

### Gemeinsame Regel `UnitEnergy`

Reine Funktion in `apps/mobile/lib/domain/models/training/unit_energy.dart` und `src/Gainer.Core/Training/UnitEnergy.cs`, beide gegen `contracts/fixtures/unit-energy.json`. Rechnung in `double` in derselben Reihenfolge wie im Bedarfsrechner; gerundet wird nur das Ergebnis auf ganze kcal, ab ,5 vom Nullpunkt weg, danach auf höchstens 20 000 begrenzt.

Eingaben: Art (`strength` oder Cardio-Sportart), aktive Sekunden, Körpergewicht, Geschlecht, Alter, Größe, Ø-Leistung, Distanz, Pulsreihe mit Intervall und Pausen sowie eine schon vorhandene Energie mit Methode.

1. Vorhandene Energie mit `manual`, `watch` oder `imported` bleibt unverändert.
2. Ohne Gewicht (≤ 0) oder ohne aktive Zeit (≤ 0): keine Energie.
3. Grundumsatz je Stunde: Mifflin-St-Jeor / 24 mit Geschlecht, Alter, Größe; fehlt eines davon, 1 kcal·kg⁻¹·h⁻¹.
4. Brutto je Stunde nach der ersten passenden Methode:
   - `power`: nur `IndoorCycling` mit 50 ≤ W ≤ 200; VO2 = 1,8 · (W · 6,12) / kg + 7; kcal/min = VO2 · kg / 1000 · 5 (ACSM 11. Aufl., Beinergometrie).
   - `heartRate`: nur Cardio, Geschlecht und Alter bekannt; aktive Werte sind Pulswerte > 0 einer nicht pausierten Probe (Beginn nicht in einer Pause, wie die Kennzahlen); Bedingung `gültige Werte · Intervall · 5 ≥ aktive Sekunden · 4` (80 %, ganzzahlig verglichen). Je Wert Keytel 2005 ohne VO2max in kJ/min, negative Werte als 0; Brutto = Mittel · 60 / 4,184. Fehlende Werte zählen so mit dem Mittel der gültigen.
   - `speed`: nur `Walking`/`Running` mit Distanz > 0; v = Distanz in m je aktiver Minute; Gehen bei 50 ≤ v ≤ 100 (VO2 = 0,1·v + 3,5), Laufen bei v ≥ 134 (VO2 = 0,2·v + 3,5); dazwischen und außerhalb nicht.
   - `met`: Krafttraining 3,5 MET (Compendium 02054), Cardio die moderate MET der Sportart aus `nutrition-targets`; Brutto = MET · kg.
5. Netto = Stunden · max(0, Brutto je Stunde − Grundumsatz je Stunde), wie „Netto-Energie des Sports“.

Verworfen: Keytel im Krafttraining (außerhalb der geprüften Belastung), ein Satzdichte-Modell (keine belegte Quelle), Energie über den ganzen Zeitraum statt aktiver Zeit (widerspricht „Pausen zählen nicht“).

### Wo gerechnet wird

- **App:** `UnitEnergyPeople` liest Profil (`PersonalData`, Alter am Tag der Einheit) und das jüngste Check-in-Gewicht am oder vor dem lokalen Starttag (`BodyRepository`, Regel wie `bodyweightForWorkout`). `CardioRepository.saveFinished` (Live-Ende, Health-Import) und `updateDetails` (Distanz, Leistung, Energie) sowie `TrainingLogRepository.saveWorkout` für beendete Trainings rechnen vor dem Commit. `updateDetails` bekommt die Energie nur, wenn der Nutzer das Feld geändert hat: eine Zahl setzt `manual`, Leeren rechnet neu. Ohne Personenquelle (Tests) bleiben gespeicherte Werte unverändert.
- **Server:** `log_workout` und `update_workout` rechnen mit `WorkoutEnergy` (Profil über `IUserProfileQueries`, Gewicht über `IBodyTrackingQueries.GetLatestCheckInAsync` am lokalen Starttag in Europe/Berlin); `watch` bleibt bei `update_workout` erhalten.
- **Kein Neurechnen** bei späteren Profil- oder Gewichtsänderungen; nur Speichern oder Ändern der Einheit rechnet.

### Anzeige

- **Cardio live:** Mit Pulsquelle (Uhr oder Gurt) zeigt `_LiveStats` die Kachel „Energie ≈ N kcal“, berechnet mit `heartRate` aus der laufenden Reihe; Fußnote „Energie aus Puls geschätzt.“ Ohne gültige Schätzung (kein Puls, < 80 %, Profil oder Gewicht fehlt) keine Kachel. In der Pause kommen keine aktiven Werte hinzu, die Zahl bleibt stehen.
- **Cardio-Detail:** Zeile „Energie“ mit „≈ N kcal“ bei Schätzungen und „N kcal“ sonst, Herkunft darunter („Apple Watch“, „aus Leistung geschätzt“, „aus Puls geschätzt“, „aus Tempo geschätzt“, „aus Dauer und Gewicht geschätzt“, „aus Apple Health“, „von Hand“). Ohne Energie und ohne Gewicht am Tag: „Gewicht fehlt für die Schätzung“.
- **Krafttraining-Zusammenfassung:** Unterzeile „Datum · Dauer · ≈ N kcal aktiv“ (bei `watch` ohne „≈“). Bei `met` Fußnote „Aktive Energie geschätzt aus Trainingsdauer und Körpergewicht. Mit Apple Watch wird sie gemessen.“ Ohne Energie und ohne Gewicht: Fußnote „Gewicht fehlt für die Schätzung“.
- **Live-Energie:** `CardioSessionController.liveEnergy` liest die Körperwerte einmal beim Start bzw. Wiederherstellen und rechnet je Abfrage aus Pulsreihe, Pausen und aktiver Zeit; sichtbar nur bei Methode `heartRate`. Gespeichert wird beim Beenden neu gerechnet.
- **VoiceOver:** „Energie etwa 164 Kilokalorien, aus Puls geschätzt“; „etwa 240 Kilokalorien aktiv, geschätzt aus Trainingsdauer und Körpergewicht“.
- **Große Schrift:** Live-Werte stapeln wie heute ab 1,3; Herkunft und Fußnote brechen um.

### Apple Health

- Pigeon: `PlatformCompletedWorkoutExport` bekommt `energyKcal` und `energyMethod`, `PlatformCardioExport` `energyMethod`.
- Krafttraining: `HKWorkout` als `.traditionalStrengthTraining` mit `totalEnergyBurned = energyKcal`.
- Eigene `activeEnergyBurned`-Probe über Start bis Ende nur, wenn `NativeHealthKit.writesOwnActivitySample(method:type:start:end:checker:)` zustimmt: nicht bei `watch`, nicht bei Apple-Watch-Proben im Zeitraum (`watchSamplesExist(type:start:end:scope: .anyAppleWatch)`). Ein Lesefehler zählt wie vorhandene Uhrproben, weil das Workout die Gesamtenergie ohnehin trägt und doppelte Energie das Tagesbudget verfälscht. Gleiche Regel für die Distanzprobe im Cardio-Export mit dem Distanztyp der Sportart.
- Die Prüfung nutzt eine kleine Schnittstelle `NativeWatchSampleChecking`, damit XCTest sie mit einem gefälschten Store prüft.
- Exportversion: Krafttraining nutzt die Server-Version (jede Energieänderung speichert das Training neu); der Cardio-Inhaltshash nimmt `energyMethod` auf, außer bei `manual`. So behalten Einheiten mit Energie von vor #820 (Migration: `manual`) ihren Hash und werden nicht alle erneut exportiert; jeder Wechsel der Methode ändert den Hash trotzdem.
- `imported` wird nie exportiert (aus Apple Health übernommene Einheiten gehen nie zurück).

### Sync

- `SyncProtocol.CurrentVersion` und `nativeSyncProtocolVersion` 15 (14 auf `main` belegt #804); `Workout` und `CardioSession` verlangen 15, weil Apps mit 14 die Felder beim Speichern verlören. MCP-Schreibzugriffe auf Trainings verlangen ebenfalls 15.
- Codec: Workout-Body trägt die drei Felder; Cardio-Body ebenfalls. `three_way_merge` behandelt sie als skalare Felder der Ressource.

### MCP

- `WorkoutResult`, `WorkoutSummaryResult`, `WorkoutSummaryToolResult`: `EnergyKcal`, `EnergyMethod`. `CardioSessionResult`, `CardioSessionListItemResult`: `EnergyMethod` neben `EnergyKcal`.
- Beschreibungen: aktive Energie über dem Grundumsatz; `met` = aus Dauer und Körpergewicht geschätzt; Schätzungen sind unsicher; Uhr- und exportierte Werte stecken schon in der Tagesaktivität und werden nie addiert.
- Statistik-Tools bleiben unverändert.

## Geprüft ohne Änderung

- `cardio` „Kein zweites Workout durch die Uhr“, „Workouts aus Apple Health übernehmen“ (Energie kommt mit, jetzt als `imported`), `body-tracking` „Tagesaktivität aus Apple Health“, `nutrition-targets` „Kalorienziele je Tagesart“ (Einheitenenergie fließt nicht in Ziele), „Netto-Energie des Sports“ (Formel bleibt).
- `GainerMcpGuidance.Instructions` nennt keine Trainingsenergie.
- Privacy-Manifeste: Runner deklariert Health und Fitness bereits; GainerWatch und WidgetExtension unberührt.

## Risiken

- Uhrproben, die das iPhone erst nach dem Export erreichen, und eigene Bewegungsenergie des iPhones können sich mit einer Schätzung überschneiden; `HKStatistics` führt Quellen zusammen. Der Gerätetest nach dem Merge hält das Ausmaß fest.
- Protokoll 15 zwingt ältere Apps zum Update, bevor sie Trainings oder Cardio abrufen.
