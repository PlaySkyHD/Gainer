# Tasks

- [x] 1.1 Regel für das laufende Training in `set_outliers.dart`. Prüfung: `set_outliers_test.dart` (Grenzen knapp darunter und genau darauf, 7 und 8 Vergleichswerte, Aufwärm- und Dropsatz, zwei gleiche Tippfehler).
- [x] 1.2 `YearReviewSource.readConfirmed`. Prüfung: ViewModel-Test aus 2.1 gegen die lokale Quelle und `YearReviewData.openSets` ohne den bestätigten Satz.
- [x] 2.1 Hinweise, Bestätigen mit Fehlerfall und Jahr des Starttags im Workout-ViewModel. Prüfung: `set_outlier_hint_view_model_test.dart`.
- [x] 2.2 Hinweis in der Übungskarte, Fokus, Ansage und offene Übung im Trainingsscreen. Prüfung: `set_outlier_hint_test.dart` (Fokus und Markierung bei sichtbarer Tastatur, „Stimmt so“, Speicherfehler, kein Zuklappen, Textgröße 2 auf 320 pt, VoiceOver-Labels) und ein Golden.
- [x] 2.3 Ausnahme 9 in `backend.instructions.md` nennt den Hinweis.
- [ ] 3.1 `openspec validate --all --strict`, `flutter analyze`, betroffene Testdateien und `scripts/lint.sh` sind grün.
