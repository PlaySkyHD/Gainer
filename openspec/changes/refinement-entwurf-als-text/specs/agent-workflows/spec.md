## ADDED Requirements

### Requirement: Bestätigter Entwurf als Text im Issue
Hat der Nutzer im Refinement einen visuellen Entwurf bestätigt, SHALL der veröffentlichte Auftrag ihn vollständig in Text beschreiben: je Ansicht Zustand, sichtbare Texte, Beispielwerte, große Schrift und VoiceOver. Ein Verweis auf lokale Entwurfsdateien SHALL nicht genügen; ein Bild im Issue SHALL die Beschreibung höchstens ergänzen. Die Regel SHALL in `refinement-readiness.md` direkt nach der Pflicht zur datierten Bestätigung stehen.

#### Scenario: Entwurf liegt nur lokal
- **GIVEN** der Nutzer hat im hybrid-Refinement einen HTML-Entwurf mit zwei Ansichten bestätigt, und die Datei liegt nur im lokalen Arbeitsverzeichnis des Agenten
- **WHEN** der Agent das Issue veröffentlicht
- **THEN** beschreibt der Body beide Ansichten mit Zustand, sichtbaren Texten, Beispielwerten, großer Schrift und VoiceOver, statt nur den Dateinamen des Entwurfs zu nennen

#### Scenario: Bild im Issue
- **GIVEN** der Agent hängt ein Bild des bestätigten Entwurfs an das Issue an
- **WHEN** er das Issue veröffentlicht
- **THEN** ist die Textbeschreibung je Ansicht trotzdem vollständig, und das Bild ergänzt sie nur
