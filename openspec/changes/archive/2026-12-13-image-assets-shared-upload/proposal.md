# Proposal

## Why

Im Refinement von #832 wollte der Nutzer das Bild des bestätigten Entwurfs im Issue sehen. `refinement-readiness.md` erlaubt ein Bild im Issue, nennt aber keinen Weg dorthin. Der einzige gepflegte Upload-Weg steht in `file-pr/SKILL.md` und ist auf PR-Branches zugeschnitten (`branch=$(git branch --show-current)`). Ein Verweis aus der Readiness-Datei auf `file-pr/SKILL.md` verletzte die Schichtregel in `architecture.md` (#871).

## What Changes

- Neue gemeinsame Referenzdatei `.agents/skills/image-assets.md` mit dem Upload-Block nach `pr-assets`, dem Ordner als Parameter (PR-Branchname oder `issue-<nummer>`), dem Hinweis auf öffentliche Bilder und dem Einbindungsbeispiel.
- `file-pr/SKILL.md`, Abschnitt „Screenshots“: Auswahl- und Aufnahmeregeln bleiben; Öffentlichkeitsabsatz und Upload-Block ersetzt ein Verweis auf `../image-assets.md` mit dem PR-Branchnamen als Ordner.
- `refinement-readiness.md`, UI-Punkt: ein Satz zum Upload eines bestätigten Entwurfs auf ausdrücklichen Nutzerwunsch, Ordner `issue-<nummer>`, nach Prüfung auf echte Daten.
- `babysit-pr/SKILL.md`: reiner Orientierungsverweis auf `../image-assets.md`.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: geänderte Anforderung „Bestätigter Entwurf als Text im Issue“, neue Anforderung „Gemeinsamer Upload-Weg für Bilder“.

## Impact

- Betroffen: nur Agent-Regeln unter `.agents/skills/`. Keine APIs, Datenmodelle, App- oder MCP-Funktionen (`src/Gainer.Api/Mcp` unberührt, keine erfassten Daten oder Tool-Ergebnisse geändert).
- Security: Der Hinweis zu öffentlichen Bildern und zur Prüfung auf echte Daten bleibt wörtlich erhalten und gilt nun auch für Issue-Bilder.
- Non-Goals: Bilder standardmäßig im Issue ablegen (#756), Skript oder Test für den Upload, Änderungen an `layers.json`, Aufräumen alter Ordner auf `pr-assets`.
