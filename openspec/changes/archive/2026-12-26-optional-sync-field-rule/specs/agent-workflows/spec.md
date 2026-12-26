## ADDED Requirements

### Requirement: Neue optionale Felder in den Sync-Instructions
Die Sync-Instructions SHALL für ein neues optionales Feld einer bestehenden Ressource ohne höheres Mindestprotokoll des Typs verlangen, dass ein fehlendes Feld auf dem Server, im Modell, im Codec und im Drei-Wege-Merge „unverändert“ heißt, nie „leer“. Eine bewusste Löschung SHALL der Codec ausdrücklich senden. Je Feld SHALL sie einen Merge-Test mit einem eigenen Stand verlangen, den das neue Modell ohne das Feld gelesen und wieder geschrieben hat.

#### Scenario: Wartender Stand einer älteren App-Version
- **GIVEN** ein Agent ergänzt ein optionales Feld einer bestehenden Ressource, ohne ihr Mindestprotokoll zu erhöhen
- **WHEN** er die Sync-Instructions liest
- **THEN** lässt er Modell und Codec ein fehlendes Feld weglassen, ergänzt es im Merge aus der Basis und testet den Merge mit einem Stand ohne das Feld

#### Scenario: Typ mit höherem Mindestprotokoll
- **GIVEN** ein Change hebt mit dem neuen Feld das Mindestprotokoll des Typs, wie #1192 für den Rhythmus
- **WHEN** der Agent die Sync-Instructions liest
- **THEN** darf der Codec für einen älteren Stand ohne das Feld einen leeren Wert senden
