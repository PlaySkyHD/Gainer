## ADDED Requirements

### Requirement: Ersetzter Wert und Schließen im Formular für Körpermaße

Trägt ein Feld eine mitgenommene Eingabe, die einen anderen gespeicherten Wert des gewählten Tages ersetzen würde, MUST das Formular ihn unter dem Feld als „bisher 90 cm“ nennen, auch für VoiceOver; „Sichern“ fragt nicht nach. Leeren einer mitgenommenen Eingabe MUST den gespeicherten Wert behalten und als Platzhalter zeigen. Die Rückfrage bei ungesicherter Eingabe MUST für X, Wischen, Tippen auf den Hintergrund und Zurück gleich gelten.

#### Scenario: Mitgenommene Eingabe ersetzt einen Wert
- **GIVEN** für gestern ist die Taille mit 90 cm gespeichert, und der Nutzer hat bei „Heute“ 83 eingetragen
- **WHEN** er „Gestern“ wählt
- **THEN** steht unter dem Feld „bisher 90 cm“, VoiceOver nennt es mit dem Feld, und „Sichern“ speichert 83 cm ohne Rückfrage

#### Scenario: Nichts zu ersetzen
- **GIVEN** der Nutzer hat bei „Heute“ 83 cm Taille eingetragen
- **WHEN** er einen Tag ohne Taille oder mit 83 cm Taille wählt oder das mitgenommene Feld leert
- **THEN** steht kein „bisher“ unter dem Feld, und das geleerte Feld zeigt den gespeicherten Wert als Platzhalter

#### Scenario: Schließen mit ungesicherter Eingabe
- **GIVEN** eine ungesicherte Eingabe im Formular
- **WHEN** der Nutzer das X antippt, nach unten wischt, auf den Hintergrund tippt oder zurückgeht
- **THEN** fragt das Formular jedes Mal nach, und „Weiter bearbeiten“ behält die Eingabe

#### Scenario: Schließen ohne Eingabe
- **GIVEN** das geöffnete Formular ohne ungesicherte Eingabe
- **WHEN** der Nutzer es auf einem der vier Wege schließt
- **THEN** schließt es sofort ohne Rückfrage
