# Tasks

- [x] 1.1 In `SECURITY.md` Gewicht, Körperfett, fettfreie Masse und Taille bei den aus Apple Health übernommenen Daten ergänzen. Prüfung: `git grep -n 'fettfreie.* Masse' -- SECURITY.md` trifft diese Zeile.
- [x] 1.2 In `README.md` unter „Check-in und Fortschritt“ den Punkt zur automatischen Übernahme nach den Körpermaßen ergänzen. Prüfung: `git grep -n 'fettfreie.* Masse' -- README.md` trifft auch den neuen Punkt.
- [x] 1.3 Beide Aufzählungen mit `GainerHealthTypes.swift` und den Übernahmen unter `apps/mobile/lib/data/repositories/health/` abgleichen. Prüfung: Jede übernommene Datenart steht in beiden Dateien.
