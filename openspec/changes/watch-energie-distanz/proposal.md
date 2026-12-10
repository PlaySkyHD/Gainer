# Proposal

## Why

Mit der Apple Watch sieht man während Krafttraining und Cardio nur den Puls, obwohl die Uhr aktive Energie und je nach Sportart Distanz misst (Rückmeldung des Nutzers vom 2026-12-09, Issue #831). #820 hat den Energievertrag mit der Methode `watch` geschaffen; es fehlen die Messwerte der Uhr selbst.

## What Changes

- Die Gainer-Watch-App liest laufende Summen von aktiver Energie und Distanz (Gehen/Laufen, Rad) ihrer Workout-Sitzung und sendet sie mit der Session-ID der iPhone-Einheit höchstens alle 5 s, an jedem Befehl und einmal beim Ende, über denselben Weg wie den Puls.
- `GainerWatchMessage` erhält die optionalen Felder `activeEnergyKcal`, `distanceMeters` und `metricsAtMs`; das Schema bleibt 1. Alte Gegenstellen ignorieren sie.
- `GainerHealthTypes.watchRead` liest zusätzlich aktive Energie, Geh-/Laufdistanz und Raddistanz; `GainerWatch/Info.plist` nennt sie.
- Das iPhone nimmt nur Werte der laufenden Einheit an, die endlich, nicht negativ und innerhalb der Grenzen der Einheit liegen (≤ 20 000 kcal, ≤ 1 000 km), und reicht sie über `PlatformHeartRateStatus` an Dart weiter.
- Eine reine Dart-Zählregel summiert die Zuwächse in aktiver Zeit, beginnt bei fallender Summe einen neuen Abschnitt und sichert den Zwischenstand mit dem Cardio-Entwurf bzw. dem aktiven Training.
- Beim Speichern trägt eine Einheit mit Uhrwerten `energyMethod = watch` und die gezählte Energie; Cardio übernimmt die Uhrdistanz als gemessene Distanz.
- Live-Ansicht Cardio: Abschnitt „Energie“ und „Distanz“ ohne „≈“ mit Fußnote; Trainingskopf: „♥ 118 bpm · 164 kcal“.
- Datenschutzerklärung (`deploy/Caddyfile`, Abschnitt „Apple Watch“) nennt aktive Energie und Distanz.

Non-Goals: Anzeige auf der Uhr (#821), GPS-Strecke (#823; die Uhr bleibt `indoor`), ein eigenes Workout der Uhr in Apple Health (Entscheidung 820-1 = a), Änderungen am Energievertrag, an Schätzungen, MCP oder Health-Export (#820).

Keine Breaking Changes: kein neues Sync-Feld, keine neue Sync-Ressource, keine Protokollerhöhung; Entwurf und Zwischenstand bleiben lokale Metadaten.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `cardio`: „Watch-App während Cardio“ (Uhr misst Energie und Distanz), „Pausen in Kennzahlen und Pulskurve“ (Uhrwerte ohne Pausen), „Energie in der Live-Ansicht“ (Schätzung nur ohne Uhrenergie); neu „Energie und Distanz der Uhr“ und „Messwerte der Uhr in der Live-Ansicht“.
- `training-session`: „Apple Watch im Krafttraining“ (Uhr misst Energie); neu „Energie der Uhr im Krafttraining“ (Kopf und Speichern) und „Uhrenergie im fortgesetzten Training“. „Puls im Trainingsscreen“ bleibt unverändert und wird durch die neue Anforderung ergänzt.

## Impact

- **Swift (Shared):** `GainerWatchContracts.swift`, `GainerHealthTypes.swift`.
- **Watch-App:** `WatchWorkoutManager.swift`, `WatchPhoneLink.swift`, `Info.plist`.
- **iPhone nativ:** `NativeWatchConnectivity.swift`, `NativeHeartRateMonitor.swift`; Pigeon `pigeons/mobile_platform_api.dart` mit generiertem Dart- und Swift-Code.
- **Dart:** neues Domänenmodell `watch_metrics.dart`, `CardioDraft`, `CardioSessionController`, `HeartRateStatus` mit Adapter, neuer `WorkoutWatchEnergyRecorder` am `ActiveWorkoutController`, `TrainingLogRepository.finishWorkout`, `cardio_live_screen.dart`, `workout_heart_rate_text.dart`.
- **Backend:** keine Änderung; der Server nimmt die Methode `watch` seit #820 an.
- **Sicherheit und Datenschutz:** Nur Gesundheitsdaten des eigenen Kontos, nur zwischen eigener Uhr und eigenem iPhone; der Nutzer kommt weiter aus der Kontositzung, nie aus der Nachricht. Neue gelesene Typen auf der Uhr (Health-Freigabe einmal), Datenschutztext und Watch-Health-Text angepasst; Privacy-Manifeste von `GainerWatch` und `Runner` deklarieren Gesundheit und Fitness bereits, keine neue Required-Reason-API, kein Tracking.
- **Phase:** private Kernjourney (Training und Cardio).
