# Design

- **Speicherung:** `BodyFatPercent` und `LeanBodyMassKg` als `decimal?` mit `HasPrecision(5,2)`. Check-Constraints `CK_daily_check_ins_body_fat` (2 bis 70) und `CK_daily_check_ins_lean_body_mass` (größer 0). Die Kreuzprüfung FFM < Gewicht liegt im Handler (Constraint über zwei Spalten wäre ebenfalls möglich, wird aber nicht gebraucht, weil alle Schreibwege durch den Handler laufen).
- **Abgeleitete Werte** sind reine Anzeige (`FFM = Gewicht × (1 − KF/100)`, `KF = 100 × (1 − FFM/Gewicht)`), nie gespeichert.
- **Health:** Swift liefert Prozent (HealthKit-Anteil × 100) und kg. Das Zeitfenster endet spätestens jetzt. Vorbelegung nur im Formular wie beim Gewicht; kein Import über den `HealthReviewCoordinator`.
- **Bearbeiten:** Gespeicherte Werte haben Vorrang. Health füllt nur nie bearbeitete leere Felder, eine verspätete Antwort überschreibt keine Eingabe und kein bewusstes Leeren.
- **Repository:** Die Eingabe unterscheidet nicht übergeben (Bestand erhalten) von ausdrücklich geleert über Clear-Flags `clearBodyFat` und `clearLeanBodyMass`.
- **Kein Protokoll-Bump**, siehe Proposal. Katch-McArdle im Bedarfsrechner bleibt außerhalb.
