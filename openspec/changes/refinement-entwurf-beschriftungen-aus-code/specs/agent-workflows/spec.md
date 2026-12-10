## ADDED Requirements

### Requirement: Beschriftungen bestehender Bildschirme im Entwurf
Zeigt ein Entwurf im Refinement einen bestehenden Bildschirm oder ein bestehendes Sheet, SHALL der Agent dessen Titel, Abschnitte und Zeilen aus dem Code übernehmen, etwa per `git grep -n -E "title: '|header: '|label: '" origin/main -- <datei>`, statt sie zu erfinden. Neue Elemente SHALL im Entwurf als neu erkennbar sein. Die Regel SHALL in `refinement-readiness.md` direkt nach dem Satz zur Skizze oder Designreferenz stehen.

#### Scenario: Bestehender Einstellungsbildschirm im Entwurf
- **GIVEN** ein Issue ergänzt die Cardio-Einstellungen um eine neue Zeile, und der Entwurf zeigt den bestehenden Bildschirm
- **WHEN** der Agent den Entwurf erstellt
- **THEN** liest er die Beschriftungen aus `cardio_settings_screen.dart`, zeigt den Abschnitt mit seinem Namen aus dem Code („Sprache“) statt eines erfundenen Namens und hebt nur die neue Zeile als neu hervor

#### Scenario: Beschriftung im Code mit anderer Bedeutung
- **GIVEN** ein bestehendes Sheet hat eine Zeile „Gerät“, die im Code die Sportart wählt
- **WHEN** der Agent das Sheet im Entwurf zeigt
- **THEN** zeigt die Zeile „Gerät“ die Auswahl, die sie im Code trifft, und keine erfundene Bedeutung wie eine Pulsquelle
