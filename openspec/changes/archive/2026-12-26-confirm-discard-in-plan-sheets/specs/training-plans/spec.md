## ADDED Requirements

### Requirement: Rückfrage in den Sheets des Planeditors

Die Sheets eines Cardio-Blocks und eines Planeintrags MUST bei geänderten Eingaben für X, Tippen auf den Hintergrund und Zurück gleich „Änderungen verwerfen?“ fragen und ohne Änderung sofort schließen. Als geändert MUST nur gelten, was vom Stand beim Öffnen abweicht; ein neuer Cardio-Block mit unveränderten Vorgaben zählt nicht.

#### Scenario: Geänderte Notiz und X
- **GIVEN** das Sheet eines Planeintrags, in dem der Nutzer die Notiz „Langsam“ eingetragen hat
- **WHEN** er das X tippt
- **THEN** fragt die App „Änderungen verwerfen?“; „Weiter bearbeiten“ behält die Notiz, „Verwerfen“ schließt das Sheet und lässt den Plan unverändert

#### Scenario: Neuer Cardio-Block ohne Änderung
- **GIVEN** das Sheet eines neuen Cardio-Blocks mit unveränderten Vorgaben
- **WHEN** der Nutzer das X oder den Hintergrund tippt oder zurückgeht
- **THEN** schließt das Sheet ohne Rückfrage, und der Plan bekommt keinen Block
