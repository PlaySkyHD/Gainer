## MODIFIED Requirements

### Requirement: Bestätigter Entwurf als Text im Issue
Hat der Nutzer im Refinement einen visuellen Entwurf bestätigt, SHALL der veröffentlichte Auftrag ihn vollständig in Text beschreiben: je Ansicht Zustand, sichtbare Texte, Beispielwerte, große Schrift und VoiceOver. Ein Verweis auf lokale Entwurfsdateien SHALL nicht genügen; ein Bild im Issue SHALL die Beschreibung höchstens ergänzen. Nur wenn der Nutzer ein Bild des bestätigten Entwurfs im Issue ausdrücklich wünscht, SHALL der Agent es nach Prüfung auf echte Daten über die gemeinsame Referenz `.agents/skills/image-assets.md` mit dem Ordner `issue-<nummer>` hochladen und über die ausgegebene Commit-URL im Body einbinden; ohne diesen Wunsch SHALL er kein Bild hochladen. Die Regel SHALL in `refinement-readiness.md` direkt nach der Pflicht zur datierten Bestätigung stehen.

#### Scenario: Entwurf liegt nur lokal
- **GIVEN** der Nutzer hat im hybrid-Refinement einen HTML-Entwurf mit zwei Ansichten bestätigt, und die Datei liegt nur im lokalen Arbeitsverzeichnis des Agenten
- **WHEN** der Agent das Issue veröffentlicht
- **THEN** beschreibt der Body beide Ansichten mit Zustand, sichtbaren Texten, Beispielwerten, großer Schrift und VoiceOver, statt nur den Dateinamen des Entwurfs zu nennen

#### Scenario: Bild im Issue
- **GIVEN** der Agent hängt ein Bild des bestätigten Entwurfs an das Issue an
- **WHEN** er das Issue veröffentlicht
- **THEN** ist die Textbeschreibung je Ansicht trotzdem vollständig, und das Bild ergänzt sie nur

#### Scenario: Nutzer wünscht das Bild im Issue
- **GIVEN** hybrid-Refinement von Issue 832, der Nutzer hat den Entwurf bestätigt und möchte ihn im Issue sehen
- **WHEN** der Agent das Issue veröffentlicht
- **THEN** lädt er das PNG nach `image-assets.md` in den Ordner `issue-832` auf `pr-assets`, bindet die Commit-URL im Body ein, und die Textbeschreibung je Ansicht bleibt vollständig

#### Scenario: Kein Wunsch nach einem Bild
- **GIVEN** der Nutzer hat den Entwurf bestätigt, aber kein Bild im Issue verlangt
- **WHEN** der Agent das Issue veröffentlicht
- **THEN** lädt er kein Bild hoch

## ADDED Requirements

### Requirement: Gemeinsamer Upload-Weg für Bilder
Der Upload-Block für Bilder nach `pr-assets` SHALL unter `.agents/` genau einmal in `.agents/skills/image-assets.md` stehen, mit dem Ordner als Parameter (PR-Branchname oder `issue-<nummer>`) und dem Hinweis, dass Bilder öffentlich bleiben und vorher auf echte Daten zu prüfen sind. `file-pr/SKILL.md` und `refinement-readiness.md` SHALL darauf verweisen, statt den Block zu kopieren oder ein fremdes SKILL.md als Anweisung zu laden.

#### Scenario: Refinement braucht den Upload
- **GIVEN** ein hybrid-Refinement soll auf Nutzerwunsch ein Entwurfsbild ins Issue stellen
- **WHEN** der Agent dem Verweis aus `refinement-readiness.md` folgt
- **THEN** findet er den Upload-Block in `image-assets.md` und lädt das Bild in den Ordner `issue-<nummer>`, ohne `file-pr/SKILL.md` zu lesen

#### Scenario: Block nur einmal vorhanden
- **GIVEN** der aktuelle Stand von `.agents/`
- **WHEN** `git grep -n 'refs/heads/pr-assets' -- .agents` läuft
- **THEN** trifft die Suche nur `.agents/skills/image-assets.md`
