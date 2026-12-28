## Why

Ein Trainingsplan kennt nur die Zahl der Sätze. Wer „3 × 8–10“ trainieren will, schreibt das in die Notiz; der Vorschlag rechnet trotzdem mit einem Bereich aus der letzten Einheit (3–5, 6–12 oder 13–20) (#1349, nächster Schritt aus #890).

## What Changes

- Je Planeintrag gibt es ein freiwilliges Wiederholungsziel von–bis, einstellbar im Sheet des Eintrags und sichtbar im Planeditor.
- Ein laufendes Training aus dem Plan zeigt „Ziel 3 × 8–10“ unter dem Übungsnamen.
- Die doppelte Progression rechnet mit dem Ziel statt mit dem geschätzten Bereich. Steht die Übung in mehreren Plänen, vergleicht sie mit der letzten Einheit aus dem gewählten Plan. Version `training-analysis-v5`.
- Das Ziel wird synchronisiert; ältere Apps löschen es nicht.
- MCP liest und schreibt das Ziel; `get_training_analysis` nimmt einen Plan entgegen. Die Skills ziehen mit.
- Ohne Ziel bleibt alles wie bisher.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `training-plans`: Wiederholungsziel im Planeintrag und im Sync.
- `training-session`: Ziel des Plans im laufenden Training.
- `training-statistics`: Ziel und Vergleichseinheit in der Empfehlung, Version v5.
- `ai-connector`: Wiederholungsziel in Plan- und Analyse-Tools.
- `overview`: „Heute wichtig“ bei mehreren heute offenen Plänen.

## Impact

- Datenbank: zwei nullbare Spalten an `training_plan_entries`, keine Datenübernahme.
- Sync-Vertrag: neues optionales Feld `repetitionTarget`, Protokollversion unverändert.
- App: Planmodell, Codec, Merge, Trainingsanalyse, Sheet, Planeditor, Training, Zusammenfassung, „Heute wichtig“.
- Datenschutz: Trainingspläne sind schon Teil der gespeicherten Trainingsdaten und der MCP-Freigabe; `/datenschutz` und Privacy-Manifeste bleiben unverändert.
- Nicht enthalten: Zielgewicht, RIR-Ziel, Ziel je Satz, Ziel für Zeit und Strecke, Auslesen von Notizen, Anzeige auf Uhr und Sperrbildschirm, Speichern des Ziels am Training.
