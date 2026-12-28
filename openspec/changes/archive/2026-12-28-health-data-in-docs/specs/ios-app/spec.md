## ADDED Requirements

### Requirement: Apple-Health-Daten in SECURITY und README

`SECURITY.md` und `README.md` SHALL alle Datenarten nennen, die Gainer aus Apple Health übernimmt, darunter Gewicht, Körperfett, fettfreie Masse und Taille. Workouts samt ihren Messwerten zählen als eine Datenart.

#### Scenario: Übernommene Körperwerte prüfen
- **GIVEN** Gainer übernimmt Gewicht, Körperfett, fettfreie Masse und Taille aus Apple Health
- **WHEN** ein Leser in `SECURITY.md` die aus Apple Health übernommenen Daten und in `README.md` den Abschnitt „Check-in und Fortschritt“ liest
- **THEN** findet er an beiden Stellen alle vier Werte
