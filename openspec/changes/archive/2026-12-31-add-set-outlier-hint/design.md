# Design

## Context

#1332 brachte die Regel (`findSetOutliers`) und die Bestätigungen (`LocalYearReviewSource.confirm`, Sync-Metadaten `yearReview:confirmedSets:<Jahr>`). Beide gelten bisher nur für beendete Trainings.

## Decisions

- **Regel:** `UsualSetValues` hält die Vergleichswerte aus beendeten Trainings und liefert `outliersOf(active)`. Prüfungen und Konstanten sind dieselben wie in `findSetOutliers`. Der geprüfte Satz steckt nicht in der Vergleichsmenge und wird dort nicht abgezogen. Sätze des laufenden Trainings vergleichen sich nicht untereinander, sonst ließe ein zweiter Tippfehler den ersten üblich wirken.
- **Lokale Persistenz:** `YearReviewSource.readConfirmed(year)` liest nur die Bestätigungen. Geschrieben wird über das vorhandene `confirm`, also über dieselbe Warteschlange; `confirmationChanges` hält offenes Training und offenen Rückblick gleich.
- **Zustand:** Das ViewModel leitet die Hinweise aus Training, Verlauf und Bestätigungen ab und speichert sie nicht. Die Vergleichswerte entstehen je Verlaufsstand einmal. Die Quelle ist optional: Nur der Trainingsscreen übergibt sie (über `ActiveWorkoutController`), Befehle von Uhr und Sperrbildschirm arbeiten ohne.
- **Während der Eingabe:** Solange in einem Satz getippt wird, bleibt der Hinweis, wie er vor der ersten Ziffer war. „8“ auf dem Weg zu „85“ löst so keinen Hinweis aus. Mit dem Abschluss der Eingabe gilt der neue Wert.
- **Zusammenklappen:** Übungen mit offenem Hinweis gelten als offen gehalten. Nach der Antwort klappen sie wie sonst erst bei einer Änderung in einer anderen Übung zu, nicht unter dem Finger.
- **UI:** Hinweis unter Satzzeile und Notiz, außerhalb des Schriftdeckels der Satzzeile. Die beiden Tasten samt Stapelschwelle teilt er sich mit der Prüfseite des Jahresrückblicks.
- **Fehler:** Fehlversuche zählen je Satz und Werten; ein anderer Wert beginnt ohne Fehlermeldung.

Sync, API, Fachdaten auf dem Server, Analytics, RAG und AI sind nicht betroffen; es gibt keine neue Dependency.

## Alternatives

- Dialog nach der Eingabe: hält das Training an.
- Prüfung bei jeder Ziffer: „8“ und „88“ sind Zwischenstände.
- Engere Schwelle: meldet normale Sprünge.

## Risks

- Ein Lesefehler der Bestätigungen zeigt einen schon bestätigten Hinweis erneut; das Training bleibt bedienbar.
