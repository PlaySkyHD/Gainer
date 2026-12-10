## ADDED Requirements

### Requirement: Vorlage für Uhr-Entwürfe
Zeigt ein visueller Entwurf im Refinement Apple-Watch-Ansichten, SHALL der Agent die Vorlage `.agents/skills/apple-design/references/watch-draft.html` kopieren und ihre Farbtöne und Klassen verwenden, statt eigene zu erfinden. Die Vorlage SHALL ohne externe Dateien öffnen und am Dateianfang festhalten, wie ein PNG der ganzen Seite entsteht. `refinement-readiness.md` SHALL in der Pflicht zum visuellen Entwurf auf die Vorlage verweisen.

#### Scenario: Neuer Uhr-Entwurf ohne früheres Scratchpad
- **GIVEN** ein Issue führt neue Ansichten der Watch-App ein, und vom Entwurf eines früheren Uhr-Issues gibt es keine lokale Datei mehr
- **WHEN** der Agent im Refinement den Entwurf erstellt
- **THEN** kopiert er die Vorlage aus dem Repository, ergänzt seine Ansichten mit deren Klassen, und Uhrrahmen, Farbtöne und Knöpfe sehen aus wie in früheren Uhr-Entwürfen

#### Scenario: PNG einer Seite, die höher ist als das Fenster
- **GIVEN** der Uhr-Entwurf ist höher als die Fensterhöhe, mit der Chrome headless gestartet wird
- **WHEN** der Agent nach dem Kommentar der Vorlage ein PNG rendert
- **THEN** wählt er die Fensterhöhe so, dass sie die ganze Seite fasst, und das PNG zeigt auch die Hinweise am Seitenende

#### Scenario: Entwurf nur mit iPhone-Bildschirmen
- **GIVEN** ein Entwurf zeigt nur Bildschirme der iPhone-App
- **WHEN** der Agent den Entwurf erstellt
- **THEN** gilt die Pflicht zur Uhr-Vorlage nicht
