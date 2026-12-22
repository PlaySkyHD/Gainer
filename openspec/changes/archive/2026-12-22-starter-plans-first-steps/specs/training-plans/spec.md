## ADDED Requirements

### Requirement: Startpläne übernehmen

Die App SHALL die Startpläne Ganzkörper, Oberkörper/Unterkörper und Push/Pull/Beine mit Vorschau anbieten, auch dauerhaft unter „Pläne“. Beim Übernehmen MUST sie alle Pläne des Programms zusammen oder keinen anlegen, ohne Rhythmus zusätzlich die Reihenfolge. Vorhandene Pläne und ein vorhandener Rhythmus MUST unverändert bleiben. Übernommene Pläne sind normale Pläne. Die Übernahme MUST mit geladenem Übungskatalog offline gelingen.

#### Scenario: Erstes Programm
- **GIVEN** ein Konto ohne Pläne und Rhythmus, der Übungskatalog ist geladen
- **WHEN** der Nutzer „Ganzkörper“ übernimmt
- **THEN** stehen „Ganzkörper A“ und „Ganzkörper B“ unter „Pläne“, der Rhythmus ist die Reihenfolge A, B ohne Wochenziel, und A ist als Nächstes dran

#### Scenario: Vorhandener Rhythmus
- **GIVEN** ein Plan „Push“ und ein Rhythmus mit festen Tagen
- **WHEN** der Nutzer „Push / Pull / Beine“ übernimmt
- **THEN** kommen drei Pläne am Ende dazu, der vorhandene „Push“ und der Rhythmus bleiben unverändert, und die Seite hat vorher „Dein Rhythmus bleibt unverändert.“ gezeigt

#### Scenario: Fehler mitten in der Übernahme
- **GIVEN** das Speichern des zweiten Plans oder des Rhythmus schlägt fehl
- **WHEN** der Nutzer übernimmt
- **THEN** ist kein Plan angelegt, nichts wartet auf den Sync, und die Seite zeigt „Der Startplan konnte nicht übernommen werden.“

#### Scenario: Doppelter Tipp
- **GIVEN** die Seite „Startplan wählen“
- **WHEN** der Nutzer die Übernahme zweimal schnell antippt
- **THEN** entstehen die Pläne genau einmal

#### Scenario: Ohne Übungskatalog
- **GIVEN** das Gerät ist offline und hat den Übungskatalog noch nie geladen
- **WHEN** der Nutzer die Seite öffnet
- **THEN** ist die Übernahme gesperrt, und die Seite bittet um eine einmalige Internetverbindung
